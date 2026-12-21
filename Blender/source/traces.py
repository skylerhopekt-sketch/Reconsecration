"""The floor at the altar. Units are metres, north along +Y.

The five-sided figure points down the nave. Its broken chalk and wax are
permanent features, independent of the removable piles in the Sanctuary.
"""
from math import sin, cos, pi, tau
from random import Random


def build(g):
    rng = Random(92981)
    u = rng.uniform
    x, y = 0.0, 24.25
    radius = 1.65

    def polar(a, r, h):
        return x + r*cos(a), y + r*sin(a), h

    def band(material, mid, width, level, count, broken=0.0, wobble=.003):
        outer, inner = [], []
        for i in range(count):
            a = tau*i/count
            drift = sin(a*7)*wobble + u(-wobble, wobble)
            thick = width*u(.38, .61)
            outer.append(polar(a, mid + drift + thick, level))
            inner.append(polar(a, mid + drift - thick, level))
        for i in range(count):
            if rng.random() > broken:
                g.face(material, [inner[i-1], outer[i-1], outer[i], inner[i]])

    # A broad line worn through to the stone, with two concentric scores.
    band('ash', radius-.035, .179, .0019, 163, .014, .008)
    band('pitch', radius+.05, .031, .0028, 177, .025)
    band('pitch', radius-.122, .037, .0034, 179, .018)
    band('chalk', radius-.019, .057, .0042, 211, .14, .011)
    band('chalk', radius-.044, .022, .0051, 174, .42, .016)
    for i in range(180):
        a = u(0, tau)
        r = radius + u(-.15, .092)
        l, w = u(.005, .048), u(.003, .014)
        z = u(.0059, .007)
        g.face('chalk' if abs(r-radius) < .055 else 'ash',
               [polar(a, r+w, z), polar(a+l/r, r-w*.6, z), polar(a-l/r, r-w, z)])

    # Parallel strokes of uneven thickness mark the five continuous cuts.
    angles = [-pi/2 + i*tau/5 for i in range(5)]
    for i, a in enumerate(angles):
        ax, ay, _ = polar(a, radius-.126, 0)
        bx, by, _ = polar(angles[(i+2) % 5], radius-.126, 0)
        dx, dy = bx-ax, by-ay
        length = (dx*dx + dy*dy)**.5
        nx, ny = -dy/length, dx/length
        for j, (mat, offset, width) in enumerate([
                ('ash', 0, .069), ('black', 0, .043), ('pitch', -.028, .008)]):
            last = None
            h = .0063 + .00036*i + .0023*j
            for n in range(31):
                t = n / 30
                shift = offset + u(-.004, .004)
                half = width*u(.43, .58)
                pair = [(ax + dx*t + nx*d, ay + dy*t + ny*d, h) for d in
                        (shift-half, shift+half)]
                if last:
                    g.face(mat, last[:1] + pair + last[1:])
                last = pair

    # A small chalk ring with blackened ends of old tapers at its heart.
    band('ash', .296, .054, .0022, 64, .04)
    band('chalk', .278, .015, .0035, 60, .23)
    for i in range(26):
        a = tau*i/26 + u(-.08, .08)
        r = u(.15, .343)
        h = u(.021, .083)
        g.cyl('ash', polar(a, r, h*.5), .014, h, 6, .009)
        g.cyl('black', polar(a, r, h+.004), .003, .012, 5)

    def candle(cx, cy, h, rad, lit):
        # The puddle, fluted rim, and inner basin sit on a common axis.
        base = u(.009, .014)
        g.ball('wax', (cx, cy, base), (rad*1.96, rad*1.69, base), 12)
        count = 16
        ring = []
        for j in range(count):
            a = tau*j/count
            ring.append((cos(a), sin(a), u(.96, 1.044), u(-.008, .006)))
        last = None
        for scale, level, variation in [(1.04, .007, 0), (1.0, h-.022, .54),
                                        (.95, h, 1), (.73, h-.002, .88),
                                        (.58, h-.014, .19)]:
            row = [(cx+rad*scale*t*c, cy+rad*scale*t*s, level+k*variation) for c,s,t,k in ring]
            if last:
                g.bridge('wax', last, row)
            last = row
        g.face('wax', last)
        for j in range(4):
            a = tau*(j+u(.07, .93))/4
            height = u(.021, h*.74)
            width = u(.0037, .0078)
            g.ball('wax', (cx+cos(a)*rad*.99, cy+sin(a)*rad*.99, h-.011-height*.5),
                   (width, width, height*.56), 7)
        g.rod('black', (cx,cy,h-.016), (cx+.004,cy,h+.013), .0025, 5)
        if lit:
            # A slightly leeward flame with a hot core, tapering to a fine point.
            tilt = u(.005, .013)
            tail = u(.042, .068)
            prev = None
            for z, width, bend in [(0, .003, 0), (.19, .014, .11), (.51, .011, .24), (1, .0007, 1)]:
                row = [(cx+.003+tilt*bend + width*cos(tau*k/7),
                        cy+width*.82*sin(tau*k/7), h+.006+z*tail) for k in range(7)]
                if prev:
                    g.bridge('flame', prev, row)
                prev = row

    for i, a in enumerate(angles):
        cx, cy, _ = polar(a, radius+.011, 0)
        for j, (along, across, height) in enumerate([
                (.12,-.09,.26), (.105,.089,.21), (-.045,-.135,.128),
                (-.04,.025,.187), (-.041,.16,.088)]):
            px = cx + cos(a)*along - sin(a)*across
            py = cy + sin(a)*along + cos(a)*across
            candle(px, py, height*u(.87, 1.12), u(.034,.052), j in (0, 1, 3))
        for j in range(13):
            d = u(0, tau)
            dist = u(.101, .23)
            r = u(.0032, .014)
            g.ball('wax', (cx+dist*cos(d), cy+dist*sin(d), .008), (r*1.4,r,.004), 6)
        g.light('Taper %d' % (i+1), (cx,cy,.31), (1,.56,.23), 9.5, .077, 1.12)
