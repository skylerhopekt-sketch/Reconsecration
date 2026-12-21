"""Run with blender -b --factory-startup -t 8 -P source/build.py."""
import bpy, sys, os, json, math, random
from pathlib import Path
from mathutils import Vector
import numpy as np
here=Path(__file__).resolve().parent
base=here.parent
sys.path.insert(0,str(here))
from meshkit import Geometry
from materials import materials
import galleries,cathedral,debris
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.render.resolution_x=1600
scene.render.resolution_y=900
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.cycles.use_denoising=False
scene.cycles.samples=20
scene.cycles.max_bounces=4
scene.cycles.diffuse_bounces=2
scene.cycles.glossy_bounces=2
scene.cycles.sample_clamp_indirect=3
scene.cycles.sample_clamp_direct=12
scene.cycles.use_light_tree=True
scene.world=bpy.data.worlds.new('December')
scene.world.color=(.013,.017,.026)
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.view_settings.exposure=-.54
bpy.context.preferences.filepaths.save_version=0
mats={}
def tex(name,tree,loc,raw=False):
    i=bpy.data.images.load(str(here/'maps'/name),check_existing=True)
    if raw:i.colorspace_settings.name='Non-Color'
    n=tree.nodes.new('ShaderNodeTexImage');n.location=loc;n.image=i
    return n.outputs['Color']
for key,(color,r,m,k,scale,*em) in materials.items():
    mat=bpy.data.materials.new(key)
    mats[key]=mat
    mat.use_nodes=True
    mat.use_backface_culling=False
    tree=mat.node_tree
    bs=tree.nodes.get('Principled BSDF')
    c=tuple((b/255)**2.2 for b in bytes.fromhex(color))+(1.,)
    mat.diffuse_color=c
    bs.inputs['Base Color'].default_value=c
    bs.inputs['Metallic'].default_value=m
    bs.inputs['Roughness'].default_value=r
    if k:
        bc=tex(key+'.jpg', tree,(-710,369))
        tree.links.new(bc,bs.inputs['Base Color'])
        n=tree.nodes.new('ShaderNodeNormalMap')
        n.location=(-418,-101)
        n.inputs['Strength'].default_value=.64
        tree.links.new(tex(k+'_n.png',tree,(-830,-109),True),n.inputs['Color'])
        tree.links.new(n.outputs['Normal'],bs.inputs['Normal'])
    if em:
        if k:tree.links.new(bc,bs.inputs['Emission Color'])
        else:bs.inputs['Emission Color'].default_value=c
        bs.inputs['Emission Strength'].default_value=em[0]
        mat.cycles.emission_sampling='NONE'
def collection(name):
    c=bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c
col=collection('I   Cathedral')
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
    coords=np.array(v,dtype=np.float32)[ids]
    aa=np.repeat(axis,counts)
    scale=np.repeat([materials[key][4] for key in m],counts)
    uv=np.zeros((len(ids),2),dtype=np.float32)
    uv[:,0]=np.where(aa==0,coords[:,1],coords[:,0])/scale
    uv[:,1]=np.where(aa==2,coords[:,1],coords[:,2])/scale
    layer=mesh.uv_layers.new(name='Metres')
    layer.data.foreach_set('uv',uv.ravel())
    mesh.validate(verbose=False,clean_customdata=False)
    mesh.update()
    print(name, len(v),len(f),flush=True)
g=Geometry(emit)
cathedral.build(g)
g.group('Traces')
if (here/'traces.py').exists():
    import traces
    traces.build(g)
g.group('Wings')
col=collection('II   Temple rooms')
galleries.build(g)
import additions,west_decor,east_decor
g.group('Annexes')
col=collection('II A   New chambers')
additions.build(g)
g.group('Joinery')
col=collection('II B   Instruments and furnishings')
west_decor.build(g)
east_decor.build(g)
g.group('South front')
col=collection('II C   Courtyard and burial ground')
import facade, court, graves, winter
facade.build(g)
g.group('Courtyard')
court.build(g)
g.group('Churchyard')
graves.build(g)
g.group('Winter landscape')
winter.build(g)
g.group('Bedroll')
col=collection('III   Signs of habitation')
debris.traces(g)
g.group('Nest')
camp=bpy.data.objects['Bedroll']
camp.location=(-3.44,7.59,.018); camp.rotation_euler.z=.19
if hasattr(debris,'nest'):
    debris.nest(g)
    g.group('Wires')
    b=bpy.data.objects['Nest']
    b.location=(6.94,11.48,.023)
    for pos in [(-6.889,21.6,.02),(3.57,8.21,.515),(-21.77,16.05,.04)]:
        alt=b.copy();col.objects.link(alt);alt.location=pos
        alt.rotation_euler.z=random.Random(str(pos)).uniform(0,6.28)
col=collection('IV   Salvage')
from rooms import rooms,views as new_views
order=[r['id'] for r in json.loads((base/'game/assets/temple.json').read_text())['rooms'][:len(rooms)]]
assert list(rooms)==order
placements=[rooms[room][0] for room in order]
g.data['order']=order
g.data['piles']=[]
for i in range(6*len(order)):
    name='Pile%02d'%i
    if i<6:
        g.group(name)
        debris.pile(g,i)
        g.group('Next')
        obj=bpy.data.objects[name]
    else:
        obj=bpy.data.objects['Pile%02d'%(i%6)].copy()
        col.objects.link(obj);obj.name=name
    x,y=placements[i//6][i%6]
    obj.location=(x,y,.019 if abs(x)<8 else .038)
    room=order[i//6]
    orig={'nave':0,'hall':1,'west':2,'east':3,'choir':4}.get(room,i//6+6)
    obj.rotation_euler.z=rooms[room][1]+.31*math.sin((orig*6+i%6)*1.9)
    g.data['piles'].append([x,y,obj.location.z])
def sunbeam(name,xyz,aim,amount,size,color):
    lamp=bpy.data.lights.new(name,'AREA')
    lamp.energy=amount;lamp.shape='DISK';lamp.size=size;lamp.color=color
    ob=bpy.data.objects.new(name,lamp);col.objects.link(ob)
    ob.location=xyz;ob.rotation_euler=(Vector(aim)-ob.location).to_track_quat('-Z','Y').to_euler()
    return ob
import scatter
for i,(x,y,_) in enumerate(g.data['piles']):
    scatter.litter(g,i,x,y,order[i//6])
col=collection('V   Practical lighting')
for name,p,c,power,r,dist in g.data['lights']:
    light=bpy.data.lights.new(name,'POINT')
    light.color=c;light.energy=power*(1.6 if abs(p[0])>8 else 1);light.shadow_soft_size=r
    ob=bpy.data.objects.new(name,light); col.objects.link(ob);ob.location=p
sunbeam('Moonlight',(-4.415,6.95,10.197),(1,4.85,0),948,2.2,(.44,.634,1))
sunbeam('Moonlight II',(4.392,22.54,9.654),(-1,24,0),1281,2,(.42,.62,1))
sunbeam('Rose',(0,29,10),(0,21,0),825,4,(.5,.66,1))
sunbeam('Broken window',(-25.9,21.15,3.81),(-23.4,16.1,0),362,1.4,(.53,.696,1))
sunbeam('East window',(25.84,13.89,3.66),(23.41,18.14,0),276,1.36,(.53,.672,1))
sunbeam('Cold nave',(-7.47,17.55,2.93),(-13.15,17.47,0),183,1.56,(.461,.687,1))
# A cold winter sky and raking moonlight over the open grounds.
scene.world.use_nodes=True
tree=scene.world.node_tree
sky=tree.nodes['Background']
gradient=tree.nodes.new('ShaderNodeValToRGB')
ramp=gradient.color_ramp
ramp.elements[0].color=(.038,.067,.127,1)
ramp.elements[1].color=(.196,.277,.43,1)
coords=tree.nodes.new('ShaderNodeTexCoord')
split=tree.nodes.new('ShaderNodeSeparateXYZ')
mapping=tree.nodes.new('ShaderNodeMapRange')
mapping.inputs['From Min'].default_value=-.53
mapping.inputs['From Max'].default_value=.025
tree.links.new(coords.outputs['Generated'],split.inputs[0])
tree.links.new(split.outputs['Z'],mapping.inputs[0])
tree.links.new(mapping.outputs[0],gradient.inputs[0])
tree.links.new(gradient.outputs[0],sky.inputs[0])
sky.inputs['Strength'].default_value=.82
sunbeam('December sky',(-7,-20,16),(0,-21,0),5400,23,(.49,.655,1))
sunbeam('Winter sun',(25,-50,19),(0,-24,0),14900,9,(.66,.785,1))
sunbeam('West light',(-25,-43,11),(-14,-32,0),4000,9,(.49,.64,1))
views={
 'court':((0,-1.82,2.19),(0,-10.45,.64),19.5),
 'graves':((0,-19.25,2.26),(0,-29,.52),19.8),
 'westgraves':((-17,-19.47,2.04),(-16.64,-28,.67),20.6),
 'eastgraves':((17,-19.32,2.23),(16.55,-28,.59),20.3),
 'gates':((0,-16.4,1.66),(0,0,7.05),15.3),
 'nave':((.08,0.55,2.13),(0,16,.25),16.2),
 'hall':((-7.75,17.56,1.78),(-15.63,17.41,.01),16.2),
 'west':((-19.35,17.52,1.953),(-24.5,17.5,.53),16.74),
 'east':((19.35,17.52,1.953),(24.5,17.5,.53),16.74),
 'choir':((0,19.1,2.631),(0,25.68,.616),14.5),
 'nave_entrance':((-.09,2.073,1.562),(0,19.3,4.7),18),
 'nest':((5.886,10.747,.724),(6.95,11.47,.088),38),
 'threshold':((-6.27,16.95,1.5),(-12.13,17.82,1.63),22),
 'circle':((3.96,21.79,2.533),(0,24.811,.632),21),
 'camp':((-1.97,6.447,1.497),(-3.54,7.533,.233),24)
}
views.update(new_views)
col=collection('VI   Camera positions')
for name,(pos,aim,lens) in views.items():
    cam=bpy.data.cameras.new(name)
    cam.lens=lens
    ob=bpy.data.objects.new(name,cam)
    col.objects.link(ob)
    ob.location=pos
    ob.rotation_euler=(Vector(aim)-ob.location).to_track_quat('-Z','Y').to_euler()
scene.camera=bpy.data.objects['nave_entrance']
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.overlay.show_overlays=False
            area.spaces.active.shading.color_type='MATERIAL'
path=base/'game'/'assets'
g.collision((0,-6,-.25),(64,80,.5))
(path/'layout.json').write_text(json.dumps(g.data,indent=1))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Temple.blend'),compress=True)
if not os.environ.get('DRAFT'):
    bpy.ops.export_scene.gltf(filepath=str(path/'temple.glb'),export_format='GLB',export_cameras=False,export_lights=False,export_animations=False,export_yup=True,export_image_format='AUTO',export_tangents=False)
