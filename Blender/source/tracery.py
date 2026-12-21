"""Lead, cut glass and carved stone for the nave. All distances in metres."""
from math import cos, sin, tau, pi, sqrt


def _unit(theta):
    return complex(cos(theta), sin(theta))


def _circle(center, r, n, turn=0):
    return [center + r * _unit(turn + k * tau / n) for k in range(n)]


def _outline(points, d):
    """Miter a counterclockwise outline. Positive d offsets outwards."""
    out = []
    for i, p in enumerate(points):
        a, b = p - points[i - 1], points[(i + 1) % len(points)] - p
        a, b = a / abs(a), b / abs(b)
        out.append(p - 2j * d / (1 / a + 1 / b))
    return out


class _Window:
    def __init__(self, g, point):
        self._add = g.face
        self.pt = point

    def pane(self, glass, depth, *verts):
        self._add(glass, [self.pt(p, depth) for p in verts])

    def fill(self, glass, depth, path, center):
        for p, q in zip(path, path[1:] + path[:1]):
            self.pane(glass, depth, center, p, q)

    def band(self, mat, depth, outer, inner, inner_depth=None, close=True):
        if inner_depth is None:
            inner_depth = depth
        for i in range(0 if close else 1, len(outer)):
            self._add(mat, [self.pt(outer[i-1], depth), self.pt(outer[i], depth),
                            self.pt(inner[i], inner_depth), self.pt(inner[i-1], inner_depth)])

    def ring(self, mat, depth, center, ro, ri, n, inner_depth=None):
        self.band(mat, depth, _circle(center, ro, n), _circle(center, ri, n), inner_depth)

    def jewel(self, center, r, depth, n=12, alt=False):
        """A small faceted rosette with leaded, tapering spokes."""
        c = center
        self.fill("black", depth, _circle(c, r, n), c)
        for i in range(n):
            a = _unit(tau * i/n)
            b = _unit(tau * (i+.42)/n)
            f = _unit(tau * (i-.42)/n)
            m = ("garnet" if alt else "amber") if i % 2 == 0 else "ice"
            self.pane(m, depth+.001, c+a*r*.17, c+f*r*.64,
                      c+a*r*.90, c+b*r*.64)
        self.fill("pale" if alt else "moon", depth+.002, _circle(c, r*.26, n), c)

    def flower(self, c, r, angle, depth, alt=False, n=6):
        """Lobed oculus with a double border, ruby foils and a burst of cuts."""
        count = 4*n
        self.fill("black", depth, _circle(c, r, count), c)
        self.ring("brass", depth+.001, c, r*.99, r*.94, count)
        self.ring("ice" if alt else "sapphire", depth+.001, c, r*.913, r*.85, count)
        for i in range(n):
            d = _unit(angle + i*tau/n)
            p = c + r*.539*d
            top = "ice" if alt else "pale"
            ink = "sapphire" if alt else "garnet"
            u = r*d
            # Foils and their smaller heart-shaped cuts
            q = _circle(p, .25*r, 8, angle+i*tau/n)
            self.fill(ink, depth+.001, q, p)
            self.pane(top, depth+.002, c+u*.29, p-u*.14j, p+.181*u, p+u*.14j)
            self.pane("moon", depth+.0024, p-.060*u, p-u*.079j, p+.128*u, p+u*.079j)
            t = r*d*_unit(pi/n)
            self.pane("amber" if alt else "sapphire", depth+.001, c+t*.37,
                      c+t*(.64-.109j), c+t*.805, c+t*(.64+.109j))
        self.jewel(c, r*.3, depth+.003, 2*n, not alt)


def rose(g, y=29.82, z=10.15, r=3.9):
    """Twelve radial divisions, paired lancets and a pierced double corona."""
    a = _Window(g, lambda p, d: (p.real*r, y-d*r, z+p.imag*r))
    n = 120
    a.fill("black", 0, _circle(0, 1, n), 0)
    # Recessed stone archivolt and narrow brass fillets on each moulding
    for name, ro, ri, d, e in (
        ("slate", 1, 1, 0, .030),
        ("limestone", 1, .985, .030, .044),
        ("ivory", .985, .974, .044, .044),
        ("limestone", .974, .960, .044, .026),
        ("brass", .960, .954, .026, .026),
        ("slate", .954, .943, .026, .008),
        ("bronze", .943, .932, .008, .008),
        ("limestone", .903, .893, .006, .021),
        ("brass", .893, .888, .021, .022),
        ("ivory", .888, .882, .022, .022),
        ("limestone", .882, .864, .022, .003),
    ):
        a.ring(name, d, 0, ro, ri, n, e)
    for i in range(n):
        d1, d2 = (_unit(tau*(i+j)/n) for j in (.063, .937))
        m = ["amber","ice","sapphire","ice","moon","ice","sapphire","garnet","garnet","pale"][i%10]
        a.pane(m, .003, d1*.912, d1*.929, d2*.929, d2*.912)
    # Each compartment uses the same stone template. The glass alternates.
    for i in range(12):
        rot = i*tau/12
        d = _unit(rot)
        alt = i%2 == 1
        # The long petal surrounds a rose and a pair of narrow lights.
        cap = .159
        ring = [d*(.15-.037j)] + [d*(.692+cap*_unit(-pi/2-.218+(pi+.436)*t/18))
                                   for t in range(19)] + [d*(.15+.037j)]
        a.fill("cobalt", .002, ring, .6*d)
        a.band("slate", .002, _outline(ring,.016), _outline(ring,.007), .021)
        a.band("limestone", .021, _outline(ring,.007), ring, .023)
        a.band("brass", .023, ring, _outline(ring,-.004), .018)
        a.band("bronze", .018, _outline(ring,-.004), _outline(ring,-.011), .002)
        a.band("ice" if alt else "amber", .003, _outline(ring,-.016), _outline(ring,-.021))
        a.flower(.692*d, .134, rot, .004, alt)
        for s in (-1,1):
            center = d*(.487+.061j*s)
            # Linear cames and five alternating chevrons.
            for j in range(5):
                x = .193 + j*.048
                w, v = (x-.12)*.194+.021, (x+.045-.12)*.194+.021
                end = x+.045
                col = ("ice","sapphire","moon","sapphire","ice")[j] if alt else (
                       "garnet","amber","ice","sapphire","moon")[j]
                x1,x2 = sorted([s*.009,s*w])
                x3,x4 = sorted([s*.009,s*v])
                a.pane(col,.005, d*(x+1j*x1), d*(end+1j*x3), d*(end+1j*x4), d*(x+1j*x2))
                m = d*complex(x+.0225,(x1+x2+x3+x4)/4)
                a.pane("cobalt",.006,m-.021*d,m-d*(w*.385j),m+.021*d,m+d*(w*.385j))
                a.pane("pale",.007,m-.015*d,m-d*(w*.264j),m+.015*d,m+d*(w*.264j))
            a.ring("limestone",.003,center,.057,.052,16,.009)
            a.jewel(center, .052, .008, 10, alt)
        a.pane("slate",.011,d*(.178-.006j),d*(.543-.006j),d*(.543+.006j),d*(.178+.006j))
        a.pane("limestone",.012,d*(.178-.002j),d*(.543-.002j),d*(.543+.002j),d*(.178+.002j))
        # Sparks between the terminal wheels
        c = _unit(rot + pi/12)*.819
        a.ring("limestone", .006, c, .045,.039, 16, .017)
        a.ring("bronze", .017, c, .039,.035, 16, .005)
        a.jewel(c, .035,.005, 12, not alt)
    # Central stone boss enclosing a last, smaller flower
    a.fill("black", .024, _circle(0, .199, 60), 0)
    a.ring("limestone", .024, 0,.200,.190,60,.042)
    a.ring("brass", .042,0,.19,.184,60,.042)
    a.ring("slate", .042,0,.184,.170,60,.024)
    a.flower(0,.170,0,.025,False,6)


def _pointed(x, w, sill, spring, n):
    """Equilateral Gothic arch, from the sill up the right jamb to the left."""
    return [complex(x-w/2,sill),complex(x+w/2,sill)] + [
        x-w/2 + 1j*spring + w*_unit(i*pi/(3*n)) for i in range(n+1)] + [
        x+w/2 + 1j*spring + w*_unit((2+i/n)*pi/3) for i in range(1,n+1)]


def lancet(g, x, y, z, w=2.5, h=5.2):
    """Twin aisle lancets on one stone sill, facing the centre aisle."""
    side = 1 if x>0 else -1
    a = _Window(g, lambda p,d:(x-side*d*w, y-side*p.real*w, z+p.imag*w))
    height = h/w
    spring = height-sqrt(3)*.5
    path = _pointed(0,1,0,spring,10)
    a.fill("black",0,path,.5j*height)
    inset = _outline(path,-.066)
    a.fill("cobalt", .001, inset, .46j*height)
    for m, start, end, ds, de in [
        ("slate",0,0,0,.036),("limestone",0,.017,.036,.065),
        ("ivory",.017,.033,.065,.065),("limestone",.033,.049,.065,.029),
        ("brass",.049,.056,.029,.034),("bronze",.056,.067,.034,.002),
        ("ice",.072,.082,.002,.002),("black",.086,.112,.002,.002)]:
        a.band(m,ds,_outline(path,-start),_outline(path,-end),de)
    for s in (-1,1):
        xc=.208*s
        width=.374
        inner=_pointed(xc,width,.096,spring-.13,6)
        a.fill("black", .003, inner, xc+.6j)
        a.band("limestone",.008,_outline(inner,.018),_outline(inner,.011),.034)
        a.band("slate",.034,_outline(inner,.011),inner,.005)
        a.band("amber", .005,_outline(inner,-.011),_outline(inner,-.019))
        a.band("sapphire",.005,_outline(inner,-.026),_outline(inner,-.040))
        # Crown and flanking lights
        center=xc+1j*(spring-.056)
        a.ring("bronze",.003,center,.134,.126,32,.013)
        a.flower(center,.126,pi/2,.006,s<0)
        for sign in (-1,1):
            c=center+sign*.041+.128j
            a.pane("ice",.004,c-.016,c-.018j,c+.016,c+.028j)
        a.jewel(center+.171j,.025,.005,8,s>0)
        # Leaded diamond lattice. Alternating courses carry small rubies.
        steps=7
        start=.143
        stride=(spring-.191-start)/steps
        for j in range(steps):
            zc=start+(j+.5)*stride
            for k in range(2):
                c=complex(xc-.069+k*.138,zc)
                m=("moon","ice","sapphire","ice","ice","moon","ice")[(j+k+int(s))%7]
                a.pane(m,.004,c-.066,c-stride*.477j,c+.066,c+stride*.477j)
                a.pane("cobalt",.005,c-.042,c-stride*.302j,c+.042,c+stride*.302j)
                a.pane("pale" if j%3==0 else "ice",.006,
                       c-.032,c-stride*.230j,c+.032,c+stride*.230j)
            if j==0 or j==steps-1:
                c=complex(xc,zc+(1 if j else -1)*stride*.5)
                t=-1 if j else 1
                a.pane("garnet",.004,c-.061*t,c+.061*t,c+.463j*stride*t)
            if j>0:
                c=complex(xc,zc-stride*.5)
                a.pane("garnet" if j%2 else "sapphire",.004,
                       c-.065,c-stride*.470j,c+.065,c+stride*.470j)
                a.pane("pale",.005,c-.018,c-.019j,c+.018,c+.019j)
                for sign in (-1,1):
                    c=complex(xc+sign*.136,zc-stride*.5)
                    a.pane("sapphire" if j%2 else "ice",.004,
                           c-.063*sign,c-stride*.467j*sign,c+stride*.467j*sign)
        # Iron glazing bars and the little ties in the leading
        for j in (2,4,6):
            c=complex(xc,start+j*stride)
            a.pane("black",.015,c-.18-.006j,c+.18-.006j,c+.18+.006j,c-.18+.006j)
            for i in (-1,0,1):
                t=c+i*.131
                a.pane("bronze",.017,t-.006-.013j,t+.006-.013j,t+.006+.013j,t-.006+.013j)
    # Small roundels in the spandrels
    for sign in (-1,1):
        p=complex(.275*sign,spring+.279)
        a.ring("slate",.003,p,.052,.045,24,.026)
        a.jewel(p,.045,.005,12,False)
    a.jewel(1j*(spring+.588),.058,.005,12,True)
    c=1j*(spring+.308)
    a.ring("limestone",.003,c,.213,.192,32,.041)
    a.ring("bronze",.041,c,.192,.174,32,.004)
    a.flower(c,.174,pi/2,.004,True)
