#!/usr/bin/env python3
# Movements for people: reads clips out of the glTF files of Quaternius' Universal Animation
# Library (CC0, https://quaternius.com/packs/universalanimationlibrary.html, "Standard", folder Godot),
# puts them on our 13 joints and writes godot/core/src/world/motions.inc.
#   python3 -I tools/build-motions.py AnimationLibrary_Godot_Standard.glb
# The source files are not in the repository. Needs numpy. Afterwards build the library again.
import json, os, struct, sys
import numpy as np

FRAMES = 32
# name, clip, where it starts and ends (0 .. 1), m per cycle (0: stays where it is), how much of the bounce is kept
CLIPS = [
    ("STROLL", "Walk_Loop", 0, 1, 1.366, 1.0),
    ("FORMAL", "Walk_Formal_Loop", 0, 1, 1.366, 1.0),
    ("JOG", "Jog_Fwd_Loop", 0, 1, 3.3, 0.45),
    ("SPRINT", "Sprint_Loop", 0, 1, 3.3, 0.7),
    ("IDLE", "Idle_Loop", 0, 1, 0, 1.0),
]
SIZES = {5126: ("f4", 4), 5123: ("u2", 2), 5121: ("u1", 1), 5125: ("u4", 4)}
WIDE = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}
AXES = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]])      # glTF -> x ahead, y left, z up


class Glb:
    def __init__(self, path):
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        self.j, self.b = json.loads(raw[20:20 + n]), raw[28 + n:]
        self.nodes = self.j["nodes"]
        self.up = {c: i for i, q in enumerate(self.nodes) for c in q.get("children", [])}
        self.clips = {}
        for a in self.j["animations"]:
            self.clips[a["name"]] = [(c["target"]["node"], c["target"]["path"], self.data(s["input"])[:, 0], self.data(s["output"]))
                                     for c in a["channels"] for s in [a["samplers"][c["sampler"]]]]

    def data(self, i):
        a = self.j["accessors"][i]
        v, (t, size), wide = self.j["bufferViews"][a["bufferView"]], SIZES[a["componentType"]], WIDE[a["type"]]
        assert v.get("byteStride", size * wide) == size * wide
        return np.frombuffer(self.b, "<" + t, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide).astype(float)

    def length(self, clip):
        return max(q[2][-1] for q in self.clips[clip])

    # Bone -> (where, rotation) at the time t.
    def at(self, clip, t):
        pose = {}
        for node, path, T, V in self.clips[clip]:
            i = int(np.clip(np.searchsorted(T, t, "right") - 1, 0, max(0, len(T) - 2)))
            j = min(i + 1, len(V) - 1)
            k = float(np.clip((t - T[i]) / (T[j] - T[i]), 0, 1)) if j > i else 0
            a, b = V[i], V[j]
            if path == "rotation" and a @ b < 0: b = -b
            v = a + (b - a) * k
            pose[node, path] = v / np.linalg.norm(v) if path == "rotation" else v
        done = {}
        def world(i):
            if i not in done:
                q = self.nodes[i]
                get = lambda path, usual: pose.get((i, path), np.array(q.get(path, usual), float))
                x, y, z, w = get("rotation", [0, 0, 0, 1])
                m = np.eye(4)
                m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * get("scale", [1, 1, 1])
                m[:3, 3] = get("translation", [0, 0, 0])
                done[i] = world(self.up[i]) @ m if i in self.up else m
            return done[i]
        out = {}
        for i, q in enumerate(self.nodes):
            if q.get("name", "").startswith("DEF-"):
                m = world(i)
                r = AXES @ m[:3, :3]
                out[q["name"][4:]] = (AXES @ m[:3, 3], r / np.linalg.norm(r, axis=0))
        return out


unit = lambda v: v / max(1e-9, np.linalg.norm(v))


# One moment, on our proportions. See `Moment` in motions.h for the order.
def convert(q, rest):
    turn = lambda bone: q[bone][1] @ rest[bone][1].T
    p = lambda bone: q[bone][0]
    hips, chest = (p("thigh.L") + p("thigh.R")) / 2, (p("upper_arm.L") + p("upper_arm.R")) / 2
    rest_hips, rest_chest = (rest["thigh.L"][0] + rest["thigh.R"][0]) / 2, (rest["upper_arm.L"][0] + rest["upper_arm.R"][0]) / 2
    # They stand with the shoulders a little behind the hips, ours above them.
    back = turn("spine.003") @ np.array([rest_hips[0] - rest_chest[0], 0, 0])
    spine = unit(chest + back - hips) * 0.5
    out = [hips, spine, unit(p("thigh.L") - p("thigh.R")) * 0.092, unit(p("upper_arm.L") - p("upper_arm.R")) * 0.19]
    neck = p("head")[0:3] - chest - turn("spine.003") @ (rest["head"][0] - rest_chest)
    out.append(neck + turn("spine.003") @ np.array([0.03, 0, 0.205]))
    toes = []
    for s in ".L", ".R":
        # Our shoes are shorter between ankle and ball: the ball stays where theirs is, and the lowest point as high.
        r, ankle, ball = turn("foot" + s), p("foot" + s), p("toe" + s)
        a = ball - r @ np.array([0.113, 0, -0.055])
        low = lambda o, pts: min((o + r @ np.array(v))[2] for v in pts)
        theirs = low(ankle, [(-0.055, 0, -0.104), (0.149, 0, -0.104)])
        a[2] += max(0, theirs) - low(a, [(-0.05, 0, -0.075), (0.10, 0, -0.075)])
        out.append(a)
        toe = turn("toe" + s) @ np.array([1, 0, 0])
        toes.append(float(np.clip(np.arcsin(np.clip(toe @ (r @ np.array([0, 0, 1])), -1, 1)), 0, 1)))
    for s in ".L", ".R": out.append(unit(p("shin" + s) - (p("thigh" + s) + p("foot" + s)) / 2 + np.array([0.02, 0, 0])))
    for s in ".L", ".R": out.append(unit(p("forearm" + s) - p("upper_arm" + s)) * 0.29)
    for s in ".L", ".R": out.append(unit(p("hand" + s) - p("forearm" + s)) * 0.26)
    for s in ".L", ".R": out.append(turn("foot" + s) @ np.array([0, 0, 1]))
    ahead, front = turn("head") @ np.array([1, 0, 0]), turn("spine.003") @ np.array([1, 0, 0])
    look = np.arctan2(ahead[1], ahead[0]) - np.arctan2(front[1], front[0])
    nod = np.arcsin(-ahead[2]) - np.arcsin(-front[2])
    return np.concatenate(out + [np.array(toes + [look, nod])]), [p("toe" + s)[2] < 0.03 for s in (".L", ".R")]


FEET = (15, 18)                                         # where the feet stand in a row


def clip(g, rest, name, a, b, metres, bounce):
    n = g.length(name)
    both = [convert(g.at(name, n * (a + (b - a) * i / FRAMES)), rest) for i in range(FRAMES)]
    rows, down = np.array([q[0] for q in both]), np.array([q[1] for q in both])
    rows[:, 0] -= rows[:, 0].mean()
    lower = (rows[:, 2] - rows[:, 2].mean()) * (1 - bounce)
    rows[:, 2] -= lower
    # What the body no longer rises, a foot in the air does not either.
    for f in FEET: rows[:, f + 2] -= np.maximum(0, lower) * np.clip((rows[:, f + 2] - 0.075) / 0.15, 0, 1)
    if metres:
        # A foot on the ground goes back as fast as the body goes ahead.
        speed = []
        for side, f in enumerate(FEET):
            x = rows[:, f]
            for i in range(FRAMES):
                j = (i + 1) % FRAMES
                if down[i, side] and down[j, side] and x[j] < x[i]: speed.append((x[i] - x[j]) * FRAMES)
        k = metres / float(np.median(speed))
        mid = np.mean([rows[:, f].mean() for f in FEET])
        for f in FEET: rows[:, f] = (rows[:, f] - mid) * k + mid * 0.5
        print("%-18s %.2f s, %.2f m per cycle, strides x %.2f" % (name, n, float(np.median(speed)), k))
    return rows


def main():
    g = Glb(sys.argv[1])
    rest = g.at("A_TPose", 0)
    out = ["// Written by tools/build-motions.py from Quaternius' Universal Animation Library (CC0): do not edit.",
           "// 0.1 mm and 0.1 mrad; a row is a Moment (motions.h)."]
    names = []
    for name, source, a, b, metres, bounce in CLIPS:
        rows = clip(g, rest, source, a, b, metres, bounce)
        names.append(name)
        out.append("static const int16_t %s_[%d][%d] = {" % (name, FRAMES, rows.shape[1]))
        out += ["\t{ " + ", ".join(str(int(round(v * 10000))) for v in r) + " }," for r in rows]
        out.append("};")
    out.append("static const int16_t (*const CLIPS_[])[%d] = { %s };" % (rows.shape[1], ", ".join(n + "_" for n in names)))
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../godot/core/src/world/motions.inc")
    open(path, "w").write("\n".join(out) + "\n")
    print("%d values a row, %d kB" % (rows.shape[1], os.path.getsize(path) // 1024))


main()
