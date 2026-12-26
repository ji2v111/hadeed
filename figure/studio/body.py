"""Builds the dressed character once: body with separate fingers, training shirt, shorts, trainers, hair and eyes.
   Result: char.npz (rest shape, weights, masks, cloth constraints) used by draw.py."""
import json,sys,numpy as np,scipy.sparse as sp
from pathlib import Path
from collections import defaultdict
from scipy.spatial import cKDTree
import mh
from look import morphed
MH=mh.MH; HERE=Path(__file__).parent; FIG=HERE.parent
rig0=json.load(open(FIG/'build/rig.json')); B0=rig0['bones']
rig=json.load(open(MH/'default.mhskel')); W=json.load(open(MH/'default_weights.mhw'))['weights']; par={b:x['parent'] for b,x in rig['bones'].items()}
B=[b for b in B0 if b[:2] not in('f1','f2','f3')]+[f'{i}{n}{s}' for s in 'LR' for i in(2,3,4,5) for n in(1,2,3)]; ix={b:i for i,b in enumerate(B)}
def isa(b,a):
    while b:
        if b==a: return True
        b=par[b]
    return False
def m(b):
    s=b[-1] if b[-2:] in('.L','.R') else ''; n=b[:-2] if s else b
    if isa(b,'head'): return 'head'
    if n.startswith('neck'): return 'neck'
    for k,v in {'spine05':'sp1','spine04':'sp1','spine03':'sp2','spine02':'sp2','spine01':'chest','breast':'chest','clavicle':'clav'+s,'shoulder01':'clav'+s,'upperarm01':'ua'+s,'upperarm02':'ub'+s,'lowerarm01':'fa'+s,'lowerarm02':'fb'+s,'wrist':'hand'+s,'foot':'foot'+s}.items():
        if n==k: return v
    if n.startswith('metacarpal'): return 'hand'+s
    if n.startswith('finger1'): return 'th'+n[-1]+s
    if n.startswith('finger'): return n[6]+n[-1]+s
    if n.startswith('upperleg'): return 'thi'+s
    if n.startswith('lowerleg'): return 'sh'+s
    if n.startswith('toe'): return 'toe'+s
    return 'pelvis'
V=morphed(); WM=np.zeros((len(V),len(B)))
for b,l in W.items():
    a=np.array(l); np.add.at(WM[:,ix[m(b)]],a[:,0].astype(int),a[:,1])
_,a=mh.pack('base.pack'); fv=a['faceVerts'].reshape(-1,4); fu=a['faceUVs'].reshape(-1,4); uv=a['uvs'].reshape(-1,2)
nb=fv.max()+1; gy=V[:nb,1].min(); K=lambda P:(P-[0,gy,0])*.1; J={k:K(V[v].mean(0)) for k,v in rig['joints'].items()}
def sub(n,F,U,uv):
    """One Catmull-Clark step as a sparse operator, with the texture coordinates carried along."""
    F=[list(dict.fromkeys(f)) for f in F]; ed={}; ef=defaultdict(list)
    for fi,f in enumerate(F):
        for a,b in zip(f,f[1:]+f[:1]): ef[(min(a,b),max(a,b))].append(fi)
    ks=list(ef); ei={k:n+i for i,k in enumerate(ks)}; o=n+len(ks); r,c,v=[],[],[]
    def put(i,d):
        for k,x in d.items(): r.append(i);c.append(k);v.append(x)
    val=defaultdict(list); fa=defaultdict(list); bd=defaultdict(list)
    for k in ks:
        val[k[0]].append(k); val[k[1]].append(k)
        if len(ef[k])==1: bd[k[0]].append(k[1]); bd[k[1]].append(k[0])
    for fi,f in enumerate(F):
        put(o+fi,{x:1/len(f) for x in f})
        for x in f: fa[x].append(fi)
    for i,k in enumerate(ks):
        d=defaultdict(float)
        if len(ef[k])==2:
            d[k[0]]+=.25; d[k[1]]+=.25
            for fi in ef[k]:
                for x in F[fi]: d[x]+=.25/len(F[fi])
        else: d[k[0]]=d[k[1]]=.5
        put(n+i,d)
    for x in range(n):
        d=defaultdict(float); t=len(val[x])
        if not t: d[x]=1
        elif x in bd:
            d[x]=.75 if len(bd[x])==2 else 1
            if len(bd[x])==2:
                for y in bd[x]: d[y]+=.125
        else:
            d[x]+=(t-3)/t
            for fi in fa[x]:
                for y in F[fi]: d[y]+=1/(len(fa[x])*len(F[fi])*t)
            for k in val[x]: d[k[0]]+=1/t/t; d[k[1]]+=1/t/t
        put(x,d)
    M=sp.csr_matrix((v,(r,c)),shape=(o+len(F),n)); Q,T=[],[]
    for fi,f in enumerate(F):
        u=uv[U[fi][:len(f)]]; k=len(f); ctr=u.mean(0)
        for i in range(k):
            a_,b,c_=f[i-1],f[i],f[(i+1)%k]; Q.append([b,ei[(min(b,c_),max(b,c_))],o+fi,ei[(min(a_,b),max(a_,b))]]); T.append([u[i],(u[i]+u[(i+1)%k])/2,ctr,(u[i-1]+u[i])/2])
    return M,np.array(Q),np.array(T,'f4')
def uniq(U4,uvl): return np.arange(U4.reshape(-1,2).shape[0]).reshape(-1,4),U4.reshape(-1,2)
def normals(P,Q):
    n=np.cross(P[Q[:,2]]-P[Q[:,0]],P[Q[:,3]]-P[Q[:,1]]); N=np.zeros_like(P)
    for k in range(4): np.add.at(N,Q[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
def lap(n,Q):
    e=np.vstack([Q[:,[0,1]],Q[:,[1,2]],Q[:,[2,3]],Q[:,[3,0]]]); e=e[e[:,0]!=e[:,1]]; A=sp.csr_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)); A=((A+A.T)>0).astype(float); d=np.asarray(A.sum(1)).ravel(); return sp.diags(1/np.maximum(d,1))@A
def top4(S):
    t=np.argsort(-S,1)[:,:4]; w=np.take_along_axis(S,t,1); return t.astype('u1'),(w/np.maximum(w.sum(1,keepdims=True),1e-9)).astype('f4')
out={}
# ---- body
S=WM[:nb]; S=S/np.maximum(S.sum(1,keepdims=True),1e-9); P=K(V[:nb]); M1,Q1,T1=sub(nb,fv.tolist(),fu.tolist(),uv); PB=M1@P; SB=np.asarray(M1@S); NB=normals(PB,Q1)
REL={'biceps':.0045,'triceps':.0045,'shoulders':.003,'quadriceps':.0035,'hamstrings':.003,'calves':.005,'forearms':.003,'chest':.003,'traps':.002}
mk=json.load(open(HERE/'masks.json')); MB0=np.frombuffer(open(HERE/'masks.bin','rb').read(),'<f4').reshape(len(mk),-1).T; P0=np.fromfile(FIG/'build/pos.bin','<f4').reshape(-1,3)
d,i=cKDTree(P0).query(PB,4); w=1/(d+1e-3); MB=(MB0[i]*(w/w.sum(1,keepdims=True))[...,None]).sum(1).astype('f4'); LB=lap(len(PB),Q1); rl=sum(MB[:,mk.index(k)]*v for k,v in REL.items())
for _ in range(4): rl=.5*rl+.5*(LB@rl)
out['relief']=rl.astype('f4'); print('body',PB.shape,'nearest to old',d[:,0].max())
tb=cKDTree(PB)
def near(Pq,k=6):
    d,i=tb.query(Pq,k); w=1/(d+2e-3); w/=w.sum(1,keepdims=True); return i,w
def cloth(name,F,U,uvl,Pc,fit,lv=2,smooth=0,edit=None):
    """Compacts, subdivides, fits to the body and gives weights, masks and stretch/bend rows."""
    ids=np.unique(F); re=np.full(ids.max()+1,-1); re[ids]=np.arange(len(ids)); F=re[F]; P=Pc[ids].copy()
    if edit: P=edit(P,F)
    if lv==2: A1,Qa,Ta=sub(len(P),F.tolist(),U.tolist(),uvl); P=A1@P
    else: Qa,Ta=F,uvl[U].astype('f4')
    n=len(P); L=lap(n,Qa)
    if fit is not None: P=fit(P,Qa,L)
    i,w=near(P); Sw=(SB[i]*w[...,None]).sum(1)
    for _ in range(smooth): Sw=.5*Sw+.5*(L@Sw)
    u,tl=uniq(Ta,None); A2,Qb,Tb=sub(n,Qa.tolist(),u.tolist(),tl); P2=A2@P; i2,w2=near(P2,8); Mk=(MB[i2]*w2[...,None]).sum(1); L2=lap(len(P2),Qb)
    for _ in range(3): Mk=.5*Mk+.5*(L2@Mk)
    e=np.unique(np.sort(np.vstack([Qa[:,[0,1]],Qa[:,[1,2]],Qa[:,[2,3]],Qa[:,[3,0]]]),1),axis=0); dg=np.vstack([Qa[:,[0,2]],Qa[:,[1,3]]])
    print(name,'sim',n,'draw',len(P2)); return dict(P=P,Q=Qa,S=Sw,E=e,D=dg,A2=A2,Q2=Qb,T2=Tb,M=Mk.astype('f4'),P2=P2)
def comps(F,n):
    e=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,3]]]); return sp.csgraph.connected_components(sp.csr_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)),False)[1]
import scipy.sparse.csgraph
pm,pa=mh.pack('proxies/outfit_male_casualsuit06.pack'); Po=K(mh.fit(V,pm,pa)); F=pa['faceVerts'].reshape(-1,4); U=pa['faceUVs'].reshape(-1,4); uo=pa['uvs'].reshape(-1,2); cp=comps(F,len(Po))
for c in np.unique(cp): q=Po[cp==c]; print('part',c,len(q),q.min(0).round(3),q.max(0).round(3))

assert (pa['faceSizes']==4).all()
def hem(P,F,U,uvl,ins=.004,up=.012,below=9):
    """Turns every open border inwards, so hems and cuffs have thickness."""
    e=defaultdict(int); o={}
    for fi,f in enumerate(F):
        for k in range(4): a,b=f[k],f[(k+1)%4]; e[(min(a,b),max(a,b))]+=1; o[(min(a,b),max(a,b))]=(a,b,fi,k)
    N=normals(P,F); L=lap(len(P),F); bd=[k for k,c in e.items() if c==1 and P[k[0]][1]<below]; vs=sorted({x for k in bd for x in k}); inw=(L@P-P)[vs]; inw/=np.maximum(np.linalg.norm(inw,axis=1,keepdims=True),1e-9)
    n=len(P); r1={v:n+i for i,v in enumerate(vs)}; r2={v:n+len(vs)+i for i,v in enumerate(vs)}; P=np.vstack([P,P[vs]-N[vs]*ins,P[vs]-N[vs]*ins+inw*up]); FF=[];UU=[]; nu=len(uvl); ul=[]
    for k in bd:
        a,b,fi,j=o[k]; ua,ub=U[fi][j],U[fi][(j+1)%4]
        for p,q in((dict(),r1),(r1,r2)): FF.append([p.get(b,b),p.get(a,a),q[a],q[b]]); UU.append([ub,ua,ua,ub])
    return P,np.vstack([F,FF]),np.vstack([U,UU])
def part(c,cut=None):
    k=(cp[F]==c).all(1)
    if cut: k&=cut(Po[F]).all(1)
    f=F[k]; u=U[k]; ids=np.unique(f); re=np.full(ids.max()+1,-1); re[ids]=np.arange(len(ids)); return Po[ids].copy(),re[f],u
def hug(P,Q,L,lo,hi,keep,it=4,mask=None):
    """Keeps the garment between lo and hi metres off the skin; `keep` of its own looseness stays."""
    for _ in range(it):
        i,w=near(P); b=(PB[i]*w[...,None]).sum(1); n=(NB[i]*w[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True); d=((P-b)*n).sum(1); t=np.clip(d*keep,lo,hi); g=(t-d)[:,None]*n
        if mask is not None: g*=mask(P)[:,None]
        P=P+g; P=.6*P+.4*(L@P)
    return P
# ---- shirt: the loose shirt drawn close to the body, straight at the waist
sP,sF,sU=part(0); print('shirt cage',sP.shape)
def shirtfit(P,Q,L):
    P=hug(P,Q,L,.007,.026,.62); return P
ce=defaultdict(int)
for f in sF:
    for k in range(4): ce[tuple(sorted((f[k],f[(k+1)%4])))]+=1
bp=sP[sorted({x for k,c in ce.items() if c==1 for x in k})]; sP,sF,sU=hem(sP,sF,sU,uo); shirt=cloth('shirt',sF,sU,uo,sP,shirtfit,lv=2,smooth=12)
# ---- shorts: cut from the trousers above the knee, opened towards the hem
HEM=.655
hP,hF,hU=part(1,lambda q:(q[...,1]>HEM-.035)&(q[...,1]<1.0)); hP=hP.copy()
def flare(P):
    s=np.where(P[:,0]>=0,1,-1); h=np.array([J['upperleg01.L____head'] if 'upperleg01.L____head' in J else rig0['joints']['thiL']]); k=np.array(rig0['joints']['shL']); t=np.clip((h[0][1]-P[:,1])/(h[0][1]-k[1]),0,1); ax=np.stack([s*(h[0][0]+(k[0]-h[0][0])*t),P[:,1],h[0][2]+(k[2]-h[0][2])*t],1); r=P-ax; r[:,1]=0; r/=np.maximum(np.linalg.norm(r,axis=1,keepdims=True),1e-6); f=np.clip((.86-P[:,1])/.2,0,1); inner=np.clip(-(r[:,0]*s),0,1); return P+r*(.004+.03*f*(1-.72*inner))[:,None]
e=defaultdict(int)
for f in hF:
    for k in range(4): e[tuple(sorted((f[k],f[(k+1)%4])))]+=1
bv=np.array(sorted({x for k,c in e.items() if c==1 for x in k})); low=bv[hP[bv,1]<.75]; hP[low,1]=HEM; hP=flare(hP)
hP,hF,hU=hem(hP,hF,hU,uo,.004,.015,.8)
def shortfit(P,Q,L):
    for _ in range(3):
        i,w=near(P); b=(PB[i]*w[...,None]).sum(1); n=(NB[i]*w[...,None]).sum(1); d=((P-b)*n).sum(1); hi=.006+.05*np.clip((.965-P[:,1])/.07,0,1); P=P+(np.clip(d,.0055,hi)-d)[:,None]*n; P=.7*P+.3*(L@P)
    return P
shorts=cloth('shorts',hF,hU,uo,hP,shortfit,smooth=8)
nk_=shirt['P2'][:,1]>1.36; ds=lambda q:cKDTree(shirtB(q)).query(shirt['P2'])[0]
def shirtB(sel): return bp[sel]
# borders move a little when the shirt is drawn in: compare along the border only
for k,sel in(('neck',(bp[:,1]>1.40)&(np.abs(bp[:,0])<.13)),('cuff',np.abs(bp[:,0])>.22),('waist',bp[:,1]<1.0)): out['shirt_'+k]=ds(sel).astype('f4'); print(k,sel.sum(),out['shirt_'+k].min())
for n_,c in(('shirt',shirt),('shorts',shorts)):
    for k,v in c.items():
        if sp.issparse(v): v=v.tocsr(); out|={f'{n_}_{k}_d':v.data.astype('f4'),f'{n_}_{k}_i':v.indices,f'{n_}_{k}_p':v.indptr,f'{n_}_{k}_s':v.shape}
        elif k=='S': out[f'{n_}_bi'],out[f'{n_}_bw']=top4(v)
        else: out[f'{n_}_{k}']=v
# ---- shoes, hair, eyes, brows, lashes
def rigid(name,f,lv=1,edit=None):
    pm,pa=mh.pack(f); P=K(mh.fit(V,pm,pa)); fs=pa['faceSizes']; F=pa['faceVerts'].reshape(-1,4); U=pa['faceUVs'].reshape(-1,4); u=pa['uvs'].reshape(-1,2)
    if edit: P=edit(P)
    i,w=near(P); Sw=(SB[i]*w[...,None]).sum(1)
    if name!='shoes': Sw[:]=0; Sw[:,ix['head']]=1
    else:
        for s in 'LR':
            q=np.array(rig0['joints']['foot'+s]); t=np.array(rig0['joints']['toe'+s]); k=(P[:,0]>0)==(s=='L'); d=(t-q)*[1,0,1]; l=np.linalg.norm(d); a=((P-q)@(d/l))/l; z=np.clip((a-.86)/.3,0,1); z=z*z*(3-2*z); y=np.clip((P[:,1]-.082)/.05,0,1); y=y*y*(3-2*y); Sw[k]=0; Sw[k,ix['foot'+s]]=((1-z)*(1-y))[k]; Sw[k,ix['toe'+s]]=(z*(1-y))[k]; Sw[k,ix['sh'+s]]=y[k]
    if lv:
        A1,Q,T=sub(len(P),F.tolist(),U.tolist(),u); P=A1@P; Sw=A1@Sw
    else: Q=F; T=u[U].astype('f4')
    out.update({f'{name}_P':P,f'{name}_Q':Q,f'{name}_T':T}); out[f'{name}_bi'],out[f'{name}_bw']=top4(Sw); print(name,P.shape,P.min(0).round(3),P.max(0).round(3)); return pa
def ground(P):
    y=P[:,1].min(); P=P-np.stack([0*P[:,0],y*(1-np.clip(P[:,1]/.09,0,1)),0*P[:,0]],1); i,w=near(P); b=(PB[i]*w[...,None]).sum(1); n=(NB[i]*w[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True); d=((P-b)*n).sum(1); k=np.clip((P[:,1]-.085)/.03,0,1); P=P+(np.minimum(d,.0035)-d)[:,None]*n*k[:,None]; t=np.clip((P[:,1]-.12)/.1,0,1); P[:,1]-=t*.05; i,w=near(P); b=(PB[i]*w[...,None]).sum(1); n=(NB[i]*w[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True); d=((P-b)*n).sum(1); return P+((.0035-d)*k)[:,None]*n
sh=rigid('shoes','proxies/shoes_shoes06.pack',1,ground); rigid('hair','proxies/hair_short04.pack',0); rigid('eyes','proxies/eyes_high-poly.pack',0); rigid('brows','proxies/eyebrows_eyebrow001.pack',0); rigid('lashes','proxies/eyelashes_eyelashes01.pack',0)
def SH(p): i,w=near(p); m_=(MB[i][...,mk.index('shoulders')]*w).sum(1); return m_.astype('f4')
def out_cuff(p): return np.minimum(cKDTree(bp[np.abs(bp[:,0])>.22]).query(p)[0]+10*(np.abs(p[:,0])<.2),1)*(np.abs(p[:,0])<np.abs(bp[:,0]).max())
# ---- skin that shows: drop what the clothes always hide
hide=np.zeros(nb,bool); hide[sh['deleteVerts'][sh['deleteVerts']<nb]]=1; hide&=P[:,1]<.13; y=P[:,1]; t=S[:,[ix[b] for b in('pelvis','sp1','sp2','chest')]].sum(1)
F0=fv; ts=cKDTree(shirt['P2']); th=cKDTree(shorts['P2'])
sleeve=shirt['P'][:,0]; arm=S[:,[ix[b+s] for b in('ua','ub','clav') for s in 'LR']].sum(1); ds,_=ts.query(P); dh,_=th.query(P)
cx=np.abs(P[:,0]); hide|=(ds<.03)&(P[:,1]>.93)&(P[:,1]<1.42)&(cx<.24); hide|=(P[:,1]<.95)&(P[:,1]>HEM+.09)&(cx<.24)&(dh<.05)
# under the fabric the skin steps back a little, so it never shows through
cv=np.maximum(np.clip((.022-ts.query(PB)[0])/.006,0,1)*((PB[:,1]>.93)&(out_cuff(PB)>.012)),np.clip((.03-th.query(PB)[0])/.006,0,1)*((PB[:,1]<.97)&(PB[:,1]>HEM+.03)))
for _ in range(3): cv=.5*cv+.5*(LB@cv)
out['relief']=(rl*(1-cv)-.005*cv).astype('f4')
kq=~hide[fv].any(1); k1=np.repeat(kq,4); 
out|=dict(body_P=PB,body_Q=Q1[k1],body_T=T1[k1],body_Qall=Q1,body_M=MB,cage_P=P,cage_F=fv,cage_sh=SH(P)); out['shirt_sh']=SH(shirt['P']); out['body_bi'],out['body_bw']=top4(SB); out['cage_bi'],out['cage_bw']=top4(S)
out|=dict(M1_d=M1.data.astype('f4'),M1_i=M1.indices,M1_p=M1.indptr,M1_s=M1.shape); L=lap(nb,fv); out|=dict(bodyL_d=L.data.astype('f4'),bodyL_i=L.indices,bodyL_p=L.indptr)
jt={b:rig0['joints'][b] for b in B if b in rig0['joints']}
for s in 'LR':
    for i in(2,3,4,5):
        for n in(1,2,3): jt[f'{i}{n}{s}']=J[rig['bones'][f'finger{i}-{n}.{s}']['head']].tolist()
json.dump(dict(bones=B,old=B0,joints=jt,j0=rig0['joints'],masks=mk),open(HERE/'char.json','w')); np.savez_compressed(HERE/'char.npz',**{k:(v.astype('f4') if getattr(v,'dtype',None)==np.float64 else v.astype('i4') if getattr(v,'dtype',None)==np.int64 else v) for k,v in((k,np.asarray(v)) for k,v in out.items())}); print('faces shown',k1.sum(),'of',len(Q1))
