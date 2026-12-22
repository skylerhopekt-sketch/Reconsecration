"""Rebuild the exorcist and the stone wardens of the south gate in Blender 4.3.

blender -b -t 4 -P Blender/Priest/sculpt.py
Use '-- --studio DIR' to also save editable blend files and light studies.
The priest.blend Armature supports manual posing. The inventory GLB is a static
mesh exported before rigging. Select the Armature in Blender and use Pose Mode.
Geometry is drafted in cm, faces -Y in Blender, and exports in metres.
"""
import argparse
import math
import random
import sys
from math import sin, cos, pi, tau, sqrt, copysign, exp
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, Euler


def linear(hexcolor):
    values = [int(hexcolor[i:i+2], 16)/255 for i in (0, 2, 4)]
    return tuple(v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in values) + (1,)


# Surface names are also used by Godot to select tileable detail maps.
PALETTE = {
    "Cassock": ("202127", .89), "Twill": ("34353b", .82),
    "Webbing": ("45433e", .88), "Binding": ("141519", .76),
    "Hide": ("39261f", .51), "Saddle": ("624235", .61),
    "Boot": ("222020", .47), "Brocade": ("711e26", .63),
    "Velvet": ("45161b", .81), "Braid": ("c29c5d", .56, .31),
    "Brass": ("b88a50", .34, .79), "Gilt": ("f2c785", .27, .75),
    "Iron": ("505156", .52, .8), "Steel": ("a4a4a4", .36, .85),
    "Linen": ("e3dcc9", .79), "Garnet": ("981724", .16, .21),
    "Flesh": ("bc8265", .53), "Flush": ("af6d56", .57),
    "Crease": ("804333", .72), "Iris": ("596f69", .35),
    "Lips": ("9e5b4b", .54), "Shadow": ("43281e", .81),
    "Sclera": ("d6bda6", .43), "Hair": ("3a3432", .85),
    "Ash": ("756f69", .89), "Flint": ("57524f", .9),
    "Silver": ("88837e", .91), "Wax": ("bf8052", .48),
    "Bone": ("cabea2", .65), "Jet": ("17171a", .39),
    "Cliff": ("8e8774", .92), "Salt": ("aca38c", .88),
    "Mire": ("4f5045", .95), "Slate": ("656257", .94),
    "Hollow": ("292a25", .97)
}


def spow(x, e):
    return copysign(abs(x) ** e, x)


class Sculpt:
    def __init__(self):
        self.v, self.f, self.attrs = [], [], []
        self.zones = {}
        self.zone = "Root"
        self.rng = random.Random(2637)

    def point(self, p):
        k = len(self.v)
        self.zones.setdefault(self.zone, []).append(k)
        self.v.append(tuple(q/100 for q in p))
        return k

    def face(self, mat, indices, smooth=True):
        self.f.append(tuple(indices))
        self.attrs.append((mat, smooth))

    def shell(self, mat, rings, smooth=True, caps=True, closed=False):
        rows = [[self.point(p) for p in row] for row in rings]
        for a, b in zip(rows, rows[1:]+([rows[0]] if closed else [])):
            for i in range(len(a)):
                self.face(mat, (a[i-1], a[i], b[i], b[i-1]), smooth)
        if caps and not closed:
            self.face(mat, reversed(rows[0]), False)
            self.face(mat, rows[-1], False)

    def loft(self, mat, sections, n=12, e=1., detail=None, smooth=True):
        rings = []
        for z, rx, ry, cx, cy in sections:
            row = []
            for i in range(n):
                t = tau*i/n
                p = cx+rx*spow(sin(t), e), cy-ry*spow(cos(t), e), z
                row.append(detail(*p, t) if detail else p)
            rings.append(row)
        self.shell(mat, rings, smooth)

    def bulb(self, mat, c, size, n=9, r=5, rot=(0,0,0), e=1.):
        M = Euler(rot).to_matrix()
        rings = []
        for j in range(r):
            a = -1.43+2.86*j/(r-1)
            rings.append([Vector(c) + M @ Vector((size[0]*spow(cos(a)*sin(tau*i/n), e),
                                                   -size[1]*spow(cos(a)*cos(tau*i/n), e),
                                                   size[2]*spow(sin(a), e))) for i in range(n)])
        self.shell(mat, rings)

    def tube(self, mat, pts, radii, n=7, smooth=True, closed=False):
        rows = []
        pts = list(map(Vector, pts))
        ref = None
        for i,p in enumerate(pts):
            a = pts[i-1] if (i or closed) else p
            b = pts[(i+1)%len(pts)] if (i+1<len(pts) or closed) else p
            t = (b-a).normalized()
            if ref is None:
                ref = Vector((1,0,0)) if abs(t.x)<.86 else Vector((0,1,0))
            u = (ref - t*t.dot(ref)).normalized()
            v = t.cross(u)
            ref = u
            d = radii[i] if isinstance(radii, list) else radii
            rx, ry = d if isinstance(d, tuple) else (d,d)
            rows.append([p+u*(rx*cos(tau*j/n))+v*(ry*sin(tau*j/n)) for j in range(n)])
        self.shell(mat, rows, smooth, closed=closed)

    def box(self, mat, c, dim, d=.0, rot=(0,0,0)):
        a,b,h = [x*.5 for x in dim]
        d = min(d,a*.86,b*.86,h*.86)
        M = Euler(rot).to_matrix()
        p = lambda x,y,z: Vector(c) + M @ Vector((x,y,z))
        if d:
            outline = [(-a+d,-b),(a-d,-b),(a,-b+d),(a,b-d),(a-d,b),(-a+d,b),(-a,b-d),(-a,-b+d)]
        else:
            outline = [(-a,-b),(a,-b),(a,b),(-a,b)]
        self.shell(mat, [[p(x,y,z) for x,y in outline] for z in (-h,h)], False)

    def cross(self, c, height, mat="Gilt", thickness=.35):
        x,y,z=c
        w = height*.116
        self.box(mat,c,(w,thickness,height))
        self.box(mat,(x,y-.018,z+.16*height),(height*.618,thickness,w))
        for s in [-1,1]:
            self.box(mat,(x+s*height*.292,y-.035,z+.16*height),(.64*w,thickness,1.6*w))
            self.box(mat,(x,y-.035,z+s*.476*height),(1.62*w,thickness,.63*w))

    def bake(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        mats = list(dict.fromkeys(m for m, _ in self.attrs))
        for key in mats:
            rgb, rough, *metal = PALETTE[key]
            m = bpy.data.materials.new(key)
            m.use_nodes = True
            m.diffuse_color = linear(rgb)
            s = m.node_tree.nodes.get("Principled BSDF")
            s.inputs["Base Color"].default_value = m.diffuse_color
            s.inputs["Roughness"].default_value = rough
            if metal:
                s.inputs["Metallic"].default_value = metal[0]
            me.materials.append(m)
        for poly,(key,smooth) in zip(me.polygons,self.attrs):
            poly.material_index = mats.index(key)
            poly.use_smooth = smooth
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        for name, ids in self.zones.items():
            ob.vertex_groups.new(name=name).add(ids, 1., "REPLACE")
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(me)
        bm.free()
        me.update()
        return ob


def portrait(a):
    a.zone = "Head"
    # Forehead, orbital rim, hollow of the cheek, and jaw are a continuous skin.
    def relief(x,y,z,t):
        if y > -2:
            return x,y,z
        def bump(cx,cz,w,h):
            return exp(-((abs(x)-cx)/w)**2-((z-cz)/h)**2)
        y += .94*bump(3.3,180.8,2.6,1.32) - .46*bump(4,178.7,2.1,1.5)
        y -= .85*bump(2.8,182.1+.17*abs(x),2.95,.88)
        y += .56*bump(5.6,175,1.4,1.5) - .57*bump(1.4,175.4,2.5,1.2)
        return x,y,z
    a.loft("Flesh", [
        (168.4,3.1,3.6,0,-5.1),(169,4.3,5.6,0,-4),(170.4,5.6,7.25,0,-2.5),
        (172.5,6.7,8,0,-1.36),(174.2,6.93,8.65,0,-.92),(175.5,7.08,9.1,0,-.31),
        (176.8,7.5,9.3,0,-.2),(178.6,7.88,9.66,0,-.15),(179.6,7.97,9.67,0,-.02),
        (180.8,7.99,9.62,0,.04),(181.6,8,9.71,0,.05),(182.5,7.99,9.87,0,.04),
        (183.3,7.95,9.71,0,.08),(184.6,7.98,9.67,0,.23),(186.4,7.9,9.3,0,.4),
        (188.4,7.39,8.65,0,.46),(190.5,5.71,7.08,0,.48),(192,3,4.6,0,.6)],
        36,.80,relief)
    a.loft("Flesh", [(176.15,.5,.75,0,-10.2),(176.5,1.19,1.16,0,-11.2),
                     (177,1.38,1.76,0,-11.1),(177.8,1.18,1.78,0,-10.8),
                     (179.7,.88,1.3,0,-10.23),(181.2,.89,1.25,0,-9.73),
                     (182.66,1.38,.85,0,-9.51)],16,.9)
    a.bulb("Lips",(0,-9.91,173),(2.3,.48,.56),12)
    a.tube("Crease",[(-2.61,-9.59,173.13),(-1.2,-10.31,173.57),(0,-10.45,173.48),
                     (1.23,-10.28,173.52),(2.59,-9.54,173.2)],[.06,.128,.11,.13,.04],5)
    for s in [-1,1]:
        p = lambda x,y,z: (x*s,y,z)
        a.bulb("Flush",p(1.18,-10.53,176.72),(.95,1.04,.73),10)
        a.bulb("Shadow",p(1.18,-11.29,176.47),(.51,.26,.22))
        # A narrow almond of sclera with a folded upper lid.
        a.bulb("Sclera",p(3.23,-8.77,180.73),(1.49,.62,.574),14,7,(0,s*-.067,-s*.19))
        a.bulb("Iris",p(3.16,-9.353,180.72),(.597,.166,.58),12)
        a.bulb("Jet",p(3.16,-9.453,180.72),(.305,.133,.324),10)
        a.bulb("Linen",p(3.16-.1*s,-9.598,180.86),(.077,.032,.068),6,4)
        a.tube("Flush",[p(1.61,-9.04,180.62),p(2.46,-9.39,181.05),p(3.5,-9.25,181.14),
                        p(4.32,-8.85,181.17),p(5.04,-8.53,180.63)],[.11,.27,.27,.21,.094])
        a.tube("Flesh",[p(1.56,-9.04,180.63),p(2.67,-9.31,180.25),p(3.65,-9.16,180.21),
                        p(4.39,-8.85,180.46),p(4.96,-8.47,180.71)],[.1,.23,.29,.21,.07])
        a.tube("Crease",[p(2.35,-9.62,179.88),p(3.75,-9.42,179.64),p(5.6,-8.29,179.95)],[.02,.09,.01],5)
        a.tube("Hair",[p(.89,-10.21,181.94),p(2.1,-10.33,182.21),p(3.74,-9.85,182.41),
                       p(5.1,-9.17,182.52),p(6.49,-7.65,181.96)],[.17,.43,.45,.36,.059])
        a.tube("Flint",[p(1.52,-10.59,182.33),p(2.6,-10.56,182.47),p(4.2,-9.99,182.58)],[.04,.106,.02],5)
        a.tube("Flush",[p(2.02,-10.14,176.69),p(2.84,-9.95,175.5),p(3.31,-9.38,174.07)],[.065,.17,.06],5)
        a.bulb("Flush",p(8.13,-.63,177.53),(1.38,1.85,3.09),10,7,(.22,.21*s,0))
        a.bulb("Crease",p(8.66,-1.71,177.77),(.72,.78,2.1),9,6,(.15,.18*s,0))
        a.tube("Flesh",[p(7.89,-2.14,179.63),p(8.9,-1.83,180.14),p(9.29,-1.35,178.82),
                        p(9.13,-1.59,177.59),p(8.42,-2.29,176.11)],[.24,.29,.33,.36,.27])
        # Closely cropped beard and temple.
        a.tube("Flint",[p(7.82,-2,181.21),p(7.71,-2.95,176.24),p(6.33,-5,172.53),
                        p(3.67,-8.12,170.93),p(.21,-8.87,170.12)],
               [(.58,1.39),(.46,1.17),(1.4,1.8),(1.7,1.62),(1.45,2.04)],9)
        a.tube("Hair",[p(.13,-10.41,175.28),p(1.32,-10.48,175),p(2.45,-10.12,174.37),
                       p(3.29,-9.54,173.09),p(3.67,-8.8,171.36)],[.34,.73,.81,.68,.38])
        for i in range(26):
            t=i/26
            x=6.7*t
            y=-10.49+4.44*t*t+.12*sin(i*7)
            z=172.67+2.5*t*t+.35*cos(i)
            a.tube(a.rng.choice(["Ash","Flint","Hair","Flint","Flint","Ash"]),
                   [p(x,y+.59,z),p(x-.27,y-.08,z-1.28),p(x*.79,y-.21,z-3),p(x*.74,y+.68,z-4.35+.7*t)],
                   [.08,.28,.19,.04],5)
    a.bulb("Flint",(0,-9,169.97),(3.64,1.72,2.09),12)
    a.bulb("Hair",(0,-9.93,171.83),(1.26,.6,.57))
    for j in range(2):
        a.tube("Flush",[(-4,-8.86,184.11+j*.84),(-1,-9.56,184.21+j*.82),
                        (1.24,-9.56,184.17+j*.84),(4,-8.85,184.15+j*.85)],[.01,.06,.05,.013],5)
    # Swept back hair with a widow's peak and silver at the temples.
    def scalp(x,y,z,t):
        arch = (1-cos(t))*.5
        return x,y,z-(12.46*arch+1.2*cos(6*t))*max(0,(193.5-z)/6.5)
    a.loft("Hair",[(186.1,8.19,9.61,0,.66),(187.71,8.23,9.86,0,.84),
                   (189.77,8.12,9.94,0,.91),(191.15,7.31,9.34,0,.87),
                   (192.98,4.58,6.28,0,1.02),(193.55,1.24,3.32,0,1.14)],30,.84,scalp)
    for i in range(-16,17):
        t=i/16
        q=abs(t)**2
        a.tube(a.rng.choice(["Hair","Hair","Flint","Ash" if abs(i)>7 else "Hair"]),
               [(7.45*t+.11,-9.15+3.33*q,185.3+1.88*abs(t)-3.53*q*q+.22*cos(i)),
                (7.75*t+.26,-9.53+3.6*q,188.57-2.4*q+.42*sin(i/3)),(7.89*t+.57,-6.71+3*q,191.34-2.96*q),
                (6.64*t+.78,-1.44+2*q,193.14-3.74*q),(6.11*t+.6,5.11,192.3-5*q),
                (5.94*t,9.38-2*q,188-5.1*q)],[.09,.47,.65,.77,.69,.1],6)
    for s in [-1,1]:
        for i in range(8):
            z=179.8+i*.85
            a.tube(a.rng.choice(["Ash","Silver","Flint","Flint"]),
                   [(s*7.37,-4.52+sin(i)*.65,z),(s*7.97,-3.35,z+.73),(s*8.32,1.1,z+1.75),
                    (s*7.05,6.4,z-1.51)],[.041,.29,.52,.1],6)


def legs(a,s):
    side = 'L' if s>0 else 'R'
    a.zone = "Thigh."+side
    d=3.3*s
    p = lambda x,y,z:(x*s,y+d,z)
    a.loft("Cassock",[(49,8.4,8.5,s*14,-1+d),(55,9.63,9.52,s*13,-1+d),
                     (58.67,8.85,9,s*13.5,-.5+d),(65,10.7,10.1,s*12,d),
                     (72.1,11.3,11.67,s*11.58,d),(80,11.8,12.8,s*10.8,.68+d*.6),
                     (92,10.7,12.9,s*10.4,1.34+d*.4),(103,9.1,11,s*9,1)],14,.87)
    a.box("Twill",p(22.16,1.44,71),(5,16.22,18),1.47,(0,s*-.122,0))
    a.box("Binding",p(23.9,1.32,75.71),(3.65,17,5.9),1)
    for i,z in enumerate([58.13,62.91,69.55]):
        a.tube("Cassock",[p(5,-5.66,z+3),p(11.53,-9.72-i*.46,z+1.66),
                           p(16,-9.16-i*.43,z),p(20,-5.47,z-1.33)],
               [.2,1.06,1.27,.23],7)
    a.zone = "Shin."+side
    a.loft("Twill",[(21,7.6,7.6,s*16,2+d),(24,8.5,9,s*16,2+d),
                   (26,7.13,8.53,s*16.24,2+d),(29.5,7.93,8.04,s*15.55,1+d),
                   (37.4,8.37,9.18,s*14.8,1.55+d),(42,7.51,8.5,s*14.51,.71+d),
                   (47.7,8.42,9.24,s*14,-.4+d),(54.22,8.5,9.84,s*13.7,-.9+d)],13,.83)
    for z in [41,55]:
        a.loft("Webbing",[(z+q,8.86,9.95,s*14,d-.35) for q in [-1.86,1.86]],14,.77)
    a.bulb("Binding",p(13.81,-8.47,48.7),(8.78,4.24,11.39),11,6,e=.71)
    a.bulb("Iron",p(13.81,-11.57,48.7),(6.58,2.17,8.14),9,6,e=.62)
    for q in [-1,1]:
        a.box("Binding",p(13.81,-13.44,48.7+q*3.46),(8.62,1.03,.67),.14)
    a.zone = "Boot."+side
    a.loft("Boot",[(4.05,7.67,15.24,s*17,d-5.21),(7,7.62,15.19,s*17,d-5.21),
                   (9,7.13,14.81,s*17,d-5.21),(11.7,6.66,9.31,s*16,d+.58),
                   (15.3,6.8,7.32,s*16,d+1),(24.82,7.68,8.1,s*16,d+2),
                   (26,7.33,7.85,s*16,d+2)],14,.69)
    a.loft("Binding",[(z,8.14,15.96,s*17,d-5.46) for z in [.91,4.96]],14,.65)
    for i in range(8):
        a.box("Jet",p(17,-18.45+3.61*i,1.34),(14 if 0<i<7 else 11.7,2.56,2.68),.5)
    a.loft("Webbing",[(z,7.8,8.4,s*16,d+2) for z in [21.16,24.12]],12,.75)
    a.box("Steel",p(16,-6.8,22.64),(4,1,3.25),.4)
    for i in range(6):
        y=-10.66+min(i,2)*1.77+min(i,4)*.24
        a.tube("Webbing",[p(12.41,y+.56,10.32+1.79*i),p(16.73,y-.83,11.27+1.79*i),
                           p(20.43,y+1.36,12.2+1.79*i)],.314,6)


def arm(a,s):
    side = 'L' if s>0 else 'R'
    a.zone="UpperArm."+side
    p = lambda x,y,z:(x*s,y,z)
    a.loft("Cassock",[(122,6.5,7.55,30*s,0),(126,8.57,9.6,29.71*s,.23),
                      (131,9.27,9.83,29*s,-.3),(137,9.21,10.26,28.4*s,-.4),
                      (141,9.15,9.93,27.6*s,-.1),(145,9.76,10.4,26*s,0),
                      (151,8.67,9.55,24*s,.3),(156,6.41,7.62,21*s,0),
                      (157,3.74,6,19*s,0)],14)
    a.loft("Twill",[(121,7.48,8.17,30.6*s,0),(122.2,8.59,9.1,30.62*s,0),
                    (123.1,8.35,8.89,30*s,0),(124.33,9.23,9.43,30*s,0),
                    (126.6,9,9.76,29.8*s,0),(127.3,8.63,9.55,29.6*s,0),
                    (128.66,9.34,10.11,29.31*s,0),(130,9.29,10.13,29.1*s,0)],14)
    a.loft("Webbing",[(134.6,9.56,10.3,28.72*s,-.41),(139,9.57,10.48,27.96*s,-.41)],15)
    a.box("Velvet",p(35.71,-1.72,143.24),(2.3,10.6,12.86),.88,(.08,-.26*s,0))
    a.box("Braid",p(36.79,-1.8,143.47),(1.11,1.4,9.42),0,(0,-.26*s,0))
    a.box("Braid",p(36.44,-1.8,145.36),(1.27,6.11,1.47),0,(0,-.26*s,0))
    a.tube("Twill",[p(21,-5,146),p(24,-9.81,151),p(29,-8.33,149.52),
                    p(32.4,-4.13,148.3)],[.06,.73,.72,.12])
    a.zone="Forearm."+side
    a.loft("Flesh",[(93,3.98,4.32,32*s,-8),(99,4.6,5.36,32*s,-6.61),
                    (106,5.46,6.48,31.95*s,-4.8),(112,7.17,7.33,31.81*s,-3.4),
                    (116,7.69,7.51,31.74*s,-1.79),(120,6.99,7.3,31.56*s,-.9),
                    (124,6.42,6.58,30.4*s,-.14)],14)
    a.tube("Flesh",[p(33,-7.3,121.3),p(33.51,-8.92,115.6),p(33.4,-9.43,111.6),
                    p(31,-10,102)],[.28,1.25,1.31,.12])
    for i in [0,4.78]:
        a.loft("Hide",[(z+i,5.51+.11*i,6.18,32*s,-6.86+i*.3) for z in [94.1,98.69]],12,.9)
    a.box("Brass",p(32,-12.43,98.66),(3.19,1.09,5.77),.4,(-.23,0,0))
    a.zone = "Hand."+side
    a.loft("Boot",[(82.24,3.12,4.96,31.88*s,-10.2),(84,4.26,5.62,32*s,-9.73),
                   (91,4,5.4,32*s,-8.7),(97,4.32,5.26,32*s,-7.45)],12,.7)
    a.box("Twill",p(35.11,-9.32,87.24),(2.86,8.99,6.94),.81,(-.2,0,0))
    for i in range(4):
        y=-13.38+2.28*i
        z=84+.4*(i-1)**2
        a.tube("Boot",[p(34.52,y+.35,z+2),p(34.57,y,z-.59),p(33.65,y,z-4)],
               [1.27,1.33,1.13])
        a.tube("Flush",[p(33.65,y,z-3.9),p(32,y+.1,z-6),p(29,y+.22,z-6.18),
                        p(28.74,y+.3,z-4.39)],[1.07,1.12,.99,.75])
    a.tube("Hide",[p(30,-11.32,91),p(28.56,-13.2,86.43),p(28.49,-13.8,83)],[2.63,2.22,1.49])
    a.tube("Flesh",[p(28.49,-13.8,83),p(29.23,-14.18,81.73),p(30.55,-14.12,80.9)],
           [1.42,1.53,.75])
    if s == -1:
        # Rosary suspended from the index finger.
        path = [(-31+4.23*sin(tau*i/27),-13.18+2.3*sin(tau*i/27),73+9.31*cos(tau*i/27)) for i in range(27)]
        a.tube("Brass",path,.149,5,closed=True)
        for i,pt in enumerate(path):
            a.bulb("Gilt" if i%6==0 else "Saddle",pt,(.72,.72,.72),6,4)
        a.cross((-31,-13.18,60.08),7.91,"Brass",.58)


def vestments(a):
    a.zone = "Pelvis"
    a.loft("Cassock",[(87,19.51,13.3,0,1),(92,22,15.31,0,1),(104,18.84,14,0,1)],16,.86)
    # Two deep side vents give the hem room between the knees.
    for s in [-1,1]:
        path=[(100,21,15),(89,24,16.3),(73,25,17.67),(57,27,21),(48,27.71,23)]
        hood=[]
        for z,rx,ry in path:
            pts=[]
            for i in range(15):
                t=.92+i*2.24/14
                d=.73*sin(t*19+z*.052)
                pts.append(Vector((s*(rx+d)*sin(t),3-(ry+d)*cos(t),z+max(0,(1.62-t)*(100-z)*.6))))
            hood.append(pts+[p+Vector((-.34*s,0,0)) for p in reversed(pts)])
        a.shell("Cassock",hood)
    a.zone="Spine"
    a.loft("Cassock",[(98,18.92,13.71,0,1),(111,18.91,13.43,0,0),
                      (117,20.65,14.24,0,0),(131,24,15.81,0,0),
                      (139,25.31,16.28,0,-.18),(146,24,15.47,0,0),
                      (151.81,23,13.74,0,0),(155.34,21,11.47,0,0),
                      (158,13.73,10.82,0,0),(161,9,9.81,0,0)],18,.87)
    a.loft("Flesh",[(153.44,13,10,0,1),(160,8.39,8.44,0,1.3),
                    (169.44,7.16,7.73,0,1.42),(175.21,7.25,7.02,0,.45)],15)
    a.loft("Binding",[(157,10.74,10.62,0,0),(163.64,8.72,9,0,.19)],16,.81)
    a.loft("Linen",[(159.41,10.4,10.61,0,.06),(163.29,9.19,9.71,0,.12)],16,.81)
    # Plate carrier with overlapping rows of webbing, a book and four oil phials.
    a.loft("Binding",[(111,20,15,0,.17),(114,21.26,15.53,0,0),(133,23.68,17,0,0),
                      (144,21.37,17.33,0,0),(149,16.55,16.43,0,0)],16,.61)
    a.box("Twill",(0,-16,129.8),(30,3.63,33.33),1.8)
    a.box("Webbing",(0,16.21,131),(31,4.31,32),1.77)
    for j in range(5):
        a.box("Webbing",(0,-17.84,115.74+4.14*j),(28,1,2.67),.45)
        a.box("Binding",(0,18.46,119.1+4.97*j),(28,.88,2.37),.3)
    for s in [-1,1]:
        for k in range(3):
            a.box("Binding",(s*(3.59+4.52*k),-18.37,124.29),(1.53,.49,20))
        a.box("Hide",(s*17.91,-13.9,120),(10,7,15),2.45,(0,0,s*.48))
        a.box("Saddle",(s*18.48,-15.25,124),(10.8,7.02,6),1.84,(0,0,s*.48))
        a.box("Brass",(s*20,-18.17,123.06),(2.3,.76,2.45),.29,(0,0,s*.48))
        a.tube("Webbing",[(s*16,-16,127),(s*17,-14,145),(s*15,-9,154),
                          (s*14,0,157),(s*15,9,154),(s*15,15,142),(s*16,14,131)],
               (4.32,2.77),10)
        a.box("Iron",(s*17.16,-15.45,144.52),(7.56,3.42,7.21),.68,(-.12,0,s*.21))
        a.box("Webbing",(s*17.21,-17.3,144.52),(5.96,.94,4.43),.18,(-.12,0,s*.21))
    # Wide leather utility belt and buckled brass front.
    a.loft("Hide",[(z,21.08,16.34,0,.42) for z in [102,110]],18,.77)
    for z in [102.3,109.71]:
        a.loft("Saddle",[(z+j,21.32,16.63,0,.42) for j in [0,.52]],18,.77)
    a.box("Brass",(0,-16.41,106.11),(11.68,2.27,7.66),.61)
    a.box("Hide",(0,-17.73,106.13),(9.84,.87,5.82),.36)
    a.box("Brass",(3.12,-18.52,106.05),(5.41,.71,1.13),.3)
    a.box("Hide",(-18,-13.38,98.3),(15,7.58,20.61),1.81,(0,-.09,-.56))
    a.box("Saddle",(-19,-15.36,102.32),(16,6.76,9.57),2.46,(0,-.09,-.56))
    a.tube("Brass",[(-20.89,-18.73,104.67),(-20.24,-18.72,97.23)],.91,7)
    for i in range(3):
        x = 15.09+i*3.45
        y = -16.2+i*2.21
        a.loft("Wax",[(91,1.91,1.91,x,y),(101,1.91,1.91,x,y),
                      (103,1.32,1.32,x,y),(106,1.24,1.24,x,y)],9)
        a.loft("Brass",[(z,1.46,1.46,x,y) for z in [104,107]],9)
    a.box("Hide",(19.44,-15.44,95.31),(13.72,3.49,5.76),1.2,(0,0,.58))
    # A worn red stole with woven gold edging. The tails fall behind the belt.
    for s in [-1,1]:
        spine=[(8,13,149),(10,10,156),(11,0,160),(10,-9,158.96),
               (9,-16.16,151.84),(9,-18.3,145.91),(9,-19.6,131),
               (9,-19.7,115.02),(9,-15,110),(9,-14.56,102),(9.8,-17.1,97),
               (10.6,-17.4,82),(10.78,-16.81,68.5+s*2)]
        a.shell("Brocade",[[(x*s+u,y+v,z) for u,v in [(-3.2,-.43),(3.2,-.43),(3.2,.43),(-3.2,.43)]]
                           for x,y,z in spine])
        for edge in [-2.76,2.76]:
            a.tube("Braid",[(x*s+edge,y-.45,z) for x,y,z in spine],.167,5)
        for z in [118.27,119.19,70.63+s*2,71.63+s*2,81.94+s*2]:
            a.box("Braid",((9 if z>100 else 10.67)*s,(-20.28 if z>100 else -17.94),z),(6.31,.23,.4))
        a.cross((10.67*s,-18,76.83+s*2),7,"Braid",.18)
        a.cross((9*s,-20.24,147),6.07,"Braid",.19)
        for i in [-2,-1,0,1,2]:
            a.tube("Braid",[(10.78*s+i*1.22,-16.91,68.5+s*2),
                            (10.67*s+i*1.23,-16.76,66.14+s*2+.29*cos(i))],[.49,.36],5)
        a.tube("Gilt",[(7.7*s,-7.6,160.17),(6.6*s,-14.42,154),(6*s,-18.8,148.81),
                       (4*s,-20.14,143.52),(0,-20.2,139.61)],.3,6)
    a.bulb("Gilt",(0,-20.22,139.25),(1.04,.44,1.37))
    a.cross((0,-20.21,133.2),11.39,"Brass",.79)
    a.cross((0,-20.71,133.73),9.71,"Gilt",.37)
    a.bulb("Garnet",(0,-21.03,135.22),(1.03,.46,1.03))
    a.cross((0,19.6,130),15,"Braid",.54)


def priest():
    a = Sculpt()
    for s in [-1,1]:
        legs(a,s)
        arm(a,s)
    vestments(a)
    portrait(a)
    return a.bake("Exorcist")



def gargoyle():
    a=Sculpt()
    a.zone="Corbel"
    # Lower stones step back into the facade. The claws fold over the lip.
    a.loft("Slate", [(-29,13,10,0,17),(-24,16,13.54,0,15),
                     (-11,23,25,0,6),(-3,29,29,0,1),(5,31,33,0,0)],12,.5,smooth=False)
    a.loft("Cliff",[(4,32,34,0,0),(8,33,34,0,0),(10.1,30,33,0,0),
                    (12.3,31,34,0,0),(15,33,36,0,0),(16.5,31,35,0,0)],12,.52,smooth=False)
    for s in [-1,1]:
        for j in range(3):
            a.tube("Cliff",[(2*s,4,-23),(s*(9+j*5),-4,-11),(s*(10+j*6.7),-17,0),
                            (s*(10+j*6.7),-20,4)],[.72,3,4.2,3.8],7)
    a.zone="Haunches"
    a.loft("Cliff",[(16,14,18,0,11),(24,21,22,0,7),(40,17,21,0,6),
                    (51,19,21.74,0,3),(64,23,23,0,-3),(73,20,22,0,-8),
                    (80,18,20,0,-9),(89,14,18,0,-14),(95,9,12,0,-18)],16)
    a.tube("Slate",[(7,19,32),(8,31,21),(4,39,12),(-7,39,4),(-10,29,-6),
                    (-9,19,-11),(0,16,-12),(5,16,-5)],[7,5,4,4,3.71,3.6,2.2,.1],10)
    for s in [-1,1]:
        p=lambda x,y,z: (x*s,y,z)
        a.bulb("Cliff",p(21,9,37),(13,18,22),12,7,(-.47,-.13*s,0))
        a.tube("Slate",[p(27,4,49),p(32,11,33),p(28,22,22),p(24,18,19),
                        p(25,-2,20)],[6.7,6.1,5.21,4.72,4.1],10)
        a.bulb("Cliff",p(24,-2,21),(9,13,6),12)
        a.bulb("Cliff",p(21,-6,64),(11.72,14,16),12,7)
        a.tube("Cliff",[p(19,-7,71),p(23,-13,59),p(22,-13,54),p(18,-16,43),
                        p(15,-22,29),p(15,-25,19)],[10,9,6.4,7.2,5.4,5],11)
        a.tube("Salt",[p(22,-21,64),p(25,-18,57),p(23,-17,51),p(19,-21,41),
                       p(16,-26,30)],[.1,3.82,3.14,3.65,.89],8)
        a.bulb("Cliff",p(14,-27,22),(10.24,10.5,7.92),12)
        for j in range(3):
            x=8.5+j*5.71
            y=-36+abs(j-1)*.87
            a.tube("Cliff",[p(x,-26,23),p(x,y+2,23),p(x,y,18),p(x,y,15)],[3.7,3.52,3.05,1.5],8)
            a.tube("Salt",[p(x,y-1,19.81),p(x,y-3,16),p(x,y-3,12),p(x,y,8)],[2.25,2.52,1.73,.15])
            a.tube("Salt",[p(20+j*5.2,-9,22),p(20+j*5.2,-14,21),p(20+j*5.2,-18,16)],[3.2,2.71,.15])
        for j in range(4):
            a.tube("Cliff",[p(16,-9,71-j*6),p(9,-23+j,65-j*5.51),p(.3,-26+j*1.5,57-j*5.71)],
                   [6.2-j*.6,5-j*.52,1.3],8)
    a.zone="Masque"
    a.bulb("Cliff",(0,-26,86),(20,21,19),15,9)
    a.bulb("Slate",(0,-42,68),(15,12,9.52),13,6,e=.69)
    a.bulb("Hollow",(0,-47.41,73),(14.57,8.5,10),14,6,e=.68)
    a.tube("Cliff",[(-14,-44,73),(-13,-53,66),(-6,-55,64),(0,-55,63),(6,-55,64),
                    (13,-53,66),(14,-44,73)],[3.33,3,3.6,4,3.6,3,3.33],8)
    a.tube("Cliff",[(0,-40,94),(0,-47,87),(0,-53,82)],[5,5.5,6.2],10)
    a.bulb("Slate",(0,-56,82),(6.12,3.61,4),11,e=.7)
    for s in [-1,1]:
        a.tube("Slate",[p(9,-29,97),p(14,-27,105),p(20,-21,113),p(21,-13,119),
                        p(18,-7,123),p(14,-5,127)],[7.84,6.6,4.43,3.13,2.01,.17],10)
        a.tube("Cliff",[p(14,-28,93),p(25,-27,98),p(33,-22,109)],[7.12,4.6,.14],9)
        a.tube("Mire",[p(17,-34,94),p(24,-31,98),p(30,-25,105)],[2.4,2.63,.07])
        a.bulb("Mire",p(9,-43,89),(7,4,6.5))
        a.bulb("Salt",p(9,-46,89),(3.11,2.4,3.11),11)
        a.tube("Cliff",[p(1,-44,91),p(6,-47,92),p(13,-44,96),
                        p(21,-37,97),p(26,-28,101)],[3.2,4,5.21,3.89,.28],9)
        for j in range(3):
            a.tube("Cliff",[p(14,-38+j*4,92),p(18,-39+j*4,83),
                            p(21,-31+j*4,77),p(23,-23+j*4,72-j*3)],[4,4,4.2,.04],8)
        a.bulb("Cliff",p(6.64,-50,80),(8.21,7.19,5.67),12,6)
        a.bulb("Hollow",p(3,-58.61,81.86),(1.56,1.42,1.07),8)
        for j in range(3):
            x=3+4.23*j
            a.tube("Salt",[p(x,-55.3,78),p(x,-56,75),p(x-1,-55.6,72-j*2)],
                   [2.37,1.91,.15])
            a.tube("Salt",[p(x,-54,65),p(x,-56,67),p(x+.6,-56.24,70.71-j*.64)],
                   [2.17,1.68,.19])
        a.tube("Slate",[p(3,-52,61),p(5,-52,55),p(3,-48,49)],[3.22,3.4,.09])
        # Carved wing membranes. Each scallop is bounded by two worn ribs.
        a.zone="Pinion."+("L" if s>0 else "R")
        fan=p(45,16,121)
        a.tube("Cliff",[p(14,4,71),p(27,12,99),p(43,15,120),p(47,17,131),
                        p(44,20,137)],[8.52,6.25,4.53,2.77,.14],10)
        ribs=[
            [fan,p(27,12,99),p(13,5,68),p(15,7,42)],
            [fan,p(37,15,98),p(30,21,68),p(32,27,32)],
            [fan,p(49,21,94),p(45,33,69),p(50,42,43)],
            [fan,p(59,25,106),p(64,39,78),p(63,52,60)]]
        for l,r in zip(ribs,ribs[1:]):
            rings=[]
            for i in range(6):
                t=i/5
                edge=[]
                for j in range(4):
                    v=Vector(l[j]).lerp(Vector(r[j]),t)
                    v+=Vector((s*t*.1,2.04*sin(pi*t),11*sin(pi*t)*(j/3)**5))
                    edge.append(v)
                rings.append(edge+[v+Vector((0,2.84,0)) for v in reversed(edge)])
            a.shell("Slate",rings)
        for rib in ribs:
            a.tube("Cliff",rib,[4.4,3.1,2.17,.41],8)
        a.zone="Masque"
    return a.bake("Rainspout")


def rig_priest(ob):
    """Bind the studio sculpt in its rest position, with flex at the major joints."""
    bones = bpy.data.armatures.new("Exorcist")
    rig = bpy.data.objects.new("Armature", bones)
    bpy.context.collection.objects.link(rig)
    rig.show_in_front = True
    bones.display_type = 'OCTAHEDRAL'
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')

    def bone(name, start, end, parent=None):
        b = bones.edit_bones.new(name)
        b.head, b.tail = Vector(start)*.01, Vector(end)*.01
        if parent:
            b.parent = bones.edit_bones[parent]
            b.use_connect = (b.head-b.parent.tail).length < .0001

    bone("Pelvis", (0,1,90), (0,1,106))
    bone("Spine", (0,1,106), (0,0,159), "Pelvis")
    bone("Neck", (0,0,159), (0,0,171), "Spine")
    bone("Head", (0,0,171), (0,0,192), "Neck")
    for s, side in [(-1,'.R'), (1,'.L')]:
        shoulder, elbow, wrist = (23*s,0,149), (31*s,-.6,121), (32*s,-8,94)
        hip, knee, ankle = (10*s,0,92), (14*s,3.3*s-1,49), (16*s,3.3*s+1,9)
        bone("UpperArm"+side, shoulder, elbow, "Spine")
        bone("Forearm"+side, elbow, wrist, "UpperArm"+side)
        bone("Hand"+side, wrist, (31*s,-10,78), "Forearm"+side)
        bone("Thigh"+side, hip, knee, "Pelvis")
        bone("Shin"+side, knee, ankle, "Thigh"+side)
        bone("Boot"+side, ankle, (17*s,3.3*s-17,5), "Shin"+side)
    bpy.ops.object.mode_set(mode='OBJECT')

    groups = ob.vertex_groups
    groups.new(name="Neck")
    neck = set()
    for poly in ob.data.polygons:
        if ob.data.materials[poly.material_index].name == "Flesh":
            neck.update(poly.vertices)

    def ease(t, low, high):
        x = min(1., max(0., (t-low)/(high-low)))
        return x*x*(3-2*x)

    for v in ob.data.vertices:
        x, y, z = v.co*100
        primary = groups[v.groups[0].group].name
        part, _, side = primary.partition('.')
        side = '.'+side
        weights = None
        if primary == "Spine" and v.index in neck:
            if z < 165:
                weights = ("Spine", "Neck", ease(z,157,165))
            else:
                weights = ("Neck", "Head", ease(z,165,173))
        elif primary == "Spine" and z < 114:
            weights = ("Pelvis", "Spine", ease(z,106,114))
        elif part == "UpperArm" and z > 142:
            weights = ("Spine", primary, ease(abs(x),16,27))
        elif part in ["UpperArm", "Forearm"] and 115 <= z <= 128:
            weights = ("Forearm"+side, "UpperArm"+side, ease(z,115,128))
        elif part in ["Forearm", "Hand"] and 90 <= z <= 99:
            weights = ("Hand"+side, "Forearm"+side, ease(z,90,99))
        elif part == "Thigh" and z > 83:
            weights = (primary, "Pelvis", ease(z,83,99))
        elif part in ["Thigh", "Shin"] and 40 <= z <= 59:
            weights = ("Shin"+side, "Thigh"+side, ease(z,40,59))
        elif part in ["Shin", "Boot"] and z < 27:
            weights = ("Boot"+side, "Shin"+side, ease(z,10,27))
        if weights:
            start, end, factor = weights
            groups[primary].remove([v.index])
            if factor < 1:
                groups[start].add([v.index], 1-factor, 'REPLACE')
            if factor > 0:
                groups[end].add([v.index], factor, 'REPLACE')
    ob.parent = rig
    armature = ob.modifiers.new("Pose", "ARMATURE")
    armature.object = rig
    armature.use_deform_preserve_volume = True
    return rig


def study(ob, name, folder):
    folder.mkdir(parents=True, exist_ok=True)
    scene=bpy.context.scene
    scene.world=bpy.data.worlds.new("Backdrop")
    scene.world.color=(.09,.105,.127)
    scene.render.engine="CYCLES"
    scene.cycles.samples=28
    scene.cycles.use_denoising=False
    scene.render.resolution_x=540
    scene.render.resolution_y=780
    scene.render.resolution_percentage=100
    bpy.ops.object.camera_add(location=(1,-4.47,1.57))
    cam=scene.camera=bpy.context.object
    cam.data.type="ORTHO"
    cam.data.ortho_scale=2.13 if name=="priest" else 2.34
    origin=Vector((0,0,.97 if name=="priest" else .74))
    if name=="gargoyle":
        cam.location=(3,-3.77,2.11)
        scene.render.resolution_x=780
    cam.rotation_euler=(origin-cam.location).to_track_quat('-Z','Y').to_euler()
    for xyz,energy,color,size in [((-2,-2,3),210,(1,.79,.66),1.76),((2,1,3),390,(.61,.76,1),1.13),
                                  ((1,-2,2),65,(.85,.89,1),1.95)]:
        bpy.ops.object.light_add(type='AREA', location=xyz)
        light=bpy.context.object
        light.data.energy=energy
        light.data.color=color
        light.data.size=size
        light.rotation_euler=(origin-light.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active=ob
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/(name+".blend")))
    scene.render.filepath=str(folder/(name+".png"))
    bpy.ops.render.render(write_still=True)
    if name=="priest":
        cam.location=(-1.6,-4.41,1.91)
        cam.data.ortho_scale=.52
        cam.rotation_euler=(Vector((0,0,1.72))-cam.location).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(folder/"face.png")
        bpy.ops.render.render(write_still=True)


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument('--studio',type=Path)
    args = cli.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for name,build in [("priest",priest),("gargoyle",gargoyle)]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        model=build()
        model.select_set(True)
        bpy.context.view_layer.objects.active=model
        dest=Path(__file__).resolve().parents[2]/'assets'/(name+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(dest), export_format='GLB',use_selection=True,
                                  export_yup=True,export_texcoords=False,export_tangents=False,
                                  export_animations=False,export_extras=False)
        print(name,len(model.data.vertices),dest.stat().st_size)
        if args.studio:
            if name == "priest":
                rig_priest(model)
            study(model,name,args.studio.resolve())


if __name__ == '__main__':
    main()
