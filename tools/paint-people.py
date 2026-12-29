#!/usr/bin/env python3
"""Paints skin and clothes of the people of the Godot game:  python3 tools/paint-people.py  (needs numpy and Pillow)

Everything is laid out in metres on the body of tools/build-people.py as it stands there, so a line drawn at
z = 1.2 is on the chest. Alpha says how much the colour of the person (skin, shirt, trousers) comes through.
  people_faces.webp   4 x 8 faces seen from the front, 0-7 men, 8-15 women, then the people of the story. Irises, glints and
                      eyelids are left to shaders/person.gdshader, which looks around and blinks
  people_tops.webp    8 tops, front above back
  people_limbs.webp   4 trousers, front and back side by side, above 4 sleeves unrolled"""
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "godot/assets/textures"
A = np.array
rng = np.random.default_rng(7)


def seed(n):
    global rng; rng = np.random.default_rng(int(n))
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def bell(x, w): return np.exp(-(x / w) ** 2)
def noise(h, w, cy, cx):
    """Smooth noise from -1 to 1 with cy x cx lumps."""
    g = rng.uniform(-1, 1, (int(cy) + 3, int(cx) + 3)); y = np.linspace(0, cy, h, endpoint=False); x = np.linspace(0, cx, w, endpoint=False)
    iy, ix = y.astype(int), x.astype(int); fy = y - iy; fx = x - ix; fy = (fy * fy * (3 - 2 * fy))[:, None]; fx = (fx * fx * (3 - 2 * fx))[None]
    a, b, c, d = (g[np.ix_(iy + i, ix + j)] for i in (0, 1) for j in (0, 1))
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


class Cell:
    """A picture of the plane y (to the right) and z (up), in metres."""
    def __init__(self, w, h, y0, y1, z0, z1, ss=2):
        self.ss, self.w, self.h = ss, w, h; W, H = w * ss, h * ss; self.px = (y1 - y0) / W
        self.y, self.z = np.meshgrid(y0 + (np.arange(W) + .5) * (y1 - y0) / W, z1 - (np.arange(H) + .5) * (z1 - z0) / H)
        self.c = np.ones((H, W, 4))
    def on(self, d, soft=0): return step(max(soft, self.px), -max(soft, self.px), d)      # inside a shape, d < 0
    def shade(self, k, f): f = np.asarray(f); k = np.asarray(k)[..., None]; self.c[..., :3] *= 1 + (f - 1) * k     # darkens what is there
    def paint(self, k, rgb, dye=0.):                                                  # own colour, sRGB
        k = np.asarray(k)[..., None]; self.c += (A([*rgb, dye]) - self.c) * k
    def line(self, pts, r):                                                           # distance to a line through points
        d = np.full(self.y.shape, 9.)
        for (y0, z0), (y1, z1) in zip(pts[:-1], pts[1:]):
            a, b = y1 - y0, z1 - z0; t = np.clip(((self.y - y0) * a + (self.z - z0) * b) / (a * a + b * b + 1e-12), 0, 1)
            d = np.minimum(d, np.hypot(self.y - y0 - t * a, self.z - z0 - t * b))
        return d - r
    def box(self, y, z, hy, hz, r=0.): return np.hypot(np.maximum(np.abs(self.y - y) - hy + r, 0), np.maximum(np.abs(self.z - z) - hz + r, 0)) + np.minimum(np.maximum(np.abs(self.y - y) - hy + r, np.abs(self.z - z) - hz + r), 0) - r
    def stitch(self, pts, k=.35, w=.0012): self.shade(self.on(self.line(pts, w)) * k, .35)
    def done(self): return np.clip(self.c.reshape(self.h, self.ss, self.w, self.ss, 4).mean((1, 3)), 0, 1)


# ---------- faces ----------
def face(q):
    seed(q.get('brow', 1) * 1000 + q.get('eye', 1) * 100 + q.get('age', 0) * 10)
    c = Cell(384, 384, -.1, .1, -.12, .10); y, z = c.y, c.z; m = np.abs(y); H, W = y.shape
    age, she = q.get("age", 0.), q.get("she", False)
    n1, n2, n3 = noise(H, W, 9, 9), noise(H, W, 30, 30), noise(H, W, 190, 190)
    c.shade(np.clip(.5 + .5 * n1, 0, 1) * .5, [.95, .90, .89]); c.shade(np.clip(n2, 0, 1) * .35, [.93, .88, .87]); c.shade(np.clip(n3, 0, 1), [.955, .94, .94])
    # Blood under the skin: cheeks, nose, chin; bone under it: brow and bridge of the nose.
    rosy = q.get("rosy", .5)
    c.shade(bell(np.hypot(m - .043, (z + .030) * 1.1), .026) * rosy, [1.0, .855, .835]); c.shade(bell(np.hypot(m * .9, z + .027), .014) * (.35 + .3 * rosy), [1.0, .85, .82]); c.shade(bell(np.hypot(m, z + .094), .017) * .25, [1.0, .82, .80])
    c.shade(bell(m, .010) * bell(z - .004, .024) * .8, 1.06); c.shade(bell(np.hypot(m * .8, z - .055), .03) * .6, 1.04)
    # Hollows: sockets, sides of the nose, below cheekbones, lip and chin.
    c.shade(bell(np.hypot((m - .0175) / 1.1, (z - .012) / 1.5), .0085) * .30, [.74, .64, .62])
    c.shade(bell(np.hypot(m - .0315, (z - .0145) * 1.6), .0135) * .25, [.80, .70, .68])
    c.shade(bell(m - .0145 - .0045 * step(.0, -.03, z), .0045) * step(.012, -.012, z) * step(-.040, -.030, z) * .30, [.78, .67, .63])
    c.shade(bell(m - .053 + .25 * (z + .055), .014) * bell(z + .055, .022) * ((.04 + .16 * age) if she else (.10 + .22 * age)), [.76, .66, .63])
    c.shade(bell(z + .0425, .007) * bell(m, .0045) * .35, [.80, .70, .68]); c.shade(bell(z + .0815, .006) * bell(m, .016) * .42, [.72, .62, .60])
    # Nostrils and wings.
    d = np.hypot((m - .0072 - .10 * (z + .035)) / 1.35, z + .0355) - .0024; c.shade(c.on(d, .0011) * .95, [.24, .13, .11])
    c.shade(bell(np.hypot(m - .0130, (z + .029) * .85) - .0064, .0014) * step(.0125, .0190, m) * step(-.036, -.028, z) * .32, [.66, .53, .50])
    # Eyes: an almond between two lids. Sclera without dye, that is how the shader finds it.
    e = q.get("eye", 1.); ey = m - .0315; ez = z - .004 - .045 * ey * (1 + q.get("cat", 0.)); hw = .0142 * e
    t = np.clip(ey / hw, -1, 1); up_ = .0062 * e * (1 - np.abs(t) ** 2.3) * (1 + .12 * t); lo = -.0044 * e * (1 - np.abs(t) ** 2.0) * (1 + .25 * t)
    inside = np.maximum(np.maximum(ez - up_, lo - ez), np.abs(ey) - hw)
    if q.get("shadow"): c.paint(bell(np.hypot(ey - .001, (ez - .0095) * 1.5), .012) * .55 * (ez > 0), q["shadow"], .35)
    c.shade(bell(np.hypot(ey * .7, ez + .0125), .006) * (.22 + .35 * age), [.76, .66, .67])                          # rings under the eyes
    c.shade(bell(ez - up_ - .0043 - .0008 * t, .0011) * step(1.12, .9, np.abs(ey / hw)) * (.55 + .2 * age), [.50, .37, .34])     # crease of the lid
    c.shade(bell(ez - lo + .0012, .0010) * step(1.0, .8, np.abs(t)) * .25, [1.05, .70, .66])
    k = c.on(inside); c.paint(k, (.93, .915, .895)); c.shade(k * step(up_ - .0052, up_, ez) * .8, [.46, .44, .46]); c.shade(k * step(.75, 1.0, np.abs(t)) * .5, [.96, .70, .66])
    c.paint(c.on(np.hypot(ey + hw * .96, ez + .0002) - .0017), (.80, .52, .48), .25)                                  # inner corner
    lash = q.get("lash", .5 if not she else 1.)
    c.shade(c.on(np.maximum(np.abs(ez - up_ - .0003) - .0005 - .0004 * lash * (.55 + .45 * t), np.abs(ey) - hw * 1.02)) * (.6 + .4 * lash), [.10, .075, .07]); c.c[..., 3] = np.maximum(c.c[..., 3], 0)
    c.shade(c.on(np.maximum(np.abs(ez - lo) - .0005, np.abs(ey) - hw)) * (.25 + .35 * lash), [.25, .17, .16])
    if she:                                                                       # lashes at the outer corner
        for i in range(5):
            a = .15 + .22 * i; o = (.0315 + hw * (.45 + .13 * i)); b = .004 + .006 * e * (1 - (.45 + .13 * i) ** 2.3) + .045 * hw * .8
            for s in (-1, 1): c.shade(c.on(c.line([(s * o, b), (s * (o + .0035 * np.sin(a + .5)), b + .0036 * np.cos(a))], .0003)) * .8 * lash, [.12, .09, .08])
    # Eyebrows of single hairs.
    th, arch, by = q.get("brow", 1.), q.get("arch", .4), .0265 + q.get("lift", 0.)
    bt = np.clip((m - .0125) / .0365, 0, 1); mid = by + .0052 * arch * np.sin(np.pi * bt ** 1.3) * 1.6 - .0032 * bt ** 2.2 + q.get("frown", 0.) * .004 * (bt - .3)
    wid = .0040 * th * (1 - .62 * bt ** 1.6); d = np.maximum(np.abs(z - mid) - wid, np.maximum(.0118 - m, m - .0492))
    hair = .5 + .5 * np.sin((m * 1.0 + (z - mid) * (-.5 + 1.5 * bt)) * 2400 + 3 * noise(H, W, 40, 60)); body = step(.0022, -.0016, d + .0010 * noise(H, W, 90, 120))
    c.shade(body * (.62 + .38 * hair) * q.get("dark", .88), A([.24, .17, .14]) if not q.get("grey") else A([.72, .72, .74]))
    # Mouth.
    fu, mw = q.get("lips", 1.), .0225 * q.get("mouth", 1.); s = np.clip(m / mw, 0, 1); ml = -.0650 + .0022 * s ** 2 * (1 + q.get("smile", .4) * 1.6) - .0009 * bell(m, .004)
    top = ml + .0052 * fu * (1 - s ** 1.7) * (1 - .22 * bell(m, .0028)) * (1 + .10 * bell(m - .0055, .003)); bot = ml - .0078 * fu * (1 - s ** 2.2)
    d = np.maximum(np.maximum(z - top, bot - z), m - mw); lip = q.get("lipstick"); soft = .0007 if lip else .0012
    if lip: c.paint(c.on(d, soft) * .82, lip, .30)
    else: c.shade(c.on(d, soft) * .85, [.93, .60, .57] if she else [.90, .67, .63])
    c.shade(c.on(d, .001) * (z > ml) * .4, .74); c.shade(c.on(d, .001) * bell(np.hypot(m * .45, z - (ml + bot) / 2), .0024) * .7, 1.22 if lip else 1.12); c.shade(c.on(d, .001) * np.clip(np.sin(y * 5200 + 2 * n2), 0, 1) * .22, .75)
    c.shade(c.on(np.maximum(np.abs(z - ml) - .0007, m - mw * 1.03)) * .92, [.32, .17, .16]); c.shade(bell(np.hypot(m - mw * 1.04, z - ml - .0005), .0030) * .45, [.58, .45, .43]); c.shade(bell(z - bot + .0022, .0022) * step(mw, mw * .5, m) * .35, [.70, .60, .58])
    # Drawn with a brush: shadows with an edge, creases of ink. Women get less of it, nobody hollow cheeks.
    ink = q.get("ink", .55 if she else 1.); rough = .0006 * n2 + .0003 * n3; tone_ = A([.70, .56, .53])
    def plane(d, k): c.shade(c.on(d + rough, .0009) * k * ink, tone_)
    def crease(pts, w, k):
        for s in (-1, 1):
            P = A(pts) * A([s, 1]); d = np.full(y.shape, 9.); n = len(P) - 1
            for i in range(n):
                a_, b_ = P[i], P[i + 1]; v = b_ - a_; u = np.clip(((y - a_[0]) * v[0] + (z - a_[1]) * v[1]) / (v @ v), 0, 1); r_ = w * np.sin(np.pi * np.clip((i + u) / n * .86 + .07, 0, 1)) ** .8
                d = np.minimum(d, np.hypot(y - a_[0] - u * v[0], z - a_[1] - u * v[1]) - r_)
            c.shade(c.on(d + rough * .5, .0004) * k * ink, [.20, .12, .11])
    plane(np.maximum(np.maximum(np.hypot((m - .0185) / 1.15, (z - .0135) / .95) - .0092, inside * -1), z - mid + .003), .26)           # between the brow and the eye
    plane(np.maximum(np.maximum(np.abs(y + .0105) - .0042 - .10 * np.clip(-z, 0, .03), -.030 - z), z - .012), .30)                        # one side of the nose
    plane(np.maximum(np.maximum(z + .0365 - .0030 * bell(m, .006), -.0465 - z - .25 * m), m - .0135), .42)                               # under the nose
    plane(np.maximum(np.maximum(z - bot + .0012, bot - .0062 - z + .012 * m), m - .0125), .40)                                           # under the lip
    plane(np.maximum(z + .1005 - .55 * np.maximum(0, m - .016), -m), .45)                                                               # under the jaw
    crease([(.0165, .0125), (.0245, .0152), (.0345, .0155), (.0445, .0105)], .00060, .70)                                                # lid
    crease([(.0215, -.0055), (.0275, -.0098), (.0345, -.0108)], .00040, .28 + .45 * age)                                                 # below the eye
    crease([(.0178, -.0235), (.0196, -.0295), (.0180, -.0345)], .00040, .40)                                                             # wing of the nose
    crease([(.0190, -.0345), (.0238, -.0450), (.0275, -.0560)], .00050 + .0006 * age, (.10 if she else .26) + .60 * age)
    crease([(.0120, -.0800), (.0060, -.0826), (.0, -.0832)], .00055, .38)
    if q.get("frown", 0) > .3 or age > .5: crease([(.0050, .0180), (.0042, .0250), (.0056, .0325)], .00055, .55)
    # Age: forehead, crow's feet, from the nose to the corners of the mouth.
    fold = c.line([(.0185, -.030), (.0245, -.044), (.0295, -.060)], .0) if True else 0; fold = np.minimum(fold, c.line([(-.0185, -.030), (-.0245, -.044), (-.0295, -.060)], .0))
    c.shade(bell(fold, .0022) * (.08 + .30 * age), [.62, .50, .47]); c.shade(bell(fold, .008) * .3 * age, [.8, .72, .70])
    if age > .25:
        for i, h in enumerate((.044, .054, .064)): c.shade(bell(z - h - .0016 * np.sin(y * 60 + i) - .03 * m * m / .05, .0012) * step(.05, .03, m) * .45 * age, [.55, .43, .40])
        for a in (-.5, 0, .5): 
            for s in (-1, 1): c.shade(bell(c.line([(s * .0485, .004 + .004 * a), (s * .060, .005 + .016 * a)], 0), .0009) * .45 * age, [.55, .43, .40])
        for s in (-1, 1): c.shade(bell(c.line([(s * .0052, .021), (s * .0042, .034)], 0), .0011) * .4 * age, [.55, .43, .40])
    # Stubble: dark hairs over a cool shadow.
    st = q.get("stubble", 0.)
    if st:
        a = np.interp(m, [0, .02, .035, .05, .07], [-.048, -.047, -.062, -.050, -.012]); k = step(.013, -.013, z - a + .003 * n2) * (1 - c.on(d, .002)) * (1 - .55 * bell(np.hypot(m - .008, z + .076), .006))
        c.shade(k * st * .55, [.66, .67, .70]); c.shade(k * st * (rng.random((H // 2, W // 2)).repeat(2, 0).repeat(2, 1) > .70) * .38, [.36, .35, .36])
    for i in range(int(q.get("freckles", 0))):
        yy = rng.normal(0, .032); zz = rng.normal(-.012, .012); r = rng.uniform(.0004, .0012); c.shade(c.on(np.hypot(y - yy, z - zz) - r, .0005) * rng.uniform(.2, .6), [.68, .46, .36])
    if q.get("mole"): yy, zz = q["mole"]; c.shade(c.on(np.hypot(y - yy, z - zz) - .0012, .0004) * .85, [.35, .22, .18])
    if q.get("scar"): c.shade(bell(c.line(q["scar"], 0), .0011) * .65, [1.10, .80, .76]); c.shade(bell(c.line(q["scar"], 0) - .0016, .0008) * .4, [.72, .58, .56])
    # Out to the sides, where the skin of the rest of the head goes on.
    if q.get("plaster"): yy, zz = q["plaster"]; d = c.box(yy, zz, .0105, .0040, .0025); c.shade(c.on(d - .0010, .001) * .5, .5); c.paint(c.on(d), (.93, .80, .62)); c.shade(c.on(c.box(yy, zz, .0040, .0034, .001)) * .5, [.86, .78, .72])
    for yy, zz, r_ in q.get("oil", []): c.shade(c.on(np.hypot((y - yy) * .8 + .2 * (z - zz), (z - zz) * 1.4) - r_ + .0022 * n2, .0010) * .75, [.30, .27, .26])
    edge = np.maximum(step(.066, .090, m), step(-.092, -.112, z))[..., None] * 1.; c.c = c.c * (1 - edge) + A([.97, .95, .945, 1]) * edge
    return c.done()
FACES = [dict(stubble=.35, brow=1.1, arch=.25), dict(stubble=.8, brow=1.3, arch=.1, frown=1., smile=.0), dict(age=.75, brow=1.1, grey=False, rosy=.6, smile=.2), dict(eye=1.05, brow=.95, freckles=60, rosy=.8, smile=.9),
         dict(age=1., grey=True, brow=1.25, rosy=.7, stubble=.25, lift=-.001), dict(brow=1.35, arch=.5, lips=1.25, stubble=.5), dict(stubble=.15, brow=.9, lips=1.1, eye=.94, cat=.8, smile=.6), dict(stubble=1., brow=1.2, frown=.7, age=.35, scar=[(.036, .038), (.044, -.014)], smile=0),
         dict(she=True, brow=.62, arch=.8, lips=1.15, eye=1.10, rosy=.8, smile=.8), dict(she=True, brow=.6, arch=.95, lips=1.3, eye=1.12, lipstick=(.62, .10, .13), lash=1.3, rosy=.6), dict(she=True, brow=.65, arch=.7, eye=1.08, freckles=120, rosy=1., smile=.7), dict(she=True, brow=.75, arch=.9, lips=1.4, eye=1.1, lash=1.2, mole=(.021, -.052), shadow=(.42, .28, .40), lipstick=(.60, .27, .28)),
         dict(she=True, age=.7, brow=.55, arch=.8, lips=.9, rosy=.8, smile=.5, lipstick=(.66, .30, .30)), dict(she=True, brow=.7, arch=.5, cat=1., eye=1.06, lips=1.1, smile=.4), dict(she=True, brow=.55, arch=1.1, lips=1.2, eye=1.15, shadow=(.22, .30, .42), lash=1.4, lipstick=(.45, .08, .20), lift=.001), dict(she=True, age=1., grey=True, brow=.6, arch=.6, lips=.8, rosy=.9, smile=.7),
         # The story, in the order of Cast.FACES: Mika, Rosa, Mira, Viktor; Kessler, Ama, Dex, Yasmin; Bo, Brandt, Harms, Pfeil; Edda, Krall, Thal, Emil.
         dict(brow=1.15, arch=.35, stubble=.30, smile=.35, lips=1.0, eye=1.04, frown=.15, plaster=(-.043, -.027)), dict(she=True, age=.72, grey=True, brow=.72, arch=.35, lips=.85, rosy=.55, smile=.1, frown=.4),
         dict(she=True, brow=.80, arch=.35, lips=1.0, eye=1.08, smile=.0, rosy=.25, shadow=(.45, .36, .46), lash=.9), dict(age=.80, grey=True, brow=.9, arch=.5, lips=.8, rosy=.3, smile=.15, eye=.96),
         dict(age=.85, grey=True, brow=1.5, arch=.15, rosy=.95, stubble=.45, smile=.4, oil=[(.046, -.020, .007), (.052, -.029, .004)]), dict(she=True, brow=.85, arch=.6, lips=1.35, eye=1.10, smile=.5, rosy=.3, oil=[(-.048, -.018, .006)]),
         dict(brow=1.1, arch=.65, lips=1.3, eye=1.08, smile=1.3, stubble=.2), dict(she=True, brow=.9, arch=.75, lips=1.25, eye=1.06, cat=.5, lipstick=(.58, .13, .24), lash=1.25, mole=(.024, -.050), smile=.3),
         dict(brow=1.3, arch=.6, rosy=.9, freckles=50, smile=.3, age=.3, lift=.001), dict(she=True, age=.42, brow=.62, arch=.45, lips=.85, rosy=.2, smile=-.1, shadow=(.44, .38, .42), lipstick=(.58, .30, .30)),
         dict(she=True, age=.50, grey=True, brow=.78, arch=.3, lips=.9, rosy=.35, smile=.0, frown=.8), dict(age=.55, brow=1.0, arch=.8, rosy=.8, smile=-.3, lips=.9, lift=.0015, stubble=.12),
         dict(she=True, age=1., grey=True, brow=.55, arch=.7, lips=.8, rosy=1., smile=1.0, lipstick=(.70, .38, .38)), dict(age=.50, brow=.95, arch=.05, frown=.9, rosy=.1, smile=-.4, lips=.75, eye=.92, stubble=.2),
         dict(she=True, age=.28, brow=.6, arch=.9, lips=1.0, eye=1.08, lipstick=(.68, .14, .17), lash=1.2, smile=1.2, rosy=.5), dict(age=.95, grey=True, brow=1.4, arch=.3, rosy=.6, smile=.4, oil=[(.030, .050, .008), (-.050, -.012, .006)])]


# ---------- cloth ----------
def folds(c, amount, streaks=(), scale=1.):
    """Soft folds: a height that light falls on from above; streaks: (y, z, angle, length, width, height)."""
    H, W = c.y.shape; g = noise(H, W, 7 * scale, 3 * scale) * .6 + noise(H, W, 15 * scale, 5 * scale) * .35
    for y, z, a, l, w, h in streaks:
        u = (c.y - y) * np.cos(a) + (c.z - z) * np.sin(a); v = -(c.y - y) * np.sin(a) + (c.z - z) * np.cos(a); v = v + 1.2 * u * u
        g += h * bell(u, l) * (bell(v, w) - .6 * bell(v - 1.7 * w, w))
    d = -np.gradient(g, axis=0) * .8 + np.gradient(g, axis=1) * .45; d = d / (np.percentile(np.abs(d), 98) + 1e-9)
    c.shade(np.ones_like(d), (1 + amount * np.clip(d, -1.3, 1.1))[..., None]); c.shade(np.clip(noise(H, W, H // 3, W // 3), 0, 1) * .5, .94)
def top(kind, back):
    seed(100 + kind * 2 + back)
    c = Cell(256, 384, -.21, .21, .84, 1.54); y, z = c.y, c.z; m = np.abs(y); s = 1 if not back else -1
    pits = [(q * .135, 1.33, q * .75, .06, .009, 1.) for q in (-1, 1)] + [(q * .11, 1.29, q * .55, .06, .008, .7) for q in (-1, 1)]; waist = [(q * .06, h, q * .22, .08, .010, .8) for q, h in ((-1, 1.02), (1, 1.05), (-1, .97), (1, .985))]
    folds(c, {0: .13, 1: .15, 2: .15, 3: .14, 4: .13, 5: .15, 6: .11, 7: .08}[kind], pits + waist)
    c.shade(bell(c.y, .05) * bell(z - 1.27, .06) * (.12 if not back else .0), .8)
    if back: c.shade(bell(y, .008) * step(1.0, 1.15, z) * .22, .75); c.shade(sum(bell(np.hypot((y - q * .075), (z - 1.33) * .55), .045) for q in (-1, 1)) * .10, 1.25)
    for q in (-1, 1): c.stitch([(q * .055, 1.505), (q * .165, 1.462)], .3)                                              # shoulder
    hem = lambda h: (c.stitch([(-.21, h), (.21, h)], .45), c.shade(step(h - .03, h - .012, z) * step(h + .001, h - .004, z) * .25, .85))
    def ribs(z0, z1, k=.35): c.shade(step(z0 - .002, z0 + .002, z) * step(z1 + .002, z1 - .002, z) * (.5 + .5 * np.sin(y * 900)) * k, .55); c.stitch([(-.21, z1), (.21, z1)], .5, .0016)
    def zip_(z0, z1, col=(.62, .63, .65)):
        c.shade(c.on(c.box(0, (z0 + z1) / 2, .011, (z1 - z0) / 2), .001) * .55, .55); k = c.on(c.box(0, (z0 + z1) / 2, .0036, (z1 - z0) / 2)); c.paint(k, col); c.shade(k * (np.sin(z * 1700) > 0) * .7, .45); c.paint(c.on(c.box(0, z1 - .018, .0042, .010, .002)), (.75, .76, .78))
    def button(yy, zz, r=.0048, col=(.86, .84, .78)): d = np.hypot(y - yy, z - zz); c.shade(bell(np.hypot(y - yy, z - zz + .002), r * 1.5) * .5, .5); c.paint(c.on(d - r), col); c.shade(c.on(np.abs(d - r * .62) - .0006) * .5, .6)
    if kind == 0:
        hem(.925)
        if not back: c.shade(bell(np.hypot(y, (z - 1.50) * 1.0) - .098, .0025) * .5, .6)
    if kind in (1, 2):
        hem(.90); c.stitch([(-.17, 1.405), (.17, 1.405)], .35) if back else None
        if not back and kind == 1:
            c.stitch([(-.017, .84), (-.017, 1.5)], .5); c.stitch([(.017, .84), (.017, 1.5)], .5); c.shade(bell(y - .019, .004) * .4, .7)
            for i in range(7): button(0, .925 + .088 * i)
            c.stitch([(.055, 1.36), (.055, 1.275), (.0875, 1.262), (.12, 1.275), (.12, 1.36), (.055, 1.36)], .8, .0014); c.stitch([(.055, 1.345), (.12, 1.345)], .6)
        if not back and kind == 2:                                                            # open over a white shirt
            w = .032 + .050 * step(1.0, 1.47, z) + .010 * np.sin(z * 14); k = c.on(m - w); keep = c.c.copy()
            c.paint(k, (.92, .91, .88)); c.c[..., :3] *= 1 - (1 - np.clip(keep[..., :3], .6, 1.1)) * .55 * k[..., None]; c.shade(k * bell(m - w, .013) * .75, .45); c.stitch([(q, 1.0) for q in (9, 9.1)], 0)
            c.shade(bell(m - w - .012, .0013) * .6, .45); c.shade(bell(m - w - .001, .0012), 1.12)
            for i in range(6): button(w[int((1.54 - .95 - .085 * i) / .70 * c.y.shape[0]), 0] + .006, .95 + .085 * i, .004)
    if kind == 3:
        ribs(.90, .945)
        if not back:
            c.stitch([(-.085, .95), (-.115, 1.045), (-.075, 1.13), (.075, 1.13), (.115, 1.045), (.085, .95)], .9, .0018); c.shade(c.on(c.line([(-.115, 1.045), (-.075, 1.13)], .004), .002) * .4, .5); c.shade(c.on(c.line([(.115, 1.045), (.075, 1.13)], .004), .002) * .4, .5)
            for q, l in ((-1, 1.285), (1, 1.315)): p = [(q * .026, 1.47), (q * .030, 1.39), (q * .027, l)]; c.shade(c.on(c.line(p, .005), .003) * .45, .5); c.paint(c.on(c.line(p, .0028)), (.90, .89, .86)); c.paint(c.on(c.line([(q * .027, l), (q * .027, l - .012)], .0030)), (.55, .55, .57))
    if kind == 4:                                                                           # a print
        hem(.925)
        if not back:
            cy, cz, R = 0, 1.275, .066; r = np.hypot(y - cy, z - cz); k = c.on(r - R); worn = .86 + .14 * np.clip(noise(*y.shape, 60, 60) + .7, 0, 1)
            c.paint(k * worn, (.94, .70, .30)); hill = cz - .018 + .020 * np.sin((y + .02) * 70) + .012 * np.sin(y * 130 + 1); c.paint(k * c.on(z - hill) * worn, (.80, .28, .22)); hill2 = cz - .038 + .012 * np.sin(y * 90 + 2); c.paint(k * c.on(z - hill2) * worn, (.16, .22, .30))
            c.paint(c.on(np.abs(r - R - .006) - .0016) * worn, (.92, .90, .84))
            for i in range(9): hh = [.010, .014, .010, .014, .010, .014, .010, .012, .014][i]; c.paint(c.on(c.box(-.052 + .013 * i, 1.178, .0042, hh * .55, .001)) * worn, (.92, .90, .84))
        else: c.paint(c.on(c.box(0, 1.40, .045, .006, .001)) * .85, (.92, .90, .84))
    if kind == 5:
        ribs(.905, .955, .5); c.stitch([(-.21, 1.36), (.21, 1.36)], .45, .0015)
        if not back:
            zip_(.905, 1.50)
            for q in (-1, 1): c.stitch([(q * .075, 1.10), (q * .118, 1.00)], .95, .0024); c.shade(bell(c.line([(q * .080, 1.10), (q * .123, 1.00)], 0), .004) * .5, 1.18)
            c.stitch([(.065, 1.30), (.125, 1.31)], .9, .002); c.paint(c.on(c.box(.062, 1.302, .003, .006, .001)), (.7, .71, .73))
        else: c.stitch([(-.075, 1.36), (-.085, .955)], .35); c.stitch([(.075, 1.36), (.085, .955)], .35)
    if kind == 6:
        if not back:
            for q in (-1, 1):                                                                 # lapels
                p = [(q * .030, 1.50), (q * .090, 1.40), (q * .072, 1.385), (q * .080, 1.372), (q * .010, 1.20)]; c.shade(bell(c.line(p, 0), .0045) * .8, .42); c.stitch([(q * .040, 1.49), (q * .072, 1.385)], .5)
            c.stitch([(.012, .84), (.012, 1.20)], .95, .0020); c.shade(bell(y - .017, .006) * step(1.2, 1.18, z) * .5, .6)
            for q in (-1, 1):
                for h in (.93, 1.06, 1.17): button(q * .046, h, .0078, (.10, .08, .07))
                c.stitch([(q * .075, 1.00), (q * .145, 1.012)], .95, .0030)
        else: c.stitch([(0, .84), (0, 1.5)], .5); k = c.on(c.box(0, 1.095, .085, .017, .004)); c.shade(bell(c.box(0, 1.092, .085, .018, .004), .004) * .6, .5); button(-.072, 1.095, .007, (.10, .08, .07)); button(.072, 1.095, .007, (.10, .08, .07))
    if kind == 7:                                                                           # knitted, with cables
        row = np.sin(z * 1250 + np.abs(((y * 95) % 1) - .5) * 9); c.shade((.5 - .5 * row) * .55, .62); c.shade(bell(((y * 95) % 1) - .5, .10) * .35, .55); ribs(.90, .95, .5)
        for q in (-.075, 0, .075):
            a = np.sin(z * 95) * .0095; k = step(.021, .018, np.abs(y - q)); c.shade(k * .5, .82)
            for sg in (-1, 1): c.shade(k * bell(y - q - sg * a, .0055) * .9, 1.20); c.shade(k * bell(np.abs(y - q - sg * a) - .0085, .0018) * .7, .5)
    return c.done()
def trousers(kind, back):
    seed(200 + kind * 2 + back)
    c = Cell(128, 512, -.018, .202, .04, 1.04, 2); y, z = c.y - .092, c.z; m = np.abs(y)
    knee = [(.092 + q * .02, h, q * .35, .035, .007, 1.) for q, h in ((-1, .49), (1, .52), (-1, .545), (1, .465))] if not back else [(.092 + q * .015, h, q * .25, .04, .006, 1.4) for q, h in ((-1, .50), (1, .515), (-1, .535), (1, .48))]
    low = [(.092, h, q * .3, .04, .010, .9) for h, q in ((.10, 1), (.125, -1), (.155, 1))]; crotch = [(.06, h, -.6, .05, .008, .8) for h in (.86, .83, .80)]
    folds(c, [.15, .10, .16, .16][kind], knee + low + crotch, 1.)
    c.shade(bell(m - .080, .003) * .4, .6)
    if kind == 0:                                                                           # jeans
        c.shade(bell(y, .036) * bell(z - .70, .17) * .55, 1.42); c.shade(bell(y, .028) * bell(z - .49, .05) * .4, 1.35); c.shade(np.clip(noise(*y.shape, 200, 60), 0, 1) * .5, .80)
        for q in (-.080, .080): c.shade(c.on(np.abs(np.abs(y - q) - .003) - .0007) * (np.sin(z * 1500) > -.3) * .75, [1.5, 1.05, .55])
        if back: c.paint(c.on(np.abs(c.box(.098, .905, .034, .040, .008)) - .0010) * .7 * (np.sin((z + y) * 1300) > -.4), (.72, .50, .25), .3)
        else: c.shade(c.on(np.abs(np.hypot(c.y - .165, z - .985) - .052) - .0012) * .7, [1.5, 1.05, .55])
        c.stitch([(-.018, .058), (.202, .058)], .6)
    if kind == 1: c.shade(bell(y, .0022) * step(.10, .2, z) * step(.95, .8, z) * .6, 1.20 if not back else .8); c.shade(bell(y - .004, .003) * step(.1, .2, z) * .25, .8); c.stitch([(.135, .985), (.175, .885)] if not back else [(.06, .915), (.14, .915)], .9, .0018)
    if kind == 2: c.shade(step(.095, .088, z) * (.5 + .5 * np.sin(y * 900)) * .5, .55); c.stitch([(-.018, .093), (.202, .093)], .7); c.stitch([(.135, .985), (.170, .885)], .7, .0018)
    if kind == 3:
        c.shade(bell(c.box(.155, .60, .040, .068, .006), .003) * .7, .5); c.stitch([(.115, .645), (.195, .645)], .8, .0018); c.stitch([(-.018, .46), (.202, .46)], .35); c.stitch([(-.018, .575), (.10, .575)], .3); c.stitch([(.135, .985), (.170, .885)], .8, .002)
    return c.done()
def sleeve(kind):
    """Along the arm (right: the hand) and once around (from the front over the outside)."""
    seed(300 + kind); c = Cell(256, 512, -.08, .56, 0, 1); a, t = c.y, c.z; H, W = a.shape
    c.px = .0013; g = sum(h * bell(a - p - .012 * np.sin(2 * np.pi * (t * n + o)), w) for p, w, h, n, o in ((.20, .008, 1, 1, 0), (.235, .010, 1.2, 1, .3), (.265, .009, 1.2, 2, .1), (.30, .010, 1, 1, .6), (.34, .012, .7, 2, .4), (.03, .012, .8, 1, .2), (.07, .014, .6, 2, .7), (.44, .012, .6, 1, .1), (.49, .009, .9, 2, .3), (.515, .007, 1, 1, .8)))
    d = np.gradient(g, axis=1); d /= np.percentile(np.abs(d), 98); c.shade(np.ones_like(d), (1 + [.13, .15, .14, .08][kind] * np.clip(d, -1.2, 1.1))[..., None]); c.shade(np.clip(noise(H, W, 160, 90), 0, 1) * .5, .94)
    c.shade(bell(a - .012, .002) * .55, .55)                                                  # where it is sewn on
    if kind == 1: c.shade(bell(a - .478, .0016) * .8, .45); c.paint(c.on(np.hypot(a - .515, (t - .62) * .22) - .0045), (.86, .84, .78)); c.shade(bell(t - .60, .006) * step(.43, .44, a) * .7, .5)
    if kind == 2: c.shade(step(.468, .474, a) * (np.sin(t * 2 * np.pi * 38) * .5 + .5) * .5, .55); c.shade(bell(a - .468, .0018) * .7, .5)
    if kind == 3: c.shade((.5 - .5 * np.sin(a * 1250 + np.abs(((t * 22) % 1) - .5) * 9)) * .5, .62); c.shade(step(.48, .486, a) * (np.sin(t * 2 * np.pi * 34) * .5 + .5) * .5, .55)
    return c.done()


def save(name, im): p = Image.fromarray((im * 255 + .5).astype(np.uint8), "RGBA"); p.save(OUT / name, quality=94, method=6, exact=True, alpha_quality=100); return p
if __name__ == "__main__":
    rows = lambda L, n: np.concatenate([np.concatenate(L[i:i + n], 1) for i in range(0, len(L), n)], 0)
    with Pool() as pool:
        f = pool.map_async(face, FACES, 1); t = pool.starmap_async(top, [(k, b) for b in (False, True) for k in range(8)], 1); l = pool.starmap_async(trousers, [(k, b) for k in range(4) for b in (False, True)], 1); a = pool.map_async(sleeve, range(4), 1)
        save("people_faces.webp", rows(f.get(), 4)); save("people_tops.webp", rows(t.get(), 8)); save("people_limbs.webp", np.concatenate([rows(l.get(), 8), rows(a.get(), 4)], 0))
