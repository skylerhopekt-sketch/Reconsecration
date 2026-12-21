"""Warden | The First Vigil. Run blender -b -t 8 -P warden.py
Modelled in metres with the visor on -Y. The glTF export faces +Z, with +Y up.
Source maps are loaded from the temple project or a sibling packed Warden.blend.
"""
import bpy,sys,os
from pathlib import Path
from mathutils import Vector
import numpy as np
from random import Random
import math
from math import sin,cos,tau,pi,sqrt
class Geometry:
    def __init__(self,emit):
        self.emit=emit
        self.data={'boxes':[],'lights':[]}
        self.name='Masonry'
        self.v=[]; self.f=[]; self.m=[]; self.idx={}
    def group(self,name):
        if self.f: self.emit(self.name,self.v,self.f,self.m)
        self.v=[]; self.f=[]; self.m=[]; self.idx={}; self.name=name
    def face(self,mat,points):
        face=[]
        for p in points:
            p=tuple(p)
            i=self.idx.get(p)
            if i is None:
                i=len(self.v)
                self.idx[p]=i
                self.v.append(p)
            if i not in face:face.append(i)
        if len(face)>=3:
            self.f.append(face); self.m.append(mat)
    def collision(self,pos,size):
        self.data['boxes'].append([pos,size])
    def light(self,name,pos,color,watts,radius,range):
        self.data['lights'].append([name,pos,color,watts,radius,range])
    def box(self,mat,pos,size,bevel=0,rot=0):
        x,y,z=pos
        a,b,c=[abs(v)*.5 for v in size]
        u=cos(rot); v=sin(rot)
        d=min(bevel,min(a,b,c)*.91)
        def P(i,j,k):
            return (x+u*i-v*j,y+v*i+u*j,z+k)
        if d<=.00001:
            ring=[(-a,-b),(a,-b),(a,b),(-a,b)]
            lo=[P(i,j,-c) for i,j in ring]; hi=[P(i,j,c) for i,j in ring]
            self.face(mat,lo[::-1]); self.face(mat,hi)
            self.bridge(mat,lo,hi)
        else:
            q=[(-1,-1),(1,-1),(1,1),(-1,1)]
            ring=[(-a,-b+d),(-a+d,-b),(a-d,-b),(a,-b+d),(a,b-d),(a-d,b),(-a+d,b),(-a,b-d)]
            levels=[]
            for s in [-1,1]:
                mid=[P(i,j,s*(c-d)) for i,j in ring]; levels.append(mid)
                top=[P(i*(a-d),j*(b-d),s*c) for i,j in q]
                self.face(mat,top[::s])
                for i in range(4):
                    self.face(mat,[mid[2*i],mid[2*i+1],top[i]][::s])
                    self.face(mat,[mid[2*i-1],mid[2*i],top[i],top[i-1]][::s])
            self.bridge(mat,*levels)
    def bridge(self,mat,a,b):
        for i in range(len(a)):
            self.face(mat,[a[i-1],a[i],b[i],b[i-1]])
    def cyl(self,mat,pos,radius,depth,n=16,r2=None):
        x,y,z=pos
        if r2 is None: r2=radius
        ring=[(cos(i*tau/n),sin(i*tau/n)) for i in range(n)]
        a=[(x+radius*i,y+radius*j,z-depth/2) for i,j in ring]
        b=[(x+r2*i,y+r2*j,z+depth/2) for i,j in ring]
        self.face(mat,a[::-1]); self.face(mat,b)
        self.bridge(mat,a,b)
    def rod(self,mat,a,b,radius,n=10):
        x,y,z=[q-p for p,q in zip(a,b)]
        l=sqrt(x*x+y*y+z*z)
        if l<1e-7:return
        x/=l;y/=l;z/=l
        h=sqrt(x*x+y*y)
        i,j=(-y/h,x/h) if h>1e-7 else (1,0)
        p,q,r=-z*j,z*i,x*j-y*i
        uv=[(radius*cos(tau*t/n),radius*sin(tau*t/n)) for t in range(n)]
        def ring(ax,ay,az):return [(ax+u*i+v*p,ay+u*j+v*q,az+v*r) for u,v in uv]
        low,high=ring(*a),ring(*b)
        self.face(mat,low[::-1]); self.face(mat,high); self.bridge(mat,low,high)
    def ball(self,mat,pos,radii,n=12):
        x,y,z=pos
        a,b,c=radii
        lat=max(3,n//2)
        prev=None
        for t in range(lat+1):
            phi=t*pi/lat-pi/2
            r=cos(phi) if 0<t<lat else 0.
            row=[(x+a*r*cos(u*tau/n),y+b*r*sin(u*tau/n),z+c*sin(phi)) for u in range(n)]
            if prev:self.bridge(mat,prev,row)
            prev=row
    def torus(self,mat,pos,major_radius,minor_radius,n=36):
        x,y,z=pos
        rings=[]
        for k in range(6):
            r=major_radius+minor_radius*cos(k*tau/6)
            rings.append([(x+r*cos(tau*i/n),y+r*sin(tau*i/n),z+minor_radius*sin(k*tau/6)) for i in range(n)])
        for i in range(6):self.bridge(mat,rings[i-1],rings[i])

root = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.samples=int(os.getenv('WARDEN_SAMPLES','76'))
scene.cycles.use_denoising=False
scene.cycles.max_bounces=5
scene.cycles.sample_clamp_indirect=5
scene.render.resolution_x=scene.render.resolution_y=600
scene.render.resolution_percentage=100
scene.render.film_transparent=False
scene.render.image_settings.file_format='PNG'
scene.view_settings.look='AgX - Medium High Contrast'
scene.world=bpy.data.worlds.new('Vespers')
scene.world.color=(.08,.114,.16)
model=bpy.data.collections.new('Warden  |  Salvage drone')
studio=bpy.data.collections.new('Studio  |  Preview only')
scene.collection.children.link(model)
scene.collection.children.link(studio)
maps=next((p for p in (root/'maps',root/'source/maps',root.parent/'source/maps',
                       root.parent.parent/'source/maps',root.parent.parent/'work/build/source/maps')
           if (p/'steel.jpg').exists()),None)
if maps is None and (root/'Warden.blend').exists():
    with bpy.data.libraries.load(str(root/'Warden.blend')) as (source,loaded):
        loaded.images=[k for k in source.images if k.endswith('.jpg') or k.endswith('.png')]
def texture(tree,name,raw=False):
    image=bpy.data.images.get(name)
    if not image and maps:
        image=bpy.data.images.load(str(maps/name),check_existing=True)
    if image is None:return None
    if raw:image.colorspace_settings.name='Non-Color'
    n=tree.nodes.new('ShaderNodeTexImage'); n.image=image
    n.location=(-784,-60 if raw else 329)
    return n.outputs[0]
mats={}
def material(name,hexcode,roughness,metallic,img=None,em=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.use_backface_culling=False
    col=tuple((b/255)**2.2 for b in bytes.fromhex(hexcode))+(1.,)
    m.diffuse_color=col
    tree=m.node_tree
    bs=tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=col
    bs.inputs['Roughness'].default_value=roughness
    bs.inputs['Metallic'].default_value=metallic
    if img:
        output=texture(tree,img+'.jpg')
        normal=texture(tree,'metal_n.png',True)
        if output is not None: tree.links.new(output,bs.inputs['Base Color'])
        if normal is not None:
            bump=tree.nodes.new('ShaderNodeNormalMap');bump.location=(-384,-111)
            bump.inputs['Strength'].default_value=.48
            tree.links.new(normal,bump.inputs['Color'])
            tree.links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    if em:
        bs.inputs['Emission Color'].default_value=col
        bs.inputs['Emission Strength'].default_value=em
    mats[name]=m
material('steel','97a1a8',.385,.67,'steel')
material('iron','444246',.42,.74,'iron')
material('gold','cea75c',.318,.69,'gold')
material('bronze','78502c',.378,.731,'bronze')
material('brass','b78b4b',.391,.67,'brass')
material('ivory','d8c899',.485,.218,'ivory')
material('red','891825',.446,.27,'red')
material('rubber','181d21',.63,.21)
material('char','080b0d',.744,.1)
material('rust','5b2e1c',.68,.21)
material('nickel','c7c8c1',.25,.809)
material('gilt','dfb568',.31,.681)
material('warm','ff952d',.35,.2,em=4.2)
material('core','ffd386',.26,.18,em=8.5)
material('ember','ff6b19',.46,.21,em=1.32)
material('floor','15202b',.834,.073)
def emit(name,v,f,m):
    mesh=bpy.data.meshes.new(name)
    ob=bpy.data.objects.new(name,mesh)
    model.objects.link(ob)
    mesh.from_pydata(v,[],f)
    ids={k:i for i,k in enumerate(dict.fromkeys(m))}
    for k in ids: mesh.materials.append(mats[k])
    mesh.polygons.foreach_set('material_index',np.array([ids[key] for key in m],dtype=np.int32))
    mesh.validate(clean_customdata=False)
    mesh.update()
    norms=np.empty(len(mesh.polygons)*3,dtype=np.float32)
    mesh.polygons.foreach_get('normal',norms)
    count=np.array([len(p.loop_indices) for p in mesh.polygons])
    axis=np.repeat(np.argmax(abs(norms.reshape(-1,3)),1),count)
    indices=np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get('vertex_index',indices)
    c=np.array(v)[indices]
    uv=np.c_[np.where(axis==0,c[:,1],c[:,0]),np.where(axis==2,c[:,1],c[:,2])]/.442
    mesh.uv_layers.new(name='Forge').data.foreach_set('uv',uv.astype(np.float32).ravel())
    mesh.update()
    print(name,len(mesh.polygons))
g=Geometry(emit)
rnd=Random(1215)
def pos(a,r,z,x=0,y=0,ry=None):
    return x+r*sin(a),y-(r if ry is None else ry)*cos(a),z
def shell(profile,x=0,y=0,n=48):
    last=None
    for row in profile:
        m,z,r,*d=row
        ring=[pos(tau*i/n,r,z,x,y,d[0] if d else r) for i in range(n)]
        if last:g.bridge(m,last,ring)
        else:g.face(m,ring[::-1])
        last=ring
    g.face(profile[-1][0],last)
def arc(m,base,x,y,a0,a1,n=18):
    # A bent strip of sheet metal with inside and outside faces.
    last=None
    for j in range(n+1):
        a=a0+(a1-a0)*j/n
        row=[pos(a,r,z,x,y,d) for z,r,d in base]
        if last:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face(m,row)
def band(m,x,y,r,d,z,bottom,h,dr,start,end,n=24):
    last=None
    for i in range(n+1):
        a=start+(end-start)*i/n
        zs=z+bottom*(abs(a)/max(abs(start),abs(end)))**1.76
        row=[pos(a,rr,zz,x,y,dd) for rr,dd,zz in
            [(r,d,zs),(r+dr,d+dr,zs),(r+dr,d+dr,zs+h),(r,d,zs+h)]][::-1]
        if last:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face(m,last)
def line(m,pts,r,n=6):
    for p,q in zip(pts,pts[1:]):g.rod(m,p,q,r,n)
def bolt(p,r=.012,m='gold'):
    g.ball(m,p,(r,r,r),8)
def crest(x,y,z,s,material='red'):
    # Flared cross with a longer lower arm.
    p=[(-.12,.138),(-.21,.533),(.21,.533),(.12,.138),(.47,.224),(.47,-.209),
       (.12,-.109),(.206,-.62),(-.206,-.62),(-.12,-.109),(-.47,-.209),(-.47,.224)]
    a=[(x+s*X,y,z+s*Z) for X,Z in p[::-1]]
    b=[(X,Y-.007,Z) for X,Y,Z in a]
    g.face(material,b);g.face(material,a[::-1]);g.bridge(material,a,b)

def helm():
    g.group('01  |  Great helm')
    shell([('iron',-.194,.276,.25),('brass',-.17,.31,.301),('iron',-.14,.315,.313),
           ('steel',.061,.365,.355),('steel',.177,.368,.357),('iron',.194,.366,.351),
           ('char',.245,.364,.354),('steel',.289,.362,.353),('steel',.486,.34,.333),
           ('steel',.539,.32,.321),('iron',.551,.319,.318),('brass',.574,.304,.302),
           ('steel',.591,.29,.289),('steel',.608,.205,.205),('steel',.614,.121,.121)],y=.036,n=64)
    # Rolled rims of the kettle and the banded crown.
    for z,r,t,m in [(.59,.294,.008,'gold'),(.542,.321,.012,'brass'),(.518,.333,.006,'iron'),
                    (.508,.334,.004,'brass'),(-.141,.317,.008,'iron'),(-.168,.309,.008,'brass')]:
        g.torus(m,(0,.036,z),r,t,56)
    for j in range(26):
        a=tau*(j+.5)/26
        bolt(pos(a,.336,.49,y=.036,ry=.332),.011)
        bolt(pos(a,.323,-.108,y=.036,ry=.322),.009,'brass')
    for a in (0,pi/2,pi,pi*1.5):
        pts=[pos(a,r,z,y=.036) for r,z in [(.04,.613),(.201,.605),(.284,.591),(.32,.554)]]
        line('brass',pts,.011,6)
    g.cyl('iron',(0,.036,.614),.071,.015,24)
    g.cyl('gold',(0,.036,.624),.048,.009,16)
    g.cyl('steel',(0,.036,.629),.03,.007,8)
    # Sunken eye with a glowing filament, flanked by black sight stops.
    band('iron',0,.036,.34,.335,.109,.06,.192,.038,-1.469,1.469,42)
    band('char',0,.036,.373,.369,.123,.061,.155,.011,-1.34,1.34,40)
    for sign in [-1,1]:
        a,b=sorted((sign*.052,sign*1.141))
        band('warm',0,.036,.381,.378,.186,.038,.033,.007,a,b,20)
        band('core',0,.036,.387,.385,.195,.038,.012,.004,a,b,20)
        for j in range(8):
            a=sign*(1.157+.038*j)
            p=pos(a,.383,.247,y=.036,ry=.373)
            g.box('iron',p,(.008,.019,.069),.001,a)
    # Multi-layer brass and steel hood over the slit.
    for m,z,h,r,dr,sl in [
         ('steel',.246,.081,.363,.034,.061),('brass',.231,.024,.372,.034,.061),
         ('gold',.227,.007,.392,.014,.061),('steel',.121,.043,.371,.017,.061),
         ('brass',.155,.018,.382,.011,.061)]:
        band(m,0,.036,r,r-.004,z,sl,h,dr,-1.373,1.373,42)
    for i in range(-8,9):
        if not i:continue
        a=i*.151
        bolt(pos(a,.396,.285+.061*(abs(a)/1.373)**1.76,y=.036,ry=.392),.0085)
    for s in (-1,1):
        # Tapered breathing slots, with the worn edge catching the light.
        for i in range(7):
            a=s*(.218+i*.123)
            def section(z):
                return pos(a,.351+.21*z,z,y=.036,ry=.341+.195*z)
            z1=-.067+.038*(i/6)**2
            z2=.07+.041*(i/6)**2
            g.rod('iron',section(z1-.002),section(z2+.001),.017,8)
            p,q=section(z1),section(z2)
            bump=(.008*sin(a),-.008*cos(a),0)
            g.rod('char',tuple(u+v for u,v in zip(p,bump)),tuple(u+v for u,v in zip(q,bump)),.012,8)
        # Angled side hinges.
        for off,rad,t,m in [(.351,.085,.053,'iron'),(.385,.065,.023,'brass'),
                            (.404,.051,.019,'steel'),(.42,.025,.014,'gold')]:
            g.rod(m,(off*s,.005,.251),((off+t)*s,.005,.251),rad,18)
        pts=[pos(s*1.208,r,z,y=.036) for r,z in [(.314,-.13),(.375,.12),(.374,.301),(.326,.521)]]
        line('brass',pts,.012,6)
        # Engraved twin bands across the back.
    band('iron',0,.036,.359,.35,.18,0,.096,.013,1.274,tau-1.274,40)
    for j in range(-7,8):
        a=pi+j*.202
        bolt(pos(a,.373,.224,y=.036,ry=.36),.011,'brass')
    # The top plate is scored in places, down to fresh metal.
    def skin(a,z,offset):
        t=(z-.289)/.197
        return pos(a,.362-.022*t+offset,z,y=.036,ry=.353-.020*t+offset)
    rng=Random(7612)
    for j in range(39):
        a=rng.uniform(.369,1.567)*(-1 if j%2 else 1)
        u=rng.uniform(.366,.467)
        drop=rng.uniform(.008,.031)
        b=a+.042*drop/.029
        g.face('iron',[skin(a,u,.001),skin(b,u-drop,.001),skin(a+.012,u,.001)])
    for a in (.428,.485,.576,-1.024):
        high=.487 if a==.428 else .467
        for j in range(4):
            t=j*.25
            u=high-t*.111
            b=a-.155*t
            k=.011*(1-t)+.003
            d=u-.02775
            g.face('iron',[skin(b,u,.002),skin(b-.039,d,.002),
                           skin(b-.039+k,d,.002),skin(b+k,u,.002)])
            g.face('nickel',[skin(b+k,u,.002),skin(b-.039+k,d,.002),skin(b+.019,u,.002)])
    g.group('02  |  Nasal and reliquary')
    last=None
    for z,w,y in [(-.153,.018,-.292),(-.063,.038,-.327),(.129,.035,-.349),(.236,.036,-.37),
                  (.319,.044,-.357),(.354,.043,-.325),(.504,.04,-.309),(.556,.04,-.283)]:
        row=[(-w,y+.039,z),(-w,y,z),(0,y-.012,z),(w,y,z),(w,y+.039,z)]
        if last:g.bridge('gold',last,row)
        else:g.face('brass',row[::-1])
        last=row
    g.face('brass',row)
    for z,y in [(-.051,-.343),(.128,-.364),(.282,-.377),(.501,-.322)]:
        bolt((0,y,z),.011,'iron')
    # Enamel cross set into a raised brass shield above the eye.
    for m,w,d in [('iron',.089,-.34),('brass',.081,-.348),('ivory',.069,-.355)]:
        xy=[(-w,.484),(-w,.408),(-.73*w,.378),(0,.348),(.73*w,.378),(w,.408),(w,.484)]
        face=[(x,d,z) for x,z in xy]
        back=[(x,d+.031,z) for x,z in xy]
        g.face(m,face);g.face(m,back[::-1]);g.bridge(m,back,face)
    crest(0,-.359,.427,.092,'red')


def shoulder(s):
    g.group('03  |  Port pauldron' if s<0 else '04  |  Starboard pauldron')
    x=.49*s
    g.rod('iron',(.25*s,.051,.031),(.555*s,.051,.031),.096,18)
    g.rod('brass',(.378*s,.051,.031),(.426*s,.051,.031),.119,18)
    # Tassets articulated on the upper motor castings.
    for j in range(3):
        xo=x+j*.019*s
        z=.019-j*.091
        shell([('iron',z-.115,.181,.226),('brass',z-.101,.201,.242),('iron',z-.088,.197,.239),
               ('steel' if j!=1 else 'red',z-.069,.198,.24),('iron' if j==1 else 'steel',z+.059,.171,.214)],
               xo,.062,n=32)
        for k in range(8):
            a=k*tau/8+.26
            bolt(pos(a,.196,z-.071,x=xo,y=.062,ry=.237),.009,'brass')
    shell([('iron',-.019,.181,.216),('brass',-.009,.222,.259),('gold',.007,.229,.267),
           ('iron',.028,.226,.265),('ivory',.111,.217,.256),('ivory',.178,.194,.236),
           ('ivory',.223,.152,.185),('ivory',.25,.1,.125),('brass',.262,.064,.08),
           ('iron',.269,.056,.067)],x,.062,36)
    for i in range(15):
        a=tau*i/15
        bolt(pos(a,.225,.044,x=x,y=.062,ry=.265),.009,'gold')
    # Heraldry wraps the compound curve of each pauldron.
    def panel(u,v,extra=.005):
        z=.036+v*.19
        profiles=[(.025,.226,.265),(.111,.217,.256),(.178,.194,.236),(.223,.152,.185),(.25,.1,.125)]
        for (h,a,b),(hh,aa,bb) in zip(profiles,profiles[1:]):
            if h<=z<=hh:
                t=(z-h)/(hh-h)
                return pos(.3*s+u,extra+a*(1-t)+aa*t,z,x,.062,extra+b*(1-t)+bb*t)
    for u1,u2,v1,v2 in [(-.107,.107,.078,.903),(-.341,-.107,.486,.706),(.107,.341,.486,.706)]:
        for j in range(8):
            for i in range(4):
                p=u1+i*(u2-u1)/4; q=v1+j*(v2-v1)/8
                du=(u2-u1)/4; dv=(v2-v1)/8
                g.face('red',[panel(p,q),panel(p+du,q),panel(p+du,q+dv),panel(p,q+dv)])
    for i in range(40):
        u=rnd.uniform(-1.69,1.668)
        v=rnd.uniform(.106,.839)
        g.face(rnd.choice(['iron','steel','brass']),[panel(u,v,.008),panel(u+.019,v-.016,.009),
                  panel(u+rnd.uniform(-.113,.155),v+.072,.009)])
    # Brass edged longitudinal ridge.
    for a in [1.51*s,-1.52*s]:
        line('brass',[pos(a,r,z,x,.062,d) for z,r,d in
            [(.018,.222,.266),(.11,.216,.257),(.18,.195,.241),(.223,.152,.185),(.25,.101,.125),(.264,.051,.064)]],.008)
    # Four fluted nozzles. Rear pair pressurises the auxiliary lift ducts.
    g.group('05  |  Port turbines' if s<0 else '06  |  Starboard turbines')
    for j in range(2):
        xx=x+.043*s
        y=-.073+j*.288
        z=-.448+j*.047
        shell([('char',z,.104),('bronze',z+.012,.116),('brass',z+.028,.119),
               ('iron',z+.046,.112),('warm',z+.057,.112),('iron',z+.076,.111),
               ('steel',z+.173,.125),('iron',z+.187,.138),('brass',z+.206,.14),
               ('iron',z+.257,.119)],xx,y,24)
        g.torus('warm',(xx,y,z),.089,.009,24)
        for k in range(12):
            a=tau*k/12
            g.rod('iron',pos(a,.111,z+.081,xx,y),pos(a,.122,z+.167,xx,y),.007,5)
        # Narrow, hot core inside a fluted amber exhaust.
        shell([('ember',z-.114,.021),('warm',z-.064,.052),
               ('core',z-.039,.071),('core',z+.003,.079)],xx,y,12)
        for k in range(6):
            a=tau*k/6
            g.face('warm',[pos(a,.076,z-.014,xx,y),pos(a+.32,.076,z-.014,xx,y),
                          pos(a+.17,.026,z-rnd.uniform(.091,.151),xx,y)])
    for y in (-.072,.182):
        pts=[(.322*s,y,-.197),(.396*s,y,-.349),(.45*s,y,-.344),(.512*s,y,-.217)]
        line('iron',pts,.018,7)


def intake():
    g.group('07  |  Salvage hopper')
    shell([('iron',-.457,.162,.169),('brass',-.435,.184,.195),
           ('iron',-.424,.238,.248),('steel',-.393,.267,.275),('iron',-.334,.308,.29),
           ('iron',-.24,.315,.293),('steel',-.199,.314,.291),('brass',-.182,.308,.286),
           ('iron',-.141,.297,.28)],y=.038,n=36)
    g.torus('brass',(0,.038,-.385),.272,.01,36)
    g.box('iron',(0,-.189,-.31),(.567,.23,.251),.043)
    # Splayed cheeks of the open chute, lined with black elastomer.
    for s in (-1,1):
        u=.273*s
        g.box('brass',(u,-.314,-.297),(.051,.148,.235),.009)
        g.box('steel',(u,-.348,-.297),(.037,.147,.213),.007)
        for z in (-.377,-.216):
            bolt((u,-.419,z),.012,'gold')
        for j in range(4):
            g.box('iron',(u,-.423,-.337+j*.026),(.022,.008,.012),.002)
    g.box('char',(0,-.321,-.297),(.52,.044,.176),.013)
    for i in range(16):
        g.box('rubber',((i-7.5)*.031,-.347,-.29),(.019,.012,.136),.003)
    for z in (-.386,-.211):
        g.box('iron',(0,-.367,z),(.564,.082,.055),.009)
        g.box('brass',(0,-.411,z),(.51,.016,.027),.005)
    g.box('steel',(0,-.398,-.403),(.532,.149,.049),.011)
    g.box('iron',(0,-.393,-.376),(.478,.143,.013),.004)
    for j in range(3):
        y=-.372-j*.035
        g.rod('steel',(-.227,y,-.363),(.227,y,-.363),.014,10)
        for i in (-2,-1,0,1,2):
            g.rod('rubber',(i*.086-.026,y,-.363),(i*.086+.026,y,-.363),.016,10)
    for i in range(9):
        g.box('brass',((i-4)*.051,-.475,-.403),(.027,.01,.024),.002)
    for s in (-1,1):
        g.box('ember',(s*.184,-.347,-.259),(.073,.013,.009),.002)
    # Steering nozzle and its heat shield.
    shell([('char',-.552,.132),('brass',-.539,.146),('iron',-.515,.143),
           ('ember',-.501,.139),('iron',-.477,.143),('brass',-.451,.154),
           ('iron',-.41,.167)],y=.057,n=24)
    g.torus('warm',(0,.057,-.551),.106,.011,24)
    g.cyl('warm',(0,.057,-.573),.061,.05,20,.095)
    g.cyl('core',(0,.057,-.609),.03,.024,16,.063)
    g.group('08  |  Rear manifold')
    # Louvered radiator and paired flexible conduits.
    g.box('iron',(0,.351,-.027),(.444,.126,.379),.033)
    for j in range(8):
        g.box('steel',(0,.407,-.155+j*.037),(.373,.043,.021),.006)
    for s in (-1,1):
        g.box('brass',(s*.196,.404,-.033),(.026,.041,.324),.005)
        for j in range(3):
            x=(.16+.045*j)*s
            line('rubber',[(x,.343,.094),(x,.37,.212),(.35*s,.344,.267-j*.044),(.46*s,.298,.153-j*.051)],.018,7)
            g.cyl('brass',(x,.343,.149),.023,.052,8)
        g.box('red',(s*.267,.246,.038),(.054,.096,.27),.012)
    for j in range(10):
        g.box('ember',((j-4.5)*.033,.426,.171),(.019,.008,.009))

helm()
for s in (-1,1):shoulder(s)
intake()
g.group('End')
# Recenter the combined bounds without introducing any scale transforms.
allpts=np.array([v.co[:] for ob in model.objects for v in ob.data.vertices])
center=(allpts.min(0)+allpts.max(0))*.5
print('Dimensions',allpts.max(0)-allpts.min(0))
for ob in model.objects:
    ob.data.transform(__import__('mathutils').Matrix.Translation(Vector(-center)))
    ob.select_set(True)
bpy.context.view_layer.objects.active=model.objects[0]
bpy.context.view_layer.update()
bpy.ops.file.pack_all()
bpy.ops.export_scene.gltf(filepath=str(root/'warden.glb'),use_selection=True,export_format='GLB',
                         export_cameras=False,export_lights=False,export_animations=False,
                         export_yup=True,export_image_format='AUTO',export_tangents=False)
def area(name,loc,energy,color,size):
    l=bpy.data.lights.new(name,'AREA')
    l.energy=energy;l.color=color;l.size=size
    o=bpy.data.objects.new(name,l);studio.objects.link(o)
    o.location=loc
    o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
area('Amber key',(-2.42,-3.16,2.87),357,(1,.816,.661),2.14)
area('Moonlight',(2.73,-1.6,1.07),212,(.511,.674,1),1.96)
area('Warm bevel',(.84,2.09,1.8),371,(1,.532,.241),1.41)
area('Cool bevel',(-1.19,1.39,.11),205,(.409,.633,1),1.03)
area('Bounce',(.4,-2.86,-1.09),48,(1,.708,.475),1.39)
for j in (-1,0,1):
    l=bpy.data.lights.new('Exhaust','POINT');l.energy=3.7;l.color=(1,.327,.074);l.shadow_soft_size=.14
    o=bpy.data.objects.new('Exhaust',l);studio.objects.link(o);o.location=(j*.525,-.086,-.629)
bpy.ops.mesh.primitive_plane_add(size=1250,location=(0,0,-.85))
floor=bpy.context.object
floor.name='Studio floor'
for c in list(floor.users_collection):c.objects.unlink(floor)
studio.objects.link(floor)
floor.data.materials.append(mats['floor'])
cam=bpy.data.objects.new('Portrait',bpy.data.cameras.new('Portrait'))
studio.objects.link(cam);scene.camera=cam
cam.location=(1.58,-4.57,.928)
cam.rotation_euler=(Vector((0,0,-.066))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.lens=102
# Present the complete model at a workable distance in a newly opened file.
for item in studio.objects:
    item.select_set(False)
    item.hide_set(True)
for ob in model.objects:ob.select_set(False)
bpy.context.view_layer.objects.active=model.objects[0]
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type!='VIEW_3D':continue
        view=area.spaces.active
        view.region_3d.view_distance=2.47
        view.region_3d.view_location=(0,0,0)
        view.region_3d.view_rotation=cam.rotation_euler.to_quaternion()
        view.shading.color_type='MATERIAL'
        view.shading.show_cavity=True
        view.shading.cavity_type='WORLD'
        view.overlay.show_floor=False
scene.render.filepath='//warden.png' 
bpy.ops.wm.save_as_mainfile(filepath=str(root/'Warden.blend'),compress=True)
scene.render.filepath=str(root/'warden.png')
bpy.ops.render.render(write_still=True)
