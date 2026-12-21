"""Build the 25 individually named pieces of evidence and render the journal.
Run in Blender against the clean base Temple.blend. See release notes.
"""
import bpy, json, os, sys, math, random, importlib
from mathutils import Vector
from pathlib import Path
from math import tau,pi,cos,sin
import numpy as np
here=Path(__file__).resolve().parent
base=here.parent
sys.path.insert(0,str(here))
from materials import materials
from meshkit import Geometry
from rooms import rooms
files=base/'game/assets'
work=base/'work'
sc=bpy.context.scene
O=bpy.data.objects
mats=bpy.data.materials
layout=json.loads((files/'layout.json').read_text())
data=json.loads((files/'finds.json').read_text())
sizes=[.91,.27,.48,.37,.41,.39,.23,.34,.32,.29,.33,.44,.23,.36,.29,.47,.39,.32,.52,.48,.44,.47,.19,.65,.56]
col=bpy.data.collections.new('VII   The twenty-five finds')
sc.collection.children.link(col)
def emit(name,v,f,m):
    mesh=bpy.data.meshes.new(name)
    obj=bpy.data.objects.new(name,mesh)
    col.objects.link(obj)
    mesh.from_pydata(v,[],f)
    mesh.update()
    lookup={n:i for i,n in enumerate(dict.fromkeys(m))}
    for k in lookup:mesh.materials.append(mats[k])
    indices=np.array([lookup[i] for i in m],dtype=np.int32)
    mesh.polygons.foreach_set('material_index',indices)
    n=np.empty(len(f)*3,dtype=np.float32)
    mesh.polygons.foreach_get('normal',n)
    axis=np.argmax(abs(n.reshape((-1,3))),axis=1)
    ids=np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get('vertex_index',ids)
    counts=np.array([len(q) for q in f])
    coords=v[ids]
    aa=np.repeat(axis,counts)
    scale=np.repeat([materials[key][4] for key in m],counts)*.32
    uv=np.zeros((len(ids),2),dtype=np.float32)
    uv[:,0]=np.where(aa==0,coords[:,1],coords[:,0])/scale
    uv[:,1]=np.where(aa==2,coords[:,1],coords[:,2])/scale
    layer=mesh.uv_layers.new(name='Metres')
    layer.data.foreach_set('uv',uv.ravel())
    mesh.validate(verbose=False,clean_customdata=False)
    mesh.update()
    return obj

def projection(cam,xyz):
    inv=np.array(cam.matrix_world.inverted())
    c=xyz.dot(inv[:3,:3].T)+inv[:3,3]
    return np.array([.5-c[:,0]/c[:,2]*cam.data.lens/36,.5+c[:,1]/c[:,2]*cam.data.lens/36*16/9]).T
def safe(x,y,r):
    for (a,b,z),(width,depth,height) in layout['boxes']:
        if z-height*.5>.8 or z+height*.5<.01:continue
        if math.hypot(max(0,abs(x-a)-.5*width),max(0,abs(y-b)-.5*depth))<r:return False
    return True
def place(index,entry,ob):
    idx=entry['pile']; x,y,z=layout['piles'][idx]
    room=layout['order'][idx//6]
    _,rot=rooms[room]
    cam=O[room]
    projected=projection(cam,np.array([[x,y,z+.2]]))[0]
    pts=np.array([q[:] for q in ob.bound_box])
    rad=min(.41,.46*max(ob.dimensions[:2]))
    yaw=rot+random.Random(entry['id']).uniform(-.23,.23)
    if entry['id']=='portrait':yaw=.14
    ob.rotation_euler.z=yaw
    pts=pts@np.array([[cos(yaw),sin(yaw),0],[-sin(yaw),cos(yaw),0],[0,0,1]])
    best=None
    for norm in [.72,.8,.9,.64]:
        for deg in range(0,360,10):
            t=rot+deg*pi/180
            u,v=x+norm*cos(t),y+norm*sin(t)
            if not safe(u,v,rad+.04):continue
            free=min(math.hypot(u-xx,v-yy) for j,(xx,yy,_) in enumerate(layout['piles']) if j!=idx)
            if free<.69+rad:continue
            loc=(u,v,z-.006)
            uv=projection(cam,pts+np.array(loc))
            lo,hi=uv.min(0),uv.max(0)
            center=(lo+hi)/2
            if lo.min()<.04 or hi.max()>.95:continue
            spread=abs(projected[0]-center[0])
            nearest=math.hypot(*(center-projected))
            weight=spread*2 -3.3*max(0,hi[1]-.8) - .23*abs(norm-(rad+.54)) + .028*min(free,2)-.05*abs(center[0]-.5)
            if projected[0]<.5 and center[0]>projected[0] or projected[0]>.5 and center[0]<projected[0]:weight+=.017
            if best is None or best[0]<weight:best=(weight,loc)
    assert best,entry['id']
    if entry["id"]=="portrait":best=(0,(-1.36,5.89,.013))
    ob.location=best[1]
    ob['title']=entry['name']
    ob['find_id']=entry['id']
    ob['gold']=entry['gold']
    ob['pile']=entry['pile']
    return best[1]
models={}
only=os.getenv('SELECT','').split()
for i,f in enumerate(data):
    key=f['id']
    if only and key not in only:continue
    g=Geometry(None)
    mod=importlib.import_module('curios_'+('a' if i<8 else 'b' if i<16 else 'c'))
    if hasattr(mod,'build'):mod.build(g,key)
    else:getattr(mod,key)(g)
    v=np.array(g.v,dtype=np.float64)
    lo,hi=v.min(0),v.max(0)
    origin=(lo+hi)/2
    origin[2]=lo[2]
    v=(v-origin)*sizes[i]/max(hi-lo)
    assert np.isfinite(v).all() and len(g.f)>0
    ob=emit('Find%02d'%i,v,g.f,g.m)
    loc=place(i,f,ob)
    print('BUILT',key,len(g.f),[round(u,2) for u in loc],flush=True)
    models[i]=ob
bpy.context.view_layer.update()
if os.getenv('SAVE'):
    assert len(models)==25
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'Temple.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(files/'temple.glb'),export_format='GLB',export_cameras=False,export_lights=False,export_animations=False,export_yup=True,export_image_format='AUTO',export_tangents=False)
if not os.getenv('CARDS'):sys.exit(0)
# Isolate for studio photography. Dark panels and low amber fill bring out the edges.
for o in sc.objects:o.hide_render=True
world=bpy.data.worlds.new('Studio')
sc.world=world
world.color=(.115,.126,.148)
sc.view_settings.exposure=-.36
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
sc.render.resolution_percentage=100
sc.render.film_transparent=True
sc.render.resolution_x=sc.render.resolution_y=int(os.getenv('WIDTH','480'))
sc.cycles.samples=int(os.getenv('SAMPLES','14'))
sc.cycles.max_bounces=4
sc.cycles.diffuse_bounces=2
sc.cycles.glossy_bounces=3
sc.cycles.use_denoising=False
sc.render.use_persistent_data=True
sc.cycles.use_adaptive_sampling=False
sc.cycles.sample_clamp_indirect=6
sc.cycles.sample_clamp_direct=40
def softbox(name,xyz,size,color,power):
    l=bpy.data.lights.new(name,'AREA')
    l.color=color;l.energy=power;l.size=size
    o=bpy.data.objects.new(name,l);col.objects.link(o)
    o.location=xyz
    o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
softbox('Soft white',(-2.15,-2.28,3.4),2.4,(1,.828,.656),302)
softbox('Silver',(2.47,-1.37,.91),1.9,(.57,.758,1),125)
softbox('Rim',(1.2,2.2,1.56),1.5,(1,.628,.314),285)
softbox('Strip',(-2.4,.87,.14),1.15,(.57,.75,1),88)
cam=bpy.data.objects.new('Table camera',bpy.data.cameras.new('Table camera'))
col.objects.link(cam)
cam.data.type='ORTHO'
sc.camera=cam
out=Path(os.environ['CARDS']).resolve()
out.mkdir(parents=True,exist_ok=True)
yaws=[7,-14,10,-18,-9,-14,15,3,-10,8,5,-20,-18,14,7,-13,-14,-20,15,10,17,0,-8,-9,12]
pitch=[21,32,21,31,47,43,38,27,45,18,20,21,39,32,41,46,23,52,37,48,42,22,36,55,17]
for i,ob in models.items():
    key=data[i]['id']
    ob.hide_render=False
    ob.rotation_euler.z=0
    ob.scale=(1/sizes[i],)*3
    ob.location.z=-ob.dimensions.z*.5
    ob.location.x=ob.location.y=0
    bpy.context.view_layer.update()
    points=np.empty(len(ob.data.vertices)*3,dtype=np.float32)
    ob.data.vertices.foreach_get('co',points)
    points=points.reshape((-1,3))/sizes[i]+np.array(ob.location)
    a=yaws[i]*pi/180
    b=pitch[i]*pi/180
    view=Vector((sin(a)*cos(b),-cos(a)*cos(b),sin(b)))
    look=(-view).to_track_quat('-Z','Y')
    R=np.array(look.to_matrix())
    pts=points@R
    lo,hi=pts.min(0),pts.max(0)
    center=(lo+hi)*.5
    cam.data.ortho_scale=max((hi-lo)[:2])*1.105
    cam.location=Vector(R@center)+view*4
    cam.rotation_euler=look.to_euler()
    sc.render.filepath=str(out/(key+'.png'))
    print('CARD',key,flush=True)
    bpy.ops.render.render(write_still=True)
    ob.hide_render=True
