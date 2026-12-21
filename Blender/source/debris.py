"""Salvageable debris and a winter shelter. Local coordinates in metres.
Only the pile meshes are inventory. The shelter remains when the site clears.
"""
import random
from math import pi, tau, sin, cos, sqrt


def _shift(p, a=0.0, b=0.0):
    """Build a local coordinate system. b pitches the x axis down."""
    x, y, z = p
    c, s, t, r = cos(a), sin(a), cos(b), sin(b)
    def xyz(u, v, w):
        return (x+c*(t*u+r*w)-s*v, y+s*(t*u+r*w)+c*v, z-r*u+t*w)
    return xyz


def _skin(g, mat, a, b, closed=True):
    for j in range(len(a) if closed else len(a)-1):
        j1 = (j+1) % len(a)
        g.face(mat, [a[j], a[j1], b[j1], b[j]])


def _lathe(g, at, steps, n=12, caps=True):
    last = None
    for z, r, mat in steps:
        ring = [at(r*cos(j*tau/n),r*sin(j*tau/n),z) for j in range(n)]
        if last is not None:
            _skin(g, mat, last, ring)
        elif caps:
            g.face(mat, ring[::-1])
        last = ring
    if caps:
        g.face(mat, last)


def _cord(g, mat, points, r, n=5):
    for a,b in zip(points,points[1:]):
        g.rod(mat,a,b,r,n=n)


def _loose(g, rand, at, w, d, h, m):
    """A splintered timber or chipped block with a jagged end."""
    rings=[]
    for z,k in ((0,.91),(.15,1),(.88,.99),(1,.92)):
        edge=[]
        for px,py in ((-.50,-.39),(-.36,-.5),(.33,-.5),(.47,-.41),(.5,.39),(.32,.5),(-.44,.5),(-.5,.31)):
            edge.append(at(w*(px*k+rand(-.035,.035)),d*(py*k+rand(-.05,.05)),z*h))
        if rings:
            _skin(g, m, rings[-1], edge)
        rings.append(edge)
    g.face(m,rings[0][::-1])
    g.face(m,rings[-1])


def _paper(g, at, w=.26, h=.35, bend=.026, print_ink=True, mat='paper'):
    """Folded newspaper with ink lines following the curl of the page."""
    def pt(x,y,z):
        return at(w*x, h*y, bend*(.09+.78*x*x+.31*sin(3*y+6*x+.2)**2+.32*sin(5*y)**2)+z)
    for i in range(5):
        for j in range(4):
            x,y=-.5+i/5,-.5+j/4
            q=[pt(x,y,0),pt(x+.2,y,0),pt(x+.2,y+.25,0),pt(x,y+.25,0)]
            g.face(mat,q)
            if bend>.045:
                g.face(mat,q[::-1])
    if print_ink:
        def line(x,y,dx,dy,m):
            g.face(m,[pt(x,y,.003),pt(x+dx,y,.003),pt(x+dx,y+dy,.003),pt(x,y+dy,.003)])
        for i in range(3):
            x=-.44+i*.30
            line(x,.325,.26,.069,'ash')
            line(x,.438,.26,.015,'walnut')
            for j in range(10):
                if i<2 and j>5:
                    if j==6:
                        line(x,-.006,.26,.261,'rag')
                    continue
                line(x,-.43+.073*j,.235+.017*sin(i+5*j),.014,'ash')


def _carton(g, at, w,d,h, rand):
    # Spread the four flaps at different angles, fray the top edge.
    b=[at(x*w,y*d,0) for x,y in ((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5))]
    t=[at(x*w+rand(-.025,.025),y*d+rand(-.025,.025),h+rand(-.02,.02)) for x,y in ((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5))]
    g.face('cardboard',b)
    for i,(dx,dy) in enumerate(((0,-1),(1,0),(0,1),(-1,0))):
        j=(i+1)%4
        q=[b[i],b[j],t[j],t[i]]
        g.face('cardboard',q)
        g.face('cardboard',q[::-1])
        def interpolate(u,v,b=b,t=t,i=i,j=j):
            return tuple(((1-u)*b[i][l]+u*b[j][l])*(1-v)+((1-u)*t[i][l]+u*t[j][l])*v+.002*(dx,dy,0)[l] for l in range(3))
        # Faded postage label, black barcode, bands of packing tape.
        def label(x,y,x2,y2,mat):
            g.face(mat,[interpolate(x,y),interpolate(x2,y),interpolate(x2,y2),interpolate(x,y2)])
        label(.456,0,.575,1,'oak')
        label(.14,.36,.41,.66,'paper')
        label(.15,.31,.37,.34,'ash')
        label(.137,.68,.414,.711,'ash')
        for l in range(7):
            label(.2+l*.018,.13,.211+l*.018,.23,'walnut')
        a=(-.62,1.14,.28,-1.1)[i]
        size=min(w,d)*.44
        top=[]
        root=[]
        for k in range(8):
            u=.014+.97*k/7
            v=tuple((1-u)*t[i][l]+u*t[j][l] for l in range(3))
            root.append(v)
            r=size+rand(-.019,.009)
            top.append((v[0]+dx*cos(a)*r, v[1]+dy*cos(a)*r,v[2]+sin(a)*r+rand(-.008,.008)))
        _skin(g,'cardboard',root,top,False)
        _skin(g,'cardboard',top,root,False)
        _cord(g,'paper',top,.0019,4)


def _tin(g,p,a=0,style=0,fallen=False):
    # Cans and takeaway cups.
    at=_shift((p[0],p[1],p[2]+(.048 if fallen else 0)),a,pi/2 if fallen else 0)
    color=['green','red','paper','blue','rag'][style%5]
    if style==2:
        _lathe(g,at,[(0,.031,'paper'),(.01,.032,'paper'),(.05,.036,'oak'),(.08,.039,'cardboard'),
                      (.116,.045,'paper'),(.118,.048,'paper'),(.124,.048,'paper'),(.124,.043,'ivory'),
                      (.10,.041,'cardboard'),(.094,.037,'black')])
        return
    _lathe(g,at,[(0,.037,'steel'),(.005,.042,'steel'),(.012,.039,'steel'),(.025,.04,'ivory'),
                 (.041,.04,color),(.057,.04,'paper'),(.094,.04,color),(.101,.04,'ivory'),
                 (.104,.042,'steel'),(.111,.042,'steel'),(.111,.038,'steel'),(.105,.037,'iron')])
    g.rod('black',at(.016,0,.105),at(.016,0,.106),.012,n=8)
    g.rod('steel',at(-.008,0,.106),at(-.008,0,.109),.009,n=8)


def _bottle(g,p,a=0,fallen=False,mat='glass'):
    at=_shift((p[0],p[1],p[2]+(.038 if fallen else 0)),a,pi/2 if fallen else 0)
    _lathe(g, at,[(0,.034,mat),(.007,.039,mat),(.045,.039,mat),(.051,.039,'red'),
                  (.120,.039,'paper'),(.124,.039,'red'),(.167,.039,mat),(.183,.032,mat),
                  (.20,.016,mat),(.214,.014,mat),(.259,.014,mat),(.261,.017,'steel'),
                  (.27,.017,'brass'),(.271,.01,'black')],n=12)


def _sack(g,p,rad,h,lean,seed):
    """Partly collapsed refuse sack with stretched folds at the neck."""
    n=33
    at=_shift(p,seed)
    prev=None
    for z,r,k in ((0,.67,.08),(.032,.87,.06),(.138,.99,.081),(.31,.96,.103),
                  (.56,.85,.108),(.67,.75,.12),(.79,.47,.19),(.9,.096,.25),(.932,.18,.3),
                  (.964,.14,.33),(1,.24,.45)):
        ring=[]
        for j in range(n):
            a=j*tau/n
            q=a+.12*sin(4*z+seed)+.17*z
            rr=rad*r*(1+k*(sin(9*q)+.43*cos(15*q)+.72*sin(5*q+seed))+.105*sin(3*a+seed+6*z))
            ring.append(at(rr*cos(a)+lean*z*z, .88*rr*sin(a)+.04*z, h*(z+.037*sin(6*a+seed)*min(z*3,1))))
        if prev:
            _skin(g,'rag' if z==.932 else 'tarp',prev,ring)
        else:
            g.face('tarp',ring[::-1])
        prev=ring
    g.face('tarp',prev)


def _pipe(g,p,a,length,r,m='rust',pitch=0):
    at=_shift(p,a,pi/2-pitch)
    _lathe(g,at,[(0,r*.73,'iron'),(0,r*1.15,m),(.026,r*1.15,m),(.027,r,m),
                 (length*.68,r,m),(length*.69,r*1.04,'iron'),(length*.74,r*1.04,'steel'),
                 (length*.741,r,m),(length-.036,r,m),(length-.035,r*1.12,m),
                 (length,r*1.12,m),(length,r*.73,'iron'),(0,r*.73,'black')],n=12,caps=False)


def _coil(g,p,r,turns,mat='rust',thick=.012,tilt=0):
    at=_shift(p,.54,tilt)
    path=[]
    for j in range(23*turns+1):
        a=j*tau/23
        rr=r*(1+.07*sin(1.3*a)+.02*cos(a*4))
        path.append(at(rr*cos(a),rr*.94*sin(a),thick*(1+j/12+.6*sin(a*1.6))))
    _cord(g,mat,path,thick,n=6)
    end=path[-1]
    _cord(g,mat,[end,(end[0]+.057,end[1]-.18,end[2]*.9),(end[0]+.15,end[1]-.235,.01)],thick,n=6)


def _lamp(g,p):
    """Old kerosene lantern, cracked at one side with an unlit wick."""
    at=_shift(p,.22)
    _lathe(g,at,[(0,.108,'iron'),(.011,.117,'rust'),(.023,.117,'iron'),(.037,.105,'iron'),
                 (.09,.10,'rust'),(.114,.076,'iron'),(.124,.068,'brass'),(.127,.085,'iron'),
                 (.14,.085,'steel'),(.152,.058,'iron'),(.164,.038,'brass'),(.184,.018,'iron')],n=16)
    _lathe(g,at,[(.325,.08,'iron'),(.342,.092,'iron'),(.36,.092,'rust'),(.392,.059,'iron'),
                 (.44,.055,'iron'),(.442,.07,'rust'),(.455,.07,'iron'),(.474,.03,'iron')],n=16)
    for s in (-1,1):
        _cord(g,'iron',[at(s*.08,0,.067),at(s*.14,0,.12),at(s*.14,0,.347),at(s*.113,0,.396),at(s*.04,0,.413)],.016,8)
        _cord(g,'steel',[at(s*.135,0,.33),at(s*.175,.03,.51),at(s*.10,.056,.58),at(0,.063,.601)],.004)
        for j in (-1,1):
            _cord(g,'rust',[at(s*.031,j*.067,.136),at(s*.05,j*.078,.2),at(-s*.05,j*.063,.34)],.004)
    for j in range(12):
        if 7<=j<10: continue
        def glass(panel,h,r):
            return at(r*cos(panel*tau/12),r*sin(panel*tau/12),h)
        for l,k,r1,r2 in ((.143,.201,.058,.09),(.201,.332,.09,.062)):
            q=[glass(j,l,r1),glass(j+1,l,r1),glass(j+1,k,r2),glass(j,k,r2)]
            g.face('glass',q)
            g.face('glass',q[::-1])


def _pillow(g,at,w,d,h,mat):
    n=28
    prev=None
    for z,r in ((.015,.59),(.18,.84),(.42,.94),(.48,1),(.51,.99),(.61,.94),(.88,.73),(1,.43)):
        ring=[]
        for j in range(n):
            a=tau*j/n+.10
            u,v=cos(a),sin(a)
            ring.append(at(w*.5*r*(u/(abs(u)**.44)),d*.5*r*(v/(abs(v)**.44)),
                           h*z*(1+.071*sin(7*a+.26)+.12*cos(3*a))))
        if prev:
            _skin(g,'paper' if z==.51 else mat,prev,ring)
        else:
            g.face(mat,ring[::-1])
        prev=ring
    for j in range(n):
        g.face(mat,[prev[j],prev[(j+1)%n],at(0,0,h*.928)])


def _roll(g,p,a,r,w,mat):
    at=_shift(p,a,pi/2)
    _lathe(g,at,[(-w*.5,r*.81,mat),(-w*.49,r*.96,mat),(-w*.43,r,mat),
                 (-w*.308,r,mat),(-w*.299,r*.919,'walnut'),(-w*.231,r*.919,'walnut'),
                 (-w*.21,r,mat),(0,r*1.01,mat),(w*.21,r,mat),(w*.231,r*.92,'walnut'),
                 (w*.299,r*.92,'walnut'),(w*.31,r,mat),(w*.45,r,mat),
                 (w*.49,r*.93,mat),(w*.50,r*.77,mat)],n=16)
    for s in (-1,1):
        _cord(g,'ash',[at(r*(.06+j*.015)*cos(j*tau/15),r*(.06+j*.015)*sin(j*tau/15),
                       s*(w*.5+.003)) for j in range(53)],.005)
        g.box('brass',at(-r*.92,0,s*w*.26),(.028,.037,.012),bevel=.002,rot=a)


def _scatter(g,rand,choice,scrap):
    for i in range(40):
        a,r=rand(0,tau),rand(.34,.74)
        x,y=r*cos(a),r*sin(a)
        if scrap and i%4==0:
            g.cyl(choice(['rust','steel','brass']),(x,y,.008),rand(.014,.032),.016,n=6)
            g.cyl('iron',(x,y,.016),.008,.002,n=8)
        elif i%4:
            _loose(g,rand,_shift((x,y,.001),a),rand(.025,.095),rand(.019,.046),rand(.01,.037),
                   choice(['rust','iron','brass','ash'] if scrap else ['plaster','cardboard','ash','walnut']))
        else:
            _paper(g,_shift((x,y,.003),a),rand(.053,.15),rand(.068,.16),.022,False,choice(['paper','rag','cardboard']))


def pile(g,i):
    rng=random.Random(982+i)
    rand=rng.uniform
    _scatter(g,rand,rng.choice,i in (1,4))
    if i==0:
        _carton(g,_shift((-.145,.1,.002),-.16),.58,.43,.37,rand)
        # Torn books, loose pages and folded sections in and around the box.
        for j in range(7):
            g.box(['rag','red','cardboard','paper','walnut'][j%5],(-.14,.09,.034+j*.055),(.37,.27,.054),bevel=.004,rot=rand(-.34,.19))
        for j in range(4):
            _paper(g,_shift((-.14,.1,.407+.018*j),rand(-.61,.61)),.31,.32,.068)
        for j in range(6):
            a=-1.96+j*.33+rand(-.16,.16)
            r=rand(.30,.529)
            _paper(g,_shift((r*cos(a),r*sin(a),.003+j*.006),a+rand(-1,1)),rand(.219,.27),rand(.216,.32),rand(.04,.062))
        _tin(g,(-.5,-.31,.002),.82,2,True)
        _bottle(g,(.40,.32,.001),.75,False,'green')
        _carton(g,_shift((.33,.114,.004),.1),.29,.26,.207,rand)
    elif i==1:
        # A bundle of split feed pipes stacked against a corroded valve.
        for j in range(5):
            _pipe(g,(-.60+rand(-.07,.08),-.225+j*.112,.061),.077+rand(-.034,.034),rand(.87,1.23),.05,'rust' if j%2 else 'steel')
        for j in range(3):
            _pipe(g,(-.48+rand(-.125,.094),-.13+j*.12,.164),.086+rand(-.101,.101),rand(.68,.94),.049,'iron' if j==0 else 'rust')
        _coil(g,(-.20,.07,.223),.214,5,'rust',.017)
        _coil(g,(.18,-.419,.003),.142,3,'iron',.014)
        _pipe(g,(-.62,.18,.059),-.55,1.01,.041,'brass',.269)
        _lathe(g,_shift((.286,.177,.208)),[(0,.114,'iron'),(.037,.114,'rust'),(.038,.07,'bronze'),
                  (.201,.067,'iron'),(.224,.09,'bronze'),(.253,.09,'rust'),(.262,.031,'steel'),(.341,.029,'steel')])
        g.torus('red',(.286,.177,.533),.145,.016,n=20)
        for j in range(5):
            a=tau*j/5
            g.rod('red',(.286,.177,.538),(.286+.145*cos(a),.177+.145*sin(a),.533),.012,n=6)
        g.cyl('brass',(.286,.177,.547),.036,.029,n=6)
        _tin(g,(-.39,-.347,.002),-.31,1,True)
    elif i==2:
        _sack(g,(-.154,.093,0),.328,.776,.10,.91)
        _sack(g,(.3,-.112,0),.242,.568,-.08,2.1)
        _sack(g,(-.21,-.307,0),.234,.392,.11,3.72)
        _tin(g,(.14,-.43,.004),.22,1,True)
        _tin(g,(.39,-.409,.004),-.25,2)
        _bottle(g,(-.55,.22,.003),-1.497,True,'green')
        _tin(g,(-.561,-.14,.004),-2.01,0,True)
        _paper(g,_shift((.296,.338,.004),.2),.18,.22,.146,False)
    elif i==3:
        # Broken plaster, spalled bricks, lengths of lath with nail heads.
        for j in range(6):
            for k in range(9-j):
                y=(k-(8-j)*.5)*.113
                a=.33*sin(j*.8)+rand(-.364,.374)
                m=rng.choice(['plaster','limestone','cardboard','slate','rust'])
                _loose(g,rand,_shift((rand(-.12,.081),y,j*.075+.002),a,rand(-.017,.017) if j==0 else rand(-.064,.08)),
                       rand(.27,.47),rand(.098,.159),rand(.074,.095),m)
        for j in range(8):
            a=.118*j+.292+rand(-.29,.361)
            length=rand(.72,1.03)
            b=(-1)**j*(.34+j*.062)
            p=(.224*(-1)**j,.034-.044*j,.5*length*abs(sin(b))+.008)
            pos=_shift(p,a,b)
            _loose(g,rand,pos,length,.102,.037,'oak' if j%3 else 'walnut')
            for s in (-1,1):
                b=pos(s*length*.38,.007,.038)
                g.rod('iron',b,pos(s*length*.38,.005,.072),.0035,n=5)
                g.rod('steel',pos(s*length*.38,.005,.072),pos(s*length*.38,.005,.075),.008,n=6)
        _pipe(g,(-.63,-.218,.045),1.09,.652,.038,'rust')
    elif i==4:
        _lamp(g,(-.179,-.014,.002))
        _coil(g,(.172,-.185,.005),.192,6,'rust',.012)
        _coil(g,(.229,.313,.009),.19,4,'tarp',.015)
        _pipe(g,(-.49,-.312,.048),1.25,.797,.041,'steel')
        _pipe(g,(-.57,-.23,.044),1.57,.58,.036,'rust')
        _pipe(g,(-.275,.51,.078),-.45,.824,.046,'bronze',.11)
        _tin(g,(-.36,-.446,.004),.192,4,True)
        # Face plate of an obsolete breaker box, wiring exposed.
        at=_shift((-.125,.289,.154),.14,.23)
        g.box('iron',(-.121,.285,.126),(.373,.199,.248),bevel=.012,rot=.14)
        for j in range(5):
            x=(j-2)*.065
            g.box('steel',at(x,-.105,.028),(.048,.029,.109),bevel=.002,rot=.14)
            g.box('black',at(x,-.131,.02),(.043,.033,.06),bevel=.003,rot=.14)
            g.box('red' if j==4 else 'paper',at(x,-.146,.012),(.025,.01,.027),rot=.14)
            m=['iron','red','green'][j%3]
            _cord(g,m,[at(x,.017+.013*j,.04+.235*sin(k*pi/11)+.026*j) if k<6 else
                      at(x+.11*((k-5)/6),.022*j-.02,.04+.235*sin(k*pi/11)+.026*j) for k in range(12)],.008)
    elif i==5:
        _box=_shift((-.031,.147,.004),-.22)
        _carton(g,_box,.643,.386,.292,rand)
        _pillow(g,_shift((-.096,.16,.222),-.31,.18),.659,.41,.299,'rag')
        _pillow(g,_shift((.077,.169,.427),.116,-.137),.57,.348,.213,'upholstery')
        _roll(g,(.036,-.25,.151),-.32,.148,.643,'rag')
        _bottle(g,(-.477,.003,.002),-1.88,True,'green')
        _bottle(g,(.408,.02,.002),.1,False,'glass')
        _tin(g,(.494,-.196,.004),-1.16,2,True)
        _paper(g,_shift((-.198,-.526,.003),.25),.255,.222,.09)
    else:
        raise ValueError('pile index outside 0 through 5')


def traces(g):
    """A shelter in the lee of the pews, long axis along local X."""
    g.box('cardboard',(.0,.03,.007),(1.946,.771,.014),bevel=.004,rot=.036)
    g.box('rag',(.0,.014,.033),(1.87,.69,.06),bevel=.024,rot=-.032)
    _pillow(g,_shift((-.697,.047,.058),1.52,.055),.57,.388,.175,'upholstery')
    _roll(g,(.781,.051,.206),1.61,.154,.68,'green')
    # Folded blanket. A raised selvage follows every wrinkle.
    last=None
    for i in range(39):
        x=(i/38-.5)*1.20+.069
        row=[]
        for j in range(27):
            y=(j/26-.5)*.898
            u=x+.012*sin(11*y+3*x)
            v=y+.022*cos(5*x)+.012*sin(13*x+7*y)
            profile=max(.0,1-(y/.44)**4)
            z=.012+profile*(.138+.039*sin(14*x+4*y)+.018*sin(32*x+19*y)+.011*cos(64*y+14*x)+.008*sin(89*x))
            if i<4:
                z+=.044*profile*sin(pi*(i+1)/5)
            row.append((u,v,z))
        if last:
            for j in range(26):
                mat='paper' if j in (1,3,22,24) or i in (3,5,34,36) else ('velvet' if i<4 else 'rag')
                q=[last[j],row[j],row[j+1],last[j+1]]
                g.face(mat,q)
                g.face(mat,q[::-1])
        last=row
    _tin(g,(-.844,-.451,.003),.129,0)
    _tin(g,(-.712,-.53,.003),-.145,1,True)
    _bottle(g,(-.891,.476,.002),.3,False,'green')
    # A small worn book and a pair of reading glasses.
    at=_shift((-.36,-.542,.003),-.134)
    for m,z,w,d,h in [('walnut',.003,.179,.232,.006),('paper',.024,.17,.221,.038),('walnut',.046,.179,.232,.006)]:
        g.box(m,at(0,0,z),(w,d,h),bevel=.002,rot=-.134)
    for s in (-1,1):
        _cord(g,'brass',[at(.036*s+.029*cos(k*tau/18),.023*sin(k*tau/18),.056) for k in range(19)],.0016)
        _cord(g,'brass',[at(s*.066,0,.056),at(-s*.04,.034,.063)],.0016)
    _cord(g,'brass',[at(-.008,0,.056),at(.008,0,.056)],.0017)
    _paper(g,_shift((.293,-.527,.006),-.164),.235,.232,.016)


def _feather(g,p,a,length,m):
    at=_shift(p,a)
    last=None
    for j in range(10):
        t=j/9
        z=.003+.035*length*sin(t*pi)+.082*length*t**4
        c=length*.12*t**2
        mid=at(t*length,c,z+.003)
        r=length*.11*sin(t*pi)**.6
        row=[at((t-.05)*length,c-r*(.42 if j==5 else .93),z),
             mid,at((t-.05)*length,c+r*(.33 if j in (4,7) else 1.2),z)]
        if last:
            if j>1:
                for k in range(2):
                    g.face(m if j<8 else 'ash',[last[k],row[k],row[k+1],last[k+1]])
            if j<8:
                g.rod('paper',last[1],mid,.0018,n=3)
        last=row


def _bone(g,p,a,length):
    at=_shift(p,a)
    w=.072*length
    _cord(g,'ivory',[at(0,0,w*1.3),at(length*.36,-.46*w,1.73*w),at(length,0,w*1.3)],w*.84,n=5)
    for j in (0,1):
        for s in (-1,1):
            g.ball('ivory',at(j*length,s*w*.93,1.26*w),(w*1.75,w*1.19,w*1.26),n=6)


def nest(g):
    """A fallen nest with cracked eggshells, down, mud and small bones."""
    rng=random.Random(3507)
    rand=rng.uniform
    for i in range(34):
        a=rand(0,tau)
        r=rand(.069,.58)
        x,y=r*cos(a),r*sin(a)
        size=rand(.008,.044)
        # Patches of guano and old soil with torn, scalloped edges.
        m=rng.choice(['leak','ash','moss','paper','plaster'])
        border=[]
        z=.0015+.000064*i
        for j in range(9):
            t=tau*j/9
            d=size*rand(.65,1.48)
            border.append((x+d*cos(t),y+d*.67*sin(t),z))
        for j in range(len(border)):
            g.face(m,[(x,y,z),border[j-1],border[j]])
        g.ball('moss',(x+.004,y,z),(.009,.007,.006),n=5)
    # The bowl is compacted dirt under an irregular weave of sticks.
    rings=[]
    for r,h in ((.145,.002),(.209,.074),(.228,.119),(.204,.142),(.126,.127),(.084,.058)):
        ring=[]
        for j in range(27):
            a=j*tau/27
            R=r*rand(.93,1.03)
            ring.append((R*cos(a),.94*R*sin(a),h*rand(.86,1.12)))
        if rings:
            _skin(g,'walnut' if h<.1 else 'moss',rings[-1],ring)
        else:
            g.face('ash',ring[::-1])
        rings.append(ring)
    g.face('ash',ring)
    for j in range(134):
        a=j*tau/21+rand(-.17,.17)
        h=rand(.008,.149)
        q=rand(.137,.204)+.03*h
        if h<.104:
            q=.158+.46*h+rand(-.011,.009)
        r=rand(.003,.009)
        w=rand(.058,.164)
        m=rng.choice(['oak','walnut','walnut','cardboard','moss'])
        at=_shift((q*cos(a),.94*q*sin(a),h),a)
        ends=[at(rand(-.03,.04),s*w,max(-h+.003,rand(-.037,.039))) for s in (-1,1)]
        _cord(g,m,[ends[0],at(0,rand(-.032,.032),0),ends[1]],r,4)
        if j%4==0:
            g.rod(m,at(0,0,0),at(rand(-.053,.075),w*.53,h*.09),.0028,n=3)
    for j in range(67):
        a=rand(0,tau)
        q=rand(.075,.14)
        h=.062+max(q-.082,0)*1.51
        at=_shift((q*cos(a),.94*q*sin(a),h),a)
        _cord(g,rng.choice(['cardboard','oak','walnut','moss']),
              [at(-.016,-.067,rand(-.015,.02)),at(0,0,0),at(-.012,.052,rand(-.01,.018))],.0035,3)
    for j in range(13):
        a=rand(0,tau)
        d=rand(.24,.429)
        _feather(g,(d*cos(a),d*sin(a),.005),a+rand(-2.3,2),rand(.103,.187),
                 rng.choice(['ash','slate','ivory','rag','paper']))
    for i in range(22):
        a=rand(0,tau)
        q=rand(.257,.547)
        at=_shift((q*cos(a),q*sin(a),.006),a)
        _cord(g,rng.choice(['walnut','oak','moss']),[at(.008,-.074,-.002),at(0,0,0),at(.052,.081,.005)],rand(.002,.005),4)
    for x,y,z,pitch in ((-.026,.031,.062,-.21),(.063,-.025,.062,.12),(-.184,-.242,.009,.27)):
        at=_shift((x,y,z),.41,pitch)
        rings=[]
        for h,r in ((.0,.008),(.009,.021),(.021,.025),(.036,.022)):
            ring=[at(r*cos(a*tau/10),r*sin(a*tau/10),h+(rand(-.009,.013) if h>.03 else 0)) for a in range(10)]
            if rings:
                _skin(g,'paper',rings[-1],ring)
                _skin(g,'plaster',ring,rings[-1])
            else:
                g.face('plaster',ring)
            rings.append(ring)
    _bone(g,(-.245,-.318,.002),.26,.179)
    _bone(g,(-.123,-.365,.003),-.88,.147)
    _bone(g,(.272,.201,.002),1.86,.123)
    _bone(g,(.381,-.139,.002),-2.09,.10)
