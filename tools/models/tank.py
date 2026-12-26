"""The tank, built from chunks of plate: a hull with its tracks, and a turret that turns on it. Nobody's in
particular. x forward, y up from the road, z to the right, in metres at 7.4 x 3.6; the turret is in the same frame,
it turns round PIVOT. No sheet: shaders/tank.gdshader paints it. UV2.x is what a face is made of, UV.x is 1 on
worn edges, and on the tracks UV is metres along the belt and across it."""
import numpy as np
import glb

PAINT, STEEL, RUBBER, TRACK, GLASS, HEAD, TAIL, HOLE, CANVAS = range(9)
PIVOT = -.4
BELT = [(-3.12, .60, .33), (-2.42, .39, .34), (2.42, .39, .34), (3.14, .62, .31)]      # sprocket, first and last road wheel, idler
GUN = 1.86                                      # height of the barrel


class Part:
    def __init__(self): self.tris, self.uv, self.kind = [], [], []
    def add(self, t, kind, edge=0.0):
        self.tris += [np.asarray(q, float) for q in t]; self.kind += [kind] * len(t); self.uv += [np.full((3, 2), (edge, 0.0))] * len(t)
    def loft(self, rings, kind=PAINT, edges=(), mirror=False, caps=True):
        """A convex chunk through rings of as many points each. edges: strips that are bevels."""
        R = [np.asarray(r, float) for r in rings]
        mid = np.concatenate(R).mean(0)
        def out(t):
            t = np.array(t, float)
            n = np.cross(t[1] - t[0], t[2] - t[0])
            return None if np.linalg.norm(n) < 1e-9 else t if n @ (t.mean(0) - mid) > 0 else t[::-1]
        parts = []
        for i, (a, b) in enumerate(zip(R[:-1], R[1:])):
            n = len(a)
            parts.append(([q for k in range(n) for q in (out((a[k], a[(k + 1) % n], b[(k + 1) % n])), out((a[k], b[(k + 1) % n], b[k])))], float(i in edges or i - len(R) + 1 in edges)))
        if caps:
            for r in (R[0], R[-1]): parts.append(([out((r[0], r[k], r[k + 1])) for k in range(1, len(r) - 1)], 0.0))
        for m in ((1, -1) if mirror else (1,)):
            for t, e in parts:
                t = [q for q in t if q is not None]
                self.add(t if m > 0 else [(q * (1, 1, -1))[::-1] for q in t], kind, e)
    def box(self, x0, x1, y0, y1, z0, z1, kind=PAINT, b=.02, mirror=False, tilt=0.0):
        """With bevelled edges; tilt: nose up, in degrees."""
        def ring(y, d): return [(x0 + d, y, z0 + d), (x1 - d, y, z0 + d), (x1 - d, y, z1 - d), (x0 + d, y, z1 - d)]
        R = [np.array(r) for r in (ring(y0, b), ring(y0 + b, 0), ring(y1 - b, 0), ring(y1, b))]
        if tilt:
            c, s = np.cos(np.radians(tilt)), np.sin(np.radians(tilt)); o = np.array(((x0 + x1) / 2, (y0 + y1) / 2, 0))
            R = [np.stack([(r - o)[:, 0] * c - (r - o)[:, 1] * s, (r - o)[:, 0] * s + (r - o)[:, 1] * c, r[:, 2]], 1) + (o[0], o[1], 0) for r in R]
        self.loft(R, kind, (0, -1), mirror)
    def tube(self, a, b, r, kind=STEEL, n=8, r1=None, mirror=False, edges=()):
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
        ring = lambda c, k: [c + (u * np.cos(t) + v * np.sin(t)) * k for t in np.arange(n) * 2 * np.pi / n]
        self.loft([ring(a, r), ring(b, r if r1 is None else r1)], kind, edges, mirror)
    def drum(self, x, z, y0, y1, r, kind=PAINT, n=14, b=.03, mirror=False):
        ring = lambda y, k: [(x + k * np.cos(t), y, z + k * np.sin(t)) for t in np.arange(n) * 2 * np.pi / n]
        self.loft([ring(y0, r), ring(y1 - b, r), ring(y1, r - b)], kind, (1,), mirror)
    def path(self, pts, r, kind=STEEL, n=5, mirror=False):
        for a, b in zip(pts[:-1], pts[1:]): self.tube(a, b, r, kind, n, mirror=mirror)
    def slab(self, prof, hw, kind=PAINT, b=.04, z0=None, mirror=False):
        """An outline seen from the side (x, y), convex, as wide as 2 hw; or from z0 to hw."""
        p = np.array(prof, float); c = p.mean(0)
        inner = p + (c - p) / np.linalg.norm(c - p, axis=1, keepdims=True) * b * 1.4
        at = lambda q, z: [(x, y, z) for x, y in q]
        lo = -hw if z0 is None else z0
        self.loft([at(inner, lo), at(p, lo + b), at(p, hw - b), at(inner, hw)], kind, (0, -1), mirror)
    def mesh(self):
        m = glb.Mesh()
        N, _ = glb.soften(self.tris, 32)
        m.add(np.array(self.tris), N, np.array(self.uv), np.array(self.kind))
        return m


def belt_line(extra, step=.17):
    """The way of a track round its wheels: points and how far along each is."""
    C = [(x, y, r + extra) for x, y, r in BELT]
    pts = np.array([(x + r * np.cos(t), y + r * np.sin(t)) for x, y, r in C for t in np.linspace(0, 2 * np.pi, 48, endpoint=False)])
    pts = pts[np.lexsort((pts[:, 1], pts[:, 0]))]
    def half(P):
        h = []
        for p in P:
            while len(h) > 1 and (h[-1] - h[-2])[0] * (p - h[-1])[1] - (h[-1] - h[-2])[1] * (p - h[-1])[0] <= 1e-9: h.pop()
            h.append(p)
        return h[:-1]
    hull = np.array(half(pts) + half(pts[::-1]))
    # The upper run hangs a little between its rollers.
    out = []
    for a, b in zip(hull, np.roll(hull, -1, 0)):
        k = max(1, int(np.linalg.norm(b - a) / step / 3))
        for t in np.arange(k) / k:
            q = a + (b - a) * t
            if k > 3 and q[1] > .6: q[1] -= .018 * (1 - np.cos(t * 2 * np.pi * 3))
            out.append(q)
    return np.array(out)


def track(p, z0, z1):
    o, i = belt_line(.05), belt_line(-.02)
    n = len(o)
    i = np.array([i[np.argmin(((i - q) ** 2).sum(1))] for q in o])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(o, -1, 0) - o, axis=1))])
    s *= round(s[-1] / .17) * .17 / s[-1]                         # links of 17 cm, and no seam
    for sg in (1, -1):
        for k in range(n):
            a, b, c, d = o[k], o[(k + 1) % n], i[(k + 1) % n], i[k]
            v = lambda q, z: np.array((q[0], q[1], z * sg))
            for q, w in (((v(a, z0), v(b, z0), v(b, z1), v(a, z1)), ((s[k], 0), (s[k + 1], 0), (s[k + 1], 1), (s[k], 1))),
                         ((v(d, z1), v(c, z1), v(c, z0), v(d, z0)), ((s[k], .5), (s[k + 1], .5), (s[k + 1], .5), (s[k], .5))),
                         ((v(a, z1), v(b, z1), v(c, z1), v(d, z1)), ((s[k], 1), (s[k + 1], 1), (s[k + 1], 1), (s[k], 1))),
                         ((v(d, z0), v(c, z0), v(b, z0), v(a, z0)), ((s[k], 0), (s[k + 1], 0), (s[k + 1], 0), (s[k], 0)))):
                for t in ((0, 1, 2), (0, 2, 3)):
                    P, U = np.array([q[j] for j in t]), np.array([w[j] for j in t], float)
                    if np.linalg.norm(np.cross(P[1] - P[0], P[2] - P[0])) < 1e-9: continue
                    if sg < 0: P, U = P[::-1], U[::-1]
                    p.tris.append(P); p.uv.append(U); p.kind.append(TRACK)


def hull():
    p = Part()
    track(p, 1.17, 1.74)
    p.slab([(-3.45, .5), (3.1, .5), (3.5, .82), (3.3, 1.1), (-3.5, 1.1)], 1.12, b=.05)                          # tub
    p.slab([(-3.62, 1.06), (3.3, 1.06), (3.52, 1.12), (1.75, 1.56), (-3.2, 1.56), (-3.62, 1.42)], 1.70, b=.045)     # deck and glacis
    p.slab([(2.0, 1.40), (3.4, 1.06), (3.62, .90), (3.45, .74), (3.1, .9)], 1.12, b=.03)                          # lower plate
    # Mudguards, rubber flaps, skirts: thick ones in front, sheet metal behind.
    p.box(-3.72, 3.45, 1.08, 1.13, 1.12, 1.80, b=.015, mirror=True)
    p.box(3.40, 3.72, 1.02, 1.07, 1.14, 1.78, b=.012, mirror=True, tilt=-24)
    p.box(3.66, 3.70, .62, .98, 1.16, 1.76, RUBBER, .01, True); p.box(-3.76, -3.72, .62, 1.10, 1.16, 1.76, RUBBER, .01, True)
    for x0, x1 in ((2.12, 3.02), (1.18, 2.08)):
        p.slab([(x0, .60), (x1, .60 if x1 < 3 else .78), (x1, 1.16), (x0, 1.16)], 1.90, b=.025, z0=1.78, mirror=True)
        for x in (x0 + .16, x1 - .16): p.tube((x, 1.02, 1.89), (x, 1.02, 1.925), .035, STEEL, 6, mirror=True)
    for i in range(5):
        x0 = 1.13 - (i + 1) * .87
        p.box(x0, x0 + .84, .66, 1.18, 1.775, 1.815, b=.012, mirror=True)
        p.box(x0 + .39, x0 + .45, .72, 1.14, 1.81, 1.835, b=.01, mirror=True)
    # On the glacis: the driver, spare links, hooks, lamps behind guards.
    p.drum(1.62, .0, 1.5, 1.60, .33, n=12); p.box(1.93, 2.12, 1.50, 1.62, -.34, .34, b=.02)
    for z in (-.22, 0, .22): p.box(2.09, 2.135, 1.535, 1.60, z - .075, z + .075, GLASS, .008)
    for i in range(5): p.box(2.62, 2.87, 1.245, 1.335, -.72 + i * .3, -.46 + i * .3, STEEL, .02, tilt=-14)
    for z in (.62,): p.path([(3.42, .82, z - .07), (3.66, .78, z - .07), (3.66, .78, z + .07), (3.42, .82, z + .07)], .035, mirror=True)
    p.box(2.98, 3.16, 1.13, 1.33, 1.32, 1.60, b=.02, mirror=True); p.box(3.15, 3.175, 1.165, 1.295, 1.35, 1.57, HEAD, .008, True)
    p.path([(3.22, 1.10, 1.27), (3.24, 1.40, 1.27), (3.24, 1.40, 1.65), (3.22, 1.10, 1.65)], .016, mirror=True)
    p.path([(3.24, 1.40, 1.46), (3.22, 1.10, 1.46)], .012, mirror=True)
    # Stowage along the sides, a tow rope, tools.
    p.box(-.2, 1.35, 1.12, 1.40, 1.72, 1.80, b=.02, mirror=True); p.box(-2.0, -.35, 1.12, 1.44, 1.70, 1.81, b=.025, mirror=True)
    for x in (.15, .95, -.75, -1.6): p.box(x - .03, x + .03, 1.30, 1.36, 1.80, 1.825, STEEL, .006, True)
    p.path([(1.5, 1.60, 1.42), (.6, 1.60, 1.50), (-.6, 1.60, 1.46), (-1.5, 1.60, 1.52), (-2.9, 1.60, 1.44), (-3.3, 1.55, 1.38)], .022, mirror=True)
    p.tube((-1.2, 1.60, -1.62), (.3, 1.60, -1.62), .02, CANVAS, 5); p.box(.28, .52, 1.57, 1.62, -1.71, -1.53, STEEL, .01)
    # Engine deck: two grilles, a fan each, filler caps. The rear plate: exhausts, lamps, a telephone, hooks.
    for z0, z1 in ((-1.22, -.12), (.12, 1.22)):
        p.box(-3.12, -2.02, 1.55, 1.585, z0, z1, HOLE, .005)
        for i in range(9): p.box(-3.10 + i * .12, -3.03 + i * .12, 1.565, 1.625, z0, z1, b=.012, tilt=18)
        for z in (z0, z1): p.box(-3.16, -1.98, 1.55, 1.64, z - .03, z + .03, b=.012)
    for x in (-3.17, -1.98): p.box(x - .03, x + .03, 1.55, 1.64, -1.25, 1.25, b=.012)
    p.drum(-1.72, .85, 1.55, 1.62, .12, STEEL, 10, .02, True)
    p.box(-3.74, -3.58, 1.10, 1.40, .55, 1.25, STEEL, .02, True)
    for i in range(4): p.box(-3.765, -3.73, 1.14 + i * .065, 1.17 + i * .065, .59, 1.21, HOLE, .005, True)
    p.box(-3.66, -3.61, 1.20, 1.30, 1.42, 1.64, TAIL, .008, True); p.box(-3.70, -3.58, 1.32, 1.35, 1.39, 1.67, b=.008, mirror=True)
    p.box(-3.72, -3.58, 1.12, 1.38, -.16, .16, b=.02)
    p.path([(-3.45, .78, .55), (-3.68, .74, .55), (-3.68, .74, .69), (-3.45, .78, .69)], .035, mirror=True)
    return p.mesh()


def turret():
    p = Part()
    p.drum(PIVOT, 0, 1.50, 1.62, 1.18, STEEL, 24, .02)
    # Seen from above, clockwise from the gun: bottom, belt line, roof.
    plan = lambda y, d, f: [(.92 - f, y, .42), (.55 - f, y, 1.30 - d), (-1.45, y, 1.36 - d), (-2.18 + d, y, 1.12 - d), (-2.18 + d, y, -1.12 + d), (-1.45, y, -1.36 + d), (.55 - f, y, -1.30 + d), (.92 - f, y, -.42)]
    p.loft([plan(1.58, .10, .10), plan(1.62, .04, .02), plan(1.90, 0, 0), plan(2.16, .12, .42), plan(2.20, .18, .50)], PAINT, (0, 3))
    # Wedges in front of it, a gap between them for the gun.
    for s in (1,):
        A = [(.90, 1.64, .36), (.52, 1.64, 1.30), (.52, 2.06, 1.24), (.62, 2.06, .36)]
        B = [(1.52, 1.80, .36), (.98, 1.80, 1.28), (.90, 1.88, 1.26), (1.44, 1.88, .36)]
        p.loft([A, B], PAINT, (), True)
    for x0, x1 in ((-.42, .42), (-1.32, -.48)): p.slab([(x0, 1.66), (x1, 1.66), (x1, 2.06), (x0, 2.06)], 1.46, b=.025, z0=1.30, mirror=True)
    # The gun: a block that swings, sleeve with bands, the bulge that sucks the smoke out, and a dark end.
    p.slab([(.70, 1.66), (1.42, 1.72), (1.42, 2.00), (.70, 2.08)], .33, b=.03)
    p.tube((1.38, GUN, 0), (1.72, GUN, 0), .19, PAINT, 14, .15)
    ring = lambda x, r: [(x, GUN + r * np.cos(t), r * np.sin(t)) for t in np.arange(14) * 2 * np.pi / 14]
    p.loft([ring(1.6, .118), ring(2.7, .110)]); p.loft([ring(2.62, .11), ring(2.72, .155), ring(3.22, .155), ring(3.34, .105)], PAINT, (0, 2)); p.loft([ring(3.3, .102), ring(4.80, .092)])
    for x in (2.1, 2.55, 3.75, 4.25): p.loft([ring(x, .124 if x < 3 else .112), ring(x + .045, .124 if x < 3 else .112)], STEEL)
    p.loft([ring(4.74, .098), ring(4.77, .118), ring(4.93, .118), ring(4.95, .10)], STEEL, (0, 2)); p.loft([ring(4.90, .068), ring(4.953, .068)], HOLE)
    p.tube((1.40, 1.93, .22), (1.75, 1.93, .22), .028, STEEL, 6)                                                    # the second gun
    # The commander: a cupola with glass all round and a machine gun; the loader: a flat hatch. Sights with doors.
    p.drum(-.72, .56, 2.16, 2.34, .43, n=16); p.drum(-.72, .56, 2.33, 2.40, .30, n=14)
    for t in np.arange(8) * np.pi / 4 + .39:
        c, s = np.cos(t), np.sin(t); q = np.array((-.72 + .40 * c, 0, .56 + .40 * s)); u, v = np.array((c, 0, s)) * .05, np.array((-s, 0, c)) * .09
        for d, y1, k in ((0, 2.36, PAINT), (.025, 2.335, GLASS)):
            w = u * (1 if not d else .5); e = v * (1 if not d else .8); o = q + np.array((c, 0, s)) * d * 1.6
            p.loft([[o + a * w + b * e + (0, y, 0) for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))] for y in ((2.24, y1) if not d else (2.27, y1))], k)
    p.drum(-.78, -.56, 2.17, 2.245, .36, n=14); p.box(-1.18, -1.08, 2.18, 2.26, -.74, -.38, STEEL, .015)
    p.tube((-.40, 2.34, .56), (-.36, 2.52, .56), .035); p.box(-.62, -.10, 2.50, 2.62, .50, .62, STEEL, .02); p.tube((-.12, 2.565, .56), (.72, 2.565, .56), .024, n=7); p.tube((.60, 2.565, .56), (.74, 2.565, .56), .036, n=7)
    p.box(-.50, -.26, 2.44, 2.62, .64, .80, b=.015); p.box(-.72, -.60, 2.50, 2.60, .52, .60, STEEL, .01)
    p.box(-.12, .34, 2.14, 2.42, .42, .84, b=.03); p.box(.335, .35, 2.22, 2.37, .48, .78, GLASS, .004)
    p.drum(-.05, -.42, 2.16, 2.44, .16, n=12); p.box(.085, .118, 2.27, 2.39, -.50, -.34, GLASS, .004)
    # Smoke dischargers, baskets with what does not fit inside, aerials.
    for i in range(4):
        a = np.array((-.02 - i * .15, 1.98, 1.44)); p.tube(a, a + (.17, .13, .17), .048, PAINT, 8, mirror=True); p.tube(a + (.165, .127, .165), a + (.172, .132, .172), .036, HOLE, 8, mirror=True)
    p.box(-.56, .10, 1.90, 1.97, 1.40, 1.50, b=.01, mirror=True)
    for y in (1.68, 1.86, 2.04): p.path([(-1.5, y, 1.38), (-2.05, y, 1.34), (-2.72, y, 1.05), (-2.72, y, 0)], .018, PAINT, mirror=True)
    for x, z in ((-2.05, 1.34), (-2.40, 1.19), (-2.72, 1.05), (-2.72, .52), (-2.72, 0)): p.tube((x, 1.68, z), (x, 2.04, z), .016, PAINT, 5, mirror=abs(z) > 0)
    p.box(-2.70, -2.16, 1.64, 1.67, -1.05, 1.05, b=.01)
    for z0, z1, y1 in ((-.98, -.36, 1.98), (-.30, .28, 2.10), (.34, .96, 1.94)): p.slab([(-2.66, 1.68), (-2.22, 1.68), (-2.20, y1 - .08), (-2.32, y1), (-2.56, y1), (-2.68, y1 - .1)], z1, CANVAS, .06, z0)
    p.tube((-2.44, 2.16, -.80), (-2.44, 2.16, .84), .085, CANVAS, 9)
    for z in (-.4, .45): p.tube((-2.44, 2.16, z), (-2.44, 2.16, z + .05), .092, STEEL, 9)
    for z in (-1.0, 1.0): p.drum(-1.95, z, 2.16, 2.30, .045, STEEL, 8, .01); p.tube((-1.95, 2.29, z), (-2.10, 3.45, z * 1.02), .010, STEEL, 4, .004)
    p.path([(-1.35, 2.20, -.95), (-1.35, 2.30, -.95), (-.95, 2.30, -1.02), (-.95, 2.20, -1.02)], .014, mirror=True)
    return p.mesh()
