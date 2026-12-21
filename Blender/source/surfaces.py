"""Generate seamless tileable material maps. Requires numpy, scipy, Pillow."""
import numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter
from PIL import Image
from pathlib import Path
from materials import materials
from functools import lru_cache
N=1024
y,x=np.mgrid[:N,:N]/N
rng=np.random.default_rng(1984)
def noise(m,n=0):
    n=n or m
    a=rng.normal(size=(n,m))
    return map_coordinates(a,(y*n,x*m),mode='grid-wrap',order=3)
def fractal(amplitudes):
    return sum(noise(2**i)*a for i,a in enumerate(amplitudes,1) if a)
@lru_cache(None)
def surface(k):
    if k=='wood':
        warp=noise(4,3)*.17+noise(8,4)*.06+noise(32,9)*.018
        t=y*74+warp*10
        s=.87+.09*np.sin(t*6.28)+.14*noise(7,50)+.06*noise(19,199)+.065*noise(110,466)+.055*noise(500)+.08*noise(9)
        return s*.91+.07, s*.48
    if k=='cloth':
        weave=.06*np.cos(2*np.pi*235*x)*np.sin(2*np.pi*126*y)
        a=.9+weave+noise(480)*.117+noise(9)*.08+noise(38)*.053
        return a, a*.29
    a=fractal([.048,.044,.04,.038,.038,.045,.046,.053,.058])
    s=.91+a
    if k=='stone':
        s-=np.maximum(0,-a-.13)*.72
        s-=np.minimum(.18,np.exp(-np.abs(noise(5)+a)*74))
        return s,s*.75
    if k=='marble':
        vein=np.exp(-np.abs(noise(4)+noise(13)*.21+a*.62)*25)
        s=.94+a*.52-.36*vein
        return s,s*.28
    if k=='plaster':
        damp=fractal([.12,.08,.06,.04,.03,.03,.03,.02])+noise(55,7)*.04
        s=.93+a*.77-np.clip((damp-.04)*2.7,0,.6)-np.clip((a-.23)*2,0,.18)
        return s,s*.85
    if k=='metal':
        s=.91+a*.75+noise(261,8)*.05
        return s,s*.33
    if k=='pane':
        s=.88+a*.94-.32*np.exp(-np.abs(noise(16)+noise(55)*.3)*22)
        return s,s*.59
folder=Path(__file__).resolve().parent/'maps'
folder.mkdir(exist_ok=True)
if __name__=='__main__':
    done=set()
    for mat,(c,rough,metal,k,l,*_) in materials.items():
        if not k:continue
        s,h=surface(k)
        b=np.array(list(bytes.fromhex(c)))
        rgb=s[:,:,None]*b
        Image.fromarray(np.clip(rgb,0,255).astype('uint8')).save(folder/(mat+'.jpg'),quality=91)
        if k not in done:
            # Height slopes in tangent space, positive image rows correspond to -V.
            dx=(np.roll(h,1,1)-np.roll(h,-1,1))*.59
            dy=(np.roll(h,-1,0)-np.roll(h,1,0))*.59
            n=np.stack((dx,dy,np.ones_like(dx)),2)
            n/=np.linalg.norm(n,axis=2,keepdims=True)
            Image.fromarray((n*127+128).astype('uint8')).save(folder/(k+'_n.png'))
            done.add(k)
