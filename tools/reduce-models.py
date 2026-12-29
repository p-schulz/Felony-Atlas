"""Fewer triangles for people, hair, hats, clothes and vehicles, by Blender (pip install bpy, 5.0).

    python3 tools/build-people.py people-raw          # what this starts from
    python3 tools/reduce-models.py people-raw
    godot --headless --path godot --script res://tests/pack_people.gd -- $PWD/people-raw
    godot --headless --path godot --script res://tests/pack_lods.gd -- $PWD/people-raw

Writes the meshes for close by back into the folder, with what nobody can see taken out, and next to them
<name>@1 to @3 for the distance; vehicles as v-<name>@1 to @3, from tools/build-models.py. Blender takes edges out of
the welded shape. Normals, texture coordinates and bones then come from the nearest place on the original.
Run it on the folder once only: it would thin out what it has thinned out.
"""
import importlib.util, json, struct, sys
from pathlib import Path
import bpy, numpy as np
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parent.parent
# name -> [share of the triangles close by, at level 1, 2, 3]
HEAD = [.25, .08, .025, .008]                                   # hair, hats, collars: fields meshed far too finely
SHARE = {"body": [.5], "body_mid": [.55], "body_far": [1, .36, .11], "skirt": [1, .5, .25, .12], "coat": [1, .5, .25, .12], "moustache": [.5, .2, .05, .02],
         "glasses": [1, .25, .06, .04], "phones": [1, .25, .1, .03], "hood": [.6, .2, .06, .03], "backpack": [.4, .15, .06, .03], "helmet": [.3, .08, .03, .015]}
CAR = [None, .4, .18, .08]                                      # the tank
POOL = {"body_far": "person_far"}                               # what TrafficView calls it


def decimate(P, T, share, keep=None):
    """Points and triangles of the welded shape, with `share` of its triangles. keep: 0 to 1 per point, 1 stays as long as possible."""
    U, at = np.unique(np.round(P, 6), axis=0, return_inverse=True); at = at.reshape(-1); F = at[T]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    me = bpy.data.meshes.new("m"); me.from_pydata(U.tolist(), [], F.tolist()); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = share
    if keep is not None:
        k = np.zeros(len(U)); np.maximum.at(k, at, keep); g = o.vertex_groups.new(name="w")
        for v in np.unique(k): g.add(np.flatnonzero(k == v).tolist(), float(1 - v), "REPLACE")      # 1: may go
        m.vertex_group = "w"; m.vertex_group_factor = 2.0
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); r = e.to_mesh(); r.calc_loop_triangles()
    V = np.empty(len(r.vertices) * 3); r.vertices.foreach_get("co", V); G = np.empty(len(r.loop_triangles) * 3, int); r.loop_triangles.foreach_get("vertices", G)
    e.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    return V.reshape(-1, 3), G.reshape(-1, 3)


class Source:
    """The original, asked for what is at a place."""
    def __init__(s, P, T): s.P, s.T = P, T; s.tree = BVHTree.FromPolygons(P.tolist(), T.tolist()); s.F = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); s.F /= np.maximum(np.linalg.norm(s.F, axis=1), 1e-12)[:, None]
    def near(s, p, facing=None):
        """Triangle and weights of its corners; the nearest that faces the same way, if there is one."""
        q, _, t, d = s.tree.find_nearest(p)
        if facing is not None and s.F[t] @ facing < .5:
            hits = [h for h in s.tree.find_nearest_range(p, d + .06) if s.F[h[2]] @ facing > .5]
            if hits: q, _, t, d = min(hits, key=lambda h: h[3])
        a, b, c = s.P[s.T[t]]; u, v, w = b - a, c - a, np.array(q) - a
        uu, uv, vv, wu, wv = u @ u, u @ v, v @ v, w @ u, w @ v; D = uu * vv - uv * uv
        if abs(D) < 1e-18: return t, np.array([1., 0, 0])
        y, z = (vv * wu - uv * wv) / D, (uu * wv - uv * wu) / D
        k = np.clip([1 - y - z, y, z], 0, 1); return t, k / k.sum()


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=1), 1e-9)[:, None]


# ---------- people ----------
def read(f):
    b = f.read_bytes(); n, m = struct.unpack("<II", b[:8]); at = 8; out = []
    for w in (3, 3, 4, 2, 2, 2): out.append(np.frombuffer(b, "<f4", n * w, at).reshape(n, w).astype(float)); at += n * w * 4
    return out + [np.frombuffer(b, "<i4", m, at).reshape(-1, 3)]
def write(f, P, N, *rest):
    *c, T = rest
    with open(f, "wb") as o: o.write(struct.pack("<II", len(P), T.size)); [o.write(np.asarray(x, "<f4").tobytes()) for x in (P, N, *c)]; o.write(T.astype("<i4").tobytes())
def person(q, share):
    P, N, bones, weights, look, bumps, T = q
    # Where one garment ends and the next begins, or skin does: that line stays where it is.
    k = bones[:, 3]; edge = np.zeros(len(P))
    if np.ptp(k) > 0:
        E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); b = k[E[:, 0]] != k[E[:, 1]]; edge[E[b].ravel()] = .85
    V, G = decimate(P, T, share, edge if edge.any() else None); s = Source(P, T); n = len(V)
    N2, B, W, L = np.zeros((n, 3)), np.zeros((n, 4)), np.zeros((n, 2)), np.zeros((n, 2))
    F = np.zeros((n, 3)); w = np.cross(V[G[:, 1]] - V[G[:, 0]], V[G[:, 2]] - V[G[:, 0]])
    for i in range(3): np.add.at(F, G[:, i], w)
    F = unit(F)
    for i, p in enumerate(V):
        t, u = s.near(p, F[i]); c = T[t]; N2[i] = u @ N[c]; L[i] = u @ look[c]
        j = c[np.argmax(u)]; B[i], W[i] = bones[j], weights[j]                    # numbers of bones: nothing in between
    return V, unit(N2), B, W, L, np.zeros((n, 2)), G      # bumps: body_hero alone has them


# ---------- vehicles ----------
def glb(f):
    b = f.read_bytes(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        assert v.get("byteStride", w * np.dtype(t).itemsize) == w * np.dtype(t).itemsize
        return np.frombuffer(data, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    for q in j["nodes"]:
        if "mesh" not in q: continue
        p = j["meshes"][q["mesh"]]["primitives"][0]; a = p["attributes"]
        yield q["name"], get(a["POSITION"]).astype(float), get(a["NORMAL"]).astype(float), get(a["TEXCOORD_0"]).astype(float), get(a["TEXCOORD_1"]).astype(float), get(p["indices"]).reshape(-1, 3).astype(int)
def patches(P, uv, T):
    """Which patch of the sheet each triangle lies on: those that share edges there."""
    _, at = np.unique(np.round(np.hstack([P, uv]), 5), axis=0, return_inverse=True); F = at.reshape(-1)[T]; to = np.arange(F.max() + 1)
    while True:
        low = to[F].min(1); new = to.copy()
        for i in range(3): np.minimum.at(new, F[:, i], low)
        new = new[new]
        if (new == to).all(): return to[F[:, 0]]
        to = new
def vehicle(P, N, uv, uv2, T, share):
    # Where the sheet has a seam, points stay as long as possible, or the paint would smear.
    _, at = np.unique(np.round(P, 6), axis=0, return_inverse=True); at = at.reshape(-1); low, high = np.full((at.max() + 1, 2), 9e9), np.full((at.max() + 1, 2), -9e9)
    np.minimum.at(low, at, uv); np.maximum.at(high, at, uv); seam = ((high - low).max(1) > 1e-3)[at]
    V, G = decimate(P, T, share, seam * .8); s = Source(P, T); rows, idx = {}, []
    patch = patches(P, uv, T); own = {k: Source(P, T[patch == k]) for k in np.unique(patch)}
    w = unit(np.cross(V[G[:, 1]] - V[G[:, 0]], V[G[:, 2]] - V[G[:, 0]]))
    for t, f in enumerate(G):
        mid = V[f].mean(0); home = s.near(mid, w[t])[0]; o = own[patch[home]]
        for i in f:
            a, u = o.near(V[i], w[t]); c = o.T[a]
            row = (*V[i], *(u @ N[c]), *(u @ uv[c]), *uv2[T[home][0]]); key = tuple(np.round(row, 3)); idx.append(rows.setdefault(key, (len(rows), row))[0])
    R = np.array([r for _, r in rows.values()]); return R[:, :3], unit(R[:, 3:6]), R[:, 6:8], R[:, 8:10], np.array(idx).reshape(-1, 3)


def lofted(n, level):
    """A body of tools/models/shapes.py has its own simpler ones, made from the fine shape."""
    s = importlib.util.spec_from_file_location("b", ROOT / "tools/build-models.py"); b = importlib.util.module_from_spec(s); s.loader.exec_module(b)
    v, i = b.body(n, level).arrays(); return v[:, :3], v[:, 3:6], v[:, 6:8], v[:, 8:10], i.reshape(-1, 3)

def main(folder, only=""):
    d = Path(folder); info = json.loads((d / "info.json").read_text())
    if not only or only == "people":
        if any("@" in n for n in info): sys.exit("This folder was thinned out before: run build-people.py again")
        for n in list(info):
            if n == "body_hero": continue
            q = read(d / (n + ".raw")); said = f"{n:12s} {len(q[-1]):6d}"
            for l, share in enumerate(SHARE.get(n, HEAD)):
                r = person(q, max(share, 100 / len(q[-1]))) if share < 1 else q; m = n if l == 0 else f"{POOL.get(n, n)}@{l}"
                write(d / (m + ".raw"), *r); info[m] = [len(r[0]), len(r[-1])]; said += f" {len(r[-1]):6d}"
            print(said, flush=True)
        (d / "info.json").write_text(json.dumps(info))
    if not only or only == "vehicles":
        cars = {}
        for n, *q in glb(ROOT / "godot/assets/models/vehicles.glb"):
            if n.startswith(("wheel", "hoop")): continue
            said = f"{n:12s} {len(q[4]):6d}"
            for l in (1, 2, 3):
                r = vehicle(*q, max(CAR[l], .18)) if n.startswith("tank") else lofted(n, l); write(d / f"v-{n}@{l}.raw", *r); cars[f"{n}@{l}"] = [len(r[0]), len(r[4])]; said += f" {len(r[4]):6d}"
            print(said, flush=True)
        (d / "vehicles.json").write_text(json.dumps(cars))

if __name__ == "__main__": main(*sys.argv[1:])
