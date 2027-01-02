#!/usr/bin/env python3
# Traffic signs of other countries, painted into the free rows at the foot of assets/textures/signs.png and
# entered in materials.json. Run again after changing one: python3 tools/paint-signs.py
import json, os, re
from PIL import Image, ImageDraw, ImageFont
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "textures")
FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
K = 4                                           # painted larger, then shrunk
RED, WHITE, BLACK, YELLOW, LIME = "#b9141c", "#ffffff", "#111111", "#f7b800", "#c6e02a"
TOP = 1836

def text(d, s, x, y, size): d.text((x * K, y * K), s, font=ImageFont.truetype(FONT, int(size * K)), fill=text.ink, anchor="mm")
text.ink = BLACK
def poly(d, pts, c): d.polygon([(x * K, y * K) for x, y in pts], fill=c)
def box(d, a, b, c, e, fill=None, line=None, w=0): d.rounded_rectangle([a * K, b * K, c * K, e * K], radius=6 * K, fill=fill, outline=line, width=w * K)
def ring(d, x, y, r, w, c): d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], outline=c, width=int(w * K))
def walker(d, x, y, s, c):
    d.ellipse([(x - 4 * s) * K, (y - 27 * s) * K, (x + 4 * s) * K, (y - 19 * s) * K], fill=c)
    for a, b, e, f, w in [(0, -17, -1, 2, 7), (-1, 2, -9, 22, 5), (-1, 2, 5, 11, 5), (5, 11, 10, 22, 5), (0, -14, -10, -3, 4), (0, -14, 9, -6, 4), (9, -6, 14, -2, 3.5)]:
        d.line([(x + a * s) * K, (y + b * s) * K, (x + e * s) * K, (y + f * s) * K], fill=c, width=int(w * s * K))

def us_give_way(d):
    poly(d, [(0, 0), (128, 0), (64, 128)], RED); poly(d, [(26, 15), (102, 15), (64, 91)], WHITE); text.ink = RED; text(d, "YIELD", 64, 30, 19)
def diamond(d, c):
    poly(d, [(64, 0), (128, 64), (64, 128), (0, 64)], c)
    d.line([(x * K, y * K) for x, y in [(64, 6), (122, 64), (64, 122), (6, 64), (64, 6), (122, 64)]], fill=BLACK, width=3 * K, joint="curve")
def us_warning(d): diamond(d, YELLOW); d.polygon([(64 * K, 26 * K), (82 * K, 54 * K), (46 * K, 54 * K)], fill=BLACK); d.rectangle([58 * K, 50 * K, 70 * K, 98 * K], fill=BLACK)
def us_crossing(d): diamond(d, LIME); walker(d, 63, 66, 1.45, BLACK)
def us_no_entry(d):
    d.rectangle([0, 0, 128 * K, 128 * K], fill=WHITE)
    d.ellipse([7 * K, 7 * K, 121 * K, 121 * K], fill=RED); d.rectangle([21 * K, 54 * K, 107 * K, 74 * K], fill=WHITE)
    text.ink = WHITE; text(d, "DO NOT", 64, 38, 17); text(d, "ENTER", 64, 91, 17)
def us_no_parking(d):
    d.rectangle([0, 0, 128 * K, 128 * K], fill=WHITE); box(d, 3, 3, 125, 125, None, RED, 3)
    text.ink = BLACK; text(d, "P", 64, 65, 74); ring(d, 64, 64, 50, 9, RED); d.line([31 * K, 31 * K, 97 * K, 97 * K], fill=RED, width=9 * K)
def us_prohibit(d): d.rectangle([0, 0, 128 * K, 128 * K], fill=WHITE); box(d, 3, 3, 125, 125, None, BLACK, 3); ring(d, 64, 64, 50, 10, RED); d.line([30 * K, 30 * K, 98 * K, 98 * K], fill=RED, width=10 * K)
def us_mandatory(d):
    d.rectangle([0, 0, 128 * K, 128 * K], fill=WHITE); box(d, 3, 3, 125, 125, None, BLACK, 3)
    d.rectangle([57 * K, 48 * K, 71 * K, 108 * K], fill=BLACK); poly(d, [(64, 18), (88, 54), (40, 54)], BLACK)
def one_way(d, left):
    f = (lambda x: 128 - x) if left else (lambda x: x)
    d.rectangle([0, 0, 128 * K, 48 * K], fill=BLACK); poly(d, [(f(x), y) for x, y in [(8, 13), (88, 13), (88, 4), (121, 24), (88, 44), (88, 35), (8, 35)]], WHITE)
    text.ink = BLACK; text(d, "ONE WAY", f(53), 24, 16.5)
def us_one_way(d): one_way(d, False)
def us_one_way_left(d): one_way(d, True)
def maximum(v):
    def paint(d): d.rectangle([0, 0, 102 * K, 128 * K], fill=WHITE); box(d, 3, 3, 99, 125, None, BLACK, 3); text.ink = BLACK; text(d, "MAXIMUM", 51, 24, 16.5); text(d, str(v), 51, 74, 54 if v < 100 else 46)
    return paint

CELLS, x = [], 8
for f in [us_give_way, us_warning, us_crossing, us_no_entry, us_no_parking, us_prohibit, us_mandatory]: CELLS.append(("sign_" + f.__name__, f, x, TOP, 128, 128)); x += 140
for v in [30, 40, 50, 60, 70, 80, 90]: CELLS.append(("sign_speedca_%d" % v, maximum(v), x, TOP, 102, 128)); x += 114
x = 8
for f in [us_one_way, us_one_way_left]: CELLS.append(("sign_" + f.__name__, f, x, TOP + 140, 128, 48)); x += 140
for v in [20, 100, 110]: CELLS.append(("sign_speedca_%d" % v, maximum(v), x, TOP + 140, 51, 64)); x += 63

sheet = Image.open(os.path.join(T, "signs.png")).convert("RGB")
sheet.paste((0, 0, 0), (0, TOP - 6, 2048, 2048))
path = os.path.join(T, "materials.json")
data = json.load(open(path)); mats = data["materials"]
for name, paint, x, y, w, h in CELLS:
    W, H = (102, 128) if "speedca" in name else (w, h)
    pic = Image.new("RGB", (W * K, H * K), "#9aa0a5")
    paint(ImageDraw.Draw(pic))
    pic = pic.resize((w, h), Image.LANCZOS)
    for o in range(4, 0, -1): sheet.paste(pic.resize((w + 2 * o, h + 2 * o)), (x - o, y - o))      # a rim for the smaller mipmaps
    sheet.paste(pic, (x, y))
    m = dict(mats["sign_stop"]); m["rect"] = [round(v / 2048, 6) for v in (x, y, w, h)]
    mats[name] = m
sheet.save(os.path.join(T, "signs.png"), optimize=True)
text = re.sub(r"\[[^\[\]{}]*\]", lambda m: re.sub(r"\s*\n\s*", " ", m[0]).replace("[ ", "[").replace(" ]", "]"), json.dumps(data, indent=1, ensure_ascii=False))      # lists on one line
open(path, "w").write(text + "\n")
