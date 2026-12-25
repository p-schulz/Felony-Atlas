#!/usr/bin/env python3
"""Builds the people of the Godot game:  python3 tools/build-people.py  (needs numpy)

A body is one skin without seams, shaped by smooth unions of simple solids (a signed distance field) and
turned into triangles by surface nets. It stands upright with its arms 40 degrees out; the skeleton is that of
core/src/world/ragdoll.cpp, in metres, x ahead, y left, z up. Every point follows up to three bones (BONES).
Writes raw arrays to a folder (people-raw, or the one named) that Godot packs into assets/models/people.res:
    godot --headless --path godot --script res://tests/pack_people.gd -- <folder>
  body, body_far, skirt, coat     with bones; painted by shaders/person.gdshader from the place in this pose
  hair_*, hat_*, helmet, beard    on the head, seen from its centre; backpack, hood and collar from the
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
BONES = ["pelvis", "chest", "neck", "head"] + [f"{n}_{s}" for s in "lr" for n in ("upper", "fore", "hand", "finger", "tip", "thigh", "shin", "foot", "toe")]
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
    d = join(d, rod(q, (-.02, .03, 1.505), (-.008, .165, 1.438), .034, .046), .035)
    d = join(d, rod(p, (-.028, 0, 1.40), (-.004, 0, 1.57), .060, .051), .028)
    return d
def limb_arm(p):
    q = mirror(p); s = A([0, .19, SH]); e = s + ARM * UPPER; w = e + ARM * FORE
    d = join(ball(q, (0, .188, SH - .014), .055), rod(q, s, e, .052, .040), .03)
    f = join(rod(q, e, w, .040, .0275), egg_along(q, e + ARM * .07, .07, .044), .03)
    return join(d, f, .02)
def egg_along(p, c, l, r):                                     # a muscle along the arm
    d = p - c; a = d @ ARM; b = norm(d - a[..., None] * ARM)
    return (np.sqrt((a / l) ** 2 + (b / r) ** 2) - 1) * r
def leg(p):
    q = mirror(p)
    d = rod(q, (-.004, HW - .002, .885), (.004, HW, .505), .083, .058)
    d = join(d, egg(q, (.016, HW + .004, .72), (.066, .066, .19)), .03)
    d = join(d, rod(q, (.004, HW, .505), (-.004, HW, .10), .057, .043), .02)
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
def head(p, fine=True):
    q = mirror(p)
    d = join(skull(p), egg(p, (.024, 0, -.028), (.064, .060, .085)), .03)
    d = join(d, egg(p, (.030, 0, -.076), (.050, .045, .034)), .03)
    d = join(d, rod(q, (.0, .052, -.062), (.055, .024, -.092), .013, .012), .03)       # jaw
    d = join(d, ball(p, (.073, 0, -.097), .015), .02)
    d = join(d, egg(q, (.056, .043, -.020), (.022, .022, .020)), .02)
    d = join(d, rod(q, (.083, .010, .026), (.070, .048, .030), .009, .008), .016)
    d = join(d, rod(p, (-.02, 0, -.05), (-.034, 0, -.14), .054, .053), .03)
    if fine:
        d = cut(d, ball(q, (.106, .032, .005), .019), .014)
        d = join(d, egg(q, (.0735, .0315, .004), (.0135, .0165, .0115)), .004)
        d = join(d, rod(p, (.087, 0, .018), (.108, 0, -.026), .0062, .0098), .012)
        d = join(d, ball(q, (.097, .0115, -.030), .0078), .007)
        d = join(d, egg(p, (.083, 0, -.0600), (.0125, .0225, .0062)), .006)
        d = join(d, egg(p, (.081, 0, -.0705), (.0125, .0195, .0070)), .005)
        e = egg(q - A([0, 0, 0]), (-.010, .0790, .000), (.0175, .0085, .031))
        e = cut(e, ball(q, (-.004, .0905, .003), .0105), .006)
        d = join(d, e, .006)
    else: d = join(join(d, rod(p, (.087, 0, .018), (.106, 0, -.026), .008, .012), .012), egg(q, (-.010, .078, 0), (.016, .010, .030)), .008)
    return d
def hand(p, fine=True):                                       # p: along the fingers, toward the thumb, out of the palm
    d = slab(p, (.045, .001, 0), (.052, .039, .0135), .0125)
    d = join(d, rod(p, (-.02, 0, 0), (.02, 0, 0), .025, .022), .02)
    d = join(d, egg(p, (.036, .024, .009), (.032, .018, .014)), .012)
    r = .0084 if fine else .012
    F = [(.029, .070, .0), (.0098, .080, .0), (-.0098, .074, .0), (-.0285, .057, -.002)]
    for w, l, x in F:
        a, b, c = (.086 + x, w, 0), (.086 + x + l * .52, w * 1.04, .006), (.086 + x + l * .94, w * 1.02, .024)
        d = join(d, join(rod(p, a, b, r, r * .95), rod(p, b, c, r * .95, r * .8), .003), .003 if fine else .012)
    return join(d, join(rod(p, (.018, .030, .004), (.052, .054, .013), .0125, .0105), rod(p, (.052, .054, .013), (.080, .058, .021), .0105, .0085), .004), .009)


# ---------- hair and hats, seen from the centre of the head ----------
def hairline(p, low=0.0):
    x = p[..., 0]
    line = np.interp(x, [-.10, -.045, -.018, .012, .032, .062, .085], [-.058 + low, -.052 + low, .004, .012, .040, .058, .066])
    line = line + .016 * step(.02, .07, x) * (1 - np.minimum((p[..., 1] / .07) ** 2, 1))      # round over the forehead
    return p[..., 2] - line
def waves(p, a, f): return a * (np.sin(p[..., 1] * f + 9 * p[..., 0]) * np.sin(p[..., 0] * f * .7 + 3) * np.sin(p[..., 2] * f * .8))
def fringe(p, low=0.0): return -(hairline(p, low) + .004 * np.sin(p[..., 1] * 210 + 40 * p[..., 0]) * np.sin(p[..., 1] * 70 + 1))      # above it: hair, in tufts
def thin(p, t, low=0.0): return .0015 + (t - .0015) * step(-.004, .040, -fringe(p, low))                                            # it starts flat on the skin
def crop(p, t, low=0.0, k=.004): return both(skull(p) - thin(p, t, low) - .006 * step(.05, .12, p[..., 2]) + waves(p, .0015, 140), fringe(p, low), k)
def parted(p):
    d = both(skull(p) - thin(p, .009) - .010 * step(.04, .12, p[..., 2]) - .006 * step(.0, .08, p[..., 0]) * step(.04, .09, p[..., 2]) + waves(p, .002, 120), fringe(p), .004)
    return cut(d, rod(p, (.09, .034, .118), (-.05, .038, .150), .006), .008)
def drape(p, bottom, wide, front):                              # what falls down behind and beside the face
    q = mirror(p)
    d = egg(p, (-.030, 0, .01), (.098, wide, .125))
    d = join(d, slab(p, (-.052, 0, bottom / 2), (.040, wide - .012, abs(bottom) / 2 + .03), .035), .04)
    face = p[..., 0] - (front + .45 * np.maximum(0, p[..., 2] - .02))
    d = both(d, face, .012)
    d = cut(d, rod(p, (.03, 0, .0), (.0, 0, -.30), .057, .062), .012)
    return d + waves(p, .003, 90)
def long_(p): return join(parted(p), drape(p, -.24, .094, .018), .012)
def bob(p): return join(crop(p, .016), drape(p, -.10, .100, .028), .012)
def bun(p): return join(crop(p, .010, .012), ball(p, (-.108, 0, .075), .036) + waves(p, .003, 170), .008)
def tail(p): return join(crop(p, .010, .010), join(rod(p, (-.10, 0, .055), (-.138, 0, -.02), .017, .025), rod(p, (-.138, 0, -.02), (-.125, 0, -.17), .025, .008), .02) + waves(p, .003, 110), .008)
def curls(p):
    n = np.sin(p[..., 0] * 150) * np.sin(p[..., 1] * 150 + 1) * np.sin(p[..., 2] * 150 + 2)
    return both(skull(p) - .010 - .022 * step(.0, .05, hairline(p)) - .006 * n, -hairline(p, .01), .016)
def beard(p):
    q = mirror(p); line = np.interp(p[..., 0], [-.01, .03, .06, .10], [.004, -.032, -.044, -.044])
    d = both(head(p, False) - .007 + waves(p, .001, 160), p[..., 2] - line, .008)
    d = both(d, -(p[..., 0] + .008), .008)
    return both(cut(d, egg(p, (.090, 0, -.0655), (.03, .024, .0105)), .004), -(p[..., 2] + .135), .01)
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
    d = rod(q, (-.105, 0, -.005), (-.050, .085, .045), .040, .030)
    d = join(d, rod(q, (-.050, .085, .045), (.000, .088, .020), .026, .014), .025)
    return cut(d, rod(p, (-.03, 0, -.02), (-.055, 0, .14), .062, .075), .012)
def collar(p):                                                  # of a shirt or a jacket, open in front
    c = A([-.026, 0]); r = norm((p[..., :2] - c) / A([1.0, 1.08])); z = p[..., 2]; lean = .070 - .22 * (z - .045)
    d = both(np.abs(r - lean) - .0075, np.abs(z - .040 + .14 * np.maximum(0, p[..., 0] + .01)) - .032, .005)
    gap = np.abs(p[..., 1]) - .010 - .35 * np.maximum(0, .075 - z)
    return cut(d, np.maximum(gap, -(p[..., 0] - .0)), .004)


# ---------- surface nets ----------
def net(f, lo, hi, cell, smooth=2):
    lo, hi = A(lo, float), A(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + cell * np.arange(n[i]) for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = f(G.reshape(-1, 3)).reshape(n); s = v < 0
    c = np.stack([s[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    live = c.any(0) & ~c.all(0)
    idx = -np.ones(live.shape, int); idx[live] = np.arange(live.sum())
    P = lo + (np.argwhere(live) + .5) * cell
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
    # corners in the shade: how soon the outside is met again
    ao = np.ones(len(P))
    for r in (.015, .03, .06): ao -= .9 * np.clip(r - f(P + N * r), 0, r) / r / 3
    return P, N, T, np.clip(ao, .25, 1)


def weights(P):
    """Three bones and the shares of the second and third."""
    y, z, x = P[:, 1], P[:, 2], P[:, 0]; side = np.where(y >= 0, 0, 1); W = np.zeros((len(P), len(BONES)))
    q = mirror(P); r = q - A([0, .19, SH]); a = r @ ARM; per = norm(r - a[:, None] * ARM)
    arm = step(.125, .085, per) * step(-.045, .055, a); arm = np.where((a > .22) & (per < .15), 1, arm)
    low = step(.985, .84, z) * (1 - arm)
    chest = step(1.0, 1.28, z)
    up = step(1.455, 1.535, z) * (1 - arm)
    W[:, B["pelvis"]] = (1 - arm) * (1 - low) * (1 - chest) * (1 - up)
    W[:, B["chest"]] = (1 - arm) * (1 - low) * chest * (1 - up)
    W[:, B["neck"]] = up
    fore = step(.24, .34, a); wrist = step(.53, .565, a)
    knee = step(.575, .435, z); ankle = step(.120, .082, z); toe = step(.080, .125, x) * ankle
    left = step(-.03, .03, y)
    for i, s in enumerate("lr"):
        me = side == i
        W[me, B["upper_" + s]] = (arm * (1 - fore))[me]; W[me, B["fore_" + s]] = (arm * fore * (1 - wrist))[me]; W[me, B["hand_" + s]] = (arm * fore * wrist)[me]
        k = left if i == 0 else 1 - left
        W[:, B["thigh_" + s]] = low * k * (1 - knee); W[:, B["shin_" + s]] = low * k * knee * (1 - ankle); W[:, B["foot_" + s]] = low * k * ankle * (1 - toe); W[:, B["toe_" + s]] = low * k * ankle * toe
    return pack(W)
def pack(W):
    o = np.argsort(-W, 1)[:, :3]; w = np.take_along_axis(W, o, 1); w /= w.sum(1, keepdims=True)
    return o, w

def part(P, N, T, ao, W, kind): return dict(P=P, N=N, T=T, ao=ao, o=W[0], w=W[1], kind=np.full(len(P), kind))
def merge(L):
    n = 0; T = []
    for q in L: T.append(q["T"] + n); n += len(q["P"])
    return {k: (np.concatenate(T) if k == "T" else np.concatenate([q[k] for q in L])) for k in L[0]}
def one(P, b): W = np.zeros((len(P), len(BONES))); W[:, B[b]] = 1; return pack(W)

SKIN, CLOTH_LOW = 0, 1          # kinds: the body, a skirt or the tails of a coat, a head, a hand
def person(cell, face, palm, fine):
    P, N, T, ao = net(body, (-.20, -.62, -.03), (.24, .62, 1.62), cell, 3)
    # What is inside the hand and the head goes.
    q = mirror(P); a = (q - A([0, .19, SH])) @ ARM
    keep = ~((a > UPPER + FORE + .012) & (q[:, 1] > .3)); T = T[keep[T].all(1)]
    L = [part(P, N, T, ao, weights(P), 0)]
    P, N, T, ao = net(lambda p: head(p, fine), (-.13, -.11, -.145), (.13, .11, .145), face)
    W = np.zeros((len(P), len(BONES))); k = step(-.105, -.07, P[:, 2]); W[:, B["head"]] = k; W[:, B["neck"]] = 1 - k
    L.append(part(P + HEAD, N, T, ao, pack(W), 2))
    P, N, T, ao = net(lambda p: hand(p, fine), (-.03, -.055, -.035), (.185, .085, .05), palm, 1)
    P0, N0 = P, N
    for i, s in enumerate("lr"):
        m = 1 - 2 * i; along = A([0, ARM[1] * m, ARM[2]]); thumb = A([1, 0, 0]); inner = A([0, ARM[2] * m, -ARM[1]])      # the palm looks at the body
        M = np.stack([along, thumb, inner]); P = P0 @ M + A([0, .19 * m, SH]) + along * (UPPER + FORE)
        W = np.zeros((len(P), len(BONES))); f = step(.078, .096, P0[:, 0]) * step(.050, .042, P0[:, 1] - .15 * np.maximum(0, P0[:, 0] - .08)); t = step(.118, .134, P0[:, 0]) * f
        W[:, B["hand_" + s]] = 1 - f; W[:, B["finger_" + s]] = f - t; W[:, B["tip_" + s]] = t
        T2 = T if np.linalg.det(M) > 0 else T[:, ::-1]
        L.append(part(P, N0 @ M, T2, ao, pack(W), 3))
    return merge(L)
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
            f.write(np.column_stack([o, kind]).astype("<f4").tobytes()); f.write(np.column_stack([w[:, 1], w[:, 2]]).astype("<f4").tobytes()); f.write(np.column_stack([q["ao"], np.zeros(n)]).astype("<f4").tobytes())
            f.write(q["T"][:, ::-1].astype("<i4").tobytes())       # clockwise is in front
        info[name] = [n, len(q["T"])]
    save("body", person(.0215, .0088, .0088, True))
    save("body_mid", person(.034, .0165, .0165, False))
    save("body_far", person(.047, .032, .028, False))
    save("skirt", tube([(1.035, .108, .108, .142), (.97, .122, .128, .166), (.88, .138, .146, .182), (.76, .152, .156, .193), (.62, .165, .166, .202), (.50, .176, .176, .210)], 44, .035))
    save("coat", tube([(1.045, .122, .118, .152), (.97, .136, .136, .176), (.86, .150, .152, .192), (.74, .162, .164, .203), (.60, .172, .174, .212), (.47, .180, .182, .219)], 32, .015))
    box = ((-.20, -.16, -.32), (.19, .16, .21))
    for n, f, c in [("hair_crop", lambda p: crop(p, .008), .011), ("hair_parted", parted, .010), ("hair_long", long_, .0125), ("hair_bob", bob, .0125), ("hair_bun", bun, .011), ("hair_tail", tail, .011), ("hair_curls", curls, .012), ("beard", beard, .010),
                    ("hat_beanie", beanie, .012), ("hat_cap", cap, .0095), ("hat_peaked", peaked, .0095), ("hat_felt", hat, .010), ("helmet", helmet, .013)]:
        P, N, T, ao = net(f, *box, c, 1); save(n, dict(P=P, N=N, T=T, ao=ao))
    for n, f, c in [("hood", hood, .013), ("collar", collar, .0085)]:
        P, N, T, ao = net(f, (-.20, -.17, -.10), (.14, .17, .15), c, 1); save(n, dict(P=P, N=N, T=T, ao=np.maximum(ao, .8)))
    P, N, T, ao = net(backpack, (-.32, -.18, -.46), (.18, .18, .15), .02, 1); save("backpack", dict(P=P, N=N, T=T, ao=ao))
    (out / "info.json").write_text(json.dumps(info)); print(info)

if __name__ == "__main__": main(sys.argv[1] if len(sys.argv) > 1 else "people-raw")
