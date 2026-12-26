"""MakeHuman CC0 assets (ara3d-data packs): base body, proxies (clothes, hair, eyes), textures."""
import gzip,json,struct,numpy as np
from pathlib import Path
import os
A=Path(os.environ.get('ARA','')); MH=Path(os.environ.get('MH','')) # unpacked ara3d-data/assets and the MakeHuman base files: only needed to rebuild the character
def pack(f):
    b=open(A/f,'rb').read(); d=gzip.decompress(b) if b[:2]==b'\x1f\x8b' else b
    n=struct.unpack('<I',d[4:8])[0]; h=json.loads(d[8:8+n]); o=8+n
    T={'Uint32Array':'<u4','Float32Array':'<f4','Uint8Array':'u1','Uint16Array':'<u2','Int16Array':'<i2','Int32Array':'<i4','Int8Array':'i1'}
    return h['meta'],{a['name']:np.frombuffer(d,T[a['type']],a['length'],o+a['offset']).copy() for a in h['arrays']}
def fit(V,m,a):
    r=a['refs'].reshape(-1,3); w=a['weights'].reshape(-1,3); s=np.array([abs(V[p][k]-V[q][k])/d for k,(p,q,d) in enumerate(m['scale'])]) if m.get('scale') else np.ones(3)
    return (V[r]*w[...,None]).sum(1)+a['offsets'].reshape(-1,3)*s
def faces(a):
    fs=a['faceSizes']; st=np.r_[0,np.cumsum(fs)[:-1]]; return st,fs,a['faceVerts'],a['faceUVs'],a['uvs'].reshape(-1,2)
