"""Paints one sheet per vehicle: colour, and what it is made of (red: takes the paint of the vehicle,
green: where dirt gathers, blue: where rust starts or, where it takes no paint, what is glass, alpha: 255 minus how much it shines as a lamp),
and how far it stands out, as slopes.
All positions are metres on the body, so the drawing meets the mesh."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from shapes import Shape, VIEWS, PATCH, SHEET, to_view

SS = 2
GLASS = (13, 19, 26)
rng = np.random.default_rng(5)


def noise(n, cells):
    """Smooth noise 0..1, n x n."""
    g = rng.random((cells + 1, cells + 1)).astype("f4")
    return np.asarray(Image.fromarray(g).resize((n, n), Image.BICUBIC)).clip(0, 1)


class Sheet:
    def __init__(self, shape, base=(236, 236, 236)):
        self.s, n = shape, SHEET * SS
        self.col, self.dye, self.lamp = Image.new("RGB", (n, n), base), Image.new("L", (n, n), 255), Image.new("L", (n, n), 0)
        self.pane = Image.new("L", (n, n), 0)
        self.d = [ImageDraw.Draw(i) for i in (self.col, self.dye, self.lamp)]
        self.high = Image.new("L", (n, n), 128); self.h = ImageDraw.Draw(self.high)      # quarters of a millimetre
        self.top_y = 0

    # ---- drawing in metres: side (x, y), top (x, z), front and back (z, y)
    def px(self, view, a, b):
        x, y, z = (a, b, 0) if view == "side" else (a, 0, b) if view == "top" else (0, b, a)
        u, v = to_view(self.s, view, x, y, z)
        return float(u) * SS, float(v) * SS
    # mm: how far it stands out, None: as what is below.
    def poly(self, view, pts, col, dye=0, lamp=0, mm=None):
        q = [self.px(view, *p) for p in pts]
        if mm is not None: self.h.polygon(q, fill=round(128 + 4 * mm))
        self.d[0].polygon(q, fill=tuple(col)); self.d[1].polygon(q, fill=dye); self.d[2].polygon(q, fill=lamp)
    def line(self, view, pts, col=(38, 40, 43), w=.012, dye=40, mm=None):
        q = [self.px(view, *p) for p in pts]
        k = max(2, round(w * (SHEET - 10) * SS / self.s.L))
        if mm is not None: self.h.line(q, fill=round(128 + 4 * mm), width=k, joint="curve")
        self.d[0].line(q, fill=tuple(col), width=k, joint="curve"); self.d[1].line(q, fill=dye, width=k, joint="curve")
    def seam(self, view, pts, w=.009):
        """A gap between two panels: dark, with a light edge."""
        o = .011 * (self.s.L / 4.6) ** .5
        self.line(view, [(a + (o if view != "top" else 0), b - o) for a, b in pts], (252, 252, 252), w * .8, 255)
        self.line(view, pts, (52, 54, 58), w, 90, mm=-7)
    def rect(self, view, a0, b0, a1, b1, col, dye=0, lamp=0, r=0.0, mm=None):
        p, q = self.px(view, a0, b0), self.px(view, a1, b1)
        box = [min(p[0], q[0]), min(p[1], q[1]), max(p[0], q[0]), max(p[1], q[1])]
        k = r * (box[2] - box[0]) / max(abs(a1 - a0), 1e-6)
        for d, c in zip(self.d, (tuple(col), dye, lamp)): d.rounded_rectangle(box, k, fill=c)
        if mm is not None: self.h.rounded_rectangle(box, k, fill=round(128 + 4 * mm))
    def oval(self, view, a, b, ra, rb, col, dye=0, lamp=0, mm=None):
        p, q = self.px(view, a - ra, b - rb), self.px(view, a + ra, b + rb)
        box = [min(p[0], q[0]), min(p[1], q[1]), max(p[0], q[0]), max(p[1], q[1])]
        for d, c in zip(self.d, (tuple(col), dye, lamp)): d.ellipse(box, fill=c)
        if mm is not None: self.h.ellipse(box, fill=round(128 + 4 * mm))
    def text(self, view, a, b, h, s, col, turn=0):
        """Centred at a, b with letters h metres high."""
        x, y = self.px(view, a, b)
        k = abs(self.px(view, a, b + h)[1] - y) if not turn else abs(self.px(view, a + h, b)[0] - x)
        f = ImageFont.load_default(int(k * 1.35))
        l, t, r, bt = f.getbbox(s)
        im = Image.new("L", (int(r - l) + 4, int(bt - t) + 4), 0)
        ImageDraw.Draw(im).text((2 - l, 2 - t), s, font=f, fill=255, stroke_width=1)
        if turn: im = im.rotate(turn, expand=True)
        at = (int(x - im.width / 2), int(y - im.height / 2))
        self.col.paste(tuple(col), at, im); self.dye.paste(0, at, im)

    def glass(self, view, pts, streaks=True, col=GLASS):
        """A pane with a rubber seal, lighter towards the top, with a reflection across."""
        q = [self.px(view, *p) for p in pts]
        self.line(view, list(pts) + [pts[0], pts[1]], (14, 15, 17), .03 * max(1, (self.s.L / 4.6) ** .4), 0, mm=2)
        m = Image.new("L", self.col.size, 0)
        ImageDraw.Draw(m).polygon(q, fill=255); self.h.polygon(q, fill=128 - 16)
        x0, y0, x1, y1 = m.getbbox()
        w, h = x1 - x0, y1 - y0
        if view == "top":
            fall = np.linspace(1, 0, w)[None, :].repeat(h, 0) if sum(p[0] for p in pts) > 0 else np.linspace(0, 1, w)[None, :].repeat(h, 0)
            fall = 1 - fall
        else: fall = np.linspace(1, 0, h)[:, None].repeat(w, 1)
        a = np.array(col, "f4")[None, None] * (1 + .5 * fall[..., None]) + np.array((14, 26, 38), "f4") * fall[..., None] ** 1.5
        if streaks:
            X, Y = np.meshgrid(np.arange(w), np.arange(h))
            t = ((X + Y * .6) / (SHEET * SS) * self.s.L / 4.6 * 5) % 1
            a += (((t > .30) & (t < .42)) | ((t > .47) & (t < .5)))[..., None] * np.array((15, 19, 22), "f4") * (.4 + .6 * fall[..., None])
        self.col.paste(Image.fromarray(a.clip(0, 255).astype("u1")), (x0, y0), m.crop((x0, y0, x1, y1)))
        self.dye.paste(0, (0, 0), m); self.pane.paste(255, (0, 0), m)

    # ---- what most vehicles have
    def pane_side(self, xa, xb, lo=.1, hi=.9, lean=0.0):
        """Side window between xa and xb (rear, front), between two shares of the height."""
        xs = np.linspace(xa, xb, 14)
        up = [self.s.flank(x + lean * (hi - lo), hi) for x in xs]; dn = [self.s.flank(x, lo) for x in xs]
        self.glass("side", [(p[0], p[1]) for p in up] + [(p[0], p[1]) for p in dn[::-1]])
    def pane_over(self, xa, xb, f=.9, views=("top",)):
        """A pane across the car, windscreen or rear window, from xa to xb along the roof line."""
        xs = np.linspace(xa, xb, 12)
        for v in views:
            i = (0, 2) if v == "top" else (2, 1)
            a = [self.s.surf(x, f) for x in xs]; b = [self.s.surf(x, -f) for x in xs]
            e0 = [self.s.surf(xs[-1], t) for t in np.linspace(f, -f, 9)]; e1 = [self.s.surf(xs[0], t) for t in np.linspace(-f, f, 9)]
            self.glass(v, [(p[i[0]], p[i[1]]) for p in a + e0 + b[::-1] + e1], streaks=v != "top" or xa > 0)
    def arches(self, clad=0.0):
        s = self.s
        for c in (s.front, s.back):
            if abs(c) > s.L / 2: continue
            a = np.linspace(-.35, np.pi + .35, 40); x, y = np.where(np.sin(a) < 0, np.sign(np.cos(a)), np.cos(a)), np.sin(a)      # below the axle straight down
            rim = lambda more: list(zip(c + x * (s.arch + more), s.wheel + y * (s.arch + more)))
            if clad: self.line("side", rim(clad / 2), (30, 31, 33), clad, 0, mm=9)
            else:
                self.line("side", rim(.045), (208, 209, 211), .012, 255, mm=0); self.line("side", rim(.034), (250, 250, 250), .01, 255)
                self.line("side", rim(.018), (244, 244, 244), .03, 255, mm=5)
            self.line("side", rim(-.004), (16, 16, 17), .03, 0)
    def plate(self, view, y, h=.11, w=.52):
        self.rect(view, -w / 2 - .02, y - h / 2 - .015, w / 2 + .02, y + h / 2 + .015, (20, 20, 21), mm=6)
        self.rect(view, -w / 2, y - h / 2, w / 2, y + h / 2, (226, 225, 212), r=.012, mm=4)
        s = 1 if view == "back" else -1
        self.rect(view, -s * w / 2, y - h / 2, -s * (w / 2 - .045), y + h / 2, (28, 58, 140), r=.01)
        self.text(view, s * .02, y, h * .62, "F A 1997", (24, 24, 26))
    def slats(self, view, a0, b0, a1, b1, n, col=(13, 14, 15), bar=(52, 54, 57), frame=None):
        self.rect(view, a0, b0, a1, b1, frame or (24, 25, 27), r=.03, mm=7 if frame else 0)
        m = .018 if frame else .008
        a0, a1, b0, b1 = min(a0, a1) + m, max(a0, a1) - m, min(b0, b1) + m, max(b0, b1) - m
        self.rect(view, a0, b0, a1, b1, col, r=.02, mm=-14)
        for i in range(n):
            y = b0 + (b1 - b0) * (i + .5) / n
            self.rect(view, a0, y - (b1 - b0) * .14 / n, a1, y + (b1 - b0) * .16 / n, bar, mm=-3)
    def headlamp(self, pts, view="front"):
        """The glass, a dark bed, two reflectors, the light of the day in the outer corner."""
        for m in ((1, -1) if view == "front" else (1,)):
            q = [(a * m, b) for a, b in pts]
            self.poly(view, q, (22, 24, 27), mm=-5)
            c = np.mean(q, 0)
            inner = [tuple(c + (np.array(p) - c) * .84) for p in q]
            self.poly(view, inner, (176, 184, 190), 0, 90, mm=2)
            for k in ((-.42, .42) if view == "front" else ()):      # the side shows the end of the same glass
                a = c[0] + k * (max(p[0] for p in q) - min(p[0] for p in q)) * .55
                h = (max(p[1] for p in q) - min(p[1] for p in q)) * .3
                self.oval(view, a, c[1], h * 1.15, h, (120, 128, 134), 0, 120); self.oval(view, a, c[1], h * .85, h * .72, (250, 250, 244), 0, 255)
            self.line(view, q + [q[0], q[1]], (16, 17, 18), .01, 0)
    def taillamp(self, pts, view="back", blink=True):
        for m in ((1, -1) if view == "back" else (1,)):
            q = [(a * m, b) for a, b in pts]
            self.poly(view, q, (70, 8, 9), 0, 60, mm=-5)
            c = np.mean(q, 0)
            self.poly(view, [tuple(c + (np.array(p) - c) * .86) for p in q], (168, 18, 16), 0, 210, mm=3)
            lo, hi = min(p[1] for p in q), max(p[1] for p in q)
            a0, a1 = min(p[0] for p in q), max(p[0] for p in q)
            if blink and view == "back":
                self.rect(view, a0 + (a1 - a0) * (.52 if m > 0 else .12), lo + (hi - lo) * .3, a0 + (a1 - a0) * (.88 if m > 0 else .48), lo + (hi - lo) * .5, (232, 132, 22), 0, 200, r=.008)
                self.rect(view, a0 + (a1 - a0) * (.14 if m > 0 else .6), lo + (hi - lo) * .3, a0 + (a1 - a0) * (.4 if m > 0 else .86), lo + (hi - lo) * .5, (226, 226, 222), 0, 0, r=.008)
            self.line(view, q + [q[0], q[1]], (24, 10, 10), .008, 0)

    def finish(self, grime=1.0):
        """Shade, wear and the plain patches; back to the size of the sheet."""
        n = SHEET
        col, dye, lamp, pane = (np.asarray(i.resize((n, n), Image.LANCZOS)).astype("f4") for i in (self.col, self.dye, self.lamp, self.pane))
        s = self.s
        dirt, rust, shade = np.zeros((n, n), "f4"), np.zeros((n, n), "f4"), np.ones((n, n), "f4")
        fine, mid, big = noise(n, 340), noise(n, 90), noise(n, 18)
        streak = np.asarray(Image.fromarray((rng.random((24, 400)) ** 3).astype("f4")).resize((n, n), Image.BICUBIC))
        for v, (x0, y0, w, h) in VIEWS.items():
            Y, X = np.mgrid[0:h, 0:w]
            b = 1 - (Y + .5 - 5) / (h - 10)
            sl = np.s_[y0:y0 + h, x0:x0 + w]
            if v == "top":
                x, z = ((X + .5 - 5) / (w - 10) - .5) * s.L, (b - .5) * (s.W + .06)
                dirt[sl] = .10 + .4 * np.abs(z / s.hw) ** 6 + .22 * big[sl]
                rust[sl] = .55 * np.abs(z / s.hw) ** 8 + .30 * np.clip(np.abs(x) - s.L * .42, 0, .3) / .3
                shade[sl] = 1 - .05 * np.abs(z / s.hw) ** 3
                continue
            y = b * s.H1
            low = np.clip(1 - (y - .25) / (.55 + .1 * s.H1), 0, 1)
            dirt[sl] = low ** 1.4 * .95 + .22 * streak[sl] * (y < s.H1 * .75)
            rust[sl] = low * .6
            shade[sl] = .80 + .20 * np.clip((y - .2) / .55, 0, 1)
            if v == "side":
                x = ((X + .5 - 5) / (w - 10) - .5) * s.L
                for c in (s.front, s.back):
                    r = np.hypot(x - c, y - s.wheel)
                    near = np.exp(-np.clip(r - s.arch, 0, None) / .12)
                    dirt[sl] = np.maximum(dirt[sl], near * .95); rust[sl] = np.maximum(rust[sl], np.exp(-np.clip(r - s.arch, 0, None) / .07))
                    shade[sl] *= 1 - .22 * np.exp(-np.clip(r - s.arch, 0, None) / .05)
        dirt = (dirt * (.7 + .3 * mid + .3 * big) * (.8 + .4 * fine) * grime).clip(0, 1)
        rust = (rust * np.clip(((mid * .45 + fine * .3 + big * .45) - .66) * 7, 0, 1)).clip(0, 1)
        dirt = np.where(pane > 128, dirt * .35, dirt)
        rust = rust * np.clip((dye - 200) / 55, 0, 1) + np.where(dye < 128, pane / 255, 0)
        # A thin line of shade around everything that is not paint.
        soft = np.asarray(Image.fromarray(dye.astype("u1")).filter(ImageFilter.GaussianBlur(3))).astype("f4") / 255
        shade = shade * np.where(dye > 200, .82 + .18 * soft, 1)
        col = col * np.where(lamp > 40, 1, shade)[..., None] * (1 + (fine - .5) * .03)[..., None]
        x0, y0 = 0, SHEET - 24
        for name, i in PATCH.items():
            c, d = {"paint": ((228, 228, 228), 255), "black": ((26, 27, 29), 0), "chrome": ((190, 194, 198), 0), "glass": (GLASS, 0), "rubber": ((17, 17, 18), 0)}[name]
            sl = np.s_[y0:, i * 128:(i + 1) * 128]
            col[sl] = c; dye[sl] = d; lamp[sl] = 0; dirt[sl] = .25; rust[sl] = float(name == "glass")
        a = Image.fromarray(col.clip(0, 255).astype("u1"))
        m = Image.fromarray(np.stack([dye, dirt * 255, rust * 255, 255 - lamp], -1).clip(0, 255).astype("u1"), "RGBA")
        # Slopes to the right and down on the sheet, metres per metre: 128 is flat.
        H = np.asarray(self.high.filter(ImageFilter.GaussianBlur(1.3))).astype("f4") / 4000 - .032; out = np.full((n, n, 3), 128, "f4")
        gy, gx = np.gradient(H)
        for v, (x0, y0, w, h) in VIEWS.items():
            wide, tall = (s.L if v in ("side", "top") else s.W + .06) / (w - 10) / SS, (s.W + .06 if v == "top" else s.H1) / (h - 10) / SS
            big = np.s_[y0 * SS:(y0 + h) * SS, x0 * SS:(x0 + w) * SS]
            for i, g in enumerate((gx[big] / wide, gy[big] / tall)): out[y0:y0 + h, x0:x0 + w, i] = np.asarray(Image.fromarray((g * 2.).clip(-1, 1)).resize((w, h), Image.BOX)) * 127 + 128
        out[SHEET - 24:] = 128
        return a, m, Image.fromarray(out.round().clip(0, 255).astype("u1"))


# ---------- cars ----------
def car(name, police=False):
    s = Shape(name)
    t = Sheet(s)
    l, nose, rear = s.L / 2, float(s.deck_at(s.L / 2)), float(s.deck_at(-s.L / 2))
    suv, coupe, tall = name == "suv", name == "coupe", name in ("hatch", "estate", "suv")
    P = {"sedan": dict(ws=(.46, 1.13), rear=(-1.58, -.86), side=[(-1.36, -.98), (-.9, -.05), (.03, .86)], doors=(.98, -.01, -.94)),
         "hatch": dict(ws=(.55, 1.2), rear=(-2.13, -1.74), side=[(-1.62, -1.02), (-.94, -.02), (.06, .93)], doors=(1.04, .02, -.98)),
         "estate": dict(ws=(.46, 1.12), rear=(-2.17, -1.98), side=[(-1.88, -1.02), (-.94, -.05), (.03, .86)], doors=(.98, -.01, -.98)),
         "suv": dict(ws=(.56, 1.15), rear=(-2.17, -1.95), side=[(-1.84, -1.06), (-.98, -.05), (.03, .9)], doors=(1.0, -.01, -1.02)),
         "coupe": dict(ws=(.26, 1.02), rear=(-1.85, -1.06), side=[(-1.3, -.72), (-.6, .72)], doors=(.86, -.66))}[name]
    # Side.
    low = float(s.low_at(0))
    t.rect("side", -l, 0, l, low + .055, (30, 31, 33))
    if suv: t.rect("side", -l, 0, l, low + .16, (34, 35, 37))
    for i, x in enumerate(P["doors"]):
        y0 = low + (.18 if suv else .08)
        top = s.flank(x, .06)[1]
        if i == len(P["doors"]) - 1 and not coupe:       # the rear door ends in front of the wheel
            c = s.back + s.arch + .07
            t.seam("side", [(x, top), (x, .72 if not suv else .84), (c - .03, .5), (c, y0)])
        else: t.seam("side", [(x, top), (x + .015, .6), (x, y0)])
    t.seam("side", [(P["doors"][-1] + .02 if coupe else s.back + s.arch + .07, low + (.18 if suv else .08)), (P["doors"][0], low + (.18 if suv else .08))])
    y = float(s.deck_at(0)) - .115
    for x in (P["doors"][1:]):
        t.rect("side", x + .07, y - .02, x + .25, y + .022, (200, 201, 203), 255, r=.02, mm=-9); t.rect("side", x + .08, y - .012, x + .24, y + .004, (74, 76, 80), 120, r=.01)
        t.rect("side", x + .06, y - .004, x + .26, y + .02, (236, 236, 236), 255, r=.05, mm=8)
    crease = [(x, float(s.deck_at(x)) - (.2 if not coupe else .17)) for x in np.linspace(-l + .25, l - .55, 24)]
    t.line("side", [(a, b - .012) for a, b in crease], (196, 197, 200), .014, 255); t.line("side", crease, (255, 255, 255), .010, 255)
    # Windows with black pillars between them and a bright strip under them.
    first, last = P["side"][0][0], P["side"][-1][1]
    xs = np.linspace(first - .03, last + .05, 30)
    band = [s.flank(x, .95) for x in xs], [s.flank(x, .05) for x in xs]
    t.poly("side", [(p[0], p[1]) for p in band[0]] + [(p[0], p[1]) for p in band[1][::-1]], (19, 20, 22))
    for a, b in P["side"]: t.pane_side(a, b, .1, .9)
    t.line("side", [(p[0], p[1] - .004) for p in band[1]], (188, 191, 195) if name in ("sedan", "estate") else (22, 23, 24), .013, 0)
    if not police: t.oval("side", -1.62 if not suv else -1.6, rear - .14, .075, .075, (196, 197, 199), 255); t.oval("side", -1.62 if not suv else -1.6, rear - .137, .068, .068, (232, 232, 233), 255, mm=1); t.oval("side", -1.62 if not suv else -1.6, rear - .14, .075, .075, (232, 232, 233), 255, mm=-4); t.oval("side", -1.62 if not suv else -1.6, rear - .14, .068, .068, (232, 232, 233), 255, mm=0)
    t.arches(.085 if suv else 0)
    t.rect("side", 1.86 if not suv else 1.9, .42, 1.95 if not suv else 1.99, .455, (228, 128, 26), 0, 200, r=.01)
    # Glass and roof from above.
    a, b = P["ws"]
    t.pane_over(a, b, .93, ("top", "front"))
    t.pane_over(*P["rear"], .86, ("top", "back"))
    for z0, z1 in ((-.52, .02), (.06, .6)):              # wipers in their tray
        t.line("top", [(b + .02, z0), (b - .03, z1)], (12, 12, 13), .016, 0)
    t.poly("top", [(b + .015, -.72), (b + .075, -.66), (b + .075, .66), (b + .015, .72)], (28, 29, 31))
    end = l - .13 if not coupe else l - .2
    hood = [(b + .1, .67), (l - .75, .69), (end - .12, .6), (end, .3), (end + .02, 0)]
    t.seam("top", hood + [(x, -z) for x, z in hood[::-1]])
    for z in (-.36, .36): t.line("top", [(b + .15, z), (end - .1, z * .7)], (212, 213, 216), .02, 255); t.line("top", [(b + .15, z * 1.05), (end - .1, z * .74)], (252, 252, 252), .016, 255)
    if coupe: [t.slats("top", 1.45, z - .13, 1.62, z + .13, 1) for z in (-.3, .3)]
    r0, r1 = P["rear"][1] + .08, a - .08
    for z in (-1, 1):
        t.line("top", [(x, z * (float(s.edge_at(x)[0]) - .035)) for x in np.linspace(r0, r1, 12)], (120, 122, 126), .016, 120)
        if name in ("estate", "suv"): t.line("top", [(x, z * (float(s.edge_at(x)[0]) - .085)) for x in np.linspace(r0 + .1, r1 - .15, 12)], (24, 25, 27), .03, 0)
    if name in ("hatch", "suv", "coupe") and not police:
        t.rect("top", r1 - .62, -.36, r1 - .1, .36, (12, 16, 21), r=.05); t.line("top", [(r1 - .62, -.36), (r1 - .62, .36)], (60, 64, 70), .01, 0)
    t.oval("top", r0 + .12, 0, .05, .025, (24, 25, 27))
    if not tall:                                          # boot lid
        q = P["rear"][0] - .05
        lid = [(q, .6), (-l + .12, .58), (-l + .05, .4)]
        t.seam("top", [(q, .6), (q - .02, 0), (q, -.6)]); t.seam("top", lid); t.seam("top", [(x, -z) for x, z in lid])
    # Front.
    t.rect("front", -.95, 0, .95, low + .1, (27, 28, 30))
    gy = nose - .11
    if coupe:
        t.slats("front", -.62, .2, .62, .34, 3)
        lamp = [(.42, nose - .13), (.74, nose - .16), (.86, nose - .08), (.8, nose - .015), (.5, nose - .06)]
        t.plate("front", .42)
    elif suv:
        t.slats("front", -.46, gy - .15, .46, gy + .07, 4, frame=(176, 180, 184)); t.slats("front", -.62, .42, .62, .53, 2)
        t.rect("front", -.5, .33, .5, .4, (150, 153, 157), r=.03)
        lamp = [(.5, nose - .17), (.82, nose - .17), (.88, nose - .03), (.52, nose - .03)]
        t.plate("front", .61)
    else:
        t.slats("front", -.4, gy - .08, .4, gy + .06, 4 if name != "estate" else 3, frame=(176, 180, 184) if name == "sedan" else None); t.slats("front", -.58, .27, .58, .36, 2)
        lamp = [(.45, nose - .16), (.8, nose - .155), (.87, nose - .04), (.62, nose - .025), (.47, nose - .05)]
        t.plate("front", .43)
    for z in (-1, 1):
        t.rect("front", z * .66, .3 if not suv else .43, z * .8, .37 if not suv else .5, (24, 25, 27), r=.03); t.oval("front", z * .73, .335 if not suv else .465, .035, .03, (222, 224, 226), 0, 150)
        t.rect("front", z * .8, nose - .2 if not coupe else nose - .22, z * .88, nose - .175 if not coupe else nose - .19, (230, 130, 26), 0, 200)
    t.headlamp(lamp)
    t.headlamp([(l - .5, nose - .06), (l - .16, nose - .15), (l + .02, nose - .16), (l + .02, nose - .03), (l - .2, nose - .02)], "side")
    t.seam("front", [(-.88, .5 if not suv else .66), (-.62, .515 if not suv else .68), (.62, .515 if not suv else .68), (.88, .5 if not suv else .66)], .006) if not coupe else None
    t.oval("front", 0, gy + .0, .05, .05, (205, 208, 212), mm=6); t.oval("front", 0, gy, .034, .034, (40, 62, 110))
    # Back.
    t.rect("back", -.95, 0, .95, low + .11, (27, 28, 30))
    bump = .5 if not suv else .62
    t.seam("back", [(-.9, bump), (.9, bump)])
    for z in (-1, 1):
        t.seam("back", [(z * .6, bump), (z * .62, rear - .05), (z * .6, rear + .05)])
        t.rect("back", z * .62, .33 if not suv else .45, z * .8, .36 if not suv else .485, (150, 16, 15), 0, 0)
        if z > 0 or coupe: t.oval("back", z * .55, low + .055, .045, .035, (170, 173, 177)); t.oval("back", z * .55, low + .055, .032, .024, (8, 8, 9))
    if tall:
        t.taillamp([(.6, rear - .28), (.88, rear - .28), (.86, rear + .06), (.68, rear + .06)], "back")
        t.taillamp([(-l - .05, rear - .28), (-l + .14, rear - .26), (-l + .2, rear + .02), (-l - .05, rear + .06)], "side")
        t.rect("back", -.3, rear - .06, .3, rear - .02, (44, 46, 49), r=.01)
    elif coupe:
        t.rect("back", -.86, rear - .17, .86, rear - .05, (17, 17, 18), r=.03)
        t.taillamp([(.3, rear - .15), (.84, rear - .15), (.84, rear - .07), (.3, rear - .07)], "back")
        t.taillamp([(-l - .05, rear - .16), (-l + .16, rear - .14), (-l + .16, rear - .08), (-l - .05, rear - .06)], "side")
    else:
        t.taillamp([(.5, rear - .22), (.88, rear - .22), (.88, rear - .05), (.5, rear - .07)], "back")
        t.taillamp([(-l - .05, rear - .22), (-l + .2, rear - .2), (-l + .28, rear - .07), (-l - .05, rear - .05)], "side")
        t.rect("back", -.42, rear - .1, .42, rear - .075, (196, 199, 203), r=.01)
    t.plate("back", (bump + rear) / 2 - (.03 if tall else .02) if not coupe else .56)
    t.oval("back", 0, rear + (-.02 if tall else -.02), .04, .04, (205, 208, 212), mm=5)
    if police:
        # Livery: a band over the doors, words from above, a number on the roof.
        xs = np.linspace(-l, l, 40)
        navy, gold = (22, 34, 78), (216, 176, 44)
        for lo, hi, c in ((.30, .15, navy), (.15, .115, gold)):
            q = [(x, float(s.deck_at(x)) - lo) for x in xs] + [(x, float(s.deck_at(x)) - hi) for x in xs[::-1]]
            m = Image.new("L", t.col.size, 0); ImageDraw.Draw(m).polygon([t.px("side", *p) for p in q], fill=255)
            keep = np.asarray(m) * ((np.asarray(t.dye) > 200))
            m = Image.fromarray(keep.astype("u1"))
            t.col.paste(c, (0, 0), m); t.dye.paste(0, (0, 0), m)
        for x in P["doors"]: t.seam("side", [(x, float(s.deck_at(x))), (x, .5)])
        star = [(-.46 + np.sin(i * np.pi / 5) * (.1 if i % 2 == 0 else .045), .69 + np.cos(i * np.pi / 5) * (.1 if i % 2 == 0 else .045)) for i in range(10)]
        t.poly("side", star, gold)
        t.text("top", 1.62, 0, .2, "POLICE", navy, 90); t.text("top", -1.92, 0, .16, "POLICE", navy, 90)
        t.text("top", -.55, 0, .3, "97", navy, 90)
    return t.finish(.5 if police else 1)


def old_car(name):
    """Straight lines, chrome, lamps set in a full-width grille, rubbing strips."""
    s = Shape(name); t = Sheet(s)
    l, nose, rear, low = s.L / 2, float(s.deck_at(s.L / 2)), float(s.deck_at(-s.L / 2)), float(s.low_at(0))
    coupe = name == "coupe70"
    P = {"saloon80": dict(ws=(.38, .97), rear=(-1.32, -1.04), side=[(-1.18, -.86), (-.8, -.04), (.03, .82)], doors=(.92, 0, -.84)),
         "wagon80": dict(ws=(.38, .97), rear=(-2.24, -2.11), side=[(-1.95, -.88), (-.8, -.04), (.03, .82)], doors=(.92, 0, -.84)),
         "coupe70": dict(ws=(.1, .65), rear=(-1.62, -.82), side=[(-1.02, -.62), (-.52, .5)], doors=(.62, -.62)),
         "compact70": dict(ws=(.48, 1.05), rear=(-2.15, -1.66), side=[(-1.6, -.62), (-.54, .88)], doors=(1.0, -.6))}[name]
    # Side: panels, a rubbing strip with chrome, a crease along the shoulder.
    t.rect("side", -l, 0, l, low + .06, (30, 31, 33))
    t.arches()
    for i, x in enumerate(P["doors"]):
        top = s.flank(x, .06)[1]
        if len(P["doors"]) == 3 and i == 2: c = s.back + s.arch + .06; t.seam("side", [(x, top), (x, .72), (c - .02, .5), (c, low + .1)])
        else: t.seam("side", [(x, top), (x, low + .1)])
    t.seam("side", [(P["doors"][-1] if len(P["doors"]) == 2 else s.back + s.arch + .06, low + .1), (P["doors"][0], low + .1)])
    for x in P["doors"][1:]: t.rect("side", x + .06, .775, x + .25, .81, (196, 199, 203), 0, r=.012, mm=8); t.rect("side", x + .08, .782, x + .2, .797, (70, 72, 75), 0, r=.006)
    for a, b in ((-l + .02, s.back - s.arch - .06), (s.back + s.arch + .06, s.front - s.arch - .06), (s.front + s.arch + .06, l - .02)):
        if b > a: t.rect("side", a, .555, b, .6, (28, 29, 31), mm=8); t.line("side", [(a, .607), (b, .607)], (200, 203, 207), .012, 0)
    t.line("side", [(-l + .05, .845), (l - .1, .80)], (198, 199, 202), .012, 255); t.line("side", [(-l + .05, .857), (l - .1, .812)], (255, 255, 255), .012, 255)
    first, last = P["side"][0][0], P["side"][-1][1]
    xs = np.linspace(first - .02, last + .04, 30)
    up, dn = [s.flank(x, .95) for x in xs], [s.flank(x, .04) for x in xs]
    t.poly("side", [(p[0], p[1]) for p in up] + [(p[0], p[1]) for p in dn[::-1]], (24, 25, 27))
    for a, b in P["side"]: t.pane_side(a, b, .1, .9)
    for q in (up, dn): t.line("side", [(p[0], p[1]) for p in q], (202, 205, 209), .014, 0)      # chrome round the windows
    if name in ("saloon80", "coupe70"):                                                         # slats behind the last window
        x = P["side"][0][0] - .16
        for i in range(4): t.line("side", [(x + i * .03, s.flank(x + i * .03, .35)[1]), (x + i * .03 + .02, s.flank(x + i * .03, .7)[1])], (40, 41, 44), .012, 0)
    if name == "wagon80":                                                                       # wood that never saw a tree
        for a, b in ((-l + .06, s.back - s.arch - .07), (s.back + s.arch + .07, P["doors"][0] - .05)):
            t.rect("side", a, .63, b, .765, (112, 74, 42)); 
            for k in range(5): t.line("side", [(a, .645 + k * .026), (b, .65 + k * .025)], (86, 55, 30) if k % 2 else (132, 92, 55), .008, 0)
    t.rect("side", 1.94, .63, 2.1, .67, (228, 128, 26), 0, 200, r=.01); t.rect("side", -2.14, .63, -2.0, .67, (150, 16, 15), 0, 60, r=.01)
    # From above.
    a, b = P["ws"]
    t.pane_over(a, b, .94, ("top", "front")); t.pane_over(*P["rear"], .88, ("top", "back"))
    for z0, z1 in ((-.55, .0), (.04, .6)): t.line("top", [(b + .02, z0), (b - .02, z1)], (12, 12, 13), .016, 0)
    t.rect("top", b + .015, -.72, b + .06, .72, (28, 29, 31))
    end = l - .07
    t.seam("top", [(b + .09, .7), (end, .7), (end, -.7), (b + .09, -.7), (b + .09, .7)])
    for z in (-.3, .3) if not coupe else (-.42, .42): t.line("top", [(b + .12, z), (end - .03, z)], (206, 207, 210), .02, 255); t.line("top", [(b + .12, z * 1.06), (end - .03, z * 1.06)], (253, 253, 253), .016, 255)
    if coupe:                                                                                    # two stripes, bonnet to boot
        for z in (-.24, .24): t.rect("top", -l, z - .11, l, z + .11, (24, 25, 27))
        t.pane_over(a, b, .94, ("top",)); t.pane_over(*P["rear"], .88, ("top",))
        t.slats("top", P["rear"][0] + .05, -.55, P["rear"][1] - .05, .55, 1, col=(16, 18, 21), bar=(20, 22, 25))
        for k in range(7): x = P["rear"][0] + .12 + k * .095; t.line("top", [(x, -.6), (x, .6)], (30, 31, 34), .035, 0)
    elif name == "saloon80": t.rect("top", -.85, -.68, .1, .68, (33, 34, 37), r=.03); [t.line("top", [(-.8 + k * .06, -.66), (-.8 + k * .06, .66)], (40, 41, 45), .012, 0) for k in range(15)]      # vinyl
    if name in ("saloon80", "coupe70"):
        q = P["rear"][0] - .05
        t.seam("top", [(q, .66), (-l + .05, .66), (-l + .05, -.66), (q, -.66), (q, .66)])
    # Front: grille and lamps in one dark band.
    t.rect("front", -.95, 0, .95, low + .1, (27, 28, 30))
    y0, y1 = nose - .22, nose - .035
    t.rect("front", -.86, y0 - .015, .86, y1 + .015, (196, 199, 203), r=.01, mm=6)
    t.slats("front", -.84, y0, .84, y1, 7 if name != "saloon80" else 5, frame=(18, 19, 21))
    if name == "saloon80": [t.line("front", [(z, y0), (z, y1)], (150, 153, 157), .008, 0) for z in np.linspace(-.42, .42, 15)]
    ym, two = (y0 + y1) / 2, name in ("saloon80", "coupe70")
    for z in (-1, 1):
        if name == "wagon80" or name == "compact70":                                           # square ones
            t.rect("front", z * .52, y0 + .012, z * .8, y1 - .012, (120, 126, 132), 0, 90, r=.01); t.rect("front", z * .545, y0 + .03, z * .775, y1 - .03, (246, 246, 238), 0, 255, r=.01)
            for k in range(5): t.line("front", [(z * (.56 + k * .05), y0 + .03), (z * (.56 + k * .05), y1 - .03)], (205, 208, 208), .005, 0)
        else:
            for c in (.55, .74): t.oval("front", z * c, ym, .088, .085, (190, 194, 198), mm=3); t.oval("front", z * c, ym, .072, .07, (248, 248, 240), 0, 255, mm=-1); t.oval("front", z * c, ym, .03, .028, (214, 218, 218), 0, 220)
        t.rect("front", z * .5, .40, z * .72, .435, (230, 130, 26), 0, 200)
    t.plate("front", .5, .1); t.oval("front", 0, ym, .035, .035, (205, 208, 212))
    for x in (l - .03,): t.rect("side", x - .06, y0, x + .1, y1, (22, 23, 25), 0, 0)
    # Back: wide lamps in a chrome frame.
    t.rect("back", -.95, 0, .95, low + .1, (27, 28, 30))
    y0, y1 = rear - .25, rear - .08
    if name == "wagon80": 
        t.seam("back", [(-.72, .6), (-.74, 1.36), (.74, 1.36), (.72, .6), (-.72, .6)])
        t.taillamp([(.76, .64), (.88, .64), (.86, 1.0), (.76, 1.0)], "back"); t.taillamp([(-l - .05, .64), (-l + .07, .64), (-l + .07, 1.0), (-l - .05, 1.0)], "side")
    else:
        t.rect("back", -.86, y0 - .015, .86, y1 + .015, (196, 199, 203), r=.01); t.rect("back", -.845, y0, .845, y1, (22, 23, 25))
        t.taillamp([(.36 if coupe else .48, y0 + .012), (.835, y0 + .012), (.835, y1 - .012), (.36 if coupe else .48, y1 - .012)], "back"); t.taillamp([(-l - .05, y0), (-l + .05, y0), (-l + .05, y1), (-l - .05, y1)], "side")
    t.plate("back", (y0 + y1) / 2 if name != "wagon80" else .74, .1)
    if name != "coupe70": t.rect("back", .3, rear - .04 if name != "wagon80" else 1.0, .6, rear - .015 if name != "wagon80" else 1.03, (200, 203, 207), r=.005)
    return t.finish(1.25)


def van(ambulance=False):
    s = Shape("van"); t = Sheet(s); l = s.L / 2
    t.rect("side", -l, 0, l, .36, (30, 31, 33))
    t.rect("side", -l + .1, .6, l - 1.0, .68, (34, 35, 37), r=.02, mm=9)
    t.seam("side", [(1.02, .42), (1.02, 1.9)]); t.seam("side", [(.02, .42), (0, 1.94)])
    t.seam("side", [(-1.28, .85), (-1.28, 1.94)]); t.seam("side", [(-1.28, 1.02), (0, 1.02)]); t.line("side", [(-2.5, 1.0), (-.02, 1.0)], (46, 48, 51), .025, 0)
    t.seam("side", [(-2.5, .45), (-2.5, 1.95)])
    for x0, x1 in ((-2.4, -1.4), (-1.18, -.1)):          # pressed fields of the cargo space
        for y0, y1 in ((1.16, 1.84),):
            t.line("side", [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], (205, 206, 208), .03, 255, mm=-6); t.line("side", [(x0, y1 + .015), (x1, y1 + .015)], (255, 255, 255), .015, 255)
    t.pane_side(.12, .98, .1, .86); t.pane_side(1.1, 1.75, .1, .8)
    for x in (.08, -1.22): t.rect("side", x, 1.1, x + .18, 1.15, (32, 33, 35), r=.02)
    t.arches(.06)
    t.rect("side", 2.18, .62, 2.28, .66, (228, 128, 26), 0, 200)
    t.pane_over(1.22, 1.98, .92, ("top", "front"))
    t.poly("top", [(2.0, -.86), (2.07, -.8), (2.07, .8), (2.0, .86)], (28, 29, 31))
    for z0, z1 in ((-.6, .02), (.08, .7)): t.line("top", [(2.02, z0), (1.94, z1)], (12, 12, 13), .02, 0)
    t.seam("top", [(2.12, .78), (2.5, .7), (2.56, 0), (2.5, -.7), (2.12, -.78)])
    for x in np.linspace(-2.3, .7, 9): t.line("top", [(x, -.74), (x, .74)], (206, 207, 209), .035, 255); t.line("top", [(x + .03, -.74), (x + .03, .74)], (255, 255, 255), .015, 255)
    t.rect("front", -1.1, 0, 1.1, .46, (30, 31, 33)); t.slats("front", -.5, .6, .5, .82, 4, frame=(60, 62, 65)); t.slats("front", -.6, .33, .6, .43, 2)
    t.headlamp([(.55, .58), (.9, .58), (.98, .86), (.6, .82)]); t.headlamp([(l - .55, .84), (l - .2, .6), (l + .02, .58), (l + .02, .84), (l - .2, .9)], "side")
    for z in (-1, 1): t.rect("front", z * .86, .5, z * .97, .55, (230, 130, 26), 0, 200)
    t.plate("front", .52); t.oval("front", 0, .71, .07, .07, (205, 208, 212))
    t.rect("back", -1.1, 0, 1.1, .5, (32, 33, 35)); t.seam("back", [(0, .5), (0, 1.98)])
    for z in (-1, 1):
        t.seam("back", [(z * .82, .5), (z * .82, 1.92), (0, 1.97)])
        t.glass("back", [(z * .1, 1.2), (z * .7, 1.2), (z * .67, 1.74), (z * .1, 1.76)])
        for y in (.75, 1.6): t.rect("back", z * .8, y, z * .88, y + .1, (70, 72, 75), 120)
    t.taillamp([(.84, .66), (.99, .66), (.97, 1.12), (.85, 1.12)]); t.taillamp([(-l - .05, .66), (-l + .1, .66), (-l + .1, 1.12), (-l - .05, 1.12)], "side")
    t.plate("back", .92); t.rect("back", .08, 1.02, .16, 1.12, (30, 31, 33), r=.01)
    if ambulance:
        red, blue, yellow = (196, 30, 34), (24, 74, 160), (226, 222, 60)
        free = np.asarray(t.dye) > 200
        def band(view, pts, c):
            m = Image.new("L", t.col.size, 0); ImageDraw.Draw(m).polygon([t.px(view, *p) for p in pts], fill=255)
            m = Image.fromarray((np.asarray(m) * free).astype("u1")); t.col.paste(c, (0, 0), m); t.dye.paste(0, (0, 0), m)
        band("side", [(-l, .72), (l, .72), (l, .98), (-l, .98)], red)
        for i, x in enumerate(np.arange(-l, l, .3)): band("side", [(x, .72), (x + .15, .72), (x + .3, .98), (x + .15, .98)], yellow)
        band("back", [(-1, .55), (1, .55), (1, .9), (-1, .9)], yellow); [band("back", [(x, .55), (x + .14, .55), (x + .28, .9), (x + .14, .9)], red) for x in np.arange(-1.1, 1, .28)]
        def star(view, a, b, r):
            for k in range(3):
                q = k * np.pi / 3 + (np.pi / 2 if view != "top" else 0); d, n = np.array([np.cos(q), np.sin(q)]) * r, np.array([-np.sin(q), np.cos(q)]) * r * .3
                t.poly(view, [tuple(np.array([a, b]) + s1 * d + s2 * n) for s1, s2 in ((1, 1), (1, -1), (-1, -1), (-1, 1))], blue)
        star("side", -1.9, 1.5, .27); star("top", -1.2, 0, .5)
        t.rect("side", -1.15, 1.42, -.08, 1.8, (238, 238, 238)); 
        for x0, x1, y0, y1 in ((-.78, -.44, 1.55, 1.66), (-.665, -.555, 1.44, 1.77)): t.rect("side", x0, y0, x1, y1, red)
        t.text("top", 2.3, 0, .17, "AMBULANCE", red, 90); t.text("top", .35, 0, .17, "AMBULANCE", red, 90); t.text("back", 0, 1.88, .1, "AMBULANCE", red)
    return t.finish(.5 if ambulance else 1.1)


def bus():
    s = Shape("bus"); t = Sheet(s); l = 6
    t.rect("side", -l, 0, l, .42, (36, 37, 39))
    t.rect("side", -l, 1.08, l, 2.62, (18, 19, 21))
    edges = [-5.55, -4.35, -3.1, -1.85, -.85, .45, 1.6, 2.75]
    for a, b in zip(edges[:-1], edges[1:]):
        if (a, b) == (-.85, .45): continue
        t.glass("side", [(a + .05, 1.2), (b - .05, 1.2), (b - .05, 2.5), (a + .05, 2.5)]); t.line("side", [(a + .05, 2.16), (b - .05, 2.16)], (26, 28, 31), .03, 0)
    for x0 in (-.8, 4.35):                                 # folding doors
        t.rect("side", x0, .4, x0 + 1.2, 2.62, (22, 23, 25), r=.03)
        for k in (0, .6): t.glass("side", [(x0 + k + .07, .6), (x0 + k + .53, .6), (x0 + k + .53, 2.5), (x0 + k + .07, 2.5)])
    t.glass("side", [(2.82, 1.2), (4.25, 1.2), (4.25, 2.5), (2.82, 2.5)]); t.glass("side", [(5.62, 1.15), (5.95, 1.15), (5.85, 2.5), (5.62, 2.5)])
    for x in np.arange(-5.2, 5.5, .95): t.seam("side", [(x, .44), (x, 1.05)], .02)
    t.line("side", [(-l, 1.06), (l, 1.06)], (200, 40, 32), .05, 0); t.line("side", [(-l, 2.7), (l, 2.7)], (215, 216, 218), .03, 255)
    t.rect("side", -2.55, .52, -.95, .98, (238, 232, 214), r=.02); t.rect("side", -2.5, .56, -1.95, .94, (206, 60, 44)); t.text("side", -1.45, .76, .13, "SENF", (30, 60, 120))
    t.arches(.08)
    for x in (-4.6, 0, 2.6): t.rect("side", x, .92, x + .14, .97, (228, 128, 26), 0, 0)
    for x in np.arange(-5.4, 5.6, .9): t.line("top", [(x, -1.1), (x, 1.1)], (206, 207, 209), .04, 255)
    for x in (-3.9, 2.3): t.rect("top", x, -.42, x + .85, .42, (214, 215, 217), 255, r=.05); t.line("top", [(x, -.42), (x + .85, -.42), (x + .85, .42), (x, .42), (x, -.42)], (120, 122, 126), .03, 160)
    t.rect("front", -1.4, 0, 1.4, .5, (36, 37, 39)); t.glass("front", [(-1.17, 1.12), (1.17, 1.12), (1.06, 2.56), (-1.06, 2.56)])
    t.rect("front", -.98, 2.62, .98, 2.9, (12, 12, 13), r=.03); t.text("front", 0, 2.76, .16, "42  CENTRE", (255, 170, 40)); 
    for i in range(3): t.line("front", [(-.9 + i * .1, 1.13), (-.25, 1.75 + i * .01)], (10, 10, 11), .02, 0); t.line("front", [(.95 - i * .1, 1.13), (.2, 1.7 + i * .01)], (10, 10, 11), .02, 0)
    t.headlamp([(.66, .66), (1.12, .66), (1.18, .9), (.72, .9)]); t.headlamp([(l - .5, .7), (l + .02, .66), (l + .02, .9), (l - .4, .88)], "side"); t.slats("front", -.5, .62, .5, .86, 4); t.plate("front", .46)
    for z in (-1, 1): t.rect("front", z * 1.0, .94, z * 1.2, 1.0, (230, 130, 26), 0, 200)
    t.rect("back", -1.4, 0, 1.4, .5, (36, 37, 39)); t.glass("back", [(-.95, 1.95), (.95, 1.95), (.9, 2.62), (-.9, 2.62)]); t.slats("back", -.8, .72, .8, 1.42, 9); t.seam("back", [(-1, .55), (-1, 1.85), (1, 1.85), (1, .55)])
    t.taillamp([(1.03, .7), (1.2, .7), (1.2, 1.3), (1.05, 1.3)]); t.plate("back", 1.62); t.rect("back", -.35, 2.68, .35, 2.84, (12, 12, 13)); t.text("back", 0, 2.76, .1, "42", (255, 170, 40))
    return t.finish(1.1)


def cab():
    s = Shape("cab"); t = Sheet(s); l = 1.15
    t.rect("side", -l, 0, l, .78, (32, 33, 35))
    for y in (.5, .72): t.rect("side", .62, y, 1.02, y + .07, (90, 93, 97), r=.02)
    t.seam("side", [(-.35, 1.18), (-.35, 2.7), (.9, 2.6), (.98, 1.6), (.98, .82), (.66, .82), (.62, 1.0)])
    t.glass("side", [(-.25, 1.68), (.9, 1.68), (.78, 2.5), (-.25, 2.55)])
    t.rect("side", -.27, 1.42, -.05, 1.49, (32, 33, 35), r=.02); t.arches(.07)
    for y in (1.25, 1.32, 1.39): t.line("side", [(-1.1, y), (-.45, y)], (198, 199, 202), .015, 255)
    t.seam("side", [(-.5, .8), (-.5, 2.75)])
    t.rect("front", -1.3, 0, 1.3, .72, (34, 35, 37)); t.glass("front", [(-1.05, 1.62), (1.05, 1.62), (.95, 2.42), (-.95, 2.42)])
    t.rect("front", -1.0, 2.46, 1.0, 2.58, (20, 21, 23), r=.03)
    for z in np.linspace(-.8, .8, 5): t.rect("front", z - .06, 2.66, z + .06, 2.71, (240, 170, 50), 0, 160)
    t.slats("front", -.85, .92, .85, 1.42, 6, frame=(150, 153, 157)); t.oval("front", 0, 1.5, .07, .07, (205, 208, 212))
    t.headlamp([(.72, .52), (1.12, .52), (1.14, .7), (.72, .7)]); t.headlamp([(l - .3, .54), (l + .02, .52), (l + .02, .7), (l - .3, .7)], "side"); t.plate("front", .58)
    for z0, z1 in ((-.75, -.05), (.0, .7)): t.line("front", [(z0, 1.64), (z1, 1.9)], (10, 10, 11), .012, 0)
    t.rect("back", -1.3, 0, 1.3, 3, (44, 45, 48), 60); t.glass("back", [(-.6, 1.9), (.6, 1.9), (.6, 2.3), (-.6, 2.3)])
    t.rect("top", -.6, -.4, .1, .4, (214, 215, 217), 255, r=.05); t.line("top", [(-.6, -.4), (.1, -.4), (.1, .4), (-.6, .4), (-.6, -.4)], (120, 122, 126), .012, 160)
    return t.finish(1.2)


def tram():
    s = Shape("tram"); t = Sheet(s); l = 5
    t.rect("side", -l, 0, l, .5, (44, 45, 48)); t.rect("side", -l, 1.22, l, 2.5, (18, 19, 21))
    for a, b in ((-4.85, -3.65), (-2.15, -.95), (-.85, .35), (1.85, 3.2)): t.glass("side", [(a, 1.32), (b, 1.32), (b, 2.42), (a, 2.42)])
    for x0 in (-3.55, .45):
        t.rect("side", x0, .42, x0 + 1.3, 2.6, (22, 23, 25), r=.03)
        for k in (0, .65): t.glass("side", [(x0 + k + .07, .75), (x0 + k + .58, .75), (x0 + k + .58, 2.45), (x0 + k + .07, 2.45)])
    t.glass("side", [(3.35, 1.32), (4.75, 1.32), (4.35, 2.42), (3.35, 2.42)])
    t.line("side", [(-l, 1.14), (l, 1.14)], (214, 215, 217), .05, 0); t.line("side", [(-l, 2.66), (l, 2.66)], (60, 62, 66), .04, 60)
    for x in np.arange(-4.6, 4.8, 1.15): t.seam("side", [(x, .52), (x, 1.1)], .018)
    t.rect("front", -1.3, 0, 1.3, .5, (44, 45, 48)); t.glass("front", [(-1.12, 1.3), (1.12, 1.3), (.96, 2.56), (-.96, 2.56)])
    t.rect("front", -.7, 2.64, .7, 2.88, (12, 12, 13), r=.03); t.text("front", 0, 2.76, .14, "7 HARBOUR", (255, 170, 40)); t.line("front", [(-.7, 1.32), (.15, 2.0)], (10, 10, 11), .025, 0)
    t.headlamp([(.6, .78), (1.02, .8), (1.08, 1.0), (.66, .98)]); t.headlamp([(l - .5, .82), (l + .02, .78), (l + .02, .98), (l - .4, 1.0)], "side"); t.line("front", [(-1.2, .68), (1.2, .68)], (40, 41, 44), .04, 0)
    t.rect("back", -1.3, 0, 1.3, 3.3, (40, 41, 44), 0); t.rect("back", -.5, .5, .5, 2.4, (18, 19, 21), r=.03)
    for x in (-3.4, -.6, 2.4): t.rect("top", x, -.5, x + 1.3, .5, (150, 153, 157), 0, r=.04); t.slats("top", x + .1, -.38, x + 1.2, .38, 5)
    for x in np.arange(-4.5, 4.4, 1): t.line("top", [(x, -.95), (x, .95)], (208, 209, 211), .035, 255)
    return t.finish(1.1)


LAYERS = [("sedan", lambda: car("sedan")), ("hatch", lambda: car("hatch")), ("estate", lambda: car("estate")), ("suv", lambda: car("suv")), ("coupe", lambda: car("coupe")),
          ("police", lambda: car("sedan", True)), ("van", van), ("bus", bus), ("cab", cab), ("tram", tram), ("ambulance", lambda: van(True)),
          ("saloon80", lambda: old_car("saloon80")), ("wagon80", lambda: old_car("wagon80")), ("coupe70", lambda: old_car("coupe70")), ("compact70", lambda: old_car("compact70"))]
