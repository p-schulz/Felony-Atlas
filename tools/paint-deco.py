#!/usr/bin/env python3
"""Paints godot/assets/textures/deco.webp: the walls of Nocturne (docs/deco-plan.md), eight sheets of 1024 x 1024.

Each sheet is 12 x 12 m of wall: four bays by four storeys. It holds no colours but what is where:
  red    how far forward: 0 recess, 0.5 wall, 1 pale trim. On glass: a gleam
  green  glass
  blue   gold, a line. Together with green: coloured glass that is lit for itself (suns, lancets)
Colour, light and which house gets what: shaders/surface.gdshaderinc, painting().

  python3 tools/paint-deco.py           (needs Pillow and numpy)
"""
import math, os
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

N, OVER, M = 1024, 3, 12.0
K = N * OVER / M
OUT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "textures", "deco.webp")
DEEP, LOW, WALL, SPAN, TRIM = 0, 60, 128, 165, 255


class Sheet:
    """x along the wall, z up, in metres. What sticks out over the left or right edge comes back on the other side."""
    def __init__(s, tone=WALL):
        size = (N * OVER, N * OVER)
        s.ch = [Image.new("L", size, c) for c in (tone, 0, 0)]
        s.d = [ImageDraw.Draw(c) for c in s.ch]

    def poly(s, pts, tone=None, glass=None, gold=None):
        for off in (-M, 0, M):
            if max(p[0] for p in pts) + off < 0 or min(p[0] for p in pts) + off > M: continue
            q = [((x + off) * K, (M - z) * K) for x, z in pts]
            for d, v in zip(s.d, (tone, glass, gold)):
                if v is not None: d.polygon(q, fill=v)

    def part(s, pts, tone=TRIM, shade=0.07):          # lies on the wall: a shadow, then the thing itself
        if shade: s.poly([(x + shade, z - shade) for x, z in pts], DEEP, 0, 0)
        s.poly(pts, tone, 0, 0)

    def box(s, x0, x1, z0, z1, tone=TRIM, shade=0.07): s.part(rect(x0, x1, z0, z1), tone, shade)
    def pane(s, pts, tone=0, gold=0): s.poly(pts, tone, 255, gold)
    def gold(s, pts): s.poly(pts, WALL, 0, 255)

    def line(s, p, q, th, kind="trim", shade=0.05):
        l = math.dist(p, q) or 1
        x, z = -(q[1] - p[1]) / l * th / 2, (q[0] - p[0]) / l * th / 2
        pts = [(p[0] + x, p[1] + z), (q[0] + x, q[1] + z), (q[0] - x, q[1] - z), (p[0] - x, p[1] - z)]
        if kind == "gold": s.gold(pts)
        else: s.part(pts, TRIM, shade)

    def chevron(s, x, w, z, h, th, kind="trim"):
        s.line((x - w / 2, z), (x, z + h), th, kind); s.line((x, z + h), (x + w / 2, z), th, kind)

    def zigzag(s, z, h, n):
        s.poly(rect(0, M, z, z + h), DEEP, 0, 0)
        d = M / n
        for i in range(n): s.poly([(i * d + d * .08, z + h * .12), ((i + 1) * d - d * .08, z + h * .12), ((i + .5) * d, z + h * .86)], TRIM, 0, 0)
        for k in (z - .07, z + h): s.poly(rect(0, M, k, k + .07), TRIM, 0, 0)

    def sun(s, x, z, r, rays):
        P = lambda q, a: (x + q * math.cos(a), z + q * math.sin(a))
        half = lambda q: [P(q, math.pi * i / 40) for i in range(41)]
        s.part(half(r * 1.07), TRIM, .1); s.poly(half(r * .97), DEEP, 0, 0)
        for i in range(rays):
            a, b = math.pi * (i + .1) / rays, math.pi * (i + .9) / rays
            pts = [P(r * .3, a), P(r * .92, a), P(r * .92, b), P(r * .3, b)]
            if i % 2: s.poly(pts, LOW, 0, 0)
            else: s.pane(pts, 0, 255)
        s.poly(half(r * .25), TRIM, 0, 0); s.gold(half(r * .17))

    def done(s):
        a = [c.resize((N, N), Image.LANCZOS) for c in s.ch]
        return Image.merge("RGB", a)


def rect(x0, x1, z0, z1): return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
def stepped(x, w, z0, z1, h): return [(x - w / 2, z0), (x + w / 2, z0), (x + w / 2, z1 - 2 * h), (x + w * .33, z1 - 2 * h), (x + w * .33, z1 - h), (x + w * .17, z1 - h), (x + w * .17, z1),
                                      (x - w * .17, z1), (x - w * .17, z1 - h), (x - w * .33, z1 - h), (x - w * .33, z1 - 2 * h), (x - w / 2, z1 - 2 * h)]
def lancet(x, w, z0, z1): return [(x - w / 2, z0), (x + w / 2, z0), (x + w / 2, z1 - w), (x, z1), (x - w / 2, z1 - w)]
def arch(x, w, z0, z1): return [(x - w / 2, z0), (x + w / 2, z0)] + [(x + w / 2 * math.cos(math.pi * i / 24), z1 - w / 2 + w / 2 * math.sin(math.pi * i / 24)) for i in range(25)]
def disc(x, z, r): return [(x + r * math.cos(math.tau * i / 40), z + r * math.sin(math.tau * i / 40)) for i in range(40)]


def flutes():                  # ribs from the foot to the sky, three slots, a folded panel between the storeys
    s = Sheet()
    for i in range(4):
        x = 3 * i + 1.5
        for j in range(4):
            z = 3 * j
            s.poly(rect(x - 1.1, x + 1.1, z, z + 3), LOW, 0, 0)
            s.box(x - 1.02, x + 1.02, z + .05, z + .92, SPAN, .05)
            for k, kind in ((0, "trim"), (.24, "gold"), (.44, "trim")): s.chevron(x, 1.9, z + .12 + k, .30, .085, kind)
            for e in (-1, 0, 1):
                q = x + e * .68
                s.poly(rect(q - .27, q + .27, z + 1.02, z + 2.90), TRIM if e == 0 else SPAN, 0, 0)
                s.pane(rect(q - .20, q + .20, z + 1.09, z + 2.80 + (0 if e else .03)))
                s.poly(rect(q - .20, q + .20, z + 2.22, z + 2.28), LOW, 0, 0)
        for e in (-1, 1): s.box(3 * i + e * .22 - .16, 3 * i + e * .22 + .16, 0, M, TRIM, .09 if e > 0 else 0)
        s.poly(rect(3 * i - .06, 3 * i + .06, 0, M), DEEP, 0, 0)
    return s.done()


def sun():                     # pairs below stepped heads, a zigzag on every fourth storey
    s = Sheet()
    for i in range(4):
        x = 3 * i + 1.5
        for j in range(4):
            z = 3 * j; low = 1.0 if j == 3 else .62
            for e in (-1, 1):
                q = x + e * .64
                s.part(stepped(q, 1.14, z + low, z + 2.90, .17), TRIM, .07)
                s.pane(stepped(q, .92, z + low + .1, z + 2.76, .16))
                s.poly(rect(q - .03, q + .03, z + low, z + 2.7), LOW, 0, 0); s.poly(rect(q - .46, q + .46, z + 1.72, z + 1.78), LOW, 0, 0)
            if j < 3:
                s.poly(rect(x - 1.15, x + 1.15, z + .14, z + .44), DEEP, 0, 0)
                for k in range(6): s.poly(rect(x - 1.02 + k * .36, x - 1.02 + k * .36 + .2, z + .2, z + .38), SPAN, 0, 0)
        s.box(3 * i - .15, 3 * i + .15, 0, M, TRIM, .08)
        s.gold(rect(3 * i - .025, 3 * i + .025, 0, M))
    s.zigzag(9.1, .74, 20)
    return s.done()


def glass():                   # a wall of panes, each with its own gleam
    s = Sheet(DEEP)
    for i in range(4):
        for j in range(4):
            x, z = 3 * i, 3 * j
            own = 30 + (i * 37 + j * 61) % 50
            s.pane(rect(x + .1, x + 2.9, z + .12, z + 2.9), own)
            for a, w in ((.55, .55), (1.3, .16)): s.pane([(x + a, z + .12), (x + a + w, z + .12), (x + a + w + 1.1, z + 2.9), (x + a + 1.1, z + 2.9)], 150 if (i + j) % 2 else 110)
            s.poly(rect(x + 1.46, x + 1.54, z, z + 3), LOW, 0, 0)
            s.poly(rect(x, x + 3, z + .82, z + .88), LOW, 0, 0)
        s.box(3 * i - .10, 3 * i + .10, 0, M, TRIM, .05)
    for j in range(4): s.box(0, M, 3 * j - .09, 3 * j + .09, SPAN, .05)
    s.box(0, M, 0, .09, TRIM, 0); s.box(0, M, M - .09, M, TRIM, 0)
    return s.done()


def stream():                  # ribbons and three lines of speed
    s = Sheet()
    for j in range(4):
        z = 3 * j
        for k in range(3): s.box(0, M, z + .14 + k * .27, z + .27 + k * .27, TRIM, .07)
        s.poly(rect(0, M, z + 1.06, z + 2.86), DEEP, 0, 0)
        for i in range(8):
            x = 1.5 * i
            s.pane(rect(x + .07, x + 1.43, z + 1.14, z + 2.78)); s.poly(rect(x + .07, x + 1.43, z + 2.2, z + 2.25), LOW, 0, 0)
        for i in range(4): s.box(3 * i - .2, 3 * i + .2, z + 1.06, z + 2.86, SPAN, .06)
    return s.done()


def halls():                   # windows as high as the sheet, round heads, bundles of ribs
    s = Sheet()
    for i in range(4):
        x = 3 * i + 1.5
        s.part(arch(x, 2.16, .75, 11.15), TRIM, .1); s.poly(arch(x, 1.92, .85, 11.0), DEEP, 0, 0)
        s.pane(arch(x, 1.74, .95, 10.9))
        for e in (-.29, .29): s.poly(rect(x + e - .035, x + e + .035, .95, 10.75), DEEP, 0, 0)
        z = 2.0
        while z < 10.6: s.poly(rect(x - .87, x + .87, z, z + .06), DEEP, 0, 0); z += 1.05
        for z in (3.95, 7.1): s.box(x - .87, x + .87, z, z + .24, TRIM, .04); s.gold(rect(x - .87, x + .87, z + .09, z + .15))
        for k in range(3): s.box(x - 1.05 + .2 * k, x + 1.05 - .2 * k, .12 + k * .2, .27 + k * .2, SPAN, .04)
        for e in (-.24, 0, .24): s.box(3 * i + e - .075, 3 * i + e + .075, 0, M, TRIM, .06)
    s.zigzag(11.3, .6, 24)
    return s.done()


def fold():                    # slots with pointed heads, two storeys high, a great chevron across
    s = Sheet()
    for j in range(2):
        for i in range(8):
            x, z = 1.5 * i + .75, 6 * j
            s.poly(lancet(x, 1.12, z + .5, z + 5.75), DEEP, 0, 0)
            s.part(lancet(x, .96, z + .62, z + 5.6), SPAN, 0); s.pane(lancet(x, .74, z + .74, z + 5.36))
            s.box(x - .52, x + .52, z + 2.62, z + 3.36, WALL, .05)
            s.chevron(x, .8, z + 2.78, .26, .09, "trim"); s.chevron(x, .8, z + 2.98, .24, .05, "gold")
            s.poly(rect(x - .03, x + .03, z + .74, z + 2.6), LOW, 0, 0); s.poly(rect(x - .03, x + .03, z + 3.4, z + 5.1), LOW, 0, 0)
    for k, (th, kind) in enumerate(((.34, "trim"), (.10, "gold"), (.24, "trim"), (.16, "trim"))):
        z = 5.1 + [0, .36, .66, 1.05][k]
        s.chevron(6, 12, z, 3.6, th, kind)
    s.box(-.2, .2, 0, M, TRIM, .08)
    return s.done()


def tops():                    # what the last storeys get: two storeys of suns; portholes; lancets in a row
    s = Sheet()
    s.poly(rect(0, M, 0, 6), DEEP, 0, 0)
    for k in range(7):
        for e in (-1, 1): s.box(6 + e * (3.55 + k * .36) - .09, 6 + e * (3.55 + k * .36) + .09, .5, 5.2 - k * .42, TRIM, .05)
    s.sun(6, .7, 3.1, 11); s.zigzag(5.25, .6, 20); s.box(0, M, .3, .55, TRIM, .08)
    for i in range(4):
        x = 3 * i + 1.5
        s.part(disc(x, 7.5, 1.05), TRIM, .09); s.poly(disc(x, 7.5, .9), DEEP, 0, 0); s.pane(disc(x, 7.5, .8))
        for p in (rect(x - .03, x + .03, 6.7, 8.3), rect(x - .8, x + .8, 7.47, 7.53)): s.poly(p, DEEP, 0, 0)
        for k in range(3): s.box(3 * i - .34, 3 * i + .34, 7.1 + k * .34, 7.24 + k * .34, TRIM, .05)
    for i in range(12):
        x = i + .5
        s.poly(lancet(x, .86, 9.3, 11.9), DEEP, 0, 0); s.part(lancet(x, .74, 9.35, 11.75), TRIM, 0); s.pane(lancet(x, .5, 9.45, 11.45), 0, 255)
    s.box(0, M, 9.0, 9.22, TRIM, .07); s.gold(rect(0, M, 9.08, 9.14))
    return s.done()


def foot():                    # the ground floor, a storey each: two kinds of shop, polished slabs, a row of small windows
    s = Sheet(LOW)
    for j in range(2):
        z = 3 * j
        s.poly(rect(0, M, z, z + 3), DEEP, 0, 0)
        for i in range(4):
            x = 3 * i + 1.5
            s.pane(rect(x - 1.2, x + 1.2, z + .5, z + 2.05), WALL)
            if j == 0:
                for e in (-.9, -.3, .3, .9): s.pane(rect(x + e - .24, x + e + .24, z + 2.16, z + 2.5), WALL)
            else:
                s.pane([(x + 1.2 * math.cos(a), z + 2.12 + .42 * math.sin(a)) for a in [math.pi * k / 20 for k in range(21)]], WALL)
                for a in (.5, 1.05, 1.57, 2.09, 2.64): s.poly([(x - .03, z + 2.12), (x + .03, z + 2.12), (x + 1.2 * math.cos(a) + .02, z + 2.14 + .42 * math.sin(a)), (x + 1.2 * math.cos(a) - .02, z + 2.14 + .42 * math.sin(a))], DEEP, 0, 0)
            s.poly(rect(x - .02, x + .02, z + .5, z + 2.05), DEEP, 0, 0)
            s.box(x - 1.24, x + 1.24, z + .08, z + .42, LOW, 0); s.gold(rect(x - 1.24, x + 1.24, z + .42, z + .47))
            for e in (-1, 1): s.box(3 * i + e * .13 - .06, 3 * i + e * .13 + .06, z, z + 2.6, SPAN, 0)
        s.gold(rect(0, M, z + 2.62, z + 2.70)); s.box(0, M, z + 2.8, z + 2.94, TRIM, .05)
    for j in (2, 3):
        z = 3 * j
        for i in range(4):
            x = 3 * i
            for k in range(4): s.poly(rect(x + .04, x + 2.96, z + .08 + k * .62, z + .64 + k * .62), LOW + (i * 29 + k * 17) % 26, 0, 0)
            if j == 3:
                for e in (.75, 2.25): s.part(stepped(x + e, .96, z + .85, z + 2.45, .14), TRIM, .06); s.pane(stepped(x + e, .76, z + .95, z + 2.33, .13)); s.poly(rect(x + e - .03, x + e + .03, z + .95, z + 2.3), LOW, 0, 0)
            s.box(x - .18, x + .18, z, z + 2.58, SPAN, .07)
        s.gold(rect(0, M, z + 2.62, z + 2.68)); s.box(0, M, z + 2.76, z + 2.94, TRIM, .06)
    return s.done()


if __name__ == "__main__":
    o = Image.new("RGB", (N * 4, N * 2))
    for i, f in enumerate((flutes, sun, glass, stream, halls, fold, tops, foot)): o.paste(f(), (i % 4 * N, i // 4 * N))
    o.save(OUT, quality=90, method=6)
    print(os.path.getsize(OUT) // 1024, "kB")
