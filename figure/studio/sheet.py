"""Packs drawn frames into the sheets the apps play: python sheet3.py <framesdir> <posedir> <outdir> [quality]"""
import sys,json,re,numpy as np; from pathlib import Path; from PIL import Image
fr,po,out=map(Path,sys.argv[1:4]); q=int(sys.argv[4]) if len(sys.argv)>4 else 70; out.mkdir(parents=True,exist_ok=True); COLS=6
for j in sorted(po.glob('*.json')):
    if j.stem=='index': continue
    H=json.load(open(j)); n=H['n']; F=[fr/f'{j.stem}_{i:02d}.png' for i in range(n)]
    if not all(f.exists() for f in F): print('missing',j.stem); continue
    A=[np.asarray(Image.open(f).convert('RGBA')).astype('f4')/255 for f in F]; s=A[0].shape[0]; w=int(s*.06); e=np.ones(s,'f4'); r=np.clip((np.arange(w)/w-.12)/.88,0,1); e[:w]=r; e[-w:]=r[::-1]; e=np.minimum.outer(e,e); L=[]
    for a in A:
        lum=a[...,:3].max(2); sh=np.clip(1-lum/.05,0,1)*(a[...,3]<.97); a[...,3]*=(1-.38*sh)*e; a[a[...,3]<.012]=0; L.append((a*255+.5).astype('u1'))
    G=np.zeros((s*-(-n//COLS),s*COLS,4),'u1')
    for i,a in enumerate(L): G[(i//COLS)*s:(i//COLS+1)*s,(i%COLS)*s:(i%COLS+1)*s]=a
    Image.fromarray(G).save(out/f'{j.stem}.webp',quality=q,method=6,alpha_quality=80); k=n//4 if H['loop'] else n-1 if H['move'] in('st','neck') else round(.72*(n-1)); Image.fromarray(L[k]).resize((192,192),Image.LANCZOS).save(out/f'{j.stem}s.webp',quality=82,method=6); json.dump({'loop':[H['cycle'],n]} if H['loop'] else {'slow':H['move'] in('st','neck','plank','vacuum','smr')},open(out/f'{j.stem}.json','w'))
