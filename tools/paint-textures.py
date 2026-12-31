#!/usr/bin/env python3
"""Paints the surfaces of the Godot game and packs them:  python3 tools/paint-textures.py

Compiles and runs tools/paint/paint.cpp (needs g++ or clang++ and Pillow) and writes to
godot/assets/textures/
  fine.webp, mid.webp            sheets of 1024 and 512 px layers, colour plus height in alpha
  fine_half.webp, mid_half.webp  the same at half the size (phones, browsers, TEXTURES: PLAIN)
  macro.png                      patches, stains, grit and flaking over large areas, one per channel
  surfaces.json                  what each painted material is made of (read by materials.gd)
Props and decals come from the web edition's painters (tools/bake-textures.mjs, which leaves
them in tools/paint/props.webp); they become the last layers of the mid sheet. The posters of
tools/make-ads.mjs become the last ones of the fine sheet.
"""
import json, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "godot/assets/textures"
Image.MAX_IMAGE_PIXELS = None
PLAIN, GROUND, FACADE, ROOF, TILES, LEAVES, WATER, PROP, LOOSE, POSTER = range(10)


def two(n): return [n + "_a", n + "_b"]
def even(ch):
    """The same picture with all brightnesses equally common: thresholds in the shader are shares."""
    order = np.argsort(np.asarray(ch, np.float32).ravel() + np.random.default_rng(1).random(ch.width * ch.height), kind="stable")
    v = np.empty(order.size, np.uint8); v[order] = np.arange(order.size) * 256 // order.size
    return Image.fromarray(v.reshape(ch.height, ch.width))


HOUSE = ["ground_house", "ground_shop_a", "ground_shop_b"]
ROOFS = ["roof_felt", "roof_gravel", "roof_membrane", "roof_slabs", "roof_felt", "roof_gravel", "roof_green", "roof_sheet"]
# material: kind, layers, mean colour (None: as painted), relief in m, macro variation, and for
# facades what the walls are (0 mild, 1 plaster, 2 sheet metal, 3 office).
RECIPES = {
    "road": (LOOSE, two("road"), "#72757a", 0.014, 0.25),
    "road_residential": (LOOSE, two("road_old"), "#717572", 0.016, 0.3),
    "road_commercial": (LOOSE, two("road"), "#696e76", 0.014, 0.25),
    "road_industrial": (GROUND, two("road_yard"), "#77736d", 0.017, 0.3),
    "road_sett": (PLAIN, ["sett"], "#6c6762", 0.03, 0.25),
    "road_unpaved": (PLAIN, ["gravel"], "#857660", 0.02, 0.35),
    "sidewalk": (GROUND, two("walk_slab"), "#a3a19c", 0.018, 0.2),
    "sidewalk_commercial": (GROUND, two("walk_granite"), "#b5a88f", 0.016, 0.2),
    "sidewalk_residential": (GROUND, two("walk_block"), "#868a7a", 0.016, 0.25),
    "sidewalk_industrial": (GROUND, two("walk_plate"), "#888783", 0.020, 0.25),
    "curb": (PLAIN, ["granite"], "#b9b7b2", 0.006, 0.1),
    "curbstone": (PLAIN, ["kerb"], "#b3b0a9", 0.014, 0.25),
    "edging": (PLAIN, ["edging"], "#9d9a94", 0.014, 0.25),
    "ad_poster": (POSTER, ["ad_4", "ad_5", "ad_6"], None, 0, 0),
    "ad_board": (POSTER, ["ad_0", "ad_1", "ad_2", "ad_3"], None, 0, 0),
    "path_paved": (PLAIN, ["pavers"], "#978c84", 0.018, 0.25),
    "footpath": (PLAIN, ["arcs"], "#a5a29b", 0.022, 0.25),
    "path_unpaved": (PLAIN, ["gravel"], "#a08b69", 0.02, 0.35),
    "cycleway": (LOOSE, two("road"), "#8a4a43", 0.008, 0.2),
    "bus_lane": (LOOSE, two("road"), "#7a3c34", 0.008, 0.2),
    "steps": (PLAIN, ["steps"], "#8d8b87", 0.03, 0.1),
    "ballast": (PLAIN, ["ballast"], "#7a736a", 0.06, 0.2),
    "lu_railway": (PLAIN, ["ballast"], "#776f65", 0.06, 0.3),
    "sleeper": (PLAIN, ["wood"], "#6f6255", 0.015, 0.1),
    "bridge": (PLAIN, ["bridge"], "#8c8983", 0.015, 0.2),
    "parapet": (PLAIN, ["concrete"], "#84827d", 0.008, 0.2),
    "wall": (LEAVES, ["stonewall"], "#9a9184", 0.05, 0.2),
    "ground": (LOOSE, two("grass"), "#5f7350", 0.05, 0.5),
    "grass": (LOOSE, two("grass"), "#63843f", 0.05, 0.5),
    "forest_floor": (LOOSE, ["forest", "grass_b"], "#4f5636", 0.05, 0.5),
    "farmland": (PLAIN, ["field"], "#857648", 0.10, 0.5),
    "sand": (PLAIN, ["sand"], "#d2c294", 0.03, 0.2),
    "playground": (PLAIN, ["sand"], "#c2aa82", 0.02, 0.2),
    "pitch": (PLAIN, ["turf"], "#4f8f45", 0.03, 0.2),
    "water": (WATER, ["waves"], "#35627d", 0.10, 0.2),
    "sea": (WATER, ["waves"], "#27506d", 0.25, 0.2),
    "foliage": (LEAVES, ["leaves_a", "leaves_b", "leaves_c", "leaves_a"], None, 0.12, 0.2),
    "foliage_conifer": (LEAVES, ["needles"], None, 0.12, 0.2),
    "hedge": (LEAVES, ["hedge"], None, 0.08, 0.2),
    "trunk": (LEAVES, ["bark"], "#5a4a3a", 0.04, 0.1),
    "lu_urban": (GROUND, two("lot_slab"), "#7d7b75", 0.022, 0.35),
    "lu_residential": (GROUND, two("lot_brick"), "#8a857b", 0.016, 0.35),
    "lu_military": (GROUND, two("lot_concrete"), "#6f7062", 0.022, 0.35),
    "lu_education": (GROUND, two("lot_school"), "#8f8a7f", 0.017, 0.3),
    "lu_civic": (GROUND, two("lot_ashlar"), "#959084", 0.019, 0.3),
    "lu_industrial": (LOOSE, two("lot_yard"), "#73716b", 0.016, 0.4),
    "lu_commercial": (GROUND, two("lot_clinker"), "#9d9484", 0.016, 0.3),
    "lu_retail": (GROUND, two("lot_cobble"), "#988c80", 0.022, 0.3),
    "roof_flat": (ROOF, ROOFS, None, 0.012, 0.25),
    "roof_red": (TILES, ["tiles_red"] * 5 + ["tiles_old"] * 3, None, 0.04, 0.25),
    "chimney": (LEAVES, ["pavers"], "#8f4a36", 0.012, 0.3),
    "roof_tiles": (TILES, ["tiles_red", "tiles_brown", "tiles_slate", "tiles_red", "tiles_grey", "tiles_old", "tiles_brown", "tiles_seam"], None, 0.04, 0.2),
    "facade_residential": (FACADE, ["res_plain", "res_old", "res_shutter", "res_balcony"] + HOUSE, None, 0.05, 0.12, 1),
    "facade_brick": (FACADE, ["brick_red", "brick_yellow", "brick_red", "res_old"] + HOUSE, None, 0.05, 0.12, 0),
    "facade_brick_dark": (FACADE, ["dark_strip", "dark_loft", "dark_loft", "dark_strip"] + ["dark_loft"] * 3, None, 0.05, 0.12, 0),
    "facade_concrete": (FACADE, ["conc_ribbon", "conc_panel", "res_balcony", "conc_panel"] + HOUSE, None, 0.05, 0.15, 0),
    "facade_commercial": (FACADE, ["office_glass", "office_stone", "office_metal", "office_glass"] + ["ground_shop_b", "ground_shop_a", "ground_shop_b"], None, 0.05, 0.08, 3),
    "facade_industrial": (FACADE, ["shed_sheet", "shed_panel", "shed_sheet", "shed_panel"] + ["shed_panel"] * 3, None, 0.05, 0.15, 2),
}
# What the map asks for by name (core/src/gen/walls.cpp). Of these and of some above there are versions in every colour of PALETTE.
OLD = ["ground_stone", "ground_shop_a", "ground_shop_b"]
RECIPES |= {
    "facade_masonry": (FACADE, ["brick_red", "brick_yellow"] * 2 + HOUSE, None, 0.05, 0.12, 0),
    "facade_timber": (FACADE, ["timber"] * 4 + HOUSE, None, 0.05, 0.12, 0),
    "facade_stone": (FACADE, ["ashlar"] * 4 + OLD, None, 0.05, 0.12, 0),
    "facade_wood": (FACADE, ["boards"] * 4 + ["boards"] + HOUSE[1:], None, 0.05, 0.12, 1),
    "facade_modern": (FACADE, ["modern"] * 4 + ["modern"] + HOUSE[1:], None, 0.05, 0.08, 0),
    "facade_stucco": (FACADE, ["stucco"] * 4 + OLD, None, 0.05, 0.12, 1),
    "facade_glass": (FACADE, ["office_glass"] * 4 + ["ground_shop_b", "ground_shop_a", "ground_shop_b"], None, 0.05, 0.08, 3),
    "facade_metal": (FACADE, ["office_metal"] * 4 + ["ground_shop_b", "ground_shop_a", "ground_shop_b"], None, 0.05, 0.08, 3),
    "roof_pan": (TILES, ["tiles_red"] * 8, None, 0.04, 0.25),
    "roof_slate": (TILES, ["tiles_slate"] * 8, None, 0.03, 0.2),
    "roof_metal": (TILES, ["tiles_seam"] * 8, None, 0.03, 0.2),
    "roof_grass": (ROOF, ["roof_green"] * 8, None, 0.03, 0.3),
}
for _k, _c in {"red": "#8c3a2c", "blue": "#33587f", "green": "#386a50", "orange": "#b26a34", "grey": "#74797c"}.items():
    RECIPES["container_" + _k] = (PLAIN, ["ribs"], _c, 0.05, 0.15)
RECIPES["canopy"] = (PLAIN, ["ribs"], "#a0a7a8", 0.05, 0.15)
TILE = {"road_unpaved": 3, "pitch": 9, "farmland": 6, "water": 9, "sea": 20, "container": 2.5, "canopy": 4}   # m per tile, else as painted


def tone(im):
    """How light the wall between the windows is: height 0.47 to 0.74, see surface.gdshaderinc."""
    a = np.asarray(im, np.float32) / 255
    c = np.where(a[..., :3] <= 0.04045, a[..., :3] / 12.92, ((a[..., :3] + 0.055) / 1.055) ** 2.4) @ np.array([0.3, 0.6, 0.1])
    on = (a[..., 3] > 0.47) & (a[..., 3] < 0.74)
    return round(float(c[on].mean()) if on.mean() > 0.03 else 0.3, 4)


def linear(h):
    f = lambda s: s / 12.92 if s <= 0.04045 else ((s + 0.055) / 1.055) ** 2.4
    return [f(int(h[i:i + 2], 16) / 255) for i in (1, 3, 5)]


def main():
    props_png, props = HERE / "paint/props.png", HERE / "paint/props.webp"
    if props_png.exists():          # fresh from bake-textures.mjs
        Image.open(props_png).save(props, quality=92, alpha_quality=95, method=5, exact=True)
        props_png.unlink()
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp) / "paint"
        cc = shutil.which("g++") or shutil.which("clang++") or sys.exit("no C++ compiler")
        subprocess.run([cc, "-std=c++17", "-O3", "-ffast-math", "-pthread", str(HERE / "paint/paint.cpp"), "-o", str(exe)], check=True)
        rows = [r.split() for r in subprocess.run([exe, tmp], check=True, capture_output=True, text=True).stdout.splitlines()]
        info, sheets = {}, {"fine": [], "mid": []}
        for name, size, r, g, b, tile in rows:
            if name == "macro":
                m = Image.frombytes("RGBA", (int(size),) * 2, (Path(tmp) / "macro.raw").read_bytes())
                Image.merge("RGBA", [even(c) for c in m.split()]).save(OUT / "macro.png", optimize=True)
                continue
            sheet = "fine" if size == "1024" else "mid"
            info[name] = (sheet, len(sheets[sheet]), [float(r), float(g), float(b)], float(tile))
            sheets[sheet].append(Image.frombytes("RGBA", (int(size),) * 2, (Path(tmp) / (name + ".raw")).read_bytes()))
    ads = Image.open(HERE / "paint/ads.png").convert("RGB")
    for k in range(7):
        t = ads.crop((k % 4 * 1024, k // 4 * 1024, k % 4 * 1024 + 1024, k // 4 * 1024 + 1024)); t.putalpha(140)
        info[f"ad_{k}"] = ("fine", len(sheets["fine"]), [1, 1, 1], 1.0); sheets["fine"].append(t)
    first_prop = len(sheets["mid"])
    P = Image.open(props).convert("RGBA")
    for k in range(P.width // 512 * (P.height // 512)):
        sheets["mid"].append(P.crop((k % 8 * 512, k // 8 * 512, k % 8 * 512 + 512, k // 8 * 512 + 512)))

    # The fronts of the street furniture, tools/make-street.mjs; materials.json knows them as layers 48 and up.
    assert len(sheets["mid"]) - first_prop == 48
    street = Image.open(HERE / "paint/street.png").convert("RGBA")
    for k in range(7):
        t = street.crop((k % 4 * 512, k // 4 * 512, k % 4 * 512 + 512, k // 4 * 512 + 512)); t.putalpha(140); sheets["mid"].append(t)
    # Graffiti and posters for the walls, tools/make-graffiti.mjs: four to a layer, alpha is where they are.
    tags = len(sheets["mid"])
    walls = Image.open(HERE / "paint/graffiti.png").convert("RGBA")
    for k in range(4): sheets["mid"].append(walls.crop((k % 2 * 512, k // 2 * 512, k % 2 * 512 + 512, k // 2 * 512 + 512)))

    jobs = []
    for name, cols, rows_, size in (("fine", 8, 9, 1024), ("mid", 8, 12, 512)):
        assert len(sheets[name]) <= cols * rows_, (name, len(sheets[name]))
        for suffix, s in (("", size), ("_half", size // 2)):
            jobs.append((name + suffix, sheets[name], cols, rows_, s))

    def pack(job):
        name, layers, cols, rows_, s = job
        im = Image.new("RGBA", (cols * s, rows_ * s), (0, 0, 0, 255))
        for k, t in enumerate(layers):
            im.paste(t if t.width == s else t.resize((s, s), Image.BOX), (k % cols * s, k // cols * s))
        im.save(OUT / (name + ".webp"), quality=84, alpha_quality=75, method=4, exact=True)
        # Desktop sheets stay compressed on the graphics card (S3TC); the half ones work everywhere.
        imp = OUT / (name + ".webp.import")
        if not imp.exists():
            imp.write_text(f'[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode={1 if "half" in name else 2}\n'
                           f'compress/high_quality=false\ncompress/lossy_quality=0.85\ncompress/hdr_compression=1\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal={cols}\nslices/vertical={rows_}\n')
        return f"{name}: {len(layers)} layers of {s} px, {os.path.getsize(OUT / (name + '.webp')) / 1e6:.1f} MB"
    with ThreadPoolExecutor(4) as ex:
        for line in ex.map(pack, jobs): print(line)

    table = {}
    for key, (kind, layers, colour, relief, macro, *wall) in RECIPES.items():
        used = [info[n] for n in layers]
        assert len({u[0] for u in used}) == 1, key
        mean = [sum(u[2][i] for u in used) / len(used) for i in range(3)]
        tile = 3 if kind == FACADE else next((v for k, v in TILE.items() if key.startswith(k)), used[0][3])
        table[key] = {"kind": kind, "sheet": used[0][0], "layers": [u[1] for u in used], "tile": tile, "relief": relief, "macro": macro, "wall": wall[0] if wall else 0,
                      "color": [round(a / b, 4) for a, b in zip(linear(colour), mean)] if colour else [1, 1, 1]}
        if kind == FACADE: table[key]["tones"] = [tone(sheets["fine"][u[1]]) for u in used]
        elif key.startswith("roof_"): table[key]["mean"] = [round(m, 4) for m in mean]
    (OUT / "surfaces.json").write_text(json.dumps({"first_prop": first_prop, "prop_kind": PROP, "tags": tags, "materials": table}).replace('}, "', '},\n"') + "\n")


main()
