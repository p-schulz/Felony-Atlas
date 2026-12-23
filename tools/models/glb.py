"""Triangles with normals that are smooth up to a crease angle, and a small glTF writer."""
import json, struct
import numpy as np


def soften(tris, crease=36):
    """tris: (n, 3, 3). Normals per corner: the average of the faces around a point that are within the angle."""
    P = np.asarray(tris, float)
    fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    area = np.linalg.norm(fn, axis=1, keepdims=True)
    un = fn / np.maximum(area, 1e-12)
    at = {}
    key = np.round(P * 5000).astype(int)
    for f in range(len(P)):
        for c in range(3): at.setdefault(tuple(key[f, c]), []).append(f)
    lim, N = np.cos(np.radians(crease)), np.zeros_like(P)
    for f in range(len(P)):
        for c in range(3):
            around = np.array(at[tuple(key[f, c])])
            v = fn[around[un[around] @ un[f] > lim]].sum(0)
            N[f, c] = v / max(np.linalg.norm(v), 1e-12)
    return N, un


class Mesh:
    def __init__(self): self.P, self.N, self.A, self.B = [], [], [], []
    def add(self, P, N, uv, kind):
        """uv: (n, 3, 2); kind: one per triangle, or a number."""
        n = len(P)
        self.P.append(np.reshape(P, (-1, 3))); self.N.append(np.reshape(N, (-1, 3))); self.A.append(np.reshape(uv, (-1, 2)))
        k = np.zeros((n * 3, 2)); k[:, 0] = np.repeat(kind, 3) if np.ndim(kind) else kind
        self.B.append(k)
    def arrays(self):
        a = np.concatenate([np.concatenate(v) for v in (self.P, self.N, self.A, self.B)], axis=1).astype("f4")
        r = np.round(a, 4)
        u, idx = np.unique(r, axis=0, return_inverse=True)
        return u, idx.reshape(-1).astype("u4")


def save(path, meshes):
    blob, views, acc, gm, nodes = b"", [], [], [], []
    def put(a, kind, comp, target, bounds=False):
        nonlocal blob
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        e = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if bounds: e.update(min=[float(v) for v in a.min(0)], max=[float(v) for v in a.max(0)])
        acc.append(e)
        blob += a.tobytes() + b"\0" * (-a.nbytes % 4)
        return len(acc) - 1
    for name, m in meshes.items():
        v, i = m.arrays()
        at = {"POSITION": put(v[:, :3], "VEC3", 5126, 34962, True), "NORMAL": put(v[:, 3:6], "VEC3", 5126, 34962), "TEXCOORD_0": put(v[:, 6:8], "VEC2", 5126, 34962), "TEXCOORD_1": put(v[:, 8:10], "VEC2", 5126, 34962)}
        gm.append({"name": name, "primitives": [{"attributes": at, "indices": put(i, "SCALAR", 5125, 34963)}]})
        nodes.append({"name": name, "mesh": len(gm) - 1})
        print(f"  {name}: {len(i) // 3} triangles, {len(v)} points")
    j = json.dumps({"asset": {"version": "2.0", "generator": "Felony Atlas tools/build-models.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gm,
                    "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
