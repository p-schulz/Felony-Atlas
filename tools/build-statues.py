#!/usr/bin/env python3
"""Statues for squares and fountains: nobody in particular.

    pip install bpy==5.3.1 numpy pillow            (Python 3.13)
    python3 tools/build-statues.py <out> [names]
    godot --headless --path godot --script res://tests/pack_statues.gd -- <out>

Solids as in build-people.py (distance fields, its heads and its trunk), posed and dressed here, then reduced.
Frame: x ahead, y left, z up, metres, feet at 0. Two levels: near, far."""
import bpy, importlib.util, json, os, struct, sys
import numpy as np
H = os.path.dirname(os.path.abspath(__file__))
def load(n, f): s = importlib.util.spec_from_file_location(n, os.path.join(H, f)); m = importlib.util.module_from_spec(s); s.loader.exec_module(m); return m
bp, props = load("people", "build-people.py"), load("props", "build-props.py")
A, norm, step, ball, egg, rod, slab, join, cut, both, net = bp.A, bp.norm, bp.step, bp.ball, bp.egg, bp.rod, bp.slab, bp.join, bp.cut, bp.both, bp.net

def turn(a, axis):                                             # a matrix for points in rows
    c, s = np.cos(a), np.sin(a); i, j = {"x": (1, 2), "y": (2, 0), "z": (0, 1)}[axis]
    M = np.eye(3); M[i, i] = M[j, j] = c; M[i, j] = s; M[j, i] = -s; return M
def line(p, pts, r):
    d = None
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        e = rod(p, a, b, r[i], r[i + 1]); d = e if d is None else join(d, e, .02)
    return d
def folds(p, c, n, a, twist=0., z0=0., z1=1.):                 # deep and uneven, deeper toward z0
    w = np.arctan2(p[..., 1] - c[1], p[..., 0] - c[0]) + twist * p[..., 2]
    s = np.abs(np.sin(w * n / 2 + .7 * np.sin(w * 3 + 1) + .25 * np.sin(p[..., 2] * 6)))
    return a * (s ** .7 - .55) * (1 - .8 * step(z0, z1, p[..., 2]))
def skirt(p, rows, n=13, a=.022, twist=0., c=(0, 0)):          # rows: height, front, back, half width; closed below
    z = p[..., 2]; R = A(sorted(rows), float); f, b, w = (np.interp(z, R[:, 0], R[:, i]) for i in (1, 2, 3))
    x, y = p[..., 0] - c[0], p[..., 1] - c[1]; r = np.where(x > 0, f, b); k = np.sqrt((x / r) ** 2 + (y / w) ** 2)
    d = (k - 1) * np.minimum(r, w) + folds(p, c, n, a, twist, R[0, 0], R[-1, 0])
    return both(d * .8, np.maximum(R[0, 0] - z, z - R[-1, 0]), .03)
def head_at(p, at, yaw=0., nod=0., hair=None, extra=None):
    q = (p - A(at)) @ turn(nod, "y") @ turn(yaw, "z").T if False else (p - A(at)) @ (turn(yaw, "z").T @ turn(nod, "y").T)
    d = bp.head(q, 1); near = norm(p - A(at)) < .3
    if hair: d = join(d, hair(q), .006)
    if extra: d = join(d, extra(q), .006)
    return d
def paw(p, wrist, along, r=.034):                              # a closed hand
    u = A(along, float); u /= norm(u); c = A(wrist, float)
    return join(rod(p, c, c + u * .055, r * .85, r * 1.05), rod(p, c + u * .05, c + u * .10, r * .95, r * .62), .02)
def legs(p, L, R, r=(.088, .062, .046)):                       # hip, knee, ankle, each with a shoe
    d = None
    for hip, knee, foot in (L, R):
        e = line(p, [hip, knee, foot], r); f = A(foot, float)
        s = join(egg(p, f + A([-.02, 0, -.045]), (.055, .044, .05)), egg(p, f + A([.085, 0, -.055]), (.088, .046, .038)), .04); e = join(e, s, .03)
        d = e if d is None else join(d, e, .03)
    return d
def arm(p, shoulder, elbow, wrist, r=(.066, .054, .040), cuff=True):
    d = line(p, [shoulder, elbow, wrist], r); u = A(wrist, float) - A(elbow, float); u /= norm(u)
    if cuff: d = join(d, rod(p, A(wrist) - u * .05, A(wrist) + u * .004, .050, .052), .006)
    return join(d, paw(p, A(wrist) + u * .01, u), .008)
def up(p, h): return p - A([0, 0, h])
CHEST = (0, 0, 1.25); HEAD = A(bp.HEAD, float); SH = bp.SH
def lapels(p): return np.minimum(rod(bp.mirror(p), (.115, .012, 1.16), (.055, .080, 1.50), .020, .024), rod(bp.mirror(p), (-.04, .09, 1.52), (.04, .075, 1.50), .024, .022))
def trunk(p, fat=.016): return bp.trunk(p) - fat

# ---------- who stands there ----------
def statesman(p):                                              # a frock coat, a roll of paper
    d = trunk(p, .022)
    d = join(d, skirt(p, [(.52, .20, .25, .235), (.80, .175, .205, .21), (1.04, .135, .135, .165), (1.10, .13, .13, .16)], 9, .013), .03)
    d = cut(d, rod(p, (.25, 0, .48), (.19, 0, 1.02), .045, .006), .03)
    d = join(d, legs(p, [(.0, .09, .92), (.05, .105, .50), (.06, .12, .10)], [(0, -.09, .92), (-.02, -.105, .50), (-.075, -.13, .10)]), .02)
    d = join(d, arm(p, (-.01, .195, SH), (-.075, .29, 1.17), (.035, .33, .955)), .035)
    d = join(d, arm(p, (-.01, -.195, SH), (-.03, -.30, 1.16), (.145, -.115, 1.235)), .035)
    d = join(d, lapels(p), .012); d = join(d, rod(p, (.075, .33, .865), (.12, .345, 1.06), .024), .006)
    for z in (1.00, 1.08, 1.16): d = join(d, ball(p, (.150 - .1 * (1.16 - z), .028, z), .010), .004)
    return join(d, head_at(p, HEAD + A([.006, 0, .0]), .32, -.03, bp.swept, lambda q: bp.beard(q)), .012)
def scholar(p):                                                # a gown to the ground, an open book
    d = trunk(p, .024)
    d = join(d, skirt(p, [(.03, .25, .30, .285), (.45, .21, .235, .245), (.95, .16, .155, .195), (1.34, .135, .135, .18), (1.44, .10, .11, .15)], 15, .030, .5), .04)
    d = join(d, arm(p, (-.01, .195, SH), (-.02, .275, 1.17), (.20, .135, 1.20), (.078, .070, .060)), .035); d = join(d, arm(p, (-.01, -.195, SH), (0, -.285, 1.18), (.235, -.06, 1.30), (.078, .070, .058)), .035)
    for s, w in ((1, (.20, .27, 1.02)), (-1, (.18, -.26, 1.06))): d = join(d, rod(p, (.10, s * .235, 1.15), w, .045, .050), .07)
    B = (p - A([.285, .085, 1.265])) @ turn(.55, "y").T
    d = join(d, slab(B + A([0, 0, 1]) * (.22 * np.abs(B[..., 1]))[..., None], (0, 0, .018), (.095, .135, .018), .006), .004)
    return join(d, head_at(p, HEAD + A([.014, 0, -.006]), -.12, .26, None, lambda q: np.minimum(join(slab(q, (-.016, 0, .142), (.115, .112, .009), .005), egg(q, (-.014, 0, .060), (.101, .083, .078)), .006), bp.beard_long(q) if hasattr(bp, "beard_long") else bp.beard(q))), .012)
def victory(p):                                                # a robe in the wind, a wreath held high
    d = trunk(p * A([1, 1.06, 1]), .008)
    d = join(d, skirt(p, [(.04, .33, .36, .27), (.30, .25, .33, .235), (.62, .185, .23, .205), (.95, .155, .150, .178), (1.14, .115, .115, .138)], 17, .034, .9, (-.02, 0)), .035)
    d = join(d, rod(p, (.02, .09, .92), (.14, .10, .52), .10, .075), .06)                                                  # a knee pushes the cloth
    d = join(d, skirt(p, [(1.10, .145, .135, .168), (1.24, .135, .135, .165), (1.34, .125, .12, .16)], 11, .018, -1.5), .025)
    d = join(d, arm(p, (-.01, .185, SH), (.07, .30, 1.62), (.14, .27, 1.88), (.050, .041, .030), False), .035)
    d = join(d, arm(p, (-.01, -.185, SH), (-.10, -.31, 1.22), (.01, -.40, 1.02), (.050, .041, .030), False), .035)
    q = p - A([.19, .26, 2.06]); w = np.arctan2(q[..., 2], q[..., 1]); d = np.minimum(d, np.sqrt((np.sqrt(q[..., 1] ** 2 + q[..., 2] ** 2) - .125) ** 2 + q[..., 0] ** 2) - .020 - .010 * np.sin(w * 15))
    for s in (1, -1):                                          # wings: an arm, and feathers that hang from it
        d = join(d, line(p, [(-.10, s * .07, 1.36), (-.26, s * .27, 1.80), (-.36, s * .47, 1.90)], (.055, .050, .030)), .03)
        for k in range(8):
            t = k / 7; a = A([-.14 - .22 * t, s * (.12 + .35 * t), 1.48 + .42 * t ** .7]); b = a + A([-.10 - .05 * t, s * (.02 + .17 * t), -.62 - .10 * np.sin(t * 3)])
            d = join(d, rod((p - a) * A([1, 1, 1]), (0, 0, 0), b - a, .050, .022), .010)
    return join(d, head_at(p, HEAD + A([.004, .004, 0]), .25, -.16, bp.bun), .012)
def guard(p):                                                  # a cloak, both hands on a sword
    d = trunk(p, .030)
    d = join(d, skirt(p, [(.62, .175, .175, .20), (.95, .15, .15, .18), (1.10, .14, .14, .17)], 12, .014), .025)
    d = join(d, slab(p, (0, 0, 1.03), (.158, .188, .024), .012), .006)
    d = join(d, legs(p, [(.0, .10, .92), (.03, .145, .50), (.0, .175, .10)], [(0, -.10, .92), (.03, -.145, .50), (.0, -.175, .10)], (.092, .070, .056)), .02)
    cloak = skirt(p, [(.14, .05, .30, .36), (.60, .03, .265, .31), (1.10, .02, .215, .25), (1.44, .06, .15, .195), (1.50, .08, .11, .13)], 13, .036, .3, (-.03, 0))
    d = join(d, both(cloak, p[..., 0] - .02, .03), .02)
    for s in (1, -1): d = join(d, arm(p, (-.005, s * .205, SH), (.07, s * .315, 1.19), (.235, s * .055, 1.09 + .03 * s), (.074, .062, .046)), .035); d = join(d, egg(p, (-.005, s * .215, SH + .01), (.085, .075, .075)), .02)
    d = np.minimum(d, both(np.abs(p[..., 1]) - .030 + .010 * step(.5, .05, p[..., 2]), both(np.abs(p[..., 0] - .275) - .011, np.abs(p[..., 2] - .50) - .48, .01), .01))
    d = join(d, rod(p, (.275, -.13, 1.00), (.275, .13, 1.00), .017), .008); d = join(d, rod(p, (.275, 0, 1.0), (.275, 0, 1.20), .018), .005); d = join(d, ball(p, (.275, 0, 1.235), .032), .006)
    helm = lambda q: np.minimum(join(both(egg(q, (-.012, 0, .040), (.113, .094, .104)), -q[..., 2] + .030, .01), rod(q, (-.13, 0, .06), (.06, 0, .150), .012, .016), .012), both(both(egg(q, (-.012, 0, -.01), (.116, .097, .16)), q[..., 0] - .035, .01), -q[..., 2] - .10, .01))
    return join(d, head_at(p, HEAD + A([.0, 0, .004]), 0, .06, None, helm), .012)
def thinker(p):                                                # sits on a block, a hand at the chin
    T = turn(.42, "y"); q = (p - A([.0, 0, .50])) @ T + A([0, 0, .93]); d = both(trunk(q, .012), .86 - q[..., 2], .04)
    d = join(d, egg(p, (-.01, 0, .52), (.15, .19, .11)), .05)
    for s, knee, foot in ((1, (.43, .15, .56), (.36, .15, .10)), (-1, (.45, -.13, .50), (.50, -.15, .10))): d = join(d, legs(p, [(.02, s * .09, .54), knee, foot], [(.02, s * .09, .54), knee, foot], (.100, .068, .050)), .045)
    M = lambda v: (A(v, float) - A([0, 0, .93])) @ T.T + A([0, 0, .50])
    c = M(HEAD) + A([.035, 0, -.015]); d = join(d, arm(p, M((0, -.20, SH)), (.44, -.13, .64), c + A([.050, -.045, -.170]), (.062, .050, .036), False), .03)
    d = join(d, arm(p, M((0, .20, SH)), (.22, .31, .76), (.42, .17, .66), (.062, .050, .036), False), .03)
    base = slab(p, (-.06, 0, .21), (.235, .27, .22), .03) + .012 * np.sin(p[..., 1] * 9 + 2 * p[..., 2]) * np.sin(p[..., 2] * 11) * np.sin(p[..., 0] * 10)
    cloth = both(egg(p, (.02, 0, .46), (.33, .255, .165)) + folds(p, (0, 0), 15, .016), p[..., 2] - .62, .03)
    return join(join(join(d, cloth, .015), base, .01), head_at(p, c, -.05, .55, bp.crop_ if hasattr(bp, "crop_") else lambda q: bp.curls(q)), .012)
def bust(p):
    q = up(p, -.86); d = both(trunk(q, .012), 1.16 - q[..., 2], .02); d = both(d, np.abs(q[..., 1]) - .215, .03)
    d = join(d, skirt(q, [(1.14, .10, .10, .13), (1.28, .155, .14, .20), (1.44, .125, .13, .19)], 9, .020, 2.), .02)
    d = join(d, rod(q, (0, 0, .93), (0, 0, 1.18), .075, .062), .03); d = join(d, slab(q, (0, 0, .895), (.13, .13, .035), .01), .008)
    return join(d, head_at(q, HEAD, .15, -.02, bp.swept, lambda r: bp.moustache(r)), .012)

def horse(p):                                                  # one foreleg up; its back at 1.5 m
    d = join(egg(p, (-.42, 0, 1.28), (.46, .27, .33)), egg(p, (.34, 0, 1.30), (.38, .245, .35)), .16); d = join(d, egg(p, (-.05, 0, 1.22), (.60, .265, .29)), .12)
    d = join(d, line(p, [(.44, 0, 1.42), (.72, 0, 1.82), (.86, 0, 2.10)], (.235, .155, .115)), .10)
    d = join(d, line(p, [(.84, 0, 2.12), (1.06, 0, 1.90), (1.17, 0, 1.70)], (.115, .078, .060)), .05); d = join(d, egg(p, (.94, 0, 1.99), (.10, .078, .11)), .04)
    d = cut(d, rod(p, (1.13, -.08, 1.665), (1.22, .08, 1.665), .006), .01)
    for s in (1, -1): d = join(d, rod(p, (.83, s * .055, 2.19), (.84, s * .075, 2.32), .030, .008), .02); d = join(d, ball(p, (1.00, s * .070, 2.02), .020), .012); d = cut(d, ball(p, (1.195, s * .030, 1.74), .012), .01)
    mane = rod(p, (.30, 0, 1.72), (.74, 0, 2.20), .07, .05); d = join(d, mane + .016 * np.sin(p[..., 2] * 55 + p[..., 0] * 30), .03)
    d = join(d, line(p, [(-.84, 0, 1.44), (-1.02, 0, 1.36), (-1.10, 0, .95), (-1.02, 0, .55)], (.055, .085, .105, .03)) + .010 * np.sin(p[..., 1] * 90 + p[..., 2] * 12), .05)
    def limb(hip, a, b, c, r): return join(line(p, [hip, a, b, c], r), rod(p, c, A(c) + A([.035, 0, -.075]), .058, .075), .02)
    d = join(d, limb((.46, .13, 1.12), (.50, .135, .78), (.47, .135, .30), (.50, .135, .085), (.135, .070, .046, .046)), .07)
    d = join(d, limb((.48, -.13, 1.14), (.84, -.135, 1.02), (.80, -.135, .62), (.70, -.135, .52), (.135, .074, .048, .046)), .07)
    d = join(d, limb((-.58, .14, 1.14), (-.50, .15, .84), (-.74, .15, .46), (-.68, .15, .085), (.20, .105, .056, .048)), .08)
    return join(d, limb((-.62, -.14, 1.14), (-.62, -.15, .84), (-.94, -.15, .48), (-.92, -.15, .085), (.20, .105, .056, .048)), .08)
def rider(p):
    q = p - A([-.06, 0, .60]); d = both(trunk(q, .026), .90 - q[..., 2], .03)
    for s in (1, -1): d = join(d, legs(p, [(-.04, s * .10, 1.56), (.27, s * .33, 1.30), (.16, s * .36, .88)], [(-.04, s * .10, 1.56), (.27, s * .33, 1.30), (.16, s * .36, .88)], (.108, .078, .058)), .03)
    d = join(d, skirt(q, [(.86, .30, .34, .30), (1.0, .17, .18, .20), (1.10, .14, .14, .17)], 9, .014), .03)
    d = join(d, both(skirt(q, [(.62, .05, .66, .36), (.95, .05, .42, .29), (1.25, .04, .22, .235), (1.49, .07, .12, .14)], 11, .036, .4, (-.03, 0)), q[..., 0] - .01, .03), .02)
    d = join(d, arm(p, (-.065, .20, SH + .6), (.02, .31, 1.79), (.26, .10, 1.72)), .03); d = join(d, arm(p, (-.065, -.20, SH + .6), (.11, -.37, 2.02), (.37, -.38, 2.16)), .03)
    d = join(d, rod(p, (.44, -.38, 2.20), (.66, -.37, 2.30), .024), .006)
    hat = lambda r: np.minimum(both(egg(r, (-.014, 0, .045), (.115, .095, .095)), -r[..., 2] + .05, .01), both(egg(r, (-.005, 0, .065 + .0), (.15, .19, .030)), -r[..., 2] + .052, .006))
    d = join(d, head_at(q, HEAD, -.12, .02, bp.crop_ if hasattr(bp, "crop_") else None, hat), .012)
    cloth = both(egg(p, (-.08, 0, 1.36), (.36, .292, .262)), -p[..., 2] + 1.18 + .02 * np.sin(p[..., 0] * 30), .01)
    d = np.minimum(d, join(horse(p), cloth, .01))
    for s in (1, -1): d = np.minimum(d, rod(p, (1.10, s * .07, 1.80), (.28, s * .08, 1.72), .012))
    return d
def lion(p):                                                   # sits, and has seen it all
    d = join(egg(p, (-.28, 0, .36), (.33, .27, .35)), line(p, [(-.20, 0, .55), (.14, 0, .92)], (.27, .24)), .12); d = join(d, egg(p, (.17, 0, .78), (.20, .225, .32)), .10)
    mane = join(egg(p, (.20, 0, 1.18), (.185, .255, .275)), egg(p, (.20, 0, .95), (.17, .20, .25)), .08); w = np.arctan2(p[..., 1], p[..., 2] - 1.15)
    d = join(d, mane + .026 * (np.abs(np.sin(w * 7 + 7 * p[..., 0])) ** .7 - .5), .04)
    d = join(d, egg(p, (.37, 0, 1.24), (.165, .150, .155)), .02); d = join(d, egg(p, (.53, 0, 1.175), (.115, .092, .070)), .03); d = join(d, egg(p, (.51, 0, 1.085), (.095, .070, .042)), .016)
    d = cut(d, rod(p, (.625, -.08, 1.118), (.625, .08, 1.118), .016), .014); d = join(d, egg(p, (.630, 0, 1.225), (.026, .040, .022)), .008)
    for s in (1, -1):
        d = cut(d, ball(p, (.535, s * .072, 1.290), .030), .014); d = join(d, ball(p, (.505, s * .070, 1.285), .024), .004); d = join(d, rod(p, (.49, s * .035, 1.345), (.465, s * .115, 1.335), .024, .018), .012)
        d = join(d, egg(p, (.26, s * .165, 1.385), (.032, .050, .055)), .015)
        d = join(d, line(p, [(.16, s * .15, .74), (.24, s * .155, .40), (.24, s * .155, .09)], (.125, .080, .074)), .05); d = join(d, egg(p, (.315, s * .155, .062), (.125, .088, .066)), .03)
        d = join(d, line(p, [(-.26, s * .18, .42), (.02, s * .25, .33), (-.18, s * .27, .09)], (.20, .125, .07)), .06); d = join(d, egg(p, (.0, s * .27, .06), (.20, .080, .062)), .03)
        for k in (-1, 0, 1): d = cut(d, rod(p, (.43, s * .155 + k * .038, .03), (.40, s * .155 + k * .030, .11), .006), .014)
    d = join(d, line(p, [(-.55, 0, .16), (-.62, .22, .07), (-.40, .40, .06), (-.10, .44, .06)], (.06, .048, .040, .036)), .03); d = join(d, egg(p, (-.01, .44, .07), (.11, .055, .06)), .02)
    return both(d, -p[..., 2], .01)
def fish(p):                                                   # stands on its head and spits
    s = np.linspace(0, 1, 11); P = np.stack([.10 - .30 * np.sin(s * 4.2), np.zeros(11), .22 + 1.05 * s], -1); r = np.interp(s, [0, .15, .45, .8, 1], [.175, .205, .165, .085, .055])
    d = line(p, P, r); w = np.arctan2(p[..., 1], p[..., 0] - np.interp(p[..., 2], P[:, 2], P[:, 0])); d = d + .009 * np.abs(np.sin(p[..., 2] * 42 + 3 * np.abs(np.sin(w * 5)))) * step(.35, .5, p[..., 2])
    d = join(d, line(p, [(.12, 0, .20), (.34, 0, .16)], (.15, .085)), .05); d = cut(d, rod(p, (.36, 0, .17), (.50, 0, .19), .045, .07), .02)
    for k in (1, -1):
        d = join(d, ball(p, (.22, k * .125, .30), .038), .012); d = join(d, rod(p, (.02, k * .15, .32), (-.14, k * .36, .16), .050, .012), .03)
        d = join(d, line(p * A([1, 1, 1]), [P[-1], P[-1] + A([-.01, k * .13, .10]), P[-1] + A([-.05, k * .23, .30])], (.050, .060, .010)), .03)
    d = join(d, both(np.abs(p[..., 1]) - .014, egg(p, (-.20, 0, .62), (.16, .05, .24)), .01), .02)
    return both(join(d, slab(p, (.02, 0, .04), (.26, .26, .05), .03), .05), -p[..., 2], .005)

# ---------- what one may ask about ----------
def loop(p):                                                   # a ribbon tied into itself
    t = np.linspace(0, 2 * np.pi, 91); r = .46 + .20 * np.cos(3 * t); C = np.stack([.28 * np.sin(3 * t), r * np.cos(2 * t), 1.02 + 1.18 * r * np.sin(2 * t)], -1); d = np.full(p.shape[:-1], 9.)
    for a, b in zip(C, C[1:]): d = np.minimum(d, rod(p, a, b, .098))
    return join(d, rod(p, (0, 0, 0), (0, 0, .34), .13, .09), .08)
def hollow(p):                                                 # two stones with holes that lean on each other
    a = egg((p - A([0, .20, .82])) @ turn(.22, "x"), (0, 0, 0), (.34, .33, .80)); a = cut(a, egg(p, (0, .26, 1.02), (.9, .135, .27)), .14)
    b = egg((p - A([.05, -.34, .55])) @ turn(-.45, "x"), (0, 0, 0), (.30, .28, .56)); b = cut(b, egg(p, (.05, -.38, .55), (.9, .09, .15)), .10)
    return both(join(a, b, .07), .02 - p[..., 2], .02)
def sail(p):                                                   # three blades, turned against each other
    d = None
    for i, (h, w) in enumerate(((2.3, .42), (1.75, .36), (1.25, .30))):
        q = (p - A([-.10 + .16 * i, .22 * (i - 1), 0])) @ turn(.5 * (i - 1) + .2, "z").T; t = np.clip(q[..., 2] / h, 0, 1); x = q[..., 0] - .22 * np.sin(t * 2.6) ; e = both(np.abs(q[..., 1] - .25 * (x + .0) ** 2 * 2) - .030, np.abs(x) - w * np.sqrt(np.maximum(.0, 1 - t ** 1.7)) * (.55 + .45 * np.sin(np.minimum(1, t * 2 + .35) * 1.57)), .02); e = both(e, np.maximum(-q[..., 2], q[..., 2] - h), .02); d = e if d is None else np.minimum(d, e)
    return d * .7
def walkers(p):                                                # two thin ones, in no hurry
    d = None
    for s, x in ((1, 0.), (-1, -.28)):
        o = A([x, s * .26, 0]); q = (p - o); k = 1 if s > 0 else -1
        e = line(q, [(.02, 0, 1.02), (0, 0, 1.56), (.02, 0, 1.72)], (.062, .088, .040)); e = join(e, egg(q, (.035, 0, 1.86), (.075, .050, .115)), .03)
        for m in (1, -1): e = join(e, line(q, [(.02, m * .05, 1.05), (.16 * m * k + .06, m * .06, .55), (.30 * m * k - .02, m * .06, .05)], (.055, .038, .030)), .03); e = join(e, egg(q, (.30 * m * k + .05, m * .06, .035), (.12, .045, .04)), .03); e = join(e, line(q, [(0, m * .10, 1.56), (-.10 * m * k, m * .15, 1.22), (-.16 * m * k + .08, m * .13, .95)], (.045, .030, .024)), .03)
        e = e + .010 * np.sin(q[..., 2] * 60 + 5 * np.sin(q[..., 1] * 40)) * np.sin(q[..., 0] * 50 + q[..., 2] * 23); d = e if d is None else np.minimum(d, e)
    return join(d, slab(p, (-.10, 0, .0), (.52, .46, .04), .02), .03)

B2 = ((-.48, -.62, -.02), (.48, .62, 2.25))
WHO = {  # solid, box, cell, triangles near and far
    "statesman": (statesman, (-.40, -.46, -.02), (.42, .46, 1.90), .0125, 3000, 420), "scholar": (scholar, (-.42, -.44, -.02), (.50, .44, 1.95), .0125, 3000, 420), "victory": (victory, (-.56, -.66, -.02), (.50, .66, 2.26), .0135, 3600, 500),
    "guard": (guard, (-.44, -.46, -.02), (.42, .46, 1.95), .0125, 3200, 440), "thinker": (thinker, (-.42, -.48, -.03), (.80, .48, 1.55), .0125, 3000, 420), "bust": (bust, (-.24, -.28, -.02), (.28, .28, .95), .0085, 2000, 300),
    "rider": (rider, (-1.30, -.56, -.02), (1.36, .56, 2.62), .020, 5200, 800), "lion": (lion, (-.78, -.44, -.03), (.68, .58, 1.62), .0145, 2600, 380), "fish": (fish, (-.44, -.46, -.03), (.52, .46, 1.56), .0125, 1800, 260),
    "loop": (loop, (-.50, -.90, -.02), (.50, .90, 2.0), .020, 1800, 340), "hollow": (hollow, (-.52, -1.0, -.02), (.52, .80, 1.75), .020, 1300, 260), "sail": (sail, (-.75, -.75, -.02), (.95, .85, 2.36), .0165, 1500, 260), "walkers": (walkers, (-.72, -.56, -.05), (.52, .56, 2.05), .0125, 2200, 380) }

def build(name, out):
    f, lo, hi, cell, near, far = WHO[name]; P, N, T, _ = net(f, lo, hi, cell, 1)
    tri = P[T]; U = np.zeros((len(tri), 3, 2)); n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); m = N[T].mean(1)
    if (n * m).sum() < 0: tri = tri[:, ::-1]
    with open(os.path.join(out, name + ".raw"), "wb") as w:
        for most in (near, far):
            t, _ = props.reduce(tri, U, most); v, ix = np.unique(t.reshape(-1, 3).round(5), axis=0, return_inverse=True); ix = ix.reshape(-1, 3)
            e = .03; g = np.stack([f(v + d) - f(v - d) for d in np.eye(3) * cell * .6], -1); g /= np.maximum(norm(g), 1e-9)[:, None]
            ao = np.clip(1 - np.stack([np.clip(k * .035 - f(v + g * k * .035), 0, 1) / (k * .035) for k in (1, 2, 4)], -1).mean(-1) * .95, .18, 1)   # how much room there is before it
            to = lambda q: np.stack([q[:, 0], q[:, 2], -q[:, 1]], 1)
            w.write(struct.pack("<II", len(v), ix.size)); w.write(np.column_stack([to(v), to(g), ao]).astype("<f4").tobytes()); w.write(ix[:, ::-1].astype("<i4").tobytes())
    print(name, len(tri), "->", len(t), "height %.2f" % v[:, 2].max(), flush=True)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for n in sys.argv[2:] or WHO: build(n, out)
