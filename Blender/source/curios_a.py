"""Found objects: carved wood, brass, bone, paint, ribbon and wax.
Each builder supplies local geometry only. The near side is negative Y.
"""
from math import sin, cos, sqrt, pi, tau
from random import Random
from meshkit import Geometry


def local(g,origin=(0,0,0),yaw=0,lean=0,roll=0):
    # A local frame. Positive lean tilts the top of an object away from camera.
    u,v=cos(lean),sin(lean)
    a,b=cos(yaw),sin(yaw)
    c,d=cos(roll),sin(roll)
    def pt(x,y,z):
        x,z=c*x+d*z,c*z-d*x
        y,z=y*u+z*v,z*u-y*v
        return (origin[0]+a*x-b*y,origin[1]+b*x+a*y,origin[2]+z)
    f=Geometry(None)
    f.face=lambda m,q:g.face(m,[pt(*p) for p in q])
    return f


def turned(g,x,y,section,n=32):
    last=None
    for m,r,z in section:
        row=[(x+r*cos(i*tau/n),y+r*sin(i*tau/n),z) for i in range(n)]
        if last is not None:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face(m,row)


def jewel(g,m,p,r,h=None,n=10):
    g.ball(m,p,(r,r,r if h is None else h),n)


def loop(g,m,p,r,t,n=24):
    f=local(g,p,lean=pi/2)
    f.torus(m,(0,0,0),r,t,n)


def strand(g,m,path,r,n=6):
    for a,b in zip(path,path[1:]):g.rod(m,a,b,r,n)


def portrait(g):
    rng=Random(8104)
    f=local(g,(0,-.176,.01479),yaw=-.056,lean=.344)
    # Oak support with a carved ogee section covered in battered leaf.
    f.box('walnut',(0,0,.574),(.938,.086,1.148),.012)
    f.box('blue',(0,-.0455,.574),(.745,.008,.944),.003)
    def edge(w,z,d):
        return [(-w,-d,.574-z),(w,-d,.574-z),(w,-d,.574+z),(-w,-d,.574+z)]
    section=[
        ('walnut',.469,.028),('bronze',.469,.058),('gold',.464,.066),
        ('brass',.448,.069),('bronze',.438,.059),('walnut',.432,.056),
        ('brass',.423,.079),('gold',.413,.087),('brass',.395,.086),
        ('bronze',.383,.061),('walnut',.378,.056),('bronze',.369,.059),
        ('gold',.365,.065),('brass',.357,.064),('bronze',.355,.050)]
    last=None
    for m,w,d in section:
        row=edge(w,w+.105,d)
        if last:f.bridge(m,last,row)
        last=row
    for s in (-1,1):
        for k in (-1,1):
            x,z=s*.406,.574+k*.511
            # Chamfered corner bosses with a petal rosette.
            loop(f,'bronze',(x,-.091,z),.041,.010)
            loop(f,'gold',(x,-.092,z),.048,.0043)
            for i in range(8):
                t=i*pi/4
                f.rod('gold',(x,-.103,z),(x+cos(t)*.032,-.095,z+sin(t)*.032),.007,6)
            jewel(f,'red',(x,-.106,z),.012,n=8)
            for i in range(2):
                dx,dz=(s,0) if i else (0,k)
                for t in (-1,1):
                    q=[(x-dx*(.041+.082*j/7)+dz*t*.015*sin(j*pi/7),
                        -.091+.006*sin(j*pi/7),
                        z-dz*(.041+.082*j/7)+dx*t*.015*sin(j*pi/7)) for j in range(8)]
                    strand(f,'gold',q,.0039,5)
        for i in range(2):
            w,n=(.297,21) if i==0 else (.391,28)
            for j in range(n):
                t=(2*j/(n-1)-1)*w
                x,z=(t,.574+s*.511) if i==0 else (s*.406,.574+t)
                jewel(f,'brass' if rng.random()<.23 else 'gold',(x,-.084,z),.0129,n=7)
            for j in range(29 if i==0 else 38):
                t=rng.uniform(-w,w)
                x,z=(t,.574+s*.451) if i==0 else (s*.346,.574+t)
                a=rng.uniform(.002,.006)
                f.face('walnut',[(x,-.067,z),(x+a,-.067,z+a*.39),(x-.001,-.067,z+a)])
    # A nocturne laid out in thin layers, like a cut and incised oil panel.
    def art(m,index,points):
        # Keep the painted area behind the inner edge of the frame.
        area=sum(x*v-z*u for ((x,z),(u,v)) in zip(points,points[1:]+points[:1]))
        if area<0:points=points[::-1]
        f.face(m,[(x,-.0503-index*.000216,z) for x,z in points])
    def ellipse(m,i,x,z,w,h,n=26):
        art(m,i,[(x+w*cos(j*tau/n),z+h*sin(j*tau/n)) for j in range(n)])
    def rect(m,i,x,z,w,h):
        art(m,i,[(x-w/2,z),(x+w/2,z),(x+w/2,z+h),(x-w/2,z+h)])
    def stroke(m,i,p,q,w):
        x,z=p;u,v=q
        l=max(.000001,((v-z)**2+(u-x)**2)**.5)
        dx,dz=(v-z)*w/l,(x-u)*w/l
        art(m,i,[(x+dx,z+dz),(u+dx*.34,v+dz*.34),(u-dx*.34,v-dz*.34),(x-dx,z-dz)])
    # Dark umber skyline, old clouds, a waning moon.
    ellipse('stone2',1,.136,.811,.133,.133,50)
    ellipse('paper',2,.136,.811,.121,.121,50)
    ellipse('ivory',3,.147,.814,.108,.113,48)
    for i in range(37):
        x=rng.uniform(-.324,.324);z=rng.uniform(.516,.984)
        if (x-.136)**2+(z-.811)**2>.021:
            ellipse('paper',1,x,z,.0017,.0017,5)
    for i in range(33):
        x=rng.uniform(-.264,.264);z=rng.choice([.684,.755,.843,.904,.958])+rng.uniform(-.017,.012)
        w=rng.uniform(.026,.139)
        art(rng.choice(['slate','slate','stone2','rag']),4+i%2,
            [(max(-.354,x-w),z),(x,z+rng.uniform(.002,.011)),(min(x+w,.354),z+.005),(x,z-.003)])
    for i,m in enumerate(('stone2','slate','ash')):
        last=None
        for j in range(43):
            x=(j/42-.5)*.71
            z=.559-i*.068+sin(x*19+i)*.041+sin(x*33+i)*.017+rng.uniform(-.018,.012)
            if last:art(m,6+i,[(last[0],.113),(x,.113),(x,z),last])
            last=x,z
    rect('water',9,0,.115,.71,.241)
    for i in range(97):
        x=rng.gauss(.116,.103); z=rng.uniform(.127,.354)
        if abs(x)<.284:
            stroke(rng.choice(['slate','stone2','ivory','rag']),10,(x-.022,z),(x+.044,z+.003),rng.uniform(.0006,.004))
    # Twin western towers. The higher spire has lost a finial.
    cx=-.058
    art('black',11,[(-.355,.223),(.103,.246),(.29,.336),(.123,.38),(-.355,.438)])
    rect('black',12,cx,.365,.363,.178)
    art('black',12,[(cx-.135,.53),(cx,.675),(cx+.135,.53)])
    art('slate',13,[(cx-.076,.558),(cx,.655),(cx+.076,.558)])
    art('ash',14,[(cx-.071,.555),(cx,.636),(cx+.071,.555)])
    rect('ash',14,cx,.386,.14,.173)
    def light(x,z,w,h,m='wax',idx=18):
        art(m,idx,[(x-w,z),(x-w,z+h*.74),(x,z+h),(x+w,z+h*.74),(x+w,z)])
    for s in (-1,1):
        x=cx+s*.106
        z=.645+(.033 if s<0 else 0)
        rect('black',14,x,.364,.094,z-.364)
        rect('ash',15,x+.013,.398,.036,z-.405)
        art('black',14,[(x-.043,z-.005),(x-.021,z+.052),(x+.005,z+.261),(x+.019,z+.051),(x+.046,z-.005)])
        art('slate',15,[(x+.003,z+.228),(x+.022,z+.029),(x-.001,z+.011)])
        for k in (-1,1):
            u=x+k*.036
            rect('black',16,u,.361,.016,z-.327)
            art('black',17,[(u-.012,z+.035),(u,z+.104),(u+.012,z+.035)])
            rect('rag',17,u+.005,.392,.004,z-.398)
            light(x+k*.013,z-.074,.006,.046,'cardboard' if k==s else 'slate')
            for t in (.509,.537,z-.014):
                rect('slate',17,x,t,.083,.006)
        for j in range(3):
            light(x+(j-1)*.021,.422,.006,.056,'slate' if j!=1 else 'wax')
        light(cx+s*.155,.388,.009,.103,'cardboard')
        rect('slate',14,cx+s*.171,.36,.007,.144)
    ellipse('black',15,cx,.537,.051,.051)
    ellipse('cardboard',16,cx,.537,.044,.044)
    ellipse('ash',17,cx,.537,.039,.039)
    for j in range(10):
        a=tau*j/10
        ellipse('wax',18,cx+.024*cos(a),.537+.024*sin(a),.0059,.0059,7)
    light(cx,.361,.04,.116,'rag',18)
    light(cx,.36,.033,.104,'black',19)
    rect('wax',20,cx+.003,.372,.003,.056)
    for i in range(5):
        rect('slate',20,cx,.348+i*.006,.124-i*.008,.003)
    # Thorn trees and the scoured bank in the foreground.
    def branch(x,z,t,l,w,k):
        u=max(-.354,min(.354,x+cos(t)*l));v=z+sin(t)*l
        stroke('black',23+k,(x,z),(u,v),w)
        if k:
            for side in (-1,1):
                branch(x*.24+u*.76,z*.24+v*.76,t+side*rng.uniform(.15,.87),
                       l*rng.uniform(.55,.93),w*.56,k-1)
    for x,z,h in ((-.306,.227,.183),(.277,.194,.235),(.332,.221,.145),(-.263,.152,.117),(.177,.214,.097)):
        for i in range(3):
            branch(x,z,pi/2+rng.uniform(-.41,.44),h,.009,4)
    art('black',27,[(-.355,.114),(.355,.114),(.355,.267),(.253,.232),(.097,.186),(-.158,.169),(-.355,.264)])
    for j in range(64):
        x=rng.uniform(-.336,.336); z=.143+.261*abs(x)
        stroke('black',28,(x,z),(x+rng.uniform(-.014,.016),z+rng.uniform(.019,.072)),.0032)
    # Fine network of fractures in the upper varnish.
    for i in range(13):
        x=rng.uniform(-.343,.343);z=rng.uniform(.166,.97)
        for j in range(rng.randint(2,7)):
            u=x+rng.uniform(-.03,.021);v=z-rng.uniform(.007,.045)
            if abs(u)>.348 or v<.122:break
            stroke('ash' if i%3 else 'cardboard',30,(x,z),(u,v),.00086)
            x,z=u,v
    # Folding rear strut keeps the panel upright.
    g.rod('walnut',(0,.043,.61),(0,.281,.009),.021,8)
    g.box('bronze',(0,.277,.009),(.104,.059,.018),.004)


def dice(g):
    # Each face uses its own local up vector. Opposite faces sum to seven.
    coords={1:[(0,0)],2:[(-1,1),(1,-1)],3:[(-1,1),(0,0),(1,-1)],
            4:[(-1,-1),(-1,1),(1,-1),(1,1)],
            5:[(-1,-1),(-1,1),(1,-1),(1,1),(0,0)],
            6:[(s,i) for s in (-1,1) for i in (-1,0,1)]}
    for i,(x,y,a) in enumerate([(-.217,.068,.295),(.189,.101,-.453)]):
        d=local(g,(x,y,.155),a)
        d.box('stone3' if i else 'ivory',(0,0,0),(.31,.31,.31),.028)
        for j,(u,v,k) in enumerate([(0,0,0),(0,-pi/2,0),(pi/2,-pi/2,0),(-pi/2,-pi/2,0),(pi,-pi/2,0),(0,pi,0)]):
            # The local Z direction is the outward face normal.
            f=local(d,(0,0,0),u,v,k)
            value=((6,4,5,2,3,1),(5,6,3,4,1,2))[i][j]
            for p,q in coords[value]:
                m='red' if value==1 else 'black'
                if j==5:continue
                f.cyl('bronze',(p*.082,q*.082,.1554),.025,.0012,14)
                f.cyl(m,(p*.082,q*.082,.1565),.0204,.0016,14)
        # A telltale plug of dull lead below the six.
        d.rod('steel',(.101,-.1556,-.071),(.101,-.1586,-.071),.009,9)
    for k,(x,y,n,m) in enumerate(((-.237,-.279,2,'red'),(.052,-.241,1,'black'),(.391,-.236,1,'green'))):
        for level in range(n):
            z=.018+level*.036
            g.cyl(m,(x,y,z),.141,.036,38)
            for i in range(10):
                a=tau*i/10+level*.13
                g.box('paper',(x+.127*cos(a),y+.127*sin(a),z),(.03,.024,.036),.001,rot=a)
            g.cyl('ivory',(x,y,z+.0185),.091,.002,26)
            g.cyl(m,(x,y,z+.020),.078,.002,26)
            g.torus('brass',(x,y,z+.021),.059,.003,20)
            for i in range(5):
                a=tau*i/5
                g.face('paper',[(x,y,z+.0213),(x+.044*cos(a),y+.044*sin(a),z+.0213),
                                (x+.023*cos(a+.62),y+.023*sin(a+.62),z+.0213)])


def lantern(g):
    # Ventilated, shuttered octagonal lamp in blackened steel.
    turned(g,0,0,[('black',.222,0),('iron',.241,.021),('black',.242,.048),
                   ('brass',.238,.058),('iron',.196,.087),('black',.184,.123),
                   ('bronze',.22,.143),('black',.221,.159)],8)
    turned(g,0,0,[('iron',.223,.583),('bronze',.236,.611),('black',.255,.623),
                   ('black',.251,.642),('iron',.136,.759),('bronze',.135,.776),
                   ('black',.107,.791),('iron',.106,.878),('black',.136,.882),
                   ('iron',.136,.897),('black',.044,.935),('bronze',.047,.966)],8)
    for i in range(8):
        a=i*pi/4
        x,y=.198*cos(a),.198*sin(a)
        g.cyl('iron',(x,y,.373),.014,.456,10)
        for z in (.184,.548):
            g.cyl('brass',(x,y,z),.018,.028,10)
        g.rod('black',(.249*cos(a),.249*sin(a),.636),(.129*cos(a),.129*sin(a),.769),.008,6)
        p=local(g,yaw=a+pi/8)
        p.box('red',(0,-.165,.37),(.139,.01,.423),.003)
        p.box('black',(0,-.099,.831),(.045,.009,.052),.003)
        for s in (-1,1):
            p.box('iron',(s*.068,-.177,.373),(.011,.012,.446),.003)
            p.rod('bronze',(s*.067,-.18,.196),(-s*.066,-.18,.52),.005,7)
        if i in (0,7,4):
            # Reddish light leaking through narrow cuts in the opaque shutters.
            for j in range(4):
                p.box('pitch',(0,-.171,.25+j*.062),(.093,.008,.047),.002)
                p.box('garnet',(0,-.175,.253+j*.062),(.077,.004,.008),.002)
        else:
            for j in range(6):
                p.box('black',(0,-.175,.232+j*.052),(.127,.014,.038),.004)
                p.box('iron',(0,-.185,.245+j*.052),(.127,.012,.012),.003)
        jewel(p,'brass',(0,-.191,.359),.012,n=8)
    g.rod('iron',(-.052,0,.968),(.052,0,.968),.018,12)
    loop(g,'bronze',(0,0,1.072),.107,.015,32)
    loop(g,'iron',(0,0,1.072),.119,.009,32)


def ballot(g):
    f=local(g,(.021,.091,0),-.148)
    for s in (-1,1):
        for k in (-1,1):
            jewel(f,'bronze',(s*.291,k*.189,.046),.054,.046,12)
    f.box('black',(0,0,.269),(.712,.472,.425),.033)
    for z,w,d,h,m in [(.092,.75,.512,.058,'iron'),(.121,.724,.503,.016,'brass'),
                         (.417,.73,.49,.024,'bronze'),(.45,.764,.522,.045,'black'),
                         (.475,.751,.511,.012,'gold'),(.499,.742,.502,.039,'black')]:
        f.box(m,(0,0,z),(w,d,h),.009)
    for s in (-1,1):
        f.box('bronze',(s*.313,-.239,.266),(.049,.028,.311),.006)
        f.box('brass',(s*.315,-.254,.267),(.017,.007,.283),.003)
        for d in (-1,1):
            f.box('bronze',(s*.351,d*.168,.27),(.028,.051,.301),.005)
            f.box('brass',(s*.327,d*.194,.52),(.061,.086,.01),.003)
            jewel(f,'gold',(s*.328,d*.194,.528),.011,.006,8)
        for k in range(5):
            jewel(f,'gold',(s*.313,-.258,.145+.06*k),.009,n=8)
        f.rod('bronze',(s*.341,0,.342),(s*.412,0,.342),.023,12)
        p=local(f,(s*.405,0,.261),yaw=pi/2)
        loop(p,'brass',(0,0,0),.083,.011)
    f.box('brass',(0,0,.535),(.539,.176,.043),.015)
    f.box('gold',(0,0,.557),(.488,.135,.018),.007)
    f.box('black',(0,0,.565),(.426,.077,.013),.006)
    for s in (-1,1):
        for k in (-1,1):
            jewel(f,'bronze',(s*.253,k*.059,.557),.009,.006,8)
        f.box('gold',(0,s*.184,.519),(.535,.005,.002))
        f.box('gold',(s*.267,0,.519),(.005,.37,.002))
        for j in range(3):
            f.box('bronze',(s*(.226-j*.053),-.24,.265),(.027,.021,.181-j*.047),.007)
    loop(f,'bronze',(0,-.241,.269),.118,.012)
    loop(f,'gold',(0,-.248,.269),.095,.004)
    f.rod('brass',(0,-.238,.269),(0,-.253,.269),.069,16)
    f.rod('black',(0,-.253,.289),(0,-.259,.289),.018,12)
    f.face('black',[(-.016,-.26,.228),(.016,-.26,.228),(.006,-.26,.289),(-.006,-.26,.289)])
    for i,(x,y) in enumerate(((-.256,-.339),(-.066,-.269),(.052,-.389),(.251,-.281),(.39,-.39))):
        m='marble' if i%2==0 else 'water'
        jewel(g,m,(x,y,.076),.076,n=20)


def gavel(g):
    # Head lies on the sounding block. Handle tapers down toward the table.
    x,y=-.284,.042
    turned(g,x,y,[('walnut',.305,0),('oak',.332,.025),('walnut',.335,.062),
                  ('brass',.322,.072),('walnut',.296,.103),('oak',.282,.112),
                  ('walnut',.281,.152),('oak',.27,.166)],48)
    for r,t,z in [(.281,.01,.131),(.237,.003,.167),(.23,.002,.167)]:
        g.torus('bronze',(x,y,z),r,t,48)
    # Along +X with the head axis almost on Y.
    f=local(g,(x,y,.344),yaw=-.316,roll=.29264)
    h=local(f,lean=-pi/2)
    turned(h,0,0,[('walnut',.143,-.269),('oak',.166,-.253),('walnut',.166,-.211),
                   ('brass',.178,-.195),('walnut',.158,-.169),('walnut',.112,-.128),
                   ('brass',.125,-.11),('walnut',.154,-.09),('walnut',.158,.09),
                   ('brass',.126,.11),('walnut',.112,.128),('walnut',.158,.169),
                   ('brass',.178,.195),('walnut',.166,.211),('oak',.166,.253),
                   ('walnut',.143,.269)],34)
    for s in (-1,1):
        h.torus('gold',(0,0,s*.194),.172,.008,36)
        h.torus('bronze',(0,0,s*.27),.116,.005,30)
        h.torus('brass',(0,0,s*.082),.154,.006,30)
    strand(h,'black',[(-.101,.116,.267),(-.057,.071,.271),(-.071,.043,.272),
                      (-.017,.013,.272),(-.023,-.022,.272),(.039,-.066,.271)],.005)
    strand(h,'black',[(-.071,.043,.272),(-.112,.029,.271),(-.127,.009,.27)],.003)
    r=local(f,roll=pi/2)
    turned(r,0,0,[('oak',.061,.102),('oak',.068,.195),('brass',.074,.21),
                   ('bronze',.074,.234),('walnut',.056,.252),('oak',.038,.488),
                   ('walnut',.043,.601),('brass',.054,.628),('walnut',.065,.668),
                   ('walnut',.077,.86),('oak',.086,.892),('brass',.086,.907),
                   ('walnut',.068,.939),('walnut',.018,.958)],24)
    for i in range(9):
        r.torus('pitch',(0,0,.663+i*.024),.063+.0017*i,.0034,22)
    for i in range(14):
        a=tau*i/14
        jewel(h,'brass',(.159*cos(a),.159*sin(a),0),.008,n=7)


def star(g,x,y,z,r,m='brass',n=7):
    for i in range(n):
        a=i*tau/n
        g.face(m,[(x,y,z),(x+.46*r*cos(a-pi/n),y+.46*r*sin(a-pi/n),z),
                  (x+r*cos(a),y+r*sin(a),z),(x+.46*r*cos(a+pi/n),y+.46*r*sin(a+pi/n),z)])


def ledger(g):
    rng=Random(800)
    f=local(g,yaw=-.21)
    f.box('paper',(0,0,.132),(.679,.873,.197),.013)
    for z in (.024,.241):
        f.box('velvet',(0,0,z),(.748,.936,.048),.013)
        f.box('red',(0,0,z+.005),(.741,.931,.03),.009)
    f.box('velvet',(-.355,0,.131),(.094,.937,.262),.034)
    for i in range(31):
        z=.045+i*.0057
        for s in (-1,1):
            f.box(rng.choice(('cardboard','wax','ivory')), (.023,s*.436,z),(.616,.004,.0019))
        f.box('cardboard',(.339,0,z),(.003,.804,.0019))
    for j in range(5):
        v=(j-2)*.192
        f.box('red',(-.358,v,.135),(.104,.028,.27),.011)
        f.box('bronze',(-.357,v,.136),(.11,.008,.272),.003)
    for s in (-1,1):
        for k in (-1,1):
            x=.345*s; y=.44*k
            f.face('brass',[(x,y,.266),(x-.131*s,y,.266),(x,y-.131*k,.266)][::s*k])
            f.box('bronze',(x-.059*s,y,.264),(.155,.028,.012),.004)
            f.box('bronze',(x,y-k*.059,.264),(.028,.155,.012),.004)
            jewel(f,'gold',(x-.014*s,y-.014*k,.27),.014,.009,10)
        for i in range(2):
            f.box('brass',(s*(.266+i*.011),0,.266),(.003,.736+i*.022,.002))
            f.box('brass',(0,s*(.368+i*.011),.266),(.532+i*.022,.003,.002))
        for j in range(21):
            y=-.413+j*.04
            f.rod('wax',(s*.307,y,.266),(s*.311,y+.023,.266),.0021,5)
        for j in range(13):
            x=-.243+j*.04
            f.rod('wax',(x,s*.407,.266),(x+.022,s*.411,.266),.0021,5)
    for r in (.183,.172,.098,.083):
        f.torus('brass',(-.032,.023,.267),r,.0036,40)
    for i in range(12):
        a=tau*i/12
        p=(-.032+.145*cos(a),.023+.145*sin(a),.271)
        f.rod('bronze',p,(-.032+.103*cos(a+.29),.023+.103*sin(a+.29),.271),.004,7)
        jewel(f,'gold',p,.007,.005,8)
    star(f,-.032,.023,.27,.083,'gold',8)
    jewel(f,'red',(-.032,.023,.281),.032,.014,12)
    f.box('pitch',(.38,0,.131),(.049,.125,.244),.013)
    f.box('bronze',(.31,0,.277),(.173,.123,.029),.012)
    f.box('brass',(.312,0,.294),(.12,.073,.014),.005)
    f.rod('gold',(.39,-.072,.252),(.39,.072,.252),.019,12)
    f.cyl('black',(.283,0,.306),.015,.009,10)
    f.box('red',(.151,-.467,.068),(.043,.149,.008),.003,rot=.19)


def seal(g):
    rng=Random(524)
    x,y=-.105,.102
    turned(g,x,y,[('brass',.154,0),('gold',.165,.014),('brass',.165,.046),
                  ('bronze',.145,.068),('gold',.132,.076),('brass',.109,.092),
                  ('brass',.093,.131),('bronze',.095,.155),('gold',.074,.166),
                  ('pitch',.072,.18),('walnut',.058,.236),('walnut',.044,.291),
                  ('oak',.055,.351),('walnut',.098,.443),('walnut',.109,.49),
                  ('walnut',.11,.512),('oak',.101,.547),('walnut',.081,.576),
                  ('walnut',.048,.589),('pitch',.017,.592)],36)
    for z,r,t,m in ((.022,.164,.004,'bronze'),(.048,.162,.005,'gold'),(.142,.095,.007,'gold'),
                    (.187,.072,.009,'brass'),(.203,.067,.004,'bronze'),(.504,.111,.005,'brass')):
        g.torus(m,(x,y,z),r,t,30)
    for i in range(24):
        a=tau*i/24
        g.rod('bronze',(x+.095*cos(a),y+.095*sin(a),.128),(x+.14*cos(a),y+.14*sin(a),.07),.006,6)
    # A crushed wax puddle with a raised rim and a matching intaglio mark.
    u,v=.158,-.157
    last=None
    for j,(r,z,m) in enumerate(((.157,.001,'red'),(.158,.012,'red'),(.135,.033,'red'),
                                 (.107,.044,'red'),(.095,.033,'red'),(.093,.026,'pitch'))):
        row=[]
        for k in range(52):
            a=k*tau/52
            d=r+(.012*sin(6*a)+.009*sin(9*a)+.004*sin(17*a))*(1-j/5)
            row.append((u+d*cos(a),v+d*sin(a),z+rng.uniform(-.003,.002)*(1-j/5) if j else z))
        if last:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face('pitch',last)
    g.torus('red',(u,v,.027),.081,.004,32)
    star(g,u,v,.031,.074,'red',7)
    g.torus('red',(u,v,.033),.026,.004,20)
    for x1,y1,r in ((.132,-.342,.013),(.027,-.282,.025),(.35,-.213,.018),(.321,-.233,.008)):
        jewel(g,'red',(x1,y1,r*.41),r,r*.41,10)
    for s in (-1,1):
        g.box('velvet',(u+.1*s,v+.129*s,.002),(.056,.298,.004),.001,rot=-.646)


def mask(g):
    f=local(g,(0,-.136,.049),lean=.457)
    # A cast shell with eye apertures, undercut nose, chased lattice and brow.
    outline=[(.461,.282),(.454,.362),(.424,.444),(.326,.416),(.238,.432),
             (.137,.415),(.046,.454),(0,.481),(0,.369),(0,.28),(0,.18),
             (0,.064),(.078,.097),(.164,.088),(.266,.094),(.366,.151)]
    for s in (-1,1):
        def p(x,z,offset=0):
            y=-.148+.848*x*x-.139*max(0,1-x/.092)*max(0,(.365-z)/.30)
            return s*x,y+offset,z
        eye=[]
        for i in range(16):
            t=tau*i/16
            u=cos(t)
            eye.append((.211+.136*u,.239+.029*u+.078*sin(t)*(.82+.18*abs(sin(t)))))
        def ring(amount,d=0):
            return [p((1-amount)*a+amount*c,(1-amount)*b+amount*e,d)
                    for ((a,b),(c,e)) in zip(eye,outline)][::s]
        last=None
        for j,(a,d,m) in enumerate(((0,.019,'bronze'),(0,-.013,'black'),(.063,-.021,'gold'),
                                    (.137,-.013,'brass'),(.194,-.009,'bronze'),(.234,-.009,'gold'),
                                    (.496,-.002,'brass'),(.77,-.004,'brass'),(.845,-.007,'bronze'),
                                    (.93,-.019,'gold'),(1,-.007,'brass'),(1,.023,'bronze'),
                                    (.54,.023,'velvet'),(0,.019,'pitch'))):
            current=ring(a,d)
            if last:f.bridge(m,current,last)
            last=current
        border=ring(.846,-.018)
        strand(f,'gold',border+[border[0]],.006,6)
        for j in range(16):
            b=ring(.282,-.015)[j]
            c=ring(.72,-.014)[j]
            d=ring(.494,-.016)[j-1]
            f.rod('gold',b,d,.0032,6);f.rod('bronze',d,c,.003,6)
            jewel(f,'gold',c,.006,n=6)
        # Tapered, ribbed horns arching round the temples.
        last=None
        for j in range(21):
            t=j/20
            a=-.7+t*2.43
            x=.273+.216*cos(a)
            z=.489+.199*sin(a)
            y=-.019+.067*t
            radius=.058*(1-t)**.85
            if j%2==1:radius*=.924
            row=[]
            for k in range(14):
                b=k*tau/14
                row.append((s*(x+radius*cos(b)*cos(a)),y+radius*sin(b),z+radius*cos(b)*sin(a)))
            if last:f.bridge('brass' if j%4==1 else 'bronze' if j%4==2 else 'gold',last[::s],row[::s])
            last=row
        for j in range(3):
            x,z=.37+.035*j,.37-.014*j
            jewel(f,'red' if j==0 else 'gold',p(x,z,-.021),.023-.004*j,.026-.003*j)
        # Silk ties twisted and fallen to the floor in two tails.
        for j in range(2):
            last=None
            for i in range(29):
                t=i/28
                x=.437+.153*sin(t*3.75)+.088*t+.025*j
                y=.016+.191*t+.052*sin(t*5+j)*t
                z=.327*(1-t)**2+.001+.004*sin(t*14)**2
                w=.026*(1-.19*sin(5*t))
                a=2.5*pi*t+j*.624
                b=cos(a)*w;c=sin(a)*w
                row=[(s*(x+b),y+c,z+.008*t),(s*x,y,z+.011+.008*t),
                     (s*(x-b),y-c,z+.008*t)]
                if last:
                    for k in (1,2):
                        g.face('velvet' if j else 'red',[last[k-1],last[k],row[k],row[k-1]])
                last=row
    for z,r in ((.402,.033),(.351,.012),(.309,.009)):
        jewel(f,'bronze',(0,-.171,z),r*1.3,r*1.4)
        jewel(f,'red',(0,-.187,z),r,r*1.19)
    # Small kickstand underneath the crown.
    for s in (-1,1):
        g.rod('bronze',(s*.08,-.094,.469),(s*.126,.165,.009),.009,8)
        g.rod('bronze',(s*.126,.165,.009),(s*.175,-.215,.191),.009,8)
        g.rod('bronze',(s*.089,-.23,.009),(s*.175,-.215,.191),.008,8)
        g.rod('bronze',(s*.126,.165,.009),(s*.089,-.23,.009),.009,8)
    g.rod('bronze',(-.089,-.23,.009),(.089,-.23,.009),.009,8)


def build(g,key):
    props={'portrait':portrait,'dice':dice,'lantern':lantern,'ballot':ballot,
           'gavel':gavel,'ledger':ledger,'seal':seal,'mask':mask}
    props[key](g)
