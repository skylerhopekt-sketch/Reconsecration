"""Fittings of the west service wing, in metres. Depth measured from wall."""
from math import sin, cos, pi, tau
from random import Random


class Wall:
    def __init__(self,g,x,y,side):
        self.g,self.x,self.y=g,x,y
        self.a,self.b={'N':(1,0),'S':(-1,0),'W':(0,1),'E':(0,-1)}[side]

    def p(self,u,d,z):
        return self.x+self.a*u+self.b*d,self.y+self.b*u-self.a*d,z

    def size(self,w,d,h):
        return (w,d,h) if self.a else (d,w,h)

    def b0(self,m,u,d,z,w,t,h,bevel=0,angle=0):
        self.g.box(m,self.p(u,d,z),self.size(w,t,h),bevel=bevel,rot=angle)

    def block(self,u,d,w,t,h):
        self.g.collision(self.p(u,d,h/2),self.size(w,t,h))

    def line(self,m,a,b,r,n=8):
        self.g.rod(m,self.p(*a),self.p(*b),r,n=n)

    def ball(self,m,u,d,z,r,n=8):
        self.g.ball(m,self.p(u,d,z),(r,r,r),n=n)

    def ring(self,m,u,d,z,r,t,n=24):
        self.g.torus(m,self.p(u,d,z),r,t,n=n)

    def cyl(self,m,u,d,z,r,h,n=16,r2=None):
        self.g.cyl(m,self.p(u,d,z),r,h,n=n,r2=r2)

    def panel(self,m,*q):
        self.g.face(m,[self.p(*p) for p in q])

    def tube(self,m,r,*points,n=8):
        for a,b in zip(points,points[1:]):
            self.line(m,a,b,r,n=n)

    def drawer(self,u,d,z,w,h,material='oak'):
        self.b0(material,u,d,z,w,.067,h)
        self.b0('bronze',u,d+.036,z+.021,.125,.014,.057)
        self.b0('paper',u,d+.044,z+.021,.098,.005,.035)
        self.b0('brass',u,d+.061,z-.024,.096,.041,.013)

    def linen(self,u,d,z,count,w=.52):
        for j in range(count):
            a=.069*sin(6.78*j+u)
            x=u+.021*cos(1.7*j)
            m='upholstery' if j%4 else 'rag'
            self.b0(m,x,d,z+.039+.074*j,w,.37,.079,.033,a)
            self.b0('paper',x,d,z+.034+.074*j,w+.006,.376,.016,.007,a)


def archive(g):
    g.group('Archive • The wall of deeds')
    f=Wall(g,-14,28.45,'N')
    b=f.b0
    rng=Random(492)
    choice=rng.choice
    rand=rng.uniform
    b('walnut',0,.2,2.13,7.94,.14,4.26)
    f.block(0,.45,8.02,.74,4.41)
    for z,w,d,h,m in [(.13,8.01,.72,.23,'walnut'),(.29,7.99,.68,.12,'oak'),
                      (4.14,7.98,.709,.164,'oak'),(4.245,8.04,.76,.052,'brass'),
                      (4.338,8.145,.83,.139,'walnut')]:
        b(m,0,.125+d/2,z,w,d,h,.016)
    for i in range(7):
        u=(i-3)*1.303
        b('walnut',u,.488,2.215,.114,.581,3.86,.009)
        b('oak',u,.79,2.262,.082,.041,3.58,.007)
        for z in [.402,.51,3.973,4.074]:
            b('brass',u,.789,z,.157,.096,.031)
    for i in range(6):
        x=(i-2.5)*1.303
        for j in range(8):
            z=.363+j*.458
            b('walnut',x,.49,z,1.211,.427,.051)
            b('oak',x,.722,z,1.218,.038,.052)
            u=x-.575
            stop=x+rand(.24,.57)
            if (i*3+j)%11==2:
                for s in [-1,1]:
                    b('cardboard',x+s*.277,.511,z+.187,.505,.404,.304)
                    b('oak',x+s*.277,.511,z+.336,.529,.427,.061)
                    b('paper',x+s*.277,.716,z+.19,.17,.01,.091)
                    b('black',x+s*.277,.725,z+.245,.115,.01,.02)
                continue
            if j==0 or (j<=1 and i in (2,3)):
                for s in [-1,1]:
                    for k in range(2):
                        f.drawer(x+s*.291,.687,z+.129+k*.201,.572,.19)
                continue
            if j==3 and i==3:continue
            m=choice(['red','rag','blue','green','walnut'])
            while u<stop-.071:
                if rng.random()<.30:m=choice(['red','rag','blue','walnut','pitch','green','black','oak'])
                h=rand(.236,.399)
                w=rand(.054,.104)
                d=rand(.613,.705)
                # Closed volumes use a boxed spine with fine gilt ribs.
                b(m,u+w*.5,d-.139,z+.026+h*.5,w-.004,.278,h)
                for t in [.132,.833]:
                    f.panel('brass',(u+.004,d+.002,z+.026+h*t),(u+w-.004,d+.002,z+.026+h*t),
                            (u+w-.004,d+.002,z+.034+h*t),(u+.004,d+.002,z+.034+h*t))
                if rng.random()<.6:
                    f.panel('paper',(u+.012,d+.003,z+.026+h*.47),(u+w-.012,d+.003,z+.026+h*.47),
                            (u+w-.012,d+.003,z+.026+h*.71),(u+.012,d+.003,z+.026+h*.71))
                u+=w
            if stop<x+.36:
                for k in range(3):
                    b(choice(['oak','paper','walnut']),x+.446,.549,z+.064+k*.069,.231,.27,.062)
    f.line('brass',(-3.87,.904,3.316),(3.87,.904,3.316),.031)
    for s in (-3.84,-1.37,1.37,3.84):
        f.line('bronze',(s,.72,3.315),(s,.92,3.315),.022)
    for s in [-1,1]:
        x=-2.33+s*.297
        f.line('walnut',(x,1.57,.082),(x,.903,3.42),.049)
        f.line('brass',(x,1.57,.082),(x,1.542,.224),.055)
        for z,d in [(.083,1.573),(3.336,.944)]:
            f.line('iron',(x-.045,d,z),(x+.045,d,z),.082,14)
            f.line('bronze',(x-.05,d,z),(x+.05,d,z),.043,10)
    for k in range(11):
        z=.225+.284*k
        b('oak',-2.33,1.586-.2*z,z,.57,.105,.046,.006)
    f.block(-2.33,1.203,.71,.835,3.37)
    g.group('Archive • Keeper’s desk')
    f.block(0,1.234,2.178,.844,.864)
    b('walnut',0,1.223,.817,2.192,.854,.087,.017)
    b('green',0,1.226,.864,1.741,.607,.011,.004)
    b('oak',0,1.243,.686,2.061,.702,.134,.009)
    for s in [-1,1]:
        b('walnut',s*.775,1.212,.391,.49,.709,.769,.011)
        b('oak',s*.775,1.221,.091,.552,.797,.132,.017)
        for j in range(3):
            f.drawer(s*.775,1.575,.242+j*.21,.446,.19)
    for j in range(13):
        b('paper',-.12+.022*cos(j),1.32,.878+j*.004,.396,.327,.003,0,rand(-.198,.222))
    for j in range(4):
        b(choice(['red','walnut','rag']),.518,1.15,.898+j*.058,.325,.312,.056,.006,rand(-.2,.16))
        b('paper',.518,1.15,.898+j*.058,.323,.314,.04)
    # Pull-chain banker's lamp over the abandoned ledger.
    f.cyl('bronze',-.736,1.098,.896,.146,.069,16,.077)
    f.cyl('brass',-.736,1.098,1.095,.017,.373)
    for s in (-1,1):
        x=-.736+s*.186
        f.tube('bronze',.011,(-.736,1.098,1.249),(x,1.098,1.249),(x,1.195,1.358))
        f.ball('brass',x,1.195,1.358,.025)
    f.line('green',(-.905,1.201,1.363),(-.568,1.201,1.363),.113,20)
    b('dim',-.736,1.24,1.264,.298,.132,.019,.008)
    f.line('brass',(-.86,1.249,1.287),(-.86,1.249,1.104),.003,5)
    f.ball('gold',-.86,1.249,1.099,.011)
    g.light('Reading lamp',f.p(-.73,1.314,1.164),(1,.629,.291),21,.126,2.68)
    for s in (-1,1):
        g.group('Archive • Card catalogue '+str(s))
        w=Wall(g,-14+4.5*s,23.95,'W' if s<0 else 'E')
        w.block(0,.591,4.55,.828,1.226)
        w.b0('walnut',0,.567,.6,4.535,.739,1.184,.014)
        for k in range(12):
            x=(k-5.5)*.372
            for j in range(5):
                d=1.113 if (k*7+j*3)%29==6 else .956
                if d>1:w.b0('walnut',x,1.009,.205+.201*j,.352,.186,.155)
                w.drawer(x,d,.205+.201*j,.355,.187)
        for z in [.069,1.194]:
            w.b0('oak',0,.591,z,4.613,.86,.098,.01)
        for x in [-1.848,1.511]:
            w.b0('cardboard',x,.571,1.429,.613,.478,.363)
            w.b0('oak',x,.571,1.618,.634,.492,.056)
            w.b0('paper',x,.819,1.428,.271,.009,.12)


def _vestment(f,x,d,z,m,phase,short=0):
    """Pleated wool on a hanger. The sleeves fall to either side."""
    f.tube('brass',.006,(x,d,z+.025),(x,d,z+.126),(x,d-.029,z+.154),
           (x,d-.062,z+.122),(x,d-.051,z+.088),n=5)
    for side in [-1,1]:
        f.line('oak',(x,d,z+.058),(x+side*.25,d,z-.06),.018)
    last=None
    for j,(t,r,depth) in enumerate([(0,.078,.063),(.077,.235,.086),(.215,.248,.109),
                                     (.58,.232,.123),(1.071,.274,.148),(1.406,.304,.162),(1.457,.307,.164)]):
        row=[]
        for k in range(25):
            a=tau*k/24
            q=1+.094*sin(8*a+phase+t*.46)+.051*cos(5*a+1.7*t)
            row.append((x+r*cos(a)*q+.017*t*sin(phase+t),d+sin(a)*depth*q,z-t*(1-short)+t*.012*sin(4*a+phase)))
        if last:
            for k in range(24):
                silk='gold' if j in (1,6) or k in (4,7) else m
                f.panel(silk,last[k],last[k+1],row[k+1],row[k])
        last=row
    for s in (-1,1):
        f.line(m,(x+s*.197,d,z-.147),(x+s*.293,d+.034,z-.735),.091,10)
        f.line('oak' if m=='upholstery' else 'brass',(x+s*.293,d+.034,z-.735),(x+s*.295,d+.034,z-.778),.094,10)


def vestry(g):
    g.group('Vestry • Wardrobes')
    f=Wall(g,-14,6.55,'S')
    b=f.b0
    f.block(-.75,.573,6.526,.89,2.612)
    b('walnut',-.75,.209,1.32,6.42,.138,2.62)
    for z,w,d,h,m in [(.11,6.562,.896,.19,'walnut'),(.225,6.502,.838,.052,'oak'),
                       (2.352,6.518,.858,.074,'oak'),(2.517,6.523,.873,.263,'walnut'),
                       (2.66,6.61,.925,.044,'brass'),(2.732,6.663,.969,.124,'oak')]:
        b(m,-.75,.138+d/2,z,w,d,h,.01)
    colors=['velvet','upholstery','paper','green','rag','velvet','upholstery','blue']
    for j in range(9):
        x=-3.95+.8*j
        b('oak',x,.603,1.316,.083,.816,2.21,.011)
        b('brass',x,.982,2.422,.076,.067,.122)
        if j==8:continue
        x+=.4
        if j in (2,3,5,6):
            b('walnut',x,.972,1.298,.704,.099,2.081,.014)
            for z,h in [(.669,.656),(1.701,1.181)]:
                b('oak',x,1.026,z,.573,.036,h,.009)
                b('walnut',x,1.052,z,.501,.034,h-.084,.006)
            b('bronze',x+.256,1.062,1.048,.061,.039,.199,.006)
            f.ball('brass',x+.256,1.108,1.045,.041)
            for k in range(4):
                b('black',x,1.078,2.019+.048*k,.314,.026,.016)
            b('bronze',x,1.023,2.513,.24,.037,.113)
            b('paper',x,1.046,2.513,.181,.022,.076)
        else:
            f.line('brass',(x-.36,.639,2.113),(x+.36,.639,2.113),.021)
            _vestment(f,x,.666,1.989,colors[j],j*.92,(j%4)*.04)
            f.linen(x,.619,.256,2 if j==0 else 3,.49)
    g.group('Vestry • Changing bench and linen press')
    f.block(-.71,1.395,3.142,.446,.496)
    for k in range(4):
        b('oak',-.71,1.218+.112*k,.451,3.12,.102,.07,.011)
    for x in [-2.078,-.71,.658]:
        for d in [1.239,1.501]:
            b('walnut',x,d,.213,.105,.108,.427,.014)
        b('walnut',x,1.373,.37,.142,.428,.096,.01)
    b('walnut',-.71,1.374,.235,2.797,.074,.078)
    f.linen(.147,1.371,.49,2)
    w=Wall(g,-9.5,12.075,'E')
    w.block(0,.599,3.839,.945,1.106)
    w.b0('walnut',0,.547,.533,3.775,.804,1.066,.013)
    for j in range(4):
        for k in range(4):
            w.drawer((j-1.5)*.925,.978,.191+k*.237,.898,.212)
    w.b0('marble',0,.596,1.081,3.899,.943,.081,.015)
    for i,c in enumerate((5,2,1,3)):
        w.linen((i-1.5)*.81,.666,1.124,c,.656)
    # Three hinged panels, ivory fabric buckled within the rails.
    w=Wall(g,-18.5,13.027,'W')
    w.block(0,.693,2.767,.859,2.058)
    for j in range(3):
        x=(j-1)*.873
        sign=(-1)**j
        def pt(t,z):return (x+(t-.5)*.87,.665+sign*(t-.5)*.59,z)
        for t in (0,1):
            w.line('walnut',pt(t,.013),pt(t,2.126),.039)
            w.ball('brass',*pt(t,2.141),.052)
        for z in (.193,.298,1.956,2.101):
            w.line('oak',pt(0,z),pt(1,z),.033)
        prev=None
        for k in range(21):
            u,d,z=pt(k/20,0)
            lo=(u,d+.037*sin(k*2.08),.238+.016*cos(k))
            hi=(u,d+.028*sin(k*2.08),1.998)
            if prev:
                w.panel('upholstery',prev[0],lo,hi,prev[1])
                w.panel('upholstery',prev[1],hi,lo,prev[0])
            prev=lo,hi


def _basket(w,x,d,z,count):
    w.cyl('oak',x,d,z+.284,.253,.548,22,.362)
    for j in range(15):
        w.ring('cardboard' if j%3 else 'walnut',x,d,z+.033+j*.037,.255+j*.0073,.017,20)
    for j in range(17):
        a=tau*j/17
        w.line('oak',(x+.273*cos(a),d+.273*sin(a),z+.021),
               (x+.379*cos(a),d+.379*sin(a),z+.57),.012,5)
    w.ring('walnut',x,d,z+.568,.361,.029)
    w.linen(x,d,z+.556,count,.477)


def laundry(g):
    g.group('Laundry • Wash copper and mangle')
    w=Wall(g,-27.9,8,'W')
    b=w.b0
    for z,m in [(1.83,'rust'),(2.017,'bronze'),(.247,'iron')]:
        w.line(m,(-3.812,.243,z),(3.73,.243,z),.041)
        for i in range(7):
            x=(i-3)*1.171
            w.line('steel',(x-.034,.243,z),(x+.034,.243,z),.057)
            w.line('iron',(x,.117,z),(x,.243,z),.026)
    for x in [-3.65,3.66]:
        w.line('rust',(x,.239,.02),(x,.239,4.84),.041)
    for i,x in enumerate((-2.784,-1.134,.516)):
        w.block(x,.857,1.553,1.242,1.087)
        for dx in [-.605,.605]:
            for d in [.469,1.351]:
                b('iron',x+dx,d,.319,.083,.086,.64,.009)
            b('iron',x+dx,.91,.311,.085,.944,.067)
            b('limestone',x+dx*1.115,.915,.753,.122,1.163,.556,.018)
        for d in [.406,1.419]:
            b('plaster',x,d,.751,1.293,.148,.552,.017)
            b('stone3',x,d,1.018,1.359,.162,.059,.011)
        b('slate',x,.916,.524,1.398,.971,.125)
        b('water' if i!=1 else 'leak',x,.912,.78-.113*i,1.215,.855,.044)
        for dx in (-.261,.261):
            w.tube('rust',.029,(x+dx,.241,1.841),(x+dx,.234,1.22),
                   (x+dx,.612,1.22),(x+dx,.612,1.112))
            w.line('bronze',(x+dx,.239,1.415),(x+dx,.412,1.415),.026)
            w.line('red' if dx<0 else 'blue',(x+dx-.096,.412,1.415),(x+dx+.096,.412,1.415),.02)
        if i==1:
            for s in (-1,1):
                b('iron',x+s*.519,1.237,1.312,.099,.192,.766,.026)
                w.cyl('brass',x+s*.519,1.237,1.765,.034,.148)
                b('iron',x+s*.519,1.237,1.831,.22,.038,.041)
            b('iron',x,1.237,1.624,1.071,.155,.086,.009)
            for z in [1.212,1.407]:
                w.line('upholstery',(x-.465,1.237,z),(x+.465,1.237,z),.093,16)
            w.tube('iron',.026,(x+.46,1.237,1.41),(x+.705,1.237,1.41),(x+.705,1.403,1.217))
            w.line('oak',(x+.705,1.403,1.217),(x+.886,1.403,1.217),.032)
    x=2.506
    w.block(x,.878,1.442,1.473,2.955)
    w.cyl('rust',x,.863,1.448,.628,2.604,24)
    w.cyl('bronze',x,.863,2.93,.636,.412,24,.213)
    w.cyl('iron',x,.863,3.978,.208,1.763)
    for z in [.196,.526,1.979,2.73,3.162]:
        w.ring('iron',x,.863,z,.627 if z<3 else .213,.045)
        if z<3:
            for k in range(16):
                a=tau*k/16
                w.ball('brass',x+.669*cos(a),.863+.669*sin(a),z,.025,n=6)
    b('iron',x,1.504,.895,.652,.125,.563,.038)
    b('black',x,1.575,.895,.531,.026,.454)
    for k in range(6):
        b('iron',x,1.601,.736+k*.061,.431,.036,.029)
    w.line('bronze',(x,1.473,1.649),(x,1.572,1.649),.16,24)
    w.line('paper',(x,1.574,1.649),(x,1.583,1.649),.136,24)
    w.line('black',(x,1.589,1.649),(x-.074,1.589,1.709),.007)
    for k in range(11):
        a=pi*k/10
        w.line('ash',(x+.101*cos(a),1.589,1.649+.101*sin(a)),(x+.132*cos(a),1.589,1.649+.132*sin(a)),.004,4)
    g.group('Laundry • Drums and hampers')
    w=Wall(g,-23.4,3.5,'S')
    for i in range(4):
        x=(i-1.5)*1.094
        w.block(x,.699,1.071,1.133,1.244)
        w.b0('ivory' if i%2 else 'stone3',x,.649,.597,1.049,1.021,1.171,.039)
        w.b0('steel',x,.649,1.192,1.074,1.066,.068,.014)
        w.b0('iron',x,1.166,1.028,1.012,.05,.201,.012)
        for j in range(4):
            u=x-.217+j*.183
            w.line('steel',(u,1.166,1.027),(u,1.221,1.027),.061,12)
            w.b0('ash',u,1.228,1.056,.009,.01,.047)
        w.b0('red',x-.415,1.207,1.031,.061,.032,.049)
        for k,(r,m) in enumerate([(.409,'iron'),(.37,'steel'),(.321,'black'),(.293,'glass')]):
            w.line(m,(x,1.154+.025*k,.493),(x,1.208+.025*k,.493),r,24)
        for k in range(12):
            a=tau*k/12
            w.ball('steel',x+.391*cos(a),1.221,.493+.391*sin(a),.012,6)
        w.b0('steel',x+.346,1.293,.499,.069,.087,.221,.014)
    w=Wall(g,-23.4,12.5,'N')
    for x in [-1.908,1.908]:
        w.block(x,.737,.773,.771,.851)
        _basket(w,x,.737,.0,3 if x<0 else 2)
    w.block(0,.721,2.899,1.103,.943)
    w.b0('oak',0,.721,.861,2.832,1.033,.129,.018)
    for x in [-1.278,1.278]:
        for d in [.324,1.143]:
            w.b0('walnut',x,d,.425,.112,.123,.851,.009)
        w.b0('oak',x,.722,.202,.108,.913,.101)
    w.b0('walnut',0,.722,.187,2.511,.107,.101)
    for x in [-.834,.041,.899]:
        w.linen(x,.722,.927,3+round(2*cos(x*3)),.675)
    w.line('iron',(-2.76,.402,2.863),(2.76,.402,2.863),.033)
    for i in range(4):
        x=(i-1.5)*1.236
        prev=None
        for j in range(22):
            u=x+(j-10.5)*.052
            d=.401+.055*sin(2*j+i)
            z=1.655+.219*sin(2.3*i)+.062*cos(j*.531)
            row=[(u,d,2.889),(u,d+.054,2.286),(u,d+.027,z+.078),(u,d+.023,z)]
            if prev:
                for k in range(3):
                    m='rag' if k==2 else ('upholstery' if i%2 else 'paper')
                    w.panel(m,prev[k],row[k],row[k+1],prev[k+1])
                    w.panel(m,prev[k+1],row[k+1],row[k],prev[k])
            prev=row
            if j in (2,19):
                w.b0('oak',u,.46,2.883,.036,.052,.178,.006)


def build(g):
    archive(g)
    vestry(g)
    laundry(g)
    g.group('West furnishings complete')
