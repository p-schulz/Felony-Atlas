#!/usr/bin/env python3
"""Paints what police, ambulances and fire engines wear in each country:

    python3 tools/build-liveries.py [out.png]      (needs numpy and Pillow; out.png: all of them at a glance)

Writes godot/assets/textures/livery_<name>.webp and .._half.webp: 2 x 2 pages of 1024 (512) px, laid over the paint
of the vehicle. Page 0 the police saloon, 1 the ambulance, 2 the cab of the
fire engine, all three laid out as in models/shapes.py, and 3 the body of the engine (BODY below).
Which country uses which sheet, the uniforms and the colours of the lamps: godot/scripts/game/livery.gd.

The right side of a vehicle shows a page as it is, the left side mirrored. So that words can be read
there too, shaders/body.gdshader turns what is in WORDS around: that part has to be symmetrical but for the words."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "models"))
from shapes import SHEET, Shape, VIEWS, to_view

OUT = HERE.parent / "godot/assets/textures"
SS = 2
WORDS = {"sedan": (-.92, .92), "van": (-2.55, -.05), "cab": (-.3, .6)}      # m along the side, also in body.gdshader
BODY = {"side": (0, 0, 1024, 512), "top": (0, 512, 1024, 256), "front": (0, 768, 512, 256), "back": (512, 768, 512, 256)}
BW, BH, BL = 2.5, 2.4, 6.0                                                   # m: measures of the engine's body
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

WHITE, SILVER, BLACK, NAVY = (238, 239, 240), (178, 185, 191), (20, 21, 24), (18, 28, 62)
BLUE, SKY, RED, ORANGE = (18, 66, 158), (52, 122, 190), (190, 22, 26), (232, 92, 20)
YELLOW, LIME, GREEN, GOLD = (240, 200, 20), (214, 232, 40), (0, 122, 62), (206, 164, 44)


class Page:
    def __init__(self, shape=None, base=None):
        self.s, n = Shape(shape) if shape else None, SHEET * SS
        self.im = Image.new("RGBA", (n, n), tuple(base) + (255,) if base else (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
    def px(self, view, a, b):
        if self.s:
            x, y, z = (a, b, 0) if view == "side" else (a, 0, b) if view == "top" else (0, b, a)
            u, v = to_view(self.s, view, x, y, z)
        else:
            x, y, w, h = BODY[view]
            u, v = (x + (a / BL + .5) * w, y + (1 - b / BH) * h) if view == "side" else (x + (a / BL + .5) * w, y + (b / BW + .5) * h) if view == "top" else (x + (a / BW + .5) * w, y + (1 - b / BH) * h)
        return float(u) * SS, float(v) * SS
    def poly(self, view, pts, c): self.d.polygon([self.px(view, *p) for p in pts], fill=tuple(c) + (255,))
    def rect(self, view, a0, b0, a1, b1, c): self.poly(view, [(a0, b0), (a1, b0), (a1, b1), (a0, b1)], c)
    def under(self, lo, hi, c, x0=-9, x1=9):
        """A band that follows the shoulder of the car, lo and hi metres below it."""
        l = self.s.L / 2
        xs = np.linspace(max(-l, x0), min(l, x1), 50)
        self.poly("side", [(x, float(self.s.deck_at(x)) - lo) for x in xs] + [(x, float(self.s.deck_at(x)) - hi) for x in xs[::-1]], c)
    def checks(self, view, a0, a1, b0, b1, c, d, n, rows=2):
        """Battenburg: a chequered band, the same from both ends when n is odd."""
        for i in range(n):
            for r in range(rows):
                w, h = (a1 - a0) / n, (b1 - b0) / rows
                self.rect(view, a0 + i * w, b0 + r * h, a0 + (i + 1) * w, b0 + (r + 1) * h, c if (i + r) % 2 == 0 else d)
    def slants(self, view, a0, a1, b0, b1, c, step, lean=.25, share=.5):
        x = a0
        while x < a1 - 1e-6:
            self.poly(view, [(x, b0), (x + step * share, b0), (x + step * share + lean, b1), (x + lean, b1)], c); x += step
    def chevrons(self, view, half, b0, b1, c, d, step=.36):
        """The arrows on the tail."""
        self.rect(view, -half, b0, half, b1, c)
        for y in np.arange(b0 - half, b1, step):
            for m in (-1, 1):
                q = [(0, y + half * .8), (0, y + half * .8 + step / 2), (m * half, y + step / 2), (m * half, y)]
                self.poly(view, [(a, min(max(b, b0), b1)) for a, b in q], d)
    def text(self, view, a, b, h, s, c, turn=0, wide=9.0, edge=None):
        """Letters h metres high round a, b, squeezed into `wide` metres."""
        x, y = self.px(view, a, b)
        x1, y1 = self.px(view, a + 1, b); x2, y2 = self.px(view, a, b + 1)
        ax, ay = abs(x1 - x), abs(y2 - y)
        across, along = (ax, ay) if not turn else (ay, ax)
        f = ImageFont.truetype(FONT, 160)
        l, t, r, bt = f.getbbox(s, stroke_width=14 if edge else 0)
        im = Image.new("RGBA", (int(r - l), int(bt - t)), (0, 0, 0, 0))
        ImageDraw.Draw(im).text((-l, -t), s, font=f, fill=tuple(c) + (255,), stroke_width=14 if edge else 0, stroke_fill=tuple(edge or c) + (255,))
        k = h / (f.getbbox("H")[3] - f.getbbox("H")[1])
        im = im.resize((max(1, int(min(im.width * k, wide) * across)), max(1, int(im.height * k * along))), Image.LANCZOS)
        if turn: im = im.rotate(turn, expand=True)
        self.im.alpha_composite(im, (max(0, int(x - im.width / 2)), max(0, int(y - im.height / 2))))
    def cross(self, view, a, b, r, c):
        for u, v in ((r, r * .34), (r * .34, r)): self.rect(view, a - u, b - v, a + u, b + v, c)
    def star(self, view, a, b, r, c, arms=6, inner=.3):
        """arms 6: the star of the ambulances; 5: a sheriff's."""
        if arms == 6:
            for k in range(3):
                q = k * np.pi / 3 + (np.pi / 2 if view != "top" else 0)
                d, n = np.array([np.cos(q), np.sin(q)]) * r, np.array([-np.sin(q), np.cos(q)]) * r * inner
                self.poly(view, [tuple(np.array([a, b]) + e * d + g * n) for e, g in ((1, 1), (1, -1), (-1, -1), (-1, 1))], c)
        else: self.poly(view, [(a + np.sin(i * np.pi / 5) * r * (1 if i % 2 == 0 else .42), b + np.cos(i * np.pi / 5) * r * (1 if i % 2 == 0 else .42)) for i in range(10)], c)
    def done(self): return self.im.resize((SHEET, SHEET), Image.LANCZOS)


# ---------- police: 4.6 m, doors from -1 to 1, the shoulder at .9, bonnet from 1.1, boot from -1.6 ----------
def police(q):
    kind, base, c, d, word = q["kind"], q["base"], q["c"], q["d"], q["word"]
    p = Page("sedan", base)
    ink = q.get("ink", WHITE)
    hood = q.get("hood", c)
    if kind == "doors":                    # a coloured body between lighter ends, a line in signal colour
        p.under(.0, .42, c); p.under(.42, .47, d)
        p.poly("top", [(1.05, -.74), (2.3, -.6), (2.3, .6), (1.05, .74)], c); p.rect("top", -2.3, -.62, -1.55, .62, c)
        p.rect("front", -.9, .56, .9, .62, d); p.rect("back", -.9, .40, .9, .92, c); p.rect("back", -.9, .36, .9, .40, d)
        p.text("side", 0, .66, .2, word, ink, wide=1.7); hood = ink
    elif kind == "stripe":                 # one wide and one thin line, the word on the doors
        p.under(.26, .44, c); p.under(.47, .51, d)
        p.rect("side", -.9, .36, .9, .9, base); p.under(.26, .44, c, -.9, -.86); p.under(.26, .44, c, .86, .9)
        p.text("side", 0, .66, .22, word, c, wide=1.6); p.rect("side", -.8, .44, .8, .5, d)
        p.rect("back", -.9, .74, .9, .86, c); p.rect("back", -.9, .69, .9, .72, d)
        for z in (-1, 1): p.poly("top", [(1.1, z * .8), (2.3, z * .66), (2.3, z * .52), (1.1, z * .64)], c)
    elif kind == "battenburg":
        p.checks("side", -2.3, 2.3, .38, .88, c, d, q.get("n", 11)); p.rect("side", -.75, .52, .75, .76, c); p.text("side", 0, .64, .15, word, ink, wide=1.35)
        p.chevrons("back", .92, .34, 1.0, YELLOW, RED, .3); p.rect("back", -.5, .84, .5, .98, c); p.text("back", 0, .91, .1, word, WHITE, wide=.9)
    elif kind == "panda":                  # black with white doors and roof
        p.poly("side", [(-1.02, .1), (1.02, .1), (1.02, 1.6), (-1.02, 1.6)], c); p.rect("top", -1.15, -1, .7, 1, c)
        p.text("side", 0, .72, .2, word, d, wide=1.5)
        if q.get("star"): p.star("side", 0, .47, .1, q["star"], 5)
        hood = ink
    elif kind == "slant":                  # stripes in two colours, leaning forward
        for x in (-1.95, -1.55, 1.12, 1.52): p.poly("side", [(x, .2), (x + .19, .2), (x + .47, 1.0), (x + .28, 1.0)], c); p.poly("side", [(x + .2, .2), (x + .37, .2), (x + .65, 1.0), (x + .48, 1.0)], d)
        p.text("side", 0, .68, .21, word, c, wide=1.6); p.rect("side", -.8, .48, .8, .53, d)
        for x in (1.15, 1.6): p.poly("top", [(x, -.8), (x + .2, -.8), (x + .5, .8), (x + .3, .8)], c); p.poly("top", [(x + .22, -.8), (x + .38, -.8), (x + .68, .8), (x + .52, .8)], d)
        p.slants("back", -.9, .8, .4, .95, d, .5, .2); hood = c
    elif kind == "sillitoe":               # three rows of small squares
        p.checks("side", -2.3, 2.3, .3, .53, c, d, 45, 3); p.text("side", 0, .67, .2, word, c, wide=1.6)
        p.rect("back", -.9, .4, .9, .62, c); p.checks("back", -.9, .9, .66, .84, c, d, 19, 3)
    if kind != "slant": p.text("top", 1.68, 0, .22, word, hood, 90, wide=1.0)
    p.text("top", -.35, 0, .34, q.get("roof", "97"), q.get("mark", BLACK if kind == "panda" else c), 90)
    p.text("top", -1.95, 0, .16, word, hood, 270, wide=1.1)      # read from behind
    return p.done()


# ---------- ambulance: 5.35 m, cargo space from -2.6 to 0, 2 m high, the seat window up to x 1.8 ----------
def medic(q):
    base, c, d, word, sign = q["base"], q["c"], q["d"], q["word"], q["sign"]
    p = Page("van", base)
    if q["kind"] == "battenburg":
        p.checks("side", -2.68, 2.68, .55, 1.08, c, d, 13); p.chevrons("back", 1, .5, 1.1, YELLOW, RED, .34)
    elif q["kind"] == "stripe":
        p.rect("side", -2.7, .72, 2.7, 1.04, c); p.rect("side", -2.7, .63, 2.7, .68, d)
        p.rect("back", -1, .72, 1, 1.0, c); p.slants("back", -1.1, 1, .5, .68, d, .28, .1)
    else:                                  # blocks that lean
        p.rect("side", -2.7, .7, 2.7, 1.02, c); p.slants("side", .15, 2.7, .7, 1.02, d, .34, .2); p.slants("side", -2.95, -2.6, .7, 1.02, d, .34, .2)
        p.chevrons("back", 1, .5, 1.05, d, c, .34)
    p.rect("side", -2.5, 1.18, -.1, 1.88, base)
    p.text("side", -1.3, 1.30, .17, word, q.get("ink", c), wide=2.2)
    mark = (lambda v, a, b, r: p.cross(v, a, b, r, RED)) if sign == "cross" else (lambda v, a, b, r: p.star(v, a, b, r, BLUE))
    if sign == "cross" and base != WHITE: p.rect("side", -1.62, 1.44, -.98, 1.9, WHITE); p.rect("top", -1.75, -.5, -.65, .5, WHITE)
    mark("side", -1.3, 1.66, .2); mark("top", -1.2, 0, .42)
    p.text("top", 2.32, 0, .2, word, q.get("ink", c), 90, wide=1.3); p.text("top", .3, 0, .2, word, q.get("ink", c), 90, wide=1.4)
    p.text("back", 0, 1.88, .1, word, q.get("ink", c), wide=1.3)
    return p.done()


# ---------- fire engine ----------
def cab(q):
    base, c, d, word = q["base"], q["c"], q["d"], q["word"]
    p = Page("cab", base)
    if q["kind"] == "battenburg":
        p.checks("side", -1.15, 1.15, .85, 1.45, c, d, 5); p.rect("front", -1.3, .72, 1.3, .9, d)
    elif q["kind"] == "white": p.rect("side", -1.2, 1.6, 1.2, 3.0, c); p.rect("top", -1.2, -1.3, 1.2, 1.3, c); p.rect("front", -1.3, 1.45, 1.3, 3.1, c); p.rect("side", -1.2, 1.1, 1.2, 1.2, d)
    elif q["kind"] == "slant":
        p.rect("side", -1.2, .85, 1.2, 1.45, c); p.slants("side", -1.5, 1.2, .85, 1.45, d, .5, .35); p.rect("front", -1.3, .72, 1.3, .9, c)
    else: p.rect("side", -1.2, 1.02, 1.2, 1.3, c); p.rect("side", -1.2, .94, 1.2, .98, d); p.rect("front", -1.3, .42, 1.3, .88, c)
    p.rect("side", -.28, 1.05, .58, 1.36, base); p.text("side", .15, 1.2, .22, q["call"], q.get("ink", c), wide=.7)
    p.text("front", 0, 2.52, .1, word, WHITE, wide=1.8)
    p.text("top", .1, 0, .5, q["call"], q.get("ink", c) if q["kind"] != "white" else base, 90, wide=1.8)
    return p.done()
def body(q):
    base, c, d, word = q["base"], q["c"], q["d"], q["word"]
    p = Page(None, base)
    # Side: a frame, five roller shutters, the band with the word above them, steps below.
    dark, alu = tuple(int(v * .55) for v in base), (158, 163, 168)
    p.rect("side", -3, 0, 3, .16, BLACK)
    n, w = 5, 1.1
    for i in range(n):
        x0 = -2.88 + i * 1.165
        p.rect("side", x0 - .03, .2, x0 + w + .03, 1.62, dark); p.rect("side", x0, .24, x0 + w, 1.58, alu)
        for y in np.arange(.24, 1.56, .067): p.rect("side", x0, y, x0 + w, y + .014, (104, 109, 114)); p.rect("side", x0, y + .03, x0 + w, y + .045, (186, 190, 194))
        p.rect("side", x0 + .1, .26, x0 + w - .1, .3, (60, 63, 67)); p.rect("side", x0 + w / 2 - .09, .34, x0 + w / 2 + .09, .39, BLACK)
    if q["kind"] == "battenburg": p.checks("side", -3, 3, 1.68, 2.3, c, d, 17); p.rect("side", -1.75, 1.72, 1.75, 2.26, base)
    elif q["kind"] == "slant":
        p.rect("side", -3, 1.7, 3, 2.28, c); [p.poly("side", [(m * x, 1.7), (m * (x + .22), 1.7), (m * (x + .42), 2.28), (m * (x + .2), 2.28)], d) for m in (-1, 1) for x in (1.7, 2.15, 2.6)]; p.rect("side", -1.7, 1.7, 1.7, 2.28, base)
    elif q["kind"] == "white": p.rect("side", -3, 1.68, 3, 2.32, c)
    else: p.rect("side", -3, 1.70, 3, 1.78, c); p.rect("side", -3, 2.24, 3, 2.28, d)
    p.text("side", 0, 2.0, .3, word, base if q["kind"] == "white" else q.get("ink", c), wide=3.2)
    p.chevrons("back", 1.25, .2, 1.1, *q.get("tail", (YELLOW, RED)), .4)
    p.rect("back", -.62, 1.16, .62, 2.05, dark); p.rect("back", -.56, 1.18, .56, 2.0, alu)
    for y in np.arange(1.18, 1.98, .067): p.rect("back", -.56, y, .56, y + .014, (104, 109, 114))
    p.text("back", 0, 2.2, .16, word, q.get("ink", c) if q["kind"] != "white" else WHITE, wide=2.1)
    for z in (-1, 1): p.rect("back", z * .78, 1.2, z * 1.1, 1.5, dark); p.rect("back", z * .82, 1.24, z * 1.06, 1.46, (150, 20, 18))
    p.rect("front", -1.25, 0, 1.25, 2.4, dark)
    # Top: a walkway, lockers, the hatch; the ladder itself is a model.
    p.rect("top", -2.9, -1.15, 2.9, 1.15, (96, 100, 104))
    for x in np.arange(-2.85, 2.85, .12): p.rect("top", x, -1.1, x + .02, 1.1, (126, 130, 134))
    for z in (-1, 1): p.rect("top", -2.6, z * .72, 1.4, z * 1.08, alu); p.rect("top", -.62, z * .72, -.58, z * 1.08, dark)
    p.rect("top", 1.75, -.4, 2.55, .4, (60, 63, 67))
    return p.done()


FIRE = (178, 20, 20)
def look(p, m, f): return dict(police=p, medic=m, fire=f)
def P(kind, word, base, c, d, **k): return dict(kind=kind, word=word, base=base, c=c, d=d, **k)
def M(kind, word, base, c, d, sign="star", **k): return dict(kind=kind, word=word, base=base, c=c, d=d, sign=sign, **k)
def F(kind, word, call, c, d, base=FIRE, **k): return dict(kind=kind, word=word, call=call, base=base, c=c, d=d, **k)
LOOKS = {
    "de": look(P("doors", "POLIZEI", SILVER, BLUE, LIME, mark=BLUE), M("stripe", "RETTUNGSDIENST", WHITE, RED, LIME, "cross"), F("stripe", "FEUERWEHR", "112", WHITE, LIME)),
    "at": look(P("stripe", "POLIZEI", SILVER, BLUE, RED), M("stripe", "RETTUNG", WHITE, RED, RED, "cross"), F("stripe", "FEUERWEHR", "122", WHITE, WHITE)),
    "ch": look(P("stripe", "POLICE", WHITE, ORANGE, BLUE, ink=ORANGE), M("blocks", "AMBULANCE", WHITE, YELLOW, RED, ink=RED), F("stripe", "FEUERWEHR", "118", YELLOW, WHITE)),
    "fr": look(P("stripe", "POLICE", WHITE, BLUE, RED), M("stripe", "AMBULANCE", WHITE, BLUE, YELLOW), F("stripe", "SAPEURS-POMPIERS", "18", YELLOW, WHITE)),
    "it": look(P("doors", "POLIZIA", SKY, WHITE, WHITE, ink=SKY, mark=WHITE), M("stripe", "AMBULANZA", WHITE, ORANGE, BLUE), F("stripe", "VIGILI DEL FUOCO", "115", WHITE, WHITE)),
    "es": look(P("doors", "POLICIA", WHITE, NAVY, RED, mark=NAVY), M("blocks", "AMBULANCIA", YELLOW, ORANGE, WHITE, ink=NAVY), F("stripe", "BOMBEROS", "112", YELLOW, YELLOW)),
    "nl": look(P("slant", "POLITIE", WHITE, BLUE, ORANGE), M("slant", "AMBULANCE", YELLOW, BLUE, RED, ink=BLUE), F("slant", "BRANDWEER", "112", WHITE, BLUE, ink=WHITE)),
    "gb": look(P("battenburg", "POLICE", WHITE, BLUE, YELLOW), M("battenburg", "AMBULANCE", YELLOW, GREEN, YELLOW), F("battenburg", "FIRE AND RESCUE", "999", FIRE, YELLOW, ink=WHITE)),
    "se": look(P("battenburg", "POLIS", WHITE, BLUE, YELLOW, n=9), M("battenburg", "AMBULANS", YELLOW, GREEN, YELLOW), F("stripe", "BRANDKÅR", "112", YELLOW, WHITE)),
    "no": look(P("slant", "POLITI", WHITE, NAVY, YELLOW), M("battenburg", "AMBULANSE", YELLOW, GREEN, YELLOW), F("stripe", "BRANN", "110", WHITE, YELLOW)),
    "pl": look(P("doors", "POLICJA", SILVER, BLUE, WHITE, mark=BLUE), M("stripe", "AMBULANS", YELLOW, RED, BLUE), F("white", "STRAŻ POŻARNA", "998", WHITE, WHITE)),
    "us": look(P("panda", "POLICE", BLACK, WHITE, BLACK, star=GOLD), M("stripe", "AMBULANCE", WHITE, RED, BLUE), F("white", "FIRE DEPT", "911", WHITE, GOLD)),
    "jp": look(P("panda", "POLICE", BLACK, WHITE, BLACK), M("stripe", "AMBULANCE", WHITE, RED, RED), F("stripe", "FIRE DEPT", "119", WHITE, WHITE, base=(186, 14, 22))),
    "au": look(P("sillitoe", "POLICE", WHITE, BLUE, WHITE), M("blocks", "AMBULANCE", WHITE, RED, YELLOW), F("battenburg", "FIRE RESCUE", "000", FIRE, YELLOW, ink=WHITE)),
    "int": look(P("stripe", "POLICE", WHITE, BLUE, BLUE), M("stripe", "AMBULANCE", WHITE, RED, BLUE), F("stripe", "FIRE", "112", WHITE, YELLOW)),
}


def recipe(like, mode):
    """The import settings of a sheet of the vehicles, cut into 2 x 2."""
    t = (OUT / f"{like}.webp.import").read_text().split("[params]")[0].split("[deps]")[0].split("uid=")[0].rstrip()
    return t + f"\n\n[params]\n\ncompress/mode={mode}\ncompress/high_quality={str(mode == 2).lower()}\ncompress/lossy_quality=0.85\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=2\nslices/vertical=2\n"
def main():
    sheet = {}
    for name, q in LOOKS.items():
        pages = [police(q["police"]), medic(q["medic"]), cab(q["fire"]), body(q["fire"])]
        im = Image.new("RGBA", (2 * SHEET, 2 * SHEET))
        for i, p in enumerate(pages): im.paste(p, (i % 2 * SHEET, i // 2 * SHEET))
        sheet[name] = im
        im = im.convert("RGB"); im.save(OUT / f"livery_{name}.webp", quality=88, method=5)
        im.resize((SHEET, SHEET), Image.LANCZOS).save(OUT / f"livery_{name}_half.webp", quality=88, method=5)
        for f, like, mode in ((f"livery_{name}", "bodies", 2), (f"livery_{name}_half", "bodies_half", 1)):
            t = OUT / f"{f}.webp.import"
            if not t.exists(): t.write_text(recipe(like, mode))
    if len(sys.argv) > 1:
        all_ = Image.new("RGB", (5 * 512, -(-len(sheet) // 5) * 512))
        for i, im in enumerate(sheet.values()): all_.paste(im.convert("RGB").resize((508, 508), Image.LANCZOS), (i % 5 * 512, i // 5 * 512))
        all_.save(sys.argv[1])


if __name__ == "__main__": main()
