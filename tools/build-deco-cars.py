#!/usr/bin/env python3
"""Builds the vehicles of Nocturne:  python3 tools/build-deco-cars.py [--shapes] [names]  (needs numpy, Pillow and bpy)

The shapes are in tools/models/deco.py, the paint in tools/models/deco_sheets.py, both on top of what the vehicles of
today use. Only a world of that era loads any of it (scripts/traffic/traffic_view.gd). Writes
  godot/assets/models/vehicles_deco.glb       one mesh per body and three for the distance (<name>_1 to _3), a wheel
  godot/assets/textures/deco_bodies.webp, deco_bodies_mask.webp, deco_bodies_relief.webp, and the first two at half size
  godot/core/src/view/models_deco.inc         measures of the bodies for the C++ side, in the order of models.inc"""
import importlib.util, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "models"))
import deco, deco_sheets, glb, refine
from shapes import SHEET
spec = importlib.util.spec_from_file_location("build_models", HERE / "build-models.py"); base = importlib.util.module_from_spec(spec); spec.loader.exec_module(base)
GAME = HERE.parent / "godot"
ROWS = 7                                   # of the sheets, two layers each
# The pools of the game (models.inc), the body that Nocturne puts there, its layer on the sheet.
POOLS = [("sedan", "saloon", 0), ("hatch", "short", 1), ("estate", "taxi", 2), ("suv", "load", 3), ("coupe", "coupe", 4), ("van", "van", 6), ("bus", "bus", 7), ("cab", "cab", 8), ("tram", "tram", 9),
         ("saloon80", "tram_mid", 11), ("wagon80", "bike", 12), ("coupe70", "saloon", 0), ("compact70", "police", 5)]
# By distance: triangles of the shell, share of those of what sticks out, and how large that has to be, in m.
FAR = [(None, 1, 0), (560, .5, .10), (230, .3, .28), (110, .25, .6)]
WALL = 4                                   # a kind of wheel.gdshader: the white wall


def patch(name): return ((deco.PATCH[name] + .5) * 128 / SHEET, (SHEET - 12) / SHEET)
def extras(s):
    """(triangles, patch): chrome, lamps, mirrors."""
    out = []; lump, bar, slab = base.ellipsoid, base.bar, base.slab; f = s.fit
    def both(t, p): out.append((t, p)); m = np.array([1, 1, -1]); out.append(([(q * m)[::-1] for q in t], p))
    if s.kind == "car":
        nose, cx, clen = s.nose, s.cab[0], s.cab[1]; at = lambda x, y, z: np.array((x, y, z)) * f
        # The grille: a dark core, chrome bars in a fan, high and narrow.
        out.append((lump(at(nose - .17, .66, 0), np.array((.165, .37, .33)) * f, 12, 6), "black"))
        for k in range(-5, 6):
            z, h = k * .058, .68 * (1 - (abs(k) / 7.0) ** 2); x = nose - .030 - .11 * (abs(k) / 5) ** 2; a, b = at(x - .05, .36, z - .017), at(x + .03, .36 + h, z + .017)
            out.append((slab(a[0], b[0], a[1], b[1], a[2], b[2], .5), "chrome"))
        out.append((bar(at(nose - .30, 1.10, 0), at(nose - .02, 1.075, 0), .016, 6), "chrome")); out.append((slab(*at(nose - .42, 0, 0)[:1], *at(nose - .20, 0, 0)[:1], 1.07 * f[1], 1.145 * f[1], -.008, .008), "chrome"))
        lamp = at(s.wb[0] + .59, .80, .66)
        both(lump(lamp, (.17, .118, .118), 12, 7, .0), "chrome"); both(lump(lamp + (.105, 0, 0), (.085, .100, .100), 12, 6, .0), "lamp"); both(bar(lamp + (-.02, -.18, .0), lamp, .03), "chrome")
        both(lump(at(s.wb[1] - s.wing[1] - .02, .66, .72), (.05, .075, .045), 8, 5, 0), "red"); both(lump(at(s.wb[1] - s.wing[1] + .02, .66, .72), (.06, .09, .058), 8, 5, 0), "chrome")
        for e in (nose + .05, -nose - .03):
            out.append((lump(at(e, .42, 0), (.045, .062, s.W / 2 - .03), 12, 6, .55), "chrome")); both(lump(at(e + np.sign(e) * .02, .44, .34), (.05, .11, .035), 8, 5, .3), "chrome")
        x = cx + clen - .30; both(lump(at(x, 1.10, .86), (.03, .065, .065), 8, 5, 0), "chrome"); both(bar(at(x - .02, 1.02, .70), at(x, 1.09, .84), .012, 4), "chrome")
        if s.name == "police":
            p = at(cx + clen - .12, 1.16, -.80); out.append((lump(p, (.10, .085, .085), 10, 6, 0), "chrome")); out.append((lump(p + (.06, 0, 0), (.055, .073, .073), 10, 5, 0), "lamp")); out.append((bar(p + (0, -.16, .1), p, .014, 5), "chrome"))
            out.append((lump(at(cx + .35, .86 + s.cab[3], 0), (.13, .035, .13), 10, 4, 0), "chrome"))
    elif s.kind == "bus":
        l, tram = s.L / 2, s.name != "bus"
        if s.nose:
            x = l - .03; out.append((lump((x, 1.02, 0), (.13, .20, .20), 14, 8, 0), "chrome")); out.append((lump((x + .07, 1.02, 0), (.09, .165, .165), 14, 6, 0), "lamp"))
            for k in range(-4, 5): h = .30 * (1 - (abs(k) / 6) ** 2); out.append((slab(l - .24 - .012 * k * k, l - .03 - .012 * k * k, .58 - h / 2, .58 + h / 2, k * .075 - .016, k * .075 + .016, .5), "chrome"))
            out.append((slab(l - 1.75, l - .95, s.H - .12, s.H + .05, -.03, .03, .8), "chrome"))
            if not tram: out.append((lump((l - .14, .42, 0), (.12, .07, 1.05), 14, 6, .5), "chrome"))
            both(bar((l - 1.05, 2.45, 1.02), (l - .7, 2.35, 1.26), .018, 5), "chrome"); both(slab(l - .73, l - .68, 2.0, 2.38, 1.19, 1.33), "chrome")
        if s.tail:
            both(lump((-l + .24, 1.0, .74), (.10, .10, .07), 8, 5, 0), "red"); out.append((lump((-l + .05, .42, 0), (.10, .07, 1.0), 12, 6, .5), "chrome")); out.append((slab(-l + 1.1, -l + 2.7, s.H - .30, s.H + .06, -.025, .025, .8), "paint"))
        elif tram: both(lump((-l - .0, .95, .85), (.05, .09, .07), 8, 5, 0), "red")
        if tram: out.append((slab(-3.6, 2.6, s.H - .04, s.H + .14, -.62, .62), "black"))
    elif s.kind == "cab":
        for k in range(-4, 5): h = .95 * (1 - (abs(k) / 6.2) ** 2); x = 1.10 - .012 * k * k; out.append((slab(x - .10, x + .02, .58, .58 + h, k * .072 - .018, k * .072 + .018, .5), "chrome"))
        both(lump((.86, 1.02, .88), (.20, .15, .15), 12, 7, 0), "chrome"); both(lump((.98, 1.02, .88), (.10, .128, .128), 12, 6, 0), "lamp"); out.append((lump((1.13, .46, 0), (.05, .10, 1.12), 14, 6, .55), "chrome"))
        both(bar((.72, 2.3, 1.0), (.86, 2.2, 1.3), .016, 5), "chrome"); both(slab(.84, .89, 1.95, 2.32, 1.2, 1.38), "chrome"); out.append((slab(-.55, .35, 2.90, 3.06, -.05, .05, .8), "chrome")); both(bar((-1.06, 1.0, .9), (-1.06, 3.25, .9), .06, 8), "chrome")
        both(slab(-2.5, -1.3, .55, .98, .78, 1.15), "black")
    elif s.kind == "load":
        both(lump((-2.86, .98, .96), (.07, .10, .07), 8, 5, 0), "red"); out.append((lump((-2.96, .74, 0), (.05, .08, 1.12), 12, 6, .55), "chrome")); both(slab(.55, 2.9, .68, 1.02, 1.02, 1.12), "black")
    elif s.kind == "bike":
        out.append((lump((.74, .90, 0), (.13, .095, .095), 12, 7, 0), "chrome")); out.append((lump((.82, .90, 0), (.06, .080, .080), 12, 5, 0), "lamp")); out.append((lump((-1.05, .62, 0), (.035, .05, .04), 8, 5, 0), "red"))
        both(bar((.25, .36, .14), (-.20, .30, .17), .028), "chrome"); both(bar((-.20, .30, .17), (-.95, .30, .17), .038, 8), "chrome"); both(bar((.55, .95, .06), (.38, 1.03, .10), .022), "chrome"); out.append((slab(.40, .62, .895, .93, -.012, .012, .5), "chrome"))
        both(slab(-.14, .30, .27, .30, .14, .30), "black")
    return out


def body(s, level=0):
    m = glb.Mesh(); shell, share, least = FAR[level]; k = {"bus": 1.0, "cab": .8, "load": .6, "bike": .6}.get(s.kind, 1.)
    P, N, uv, floor, off = refine.body(s, int(shell * k) if shell else None); uv[floor] = patch("black"); m.add(P, N, uv, np.where(floor, 1, 0)); n = len(P)
    for t, p in extras(s):
        if level:
            size = np.ptp(np.reshape(t, (-1, 3)), axis=0)
            if np.linalg.norm(size) < least or np.sort(size)[1] < .012 * level: continue
            t = refine.part(t, share)
        N, _ = glb.soften(t, 50); m.add(np.array(t), N, np.broadcast_to(patch(p), (len(t), 3, 2)), 0)
    if not level: print(f"  {s.name}: shell {n}, off by {off[0]:.1f} mm", flush=True)
    return m
def wheel(level=0):
    """White walls, a smooth cover of chrome with two rings."""
    m = glb.Mesh(); n = (26, 14, 10, 8)[level]
    def add(t, kind, crease=50): N, _ = glb.soften(t, crease); m.add(np.array(t), N, np.array(t)[..., :2] + .5, kind)
    L = base.lathe
    if level == 0: add(L([(.315, .36), (.33, .46), (.345, .48)], n), 0); add(L([(.345, .48), (.40, .50), (.445, .485)], n), WALL); add(L([(.445, .485), (.485, .42), (.5, .26), (.5, -.3), (.46, -.46), (.33, -.45)], n), 0); add(L([(0, -.3), (.33, -.3)], 14), 2)
    else: add(L([(.33, .44), (.445, .47)], n), WALL); add(L([(.445, .47), (.5, .24), (.5, -.3)] + ([(.42, -.5)] if level == 1 else []), n), 0)
    add(L(([(.325, .44), (.315, .40), (.27, .36), (.255, .40), (.19, .44), (.18, .40), (.16, .42), (.09, .54), (0, .57)] if level == 0 else [(.33, .44), (.27, .36), (.17, .42), (0, .56)] if level == 1 else [(.33, .44), (0, .50)])[::-1], n), 1, 35)
    return m


K = None
def shapes():
    global K
    K = K or deco.build(); return K
def one_body(a): return base.outward(body(shapes()[a[0]], a[1]))
def one_sheet(i): return deco_sheets.layers(shapes())[i]()
def main():
    only = [a for a in sys.argv[1:] if not a.startswith("-")]
    with ProcessPoolExecutor(4) as pool:
        names = list(dict.fromkeys(b for _, b, _ in POOLS if not only or b in only)); jobs = [(b, l) for b in names for l in range(4)]
        made = dict(zip(jobs, pool.map(one_body, jobs)))
        meshes = {p + (f"_{l}" if l else ""): made[b, l] for p, b, _ in POOLS if b in names and p != "coupe70" for l in range(4)}
        meshes |= {"wheel" + (f"_{l}" if l else ""): wheel(l) for l in range(4)}
        glb.save(GAME / "assets/models/vehicles_deco.glb", meshes)
        s = shapes(); rows = [f"\t{{ \"{p}\", {i}, {s[b].L:g}, {s[b].W:g}, {s[b].front:.3g}, {s[b].back:.3g}, {s[b].wheel:g} }},      // {b}" for p, b, i in POOLS]
        (GAME / "core/src/view/models_deco.inc").write_text("// Written by tools/build-deco-cars.py: as models.inc, for the vehicles of Nocturne.\n" + "\n".join(rows) + "\n")
        if "--shapes" in sys.argv: return
        layers = list(pool.map(one_sheet, range(len(deco_sheets.layers(s)))))
    T = GAME / "assets/textures"
    for name, k in (("deco_bodies", 0), ("deco_bodies_mask", 1), ("deco_bodies_relief", 2)):
        im = Image.new(layers[0][k].mode, (2 * SHEET, ROWS * SHEET), (128, 128, 128) if k == 2 else 0)
        for i, l in enumerate(layers): im.paste(l[k], (i % 2 * SHEET, i // 2 * SHEET))
        im.save(T / f"{name}.webp", quality=92, exact=True, method=5, lossless=k == 2)
        if k < 2: im.resize((SHEET, ROWS * SHEET // 2), Image.LANCZOS).save(T / f"{name}_half.webp", quality=90, exact=True, method=5)
        for f, src in ((name, name.replace("deco_", "")), (name + "_half", name.replace("deco_", "") + "_half"))[:2 if k < 2 else 1]:
            p = T / f"{f}.webp.import"
            if not p.exists(): p.write_text((T / f"{src}.webp.import").read_text().split("[params]")[0].split("[deps]")[0].split("uid=")[0].rstrip() + "\n\n[params]\n" + (T / f"{src}.webp.import").read_text().split("[params]")[1].replace("slices/vertical=8", f"slices/vertical={ROWS}"))


if __name__ == "__main__": main()
