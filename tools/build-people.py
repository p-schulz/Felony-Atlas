#!/usr/bin/env python3
"""Builds the people of the Godot game:  python3 tools/build-people.py  (needs numpy)

A body is one skin without seams, shaped by smooth unions of simple solids (a signed distance field) and
turned into triangles by surface nets. It stands upright with its arms 40 degrees out; the skeleton is that of
core/src/world/ragdoll.cpp, in metres, x ahead, y left, z up. Every point follows up to three bones (BONES).
Writes raw arrays to a folder (people-raw, or the one named) that Godot packs into assets/models/people.res:
    godot --headless --path godot --script res://tests/pack_people.gd -- <folder>
  body, body_far, skirt, coat     with bones; painted by shaders/person.gdshader from the place in this pose
  body_hero                       the same with a finer head and finer hands, for whoever is right in front of the camera
  hair_*, hat_*, helmet, beard, moustache, glasses, phones    on the head, seen from its centre; backpack, hood and collar from the
                                  middle between the shoulders
"""
import json, struct, sys
from pathlib import Path
import numpy as np

A = np.array
ARM = A([0, np.sin(np.radians(40)), -np.cos(np.radians(40))])      # of the left arm
SH, HIP, HW = 1.425, .925, .092
HEAD = A([.03, 0, 1.63])
UPPER, FORE = .29, .26
BONES = ["pelvis", "chest", "neck", "head"] + [f"{n}_{s}" for s in "lr" for n in ("upper", "fore", "hand", "finger", "tip", "index", "itip", "thumb", "thigh", "shin", "foot", "toe")] + ["belly", "twist_l", "twist_r"]
B = {n: i for i, n in enumerate(BONES)}


# ---------- solids ----------
def norm(v): return np.sqrt((v * v).sum(-1))
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def ball(p, c, r): return norm(p - A(c)) - r
def egg(p, c, r):
    q = (p - A(c)) / A(r); k0 = norm(q); k1 = norm(q / A(r))
    return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -min(r))
def rod(p, a, b, ra, rb=None):
    a, b = A(a, float), A(b, float); rb = ra if rb is None else rb
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return norm(p - a - t[..., None] * (b - a)) - (ra + (rb - ra) * t)
def slab(p, c, h, r):
    q = np.abs(p - A(c)) - (A(h) - r)
    return norm(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
def join(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def cut(a, b, k): return -join(-a, b, k)                       # b is taken away from a
def both(a, b, k): return -join(-a, -b, k)
def mirror(p): q = p.copy(); q[..., 1] = np.abs(q[..., 1]); return q


# ---------- the body ----------
def trunk(p):
    q = mirror(p)
    d = egg(p, (-.006, 0, 1.25), (.108, .148, .20))
    d = join(d, egg(p, (.006, 0, 1.355), (.094, .168, .095)), .05)
    d = join(d, egg(p, (0, 0, 1.08), (.094, .130, .17)), .05)
    d = join(d, egg(p, (-.004, 0, .955), (.104, .152, .115)), .05)
    d = join(d, egg(q, (-.052, .062, .915), (.068, .072, .085)), .04)
    d = join(d, egg(q, (.055, .075, 1.335), (.048, .075, .055)), .04)      # chest
    d = join(d, rod(q, (-.024, .028, 1.512), (-.010, .165, 1.430), .035, .045), .035)     # from the neck down to the shoulder
    d = join(d, egg(q, (-.082, .075, 1.330), (.030, .058, .085)), .035)    # shoulder blades
    d = cut(d, rod(p, (-.116, 0, 1.38), (-.112, 0, 1.02), .004, .006), .030)              # the furrow of the back
    d = join(d, egg(q, (-.060, .066, .925), (.070, .068, .078)), .035)     # bottom
    d = join(d, rod(p, (-.028, 0, 1.40), (-.004, 0, 1.57), .060, .051), .028)
    return d
def limb_arm(p):
    q = mirror(p); s = A([0, .19, SH]); e = s + ARM * UPPER; w = e + ARM * FORE
    d = join(egg(q, (0, .183, SH - .016), (.053, .050, .062)), rod(q, s, e, .046, .037), .03)
    f = join(rod(q, e, w, .037, .0265), egg_along(q, e + ARM * .07, .07, .0405), .03)
    return join(d, f, .02)
def egg_along(p, c, l, r):                                     # a muscle along the arm
    d = p - c; a = d @ ARM; b = norm(d - a[..., None] * ARM)
    return (np.sqrt((a / l) ** 2 + (b / r) ** 2) - 1) * r
def leg(p):
    q = mirror(p)
    d = rod(q, (-.004, HW - .002, .885), (.004, HW, .505), .083, .058)
    d = join(d, egg(q, (.016, HW + .004, .72), (.066, .066, .19)), .03)
    d = join(d, rod(q, (.004, HW, .505), (-.004, HW, .10), .057, .043), .02)
    d = join(d, egg(q, (.036, HW, .500), (.030, .036, .042)), .025)         # knee cap
    return join(d, egg(q, (-.022, HW + .002, .375), (.045, .049, .125)), .03)       # calf
def shoe(p):
    q = mirror(p) - A([0, HW, 0])
    q[..., 1] -= .010 * step(0, .16, q[..., 0])                 # toes a little outward
    d = join(egg(q, (-.030, 0, .034), (.050, .040, .046)), egg(q, (.095, .002, .026), (.078, .048, .040)), .045)
    d = join(d, rod(q, (-.004, 0, .10), (.075, 0, .040), .040, .032), .03)
    lip = np.where(q[..., 2] < .020, -.004, 0)                  # the sole stands out
    return both(d + lip, -q[..., 2], .008)
def body(p): return join(join(join(trunk(p), limb_arm(p), .03), leg(p), .025), shoe(p), .010)

# ---------- head and hand, in frames of their own ----------
def skull(p): return egg(p, (-.012, 0, .036), (.097, .076, .090))
def arc(q, pts, r):                                            # a rounded line through points
    d = rod(q, pts[0], pts[1], r)
    for a, b in zip(pts[1:-1], pts[2:]): d = np.minimum(d, rod(q, a, b, r))
    return d
EYE = A([.0735, .0315, .004])
def aperture(q): return np.abs(q[..., 2] - .004 - .06 * (q[..., 1] - .0315)) - .0060 * np.clip(1 - ((q[..., 1] - .0315) / .0162) ** 2, 0, 1)      # between the lids
def head(p, fine=2):                                          # 0 from afar, 1 without what is thinner than a triangle, 2 all of it
    """Quiet bones, clear features: the character comes from the paint and from the numbers in shaders/person.gdshaderinc."""
    q = p.copy(); q[..., 1] = np.sqrt(p[..., 1] ** 2 + .0035 ** 2)          # both sides, without a seam in the middle
    d = join(skull(p), egg(p, (.026, 0, -.026), (.060, .057, .084)), .03)
    d = join(d, egg(p, (.030, 0, -.074), (.048, .042, .034)), .028)
    d = join(d, rod(q, (-.004, .0550, -.022), (.004, .0440, -.060), .010, .0100), .032)           # the jaw goes down
    d = join(d, rod(q, (.004, .0440, -.060), (.056, .016, -.0960), .0100, .0105), .028)           # and forward
    d = join(d, egg(p, (.0730, 0, -.0975), (.0140, .0190, .0125)), .018)                      # chin
    d = join(d, egg(q, (.0530, .0360, -.0230), (.0250, .0240, .0260)), .022)         # cheek
    d = join(d, egg(q, (.0400, .0330, -.0500), (.0330, .0230, .0300)), .020)                      # no hollow below it
    d = join(d, rod(q, (.0800, .0080, .0275), (.0650, .0400, .0310), .0085, .0065), .024)         # brow
    d = join(d, rod(p, (-.02, 0, -.05), (-.034, 0, -.14), .048, .048), .03)
    d = join(d, rod(q, (-.022, .050, -.044), (.006, .016, -.150), .0110, .0095), .014)            # the muscle that turns the head
    if not fine:
        d = join(join(d, rod(p, (.087, 0, .018), (.108, 0, -.026), .007, .0105), .010), egg(q, (-.010, .078, 0), (.016, .009, .030)), .008)
        return join(d, egg(p, (.084, 0, -.066), (.0115, .021, .0115)), .008)
    d = cut(d, egg(q, (.046, .0830, .036), (.034, .0115, .026)), .020)                            # temple
    d = cut(d, egg(q, (.1050, .0305, .0045), (.0190, .0190, .0135)), .012)                        # socket
    ball_ = egg(q, EYE, (.0135, .0165, .0120)); lids = egg(q, EYE, (.0157, .0187, .0142))
    d = join(d, np.minimum(ball_, cut(lids, aperture(q), .0012)) if fine > 1 else ball_ - .0008, .0035)
    # Nose: a bridge with flat sides, a tip, wings, nostrils.
    d = join(d, rod(p, (.0800, 0, .0240), (.0900, 0, -.0230), .0075, .0125), .010)
    d = join(d, rod(p, (.0860, 0, .0225), (.1010, 0, -.0130), .0050, .0060), .009)
    d = join(d, rod(p, (.1010, 0, -.0130), (.1045, 0, -.0240), .0060, .0080), .008)
    d = join(d, egg(q, (.0935, .0110, -.0290), (.0105, .0062, .0064)), .006)
    d = join(d, rod(p, (.1030, 0, -.0290), (.0890, 0, -.0390), .0042, .0050), .004)
    d = cut(d, egg(q, (.0965, .0068, -.0362), (.0062, .0030, .0028)), .002)
    # Mouth: the teeth push it out; two lips with a groove between them, another one below the nose.
    d = join(d, egg(p, (.0660, 0, -.0610), (.0245, .0290, .0230)), .014)
    d = join(d, arc(q, [(.0915, .0, -.0608), (.0905, .0058, -.0598), (.0825, .0170, -.0632), (.0765, .0225, -.0650)], .0036), .0045)
    d = join(d, arc(q, [(.0905, .0, -.0710), (.0855, .0125, -.0700), (.0765, .0215, -.0662)], .0046), .0045)
    if fine > 1: d = cut(d, arc(q, [(.0965, .0, -.0655), (.0945, .0060, -.0650), (.0860, .0170, -.0655), (.0800, .0215, -.0652)], .0010), .0020)
    d = cut(d, rod(p, (.0975, 0, -.0420), (.0960, 0, -.0560), .0022, .0034), .004)
    d = cut(d, rod(q, (.0985, .0, -.0830), (.0870, .0130, -.0830), .0048, .0035), .012)
    d = join(d, ball(p, (.0160, 0, -.1230), .0095), .012)                                         # throat
    # Ears: a rim round a shell, tilted back.
    c = q - A([-.0100, .0800, .0010]); c = np.stack([c[..., 0] * .97 + c[..., 2] * .24, c[..., 1] - .30 * np.maximum(0, -c[..., 0]) + .002, c[..., 2] * .97 - c[..., 0] * .24], -1)
    r = np.sqrt((c[..., 0] / .0150) ** 2 + ((c[..., 2]) / .0265) ** 2); rim = np.sqrt(((r - 1) * .0165) ** 2 + (c[..., 1] - .0015) ** 2) - .0034
    e = join(egg(c, (0, -.0010, 0), (.0150, .0040, .0265)), rim, .003)
    e = cut(e, egg(c, (.0025, .0060, .0010), (.0075, .0065, .0110)), .003)
    e = join(e, egg(c, (.0050, .0005, -.0245), (.0068, .0038, .0072)), .004)                      # lobe
    return join(d, e, .0045)
# Fingers: across the hand, how far out the knuckle is, three lengths (m), how much they are bent at rest, thickness.
FINGERS = [(.0275, .0885, (.040, .024, .019), (.04, .14, .12), .0090), (.0090, .0920, (.044, .028, .020), (.08, .18, .16), .0093), (-.0095, .0885, (.041, .026, .019), (.12, .22, .18), .0089), (-.0270, .0810, (.032, .019, .017), (.16, .26, .20), .0078)]
def finger_line(k):
    w, x, l, b, r = FINGERS[k]; a = A([x, w, -.0010]); fan = w * .9; P = [a]; t = 0
    for i in range(3): t += b[i]; a = a + l[i] * A([np.cos(t) * np.cos(fan), np.cos(t) * np.sin(fan), np.sin(t)]); P.append(a)
    return P
THUMB = [A([.018, .024, .006]), A([.050, .049, .013]), A([.078, .062, .020]), A([.101, .067, .025])]
NAILS = [(finger_line(k)[2], finger_line(k)[3], FINGERS[k][4], A([0, 0, -1.])) for k in range(4)] + [(THUMB[2], THUMB[3], .0090, A([-.05, .62, -.78]))]
def hand(p, fine=True):                                       # p: along the fingers, toward the thumb, out of the palm
    if not fine:
        d = slab(p, (.045, .001, 0), (.052, .039, .0135), .0125)
        d = join(d, rod(p, (-.02, 0, 0), (.02, 0, 0), .025, .022), .02)
        d = join(d, egg(p, (.036, .024, .009), (.032, .018, .014)), .012)
        for k in range(4): F = finger_line(k); r = .0112; d = join(d, join(join(rod(p, F[0], F[1], r, r * .95), rod(p, F[1], F[2], r * .95, r * .9), .003), rod(p, F[2], F[3] - (F[3] - F[2]) * .3, r * .9, r * .8), .003), .006)
        return join(d, np.minimum(rod(p, THUMB[0], THUMB[1], .0135, .0115), rod(p, THUMB[1], THUMB[3] - (THUMB[3] - THUMB[2]) * .3, .0115, .0100)), .008)
    # The back of the hand: four bones that fan out from the wrist, flat between them; the palm: two pads and a hollow.
    q = p * A([1, 1, 1.32]); d = join(rod(q, (-.030, .002, 0), (.006, .002, 0), .0255, .0265), rod(q, (.006, -.010, 0), (.030, .012, 0), .0265, .0230), .02)
    for k in range(4):
        w, x, _, _, r = FINGERS[k]; d = join(d, rod(p, (.012, w * .55, -.0030), (x, w, -.0015), .0115, .0100), .010)
    d = join(d, egg(p, (.040, .024, .0085), (.031, .0165, .0125)), .012); d = join(d, egg(p, (.036, -.022, .0070), (.034, .0140, .0110)), .012)
    for k in range(4): w, x, _, _, r = FINGERS[k]; d = join(d, ball(p, (x - .002, w, -.0030), r * .98), .010)      # knuckles
    for k in range(4):
        F, r = finger_line(k), FINGERS[k][4]
        f = np.minimum(rod(p, F[0], F[1], r * 1.02, r * .92), rod(p, F[1], F[2], r * .92, r * .85))
        f = join(f, ball(p, F[1] - A([0, 0, .0032]), r * .66), .005); f = join(f, ball(p, F[2] - A([0, 0, .0026]), r * .60), .005)      # joints show on the back
        e = F[3] - (F[3] - F[2]) * .28; f = np.minimum(f, rod(p, F[2], e, r * .85, r * .76))
        d = join(d, f, .0030)
    f = rod(p, THUMB[0], THUMB[1], .0145, .0112)
    f = np.minimum(f, rod(p, THUMB[1], THUMB[2], .0112, .0098))
    e = THUMB[3] - (THUMB[3] - THUMB[2]) * .30; f = np.minimum(f, rod(p, THUMB[2], e, .0098, .0086))
    d = join(d, f, .0070)
    # Webs between the fingers, and nails set into the ends.
    for a, b, r, up in NAILS:
        u = (b - a) / norm(b - a); up = up - u * (up @ u); up /= norm(up); s = np.cross(u, up); o = b - u * .0095 + up * r * .62
        n = p - o; box_ = A([.0062, .72 * r, .0016]); k = np.stack([n @ u, n @ s, n @ up + 26 * (n @ s) ** 2], -1)
        d = join(d, norm(np.maximum(np.abs(k) - box_ * .75, 0)) + np.minimum((np.abs(k) - box_ * .75).max(-1), 0) - .0004 - .25 * box_[2], .0012)
    return d
def nails(p):
    m = np.zeros(len(p))
    for a, b, r, up in NAILS:
        u = (b - a) / norm(b - a); up = up - u * (up @ u); up /= norm(up); s = np.cross(u, up); n = p - (b - u * .0095 + up * r * .62)
        m = np.maximum(m, step(.0082, .0058, np.abs(n @ u)) * step(.98 * r, .66 * r, np.abs(n @ s)) * step(-.0030, -.0010, n @ up + 26 * (n @ s) ** 2))
    return m


# ---------- hair and hats, seen from the centre of the head ----------
def hairline(p, low=0.0):
    x = p[..., 0]
    line = np.interp(x, [-.10, -.045, -.018, .012, .032, .062, .085], [-.058 + low, -.052 + low, .004, .012, .040, .058, .066])
    line = line + .016 * step(.02, .07, x) * (1 - np.minimum((p[..., 1] / .07) ** 2, 1))      # round over the forehead
    return p[..., 2] - line
def waves(p, a, f): return a * (np.sin(p[..., 1] * f + 9 * p[..., 0]) * np.sin(p[..., 0] * f * .7 + 3) * np.sin(p[..., 2] * f * .8))
def locks(p, a, n=15, turn=9., at=(-.045, .0)):
    """Strands in bundles that run away from the crown: a deep, sharp groove between two of them."""
    x, y = p[..., 0] - at[0], p[..., 1] - at[1]; w = np.arctan2(y, x); d = np.sqrt(x * x + y * y + (p[..., 2] - .12) ** 2)
    s = w * n + turn * d + 1.1 * np.sin(w * 5 + 30 * d); return a * (.55 - np.abs(np.sin(s)) ** .7 + .25 * np.sin(s * 2.7 + 40 * d)) * step(.0, .05, d)
def tufts(p, a=.0045): return a * (np.abs(np.sin(p[..., 1] * 150 + 1.3 * np.sin(p[..., 1] * 61) + 25 * p[..., 0])) - .5)
def fringe(p, low=0.0): return -(hairline(p, low) + tufts(p))                             # above it: hair, in tufts
def thin(p, t, low=0.0): return .0015 + (t - .0015) * step(-.004, .040, -fringe(p, low))                                            # it starts flat on the skin
def crop(p, t, low=0.0, k=.004): return both(skull(p) - thin(p, t, low) - .006 * step(.05, .12, p[..., 2]) + locks(p, .0028, 17), fringe(p, low), k)
def upper(p, z0, z1): return step(z0, z1, p[..., 2] + .10 * np.minimum(0, p[..., 0] + .03) - .35 * np.maximum(0, np.abs(p[..., 1]) - .045))      # what is left long when the sides are short
def comb(p, a, f=330, lean=.25):                               # ridges from front to back, a little across
    s = (p[..., 1] - lean * p[..., 0]) * f + 1.4 * np.sin(p[..., 1] * 97 + 1) + 6 * p[..., 2]; return a * (.5 - np.abs(np.sin(s * .5)) ** .75)
def peak(p): return hairline(p) + .010 * bell(p[..., 1], .013) * step(.03, .06, p[..., 0]) - .010 * bell(np.abs(p[..., 1]) - .038, .014) * step(.03, .06, p[..., 0])      # low in the middle, high above the temples
def bell(x, w): return np.exp(-(x / w) ** 2)
def swept(p):                                                   # short sides, the rest pushed back and to one side with the fingers
    top = upper(p, .048, .100); x, y = p[..., 0], p[..., 1]; lift = .010 + .020 * step(-.05, .062, x) * (1 - .45 * step(.01, -.05, y)) + .004 * step(.0, -.08, x)
    line = -(peak(p) + tufts(p, .003))
    d = skull(p) - .0015 - (.0030 + lift * top) * step(-.002, .020, -line) + comb(p, .0044 * top, 230, .45) + comb(p, .0016 * top, 560, .30) + locks(p, .0010, 40)
    return both(d, line, .004)
def slick(p):                                                   # combed back, wet
    line = -(peak(p) + tufts(p, .002)); d = skull(p) - .0015 - .0075 * step(-.002, .030, -line) - .005 * step(-.05, -.10, p[..., 0]) * step(-.05, .03, p[..., 2]) + comb(p, .0026, 420, .0)
    return both(d, line, .004)
def afro(p):
    n = np.sin(p[..., 0] * 330 + 2 * np.sin(p[..., 2] * 90)) * np.sin(p[..., 1] * 330 + 1) * np.sin(p[..., 2] * 330 + 2)
    return both(skull(p) - .012 - .026 * step(-.015, .05, hairline(p)) - .010 * step(.06, .12, p[..., 2]) - .0030 * n, -hairline(p, .008), .020)
def rim(p):                                                     # what is left round the back
    bald = p[..., 2] - np.interp(p[..., 0], [-.11, -.07, .0, .04], [.062, .058, .040, .030]) + .003 * np.sin(p[..., 1] * 200)
    return both(both(skull(p) - .0075 + locks(p, .0022, 21), fringe(p), .004), bald, .006)
def parted(p):
    d = both(skull(p) - thin(p, .009) - .010 * step(.04, .12, p[..., 2]) - .006 * step(.0, .08, p[..., 0]) * step(.04, .09, p[..., 2]) + locks(p, .0036, 13, 14, (-.03, .036)), fringe(p), .004)
    return cut(d, rod(p, (.09, .034, .118), (-.05, .038, .150), .004), .006)
def falls(p, a, f=260): w = np.arctan2(p[..., 1], p[..., 0] + .03); return a * (.5 - np.abs(np.sin(w * f / 26 + 1.2 * np.sin(p[..., 2] * 23 + w * 3))) ** .7)      # strands that hang
def drape(p, bottom, wide, front):                              # what falls down behind and beside the face
    q = mirror(p)
    d = egg(p, (-.030, 0, .01), (.098, wide, .125))
    d = join(d, slab(p, (-.052, 0, bottom / 2), (.040, wide - .012, abs(bottom) / 2 + .03), .035), .04)
    face = p[..., 0] - (front + .45 * np.maximum(0, p[..., 2] - .02))
    d = both(d, face, .012)
    d = cut(d, rod(p, (.03, 0, .0), (.0, 0, -.30), .057, .062), .012)
    return d + falls(p, .0050)
def long_(p): return join(parted(p), drape(p, -.24, .094, .018), .012)
def bob(p): return join(crop(p, .016), drape(p, -.10, .100, .028), .012)
def bangs(p):                                                   # straight across the forehead, long beside the face
    line = np.interp(p[..., 0], [-.10, -.045, .012, .045, .085], [-.06, -.05, .0, .026, .034]) + tufts(p, .002)
    front = both(skull(p) - .0125 - .006 * step(.05, .12, p[..., 2]) + locks(p, .0030, 19, 3), line - p[..., 2], .004)
    return join(front, drape(p, -.19, .098, .024), .010)
def bun(p): return join(crop(p, .010, .012), ball(p, (-.108, 0, .075), .036) + locks(p - A([-.108, 0, -.045]), .0030, 7, 60, (.0, .0)), .008)
def tail(p): return join(crop(p, .010, .010), join(rod(p, (-.10, 0, .055), (-.138, 0, -.02), .017, .025), rod(p, (-.138, 0, -.02), (-.125, 0, -.17), .025, .008), .02) + falls(p + A([.10, 0, 0]), .0036, 160), .008)
def curls(p):
    n = np.sin(p[..., 0] * 150) * np.sin(p[..., 1] * 150 + 1) * np.sin(p[..., 2] * 150 + 2)
    return both(skull(p) - .010 - .022 * step(.0, .05, hairline(p)) - .007 * n, -hairline(p, .01), .016)
def beard(p, more=.0):
    line = np.interp(p[..., 0], [-.01, .03, .06, .10], [.004, -.032, -.044, -.044])
    base = head(p, False)
    if more: base = join(base, egg(p, (.052, 0, -.125), (.038, .046, .075)), .03)
    d = both(base - .0065 - more * .4 + falls(p, .0030, 420), p[..., 2] - line, .008)
    d = both(d, -(p[..., 0] + .008), .008)
    return both(cut(d, egg(p, (.092, 0, -.0655), (.03, .024, .0085)), .004), -(p[..., 2] + .135 + more * 6), .01)
def moustache(p):
    q = mirror(p); d = np.minimum(rod(q, (.0955, .002, -.0480), (.0880, .017, -.0530), .0068, .0062), rod(q, (.0880, .017, -.0530), (.0755, .031, -.0640), .0062, .0028))
    return d + .0016 * np.sin(q[..., 1] * 900 - q[..., 2] * 500)
def beanie(p):
    d = both(skull(p) - .016 - .012 * step(.06, .13, p[..., 2]), -(p[..., 2] - np.interp(p[..., 0], [-.1, .09], [.0, .048])), .010)
    band = np.abs(p[..., 2] - np.interp(p[..., 0], [-.1, .09], [.018, .064])) - .017
    return join(d, both(skull(p) - .021, band, .005), .004)
def cap(p):                                                     # a baseball cap
    d = both(skull(p) - .012, -(p[..., 2] - np.interp(p[..., 0], [-.1, .09], [.028, .052])), .006)
    b = both(both(norm((p - A([.075, 0, 0]))[..., :2] / A([1.0, .92])) - .078, np.abs(p[..., 2] - .056 + 1.6 * p[..., 1] ** 2 + .16 * (p[..., 0] - .08)) - .0045, .003), -(p[..., 0] - .06), .006)
    return join(d, b, .004)
def peaked(p):                                                  # a uniform cap: a wide flat top, a band, a visor
    z = p[..., 2]; q = p - A([-.004, 0, 0])
    r = norm(q[..., :2] / A([1.0, .86]))
    top = both(r - .118 + .3 * np.abs(z - .118), np.abs(z - .112 - .12 * p[..., 0]) - .020, .014)
    band = both(r - .101, np.abs(z - .068) - .030, .005)
    b = both(both(norm((p - A([.055, 0, 0]))[..., :2] / A([1.0, .98])) - .083, np.abs(z - .046 + 2.2 * p[..., 1] ** 2 + .42 * (p[..., 0] - .08)) - .004, .003), -(p[..., 0] - .055), .006)
    return join(join(top, band, .006), b, .003)
def hat(p):                                                     # felt, with a brim
    z = p[..., 2]; r = norm((p[..., :2] - A([-.008, 0])) / A([1.0, .85]))
    crown = both(r - .102 + .10 * (z - .05), np.abs(z - .098) - .052, .016)
    crown = cut(crown, rod(p, (-.08, 0, .163), (.09, 0, .158), .016), .02)
    return join(crown, both(r - .150, np.abs(z - .052 - 1.5 * p[..., 1] ** 2) - .0045, .003), .008)
def flat(p):                                                    # a flat cap: soft, pulled over a small peak
    z = p[..., 2]; x = p[..., 0]
    d = egg(p, (.004, 0, .078 + .0), (.122, .098, .058)); d = both(d, -(z - .050 - .10 * (x + .02) + .10 * np.maximum(0, x - .06)), .012)
    d = join(d, both(skull(p) - .013, np.abs(z - .058 - .10 * x) - .020, .004), .010)
    b = both(both(norm((p - A([.062, 0, 0]))[..., :2] / A([1.0, .98])) - .078, np.abs(z - .052 + 2.0 * p[..., 1] ** 2 + .30 * (x - .08)) - .0045, .003), -(x - .055), .006)
    return join(d, b, .006) + .0010 * np.sin(p[..., 1] * 95) * step(.08, .12, z)
def hard(p):                                                    # of a building site
    z = p[..., 2]; d = both(egg(p, (-.006, 0, .040), (.122, .100, .108)), -(z - .050), .004)
    d = join(d, both(np.abs(p[..., 1]) - .013, egg(p, (-.006, 0, .043), (.126, .104, .111)), .004) + 1e9 * (z < .06), .004)
    return join(d, both(norm((p[..., :2] - A([.006, 0])) / A([1.0, .80])) - .137, np.abs(z - .050 + .05 * p[..., 0]) - .0035, .003), .005)
def wrap(p):                                                    # a cloth round the head, knotted above the forehead
    d = both(skull(p) - .012 - .014 * step(.03, -.08, p[..., 0]) + .0016 * np.sin(p[..., 2] * 170 + 60 * p[..., 0]), -(p[..., 2] - np.interp(p[..., 0], [-.1, .09], [.004, .046])), .008)
    k = join(ball(p, (.082, .010, .088), .016), egg(p, (.070, .036, .108), (.013, .028, .014)), .010); k = join(k, egg(p, (.074, -.014, .112), (.013, .014, .022)), .010)
    return join(d, k, .010)
def helmet(p):
    d = both(egg(p, (-.008, 0, .022), (.137, .118, .137)), -(z_line(p)), .012)
    return cut(d, slab(p, (.13, 0, .0), (.055, .085, .036), .02), .008)
def z_line(p): return p[..., 2] + .098 - .25 * np.maximum(0, p[..., 0])
def backpack(p):                                                # from the middle between the shoulders
    d = slab(p, (-.175, 0, -.20), (.062, .135, .205), .045)
    d = join(d, slab(p, (-.245, 0, -.285), (.030, .100, .085), .028), .008)
    q = mirror(p)
    strap = np.abs(q[..., 1] - .105) - .020
    ring = np.abs(norm(q[..., [0, 2]] / A([1.0, 1.55]) - A([-.025, -.10])) - .135) - .006
    return join(d, both(both(ring, strap, .004), -(q[..., 0] + .13), .01), .006)


def hood(p):                                                    # of a jumper, lying on the back
    q = mirror(p)
    d = rod(q, (-.112, 0, -.040), (-.062, .078, .004), .040, .026)
    d = join(d, rod(q, (-.062, .078, .004), (.012, .086, -.012), .024, .012), .025)
    return cut(d, rod(p, (-.03, 0, -.02), (-.055, 0, .14), .062, .075), .012)
def collar(p):                                                  # of a shirt or a jacket, open in front
    c = A([-.026, 0]); r = norm((p[..., :2] - c) / A([1.0, 1.08])); z = p[..., 2]; lean = .0765 - .20 * (z - .045) + .10 * np.maximum(0, p[..., 0])
    d = both(np.abs(r - lean) - .0062, np.abs(z - .028 + .34 * np.maximum(0, p[..., 0] + .01)) - .030, .005)
    gap = np.abs(p[..., 1]) - .020 - .30 * np.maximum(0, z + .02)
    return cut(d, np.maximum(gap, -(p[..., 0] - .0)), .004)


# ---------- surface nets ----------
def dense(lo, hi, wide, spots):
    """Points of a grid from lo to hi: `wide` apart, closer around spots (from, to, how far apart there)."""
    g = [lo]
    while g[-1] < hi: x = g[-1]; g.append(x + min([wide] + [c + max(0, a - x, x - b) * .35 for a, b, c in spots]))
    return A(g)
def net(f, lo, hi, cell, smooth=2, axes=None):
    lo, hi = A(lo, float), A(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + cell * np.arange(n[i]) for i in range(3)] if axes is None else axes; n = A([len(a) for a in ax])
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = f(G.reshape(-1, 3)).reshape(n); s = v < 0
    c = np.stack([s[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    live = c.any(0) & ~c.all(0)
    idx = -np.ones(live.shape, int); idx[live] = np.arange(live.sum())
    P = np.stack([((a[1:] + a[:-1]) * .5)[k] for a, k in zip(ax, np.argwhere(live).T)], -1)
    # onto the surface, and evened out along it
    faces = []
    for a in range(3):
        b, d = [(1, 2), (2, 0), (0, 1)][a]
        sl = [slice(None)] * 3; sl2 = list(sl); sl[a] = slice(0, -1); sl2[a] = slice(1, None)
        e = s[tuple(sl)] != s[tuple(sl2)]; w = np.argwhere(e)
        w = w[(w[:, b] > 0) & (w[:, d] > 0) & (w[:, b] < n[b] - 1) & (w[:, d] < n[d] - 1)]
        out = s[tuple(w.T)]
        o = np.zeros((4, 3), int); o[1, b] = o[2, b] = -1; o[2, d] = o[3, d] = -1
        q = np.stack([idx[tuple((w + k).T)] for k in o], 1)
        q[~out] = q[~out][:, ::-1]; faces.append(q)
    Q = np.concatenate(faces); assert (Q >= 0).all()
    def slope(P, e=cell * .15):
        g = np.stack([f(P + d) - f(P - d) for d in np.eye(3) * e], -1); return g / np.maximum(norm(g), 1e-9)[:, None]
    def pull(P, k=4):
        for _ in range(k): P = P - np.clip(f(P), -cell * .5, cell * .5)[:, None] * slope(P)
        return P
    P = pull(P, 5)
    E = np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]); E = np.concatenate([E, E[:, ::-1]])
    for _ in range(smooth):
        m = np.zeros_like(P); k = np.zeros(len(P)); np.add.at(m, E[:, 0], P[E[:, 1]]); np.add.at(k, E[:, 0], 1)
        P = pull(P + .5 * (m / k[:, None] - P), 2)
    N = slope(P)
    # the shorter diagonal
    a = norm(P[Q[:, 0]] - P[Q[:, 2]]) <= norm(P[Q[:, 1]] - P[Q[:, 3]])
    T = np.concatenate([Q[a][:, [0, 1, 2]], Q[a][:, [0, 2, 3]], Q[~a][:, [1, 2, 3]], Q[~a][:, [1, 3, 0]]])
    # In a sharp crease the slope is anybody's guess: there the triangles around a point say which way is out.
    F = np.zeros_like(P); w = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for i in range(3): np.add.at(F, T[:, i], w)
    F /= np.maximum(norm(F), 1e-12)[:, None]; F = F if (F * N).sum() > 0 else -F; bad = (F * N).sum(1) < .35; N[bad] = F[bad]
    # corners in the shade: how soon the outside is met again
    ao = np.ones(len(P))
    for r in (.015, .03, .06): ao -= .9 * np.clip(r - f(P + N * r), 0, r) / r / 3
    return P, N, T, np.clip(ao, .25, 1)


def groove(f, P, N, T, r=.0045):                                # between two strands
    m = np.clip(1.6 * (r - f(P + N * r)) / r, 0, 1)
    for _ in range(2):
        s, k = m.copy(), np.ones(len(m))
        for i in range(3): np.add.at(s, T[:, i], m[T[:, i - 1]]); np.add.at(k, T[:, i], 1)
        m = s / k
    return m


def weights(P):
    """Three bones and the shares of the second and third."""
    y, z, x = P[:, 1], P[:, 2], P[:, 0]; side = np.where(y >= 0, 0, 1); W = np.zeros((len(P), len(BONES)))
    q = mirror(P); r = q - A([0, .19, SH]); a = r @ ARM; per = norm(r - a[:, None] * ARM)
    arm = step(.125, .085, per) * step(-.045, .055, a); arm = np.where((a > .22) & (per < .15), 1, arm)
    low = step(.985, .84, z) * (1 - arm)
    chest = step(1.16, 1.32, z); belly = step(1.02, 1.16, z) * (1 - chest); low_ = 1 - chest - belly
    up = step(1.455, 1.535, z) * (1 - arm)
    W[:, B["pelvis"]] = (1 - arm) * (1 - low) * low_ * (1 - up); W[:, B["belly"]] = (1 - arm) * (1 - low) * belly * (1 - up)
    W[:, B["chest"]] = (1 - arm) * (1 - low) * chest * (1 - up)
    W[:, B["neck"]] = up
    fore = step(.24, .34, a); wrist = step(.53, .565, a); half = step(.36, .50, a)
    knee = step(.575, .435, z); ankle = step(.120, .082, z); toe = step(.080, .125, x) * ankle
    left = step(-.03, .03, y)
    for i, s in enumerate("lr"):
        me = side == i
        W[me, B["upper_" + s]] = (arm * (1 - fore))[me]; W[me, B["fore_" + s]] = (arm * fore * (1 - wrist) * (1 - half))[me]; W[me, B["twist_" + s]] = (arm * fore * (1 - wrist) * half)[me]; W[me, B["hand_" + s]] = (arm * fore * wrist)[me]
        k = left if i == 0 else 1 - left
        W[:, B["thigh_" + s]] = low * k * (1 - knee); W[:, B["shin_" + s]] = low * k * knee * (1 - ankle); W[:, B["foot_" + s]] = low * k * ankle * (1 - toe); W[:, B["toe_" + s]] = low * k * ankle * toe
    return pack(W)
def pack(W):
    o = np.argsort(-W, 1)[:, :3]; w = np.take_along_axis(W, o, 1); w /= w.sum(1, keepdims=True)
    return o, w

def part(P, N, T, ao, W, kind, mask=None): return dict(P=P, N=N, T=T, ao=ao, o=W[0], w=W[1], kind=np.full(len(P), kind), mask=np.zeros(len(P)) if mask is None else mask, uv=np.zeros((len(P), 2)))
def sculpt(n, right=0.):                                       # from tools/sculpt-people.py; right: the half of the picture
    z = np.load(Path(__file__).resolve().parent / 'sculpt' / (n + '.npz')); u = z['uv'].astype(float); return z['P'].astype(float), z['N'].astype(float), z['T'].astype(int), z['ao'].astype(float), np.where(u.any(1)[:, None], u * A([.5, .5]) + A([right, 0]) if n[:4] != 'body' else u * A([1, .5]) + A([0, .5]), 0)
def merge(L):
    n = 0; T = []
    for q in L: T.append(q["T"] + n); n += len(q["P"])
    return {k: (np.concatenate(T) if k == "T" else np.concatenate([q[k] for q in L])) for k in L[0]}
def one(P, b): W = np.zeros((len(P), len(BONES))); W[:, B[b]] = 1; return pack(W)

SKIN, CLOTH_LOW = 0, 1          # kinds: the body, a skirt or the tails of a coat, a head, a hand
def fingers(P):
    """How much each point of a hand belongs to: three fingers, their ends, the index finger, its end, the thumb."""
    n = len(P); best = np.full(n, 9.); who = np.zeros(n, int); K = []
    for k in range(4):
        F = finger_line(k); d = np.min([rod(P, F[i], F[i + 1], 0) for i in range(3)], 0); w = d < best; best[w] = d[w]; who[w] = k
    dt = np.min([rod(P, THUMB[i], THUMB[i + 1], 0) for i in range(3)], 0); W = np.zeros((n, 5)); u = (THUMB[1] - THUMB[0]) / norm(THUMB[1] - THUMB[0])
    thumb = step(.0, .030, (P - THUMB[0]) @ u) * np.where(dt < best, step(.026, .013, dt), 0)
    for k in range(4):
        F = finger_line(k); m = who == k; u = (F[1] - F[0]) / norm(F[1] - F[0]); a = (P - F[0]) @ u; v = (F[2] - F[0]) / norm(F[2] - F[0]); l = (F[1] - F[0]) @ v
        f = step(-.010, .008, a); e = step(-.007, .007, (P - F[0]) @ v - l); o = 2 if k == 0 else 0
        W[m, o] = (f * (1 - e))[m]; W[m, o + 1] = (f * e)[m]
    W[:, :4] *= (1 - thumb)[:, None]; W[:, 4] = thumb
    return W
def person(cell, face, palm, fine):
    if fine > 1: P, N, T, ao, uv = sculpt("body_hero")
    else: P, N, T, ao = net(body, (-.20, -.62, -.03), (.24, .62, 1.62), cell, 3); uv = np.zeros((len(P), 2))
    # What is inside the hand and the head goes.
    q = mirror(P); a = (q - A([0, .19, SH])) @ ARM
    keep = ~((a > UPPER + FORE + .012) & (q[:, 1] > .3)); T = T[keep[T].all(1)]
    L = [part(P, N, T, ao, weights(P), 0)]; L[0]['uv'] = uv
    if fine: P, N, T, ao, uv = sculpt("head_hero" if fine > 1 else "head_near")
    else: P, N, T, ao = net(lambda p: head(p, fine), (-.13, -.11, -.145), (.13, .11, .145), face, 2); uv = np.zeros((len(P), 2))
    W = np.zeros((len(P), len(BONES))); k = step(-.115, -.080, P[:, 2] + 1.3 * np.maximum(0, P[:, 0] - .022)); W[:, B["head"]] = k; W[:, B["neck"]] = 1 - k
    L.append(part(P + HEAD, N, T, ao, pack(W), 2)); L[-1]['uv'] = uv
    if fine: P, N, T, ao, uv = sculpt("hand_hero" if fine > 1 else "hand_near", .5)
    else: P, N, T, ao = net(lambda p: hand(p, fine), (-.03, -.055, -.035), (.225, .095, .075), palm, 1); uv = np.zeros((len(P), 2))
    P0, N0 = P, N; F = fingers(P0)
    for i, s in enumerate("lr"):
        m = 1 - 2 * i; along = A([0, ARM[1] * m, ARM[2]]); thumb = A([1, 0, 0]); inner = A([0, ARM[2] * m, -ARM[1]])      # the palm looks at the body
        M = np.stack([along, thumb, inner]); P = P0 @ M + A([0, .19 * m, SH]) + along * (UPPER + FORE)
        W = np.zeros((len(P), len(BONES))); W[:, B["hand_" + s]] = 1 - F.sum(1)
        for j, n in enumerate(("finger", "tip", "index", "itip", "thumb")): W[:, B[n + "_" + s]] = F[:, j]
        T2 = T if np.linalg.det(M) > 0 else T[:, ::-1]
        L.append(part(P, N0 @ M, T2, ao, pack(W), 3, nails(P0) if fine else None)); L[-1]['uv'] = uv
    return merge(L)
def wires(L, seg=7):
    """Tubes along lines: (points, thickness or one per point, closed)."""
    P, N, T, n = [], [], [], 0
    for pts, r, loop in L:
        pts = A(pts, float); m = len(pts); r = np.broadcast_to(r, m); d = (np.roll(pts, -1, 0) - np.roll(pts, 1, 0)) if loop else np.gradient(pts, axis=0); d /= norm(d)[:, None]
        for i in range(m):
            u = np.cross(d[i], [.13, .21, 1.]); u /= norm(u); v = np.cross(d[i], u)
            for k in range(seg): a = 2 * np.pi * k / seg; w = u * np.cos(a) + v * np.sin(a); P.append(pts[i] + w * r[i]); N.append(w)
        for i in range(m if loop else m - 1):
            for k in range(seg): a, b, c, e = i * seg + k, i * seg + (k + 1) % seg, (i + 1) % m * seg + k, (i + 1) % m * seg + (k + 1) % seg; T += [(n + a, n + b, n + c), (n + b, n + e, n + c)]
        n += m * seg
    return dict(P=A(P), N=A(N), T=A(T), ao=np.ones(n))
def glasses():
    L = []
    for s in (-1, 1):
        a = np.linspace(0, 2 * np.pi, 20, endpoint=False); L.append((np.stack([.1000 - .10 * np.maximum(0, np.abs(.0335 + .0205 * np.cos(a)) - .02), s * (.0335 + .0205 * np.cos(a)), .0025 + .0180 * np.sin(a)], -1), .0014, True))
        L.append(([(.0960, s * .0535, .008), (.080, s * .0690, .010), (.035, s * .0765, .012), (-.004, s * .0805, .014), (-.022, s * .0800, .002)], .0013, False))
    L.append(([(.1000, -.0135, .006), (.1055, -.005, .0095), (.1055, .005, .0095), (.1000, .0135, .006)], .0013, False))
    return wires(L)
def phones():
    a = np.linspace(-.12, np.pi + .12, 17); L = [(np.stack([np.full(17, -.012), .0905 * np.cos(a), .020 + .116 * np.sin(a)], -1), .0052, False)]
    q = wires(L); P, N, T, ao = net(lambda p: np.minimum(both(norm((mirror(p) - A([-.012, 0, .002]))[..., [0, 2]]) - .034, np.abs(mirror(p)[..., 1] - .090) - .014, .008), 9), (-.07, -.12, -.05), (.05, .12, .06), .0095, 1)
    return merge([q, dict(P=P, N=N, T=T, ao=ao)])
def tube(rows, seg, folds):
    """A skirt or the tails of a coat: rings [height, front, back, half width], open below, inside and out."""
    P = []; n = len(rows)
    for z, f, b, w in rows:
        t = (rows[0][0] - z) / (rows[0][0] - rows[-1][0])
        for k in range(seg):
            a = 2 * np.pi * k / seg; c, s = np.cos(a), np.sin(a); r = 1 + folds * t * np.cos(a * 11)
            P.append((c * (f if c > 0 else b) * r, s * w * r, z))
    P = A(P); T = []
    for i in range(n - 1):
        for k in range(seg):
            a, b = i * seg + k, i * seg + (k + 1) % seg; T += [(a, a + seg, b), (b, a + seg, b + seg)]
    T = A(T); N = np.zeros_like(P); fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for i in range(3): np.add.at(N, T[:, i], fn)
    N /= norm(N)[:, None]
    if (N * (P * A([1, 1, 0]))).sum() < 0: N = -N; T = T[:, ::-1]
    m = len(P); T = np.concatenate([T, T[:, ::-1] + m]); P = np.concatenate([P, P - N * .004]); N = np.concatenate([N, -N])
    W = np.zeros((len(P), len(BONES))); t = step(.97, .72, P[:, 2]); left = step(-.09, .09, P[:, 1]); hang = .82 * t
    W[:, B["pelvis"]] = 1 - hang; W[:, B["thigh_l"]] = hang * left; W[:, B["thigh_r"]] = hang * (1 - left)
    ao = np.concatenate([np.ones(m), np.full(m, .45)])
    return part(P, N, T, ao, pack(W), 1)


def main(out):
    out = Path(out); out.mkdir(parents=True, exist_ok=True); info = {}
    def save(name, q):
        # x, y, z of the engine: ahead, up, right
        g = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1).astype("<f4")
        n = len(q["P"]); o = q.get("o", np.zeros((n, 3))); w = q.get("w", np.zeros((n, 3))); kind = q.get("kind", np.zeros(n))
        with open(out / (name + ".raw"), "wb") as f:
            f.write(struct.pack("<II", n, len(q["T"]) * 3)); f.write(g(q["P"]).tobytes()); f.write(g(q["N"]).tobytes())
            f.write(np.column_stack([o, kind]).astype("<f4").tobytes()); f.write(np.column_stack([w[:, 1], w[:, 2]]).astype("<f4").tobytes()); f.write(np.column_stack([q["ao"], q.get("mask", np.zeros(n))]).astype("<f4").tobytes()); f.write(q.get("uv", np.zeros((n, 2))).astype("<f4").tobytes())
            f.write(q["T"][:, ::-1].astype("<i4").tobytes())       # clockwise is in front
        info[name] = [n, len(q["T"])]
    save("body_hero", person(.0160, .0030, .0036, 2))
    save("body", person(.0215, .0058, .0058, 1))
    save("body_mid", person(.034, .0165, .0165, False))
    save("body_far", person(.047, .032, .028, False))
    save("skirt", tube([(1.035, .108, .108, .142), (.97, .122, .128, .166), (.88, .138, .146, .182), (.76, .152, .156, .193), (.62, .165, .166, .202), (.50, .176, .176, .210)], 44, .035))
    save("coat", tube([(1.045, .122, .118, .152), (.97, .136, .136, .176), (.86, .150, .152, .192), (.74, .162, .164, .203), (.60, .172, .174, .212), (.47, .180, .182, .219)], 32, .015))
    box = ((-.20, -.16, -.32), (.19, .16, .21))
    for n, f, c in [("hair_crop", lambda p: crop(p, .008), .0075), ("hair_parted", parted, .0072), ("hair_long", long_, .0085), ("hair_bob", bob, .0085), ("hair_bun", bun, .0078), ("hair_tail", tail, .0078), ("hair_curls", curls, .010),
                    ("hair_swept", swept, .0050), ("hair_slick", slick, .0060), ("hair_afro", afro, .0088), ("hair_bangs", bangs, .0082), ("hair_rim", rim, .0075), ("beard", beard, .0075), ("beard_long", lambda p: beard(p, .012), .0085),
                    ("hat_beanie", beanie, .012), ("hat_cap", cap, .0095), ("hat_peaked", peaked, .0095), ("hat_felt", hat, .010), ("hat_flat", flat, .0066), ("hat_hard", hard, .0095), ("hat_wrap", wrap, .0090), ("helmet", helmet, .013)]:
        P, N, T, ao = net(f, *box, c, 2 if n == "hair_swept" else 1); save(n, dict(P=P, N=N, T=T, ao=ao, mask=groove(f, P, N, T) if n[:3] in ("hai", "bea") else np.zeros(len(P))))
    P, N, T, ao = net(moustache, (.05, -.05, -.09), (.12, .05, -.03), .0042, 1); save("moustache", dict(P=P, N=N, T=T, ao=ao, mask=groove(moustache, P, N, T)))
    save("glasses", glasses()); save("phones", phones())
    for n, f, c in [("hood", hood, .013), ("collar", collar, .0055)]:
        P, N, T, ao = net(f, (-.20, -.17, -.10), (.14, .17, .15), c, 1); save(n, dict(P=P, N=N, T=T, ao=np.maximum(ao, .8)))
    P, N, T, ao = net(backpack, (-.32, -.18, -.46), (.18, .18, .15), .02, 1); save("backpack", dict(P=P, N=N, T=T, ao=ao))
    (out / "info.json").write_text(json.dumps(info)); print(info)

if __name__ == "__main__": main(sys.argv[1] if len(sys.argv) > 1 else "people-raw")
