"""The cemetery, seen from the gate looking south. All dimensions in metres.

The paths, monuments and collision volumes share the plot register below.
Keep the 5.6 m walks and the 3 m transverse way clear at player height.
"""
from math import sin, cos, pi, tau, sqrt
from random import Random

WALKS=(-17.,0.,17.)
ROWS=(-24.25,-27.4,-30.55,-33.7,-36.85,-40.)
COLUMNS=(4.15,6.325,8.5,10.675,12.85,21.15,23.325,25.5)
LIGHTS=((-3.16,-23.5),(3.16,-28.3),(-3.16,-33.1),(3.16,-39.4))


def plots():
    for side in (-1,1):
        for j,y in enumerate(ROWS):
            for i,col in enumerate(COLUMNS):
                if j>=4 and 1<=i<=3:continue
                yield side*col,y,i,j,side


def patch(g,rng,m,x,y,z,w,h,angle=0,n=11):
    """Irregular soil patches, lichen or water, clipped by their radii."""
    c,s=cos(angle),sin(angle)
    edge=[]
    for j in range(n):
        t=tau*j/n
        r=rng.uniform(.57,1)
        u,v=w*cos(t)*r,h*sin(t)*r
        edge.append((x+c*u-s*v,y+s*u+c*v,z))
    for j in range(n):
        g.face(m,[(x,y,z),edge[j-1],edge[j]])


def paving(g,rng,l,r,b,t,nx,ny):
    """Coursed flagstones with broken corners above dark, damp joints."""
    w,h=(r-l)/nx,(t-b)/ny
    g.box('ash',((l+r)/2,(b+t)/2,-.037),(r-l,t-b,.085))
    for j in range(ny):
        a=b+j*h+.009
        d=b+(j+1)*h-.009
        u=l
        off=.53 if j%2 else 0.
        for k in range(nx+int(bool(off))):
            v=r if (k+1-off)>=nx else l+(k+1-off)*w+rng.uniform(-.063,.063)
            if v-u<.12:break
            m=rng.choice(['stone2','slate','slate','stone2','slate','limestone','stone3'])
            x=u+.009
            y=v-.009
            z=rng.uniform(.0078,.0118)
            q=rng.uniform(.009,.047) if rng.random()>.13 else .136
            g.face(m,[(x+q,a,z),(y-.025,a,z),(y,a+.025,z),(y,d-.021,z),(y-.021,d,z),
                      (x+.018,d,z),(x,d-.018,z),(x,a+q,z)])
            u=v


def terrain(g):
    g.group('Burial ground • Bed and drainage')
    g.box('moss',(0,-31,-.149),(54,26,.297))
    g.collision((0,-31,-.25),(54,26,.5))
    rng=Random(472)
    for j in range(253):
        x=rng.uniform(-26.03,26.03)
        y=rng.uniform(-43.11,-19.13)
        patch(g,rng,rng.choice(['ash','leak','moss','pitch']),x,y,.000012*j,.873,.522,rng.uniform(-1.4,1.4))
    g.group('Burial ground • Pilgrim walks')
    paving(g,rng,-27,27,-22.5,-19.5,57,5)
    for x in WALKS:
        for lo,hi,n in [(-44,-22.5,34),(-19.5,-18,2)]:
            paving(g,rng,x-2.8,x+2.8,lo,hi,6,n)
            for s in (-1,1):
                for i in range(n):
                    g.box('slate' if i%7 else 'stone2',(x+2.73*s,lo+(hi-lo)*(i+.5)/n,.006),
                          (.135,(hi-lo)/n-.016,.026))
        for i in range(33):
            a=x+rng.uniform(-2.06,2.06)
            b=rng.uniform(-43.11,-20.91)
            patch(g,rng,'water' if i%3 else 'moss',a,b,.013+.00009*i,
                  rng.uniform(.176,.711),rng.uniform(.08,.461),rng.uniform(-pi,pi),13)
        for i in range(114):
            a=x+rng.choice([-1,1])*rng.uniform(1.899,2.797)
            b=rng.uniform(-43.78,-22.57)
            # Crumbled stone scattered among the verge slabs.
            r=rng.uniform(.011,.038)
            m=rng.choice(['stone2','marble','ash','leak','moss'])
            p=(a+r*.6,b,.013+r*.69)
            v=[(a+r,b+r,.012),(a-r*1.1,b,.012),(a-.006,b-r*1.18,.012)]
            for j in range(3):g.face(m,[v[j-1],v[j],p])
    for s in (-1,1):
        for j in range(54):
            if min(abs(j-26.5-a) for a in WALKS)<3:continue
            g.box('stone2',(j-26.5,-21+1.429*s,.006),(.979,.134,.023))


def gaslight(g,x,y,index):
    """Four-sided gas lanterns in cast-iron shoes, brass air vents above."""
    g.collision((x,y,1.638),(.358,.358,3.276))
    for z,r1,r2,h,m,n in [
            (.054,.194,.18,.108,'iron',8),(.163,.151,.134,.11,'bronze',8),
            (.467,.132,.109,.541,'iron',8),(.772,.139,.139,.073,'iron',8),
            (.889,.128,.058,.161,'bronze',8),(1.73,.065,.046,1.627,'iron',10),
            (2.517,.091,.091,.081,'brass',8),(2.656,.051,.19,.218,'iron',8),
            (2.764,.251,.251,.059,'bronze',4),(3.34,.352,.352,.068,'iron',4),
            (3.487,.339,.089,.229,'iron',4),(3.637,.079,.068,.093,'bronze',8),
            (3.744,.076,.006,.133,'iron',8)]:
        g.cyl(m,(x,y,z),r1,h,n,r2)
    for s in (-1,1):
        g.rod('iron',(x,y,2.481),(x+.33*s,y,2.481),.027,8)
        g.ball('bronze',(x+.342*s,y,2.481),(.045,.045,.054),6)
    fuel='glow' if index%3==0 else 'dim'
    g.cyl(fuel,(x,y,3.044),.207,.531,4,.298)
    for j in range(4):
        a=tau*j/4
        g.rod('iron',(x+.219*cos(a),y+.219*sin(a),2.772),(x+.319*cos(a),y+.319*sin(a),3.328),.022,n=6)
    # The point hangs slightly in front so the glazed shell can't occlude it.
    g.light('Churchyard gas %02d'%index,(x+(.344 if index%2==0 else -.344),y+.15,3.053),
            (1,.541,.219),139 if index%3 else 216,.31,8.7)


def taper(g,x,y,z,w,d,h,w2,d2,mat):
    rings=[]
    for a,b,c in ((w,d,z),(w2,d2,z+h)):
        rings.append([(x+sx*a*.5,y+sy*b*.5,c) for sx,sy in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    g.bridge(mat,rings[0],rings[1])
    g.face(mat,rings[1])
    g.face(mat,rings[0][::-1])


def cross(g,x,y,z,h,m):
    g.box(m,(x,y,z+h*.5),(.145*h,.121*h,h))
    g.box(m,(x,y,z+h*.706),(.645*h,.126*h,.146*h))
    for s in [-1,1]:
        g.box(m,(x+s*.315*h,y,z+h*.706),(.052*h,.142*h,.212*h))
    g.box(m,(x,y,z+h*.98),(.207*h,.145*h,.068*h))
    g.rod('bronze',(x,y+.063*h,z+h*.706),(x,y+.088*h,z+h*.706),.068*h,8)


def inscription(g,x,y,z,width,rng,mat='ash'):
    """Stonecut rubric above the narrow rows of a worn epitaph."""
    def stroke(x1,z1,x2,z2,t=.005):
        dx,dz=x2-x1,z2-z1
        l=sqrt(dx*dx+dz*dz)
        a,b=-dz*t/l,dx*t/l
        g.face(mat,[(x+x1+a,y,z+z1+b),(x+x2+a,y,z+z2+b),
                    (x+x2-a,y,z+z2-b),(x+x1-a,y,z+z1-b)])
    # A chiseled Roman IN PACE reduced to its principal strokes.
    chars=(((0,0,0,1),),((0,0,0,1),(0,1,.6,0),(.6,0,.6,1)),
           ((0,0,0,1),(0,1,.47,1),(.47,1,.58,.76),(.58,.76,.47,.52),(.47,.52,0,.52)),
           ((0,0,.31,1),(.31,1,.62,0),(.13,.38,.49,.38)),
           ((.58,.82,.44,1),(.44,1,.14,1),(.14,1,0,.78),(0,.78,0,.22),(0,.22,.14,0),(.14,0,.44,0),(.44,0,.58,.18)),
           ((0,0,0,1),(0,0,.6,0),(0,.48,.48,.48),(0,1,.6,1)))
    scale=width*.153
    for i,glyph in enumerate(chars):
        dx=(-3.06+i*.921+(.702 if i>1 else 0))*scale
        for u,v,w,h in glyph:
            stroke(dx+u*scale,v*scale,dx+w*scale,h*scale,.004)
    for j in range(4):
        w=width*rng.uniform(.361,.469)
        z0=-(.049+j*.048)
        stroke(-w,z0,w,z0,.005 if j%2 else .008)


def headstone(g,rng,x,y,h,m,style):
    """Segmental headstone with a stepped rim, leaning on a granite sill."""
    w=rng.uniform(.312,.439)
    lean=rng.uniform(-.102,.105)
    rim=[]
    for j in range(13):
        a=pi*j/12
        t=w*cos(a)
        u=h-.269+.269*sin(a)
        if style==2:u=h-.288*abs(cos(a))
        if style==3:u=h-.071+.053*sin(3*a)
        rim.append((t+lean*u,u))
    points=[(-w,.171),(w,.171)]+rim
    a=[(x+u,y-.111,z) for u,z in points]
    b=[(x+u,y+.111,z) for u,z in points]
    g.bridge(m,a,b)
    g.face(m,a)
    g.face(m,b[::-1])
    for k in range(12):
        u,v=rim[k]
        p,q=rim[k+1]
        g.face('stone2',[(x+u,y+.115,v),(x+p,y+.115,q),(x+p,y+.115,q-.041),(x+u,y+.115,v-.041)])
    for s in [-1,1]:
        g.rod('stone2',(x+s*(w-.029),y+.114,.221),(x+s*(w-.029)+lean*(h-.27),y+.114,h-.27),.022,n=5)
    cx=x+lean*(h-.303)
    if style==2 or style==0:
        g.box('bronze',(cx,y+.126,h-.286),(.038,.037,.242))
        g.box('bronze',(cx,y+.127,h-.257),(.162,.035,.037))
    else:
        g.rod('slate',(cx,y+.109,h-.27),(cx,y+.131,h-.27),.103,n=12)
        g.rod('bronze',(cx,y+.131,h-.27),(cx,y+.141,h-.27),.076,n=12)
    inscription(g,x+lean*.5,y+.116,h-.612,w*1.27,rng)
    for j in range(6):
        u=x+rng.uniform(-w*.74,w*.74)
        z=rng.uniform(.22,.37)
        g.face('moss',[(u-.031,y+.119,.194),(u,y+.119,z),(u+.046,y+.119,.194)])


def bouquet(g,x,y,base,rng):
    g.cyl('bronze',(x,y,base+.096),.062,.19,8,.087)
    g.cyl('ash',(x,y,base+.193),.077,.009,8)
    for j in range(5):
        a=j*tau/5
        r=rng.uniform(.096,.172)
        z=base+rng.uniform(.36,.587)
        v=(x+r*cos(a),y+r*sin(a),z)
        p=(x+r*1.26*cos(a),y+r*1.26*sin(a),z-.072)
        g.rod('moss',(x,y,base+.149),v,.006,4)
        g.rod('moss',v,p,.005,4)
        g.ball(rng.choice(['red','wax','rag','paper']),p,(.033,.031,.049),n=5)
        g.face('moss',[(x,y,base+.203),v,(v[0]-.093,v[1]+.064,z-.137)])


def plot(g,x,y,i,j,s,rng):
    # Older family monuments and smaller stones alternate with sunken ledgers.
    m=rng.choice(['stone2','limestone','stone3','slate','marble','stone2'])
    o='stone2' if m!='stone2' else 'limestone'
    u=x+rng.uniform(-.047,.047)
    v=y-.702
    t=rng.randrange(7)
    if i==0 and j in (1,4) or i==5 and j==3:
        t=7
    elif i in (4,5) and j==0:
        t=4 if s==1 else 2
    elif i==0 and j==0:t=1 if s==1 else 4
    h=rng.uniform(1.017,1.513)
    if t==7:h=3.16+.299*s
    if t in (4,5):h=rng.uniform(1.495,2.017)
    if t==6:h=1.266
    g.collision((x,y,h/2),(1.36,2.32,h))
    # Ledger, border and occasional sinking soil.
    g.box('leak',(x,y,.038),(1.244,2.141,.085))
    high=t==6
    for sign in (-1,1):
        g.box(o,(x+.605*sign,y,.112),(.105,2.24,.219))
        g.box(o,(x,y+1.068*sign,.106),(1.174,.112,.206))
    if high:
        g.box(m,(u,y,.367),(1.04,2.003,.637),.035)
        g.box(o,(u,y,.722),(1.184,2.124,.127),.022)
        taper(g,u,y,.785,1.013,1.942,.126,.741,1.669,m)
        for sign in (-1,1):
            for k in (-.64,0,.64):
                g.rod('bronze',(u+.509*sign,y+k,.406),(u+.55*sign,y+k,.406),.093,8)
        g.box('bronze',(u,y,.924),(.074,.927,.033))
        g.box('bronze',(u,y-.237,.923),(.551,.074,.031))
        g.box(m,(u,v,1.048),(.788,.244,.388))
        inscription(g,u,v+.125,1.079,.537,rng)
    else:
        if (i+j)%3:
            g.box(o,(u,y+.194,.139),(.981,1.414,.143),.019)
            for k in range(3):
                patch(g,rng,'moss',u+rng.uniform(-.267,.267),y+rng.uniform(-.326,.665),.211+k*.00056,.16,.119)
        else:
            patch(g,rng,'ash',x,y+.229,.086,.536,.711)
        g.box(o,(u,v,.183),(1.064,.502,.247),.021)
        if t<4:headstone(g,rng,u,v,h,m,t)
        elif t==7:
            for z,w,d,b,mat in [(.202,1.152,.792,.341,o),(.476,1.059,.72,.112,m),
                               (.874,.788,.579,.689,m),(1.249,.898,.642,.139,o)]:
                g.box(mat,(u,v,z),(w,d,b),.013)
            inscription(g,u,v+.295,.944,.544,rng)
            taper(g,u,v,1.311,.599,.546,h-1.62,.36,.34,m)
            taper(g,u,v,h-.309,.36,.34,.313,.015,.015,m)
        else:
            g.box(m,(u,v,.498),(.844,.405,.476),.02)
            g.box(o,(u,v,.764),(.914,.488,.068))
            inscription(g,u,v+.206,.534,.472,rng)
            cross(g,u,v,.774,h-.774,m)
            if t==5:
                r=.269*(h-.774)
                z=.774+(h-.774)*.706
                for k in range(16):
                    a,b=tau*k/16,tau*(k+1)/16
                    g.rod(o,(u+r*cos(a),v,z+r*sin(a)),(u+r*cos(b),v,z+r*sin(b)),.033,5)
    if (i+2*j+s)%4==0 and not high:
        bouquet(g,u+.352,y-.293,.21 if (i+j)%3 else .079,rng)
    if (i+3*j-s)%5==0:
        z=.911 if high else (.21 if (i+j)%3 else .079)
        x=u-.24
        g.cyl('bronze',(x,y+.642,z+.028),.112,.057,8)
        g.cyl('dim' if j%2 else 'red',(x,y+.642,z+.135),.092,.176,8)
        g.cyl('bronze',(x,y+.642,z+.257),.106,.087,8,.036)
        for k in (-1,1):
            g.rod('iron',(x+k*.088,y+.642,z+.037),(x+k*.088,y+.642,z+.225),.011,5)


def crypt(g,x,y):
    g.group('Burial ground • Family vault '+('west' if x<0 else 'east'))
    g.collision((x,y,2.287),(5.4,5.45,4.574))
    m='stone2' if x<0 else 'limestone'
    b=g.box
    for z,w,l,h,col in [(.098,5.39,5.433,.194,'slate'),(.258,5.157,5.122,.147,m),
                         (.401,4.999,4.932,.167,'stone3'),(1.988,4.598,4.051,3.211,m),
                         (3.569,4.979,4.926,.225,'limestone'),(3.732,5.223,5.178,.125,'slate'),
                         (3.862,5.36,5.274,.165,m)]:
        b(col,(x,y,z),(w,l,h),.024)
    for i in range(7):
        z=.716+.399*i
        for s in (-1,1):
            b('slate',(x+s*2.302,y,z),(.023,4.08,.016))
            b('slate',(x+s*1.715,y+2.029,z),(1.184,.022,.016))
    for s in (-1,1):
        for j in (-1,1):
            u,v=x+s*2.017,y+j*2.135
            for z,r,r2,h,c in [(.612,.354,.354,.242,'stone2'),(.792,.318,.253,.131,'ivory'),
                               (2.016,.237,.219,2.398,m),(3.203,.279,.279,.133,'stone3'),
                               (3.336,.262,.355,.156,'limestone'),(3.468,.36,.36,.102,'stone2')]:
                g.cyl(c,(u,v,z),r,h,10,r2)
            for k in range(8):
                a=k*tau/8
                g.rod('stone3',(u+.224*cos(a),v+.224*sin(a),.815),
                      (u+.216*cos(a),v+.216*sin(a),3.212),.024,5)
    for s in [-1,1]:
        a=x+s*2.636
        # Stone pediment across both gable ends.
        z0,z1=3.939,5.114
        g.face(m,[(x-2.641,y+s*2.521,z0),(x+2.641,y+s*2.521,z0),(x,y+s*2.521,z1)][::-s])
        g.face('slate',[(a,y-2.65,z0),(a,y+2.65,z0),(x,y+2.65,z1),(x,y-2.65,z1)][::s])
        for j in [-1,1]:
            g.rod('limestone',(a,y+j*2.612,z0),(x,y+j*2.612,z1),.092,8)
        for k in range(14):
            t=(k-6.5)*.394
            g.rod('iron',(a,y+t,z0+.024),(x,y+t,z1+.024),.021,5)
    cross(g,x,y+2.36,5.071,1.092,'marble')
    g.rod('bronze',(x,y+2.5,4.398),(x,y+2.57,4.398),.314,20)
    g.rod('slate',(x,y+2.56,4.398),(x,y+2.59,4.398),.244,20)
    for j in range(8):
        a=tau*j/8
        g.rod('brass',(x,y+2.6,4.398),(x+.225*cos(a),y+2.6,4.398+.225*sin(a)),.018,5)
    b('black',(x,y+2.041,1.857),(2.081,.08,2.751))
    for s in (-1,1):
        b('limestone',(x+s*1.13,y+2.107,1.886),(.202,.224,2.854),.016)
        b('iron',(x+s*.531,y+2.136,1.054),(1.017,.084,1.106),.018)
        b('bronze',(x+s*.531,y+2.203,1.054),(.796,.066,.855),.014)
        b('iron',(x+s*.531,y+2.251,1.054),(.69,.051,.749),.012)
        g.rod('brass',(x+s*.151,y+2.192,1.502),(x+s*.151,y+2.341,1.502),.059)
    b('limestone',(x,y+2.099,3.261),(2.606,.271,.243),.019)
    for j in range(13):
        u=x+(j-6)*.166
        b('iron',(u,y+2.133,2.343),(.041,.049,1.592))
        g.cyl('bronze',(u,y+2.134,2.881),.061,.184,5,.004)
    for z in (1.612,2.64,3.041):
        b('iron',(x,y+2.168,z),(2.038,.072,.071))
    for s in (-1,1):
        for j in (-1,1):
            u,v=x+s*2.324,y+j*1.032
            b('iron',(u,v,2.056),(.058,.963,1.694))
            for k in (-1,1):
                b('limestone',(u,v+k*.507,2.056),(.112,.084,1.781))
                b('stone3',(u,v,2.056+k*.885),(.175,1.172,.142))
            for k in range(-2,3):
                b('bronze',(u+s*.056,v+k*.167,2.056),(.034,.034,1.663))


def build(g):
    terrain(g)
    g.group('Burial ground • Gas lamps')
    for n,c in enumerate(WALKS):
        for j,(dx,y) in enumerate(LIGHTS):
            gaslight(g,c+dx,y,4*n+j)
    rng=Random(6184)
    for x,y,i,j,s in plots():
        if i==0:g.group('Churchyard • Row %s%02d'%('W' if s<0 else 'E',j+1))
        plot(g,x,y,i,j,s,rng)
    crypt(g,-8.5,-38.75)
    crypt(g,8.5,-38.75)
    g.group('Churchyard complete')
