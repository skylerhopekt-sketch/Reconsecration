"""Six chambers reached from the transverse galleries, in metric Blender space."""
from math import cos,sin,pi,tau
from random import Random
from galleries import Frame,casing,spall,broken_pane,batten,coffer,lozenge

# height, floor, lower panelling, rail, upper wall, accent glass
ROOMS = {
    'Archive':      (5.0,'oak','walnut','bronze','plaster','amber'),
    'Baptistry':    (6.5,'marble','marble','gold','ivory','sapphire'),
    'Vestry':       (5.0,'carpet','oak','brass','plaster','garnet'),
    'Music Room':   (5.0,'walnut','walnut','gold','plaster','amber'),
    'Laundry':      (5.0,'stone3','stone3','iron','stone3','glass'),
    'Bell Chamber': (7.5,'slate','stone2','bronze','limestone','ice'),
}


def window(f,name):
    h,_,m,trim,_,tint=ROOMS[name]
    height=h-2.1
    z=1.5+height/2
    f.box("slate",0,.031,z,2.315,.064,height+.143)
    f.box("cold",0,.065,z,2.104,.02,height)
    f.frame("limestone",0,.073,z,2.365,height+.27,.109,.11,.009)
    f.frame(m,0,.101,z,2.199,height+.11,.061,.084,.008)
    f.frame(trim,0,.125,z,2.088,height+.006,.028,.038)
    f.box("marble",0,.085,1.441,2.417,.254,.12,.013)
    rows=round(height/.456)
    pitch=height/rows
    for j in range(1,rows):
        f.box("iron",0,.094,1.5+j*pitch,2.062,.036,.022)
    for j in range(-2,3):
        f.box(trim,j*.346,.112,z,.032,.047,height)
    for i in range(6):
        u=.346*(i-2.5)
        for k in (0,rows-1):
            v=1.5+(k+.5)*pitch
            f.art(tint,.081,(u-.165,v),(u,v+.475*pitch),(u+.165,v),(u,v-.475*pitch))
    if name in ('Bell Chamber','Baptistry'):
        for k in (-1,1):
            for i in range(3):
                f.rod("gold",(0,.138,h-1.661),(k*(i+1)*.341,.138,h-.658),.013)
        f.rod("brass",(0,.078,h-1.667),(0,.162,h-1.667),.139,16)
    seed=sum(ord(c) for c in name)
    broken_pane(f,.44,.081,2.437,.974,1.777,seed)
    if name in ('Bell Chamber','Laundry','Archive'):
        batten(f,'oak',.198,(-1.22,2.457),(1.2,1.76),.162)
        batten(f,'walnut',.245,(-1.21,1.762),(1.23,3.266),.214)
    else:
        batten(f,'walnut',.195,(-1.196,1.78),(1.177,2.199),.116)
    f.light(name+' window',0,.562,z,(.376,.59,1),224 if h==5 else 371,.861,9.65)


def panel(f,name,lo,hi,glazed=False,rear=False,shared=False):
    h,_,mat,trim,wall,_=ROOMS[name]
    w=hi-lo
    x=(hi+lo)/2
    base = 3.8 if shared else 0.0
    f.box(wall,x,-.1,(base+h)/2,w,.2,h-base,block=True)
    f.box(mat,x,.022,.561,w,.049,1.118)
    for z,d,t,m in [
        (.073,.086,.146,'slate'),(.17,.074,.044,trim),
        (1.061,.073,.094,mat),(1.125,.093,.037,trim),
        (1.166,.087,.044,mat),(h-.318,.084,.089,trim),
        (h-.213,.135,.112,wall),(h-.076,.189,.151,mat)]:
        f.box(m,x,d/2,z,w,d,t)
    count=max(1,round(w/1.5))
    for i in range(count):
        v=lo+(i+.5)*w/count
        if name=='Laundry':
            f.box('slate',v,.048,.592,.017,.01,.811)
        else:
            f.frame(trim,v,.05,.604,w/count-.127,.701,.019,.018)
            f.frame(mat,v,.062,.604,w/count-.19,.646,.039,.024)
    if name=='Laundry':
        for j in range(3):
            f.box('slate',x,.05,.39+j*.216,w,.015,.01)
    if glazed:
        window(f,name)
    units=max(1,round(w/3))
    for i in range(units):
        u=lo+(i+.5)*w/units
        if glazed and i==units//2: continue
        if rear and i==units//2: continue
        if name in ('Bell Chamber','Laundry'):
            for k in range(2,int(h)):
                f.box('stone2',u,.013,k,w/units,.036,.021)
        else:
            f.frame('ivory',u,.015,(h+.827)*.5,w/units-.441,h-1.818,.052,.034)
            f.frame(trim,u,.02,(h+.827)*.5,w/units-.588,h-1.962,.013,.027)
        if w>3 and i==0:
            spall(f,u+.324,h-.396,1.776,int(47*f.x+151*f.y))
    if not rear and units>1:
        for i in range(1,units):
            u=lo+i*w/units
            f.box(mat,u,.046,h/2,.156,.09,h-.454,.01)
            f.box(trim,u,.095,h/2,.018,.018,h-.64)


def portal(f,name,lo,hi,hall=False):
    h,_,m,trim,wall,_=ROOMS[name]
    panel(f,name,lo,-1.3,shared=hall)
    panel(f,name,1.3,hi,shared=hall)
    # The adjacent gallery already carries the first 3.8 m of this partition.
    bottom=3.8 if hall else 3.25
    f.box(wall,0,-.1,(bottom+h)/2,2.6,.2,h-bottom,block=True)
    for sign in (-1,1):
        f.box(m,1.321*sign,-.1,1.626,.048,.201,3.252)
    f.box(m,0,-.1,3.273,2.6,.2,.046)
    f.box(trim,0,.042,h-.318,2.6,.084,.089)
    f.box(m,0,.0945,h-.076,2.6,.189,.151)
    f.box(wall,0,.0675,h-.213,2.6,.135,.112)
    casing(f,9)
    if hall or f.fx<0:
        depth=.2 if hall else .4
        f.box('marble',0,-depth*.5,-.048,2.6,depth+.092,.117,.007)
        for k in (-1,1):
            f.box(trim,0,-depth*.5+k*depth*.417,.011,2.6,.016,.006)


def flooring(f,name):
    h,mat,panel,trim,_,_=ROOMS[name]
    f.box('ash',0,0,-.105,9,9,.163)
    rng=Random(int(f.x*100+f.y*11))
    if mat in ('oak','walnut'):
        for j in range(36):
            start=-4.5
            while start<4.499:
                end=min(4.5,start+rng.uniform(1.054,2.787))
                if end>4.184:end=4.5
                f.box(mat if rng.randrange(12) else 'leak',(end+start)/2,(j-17.5)*.25,-.022,
                      end-start-.004,.245,.044,.003)
                start=end
    elif mat=='carpet':
        f.box('carpet',0,0,-.025,9,9,.05)
    else:
        n=15 if name=='Laundry' else 12
        tile=9/n
        for j in range(n):
            for k in range(n):
                m=mat
                if name=='Baptistry' and (j+k)%2:m='limestone'
                elif rng.randrange(13)==0:m='stone2'
                f.box(m,(k-(n-1)/2)*tile,(j-(n-1)/2)*tile,-.024,
                      tile-.006,tile-.006,.048,.003)
    for i,b in [(4.11,.067),(4.02,.019)]:
        for k in (-1,1):
            f.box(trim,0,k*i,.001,2*i+b,b,.003)
            f.box(trim,k*i,0,.001,b,2*i-b,.003)


def vault(f,name):
    h,mat,lower,metal,plaster,_=ROOMS[name]
    f.box(plaster,0,0,h+.105,9,9,.21)
    if name in ('Music Room','Baptistry','Vestry'):
        for i in (-1,0,1):
            for j in (-1,0,1):
                coffer(f,i*2.847,j*2.847,h,2.742,2.742)
    else:
        for i in range(-2,3):
            f.box('iron' if name=='Laundry' else 'walnut',i*1.751,0,h-.127,.186,9,.25,.012)
            for k in (-1,1):
                f.box(metal,i*1.751,k*4.19,h-.172,.241,.416,.32,.009)
        if name=='Laundry':
            for i in (-1,1):
                f.rod('rust',(-4.5,3.713+i*.169,h-.368),(4.5,3.713+i*.169,h-.368),.067)
    for sign in (-1,1):
        x,y=sign*2.313,0
        z=h-.998
        f.cyl(metal,x,y,h-.1,.143,.187,12,.194)
        f.cyl('iron',x,y,h-.417,.018,.641)
        f.cyl(metal,x,y,z+.173,.236,.174,16,.071)
        f.cyl('dim' if sign==1 or name in ('Music Room','Baptistry') else 'crystal',
              x,y,z,.168,.212,16,.216)
        f.cyl(metal,x,y,z-.125,.099,.052,16,.184)
        for k in range(6):
            a=tau*k/6
            f.rod(metal,(x+.173*cos(a),y+.173*sin(a),z-.107),
                  (x+.234*cos(a),y+.234*sin(a),z+.109),.011)
        if sign==1 or name in ('Music Room','Baptistry'):
            f.light(name+' pendant '+str(sign),x,y,z-.291,
                    (1,.594,.274) if name!='Laundry' else (.748,.835,.898),
                    94 if h==5 else 207,.362,9.52)


def room(g,side,name,x,y,kind):
    f=Frame(g,side,x,y)
    f.group(name+' masonry')
    flooring(f,name)
    # The original nave and gallery slab already spans y=12.95..22.05.
    if kind=='north':
        f.g.collision((side*x,25.25,-.25),(9,6.4,.5))
        portal(Frame(g,side,x,19.45,(0,1)),name,-4.5,4.5,True)
        panel(Frame(g,side,x,28.45,(0,-1)),name,-4.5,4.5,rear=True)
        panel(Frame(g,side,9.5,y,(1,0)),name,-4.5,4.5)
        panel(Frame(g,side,18.5,y,(-1,0)),name,-4.5,4.5,True)
    elif kind=='south':
        f.g.collision((side*x,9.75,-.25),(9,6.4,.5))
        portal(Frame(g,side,x,15.55,(0,-1)),name,-4.5,4.5,True)
        panel(Frame(g,side,x,6.55,(0,1)),name,-4.5,4.5,rear=True)
        panel(Frame(g,side,9.5,y,(1,0)),name,-4.5,4.5,True)
        portal(Frame(g,side,18.5,9.2,(-1,0)),name,-2.65,6.35)
        f.g.collision((side*18.7,9.2,-.25),(.4,2.6,.5))
    else:
        f.g.collision((side*x,y,-.25),(9,9,.5))
        portal(Frame(g,side,18.9,9.2,(1,0)),name,-3.3,5.7)
        panel(Frame(g,side,x,3.5,(0,1)),name,-4.5,4.5,True)
        panel(Frame(g,side,x,12.5,(0,-1)),name,-4.5,4.5)
        panel(Frame(g,side,27.9,y,(-1,0)),name,-4.5,4.5,rear=True)
    vault(f,name)


def build(g):
    for side in (-1,1):
        room(g,side,'Archive' if side<0 else 'Baptistry',14,23.95,'north')
        room(g,side,'Vestry' if side<0 else 'Music Room',14,11.05,'south')
        room(g,side,'Laundry' if side<0 else 'Bell Chamber',23.4,8,'outer')
