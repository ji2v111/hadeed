"""Builds the figure from MakeHuman CC0 assets: mesh, reduced skeleton, skin weights, muscle regions."""
import json,sys,numpy as np
from pathlib import Path
from collections import defaultdict
D=Path(sys.argv[1]); T=D/'repo/makehuman/data/targets/macrodetails'
V=[];F=[];g=None
for l in open(D/'base.obj'):
    p=l.split()
    if not p: continue
    if p[0]=='v': V.append([float(x) for x in p[1:4]])
    elif p[0]=='g': g=p[1]
    elif p[0]=='f' and g in('body','helper-l-eye','helper-r-eye'): F.append([int(x.split('/')[0])-1 for x in p[1:]])
V=np.array(V)
def tgt(f,w):
    for l in open(f):
        if l[0]=='#' or not l.strip(): continue
        a=l.split(); V[int(a[0])]+=w*np.array([float(x) for x in a[1:4]])
tgt(T/'universal-male-young-maxmuscle-averageweight.target',.85); tgt(T/'universal-male-young-averagemuscle-averageweight.target',.15)
for e in('african','asian','caucasian'): tgt(T/f'{e}-male-young.target',1/3)
for f in (T/'proportions').glob('male-young-maxmuscle-averageweight-idealproportions.target'): tgt(f,.7); print('prop',f.name)
rig=json.load(open(D/'default.mhskel')); W=json.load(open(D/'default_weights.mhw'))['weights']
J={k:V[v].mean(0) for k,v in rig['joints'].items()}
head=lambda b:J[rig['bones'][b]['head']]; tail=lambda b:J[rig['bones'][b]['tail']]
par={b:x['parent'] for b,x in rig['bones'].items()}
def isa(b,a):
    while b:
        if b==a: return True
        b=par[b]
    return False
B=['pelvis','sp1','sp2','chest','neck','head']+[b+s for s in 'LR' for b in('clav','ua','ub','fa','fb','hand','f1','f2','f3','th1','th2','th3','thi','sh','foot','toe')]
ix={b:i for i,b in enumerate(B)}
def m(b):
    s=b[-1] if b[-2:] in('.L','.R') else ''; n=b[:-2] if s else b
    if isa(b,'head'): return 'head'
    if n.startswith('neck'): return 'neck'
    if n in('spine05','spine04'): return 'sp1'
    if n in('spine03','spine02'): return 'sp2'
    if n in('spine01','breast'): return 'chest'
    if n in('clavicle','shoulder01'): return 'clav'+s
    if n=='upperarm01': return 'ua'+s
    if n=='upperarm02': return 'ub'+s
    if n=='lowerarm01': return 'fa'+s
    if n=='lowerarm02': return 'fb'+s
    if n=='wrist' or n.startswith('metacarpal'): return 'hand'+s
    if n.startswith('finger1'): return 'th'+n[-1]+s
    if n.startswith('finger'): return 'f'+n[-1]+s
    if n.startswith('upperleg'): return 'thi'+s
    if n.startswith('lowerleg'): return 'sh'+s
    if n=='foot': return 'foot'+s
    if n.startswith('toe'): return 'toe'+s
    return 'pelvis'
WM=np.zeros((len(V),len(B)))
for b,l in W.items():
    for i,w in l: WM[i,ix[m(b)]]+=w
E=set(); 
used=sorted({i for f in F for i in f}); re={o:n for n,o in enumerate(used)}
eyes=[i for i in used if WM[i].sum()==0]; WM[eyes,ix['head']]=1
P=V[used].copy(); S=WM[used]; S/=S.sum(1,keepdims=True); Q=[[re[i] for i in f] for f in F]
# --- one level of Catmull-Clark
def cc(P,S,Q):
    n=len(P); A=np.hstack([P,S]); fp=np.array([A[f].mean(0) for f in Q]); ed={}; ef=defaultdict(list)
    for fi,f in enumerate(Q):
        for a,b in zip(f,f[1:]+f[:1]): ef[(min(a,b),max(a,b))].append(fi)
    ks=list(ef); em=np.array([(A[a]+A[b])/2 for a,b in ks]); ep=np.array([(A[a]+A[b]+fp[ef[(a,b)]].sum(0))/(2+len(ef[(a,b)])) if len(ef[(a,b)])==2 else (A[a]+A[b])/2 for a,b in ks])
    ei={k:n+i for i,k in enumerate(ks)}; Fs=np.zeros_like(A); Rs=np.zeros_like(A); fn=np.zeros(n); rn=np.zeros(n); bnd=defaultdict(list)
    for fi,f in enumerate(Q):
        for a in f: Fs[a]+=fp[fi]; fn[a]+=1
    for i,(a,b) in enumerate(ks):
        for v in(a,b): Rs[v]+=em[i]; rn[v]+=1
        if len(ef[(a,b)])==1: bnd[a].append(em[i]); bnd[b].append(em[i])
    N=np.array([(Fs[v]/fn[v]+2*Rs[v]/rn[v]+(rn[v]-3)*A[v])/rn[v] if v not in bnd else (sum(bnd[v])/len(bnd[v])+A[v])/2 for v in range(n)])
    q=[]; o=n+len(ks)
    for fi,f in enumerate(Q):
        k=len(f)
        for i in range(k): a,b,c=f[i-1],f[i],f[(i+1)%k]; q.append([b,ei[(min(b,c),max(b,c))],o+fi,ei[(min(a,b),max(a,b))]])
    R=np.vstack([N,ep,fp]); return R[:,:3],R[:,3:],q
# soften the face into a mannequin before subdividing
nb=defaultdict(set)
for f in Q:
    for a,b in zip(f,f[1:]+f[:1]): nb[a].add(b); nb[b].add(a)
hw=S[:,ix['head']]; fz=P[:,2]; hc=head('head'); face=(hw>.5)&(P[:,2]>hc[2]+.35); k=np.clip(hw*1.2,0,1)*np.where(face,1,.0)
for _ in range(26):
    A=np.array([P[list(nb[i])].mean(0) for i in range(len(P))]); P+=(A-P)*(.6*k)[:,None]
P,S,Q=cc(P,S,Q)
sc=.1; gy=J[[k for k in rig['joints'] if 'foot' in k][0]][1]
JN={'pelvis':head('root'),'sp1':head('spine05'),'sp2':head('spine03'),'chest':head('spine01'),'neck':head('neck01'),'head':head('head'),'top':tail('head')}
for s in 'LR':
    h=lambda b:head(b+'.'+s); t=lambda b:tail(b+'.'+s)
    k=lambda n:np.mean([h(f'finger{i}-{n}') for i in(2,3,4,5)],0)
    JN.update({f'clav{s}':h('clavicle'),f'ua{s}':h('upperarm01'),f'ub{s}':h('upperarm02'),f'fa{s}':h('lowerarm01'),f'fb{s}':h('lowerarm02'),f'hand{s}':h('wrist'),f'f1{s}':k(1),f'f2{s}':k(2),f'f3{s}':k(3),f'ft{s}':np.mean([t(f'finger{i}-3') for i in(2,3,4,5)],0),f'idx{s}':h('finger2-1'),f'pin{s}':h('finger5-1'),f'th1{s}':h('finger1-1'),f'th2{s}':h('finger1-2'),f'th3{s}':h('finger1-3'),f'thi{s}':h('upperleg01'),f'sh{s}':h('lowerleg01'),f'foot{s}':h('foot'),f'toe{s}':np.mean([h(f'toe{i}-1') for i in(1,2,3,4,5)],0),f'toeEnd{s}':t('toe2-3')})
gy=P[:,1].min(); off=np.array([0,gy,0])
P=(P-off)*sc; JN={k:((v-off)*sc) for k,v in JN.items()}
print('height',P[:,1].max(),'verts',len(P),'quads',len(Q)); print({k:v.round(3).tolist() for k,v in JN.items() if k[-1]!='R'})
top=np.argsort(-S,1)[:,:4]; w=np.take_along_axis(S,top,1); w/=w.sum(1,keepdims=True)
tri=np.array([[q[0],q[1],q[2],q[0],q[2],q[3]] for q in Q]).reshape(-1)
np.savez('body.npz',P=P,S=S,tri=tri)
out=Path('build'); out.mkdir(exist_ok=True)
np.concatenate([P.astype('<f4').ravel()]).tofile(out/'pos.bin'); w.astype('<f4').tofile(out/'wgt.bin'); top.astype('<u2').tofile(out/'bon.bin'); tri.astype('<u4').tofile(out/'idx.bin')
json.dump({'bones':B,'joints':{k:v.tolist() for k,v in JN.items()},'n':len(P)},open(out/'rig.json','w'))
