#!/usr/bin/env python3
"""Takes a head and a hand out of Blender Studio's Human Base Meshes (CC0, both by Dan Ulrich, from scans):
https://download.blender.org/demo/asset-bundles/human-base-meshes/ (human-base-meshes-bundle-v1.4.1.zip, unpacked)
    python3 tools/take-scans.py human_base_meshes_bundle.blend        needs bpy, see tools/sculpt-people.py
Writes tools/sculpt/scan_head.npz and scan_hand.npz, which are kept in the repository: points in metres, x ahead, y left, z up,
and faces of four (-1: of three). E: the middle of the left and the right eye."""
import sys
from pathlib import Path
import bpy, numpy as np

AXES = np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1.]])
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])


def points(m, o):
    P = np.empty(len(m.vertices) * 3); m.vertices.foreach_get("co", P); M = np.array(o.matrix_world); return (P.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]) @ AXES.T
def take(name):
    o = bpy.data.objects[name]
    if name not in bpy.context.view_layer.objects: bpy.context.scene.collection.objects.link(o)
    for m in o.modifiers:
        if m.type == "MULTIRES": m.levels = m.render_levels = m.total_levels
    bpy.context.view_layer.update(); m = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    return points(m, o).astype(np.float32), np.array([(list(f.vertices) + [-1])[:4] for f in m.polygons], np.int32)


to = Path(__file__).resolve().parent / "sculpt"
P, F = take("GEO-head_animation_realistic")
E = np.array([take(f"GEO-head_animation_realistic.sclera.{s}")[0].mean(0) for s in "LR"])
keep = P[:, 2] > E[0, 2] - .20; F = F[keep[F].all(1)]; u, i = np.unique(F, return_inverse=True); assert u[0] >= 0      # without the shoulders
np.savez_compressed(to / "scan_head.npz", P=P[u], F=i.reshape(-1, 4).astype(np.int32), E=E)
P, F = take("Hand  - Realistic"); np.savez_compressed(to / "scan_hand.npz", P=P, F=F); print(len(u), len(P))
