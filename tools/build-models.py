#!/usr/bin/env python3
"""Builds the vehicles of the Godot game:  python3 tools/build-models.py [--shapes]  (needs numpy, Pillow and bpy, which is Blender)

The shapes are in tools/models/shapes.py, thinned out by tools/models/refine.py, the paint in tools/models/sheets.py, the tank in tools/models/tank.py. Writes
  godot/assets/models/vehicles.glb            one mesh per body, two wheels, a spoked hoop. In metres; UV is
                                              the place on the sheet, UV2.x the material (see KIND)
  godot/assets/textures/bodies.webp, bodies_mask.webp     a layer of 1024 px per vehicle (2 x 8), and
  godot/assets/textures/bodies_half.webp, ..._mask_half.webp   the same at half the size
  godot/assets/textures/bodies_relief.webp    gaps, lamps and glass as slopes, for "fine" textures
  godot/core/src/view/models.inc              measures of the bodies for the C++ side (axles, wheels)
To use a model of your own, export it under the same name into vehicles.glb and paint its layer."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "models"))
import glb, refine, sheets, tank
from shapes import MODELS, PATCH, SHEET, Shape

GAME = HERE.parent / "godot"
KIND = {"painted": 0, "floor": 1}          # bodies
ROWS = 8                                   # of the sheets, two layers each
RUBBER, RIM, HOLE, DISC = 0, 1, 2, 3       # wheels


def patch(name): return ((PATCH[name] + .5) * 128 / SHEET, (SHEET - 12) / SHEET)


def ellipsoid(c, r, n=10, m=6, square=.25):
    """A rounded lump: centre, half sizes."""
    f = lambda a: np.sign(a) * np.abs(a) ** (1 - square)
    P = [[(c[0] + r[0] * f(np.cos(a)) * f(np.sin(b)), c[1] + r[1] * f(np.cos(b)), c[2] + r[2] * f(np.sin(a)) * f(np.sin(b))) for a in np.linspace(0, 2 * np.pi, n + 1)] for b in np.linspace(0, np.pi, m + 1)]
    return grid(P)
def grid(P, flip=False):
    t = []
    for a, b in zip(P[:-1], P[1:]):
        for k in range(len(a) - 1):
            for q in ((a[k], a[k + 1], b[k + 1]), (a[k], b[k + 1], b[k])):
                q = np.array(q[::-1] if flip else q, float)
                if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) > 1e-9: t.append(q)
    return t
def bar(a, b, r, n=6):
    """A round bar between two points."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
    ring = lambda c, k: [c + (u * np.cos(t) + v * np.sin(t)) * r * k for t in np.linspace(0, 2 * np.pi, n + 1)]
    return grid([ring(a - d * r * .3, 0), ring(a, 1), ring(b, 1), ring(b + d * r * .3, 0)], True)
def slab(x0, x1, y0, y1, z0, z1, r=.3):
    """A box with its edges taken off, by this share of the thinnest side: 44 triangles."""
    c, h = np.array([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2]), np.array([abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)]) / 2
    r = r * h.min(); at = lambda s, k: c + np.array(s) * (h - r * (np.arange(3) != k)); t = []      # the corner s of the side that looks along k
    def face(q, out):
        for a, b, d in [(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)]: a, b, d = np.array(a), np.array(b), np.array(d); t.append(np.array([a, b, d] if np.cross(b - a, d - a) @ out > 0 else [a, d, b]))
    for k in range(3):
        i, j = (k + 1) % 3, (k + 2) % 3
        def s(a, b, e): v = [0, 0, 0]; v[i], v[j], v[k] = a, b, e; return v
        for e in (1, -1):
            face([at(s(a, b, e), k) for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))], np.array(s(0, 0, e)))
            for f in (1, -1): face([at(s(e, f, 1), i), at(s(e, f, -1), i), at(s(e, f, -1), j), at(s(e, f, 1), j)], np.array(s(e, f, 0)))      # the edges along k
    for v in np.ndindex(2, 2, 2): v = [2 * q - 1 for q in v]; face([at(v, k) for k in range(3)], np.array(v))
    return t


def extras(s):
    """(triangles, patch): what sticks out of a body."""
    out, big = [], s.L > 6 or s.name == "cab"
    def both(t, p):
        out.append((t, p)); m = np.array([1, 1, -1]); out.append(([(q * m)[::-1] for q in t], p))
    if s.name in ("sedan", "hatch", "estate", "suv", "coupe"):
        x = {"hatch": .98, "suv": .95, "coupe": .74}.get(s.name, .9)
        z, y = float(s.half_at(x)), float(s.deck_at(x)) + .05
        both(ellipsoid((x, y + .035, z + .1), (.065, .062, .1)), "paint"); both(ellipsoid((x - .045, y + .035, z + .1), (.03, .046, .082)), "glass"); both(bar((x + .01, y - .03, z - .06), (x, y + .01, z + .05), .02), "black")
        lo = float(s.low_at(-s.L / 2)) + .055
        both(bar((-s.L / 2 + .3, lo, .55), (-s.L / 2 + .035, lo, .55), .036, 8), "chrome") if s.name in ("coupe", "suv") else out.append((bar((-s.L / 2 + .3, lo, .55), (-s.L / 2 + .035, lo, .55), .033, 8), "chrome"))
        for q in s.top:
            if s.name == "coupe" and q[0] == -2.0: out.append((slab(-2.22, -1.98, 1.06, 1.095, -.74, .74), "paint")); both(bar((-2.08, .95, .55), (-2.08, 1.07, .55), .022), "black")
        if s.name in ("estate", "suv"):
            a, b = -1.7, .15
            p = [np.array(s.surf(x, .86)) + (0, .055, 0) for x in np.linspace(a, b, 5)]
            for i in range(4): both(bar(p[i], p[i + 1], .017), "black" if s.name == "suv" else "chrome")
            for q in (p[0], p[2], p[4]): both(bar(q - (0, .07, 0), q, .017), "black")
        out.append((bar((-.95, s.top_at(-.95), 0), (-1.12, float(s.top_at(-.95)) + .13, 0), .006, 4), "black"))
    elif s.old:
        l, coupe = s.L / 2, s.name == "coupe70"
        x = .5 if coupe else .82
        z, y = float(s.half_at(x)), float(s.deck_at(x)) + .04
        both(slab(x - .05, x + .05, y - .01, y + .1, z + .03, z + .19), "chrome"); both(slab(x - .058, x - .03, y + .005, y + .088, z + .045, z + .175), "glass"); both(bar((x, y - .03, z - .04), (x, y + .02, z + .07), .015), "black")
        for e in (1, -1):                                 # bumpers of chrome that stand clear of the body, with rubber on them
            c = e * (l + .045)
            out.append((slab(c - .05, c + .05, .44, .575, -.86, .86), "chrome")); both(slab(min(c, c - e * .34), max(c, c - e * .34), .44, .575, .86, .925), "chrome")
            out.append((slab(c + e * .03, c + e * .062, .485, .53, -.8, .8), "black") if e > 0 else (slab(c - .062, c - .03, .485, .53, -.8, .8), "black"))
            both(slab(c - .02 if e > 0 else c - .075, c + .075 if e > 0 else c + .02, .41, .61, .42, .48), "black")
        lo = float(s.low_at(-l)) - .02
        out.append((bar((-l + .3, lo, .5), (-l - .05, lo, .5), .03, 8), "chrome"))
        out.append((bar((1.1, float(s.top_at(1.1)), .7), (.75, float(s.top_at(1.1)) + .55, .74), .005, 4), "chrome"))
        if s.name == "wagon80":
            p = [np.array(s.surf(x, .86)) + (0, .06, 0) for x in np.linspace(-1.85, .0, 5)]
            for i in range(4): both(bar(p[i], p[i + 1], .015), "chrome")
            for x in np.linspace(-1.7, -.1, 4): q = np.array(s.surf(x, .86)) + (0, .06, 0); out.append((bar(q, q * (1, 1, -1), .013), "chrome")); both(bar(q - (0, .07, 0), q, .013), "chrome")
        if coupe: out.append((slab(.95, 1.5, .90, .955, -.27, .27), "black"))      # a scoop on the bonnet
    elif s.name == "van":
        both(ellipsoid((1.62, 1.42, s.half_at(1.6) + .13), (.07, .15, .1)), "black"); both(ellipsoid((1.575, 1.42, s.half_at(1.6) + .13), (.03, .13, .08)), "glass"); both(bar((1.66, 1.26, .9), (1.63, 1.32, 1.06), .025), "black")
        out.append((slab(-2.78, -2.6, .42, .54, -.9, .9), "black"))
    elif s.name == "bus":
        both(ellipsoid((6.12, 2.2, 1.3), (.09, .24, .12)), "black"); both(ellipsoid((6.06, 2.2, 1.3), (.05, .2, .1)), "glass"); both(bar((5.8, 2.75, 1.0), (6.1, 2.45, 1.28), .035), "black")
        out.append((slab(-3.4, -.6, 3.0, 3.36, -.8, .8), "paint"))
    elif s.name == "cab":
        both(ellipsoid((1.02, 2.0, 1.4), (.07, .32, .12)), "black"); both(ellipsoid((.97, 2.0, 1.4), (.04, .28, .1)), "glass"); both(bar((1.0, 2.4, 1.1), (1.02, 2.3, 1.38), .02), "black"); both(bar((1.0, 1.7, 1.1), (1.02, 1.75, 1.38), .02), "black")
        out.append((slab(-1.0, .3, 2.9, 3.3, -.95, .95), "paint")); both(bar((-1.0, 1.0, 1.12), (-1.0, 2.9, 1.12), .06, 8), "chrome")
        both(slab(-2.4, -1.3, .55, .98, .78, 1.2), "chrome")
    elif s.name == "tram": out.append((slab(-4.2, 3.4, 3.12, 3.34, -.72, .72), "black"))
    return out


# By level: rows and columns of the shell, share of the triangles of what sticks out, and how large that has to be, in m.
FAR = [(None, 1, 0), ((22, 10), .5, .08), ((16, 8), .3, .25), ((11, 6), .27, .6)]
def body(name, level=0):
    """Level 0 is for close by, the others go into assets/models/lods.res (tools/reduce-models.py)."""
    s, m = Shape(name), glb.Mesh()
    shell, share, least = FAR[level]
    P, N, uv, floor, off = refine.body(s, shell)
    uv[floor] = patch("black")
    m.add(P, N, uv, np.where(floor, KIND["floor"], KIND["painted"]))
    if level == 0: print(f"  {name}: off by {off[0]:.1f} mm, 99 % of it by less than {off[1]:.1f}")
    for t, p in extras(s):
        if level:
            size = np.ptp(np.reshape(t, (-1, 3)), axis=0)
            if np.linalg.norm(size) < least or np.sort(size)[1] < .012 * level: continue
            t = refine.part(t, share)
        N, _ = glb.soften(t, 50)
        m.add(np.array(t), N, np.broadcast_to(patch(p), (len(t), 3, 2)), KIND["painted"])
    return m


# What is to be seen from outside goes from the middle outwards (or, along the axle, from +z to -z).
def lathe(prof, n=18): return grid([[(r * np.cos(a), r * np.sin(a), z) for r, z in prof] for a in np.linspace(0, 2 * np.pi, n + 1)])
def wheel(spokes):
    """Diameter 1, width 1, the outside towards +z."""
    m = glb.Mesh()
    def add(t, kind, crease=40):
        N, f = glb.soften(t, crease)
        m.add(np.array(t), N, np.array(t)[..., :2] + .5, kind)
    n = 24
    # The tyre: a bead on the rim, a round wall, a shoulder, the tread.
    add(lathe([(.348, .38), (.37, .475), (.415, .5), (.472, .44), (.5, .28), (.5, -.3), (.46, -.46), (.348, -.45)], n), RUBBER, 50)
    add(lathe([(.0, -.30), (.35, -.30)], 14), HOLE)
    if spokes:
        add(lathe([(.325, -.25), (.318, .27), (.345, .425), (.357, .415)], n), RIM, 50)
        add(lathe([(.12, .16), (.13, .06), (.30, .06), (.30, -.02)], 16), DISC, 30)
        s, c = np.sin(.55), np.cos(.55); add([t @ np.array([[c, s, 0], [-s, c, 0], [0, 0, 1]]) for t in slab(.2, .315, -.09, .09, -.06, .15)], DISC, 30)      # the calliper
        for i in range(5):                                    # five pairs, each spoke with a ridge along it
            a = i * 2 * np.pi / 5
            for e in (1, -1):
                def at(r, w, z, turn=0.): b = a + e * turn; return np.array((r * np.cos(b) - w * np.sin(b), r * np.sin(b) + w * np.cos(b), z))
                rows = [[at(r, -w, z - .16, k), at(r, -w * .8, z - .015, k), at(r, 0, z, k), at(r, w * .8, z - .015, k), at(r, w, z - .16, k)] for r, w, z, k in ((.07, .034, .385, .36), (.18, .024, .40, .17), (.27, .023, .385, .16), (.328, .034, .345, .17))]
                add(grid(rows), RIM, 35)
        add(lathe([(0, .415), (.055, .395), (.10, .375), (.105, .20)], 10), RIM, 35)
        for i in range(5): a = (i + .5) * 2 * np.pi / 5; add(lathe_at(.076 * np.cos(a), .076 * np.sin(a), .392, .012), HOLE)
    else:
        add(lathe([(0, .395), (.10, .38), (.125, .345), (.155, .225), (.19, .235), (.285, .19), (.318, .25), (.345, .425), (.357, .415)], n), RIM, 50)
        for i in range(10):
            a = i * np.pi / 5; x, y = .235 * np.cos(a), .235 * np.sin(a); q = np.linspace(0, 2 * np.pi, 9)
            ring = [(x + .026 * np.cos(b) * np.cos(a) - .034 * np.sin(b) * np.sin(a), y + .026 * np.cos(b) * np.sin(a) + .034 * np.sin(b) * np.cos(a), .222 + .012 * (1 - np.cos(b) * .6)) for b in q]
            add([np.array(((x, y, .226), ring[k], ring[k + 1])) for k in range(8)], HOLE)
    return m
def lathe_at(x, y, z, r, n=4): q = np.linspace(0, 2 * np.pi, n + 1); return [np.array(((x, y, z + .002), (x + r * np.cos(a), y + r * np.sin(a), z + .002), (x + r * np.cos(b), y + r * np.sin(b), z + .002))) for a, b in zip(q, q[1:])]
def wheel_far(spokes, level):
    """The same from a distance: 1 with fewer corners, 2 a tyre with a painted rim, 3 a disc with an edge."""
    m = glb.Mesh()
    def add(t, kind, crease=40):
        N, _ = glb.soften(t, crease); m.add(np.array(t), N, np.array(t)[..., :2] + .5, kind)
    n = (0, 14, 10, 8)[level]
    add(lathe([[], [(.345, .40), (.42, .5), (.5, .2), (.5, -.2), (.42, -.5)], [(.345, .40), (.42, .5), (.5, .2), (.5, -.3)], [(.345, .42), (.5, .34), (.5, -.3)]][level], n), RUBBER)
    fan = lambda r, z, k: [np.array(((0, 0, z), (r * np.cos(a), r * np.sin(a), z), (r * np.cos(b), r * np.sin(b), z))) for a, b in zip(np.linspace(0, 2 * np.pi, k + 1), np.linspace(0, 2 * np.pi, k + 1)[1:])]
    if level == 1: add([t[::-1] for t in fan(.42, -.45, 8)], HOLE)
    if level == 3: add(fan(.345, .40, n), RIM)
    elif spokes:
        add(fan(.345, .10, n), HOLE)
        if level == 1: add(lathe([(.30, -.1), (.345, .40)], n), RIM)
        for i in range(5):
            a = i * 2 * np.pi / 5
            c, s = np.cos(a), np.sin(a)
            at = lambda r, w, z: (r * c - w * s, r * s + w * c, z)
            add(grid([[at(0, -.055, .42), at(0, .055, .42)], [at(.345, -.055, .35), at(.345, .055, .35)]]), RIM)
    else:
        add(lathe([(0, .38), (.12, .30), (.27, .20), (.345, .40)] if level == 1 else [(0, .36), (.24, .22), (.345, .40)], n), RIM)
    return m
def hoop_far(level):
    m = glb.Mesh()
    def add(t, kind):
        N, _ = glb.soften(t, 70); m.add(np.array(t), N, np.array(t)[..., :2] + .5, kind)
    n = (0, 16, 12, 8)[level]
    add(lathe([(.455 + .045 * np.cos(a), .135 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 4)], n), RUBBER)
    if level < 3:
        for i in range((0, 8, 6)[level]):
            a = i * 2 * np.pi / (0, 8, 6)[level]
            add(bar((0, 0, 0), (.42 * np.cos(a), .42 * np.sin(a), 0), .008, 3), RIM)
    return m
def hoop():
    """A thin wheel with spokes: diameter 1, tyre 0.09 thick, scaled in z by the view."""
    m = glb.Mesh()
    def add(t, kind):
        N, _ = glb.soften(t, 70); m.add(np.array(t), N, np.array(t)[..., :2] + .5, kind)
    add(lathe([(.455 + .045 * np.cos(a), .135 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 7)], 24), RUBBER)
    add(lathe([(.41, .06), (.395, .0), (.41, -.06)], 24), RIM)
    for i in range(12):
        a = i * np.pi / 6
        add(bar((.05 * np.cos(a + .6), .05 * np.sin(a + .6), .09 * (-1) ** i), (.41 * np.cos(a), .41 * np.sin(a), 0), .006, 3), RIM)
    add(bar((0, 0, -.12), (0, 0, .12), .045, 8), RIM)
    return m


def outward(mesh):
    """Turns triangles that disagree with their normals around."""
    for P, N in zip(mesh.P, mesh.N):
        t, n = P.reshape(-1, 3, 3), N.reshape(-1, 3, 3)
        assert (np.einsum("ij,ij->i", np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), n.sum(1)) >= -1e-9).all()
    return mesh


def main():
    meshes = {n: outward(body(n)) for n in MODELS}
    meshes |= {"tank_hull": outward(tank.hull()), "tank_turret": outward(tank.turret())}
    meshes |= {"wheel_alloy": wheel(True), "wheel_steel": wheel(False), "hoop": hoop()}
    # What is far away: TrafficView draws these instead (assets/models/lods.res has the bodies, tests/pack_lods.gd).
    for k in (1, 2, 3): meshes |= {f"wheel_alloy_{k}": wheel_far(True, k), f"wheel_steel_{k}": wheel_far(False, k), f"hoop_{k}": hoop_far(k)}
    (GAME / "assets/models").mkdir(exist_ok=True)
    glb.save(GAME / "assets/models/vehicles.glb", meshes)
    if "--shapes" in sys.argv: return                    # the paint stays as it is
    layers = [f() for _, f in sheets.LAYERS]
    for name, k in (("bodies", 0), ("bodies_mask", 1), ("bodies_relief", 2)):
        im = Image.new(layers[0][k].mode, (2 * SHEET, ROWS * SHEET))
        for i, l in enumerate(layers): im.paste(l[k], (i % 2 * SHEET, i // 2 * SHEET))
        T = GAME / "assets/textures"
        im.save(T / f"{name}.webp", quality=92, exact=True, method=5, lossless=k == 2)      # colours smeared by the format would be bumps
        if k < 2: im.resize((SHEET, ROWS * SHEET // 2), Image.LANCZOS).save(T / f"{name}_half.webp", quality=90, exact=True, method=5)
        for f, mode in ((name, 2), (name + "_half", 1))[:2 if k < 2 else 1]:
            p = T / f"{f}.webp.import"
            if not p.exists():
                p.write_text((T / ("fine.webp.import" if mode == 2 else "fine_half.webp.import")).read_text().split("[params]")[0].split("[deps]")[0].split("uid=")[0].rstrip() + "\n\n[params]\n\n"
                    + f"compress/mode={mode}\ncompress/high_quality={str(mode == 2).lower()}\ncompress/lossy_quality=0.85\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=2\nslices/vertical={ROWS}\n")
    rows = []
    for n, m in MODELS.items():
        rows.append(f"\t{{ \"{n}\", {[k for k, _ in sheets.LAYERS].index(n)}, {m['L']:g}, {m['W']:g}, {m['front']:g}, {m['back']:g}, {m['wheel']:g} }},")
    (GAME / "core/src/view/models.inc").write_text("// Written by tools/build-models.py: mesh in vehicles.glb, layer of the sheet, length, width, axles in front and behind, wheel radius.\n" + "\n".join(rows) + "\n")


if __name__ == "__main__": main()
