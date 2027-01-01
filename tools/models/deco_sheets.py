"""The paint of the vehicles of Nocturne, with the pencils of sheets.py. Edges that follow the body (what is bonnet, what
is wing) come from asking the body itself: deco.Deco.seen."""
import numpy as np
from PIL import Image, ImageDraw
from shapes import SHEET, VIEWS
from sheets import Sheet, SS, GLASS
from deco import PATCH

CHROME, BLACK, BONE, RED, SEAM = (196, 199, 202), (17, 17, 19), (190, 172, 138), (150, 16, 14), (30, 31, 34)
W2 = (236, 236, 236)


def rounded(pts, r, k=5):
    out, n = [], len(pts)
    for i in range(n):
        a, b, c = (np.array(pts[(i + d) % n], float) for d in (-1, 0, 1)); u, w = a - b, c - b; lu, lw = np.linalg.norm(u), np.linalg.norm(w); q = min(r, lu * .45, lw * .45)
        p0, p1 = b + u / lu * q, b + w / lw * q; out += [tuple(p0 * (1 - t) ** 2 + b * 2 * t * (1 - t) + p1 * t * t) for t in np.linspace(0, 1, k)]
    return out
def dense(pts, k=6): return [tuple(np.array(a) + (np.array(b) - np.array(a)) * t) for a, b in zip(pts, pts[1:] + pts[:1]) for t in np.arange(k) / k]


class Paint(Sheet):
    def fill(self, test, col, dye=0):
        """Colours every place on the body for which test(x, y, z) holds (z from the middle outwards)."""
        for v, (x0, y0, w, h) in VIEWS.items():
            q = self.s.seen[v]; m = np.nan_to_num(test(q[..., 0], q[..., 1], np.abs(q[..., 2])), nan=0).astype(bool)
            m = Image.fromarray((m * 255).astype("u1")).resize((w * SS, h * SS), Image.BICUBIC).point(lambda a: 255 if a > 127 else 0)
            self.col.paste(tuple(col), (x0 * SS, y0 * SS), m); self.dye.paste(dye, (x0 * SS, y0 * SS), m)
    def window(self, view, pts, rim=CHROME):
        self.line(view, list(pts) + [pts[0], pts[1]], rim, .05 * max(1, (self.s.L / 4.6) ** .5), 0, mm=5); self.glass(view, pts)
    def over(self, pts):
        """A pane in the windscreen or at the back: points in the body's own metres, seen from above and from that end."""
        front = np.mean([p[0] for p in pts]) > self.s.mid
        for s in (1, -1):
            self.window("front" if front else "back", [(s * p[2], p[1]) for p in pts]); self.window("top", [(p[0], s * p[2]) for p in pts])
    def done(self, grime=.35):
        a, m, r = self.finish(grime); n = SHEET; k = np.ones((n, n), "f4")
        for v, (x0, y0, w, h) in VIEWS.items():
            o = self.s.seen[v][..., 3]; k[y0:y0 + h, x0:x0 + w] = np.where(np.isnan(o), 1, .34 + .66 * np.clip((o - .25) / .6, 0, 1))
        col, mask = np.asarray(a).astype("f4") * k[..., None], np.asarray(m).copy()
        y0 = n - 24
        for name, i in PATCH.items():
            c, d, l, g = {"paint": (W2, 255, 0, 0), "black": ((26, 27, 29), 0, 0, 0), "chrome": ((206, 208, 210), 0, 0, 0), "glass": (GLASS, 0, 0, 255), "rubber": ((17, 17, 18), 0, 0, 0), "lamp": ((250, 244, 226), 0, 255, 0), "red": ((168, 18, 16), 0, 230, 0), "bone": (BONE, 0, 0, 0)}[name]
            sl = np.s_[y0:, i * 128:(i + 1) * 128]; col[sl] = c; mask[sl] = (d, 20, g, 255 - l)
        return Image.fromarray(col.clip(0, 255).astype("u1")), Image.fromarray(mask, "RGBA"), r


def shell(s, c, r, p, q):
    """x on the skin of a lump of the draft, by y and z there: the front of it."""
    def at(y, z):
        k = max(0., 1 - abs((y - c[1]) / r[1]) ** q) ** (p / q); return c[0] + r[0] * max(0., k - abs(z / r[2]) ** p) ** (1 / p)
    return at


def car(s, roof=None, second=None, duty="", draw=None):
    """roof: the colour of cabin and bonnet, second: that of the wings (None: the paint of the vehicle)."""
    t = Paint(s); f = s.fit; cx, clen, chw, cz = s.cab; top = .86 + cz; s.mid = cx * f[0]; belt = .93 * f[1]
    X = lambda x: x * f[0]
    if second: t.fill(lambda x, y, z: y > -1, second)
    if roof: t.fill(lambda x, y, z: (y > belt) & (z < .80 * f[2]), roof)
    if s.box: pass
    side = lambda q: [(a * f[0], b * f[1]) for a, b in q]
    # Side windows, with the lines of the draft.
    za, zb = 1.10, top - .15; h = lambda z: (1 - ((z - .86) / cz) ** 2.5) ** .4 * clen
    A, B, n = cx + h(za) - .24, cx + h(zb) - .14, s.wins
    C, D = cx - h(za) + (.34 if n > 1 else .7), cx - h(zb) + .18
    if s.box: C, D = cx - .50, cx - .46
    lo, hi = (lambda k: A + (C - A) * k), (lambda k: B + (D - B) * k); doors = []
    for i in range(n):
        a, b, g = i / n, (i + 1) / n, .035
        t.window("side", side(rounded([(lo(a) - g, za), (hi(a) - g, zb), (hi(b) + g, zb), (lo(b) + g, za)], .11)))
        doors.append(lo(b))
    # Windscreen in two halves, a small window at the back.
    skin = shell(s, (cx, .86, 0), (clen, cz, chw), 2.7, 2.5); w = chw - .15
    t.over([(X(skin(y, z)), y * f[1], z * f[2]) for z, y in dense(rounded([(.03, 1.13), (w, 1.13), (w * .80, zb - .02), (.03, zb + .01)], .09))])
    if not s.box:
        q = [(X(2 * cx - skin(y, z)), y * f[1], z * f[2]) for z, y in dense(rounded([(-.40, 1.19), (.40, 1.19), (.33, zb - .05), (-.33, zb - .05)], .1))]
        t.window("back", [(p[2], p[1]) for p in q]); t.window("top", [(p[0], p[2]) for p in q])
    else:                                                     # two doors with a window each
        for z in (1, -1): t.window("back", rounded([(z * .08, 1.30), (z * .46, 1.30), (z * .42, 1.62), (z * .08, 1.66)], .1))
        t.seam("back", [(0, .6), (0, 1.85)]); t.seam("back", [(-.62, .6), (-.64, 1.5), (-.5, 1.82), (0, 1.90), (.5, 1.82), (.64, 1.5), (.62, .6)])
        for z in (1, -1): t.rect("back", z * .05, 1.10, z * .17, 1.14, CHROME, mm=8)
    # Doors: gaps from the belt down to the running board, a handle each.
    x0 = X(A + .16); y0 = .44 * f[1]
    t.seam("side", [(x0, za * f[1] - .03), (x0 + .03, .9 * f[1]), (x0, .62)])
    for i, d in enumerate(doors):
        d = X(d); low = y0 if i == 0 else .90 * f[1]
        t.seam("side", [(d, za * f[1] - .03), (d, low)]); t.rect("side", d + .05, .985 * f[1], d + .20, 1.01 * f[1], CHROME, mm=9)
        if n > 2 and i == 1: break
    # Three lines of chrome between the wings, and slots in the bonnet.
    a, b = X(s.wb[1] + .55), X(s.wb[0] - .62)
    for k in range(3): t.line("side", [(a + .07 * k, (.655 + .05 * k) * f[1]), (b - .13 * k, (.655 + .05 * k) * f[1])], CHROME, .016, 0, mm=5)
    hx0, hx1 = X(max(A + .36, cx + clen + .02)), X(s.nose - .62)
    for k in range(3): t.line("side", [(hx0 + .03 * k, (.975 + .035 * k) * f[1]), (hx1 - .1 * k, (.965 + .03 * k) * f[1])], BLACK, .014, 0, mm=-8)
    # Seen from above: the strip on the bonnet, its edges, the lid at the back, rubber on the running boards.
    front = X(s.nose) - .22; t.line("top", [(X(cx + clen) + .06, 0), (front, 0)], CHROME, .02, 0, mm=6)
    for z in (1, -1):
        t.seam("top", [(X(cx + clen) + .07, z * .40), (front - .05, z * .26)])
        for k in range(4): t.line("top", [(X(-1.05), z * (.80 + .030 * k) * f[2]), (X(1.05), z * (.80 + .030 * k) * f[2])], BLACK, .010, 0, mm=4)
        if not s.box: t.seam("top", [(X(s.wb[1] - .25), 0), (X(s.wb[1] - .25), z * .40), (X(-s.nose) + .30, z * .30), (X(-s.nose) + .16, z * .1), (X(-s.nose) + .16, 0)])
    if not s.box: t.rect("back", -.07, .80, .07, .84, CHROME, r=.02, mm=8)
    plate(t, "back", .56); plate(t, "front", .30)
    if draw: draw(t, s, X)
    return t.done()
def plate(t, view, y):
    t.rect(view, -.20, y - .06, .20, y + .06, (120, 118, 110), r=.01, mm=6); t.rect(view, -.19, y - .05, .19, y + .05, BLACK, r=.01, mm=4); t.text(view, 0, y, .062, "N 4-071", BONE)


def star(t, view, x, y, r, col=CHROME, core=BLACK):
    """The badge of the police: seven rays in a ring. The same from both sides, as the sheet is mirrored."""
    t.oval(view, x, y, r, r, col, mm=6); t.oval(view, x, y, r * .86, r * .86, core, mm=3)
    q = [(x + np.sin(a) * r * k, y + np.cos(a) * r * k) for a, k in zip(np.linspace(0, 2 * np.pi, 17)[:-1], [.78, .34] * 8)]; t.poly(view, q, col, mm=7); t.oval(view, x, y, r * .2, r * .2, core)
def police(t, s, X):
    star(t, "side", X(-.02) if s.L < 6 else 0, .86 * s.fit[1], .085)
    t.line("side", [(X(-1.0), .925 * s.fit[1]), (X(1.6), .925 * s.fit[1])], CHROME, .014, 0, mm=4)
def taxi(t, s, X):
    for i in range(18):
        for k in (0, 1): a = X(-1.25 + .125 * i); t.rect("side", a, (.905 + .03 * k) * s.fit[1], a + X(.0625), (.935 + .03 * k) * s.fit[1], (BLACK, BONE)[(i + k) % 2]); t.rect("side", a + X(.0625), (.905 + .03 * k) * s.fit[1], a + X(.125), (.935 + .03 * k) * s.fit[1], (BONE, BLACK)[(i + k) % 2])
def van(kind):
    def draw(t, s, X):
        f = s.fit[1]; a, b = X(-2.15), X(-.48); base = rounded([(a, 1.14 * f), (b, 1.14 * f), (b, 1.56 * f), (a + .1, 1.56 * f)], .09)
        if kind == "goods":
            t.poly("side", base, BONE, mm=2); t.line("side", base + base[:2], CHROME, .014, 0, mm=4); inner = rounded([(a + .05, 1.18 * f), (b - .04, 1.18 * f), (b - .04, 1.52 * f), (a + .14, 1.52 * f)], .07); t.line("side", inner + inner[:2], (70, 62, 48), .01, 0)
            x = (a + b) / 2                                     # a fan and bars: a trade without a name
            for k in np.linspace(-1.2, 1.2, 9): t.line("side", [(x + .05 * np.sin(k), (1.22 + .03 * np.cos(k)) * f), (x + .30 * np.sin(k), (1.22 + .26 * np.cos(k)) * f)], (74, 24, 20), .016, 0)
            for k in (-1, 1):
                for i in range(4): t.line("side", [(x + k * .36, (1.24 + .07 * i) * f), (x + k * (.72 - .06 * i), (1.24 + .07 * i) * f)], (74, 24, 20), .014, 0)
        else:
            x = (a + b) / 2 + .1                                # a red cross in a ring, lamps of milk glass along the top
            t.oval("side", x, 1.34 * f, .24, .24, CHROME, mm=5); t.oval("side", x, 1.34 * f, .225, .225, (226, 218, 198), mm=3)
            for w, h in ((.15, .05), (.05, .15)): t.rect("side", x - w, 1.34 * f - h, x + w, 1.34 * f + h, (150, 14, 14), mm=4)
            t.line("side", [(X(-2.5), 1.05 * f), (X(.0), 1.05 * f)], (150, 14, 14), .05, 0)
            for z in (1, -1):
                for w, h in ((.10, .034), (.034, .10)): t.rect("back", z * .27 - w, 1.0 - h, z * .27 + w, 1.0 + h, (150, 14, 14), mm=4)
    return draw


def ribs(t, x0, x1, ys, col=CHROME):
    for y in ys: t.line("side", [(x0, y - .012), (x1, y - .012)], (60, 61, 64), .03, 0, mm=0); t.line("side", [(x0, y), (x1, y)], col, .03, 0, mm=9)
def row(t, x0, x1, y0, y1, n, gap=.10, leave=()):
    w = (x1 - x0) / n
    for i in range(n):
        a, b = x0 + w * i + gap / 2, x0 + w * (i + 1) - gap / 2
        if not any(c - .7 < (a + b) / 2 < c + .7 for c in leave): t.window("side", rounded([(a, y0), (b, y0), (b, y1), (a, y1)], .14))
def leaves(t, x, y0, y1, half):
    for s in (-1, 1): t.window("side", rounded([(x + s * .05, y0 + .25), (x + s * (half - .04), y0 + .25), (x + s * (half - .04), y1 - .12), (x + s * .05, y1 - .12)], .12)); t.seam("side", [(x + s * half, y0), (x + s * half, y1)], .016)
    t.seam("side", [(x, y0), (x, y1)], .02); t.seam("side", [(x - half, y1), (x + half, y1)], .016)
def long(s, doors, n):
    """Bus and tram: bone above, ribs below, one lamp in the middle of the nose."""
    t = Paint(s); s.mid = 0; l = s.L / 2; tram = s.name != "bus"
    t.fill(lambda x, y, z: y > 1.34, BONE); t.fill(lambda x, y, z: (y > s.H - .34), (44, 45, 49)); ribs(t, -l, l, [1.34, 1.24, 1.14] if not tram else [1.34, 1.24, 1.14, .62, .52])
    x0, x1 = -l + (.5 if s.tail else .1), l - (.75 if s.nose else .1)
    row(t, x0, x1, 1.52, 2.48, n, leave=doors)
    for d in doors: leaves(t, d, .42, 2.60, .6)
    if s.nose:
        for z in (1, -1): t.window("front", rounded([(z * .04, 1.55), (z * .98, 1.60), (z * .88, 2.46), (z * .04, 2.52)], .16))
        t.rect("front", -.5, 2.62, .5, 2.82, BLACK, r=.05, mm=5); t.text("front", 0, 2.72, .15, "4" if tram else "19", (250, 206, 120))
        for k in range(3): t.line("front", [(-1.2, 1.34 - .1 * k), (1.2, 1.34 - .1 * k)], CHROME, .03, 0, mm=9)
    if s.tail or tram:
        for z in (1, -1) if s.tail else (): t.window("back", rounded([(z * .05, 1.6), (z * .7, 1.6), (z * .6, 2.3), (z * .05, 2.34)], .14))
        for k in range(3): t.line("back", [(-1.2, 1.34 - .1 * k), (1.2, 1.34 - .1 * k)], CHROME, .03, 0, mm=9)
        if not s.tail: t.rect("back", -.42, .5, .42, 2.5, (40, 41, 45), mm=-10); t.window("back", rounded([(-.3, 1.5), (.3, 1.5), (.3, 2.35), (-.3, 2.35)], .08))
    return t.done()
def cab(s):
    t = Paint(s); s.mid = -1
    t.fill(lambda x, y, z: (y > .3) & (z > .84) & (y < 1.27), (26, 26, 30))
    t.window("side", rounded([(-.30, 1.72), (.80, 1.72), (.62, 2.50), (-.30, 2.50)], .14)); t.seam("side", [(-.37, 1.2), (-.37, 2.6), (.64, 2.6), (.93, 1.8), (.93, 1.2)], .012); t.rect("side", -.28, 1.55, -.08, 1.59, CHROME, mm=9)
    for k in range(3): t.line("side", [(-1.1, 1.48 - .07 * k), (.9 - .1 * k, 1.48 - .07 * k)], CHROME, .018, 0, mm=5)
    for z in (1, -1):
        for v in ("front", "top"):
            q = dense(rounded([(z * .04, 1.78), (z * .90, 1.78), (z * .78, 2.46), (z * .04, 2.52)], .14)); skin = shell(s, (-.45, 1.80, 0), (1.38, 1.15, 1.10), 3.2, 3.)
            t.window(v, [(a, b) if v == "front" else (skin(b, a), a) for a, b in q])
    plate(t, "front", .42)
    return t.done()
def load(s):
    """The long body behind the cab of a lorry: ribs all along, a round end with two doors."""
    t = Paint(s); s.mid = 9
    ribs(t, -2.7, 2.9, [1.22, 1.30, 1.38, 2.92, 2.99], (170, 172, 176)); t.seam("back", [(0, 1.05), (0, 3.0)], .012); t.seam("back", [(-.85, 1.05), (-.85, 2.9), (.85, 2.9), (.85, 1.05)], .012)
    for z in (1, -1): t.rect("back", z * .08, 1.9, z * .30, 1.95, CHROME, mm=9)
    base = rounded([(-1.6, 1.62), (2.5, 1.62), (2.5, 2.70), (-1.3, 2.70)], .2); t.poly("side", base, BONE, 110, mm=2); t.line("side", base + base[:2], CHROME, .025, 0, mm=4)
    for k in np.linspace(-1.25, 1.25, 11): t.line("side", [(.5 + .12 * np.sin(k), 1.76 + .1 * np.cos(k)), (.5 + .78 * np.sin(k), 1.76 + .76 * np.cos(k))], (62, 20, 18), .035, 0)
    for e in (1, -1):
        for i in range(5): t.line("side", [(.5 + e * .95, 1.80 + .18 * i), (.5 + e * (1.75 - .1 * i), 1.80 + .18 * i)], (62, 20, 18), .03, 0)
    plate(t, "back", .95)
    return t.done()
def bike(s):
    t = Paint(s); s.mid = 0
    t.fill(lambda x, y, z: (y > .66) & (x < -.16) & (x > -.78), (16, 14, 14)); t.fill(lambda x, y, z: (np.abs(x + .05) < .26) & (y < .62), (40, 41, 44))
    for k in range(6): t.line("side", [(-.26, .42 + .032 * k), (.18, .42 + .032 * k)], CHROME, .012, 0, mm=6)
    for c in (-.72, .72):
        for r in (.30, .335): a = np.linspace(.1, np.pi - .1, 24); t.line("side", [(c + r * np.cos(q), .42 + r * np.sin(q)) for q in a], CHROME, .010, 0, mm=4)
    for k in range(3): t.line("side", [(-.02, .80 + .035 * k), (.34 - .05 * k, .80 + .035 * k)], CHROME, .008, 0, mm=3)
    s.arch = 0      # nothing splashes out of a closed wing
    return t.done()


# By layer of the sheet: what core/src/view/shapes.cpp calls them in its second table. None: free.
def layers(K):
    return [lambda: car(K["saloon"]), lambda: car(K["short"]), lambda: car(K["taxi"], roof=(20, 20, 22), draw=taxi), lambda: load(K["load"]), lambda: car(K["coupe"]),
            lambda: car(K["police"], roof=BONE, second=(20, 20, 23), draw=police), lambda: car(K["van"], draw=van("goods")), lambda: long(K["bus"], [4.85, -.2], 9), lambda: cab(K["cab"]), lambda: long(K["tram"], [1.10, -2.90], 7),
            lambda: car(K["van"], second=(196, 184, 156), draw=van("sick")), lambda: long(K["tram_mid"], [1.10, -2.90], 7), lambda: bike(K["bike"])]
