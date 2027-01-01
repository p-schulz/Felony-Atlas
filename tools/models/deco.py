"""The vehicles of Nocturne: lumps run together and smoothed (the wings stand free), thinned out by refine.py like all bodies.

x forward, y up, z to the right, in metres at the size the game gives a vehicle of its kind. The lumps are in the
measures of the draft, which was 5.1 m long; `fit` brings them down to what a car of the traffic may be."""
import bpy, bmesh, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from functools import cached_property
from shapes import SHEET, VIEWS, MARGIN

PATCH = {"paint": 0, "black": 1, "chrome": 2, "glass": 3, "rubber": 4, "lamp": 5, "red": 6, "bone": 7}      # plain fields of 128 x 24 px at the bottom
sg = lambda x, e: np.sign(x) * np.abs(x) ** e


def lump(c, r, p=2.5, q=2.5, taper=0., n=(40, 24)):
    """A superellipsoid: p the corners seen from above, q those seen from the side; taper: narrower to the front."""
    a, b = np.linspace(-np.pi / 2, np.pi / 2, n[1] + 1)[:, None], np.linspace(0, 2 * np.pi, n[0], endpoint=False)[None]
    x, z, y = sg(np.cos(a), 2 / q) * sg(np.cos(b), 2 / p), sg(np.cos(a), 2 / q) * sg(np.sin(b), 2 / p), sg(np.sin(a), 2 / q) * np.ones_like(b)
    V = np.stack([c[0] + x * r[0], c[1] + y * r[1], c[2] + z * r[2] * (1 - taper * (x + 1) / 2)], -1).reshape(-1, 3)
    i, j = np.mgrid[0:n[1], 0:n[0]]; k = (j + 1) % n[0]; m = n[0]
    return V, np.stack([(i + 1) * m + j, (i + 1) * m + k, i * m + k, i * m + j], -1).reshape(-1, 4)
def tube(x, y, z0, z1, r, n=48):
    """What a wheel needs: round z."""
    a = np.linspace(0, 2 * np.pi, n, endpoint=False); R = np.stack([x + r * np.cos(a), y + r * np.sin(a)], 1)
    V = np.concatenate([np.column_stack([R, np.full(n, z0)]), np.column_stack([R, np.full(n, z1)])])
    return V, [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
def both(c, r, *a, **k): return [lump(c, r, *a, **k), lump((c[0], c[1], -c[2]), r, *a, **k)]


def thing(parts):
    V, F = [], []
    for v, f in parts: k = len(V); V += np.asarray(v).tolist(); F += [tuple(int(i) + k for i in q) for q in f]
    me = bpy.data.meshes.new("m"); me.from_pydata(V, [], F); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o); return o
def done(o):
    bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
def fuse(parts, voxel, fit, cuts, plane, low=0.):
    """One skin round all lumps, the places of the wheels taken out; its right half."""
    o = thing(parts); m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 7; done(o)
    V = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get("co", V); V = V.reshape(-1, 3) * fit; V[:, 1] = np.maximum(V[:, 1], low); o.data.vertices.foreach_set("co", V.ravel()); o.data.update()
    for c in cuts:
        k = thing([c]); m = o.modifiers.new("b", "BOOLEAN"); m.operation = "DIFFERENCE"; m.object = k; m.solver = "EXACT"; done(o); bpy.data.objects.remove(k)
    b = bmesh.new(); b.from_mesh(o.data)
    for at, way in [((0, 0, 0), (0, 0, -1))] + plane: bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=at, plane_no=way, clear_outer=True)
    bmesh.ops.triangulate(b, faces=b.faces); b.verts.index_update(); b.verts.ensure_lookup_table()
    P = np.array([v.co for v in b.verts]); T = np.array([[v.index for v in f.verts] for f in b.faces]); b.free(); bpy.data.objects.remove(o)
    P[np.abs(P[:, 2]) < 1e-4, 2] = 0
    return P, T


class Deco:
    goal, longest, voxel, flat_back = 1250, .75, .026, False
    def __init__(self, name, **k):
        self.name = name; self.kind = name; self.fit = np.ones(3); self.cut_z = .50; self.ends = []
        self.__dict__.update(k); self.hw = self.W / 2; self.H1 = self.H + .03; self.tall = self.H
    def deck_at(self, x): return np.full(np.shape(x), 1.02 if self.L < 6 else 1.3)
    def low_at(self, x): return np.full(np.shape(x), .3)
    @property
    def axles(self): return [c for c in (self.front, self.back, *getattr(self, "more", ())) if abs(c) < self.L / 2]
    @cached_property
    def raw(self):
        cuts = [] if self.kind == "bike" else [tube(c, self.wheel, s * self.cut_z, s * 1.6, self.arch) for c in self.axles for s in (1, -1)]
        if self.kind == "bike": cuts = [tube(c, .32, -.085, .085, .345) for c in self.axles]
        return fuse(self.parts, self.voxel, self.fit, [(v, f if v[0][2] < v[-1][2] else [q[::-1] for q in f]) for v, f in cuts], self.ends, {"car": .2, "bus": .28}.get(self.kind, 0.))
    def net(self):
        """Points, triangles, and which of them are painted: not the underside and what is round the wheels."""
        P, T = self.raw; n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); l = np.linalg.norm(n, axis=1); n /= np.maximum(l, 1e-12)[:, None]; c = P[T].mean(1)
        dark = (n[:, 1] < -.55) & (c[:, 1] < (.5 if self.L < 6 else .9))
        for a in self.axles:
            d = c[:, :2] - (a, self.wheel); r = np.hypot(*d.T)
            dark |= (r < self.arch + .012) & ((n[:, :2] * d).sum(1) < -.3 * r) | (r < self.arch) & (n[:, 2] > .8) & (c[:, 2] < (.08 if self.kind == "bike" else self.cut_z + .01))
        return P, T, ~dark
    # ---- what the painter asks
    @cached_property
    def tree(self):
        P, T = self.raw; return BVHTree.FromPolygons(P.tolist(), T.tolist())
    @cached_property
    def open(self):
        """How much of the sky round it each point of the net sees, 0..1."""
        P, T = self.raw; w = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
        for i in range(3): np.add.at(N, T[:, i], w)
        N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
        g = np.arange(20) + .5; up = 1 - g / 20; a = g * 2.39996; D = np.stack([np.sqrt(1 - up ** 2) * np.cos(a), np.sqrt(1 - up ** 2) * np.sin(a), up], 1)
        out = np.zeros(len(P)); reach = .12 * self.L
        for i, (p, n) in enumerate(zip(P, N)):
            u = np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); M = np.stack([u, np.cross(n, u), n]); o = p + n * .006
            for d in D @ M:
                h = self.tree.ray_cast(o, d, reach)[3]; out[i] += 1 if h is None else (h / reach) * .8
        return out / 20
    @cached_property
    def seen(self):
        """Per view of the sheet: where each pixel lies on the body (nan: beside it), and how open that place is."""
        P, T = self.raw; res = {}
        for v, (_, _, w, h) in VIEWS.items():
            a, b = (np.arange(w) + .5 - MARGIN) / (w - 2 * MARGIN), 1 - (np.arange(h) + .5 - MARGIN) / (h - 2 * MARGIN); Q = np.full((h, w, 4), np.nan)
            for j in range(h):
                for i in range(w):
                    if v == "side": o, d = ((a[i] - .5) * self.L, b[j] * self.H1, 9), (0, 0, -1)
                    elif v == "top": o, d = ((a[i] - .5) * self.L, 9, abs(.5 - b[j]) * (self.W + .06)), (0, -1, 0)
                    else: o, d = (9 if v == "front" else -9, b[j] * self.H1, abs(.5 - a[i]) * (self.W + .06)), (-1 if v == "front" else 1, 0, 0)
                    p, _, t, _ = self.tree.ray_cast(o, d)
                    if p is None: continue
                    q = P[T[t]]; k = 1 / np.maximum(np.linalg.norm(q - np.array(p), axis=1), 1e-6); Q[j, i] = (*p, (self.open[T[t]] * k).sum() / k.sum())
            res[v] = Q
        return res


def car(name, L=5.1, wb=(1.55, -1.55), hood=(1.25, .52, .60), cab=(-.55, 1.28, .72, .70), tail=(-1.6, 1.0), wins=3, box=None, wing=(.95, .95), size=(4.6, 1.8), tall=.97, wheel=.335, **k):
    """hood: middle, half width; cab: middle, half length, half width, height above the belt; tail: middle, half length."""
    fit = np.array([size[0] / (L + .12), tall, size[1] / 1.94]); cx, clen, chw, cz = cab
    parts = [lump((0, .66, 0), (L / 2 - .12, .33, .76), 3.2, 3, taper=.10), lump((hood[0], .78, 0), (L / 2 - hood[0] - .02, .36, hood[1]), 2.6, 2.4, taper=.34), lump((cx, .86, 0), (clen, cz, chw), 2.7, 2.5)]
    parts.append(lump(*box) if box else lump((tail[0], .72, 0), (tail[1], .42, .66), 2.2, 2.2))
    parts += both((wb[0] + .02, .50, .72), (wing[0] * .86, .42, .24), 2.1, 2.1) + both((wb[0] - .5, .40, .70), (.95, .2, .2), 2, 2) + both((wb[1] - .12, .50, .72), (wing[1], .42, .24), 2.1, 2.1) + both((0, .30, .80), (1.25, .05, .13), 4, 2)
    return Deco(name, kind="car", L=size[0], W=size[1], H=(.86 + cz if not box else 2.0) * tall, parts=parts, fit=fit, front=wb[0] * fit[0], back=wb[1] * fit[0], wheel=wheel, arch=wheel + .055, cab=cab, wb=wb, wing=wing, wins=wins, nose=L / 2, hood=hood, box=box, **k)


def bus(name, L, W, H, low, nose, tail, wheels=(), wheel=.5, **k):
    """Long and round at the ends; nose, tail: how far they reach back, 0: a flat end to couple."""
    h, y, w = (H - low) / 2, (H + low) / 2, W / 2 - .05; a, b = L / 2 - nose * .62, -L / 2 + tail * .62
    parts = [lump(((a + b) / 2, y, 0), ((a - b) / 2 + .1, h, w), 16, 5.)]
    for s, n in ((1, nose), (-1, tail)): parts.append(lump((s * (L / 2 - n), y - .04, 0), (n, h - .04, w - .01), 3.3, 4.4) if n else lump((s * (L / 2 - 1), y, 0), (1.6, h, w), 16, 5.))
    for x in wheels: parts += both((x, low + .28, w - .13), (1.15, .62, .2), 2.2, 2.2)
    ends = [((s * L / 2, 0, 0), (s, 0, 0)) for s, n in ((1, nose), (-1, tail)) if not n]
    return Deco(name, kind="bus", L=L, W=W, H=H, low=low, parts=parts, voxel=.05, goal=1200, longest=4., front=wheels[0] if wheels else 99, back=wheels[1] if wheels else -99, wheel=wheel, arch=.58, cut_z=.80, ends=ends, nose=nose, tail=tail, **k)


def build():
    saloon = dict(); K = {}
    K["saloon"] = car("saloon")
    K["short"] = car("short", L=4.9, cab=(-.5, 1.25, .72, .68), wins=2)
    K["taxi"] = car("taxi", cab=(-.6, 1.38, .74, .80))
    K["coupe"] = car("coupe", L=5.5, wb=(1.72, -1.62), hood=(1.15, .50, .58), cab=(-.95, 1.05, .68, .56), tail=(-1.75, 1.05), wins=1, wing=(1.1, 1.15), wheel=.33)
    K["police"] = car("police", cab=(-.5, 1.3, .73, .74))
    K["van"] = car("van", L=5.3, wb=(1.6, -1.65), cab=(.15, .95, .74, .88), wins=1, box=((-1.15, 1.18, 0), (1.5, .82, .86), 5, 3.2), size=(5.35, 2.0), tall=1.02, wheel=.35)
    K["bus"] = bus("bus", 12., 2.55, 3.1, .36, 2.0, 2.6, (3.55, -3.35))
    K["tram"] = bus("tram", 10., 2.4, 3.2, .30, 2.0, 0)
    K["tram_mid"] = bus("tram_mid", 10., 2.4, 3.2, .30, 0, 0)
    K["cab"] = Deco("cab", kind="cab", L=2.3, W=2.5, H=2.95, front=-.02, back=-9, wheel=.5, arch=.57, cut_z=.80, voxel=.034, goal=1000, longest=1.5, ends=[((-1.15, 0, 0), (-1, 0, 0))],
        parts=[lump((-.45, 1.80, 0), (1.38, 1.15, 1.10), 3.2, 3.0), lump((.25, 1.05, 0), (.86, .66, .66), 2.5, 2.6), lump((-.5, .95, 0), (1.3, .45, 1.0), 6, 4)] + both((.0, .66, 1.0), (.98, .60, .24), 2.2, 2.3))
    K["load"] = Deco("load", kind="load", L=6., W=2.5, H=3.3, front=-1.5, back=-.4, wheel=.5, arch=.56, cut_z=.72, voxel=.05, goal=1000, longest=3.,
        parts=[lump((.55, 2.14, 0), (2.42, 1.14, 1.2), 16, 5), lump((-1.3, 2.1, 0), (1.68, 1.10, 1.19), 2.9, 3.2)] + both((-.95, .98, 1.0), (1.45, .40, .24), 3, 2.4))
    K["bike"] = Deco("bike", kind="bike", L=2.15, W=.8, H=1.12, front=.72, back=-.72, wheel=.32, arch=.33, voxel=.013, goal=850, longest=9.,
        parts=[lump((.70, .42, 0), (.37, .36, .12), 2.3, 2.3), lump((-.70, .44, 0), (.37, .37, .125), 2.3, 2.3), lump((-.62, .58, 0), (.45, .24, .14), 2.2, 2.2), lump((.0, .56, 0), (.62, .20, .15), 2.4, 2.4), lump((.17, .82, 0), (.36, .13, .15), 2.2, 2.2, taper=.2), lump((.50, .78, 0), (.20, .26, .12), 2.2, 2.3)])
    return K
