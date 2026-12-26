"""Deforms the character for one frame: skeleton, fingers, soft skin, and a small cloth solver for the outfit."""
import json,numpy as np,scipy.sparse as sp
from pathlib import Path
from scipy.spatial import cKDTree
HERE=Path(__file__).parent; Z=dict(np.load(HERE/'char.npz')); C=json.load(open(HERE/'char.json')); B=C['bones']; ix={b:i for i,b in enumerate(B)}; J=np.array([C['joints'][b] for b in B]); j0={k:np.array(v) for k,v in C['j0'].items()}
def csr(n): return sp.csr_matrix((Z[n+'_d'],Z[n+'_i'],Z[n+'_p']),shape=tuple(Z[n+'_s']) if n+'_s' in Z else None)
M1=csr('M1'); BL=sp.csr_matrix((Z['bodyL_d'],Z['bodyL_i'],Z['bodyL_p']))
def qm(q):
    x,y,z,w=np.moveaxis(np.asarray(q,float),-1,0); return np.stack([np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],-1),np.stack([2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],-1),np.stack([2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],-1)],-2)
def ax(a,d):
    a=np.asarray(a,float); a=a/np.linalg.norm(a); s=np.sin(np.radians(d)/2); return qm(np.r_[a*s,np.cos(np.radians(d)/2)])
nz=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
REST={}
for s in 'LR':
    d=nz(j0['f1'+s]-j0['hand'+s]); t=j0['idx'+s]-j0['pin'+s]; t=nz(t-d*(t@d)); sg=1 if s=='L' else -1; m=np.cross(d,t)*sg; sp_={}
    for i in(2,3,4,5): f=J[ix[f'{i}3{s}']]-J[ix[f'{i}1{s}']]; sp_[i]=np.degrees(np.arctan2(f@t,f@d))
    REST[s]=(d,t,m,sg,sp_)
CURL={2:(48,80,44),3:(54,84,48),4:(58,86,50),5:(60,84,50)}
def bones(old,hand):
    """Engine bones (38) to the detailed set: every finger closes on its own joints."""
    R=np.zeros((len(B),3,3)); T=np.zeros((len(B),3))
    for i,b in enumerate(C['old']):
        if b in ix: R[ix[b]]=qm(old[i,3:]); T[ix[b]]=old[i,:3]
    for s in 'LR':
        d,t,m,sg,spd=REST[s]; h=ix['hand'+s]; c=hand[s]['c']; flat=hand[s]['flat']; a=t*(-1 if s=='L' else 1)
        for f in(2,3,4,5):
            q=R[h]@ax(m*sg,(-spd[f])*(.9 if not flat else .25)*min(1,c+.35 if not flat else 1)); p=h
            for n in(1,2,3): q=q@ax(a,CURL[f][n-1]*c-(12 if flat else 0)*(n==1)+(6*(1-c) if not flat else 0)); k=ix[f'{f}{n}{s}']; T[k]=R[p]@(J[k]-J[p])+T[p]; R[k]=q; p=k
    return R,T
def skin(cg):
    P=M1@cg; return P+normals(P,Z['body_Qall'])*Z['relief'][:,None]
def lbs(P,bi,bw,R,T):
    o=np.zeros_like(P)
    for k in range(4): b=bi[:,k]; o+=bw[:,k,None]*(np.einsum('nij,nj->ni',R[b],P-J[b])+T[b])
    return o
def normals(P,Q):
    n=np.cross(P[Q[:,2]]-P[Q[:,0]],P[Q[:,3]]-P[Q[:,1]]); N=np.zeros_like(P)
    for k in range(3): N[:,k]=sum(np.bincount(Q[:,j],n[:,k],len(P)) for j in range(4))
    return nz(N)
# ---- soft skin (delta mush on the cage)
G=Z['cage_P'].astype(float); GF=Z['cage_F']; nbr=BL.indices[BL.indptr[:-1].clip(0,len(BL.indices)-1)]
def smooth(P,k=9):
    for _ in range(k): P=.45*P+.55*(BL@P)
    return P
def frames(P):
    n=normals(P,GF); t=P[nbr]-P; t=nz(t-n*(t*n).sum(1)[:,None]); return np.stack([t,np.cross(n,t),n],2)
GS=smooth(G); GD=np.einsum('nji,nj->ni',frames(GS),G-GS); bi,bw=Z['cage_bi'],Z['cage_bw']
def wb(*n): 
    s=np.zeros(len(G)); 
    for b in n: s+=(bw*(bi==ix[b])).sum(1)
    return s
SOFT=np.clip(1-1.6*sum(wb(b) for b in B if b[0].isdigit() or b[:2]=='th' and b[2].isdigit() or b[:4]=='hand' or b=='head' or b[:3] in('foo','toe')),0,1)[:,None]; NG=normals(G,GF)
mk=C['masks']; CM=None
def armdown(R):
    o={}
    for s in 'LR': u=J[ix['ub'+s]]-J[ix['ua'+s]]; u=R[ix['ub'+s]]@nz(u); c=R[ix['chest']]; k=np.clip((-(c.T@u)[1]-.35)/.6,0,1); o[s]=(k,c@np.array([(-1 if s=='L' else 1)*.021,-.011,0]))
    return o
def slim(P,rest,m,R):
    o=armdown(R)
    for s in 'LR': k=(rest[:,0]>0)==(s=='L'); P[k]+=(m[k]*o[s][0])[:,None]*o[s][1]
    return P
def body(R,T,bulge=None):
    P=slim(lbs(G,bi,bw,R,T),G,Z['cage_sh'],R); S=smooth(P); Dm=S+np.einsum('nij,nj->ni',frames(S),GD); P=P+(Dm-P)*SOFT; return P
class Cloth:
    def __init__(s,n,it=36,gap=.0055,drop=(),kc=.9,pull=.012):
        s.n=n; s.P=Z[n+'_P'].astype(float); s.Q=Z[n+'_Q']; s.E=Z[n+'_E']; s.D=Z[n+'_D']; s.A=csr(n+'_A2'); s.bi,s.bw=Z[n+'_bi'].copy(),Z[n+'_bw']; s.sh=Z.get(n+'_sh'); s.it=it; s.gap=gap; s.kc=kc; s.pull=pull
        for b,to in drop:
            for x in 'LR': s.bi[s.bi==ix[b+x]]=ix[to]
        s.l=np.linalg.norm(s.P[s.E[:,0]]-s.P[s.E[:,1]],axis=1); s.dl=np.linalg.norm(s.P[s.D[:,0]]-s.P[s.D[:,1]],axis=1); n=len(s.P); s.cE=s.inc(s.E,n); s.cD=s.inc(s.D,n); e=s.E; A=sp.csr_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)); s.L=sp.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A; s.o=None; s.seed=(.0022*np.sin(s.P[:,1]*95+2.4*np.sin(s.P[:,0]*21))+.0015*np.sin(s.P[:,0]*70+s.P[:,1]*40)+np.random.default_rng(4).normal(0,.0006,n))[:,None]
        s.val=1/np.maximum(np.bincount(e.ravel(),minlength=n),1)[:,None]; s.vd=1/np.maximum(np.bincount(s.D.ravel(),minlength=n),1)[:,None]
    @staticmethod
    def inc(E,n): m=len(E); return sp.csr_matrix((np.r_[np.ones(m),-np.ones(m)],(np.r_[E[:,0],E[:,1]],np.r_[np.arange(m),np.arange(m)])),shape=(n,m))
    def pose(s,R,T,cols,first=False):
        q=lbs(s.P,s.bi,s.bw,R,T); q=slim(q,s.P,s.sh,R) if s.sh is not None else q; N=normals(q,s.Q); p=q+N*s.seed if s.o is None else q+s.o
        for it in range(s.it*(2 if s.o is None else 1)):
            for E,l,c,v,ks,kc in((s.E,s.l,s.cE,s.val,.95,s.kc),(s.D,s.dl,s.cD,s.vd,.3,.10)):
                d=p[E[:,0]]-p[E[:,1]]; n=np.maximum(np.linalg.norm(d,axis=1),1e-9); g=n-l; f=(np.where(g>0,ks,kc)*g*-.5/n)[:,None]*d; p+=(c@f)*v*1.25
            p+=(q-p)*s.pull; p[:,1]-=.00005
            if it%6==5 or it==s.it-1:
                for tree,bp,bn,gap in cols:
                    dd,i=tree.query(p,3); w=1/(dd+1e-3); w/=w.sum(1,keepdims=True); b=(bp[i]*w[...,None]).sum(1); n=nz((bn[i]*w[...,None]).sum(1)); h=((p-b)*n).sum(1); k=(h<gap)&(dd[:,0]<.09); p[k]+=((gap-h)[:,None]*n)[k]
        p=p+(s.L@p-p)*.12; s.o=p-q; return p
