#!/usr/bin/env python3
"""Weapons and things in hands: meshes in two levels, one sheet of textures, one of icons.

    pip install bpy==5.3.1 scipy pillow            (Python 3.13)
    python3 tools/build-props.py <models> <out>
    godot --headless --path godot --script res://tests/pack_props.gd -- <out>

<models>: a folder for the Poly Haven models (CC0), one folder a model; what is missing is fetched.
Everything else is made here: outlines cut out of a plate, parts turned on a lathe, bent tubes.
Frame of every model: x forward (muzzle), y up, z to the right, metres, the origin in the fist."""
import bpy, bmesh, json, math, os, struct, subprocess, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFilter

NEAR, FAR, SIZE = 1200, 250, 2048
BIG, SMALL = 512, 256
# Poly Haven: which objects (None: all), which way is forward and up there, how long it is here, what is
# at the origin (in shares of the box), how many triangles, and what to leave out.
FOUND = {
    "pistol":    ("service_pistol", ["pistol_a", "slide_a", "hammer_a", "trigger_a"], "+x", "+z", 0.225, (0.20, 0.36), 1150),
    "crowbar":   ("crowbar_01", None, "+z", "-y", 0.78, (0.20, None), 700),
    "wrench":    ("pipe_wrench", None, "+z", "+x", 0.56, (0.20, None), 1100),
    "bat":       ("baseball_bat", None, "+z", "+x", 0.86, (0.16, 0.5), 700),
    "cutters":   ("bolt_cutters_01", None, "+z", "+x", 0.80, (0.15, 0.5), 1100),
    "hammer":    ("cross_pein_hammer", None, "+z", "+x", 0.34, (0.24, 0.45), 600),
    "megaphone": ("Megaphone_01", None, "-x", "+z", 0.37, (0.36, 0.17), 1000),
    "spray":     ("spray_paint_bottles_02", ["spray_paint_bottles_02"], "+x", "+z", 0.075, (0.5, 0.45), 500),
    "drill":     ("Drill_01", None, "-x", "+z", 0.19, (0.33, 0.50), 1000),
    "ammo":      ("ammo_box", None, "+y", "+z", 0.30, (0.5, 0.0), 700),
    "medkit":    ("medical_box", None, "+x", "-y", 0.36, (0.5, 0.0), 900),
}
AXIS = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}
# Our own materials: colour, worn colour at the edges, roughness, metal, grain, kind of pattern.
STUFF = {
    "blued":   ((27, 29, 34), (92, 95, 100), 0.40, 0.75, 0.10, "brushed"),
    "steel":   ((88, 91, 95), (150, 151, 152), 0.42, 0.80, 0.14, "brushed"),
    "polymer": ((21, 22, 24), (46, 46, 46), 0.66, 0.0, 0.10, "grain"),
    "wood":    ((82, 45, 22), (112, 70, 40), 0.55, 0.0, 0.0, "wood"),
    "olive":   ((37, 41, 27), (82, 81, 71), 0.62, 0.15, 0.22, "worn"),
    "red":     ((126, 24, 20), (108, 100, 95), 0.42, 0.10, 0.18, "worn"),
    "brass":   ((168, 126, 56), (214, 182, 112), 0.34, 0.85, 0.12, "brushed"),
    "glass":   ((46, 82, 44), (112, 148, 104), 0.12, 0.0, 0.05, "grain"),
    "cloth":   ((196, 190, 172), (214, 210, 196), 0.92, 0.0, 0.14, "weave"),
    "leather": ((206, 206, 206), (232, 232, 232), 0.58, 0.0, 0.16, "leather"),
    "white":   ((226, 223, 214), (240, 238, 232), 0.50, 0.0, 0.05, "grain"),
    "stripes": ((180, 26, 32), (238, 234, 226), 0.38, 0.0, 0.04, "stripes"),
    "navy":    ((34, 46, 68), (62, 76, 100), 0.88, 0.0, 0.14, "weave"),
    "gold":    ((214, 168, 56), (240, 208, 120), 0.36, 0.55, 0.08, "grain"),
    "screen":  ((30, 60, 74), (120, 190, 200), 0.10, 0.0, 0.0, "screen"),
    "stars":   ((30, 58, 148), (226, 186, 62), 0.52, 0.0, 0.06, "stars"),
}
WORN = 0.16           # this share of a cell, on the right, is the worn edge

# ---------- the sheet ----------
def noise(w, h, cells, rng, stretch=1):
    """Smooth noise that repeats, about -1..1."""
    out = np.zeros((h, w))
    for i in range(3):
        g = rng.standard_normal((max(2, cells * 2 ** i // stretch), cells * 2 ** i))
        out += np.asarray(Image.fromarray(g.astype("float32")).resize((w, h), Image.BICUBIC)) * 0.55 ** i
    return out / (np.abs(out).max() + 1e-9)
def cell(name, seed):
    colour, edge, rough, metal, grain, kind = STUFF[name]
    S = SMALL; rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:S, 0:S] / S
    a = np.ones((S, S, 3)) * np.array(colour); r = np.full((S, S), rough); m = np.full((S, S), float(metal)); h = np.zeros((S, S))
    fine = rng.standard_normal((S, S)); big = noise(S, S, 5, rng)
    if kind == "brushed":
        lines = np.asarray(Image.fromarray(fine.astype("float32")).resize((8, S)).resize((S, S), Image.BICUBIC))
        a *= (1 + grain * (0.5 * big + 0.5 * lines))[..., None]; r += 0.10 * big + 0.05 * lines; h = lines * 0.25
    elif kind == "grain":
        a *= (1 + grain * (0.6 * big + 0.25 * fine))[..., None]; r += 0.05 * big; h = fine * (0.35 if name == "polymer" else 0.05)
    elif kind == "wood":
        g = noise(S, S, 4, rng, 2); w = np.sin((y * 26 + g * 3.2 + 0.7 * noise(S, S, 3, rng)) * 2 * math.pi)
        a *= (1 + 0.16 * w + 0.10 * big)[..., None]; a = a + np.array([26, 14, 6]) * np.clip(g, 0, 1)[..., None]; r += 0.06 * w; h = w * 0.35
    elif kind == "worn":
        chips = np.clip((noise(S, S, 11, rng) + 0.3 * fine / 3 - 0.52) * 9, 0, 1)
        a = a * (1 + grain * big)[..., None] * (1 - chips[..., None]) + np.array(edge) * 0.8 * chips[..., None]; m += 0.6 * chips; r -= 0.1 * chips; h = -chips * 1.6
    elif kind == "weave":
        w = np.sin(x * 64 * 2 * math.pi) * np.sin(y * 64 * 2 * math.pi)
        a *= (1 + grain * (0.6 * big + 0.5 * w))[..., None]; h = w * 0.9
    elif kind == "leather":
        c = noise(S, S, 40, rng); a *= (1 + grain * (0.5 * big + 0.4 * c))[..., None]; r += 0.06 * c; h = c * 1.6
    elif kind == "stripes":
        s = ((x * 0 + y * 6 + x * 3) % 1 < 0.5)[..., None]; a = np.where(s, a, np.array(edge)) * (1 + grain * big)[..., None]
    elif kind == "screen":
        a = np.array([14, 26, 34]) + (1 - y)[..., None] * np.array([40, 90, 110]) * 0.7
        for i in range(12):
            u, v = i % 3, i // 3; inside = (abs(x / (1 - WORN) - 0.24 - 0.26 * u) < 0.085) & (abs(y - 0.22 - 0.17 * v) < 0.055)
            a[inside] = rng.integers(90, 235, 3)
    elif kind == "stars":
        img = Image.new("L", (S, S)); d = ImageDraw.Draw(img)
        for i in range(26):
            cx, cy, q = rng.uniform(6, S - 6), rng.uniform(6, S - 6), rng.uniform(5, 13)
            d.polygon([(cx + q * (1 if k % 2 == 0 else 0.42) * math.sin(k * math.pi / 5), cy - q * (1 if k % 2 == 0 else 0.42) * math.cos(k * math.pi / 5)) for k in range(10)], fill=255)
        s = np.asarray(img)[..., None] / 255; a = (a * (1 - s) + np.array(edge) * s) * (1 + grain * big)[..., None]
    # The strip for the edges: bare metal, or rubbed.
    e = int(S * (1 - WORN)); worn = np.array(edge) * (1 + 0.16 * noise(S, S, 14, rng) + 0.04 * fine)[..., None]
    a[:, e:] = worn[:, e:]; h[:, e:] *= 0.3
    if name in ("olive", "red"): m[:, e:] = 0.7
    return np.clip(a, 0, 255), bump(h), np.clip(r, 0.05, 1), np.clip(m, 0, 1)
def bump(h):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    return np.stack([-gx, gy], -1) * 0.6 / np.sqrt(1 + (gx * gx + gy * gy)[..., None] * 0.36)      # y up, as Godot has it
class Sheet:
    def __init__(self):
        self.a = np.zeros((SIZE, SIZE, 3)); self.b = np.zeros((SIZE, SIZE, 4)); self.b[..., :2] = 127.5; self.at = {}
        for i, n in enumerate(STUFF):
            x, y = i % 8 * SMALL, 3 * BIG + i // 8 * SMALL; self.at[n] = (x, y, SMALL)
            self.put(x, y, SMALL, *cell(n, i + 7))
    def put(self, x, y, s, a, n, r, m):
        self.a[y:y + s, x:x + s] = a; self.b[y:y + s, x:x + s] = np.concatenate([n * 127.5 + 127.5, r[..., None] * 255, m[..., None] * 255], -1)
    def found(self, i, name, folder, model):
        x, y = i % 4 * BIG, i // 4 * BIG; self.at["@" + name] = (x, y, BIG)
        def read(what): return np.asarray(Image.open(f"{folder}/{model}/textures/{model}_{what}_1k.jpg").convert("RGB").resize((BIG, BIG), Image.LANCZOS)).astype(float)
        arm = read("arm"); n = read("nor_gl") / 127.5 - 1
        a = read("diff") * (0.35 + 0.65 * arm[..., :1] / 255)
        if name == "pistol":       # the blue enamel of the original would not pass for a service weapon at a glance
            blue = np.clip((a[..., 2:] - a[..., :1]) / 60, 0, 1); a = a * (1 - blue) + a.mean(-1, keepdims=True) * 0.75 * blue; a *= 0.62
        if name == "ammo": a = (a * 0.45 + a.mean(-1, keepdims=True) * 0.55) * 0.9        # less orange in the rust
        self.put(x, y, BIG, a, n[..., :2], arm[..., 1] / 255, arm[..., 2] / 255)
    def uv(self, name, uv):
        x, y, s = self.at[name]
        pad = 2.0
        return np.stack([(x + pad + np.clip(uv[..., 0], 0, 1) * (s - 2 * pad)) / SIZE, (y + pad + np.clip(uv[..., 1], 0, 1) * (s - 2 * pad)) / SIZE], -1)
    def save(self, out):
        Image.fromarray(self.a.astype("uint8")).save(out + "/props.webp", quality=88, method=6)
        b = self.b.reshape(SIZE // 2, 2, SIZE // 2, 2, 4).mean((1, 3))       # by hand: Pillow would weigh the normals with the metal in the alpha
        Image.fromarray(np.clip(b, 0, 255).astype("uint8"), "RGBA").save(out + "/props_relief.webp", quality=84, alpha_quality=85, method=6, exact=True)

# ---------- meshes ----------
class Shape:
    """Parts of one thing, each with its material."""
    def __init__(self): self.parts = []
    def add(self, bm, stuff, bend=0.0):
        if bend > 0:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.55]
            r = bmesh.ops.bevel(bm, geom=sharp, offset=bend, offset_type='OFFSET', segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
            edge = set(r["faces"])
        else: edge = set()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.faces.ensure_lookup_table()
        for f in bm.faces: f.material_index = 1 if f in edge else 0
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        self.parts.append(([[l.vert.co.copy() for l in f.loops] for f in bm.faces], [f.material_index for f in bm.faces], stuff)); bm.free()
    def plate(self, points, wide, stuff, bend=0.002, z=0.0):
        """An outline in x and y, `wide` thick."""
        bm = bmesh.new(); low = [bm.verts.new((x, y, z - wide / 2)) for x, y in points]
        f = bm.faces.new(low); r = bmesh.ops.extrude_face_region(bm, geom=[f])
        bmesh.ops.translate(bm, verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0, wide))
        self.add(bm, stuff, bend); return self
    def box(self, x, y, z, sx, sy, sz, stuff, bend=0.002):
        return self.plate([(x - sx / 2, y - sy / 2), (x + sx / 2, y - sy / 2), (x + sx / 2, y + sy / 2), (x - sx / 2, y + sy / 2)], sz, stuff, bend, z)
    def lathe(self, rings, y, z, stuff, n=12, along="x", at=0.0):
        """Rings (position, radius) round the x axis, or round the y axis through (at, z)."""
        bm = bmesh.new(); last = None
        for p, r in rings:
            ring = []
            for i in range(n):
                a = (i + 0.5) * 2 * math.pi / n; c, s = r * math.cos(a), r * math.sin(a)
                ring.append(bm.verts.new((p, y + c, z + s) if along == "x" else (at + c, y + p, z + s)))
            if last: [bm.faces.new((last[i], last[(i + 1) % n], ring[(i + 1) % n], ring[i])) for i in range(n)]
            else: bm.faces.new(ring)
            last = ring
        bm.faces.new(last); self.add(bm, stuff); return self
    def tube(self, path, r, stuff, n=6):
        bm = bmesh.new(); last = None; path = [Vector(p) for p in path]
        for i, p in enumerate(path):
            d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized(); v = d.cross(u)
            ring = [bm.verts.new(p + (u * math.cos(k * 2 * math.pi / n) + v * math.sin(k * 2 * math.pi / n)) * r) for k in range(n)]
            if last: [bm.faces.new((last[k], last[(k + 1) % n], ring[(k + 1) % n], ring[k])) for k in range(n)]
            else: bm.faces.new(ring)
            last = ring
        bm.faces.new(last); self.add(bm, stuff); return self
    def mesh(self, sheet):
        """Triangles, their coordinates on the sheet."""
        T, U = [], []
        for faces, edge, stuff in self.parts:
            t = np.array([[tuple(v) for v in f] for f in faces]); lo, hi = t.reshape(-1, 3).min(0), t.reshape(-1, 3).max(0)
            n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); big = np.abs(n).argmax(1); long = int((hi - lo).argmax()); size = max(0.16, (hi - lo).max())
            for q, b, e in zip(t, big, edge):
                ax = [a for a in (0, 1, 2) if a != b]
                if long in ax and ax[1] == long: ax = ax[::-1]        # the grain runs along the part
                uv = np.stack([(q[:, ax[0]] - lo[ax[0]]) / size, 1 - (q[:, ax[1]] - lo[ax[1]]) / size], -1)
                if stuff == "screen": uv = np.stack([1 - (q[:, 0] - lo[0]) / (hi[0] - lo[0]), 1 - (q[:, 1] - lo[1]) / (hi[1] - lo[1])], -1)
                uv[:, 0] = (1 - WORN + 0.02 + uv[:, 0] * (WORN - 0.04)) if e else uv[:, 0] * (1 - WORN - 0.02)
                T.append(q); U.append(sheet.uv(stuff, uv))
        return np.array(T), np.array(U)

def fetch(folder, name):
    d = f"{folder}/{name}"
    if os.path.exists(f"{d}/{name}.gltf"): return
    os.makedirs(d, exist_ok=True)
    get = lambda url: subprocess.run(["curl", "-sSf", url], capture_output=True, check=True).stdout
    g = json.loads(get("https://api.polyhaven.com/files/" + name))["gltf"]["1k"]["gltf"]
    for url, k in [(g["url"], name + ".gltf")] + [(v["url"], k) for k, v in g["include"].items()]:
        p = os.path.normpath(f"{d}/{k}"); assert p.startswith(os.path.normpath(d) + os.sep), p
        os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "wb").write(get(url))
def loose(t):
    """Which of the pieces a triangle belongs to."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, v = np.unique(t.reshape(-1, 3).round(6), axis=0, return_inverse=True); v = v.reshape(-1, 3); n = v.max() + 1
    g = coo_matrix((np.ones(len(v) * 2), (np.r_[v[:, 0], v[:, 0]], np.r_[v[:, 1], v[:, 2]])), shape=(n, n))
    return connected_components(g, directed=False)[1][v[:, 0]]
def found(folder, name, sheet):
    model, only, forward, up, length, grip, most = FOUND[name]
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{folder}/{model}/{model}.gltf")
    T, U = [], []
    for o in bpy.data.objects:
        if o.type != 'MESH' or only and not any(o.name == q or o.name == model + "_" + q for q in only): continue
        m = o.data; m.calc_loop_triangles(); v = np.array([(o.matrix_world @ p.co)[:] for p in m.vertices]); uv = np.array([u.uv[:] for u in m.uv_layers[0].data])
        l = np.array([t.loops[:] for t in m.loop_triangles]); T.append(v[[[m.loops[i].vertex_index for i in q] for q in l]]); U.append(uv[l])
    T, U = np.concatenate(T), np.concatenate(U)
    if name == "megaphone":      # without the coiled cable and what hangs from it
        part = loose(T); keep = np.ones(len(T), bool)
        for p in np.unique(part):
            q = T[part == p].reshape(-1, 3); s = q.max(0) - q.min(0)
            if len(q) / 3 > 5000 or len(q) / 3 < 24 or np.sort(s)[1] < 0.012: keep[part == p] = False
        T, U = T[keep], U[keep]
    f, u = np.array(AXIS[forward], float), np.array(AXIS[up], float); T = T @ np.stack([f, u, np.cross(f, u)], 1)
    U = U - np.floor(U.mean(1, keepdims=True)); U[..., 1] = 1 - U[..., 1]
    lo, hi = T.reshape(-1, 3).min(0), T.reshape(-1, 3).max(0); k = length / (hi[0] - lo[0])
    at = (lo + hi) / 2; at[0] = lo[0] + grip[0] * (hi[0] - lo[0])
    if grip[1] is None:         # a rod that is bent further on: the middle of what the hand closes round
        near = T.reshape(-1, 3); near = near[abs(near[:, 0] - at[0]) < 0.12 * (hi[0] - lo[0])]; at[1] = (near[:, 1].min() + near[:, 1].max()) / 2
    else: at[1] = lo[1] + grip[1] * (hi[1] - lo[1])
    return reduce((T - at) * k, sheet.uv("@" + name, U), most)
def reduce(T, U, most):
    if len(T) <= most: return T, U
    _, first, v = np.unique(T.reshape(-1, 3).round(6), axis=0, return_index=True, return_inverse=True)
    m = bpy.data.meshes.new("r"); m.from_pydata(T.reshape(-1, 3)[first].tolist(), [], v.reshape(-1, 3).tolist())
    l = m.uv_layers.new(); l.data.foreach_set("uv", U.reshape(-1).astype("float32")); m.validate(); o = bpy.data.objects.new("r", m); bpy.context.scene.collection.objects.link(o)
    share = most / len(T)
    for i in range(6):
        o.modifiers.clear(); d = o.modifiers.new("d", 'DECIMATE'); d.ratio = share; d.use_collapse_triangulate = True
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q = e.to_mesh(); q.calc_loop_triangles(); n = len(q.loop_triangles)
        if n <= most: break
        share *= 0.97 * most / n
    p = np.array([x.co[:] for x in q.vertices]); uv = np.array([x.uv[:] for x in q.uv_layers[0].data])
    t = np.array([x.loops[:] for x in q.loop_triangles]); w = np.array([x.vertices[:] for x in q.loop_triangles])
    out = p[w], uv[t]; bpy.data.objects.remove(o); return out
def finish(T, U, turn=0.75, reach=0.12):
    """Corners with normals (soft where the surface bends less than `turn`), welded; the shade in the corners."""
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(n, axis=1); ok = area > 1e-10; T, U, n, area = T[ok], U[ok], n[ok], area[ok]
    unit = n / area[:, None]; key = {}
    for i, t in enumerate(T):
        for c in t: key.setdefault(tuple(c.round(5)), []).append(i)
    N = np.zeros_like(T)
    for i, t in enumerate(T):
        for j, c in enumerate(t):
            near = key[tuple(c.round(5))]; s = sum((n[k] for k in near if unit[k] @ unit[i] > math.cos(turn)), np.zeros(3)); N[i, j] = s / (np.linalg.norm(s) + 1e-12)
    tree = BVHTree.FromPolygons([tuple(p) for p in T.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(T))])
    rays = np.random.default_rng(3).standard_normal((40, 3)); rays /= np.linalg.norm(rays, axis=1)[:, None]; seen = {}; A = np.zeros(T.shape[:2])
    for i, t in enumerate(T):
        for j, c in enumerate(t):
            k = (tuple(c.round(5)), tuple(N[i, j].round(2)))
            if k not in seen:
                p = Vector(c * 0.985 + T[i].mean(0) * 0.015 + N[i, j] * 0.002); free = sum_ = 0.0
                for r in rays:
                    r = r if r @ N[i, j] > 0 else -r; w = r @ N[i, j]; sum_ += w; free += w * (tree.ray_cast(p, Vector(r), reach)[0] is None)
                seen[k] = free / sum_
            A[i, j] = seen[k]
    raw = np.concatenate([T, N, U, A[..., None]], -1); raw = raw.reshape(-1, raw.shape[-1]).astype("<f4"); _, first, ix = np.unique(raw.round(5), axis=0, return_index=True, return_inverse=True)
    return raw[first], ix.reshape(-1).astype("<u4")

# ---------- our own ----------
def own():
    O = {}
    grip = [(-0.030, 0.012), (-0.052, -0.095), (-0.012, -0.102), (0.020, -0.004), (0.024, 0.012)]
    guard = [(0.020, 0.008, 0), (0.030, -0.028, 0), (0.060, -0.030, 0), (0.074, 0.008, 0)]
    s = O["smg"] = Shape()
    s.plate([(-0.075, 0.012), (0.205, 0.012), (0.225, 0.030), (0.225, 0.066), (-0.060, 0.070), (-0.075, 0.056)], 0.038, "blued", 0.004)
    s.plate(grip, 0.030, "polymer", 0.006).tube(guard, 0.0035, "blued", 5).plate([(0.040, 0.012), (0.036, -0.016), (0.043, -0.016), (0.050, 0.012)], 0.006, "steel", 0)
    s.plate([(0.092, 0.014), (0.084, -0.165), (0.120, -0.172), (0.132, 0.014)], 0.024, "blued", 0.003).plate([(0.086, 0.014), (0.084, -0.040), (0.128, -0.042), (0.138, 0.014)], 0.034, "polymer", 0.004)
    s.lathe([(0.220, 0.017), (0.290, 0.017), (0.292, 0.011), (0.345, 0.011), (0.347, 0.014), (0.375, 0.014)], 0.044, 0, "blued", 10).lathe([(0.374, 0.007), (0.378, 0.006)], 0.044, 0, "polymer", 8)
    s.box(0.020, 0.077, 0, 0.200, 0.010, 0.016, "steel", 0.002).box(0.205, 0.080, 0, 0.012, 0.024, 0.008, "blued", 0.002).box(-0.050, 0.082, 0, 0.018, 0.018, 0.026, "blued", 0.002)
    s.box(0.080, 0.050, 0.022, 0.060, 0.016, 0.004, "steel", 0.001).tube([(0.120, 0.052, -0.018), (0.120, 0.052, -0.040)], 0.005, "steel", 6)
    for z in (-0.021, 0.021): s.tube([(-0.060, 0.048, z), (-0.235, 0.040, z), (-0.250, 0.0, z)], 0.0045, "steel", 5)
    s.box(-0.252, -0.018, 0, 0.012, 0.100, 0.050, "polymer", 0.004)

    s = O["rifle"] = Shape()
    s.plate([(-0.095, 0.012), (0.175, 0.008), (0.185, 0.024), (0.185, 0.062), (0.060, 0.074), (-0.095, 0.066)], 0.036, "olive", 0.004)
    s.plate(grip, 0.032, "polymer", 0.006).tube(guard, 0.0035, "blued", 5).plate([(0.040, 0.012), (0.036, -0.016), (0.043, -0.016), (0.050, 0.012)], 0.006, "steel", 0)
    s.plate([(0.098, 0.012), (0.106, -0.070), (0.128, -0.148), (0.170, -0.134), (0.152, -0.066), (0.150, 0.012)], 0.024, "blued", 0.003)
    s.plate([(0.180, 0.016), (0.400, 0.022), (0.408, 0.034), (0.408, 0.058), (0.180, 0.066)], 0.044, "olive", 0.007)
    for x in (0.225, 0.275, 0.325, 0.375): s.box(x, 0.044, 0, 0.026, 0.012, 0.046, "polymer", 0)
    s.lathe([(0.400, 0.010), (0.585, 0.009), (0.587, 0.0135), (0.650, 0.0125)], 0.042, 0, "blued", 9).lathe([(0.649, 0.007), (0.652, 0.006)], 0.042, 0, "polymer", 8)
    s.plate([(0.440, 0.046), (0.452, 0.098), (0.462, 0.098), (0.476, 0.046)], 0.012, "blued", 0.002).box(0.458, 0.042, 0, 0.040, 0.030, 0.026, "blued", 0.003)
    s.box(0.080, 0.078, 0, 0.230, 0.010, 0.020, "blued", 0.002).plate([(-0.060, 0.080), (-0.052, 0.106), (-0.020, 0.106), (-0.012, 0.080)], 0.020, "blued", 0.003)
    s.lathe([(-0.200, 0.0145), (-0.090, 0.0145)], 0.044, 0, "blued", 8)
    s.plate([(-0.330, -0.052), (-0.312, -0.058), (-0.200, 0.012), (-0.150, 0.022), (-0.150, 0.062), (-0.315, 0.066), (-0.330, 0.060)], 0.034, "olive", 0.006).box(-0.334, 0.003, 0, 0.014, 0.116, 0.036, "polymer", 0.004)
    s.box(0.060, 0.050, 0.020, 0.070, 0.018, 0.004, "steel", 0.001)

    s = O["shotgun"] = Shape()
    s.plate([(-0.070, 0.004), (0.130, 0.004), (0.140, 0.014), (0.140, 0.060), (-0.050, 0.064), (-0.080, 0.044)], 0.036, "blued", 0.005)
    s.lathe([(0.135, 0.0125), (0.690, 0.0115)], 0.046, 0, "blued", 10).lathe([(0.689, 0.0085), (0.692, 0.0080)], 0.046, 0, "polymer", 8)
    s.lathe([(0.135, 0.0120), (0.560, 0.0120), (0.562, 0.0145), (0.590, 0.0130)], 0.018, 0, "blued", 10).box(0.572, 0.034, 0, 0.018, 0.040, 0.014, "blued", 0.002)
    fore = [(0.235, 0.019)]
    for i in range(7): fore += [(0.245 + i * 0.024, 0.0245), (0.257 + i * 0.024, 0.0245), (0.259 + i * 0.024, 0.0215), (0.267 + i * 0.024, 0.0215)]
    s.lathe(fore + [(0.418, 0.019)], 0.016, 0, "wood", 10)
    s.tube(guard, 0.0035, "blued", 5).plate([(0.040, 0.012), (0.036, -0.016), (0.043, -0.016), (0.050, 0.012)], 0.006, "steel", 0)
    s.plate([(-0.350, -0.105), (-0.200, -0.052), (-0.085, -0.040), (-0.030, -0.036), (0.004, -0.010), (0.004, 0.012), (-0.060, 0.046), (-0.110, 0.030), (-0.200, 0.024), (-0.345, 0.018)], 0.036, "wood", 0.009).box(-0.354, -0.044, 0, 0.016, 0.124, 0.037, "polymer", 0.004)
    s.box(0.055, 0.044, 0.019, 0.070, 0.018, 0.003, "steel", 0.001).lathe([(0.0, 0.004), (0.006, 0.003)], 0.058, 0, "brass", 6, "y", 0.682)

    s = O["rocket"] = Shape()
    s.lathe([(-0.420, 0.070), (-0.405, 0.070), (-0.330, 0.046), (0.560, 0.046), (0.562, 0.052), (0.600, 0.052), (0.602, 0.040)], 0.105, 0, "olive", 14)
    s.lathe([(-0.421, 0.062), (-0.424, 0.060)], 0.105, 0, "polymer", 12).lathe([(-0.200, 0.0505), (0.020, 0.0505)], 0.105, 0, "wood", 14)
    s.lathe([(0.600, 0.030), (0.640, 0.034), (0.700, 0.058), (0.760, 0.055), (0.880, 0.018), (0.905, 0.012), (0.915, 0.004)], 0.105, 0, "red", 12).lathe([(0.690, 0.0592), (0.704, 0.0592)], 0.105, 0, "gold", 12)
    s.plate([(-0.030, 0.062), (-0.046, -0.080), (-0.006, -0.086), (0.022, 0.010), (0.080, 0.022), (0.080, 0.062)], 0.030, "polymer", 0.006).tube([(0.018, 0.0, 0), (0.034, -0.026, 0), (0.066, -0.018, 0), (0.072, 0.030, 0)], 0.0035, "blued", 5)
    s.plate([(0.240, 0.062), (0.226, -0.040), (0.264, -0.044), (0.290, 0.062)], 0.030, "polymer", 0.006)
    s.box(0.060, 0.176, 0.020, 0.140, 0.040, 0.030, "blued", 0.005).lathe([(0.128, 0.013), (0.150, 0.015)], 0.178, 0.020, "glass", 10).box(0.060, 0.152, 0.016, 0.040, 0.018, 0.014, "blued", 0.002)
    s.box(0.300, 0.168, 0, 0.008, 0.050, 0.020, "blued", 0.002)

    s = O["flame"] = Shape()
    s.lathe([(0.060, 0.016), (0.560, 0.016), (0.562, 0.024), (0.600, 0.024), (0.602, 0.032), (0.700, 0.038), (0.702, 0.030)], 0.040, 0, "steel", 10).lathe([(0.703, 0.024), (0.706, 0.022)], 0.040, 0, "polymer", 10)
    s.lathe([(-0.180, 0.030), (-0.165, 0.055), (0.115, 0.055), (0.130, 0.030)], -0.055, 0.075, "red", 12).lathe([(-0.180, 0.030), (-0.165, 0.055), (0.115, 0.055), (0.130, 0.030)], -0.055, -0.075, "red", 12)
    s.lathe([(0.030, 0.0565), (0.044, 0.0565)], -0.055, 0.075, "blued", 12).lathe([(0.030, 0.0565), (0.044, 0.0565)], -0.055, -0.075, "blued", 12)
    s.plate([(-0.180, 0.020), (0.120, 0.020), (0.120, 0.058), (-0.060, 0.062), (-0.180, 0.046)], 0.040, "blued", 0.005).plate(grip, 0.030, "polymer", 0.006).tube(guard, 0.0035, "blued", 5)
    s.plate([(0.300, 0.028), (0.292, -0.070), (0.328, -0.072), (0.340, 0.028)], 0.030, "polymer", 0.006)
    s.tube([(0.130, -0.055, 0.075), (0.200, -0.050, 0.070), (0.250, 0.0, 0.045), (0.300, 0.035, 0.018)], 0.008, "brass", 6).tube([(0.130, -0.055, -0.075), (0.190, -0.050, -0.066), (0.230, 0.0, -0.042), (0.270, 0.035, -0.018)], 0.008, "brass", 6)
    s.tube([(0.400, 0.014, 0.0), (0.620, 0.006, 0.0), (0.720, 0.012, 0.0)], 0.005, "brass", 5).box(0.000, 0.074, 0, 0.060, 0.026, 0.030, "brass", 0.004)

    s = O["gift"] = Shape()
    s.lathe([(-0.150, 0.060), (-0.130, 0.095), (0.640, 0.100), (0.660, 0.100)], 0.060, 0, "stripes", 16).lathe([(0.655, 0.122), (0.690, 0.128), (0.730, 0.122), (0.731, 0.098)], 0.060, 0, "gold", 16)
    s.lathe([(0.732, 0.096), (0.735, 0.094)], 0.060, 0, "polymer", 14)
    for x in (0.02, 0.34): s.lathe([(x, 0.104), (x + 0.045, 0.104)], 0.060, 0, "gold", 16)
    s.plate([(-0.030, -0.030), (-0.050, -0.110), (-0.010, -0.116), (0.024, -0.030)], 0.032, "wood", 0.006).plate([(0.255, -0.036), (0.245, -0.100), (0.285, -0.104), (0.300, -0.036)], 0.032, "wood", 0.006)
    s.tube([(0.024, -0.030, 0), (0.034, -0.066, 0), (0.064, -0.066, 0), (0.074, -0.030, 0)], 0.004, "gold", 5)
    for a in (-1, 1): s.tube([(0.040, 0.165, 0), (0.055, 0.215, 0.045 * a), (0.040, 0.225, 0.080 * a), (0.025, 0.190, 0.075 * a), (0.040, 0.165, 0)], 0.009, "red", 6)
    s.lathe([(0.0, 0.026), (0.030, 0.026)], 0.160, 0, "red", 10, "y", 0.04)

    s = O["firework"] = Shape()
    s.lathe([(-0.180, 0.050), (-0.175, 0.062), (0.560, 0.062)], 0.060, 0, "stars", 14).lathe([(-0.200, 0.066), (-0.150, 0.066)], 0.060, 0, "gold", 14).lathe([(0.540, 0.068), (0.600, 0.068), (0.601, 0.052)], 0.060, 0, "gold", 14)
    s.lathe([(0.602, 0.050), (0.604, 0.048)], 0.060, 0, "polymer", 12).lathe([(0.560, 0.028), (0.700, 0.028), (0.702, 0.040), (0.790, 0.004)], 0.060, 0, "red", 12)
    s.plate([(-0.030, 0.004), (-0.050, -0.090), (-0.010, -0.096), (0.024, 0.004)], 0.030, "wood", 0.006).plate([(0.255, 0.004), (0.245, -0.070), (0.285, -0.074), (0.300, 0.004)], 0.030, "wood", 0.006)
    s.tube([(-0.198, 0.060, 0), (-0.240, 0.075, 0.01), (-0.270, 0.050, 0.0), (-0.300, 0.062, -0.01)], 0.004, "cloth", 5)

    for i, (paper, ribbon) in enumerate((("stripes", "gold"), ("olive", "white"), ("stars", "red"))):
        s = O["present%d" % i] = Shape(); s.box(0, 0, 0, 0.29, 0.29, 0.29, paper, 0.006).box(0, 0, 0, 0.297, 0.297, 0.055, ribbon, 0.002).box(0, 0, 0, 0.055, 0.297, 0.297, ribbon, 0.002).box(0, 0.10, 0, 0.302, 0.012, 0.302, paper, 0.003)
        for a in (-1, 1): s.tube([(0, 0.150, 0), (0.02, 0.200, 0.045 * a), (0.0, 0.210, 0.085 * a), (-0.02, 0.175, 0.080 * a), (0, 0.150, 0)], 0.011, ribbon, 6)
        s.lathe([(0.0, 0.026), (0.036, 0.022)], 0.146, 0, ribbon, 8, "y")

    s = O["molotov"] = Shape()
    s.lathe([(-0.110, 0.034), (-0.104, 0.038), (0.030, 0.038), (0.060, 0.028), (0.085, 0.015), (0.140, 0.0135), (0.142, 0.0165), (0.154, 0.0165)], 0, 0, "glass", 14, "y").lathe([(-0.070, 0.0388), (0.012, 0.0388)], 0, 0, "white", 14, "y")
    s.lathe([(0.150, 0.012), (0.176, 0.019), (0.200, 0.012), (0.220, 0.016), (0.226, 0.004)], 0, 0, "cloth", 9, "y").tube([(0.012, 0.165, 0), (0.032, 0.150, 0.004), (0.036, 0.095, 0.008), (0.030, 0.060, 0.006)], 0.008, "cloth", 6)
    s = O["bottle"] = Shape()
    s.lathe([(-0.110, 0.028), (-0.104, 0.031), (0.020, 0.031), (0.050, 0.022), (0.075, 0.0135), (0.128, 0.0120), (0.130, 0.0140), (0.142, 0.0140)], 0, 0, "glass", 14, "y").lathe([(-0.066, 0.0317), (0.006, 0.0317)], 0, 0, "white", 14, "y").lathe([(-0.040, 0.0321), (-0.020, 0.0321)], 0, 0, "red", 14, "y")
    s = O["grenade"] = Shape()
    rings = [(-0.052, 0.012)]
    for i in range(6):
        y = -0.046 + i * 0.0155; r = 0.034 * math.sqrt(max(0.1, 1 - ((y + 0.006) / 0.058) ** 2)); rings += [(y, r - 0.003), (y + 0.002, r), (y + 0.0125, r), (y + 0.0145, r - 0.003)]
    s.lathe(rings + [(0.050, 0.014)], 0, 0, "olive", 12, "y").lathe([(0.046, 0.013), (0.070, 0.013), (0.072, 0.009), (0.080, 0.009)], 0, 0, "steel", 8, "y")
    s.tube([(0.004, 0.080, 0), (0.026, 0.078, 0), (0.038, 0.050, 0), (0.040, -0.020, 0)], 0.0045, "steel", 4).tube([(-0.010, 0.066, 0)] + [(-0.026 - 0.014 * math.cos(a * math.pi / 4), 0.058 + 0.014 * math.sin(a * math.pi / 4), 0) for a in range(9)], 0.0018, "steel", 4)

    s = O["vest"] = Shape()
    front = [(-0.180, -0.200), (0.180, -0.200), (0.190, -0.020), (0.150, 0.060), (0.135, 0.200), (0.075, 0.205), (0.055, 0.120), (0.0, 0.090), (-0.055, 0.120), (-0.075, 0.205), (-0.135, 0.200), (-0.150, 0.060), (-0.190, -0.020)]
    s.plate(front, 0.040, "navy", 0.010, 0.060).plate([(x, y if abs(y - 0.105) > 0.02 else 0.165) for x, y in front], 0.040, "navy", 0.010, -0.060)
    for x in (-0.105, 0.105): s.box(x, 0.200, 0, 0.056, 0.016, 0.150, "navy", 0.004)
    for x in (-0.185, 0.185): s.box(x, -0.100, 0, 0.014, 0.130, 0.120, "polymer", 0.003)
    for x in (-0.110, 0.0, 0.110): s.box(x, -0.120, 0.088, 0.085, 0.100, 0.026, "navy", 0.007).box(x, -0.078, 0.102, 0.088, 0.030, 0.006, "polymer", 0.002)
    s.box(0, 0.045, 0.083, 0.200, 0.040, 0.006, "white", 0.001)

    s = O["nozzle"] = Shape()     # of the fire brigade, the hose going down behind it
    s.lathe([(-0.060, 0.030), (0.000, 0.030), (0.020, 0.024), (0.150, 0.024), (0.152, 0.036), (0.230, 0.040), (0.232, 0.034)], 0.040, 0, "red", 12).lathe([(0.170, 0.0405), (0.205, 0.0420)], 0.040, 0, "polymer", 12).lathe([(-0.100, 0.034), (-0.058, 0.034)], 0.040, 0, "steel", 10)
    s.plate(grip, 0.030, "polymer", 0.006).tube([(-0.020, 0.075, -0.030), (0.020, 0.100, -0.030), (0.020, 0.100, 0.030), (-0.020, 0.075, 0.030)], 0.006, "steel", 5)
    s.tube([(-0.090, 0.040, 0), (-0.200, 0.030, 0.010), (-0.300, -0.060, 0.030), (-0.340, -0.260, 0.050), (-0.360, -0.600, 0.060), (-0.420, -0.980, 0.060)], 0.026, "cloth", 8)

    s = O["binocular"] = Shape()
    for z in (-0.036, 0.036):
        s.lathe([(-0.070, 0.017), (-0.062, 0.020), (-0.036, 0.020), (-0.034, 0.0165), (-0.022, 0.0165)], 0, z * 0.9, "polymer", 12).lathe([(-0.071, 0.012), (-0.0705, 0.011)], 0, z * 0.9, "glass", 10)
        s.lathe([(-0.024, 0.026), (0.030, 0.027), (0.062, 0.030), (0.064, 0.033), (0.092, 0.033), (0.093, 0.028), (0.088, 0.027)], 0, z, "polymer", 14).lathe([(0.0885, 0.0265), (0.089, 0.026)], 0, z, "screen", 12)
        s.lathe([(0.066, 0.0336), (0.070, 0.0336)], 0, z, "brass", 14)
    s.box(-0.014, 0.012, 0, 0.012, 0.012, 0.060, "blued", 0.002).box(0.028, 0.012, 0, 0.012, 0.012, 0.060, "blued", 0.002).lathe([(-0.030, 0.009), (-0.010, 0.009), (-0.009, 0.006), (0.036, 0.006)], 0.014, 0, "steel", 8)

    s = O["phone"] = Shape(); s.box(0, 0, 0, 0.072, 0.150, 0.0075, "polymer", 0.0022).box(0, 0, 0.0042, 0.066, 0.143, 0.0006, "screen", 0).box(0.018, 0.050, -0.005, 0.026, 0.034, 0.003, "blued", 0.001)
    s = O["cup"] = Shape(); s.lathe([(-0.052, 0.028), (0.046, 0.040)], 0, 0, "white", 14, "y").lathe([(-0.018, 0.0335), (0.020, 0.0382)], 0, 0, "wood", 14, "y").lathe([(0.045, 0.0425), (0.053, 0.0425), (0.056, 0.038), (0.064, 0.037), (0.065, 0.030)], 0, 0, "polymer", 14, "y")
    s = O["bag"] = Shape()       # a handbag, its straps up to the fist; light, so that it can be tinted
    s.plate([(-0.150, -0.330), (0.150, -0.330), (0.158, -0.300), (0.125, -0.115), (0.105, -0.100), (-0.105, -0.100), (-0.125, -0.115), (-0.158, -0.300)], 0.095, "leather", 0.016)
    s.plate([(-0.118, -0.215), (0.118, -0.215), (0.112, -0.100), (-0.112, -0.100)], 0.104, "leather", 0.006).box(0, -0.205, 0.054, 0.034, 0.026, 0.006, "brass", 0.002)
    for z in (-0.034, 0.034): s.tube([(-0.090, -0.150, z * 1.45), (-0.082, -0.085, z), (-0.050, -0.020, z * 0.5), (0, 0.004, z * 0.35), (0.050, -0.020, z * 0.5), (0.082, -0.085, z), (0.090, -0.150, z * 1.45)], 0.006, "leather", 5)
    s = O["umbrella"] = Shape()  # eight panels between ribs; light, so that it can be tinted. The handle at the origin
    bm = bmesh.new(); top = bm.verts.new((0, 0.80, 0)); rows = []
    for r, y in ((0.20, 0.775), (0.38, 0.705), (0.54, 0.590)):
        rows.append([bm.verts.new((q * math.cos(i * math.pi / 8), h, q * math.sin(i * math.pi / 8))) for i in range(16) for q, h in [(r if i % 2 == 0 else r * 0.93, y if i % 2 == 0 else y - 0.012 + (0.030 if r > 0.5 else 0))]])
    for i in range(16):
        bm.faces.new((top, rows[0][(i + 1) % 16], rows[0][i]))
        for a, b in zip(rows, rows[1:]): bm.faces.new((a[i], a[(i + 1) % 16], b[(i + 1) % 16], b[i]))
    inner = bmesh.ops.duplicate(bm, geom=bm.faces[:]); lower = [f for f in inner["geom"] if isinstance(f, bmesh.types.BMFace)]
    bmesh.ops.translate(bm, verts=list({v for f in lower for v in f.verts}), vec=(0, -0.004, 0))
    bm.faces.ensure_lookup_table(); low = set(lower)
    for f in bm.faces:
        f.normal_update()
        if (f.normal.y < 0) != (f in low): f.normal_flip()
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); s.parts.append(([[l.vert.co.copy() for l in f.loops] for f in bm.faces], [0] * len(bm.faces), "cloth")); bm.free()
    s.lathe([(-0.02, 0.006), (0.800, 0.006), (0.850, 0.003)], 0, 0, "steel", 6, "y").tube([(0, 0.055, 0), (0, -0.060, 0), (0.008, -0.085, 0), (0.028, -0.094, 0), (0.046, -0.080, 0), (0.050, -0.058, 0)], 0.012, "wood", 8)
    for i in range(8): a = i * math.pi / 4; s.tube([(0.006 * math.cos(a), 0.520, 0.006 * math.sin(a)), (0.30 * math.cos(a), 0.735, 0.30 * math.sin(a))], 0.0022, "steel", 3)
    return O

# ---------- what the menus show ----------
def picture(T, N, U, a, W, H, over=4):
    """From the left side, the muzzle to the left, white where the light falls."""
    w, h = W * over, H * over; p = np.stack([-T[..., 0], -T[..., 1]], -1); lo, hi = p.reshape(-1, 2).min(0), p.reshape(-1, 2).max(0)
    k = min((w - 8) / (hi[0] - lo[0]), (h - 8) / (hi[1] - lo[1])); p = (p - (lo + hi) / 2) * k + [w / 2, h / 2]
    z = np.full((h, w), -1e9); g = np.zeros((h, w)); tex = a.mean(-1) / 255
    for t, q, n, uv in zip(T, p, N, U):
        x0, y0 = np.floor(q.min(0)).astype(int); x1, y1 = np.ceil(q.max(0)).astype(int); X, Y = np.meshgrid(np.arange(max(x0, 0), min(x1, w - 1) + 1), np.arange(max(y0, 0), min(y1, h - 1) + 1))
        d = (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])
        if abs(d) < 1e-9: continue
        b = ((X - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (Y - q[0, 1])) / d; c = ((q[1, 0] - q[0, 0]) * (Y - q[0, 1]) - (X - q[0, 0]) * (q[1, 1] - q[0, 1])) / d
        ok = (b >= -0.02) & (c >= -0.02) & (b + c <= 1.02); X, Y, b, c = X[ok], Y[ok], b[ok], c[ok]
        depth = -(t[0, 2] + b * (t[1, 2] - t[0, 2]) + c * (t[2, 2] - t[0, 2])); m = depth > z[Y, X]; X, Y, b, c = X[m], Y[m], b[m], c[m]; z[Y, X] = depth[m]
        nn = n[0] + b[:, None] * (n[1] - n[0]) + c[:, None] * (n[2] - n[0]); tt = uv[0] + b[:, None] * (uv[1] - uv[0]) + c[:, None] * (uv[2] - uv[0])
        g[Y, X] = 0.40 + 0.30 * np.clip(nn[:, 1], 0, 1) + 0.12 * np.clip(-nn[:, 2], 0, 1) + 0.5 * tex[np.clip((tt[:, 1] * SIZE).astype(int), 0, SIZE - 1), np.clip((tt[:, 0] * SIZE).astype(int), 0, SIZE - 1)]
    solid = z > -1e8; s = [solid.reshape(H, over, W, over).mean((1, 3)), np.clip(g, 0, 1).reshape(H, over, W, over).sum((1, 3)) / np.maximum(1, solid.reshape(H, over, W, over).sum((1, 3)))]
    return np.stack([s[1] * 255, s[0] * 255], -1).astype("uint8")

def main():
    folder, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); sheet = Sheet(); shapes = {}
    for i, n in enumerate(FOUND): fetch(folder, FOUND[n][0]); sheet.found(i, n, folder, FOUND[n][0]); shapes[n] = found(folder, n, sheet)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, s in own().items(): shapes[n] = s.mesh(sheet)
    info = {}; W, H = 192, 64; icons = np.zeros((H * 8, W * 4, 2), "uint8")
    for i, (n, (T, U)) in enumerate(shapes.items()):
        near = finish(*reduce(T, U, NEAR)); far = finish(*reduce(T, U, FAR)); info[n] = {"near": len(near[1]) // 3, "far": len(far[1]) // 3, "icon": i}
        with open(f"{out}/{n}.raw", "wb") as f:
            for v, ix in (near, far): f.write(struct.pack("<II", len(v), len(ix)) + v.tobytes() + ix.tobytes())
        v = near[0][near[1]].reshape(-1, 3, 9); icons[i // 4 * H:i // 4 * H + H, i % 4 * W:i % 4 * W + W] = picture(v[..., :3], v[..., 3:6], v[..., 6:8], sheet.a, W, H)
        lo, hi = v[..., :3].reshape(-1, 3).min(0), v[..., :3].reshape(-1, 3).max(0); print(f"{n:10} {info[n]['near']:5} {info[n]['far']:4}  {lo.round(3)} {hi.round(3)}")
    g = icons[..., :1]; Image.fromarray(np.concatenate([g, g, g, icons[..., 1:]], -1), "RGBA").save(out + "/props_icons.png"); sheet.save(out); json.dump(info, open(out + "/info.json", "w"))
if __name__ == "__main__": main()
