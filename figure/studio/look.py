"""Blender helpers: meshes, materials, lights and render settings."""
import sys,time,json,numpy as np,bpy,re
from pathlib import Path
import mh
MH=mh.MH; TEX=Path(__file__).parent/'textures'
def morphed():
    V=np.array([[float(x) for x in l.split()[1:4]] for l in open(MH/'base.obj') if l.startswith('v ')])
    T=MH/'repo/makehuman/data/targets/macrodetails'
    def t(f,w):
        for l in open(f):
            if l[0]=='#' or not l.strip(): continue
            a=l.split(); V[int(a[0])]+=w*np.array([float(x) for x in a[1:4]])
    t(T/'universal-male-young-maxmuscle-averageweight.target',.85); t(T/'universal-male-young-averagemuscle-averageweight.target',.15)
    for e,w in(('african',.1),('asian',.15),('caucasian',.75)): t(T/f'{e}-male-young.target',w)
    t(T/'proportions/male-young-maxmuscle-averageweight-idealproportions.target',.7)
    return V
C=lambda P:np.stack([P[:,0],-P[:,2],P[:,1]],1)
def mesh(name,P,st,sz,fv,fu,uvs,mat,sub=1):
    m=bpy.data.meshes.new(name); m.vertices.add(len(P)); m.vertices.foreach_set('co',C(P).astype('f4').ravel()); m.loops.add(len(fv)); m.loops.foreach_set('vertex_index',fv.astype('i4')); m.polygons.add(len(st)); m.polygons.foreach_set('loop_start',st.astype('i4')); 
    u=m.uv_layers.new(name='uv'); m.update(); m.validate(); 
    if len(u.uv)==len(fu): u.uv.foreach_set('vector',uvs[fu].astype('f4').ravel())
    m.shade_smooth(); o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); m.materials.append(mat)
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    return o
def mat(name,img=None,normal=None,rough=.6,alpha=False,sss=0,color=None):
    M=bpy.data.materials.new(name); M.use_nodes=True; n=M.node_tree.nodes; L=M.node_tree.links; b=n['Principled BSDF']; b.inputs['Roughness'].default_value=rough
    if color: b.inputs['Base Color'].default_value=(*color,1)
    if img: t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(str(TEX/img)); L.new(t.outputs['Color'],b.inputs['Base Color']); 
    if img and alpha: L.new(t.outputs['Alpha'],b.inputs['Alpha'])
    if normal: t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(str(TEX/normal)); t.image.colorspace_settings.name='Non-Color'; k=n.new('ShaderNodeNormalMap'); L.new(t.outputs['Color'],k.inputs['Color']); L.new(k.outputs['Normal'],b.inputs['Normal'])
    if sss: b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(.01,.004,.002); b.inputs['Subsurface Scale'].default_value=1
    return M
def light(name,loc,size,power,col=(1,1,1),tgt=(0,0,1)):
    from mathutils import Vector
    l=bpy.data.lights.new(name,'AREA'); l.size=size; l.energy=power; l.color=col; o=bpy.data.objects.new(name,l); o.location=loc; o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.collection.objects.link(o); return o
def setup(size=512,spp=24,w=None):
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles; c.device='CPU'; c.samples=spp; c.use_denoising=True; c.denoiser='OPENIMAGEDENOISE'; c.max_bounces=4; c.diffuse_bounces=2; c.glossy_bounces=1; c.transparent_max_bounces=8; c.use_adaptive_sampling=True; c.adaptive_threshold=.04; c.caustics_reflective=c.caustics_refractive=False
    s.render.film_transparent=True; s.render.resolution_x=w or size; s.render.resolution_y=size; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; s.render.use_persistent_data=True
    W=bpy.data.worlds.new('w'); s.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.75,.85,.9,1); W.node_tree.nodes['Background'].inputs[1].default_value=.55
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
