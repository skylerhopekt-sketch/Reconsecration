"""Objects recovered in the second wing. Local Z up, forward toward -Y."""
from math import cos, sin, atan2, pi, tau, sqrt
from random import Random
from meshkit import Geometry


def _place(g,model,x=0,y=0,z=0,yaw=0,pitch=0,roll=0,ground=True):
    """Transform the local design onto its plinth, preserving polygon winding."""
    s,c=sin(yaw),cos(yaw)
    d,e=sin(pitch),cos(pitch)
    f,h=sin(roll),cos(roll)
    def rot(u,v,w):
        u,w=h*u+f*w,-f*u+h*w
        v,w=e*v-d*w,d*v+e*w
        return (x+c*u-s*v,y+s*u+c*v,z+w)
    pts=[rot(*p) for p in model.v]
    if ground:
        off=min(p[2] for p in pts)
        pts=[(a,b,c-off) for a,b,c in pts]
    for m,face in zip(model.m,model.f):
        g.face(m,[pts[j] for j in face])


def _lathe(g,p,profile,n=32):
    x,y,z=p
    last=None
    for t,r,m in profile:
        row=[(x+r*cos(j*tau/n),y+r*sin(j*tau/n),z+t) for j in range(n)]
        if last:g.bridge(m,last,row)
        else:g.face(m,row[::-1])
        last=row
    g.face(m,row)


def _curve(g,m,path,r,n=5):
    prev=None
    for k,(x,y,z) in enumerate(path):
        u=path[max(0,k-1)]
        v=path[min(len(path)-1,k+1)]
        a,b,c=[v[j]-u[j] for j in range(3)]
        l=sqrt(a*a+b*b+c*c)
        if l<1e-6:continue
        a,b,c=a/l,b/l,c/l
        if prev:
            dot=a*i+b*j+c*h
            i,j,h=i-dot*a,j-dot*b,h-dot*c
        else:
            i,j,h=(-b,a,0.) if abs(c)<.99 else (0.,-c,b)
        l=sqrt(i*i+j*j+h*h)
        if l<1e-7:continue
        i,j,h=i/l,j/l,h/l
        t,w,q=b*h-c*j,c*i-a*h,a*j-b*i
        radius=r if isinstance(r,(int,float)) else r[k]
        row=[]
        for l in range(n):
            u,v=radius*cos(tau*l/n),radius*sin(tau*l/n)
            row.append((x+i*u+t*v,y+j*u+w*v,z+h*u+q*v))
        if prev:g.bridge(m,prev,row)
        else:g.face(m,row[::-1])
        prev=row
    if prev:g.face(m,prev)


def _ribbon(g,x,y,z,scale=1):
    for s in (-1,1):
        row=None
        for i in range(19):
            t=i*pi/18
            y0=y+s*scale*.298*sin(t)
            z0=z+scale*(.067*sin(2*t)+.033*sin(t))
            x0=x+.041*cos(t)+s*.022*sin(2*t)
            r=scale*(.044+.026*sin(t))
            edge=[(x0-r,y0,z0),(x0+r,y0,z0+.012*cos(t))]
            if row:g.face('red',[row[0],edge[0],edge[1],row[1]])
            row=edge
        row=None
        for i in range(13):
            t=i/12
            u=x+s*.234*t+.023*sin(t*5)
            v=y-.299*t
            w=z-.161*t+.031*sin(t*9)
            edge=[(u-.023,v-.025,w),(u+.023,v+.025,w+.007)]
            if row:g.face('velvet',[row[0],edge[0],edge[1],row[1]])
            row=edge
    g.ball('red',(x,y,z),(.066,.085,.058),n=12)


def braid(g):
    rng=Random(726)
    # Napkin turned twice, hemmed along the bias.
    for k in range(3):
        g.box('ivory' if k==0 else 'upholstery',(0,0,.022+.036*k),(1.795-.03*k,.897-.015*k,.051),.024,rot=-.049+.061*k)
    row=None
    for k in range(38):
        x=-.857+1.714*k/37
        edge=[]
        for t in range(13):
            y=(t/12-.5)*.875
            z=.126+.011*cos(7*x+5*y)+.006*sin(19*x-5*y)
            edge.append((x-.026*y,y+.03*x,z))
        if row:
            for t in range(12):
                g.face('paper' if t in (0,11) else 'upholstery',[row[t],edge[t],edge[t+1],row[t+1]])
        row=edge
    for t in [-1,1]:
        for d in [.379,.395]:
            _curve(g,'walnut',[(x,.03*x+t*d,.139+.01*cos(7*x+5*t*d)) for x in [-.847+j*.0469 for j in range(37)]],.0027,4)
    def center(t):
        return (.039*sin(6.7*t)+.076*sin(4.1*t),.255+.006*cos(5*t))
    # Each of the three bundles crosses over, then under, its neighbours.
    for i in range(3):
        for j in range(6):
            path=[];radii=[]
            for k in range(65):
                t=k/64
                a=t*tau*3+i*tau/3
                u=-.663+1.224*t
                v,w=center(t)
                s=.98-.36*t
                v+=.099*s*sin(a)
                w+=.061*s*sin(2*a)
                if j>0:
                    theta=(j-1)*tau/5+.54*sin(a)
                    v+=.046*s*cos(theta)
                    w+=.046*s*sin(theta)
                path.append((u,v,w))
                radii.append((.051 if j==0 else .009)*s)
            _curve(g,'tarp' if not j else ('pitch' if j%2 else 'black'),path,radii,8 if not j else 3)
    for s,t,x in [(-1,0,-.66),(1,1,.56)]:
        y,z=center(t)
        for j in range(19):
            a=rng.uniform(-.105,.123)
            path=[(x+s*.209*k/6,y+a*k/6+.013*sin(j+k),z-.079*k/6+.023*sin(k*.6+j)) for k in range(7)]
            _curve(g,'black' if j%3 else 'pitch',path,[.025-.0038*k for k in range(7)],4)
        g.rod('red',(x-.045,y,z),(x+.045,y,z),.135 if s<0 else .109,14)
        _ribbon(g,x,y,z+.107,.814 if s>0 else 1)


def lye(g):
    _lathe(g,(0,0,0),[(0,.297,'glass'),(.023,.342,'glass'),(.057,.355,'glass'),(.092,.353,'glass'),
            (.116,.341,'glass'),(.836,.341,'glass'),(.876,.358,'glass'),(.924,.351,'glass'),
            (1,.308,'glass'),(1.059,.186,'glass'),(1.081,.143,'glass'),(1.227,.143,'glass'),
            (1.248,.174,'glass'),(1.316,.174,'glass'),(1.344,.147,'glass'),(1.344,.124,'glass')],40)
    g.cyl('cardboard',(0,0,1.402),.121,.163,24,.139)
    g.cyl('oak',(0,0,1.488),.129,.012,24)
    for j in range(29):
        a=tau*j/29
        g.rod('glass',(.343*cos(a),.343*sin(a),.108),(.343*cos(a),.343*sin(a),.85),.009,5)
    # Curved label. The skull and the crossed bones are printed on the curve.
    def pt(x,z,r=.363):return (r*sin(x/.363),-r*cos(x/.363),z)
    def band(m,x1,x2,z1,z2,r,n):
        for k in range(n):
            u=x1+(x2-x1)*k/n;v=x1+(x2-x1)*(k+1)/n
            g.face(m,[pt(u,z1,r),pt(v,z1,r),pt(v,z2,r),pt(u,z2,r)])
    band('paper',-.354,.354,.187,.804,.36,25)
    for z in [.221,.773]:
        band('red',-.332,.332,z-.012,z+.012,.363,25)
        band('ash',-.34,.34,z+.017,z+.022,.364,25)
    for s in (-1,1):
        band('red',s*.321-.011,s*.321+.011,.21,.78,.364,2)
    def dot(m,x,z,w,h,r):
        for j in range(18):
            a=tau*j/18;b=tau*(j+1)/18
            g.face(m,[pt(x,z,r),pt(x+w*cos(a),z+h*sin(a),r),pt(x+w*cos(b),z+h*sin(b),r)])
    for s in [-1,1]:
        for j in range(16):
            a,b=-.178+j*.02225,-.178+(j+1)*.02225
            g.face('black',[pt(a,.355+s*a*.426-.014,.367),pt(b,.355+s*b*.426-.014,.367),
                            pt(b,.355+s*b*.426+.014,.367),pt(a,.355+s*a*.426+.014,.367)])
        for t in (-1,1):
            for k in (-1,1):
                dot('black',.18*t,.355+s*.076*t+.014*k,.022,.02,.37)
    # Slightly domed enamel skull, negative bone-colour details.
    g.ball('black',(0,-.346,.604),(.153,.056,.123),20)
    g.box('black',(0,-.381,.505),(.165,.039,.091),.015)
    for s in [-1,1]:
        g.ball('paper',(.069*s,-.396,.607),(.044,.011,.041),12)
    g.face('paper',[(0,-.412,.576),(-.023,-.412,.536),(.023,-.412,.536)])
    for j in range(5):
        g.box('paper',((j-2)*.029,-.404,.469),(.006,.009,.034))
    for j in range(4):
        g.torus('rag' if j%2 else 'wax',(0,0,1.114+.024*j),.156,.014,n=25)
    _curve(g,'walnut',[(.081,-.137,1.169),(.157,-.175,1.054),(.171,-.269,.983),(.223,-.282,.915)],.009)
    g.ball('velvet',(.218,-.287,.913),(.069,.023,.078),12)
    g.rod('red',(.218,-.291,.913),(.218,-.318,.913),.059,12)


def mirror(g):
    a=Geometry(None)
    # Oval rim, silvered face and decorative scallops.
    ring=None
    for w,h,z,m in [(.392,.489,-.073,'bronze'),(.469,.557,-.023,'brass'),(.473,.565,.016,'gold'),
                    (.436,.526,.058,'bronze'),(.42,.516,.043,'brass'),(.402,.498,.071,'gold'),
                    (.388,.481,.041,'bronze'),(.381,.474,.037,'mirror')]:
        row=[(w*cos(tau*j/56),.278+h*sin(tau*j/56),z) for j in range(56)]
        if ring:a.bridge(m,ring,row)
        else:a.face(m,row[::-1])
        ring=row
    a.face('mirror',ring)
    for j in range(38):
        t=tau*j/38
        a.ball('gold' if j%2 else 'bronze',(.444*cos(t),.278+.539*sin(t),.047),(.026,.025,.022),6)
    for s in [-1,1]:
        for yy,dd in [(-.171,-1),(.707,1)]:
            path=[]
            for j in range(27):
                u=j/26;v=u*tau*1.49
                r=.145*(1-.8*u)
                path.append((s*(.101+r*cos(v)),yy+dd*(.086+r*sin(v)),.037+.013*sin(u*6)))
            _curve(a,'gold',path,.018,6)
    a.ball('garnet',(0,.836,.085),(.063,.082,.033),12)
    # Tarnished carved handle.
    h=Geometry(None)
    _lathe(h,(0,0,0),[(0,.023,'gold'),(.039,.073,'brass'),(.099,.083,'bronze'),(.144,.061,'brass'),
            (.176,.073,'gold'),(.202,.055,'brass'),(.464,.044,'bronze'),(.518,.069,'gold'),
            (.55,.059,'bronze'),(.619,.094,'brass'),(.662,.105,'gold')],n=18)
    _place(a,h,0,-.865,.016,pitch=-pi/2,ground=False)
    for s in (-1,1):
        _curve(a,'gold',[(s*(.071+.024*sin(j*.39)),-.762+.455*j/20,.057+.016*sin(j*.422)) for j in range(21)],.01,6)
        _curve(a,'bronze',[(s*(.094+.16*sin(pi*j/22)),-.409+.281*j/22,.024) for j in range(23)],.019,6)
    _portrait(a)
    # A starburst crack with branching hairlines and exposed dark backing.
    rng=Random(213)
    for j in range(9):
        t=tau*j/9+.23
        p=(-.089,.309,.043)
        path=[p]
        for k in range(1,20):
            x=p[0]+k*.043*cos(t)+rng.uniform(-.017,.017)
            y=p[1]+k*.043*sin(t)+rng.uniform(-.018,.018)
            if (x/.387)**2+((y-.278)/.481)**2>1:break
            path.append((x,y,.043))
            if k==4:
                _curve(a,'ash',[(x,y,.044),(x+.074*cos(t+.86),y+.074*sin(t+.86),.044),(x+.106*cos(t+.51),y+.106*sin(t+.51),.044)],.0028,4)
        _curve(a,'black',path,.0051,4)
        _curve(a,'crystal',[(x+.005,y+.003,z+.002) for x,y,z in path],.0022,3)
    _place(g,a,pitch=.73,yaw=-.512)


def camera(g):
    a=Geometry(None)
    b=a.box
    # Folding cherry bed and rack-and-pinion rail.
    b('walnut',(0,0,.073),(1.285,1.396,.144),.029)
    b('oak',(0,0,.162),(1.237,1.352,.049),.017)
    for s in (-1,1):
        b('brass',(s*.481,0,.207),(.079,1.364,.037),.006)
        b('iron',(s*.481,0,.231),(.038,1.342,.029),.006)
        b('gold',(s*.612,-.596,.093),(.072,.174,.144),.008)
        for k in range(18):
            b('bronze',(s*.481,-.62+k*.064,.247),(.051,.01,.012))
    for d,w,h,z in [(.512,1.348,1.264,.809),(-.362,.938,.958,.727)]:
        b('oak',(0,d,z),(w,.205,h),.022)
        b('walnut',(0,d-.112,z),(w-.093,.042,h-.102),.012)
        b('tarp',(0,d-.141,z),(w-.19,.032,h-.207),.009)
        for s in (-1,1):
            u=s*(w/2-.043)
            b('brass',(u,d-.108,z),(.076,.041,h-.056),.008)
            for t in [-1,1]:
                b('bronze',(u,d-.145,z+t*(h/2-.076)),(.087,.041,.147),.01)
                a.rod('gold',(u,d-.154,z+t*(h/2-.076)),(u,d-.188,z+t*(h/2-.076)),.025,10)
            a.rod('brass',(s*w*.47,d,z-.117),(s*(w*.5+.081),d,z-.117),.061,14)
    # Real folded bellows. The pitch tapers toward the front standard.
    last=None
    for j in range(23):
        t=j/22
        w=.393+.179*t+(.053 if j%2 else 0)
        y=-.269+t*.677
        z=.741+.078*t
        row=[(x,y,z+v) for x,v in [(-w,-w+.034),(-w+.034,-w),(w-.034,-w),(w,-w+.034),(w,w-.034),(w-.034,w),(-w+.034,w),(-w,w-.034)]]
        if last:a.bridge('tarp' if j%2 else 'pitch',row,last)
        last=row
    # Threaded brass lens barrel and bluish objective.
    for y,r,t,m in [(-.535,.332,.067,'bronze'),(-.575,.298,.044,'gold'),(-.611,.262,.13,'brass'),
                     (-.682,.285,.037,'bronze'),(-.72,.263,.076,'brass'),(-.758,.278,.033,'gold'),
                     (-.782,.239,.035,'black'),(-.806,.211,.026,'bronze'),(-.825,.194,.017,'glass')]:
        a.rod(m,(0,y+t/2,.733),(0,y-t/2,.733),r,n=32)
    a.ball('glass',(0,-.826,.733),(.183,.04,.183),28)
    a.ball('crystal',(-.079,-.86,.814),(.033,.006,.02),10)
    for j in range(14):
        t=tau*j/14
        a.rod('brass',(.31*cos(t),-.569,.733+.31*sin(t)),(.31*cos(t),-.578,.733+.31*sin(t)),.012,7)
    for s in (-1,1):
        a.rod('brass',(s*.569,-.354,.282),(s*.69,-.354,.282),.085,18)
        a.rod('bronze',(s*.688,-.354,.282),(s*.719,-.354,.282),.061,14)
        b('brass',(s*.619,.495,.786),(.077,.289,1.276),.008)
        b('bronze',(s*.255,.511,1.458),(.123,.112,.066),.009)
    _curve(a,'pitch',[(-.277,.512,1.47),(-.217,.512,1.577),(-.131,.512,1.594),(.169,.512,1.594),(.237,.512,1.563),(.271,.512,1.455)],.039,8)
    for s in [-1,1]:
        a.rod('bronze',(s*.448,-.41,.477),(s*.596,.481,1.263),.017,6)
    _place(g,a,yaw=.573)


def _portrait(a):
    # Layers of opaque paint on the silver ground, ordered back to front.
    paint=[.0372]
    def poly(m,pts):
        paint[0]+=.00017
        area=sum(x*q-u*y for (x,y),(u,q) in zip(pts,pts[1:]+pts[:1]))
        a.face(m,[(x,y,paint[0]) for x,y in (pts if area>0 else pts[::-1])])
    def ellipse(m,x,y,u,v,n=24):
        poly(m,[(x+u*cos(tau*j/n),y+v*sin(tau*j/n)) for j in range(n)])
    ellipse('pitch',0,.278,.376,.462,52)
    ellipse('walnut',0,.278,.359,.449,52)
    ellipse('bronze',0,.307,.31,.386,48)
    # Crepe veil, low chignon and a curved strand across the crown.
    poly('black',[(-.281,.023),(-.262,.103),(-.297,.136),(-.246,.283),(-.258,.409),(-.223,.536),
                  (-.156,.591),(-.097,.642),(.033,.64),(.097,.608),(.153,.547),(.135,.469),
                  (.013,.29),(-.006,.214),(.133,.118),(.25,.069),(.217,-.007),(-.192,-.056)])
    ellipse('ash',-.127,.447,.117,.138)
    ellipse('pitch',-.042,.509,.176,.126)
    poly('ivory',[(-.086,.122),(-.058,.231),(-.068,.367),(-.124,.415),(-.109,.491),
                  (-.047,.551),(.062,.574),(.131,.539),(.158,.495),(.151,.437),
                  (.193,.381),(.15,.37),(.148,.354),(.158,.345),(.137,.334),(.144,.312),
                  (.113,.293),(.061,.294),(.059,.219),(.103,.182),(.084,.139)])
    poly('stone2',[(-.061,.36),(-.01,.349),(.059,.294),(.041,.244),(-.051,.215)])
    poly('pitch',[(-.131,.327),(-.167,.476),(-.088,.596),(.012,.62),(.134,.55),
                  (.052,.55),(.015,.497),(-.063,.442),(-.047,.41),(-.088,.37)])
    ellipse('stone3',-.035,.404,.021,.039)
    ellipse('gold',-.027,.373,.013,.013,12)
    ellipse('paper',-.027,.341,.012,.022,12)
    poly('ash',[(.058,.465),(.106,.485),(.136,.466),(.116,.468)])
    poly('black',[(.078,.448),(.126,.447),(.132,.456),(.122,.434),(.092,.441)])
    poly('red',[(.113,.347),(.148,.351),(.159,.346),(.145,.337)])
    poly('tarp',[(-.28,.054),(-.225,.139),(-.072,.21),(.037,.178),(.097,.184),(.254,.098),(.288,.009),
                 (.24,-.061),(.141,-.12),(.035,-.172),(-.101,-.156),(-.214,-.091)])
    poly('paper',[(-.092,.215),(-.063,.23),(-.016,.196),(.063,.219),(.112,.171),(.022,.073)])
    poly('black',[(-.131,.204),(-.062,.211),(.019,.083),(.107,.174),(.159,.14),(.081,.083),(.125,.061),(.038,-.05),(-.086,.051),(-.041,.09)])
    ellipse('brass',.011,.114,.024,.031)
    ellipse('garnet',.011,.114,.016,.021)
    for k in range(8):
        a0=pi*(.12+.75*k/7)
        ellipse('paper',-.019+.157*cos(a0),.446+.174*sin(a0),.008,.008,7)
    # A reflected pane across the varnish.
    poly('stone3',[(-.268,.555),(-.24,.614),(-.194,.65),(-.23,.591)])


def watch(g):
    a=Geometry(None)
    _lathe(a,(0,0,0),[(-.109,.362,'bronze'),(-.095,.468,'brass'),(-.076,.495,'gold'),
            (-.037,.514,'brass'),(.029,.514,'bronze'),(.06,.499,'gold'),(.072,.465,'brass'),
            (.101,.448,'bronze'),(.102,.415,'gold'),(.085,.406,'paper')],n=56)
    a.torus('gold',(0,0,.082),.465,.018,44)
    a.torus('bronze',(0,0,.092),.396,.006,42)
    a.torus('brass',(0,0,.091),.283,.004,32)
    for j in range(60):
        t=tau*j/60
        u,v=sin(t),cos(t)
        a.rod('black',(.389*u,.389*v,.102),((.359 if j%5==0 else .373)*u,(.359 if j%5==0 else .373)*v,.102),.006 if j%5==0 else .003,4)
        if j%2==0:
            a.ball('gold',(.49*u,.49*v,.069),(.011,.011,.012),6)
    # Radial Roman numerals.
    for j,num in enumerate(('XII','I','II','III','IV','V','VI','VII','VIII','IX','X','XI')):
        t=tau*j/12
        u,v=sin(t),cos(t)
        def pt(x,y):return (x*v+(.329+y)*u,-x*u+(.329+y)*v,.102)
        for k,letter in enumerate(num):
            x=(k-(len(num)-1)*.5)*.031
            if letter=='I':
                a.rod('black',pt(x,-.023),pt(x,.023),.0048,4)
                for s in (-1,1):a.rod('black',pt(x-.007,s*.023),pt(x+.007,s*.023),.003,4)
            else:
                for s in (-1,1):a.rod('black',pt(x+s*.012,.023),pt(x-(s*.012 if letter=='X' else 0),-.023),.004,4)
    for i,length in enumerate([.343,.239]):
        def pt(x,y):return (y,-x,.112+i*.011) if i else (x,y,.112)
        blade=[(-.011,-.083),(-.023,-.049),(-.011,.061),(-.023,length*.72),
               (0,length),(.023,length*.72),(.011,.061),(.023,-.049),(.011,-.083)]
        a.face('black',[pt(x,y) for x,y in blade[::-1]])
        a.rod('brass',pt(0,.058),pt(0,length*.76),.003,5)
    a.cyl('brass',(0,0,.139),.036,.031,n=14)
    a.cyl('black',(0,0,.155),.013,.009,n=10)
    a.torus('brass',(0,.611,.016),.111,.021,22)
    a.rod('bronze',(0,.494,.018),(0,.581,.018),.043,12)
    for j in range(6):
        a.rod('gold',(0,.536+j*.012,.018),(0,.542+j*.012,.018),.061,16)
    # Chain loops lying on a shallow diagonal.
    for j in range(22):
        t=j/21
        x=.083+.692*sin(t*pi*.688)
        y=.691-.955*t+.086*sin(t*5.51)
        theta=atan2(-.955+.086*5.51*cos(t*5.51),.692*pi*.688*cos(t*pi*.688))
        path=[]
        for k in range(11):
            b=tau*k/10
            u=.046*cos(b);v=.024*sin(b)
            path.append((x+u*cos(theta)-v*sin(theta),y+u*sin(theta)+v*cos(theta),.018+(-1)**j*.016*sin(b)))
        _curve(a,'brass' if j%2 else 'gold',path,.0075,4)
    _place(g,a,pitch=.679,yaw=.015)


def _gear(g,x,y,r,z,n):
    g.cyl('bronze',(x,y,z),r,.057,18)
    g.cyl('brass',(x,y,z+.037),r*.75,.019,18)
    g.cyl('iron',(x,y,z+.052),r*.43,.019,14)
    g.cyl('gold',(x,y,z+.079),r*.164,.048,10)
    for k in range(n):
        t=tau*k/n
        g.box('brass',(x+r*cos(t),y+r*sin(t),z),(.045,.49*r*tau/n,.056),rot=t)


def musicbox(g):
    b=g.box
    b('walnut',(0,0,.128),(1.663,1.039,.174),.054)
    b('gold',(0,0,.219),(1.633,1.013,.031),.009)
    b('velvet',(0,0,.254),(1.46,.878,.041))
    for s in (-1,1):
        b('oak',(s*.766,0,.392),(.107,1.01,.356),.016)
        b('brass',(s*.766,0,.573),(.112,1.012,.025),.006)
        b('walnut',(0,.445*s,.388),(1.478,.112,.341),.019)
        b('gold',(0,.445*s,.569),(1.478,.121,.023),.005)
        for t in (-1,1):
            g.ball('bronze',(s*.719,t*.423,.047),(.088,.083,.051),10)
            b('brass',(s*.771,.48*t,.382),(.088,.042,.312),.012)
    b('brass',(0,-.507,.371),(.241,.041,.207),.017)
    g.rod('black',(0,-.519,.412),(0,-.541,.412),.041,12)
    b('black',(0,-.53,.369),(.041,.023,.072))
    b('gold',(0,-.541,.504),(.092,.033,.123),.008)
    # Lid, inset veneer, velvet and inlaid marquetry.
    lid=Geometry(None)
    lid.box('walnut',(0,.47,0),(1.667,1.018,.112),.029)
    lid.box('brass',(0,.47,.071),(1.511,.844,.038),.009)
    lid.box('oak',(0,.47,.098),(1.45,.773,.031),.008)
    lid.box('velvet',(0,.47,.122),(1.347,.666,.026),.008)
    lid.torus('gold',(0,.47,.144),.255,.013,32)
    for s in (-1,1):
        for t in (-1,1):
            _curve(lid,'gold',[(s*(.39+.158*j/21+.109*cos(j*.398)),.47+t*(.114+.119*sin(j*.398)),.147) for j in range(22)],.009,5)
        _curve(lid,'brass',[(s*.135*cos(tau*j/24),.455+.162*sin(tau*j/24),.15) for j in range(25)],.01,5)
    for k in range(8):
        t=tau*k/8
        lid.face('gold',[(r*cos(t+v),.47+r*sin(t+v),.157) for r,v in [(.041,0),(.102,-.271),(.197,0),(.102,.271)]])
    _place(g,lid,0,.463,.586,pitch=1.39,ground=False)
    for s in [-1,1]:
        g.rod('bronze',(s*.664,.00,.514),(s*.664,.411,1.075),.015,8)
        g.rod('brass',(s*.533,.439,.583),(s*.776,.439,.583),.054,12)
    # Pins, drive barrel, sprung teeth and a pair of reduction gears.
    g.rod('bronze',(-.701,.052,.549),(.701,.052,.549),.048,14)
    g.rod('brass',(-.617,.052,.549),(.29,.052,.549),.199,28)
    for x in [-.59,-.547,.211,.254]:
        g.rod('gold',(x,.052,.549),(x+.022,.052,.549),.213,22)
    for j in range(20):
        x=-.498+j*.036
        for k in range(4):
            t=pi*(.197*k+.338)+.119*sin(16*x+2*k)
            g.rod('steel',(x,.052+.196*cos(t),.549+.196*sin(t)),(x,.052+.228*cos(t),.549+.228*sin(t)),.009,5)
        b('steel',(x,-.243,.567),(.023,.237,.026))
    b('iron',(-.152,-.312,.531),(.796,.098,.102),.013)
    for j in range(4):g.cyl('brass',(-.467+j*.211,-.316,.603),.021,.023,7)
    _gear(g,.449,.119,.133,.549,18)
    _gear(g,.559,-.102,.095,.526,12)
    _gear(g,.403,-.193,.061,.511,10)
    g.rod('brass',(.812,0,.411),(1.035,0,.411),.029)
    g.rod('bronze',(1.033,0,.411),(1.033,0,.246),.026)
    g.rod('walnut',(1.033,0,.246),(1.158,0,.246),.044)


def whistle(g):
    a=Geometry(None)
    # Turned bone, dark bore, brass bindings and carved lozenges.
    _lathe(a,(0,0,0),[(0,.091,'black'),(.006,.135,'ivory'),(.038,.139,'ivory'),(.059,.147,'brass'),
                    (.081,.136,'ivory'),(.164,.129,'ivory'),(.201,.119,'paper'),(.918,.098,'ivory'),
                    (.952,.113,'bronze'),(.974,.118,'brass'),(.999,.109,'ivory'),(1.184,.099,'paper'),
                    (1.196,.079,'ivory'),(1.334,.062,'ivory'),(1.352,.049,'walnut')],28)
    for z,r in [(.086,.135),(.119,.131),(.198,.119),(.226,.118),(.912,.101),(.948,.108),(1.153,.099)]:
        a.torus('bronze',(0,0,z),r,.006,20)
    for j in range(5):
        z=.322+.119*j
        r=.117-.019*j/4
        a.rod('walnut',(0,-r+.01,z),(0,-r-.005,z),.042,16)
        a.rod('black',(0,-r-.004,z),(0,-r-.008,z),.034,14)
        for s in (-1,1):
            x=s*r*.611
            y=-r*.817
            _curve(a,'bronze',[(x,y,z-.043),(x+s*.022,y+.016,z),(x,y,z+.043)],.005,4)
    a.box('black',(0,-.101,1.088),(.107,.013,.082))
    a.box('brass',(0,-.11,1.042),(.114,.017,.013))
    a.rod('bronze',(-.098,0,1.002),(-.165,0,1.002),.016,8)
    _place(g,a,-.659,.05,.145,pitch=-.661,roll=pi/2,ground=False)
    # The lanyard enters a pierced side lug and ends in a worn silk tassel.
    _curve(g,'velvet',[(.344,.145,.263),(.364,-.152,.241),(.274,-.237,.063),(.103,-.241,.029),(-.043,-.322,.035)],.029,7)
    g.ball('garnet',(-.056,-.319,.047),(.083,.083,.071),14)
    g.rod('brass',(-.093,-.321,.053),(-.132,-.322,.053),.069,14)
    for k in range(25):
        d=(k-12)*.0113
        _curve(g,'velvet' if k%2 else 'red',[(-.126-.055*j,-.316+d*(j/6+.22)+.011*cos(3*k+j),
              .038+.014*sin(j*.859+k)) for j in range(7)],.0127,4)


def clapper(g):
    a=Geometry(None)
    _lathe(a,(0,0,0),[(0,.064,'iron'),(.033,.101,'rust'),(.161,.118,'iron'),(.194,.184,'iron'),
          (.261,.254,'iron'),(.333,.298,'iron'),(.46,.313,'iron'),(.543,.295,'rust'),(.662,.244,'iron'),
          (.761,.148,'iron'),(.796,.126,'rust'),(.848,.132,'iron'),(.87,.102,'iron'),(1.219,.076,'iron'),
          (1.257,.101,'bronze'),(1.321,.081,'iron'),(1.347,.049,'iron')],27)
    a.torus('bronze',(0,0,.833),.126,.016,22)
    a.torus('iron',(0,0,.866),.114,.012,22)
    for j in range(4):
        a.torus('rust',(0,0,1.214+.031*j),.091,.013,16)
    # Hoisting eye forged in the same plane as the body.
    _curve(a,'iron',[(.151*cos(tau*k/23),0,1.474+.167*sin(tau*k/23)) for k in range(24)],.046,9)
    for i in range(3):
        path=[]
        for j in range(141):
            t=tau*j/22
            r=.125+.011*sin(t*5+tau*i/3)
            path.append((r*cos(t),r*sin(t),.903+t*.0069+.011*cos(t*5+tau*i/3)))
        _curve(a,'oak' if i==1 else 'cardboard',path,.013,4)
    _place(g,a,-.787,0,.364,pitch=.438,roll=pi/2+.146,ground=False)
    rng=Random(71)
    for j in range(23):
        k=rng.uniform(-.192,.18)
        l=rng.uniform(.271,.61)
        path=[(.271-i*l/12,-.096-.279*sin(i*pi/21)+i/12*k+.012*sin(i+j),
                .191*max(0,1-i/8)+.024+.007*cos(i+j)) for i in range(13)]
        _curve(g,'rag' if j%4 else 'cardboard',path,[.016-i*.0011 for i in range(13)],4)


_KEYS=('braid','lye','mirror','camera','watch','musicbox','whistle','clapper')


def build(g,key):
    if isinstance(key,int):key=_KEYS[key-9]
    maker=dict(zip(_KEYS,(braid,lye,mirror,camera,watch,musicbox,whistle,clapper)))[key]
    a=Geometry(None)
    maker(a)
    yaw={'braid':.12,'musicbox':-.207,'whistle':.286,'clapper':-.25}.get(key,0)
    _place(g,a,yaw=yaw)
