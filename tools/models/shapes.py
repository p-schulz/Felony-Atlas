"""The vehicle bodies as numbers, and the loft that turns them into meshes.

x forward, y up from the road, z to the right, in metres at the reference size L x W. A body is a
row of cross sections. Each section is set by a few curves along x: `top` (the outline in the middle),
`deck` (the shoulder under the windows, the edge of the bonnet) and `sill` (the lower edge, which goes
around the wheels)."""
import numpy as np

SHEET, MARGIN = 1024, 5
# Places on a sheet, in pixels: x, y, width, height.
VIEWS = {"side": (0, 0, 1024, 342), "top": (0, 342, 1024, 404), "front": (0, 746, 512, 254), "back": (512, 746, 512, 254)}
PATCH = {"paint": 0, "black": 1, "chrome": 2, "glass": 3, "rubber": 4}      # plain fields of 128 x 24 px at the bottom

CAR = dict(L=4.6, W=1.8, front=1.42, back=-1.32, wheel=0.325, arch=0.385, gw=0.80, rw=0.585, sill=[(-2.3, .30), (-1.9, .22), (1.9, .20), (2.3, .24)],
           nose=[(.2, -.07), (.42, 0), (.56, -.015), (.68, -.07), (.8, -.16), (1.5, -.16)], tail=[(.2, -.08), (.45, 0), (.62, -.02), (.9, -.06), (1.5, -.06)], bow=.13, corner=.34)
BOXY = dict(CAR, wheel=.32, arch=.37, gw=.80, rw=.66, sill=[(-2.3, .36), (-1.9, .27), (1.9, .26), (2.3, .34)], crisp=.3, old=True,
            nose=[(.2, -.1), (.36, -.02), (.5, 0), (.8, 0), (.88, -.02), (1.5, -.02)], tail=[(.2, -.1), (.36, -.02), (.5, 0), (.86, 0), (.95, -.03), (1.5, -.03)], bow=.05, corner=.13)
MODELS = {
    "sedan": dict(CAR, H=1.45, deck=[(-2.3, .87), (-1.6, .93), (0, .90), (.9, .87), (1.7, .80), (2.3, .66)],
                  top=[(-2.3, .92), (-1.62, 1.01), (-.82, 1.37), (-.35, 1.45), (.2, 1.44), (.42, 1.39), (1.12, .97), (1.8, .87), (2.3, .72)]),
    "hatch": dict(CAR, H=1.47, deck=[(-2.3, .84), (-1.9, .95), (0, .90), (.9, .87), (1.7, .81), (2.3, .66)],
                  top=[(-2.3, .92), (-2.18, 1.0), (-1.72, 1.36), (-1.45, 1.43), (-.3, 1.47), (.3, 1.44), (.5, 1.39), (1.2, .97), (1.85, .87), (2.3, .72)]),
    "estate": dict(CAR, H=1.47, deck=[(-2.3, .87), (-1.9, .94), (0, .90), (.9, .87), (1.7, .80), (2.3, .66)],
                   top=[(-2.3, .96), (-2.2, 1.06), (-1.98, 1.36), (-1.8, 1.42), (-.3, 1.47), (.2, 1.45), (.42, 1.4), (1.12, .97), (1.8, .87), (2.3, .72)]),
    "suv": dict(CAR, H=1.68, wheel=0.365, arch=0.435, gw=.82, rw=.64, sill=[(-2.3, .42), (-1.9, .33), (1.9, .33), (2.3, .38)],
                deck=[(-2.3, 1.0), (-1.9, 1.07), (0, 1.03), (.9, 1.01), (1.7, .96), (2.3, .80)],
                top=[(-2.3, 1.08), (-2.2, 1.18), (-1.96, 1.54), (-1.8, 1.61), (-.3, 1.68), (.3, 1.66), (.52, 1.6), (1.15, 1.12), (1.8, 1.04), (2.3, .88)],
                nose=[(.2, -.08), (.5, 0), (.68, -.01), (.84, -.05), (.96, -.13), (1.7, -.13)], tail=[(.2, -.1), (.55, 0), (.75, -.02), (1.05, -.05), (1.7, -.05)], bow=.11, corner=.3),
    "coupe": dict(CAR, H=1.30, gw=.79, rw=.55, sill=[(-2.3, .28), (-1.9, .18), (1.9, .16), (2.3, .2)],
                  deck=[(-2.3, .88), (-1.5, .90), (0, .84), (.9, .81), (1.7, .73), (2.3, .56)],
                  top=[(-2.3, .94), (-2.0, .97), (-1.0, 1.22), (-.45, 1.30), (0, 1.29), (.22, 1.24), (1.02, .89), (1.8, .78), (2.3, .61)],
                  nose=[(.15, -.05), (.32, 0), (.45, -.03), (.6, -.14), (.72, -.26), (1.5, -.26)], bow=.17, corner=.4),
    "van": dict(L=5.35, W=2.0, H=2.05, front=1.78, back=-1.75, wheel=.35, arch=.42, gw=.92, rw=.80, sill=[(-2.67, .34), (-2.2, .27), (2.2, .27), (2.67, .3)],
                deck=[(-2.67, 1.08), (1.0, 1.08), (1.8, 1.04), (2.67, .82)],
                top=[(-2.67, 1.98), (-2.4, 2.04), (.6, 2.05), (.98, 1.98), (1.2, 1.86), (2.0, 1.16), (2.35, 1.03), (2.67, .88)],
                nose=[(.2, -.08), (.5, 0), (.7, -.02), (.9, -.1), (1.1, -.2), (2.1, -.2)], tail=[(.2, -.06), (.4, 0), (1.1, -.02), (2.1, -.07)], bow=.1, corner=.28),
    "bus": dict(L=12.0, W=2.55, H=3.1, front=3.55, back=-3.35, wheel=.5, arch=.6, gw=1.255, rw=1.17, sill=[(-6, .42), (-5.4, .33), (5.2, .33), (6, .38)],
                deck=[(-6, 1.12), (6, 1.12)], top=[(-6, 2.94), (-5.75, 3.06), (5.4, 3.1), (5.8, 3.04), (6, 2.86)],
                nose=[(.3, -.08), (.6, 0), (1.2, -.02), (2.4, -.16), (3.1, -.3)], tail=[(.3, -.06), (.6, 0), (2.4, -.04), (3.1, -.12)], bow=.16, corner=.34),
    "cab": dict(L=2.3, W=2.5, H=2.95, front=-.02, back=-9, wheel=.5, arch=.62, gw=1.2, rw=1.08, sill=[(-1.15, .75), (-.9, .55), (.8, .42), (1.15, .45)],
                deck=[(-1.15, 1.6), (1.15, 1.6)], top=[(-1.15, 2.95), (-.4, 2.95), (.5, 2.86), (.95, 2.72), (1.15, 2.55)],
                nose=[(.4, -.05), (.7, 0), (1.5, -.03), (2.2, -.12), (3, -.3)], tail=[(.4, 0), (3, 0)], bow=.14, corner=.3),
    "tram": dict(L=10.0, W=2.4, H=3.2, front=99, back=-99, wheel=.34, arch=.4, gw=1.18, rw=1.02, sill=[(-5, .34), (4.7, .34), (5, .42)],
                 deck=[(-5, 1.25), (5, 1.25)], top=[(-5, 3.2), (4, 3.2), (4.6, 3.12), (5, 2.85)],
                 nose=[(.3, -.14), (.7, 0), (1.3, -.05), (2.4, -.42), (3.2, -.75)], tail=[(.3, 0), (3.2, 0)], bow=.2, corner=.5, flat_back=True),
    # Older and drawn with a ruler: `crisp` keeps the corners of the curves.
    "saloon80": dict(BOXY, H=1.42, deck=[(-2.3, .90), (-1.5, .93), (0, .92), (1.0, .91), (2.2, .85), (2.3, .83)],
                     top=[(-2.3, .94), (-1.34, .99), (-1.02, 1.36), (-.8, 1.41), (.18, 1.42), (.36, 1.39), (.98, .97), (2.2, .89), (2.3, .87)]),
    "wagon80": dict(BOXY, H=1.45, deck=[(-2.3, .90), (-1.5, .93), (0, .92), (1.0, .91), (2.2, .85), (2.3, .83)],
                    top=[(-2.3, .97), (-2.26, 1.02), (-2.1, 1.38), (-1.98, 1.43), (.18, 1.45), (.36, 1.41), (.98, .97), (2.2, .89), (2.3, .87)]),
    "coupe70": dict(BOXY, H=1.29, gw=.80, rw=.60, sill=[(-2.3, .34), (-1.9, .25), (1.9, .23), (2.3, .3)], deck=[(-2.3, .84), (-1.6, .90), (-1.0, .92), (-.4, .86), (.7, .85), (2.2, .80), (2.3, .77)],
                    top=[(-2.3, .88), (-1.75, .94), (-.75, 1.25), (-.5, 1.28), (-.1, 1.29), (.08, 1.26), (.66, .92), (2.2, .84), (2.3, .81)], nose=[(.2, -.12), (.4, -.03), (.6, .0), (.78, .03), (.9, -.03), (1.5, -.03)]),
    "compact70": dict(BOXY, H=1.43, front=1.44, back=-1.30, deck=[(-2.3, .88), (-1.9, .92), (0, .90), (1.0, .89), (2.2, .82), (2.3, .80)],
                      top=[(-2.3, .94), (-2.2, .99), (-1.62, 1.36), (-1.45, 1.41), (.3, 1.43), (.46, 1.39), (1.06, .95), (2.2, .86), (2.3, .84)]),
}


def curve(pts, blur):
    """A polyline with rounded corners, as a function."""
    p = np.array(pts, float)
    g = np.linspace(p[0, 0] - 1, p[-1, 0] + 1, 4001)
    y = np.interp(g, p[:, 0], p[:, 1])
    s = blur / (g[1] - g[0])
    k = np.exp(-0.5 * (np.arange(-int(3 * s) - 1, int(3 * s) + 2) / s) ** 2)
    n = len(k) // 2
    y = np.convolve(np.pad(y, n, "edge"), k / k.sum(), "valid")
    return lambda x: np.interp(x, g, y)


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Shape:
    def __init__(self, name):
        self.name, self.flat_back, self.crisp, self.old = name, False, 1, False
        self.__dict__.update(MODELS[name])
        big = self.L > 6
        self.hw = self.W / 2
        self._top, self._deck = curve(self.top, .1 if big else .05 * self.crisp), curve(self.deck, .12 * self.crisp)
        self._sill = curve(self.sill, .06)
        self.G = max(y for _, y in self.top) - np.interp(0, *zip(*self.deck))
        self.H1 = self.H + .03

    def top_at(self, x): return self._top(x)
    def deck_at(self, x): return np.minimum(self._deck(x), self._top(x) - .02)
    def low_at(self, x):
        y = self._sill(x)
        for c in (self.front, self.back):
            d = np.clip(self.arch ** 2 - (np.asarray(x) - c) ** 2, 0, None)
            y = np.maximum(y, np.where(d > 0, self.wheel + np.sqrt(d), 0))
        return y
    def half_at(self, x):
        c = self.corner
        d = np.clip((np.abs(x) - (self.L / 2 - c)) / c, 0, .995) * (np.asarray(x) > 0 if self.flat_back else 1)
        return self.hw - c * (1 - np.sqrt(1 - d * d))
    def edge_at(self, x):
        """Where the side windows end and the roof (or the windscreen, or the bonnet) begins: z, y."""
        g = self.top_at(x) - self.deck_at(x)
        k = np.clip((g - .1) / (self.G - .1), 0, 1)
        base = np.minimum(self.gw, self.half_at(x) - .075)
        return base - (self.gw - self.rw) * k, self.deck_at(x) + g * (.45 + .48 * k)
    def bend(self, p):
        """Bows and rakes the two ends."""
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        l = self.L / 2
        out = np.array(p, float)
        for s, prof in ((1, self.nose), (-1, self.tail)):
            reach = 1.3 if self.flat_back else .5 if self.L > 3 else .35
            w = smoothstep(l - reach, l, s * x)
            out[..., 0] += s * w * (curve(prof, .04)(y) - self.bow * (z / self.hw) ** 2 * (1 if s > 0 else 0 if self.flat_back else .45))
        return out

    def surf(self, x, f):
        """A point of the upper side, f from the middle (0) to the edge of the glass or roof (1)."""
        z, y = self.edge_at(x)
        t = self.top_at(x)
        return self.bend(np.array([x, t - (t - y) * abs(f) ** 2.6, z * f], float))
    def flank(self, x, f):
        """A point of the side windows, f from the shoulder (0) up to the roof (1)."""
        z, y = self.edge_at(x)
        d = self.deck_at(x)
        return self.bend(np.array([x, d + (y - d) * f, min(self.gw, self.half_at(x) - .055) * (1 - f) + z * f], float))

    def ring(self, x):
        """The right half of a section, from the middle of the floor to the middle of the roof."""
        lo, dk, tp, hw = float(self.low_at(x)), float(self.deck_at(x)), float(self.top_at(x)), float(self.half_at(x))
        ez, ey = map(float, self.edge_at(x))
        flare = .018 * max([float(smoothstep(self.arch + .12, self.arch, abs(x - c))) for c in (self.front, self.back)]) if self.L < 6 else 0
        side = max(dk - .05, lo + .06)
        tuck = .035 * (1 - flare / .018) if self.L < 6 else .01
        base = min(self.gw, hw - .055)
        p = [(0, lo), (hw - .2, lo), (hw - tuck - .012, lo), (hw + flare - tuck * .8, lo + .02), (hw + flare * .8, lo + (side - lo) * .38), (hw + flare * .3, lo + (side - lo) * .7),
             (hw - .012, side), (max(base, hw - .04), max(dk - .01, side + .01)), (base, max(dk + .006, side + .02))]
        bz, by = p[-1]
        ey = max(ey, by + .004)
        for t in (.45, .85): p.append((bz + (ez - bz) * t + .014 * np.sin(t * np.pi) * min(1, (ey - by) / .3), by + (ey - by) * t))
        p.append((ez, ey))
        tp = max(tp, ey + .004)
        for t in (.88, .6, .3, 0): p.append((ez * t, tp - (tp - ey) * t ** 2.6))
        return np.array([(x, y, z) for z, y in p])

    def fine(self):
        """The right half as a net of points, 1 to 3 cm apart and with rounded edges: (rows, points, 3).
        tools/models/refine.py thins it out."""
        l, car = self.L / 2, self.L < 6
        xs = list(np.arange(-l, l, .03 if car else .07)) + [l] + [e * (l - self.corner * (1 - np.cos(a))) for e in (1, -1) for a in np.linspace(0, np.pi / 2, 9)]
        for c in (self.front, self.back):
            if abs(c) < l: xs += list(c + self.arch * np.sin(np.linspace(-np.pi / 2, np.pi / 2, 33))) + [c - self.arch - .008, c + self.arch + .008]
        xs = np.unique(np.round([x for x in xs if -l <= x <= l], 4)); xs = xs[np.concatenate([[True], np.diff(xs) > .002])]
        rows = [self.fine_ring(x) for x in xs]
        out = [self.bend(r) for r in rows]
        # The ends: the last section, drawn together towards a middle line.
        for r, first in ((rows[0], True), (rows[-1], False)):
            cap = []
            for f in np.linspace(1, 0, 15)[1:]: q = r.copy(); q[:, 2] *= f; cap.append(self.bend(q))
            out = cap[::-1] + out if first else out + cap
        return np.array(out)
    FLOOR = 10                 # so many strips of fine_ring are the floor and its edge
    GLASS = (33, 41)           # where the side windows begin and end in it
    def fine_ring(self, x):
        p = self.ring(x)[:, 1:]; y, z = p[:, 0], p[:, 1]
        def along(q, n, a=0., b=0.):
            """n points along a line, a and b left out at its ends."""
            q = np.array(q, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); t = np.linspace(min(a, d[-1] * .4), d[-1] - min(b, d[-1] * .4), n)
            return np.stack([np.interp(t, d, q[:, i]) for i in (0, 1)], 1)
        def bow(q, n):         # a soft line through a few points
            q = np.array(q, float); t = np.linspace(0, len(q) - 1, n); k = np.clip(t.astype(int), 0, len(q) - 2); f = (t - k)[:, None]
            m = np.gradient(q, axis=0); return (2 * f ** 3 - 3 * f ** 2 + 1) * q[k] + (f ** 3 - 2 * f ** 2 + f) * m[k] + (3 * f ** 2 - 2 * f ** 3) * q[k + 1] + (f ** 3 - f ** 2) * m[k + 1]
        hard = .6 if self.old else 1.
        (by, bz), (ey, ez), t = p[8], p[11], np.linspace(0, 1, 9)
        glass = np.stack([by + (ey - by) * t, bz + (ez - bz) * t + .014 * np.sin(t * np.pi) * min(1, (ey - by) / .3)], 1)
        tp, t = y[-1], np.linspace(1, 0, 17); roof = np.stack([tp - (tp - ey) * t ** 2.6, ez * t], 1)
        parts = [(p[:3], 4), (p[2:4], 2), (bow(p[3:7], 25), 11), (p[6:9], 4), (glass, 7), (roof, 13)]
        cut = [.01, .008, .022 * hard, .008, .035 * hard]
        out = []
        for i, (q, n) in enumerate(parts):
            s = along(q, n, cut[i - 1] if i else 0, cut[i] if i < len(cut) else 0)
            if out:            # round the corner between the two
                a, c, b = out[-1][-1], np.asarray(q[0]), s[0]; out.append(np.array([a * (1 - k) ** 2 + 2 * c * k * (1 - k) + b * k * k for k in (.25, .5, .75)]))
            out.append(s)
        q = np.concatenate(out); return np.column_stack([np.full(len(q), x), q])


def to_view(s, view, x, y, z):
    """Metres to pixels of the sheet."""
    vx, vy, w, h = VIEWS[view]
    w -= 2 * MARGIN; h -= 2 * MARGIN
    x, y, z = np.asarray(x, float), np.asarray(y, float), np.asarray(z, float)
    W = s.W + .06
    if view == "side": u, v = x / s.L + .5, 1 - y / s.H1
    elif view == "top": u, v = x / s.L + .5, z / W + .5
    elif view == "front": u, v = .5 - z / W, 1 - y / s.H1
    else: u, v = .5 + z / W, 1 - y / s.H1
    return vx + MARGIN + u * w, vy + MARGIN + v * h
