"""Temple trades. Lathed stone and cast bell profiles, carved wood, worn metal."""
from math import pi, sin, cos, tau, hypot
from random import Random


def turned(g,x,y,profile,n=48):
    """Closed section in (radius,height) from outer lip to interior."""
    prev=None
    for mat,r,z in profile:
        ring=[(x+r*cos(tau*i/n),y+r*sin(tau*i/n),z) for i in range(n)]
        if prev:
            g.bridge(mat,prev,ring)
        prev=ring


def brace(g,mat,x,y,z,v,w,h,width,thickness):
    # Timber with its thickness along X, oblique in the YZ plane
    l=hypot(w-y,h-z)
    u=(h-z)*width/(2*l); t=(y-w)*width/(2*l)
    a=[(x-thickness*.5,y+u,z+t),(x-thickness*.5,y-u,z-t),
       (x+thickness*.5,y-u,z-t),(x+thickness*.5,y+u,z+t)]
    b=[(v+i-x,w+j-y,h+k-z) for i,j,k in a]
    g.face(mat,a[::-1]);g.face(mat,b);g.bridge(mat,a,b)


def stand(g,x,y,offset):
    # Freestanding bronze pricket with five cups and guttered wax
    turned(g,x,y,[('iron',.30,.025),('bronze',.30,.079),('iron',.23,.106),
                  ('bronze',.23,.14),('bronze',.09,.27),('brass',.09,.33),
                  ('iron',.054,.365),('iron',.045,1.43),('brass',.084,1.45),
                  ('bronze',.052,1.53),('bronze',.046,1.82)],20)
    for i in range(-2,3):
        h=1.82-.161*abs(i)
        u=x+.245*i
        if i:
            last=x,y,1.305-.138*abs(i)
            for j in range(1,8):
                a=j*pi/14
                p=(x+.245*i*sin(a),y,h-(h-1.305+.138*abs(i))*cos(a))
                g.rod('bronze',last,p,.021,8)
                last=p
        g.cyl('brass',(u,y,h),.038,.066,14,.085)
        g.torus('bronze',(u,y,h+.035),.078,.011,12)
        l=.099+.186*abs(sin(i*31+offset))
        g.cyl('wax',(u,y,h+.038+l/2),.048,l,12,.044)
        g.rod('black',(u,y,h+.038+l),(u+.005,y,h+.061+l),.004,5)
        for k in range(4):
            a=4.27*k+offset
            d=l*(.12+.68*abs(sin(i+k)))
            g.ball('wax',(u+.044*cos(a),y+.044*sin(a),h+.034+l-d/2),
                   (.008,.008,d/2),6)
    g.collision((x,y,1.0),(.96,.41,2))


def baptistry(g):
    g.group('Baptistry - the still water')
    x,y=14,27.38
    g.collision((x,y,.65),(1.79,1.79,1.3))
    for mat,r,z,h,top in [('slate',.974,.083,.13,.974),('limestone',.95,.192,.088,.886),
                 ('marble',.78,.269,.076,.78),('bronze',.726,.325,.036,.726),
                 ('marble',.74,.392,.098,.594),('slate',.585,.62,.36,.585),
                 ('brass',.63,.812,.044,.63),('ivory',.64,.86,.08,.738)]:
        g.cyl(mat,(x,y,z),r,h,8,top)
    for i in range(8):
        a=i*pi/4
        u,v=x+.543*cos(a),y+.543*sin(a)
        g.cyl('marble',(u,v,.621),.096,.376,12,.085)
        g.cyl('ivory',(u,v,.481),.113,.08,12,.085)
        g.cyl('ivory',(u,v,.757),.082,.076,12,.113)
        for z in (.526,.712):
            g.torus('bronze',(u,v,z),.094,.009,12)
    turned(g,x,y,[('slate',.62,.855),('marble',.716,.886),('marble',.816,.95),
                   ('ivory',.881,1.04),('marble',.904,1.112),('brass',.915,1.123),
                   ('slate',.915,1.237),('brass',.933,1.25),('marble',.94,1.29),
                   ('ivory',.916,1.324),('marble',.793,1.324),('ivory',.768,1.30),
                   ('leak',.765,1.214),('moss',.737,1.149),('marble',.68,1.02)],64)
    g.cyl('water',(x,y,1.186),.77,.045,64)
    for i in range(32):
        a=i*tau/32
        def q(t,z,r=.918):
            return x+r*cos(a+t),y+r*sin(a+t),z
        for s in (-1,1):
            g.rod('brass',q(0,1.228),q(s*.083,1.178),.006,5)
            g.rod('brass',q(0,1.133),q(s*.083,1.178),.006,5)
        g.ball('ivory' if i%4==0 else 'bronze',q(0,1.178),(.022,.022,.033),6)
    # Flecks of debris on the surface.
    rng=Random(18)
    for _ in range(36):
        a=rng.random()*tau;r=.72*rng.random()**.36
        g.box(rng.choice(('moss','ash','rag')),(x+r*cos(a),y+r*sin(a),1.209),
              (rng.uniform(.014,.048),rng.uniform(.008,.026),.002),rot=a)
    for s in (-1,1):
        stand(g,x+s*1.72,27.30,s*1.7)
        for y0 in (22.5,25.6):
            u=x+s*3.80
            g.collision((u,y0,.51),(.70,2.34,1.02))
            g.box('walnut',(u,y0,.456),(.56,2.32,.096),.014)
            g.box('velvet',(u-.015*s,y0,.515),(.446,2.174,.055),.023)
            for sz in (.604,.745,.886):
                g.box('walnut',(u+s*(.249+(sz-.6)*.15),y0,sz),(.068,2.31,.137),.009)
            g.box('oak',(u+s*.307,y0,.986),(.112,2.38,.083),.021)
            for t in (-1,1):
                b=y0+t*1.11
                g.box('oak',(u,b,.372),(.584,.111,.706),.024)
                g.box('walnut',(u,b,.082),(.657,.163,.132),.018)
                g.box('walnut',(u,b,.736),(.64,.156,.065),.017)
                g.cyl('oak',(u+.245*s,b,.816),.064,.271,12)
                g.ball('oak',(u+.245*s,b,.976),(.088,.088,.108),10)
                g.rod('brass',(u,b,.276),(u,b+.063*t,.276),.09,12)


def pipes(g,x,y):
    g.collision((x,y,1.66),(1.66,.675,3.32))
    g.box('walnut',(x,y,.61),(1.66,.635,1.19),.024)
    g.box('walnut',(x,y-.201,2.205),(1.635,.15,2.51),.016)
    for z in (.119,.956,1.197,3.444):
        g.box('oak',(x,y,z),(1.79,.731,.111),.022)
        g.box('bronze',(x,y,z+.055),(1.775,.726,.021),.006)
    for i in range(-5,6):
        u=x+.13*i
        h=3.948-abs(i)*.247
        mat='steel' if abs(i)%3 else 'brass'
        g.cyl(mat,(u,y+.065,(h+1.493)/2),.058,h-1.493,16)
        g.cyl(mat,(u,y+.065,1.376),.024,.263,14,.059)
        g.cyl('black',(u,y+.065,h+.001),.051,.002,16)
        g.box('black',(u,y+.121,1.531),(.071,.013,.07))
        g.box('steel',(u,y+.132,1.564),(.08,.014,.011))
        for z in (1.477,h-.031):
            g.cyl('brass',(u,y+.065,z),.061,.036,16)
        g.box('oak',(u,y+.321,.53),(.096,.034,.684),.012)
    for s in (-1,1):
        g.box('oak',(x+s*.76,y+.048,2.317),(.102,.343,2.176),.013)
        g.cyl('brass',(x+s*.76,y+.048,3.583),.076,.179,12,.018)
        g.ball('brass',(x+s*.76,y+.048,3.675),(.045,.045,.068),10)
    g.box('walnut',(x,y+.172,2.016),(1.607,.048,.065),.009)


def score(g,x,y,z,sign):
    # Two almost vertical music sheets. Ink flecks and staff rules.
    rng=Random(int(x*39))
    for side in (-1,1):
        u=x+side*.105
        g.box('paper',(u,y,z),(.201,.008,.268))
        for j in range(5):
            v=z+.081-j*.041
            for k in range(5):
                g.box('ash',(u,y+sign*.00455,v+.005*k),(.18,.001,.001))
            for k in range(5):
                p=u-.076+k*.034
                g.box('black',(p,y+sign*.005,rng.uniform(v,v+.021)),(.007,.002,.007))
                g.box('black',(p+.003,y+sign*.005,v+.014),(.0014,.002,.019))


def music(g):
    g.group('Music room - choir rehearsal')
    for u in (11.8,16.2):
        pipes(g,u,7.15)
    x=14
    g.collision((x,7.287,.77),(1.78,.868,1.54))
    g.collision((x,8.035,.28),(.956,.423,.56))
    g.box('walnut',(x,7.066,.723),(1.734,.461,1.39),.034)
    for z,d,w,h in [(.118,.536,1.786,.126),(.656,.893,1.846,.107),(.824,.624,1.775,.072),
                    (1.362,.568,1.826,.066),(1.449,.628,1.863,.084)]:
        g.box('walnut',(x,6.862+d/2,z),(w,d,h),.017)
        g.box('brass',(x,6.861+d/2,z+h/2-.009),(w+.003,d+.003,.009))
    for i in (-1,0,1):
        u=x+.541*i
        g.box('oak',(u,7.309,1.09),(.491,.051,.444),.018)
        g.box('walnut',(u,7.344,1.09),(.424,.039,.381),.018)
        g.rod('brass',(x+i*.089,7.265,.114),(x+i*.118,7.57,.075),.025,10)
        g.ball('brass',(x+i*.118,7.57,.075),(.041,.072,.023),10)
    for s in (-1,1):
        u=x+s*.807
        g.box('walnut',(u,7.519,.766),(.108,.475,.145),.022)
        g.box('oak',(u,7.51,.095),(.155,.459,.147),.024)
        g.cyl('walnut',(u,7.632,.392),.048,.482,14,.061)
        for z in (.184,.276,.533,.616):
            g.cyl('oak',(u,7.632,z),.078,.044,14,.064)
        for b in (-1,1):
            g.box('walnut',(x+s*.396,8.035+b*.142,.27),(.061,.067,.468),.008)
    g.box('walnut',(x,8.035,.466),(.956,.397,.079),.014)
    g.box('velvet',(x,8.035,.542),(.938,.386,.081),.026)
    # A0, B0, then seven complete octaves and C8
    g.box('black',(x,7.567,.722),(1.515,.296,.032))
    for j in range(52):
        u=x-(j-25.5)*.0288
        if j not in (13,29,30,46):
            g.box('ivory' if j%7 else 'paper',(u,7.56,.748-.012*(j in (16,23,42))),(.0278,.291,.034),.0016)
        if (j-2)%7 in (0,1,3,4,5) and j<51:
            g.box('black',(u-.0144,7.521,.779),(.0169,.171,.031),.0026)
    g.box('walnut',(x,7.399,.936),(.681,.155,.034),.007)
    score(g,x,7.375,1.087,1)
    for s in (-1,1):
        for j in range(3 if s<0 else 2):
            u=x+s*3.82
            v=(9.42 if s<0 else 12.08)+1.395*j
            g.collision((u-.236*s,v,.717),(1.144,.754,1.434))
            g.box('oak',(u,v,.483),(.49,.481,.077),.015)
            g.box('velvet',(u,v,.535),(.468,.451,.063),.02)
            for d in (-1,1):
                for t in (-1,1):
                    g.rod('walnut',(u+d*.227,v+t*.217,.023),(u+d*.19,v+t*.194,.475),.028,8)
                g.rod('oak',(u+.198*s,v+d*.201,.43),(u+.258*s,v+d*.201,1.022),.027,8)
            g.box('oak',(u+.244*s,v,.91),(.056,.446,.181),.018)
            p=u-.685*s
            for k in range(3):
                a=k*tau/3
                g.rod('iron',(p,v,.23),(p+.233*cos(a),v+.233*sin(a),.031),.012,8)
            g.cyl('iron',(p,v,.64),.016,.987,10)
            g.box('black',(p,v,1.212),(.028,.47,.288),.008)
            g.box('bronze',(p+.035*s,v,1.066),(.102,.488,.026),.006)
            if j!=1:
                g.box('paper',(p+.018*s,v,1.195),(.009,.352,.234))
                for i in range(7):
                    g.box('ash',(p+.024*s,v,1.117+i*.025),(.002,.295,.005))


def chain(g,x,y,z,count):
    for i in range(count):
        p=[]
        for j in range(12):
            a=tau*j/12; r=.041*cos(a)
            p.append((x+(r if i%2 else 0),y+(0 if i%2 else r),z-i*.128+.082*sin(a)))
        for j in range(12):
            g.rod('rust' if i%7==0 else 'iron',p[j-1],p[j],.011,5)


def belfry(g):
    g.group('Bell chamber - the great bell')
    x,y=26.78,8
    g.collision((x,y,2.925),(1.73,5.95,5.85))
    # Oak bents shod with square iron hoops
    for s in (-1,1):
        u=y+s*2.66
        g.box('oak',(x,u,.228),(1.737,.643,.414),.042)
        g.box('walnut',(x,u,3.173),(.507,.469,5.637),.038)
        for k in (-1,1):
            g.rod('oak',(x+k*.75,u,.298),(x+k*.15,u,2.64),.159,8)
            g.box('iron',(x+k*.612,u,.246),(.169,.659,.436),.014)
            if s == 1: g.box('walnut',(x+k*.32,8,5.838),(.236,6.376,.438),.02)
        brace(g,'oak',x,u,3.34,x,y+1.062*s,5.639,.331,.383)
        for z in (.635,2.65,3.354,5.455,6.035):
            g.box('iron',(x,u,z),(.549,.511,.199),.014)
            for d in (-1,1):
                g.rod('rust',(x-.259,u+d*.144,z),(x-.312,u+d*.144,z),.051,8)
        g.box('oak',(x,u,6.175),(.946,.546,.228),.024)
    g.box('oak',(x,y,5.574),(.495,3.373,.314),.019)
    for s in (-1,1):
        g.box('iron',(x,y+s*.989,5.805),(.953,.149,.877),.016)
        g.rod('steel',(x-.445,y+s*.989,5.791),(x-.543,y+s*.989,5.791),.054,8)
        chain(g,x-.411,y+1.982*s,5.76,24 if s==-1 else 35)
    # Bronze crown loops, yoke and clapper
    for i in range(4):
        a=i*pi/4
        for s in (-1,1):
            g.rod('bronze',(x+.258*s*cos(a),y+.258*s*sin(a),4.341),
                  (x+.132*s*cos(a),y+.132*s*sin(a),4.86),.061,9)
    g.box('oak',(x,y,4.926),(.51,1.631,.306),.031)
    for s in (-1,1):
        g.box('iron',(x,y+s*.541,5.185),(.562,.14,.854),.021)
        for z in (4.965,5.476):
            g.rod('rust',(x-.266,y+s*.541,z),(x-.341,y+s*.541,z),.046,8)
    turned(g,x,y,[
        ('bronze',.741,2.141),('brass',.911,2.117),('bronze',.952,2.167),
        ('bronze',.951,2.209),('bronze',.863,2.302),('bronze',.772,2.432),
        ('brass',.768,2.459),('bronze',.704,2.58),('bronze',.643,2.771),
        ('bronze',.588,3.045),('bronze',.553,3.326),('bronze',.536,3.659),
        ('bronze',.523,3.948),('bronze',.507,4.118),('brass',.488,4.176),
        ('bronze',.439,4.245),('bronze',.346,4.311),('bronze',.18,4.36),
        ('bronze',.008,4.37),('iron',.008,4.22),('iron',.322,4.167),
        ('iron',.407,4.026),('iron',.467,3.331),('iron',.501,2.941),
        ('iron',.598,2.501),('iron',.741,2.141)],64)
    for z,r,t in [(2.19,.949,.016),(2.306,.864,.012),(2.494,.74,.019),
                  (3.746,.536,.023),(3.787,.536,.008),(4.022,.52,.016),(4.088,.517,.01)]:
        g.torus('brass' if t<.015 else 'bronze',(x,y,z),r,t,48)
    for i in range(24):
        a=tau*i/24
        def p(d,z,r=.534):
            return x+r*cos(a+d),y+r*sin(a+d),z
        for side in (-1,1):
            g.rod('brass',p(.119*side,3.914),p(0,3.996),.011,5)
            g.rod('bronze',p(.119*side,3.914),p(0,3.81),.013,5)
        g.ball('brass',p(0,3.903),(.023,.023,.041),6)
        if i%3==0:
            g.rod('bronze',p(0,3.745),p(0,3.421,.547),.019,7)
            g.ball('brass',p(0,3.421,.547),(.032,.032,.056),6)
    g.cyl('iron',(x,y,2.843),.054,2.944,12)
    g.ball('iron',(x,y,1.961),(.197,.197,.282),16)
    g.cyl('rust',(x,y,1.507),.096,.248,12,.047)
    # A faded haul rope from the yoke to the floor
    q=[(x-.248,8.66,4.963),(x-.62,8.68,4.64),(x-.75,8.682,2.742),
       (x-.704,8.697,1.451),(x-.698,8.681,.392),(x-.711,8.43,.086)]
    for a,b in zip(q,q[1:]):
        g.rod('rag',a,b,.032,9)
    for i in range(6):
        g.torus('rag',(x-.39+.011*i,8.213,.064+i*.046),.386-i*.011,.027,26)
    # Sorting benches, spare rope and iron straps
    for s in (-1,1):
        u,v=22.41,8+s*3.784
        g.collision((u,v,.595),(2.726,.834,1.19))
        for i in (-1,1):
            for k in (-1,1):
                g.box('walnut',(u+i*1.12,v+k*.292,.496),(.108,.108,.924),.009)
            g.box('oak',(u,v+i*.292,.431),(2.47,.057,.116),.009)
        for k in range(-2,3):
            g.box('oak',(u,v+k*.161,.974),(2.726,.155,.102),.008)
        for i in range(5):
            g.torus('rag',(u-.583,v,1.058+i*.047),.32-.005*i,.026,22)
            g.box('rust' if i==3 else 'iron',(u+.29+i*.161,v,1.049),(.101,.54,.042),.009,rot=.1*sin(i))
            for k in (-1,1):
                g.cyl('black',(u+.29+i*.161,v+k*.161,1.072),.02,.008,7)


def build(g):
    baptistry(g)
    music(g)
    belfry(g)
