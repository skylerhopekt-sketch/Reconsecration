"""The bare wood beyond the churchyard wall. Z up, dimensions in metres."""
from math import sin,cos,pi,tau,sqrt,asin
from random import Random


def cross(a,b):
    return a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]


def unit(v):
    s=1/sqrt(sum(t*t for t in v))
    return tuple(q*s for q in v)


def timber(g,path,radii,n,mat):
    """Transport the radial basis up a bent, tapering limb."""
    prev=None
    normal=(0.,1.,.01)
    for j,(p,r) in enumerate(zip(path,radii)):
        a=path[max(0,j-1)]; b=path[min(j+1,len(path)-1)]
        axis=unit(tuple(m-k for m,k in zip(b,a)))
        v=unit(cross(axis,normal))
        normal=cross(v,axis)
        if r:
            row=[]
            for i in range(n):
                t=tau*i/n
                d=r*cos(t); e=r*sin(t)
                row.append(tuple(p[k]+d*normal[k]+e*v[k] for k in range(3)))
        else:
            row=[p]*n
        if prev:g.bridge(mat,prev,row)
        prev=row


def ash_tree(g,x,y,h,rng,distant=False):
    """Alternate branchlets and crooked spurs rising into the prevailing wind."""
    run=rng.uniform
    mat=rng.choice(('ash','black','ash','leak')) if not distant else 'ash'
    def shoot(start,angle,pitch,length,r,order):
        n=(2,3,5)[order]
        path=[start]
        radii=[r]
        turn=run(-.25,.25)
        for j in range(n):
            a,b,c=path[-1]
            pitch=min(1.72,pitch+run(-.25,.4))
            angle+=run(-.33,.33)+turn
            seg=length*run(.78,1.21)/n
            path.append((a+seg*(cos(angle)*cos(pitch)+.081),
                         b+seg*sin(angle)*cos(pitch),
                         c+seg*sin(pitch)))
            radii.append(r*(1-(j+1)/n)**.78)
        timber(g,path,radii,(3,3,5)[order],mat)
        if order:
            sign=rng.choice((-1,1))
            for j in range(1,n):
                if distant and (order==1 or j==2):continue
                a,b,c=path[j]
                shoot((a,b,c),angle+sign*run(.56,1.48),run(.35,1.45),
                      length*run(.292,.62),radii[j]*run(.43,.67),order-1)
                sign*=-1
        elif not distant:
            # Last crooked spur on each terminal shoot
            a,b,c=path[1]
            l=length*.47
            t=angle+run(.6,1.65)
            timber(g,[path[1],(a+l*cos(t),b+l*sin(t),c+l*run(.12,1.63))],
                   [r*.56,0],3,mat)
    lean=run(-.13,.18); lean_y=run(-.146,.146)
    r=h*run(.019,.033)
    path=[(x,y,-.233),(x,y,.27)]
    radii=[r*1.77,r*1.19]
    a0=run(-pi,pi)
    for j in range(1,12):
        u=j/11
        x1=x+h*(u*lean+.041*u*u+run(-.022,.022)*u**.63)
        y1=y+h*(u*lean_y+run(-.029,.029)*u**.65)
        path.append((x1,y1,h*u))
        radii.append(r*(1-u)**.692)
    timber(g,path,radii,7 if distant else 9,mat)
    for j in range(4,12):
        u=(j-4)/8
        angle=a0+j*2.399963+run(-.36,.36)
        pitch=run(-.09,.68)+u*.54
        shoot(path[j],angle,pitch,h*run(.327,.563)*(1-.571*u),radii[j]*run(.43,.83),2)
    if not distant:
        for j in range(7):
            a=a0+j*tau/7+run(-.3,.3)
            q=cos(a)*r; p=sin(a)*r
            timber(g,[(x+q*.35,y+p*.35,r*run(1,3)),(x+q*1.39,y+p*1.39,.093),
                      (x+q*3.86,y+p*3.86,-.18)],[r*.52,r*.59,0],5,mat)


def hills(g,rng):
    """Broad moraine crests behind an irregular band of firs."""
    g.group('Beyond the wall - three ridges')
    count=214
    prev=None
    for r,base,amp,mat in ((35,-.150,0,'moss'),(42,-.132,0,'moss'),(49,1.9,1.02,'ash'),
                           (57,2.74,1.73,'ash'),(63,1.83,1.02,'ash'),
                           (76,7.09,3.6,'blue'),(89,3.1,2.52,'blue'),
                           (108,13.7,6.3,'slate'),(122,17.3,8.1,'stone2')):
        arc=asin(14.95/r)
        row=[]
        for i in range(count+1):
            t=(pi+2*arc)*i/count-arc
            z=base+amp*(.62*sin(t*6+r*.075)+.34*cos(t*15-r*.202)
                        +.22*sin(t*31.5+r)+.13*cos(t*58+r*.8)+rng.uniform(-.081,.081))
            row.append((r*cos(t),-15-r*sin(t),z))
            if i:
                if prev:
                    g.face(mat,(prev[i-1],prev[i],row[i]))
                    g.face(mat,(prev[i-1],row[i],row[i-1]))
                else:g.face(mat,((0,-15,-.15),row[i],row[i-1]))
        if r in (49,57,76):
            for j in range(1,count-1):
                if j%2==0 and r!=76:continue
                x,y,z=row[j]
                h=rng.uniform(1.74,5.31) if r<63 else rng.uniform(1.43,3.5)
                w=h*rng.uniform(.16,.25)
                east=-(y+15)/r; north=x/r
                def p(t,u):return x+t*w*east,y+t*w*north,z+h*u
                m='ash' if r==49 else 'black' if r==57 else 'blue'
                for s in (-1,1):
                    for k in range(4):
                        u=k*.20
                        g.face(m,(p(0,u-.24),p(s*(1-u)*rng.uniform(.83,1.46),u-.26),p(0,u+.40))[::s])
        prev=row


def sedge(g,rng):
    g.group('Churchyard - sedge beneath the rail')
    def tuft(x,y):
        h=rng.uniform(.118,.446)
        for i in range(rng.randint(8,17)):
            t=rng.random()*tau; l=h*rng.uniform(.57,1.24)
            a=cos(t); b=sin(t)
            w=rng.uniform(.004,.017)
            u=x+a*rng.uniform(0,.137); v=y+b*rng.uniform(0,.137)
            angle=rng.uniform(.11,1.168)
            d=l*cos(angle); e=l*sin(angle)
            mat=rng.choice(('rag','leak','moss','rag','ash','moss','cardboard'))
            q=(u+d*.34*a+l*.116,v+d*.34*b,.644*e)
            top=(u+d*a+l*.426,v+d*b,e)
            left=(q[0]-w*b*.68,q[1]+w*a*.68,q[2])
            right=(q[0]+w*b*.68,q[1]-w*a*.68,q[2])
            g.face(mat,[(u-w*b,v+w*a,-.043),(u+w*b,v-w*a,-.043),right,left])
            g.face(mat,[left,right,top])
    for s in (-1,1):
        for x,lo,hi,n in ((27.,-43.6,-18.4,35),(12.,-17.65,-.9,19)):
            for j in range(n):
                tuft(s*(x-rng.uniform(.137,.39)),rng.uniform(lo,hi))
        for y,lo,hi,n in ((-44,2.8,26.78,31),(-18,12.3,26.77,22),(-18,3.4,11.67,11)):
            for j in range(n):
                tuft(s*rng.uniform(lo,hi),y+(1 if y==-44 else -1)*rng.uniform(.127,.4))


def build(g):
    rng=Random(41238)
    hills(g,rng)
    for s in (-1,1):
        g.group('The winter wood - '+('east' if s==1 else 'west'))
        for x,y,h in ((13.87,-6.57,9.34),(15.92,-14.38,12.43),(22.36,-15.46,7.42),
                      (28.94,-21.93,11.28),(30.13,-28.06,7.16),(28.75,-35.74,12.12),
                      (30.62,-41.8,8.83),(22.7,-46.72,9.54),(14.65,-46.24,11.83),
                      (6.1,-47.23,8.48)):
            ash_tree(g,s*x+rng.uniform(-.61,.61),y+rng.uniform(-.69,.69),h*rng.uniform(.86,1.17),rng)
        for x,y in ((20,-7.9),(26,-9.1),(33,-15),(36,-23),(32,-25),(37,-30),(34,-36),
                    (33,-44),(26,-47),(19,-49),(14,-50),(10,-51),(3,-52)):
            ash_tree(g,s*x,y,rng.uniform(6.3,13.67),rng,True)
    sedge(g,rng)
