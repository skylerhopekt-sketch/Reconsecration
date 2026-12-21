"""The side galleries. Distances are in metres.

Each local frame faces into its room. For example the plaster plane lies at
d = 0 and a cornice projects in the positive d direction. The west gallery
reflects the underlying plan, with its own finishes, seating and wall art.
"""

from math import cos, sin, pi, tau
from random import Random


class Frame:
    def __init__(self, g, side, x=0, y=0, forward=(0, 1)):
        self.g = g
        self.side = side
        self.x = x
        self.y = y
        self.fx, self.fy = forward
        self.name = "East" if side == 1 else "West"
        self.inlay = "brass" if side == 1 else "bronze"
        self.panel = "oak" if side == 1 else "walnut"

    def pt(self, u, d, z):
        return (self.side * (self.x + self.fy*u + self.fx*d),
                self.y - self.fx*u + self.fy*d, z)

    def group(self, name):
        self.g.group(self.name + " " + name)

    def box(self, mat, u, d, z, w, t, h, b=0, a=0, block=False):
        p = self.pt(u, d, z)
        if self.fx:
            w, t = t, w
        self.g.box(mat, p, (w, t, h), bevel=b, rot=a*self.side)
        if block:
            self.g.collision(p, (w, t, h))

    def cyl(self, mat, u, d, z, r, h, n=12, top=None):
        self.g.cyl(mat, self.pt(u,d,z), r, h, n=n, r2=top)

    def rod(self, mat, a, b, r, n=6):
        self.g.rod(mat, self.pt(*a), self.pt(*b), r, n=n)

    def bead(self, mat, u, d, z, r, h=None, n=8):
        self.g.ball(mat, self.pt(u,d,z), (r, r, r if h is None else h), n=n)

    def ring(self, mat, u, d, z, r, t, n=24):
        self.g.torus(mat, self.pt(u,d,z), r, t, n=n)

    def light(self, name, u, d, z, color, watts, size, reach):
        self.g.light(self.name+" "+name, self.pt(u,d,z), color, watts, size, reach)

    def art(self, mat, d, *pts):
        """Raised planar marquetry. Accept either winding of a convex polygon."""
        area = sum(a[0]*b[1] - a[1]*b[0] for a,b in zip(pts, pts[1:]+pts[:1]))
        if area*self.side > 0:
            pts = pts[::-1]
        self.g.face(mat, [self.pt(u,d,z) for u,z in pts])

    def frame(self, mat, u, d, z, w, h, thick, depth, bevel=0):
        for s in (-1,1):
            self.box(mat,u+s*(w-thick)*.5,d,z,thick,depth,h,bevel)
            self.box(mat,u,d,z+s*(h-thick)*.5,w-2*thick,depth,thick,bevel)


def broken_pane(f, u, d, z, w, h, seed):
    """Impact marks and branching fissures on the front of a glass pane."""
    rng=Random(seed)
    x=u+w*rng.uniform(-.26,.26)
    y=z+h*rng.uniform(-.27,.27)
    ring=[]
    for i in range(13):
        a=tau*i/13+rng.uniform(-.137,.137)
        p,q=cos(a),sin(a)
        limit=min(((u-x)+w*.494*(1 if p>0 else -1))/p,
                  ((z-y)+h*.494*(1 if q>0 else -1))/q)
        radius = min(w*rng.uniform(.028,.106),limit*.23)
        pt = (x+radius*p,y+radius*q)
        ring.append(pt)
        endpoint=(x+limit*p,y+limit*q)
        mid=(x+(limit*.416)*p,y+(limit*.416)*q)
        corner=(mid[0]-.019*q,mid[1]+.019*p)
        f.rod("black", (pt[0],d,pt[1]), (corner[0],d,corner[1]), .004,4)
        f.rod("ash", (corner[0],d,corner[1]), (endpoint[0],d,endpoint[1]), .0024,4)
        if i%3:
            f.art("crystal",d+.001,pt,corner,(corner[0]+.015*q,corner[1]-.015*p))
        if i%2:
            f.rod("ash",(corner[0],d,corner[1]),(mid[0]-.037*q+limit*.129*p,d,mid[1]+.037*p+limit*.129*q),.0019,4)
    for i,p in enumerate(ring):
        f.art("black",d+.002,(x,y),ring[i-1],p)
        if i%2:
            f.rod("steel",(p[0],d,p[1]),(ring[i-1][0],d,ring[i-1][1]),.006,4)


def batten(f,mat,d,a,b,width,fix=True):
    """Solid diagonal plank with nails seated in the exposed face."""
    x,z=a
    u,v=b
    l=((x-u)**2+(z-v)**2)**.5
    p,q=(u-x)/l,(v-z)/l
    h=width/2
    points=[(x+h*q,z-h*p),(u+h*q,v-h*p),(u-h*q,v+h*p),(x-h*q,z+h*p)]
    f.art(mat,d,*points)
    front=[f.pt(x,d,z) for x,z in points]
    back=[f.pt(x,d-.036,z) for x,z in points]
    f.g.face(mat,back[::f.side])
    for i in range(4):
        f.g.face(mat,[front[i-1],front[i],back[i],back[i-1]][::f.side])
    if fix:
        for t in (.071,.938):
            for k in [-.29,.29]:
                X=x+t*(u-x)-k*width*q
                Y=z+t*(v-z)+k*width*p
                f.rod("rust",(X,d-.009,Y),(X,d+.006,Y),.014,6)
                f.rod("iron",(X,d+.004,Y),(X,d+.009,Y),.009,6)


def spall(f,u,top,size,seed):
    """Failed plaster and fine fissures, at the point where rain tracks in."""
    rng=Random(seed)
    x,z=u,top-.23*size
    # Chips at the edge of a weathered patch reveal three strata below.
    for i in range(8):
        a,b=x+rng.uniform(-.15,.15)*size,z+rng.uniform(-.27,.095)*size
        r=rng.uniform(.04,.177)*size
        rad=[rng.uniform(.43,1.33) for k in range(17)]
        for layer,(ratio,mat) in enumerate([(1.25,"stone3"),(1.01,"stone2"),(.81,"rag" if i%2 else "leak")]):
            ring=[(a+r*ratio*p*cos(k*tau/17),b+r*ratio*p*.81*sin(k*tau/17)) for k,p in enumerate(rad)]
            d=.0023+.0018*layer+.00014*i
            for k in range(17):
                f.art(mat,d,(a,b),ring[k-1],ring[k])
    for i in range(3):
        x=u+rng.uniform(-.155,.155)*size
        y=z-rng.uniform(.036,.155)*size
        heading=rng.uniform(-.043,.043)
        for j in range(14):
            nx=x+size*(heading+rng.uniform(-.072,.072))
            ny=y-size*rng.uniform(.026,.11)
            if ny<1.16: break
            f.rod("ash",(x,.009,y),(nx,.009,ny),.0046*(1-.061*j),4)
            if j in [1,4,7]:
                ex,ey=x+size*rng.uniform(-.087,.076),y-size*.043
                f.rod("ash",(x,.009,y),(ex,.009,ey),.0024,4)
                f.rod("ash",(ex,.009,ey),(ex+.065*size,.009,ey-.047*size),.0015,4)
            x,y=nx,ny


def open_lath(f,u,z,width,height):
    # The raised panel has fallen away, revealing the backing and bent nails.
    f.box("ash",u,.042,z,width,.013,height)
    for i in range(5):
        y=z+(i-2)*height*.189
        if i in (1,3):
            f.box("leak",u,.058,y,width-.021,.024,height*.163)
        else:
            f.box("oak",u-width*.177,.058,y,width*.632,.024,height*.155)
            f.art("walnut",.071,(u+.121*width,y-height*.076),(u+.121*width,y+height*.076),(u+width*.259,y+.004))
        for k in (-1,1):
            f.rod("iron",(u-.426*width,.061,y+k*.019),(u-.426*width,.081,y+k*.019),.007,6)
    batten(f,"walnut",.147,(u-width*.519,z+height*.46),(u+width*.387,.018),.04,False)


def shell(f, mid, span, height, bays, feature=None, hallway=False):
    """A straight span with a continuous wainscot and a built-up crown."""
    f.box("plaster",mid,-.1,height/2,span,.2,height,block=True)
    f.box(f.panel,mid,.015,.54,span,.04,1.08)
    # Shadow gaps run beneath the broad plaster coves and the dado.
    for z,h,depth,mat in [
        (.079,.155,.102,"walnut"), (.174,.033,.088,"brass"),
        (.211,.043,.064,"oak"), (.942,.106,.058,"walnut"),
        (1.007,.024,.072,"gold"), (1.04,.046,.085,"oak"),
        (1.084,.047,.11,"walnut"), (1.117,.02,.068,"bronze"),
        (height-.32,.037,.052,"ivory"), (height-.267,.069,.073,"ivory"),
        (height-.214,.032,.082,"brass"), (height-.172,.05,.123,"limestone"),
        (height-.113,.068,.155,"ivory"), (height-.046,.078,.21,"ivory"),
    ]:
        f.box(mat,mid,depth*.5,z,span,depth,h)
    bw = span/bays
    for i in range(bays):
        u = mid + (i+.5-bays/2)*bw
        for off in [-bw*.25,bw*.25]:
            f.frame("walnut", u+off,.044,.558,bw*.5-.119,.604,.036,.033)
            f.frame(f.inlay, u+off,.044,.558,bw*.5-.193,.53,.011,.022)
        if hallway and ((f.fy==f.side and i==1) or (f.fy!=f.side and i==3)):
            open_lath(f,u-bw*.25,.56,bw*.5-.141,.59)
        # A repeating plaster field, interrupted by one focal panel.
        if i == bays//2 and feature is not None:
            feature(f,u)
        else:
            z = (height+.76)*.5
            f.frame("ivory",u,.024,z,bw-.42,height-1.81,.055,.051,.009)
            f.frame(f.inlay,u,.026,z,bw-.566,height-1.956,.012,.021)
            if (hallway and i==0) or (not hallway and i==bays-1):
                spall(f,u+.365*f.side,height-.344,1.24 if hallway else 1.624,
                      int(73*f.x+35*f.y+17*i+f.side))
            if hallway:
                if i==0:
                    lozenge(f,u,.049,2.3,.33,.56)
                else:
                    # Mirrored surfaces, set deep in walnut and gilt.
                    f.box("walnut",u,.039,2.275,1.15,.076,1.69,.012)
                    f.box("mirror",u,.079,2.275,1.028,.015,1.56)
                    f.frame("brass",u,.093,2.275,1.08,1.621,.033,.043,.007)
                    f.frame("ivory",u,.088,2.275,1.156,1.697,.013,.022)
                    if i==1 or f.fy==f.side:
                        broken_pane(f,u,.093,2.275,1.014,1.546,seed=423+i+f.fy*14+f.side)
                    for k in (-1,1):
                        f.box("bronze",u+.473*k,.091,2.275,.009,.013,1.54)
                        f.box("bronze",u,.091,2.275+.702*k,1.015,.013,.009)
            elif bays > 1:
                lozenge(f,u,.042,3.47,.14,.29)
    if bays > 1:
        for i in range(1,bays):
            u=mid + (i-bays*.5)*bw
            pilaster(f,u,height)


def pilaster(f,u,height):
    # A fluted pilaster with a deep stepped capital.
    f.box("ivory",u,.068,height*.5,.26,.145,height-.08,.01)
    for offset in (-.077,0,.077):
        f.box("limestone",u+offset,.145,height*.5,.028,.017,height-1.05)
    for z,w,d,h,m in [
        (.094,.415,.219,.187,"marble"), (.249,.364,.195,.123,"ivory"),
        (.337,.379,.202,.049,"brass"), (.395,.319,.171,.066,"ivory"),
        (height-.584,.315,.168,.055,"brass"), (height-.518,.34,.177,.073,"ivory"),
        (height-.436,.392,.198,.085,"ivory"), (height-.372,.43,.215,.04,"brass"),
        (height-.29,.463,.231,.117,"marble")
    ]:
        f.box(m,u,d*.5,z,w,d,h)


def lozenge(f,u,d,z,w,h):
    for sign in (-1,1):
        for vertical in (-1,1):
            f.rod("brass", (u+sign*w,d,z), (u,d,z+vertical*h), .009)
        f.art("bronze",d+.003,(u,z+h*.74*sign),(u+.057,z),(u-.057,z))
        f.art("brass",d+.005,(u+w*.68*sign,z),(u,z+.062),(u,z-.062))
    f.art("gold",d+.007,(u,z+.094),(u+.044,z),(u,z-.094),(u-.044,z))


def casing(f, span):
    for k in [-1,1]:
        f.box("walnut",k*1.421,.056,1.649,.242,.139,3.298,.011)
        f.box("oak",k*1.418,.118,1.64,.13,.065,3.28,.01)
        for off in [-.084,.084]:
            f.box("brass",k*1.419+off,.133,1.636,.019,.04,3.27)
        f.box("marble",k*1.42,.102,.192,.344,.217,.384,.011)
        f.box("brass",k*1.42,.097,.406,.294,.189,.044)
        f.box("walnut",k*1.42,.099,3.186,.297,.205,.132,.01)
        f.box("brass",k*1.42,.113,3.226,.327,.216,.043)
    for h,w,d,z,m in [
        (.115,3.173,.183,3.3075,"walnut"),
        (.035,3.233,.221,3.3825,"brass"),
        (.115,3.113,.159,3.4575,"oak"),
        (.065,3.26,.206,3.5475,"walnut"),
        (.031,3.296,.223,3.5955,"brass"),
    ]:
        f.box(m,0,d/2,z,w,d,h,.006)
    # Diamond inlay across the header.
    for i in range(-5,6):
        u=i*.246
        f.art("brass",.164,(u-.086,3.458),(u,3.495),(u+.086,3.458),(u,3.421))
    if span > 4:
        f.frame("ivory",0,.032,4.091,2.84,.666,.044,.047)
        for k in (-1,1):
            f.box("brass",k*.78,.042,4.091,.95,.024,.018)
        lozenge(f,0,.045,4.091,.215,.231)


def floor(f,cx,cy,l,w):
    f.box("carpet",cx,cy,-.064,l,w,.128)
    # Woven borders. Thin surface inlays stop clear of the door threshold.
    for inset,b,m in [(.185,.128,"walnut"),(.194,.018,"brass"),(.27,.023,"oak"),(.325,.016,"brass")]:
        for s in (-1,1):
            f.box(m,cx,cy+s*(w/2-inset),.001+inset*.006,l,b,.003)
            if w > 4:
                f.box(m,cx+s*(l/2-inset),cy,.001+inset*.006,b,w-2*inset,.003)
    if w < 4:
        for i in range(23):
            x = cx+(i-11)*.5
            for s in (-1,1):
                f.box("brass",x,cy+s*(w/2-.45),.003,.086,.086,.003,a=pi/4)
                f.box("walnut",x,cy+s*(w/2-.45),.005,.054,.054,.002,a=pi/4)
    else:
        # An octagonal carpet medallion beneath the chandelier.
        for r,b,m in [(1.505,.043,"oak"),(1.45,.016,"brass"),(1.379,.018,"oak")]:
            for i in range(8):
                a=i*pi/4
                f.box(m,24.5+r*cos(a),17.5+r*sin(a),.002,b,2*r*.414214,.003,a=a)


def coffer(f,x,y,z,w,h):
    for shrink,t,high,mat in [
        (0,.158,.139,"ivory"), (.18,.035,.094,"brass"),
        (.254,.087,.067,"ivory"), (.43,.022,.034,"limestone")]:
        width,depth=w-shrink,h-shrink
        for k in [-1,1]:
            f.box(mat,x,y+k*(depth-t)/2,z-high*.5,width,t,high)
            f.box(mat,x+k*(width-t)/2,y,z-high*.5,t,depth-2*t,high)


def pendant(f,x,i,lit):
    y=17.5
    if not lit:
        # A stripped pendant leaves a length of slack armored cable.
        f.cyl("ivory",x,y,3.765,.28,.075,16,.31)
        f.cyl("rust",x,y,3.714,.174,.037,16,.146)
        f.cyl("black",x,y,3.688,.092,.034,12)
        for k in (-1,1):
            prev=(x,y+.011*k,3.681)
            for j in range(10):
                d=(j+1)*.068
                p=(x+.026*sin(9*d),y+.032*k+.061*sin(7*d),3.681-d*(1+k*.18))
                f.rod("iron" if k==1 else "black",prev,p,.009,6)
                prev=p
            f.rod("rust",prev,(prev[0]-.022,prev[1],prev[2]-.072),.005,5)
        return
    for z,r,h,up,m in [
        (3.765,.28,.075,.31,"ivory"),(3.71,.156,.042,.205,"brass"),
        (3.661,.082,.063,.133,"bronze"),(3.49,.021,.289,.021,"brass"),
        (3.34,.078,.088,.051,"bronze"),(3.22,.302,.16,.06,"brass"),
        (3.118,.327,.044,.322,"bronze"),
        (3.024,.281,.146,.31,"dim"),
        (2.92,.17,.062,.28,"dim"),
        (2.881,.137,.028,.172,"brass"),(2.844,.044,.054,.126,"bronze")]:
        f.cyl(m,x,y,z,r,h,16,up)
    for k in range(8):
        a=k*pi*.25
        c,s=cos(a),sin(a)
        f.rod("bronze",(x+.31*c,y+.31*s,3.1),(x+.285*c,y+.285*s,2.95),.011)
        f.rod("bronze",(x+.285*c,y+.285*s,2.95),(x+.165*c,y+.165*s,2.882),.011)
    f.bead("gold",x,y,2.809,.042,.054)
    if lit:
        f.light("passage pendant "+str(i+1),x,y,2.769,
                (1.0,.755,.482),88 if i!=2 else 72,.29,5.4)


def passage(g,side):
    f=Frame(g,side)
    f.group("Passage")
    floor(f,14,17.5,12,3.5)
    f.box("plaster",14,17.5,3.892,12,3.5,.184)
    for sign in (-1,1):
        wall = Frame(g,side,14,17.5-sign*1.75,(0,sign))
        # The transverse gallery branches into the smaller chambers.
        for k in (-1,1):
            shell(wall,3.65*k,4.7,3.8,2,hallway=True)
        wall.box("plaster",0,-.1,3.525,2.6,.2,.55,block=True)
        wall.box("ivory",0,.048,3.698,2.6,.105,.196)
        casing(wall,3.5)
    casing(Frame(g,side,8.305,17.5,(1,0)),3.5)
    casing(Frame(g,side,19.8,17.5,(-1,0)),3.5)
    for x in [8.025,20.0]:
        f.box("marble",x,17.5,.009,.28,2.6,.015,.004)
        for s in (-1,1):
            f.box("brass",x+.105*s,17.5,.017,.012,2.6,.003)
    for i,x in enumerate([10,14,18]):
        coffer(f,x,17.5,3.8,3.85,3.21)
        pendant(f,x,i,i!=(1 if side==1 else 2))


def transom(f,u):
    """Tall frosted clerestory with leaded sunrise fans."""
    z=2.91
    f.box("slate",u,.065,z,2.31,.13,2.981,.018)
    f.box("cold",u,.133,z,2.076,.018,2.757)
    for w,h,t,d,m in [
        (2.345,3.015,.089,.131,"marble"),(2.199,2.88,.069,.154,"walnut"),
        (2.097,2.778,.031,.16,"brass")]:
        f.frame(m,u,d,z,w,h,t,.068,.007)
    f.box("marble",u,.153,1.417,2.423,.315,.09,.013)
    for j in range(-4,5):
        f.box("bronze",u+j*.208,.156,z,.045 if j in (-2,2) else .016,.048,2.759)
    for j in range(-3,4):
        f.box("bronze",u,.157,z+j*.394,2.084,.046,.019)
    for k in (-1,1):
        for j in range(1,5):
            f.rod("brass",(u,.171,z+.04),(u+k*.208*j,.171,z+.788),.014)
            f.rod("brass",(u,.171,z-.04),(u+k*.208*j,.171,z-.788),.014)
    # A trace of colored glass in the frieze.
    for k in (-1,1):
        for j in range(-2,3):
            v = u+j*.416
            w = z+k*.986
            f.art("glass",.149,(v-.197,w),(v,w+.177),(v+.197,w),(v,w-.177))
    broken_pane(f,u,.148,z,2.01,2.6,seed=913+f.side)
    if f.side==1:
        batten(f,"walnut",.254,(u-1.191,2.347),(u+1.235,1.835),.211)
        batten(f,"oak",.258,(u-1.234,2.572),(u+1.217,2.235),.147)
        batten(f,"walnut",.302,(u-1.217,1.663),(u+1.232,3.429),.19)
    else:
        for i in range(3):
            batten(f,"walnut" if i%2 else "oak",.243,
                   (u-1.211,2.021+i*.267),(u+1.227,2.446+i*.255),.226)
        batten(f,"walnut",.283,(u-1.177,3.787),(u+1.243,1.761),.249)
        batten(f,"walnut",.325,(u-1.188,1.669),(u+1.244,3.402),.173)
    f.light("clerestory",u,.57,2.958,(.455,.68,1),205,.75,9.6)


def looking_glass(f,u):
    z=2.85
    f.box("walnut",u,.06,z,2.492,.12,2.965,.02)
    f.box("mirror",u,.126,z,2.32,.045,2.814)
    for width,height,t,d,m in [
        (2.496,2.969,.045,.148,"brass"),(2.44,2.92,.079,.139,"oak"),
        (2.312,2.812,.043,.148,"gold"),(2.207,2.707,.012,.155,"bronze")]:
        f.frame(m,u,d,z,width,height,t,.046,.005)
    for k in (-1,1):
        f.box("brass",u+.892*k,.157,z,.015,.021,2.772)
        f.box("brass",u,.157,z+1.15*k,2.279,.021,.015)
        for l in (-1,1):
            f.rod("gold",(u+.865*k,.16,z+1.345*l),(u+1.11*k,.16,z+1.1*l),.009)
    broken_pane(f,u,.154,2.85,2.276,2.771,seed=1773+f.side)
    f.box("oak",u,.159,1.337,2.636,.351,.088,.012)


def mountains(f,u):
    # An inlaid mountain landscape, cut from the same materials as the room.
    z=2.89
    f.box("walnut",u,.05,z,2.562,.101,2.925,.01)
    f.box("glass",u,.103,z,2.43,.019,2.80)
    f.frame("brass",u,.122,z,2.474,2.832,.042,.053,.008)
    f.frame("bronze",u,.114,z,2.572,2.94,.023,.049)
    for i in range(13):
        a=-pi/2+pi*i/12
        c,s=cos(a),sin(a)
        f.art("brass",.122,
            (u+.317*s-.018*c,3.201+.317*c+.018*s),
            (u+.973*s,3.201+.973*c),
            (u+.317*s+.018*c,3.201+.317*c-.018*s))
    f.art("gold",.121,*[(u+.282*cos(a*pi/16),3.201+.282*sin(a*pi/16)) for a in range(32)])
    for i,(p,w,h,m) in enumerate([(-.67,.515,3.019,"blue"),(.44,.744,3.064,"limestone"),(-.24,.906,3.358,"slate")]):
        d=.125+i*.004
        f.art(m,d,(u+p-w,2.303),(u+p,h),(u+p+w,2.303))
        f.art("ivory",d+.002,(u+p-w*.32,h-(h-2.303)*.32),(u+p,h),(u+p+w*.19,h-(h-2.303)*.19))
    f.art("mirror",.144,(u-1.202,2.324),(u+1.202,2.324),(u+1.202,1.511),(u-1.202,1.511))
    for k in (-1,1):
        f.art("green",.147,(u+1.199*k,2.662),(u,2.068),(u+1.199*k,1.799))
        for i in range(8):
            x=u+k*(.478+i*.085)
            tip = 2.37+i*.068+.128*sin(i*16+k)
            f.art("walnut",.149+.002*i,(x-.111,2.025),(x,tip),(x+.111,2.025))
    for i in range(9):
        f.box("brass",u+.032*sin(i*1.6),.153,2.218-i*.07,.164+i*.032,.004,.009)


def sconce(f,u,lit,number):
    """A cast brass wall lamp with a fluted opal shade."""
    f.box("bronze",u,.083,2.119,.165,.092,.515,.024)
    f.box("brass",u,.138,2.119,.112,.045,.434,.017)
    f.rod("brass",(u,.124,1.937),(u,.273,1.875),.024,8)
    f.rod("brass",(u,.273,1.875),(u,.378,1.934),.024,8)
    f.rod("brass",(u,.378,1.934),(u,.378,2.005),.024,8)
    for z,r,h,up,m in [
        (1.923,.024,.071,.051,"brass"), (1.993,.043,.07,.118,"bronze"),
        (2.046,.124,.038,.126,"brass"), (2.181,.109,.238,.141,"glow" if lit else "crystal"),
        (2.311,.144,.025,.142,"brass"), (2.336,.131,.03,.074,"ivory")]:
        f.cyl(m,u,.378,z,r,h,12,up)
    for i in range(6):
        a=i*pi/3
        p,q=cos(a),sin(a)
        f.rod("brass",(u+.108*p,.378+.108*q,2.052),(u+.142*p,.378+.142*q,2.307),.008)
    if lit:
        f.light("wall lamp "+str(number),u,.637,2.203,(1,.712,.397),43,.215,4.75)


def chandelier(f):
    """Pendant built in tiers around a turned central spindle."""
    x,y=24.5,17.5
    for z,r,h,top,m in [
        (4.951,.64,.101,.703,"ivory"),(4.888,.509,.034,.539,"brass"),
        (4.823,.293,.115,.412,"marble"),(4.723,.134,.1,.26,"brass"),
        (4.49,.031,.417,.031,"bronze"),(4.276,.149,.097,.051,"brass"),
        (4.16,.211,.151,.153,"crystal"),(4.062,.231,.051,.236,"brass"),
        (3.92,.076,.268,.205,"crystal"),(3.751,.107,.092,.066,"brass"),
        (3.581,.233,.23,.11,"crystal"),(3.431,.272,.071,.242,"gold"),
        (3.367,.315,.067,.316,"bronze"),(3.262,.142,.15,.316,"crystal"),
        (3.163,.101,.058,.153,"brass"),(3.083,.032,.13,.101,"crystal")]:
        f.cyl(m,x,y,z,r,h,24,top)
    f.bead("crystal",x,y,2.981,.073,.101,12)
    f.ring("brass",x,y,3.698,.847,.027,40)
    f.ring("bronze",x,y,3.603,.822,.015,40)
    for i in range(10):
        a=tau*i/10
        def radial(r,z):
            return (x+r*cos(a),y+r*sin(a),z)
        profile = [(.23,3.399),(.49,3.314),(.672,3.341),(.82,3.482),(.847,3.699)]
        for p,q in zip(profile,profile[1:]):
            f.rod("brass",radial(*p),radial(*q),.023,8)
        u,d,_=radial(.847,0)
        for z,r,h,top,m in [
            (3.718,.069,.079,.099,"gold"),(3.785,.047,.061,.047,"bronze"),
            (3.858,.031,.101,.032,"ivory")]:
            f.cyl(m,u,d,z,r,h,8,top)
        f.bead("glow" if f.side==1 or i%3==0 else "crystal",u,d,3.957,.046,.081)
        # Scalloped crystal chains between the arms.
        prev=(u,d,3.677)
        for j in range(1,7):
            b=a+tau*j/60
            z=3.677-.191*sin(j*pi/6)
            near=(x+.847*cos(b),y+.847*sin(b),z)
            f.rod("gold",prev,near,.006,5)
            if j<6:
                f.bead("crystal",*near,.029,.045,n=6)
            if j==3:
                f.cyl("crystal",near[0],near[1],z-.111,.008,.164,6,.046)
            prev=near
        prev=radial(.158,4.198)
        for j in range(1,7):
            near=radial(.158+.689*j/6,4.198-.5*j/6-.111*sin(j*pi/6))
            f.rod("brass",prev,near,.007,5)
            if j<6:
                f.bead("crystal",*near,.032,.047,n=6)
            prev=near
        # Inner drops frame the cut crystal globe.
        f.rod("gold",radial(.506,3.313),radial(.506,3.169),.007,5)
        u,d,_=radial(.506,0)
        f.cyl("crystal",u,d,3.101,.009,.159,6,.045)
        f.bead("crystal",u,d,3.182,.041,.051,n=6)
    f.light("chandelier",x,y,2.778,(1,.765,.531),152 if f.side==1 else 84,.731,7.9)


def chamber(g,side):
    f=Frame(g,side)
    f.group("Drawing Room" if side==1 else "Council Room")
    floor(f,24.5,17.5,9,9)
    f.box("plaster",24.5,17.5,5.094,9,9,.188)
    for i in (-1,0,1):
        for j in (-1,0,1):
            coffer(f,24.5+i*2.836,17.5+j*2.836,5,2.718,2.718)
    # Door reveal, two returns and transom at the end of the gallery.
    door=Frame(g,side,20,17.5,(1,0))
    for k in (-1,1):
        shell(door,k*2.9,3.2,5,1)
        door.box("walnut",1.329*k,-.1,1.625,.062,.218,3.25)
    door.box("plaster",0,-.1,4.125,2.6,.2,1.75,block=True)
    door.box("walnut",0,-.1,3.27,2.6,.211,.042)
    for h,z,d,m in [(.04,4.688,.052,"ivory"),(.149,4.784,.081,"ivory"),
                    (.033,4.865,.138,"brass"),(.135,4.932,.201,"ivory")]:
        door.box(m,0,d/2,z,2.60,d,h)
    casing(door,9)
    # A length of the crown has pulled free at its outside end.
    batten(door,"ivory",.258,(-4.343,3.727),(-1.66,4.68),.091,False)
    batten(door,"bronze",.256,(-4.332,3.661),(-1.639,4.611),.032,False)
    back=Frame(g,side,29,17.5,(-1,0))
    shell(back,0,9,5,3,looking_glass if side==1 else mountains)
    for k in (-1,1):
        wall=Frame(g,side,24.5,17.5-k*4.5,(0,k))
        shell(wall,0,9,5,3,transom if k==-side else mountains if side==1 else looking_glass)
        for l in (-1,1):
            sconce(wall,2.79*l,lit=(k==side or l!=side),number=1+(k+1)+(l+1)//2)
    f.group("Chandelier")
    chandelier(f)


def settee(f,u,d,seats=1):
    w=seats*.763+.325
    # Feet, shaped apron and gilt cord at front.
    for k in (-1,1):
        for l in (-1,1):
            x,y=u+(w*.5-.093)*k,d+l*.331
            f.cyl("walnut",x,y,.104,.034,.21,8,.053)
            f.cyl("brass",x,y,.029,.039,.051,8,.041)
            f.bead("oak",x,y,.137,.055,.061)
    f.box("walnut",u,d,.219,w-.037,.814,.145,.038)
    f.box("brass",u,d,.28,w-.02,.824,.017,.006)
    f.box("upholstery",u,d,.316,w,.859,.099,.035)
    f.box("oak",u,d-.356,.708,w-.039,.193,.823,.063)
    f.box("brass",u,d-.315,1.115,w-.106,.089,.054,.022)
    for i in range(seats):
        x = u + (i-(seats-1)/2)*.763
        f.box("upholstery",x,d+.083,.43,.753,.69,.181,.073)
        f.box("upholstery",x,d-.232,.795,.752,.211,.623,.092)
        # Upholstered buttons break up the pale back cushions.
        for k in (-1,1):
            for l in (-1,1):
                f.bead("ivory",x+k*.134,d-.128,.793+l*.12,.013,.013,n=6)
    for k in (-1,1):
        x=u+k*(w*.5-.087)
        f.box("upholstery",x,d,.553,.187,.836,.441,.062)
        f.box("oak",x,d+.4,.519,.129,.082,.344,.023)
        f.box("brass",x,d+.447,.504,.013,.011,.258)
        f.rod("upholstery",(x,d-.3,.758),(x,d+.333,.758),.113,12)
        f.bead("upholstery",x,d+.333,.758,.113,.106,n=12)
        f.bead("brass",x,d+.443,.758,.027,.027)
    f.g.collision(f.pt(u,d,.501),(w,.884,1.002))


def sidetable(f,u,d,flowers=False):
    for z,r,h,r2,m in [
        (.048,.254,.091,.195,"walnut"),(.109,.198,.036,.193,"brass"),
        (.178,.174,.113,.063,"oak"),(.308,.079,.198,.062,"walnut"),
        (.44,.061,.077,.149,"oak"),(.486,.191,.031,.223,"brass"),
        (.542,.312,.087,.331,"walnut"),(.6,.34,.041,.346,"marble")]:
        f.cyl(m,u,d,z,r,h,16,r2)
    f.g.collision(f.pt(u,d,.328),(.627,.627,.656))
    if flowers:
        for z,r,h,r2,m in [
            (.649,.107,.057,.073,"brass"),(.728,.077,.114,.143,"ivory"),
            (.824,.143,.079,.124,"ivory"),(.905,.124,.089,.052,"ivory"),
            (.973,.052,.049,.072,"brass")]:
            f.cyl(m,u,d,z,r,h,12,r2)
        for i in range(11):
            a=tau*i/11
            r=.177+.106*cos(a*4)
            top=(u+r*cos(a),d+r*sin(a),1.316+.133*sin(a*7))
            f.rod("moss",(u,d,.911),top,.005,5)
            f.bead("rag" if i%4 else "velvet",*top,.038,.052,n=6)
            x,y,z=top
            f.rod("moss",(u+.39*(x-u),d+.39*(y-d),1.069),
                  (u+.63*(x-u)+.066,d+.63*(y-d)-.024,z-.121),.016,5)
    else:
        # Closed volume with a gilt title band.
        f.box("walnut",u,d,.659,.225,.305,.074,.008)
        f.box("paper",u+.009,d,.659,.217,.299,.052)
        f.box("brass",u-.061,d,.698,.011,.287,.004)
        f.box("brass",u+.061,d,.698,.011,.287,.004)


def chair(f,u,d):
    """High-backed council chair in wine velvet, dark timber and brass."""
    for k in (-1,1):
        x=u+k*.298
        f.box("walnut",x,d-.263,.614,.066,.071,1.228,.011)
        f.cyl("brass",x,d-.263,1.23,.052,.044,8,.051)
        f.bead("oak",x,d-.263,1.289,.046,.061)
        f.cyl("oak",x,d+.228,.339,.026,.669,8,.049)
        f.cyl("brass",x,d+.228,.052,.033,.072,8,.034)
        f.box("oak",x,d,.676,.094,.641,.067,.019)
        f.box("velvet",x,d,.723,.082,.504,.046,.016)
        f.box("brass",x,d+.306,.665,.078,.031,.021)
    f.box("walnut",u,d,.384,.624,.601,.124,.015)
    f.box("velvet",u,d+.02,.478,.575,.549,.114,.046)
    f.box("oak",u,d-.263,.882,.584,.077,.636,.024)
    f.box("brass",u,d-.227,.912,.525,.036,.512,.012)
    f.box("velvet",u,d-.201,.912,.499,.101,.487,.039)
    f.box("brass",u,d-.262,1.207,.527,.072,.026,.006)
    for k in (-1,0,1):
        f.bead("brass",u+k*.139,d-.151,.936,.011,n=6)
    f.g.collision(f.pt(u,d,.608),(.679,.649,1.216))


def furnish(g,side):
    f=Frame(g,side)
    f.group("Seating")
    for k in (-1,1):
        rank=Frame(g,side,24.5,17.5-k*3.361,(0,k))
        if side==1:
            settee(rank,0,0,seats=3)
            for l in (-1,1):
                settee(rank,3.029*l,.418)
                sidetable(rank,1.978*l,.23,flowers=l==k)
        else:
            for i in range(8):
                if (i,k) not in [(1,-1),(3,1),(6,1)]:
                    chair(rank,(i-3.5)*.883,.123 if i==5 and k==1 else 0)
            for i in range(4):
                # Side-by-side reading tables follow the council seating.
                u=(i-1.5)*1.766
                for l in (-1,1):
                    for t in (-1,1):
                        rank.cyl("walnut",u+l*.725,.885+t*.178,.342,.031,.679,8,.047)
                        rank.cyl("brass",u+l*.725,.885+t*.178,.051,.035,.073,8,.036)
                rank.box("walnut",u,.885,.643,1.623,.441,.148,.019)
                rank.box("brass",u,.885,.702,1.751,.513,.017,.006)
                rank.box("oak",u,.885,.739,1.748,.526,.058,.014)
                rank.box("green",u,.885,.77,1.619,.395,.006)
                if (i+k)%3 == 0:
                    rank.box("walnut",u-.412,.877,.801,.239,.307,.055,.008,a=.091)
                    rank.box("paper",u-.408,.877,.799,.24,.297,.04,a=.091)
                rank.g.collision(rank.pt(u,.885,.388),(1.741,.517,.776))
    # Pair of floral pedestals at the head of each room.
    for k in (-1,1):
        sidetable(f,28.39,17.5+2.323*k,flowers=True)


def build(g):
    for side in (1,-1):
        passage(g,side)
        chamber(g,side)
        furnish(g,side)
