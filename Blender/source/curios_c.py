"""Nine hand-built votives, loose objects and relics. +Z is up, -Y is the front."""
from math import cos, sin, tau, pi, sqrt
from random import Random
from meshkit import Geometry


def add(p,q):
    return tuple(x+y for x,y in zip(p,q))


def vec(x,y,z):
    return (x,y,z)


def mul(p,s):
    return tuple(x*s for x in p)


def cross(a,b):
    x,y,z=a;u,v,w=b
    return y*w-z*v,z*u-x*w,x*v-y*u


def norm(a):
    l=sqrt(sum(i*i for i in a))
    return mul(a,1/max(1e-10,l))


def polar(a,r,z):
    return (r*cos(a),r*sin(a),z)


def oval(c,u,v,n):
    return [add(c,add(mul(u,cos(i*tau/n)),mul(v,sin(i*tau/n)))) for i in range(n)]


def tube(g,m,pts,r,n=6,closed=False,axis=None):
    """Sweep a faceted profile, keeping the frame continuous around bends."""
    N=len(pts)
    if axis is None:
        t=norm(add(pts[1],mul(pts[0],-1)))
        axis=(0,0,1) if abs(t[2])<.9 else (0,1,0)
    first=prev=None
    for i,p in enumerate(pts):
        a=pts[(i-1)%N] if closed or i else p
        b=pts[(i+1)%N] if closed or i<N-1 else p
        tangent=norm(add(b,mul(a,-1)))
        u=norm(cross(axis,tangent))
        v=norm(cross(tangent,u))
        axis=v
        radius=r[i] if isinstance(r,(tuple,list)) else r
        ring=oval(p,mul(u,radius),mul(v,radius),n)
        if prev is not None:
            g.bridge(m,prev,ring)
        else:
            first=ring
        prev=ring
    if closed:
        g.bridge(m,prev,first)
    else:
        g.face(m,first[::-1]);g.face(m,prev)


def loop(g,m,c,u,v,r,n=20,sides=6):
    tube(g,m,oval(c,u,v,n),r,sides,True,axis=norm(cross(u,v)))


def lathe(g,rows,n=36,xy=(0,0),caps=True):
    # Each material labels the segment ending at its row.
    prev=None
    for z,r,m in rows:
        ring=[(xy[0]+r*cos(tau*i/n),xy[1]+r*sin(tau*i/n),z) for i in range(n)]
        if prev is not None:g.bridge(m,prev,ring)
        elif caps:g.face(m,ring[::-1])
        prev=ring
    if caps:g.face(rows[-1][-1],prev)


def plate(g,m,outline,z,h,b=0):
    if sum(x*Y-y*X for (x,y),(X,Y) in zip(outline,outline[1:]+outline[:1]))<0:
        outline=outline[::-1]
    x=sum(p[0] for p in outline)/len(outline)
    y=sum(p[1] for p in outline)/len(outline)
    low=[(p,q,z) for p,q in outline]
    mid=[(p,q,z+h-b) for p,q in outline]
    g.face(m,low[::-1]);g.bridge(m,low,mid)
    if b:
        high=[(p+(x-p)*b/h*.13,q+(y-q)*b/h*.13,z+h) for p,q in outline]
        g.bridge(m,mid,high)
        mid=high
    g.face(m,mid)


def ruby(g,c,u,v,depth,glow=True):
    """Step-cut cabochon with a metal collar and a small table."""
    w=norm(cross(u,v))
    loop(g,"gold",c,mul(u,1.075),mul(v,1.075),depth*.19,16)
    prev=None
    for h,scale,off in [(-.37,.57,0),(0,1,.5),(.29,.97,.5),(.74,.711,0),(1,.508,.5)]:
        ring=[add(c,add(mul(w,h*depth),add(mul(u,scale*cos((i+off)*pi/6)),
                    mul(v,scale*sin((i+off)*pi/6))))) for i in range(12)]
        if prev is not None:
            for i in range(12):
                g.face("red" if i%3 else "pitch",[prev[i-1],prev[i],ring[i]])
                g.face("garnet" if glow and h>.43 and i%4==1 else "red",[prev[i-1],ring[i],ring[i-1]])
        else:g.face("pitch",ring[::-1])
        prev=ring
    g.face("red",prev)
    for j in range(4):
        a=.25*pi+j*pi/2
        p=add(c,add(mul(u,.906*cos(a)),mul(v,.906*sin(a))))
        g.rod("gold",p,add(p,mul(w,.565*depth)),depth*.14,6)


def chain(g,m,centers,size):
    for i,c in enumerate(centers):
        t=norm(add(centers[min(i+1,len(centers)-1)],mul(centers[max(0,i-1)],-1)))
        v=norm(cross(t,(0,0,1)))
        if i%2:v=norm(cross(t,v))
        loop(g,m,c,mul(t,size),mul(v,size*.542),size*.141,12,5)


def chalice(g):
    lathe(g,[(0,.144,'bronze'),(.009,.15,'gold'),(.021,.15,'bronze'),(.028,.143,'gold'),
        (.036,.12,'bronze'),(.049,.115,'brass'),(.062,.098,'bronze'),(.081,.064,'gold'),
        (.104,.043,'bronze'),(.122,.042,'gold'),(.134,.029,'brass'),(.179,.03,'bronze'),
        (.195,.047,'brass'),(.216,.057,'gold'),(.239,.043,'bronze'),(.245,.029,'gold'),
        (.308,.033,'bronze'),(.319,.061,'gold'),(.336,.067,'bronze'),(.365,.113,'gold'),
        (.397,.145,'bronze'),(.446,.165,'brass'),(.506,.176,'gold'),(.568,.179,'brass'),
        (.592,.187,'gold'),(.606,.188,'bronze'),(.611,.178,'gold'),(.593,.174,'gold'),
        (.518,.161,'bronze'),(.47,.153,'bronze'),(.455,.144,'red')],48)
    for r,z,t in [(.144,.026,.004),(.116,.047,.004),(.046,.105,.005),(.032,.17,.004),
                  (.055,.217,.005),(.036,.254,.005),(.036,.302,.005),(.144,.398,.005),
                  (.167,.456,.006),(.177,.531,.004),(.184,.592,.004)]:
        g.torus("gold",(0,0,z),r,t,32)
    for i in range(12):
        a=i*pi/6
        tube(g,"brass",[polar(a+da,r,z) for da,r,z in
             ((-.241,.165,.448),(-.136,.173,.492),(0,.178,.523),(.136,.173,.492),(.241,.165,.448))],.0037,5)
        tube(g,"gold",[polar(a,.068,.335),polar(a,.114,.364),polar(a,.147,.399),polar(a,.166,.45)],
             [.004,.009,.005,.002],6)
        tube(g,"gold",[polar(a,.045,.098),polar(a,.068,.082),polar(a,.103,.061),polar(a,.116,.049)],
             [.003,.005,.008,.003],6)
        g.ball("red" if i%2 else "glass",polar(a,.172,.475),(.011,.011,.016),8)
        g.ball("brass",polar(a,.131,.036),(.009,.009,.007),6)
        if i%2==1:g.ball("garnet",polar(a,.056,.217),(.006,.006,.008),6)
    # Spilled wax retains the higher meniscus at the rolled lip.
    g.cyl("pitch",(0,0,.555),.173,.013,44)
    g.torus("red",(0,0,.562),.165,.007,36)
    for j,(a,end) in enumerate([(-2.44,.532),(-2.15,.47),(-2.01,.549),(-1.86,.395),
                (-1.74,.524),(-1.63,.489),(-.68,.451),(-.62,.549),(.531,.541),(2.59,.531)]):
        r=.009+.0042*(j%3)
        levels=[(.163,.553),(.171,.589),(.181,.608),(.192,.599),(.188,.575)]
        for z,rad in [(.542,.182),(.51,.179),(.46,.171),(.412,.158)]:
            if z>end:levels.append((rad,z))
        levels.append((.186-.225*(.575-end),end))
        pts=[polar(a+sin(k*1.3)*.013,b,z) for k,(b,z) in enumerate(levels)]
        tube(g,'red',pts,[r*(1.09-.526*i/len(pts)) for i in range(len(pts))],8)
        g.ball('red',pts[-1],(r*.882,r*.882,r*1.258),8)


def key(g):
    # The three bow lobes have a raised secondary wire and knuckle studs.
    for i in range(3):
        a=pi+i*tau/3
        p=(-.248+.092*cos(a),.092*sin(a),.034)
        loop(g,'iron',p,(.081,0,0),(0,.081,0),.020,32,8)
        loop(g,'bronze',add(p,(0,0,.014)),(.074,0,0),(0,.074,0),.0048,24)
        for j in range(4):
            t=a+(j-1.5)*.664
            g.ball('brass',add(p,polar(t,.085,.017)),(.0064,.0064,.005),8)
    loop(g,'iron',(-.244,0,.038),(.057,0,0),(0,.057,0),.012,24)
    g.rod('black',(-.208,0,.036),(.428,0,.036),.032,14)
    for x,r,w,m in [(-.167,.057,.041,'iron'),(-.14,.048,.014,'brass'),(-.124,.043,.018,'bronze'),
                    (-.111,.039,.01,'brass'),(-.056,.04,.021,'iron'),(.21,.037,.023,'iron'),
                    (.231,.044,.015,'bronze'),(.251,.048,.023,'iron'),(.414,.036,.031,'iron')]:
        g.rod(m,(x-w/2,0,.036),(x+w/2,0,.036),r,16)
    for j in range(6):
        a=tau*j/6
        tube(g,'iron',[(i*.27/32-.057,.031*cos(a+i*pi/16),.036+.031*sin(a+i*pi/16))
                         for i in range(33)],.0045,5)
    outline=[(.267,-.016),(.404,-.016),(.404,-.149),(.376,-.149),(.376,-.117),
             (.348,-.117),(.348,-.16),(.316,-.16),(.316,-.12),(.293,-.12),(.293,-.144),
             (.267,-.144),(.267,-.089),(.303,-.089),(.303,-.068),(.267,-.068)]
    plate(g,'iron',outline,.018,.036,.004)
    g.box("bronze",(.35,-.067,.055),(.021,.058,.006),.002)
    g.box("black",(.355,-.067,.058),(.052,.009,.005))
    chain(g,'bronze',[(-.252,-.162,.034),(-.232,-.191,.029),(-.206,-.211,.024),(-.176,-.221,.013)],.023)
    tag=[(-.195,-.241),(-.195,-.207),(-.142,-.169),(.042,-.169),(.062,-.19),(.062,-.262),(.044,-.282),(-.142,-.282)]
    plate(g,'brass',tag,.002,.017,.003)
    loop(g,'bronze',(-.166,-.225,.021),(.015,0,0),(0,.015,0),.004,14)
    for y in (-.181,-.27):g.box('bronze',(-.047,y,.019),(.185,.004,.002))
    # XVIII stamped in the inventory tag.
    for p,q in [((-.124,-.253),(-.094,-.195)),((-.124,-.195),(-.094,-.253)),
                ((-.08,-.195),(-.065,-.253)),((-.065,-.253),(-.049,-.195))]:
        g.rod('pitch',(*p,.02),(*q,.02),.0033,5)
    for x in (-.029,-.003,.023):
        g.box('pitch',(x,-.224,.02),(.006,.058,.003))
        for y in (-.251,-.196):g.box('pitch',(x,y,.02),(.017,.004,.003))


def trap(g):
    # A rusted display relic, its crescent jaws bent well out of true.
    g.box("iron",(0,0,.034),(.679,.081,.054),.008)
    g.box("rust",(0,0,.058),(.106,.588,.035),.012)
    for k in (-1,1):
        g.box('iron',(.284*k,0,.089),(.085,.15,.104),.012)
        g.rod("steel",(.285*k,-.089,.089),(.285*k,.089,.089),.023,10)
        g.cyl('bronze',(0,.266*k,.082),.026,.018,10)
        # Each crescent retains a broken file of irregular points.
        def p(a,r,z=0):return (.288*cos(a),k*(.046+r*sin(a)),.099+.161*sin(a)+z)
        prev=None
        for j in range(33):
            a=pi*j/32
            row=[p(a,.192,-.035),p(a,.227,-.035),p(a,.227,.035),p(a,.192,.035)]
            if k<0:row=row[::-1]
            if prev:g.bridge('rust' if j%4 else 'iron',prev,row)
            else:g.face('iron',row[::-1])
            prev=row
        g.face('iron',prev)
        for j in range(1,15):
            a=pi*j/15
            low=[p(a-.087,.192,.029),p(a-.087,.227,.029),
                 p(a+.087,.227,.029),p(a+.087,.192,.029)]
            apex=p(a,.17,.079+sin(15.1*j)*.014)
            if k<0:low=low[::-1]
            for i in range(4):
                g.face('iron' if i%2 else 'rust',[low[i-1],low[i],apex])
            g.ball('steel',p(a,.226,-.016),(.006,.006,.007),6)
    g.cyl("rust",(0,0,.124),.129,.026,28)
    g.cyl("iron",(0,0,.139),.105,.009,28)
    for r in (.062,.089,.12):g.torus('bronze',(0,0,.144),r,.004,28)
    for i in range(8):
        g.cyl("rust",polar(i*pi/4,.075,.147),.008,.006,8)
    for k in (-1,1):
        tube(g,"iron",[(k*.228,-.039,.082),(k*.282,-.062,.082),(k*.378,-.03,.05),
                       (k*.397,0,.049),(k*.371,.032,.058),(k*.268,.068,.089)],.014,8)
    pts=[(.379,-.021,.056),(.411,-.072,.039),(.423,-.134,.036),
         (.411,-.194,.033),(.377,-.246,.032),(.321,-.282,.033),(.258,-.307,.033),
         (.191,-.312,.032),(.124,-.311,.033),(.059,-.31,.034),(-.006,-.297,.034)]
    chain(g,'iron',pts,.042)
    g.torus('rust',(-.073,-.303,.021),.067,.013,24)


def rose(g,c,r,a):
    # Nested, curled petal cups. The outside edges sag lower with age.
    for layer,count in enumerate((3,5,7)):
        for i in range(count):
            angle=a+i*tau/count+layer*1.466
            lo=.053+layer*.166
            size=.363+layer*.294
            last=None
            for k in range(4):
                pts=[]
                for j in range(7):
                    u=(j-3)/3
                    b=angle+u*(pi/count)*1.32+.248*k/3
                    radius=(lo+(size-lo)*(k/3)**1.852)*(1-.151*u*u)
                    z=.028+.295*k-.126*layer-.124*u*u
                    if k==3:z-=.122*layer+.077*cos(4*b)
                    pts.append(add(c,mul(polar(b,radius,z),r)))
                if last:
                    for j in range(6):
                        g.face("velvet" if k<2 else "red",[last[j],last[j+1],pts[j+1],pts[j]])
                last=pts
    g.ball("pitch",add(c,(0,0,.402*r)),(.104*r,.104*r,.199*r),6)


def wreath(g):
    rng=Random(705)
    for strand in range(5):
        def p(t):
            a=tau*t
            r=.272+.027*cos(4*a+strand*1.279)+.012*sin(9*a+strand)
            return polar(a,r,.065+.029*sin(4*a+strand*1.279))
        tube(g,'walnut' if strand%2 else 'leak',[p(i/72) for i in range(72)],.01,6,True)
        for j in range(13):
            t=(j+strand*.231)/13
            a=t*tau
            base=p(t)
            direction=1 if rng.random()>.293 else -1
            mid=add(base,polar(a+.507,direction*.033,.026))
            tip=add(base,polar(a+.812,direction*rng.uniform(.047,.081),rng.uniform(.038,.088)))
            tube(g,'walnut',[base,mid,tip],[.009,.005,.00055],4)
            if j%3==0:
                left=add(base,polar(a-.51,.041,.053))
                right=add(base,polar(a+.322,.047,.039))
                center=add(base,polar(a,.075,.033))
                g.face('moss',[base,left,center])
                g.face('green',[base,center,right])
    for i,(a,r) in enumerate([(-2.532,.079),(-1.821,.063),(-.606,.077),(.483,.068),(1.83,.082)]):
        rose(g,polar(a,.276,.104),r,a)
    for a in (-1.11,.953,2.774):
        u=(.055*cos(a),.055*sin(a),0)
        for i in range(3):
            loop(g,"bronze",polar(a+.024*i,.27,.062),u,(0,0,.05),.0037,14,5)


def coffin(g):
    corners=[(-.423,-.105),(-.258,-.19),(.414,-.105),(.414,.105),(-.258,.19),(-.423,.105)]
    def ring(scale,z):
        return [(x*scale,y*scale,z) for x,y in corners]
    prev=None
    for scale,z,m in [(1.007,0,'walnut'),(1.024,.015,'walnut'),(1.024,.026,'bronze'),
                      (1.003,.034,'oak'),(1,.155,'walnut'),(1.012,.17,'oak'),(1.01,.183,'brass'),
                      (.906,.183,'walnut'),(.895,.137,'velvet'),(.862,.072,'velvet')]:
        row=ring(scale,z)
        if prev:g.bridge(m,prev,row)
        else:g.face(m,row[::-1])
        prev=row
    g.face("velvet",prev)
    # Gathered lining in the exposed half of the box.
    for i in range(19):
        x=-.337+i*.038
        w=min(.133,.101-.117*x)
        g.ball("velvet",(x,0,.074),(.034,w,.031),10)
        if i%3==0:
            g.ball("brass",(x,-.051,.103),(.006,.006,.004),6)
    g.ball("red",(-.274,0,.102),(.078,.122,.039),14)
    for s in (-1,1):
        for x in (-.192,.194):
            w=.164-.126*x
            for j in (-1,1):
                u=x+j*.051
                g.rod("brass",(u,(.145-.127*u)*s,.103),(u,(w+.012)*s,.103),.012,8)
                g.ball("gold",(u,(w+.012)*s,.103),(.014,.014,.014),8)
            g.rod("bronze",(x-.057,(w+.013)*s,.104),(x+.057,(w+.013)*s,.104),.008,8)
    # The lid is shifted towards the back and partly turned on the foot end.
    def lid(x,y,z):
        a=-.298
        return (.041+x*cos(a)-y*sin(a),.124+y*cos(a)+x*sin(a),z+.185)
    prev=None
    for scale,h,m in [(1,0,"walnut"),(1.025,.01,'oak'),(1.027,.022,'brass'),
                       (.986,.028,'walnut'),(.894,.055,'walnut'),(.857,.058,'brass'),(.806,.067,'oak')]:
        row=[lid(x,y,z) for x,y,z in ring(scale,h)]
        if prev:g.bridge(m,prev,row)
        else:g.face(m,row[::-1])
        prev=row
    g.face('walnut',prev)
    for i,p in enumerate(corners):
        q=corners[i-1]
        n=5 if i in (2,4) else 2
        for j in range(n):
            t=(j+.5)/n
            x,y=(.932*(a*t+b*(1-t)) for a,b in zip(p,q))
            g.cyl("iron",lid(x,y,.053),.011,.015,8)
            g.cyl("brass",lid(x,y,.062),.008,.005,8)
    for z,b,m in [(.071,.055,'bronze'),(.081,.038,'gold'),(.086,.016,'brass')]:
        g.box(m,lid(-.03,0,z),(.525,b,.012),.003,-.298)
        g.box(m,lid(-.151,0,z),(.053,.19,.012),.003,-.298)
    for x,y in [(-.3,0),(.228,0),(-.151,.096),(-.151,-.096)]:
        u,v,z=lid(x,y,.093)
        g.box('gold',(u,v,z),(.053,.053,.011),.003,pi*.25-.298)
        g.cyl('bronze',(u,v,z+.008),.015,.008,8)
    ruby(g,lid(-.151,0,.095),(.027,0,0),(0,.026,0),.018)
    for x,y,a in [(-.11,-.241,.159),(-.189,-.252,-.752),(.177,-.169,.188)]:
        q=(x,y,.011)
        g.rod('iron',q,(x+.083*cos(a),y+.083*sin(a),.005),.004,7)
        g.rod('bronze',q,(x-.008*cos(a),y-.008*sin(a),.011),.011,8)


def urn(g):
    lathe(g,[(0,.142,'slate'),(.009,.152,'gold'),(.032,.15,'bronze'),(.043,.124,'gold'),
         (.054,.117,'blue'),(.068,.129,'brass'),(.118,.167,'blue'),(.208,.207,'blue'),
         (.306,.219,'blue'),(.36,.212,'blue'),(.405,.19,'blue'),(.441,.15,'blue'),
         (.46,.118,'blue'),(.478,.113,'gold'),(.504,.114,'blue'),(.509,.135,'brass'),
         (.526,.138,'iron'),(.535,.142,'gold'),(.552,.142,'bronze'),(.557,.124,'gold'),
         (.582,.107,'blue'),(.606,.065,'blue'),(.611,.037,'gold'),(.635,.031,'bronze'),
         (.656,.047,'gold'),(.692,.016,'brass')],40)
    for r,z,t in [(.145,.026,.006),(.132,.067,.007),(.166,.118,.005),(.216,.308,.004),(.215,.346,.005),
                  (.199,.386,.004),(.119,.479,.006),(.117,.497,.003),(.14,.538,.005)]:
        g.torus('gold',(0,0,z),r,t,32)
    for i in range(16):
        a=tau*i/16
        tube(g,'brass',[polar(a+da,r,z) for da,r,z in
            [(-.183,.199,.383),(0,.171,.428),(.183,.199,.383)]],.0036,5)
        tube(g,'gold',[polar(a,.13,.071),polar(a,.167,.118),polar(a,.183,.147)],[.003,.007,.002],5)
        g.ball("brass",polar(a,.214,.362),(.006,.006,.009),6)
    for k in (-1,1):
        loop(g,'bronze',(k*.191,0,.416),(.064,0,0),(0,0,.094),.017,22)
        g.ball('gold',(k*.15,0,.443),(.037,.029,.031),10)
    # Linked iron bindings sag from the handles across the belly.
    for k in (-1,1):
        pts=[]
        for i in range(23):
            t=i/22
            a=-pi*t
            pts.append(polar(a,.242-.007*cos(2*a),.366-.177*sin(pi*t)+.041*k*cos(pi*t)))
        chain(g,'iron' if k==1 else 'bronze',pts,.026)
    g.box("bronze",(0,-.257,.196),(.086,.043,.102),.009)
    g.box("gold",(0,-.282,.195),(.074,.01,.088),.005)
    g.ball("pitch",(0,-.29,.211),(.012,.006,.013),8)
    g.box("pitch",(0,-.29,.191),(.011,.007,.03))
    loop(g,'iron',(0,-.257,.252),(.029,0,0),(0,0,.039),.008,18)


def ring(g):
    # The velvet cushion is pinched at its seam and sinks underneath the ring.
    def border(t,z):
        pts=[]
        for j in range(64):
            a=tau*j/64
            x,y=cos(a),sin(a)
            x=.327*(1 if x>=0 else -1)*abs(x)**.48*t
            y=.269*(1 if y>=0 else -1)*abs(y)**.48*t
            pts.append((x,y,z+.005*t*sin(a*16)))
        return pts
    prev=None
    for t,z in [(.71,.008),(.876,.013),(.944,.029),(.983,.067),(1,.085),(.969,.096),
                (.947,.13),(.83,.156),(.649,.19),(.433,.211),(.277,.198),(.145,.17)]:
        row=border(t,z)
        if prev:g.bridge("black",prev,row)
        else:g.face("black",row[::-1])
        prev=row
    g.face("black",prev)
    tube(g,"brass",border(.994,.086),.006,6,True)
    tube(g,"bronze",border(.988,.073),.004,5,True)
    for s in (-1,1):
        for j in (-1,1):
            g.ball("gold",(s*.224,j*.185,.149),(.013,.013,.008),8)
    center=(0,0,.353)
    # D-shaped cast band, with a dark line and beading at each rolled edge.
    prev=None
    for i in range(49):
        a=tau*i/48
        width=.034+.023*max(0,sin(a))**3
        row=[add(center,(r*cos(a),y*width,r*sin(a))) for r,y in
             ((.138,-.81),(.142,-1),(.162,-1),(.175,-.889),(.181,-.334),
              (.181,.335),(.175,.889),(.162,1),(.142,1),(.138,.81))]
        if prev:g.bridge('gold',prev,row)
        prev=row
    for y,m,r in [(-.032,'gold',.006),(-.024,'bronze',.003),(.031,'brass',.006)]:
        loop(g,m,(0,y,.353),(.172,0,0),(0,0,.172),r,44)
    for s in (-1,1):
        for j in range(11):
            a=.155+j*.103
            g.ball('brass',(s*.158*cos(a),-.036-.018*sin(a)**3,.353+.158*sin(a)),(.008,.007,.008),6)
        tube(g,"gold",[(s*.15,0,.431),(s*.113,-.012,.473),(s*.079,-.022,.519)],
                       [.024,.041,.047],10)
    g.ball('bronze',(0,-.019,.518),(.128,.095,.058),18)
    c=(0,-.06,.559)
    u=(.113,0,0)
    v=(0,.069,.068)
    loop(g,'gold',c,mul(u,1.163),mul(v,1.158),.011,24)
    ruby(g,c,u,v,.063)
    for i in range(14):
        a=tau*i/14
        g.ball("crystal",add(c,add(mul(u,1.176*cos(a)),mul(v,1.176*sin(a)))),(.009,.009,.009),6)


def dagger(g):
    """An old double-edged blade with an inlaid spine and pierced quillons."""
    # Sections run towards +X, with a hollow ground fuller on both faces.
    z=.058
    prev=None
    for x,width in [(-.157,.052),(-.119,.062),(-.091,.059),(-.069,.046),(-.051,.047),
                    (.036,.052),(.214,.042),(.369,.032),(.451,.018),(.526,.0007)]:
        ht=min(.017,width*.5)
        profile=[(1,0),(.757,.454),(.18,1),(.092,.774),(0,.625),(-.092,.774),(-.18,1),
                 (-.757,.454),(-1,0),(-.755,-.467),(-.145,-1),(0,-.711),(.145,-1),(.755,-.467)]
        row=[(x,width*v,z+ht*h) for v,h in profile]
        if prev:
            for i in range(len(row)):
                m='mirror' if i in (0,1,8,9) else 'iron' if i in (3,4,5,6) else 'steel'
                g.face(m,[prev[i-1],prev[i],row[i],row[i-1]])
        else:g.face('iron',row[::-1])
        prev=row
    g.face('steel',prev)
    for s in (-1,1):
        tube(g,'brass',[(x,s*w,z+h) for x,w,h in
            [(-.12,.013,.016),(-.067,.010,.016),(.147,.008,.016),(.31,.006,.015),(.392,.004,.014)]],
            [.002,.0021,.0016,.0014,.0006],5)
        # A repeated thorn and diamond inlay catches light across the spine.
        for j in range(9):
            x=-.062+.043*j
            y=s*(.021-.00047*j)
            g.rod("gold",(x,s*.01,z+.016),(x+.017,y,z+.013),.0014,5)
            g.rod("gold",(x+.017,y,z+.013),(x+.031,s*.01,z+.016),.0014,5)
    g.box('gold',(.071,0,z+.012),(.267,.0025,.002),.0006)
    # Leather grip with two twisted strands trapped between fluted ferrules.
    g.rod('black',(-.431,0,z),(-.17,0,z),.034,14)
    for j in (-1,1):
        for da,m in [(0,'bronze'),(.202,'brass')]:
            path=[]
            for i in range(133):
                a=da+j*5*tau*i/132
                path.append((-.409+.218*i/132,.034*cos(a),z+.034*sin(a)))
            tube(g,m,path,.0022,5,axis=(1,0,0))
    for x,r,w,m in [(-.17,.056,.026,'bronze'),(-.19,.045,.018,'brass'),(-.205,.041,.013,'gold'),
                    (-.388,.042,.012,'brass'),(-.403,.045,.011,'gold'),(-.418,.047,.023,'bronze')]:
        g.rod(m,(x-w/2,0,z),(x+w/2,0,z),r,18)
    for s in (-1,1):
        outline=[(-.154,.011),(-.113,.068),(-.116,.114),(-.07,.185),(-.132,.164),
                 (-.166,.126),(-.189,.166),(-.187,.086),(-.207,.058),(-.175,.025)]
        plate(g,'bronze',[(x,s*y) for x,y in outline],.031,.055,.009)
        tube(g,'gold',[(x,s*y,.088) for x,y in [(-.155,.022),(-.138,.068),(-.14,.118),(-.083,.175)]],
             [.006,.004,.004,.001],6)
        loop(g,'brass',(-.16,s*.092,.087),(.017,0,0),(0,.032,0),.003,18)
        g.ball('red',(-.16,s*.092,.087),(.01,.022,.008),8)
        tube(g,'gold',[(-.136,s*.032,.077),(-.092,s*.064,.077),(-.09,s*.102,.077),
                      (-.114,s*.13,.077)],[.007,.005,.004,.003],7)
    g.box("brass",(-.15,0,z),(.092,.092,.066),.009,pi/4)
    g.box("iron",(-.15,0,.091),(.071,.071,.013),.004,pi/4)
    ruby(g,(-.15,0,.101),(.032,0,0),(0,.031,0),.024)
    g.ball('bronze',(-.463,0,.059),(.071,.064,.057),18)
    g.torus('gold',(-.463,0,.083),.054,.007,26)
    ruby(g,(-.463,0,.107),(.044,0,0),(0,.041,0),.027)
    for s in (-1,1):
        for i in range(5):
            a=s*(.433+.582*i)
            g.ball("gold",(-.463+.065*cos(a),.058*sin(a),.069),(.008,.008,.01),6)


def idol(g):
    # A cast-black goat reliquary fixed into a mortised altar block.
    for z,w,d,h,m in [
        (.034,.662,.43,.068,"slate"),(.081,.617,.392,.029,"gold"),
        (.114,.593,.374,.046,"slate"),(.196,.521,.352,.129,"black"),
        (.264,.553,.372,.021,"bronze"),(.297,.569,.381,.048,"slate")]:
        g.box(m,(0,.037,z),(w,d,h),.009)
    g.box('brass',(0,-.145,.197),(.277,.023,.094),.007)
    g.box('iron',(0,-.16,.197),(.246,.016,.078),.004)
    for i in range(-3,4):
        g.rod('brass',(i*.03-.009,-.169,.18),(i*.03,-.169,.215),.003,5)
        g.rod('brass',(i*.03,-.169,.215),(i*.03+.009,-.169,.18),.003,5)
    # Neck and head use nonconcentric sections to pull the long muzzle forward.
    def anatomy(rows,color):
        prev=None
        for z,cy,w,d in rows:
            row=oval((0,cy,z),(w,0,0),(0,d,0),24)
            if prev:g.bridge(color,prev,row)
            else:g.face(color,row[::-1])
            prev=row
        g.face(color,prev)
    anatomy([(.309,.041,.224,.141),(.367,.051,.211,.128),(.419,.055,.172,.127),
             (.53,.061,.142,.142),(.645,.077,.156,.157),(.765,.061,.157,.147)],"black")
    anatomy([(.453,-.266,.036,.046),(.474,-.259,.081,.086),(.518,-.232,.101,.143),
             (.556,-.195,.11,.181),(.593,-.138,.119,.199),(.681,-.079,.171,.204),
             (.749,-.041,.195,.203),(.799,-.026,.192,.195),(.858,-.008,.163,.167),
             (.904,.014,.117,.124),(.925,.014,.065,.073)],"black")
    tube(g,'iron',[(0,-.201,.763),(0,-.255,.679),(0,-.312,.605),(0,-.343,.566)],
         [.031,.035,.039,.024],10,axis=(1,0,0))
    # Broad triangular nose and thin lower lip.
    g.ball("iron",(0,-.36,.541),(.087,.042,.044),12)
    tube(g,'bronze',[(-.081,-.328,.487),(-.047,-.351,.479),(0,-.358,.471),
                     (.047,-.351,.479),(.081,-.328,.487)],.004,6)
    for s in (-1,1):
        g.ball('pitch',(.045*s,-.397,.55),(.021,.011,.013),8)
        # Cut brow planes and horizontal caprine pupils.
        tube(g,'iron',[(s*.063,-.223,.744),(s*.118,-.219,.785),(s*.172,-.169,.788),
             (s*.183,-.097,.761)],[.012,.028,.03,.014],8)
        g.ball("bronze",(s*.127,-.19,.729),(.061,.028,.038),12)
        g.ball("gold",(s*.127,-.208,.731),(.047,.024,.022),12)
        g.ball("pitch",(s*.128,-.231,.733),(.034,.004,.009),10)
        tube(g,"black",[(s*.159,-.129,.698),(s*.128,-.19,.651),(s*.094,-.266,.574)],
             [.038,.035,.016],9)
        # Paired swept ears with a shallow recessed inner fold.
        edge=[(.137,.004,.784),(.251,-.004,.831),(.328,.038,.832),
              (.423,.067,.806),(.343,.013,.713),(.218,-.011,.689),(.135,.007,.733)]
        edge=[(s*x,y,z) for x,y,z in edge][::-s]
        for j in range(len(edge)):
            g.face('iron',[edge[j-1],edge[j],(s*.247,.051,.759)])
            g.face('black',[edge[j],edge[j-1],(s*.273,.103,.777)])
        tube(g,'black',edge,[.021,.018,.013,.011,.015,.021,.024],7,True,axis=(0,1,0))
        # Ridged horns, cast in one piece and gilded along the outer surface.
        path=[]
        for i in range(21):
            t=i/20
            x=.121+.368*t+.069*sin(pi*t)+.047*sin(2*pi*t)
            y=.012+.147*t-.105*t*t
            z=.826+.424*t+.058*sin(2*pi*t)
            path.append((s*x,y,z))
        radii=[.092*(1-i/20)**.824+.002 for i in range(21)]
        tube(g,"gold",path,radii,12,axis=(0,1,0))
        for j in range(1,18,2):
            t=norm(add(path[j+1],mul(path[j-1],-1)))
            u=norm(cross(t,(0,1,0)))
            v=norm(cross(t,u))
            radius=radii[j]
            loop(g,"bronze" if j%4==1 else "brass",path[j],mul(u,radius),mul(v,radius),
                 .007 if j<8 else .004,12,5)
        # Incised neck fur and a split beard.
        for i in range(8):
            u=s*(.041+i*.014)
            tube(g,'iron' if i%3==0 else 'black',
                 [(u,-.071+i*.006,.548),(1.28*u,-.067+i*.006,.429),
                  (1.51*u,-.079+i*.006,.323)],[.015,.017,.002],6)
        for j in range(5):
            u=s*(.009+j*.013)
            tube(g,"black" if j%2==0 else "iron",[(u,-.277,.493),(1.035*u,-.258,.431),
                 (u*.927,-.234,.362+j*.003),(u*.436,-.241,.289+j*.014)],[.02,.019,.014,.001],6)
    loop(g,'gold',(0,-.216,.822),(.033,0,0),(0,0,.04),.005,16)
    g.ball('red',(0,-.22,.822),(.026,.021,.036),10)
    for s in (-1,1):
        tube(g,'gold',[(0,-.226,.778),(s*.094,-.182,.847),(s*.132,-.127,.877)],.006,6)
    loop(g,'bronze',(0,.043,.379),(.203,0,0),(0,.139,0),.012,28)


MODELS=(chalice,key,trap,wreath,coffin,urn,ring,dagger,idol)
ROTATIONS=(.09,-.806,.217,0,-.255,.062,-.111,.554,.03)


def build(g,key):
    index=(int(key)-17 if str(key).isnumeric() else [f.__name__ for f in MODELS].index(key))
    if not 0<=index<len(MODELS):raise ValueError('Unknown find')
    temp=Geometry(None)
    MODELS[index](temp)
    c,s=cos(ROTATIONS[index]),sin(ROTATIONS[index])
    vertices=[(x*c-y*s,x*s+y*c,z) for x,y,z in temp.v]
    xs,ys,zs=zip(*vertices)
    x0,y0,z0=(min(xs)+max(xs))/2,(min(ys)+max(ys))/2,min(zs)
    vertices=[(x-x0,y-y0,z-z0) for x,y,z in vertices]
    for face,m in zip(temp.f,temp.m):
        g.face(m,[vertices[i] for i in face])
