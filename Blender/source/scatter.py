"""Small fragments left in the wake of each pile, in Blender metres.

One world-space mesh per pile. The Godot ledger removes it at the last scoop.
"""
from math import sin, cos, tau
import random


def litter(g, i, x, y, room):
    rng = random.Random(33109 + i * 457)
    pick, u = rng.choice, rng.uniform
    exterior = room in ('court', 'graves', 'westgraves', 'eastgraves')
    scrap = i % 6 in (1, 4)
    z = g.data['piles'][i][2] - .002
    g.group('Scatter%02d' % i)
    trail = u(0, tau)
    used = []
    for j in range(23):
        # The same wind that has opened a sack carries the lighter fragments
        # farther down the aisle. Keep a clear gap around each piece.
        for attempt in range(8):
            angle = trail + u(-.49, .49) if j < 9 else u(0, tau)
            radius = (.42 + .53 * (j / 9.0)) if j < 9 else u(.33, .73)
            a, b = x + cos(angle) * radius, y + sin(angle) * radius
            if any((a - ax)**2 + (b - ay)**2 < .007 for ax, ay in used):
                continue
            if any(abs(a - p[0]) < s[0] * .5 + .05 and abs(b - p[1]) < s[1] * .5 + .05
                   and p[2] + s[2] * .5 > z + .05 and p[2] - s[2] * .5 < .10
                   for p, s in g.data['boxes']):
                continue
            break
        else:
            continue
        used.append((a, b))
        rot = u(0, tau)
        co, si = cos(rot), sin(rot)

        def pos(dx, dy, dz):
            return a + co * dx - si * dy, b + si * dx + co * dy, z + dz

        if j < 4 and scrap:
            # Square-headed nail with a crooked point.
            length = u(.039, .087)
            g.rod('rust', pos(-.023, 0, .006), pos(length * .55, 0, .006), .0028, 6)
            g.rod('iron', pos(length * .55, 0, .006), pos(length, .008, .003), .0023, 5)
            g.box('iron', pos(-.025, 0, .006), (.004, .012, .012), rot=rot)
        elif j < 4 and exterior:
            # A leaf curled up at both ends. Fold the blade along the midrib.
            shade = pick(('oak', 'rag', 'moss', 'cardboard'))
            l, w = u(.036, .071), u(.013, .027)
            vein = [pos(-l, 0, .009), pos(-.3*l, 0, .001), pos(.4*l, 0, .003), pos(l, 0, .016)]
            for side in (-1, 1):
                rim = [vein[0], pos(-.3*l, w*side, .008), pos(.4*l, .8*w*side, .012), vein[-1]]
                for k in range(3):
                    g.face(shade, [vein[k], vein[k+1], rim[k+1], rim[k]][::side])
            g.rod('oak', pos(-1.4*l, 0, .006), vein[0], .0012, 4)
        elif j < 4:
            # Torn scraps from a letter, with a crease and a few lines of ink.
            l, w = u(.029, .061), u(.02, .046)
            stock = pick(('paper', 'cardboard', 'paper'))
            g.face(stock, [pos(-l, -w, .002), pos(.38*l, -w, .002),
                           pos(.38*l, w, .002), pos(-l, .82*w, .002)])
            g.face(stock, [pos(.38*l, -w, .002), pos(l, -.72*w, .014),
                           pos(l, .58*w, .014), pos(.38*l, w, .002)])
            if stock == 'paper':
                for line in (-.33, -.11, .11, .33):
                    width = u(.47, 1.0) * l
                    v = w * line
                    g.face('ash', [pos(-.8*l, v, .0026), pos(width-.8*l, v, .0026),
                                   pos(width-.8*l, v+.0011, .0026), pos(-.8*l, v+.0011, .0026)])
        elif j < 9:
            material = pick(('iron', 'rust', 'steel')) if scrap else pick(('glass', 'slate', 'limestone'))
            l = u(.016, .047)
            ring = [pos(-l, -.38*l, .001), pos(.48*l, -.41*l, .001),
                    pos(l, .14*l, .001), pos(-.12*l, .74*l, .001)]
            tip = pos(-.35*l, 0, u(.004, .016))
            for k in range(4):
                g.face(material, [ring[k-1], ring[k], tip])
            g.face(material, ring[::-1])
        else:
            # Limestone grit or flakes of rust around the heavier debris.
            r = u(.004, .016)
            chip = pick(('rust', 'iron', 'ash')) if scrap else pick(('stone2', 'ash', 'limestone'))
            g.cyl(chip, pos(0, 0, .29*r), r, .58*r, 5, .51*r)
    g.group('AfterScatter')
