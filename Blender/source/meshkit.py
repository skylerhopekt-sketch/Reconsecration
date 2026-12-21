"""Small metric modelling vocabulary. Cartesian metres, Z up, north along +Y."""
import math
from math import sin,cos,tau,pi,sqrt
class Geometry:
    def __init__(self,emit):
        self.emit=emit
        self.data={'boxes':[],'lights':[]}
        self.name='Masonry'
        self.v=[]; self.f=[]; self.m=[]; self.idx={}
    def group(self,name):
        if self.f: self.emit(self.name,self.v,self.f,self.m)
        self.v=[]; self.f=[]; self.m=[]; self.idx={}; self.name=name
    def face(self,mat,points):
        face=[]
        for p in points:
            p=tuple(p)
            i=self.idx.get(p)
            if i is None:
                i=len(self.v)
                self.idx[p]=i
                self.v.append(p)
            if i not in face:face.append(i)
        if len(face)>=3:
            self.f.append(face); self.m.append(mat)
    def collision(self,pos,size):
        self.data['boxes'].append([pos,size])
    def light(self,name,pos,color,watts,radius,range):
        self.data['lights'].append([name,pos,color,watts,radius,range])
    def box(self,mat,pos,size,bevel=0,rot=0):
        x,y,z=pos
        a,b,c=[abs(v)*.5 for v in size]
        u=cos(rot); v=sin(rot)
        d=min(bevel,min(a,b,c)*.91)
        def P(i,j,k):
            return (x+u*i-v*j,y+v*i+u*j,z+k)
        if d<=.00001:
            ring=[(-a,-b),(a,-b),(a,b),(-a,b)]
            lo=[P(i,j,-c) for i,j in ring]; hi=[P(i,j,c) for i,j in ring]
            self.face(mat,lo[::-1]); self.face(mat,hi)
            self.bridge(mat,lo,hi)
        else:
            q=[(-1,-1),(1,-1),(1,1),(-1,1)]
            ring=[(-a,-b+d),(-a+d,-b),(a-d,-b),(a,-b+d),(a,b-d),(a-d,b),(-a+d,b),(-a,b-d)]
            levels=[]
            for s in [-1,1]:
                mid=[P(i,j,s*(c-d)) for i,j in ring]; levels.append(mid)
                top=[P(i*(a-d),j*(b-d),s*c) for i,j in q]
                self.face(mat,top[::s])
                for i in range(4):
                    self.face(mat,[mid[2*i],mid[2*i+1],top[i]][::s])
                    self.face(mat,[mid[2*i-1],mid[2*i],top[i],top[i-1]][::s])
            self.bridge(mat,*levels)
    def bridge(self,mat,a,b):
        for i in range(len(a)):
            self.face(mat,[a[i-1],a[i],b[i],b[i-1]])
    def cyl(self,mat,pos,radius,depth,n=16,r2=None):
        x,y,z=pos
        if r2 is None: r2=radius
        ring=[(cos(i*tau/n),sin(i*tau/n)) for i in range(n)]
        a=[(x+radius*i,y+radius*j,z-depth/2) for i,j in ring]
        b=[(x+r2*i,y+r2*j,z+depth/2) for i,j in ring]
        self.face(mat,a[::-1]); self.face(mat,b)
        self.bridge(mat,a,b)
    def rod(self,mat,a,b,radius,n=10):
        x,y,z=[q-p for p,q in zip(a,b)]
        l=sqrt(x*x+y*y+z*z)
        if l<1e-7:return
        x/=l;y/=l;z/=l
        h=sqrt(x*x+y*y)
        i,j=(-y/h,x/h) if h>1e-7 else (1,0)
        p,q,r=-z*j,z*i,x*j-y*i
        uv=[(radius*cos(tau*t/n),radius*sin(tau*t/n)) for t in range(n)]
        def ring(ax,ay,az):return [(ax+u*i+v*p,ay+u*j+v*q,az+v*r) for u,v in uv]
        low,high=ring(*a),ring(*b)
        self.face(mat,low[::-1]); self.face(mat,high); self.bridge(mat,low,high)
    def ball(self,mat,pos,radii,n=12):
        x,y,z=pos
        a,b,c=radii
        lat=max(3,n//2)
        prev=None
        for t in range(lat+1):
            phi=t*pi/lat-pi/2
            r=cos(phi) if 0<t<lat else 0.
            row=[(x+a*r*cos(u*tau/n),y+b*r*sin(u*tau/n),z+c*sin(phi)) for u in range(n)]
            if prev:self.bridge(mat,prev,row)
            prev=row
    def torus(self,mat,pos,major_radius,minor_radius,n=36):
        x,y,z=pos
        rings=[]
        for k in range(6):
            r=major_radius+minor_radius*cos(k*tau/6)
            rings.append([(x+r*cos(tau*i/n),y+r*sin(tau*i/n),z+minor_radius*sin(k*tau/6)) for i in range(n)])
        for i in range(6):self.bridge(mat,rings[i-1],rings[i])
