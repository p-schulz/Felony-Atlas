#!/usr/bin/env python3
"""Furniture: meshes in two levels, in the materials of our rooms.

    pip install bpy==5.3.1 scipy pillow            (Python 3.13)
    python3 tools/build-furniture.py <models> <out> [names]
    godot --headless --path godot --script res://tests/pack_furniture.gd -- <out>

<models>: a folder for the Poly Haven models (CC0), one folder a model; what is missing is fetched.
Only their shapes are kept. Which part is wood, leather or metal is read off their textures, and the
"looks" of godot/assets/rooms.json go there instead; the wear stays as light and dark in the corners.
What Poly Haven does not have, or not simple enough, is made here.
Frame of every model: x away from the wall, y up, z to the right, metres, the middle of its underside."""
import bpy, bmesh, glob, importlib.util, json, math, os, struct, subprocess, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
_s = importlib.util.spec_from_file_location("props", os.path.join(os.path.dirname(os.path.abspath(__file__)), "build-props.py"))
P = importlib.util.module_from_spec(_s); _s.loader.exec_module(P)
AXIS, reduce, loose = P.AXIS, P.reduce, P.loose

FAR = 300
# Name: model, triangles, scale (or three: deep, high, wide), which way its front looks, and what its colours mean: (colour there,
# metal, look here[, tint]). "part": every loose piece has one look, for models without parts grown together.
FOUND = {
    "sofa_old":   ("Sofa_01", 1500, 1.22, "-y", [("1a0903", 0, "timber_dark"), ("50443a", 0, "timber_dark"), ("968c82", 0, "fabric")]),
    "sofa_club":  ("sofa_02", 1500, 1.08, "-y", [("100e08", 0, "hide"), ("1b170e", 0, "hide"), ("3a1809", 0, "timber_dark")]),
    "armchair_old": ("ArmChair_01", 1400, 1.0, "-y", [("312c25", 0, "timber_dark"), ("979593", 0, "fabric"), ("a1a09e", 0, "fabric")]),
    "armchair_wood": ("modern_arm_chair_01", 1200, 0.92, "-y", [("101010", 0, "hide"), ("24211c", 0, "hide"), ("876242", 0, "timber"), ("6f4b2f", 0, "timber")]),
    "armchair_shell": ("mid_century_lounge_chair", 1500, 0.95, "-y", [("422f20", 0, "leather"), ("825832", 0, "timber"), ("a7adad", 1, "steel")]),
    "chair_dining": ("dining_chair_02", 700, 0.98, "-y", [("32221b", 0, "leather"), ("5d4935", 0, "leather"), ("0a0502", 0, "timber_dark")]),
    "chair_green": ("GreenChair_01", 1200, 1.0, "-y", [("21160e", 0, "timber_dark"), ("2d231a", 0, "timber_dark"), ("43493f", 0, "fabric")]),
    "chair_shell": ("SchoolChair_01", 600, 0.86, "-y", [("888889", 1, "steel"), ("1c2b42", 0, "own"), ("171717", 0, "dark")]),
    "chair_wood": ("painted_wooden_chair_01", 600, 0.96, "-y", [("d7d7d5", 0, "timber_pale")]),
    "desk_metal": ("metal_office_desk", 1500, (0.80, 0.968, 0.80), "+y", [("48494b", 0, "steel_dark"), ("535356", 0, "steel_dark"), ("a3a1a5", 0, "steel"), ("aaabb0", 1, "steel")]),
    "desk_lamp":  ("desk_lamp_arm_01", 900, 0.72, "-y", [("a6a4a4", 1, "steel"), ("d45a1f", 0, "red"), ("a49e99", 0, "glow_warm"), ("d9d9d6", 0, "red")]),
    "chair_barber": ("BarberShopChair_01", 1500, (0.92, 0.80, 0.92), "-y", [("1a1d22", 0, "hide"), ("6b4523", 0, "timber_dark"), ("d1ab70", 1, "brass"), ("8b6132", 0, "brass")]),
    "bed_carved": ("GothicBed_01", 1500, 1.03, "-y", [("3c1f0e", 0, "timber_dark"), ("1b0f06", 0, "timber_dark"), ("bdb9b3", 0, "fabric"), ("635449", 0, "timber_dark")]),
    "table_carved": ("CoffeeTable_01", 1400, 0.74, "-y", [("9a765c", 0, "timber"), ("63442b", 0, "timber"), ("5bbbb3", 0, "timber_dark"), ("498b85", 0, "timber_dark")]),
    "table_low":  ("modern_coffee_table_01", 700, 0.95, "-x", [("a17243", 0, "timber"), ("706456", 0, "timber_dark"), ("7b7062", 0, "timber_dark"), ("866443", 0, "timber")]),
    "table_disc": ("coffee_table_round_01", 800, 0.66, "-y", [("1c1c1b", 0, "steel"), ("b5bbcb", 0, "enamel"), ("4b4b4b", 1, "steel")]),
    "table_round": ("round_wooden_table_02", 900, 0.95, "-y", [("271309", 0, "timber_dark"), ("2e221c", 0, "timber_dark"), ("1b1b1b", 1, "iron")]),
    "sideboard":  ("modern_wooden_cabinet", 1500, 0.66, "-y", [("47311d", 0, "timber"), ("221c16", 0, "iron"), ("987743", 0, "timber_pale"), ("382011", 0, "timber")]),
    "dresser":    ("vintage_cabinet_01", 1500, 0.90, "-y", [("230e08", 0, "timber_dark"), ("31170c", 0, "timber_dark"), ("ae8f68", 1, "brass")]),
    "cupboard":   ("painted_wooden_cabinet", 1300, 1.0, "-y", [("bebcb2", 0, "enamel"), ("76695a", 0, "enamel"), ("15120e", 0, "timber_dark"), ("402e21", 0, "timber")]),
    "drawers":    ("drawer_cabinet", 1200, 0.95, "-y", [("ae8156", 0, "timber_pale"), ("2d2c34", 1, "iron"), ("000000", 0, "iron")]),
    "cooker":     ("electric_stove", 1500, 1.04, "-y", [("4b4948", 1, "steel"), ("8e7b5e", 0, "enamel"), ("3a3938", 0, "dark"), ("dbd9d7", 0, "enamel")]),
    "stool_iron": ("metal_stool_01", 420, 0.88, "-y", [("5f4d3a", 1, "iron"), ("3a140e", 0, "leather"), ("342718", 1, "iron"), ("613a29", 0, "leather")]),
    "stool_pub":  ("bar_chair_round_01", 420, 1.0, "-y", [("3a2211", 0, "timber_dark"), ("5e4c3b", 0, "timber_dark")]),
    "stool_milk": ("wooden_stool_01", 500, 1.02, "-y", [("63524a", 0, "timber"), ("af988c", 0, "timber")]),
    "bookshelf":  ("wooden_bookshelf_worn", 700, 1.0, "-y", [("968176", 0, "timber"), ("58463c", 0, "timber")]),
    "vice":       ("bench_vice_01", 1100, 1.0, "-y", [("a79983", 1, "steel"), ("7d7363", 0, "steel_dark"), ("60594b", 0, "steel_dark"), ("615c59", 1, "iron")]),
    "drill_press": ("old_drill_press", 1500, 1.0, "-y", [("435942", 0, "green"), ("16130d", 0, "dark"), ("3a3427", 0, "steel_dark"), ("747371", 1, "steel")]),
    "boombox":    ("boombox", 1200, 0.80, "-y", [("4a4a4a", 1, "dark"), ("767575", 1, "steel"), ("1e1e1d", 0, "dark"), ("ded6c8", 1, "steel")]),
    "camera":     ("security_camera_01", 900, 0.85, "-y", [("b7b6b1", 0, "enamel"), ("9b978f", 0, "enamel"), ("42403e", 0, "dark")]),
    "tv_big":     ("Television_01", 900, 1.15, "-y", [("363635", 0, "dark"), ("5a4f47", 0, "timber_dark"), ("b2b2b2", 1, "steel"), ("827f7c", 0, "steel")]),
    "tv_small":   ("television_02", 900, 1.10, "-y", [("2e2d29", 0, "dark"), ("b9b9b9", 1, "steel"), ("3a3a38", 0, "dark")]),
    "till":       ("CashRegister_01", 1500, 0.78, "-y", [("d5c4b4", 0, "enamel"), ("3e403e", 0, "steel_dark"), ("747269", 0, "enamel"), ("bababa", 1, "steel")]),
    "toolchest":  ("metal_tool_chest", 1300, 1.05, "-y", [("a33330", 0, "red"), ("b2b0af", 1, "steel"), ("453a37", 0, "dark"), ("773b38", 0, "red")]),
    "microwave":  ("vintage_microwave", 700, 0.55, "-y", [("bcba9d", 0, "steel"), ("552d06", 0, "timber"), ("919396", 1, "steel"), ("282828", 0, "dark")]),
    "nightstand": ("ClassicNightstand_01", 900, 0.85, "-y", [("291a0c", 0, "timber_dark"), ("3c3229", 0, "timber_dark")]),
}
GRAIN = {"timber", "timber_dark", "timber_pale"}

def picture(folder, model, mat, what):
    base = mat.split(".")[0]; d = f"{folder}/{model}/textures/"
    for p in (f"{d}{base}_{what}_1k.jpg", f"{d}{model}_{what}_1k.jpg", *sorted(glob.glob(f"{d}*{what}*"))):
        if os.path.exists(p): return np.asarray(Image.open(p).convert("RGB").resize((256, 256), Image.BOX)).astype(float)
# Lit glass, which the textures only have as dark: front, bottom, top, left, right as shares of the box.
GLASS = {"tv_big": (0.955, 0.17, 0.80, 0.335, 0.93), "tv_small": (0.97, 0.42, 0.86, 0.12, 0.88)}
WHOLE = {"sideboard", "drawers", "toolchest", "bookshelf", "stool_iron", "table_low"}          # one look for every loose piece
def found(folder, name):
    """Triangles, the look of each, and how light each corner is."""
    model, _, scale, front, rules = FOUND[name]
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{folder}/{model}/{model}.gltf")
    names = sorted({r[2] for r in rules} | ({"glow_blue"} if name in GLASS else set())); ref = np.array([[int(r[0][i:i + 2], 16) for i in (0, 2, 4)] + [153 * r[1]] for r in rules], float); to = np.array([names.index(r[2]) for r in rules])
    T, C, S = [], [], []
    for o in bpy.data.objects:
        if o.type != "MESH" or not o.data.materials: continue
        m = o.data; m.calc_loop_triangles(); v = np.array([(o.matrix_world @ q.co)[:] for q in m.vertices]); uv = np.array([u.uv[:] for u in m.uv_layers[0].data])
        l = np.array([t.loops[:] for t in m.loop_triangles]); w = np.array([t.vertices[:] for t in m.loop_triangles]); mi = np.array([t.material_index for t in m.loop_triangles])
        for k, mat in enumerate(m.materials):
            s = mi == k
            if not s.any() or "glass" in mat.name or "fringe" in mat.name: continue
            a, r = picture(folder, model, mat.name, "diff"), picture(folder, model, mat.name, "arm")
            def read(u): x = np.clip((u[..., 0] % 1 * 256).astype(int), 0, 255); y = np.clip((1 - u[..., 1] % 1) * 256, 0, 255).astype(int); return np.concatenate([a[y, x], r[y, x, 2:3] * 0.6 if r is not None else a[y, x, :1] * 0], -1)
            u = uv[l[s]]; q = read(u.mean(1)); i = ((q[:, None] - ref[None]) ** 2).sum(-1).argmin(1)
            corner = read(u * 0.8 + u.mean(1, keepdims=True) * 0.2)[..., :3].mean(-1)
            T.append(v[w[s]]); C.append(to[i]); S.append(np.clip(corner / (ref[i, None, :3].mean(-1) + 8), 0.35, 1.5))
    T, C, S = np.concatenate(T), np.concatenate(C), np.concatenate(S)
    f, u = np.array(AXIS[front], float), np.array([0.0, 0, 1]); T = T @ np.stack([f, u, np.cross(f, u)], 1) * np.array(scale)
    part = loose(T); keep = np.ones(len(T), bool)            # screws and the like
    order = np.argsort(part); cuts = np.flatnonzero(np.diff(part[order])) + 1
    for g in np.split(order, cuts):
        q = T[g].reshape(-1, 3); d = np.linalg.norm(q.max(0) - q.min(0))
        if d < 0.022: keep[g] = False
    T, C, S = T[keep], C[keep], S[keep]; lo, hi = T.reshape(-1, 3).min(0), T.reshape(-1, 3).max(0)
    T = T - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]
    if name in WHOLE:
        part = loose(T); area = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
        for g in np.unique(part): s = part == g; C[s] = np.bincount(C[s], area[s]).argmax()
    if name in GLASS:
        d = hi - lo; x, y0, y1, z0, z1 = GLASS[name]; n = 5; g = np.linspace(-1, 1, n); at = lambda u, v: [(x - 0.5) * d[0] + 0.012 * (2 - u * u - v * v), (y0 + (y1 - y0) * (v + 1) / 2) * d[1], (z0 + (z1 - z0) * (u + 1) / 2 - 0.5) * d[2]]
        q = np.array([t for i in range(n - 1) for j in range(n - 1) for t in ([at(g[i], g[j]), at(g[i], g[j + 1]), at(g[i + 1], g[j + 1])], [at(g[i], g[j]), at(g[i + 1], g[j + 1]), at(g[i + 1], g[j])])])
        if np.cross(q[0, 1] - q[0, 0], q[0, 2] - q[0, 0])[0] < 0: q = q[:, ::-1]
        T = np.concatenate([T, q]); C = np.r_[C, np.full(len(q), names.index("glow_blue"))]; S = np.concatenate([S, np.ones((len(q), 3))])
    return T, C, S, names

# ---------- our own ----------
class Set(P.Shape):
    """Parts, each with its look and how light it is."""
    def __init__(self): super().__init__(); self.light = []
    def add(self, bm, stuff, bend=0.0):
        super().add(bm, stuff.split("*")[0], bend); self.light.append(float(stuff.split("*")[1]) if "*" in stuff else 1.0)
    def pad(self, x, y, z, sx, sy, sz, look, soft=0.5, puff=0.0, n=4, lean=0.0):
        """A cushion: a box with round edges, `puff` thicker in the middle, leant back by `lean`. x, y, z: its middle."""
        bm = bmesh.new();
        half = np.array([sx, sy, sz]) / 2; r = min(half) * soft; made = {}
        def corner(p):
            k = tuple(np.round(p, 5))
            if k not in made:
                q = np.array(p) * half; inner = np.clip(q, -(half - r), half - r); d = q - inner; w = np.linalg.norm(d); q = inner + d * (r / w) if w > 1e-9 else q
                a = int(np.argmin(half)); o = [i for i in range(3) if i != a]; q[a] *= 1 + puff * (1 - p[o[0]] ** 2) * (1 - p[o[1]] ** 2)
                c, s = math.cos(lean), math.sin(lean); made[k] = bm.verts.new((x + q[0] * c - q[1] * s, y + q[0] * s + q[1] * c, z + q[2]))
            return made[k]
        line = [-1.0] + [(-1 + r / half.max() * 0.9) + (2 - 1.8 * r / half.max()) * i / (n - 2) for i in range(n - 1)] + [1.0]
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            for s in (-1, 1):
                for i in range(n):
                    for j in range(n):
                        q = []
                        for u, v in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)): p = [0, 0, 0]; p[a] = s; p[b] = line[u]; p[c] = line[v]; q.append(corner(p))
                        if len(set(q)) == 4: bm.faces.new(q if s > 0 else q[::-1])
        self.add(bm, look); return self
    def leaf(self, at, to, wide, look, droop=0.3, n=3):
        """A leaf from both sides, bent downwards, a fold along its middle."""
        at, to = Vector(at), Vector(to); d = to - at; side = d.cross(Vector((0, 1, 0))); side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
        rows = []
        for i in range(n + 1):
            t = i / n; p = at + d * t - Vector((0, 1, 0)) * droop * d.length * t * t; w = wide / 2 * math.sin(math.pi * (0.12 + 0.88 * t) ** 0.8) if i < n else 0.0
            rows.append((p, p + side * w + Vector((0, w * 0.35, 0)), p - side * w + Vector((0, w * 0.35, 0))))
        t = []
        for a, b in zip(rows, rows[1:]):
            for s in (1, 2): t += [(a[0], b[0], b[s]), (a[0], b[s], a[s])]
        t = [q for q in t if (q[1] - q[0]).cross(q[2] - q[0]).length > 1e-7]; t += [tuple(p - Vector((0, 0.0015, 0)) for p in q[::-1]) for q in t]
        self.parts.append(([list(q) for q in t], [0] * len(t), look.split("*")[0])); self.light.append(float(look.split("*")[1]) if "*" in look else 1.0); return self
    def pot(self, r, h, look):
        return self.lathe([(0, r * 0.68), (h * 0.80, r * 0.94), (h * 0.81, r * 1.04), (h, r * 1.08), (h, r * 0.96), (h * 0.90, r * 0.93)], 0, 0, look, 14, "y").lathe([(h * 0.89, r * 0.92), (h * 0.90, r * 0.90)], 0, 0, "dark", 10, "y")
    def result(self):
        T, C, S = [], [], []; names = sorted({p[2] for p in self.parts})
        for (faces, _, look), light in zip(self.parts, self.light):
            t = np.array([[tuple(v) for v in f] for f in faces]); T.append(t); C += [names.index(look)] * len(t); S.append(np.full(t.shape[:2], light))
        return np.concatenate(T), np.array(C), np.concatenate(S), names

def own():
    O = {}; rng = np.random.default_rng(11)
    s = O["couch"] = Set()            # three seats, no style to speak of: offices have it
    s.pad(0.00, 0.20, 0, 0.86, 0.20, 2.02, "fabric*0.8", 0.4).pad(-0.36, 0.50, 0, 0.20, 0.62, 2.02, "fabric*0.9", 0.7, 0, 4, 0.10)
    for z in (-0.94, 0.94): s.pad(0.0, 0.36, z, 0.88, 0.50, 0.20, "fabric*0.9", 0.75)
    for z in (-0.565, 0, 0.565): s.pad(0.09, 0.385, z, 0.66, 0.19, 0.555, "fabric", 0.65, 0.22, 5).pad(-0.21, 0.66, z, 0.19, 0.44, 0.55, "fabric", 0.8, 0.30, 5, 0.20)
    for x in (-0.34, 0.34):
        for z in (-0.90, 0.90): s.lathe([(0.0, 0.018), (0.12, 0.026)], 0, z, "timber_dark", 8, "y", x)
    s = O["swivel"] = Set()           # office chair
    s.pad(0.02, 0.475, 0, 0.48, 0.09, 0.48, "fabric", 0.8, 0.15, 5).pad(-0.24, 0.80, 0, 0.07, 0.52, 0.44, "fabric", 0.8, 0.10, 5, 0.14).lathe([(0.10, 0.030), (0.28, 0.030), (0.285, 0.018), (0.43, 0.018)], 0, 0, "steel", 10, "y")
    s.tube([(0.02, 0.425, 0), (-0.22, 0.425, 0), (-0.285, 0.48, 0), (-0.275, 0.72, 0)], 0.018, "dark", 6).box(0.0, 0.425, 0, 0.26, 0.02, 0.20, "dark", 0.004)
    for a in range(5):
        c, q = math.cos(a * 1.2566), math.sin(a * 1.2566); s.tube([(0.02 * c, 0.115, 0.02 * q), (0.28 * c, 0.075, 0.28 * q)], 0.018, "dark", 5).lathe([(0.0, 0.020), (0.012, 0.028), (0.044, 0.028), (0.056, 0.018)], 0, 0.29 * q, "dark", 8, "y", 0.29 * c)
    for z in (-0.27, 0.27): s.tube([(-0.06, 0.43, z * 0.8), (-0.06, 0.45, z), (-0.06, 0.66, z)], 0.012, "dark", 5).pad(0.0, 0.67, z, 0.26, 0.035, 0.06, "dark", 0.8, 0, 3)
    s = O["swivel_boss"] = Set()      # the same with more back to it
    s.pad(0.02, 0.475, 0, 0.54, 0.12, 0.56, "hide", 0.9, 0.2, 5).pad(-0.27, 0.90, 0, 0.12, 0.78, 0.54, "hide", 0.9, 0.18, 5, 0.12).pad(-0.27, 1.16, 0, 0.13, 0.20, 0.36, "hide", 0.95, 0.2, 4, 0.12).lathe([(0.10, 0.034), (0.28, 0.034), (0.285, 0.020), (0.42, 0.020)], 0, 0, "brass", 10, "y")
    for a in range(5):
        c, q = math.cos(a * 1.2566), math.sin(a * 1.2566); s.tube([(0.02 * c, 0.115, 0.02 * q), (0.30 * c, 0.070, 0.30 * q)], 0.020, "timber_dark", 5).lathe([(0.0, 0.020), (0.012, 0.028), (0.044, 0.028), (0.056, 0.018)], 0, 0.31 * q, "brass", 8, "y", 0.31 * c)
    for z in (-0.31, 0.31): s.tube([(-0.22, 0.50, z * 0.85), (-0.24, 0.66, z), (0.16, 0.66, z), (0.18, 0.46, z * 0.85)], 0.014, "timber_dark", 5).pad(-0.03, 0.69, z, 0.34, 0.05, 0.075, "hide", 0.9, 0, 3)
    s = O["booth"] = Set()            # a bench for two, its back to -x
    s.box(-0.02, 0.17, 0, 0.50, 0.30, 1.08, "timber_dark", 0.008).pad(0.02, 0.395, 0, 0.56, 0.17, 1.10, "own", 0.8, 0.12, 5).box(-0.27, 0.56, 0, 0.05, 1.12, 1.10, "timber_dark", 0.008)
    for z in (-0.275, 0.275): s.pad(-0.20, 0.79, z, 0.14, 0.60, 0.54, "own", 0.95, 0.25, 5, 0.10)
    s = O["bed_plain"] = Set()        # a duvet that somebody threw over it
    s.box(0, 0.22, 0, 2.04, 0.16, 1.50, "timber", 0.012).pad(-1.00, 0.58, 0, 0.09, 0.84, 1.54, "timber", 0.5, 0, 3).pad(0.02, 0.42, 0, 1.96, 0.24, 1.46, "cloth", 0.55, 0.05)
    for z in (-0.37, 0.37): s.pad(-0.72, 0.60, z, 0.42, 0.15, 0.64, "cloth", 0.95, 0.45, 5, 0.18)
    for x in (-0.95, 0.95):
        for z in (-0.68, 0.68): s.box(x, 0.07, z, 0.07, 0.14, 0.07, "timber", 0.004)
    bm = bmesh.new(); n, m = 13, 13; rows = []
    for i in range(n):
        x = -0.38 + i / (n - 1) * 1.42; row = []
        for j in range(m):
            u = -1 + 2 * j / (m - 1); over = max(0.0, abs(u) - 0.78) / 0.22; end = max(0.0, x - 0.93) / 0.11
            z = math.copysign(min(abs(u) / 0.78, 1) * 0.745 + 0.045 * min(1, over * 2), u); y = 0.612 + 0.026 * math.sin(x * 9 + u * 4) * (1 - over) + 0.018 * math.sin(u * 13 + x * 5) - 0.27 * over ** 1.3 - 0.17 * end + (0.05 if i == 0 else 0)
            row.append(bm.verts.new((min(x, 1.035 + 0.02 * end) + 0.02 * math.sin(u * 7), y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]): [bm.faces.new((a[j], a[j + 1], b[j + 1], b[j])) for j in range(m - 1)]
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); s.parts.append(([[l.vert.co.copy() for l in f.loops] for f in bm.faces], [0] * len(bm.faces), "fabric")); s.light.append(1.0); bm.free()
    s = O["bed_iron"] = Set()         # cells have it; the mattress is a piece of its own
    for x, h in ((-0.94, 0.98), (0.94, 0.66)):
        s.tube([(x, 0, -0.39), (x, h - 0.12, -0.39), (x, h - 0.03, -0.36), (x, h, -0.27), (x, h, 0.27), (x, h - 0.03, 0.36), (x, h - 0.12, 0.39), (x, 0, 0.39)], 0.017, "enamel", 6).tube([(x, 0.52, -0.39), (x, 0.52, 0.39)], 0.010, "enamel", 5)
        for z in (-0.24, -0.08, 0.08, 0.24): s.tube([(x, 0.52, z), (x, h, z)], 0.008, "enamel", 5)
    for z in (-0.38, 0.38): s.box(0, 0.38, z, 1.88, 0.045, 0.030, "iron", 0.002)
    for i in range(9): s.box(-0.80 + i * 0.2, 0.395, 0, 0.05, 0.008, 0.76, "iron", 0)
    s = O["mattress"] = Set(); s.pad(0, 0.08, 0, 0.78, 0.13, 1.80, "cloth*0.8", 0.6, 0.12).pad(0, 0.17, 0.72, 0.46, 0.11, 0.30, "cloth", 0.9, 0.4).pad(0.02, 0.15, -0.30, 0.80, 0.05, 1.05, "fabric*0.6", 0.9, 0.5, 5)
    s = O["lamp_tall"] = Set()        # a lampshade is open below
    s.lathe([(0, 0.150), (0.018, 0.150), (0.030, 0.040), (0.050, 0.014), (1.52, 0.012)], 0, 0, "brass", 16, "y").lathe([(1.34, 0.205), (1.62, 0.130)], 0, 0, "glow_warm", 18, "y").lathe([(1.335, 0.208), (1.350, 0.206)], 0, 0, "brass", 18, "y")
    s = O["phone_wall"] = Set()       # origin at the wall
    s.pad(0.045, 0.13, 0, 0.09, 0.26, 0.19, "own", 0.35, 0, 3).lathe([(0, 0.058), (0.012, 0.055)], 0, 0, "steel", 16, "y")
    ring = s.parts[-1]; s.parts[-1] = ([[Vector((0.090 + v.y, 0.11 + v.x, v.z)) for v in f] for f in ring[0]], ring[1], ring[2])
    for a in range(10): s.box(0.104, 0.11 + 0.040 * math.cos(a * 0.55 - 0.3), 0.040 * math.sin(a * 0.55 - 0.3), 0.004, 0.014, 0.014, "dark", 0)
    s.tube([(0.10, 0.225, -0.115), (0.125, 0.235, -0.08), (0.125, 0.235, 0.08), (0.10, 0.225, 0.115)], 0.020, "own", 6).lathe([(0.185, 0.030), (0.215, 0.034), (0.235, 0.020)], 0, -0.115, "own", 10, "y", 0.10).lathe([(0.185, 0.030), (0.215, 0.034), (0.235, 0.020)], 0, 0.115, "own", 10, "y", 0.10)
    s.tube([(0.10, 0.19, -0.115), (0.09, 0.02, -0.14), (0.07, -0.16, -0.10), (0.06, -0.14, -0.04), (0.05, 0.0, -0.02)], 0.006, "dark", 5)
    s = O["books"] = Set()            # one board full, 1.1 m
    z = -0.55
    while z < 0.50:
        w, h, d = rng.uniform(0.018, 0.055), rng.uniform(0.17, 0.27), rng.uniform(0.14, 0.19); look = ["hide", "leather", "blue", "green", "red", "card", "paper"][rng.integers(7)]
        if rng.random() < 0.08: z += rng.uniform(0.05, 0.16); continue
        s.plate([(-0.10, 0), (-0.10 + d, 0), (-0.10 + d, h), (-0.10, h)], w - 0.002, f"{look}*{rng.uniform(0.6, 1.0):.2f}", 0, z + w / 2); z += w
    # Plants: a rubber tree, sansevieria, and one that hangs over the rim.
    s = O["plant_rubber"] = Set(); s.pot(0.20, 0.34, "clay")
    for a, h, lean in ((0.3, 1.25, 0.10), (2.4, 0.95, 0.16), (4.4, 0.75, 0.20)):
        c, q = math.cos(a), math.sin(a); tip = Vector((c * lean, h, q * lean)); foot = Vector((c * 0.03, 0.29, q * 0.03)); s.tube([foot, foot.lerp(tip, 0.5) + Vector((c, 0, q)) * 0.02, tip], 0.009, "timber", 5)
        for k in range(int(h * 11)):
            t = 0.30 + 0.70 * k / (h * 11); p = foot.lerp(tip, t); b = k * 2.4 + a; l = rng.uniform(0.20, 0.28); s.leaf(p, p + Vector((math.cos(b) * l, l * (0.25 + 0.6 * t), math.sin(b) * l)), l * 0.46, f"leaf*{rng.uniform(0.55, 1.0):.2f}", 0.35)
    s = O["plant_snake"] = Set(); s.pot(0.17, 0.28, "enamel")
    for k in range(17): a = k * 2.4; r = 0.022 * math.sqrt(k) + 0.01; h = rng.uniform(0.42, 0.78); p = Vector((math.cos(a) * r, 0.24, math.sin(a) * r)); s.leaf(p, p + Vector((math.cos(a) * (0.05 + r), h, math.sin(a) * (0.05 + r))), 0.075, f"leaf*{rng.uniform(0.6, 1.0):.2f}", 0.0, 4)
    s = O["plant_fern"] = Set(); s.pot(0.16, 0.24, "own")
    for k in range(34):
        a = k * 2.4; l = rng.uniform(0.24, 0.42); p = Vector((math.cos(a) * 0.03, 0.22, math.sin(a) * 0.03)); s.leaf(p, p + Vector((math.cos(a) * l, l * rng.uniform(0.5, 1.5), math.sin(a) * l)), 0.075, f"leaf*{rng.uniform(0.6, 1.0):.2f}", 0.75, 4)
    return O

# ---------- both ----------
def few(T, limit):
    """Without its smallest pieces, if there are so many that nothing would be left for the large ones."""
    part = loose(T); ids = np.unique(part); size = np.array([np.linalg.norm(np.ptp(T[part == p].reshape(-1, 3), 0)) for p in ids]); count = np.array([(part == p).sum() for p in ids])
    order = np.argsort(-size); keep = ids[order][np.cumsum(np.minimum(count[order], 16)) <= limit]; T = T[np.isin(part, keep)] if len(keep) else T
    return T, np.zeros(T.shape[:2] + (2,))
def dress(T, source, seed):
    """The look, the light and the place in the material for every corner of a simplified mesh."""
    t0, c0, s0, names = source; rng = np.random.default_rng(seed)
    tree = BVHTree.FromPolygons([tuple(p) for p in t0.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(t0))])
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); C = np.zeros(len(T), int); S = np.zeros(T.shape[:2]); light = s0.mean(1)
    inner = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4], [2, 2, 1], [1, 2, 2], [2, 1, 2], [8, 1, 1], [1, 8, 1], [1, 1, 8]], float); inner /= inner.sum(1)[:, None]
    for i, t in enumerate(T):
        hit = [tree.find_nearest(Vector(p))[2] for p in inner @ t]; hit = [h for h in hit if h is not None]; v = np.bincount(c0[hit]); C[i] = v.argmax(); same = [h for h in hit if c0[h] == C[i]]
        for j in range(3): h = tree.find_nearest(Vector(t[j] * 0.9 + t.mean(0) * 0.1))[2]; S[i, j] = 0.5 * light[same].mean() + 0.5 * (light[h] if c0[h] == C[i] else light[same].mean())
    # No crumbs: whoever differs from two of three neighbours joins them.
    if len(T) > 400:
        size = np.linalg.norm(n, axis=1)
        _, v = np.unique(T.reshape(-1, 3).round(5), axis=0, return_inverse=True); v = v.reshape(-1, 3); edge = {}
        for i, q in enumerate(v):
            for j in range(3): edge.setdefault(tuple(sorted((q[j], q[(j + 1) % 3]))), []).append(i)
        next_ = [[k for j in range(3) for k in edge[tuple(sorted((q[j], q[(j + 1) % 3])))] if k != i] for i, q in enumerate(v)]
        for _ in range(5):
            for i, l in enumerate(next_):
                if len(l) > 1:
                    w = np.bincount(C[l], minlength=len(names)); m = w.argmax()
                    if m != C[i] and w[m] >= 2 and (w[C[i]] == 0 or size[i] < 0.004): C[i] = m
    # Corners that lie in one place are equally light, or the colour would jump at every edge.
    _, k = np.unique(np.concatenate([T.reshape(-1, 3).round(4), np.repeat(C, 3)[:, None]], 1), axis=0, return_inverse=True); k = k.reshape(-1); S = (np.bincount(k, S.reshape(-1)) / np.bincount(k))[k].reshape(S.shape)
    part = loose(T); U = np.zeros(T.shape[:2] + (2,)); big = np.abs(n).argmax(1)
    for p in np.unique(part):
        g = part == p; q = T[g].reshape(-1, 3); long = int((q.max(0) - q.min(0)).argmax()); off = rng.uniform(1.0, 1.8, 2)
        for i in np.flatnonzero(g):
            ax = [a for a in (0, 2, 1) if a != big[i]]            # v runs upwards where that is possible
            if names[C[i]] in GRAIN:
                if ax[1] == long: ax = ax[::-1]
                U[i] = T[i][:, ax] + off
            else: U[i] = T[i][:, ax]
    m = S.reshape(-1); S = np.clip(S / max(np.percentile(m, 92), 1e-3), 0.3, 1.0) if len(np.unique(m.round(3))) > 1 else S
    return np.concatenate([U, S[..., None], C[:, None, None] * np.ones(S.shape + (1,))], -1)

def main():
    folder, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); info = {}; mine = own(); want = sys.argv[3:]
    if not want:                 # all of them, a third each in a process of its own
        [os.remove(p) for p in glob.glob(out + "/info.*.json")]; names = list(FOUND) + list(mine); jobs = [subprocess.Popen([sys.executable, __file__, folder, out] + names[i::3]) for i in range(3)]
        for j in jobs: assert j.wait() == 0
        return
    for i, n in enumerate(want):
        if n in FOUND: P.fetch(folder, FOUND[n][0]); src = found(folder, n); most = FOUND[n][1]
        else: bpy.ops.wm.read_factory_settings(use_empty=True); src = mine[n].result(); most = 1500
        levels = []
        for limit in (most, FAR):
            T = reduce(*few(src[0], limit), limit)[0]; T = T[np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-9]
            levels.append(P.finish(T, dress(T, src, 5), 0.75, 0.30))
        with open(f"{out}/{n}.raw", "wb") as f:
            for v, ix in levels: f.write(struct.pack("<II", len(v), len(ix)) + v.tobytes() + ix.tobytes())
        v = levels[0][0]; info[n] = {"near": len(levels[0][1]) // 3, "far": len(levels[1][1]) // 3, "looks": src[3]}
        print(f"{n:15} {info[n]['near']:5} {info[n]['far']:4}  {v[:, :3].min(0).round(2)} {v[:, :3].max(0).round(2)} {' '.join(src[3])}", flush=True)
        json.dump(info, open(f"{out}/info.{want[0]}.json", "w"))
if __name__ == "__main__": main()
