"""Keeps held weights outside the body: python clear.py <posedir made with RAW=1> [passes so far]. Writes clear.json, millimetres per frame for the left and right hand."""
import os; os.environ.setdefault('OMP_NUM_THREADS','1')
import sys,json,numpy as np; from pathlib import Path; from concurrent.futures import ProcessPoolExecutor as PP
import pose3 as X; from scipy.spatial import cKDTree; from scipy.ndimage import gaussian_filter1d
D=Path(sys.argv[1]); ADD='add' in sys.argv; OUT=Path(__file__).parent/'clear.json'; OLD=json.load(open(OUT)) if ADD else {}
ARM=sum(X.wb(b) for b in X.B if b[:2] in('ua','ub','fa','fb') or b[:4] in('hand','clav') or (b[0]=='f' and b[1:2].isdigit()) or (b[:2]=='th' and b[2:3].isdigit()))
KEEP=np.flatnonzero(np.asarray(ARM).ravel()<.35); NOARM=np.asarray(ARM).ravel()<.35; TOUCH,GAP=.009,.013   # a light touch is fine; anything deeper is moved out to leave room for the clothes
def pts(V):
    E=np.concatenate([V[:,[0,1]],V[:,[1,2]],V[:,[2,0]]]); L=np.linalg.norm(E[:,1]-E[:,0],axis=1); Q=[E[:,0]]
    for s in np.arange(.02,2,.02):
        z=L>s
        if not z.any(): break
        Q.append(E[z,0]+(E[z,1]-E[z,0])*(s/L[z])[:,None])
    Q=np.concatenate(Q); return Q[np.unique((Q/.011).round().astype(int),axis=0,return_index=True)[1]]
_g=X.G[X.GF]; AR=np.bincount(X.GF.ravel(),np.repeat(np.linalg.norm(np.cross(_g[:,2]-_g[:,0],_g[:,3]-_g[:,1]),axis=1)/8,4),len(X.G))
_,CL=np.unique(np.concatenate([(X.G/.017).round(),np.sign(X.G[:,:1]),(X.NG>0) if np.ndim(X.NG)==2 else np.zeros((len(X.G),1))],1).astype(int),axis=0,return_inverse=True); CL=CL.ravel(); NC=CL.max()+1; CN=np.bincount(CL)[:,None]
_s=lambda V:np.stack([np.bincount(CL,V[:,k],NC) for k in range(3)],1)
def inside(q,cg,nc):
    """How much of the skin surrounds each point: about 1 inside the body and 0 outside, whatever the nearest skin faces."""
    P=(_s(cg)/CN).astype('f4'); N=_s(nc*AR[:,None]).astype('f4'); q=q.astype('f4'); w=np.zeros(len(q)); qq=(q*q).sum(1)
    for i in range(0,len(q),256): r=qq[i:i+256,None]+(P*P).sum(1)[None]-2*q[i:i+256]@P.T; w[i:i+256]=(((P*N).sum(1)[None]-q[i:i+256]@N.T)/np.maximum(r,1e-5)**1.5).sum(1)/(4*np.pi)
    return w>.5
def sd(Q,cg,nc,tr,keep=None):
    W,I=tr.query(Q,distance_upper_bound=.16); ok=np.isfinite(W)&(NOARM[np.minimum(I,len(NOARM)-1)] if keep is None else True)
    if not ok.any(): return None,None
    i=I[ok]; q=Q[ok]; W=W[ok]; s=np.einsum('ij,ij->i',q-cg[i],nc[i]); far=np.flatnonzero((s<0)&(W>.014))
    if len(far): z=inside(q[far],cg,nc); s[far]=np.where(z,s[far],W[far])
    return q,s
def way(Q,cg,both):
    """Straight away from the middle of the part it runs into."""
    m=(Q.max(0)+Q.min(0))/2; d=np.linalg.norm(cg[KEEP]-m,axis=1); near=KEEP[np.argsort(d)[:max(300,int((d<.24).sum()))]]; h=m-cg[near].mean(0)
    if both: h[0]=0
    l=np.linalg.norm(h); return h/l if l>.012 else np.array([0,0,1.])
def out(Q,h,cg,nc,tr):
    """The shortest step that way which leaves the body, and how much is still inside after it."""
    q,s=sd(Q,cg,nc,tr); t=0
    if q is None or s.min()>-TOUCH: return 0,0
    for _ in range(9):
        t+=max(.005,min(.03,GAP*.5-s.min())); q,s=sd(Q+h*t,cg,nc,tr)
        if q is None or s.min()>-.001: return t,0
        if t>.14: break
    return t,-s.min()
def flow(A,loop,slope=.017):
    """Every frame is clear, and the hand eases in and out instead of jumping."""
    n=len(A); l=np.linalg.norm(A,axis=1); i=np.arange(n); d=np.abs(i[:,None]-i[None]); d=np.minimum(d,n-d) if loop else d; v=l[None]-slope*d; j=v.argmax(1); k=np.maximum(v[i,j],0); u=A/np.maximum(l,1e-9)[:,None]; w=np.maximum(v,0)**2; w/=np.maximum(w.sum(1),1e-12)[:,None]; D=w@u; D/=np.maximum(np.linalg.norm(D,axis=1),1e-9)[:,None]
    return gaussian_filter1d(D*k[:,None],1.1,axis=0,mode='wrap' if loop else 'nearest')
def job(j):
    H=json.load(open(j)); b=open(j.with_suffix('.bin'),'rb').read(); arr=lambda o,n:np.frombuffer(b,'<f4',n,o); n=len(H['frames']); A=np.zeros((n,2,3)); L={}; Z=[]; tall=9.
    for i,f in enumerate(H['frames']):
        if i%2 and i!=n-1: continue   # flow() fills the frames between
        g={}
        for m,o,l in f['held']: g.setdefault(m,[]).append(arr(o,l).reshape(-1,3,3))
        if not g: continue
        R,T=X.bones(arr(*f['b']).reshape(-1,7).astype(float),f['hand']); cg=X.body(R,T); nc=X.normals(cg,X.GF); tr=cKDTree(cg); tall=min(tall,float(np.ptp(cg[:,1])))
        for m,V in g.items():
            Q=pts(np.concatenate(V)); q,s=sd(Q,cg,nc,tr); Z+=[way(Q,cg,1)[2]] if m==3 else []
            if q is None or s.min()>-TOUCH: continue
            x=1 if Q[:,0].mean()>0 else -1; W=[way(Q,cg,m==3),(0,0,1),(0,0,-1),(0,1,0)] if m==3 else [way(Q,cg,0),(x,0,0),(.7*x,0,.7),(0,0,1)]
            L.setdefault(m,[]).append((i,[(np.array(w,float),*out(Q,np.array(w,float),cg,nc,tr)) for w in W]))
    front=len(Z)>0 and tall>.85 and np.mean(Z)>-.35   # a bar that starts in front of the body never passes through to the back
    for m,l in L.items():
        k=int(np.argmin([1e9 if m==3 and front and min(c[w][0][2] for _,c in l)<-.3 else sum(c[w][1]+4*c[w][2] for _,c in l)*(1 if w else .8) for w in range(4)]))
        for i,c in l:
            for s in (0,1):
                if m>>s&1: A[i,s]+=c[k][0]*c[k][1]
    if not A.any(): return H['id'],None
    return H['id'],np.concatenate([flow(A[:,0],H['loop']),flow(A[:,1],H['loop'])],1)
if __name__=='__main__':
    R=dict(OLD); mv=0
    with PP(4) as p:
        for i,S in p.map(job,sorted(D.glob('g*.json')),chunksize=4):
            if S is None: continue
            S=S*1000+(np.array(OLD[i]) if i in OLD else 0); l=np.linalg.norm(S.reshape(-1,2,3),axis=2,keepdims=True); S=(S.reshape(-1,2,3)*np.minimum(1,180/np.maximum(l,1e-9))).reshape(-1,6); R[i]=S.round().astype(int).tolist(); mv+=1
    json.dump(R,open(OUT,'w'),separators=(',',':')); print('moved',mv,'kept',len(R),'most',max(np.abs(v).max() for v in R.values()),'mm')
