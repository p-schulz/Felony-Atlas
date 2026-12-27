#!/usr/bin/env python3
"""The pictures a shop wants (Steam's sizes of December 2026), from the running game.

    python3 tools/make-store-art.py            takes the pictures, then puts the name on them
    python3 tools/make-store-art.py --compose  only the second half, with the pictures in build/store

Needs Pillow and numpy, Godot 4.8 as `godot` or in $GODOT, and a screen as large as the largest
picture (on a server: xvfb-run -s "-screen 0 3900x2300x24"). What is in the pictures: godot/tests/art.gd.
Results: docs/store."""
import os, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RAW, OUT = ROOT / "build/store", ROOT / "docs/store"

# scene: seconds until the picture, then for each picture its size and the camera (see art.gd)
SCENES = {
    "walk": (3.0, {
        "main": ("2464x1412", "4.4,0.5,0.7,0,1.0,1.3,36"),
        "header": ("1840x860", "3.6,0.5,0.9,0,0.95,1.42,28"),
        "hero": ("3840x1240", "4.0,0.6,0.95,0,0.5,1.5,25"),
        "tall": ("1200x1800", "3.5,0.1,0.75,0,0.05,1.75,50"),
        "face": ("1024x1024", "1.35,0.25,1.5,0,-0.03,1.62,27"),
    }),
    "jump": (2.5, {
        "main": ("2464x1412", "7,-5.0,-1.0,0,0.3,0.7,46"),
        "header": ("1840x860", "7,-5.0,-1.0,0,1.3,0.1,31"),
        "hero": ("3840x1240", "7,-5.0,-1.0,0,0.5,0.55,28"),
        "tall": ("1200x1800", "7.4,-4.8,-1.1,0,0,1.9,54"),
    }),
    "city": (1.5, {"wide": ("2876x1620", "-150,-60,60,150,170,4,42")}),
    "logo": (0.0, {"name": ("2560x760", "")}),
}
VERSIONS = {"a": "walk", "b": "jump"}


def take():
    RAW.mkdir(parents=True, exist_ok=True)
    godot = os.environ.get("GODOT", "godot")
    for scene, (secs, pics) in SCENES.items():
        args = [f"pic={RAW}/{scene}_{n}.png:{size}" + (f":{eye}" if eye else "") for n, (size, eye) in pics.items()]
        print("taking", scene, flush=True)
        subprocess.run([godot, "--path", str(ROOT / "godot"), "--fixed-fps", "20", "res://tests/art.tscn", "--", f"scene={scene}", f"secs={secs}", *args],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def shot(name): return Image.open(RAW / f"{name}.png").convert("RGB")


def fill(im, w, h, x=0.5, y=0.5):
    """Cuts to the shape and scales to the size; x, y: which part stays."""
    k = min(im.width / w, im.height / h)
    cw, ch = w * k, h * k
    left, top = (im.width - cw) * x, (im.height - ch) * y
    return im.resize((w, h), Image.LANCZOS, box=(left, top, left + cw, top + ch))


# ---------- the name ----------
def noise(w, h, cell, seed):
    r = np.random.default_rng(seed).random((max(2, round(h / cell)), max(2, round(w / cell))))
    return np.asarray(Image.fromarray((r * 255).astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255


def worn(im, seed=3):
    """Flakes off, in patches: small enough to stay readable at 184 pixels."""
    w, h = im.size
    where = noise(w, h, h / 2.2, seed)
    grain = 0.5 * noise(w, h, h / 26, seed + 1) + 0.32 * noise(w, h, h / 60, seed + 2) + 0.18 * noise(w, h, h / 130, seed + 3)
    keep = 1 - np.clip((grain + 0.30 * where - 0.81) * 26, 0, 0.9)
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] * keep).astype("uint8")
    return Image.fromarray(a, "RGBA")


def name(stacked):
    raw = Image.open(RAW / "logo_name.png").convert("RGBA")
    letters, stroke = raw.crop((0, 0, 2560, 460)), raw.crop((0, 470, 2560, 560))
    stroke = stroke.crop(stroke.getbbox())
    if not stacked:
        o = letters.crop(letters.getbbox())
        rows = [o]
    else:                       # FELONY over ATLAS, both as wide
        gap = 1405
        rows = [q.crop(q.getbbox()) for q in (letters.crop((0, 0, gap, 460)), letters.crop((gap, 0, 2560, 460)))]
        rows = [q.resize((1400, round(q.height * 1400 / q.width)), Image.LANCZOS) for q in rows]
    w = rows[0].width
    between = round(rows[0].height * 0.09)
    line = stroke.resize((w, round(stroke.height * (1.0 if not stacked else 0.95))), Image.LANCZOS)
    out = Image.new("RGBA", (w, sum(q.height + between for q in rows) + between // 2 + line.height))
    y = 0
    for i, q in enumerate(rows):
        out.alpha_composite(worn(q, 3 + i * 10), (0, y)); y += q.height + between
    out.alpha_composite(line, (0, y + between // 2))
    return out


def put(im, stacked, box, x=0.5, y=0.5, shade=0.75):
    """The name inside box (left, top, right, bottom as shares of the picture), on a soft shadow."""
    im = im.convert("RGBA")
    W, H = im.size
    l, t, r, b = box[0] * W, box[1] * H, box[2] * W, box[3] * H
    n = name(stacked)
    k = min((r - l) / n.width, (b - t) / n.height)
    n = n.resize((round(n.width * k), round(n.height * k)), Image.LANCZOS)
    at = (round(l + (r - l - n.width) * x), round(t + (b - t - n.height) * y))
    solid = Image.new("L", (W, H))
    ImageDraw.Draw(solid).bitmap(at, n.getchannel("A").point(lambda v: 255 if v > 40 else 0), 255)
    solid = solid.filter(ImageFilter.MaxFilter(3))
    for r_, how in ((n.height * 0.35, shade), (n.height * 0.05, 1.0), (max(1.0, n.height * 0.012), 1.0)):
        s = solid.filter(ImageFilter.GaussianBlur(r_)).point(lambda v: min(255, round(v * 1.5 * how)))
        im = Image.composite(Image.new("RGBA", (W, H), (8, 5, 16, 255)), im, s)
    im.alpha_composite(n, at)
    return im.convert("RGB")


def dim(im, left=0.0, top=0.0, bottom=0.0):
    """Darker towards an edge, where the name stands."""
    w, h = im.size
    x, y = np.linspace(0, 1, w)[None, :, None], np.linspace(0, 1, h)[:, None, None]
    k = (1 - left * np.clip(1 - x / 0.6, 0, 1)) * (1 - top * np.clip(1 - y / 0.5, 0, 1)) * (1 - bottom * np.clip((y - 0.55) / 0.45, 0, 1))
    return Image.fromarray((np.asarray(im) * k + np.array([14, 8, 26]) * (1 - k)).astype("uint8"))


# ---------- icons ----------
def pin(size=1024):
    """The mark of the game: a pin on its map, painted, not printed."""
    s = size / 256
    im = Image.new("RGB", (size, size), (24, 22, 32))
    d = ImageDraw.Draw(im)
    for q in ((60, -10, 82, 266), (-10, 185, 266, 208)): d.rectangle([v * s for v in q], fill=(92, 88, 104))
    d.polygon([(v[0] * s, v[1] * s) for v in ((-10, 176), (266, 44), (266, 74), (-10, 206))], fill=(92, 88, 104))
    for i in range(12): d.rectangle([69.5 * s, (i * 24 - 8) * s, 72.5 * s, (i * 24 + 5) * s], fill=(190, 180, 160))
    shadow = Image.new("L", im.size)
    shape = Image.new("L", im.size)
    for m, dx in ((shape, 0), (shadow, 9)):
        e = ImageDraw.Draw(m)
        e.ellipse([(74 + dx) * s, (24 + dx) * s, (206 + dx) * s, (156 + dx) * s], fill=255)
        e.polygon([((79 + dx) * s, (118 + dx) * s), ((201 + dx) * s, (118 + dx) * s), ((140 + dx) * s, (236 + dx) * s)], fill=255)
    im = Image.composite(Image.new("RGB", im.size, (6, 4, 12)), im, shadow.filter(ImageFilter.GaussianBlur(5 * s)))
    im = Image.composite(Image.new("RGB", im.size, (10, 7, 14)), im, shape.filter(ImageFilter.GaussianBlur(2.5 * s)).point(lambda v: 255 if v > 14 else 0))
    y = np.linspace(0, 1, size)[:, None, None]
    fire = np.array([255, 178, 64]) * (1 - y) + np.array([214, 62, 34]) * y
    im = Image.composite(Image.fromarray(np.broadcast_to(fire, (size, size, 3)).astype("uint8")), im, shape)
    ImageDraw.Draw(im).ellipse([112 * s, 62 * s, 168 * s, 118 * s], fill=(24, 20, 28))
    g = noise(size, size, size / 90, 5) * 0.6 + noise(size, size, size / 6, 6) * 0.4
    a = np.asarray(im, float) * (1 - np.clip((g - 0.6) * 5, 0, 0.45))[..., None] * (0.92 + 0.16 * noise(size, size, 2, 7))[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8"))


def compose():
    for d in ("store", "library", "icons"): (OUT / d).mkdir(parents=True, exist_ok=True)

    def save(im, path):
        im.save(OUT / path); print(f"{path}  {im.width}x{im.height}")
    for v, scene in VERSIONS.items():
        main, header, tall, hero = (shot(f"{scene}_{n}") for n in ("main", "header", "tall", "hero"))
        left = v == "a"
        head = put(dim(fill(header, 920, 430), left=0.45), left, (0.05, 0.1, 0.52, 0.9) if left else (0.05, 0.62, 0.95, 0.95))
        save(head, f"store/header_capsule_{v}.png")
        save(head, f"library/library_header_{v}.png")
        # Hardly more than the name: this one is seen at the size of a stamp.
        save(put(dim(fill(header, 462, 174, 0.5, 0.25 if left else 0.3), left=0.5), left, (0.04, 0.07, 0.6, 0.93) if left else (0.04, 0.45, 0.96, 0.95)), f"store/small_capsule_{v}.png")
        save(put(dim(fill(main, 1232, 706), left=0.3), left, (0.05, 0.3, 0.5, 0.92) if left else (0.05, 0.68, 0.95, 0.94)), f"store/main_capsule_{v}.png")
        save(put(dim(fill(tall, 748, 896, 0.5, 0.75), top=0.4), True, (0.12, 0.04, 0.88, 0.40) if left else (0.1, 0.04, 0.9, 0.42)), f"store/vertical_capsule_{v}.png")
        save(put(dim(fill(tall, 600, 900), top=0.4), True, (0.09, 0.04, 0.91, 0.42)), f"library/library_capsule_{v}.png")
        save(hero, f"library/library_hero_{v}.png")
    for n, stacked in (("logo", False), ("logo_stacked", True)):
        im = name(stacked)
        k = min(1280 / im.width, 720 / im.height)
        save(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS), f"library/library_{n}.png")
    save(put(fill(shot("city_wide"), 2560, 1440), False, (0.18, 0.34, 0.82, 0.62)), "landscape_logo.png")
    save(fill(shot("city_wide"), 2560, 1440), "landscape.png")
    # Text lies on top of this one.
    save(Image.blend(fill(shot("city_wide"), 1438, 810), Image.new("RGB", (1438, 810), (14, 8, 26)), 0.45), "store/page_background.png")
    for v, im in (("a", pin()), ("b", shot("walk_face"))):
        small = im.resize((184, 184), Image.LANCZOS)
        small.save(OUT / f"icons/app_icon_{v}.jpg", quality=95); print(f"icons/app_icon_{v}.jpg  184x184")
        save(im.resize((256, 256), Image.LANCZOS), f"icons/shortcut_icon_{v}.png")
        im.resize((256, 256), Image.LANCZOS).save(OUT / f"icons/shortcut_icon_{v}.ico", sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])


if __name__ == "__main__":
    if "--compose" not in sys.argv: take()
    compose()
