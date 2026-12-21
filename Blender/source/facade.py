"""South front, looking north from the graveyard. Dimensions in metres."""
from math import sin, cos, acos, pi, tau, sqrt
import random
import tracery


def build(g):
    rng = random.Random(1898)
    slab = g.box
    rod = g.rod
    stone = ('stone2','limestone','limestone','limestone','stone3')

    def ashlar(x0,x1,y,bottom,top,rows,module):
        """Bonded ashlar courses, with thin recessed beds and staggered headers."""
        height = (top-bottom)/rows
        for row in range(rows):
            l = x0
            while l < x1-.005:
                length = module * rng.uniform(.84,1.16)
                if row%2 and l == x0:
                    length *= .54
                if x1-l < length + module*.43:
                    length = x1-l
                slab(rng.choice(stone),(l+length/2,y,(row+.5)*height+bottom),
                     (length-.007,.058+rng.uniform(0,.012),height-.008),.007)
                l += length

    def ribs(cx,y,base,rise,radius,offset=0.,steps=18):
        """Two intersecting circular arcs sharing a spring line."""
        r=(radius*radius+rise*rise)/(2*radius)
        c=r-radius
        sweep=acos(c/(r+offset))
        points=[]
        for side in (1,-1):
            for k in (range(steps+1) if side==1 else range(steps-1,-1,-1)):
                t=sweep*k/steps
                points.append((cx+side*((r+offset)*cos(t)-c),y,base+(r+offset)*sin(t)))
        return points

    def strip(mat,a,b):
        for j in range(1,len(a)):
            g.face(mat,[a[j-1],b[j-1],b[j],a[j]])

    def lancet(x,y,z,h,w,slats=False):
        """Deep stone hood with bevelled arris around a tall recessed light."""
        rise=w*.90
        base=z+h-rise
        def band(d,dy):
            return [(x+w/2+d,y-dy,z)]+ribs(x,y-dy,base,rise,w/2,d,8)+[(x-w/2-d,y-dy,z)]
        fill=band(0,.012)
        for a,b in zip(fill,fill[1:]):
            g.face('black',[(x,y-.012,base),a,b])
        last=fill
        for m,d,dy in [('slate',.01,.096),('stone2',.055,.117),('limestone',.07,.095),('limestone',.10,.152),('stone3',.135,.143),('stone2',.147,0)]:
            edge=band(d,dy)
            strip(m,last,edge)
            last=edge
        slab('stone2',(x,y-.074,z-.064),(w+.45,.25,.134),.017)
        slab('stone3',(x,y-.089,z+.006),(w+.39,.284,.052),.012)
        if slats:
            n=max(3,int((h-.1)/.157))
            for i in range(n):
                v=(i+.5)*(h-.1)/n
                above=max(0,z+v-base)
                r=(.25*w*w+rise*rise)/w
                width=w+2*(sqrt(max(0,r*r-above*above))-r)
                if width>.09:
                    slab('bronze' if i%5==0 else 'iron',(x,y-.033,z+v),(width,.064,.072),.012)
            return
        if w > 1.2:
            # Rotate the nave glazing template from the side aisle to face south.
            class SouthLight:
                def face(self,material,points):
                    g.face(material,[(x-v,y-.016+u-1,z0) for u,v,z0 in points])
            tracery.lancet(SouthLight(),1.0,0.,z+.036,w-.048,h-.065)
            return
        # Split panes, small lead diamonds and a small pointed crown.
        sections=max(2,int((base-z)/.46))
        for k in range(sections):
            a=z+(base-z)*k/sections+.035
            b=z+(base-z)*(k+1)/sections-.017
            for sign in (-1,1):
                cx=x+sign*.239*w
                r=w*.192
                c=(a+b)*.5
                g.face(('cobalt','sapphire','glass','cobalt','glass')[rng.randrange(5)],
                       [(cx-r,y-.022,c),(cx,y-.022,a),(cx+r,y-.022,c),(cx,y-.022,b)])
                if k%3==1:
                    g.face('amber',[(cx-r*.24,y-.025,c),(cx,y-.025,c-.056),(cx+r*.24,y-.025,c),(cx,y-.025,c+.056)])
        slab('stone2',(x,y-.066,(base+z)/2),(.062,.11,base-z),.011)
        for side in (-1,1):
            a=ribs(x+side*w*.235,y-.055,base,.336*w,.235*w,0,5)
            for p,q in zip(a,a[1:]):
                rod('limestone',p,q,.028,6)
        for m,rad,dy in [('limestone',.196,.040),('cobalt',.165,.053),('amber',.065,.067)]:
            h1=base+rise*.492
            rod(m,(x,y-dy,h1),(x,y-dy-.018,h1),w*rad,18)

    def pinnacle(x,y,z,r,h):
        g.cyl('stone2',(x,y,z+.05*h),r*1.11,.10*h,8)
        g.cyl('limestone',(x,y,z+.264*h),.86*r,.34*h,8)
        g.cyl('stone3',(x,y,z+.449*h),1.05*r,.065*h,8)
        g.cyl('glass',(x,y,z+.721*h),1.12*r,.509*h,8,.023)
        g.ball('bronze',(x,y,z+h),(.039,.039,.076),8)

    def cross(x,y,z,h):
        r=h*.055
        slab('bronze',(x,y,z+.50*h),(r*1.8,1.7*r,h),.012)
        slab('bronze',(x,y,z+.69*h),(.616*h,1.70*r,r*1.65),.012)
        slab('gold',(x,y-r,z+.50*h),(.46*r,.38*r,.95*h))
        slab('gold',(x,y-r,z+.69*h),(.56*h,.38*r,.46*r))
        for u,v in [(0,1.),(.307,.69),(-.307,.69)]:
            g.ball('brass',(x+u*h,y,z+v*h),(r*1.19,r*1.03,r*1.19),8)

    def lamp(x):
        y,z=-1.51,2.8
        slab('iron',(x,-.823,z-.169),(.24,.122,.68),.02)
        rod('bronze',(x,-.826,z-.215),(x,y,z-.215),.041,8)
        rod('iron',(x,-.85,z-.468),(x,y,z-.215),.029,8)
        g.cyl('bronze',(x,y,z-.21),.175,.12,8,.208)
        g.cyl('dim',(x,y,z+.015),.153,.37,8,.185)
        g.cyl('bronze',(x,y,z+.256),.251,.132,8,.071)
        g.cyl('brass',(x,y,z+.326),.077,.042,8)
        g.ball('brass',(x,y,z+.404),(.042,.042,.083),8)
        for k in range(8):
            a=tau*k/8
            rod('iron',(x+.16*cos(a),y+.16*sin(a),z-.156),
                 (x+.197*cos(a),y+.197*sin(a),z+.205),.015,6)
        g.light('Porch sconce',(x,y-.27,z+.034),(1,.537,.232),56,.22,4.8)

    g.group('South porch')
    for side in [-1,1]:
        x0,x1=sorted([2.05*side,4.61*side])
        slab('stone2',(side*3.33,-.34,2.91),(2.56,.68,5.82))
        ashlar(x0,x1,-.686,.01,5.81,16,1.04)
        for height,w,d in [(.145,.28,.17),(.328,.119,.138),(.461,.132,.087)]:
            slab('stone2',(side*3.435,-.747,height),(2.29,d,w),.018)
        for x in [3.54,4.075]:
            slab('limestone',(x*side,-.76,2.83),(.45,.124,4.6),.024)
        lamp(3.62*side)
        for x,y,r in [(2.232,-.914,.115),(2.446,-1.139,.153),(2.717,-1.328,.148),(2.996,-1.465,.16)]:
            slab('stone2',(x*side,y*.5,1.661),(r*1.95,-y,3.322))
            g.cyl('stone3',(x*side,y,1.7),r,2.74,14)
            for h,r1,r2,d in [(.15,1.31,1.31,.30),(.343,1.31,1.13,.086),(.43,1.15,1.02,.088),
                              (.516,1.113,1.113,.051),(2.982,1.11,1.11,.061),(3.092,1.03,1.37,.164),
                              (3.212,1.41,1.41,.092),(3.296,1.38,1.51,.085)]:
                g.cyl('limestone' if h!=2.982 else 'bronze',(x*side,y,h),r*r1,d,12,r*r2)
    # Continuous intrados over the unobstructed span, then receding archivolts.
    inner=ribs(0,-.008,3.34,2.46,2.05)
    last=inner
    for d,depth,m in [(0,.838,'stone2'),(.088,.894,'stone3'),(.11,.826,'slate'),(.197,.929,'limestone'),
                      (.226,1.04,'ivory'),(.281,1.07,'stone3'),(.319,.956,'stone2'),(.364,1.174,'stone2'),
                      (.437,1.254,'stone3'),(.51,1.216,'limestone'),(.563,1.146,'slate'),(.618,1.361,'stone2'),
                      (.694,1.461,'limestone'),(.754,1.448,'stone3'),(.83,1.389,'limestone'),(.867,1.31,'slate'),
                      (.911,1.582,'limestone'),(1.014,1.632,'stone3'),(1.086,1.675,'limestone'),(1.119,.675,'stone2')]:
        edge=ribs(0,-depth,3.34,2.46,2.05,d)
        strip(m,last,edge)
        last=edge
    top=[(x,-.71,5.82) for x,y,z in inner]
    strip('stone2',[(x,-.712,z) for x,y,z in inner],top)
    for k in range(1,36,2):
        a,b=ribs(0,-1.331,3.34,2.46,2.05,.556)[k],ribs(0,-1.572,3.34,2.46,2.05,.903)[k]
        rod('slate',a,b,.015,5)
    for side in (-1,1):
        slab('ivory',(2.611*side,-1.182,3.315),(1.109,.961,.087),.016)
        slab('stone2',(2.662*side,-1.186,3.247),(1.147,.917,.086),.014)
    g.group('South wheel')
    slab('stone2',(0,-.341,10.31),(9,.68,9.0))
    ashlar(-4.5,4.5,-.687,5.82,14.808,24,1.15)
    tracery.rose(g,y=-.758,z=9.46,r=2.495)
    # A deep weathering hood over the cut glass.
    def ring(r,y):
        return [(r*cos(i*tau/80),y,9.46+r*sin(i*tau/80)) for i in range(81)]
    prev=ring(2.484,-.789)
    for r,depth,m in [(2.49,-.971,'slate'),(2.558,-1.033,'stone3'),(2.608,-1.017,'limestone'),
                      (2.646,-.958,'stone2'),(2.724,-1.032,'stone3'),(2.753,-1.047,'limestone'),(2.819,-.681,'stone2')]:
        edge=ring(r,depth)
        strip(m,prev,edge)
        prev=edge
    for s in (-1,1):
        lancet(3.507*s,-.731,6.89,4.656,1.038)
        for x in [3.03,3.995]:
            pinnacle(x*s,-.824,11.648,.124,.741)
    g.group('South gable')
    for z,d,w,h,m in [(12.346,.484,8.998,.124,'stone2'),(12.448,.608,8.997,.098,'stone3'),
                      (12.527,.674,8.99,.097,'limestone'),(13.985,.496,8.996,.11,'stone3'),
                      (14.12,.613,8.993,.162,'stone2'),(14.251,.759,8.993,.096,'limestone')]:
        slab(m,(0,-.695,z),(w,d,h),.024)
    for i in range(-5,6):
        x=.753*i
        lancet(x,-.742,12.728,1.062,.459,True)
    for side in (-1,1):
        a=(4.34*side,-.707,14.218)
        b=(0,-.707,16.702)
        c=(0,-.707,14.218)
        g.face('limestone',[a,b,c][::side])
        a2,b2,c2=[(x,.035,z) for x,y,z in [a,b,c]]
        g.face('stone2',[a2,b2,c2][::-side])
        g.face('slate',[a,a2,b2,b][::side])
        for material,dy,dz,r in [('slate',-.05,-.144,.06),('stone3',-.158,-.054,.103),
                                 ('limestone',-.178,.076,.09),('glass',.296,.06,.269)]:
            rod(material,(a[0],a[1]+dy,a[2]+dz),(0,b[1]+dy,b[2]+dz),r,8)
        for k in range(1,7):
            x=side*k*.584
            g.cyl('limestone',(x,-.736,16.855-abs(x)*.57),.082,.366,8,.051)
    g.cyl('limestone',(0,-.571,16.795),.329,.506,8,.188)
    cross(0,-.571,17,1.58)
    rod('stone3',(0,-.716,15.229),(0,-.856,15.229),.64,36)
    rod('slate',(0,-.86,15.229),(0,-.891,15.229),.541,36)
    for k in range(8):
        a=tau*k/8
        rod('brass',(0,-.902,15.229),(.488*cos(a),-.902,15.229+.488*sin(a)),.04,6)
    g.ball('brass',(0,-.902,15.229),(.141,.061,.141),10)

    for side in (-1,1):
        g.group('Western steeple' if side==-1 else 'Eastern steeple')
        x=side*6.097
        y=-1.237
        # The two towers stand clear of the aisle on the courtyard side.
        slab('stone2',(x,y,8.052),(3.329,2.482,16.104))
        ashlar(x-1.665,x+1.665,-2.484,.023,16.067,43,.888)
        for z,w,d,h,m in [
            (.153,3.671,2.856,.306,'stone2'),(.379,3.617,2.778,.146,'limestone'),
            (.529,3.482,2.667,.153,'stone3'),(.634,3.464,2.655,.065,'stone2'),
            (1.573,3.445,2.576,.100,'stone2'),(1.689,3.560,2.699,.139,'limestone'),
            (6.301,3.457,2.659,.105,'limestone'),(6.408,3.532,2.729,.114,'stone3'),
            (6.548,3.627,2.778,.165,'stone2'),(6.683,3.728,2.902,.112,'stone3'),
            (11.832,3.422,2.643,.202,'stone3'),(11.994,3.590,2.771,.122,'stone2'),
            (12.103,3.717,2.927,.1,'limestone'),(12.267,3.674,2.863,.214,'stone2'),
            (15.741,3.546,2.701,.123,'stone2'),(15.872,3.641,2.819,.155,'limestone'),
            (16.024,3.748,2.929,.157,'stone3'),(16.133,3.766,2.968,.079,'glass')]:
            slab(m,(x,min(y,-d*.5),z),(w,d,h),.018)
        # Three registers of openings. The highest carries paired louvres.
        lancet(x,-2.532,2.012,3.956,1.462)
        lancet(x,-2.532,7.044,4.18,1.527)
        for sign in [-1,1]:
            lancet(x+.508*sign,-2.533,12.665,2.758,.724,True)
            # Thin secondary shafts flank the doorway and support the stepped hoods.
            xx=x+1.407*sign
            for bottom,top,w,d in [(0.0,.688,.71,.594),(.688,6.67,.591,.548),
                                     (6.67,12.132,.489,.435),(12.132,16.059,.424,.329)]:
                slab('limestone',(xx,-2.473-d*.48,(bottom+top)*.5),(w,d,top-bottom),.027)
                slab('stone3',(xx,-2.463-d*.5,top-.094),(w+.106,d+.107,.19),.022)
                slab('stone2',(xx,-2.505-d*.5,top-.238),(w+.051,d+.024,.098),.014)
                if bottom<.6:
                    continue
                for offset in (-1,1):
                    shaft_x=xx+offset*(w*.5-.065)
                    g.cyl('stone3',(shaft_x,-2.451-d,(bottom+top)*.5),.064,top-bottom-.32,8)
                for height in (bottom+.27,(top+bottom)/2,top-.442):
                    slab('stone2',(xx,-2.505-d*.497,height),(w+.014,d+.086,.117),.015)
            for off in [-1,1]:
                yy=y+1.04*off
                slab('stone2',(xx,yy,16.254),(.672,.663,.228),.024)
                pinnacle(xx,yy,16.353,.276,2.362)
        # Stone corbels below the belfry cornice.
        for j in range(-4,5):
            slab('stone3',(x+j*.311,-2.621,15.567),(.151,.228,.212),.017)
            slab('limestone',(x+j*.311,-2.613,11.622),(.152,.198,.198),.014)
        # Octagonal drum, flaring skirt, weathered copper plates and standing seams.
        for z,depth,r1,r2,material in [(16.312,.289,1.448,1.357,'stone2'),
                (16.532,.156,1.384,1.423,'stone3'),(16.664,.119,1.323,1.323,'bronze'),
                (16.898,.363,1.507,1.124,'glass'),(17.142,.135,1.138,1.077,'iron')]:
            g.cyl(material,(x,y,z),r1,depth,8,r2)
        levels=[(17.192,1.093),(17.354,1.038),(18.212,.867),(19.087,.717),
                (20.020,.557),(20.955,.393),(21.803,.245),(22.655,.081),(23.012,.023)]
        for j,((lo,rl),(hi,rh)) in enumerate(zip(levels,levels[1:])):
            for k in range(8):
                a,b=tau*k/8,tau*(k+1)/8
                p=(x+rl*cos(a),y+rl*sin(a),lo)
                q=(x+rh*cos(a),y+rh*sin(a),hi)
                g.face('glass' if rng.random()>.24 else 'iron',
                       [p,(x+rl*cos(b),y+rl*sin(b),lo),(x+rh*cos(b),y+rh*sin(b),hi),q])
                rod('bronze',p,q,.024 if j<5 else .014,5)
            g.cyl('bronze' if j%2 else 'iron',(x,y,lo),rl+.023,.044,8,rl+.016)
        g.ball('brass',(x,y,23.03),(.096,.096,.125),10)
        cross(x,y,23.122,.749)
