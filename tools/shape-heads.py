#!/usr/bin/env python3
"""Shapes of heads, as fields that bend the one head we have together with its hair, hats and glasses:
    python3 tools/shape-heads.py add-on-mpfb-v2.0.18.zip human_base_meshes_bundle.blend out.raw        needs bpy, see tools/sculpt-people.py
    godot --headless --path godot --script res://tests/pack_heads.gd -- "$PWD/out.raw"
From MakeHuman's targets (CC0, https://static.makehumancommunity.org/about/license.html; only its data is read, none of its code)
and the man and the woman of Blender Studio's Human Base Meshes (CC0). Each is laid over our head by its eyes, chin, crown, nose and
back; how far its points move is spread over a lattice round the head and smoothed. Written: half floats, SHAPES x SIDE x UP x AHEAD
x 3 (ahead, up, aside), one half of the head. No shape for children, on purpose."""
import gzip, sys, zipfile
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
A = np.array
LOW, HIGH = A([-.14, -.14, 0.]), A([.14, .17, .112]); N = (21, 23, 9)        # ahead, up, aside; see skull() in shaders/skull.gdshaderinc
# What each is made of, and how far (m) its points move at most when it is worn in full. mf: from the man to the woman.
SHAPES = {
    "narrow": (.0075, {"head/head-scale-horiz-decr": 1, "head/head-oval": .5, "chin/chin-width-decr": .4, "head/head-fat-decr": .25}),
    "broad": (.0080, {"head/head-scale-horiz-incr": .8, "head/head-square": .7, "chin/chin-width-incr": .5, "neck/neck-scale-horiz-incr": .4}),
    "round": (.0085, {"head/head-round": 1, "head/head-scale-vert-decr": .5, "head/head-scale-horiz-incr": .4, "cheek/l-cheek-volume-incr": .5, "chin/chin-height-decr": .5}),
    "long": (.0100, {"head/head-scale-vert-incr": 1, "head/head-rectangular": .4, "forehead/forehead-scale-vert-incr": .5, "chin/chin-height-incr": .7, "head/head-scale-horiz-decr": .3}),
    "soft": (.0070, {"mf": .6, "head/head-oval": .5, "cheek/l-cheek-volume-incr": .4, "cheek/l-cheek-bones-decr": .5, "chin/chin-width-decr": .3, "forehead/forehead-nubian-incr": .3}),
    "old": (.0075, {"head/head-age-incr": 1, "neck/neck-double-incr": .5, "nose/nose-scale-vert-incr": .5, "cheek/l-cheek-volume-decr": .4, "chin/chin-prominent-incr": .4}),
}


def laid(P, eye, chin, crown, nose, back, wide):       # onto ours, whose centre is that of the head
    E, C, T, X, B, W = A([.069, .004, .0315]), -.106, .128, .101, -.105, .0745
    Q = P - A([eye[0], eye[1], 0]); k = A([1., 1., W / wide]); s = np.ones((len(P), 3)) * k
    s[:, 1] = np.where(Q[:, 1] > 0, (T - E[1]) / (crown - eye[1]), (E[1] - C) / (eye[1] - chin)); s[:, 0] = (X - B) / (nose - back)
    return Q * s + A([E[0], E[1], 0]), s.mean(0)


def makehuman(file):
    z = zipfile.ZipFile(file); P = []; part = {}; name = ""; F = []
    for l in z.read("data/3dobjs/base.obj").decode().splitlines():
        w = l.split()
        if l.startswith("v "): P.append([float(q) for q in w[1:4]])
        elif l.startswith("g "): name = w[1]
        elif l.startswith("f "): part.setdefault(name, set()).update(int(q.split("/")[0]) - 1 for q in w[1:])
    P = A(P)[:, [2, 1, 0]]; body = A(sorted(part["body"])); eye = P[sorted(part["joint-l-eye"])].mean(0)
    head = body[P[body, 1] > eye[1] - 1.9]; H = P[head]; mid = np.abs(H[:, 2]) < .08
    chin = eye[1] - 1.0
    front = H[mid & (H[:, 0] > eye[0] - .1)]; low = front[(front[:, 1] < eye[1] - .7) & (front[:, 1] > eye[1] - 1.3)]
    chin = low[low[:, 0] > low[:, 0].max() - .12][:, 1].min()      # where it turns under
    skull = np.abs(H[(H[:, 1] > eye[1] + .3)][:, 2]).max(); print("eye", eye, "chin", chin, "crown", H[:, 1].max(), "nose", H[:, 0].max(), "back", H[H[:, 1] > eye[1]][:, 0].min(), "wide", skull)
    front_x = eye[0] - .0
    Q, s = laid(H, eye, chin, H[:, 1].max(), H[H[:, 1] > eye[1] - .7][:, 0].max(), H[H[:, 1] > eye[1]][:, 0].min(), skull)
    at = {int(v): i for i, v in enumerate(head)}

    def target(n):
        D = np.zeros((len(head), 3))
        names = [n] if "/l-" not in n else [n, n.replace("/l-", "/r-")]
        for m in names:
            for l in gzip.decompress(z.read(f"data/targets/{m}.target.gz")).decode().splitlines():
                w = l.split()
                if len(w) == 4 and w[0].isdigit() and int(w[0]) in at: D[at[int(w[0])]] += [float(w[3]), float(w[2]), float(w[1])]
        return D * s
    return Q, target


def man_to_woman(file):
    import bpy
    bpy.ops.wm.open_mainfile(filepath=file); keys = bpy.data.objects["Head - Generic Topology"].data.shape_keys.key_blocks
    def points(k): a = np.empty(len(k.data) * 3); k.data.foreach_get("co", a); a = a.reshape(-1, 3); return np.stack([-a[:, 1], a[:, 2], a[:, 0]], 1)
    M, W = points(keys["Real_MALE"]), points(keys["Real_FEMALE"])
    def fit(P):            # no eyes to go by: nose, crown and the point of the chin
        mid = np.abs(P[:, 2]) < .02 * np.ptp(P[:, 1]); H = P[mid]; crown = H[:, 1].max(); nose = H[H[:, 0].argmax()]; up = crown - nose[1]
        front = H[(H[:, 0] > nose[0] - .45 * up) & (H[:, 1] < nose[1] - .2 * up)]; chin = front[front[:, 0] > front[:, 0].max() - .1 * up][:, 1].min()
        up = P[P[:, 1] > nose[1]]; eye = A([nose[0] - .14 * (crown - chin), chin + .47 * (crown - chin), 0]); print("  nose", nose, "chin", chin, "crown", crown)
        return laid(P, eye, chin, crown, nose[0], up[:, 0].min(), np.abs(up[:, 2]).max())[0]
    m, w = fit(M), fit(W); d = w - m; on = (m[:, 1] > -.14); return m[on], d[on]


def spread(P, D, X, r=.011):                            # what the points near a place do, of both halves
    P = np.concatenate([P, P * A([1, 1, -1])]); D = np.concatenate([D, D * A([1, 1, -1])]); d, i = cKDTree(P).query(X, 40)
    w = np.exp(-((d - d[:, :1]) / r) ** 2 - .15 * (d / r)); return (D[i] * w[..., None]).sum(1) / w.sum(1)[:, None]


def main(pack, blend, out):
    Q, target = makehuman(pack); wm, wd = man_to_woman(blend)
    axes = [np.linspace(a, b, n) for a, b, n in zip(LOW, HIGH, N)]; X = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    z = np.load(Path(__file__).parent / "sculpt/head_near.npz"); ours = z["P"][:, [0, 2, 1]] * A([1, 1, 1]); ours = ours[ours[:, 2] >= 0]
    print("ours", ours.min(0), ours.max(0), "theirs", Q.min(0), Q.max(0))
    all_ = []
    for name, (far, made) in SHAPES.items():
        V = sum(k * (spread(wm, wd, X, .02) if n == "mf" else spread(Q, target(n), X)) for n, k in made.items()).reshape(*N, 3)
        for _ in range(2):                               # rounded off
            for a in range(3):
                p = np.pad(V, [(1, 1) if b == a else (0, 0) for b in range(4)], mode="edge"); s = lambda f, t: tuple(slice(f, t) if b == a else slice(None) for b in range(4))
                V = .5 * V + .25 * (p[s(0, -2)] + p[s(2, None)])
        V[:, :, 0, 2] = 0.
        # The eyes stay where they are, more or less: otherwise the head seems to have been moved, not made differently.
        eye = [int(round((c - a) / (b - a) * (n - 1))) for c, a, b, n in zip((.069, .004, .0315), LOW, HIGH, N)]; V[..., :2] -= .7 * V[eye[0], eye[1], eye[2], :2]
        up = axes[1][None, :, None, None]; t = np.clip((up + .134) / .034, 0, 1); V *= t * t * (3 - 2 * t)      # nor does the throat
        i = [np.clip(np.round((ours - LOW) / (HIGH - LOW) * (A(N) - 1)).astype(int), 0, A(N) - 1)][0]; m = np.linalg.norm(V[i[:, 0], i[:, 1], i[:, 2]], axis=1); V *= far / np.percentile(m, 98)
        v = V[i[:, 0], i[:, 1], i[:, 2]] * 1e3; print(f"{name:8} mm at most: ahead {v[:,0].min():.1f}..{v[:,0].max():.1f} up {v[:,1].min():.1f}..{v[:,1].max():.1f} aside {v[:,2].min():.1f}..{v[:,2].max():.1f}")
        all_.append(V.transpose(2, 1, 0, 3))
    np.stack(all_).astype("<f2").tofile(out)


main(*sys.argv[1:])
