"""Draws posed movements with Blender Cycles: python draw.py <posedir> <outdir> [ids] [--frames 0,12] [--size 512] [--spp 10]
   python draw.py <posedir> <tmpdir> --map <outdir>   draws the front and back muscle map"""
import sys,time,json,argparse,numpy as np,bpy
from pathlib import Path
from mathutils import Vector
import mh; from look import mat,light,setup,reset,C as BC
import pose3 as X; from scipy.spatial import cKDTree
ap=argparse.ArgumentParser(); ap.add_argument('poses'); ap.add_argument('out'); ap.add_argument('--ids'); ap.add_argument('--frames'); ap.add_argument('--size',type=int,default=512); ap.add_argument('--spp',type=int,default=10); ap.add_argument('--map'); ap.add_argument('--threads',type=int,default=0); a=ap.parse_args(); out=Path(a.out); out.mkdir(parents=True,exist_ok=True)
Z=X.Z; lin=lambda h:tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in(0,2,4))
CORAL,PEACH,ROSE,WINE=lin('ff3d1a'),lin('ff8a5c'),lin('ff6a4d'),lin('d02f1c')
def tint(M,kp=.92,ks=.62,glow=.35,helper=PEACH):
    """Lights up the working muscles through skin and fabric alike. On fabric the helpers are a darker red: peach there looks like bare skin."""
    n,L=M.node_tree.nodes,M.node_tree.links; b=n['Principled BSDF']; bc=b.inputs['Base Color']; src=bc.links[0].from_socket if bc.links else None
    def mix(src,at,col,k):
        t=n.new('ShaderNodeAttribute'); t.attribute_name=at; m=n.new('ShaderNodeMath'); m.operation='MULTIPLY'; m.inputs[1].default_value=k; L.new(t.outputs['Fac'],m.inputs[0]); x=n.new('ShaderNodeMix'); x.data_type='RGBA'; L.new(m.outputs[0],x.inputs[0])
        if src: L.new(src,x.inputs[6])
        else: x.inputs[6].default_value=bc.default_value
        x.inputs[7].default_value=(*col,1); return x.outputs[2],t
    s,_=mix(src,'sec',helper,ks); s,t=mix(s,'prim',CORAL,kp); L.new(s,bc); b.inputs['Emission Color'].default_value=(*CORAL,1); m=n.new('ShaderNodeMath'); m.operation='MULTIPLY'; m.inputs[1].default_value=glow; L.new(t.outputs['Fac'],m.inputs[0]); L.new(m.outputs[0],b.inputs['Emission Strength'])
def bump(M,scale,st,dist=.001,kind='ShaderNodeTexNoise'):
    n,L=M.node_tree.nodes,M.node_tree.links; b=n['Principled BSDF']; g=n.new('ShaderNodeAttribute'); g.attribute_name='rest'; t=n.new(kind); t.inputs['Scale'].default_value=scale; L.new(g.outputs['Vector'],t.inputs['Vector']); u=n.new('ShaderNodeBump'); u.inputs['Strength'].default_value=st; u.inputs['Distance'].default_value=dist; L.new(t.outputs[0],u.inputs['Height']); 
    if b.inputs['Normal'].links: L.new(b.inputs['Normal'].links[0].from_socket,u.inputs['Normal']); k=[x for x in n if x.type=='NORMAL_MAP'][0]; k.inputs['Strength'].default_value=1.6
    L.new(u.outputs['Normal'],b.inputs['Normal'])
def mul(M,c):
    n,L=M.node_tree.nodes,M.node_tree.links; b=n['Principled BSDF'].inputs['Base Color']; s=b.links[0].from_socket; x=n.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; L.new(s,x.inputs[6]); x.inputs[7].default_value=(*c,1); L.new(x.outputs[2],b)
def vcol(M,c,d):
    """Fabric colour with a crisp trim line wherever the attribute drops below zero."""
    n,L=M.node_tree.nodes,M.node_tree.links; t=n.new('ShaderNodeAttribute'); t.attribute_name='trim'; r=n.new('ShaderNodeMapRange'); r.inputs[1].default_value=-.0006; r.inputs[2].default_value=.0006; r.inputs[3].default_value=1; r.inputs[4].default_value=0; L.new(t.outputs['Fac'],r.inputs[0]); x=n.new('ShaderNodeMix'); x.data_type='RGBA'; L.new(r.outputs[0],x.inputs[0]); x.inputs[6].default_value=(*c,1); x.inputs[7].default_value=(*d,1); L.new(x.outputs[2],n['Principled BSDF'].inputs['Base Color'])
class Part:
    def __init__(s,name,Q,T,M,n,rest,masks=None,trim=None):
        m=bpy.data.meshes.new(name); m.vertices.add(n); m.vertices.foreach_set('co',BC(rest).astype('f4').ravel()); m.loops.add(Q.size); m.loops.foreach_set('vertex_index',Q.astype('i4').ravel()); m.polygons.add(len(Q)); m.polygons.foreach_set('loop_start',np.arange(len(Q),dtype='i4')*4); m.update(); u=m.uv_layers.new(name='uv'); u.uv.foreach_set('vector',np.asarray(T,'f4').ravel())
        r=m.attributes.new('rest','FLOAT_VECTOR','POINT'); r.data.foreach_set('vector',rest.astype('f4').ravel())
        for k in('prim','sec'): m.attributes.new(k,'FLOAT','POINT')
        if trim is not None: m.attributes.new('trim','FLOAT','POINT').data.foreach_set('value',trim.astype('f4'))
        m.shade_smooth(); m.materials.append(M); s.m=m; s.masks=masks; o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); s.n=n
    def set(s,P): s.m.vertices.foreach_set('co',BC(P).astype('f4').ravel()); s.m.update()
    def paint(s,prim,sec):
        for k,l in(('prim',prim),('sec',sec)): w=np.zeros(s.n,'f4') if s.masks is None or not l else s.masks[:,l].max(1); s.m.attributes[k].data.foreach_set('value',w)
reset(); setup(a.size,a.spp); sc=bpy.context.scene; cy=sc.cycles; cy.denoising_prefilter='FAST'; cy.denoising_quality='BALANCED'; cy.max_bounces=3; cy.diffuse_bounces=1; sc.view_settings.look='AgX - High Contrast'; sc.view_settings.exposure=0; sc.world.node_tree.nodes['Background'].inputs[1].default_value=.32
if a.threads: sc.render.threads_mode='FIXED'; sc.render.threads=a.threads
skin=mat('skin','skin_young_caucasian_male.jpg',rough=.48,sss=.08); mul(skin,(.75,.60,.50)); bump(skin,420,.12,.0006); tint(skin,.86,.55,.18)
cot=mat('shirt',normal='outfit_male_casualsuit06_normal.jpg',rough=.86); vcol(cot,lin('b9c2c5'),lin('1d6670')); bump(cot,900,.25,.0005); tint(cot,1,.5,.42,ROSE); cot.node_tree.nodes['Principled BSDF'].inputs['Sheen Weight'].default_value=.25
sh=mat('shorts',normal='outfit_male_casualsuit06_normal.jpg',rough=.72); vcol(sh,lin('163f47'),lin('8fb5b8')); bump(sh,700,.2,.0005); tint(sh,.95,.5,.35,WINE); sh.node_tree.nodes['Principled BSDF'].inputs['Sheen Weight'].default_value=.2
shoe=mat('shoe','outfit_shoes06.jpg',rough=.55); hair=mat('hair','hair_short04.png',rough=.8,alpha=True); eye=mat('eye','eyes_brown.png',rough=.12,alpha=True); brow=mat('brow','eyebrows_eyebrow001.png',rough=.8,alpha=True); lash=mat('lash','eyelashes_eyelashes01.png',rough=.8,alpha=True)
P2,P3=Z['shirt_P2'],Z['shorts_P2']; VIS=P3[Z['shorts_Q2'],1].max(1)<.972; c1=np.minimum(Z['shirt_neck']-.0165,Z['shirt_cuff']-.0115); c2=np.maximum(np.abs(P3[:,2])-.012,.13-np.abs(P3[:,0]))
parts={'body':Part('body',Z['body_Q'],Z['body_T'],skin,len(Z['body_P']),Z['body_P'],Z['body_M']),'shirt':Part('shirt',Z['shirt_Q2'],Z['shirt_T2'],cot,len(P2),P2,Z['shirt_M'],c1),'shorts':Part('shorts',Z['shorts_Q2'][VIS],Z['shorts_T2'][VIS],sh,len(P3),P3,Z['shorts_M'],c2)}
RIG={'shoes':shoe,'hair':hair,'eyes':eye,'brows':brow,'lashes':lash}
for k,M in RIG.items(): parts[k]=Part(k,Z[k+'_Q'],Z[k+'_T'],M,len(Z[k+'_P']),Z[k+'_P'])
bpy.ops.mesh.primitive_plane_add(size=30); fl=bpy.context.object; fl.is_shadow_catcher=True
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.angle=np.radians(20); cam.data.clip_end=200
K=light('key',(0,0,4),1.6,1,(1,.95,.88)); R_=light('rim',(0,0,4),1.4,1,(.80,.92,1)); F_=light('fill',(0,0,2),3,1,(.95,.97,1))
def aim(l,p,t,e): l.location=p; l.rotation_euler=(Vector(t)-Vector(p)).to_track_quat('-Z','Y').to_euler(); l.data.energy=e
b3=lambda p:np.array([p[0],-p[2],p[1]]); PM={}; props=[]
def pmat(k):
    if k not in PM:
        c,r,m,o=k.split('|'); M=mat(k,rough=float(r),color=lin(c)); b=M.node_tree.nodes['Principled BSDF']; b.inputs['Metallic'].default_value=float(m) if float(m)<.5 else .95; 
        if float(o)<1: b.inputs['Transmission Weight'].default_value=.75; b.inputs['IOR'].default_value=1.03; b.inputs['Roughness'].default_value=.05
        PM[k]=M
    return PM[k]
def draw(q,only=None):
    H=json.load(open(Path(a.poses)/f'{q}.json')); buf=open(Path(a.poses)/f'{q}.bin','rb').read(); arr=lambda o,n:np.frombuffer(buf,'<f4',n,o)
    mk=X.mk; I=lambda l:[mk.index(z) for z in(l if 'full_body' not in l else ['chest','upper_back','quadriceps','hamstrings','shoulders','abdominals','glutes']) if z in mk]
    for p in parts.values(): p.paint(I([only] if only else H['prim']),I(H['sec']))
    cam.location=b3(H['cam']); cam.rotation_euler=(Vector(b3(H['look']))-cam.location).to_track_quat('-Z','Y').to_euler(); L=b3(H['look']); az=H['az']; D=np.linalg.norm(b3(H['cam'])-L)/5.5
    def at(da,dist,h): t=az+da; return L*[1,1,0]+np.array([np.sin(t)*dist,-np.cos(t)*dist,h])
    aim(K,at(-1.0,3.2*D,3.2*D),L,250*D*D); aim(R_,at(2.75,3.2*D,2.9*D),L,420*D*D); aim(F_,at(.9,4*D,1.6*D),L,45*D*D)
    fr=[int(z) for z in a.frames.split(',')] if a.frames else range(H['n']); cl=[X.Cloth('shorts',24,.006,(),.7,.04),X.Cloth('shirt',30,.0055,(('thi','pelvis'),))]; tm=[0,0]; low=Z['shorts_P'][:,1]<.965
    if H['loop'] and not a.frames: pre=range(H['n']-4,H['n'])
    else: pre=[]
    for i in[*pre,*fr]:
        t0=time.time(); f=H['frames'][i]; R,T=X.bones(arr(*f['b']).reshape(-1,7).astype(float),f['hand']); cg=X.body(R,T); nc=X.normals(cg,X.GF); tr=cKDTree(cg); sp_=cl[0].pose(R,T,[(tr,cg,nc,.006)]); sn=X.normals(sp_,cl[0].Q); ss=cl[1].pose(R,T,[(tr,cg,nc,.0055),(cKDTree(sp_[low]),sp_[low],sn[low],.006)])
        if i in pre and tm[1]==0 and not a.frames and len(pre) and cl[0].o is not None and i!=fr[0]: 
            if not hasattr(cl[0],'go'): 
                if i==pre[-1]: cl[0].go=1
                continue
        parts['body'].set(X.skin(cg)); parts['shorts'].set(cl[0].A@sp_); parts['shirt'].set(cl[1].A@ss)
        for k in RIG: parts[k].set(X.lbs(Z[k+'_P'].astype(float),Z[k+'_bi'],Z[k+'_bw'],R,T))
        for o in props: m=o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(m)
        props.clear()
        for k,o,n in f['props']:
            P=arr(o,n).reshape(-1,3); m=bpy.data.meshes.new('p'); U,inv=np.unique(np.round(P,5),axis=0,return_inverse=True); inv=inv.ravel(); m.vertices.add(len(U)); m.vertices.foreach_set('co',BC(U).astype('f4').ravel()); m.loops.add(len(inv)); m.loops.foreach_set('vertex_index',inv.astype('i4')); m.polygons.add(len(inv)//3); m.polygons.foreach_set('loop_start',np.arange(len(inv)//3,dtype='i4')*3); m.update(); m.validate(); m.materials.append(pmat(k)); m.shade_smooth(); m.set_sharp_from_angle(angle=.7); ob=bpy.data.objects.new('p',m); sc.collection.objects.link(ob); ob.visible_shadow=not k.endswith('|0.45'); props.append(ob)
        t1=time.time(); sc.render.filepath=str(out/f'{q}_{i:02d}.png'); bpy.ops.render.render(write_still=True); tm[0]+=t1-t0; tm[1]+=time.time()-t1
    print(q,H['name'],'solve %.2f draw %.2f s/frame'%(tm[0]/len(fr),tm[1]/len(fr)),flush=True)
def bodymap(folder):
    """Front and back of the same person, and one transparent layer per muscle."""
    from PIL import Image; a.frames='0'
    f=Path(folder); f.mkdir(parents=True,exist_ok=True); W,H=330,640; box={}
    def shot(m):
        g=np.zeros((H,W*2,4),'f4')
        for k,v in enumerate(('map0','map180')):
            draw(v,m)
            im=np.asarray(Image.open(out/f'{v}_00.png').convert('RGBA'))
            if v not in box: y,x=np.where(im[...,3]>40); box[v]=(x.min(),y.min(),x.max(),y.max())
            x0,y0,x1,y1=box[v]; s=(H-14)/(y1-y0); cx=(x0+x1)/2; g[:,k*W:(k+1)*W]=np.asarray(Image.fromarray(im).transform((W,H),Image.AFFINE,(1/s,0,cx-W/2/s,0,1/s,y0-7/s),Image.BICUBIC,fillcolor=(0,0,0,0)),'f4')
        return g
    fl.hide_render=True; b=shot(None); Image.fromarray(b.clip(0,255).astype('u1')).save(f/'base.webp',quality=88,method=6)
    for m in(a.ids.split(',') if a.ids else X.mk):
        c=shot(m); k=np.abs(c[...,:3]-b[...,:3]).sum(2)/170; k=np.where(k<.07,0,k).clip(0,1); c[...,3]*=k; print(m,int((k>.3).sum())); Image.fromarray(c.clip(0,255).astype('u1')).save(f/f'{m}.webp',quality=84,method=6)
if a.map: bodymap(a.map)
else:
    for q in(a.ids.split(',') if a.ids else sorted(p.stem for p in Path(a.poses).glob('*.bin'))): draw(q)
