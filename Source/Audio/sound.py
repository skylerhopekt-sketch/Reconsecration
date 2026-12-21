"""Build the original Reconsecration sound library. Python 3, NumPy and SciPy.

A tiny room acoustics model shares its early reflections and spectral decay
between cues. All material is generated locally from seeded oscillators, noise
and impulses. Run with python3 sound.py. Outputs go to ../game/audio/.
"""
from pathlib import Path
import struct
import numpy as np
from scipy import signal
from scipy.ndimage import gaussian_filter1d

OUT = Path(__file__).resolve().parent.parent / 'game' / 'audio'
S = 32000
T = 2*np.pi
R = np.random.default_rng(933109)
rand = R.uniform


def ramp(x, t0, dur):
    return np.sin(np.pi / 2 * np.clip((x-t0) / dur, 0, 1)) ** 2


def unit(x):
    return x / max(1e-10, np.sqrt(np.mean(x*x)))


def filt(x, lo, hi, sr=S, order=2):
    return signal.sosfilt(signal.butter(order, (lo, hi), 'bandpass', output='sos', fs=sr), x)


def air(t, lo, hi):
    return unit(filt(R.normal(size=len(t)), lo, hi))


def time(d, sr=S):
    return np.arange(round(sr*d)) / sr


def excite(x, delay, v):
    n = int(delay*S)
    size = min(len(x)-n, len(v))
    if size > 0:
        x[n:n+size] += v[:size]


def pulse(t, f, decay, attack=.0006, drop=0., fall=.016, phase=0.):
    # Short downward pitch transient from the flex of a struck object
    cycles = (f*t + drop*fall*(1-np.exp(-t/fall)))
    return np.sin(T*cycles + phase)*ramp(t, 0, attack)*np.exp(-t / decay)


def burst(t, lo, hi, decay, attack=.001):
    return air(t, lo, hi)*ramp(t, 0, attack)*np.exp(-t / decay)


def period(s, dur=48, sr=24000):
    # Random low-frequency control with periodic boundary conditions
    keys = int(round(dur/s))
    points = R.normal(size=keys)
    return unit(signal.resample(points - points.mean(), int(sr*dur)))


def room_ir(size):
    """Mirrored early returns and diffuse, frequency-dependent late decay."""
    large = size == 'nave'
    t = time(4.6 if large else 1.25)
    channels = []
    echo = [.025, .041, .054, .069, .088, .096, .113, .132, .169, .241]
    if not large:
        echo = [dt*.42 for dt in echo]
    # The late field becomes progressively less correlated at high frequency.
    low = air(t, 53, 220)
    for side in (0,1):
        x = np.zeros_like(t)
        for i, a in enumerate(echo):
            x[int(S*(a+rand(0,.0025)))] += (.67**(i/3))*(1 if i%3 else -1)
        x = unit(filt(x, 40, 5600))*.17
        for lo, hi, scale, rt in [(65,215,.57,4.9), (210,960,.85,4.2),
                                  (930,3650,.77,3.4), (3300,8100,.26,1.82)]:
            noise = air(t,lo,hi)
            if lo == 65:
                noise = .8*noise+.6*low
            start = .046 if large else .018
            x += noise*scale*ramp(t,start,start*1.1)*np.exp(-6.91*np.maximum(0,t-start)/(rt*(1 if large else .28)))
        channels.append(x / np.sqrt((x*x).sum()))
    return channels


def space(x, wet=.5, place='nave', direct=1., pan=0.):
    tail = np.column_stack([signal.oaconvolve(x, ir)[:len(x)] for ir in ROOMS[place]])
    dry = np.column_stack([x * (1-pan),x * (1+pan)])
    return direct*dry + wet*unit(tail)*np.sqrt(np.mean(x*x))


def finish(name, samples, peak, *, sr=S, loop=False, squeeze=0.):
    y = np.asarray(samples)
    if not loop:
        y = signal.sosfilt(signal.butter(2, 32, 'highpass',output='sos',fs=sr),y,axis=0)
        fade = ramp(np.arange(len(y)),0,sr*.004)*ramp(np.arange(len(y))[::-1],0,sr*.095)
        y = y * (fade[:,None] if y.ndim == 2 else fade)
    y /= np.max(np.abs(y))
    if squeeze:
        y = np.tanh(y * squeeze)/np.tanh(squeeze)
    y *= 10**(peak/20)
    ch = 1 if y.ndim == 1 else y.shape[1]
    data = (np.rint(y*32765 + R.random(y.shape)-R.random(y.shape))).astype('<i2')
    def block(kind, payload):
        return kind + struct.pack('<I',len(payload)) + payload
    body = b'WAVE'+block(b'fmt ', struct.pack('<HHIIHH',1,ch,sr,2*sr*ch,2*ch,16))
    if loop:
        # WAVE sampler loop end index is inclusive.
        body += block(b'smpl',struct.pack('<15I',0,0,round(1e9/sr),60,0,0,0,1,0,0,0,0,len(y)-1,0,0))
    (OUT / (name+'.wav')).write_bytes(block(b'RIFF', body+block(b'data',data.tobytes())))
    rms = 20*np.log10(np.sqrt(np.mean(y*y)))
    loud = 20*np.log10(np.max(np.sqrt(np.mean(y[:int(len(y)//(sr//10))*(sr//10)].reshape(-1,sr//10*ch)**2,axis=1))))
    print(f'{name:10} {len(y)/sr:5.2f}s  peak {peak:5.1f}  rms {rms:5.1f}  loudest 100ms {loud:5.1f} dB')


def atmosphere():
    sr = 24000
    t = time(48,sr)
    freq = np.fft.rfftfreq(len(t),1/sr)
    def wind(lo,hi):
        spectrum = 1 / np.sqrt(1+(lo/np.maximum(.01,freq))**6) / np.sqrt(1+(freq/hi)**8)
        spectrum[0] = 0
        return unit(np.fft.irfft(spectrum * (R.normal(size=len(freq))+1j*R.normal(size=len(freq)))))
    def arc(center,width):
        return np.exp(-.5*((t-center)/width)**2)
    tide = np.clip(period(3.6),-1.7,1.7)
    # Air moving through two disused ranks and past the upper glazing.
    base = wind(35,82) * (.63 + .10*tide)
    base += (.36+.09*period(2.8))*wind(86,181)
    base += (.17+.04*tide)*wind(190,510)
    base += (.03+.006*period(.9))*wind(450,2400)
    stereo = np.column_stack([base.copy(),base.copy()])
    for c in [0,1]:
        stereo[:,c] += (.22+.052*period(2.4))*wind(98,316)
        stereo[:,c] += (.065+.016*period(1.3))*wind(460,1500)
        stereo[:,c] += .014*wind(1100,7500)
        stereo[:,c] += .023*wind(3800,8100)*(.05+arc(12,4)+.65*arc(33,2.8))
    for f,amp,bloom in [(49,.48,1), (49.19,.16,1), (73.29,.29,1), (97.92,.21,1),
                         (145.78,.11,.7+arc(19,3)), (153.64,.14,arc(29,4)),
                         (195.88,.08,.9+arc(10,2)), (288.9,.07,arc(14,3)+arc(34,3)),
                         (293.88,.13,arc(31,2)+.35*arc(11,2)), (435.2,.07,arc(11,2)),
                         (588.1,.04,arc(12,1.6)), (616.2,.04,arc(32,2.3))]:
        a = T*np.round(48*f)/48*t + rand(0,T) + period(2.6)*f/280
        strength = amp*np.maximum(.03,.80+.22*period(2.3))*bloom
        stereo[:,0] += strength*np.sin(a)
        stereo[:,1] += strength*np.sin(a+rand(-1,1)*min(f/180,1))
    # Events occur at irregular intervals deep in the building.
    for start, scale, tone in [(6.4,.27,122),(7.31,.11,122),(22.61,.45,74),
                                (23.04,.16,74),(38.7,.18,285),(41.91,.29,198)]:
        u=time(4.)
        dry = sum(pulse(u,tone*k,rand(.08,.16),.004,drop=8) / k for k in [1,1.53,3.05,4.70])
        dry += burst(u,180,720,.026,.003)*.54
        s = space(dry,wet=1.,direct=.13,pan=rand(-.42,.42))
        s = signal.resample_poly(s,3,4,axis=0)
        stereo[int(sr*start):int(sr*start)+len(s)] += scale*s*4.7
    # A very slow bend of a distant metallic hinge.
    u=time(5.)
    p = T*np.cumsum(115+9*np.sin(3*u)+22*u+2*np.sin(21*u)+.8*air(u,2,15))/S
    g = sum(np.sin(h*p+rand(0,T))/h for h in [1,2.02,3.11,4.04,6.3])
    s = space(g*ramp(u,.1,.84)*(1-ramp(u,.84,1.76)),wet=1,direct=.07)
    s = signal.resample_poly(s,3,4,axis=0)
    stereo[27*sr:32*sr] += .83*s
    finish('room',stereo,-17,sr=sr,loop=True)


def step(i, carpet):
    t=time(1.75 if not carpet else 1.13)
    u=time(.64)
    x = np.zeros_like(t)
    heel = rand(.041,.053)
    toe = heel + rand(.085,.145)
    tune = rand(.94,1.11)
    for j,start in enumerate([heel,toe]):
        mass = (1. if j == 0 else rand(.51,.72))
        k = tune*(1 if j==0 else 1.25)
        contact = pulse(u, 93*k, .033 if carpet else .052, .0035, drop=76, fall=.013)
        contact += .31*pulse(u, 152*k, .026,.0023,drop=160,fall=.009)
        contact += .26*burst(u, 55, 244,.039,.002)
        contact += (.14 if carpet else .38)*burst(u, 210, 590,.021,.0018)
        if not carpet:
            for ff, level in [(277,.25),(510,.135),(725,.08),(1473,.045)]:
                contact += level*pulse(u,ff*tune,rand(.024,.046),.0005)
            contact += burst(u,750,4150,.007,.0005)*.24
            contact += burst(u,1820,7100,.014,.003)*.08
        else:
            contact += burst(u,500,1900,.034,.005)*.055
            contact += burst(u,1790,4900,.021,.004)*.032
        excite(x,start,mass*contact)
    # Moving fabric and the small delayed granular contacts of the sole.
    x += (.052 if carpet else .035)*air(t,800,2900)*np.exp(-.5*((t-toe-.009)/.068)**2)*ramp(t,0,.065)
    x += .025*air(t,2300,7000)*np.exp(-.5*((t-.06)/.033)**2)
    for _ in range(24):
        dt = max(.012, R.normal(toe+.02,.041))
        excite(x,dt,rand(.01,.053)*burst(u[:1400],560,2800 if carpet else 5700,.0035,.0003))
    if carpet:
        x = filt(x,48,3580)
    y = space(x,wet=.19 if carpet else .59,place='room' if carpet else 'nave').mean(axis=1)
    finish(('carpet' if carpet else 'stone')+str(i),y,(-15 if carpet else -11)+rand(-.8,.4),squeeze=1.36)


def flame():
    u=time(.62)
    t=time(1.5)
    x = np.zeros_like(t)
    for a,vol,k in [(.04,.53,1.22),(.111,1,.92),(.132,.30,1.45)]:
        click = burst(u,870,7560,.003,.00023)*.55
        for f,v in [(540,.58),(1263,.34),(2610,.16),(3777,.09)]:
            click += v*pulse(u,f*k,rand(.006,.024),.00026,drop=65)
        excite(x,a,vol*click)
    excite(x,.051,burst(u,1400,6500,.049,.02)*.083)
    roar = .30*air(t,114,410)+.096*air(t,460,930)+.058*air(t,1600,5780)
    x += roar*ramp(t,.12,.07)*np.exp(-np.maximum(0,t-.19)/.135)
    for _ in range(29):
        dt=rand(.23,1.21)
        excite(x,dt,rand(.018,.105)*burst(u[:1100],1150,8300,.002,.00018)*(1.26-dt))
    finish('ignite',space(x,.27),-9,squeeze=1.9)


def bell():
    t=time(10.)
    x = np.zeros_like(t)
    # Hum, prime, minor third, quint, nominal and non-harmonic bronze partials.
    for p,amp,decay in [(.499,.57,3.4), (1.,.8,2.87),(1.197,1,2.04),(1.502,.37,1.64),
                        (2.,.89,1.95),(2.63,.32,1.3),(3.01,.26,.81),(3.57,.27,.65),
                        (4.08,.16,.54),(4.92,.18,.37),(5.71,.16,.31),(6.48,.18,.17),
                        (7.57,.12,.18),(8.74,.1,.16),(10.91,.08,.133),(13.48,.07,.11)]:
        f = 146.83 * p
        phase=rand(0,T)
        x += amp*pulse(t,f,decay,.016,drop=.0011*f,fall=.14,phase=phase)
        x += .47*amp*pulse(t,f*(1+rand(.0008,.0037)),decay*.95,.029,phase=phase+rand(-.73,.73))
    x += .85*burst(t,74,490,.067,.009) + .38*burst(t,540,2500,.036,.005)
    x += 1.15*pulse(t,106,.11,.005,drop=68,fall=.038)
    finish('bell',space(x,.81,direct=.96),-6,squeeze=1.62)


def hinge():
    t = time(4.)
    u = time(2.)
    x = np.zeros_like(t)
    phase = T*np.cumsum(198-77*u+2*np.sin(32*u)+5*air(u,2,12))/S
    creak = (np.sin(phase)+.44*np.sin(2.04*phase)+.25*np.sin(3.05*phase)+.18*air(u,390,1980))
    excite(x,.02,.087*creak*ramp(u,0,.185)*(1-ramp(u,.192,.133)))
    impact = .315
    for dt,vol,drop in [(0,1.,34),(.022,.47,53),(.091,.29,18),(.18,.09,8)]:
        thump = 1.1*pulse(u,59,.163,.004,drop=drop,fall=.019)
        thump += .68*pulse(u,92,.126,.002,drop=drop/3,fall=.024)
        thump += .46*pulse(u,127,.076,.002)
        thump += .6*burst(u,84,225,.10,.003)+.65*burst(u,226,710,.031,.0014)
        thump += .33*burst(u,710,3100,.017,.0009)
        excite(x,impact+dt,vol*thump)
    for dt,vol in [(.015,.52),(.05,.77),(.119,.39),(.159,.25),(.223,.18),(.26,.113)]:
        catch = burst(u,1500,5200,.006,.0002)*.62
        for freq,amp in [(438,.63),(823,.41),(1560,.30),(3030,.19)]:
            catch += amp*pulse(u,freq*rand(.99,1.01),rand(.022,.062),.00053)
        excite(x,impact+dt,vol*catch)
    finish('door',space(x,.85),-5,squeeze=1.52)


def timber():
    # Creak of an old timber under load, punctuated by small settling cracks.
    x = np.zeros_like(time(5.))
    u = time(.68)
    def stress(t0, span, pitch, vol):
        t = time(span)
        env = ramp(t,0,span*.3)*(1-ramp(t,.63*span,span*.37))
        speed = (12+47*env)*np.maximum(.12,1+.34*air(t,3,16))
        impacts = np.diff(np.floor(np.cumsum(speed/S)),prepend=0)
        impacts *= env*R.uniform(.45,1.26,len(t))
        mode = sum(pulse(u,h*pitch,d,.0007,drop=rand(6,26)) * v for h,d,v in [
            (1,.043,.88),(1.61,.028,.41),(2.8,.019,.34),(5.22,.014,.18)])
        mode += .16*burst(u,160,1250,.016,.001)
        rub = signal.oaconvolve(mode,impacts)
        excite(x,t0,vol*rub)
        excite(x,t0,(air(t,190,650)*.18+air(t,790,1920)*.069)*env*vol)
    stress(.06,.63,126,.49)
    stress(.48,.44,117,.23)
    stress(1.10,1.13,103,1.)
    stress(2.14,.61,129,.51)
    for t0,amp in [(.32,.46),(.47,.19),(1.67,.67),(1.698,.29),(2.34,1.34),(2.373,.48),(2.66,.45),(3.19,.29)]:
        crack = pulse(u,78,.117,.002,drop=110) + .56*burst(u,146,840,.047)
        crack += .47*burst(u,926,3500,.009) + .59*pulse(u,265,.052,.001)
        excite(x,t0,crack*amp)
    finish('creak',space(x,1.,direct=.54,pan=-.34),-12,squeeze=1.51)


def collect(i):
    # Dry paper and litter being gathered in one hand, then lifted.
    t = time(.82)
    x = np.zeros_like(t)
    k = rand(.86,1.09)
    # Drag over the floor, with a muted contact as the hand closes.
    move = .21*air(t,245,590) + .33*air(t,830,1990)+.28*air(t,2850,5700)
    x += move*ramp(t,0,.076)*(1-ramp(t,.14,.18))*(.87+.20*air(t,11,47))
    x += .54*burst(t,118,430,.080,.015)+.31*pulse(t,144,.069,.02,drop=30)
    # Each crease snaps independently. The variable strength and clustered
    # timing give brittle paper its distinct texture.
    u = time(.073)
    for center,spread,count,vol in [(rand(.066,.105),.026,49,.61),(rand(.184,.231),.042,87,1.),
                                   (rand(.305,.39),.051,71,.86), (rand(.467,.525),.029,28,.4)]:
        for _ in range(count):
            dt=max(.009,R.normal(center,spread))
            size=rand(.70,1.44)*k
            env=rand(.0012,.0061)/size
            click = burst(u,1430*size,4350*size,env,.00016)*.61
            click += burst(u,4190,10400,env*.6,.00013)*.46
            click += burst(u,450*size,1200*size,env*1.84,.00034)*.57
            click += pulse(u,rand(574,1910)*size,env*1.3,.0002,drop=440)*.42
            excite(x,dt,click*vol*(.16+.89*rand()**3))
    # Remaining cloth and paper briefly clear the ground.
    lift = .42*air(t,203,610)+.28*air(t,606,1410)+.22*air(t,2490,5500)
    x += lift*ramp(t,.24,.112)*(1-ramp(t,.37,.236))
    finish('scrub'+str(i),space(x,.19,place='room').mean(axis=1),-11,squeeze=1.44)


def coins():
    t = time(1.45)
    u = time(.76)
    x = np.zeros_like(t)
    # Modal vibration of small bronze-gold disks. Each strikes metal, tips
    # onto the rim, then comes to rest on wood.
    for delay,f,amp in [(.023,1568,.90),(.104,1976,.85),(.19,2349,1.)]:
        for dt,vol in [(0,1.),(rand(.046,.061),.48),(rand(.086,.108),.23),(rand(.116,.138),.11)]:
            body = burst(u,620,5600,.006,.00026)*.68+burst(u,2700,10400,.0034,.00016)*.55
            body += .52*pulse(u,435,.014,.001,drop=280)+.48*burst(u,234,790,.015,.00063)
            for ratio,gain,decay in [(1,1,.113),(1.011,.42,.087),(1.742,.55,.061),(2.347,.4,.036),
                                    (3.54,.19,.032),(4.1,.10,.017)]:
                body += gain*pulse(u,f*ratio*rand(.998,1.002),decay*vol,.00038,phase=rand(0,T))
            excite(x,delay+dt,body*amp*vol)
    finish('sell',space(x,.34,place='room'),-11,squeeze=1.48)


def gravel(i):
    """A sole compresses packed earth and scatters a few loose chips."""
    t = time(.76)
    grain = time(.038)
    foot = time(.36)
    x = np.zeros_like(t)
    h = rand(.031,.046)
    toe = h + rand(.084,.137)
    tuning = rand(.93,1.04)
    for start, weight, pitch in [(h, 1., 1.), (toe, rand(.53,.73), 1.19)]:
        impact = pulse(foot, 86*tuning*pitch, .048, .004, drop=75, fall=.014)
        impact += .49*burst(foot, 68, 195, .046, .005)
        impact += .28*burst(foot, 194, 493, .031, .004)
        impact += .09*burst(foot, 540, 1950, .039, .007)
        excite(x, start, impact*weight)
        for _ in range(67):
            dt = max(.012, R.normal(start+.028, .027))
            pitch = rand(.64,1.36)
            snap = burst(grain,345*pitch, 1438*pitch,rand(.003,.011),.00051)
            snap += .63*burst(grain,1790*pitch, 5170*pitch,rand(.001,.006),.00035)
            snap += .56*pulse(grain,1210*pitch,.004,.00045,drop=195)
            excite(x, dt, snap*(.008+.112*rand()**3)*weight)
    for _ in range(12):
        tick = .82*pulse(grain,rand(1060,2830),.004,.00043) + .40*burst(grain,1640,7340,.003)
        dt = rand(.016,.26)
        excite(x,toe+dt,tick*rand(.006,.072)*np.exp(-dt/.19))
    x += (.05*air(t,1140,3460)+.022*air(t,3620,6800))*np.exp(-.5*((t-toe)/.074)**2)
    # Only the nearby wall returns a clear echo outdoors.
    direct = x.copy()
    for delay, amount in [(.054,.096),(.077,.061),(.16,.030)]:
        excite(x,delay,amount*filt(direct,90,3100))
    finish('gravel'+str(i),x,-11.7+rand(-.35,.35),squeeze=1.33)


def yard():
    """Crosswind through ironwork and a low moving canopy, looping exactly."""
    sr, duration = 24000, 32
    t = time(duration, sr)
    f = np.fft.rfftfreq(len(t), 1/sr)
    def band(lo, hi):
        # Spectral shaping in the Fourier domain keeps the boundary continuous.
        gain = (1+(lo/np.maximum(.01,f))**6)**(-.5) / np.sqrt(1+(f/hi)**8)
        gain[0] = 0
        return unit(np.fft.irfft(gain * (R.normal(size=len(f))+1j*R.normal(size=len(f)))))
    def drift(span):
        return np.clip(period(span,duration,sr),-2.,2.)
    def gust(center,width):
        d = np.abs(t-center)
        return np.exp(-.5*(np.minimum(d,duration-d)/width)**2)
    sway = drift(2.6)
    high = .34 + .68*gust(6.1,2.1) + .81*gust(20.75,2.9) + .33*gust(30.4,1.6)
    distant = (.55+.08*sway)*band(39,98) + (.44+.062*drift(1.3))*band(103,240)
    distant += .16*band(242,570)*(.90+.22*drift(1.7))
    stereo = np.column_stack([distant,distant])
    for ear in [0,1]:
        movement = np.roll(high,int((ear-.5)*sr*.31))
        stereo[:,ear] += (.25+.048*drift(1.56))*band(78,252)
        stereo[:,ear] += (.21+.08*movement+.035*drift(.52))*band(255,651)
        stereo[:,ear] += (.06+.086*movement)*(.94+.089*drift(.26))*band(645,1550)
        stereo[:,ear] += (.019+.043*movement)*(.94+.16*drift(.088))*band(1550,3790)
        stereo[:,ear] += .038*movement*(.92+.13*drift(.061))*band(3710,7040)
    # Air catching in thin iron bars and the narrow seams around a gate.
    for hz, width, amp, center, span in [(191,7,.27,6,1.68),(307,12,.129,7,1.32),
                                         (453,17,.092,18,2.54),(298,10,.16,21.6,2.1),
                                         (629,13,.057,29.6,1.33)]:
        q = np.exp(-.5*((f-hz)/width)**2)
        tone = unit(np.fft.irfft(q*(R.normal(size=len(f))+1j*R.normal(size=len(f)))))
        tone *= amp * gust(center,span)
        stereo[:,0] += tone
        stereo[:,1] += np.roll(tone,int(rand(-8,9)))
    # Dry grass briefly brushes the ground in the stronger gusts.
    for when,pan in [(5.61,.51),(19.78,-.62),(21.07,-.63),(29.44,.32)]:
        leaf = time(.1)
        for _ in range(62):
            hit = burst(leaf,rand(830,1680),rand(2850,6500),rand(.005,.025),.0024)
            hit *= rand(.07,.38)
            hit = signal.resample_poly(hit,3,4)
            begin = int(sr*R.normal(when,.31))
            stereo[begin:begin+len(hit)] += hit[:,None]*np.array([1-pan,1+pan])
    # The iron latch taps twice against its stop.
    u=time(1.)
    for when, volume in [(12.04,.60),(12.31,.28),(24.36,.35)]:
        clang = sum(v*pulse(u,hz,decay,.002) for hz,v,decay in [
            (173,.69,.074),(436,.42,.10),(585,.32,.21),(1137,.23,.104),(1690,.09,.071)])
        clang += .66*burst(u,129,850,.017,.0018)
        hit = signal.resample_poly(clang,3,4)
        begin = int(sr*when)
        stereo[begin:begin+len(hit)] += volume*hit[:,None]*np.array([.67,1.26])
    finish('yard',stereo,-17.1,sr=sr,loop=True)


def outdoors():
    global R, rand
    R = np.random.default_rng(884381)
    rand = R.uniform
    for number in (1,2,3):
        gravel(number)
    yard()


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True,parents=True)
    ROOMS = {'nave':room_ir('nave'), 'room':room_ir('room')}
    atmosphere()
    for material in [False,True]:
        for number in (1,2,3):
            step(number,material)
    flame()
    bell()
    hinge()
    timber()
    for number in (1,2,3):
        collect(number)
    coins()
    outdoors()
