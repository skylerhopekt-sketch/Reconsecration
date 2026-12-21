"""Regenerate the scattered-item library in Blender 4.3+.

    blender -b --factory-startup --python-exit-code 1 -P items.py

Place meshkit.py in this directory or the adjacent source/ directory.
The Blender file is an arranged contact sheet. GLB nodes spawn at the origin.
"""
import sys, os, json, math
from pathlib import Path
from random import Random
from math import cos, sin, pi, tau, sqrt
import bpy
import numpy as np
from mathutils import Vector
here=Path(__file__).resolve().parent
sys.path[:0]=[str(here),str(here.parent/'source'),str(here.parent.parent/'work/build/source')]
from meshkit import Geometry

# Each entry occupies one tile in a shared, packed patina texture.
palette={
    'cream':'e6daba', 'bone':'c9b690', 'oat':'c79661', 'earth':'795840',
    'soil':'44332a', 'ink':'262523','inkblue':'33475c','turquoise':'377773',
    'cherry':'bd3830','wine':'702521','mustard':'e4af4d','fern':'526646',
    'glass':'2c6351','bag':'2c3138','jade':'8aa99a','boot':'594235',
    'steel':'acb5b6','alloy':'707879','blackiron':'464b4b','brass':'b08a51',
    'rust':'9b4b2d','copper':'c66c40','oxide':'457569','enamel':'8e3027'
}
shiny={'glass','bag','steel','alloy','blackiron','brass','rust','copper','oxide','enamel'}

def turn(g,y=0,x=0,z=0):
    def rot(v):
        a,b,c=v
        a,c=a*cos(y)+c*sin(y),-a*sin(y)+c*cos(y)
        b,c=b*cos(x)-c*sin(x),b*sin(x)+c*cos(x)
        return a*cos(z)-b*sin(z),a*sin(z)+b*cos(z),c
    g.v=[rot(p) for p in g.v]
    g.idx={p:i for i,p in enumerate(g.v)}

def lathe(g,rings,n=24,warp=None,closed=True):
    last=None
    for i,(z,r,m) in enumerate(rings):
        row=[]
        for j in range(n):
            a=j*tau/n
            rr,h=(r,z) if warp is None else warp(a,r,z)
            row.append((rr*cos(a),rr*sin(a),h))
        if last is not None:g.bridge(m,last,row)
        elif closed:g.face(m,row[::-1])
        last=row
    if closed:g.face(m,last)

def sticker(g,m,r,z,w,h,shape=None,ang=-pi/2):
    def p(x,y):return (r*cos(ang+x*w),r*sin(ang+x*w),z+y*h)
    if shape:
        g.face(m,[p(x,y) for x,y in shape])
    else:
        for i in range(12):
            x,y=i/12-.5,(i+1)/12-.5
            g.face(m,[p(x,-.5),p(y,-.5),p(y,.5),p(x,.5)])

def tube(g,m,pts,r,n=6):
    last=None
    for i,p in enumerate(pts):
        axis=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(0,i-1)])).normalized()
        u=axis.orthogonal().normalized() if last is None else (u-u.dot(axis)*axis).normalized()
        v=axis.cross(u)
        row=[tuple(Vector(p)+r*(u*cos(k*tau/n)+v*sin(k*tau/n))) for k in range(n)]
        if last:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face(m,last)

def ring(g,m,r1,r2,z,h,n=24):
    lathe(g,[(z,r1,m),(z,r2,m),(z+h,r2,m),(z+h,r1,m),(z,r1,m)],n,closed=False)

def prism(g,m,pts,z,h):
    area=sum(x*v-y*u for (x,y),(u,v) in zip(pts,pts[1:]+pts[:1]))
    pts=pts if area>0 else list(reversed(pts))
    a=[(x,y,z) for x,y in pts];b=[(x,y,z+h) for x,y in pts]
    g.face(m,a[::-1]);g.face(m,b);g.bridge(m,a,b)

def Bottle(g):
    lathe(g,[(0,.111,'glass'),(.016,.134,'glass'),(.052,.138,'glass'),(.135,.128,'glass'),
             (.152,.128,'mustard'),(.179,.129,'wine'),(.399,.129,'cream'),(.42,.129,'wine'),
             (.429,.128,'mustard'),(.583,.128,'glass'),(.65,.113,'glass'),(.704,.079,'glass'),
             (.748,.058,'glass'),(.858,.054,'glass'),(.864,.055,'mustard'),(.915,.055,'wine'),
             (.922,.056,'mustard'),(.936,.062,'glass'),(.951,.07,'glass'),(.984,.07,'glass'),
             (1,.061,'glass'),(1,.043,'glass'),(.968,.041,'glass'),(.941,.039,'ink')],28)
    for a in [0,pi/2,pi,-pi/2]:
        sticker(g,'fern',.131,.289,1.09,.142,ang=a)
        sticker(g,'mustard',.135,.289,.55,.115,[(0,.51),(-.41,0),(0,-.51),(.41,0)],a)
        for t in [-1,1]:sticker(g,'earth',.13,.29+.098*t,.86,.008,ang=a)
    turn(g,y=pi/2+.075,z=.23)

def PaperCup(g):
    lathe(g,[(0,.219,'bone'),(.028,.219,'bone'),(.041,.21,'cream'),(.097,.219,'cream'),
             (.118,.224,'turquoise'),(.131,.225,'mustard'),(.185,.236,'cream'),(.598,.314,'turquoise'),
             (.624,.32,'mustard'),(.64,.324,'cream'),(.682,.332,'cream'),(.69,.347,'bone'),
             (.718,.35,'bone'),(.734,.345,'cream'),(.743,.315,'ink'),(.772,.302,'ink'),
             (.779,.268,'boot'),(.761,.243,'ink'),(.77,.224,'ink')])
    for t in range(7):
        a=t*tau/7
        pts=[]
        for h,r,u in [(.224,.249,0),(.224,.249,.052),(.548,.311,.44),(.548,.311,.388)]:
            pts.append((r*cos(a+u),r*sin(a+u),h))
        g.face('jade',pts)
    g.torus('blackiron',(0,0,.773),.075,.011,16)
    tube(g,'cream',[(0,0,.758),(.008,.02,.893),(.042,.02,.973),(.143,.02,1.109)],.031,9)
    for k in range(4):
        g.rod('cherry',(.014+.029*k,.02,.895+.041*k),(.025+.029*k,.02,.912+.041*k),.032,8)
    turn(g,y=pi/2-.177,z=-.17)

def FoodCarton(g):
    # Torn clamshell and its perforated hinge.
    for s in (-1,1):
        a=[]
        for z,w,d in [(.021,.421,.334),(.215,.501,.397),(.235,.514,.409),(.236,.481,.382),(.053,.402,.313)]:
            y=s*.403
            b=[(-w+.04,y-d,z),(w-.04,y-d,z),(w,y-d+.04,z),(w,y+d-.04,z),
               (w-.04,y+d,z),(-w+.04,y+d,z),(-w,y+d-.04,z),(-w,y-d+.04,z)]
            if a:g.bridge('wine' if z==.215 else 'bone' if z!=.235 else 'cherry',a,b)
            else:g.face('oat',b[::-1])
            a=b
        g.face('cream',a)
    g.box('oat',(0,0,.221),(.836,.034,.031))
    for k in range(9):
        g.box('soil',(-.364+k*.091,0,.241),(.051,.033,.01))
    g.box('oat',(0,-.819,.226),(.255,.062,.019),.007)
    rng=Random(710)
    for i in range(24):
        x=rng.uniform(-.32,.32);y=rng.choice([-.396,.39])+rng.uniform(-.208,.208)
        g.ball('earth' if i%2 else 'oat',(x,y,.058),(rng.uniform(.015,.097),rng.uniform(.02,.075),.008),7)
    for i in range(8):
        g.box('mustard' if i%2 else 'oat',(rng.uniform(-.22,.23),-.424,.08+.005*i),
              (rng.uniform(.147,.38),.047,.049),.009,rot=rng.uniform(-1.6,1.6))
    turn(g,z=.67)

def OldBook(g):
    for z in [.027,.197]:
        g.box('wine',(0,0,z),(.731,1.05,.053),.012)
    for k in range(9):
        g.box('cream' if k%3 else 'bone',(.004,.004,.061+.015*k),(.679+.006*sin(k*7),1.01+.013*sin(k),.018),.006)
    g.box('boot',(-.35,0,.112),(.098,1.054,.217),.032)
    for y in [-.418,-.363,.363,.419]:
        g.box('brass',(-.348,y,.111),(.106,.032,.231),.009)
    for s in [-1,1]:
        for d in [0,.031]:
            g.box('brass',(.026+(.278-d)*s,0,.226),(.009,.909-2*d,.006))
            g.box('brass',(.026,(.454-d)*s,.226),(.556-2*d,.009,.006))
        for q in [-1,1]:
            g.box('brass',(.026+.24*s,.415*q,.228),(.043,.043,.007),.003,pi/4)
    for y in [.278,.224,-.303]:
        g.box('oat',(.017,y,.228),(.334 if y>.26 else .194,.021,.008))
    g.torus('brass',(.02,-.027,.227),.145,.009,24)
    for j in range(8):
        a=j*tau/8
        g.face('brass',[(.02+r*cos(a+t),-.027+r*sin(a+t),.23) for r,t in [(.021,0),(.055,-.272),(.129,0),(.055,.272)]])
    g.box('fern',(.174,-.497,.087),(.081,.33,.012),rot=.073)
    turn(g,z=-.321)

def Rag(g):
    rng=Random(221)
    # A crumpled check cloth with a torn hem, sagging over itself.
    prev=None
    for j in range(22):
        row=[]
        for k in range(24):
            x=k/23-.5;y=(j/21-.5)*.784
            z=.086+.070*cos(x*8+y*5)+.052*cos(x*26-y*5)+.019*sin(x*54+y*16)
            row.append((x+.063*sin(9*y+2*x),y+.061*sin(14*x+2*y)+.038*sin(21*y),z+.017*sin(28*y-7*x)))
        if prev:
            for k in range(23):
                m='fern' if (j//4+k//4)%2 else 'turquoise'
                if j in (2,20) or k in (1,21):m='cream'
                elif j%4==0 or k%4==0:m='jade'
                elif rng.random()<.05:m='soil'
                g.face(m,[prev[k],prev[k+1],row[k+1],row[k]])
            if j%2:
                x,y,z=row[0]
                tube(g,'bone',[(x,y,z),(x-.048,y,z*.71),(x-.072,y+.046,.012)],.005,4)
        prev=row
    turn(g,z=.2)

def TrashBag(g):
    prev=None
    for z,r,f in [(0,.269,.08),(.063,.362,.067),(.174,.414,.082),(.322,.436,.095),
                  (.473,.411,.138),(.626,.344,.148),(.746,.247,.228),(.813,.153,.211),
                  (.874,.043,.214),(.899,.056,.164),(.933,.049,.205),(1,.115,.403)]:
        row=[]
        for j in range(36):
            a=j*tau/36
            t=a+.165*z+.067*cos(z*4)
            u=r*(1+f*(sin(9*t)+.41*cos(14*t)+.54*sin(5*t+2))+.081*sin(3*t+5*z))
            row.append((u*cos(a)+.107*z*z,.92*u*sin(a),z+.027*sin(6*t)*min(1,z*5)))
        if prev:g.bridge('bag',prev,row)
        else:g.face('bag',row[::-1])
        prev=row
    g.face('ink',row)
    g.torus('mustard',(.086,0,.896),.062,.016,18)
    for q in [-1,1]:
        tube(g,'mustard',[(.088,0,.896),(.094+.145*q,-.078,.843),(.101+.173*q,-.122,.779)],.011,5)

def Newspaper(g):
    rng=Random(328)
    for j in range(13):
        g.box('bone' if j%3 else 'cream',(rng.uniform(-.021,.022),0,.013+j*.009),(.66,.939,.013),.004,rot=rng.uniform(-.078,.079))
    g.box('cream',(0,0,.142),(.68,.95,.031),.011)
    for y,h in [(.438,.013),(.287,.015),(.257,.005),(-.433,.009)]:g.box('ink',(0,y,.159),(.608,h,.005))
    for i in range(14):
        x=-.276+i*.042
        g.box('ink',(x,.366,.159),(.031,.086+.02*cos(i*4),.006))
    for i in range(3):
        x=(i-1)*.201
        if i<2:g.box('ink',(x+.098,-.079,.159),(.004,.701,.005))
        for k in range(26):
            if i<2 and k<11:continue
            w=rng.uniform(.112,.18)
            g.box('inkblue',(x-.088+w/2,.216-k*.024,.159),(w,.009,.005))
    g.box('inkblue',(-.104,.102,.159),(.381,.249,.008))
    for j in range(12):
        g.box('alloy',(-.271+.031*j,.074,.164),(.023,.095+.071*sin(j*2.6),.006))
    for x in [-.156,.176]:
        g.box('earth',(x,0,.086),(.018,.967,.174))
        g.box('oat',(x,0,.175),(.009,.96,.006))
    turn(g,z=.331)

def Carton(g):
    # Folded milk carton, ridged gable and battered corners.
    g.box('cream',(0,0,.353),(.471,.432,.706),.015)
    for s in [-1,1]:
        y=s*.216
        g.face('turquoise',[(-.237,y,.708),(.237,y,.708),(.237,0,.888),(-.237,0,.888)])
        g.face('bone',[(s*.234,-.216,.697),(s*.234,.216,.697),(s*.234,0,.887)])
        for z,h,m in [(.081,.121,'turquoise'),(.17,.017,'mustard'),(.581,.069,'turquoise'),(.646,.016,'mustard')]:
            g.box(m,(0,0,z),(.479,.439,h),.004)
        pts=[(.131*cos(k*tau/18),s*.219,.356+.139*sin(k*tau/18)) for k in range(18)]
        g.face('turquoise',pts[::-s])
        g.face('cream',[(-.071,s*.223,.335),(0,s*.223,.454),(.076,s*.223,.335),(0,s*.223,.297)])
    g.box('cream',(0,0,.922),(.473,.023,.083),.006)
    g.box('inkblue',(0,0,.946),(.478,.026,.016))
    turn(g,y=pi/2,z=.133)

def SodaCan(g):
    def dent(a,r,z):
        factor=max(0,1-abs(z-.45)*3.71)
        return r*(1-.236*factor*(.5+.5*cos(3*a+.4))),z+.032*factor*cos(5*a)
    lathe(g,[(0,.187,'alloy'),(.023,.221,'steel'),(.063,.221,'steel'),(.106,.256,'cherry'),
             (.162,.257,'cream'),(.194,.257,'mustard'),(.358,.256,'cherry'),(.451,.256,'cherry'),
             (.531,.256,'cherry'),(.651,.256,'cherry'),(.723,.256,'cherry'),(.779,.256,'wine'),
             (.806,.256,'cream'),(.874,.256,'cherry'),(.945,.219,'cherry'),(.959,.219,'steel'),
             (.964,.234,'steel'),(.988,.234,'steel'),(1,.227,'steel'),(1,.204,'steel'),(.977,.195,'alloy')],26,dent)
    for k in range(4):
        a=k*tau/4
        sticker(g,'cream',.268,.552,.811,.396,[(-.27,.47),(.304,.47),(.014,.086),(.326,.086),(-.34,-.48),(-.091,-.079),(-.39,-.079)],a)
    g.ball('ink',(0,-.083,.982),(.067,.092,.008),12)
    g.torus('steel',(0,.071,.995),.059,.018,14)
    g.box('steel',(0,.004,.996),(.063,.09,.024),.006)
    g.cyl('blackiron',(0,0,1.016),.024,.023,12)
    turn(g,y=pi/2-.014,z=.327)

def TinCan(g):
    lathe(g,[(0,.277,'steel'),(.027,.314,'steel'),(.057,.307,'alloy'),(.123,.303,'alloy'),
             (.182,.303,'wine'),(.432,.303,'mustard'),(.49,.303,'wine'),(.658,.303,'alloy'),
             (.671,.319,'steel'),(.71,.319,'steel'),(.717,.281,'rust'),(.653,.277,'alloy'),
             (.104,.277,'alloy'),(.097,.253,'soil')],26)
    for z in [.078,.114,.527,.568,.609,.647]:g.torus('steel',(0,0,z),.304,.008,22)
    for j in range(4):
        a=j*pi/2
        sticker(g,'wine',.309,.309,.861,.196,[(-.49,-.33),(-.213,-.143),(.037,-.31),(.311,-.239),(.45,0),(.311,.22),(.073,.327),(-.219,.141),(-.49,.358)],a)
    # Lid folded back, attached on its last hinge.
    axis=(0,-.576,.818)
    p=(0,.412,.911)
    g.rod('steel',p,tuple(p[k]+axis[k]*.018 for k in range(3)),.292,24)
    g.rod('alloy',tuple(p[k]+axis[k]*.019 for k in range(3)),tuple(p[k]+axis[k]*.025 for k in range(3)),.25,24)
    g.box('steel',(0,.264,.722),(.131,.076,.113),.015)
    for j in range(9):
        a=j*tau/9
        g.ball('rust',(.26*cos(a),.26*sin(a),.107),(.038,.026,.018),7)
    turn(g,z=.25)

def Pipe(g):
    lathe(g,[(0,.114,'blackiron'),(0,.194,'rust'),(.039,.194,'alloy'),(.052,.163,'rust'),(.083,.159,'rust'),
             (.118,.147,'blackiron'),(.599,.147,'rust'),(.654,.16,'rust'),(.695,.16,'alloy'),(.705,.169,'blackiron'),
             (.833,.169,'rust'),(.853,.155,'blackiron'),(.991,.155,'rust'),(.991,.112,'steel'),(0,.114,'blackiron')],18,closed=False)
    for z in [.902,.926,.95,.974]:g.torus('alloy',(0,0,z),.156,.009,16)
    for j in range(6):
        a=j*pi/3
        g.rod('blackiron',(.152*cos(a),.152*sin(a),.766),(.199*cos(a),.199*sin(a),.766),.047,6)
    turn(g,y=pi/2+.027,z=-.261)

def Pan(g):
    def warp(a,r,z):
        d=max(0,cos(3*a-1))**14
        return r-z*.18*d,z-.16*z*(d+.21*cos(a*7))
    lathe(g,[(0,.312,'blackiron'),(.026,.351,'blackiron'),(.061,.377,'alloy'),(.207,.407,'enamel'),
             (.246,.429,'steel'),(.264,.409,'steel'),(.252,.386,'steel'),(.096,.354,'blackiron'),
             (.053,.319,'blackiron'),(.048,.292,'ink')],32,warp)
    g.box('alloy',(.449,0,.161),(.268,.121,.078),.017)
    g.box('boot',(.821,0,.162),(.526,.149,.128),.043)
    g.box('brass',(.62,0,.162),(.036,.154,.132),.023)
    for x in [.682,1.011]:
        g.cyl('brass',(x,0,.226),.019,.013,10)
    g.torus('alloy',(1.117,0,.147),.061,.014,12)
    for y in [-.066,.066]:
        g.ball('steel',(.354,y,.149),(.026,.023,.021),8)
    turn(g,z=.331)

def CopperCoil(g):
    for k in range(2):
        path=[]
        for j in range(149):
            a=tau*j/27
            r=.302+.05*k+.016*sin(1.2*a)+.018*cos(.74*a)
            path.append((r*cos(a),r*.939*sin(a),.031+j*.0019+.018*sin(1.71*a+.79*k)))
        path.extend([(path[-1][0],-.246,.259),(-.291+.112*k,-.401,.103),(-.153+.11*k,-.445,.029)])
        tube(g,'copper' if k else 'rust',path,.023,6)
    for a in (.736,3.032):
        for b in (-.063,.063):
            pts=[]
            for j in range(17):
                r=.322+.106*sin(j*tau/16)
                pts.append((r*cos(a+b),r*sin(a+b),.166+.178*cos(j*tau/16)))
            tube(g,'oxide',pts,.016,5)

def Gear(g):
    ring(g,'rust',.28,.43,.025,.114,30)
    ring(g,'alloy',.284,.334,.136,.023,30)
    ring(g,'rust',.079,.158,.0,.206,18)
    ring(g,'alloy',.079,.13,.206,.012,18)
    for j in range(20):
        a=j*tau/20
        if j==4:continue
        g.box('rust',(.454*cos(a),.454*sin(a),.083),(.116,.085,.114),.013,rot=a)
    for j in range(6):
        a=j*pi/3
        g.box('blackiron',(.221*cos(a),.221*sin(a),.079),(.211,.079,.073),.009,rot=a)
        g.cyl('steel',(.36*cos(a),.36*sin(a),.147),.026,.025,6)

def Wrench(g):
    top=[(-.347,.104),(-.261,.046),(.305,.055),(.363,.084),(.457,.123),(.56,.092),(.62,.019),(.49,.035),(.436,-.019),(.448,-.073),(.554,-.099),(.468,-.134),(.373,-.091),(.288,-.054),(-.227,-.047),(-.336,-.114),(-.43,-.155),(-.525,-.117),(-.566,-.037),(-.435,-.066),(-.372,-.014),(-.401,.059),(-.55,.108),(-.512,.154),(-.416,.173)]
    prism(g,'alloy',top,0,.055)
    g.box('blackiron',(.017,0,.055),(.565,.069,.009),.003)
    g.box('steel',(.023,0,.062),(.454,.034,.009),.004)
    for s in [-1,1]:
        g.cyl('rust',(.331*s,0,.062),.042,.016,8)
        g.cyl('blackiron',(.331*s,0,.071),.024,.015,6)
    for j in range(10):
        g.box('alloy',(-.11+j*.026,0,.069),(.011,.022,.004))
    turn(g,z=.55)

def Handwheel(g):
    g.torus('enamel',(0,0,.068),.42,.06,34)
    for i in range(6):
        a=i*tau/6
        pts=[((.063+j*.043)*cos(a+j*.044),(.063+j*.043)*sin(a+j*.044),.105-.005*j) for j in range(9)]
        tube(g,'enamel',pts,.032,7)
        g.ball('rust',pts[-1],(.066,.06,.051),8)
    g.cyl('enamel',(0,0,.088),.129,.169,12,.112)
    g.cyl('alloy',(0,0,.19),.086,.062,6)
    g.cyl('blackiron',(0,0,.226),.053,.013,10)
    g.box('steel',(0,0,.241),(.053,.049,.036),.004)

items=[
    (Bottle,'Old bottle',.356),(PaperCup,'Paper cup',.273),(FoodCarton,'Takeout box',.386),
    (OldBook,'Waterlogged book',.356),(Rag,'Oily rag',.399),(TrashBag,'Rubbish sack',.516),
    (Newspaper,'Old newspapers',.376),(Carton,'Milk carton',.312),(SodaCan,'Drink can',.26),
    (TinCan,'Food tin',.264),(Pipe,'Rusted pipe',.426),(Pan,'Dented pan',.474),
    (CopperCoil,'Copper wire',.346),(Gear,'Rusted gear',.382),(Wrench,'Old wrench',.407),
    (Handwheel,'Valve wheel',.388)
]

def atlas():
    """Paint aged base colour variations directly into a packed Blender image."""
    rng=np.random.default_rng(22784)
    n=144
    pix=np.ones((4*n,6*n,4),np.float32)
    y,x=np.mgrid[0:n,0:n]
    def field(width):
        sample=rng.normal(size=(width+1,width+1))
        v,u=np.mgrid[0:width:complex(0,n+1),0:width:complex(0,n+1)][:,:-1,:-1]
        a=u.astype(int);b=v.astype(int)
        u-=a;v-=b
        return ((1-u)*(1-v)*sample[b,a]+u*(1-v)*sample[b,a+1]+
                (1-u)*v*sample[b+1,a]+u*v*sample[b+1,a+1])
    for j,(m,c) in enumerate(palette.items()):
        base=np.array([int(c[i:i+2],16)/255 for i in (0,2,4)])
        stains=.48*field(4)+.33*field(9)+.21*field(18)+.21*field(42)+.18*field(n)
        dark=np.clip((stains-.25)*.83,0,.76)
        pattern=(1.-dark)*(.985+field(72)*.038+field(n)*.044+field(11)*.042)
        rgb=pattern[:,:,None]*base+dark[:,:,None]*np.array([.164,.084,.04])
        if m in shiny:
            for k in range(20):
                xx,yy=rng.uniform(0,n,2)
                slope=rng.uniform(-1,1)
                mask=(abs(y-yy-slope*(x-xx))<rng.uniform(.25,.88))&(abs(x-xx)<rng.uniform(1,14))
                rgb[mask]*=rng.uniform(.48,1.59)
        if m in ('paper','bone','oat','ink','inkblue','fern','turquoise','cream','jade'):
            rgb[::3]*=.962
            rgb[:,::3]*=.959
        a=(j%6)*n;b=(j//6)*n
        rgb=rgb.clip(0,1)
        pix[b:b+n,a:a+n,:3]=np.where(rgb>.04045,((rgb+.055)/1.055)**2.4,rgb/12.92)
    img=bpy.data.images.new('Aged surfaces',width=6*n,height=4*n,alpha=False,float_buffer=True)
    img.colorspace_settings.name='Linear Rec.709'
    img.pixels.foreach_set(pix.ravel())
    img.filepath_raw=str(here/'_patina.png')
    img.file_format='PNG'
    img.save()
    src=bpy.data.images.load(str(here/'_patina.png'),check_existing=False)
    src.name='Aged surfaces'
    src.pack()
    bpy.data.images.remove(img)
    (here/'_patina.png').unlink()
    mats=[]
    for name,r,m in [('Fibre',.79,.0),('Weathered metal',.435,.46),('Glazed',.276,.146)]:
        a=bpy.data.materials.new(name)
        a.use_nodes=True
        nt=a.node_tree
        bs=nt.nodes.get('Principled BSDF')
        bs.inputs['Roughness'].default_value=r
        bs.inputs['Metallic'].default_value=m
        tex=nt.nodes.new('ShaderNodeTexImage')
        tex.image=src
        tex.location=(-530,284)
        nt.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
        mats.append(a)
    return mats

def add(g,key,size,mats):
    v=np.asarray(g.v)
    lo,hi=v.min(0),v.max(0)
    ref=(lo+hi)/2
    ref[2]=lo[2]
    v=(v-ref)*(size/max(hi-lo))
    mesh=bpy.data.meshes.new(key)
    mesh.from_pydata(v.tolist(),[],g.f)
    mesh.update()
    uv=mesh.uv_layers.new(name='Patina')
    used={}
    for p,m in zip(mesh.polygons,g.m):
        idx=2 if m in ('glass','bag') else int(m in shiny)
        if idx not in used:
            used[idx]=len(used)
            mesh.materials.append(mats[idx])
        p.material_index=used[idx]
        axis=max(range(3),key=lambda k:abs(p.normal[k]))
        j=list(palette).index(m)
        for i in p.loop_indices:
            x,y,z=v[mesh.loops[i].vertex_index]/size
            a,b=(y,z-.5) if axis==0 else ((x,z-.5) if axis==1 else (x,y))
            uv.data[i].uv=((j%6+.5+.94*a)/6,(j//6+.5+.94*b)/4)
    mesh.validate(clean_customdata=False)
    mesh.update()
    ob=bpy.data.objects.new(key,mesh)
    bpy.context.scene.collection.objects.link(ob)
    return ob

def render(scene,arranged):
    scene.render.engine='CYCLES'
    scene.cycles.samples=8
    scene.cycles.use_denoising=False
    scene.cycles.max_bounces=3
    scene.render.resolution_x=1400
    scene.render.resolution_y=1136
    scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Sky')
    scene.world.color=(.205,.236,.28)
    bpy.ops.mesh.primitive_plane_add(size=17,location=(0,0,-.001))
    plane=bpy.context.object
    mat=bpy.data.materials.new('Slate')
    mat.diffuse_color=(.048,.059,.063,1.)
    plane.data.materials.append(mat)
    for p,size,watts,col in [((-1.2,-1.4,2.76),2.1,158,(1,.832,.68)),((1.68,.63,2.87),1.35,181,(.614,.762,1))]:
        bpy.ops.object.light_add(type='AREA',location=p)
        o=bpy.context.object
        o.data.size=size;o.data.energy=watts;o.data.color=col
        o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(.28,-4.0,5.46))
    cam=bpy.context.object
    cam.data.type='ORTHO';cam.data.ortho_scale=2.48
    cam.rotation_euler=(Vector((0,0,.14))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.camera=cam
    scene.render.filepath=str(here/'preview.png')
    bpy.ops.render.render(write_still=True)

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    mats=atlas()
    records=[]
    arranged=[]
    for i,(factory,title,size) in enumerate(items):
        key=factory.__name__
        g=Geometry(None)
        factory(g)
        ob=add(g,key,size,mats)
        kind='trash' if i<8 else 'scrap'
        records.append(dict(node=key,name=title,kind=kind))
        ob['category']=kind;ob['label']=title
        arranged.append(ob)
        print(key,len(g.f),sum(len(p)-2 for p in g.f))
    (here/'items.json').write_text(json.dumps(records,indent=2)+'\n')
    bpy.ops.export_scene.gltf(filepath=str(here/'items.glb'),export_format='GLB',export_cameras=False,export_lights=False,
                              export_animations=False,export_yup=True,export_image_format='AUTO',export_tangents=False)
    for i,ob in enumerate(arranged):
        ob.location=((i%4-1.5)*.58,(1.5-i//4)*.554,0)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                area.spaces.active.region_3d.view_distance=3.12
                area.spaces.active.shading.color_type='TEXTURE'
                area.spaces.active.overlay.show_overlays=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(here/'Items.blend'),compress=True)
    if os.getenv('PREVIEW'):render(scene,arranged)

if __name__=='__main__':main()
