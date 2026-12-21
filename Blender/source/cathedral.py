"""The nave, organ case and chancel. Metric, north at Blender +Y."""
from math import sin,cos,pi,tau,sqrt
from random import Random
import tracery

def build(g):
    rng=Random(1759)
    b=g.box
    def solid(m,p,d,r=0):
        b(m,p,d,r);g.collision(p,d)
    def rib(p,q,r,m='stone3'):
        g.rod(m,p,q,r,8)
    def path(fn,start,end,count,r,mat='stone3'):
        pts=[fn(start+(end-start)*i/count) for i in range(count+1)]
        for a,c in zip(pts,pts[1:]):rib(a,c,r,mat)
    def curve(t):
        return (max(0,4-(1+abs(t))**2)/3)**.5
    g.group('Inlaid pavement')
    solid('stone2',(0,15,-.157),(16.25,30.4,.282))
    for j in range(30):
        for i in range(-8,8):
            mat='marble' if (i+j)%2==0 else 'slate'
            if i in (-2,1):mat='slate'
            b(mat,(i+.5,j+.5,-.026),(.993,.994,.052),.005)
        for s in [-1,1]:
            for x in [1.02,1.97]:
                b('brass',(s*x,j+.5,.001),(.019,.988,.003))
            b('stone2',(s*1.50,j+.5,.0015),(.47,.47,.005),0,pi/4)
            b('slate',(s*1.50,j+.5,.004),(.371,.371,.002),0,pi/4)
    g.group('Sanctuary shell')
    solid('limestone',(0,30.19,7.5),(16.44,.54,15))
    for s in [-1,1]:
        for lo,hi in [(0,15.95),(19.05,30)]:
            solid('limestone',(s*8.155,(lo+hi)/2,7.55),(.4,hi-lo,15.1))
            for z,w,h,mat in [(.22,.22,.44,'stone2'),(.51,.24,.077,'stone3'),(7.85,.35,.21,'stone2'),(8.02,.4,.09,'ivory'),(12.15,.35,.17,'stone3')]:
                b(mat,(s*7.92,(lo+hi)/2,z),(w,hi-lo,h),.01)
        solid('stone2',(s*8.155,17.5,9.3),(.4,3.15,11.1))
        for y in (15.94,19.06):
            for x in [7.80,7.95]:
                b('ivory',(s*x,y,1.91),(.27,.24,3.82),.032)
        b('ivory',(s*7.82,17.5,3.78),(.27,3.49,.29),.024)
        solid('limestone',(s*5.03,-.204,7.42),(5.96,.41,14.84))
        g.collision((s*6.10,-1.535,3.4),(3.8,3.07,6.8))
        g.collision((s*2.75,-.86,3.4),(1.4,1.72,6.8))
        b('stone2',(s*2.2,.075,2.88),(.305,.23,5.76),.029)
    solid('stone2',(0,-.20,10.26),(4.1,.4,8.92))
    b('stone2',(0,15,15.14),(16.6,30.5,.27))
    for s in [-1,1]:
        g.group(('West' if s<0 else 'East')+' lancets')
        for i in range(6):
            y=i*5+2.5
            if i!=3:tracery.lancet(g,s*7.90,y,1.48,2.37,5.21)
            tracery.lancet(g,s*4.966,y,8.28,1.86,3.55)
            b('limestone',(s*5.1,y,10.12),(.245,5.006,4.56))
            if i!=3:
                g.light('Lancet',(s*7.03,y,4.8),(.39,.57,1),94,.82,6.8)
            for n in range(17):
                z=rng.uniform(1.4,7.3)
                b(rng.choice(['ash','moss','stone2']),(s*7.951,y+rng.choice([-1,1])*rng.uniform(1.28,2.4),z),(.012,rng.uniform(.012,.063),rng.uniform(.16,1.11)),.003)
    g.group('Rose of the north wall')
    tracery.rose(g)
    for s in [-1,1]:
        g.group(('West' if s<0 else 'East')+' arcade')
        for j in range(7):
            y=j*5
            x=s*5
            g.collision((x,y,3.52),(1.06,1.06,7.04))
            for z,r,h,mat in [(.12,.731,.24,'stone2'),(.291,.65,.12,'limestone'),(.42,.56,.16,'stone3'),(3.33,.443,5.68,'limestone'),(6.16,.53,.14,'stone2'),(6.32,.591,.18,'stone3'),(6.53,.655,.23,'limestone'),(6.705,.73,.13,'stone3')]:
                g.cyl(mat,(x,y,z),r,h,20)
            for k in range(10):
                a=k*pi/5
                px=x+.40*cos(a);py=y+.40*sin(a)
                g.cyl('stone3',(px,py,3.34),.084,5.64,9)
                g.ball('stone3',(x+.56*cos(a),y+.56*sin(a),6.42),(.113,.126,.154),8)
            for z,r in [(.446,.536),(.522,.49),(6.08,.469),(6.26,.535),(6.628,.701)]:
                g.torus('stone3',(x,y,z),r,.032,20)
            b('stone2',(s*7.873,y,3.83),(.374,.442,7.66),.038)
            if j in (1,3,5):
                b('bronze',(s*7.61,y,2.35),(.52,.051,.078),.017)
                g.cyl('dim',(s*7.39,y,2.61),.129,.412,8)
                for z in [2.38,2.84]:g.cyl('brass',(s*7.39,y,z),.19,.073,8,.117)
                g.light('Vespers',(s*7.15,y,2.61),(1,.60,.258),70,.22,6)
        for j in range(6):
            y=j*5+2.5
            for a in range(32):
                t0=a/16-1;t1=(a+1)/16-1
                p=(x,y+t0*2.5,6.67+2.14*curve(t0));q=(x,y+t1*2.5,6.67+2.14*curve(t1))
                for shift in [-.27,.27]:
                    u,v=[(xx+shift,yy,zz) for xx,yy,zz in [p,q]]
                    g.face('limestone',[u,v,(v[0],v[1],9.42),(u[0],u[1],9.42)])
                    rib(u,v,.095)
                g.face('stone2',[(xx+delta,yy,zz) for (xx,yy,zz),delta in [(p,-.27),(q,-.27),(q,.27),(p,.27)]])
            for k in [-1,1]:
                path(lambda t:(s*(5+2.95*t),y+k*2.5*(1-t),6.68+1.88*curve(1-t)),0,1,12,.082)
            b('stone2',(s*6.5,y,8.84),(3.08,5.02,.28))
    g.group('Sexpartite vault')
    for j in range(6):
        y0=j*5
        for a in range(36):
            t=a/18-1;v=(a+1)/18-1
            x=5*t;h=9.57+5.22*curve(t)
            x1=5*v;h1=9.57+5.22*curve(v)
            g.face('stone2',[(x,y0,h),(x,y0+5,h),(x1,y0+5,h1),(x1,y0,h1)])
        for sign in [-1,1]:
            path(lambda t:(t*5,y0+2.5+sign*t*2.5,9.57+5.22*curve(t)),-1,1,38,.086)
        path(lambda t:(t*5,y0,9.57+5.22*curve(t)),-1,1,38,.107)
        g.cyl('bronze',(0,y0+2.5,14.61),.29,.27,12)
    g.group('Carved oak pews')
    for s in [-1,1]:
        for j,y in enumerate([4.15,5.54,8.23,9.64,10.99,12.35,13.75,19.8,21.18]):
            if (s<0 and j==2) or (s>0 and j==1):continue
            x=3.28*s;angle=.147*s if j in [3,5] else 0.
            def board(mat,dx,dy,z,w,l,h,r=.019):
                b(mat,(x+dx*cos(angle)-dy*sin(angle),y+dy*cos(angle)+dx*sin(angle),z),(w,l,h),r,angle)
            board('walnut',0,0,.457,2.54,.55,.079)
            board('oak',0,-.244,.726,2.54,.084,.53)
            board('walnut',0,-.244,.988,2.6,.128,.075)
            board('brass',0,-.31,.934,2.5,.011,.019,.003)
            board('oak',0,-.09,.228,2.36,.076,.152)
            for dx in [-1.24,1.24]:
                board('walnut',dx,0,.443,.104,.596,.866)
                board('oak',dx,0,.89,.146,.624,.076)
                board('walnut',dx,0,.09,.16,.622,.124)
            for dx in [-.77,0,.77]:
                board('walnut',dx,-.297,.713,.06,.04,.389)
            g.collision((x,y,.50),(2.60,.58+abs(angle)*1.5,1.0))
    g.group('Organ and altar')
    for s in [-1,1]:
        x=s*2.84
        solid('walnut',(x,29.085,1.24),(3.12,1.45,2.48),.056)
        for off in [-1.5,0,1.5]:
            b('oak',(x+off,28.328,1.16),(.1,.17,2.29),.021)
        for h in [.18,2.24,2.49]: b('brass',(x,28.31,h),(3.18,.175,.065),.012)
        for i in range(16):
            height=1.13+2.78*(i/15)**1.56
            xp=s*(1.49+i*.18)
            g.cyl('bronze' if i in (0,15) else 'mirror',(xp,28.55,2.474+height/2),.083,height,12)
            for z in [2.64,2.9,2.46+height]:g.cyl('brass',(xp,28.55,z),.092,.046,12)
            b('black',(xp,28.47,2.84),(.074,.018,.068),.005)
        for i in range(3):
            b('walnut',(s*.68,29.32,1.09+i*1.36),(1.33,.39,1.32),.06)
    b('brass',(0,28.33,3.37),(.128,.175,5.57),.027)
    b('brass',(0,28.35,5.03),(2.218,.193,.108),.023)
    solid('slate',(0,27.09,.125),(4.78,1.296,.25),.028)
    for mat,w,d,z,h in [('ivory',4.13,1,.319,.16),('walnut',3.76,.83,.818,.86),('gold',3.89,.94,1.225,.076),('ivory',4.40,1.17,1.35,.186)]:
        b(mat,(0,27.09,z),(w,d,h),.023)
    for i in range(-6,7):
        b('brass',(i*.286,26.65,.788),(.058,.091,.742),.008)
        b('gold',(i*.286,26.578,.788),(.135,.042,.135),.004,pi/4)
    for s in [-1,1]:
        for j in range(3):
            x=s*(1.13+.32*j)
            g.cyl('brass',(x,27.09,1.66),.052,.44)
            g.cyl('brass',(x,27.09,1.488),.137,.086)
            g.cyl('wax',(x,27.09,2.056),.048,.414)
            g.ball('flame',(x,27.09,2.314),(.027,.026,.069),8)
        g.light('Candles',(s*1.41,26.92,2.41),(1,.545,.189),49,.14,4.25)
    g.collision((0,27.09,.75),(4.4,1.14,1.5))
    g.light('Rose',(0,26.843,9.76),(.34,.55,1),450,1.36,15)
