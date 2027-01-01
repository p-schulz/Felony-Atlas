"""Bodies for close by: the fine net of shapes.py, thinned out by Blender (pip install bpy) to where it bends.

Blender takes edges out of the right half; the left one is its mirror image. Normals come from the fine net, so few
triangles look round. Then the half is cut along the lines where the sheet goes from one view to the next: before,
these ran in steps from triangle to triangle, straight through the lamps."""
import bpy, numpy as np
from mathutils.bvhtree import BVHTree
from shapes import SHEET, to_view

# How many triangles Blender aims for (cutting and halving adds to them), and the longest edge in m: dents need corners to move.
GOAL = {"van": (1300, .8), "bus": (1300, 3.), "cab": (800, .9), "tram": (700, 99.)}
CAR = (1300, .5)


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def net(s):
    """Points, triangles, and per triangle whether it is painted (or the floor)."""
    G = s.fine(); m, n = G.shape[:2]; at = np.arange(m * n).reshape(m, n)
    a, b, c, d = at[:-1, :-1].ravel(), at[:-1, 1:].ravel(), at[1:, 1:].ravel(), at[1:, :-1].ravel()
    k = np.tile(np.arange(n - 1), m - 1); kind = k >= s.FLOOR
    P = G.reshape(-1, 3); T = np.concatenate([np.stack([c, b, a], 1), np.stack([d, c, a], 1)]); kind = np.concatenate([kind, kind])
    U, w = np.unique(np.round(P, 6), axis=0, return_inverse=True); T = w.reshape(-1)[T]
    big = np.linalg.norm(np.cross(U[T[:, 1]] - U[T[:, 0]], U[T[:, 2]] - U[T[:, 0]]), axis=1) > 1e-8
    return U, T[big], kind[big]


def thin(P, T, goal):
    me = bpy.data.meshes.new("m"); me.from_pydata(P.tolist(), [], T.tolist()); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = goal / len(T)
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); r = e.to_mesh(); r.calc_loop_triangles()
    V = np.empty(len(r.vertices) * 3); r.vertices.foreach_get("co", V); G = np.empty(len(r.loop_triangles) * 3, int); r.loop_triangles.foreach_get("vertices", G)
    e.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    V = V.reshape(-1, 3); V[V[:, 2] < .004, 2] = 0
    return V, G.reshape(-1, 3)


def coarse(s, rows, cols):
    """For the distance. Taking out edges ruins the shape when few are left; these are the rows and columns of the net that matter most, one after the other."""
    G = s.fine()
    def pick(G, n, also=()):
        at = [0, *also, len(G) - 1]
        while len(at) < n:
            at.sort(); d = np.zeros(len(G))
            for a, b in zip(at, at[1:]):
                line, k = G[b] - G[a], np.arange(a, b + 1); f = np.clip(np.einsum("kij,ij->ki", G[k] - G[a], line) / np.maximum((line ** 2).sum(1), 1e-9), 0, 1)
                d[k] = np.linalg.norm(G[k] - G[a] - f[..., None] * line, axis=2).mean(1)
            d[at] = 0; at.append(int(d.argmax()))
        return sorted(at)
    if s.name in ("cab", "tram"): rows = max(6, rows // 2)      # plain boxes
    keep = np.array(pick(np.swapaxes(G, 0, 1), cols, [s.FLOOR, *s.GLASS])); G = G[:, keep]; G = G[pick(G, rows)]
    m, n = G.shape[:2]; at = np.arange(m * n).reshape(m, n); a, b, c, d = at[:-1, :-1].ravel(), at[:-1, 1:].ravel(), at[1:, 1:].ravel(), at[1:, :-1].ravel(); kind = np.tile(keep[:-1] >= s.FLOOR, 2 * (m - 1))
    P = G.reshape(-1, 3); T = np.concatenate([np.stack([c, b, a], 1), np.stack([d, c, a], 1)])
    U, w = np.unique(np.round(P, 6), axis=0, return_inverse=True); T = w.reshape(-1)[T]
    big = np.linalg.norm(np.cross(U[T[:, 1]] - U[T[:, 0]], U[T[:, 2]] - U[T[:, 0]]), axis=1) > 1e-8
    return U, T[big], kind[big]


class Fine:
    def __init__(s, P, T, kind):
        s.P, s.T, s.kind = P, T, kind; w = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); s.F = unit(w)
        N = np.zeros_like(P)
        for i in range(3): np.add.at(N, T[:, i], w)
        N[P[:, 2] < 1e-6, 2] = 0; s.N = unit(N); s.tree = BVHTree.FromPolygons(P.tolist(), T.tolist())
    def at(s, p, facing):
        """The nearest triangle that looks the same way, the place on it and the normal there."""
        q, _, t, d = s.tree.find_nearest(p)
        if s.F[t] @ facing < .5:
            hits = [h for h in s.tree.find_nearest_range(p, d + .03) if s.F[h[2]] @ facing > .5]
            if hits: q, _, t, d = min(hits, key=lambda h: h[3])
        a, b, c = s.P[s.T[t]]; q = np.array(q); f = np.cross(b - a, c - a); A = f @ f
        k = np.clip([np.cross(c - b, q - b) @ f / A, np.cross(a - c, q - c) @ f / A, np.cross(b - a, q - a) @ f / A], 0, 1)
        return t, q, unit(k @ s.N[s.T[t]]), d


def shorten(P, T, fine, most):
    """Halves what is longer than that, on both sides of the edge."""
    P = [np.array(p) for p in P]
    for _ in range(6):
        mid = {}
        for t in T:
            for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
                e = (min(a, b), max(a, b)); d = P[a] - P[b]
                if e not in mid and np.linalg.norm(d) > most: 
                    m = (P[a] + P[b]) / 2; q = fine.at(m, unit(np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])))[1]; q[2] = 0 if m[2] == 0 else q[2]; mid[e] = len(P); P.append(q)
        if not mid: break
        out = []
        for t in T:
            m = [mid.get((min(a, b), max(a, b))) for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))]; k = sum(q is not None for q in m)
            if k == 0: out.append(t); continue
            if k == 3: out += [(t[0], m[0], m[2]), (m[0], t[1], m[1]), (m[2], m[1], t[2]), tuple(m)]; continue
            while m[0] is None or (k == 2 and m[1] is None): t, m = (t[1], t[2], t[0]), (m[1], m[2], m[0])
            if k == 1: out += [(t[0], m[0], t[2]), (m[0], t[1], t[2])]
            else: out += [(m[0], t[1], m[1]), (t[0], m[0], m[1]), (t[0], m[1], t[2])]
        T = out
    return np.array(P), np.array(T)


def cut(P, N, T, which, g):
    """Cuts the triangles `which` along g = 0. Returns points, normals, triangles, and which old one each was."""
    g = g.copy(); P, N, new, out, old = list(P), list(N), {}, [], []
    for t in T[which]:
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if g[a] * g[b] < 0:
                k = g[a] / (g[a] - g[b])
                if k < .15: g[a] = 0
                elif k > .85: g[b] = 0
    for i, t in enumerate(T):
        s = np.sign(g[t])
        if not which[i] or s.min() >= 0 or s.max() <= 0: out.append(tuple(t)); old.append(i); continue
        low, high = [], []
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if g[a] <= 0: low.append(a)
            if g[a] >= 0: high.append(a)
            if g[a] * g[b] < 0:
                e = (min(a, b), max(a, b))
                if e not in new: k = g[a] / (g[a] - g[b]); new[e] = len(P); P.append(P[a] + (P[b] - P[a]) * k); N.append(unit(N[a] + (N[b] - N[a]) * k))
                low.append(new[e]); high.append(new[e])
        for q in (low, high):
            for j in range(1, len(q) - 1): out.append((q[0], q[j], q[j + 1])); old.append(i)
    return np.array(P), np.array(N), np.array(out), np.array(old)


def part(t, share):
    """A mirror or a bar with fewer triangles."""
    U, w = np.unique(np.round(np.reshape(t, (-1, 3)), 6), axis=0, return_inverse=True); T = w.reshape(-1, 3); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    me = bpy.data.meshes.new("m"); me.from_pydata(U.tolist(), [], T.tolist()); me.update(); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = max(share, 12 / len(T)); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); r = e.to_mesh(); r.calc_loop_triangles()
    out = [np.array([r.vertices[v].co for v in q.vertices]) for q in r.loop_triangles]; e.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(me); return out


def body(s, net_of=None):
    """net_of: rows and columns, for the distance. Nobody sees dents move there."""
    """(corners, normals, texture coordinates, 1 for the underside) of a body, and how far it is from the fine one in mm: mean, 99 of 100."""
    goal, longest = GOAL.get(s.name, CAR)
    if hasattr(s, "net"):      # a shape with a net of its own (deco.py); net_of: how many triangles
        goal, longest = (net_of, 99.) if net_of else (s.goal, s.longest)
        fine = Fine(*s.net()); P, T, *kind = shorten(*thin(fine.P, fine.T, goal / 2), fine, longest)
    else: fine = Fine(*net(s)); P, T, *kind = coarse(s, *net_of) if net_of else shorten(*thin(fine.P, fine.T, goal / 2), fine, longest)
    face = lambda P, T: unit(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]))
    F = face(P, T); kind = kind[0] if kind else np.array([fine.kind[fine.at(P[t].mean(0), f)[0]] for t, f in zip(T, F)])
    # What each point sees, for the views.
    V = np.zeros_like(P)
    for i in range(3): np.add.at(V, T[:, i], F)
    V = np.array([fine.at(p, v)[2] for p, v in zip(P, unit(V))])
    side = lambda V: np.abs(V[:, 2]) - np.maximum(.95 * np.abs(V[:, 0]), .8 * np.abs(V[:, 1])); up = lambda V: V[:, 1] - np.abs(V[:, 0])
    # The edge of an arch leans forward or back, but it belongs to the side.
    g = side(V); reach = max([abs(c) + s.arch + .12 for c in (s.front, s.back) if abs(c) < s.L / 2], default=0)
    g[(np.abs(P[:, 0]) < reach) & (P[:, 1] < s.deck_at(P[:, 0]) - .08) & (P[:, 2] > s.hw - .2)] = .5
    n = len(P); P, V, T, old = cut(P, V, T, kind, g); kind = kind[old]; g = np.concatenate([g, np.zeros(len(P) - n)])
    beside = g[T].mean(1) >= 0
    P, V, T, old = cut(P, V, T, kind & ~beside, up(V)); kind, beside = kind[old], beside[old]
    over, ahead = up(V)[T].mean(1) >= 0, V[T, 0].mean(1) > 0
    F = face(P, T); A = np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1); ok = A > 1e-8
    T, F, kind, beside, over, ahead = T[ok], F[ok], kind[ok], beside[ok], over[ok], ahead[ok]
    # Normals per corner, asked for a little inside the triangle: an edge stays an edge. Those that nearly agree become one.
    C = P[T]; mid = C.mean(1, keepdims=True); ask = C * .82 + mid * .18
    N = np.array([[fine.at(q, f)[2] for q in t] for t, f in zip(ask, F)]); at = {}
    for i, t in enumerate(T):
        for j, v in enumerate(t): at.setdefault(v, []).append((i, j))
    M = N.copy()
    for group in at.values():
        n = np.array([N[g] for g in group])
        for g, me in zip(group, n): M[g] = unit(n[n @ me > .94].sum(0))
    near = np.einsum("ijk,ik->ij", M, F) < .15; M[near] = np.broadcast_to(F[:, None], M.shape)[near]
    M[C[..., 2] == 0, 2] = 0; M = unit(M)
    uv = np.zeros((len(T), 3, 2))
    for i, c in enumerate(C):
        u, v = to_view(s, "side" if beside[i] else "top" if over[i] else "front" if ahead[i] else "back", c[:, 0], c[:, 1], c[:, 2]); uv[i, :, 0], uv[i, :, 1] = u / SHEET, v / SHEET
    m = np.array([1, 1, -1]); L = C[:, ::-1] * m; uvl = uv[:, ::-1].copy()
    for i in range(len(T)):
        if beside[i]: continue
        u, v = to_view(s, "top" if over[i] else "front" if ahead[i] else "back", L[i, :, 0], L[i, :, 1], L[i, :, 2]); uvl[i, :, 0], uvl[i, :, 1] = u / SHEET, v / SHEET
    low = BVHTree.FromPolygons(P.tolist(), T.tolist()); d = np.array([low.find_nearest(p)[3] for p in fine.P[::7]]) * 1000
    return np.concatenate([C, L]), np.concatenate([M, M[:, ::-1] * m]), np.concatenate([uv, uvl]), np.tile(~kind, 2), (d.mean(), np.percentile(d, 99))
