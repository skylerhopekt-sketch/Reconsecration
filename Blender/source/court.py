"""Outer court and the cemetery enclosure. Blender metres, positive Z up.
There is a single perimeter run across the foot of the court. The iron leaves
hinge into the cemetery, leaving a clear 4.2 metre opening at the threshold.
"""
from math import cos, sin, tau, pi
from random import Random


def spear(g,x,y,z,r,h,metal="iron"):
    """Faceted forged spearhead with a swollen shoulder."""
    v=[(x+u*r,y+w*r,z+.32*h) for u,w in ((1,0),(0,1),(-1,0),(0,-1))]
    for i in range(4):
        g.face(metal,[v[i-1],v[i],(x,y,z+h)])
        g.face(metal,[v[i],v[i-1],(x,y,z)])


def lamp(g,x,y,z,north,lamp_name,dead=False):
    # The points sit just clear of the panes, with a little spill on the stone.
    glass="glass" if dead else "dim"
    for h,r,d,r2,m in [
        (.04,.209,.086,.21,"iron"),(.129,.147,.091,.084,"bronze"),
        (.239,.109,.133,.227,"iron"),(.328,.249,.048,.253,"bronze"),
        (.616,.211,.545,.282,glass),(.919,.3,.071,.311,"iron"),
        (.968,.346,.034,.339,"bronze"),(1.073,.327,.179,.082,"iron"),
        (1.185,.086,.053,.061,"brass")]:
        g.cyl(m,(x,y,z+h),r,d,8,r2)
    spear(g,x,y,z+1.194,.055,.195,"bronze")
    for i in range(8):
        a=i*pi/4
        g.rod("iron",(x+.218*cos(a),y+.218*sin(a),z+.321),
              (x+.291*cos(a),y+.291*sin(a),z+.926),.017,5)
    if not dead:
        g.light(lamp_name,(x-.335*(1 if x>0 else -1),y+north*.216,z+.591),
                (1,.513,.243),144,.335,7.8)


def pier(g,x,y,gate=False):
    if gate:
        for z,w,h,m in [
            (.159,.837,.318,'slate'),(.379,.801,.118,'stone2'),
            (.465,.733,.055,'bronze'),(1.476,.691,1.976,'limestone'),
            (2.49,.729,.054,'bronze'),(2.58,.769,.128,'stone3'),
            (2.743,.816,.184,'limestone'),(2.886,.779,.105,'slate'),
            (2.968,.667,.067,'stone2')]:
            g.box(m,(x,y,z),(w,w,h),.014)
        for i in range(5):
            g.box("stone2",(x,y,.814+i*.33),(.697,.697,.014))
        for sy in (-1,1):
            g.box("slate",(x,y+.369*sy,1.608),(.47,.056,.917),.014)
            g.box("bronze",(x,y+.403*sy,1.607),(.386,.026,.841),.007)
            g.box("iron",(x,y+.418*sy,1.607),(.34,.021,.791),.005)
            g.box("brass",(x,y+.438*sy,1.605),(.041,.031,.53))
            g.box("brass",(x,y+.438*sy,1.689),(.229,.031,.039))
        lamp(g,x,y,3.005,1,"Gate lantern")
        g.collision((x,y,1.51),(.84,.84,3.02))
    else:
        for z,w,h,m in [
            (.119,.476,.238,'stone2'),(.287,.442,.115,'slate'),
            (1.247,.376,1.841,'limestone'),(2.193,.419,.076,'stone2'),
            (2.286,.491,.113,'slate'),(2.382,.411,.085,'stone2')]:
            g.box(m,(x,y,z),(w,w,h))
        for i in range(4):
            g.box("stone2",(x,y,.656+i*.389),(.382,.382,.013))
        g.cyl("bronze",(x,y,2.456),.123,.083,6,.083)
        spear(g,x,y,2.492,.084,.242,"bronze")


def run(g,rng,a,b,bays):
    """One uninterrupted straight length. The end piers are shared at corners."""
    x,y=a
    dx,dy=b[0]-x,b[1]-y
    length=(dx*dx+dy*dy)**.5
    u,v=dx/length,dy/length
    def p(s,h):return (x+u*s,y+v*s,h)
    def dim(w,t,h):return (w,t,h) if dx else (t,w,h)
    g.collision(p(length/2,1.172),dim(length,.428,2.344))
    for h,w,t,m in [(.158,.316,.321,"stone2"),(.337,.386,.048,"slate"),
                     (.483,.084,.073,"iron"),(1.793,.079,.061,"iron"),
                     (2.047,.085,.067,"iron")]:
        g.box(m,p(length/2,h),dim(length,w,t))
    step=length/bays
    for i in range(bays):
        if i: pier(g,*p(step*i,0)[:2])
        start=step*i+.196
        n=round((step-.392)/.195)
        pitch=(step-.392)/n
        for j in range(n):
            s=start+pitch*(j+.5)
            # Uneven finial lengths and a few broken spindles.
            metal=rng.choice(('iron','iron','iron','iron','black','iron','bronze','iron'))
            h=2.157+.054*(j%2)+rng.uniform(-.008,.008)
            if rng.random()<.049:h=rng.uniform(.775,1.652)
            g.box(metal,p(s,(h+.333)*.5),(.037,.037,h-.333))
            if h>2.04:
                spear(g,*p(s,h-.045),.067,.19,metal)
                if j%4==0:
                    g.box("rust" if rng.random()<.15 else "bronze",p(s,2.103),(.064,.064,.051))
            if j%3==1 and j<n-1:
                # Open diamond links fixed between alternate bars.
                for sign in (-1,1):
                    for k in (-1,1):
                        g.rod("bronze",p(s+.5*pitch,1.92+k*.102),
                              p(s+(.5+.5*sign)*pitch,1.92),.012,4)
        for j in range(1,5):
            g.box("ash",p(step*(i+j/5),.153),dim(.013,.325,.304))


def gate(g,side):
    """A matched pair with the locks, scrolled braces and stiles still attached."""
    x=side*2.189
    def p(t,z): return (x,-18-t,z)
    g.collision(p(1.036,1.339),(.178,2.074,2.678))
    for y in (.064,2.017):
        g.box("iron",p(y,1.326),(.098,.095,2.458),.008)
        spear(g,*p(y,2.508),.105,.364,"bronze")
    for z in (.384,1.236,2.061):
        g.rod("iron",(side*2.392,-18.093,z),p(.148,z),.059,6)
        g.cyl("bronze",p(.075,z),.079,.159,8)
    for z in (.154,.369,1.146,1.273,2.109):
        g.box("iron",p(1.038,z),(.075,1.981,.058))
    for i in range(1,12):
        t=.066+i*.162
        h=2.507+.37*sin(i*pi/12)
        g.box("iron",p(t,(h+.157)/2),(.041,.04,h-.157))
        spear(g,*p(t,h-.03),.065,.182,"bronze")
        g.box("bronze",p(t,1.209),(.072,.074,.078),.006)
    for i in range(12):
        def top(k):
            return p(.066+k*.162,2.445+.367*sin(k*pi/12))
        g.rod("iron",top(i),top(i+1),.032,5)
    for offset in (.563,1.513):
        for sign in (-1,1):
            prev=p(offset,1.32)
            for k in range(11):
                t=k/10
                a=t*2.68*pi-.5*pi
                r=.344*(1-.854*t)
                point=p(offset+sign*(.191+r*.55*cos(a)),1.731+r*sin(a))
                g.rod("bronze",prev,point,.021,5)
                prev=point
            g.rod("iron",p(offset,1.132),p(offset+sign*.41,.751),.022,4)
            g.rod("iron",p(offset+sign*.41,.751),p(offset,.388),.022,4)
    g.box("rust",p(1.873,1.199),(.132,.275,.247),.018)
    g.rod("brass",(x-.095,-19.864,1.197),(x+.095,-19.864,1.197),.046,8)


def arcade(g,rng):
    g.group("Ironwork   Churchyard")
    run(g,rng,(-27,-44),(27,-44),10)
    for side in (-1,1):
        run(g,rng,(side*27,-44),(side*27,-18),5)
        run(g,rng,(side*27,-18),(side*12,-18),3)
        for y in (-44,-18):pier(g,side*27,y)
    g.group("Ironwork   Court and gates")
    for side in (-1,1):
        run(g,rng,(side*12,-18),(side*12,0),4)
        run(g,rng,(side*12,0),(side*8,0),1)
        run(g,rng,(side*12,-18),(side*2.52,-18),2)
        for x,y in ((12,-18),(12,0),(8.187,0)):
            pier(g,side*x,y)
        pier(g,side*2.52,-18,True)
        gate(g,side)


def paving(g,rng):
    g.group("Court   Paving")
    g.collision((0,-9,-.25),(24,18,.5))
    g.box("ash",(0,-9,-.108),(24,18,.157))
    for row in range(18):
        y=-row-.5
        for col in range(24):
            x=col-11.5
            t=abs(x)
            if t==3.5: m='slate'
            elif t<3: m=rng.choice(('stone2','limestone','stone3','stone2'))
            else: m=rng.choice(('slate','stone2','stone2','stone2','stone3'))
            g.box(m,(x,y,-.051+rng.uniform(-.004,.001)),(.985,.984,.097),.006 if t<3 else 0)
        for s in (-1,1):
            g.box("stone3",(s*3.5,y,.001),(.478,.478,.005),rot=pi/4)
            g.box("slate",(s*3.5,y,.004),(.346,.346,.004),rot=pi/4)
            if row%2==0:g.box("bronze",(s*3.5,y,.008),(.119,.119,.005),rot=pi/4)
    for side in (-1,1):
        for off in (3.093,3.907):
            g.box("bronze",(side*off,-9,.001),(.028,17.97,.006))
    # Fracture lines along the damp edge where the pavers have shifted.
    for i in range(47):
        x=rng.uniform(-11.3,11.3)
        y=rng.uniform(-17.4,-.6)
        a=rng.uniform(0,tau)
        for j in range(rng.randrange(3,7)):
            a+=rng.uniform(-.88,.88)
            end=(x+cos(a)*.122,y+sin(a)*.122,.001)
            g.rod("ash",(x,y,.001),end,.0045,3)
            x,y,_=end


def bench(g,s,y):
    x=s*6.37
    g.collision((x,y,.537),(.738,2.429,1.074))
    for k in (-1,1):
        v=y+.937*k
        for j in (-1,1):
            g.box("iron",(x+.244*j,v,.195),(.067,.082,.389),.009)
            g.box("rust",(x+.244*j,v,.038),(.119,.126,.063),.008)
        g.box("iron",(x,v,.397),(.689,.081,.051))
        g.rod("iron",(x+s*.22,v,.192),(x+s*.385,v,1.034),.035,6)
        g.rod("bronze",(x+s*.321,v,.669),(x-s*.225,v,.669),.036,8)
        g.rod("iron",(x-s*.225,v,.669),(x-s*.225,v,.416),.031,6)
    for k in range(5):
        g.box("walnut" if k%2 else "oak",(x+.119*(k-2),y,.451),(.11,2.337,.061),.008)
    for k in range(4):
        if k==2 and s<0:continue
        g.box("oak" if k%2 else "walnut",(x+s*(.243+.023*k),y,.594+.117*k),(.051,2.342,.108),.008)
    for k in (-1,1):
        for j in (-1,1):
            g.cyl("steel",(x+.238*j,y+.937*k,.483),.017,.012,6)


def bed(g,rng,x,y):
    g.collision((x,y,.311),(3.225,5.37,.622))
    g.box("moss",(x,y,.152),(3.116,5.18,.302))
    for side in (-1,1):
        for z,h,b,m in ((.188,.376,.214,'stone2'),(.391,.063,.252,'limestone')):
            g.box(m,(x+side*1.507,y,z),(b,5.392,h),.015)
            g.box(m,(x,y+side*2.591,z),(2.807,b,h),.015)
    # Bare winter stems with forks and the remains of leaves.
    for n in range(14):
        u,v=x+rng.uniform(-1.199,1.199),y+rng.uniform(-2.173,2.173)
        top=rng.uniform(.629,1.309)
        mid=(u+.092,v+.047,top*.79)
        g.rod("walnut",(u,v,.292),mid,.022,4)
        for k in range(4):
            a=tau*k/4+rng.random()
            r=rng.uniform(.136,.38)
            tip=(u+r*cos(a),v+r*sin(a),top+rng.uniform(-.087,.192))
            g.rod("leak",mid,tip,.012,3)
            for j in (-1,1):
                t=(tip[0]+.086*j,tip[1]+.136*sin(a*j),tip[2]+rng.uniform(.052,.163))
                g.rod("walnut",tip,t,.006,3)
                g.face("moss",[tip,(tip[0]+.124*j,tip[1]-.02,tip[2]+.015),t])
        for j in range(12):
            u1,v1=u+rng.uniform(-.169,.169),v+rng.uniform(-.169,.169)
            g.face("moss" if j%3 else "rag",[(u1-.027,v1,.304),(u1+.027,v1-.017,.304),
                    (u1+rng.uniform(-.101,.101),v1+rng.uniform(-.084,.084),rng.uniform(.452,.673))])


def furniture(g,rng):
    g.group("Court   Lanterns and beds")
    for s in (-1,1):
        bench(g,s,-9)
        for i,y in enumerate((-4.261,-13.739)):
            x=s*4.913
            g.collision((x,y,1.44),(.531,.531,2.88))
            g.box("slate",(x,y,.139),(.537,.537,.278),.023)
            for z,r,h,r2,m in [
                (.317,.265,.086,.256,"stone3"),(.413,.193,.119,.158,"iron"),
                (.573,.151,.214,.137,"iron"),(.702,.137,.054,.144,"bronze"),
                (.837,.141,.224,.069,"iron"),(1.677,.069,1.486,.056,"iron"),
                (2.419,.094,.055,.094,"brass"),(2.525,.057,.171,.127,"iron")]:
                g.cyl(m,(x,y,z),r,h,10,r2)
            for k in range(6):
                a=tau*k/6
                g.rod("bronze",(x+.069*cos(a),y+.069*sin(a),.914),
                      (x+.056*cos(a),y+.056*sin(a),2.423),.007,4)
            lamp(g,x,y,2.605,1 if i else -1,"Court lantern",dead=(i==1 and s<0))
            bed(g,rng,s*9.337,y)


def build(g):
    rng=Random(1908)
    arcade(g,rng)
    paving(g,rng)
    furniture(g,rng)
