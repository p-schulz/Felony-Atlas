#!/usr/bin/env python3
"""Paints godot/assets/textures/leaves.png: eight twigs, each with its root at the bottom, and what bushes and meadows need.

  python3 tools/paint-leaves.py          (needs Pillow)

Not colours but data for shaders/plant.gdshader, which tints them by species and season:
r how bright, g a number per leaf, b 1 where it is wood, a third where it is blossom, a cut-out.
"""
import math, os, random
from PIL import Image, ImageDraw

CELL, SS = 256, 4
S = CELL * SS
rnd = random.Random(7)

def leaf(d, x, y, a, l, w, shape, shade):
    """A leaf from (x, y) along the angle a: one half in the light, one in the shade."""
    pid = rnd.randrange(256)
    n = 14
    def half(side):
        pts = []
        for i in range(n + 1):
            t = i / n
            if shape == "heart": r = math.sin(math.pi * t ** 0.6) * (1 - 0.25 * t)
            elif shape == "maple": r = math.sin(math.pi * t ** 0.75) * (0.62 + 0.55 * abs(math.sin(t * math.pi * 2.5 + 0.4)))
            elif shape == "oak": r = math.sin(math.pi * t ** 1.25) * (0.8 + 0.28 * math.cos(t * math.pi * 7))
            elif shape == "petal": r = math.sin(math.pi * t ** 1.4) * 1.1
            else: r = math.sin(math.pi * t)
            u, v = t * l, side * r * w / 2
            pts.append((x + math.cos(a) * u - math.sin(a) * v, y + math.sin(a) * u + math.cos(a) * v))
        return pts
    s = shade * rnd.uniform(0.86, 1.1)
    for side, k in ((1, 1.0), (-1, 0.8)):
        d.polygon(half(side), fill=(min(255, int(235 * s * k)), pid, 0, 255))
    d.line([(x, y), (x + math.cos(a) * l * 0.9, y + math.sin(a) * l * 0.9)], fill=(int(150 * s), pid, 0, 255), width=SS)

def wood(d, a, b, w): d.line([a, b], fill=(170, 128, 255, 255), width=max(1, int(w * SS)))

def twig(shape, l, w, count, spread=0.95):
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    tips = []
    root = (S / 2, S * 0.99)
    top = (S * 0.52, S * 0.3)
    wood(d, root, top, 3)
    for i in range(9):
        t = 0.1 + 0.85 * i / 8
        p = (root[0] + (top[0] - root[0]) * t, root[1] + (top[1] - root[1]) * t)
        a = -math.pi / 2 + (1 if i % 2 else -1) * (1.15 - 0.55 * t)
        q = S * (0.36 - 0.1 * abs(t - 0.5)) * rnd.uniform(0.8, 1.1)
        e = (p[0] + math.cos(a) * q, p[1] + math.sin(a) * q)
        wood(d, p, e, 1.6)
        tips += [(p, e, a)]
    tips.append((root, top, -math.pi / 2))
    # Dark ones first, bright ones on top.
    for i in range(count):
        p, e, a = rnd.choice(tips)
        t = rnd.uniform(0.25, 1.05)
        x, y = p[0] + (e[0] - p[0]) * t, p[1] + (e[1] - p[1]) * t
        L = l * SS * rnd.uniform(0.75, 1.15)
        b = a + rnd.uniform(-spread, spread) * 1.3
        # Inside the cell, or it would be cut off straight.
        for _ in range(8):
            ex, ey = x + math.cos(b) * L, y + math.sin(b) * L
            if S * 0.04 < ex < S * 0.96 and S * 0.04 < ey < S * 0.97: break
            b += 0.7
        else: continue
        leaf(d, x, y, b, L, w * SS * rnd.uniform(0.85, 1.1), shape, 0.5 + 0.5 * i / count)
    return im

def spruce():
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    def needles(p, e, l, shade):
        n = int(math.hypot(e[0] - p[0], e[1] - p[1]) / (3.4 * SS))
        a = math.atan2(e[1] - p[1], e[0] - p[0])
        pid = rnd.randrange(256)
        for i in range(n):
            t = i / max(1, n - 1)
            x, y = p[0] + (e[0] - p[0]) * t, p[1] + (e[1] - p[1]) * t
            for s in (-1, 1):
                b = a + s * rnd.uniform(0.5, 0.95)
                k = l * SS * (1 - 0.45 * t) * rnd.uniform(0.8, 1.1)
                d.line([(x, y), (x + math.cos(b) * k, y + math.sin(b) * k)], fill=(int(235 * shade * rnd.uniform(0.75, 1.05)), pid, 0, 255), width=int(2.0 * SS))
    root, top = (S / 2, S * 0.99), (S / 2, S * 0.05)
    for i in range(12):
        t = 0.05 + 0.86 * i / 11
        for s in (-1, 1):
            p = (S / 2, root[1] + (top[1] - root[1]) * t)
            q = S * 0.45 * (1 - 0.82 * t) * rnd.uniform(0.85, 1.05)
            a = -math.pi / 2 + s * 0.98
            e = (p[0] + math.cos(a) * q, p[1] + math.sin(a) * q)
            wood(d, p, e, 1.5); needles(p, e, 10.5, 0.55 + 0.3 * t + 0.12 * (s > 0))
    wood(d, root, top, 3); needles(root, top, 15, 1.0)
    return im

def pine():
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    tufts = [(S * 0.5, S * 0.4)] + [(S * (0.5 + 0.3 * math.cos(k * 1.05 + 0.3)), S * (0.45 + 0.27 * math.sin(k * 1.05 + 0.3))) for k in range(6)] + [(S * 0.36, S * 0.3), (S * 0.62, S * 0.62)]
    for x, y in tufts: wood(d, (S / 2, S * 0.99), (x, y), 2)
    for x, y in tufts:
        pid = rnd.randrange(256)
        for i in range(95):
            a = rnd.uniform(0, 2 * math.pi); l = 40 * SS * rnd.uniform(0.6, 1)
            d.line([(x, y), (x + math.cos(a) * l, y + math.sin(a) * l)], fill=(int(235 * rnd.uniform(0.5, 1)), pid, 0, 255), width=int(2 * SS))
    return im

BLOSSOM = 90
def bloom(d, x, y, r, n, shade):
    """A blossom from above: n petals around a dark middle."""
    pid = rnd.randrange(256); turn = rnd.uniform(0, 6.28)
    for i in range(n):
        a = turn + i * 2 * math.pi / n
        px, py = x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55
        k = r * 0.5
        d.ellipse([px - k, py - k, px + k, py + k], fill=(min(255, int(235 * shade * rnd.uniform(0.85, 1.1))), pid, BLOSSOM, 255))
    k = r * 0.22
    d.ellipse([x - k, y - k, x + k, y + k], fill=(int(110 * shade), pid, BLOSSOM, 255))
def rich():
    im = twig("plain", 26, 15, 210); d = ImageDraw.Draw(im)
    for i in range(15):
        a, q = rnd.uniform(0, 2 * math.pi), S * 0.34 * math.sqrt(rnd.random())
        bloom(d, S / 2 + math.cos(a) * q, S * 0.42 + math.sin(a) * q, rnd.uniform(15, 23) * SS, 5, 0.75 + 0.25 * i / 15)
    return im
def frond():
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    n = 24
    for i in range(n):
        t = i / (n - 1)
        y = S * (0.93 - 0.88 * t)
        l = S * 0.44 * math.sin(math.pi * (0.16 + 0.84 * (1 - t)) ** 0.9) ** 0.8 * (1 - 0.35 * t) / SS
        for s in (-1, 1):
            a = -math.pi / 2 + s * (1.25 - 0.45 * t)
            leaf(d, S / 2, y, a, max(8, l) * SS, 13 * SS * (1 - 0.4 * t), "plain", 0.65 + 0.35 * t)
    d.line([(S / 2, S * 0.99), (S / 2, S * 0.05)], fill=(150, 90, 0, 255), width=3 * SS)
    return im
def blades(d, n, low, high, shade):
    for i in range(n):
        x = S * rnd.uniform(0.32, 0.68); h = S * rnd.uniform(low, high); lean = (x / S - 0.5) * 1.5 + rnd.uniform(-0.25, 0.25)
        pid = rnd.randrange(256); w = rnd.uniform(3.5, 6.0) * SS
        left, right = [], []
        for k in range(9):
            t = k / 8
            px, py = x + lean * h * t * t * 0.55, S * 0.995 - h * t * (1 - 0.12 * abs(lean) * t)
            px = min(S * 0.97, max(S * 0.03, px))
            left.append((px - w * (1 - t) / 2 - SS * 0.4, py)); right.append((px + w * (1 - t) / 2 + SS * 0.4, py))
        d.polygon(left + right[::-1], fill=(min(255, int(235 * shade * rnd.uniform(0.6, 1.05))), pid, 0, 255))
def tuft():
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    blades(d, 34, 0.45, 0.8, 0.7); blades(d, 30, 0.5, 0.95, 1.0)
    return im
def meadow():
    im = Image.new("RGBA", (S, S), (128, 128, 0, 0)); d = ImageDraw.Draw(im)
    blades(d, 30, 0.25, 0.6, 0.85)
    for i in range(9):
        x0, x, y = S * rnd.uniform(0.38, 0.62), S * (0.12 + 0.095 * i), S * rnd.uniform(0.1, 0.42)
        d.line([(x0, S * 0.99), ((x0 + x) / 2 + (x0 - x) * 0.15, (S + y) / 2), (x, y)], fill=(150, rnd.randrange(256), 0, 255), width=int(2.4 * SS), joint="curve")
        bloom(d, x, y, rnd.uniform(15, 21) * SS, rnd.choice([5, 6, 8]), 1.0)
    return im

cells = [twig("heart", 26, 22, 270), twig("maple", 34, 32, 175), twig("plain", 20, 13, 300), twig("oak", 30, 19, 250),
         twig("petal", 17, 15, 330, 2.4), spruce(), pine(), twig("plain", 22, 12, 330),
         rich(), frond(), tuft(), meadow()]
out = Image.new("RGBA", (CELL * 4, CELL * 3))
for i, c in enumerate(cells):
    # Premultiplied while it shrinks: no dark borders.
    small = c.convert("RGBa").resize((CELL, CELL), Image.LANCZOS).convert("RGBA")
    out.paste(small, (i % 4 * CELL, i // 4 * CELL))
# Colour below the cut-out too, for the smaller pictures of the texture.
px = out.load()
for i in range(12):
    x0, y0 = i % 4 * CELL, i // 4 * CELL
    full = [px[x, y] for y in range(y0, y0 + CELL) for x in range(x0, x0 + CELL) if px[x, y][3] > 200 and px[x, y][2] < 60]
    mean = tuple(sum(p[k] for p in full) // len(full) for k in range(3))
    print("cell", i, "covers %.0f %%" % (100 * len(full) / CELL ** 2))
    for y in range(y0, y0 + CELL):
        for x in range(x0, x0 + CELL):
            if px[x, y][3] < 8: px[x, y] = (*mean, 0)
out.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../godot/assets/textures/leaves.png"), optimize=True)
