#!/usr/bin/env python3
"""The pictures on the city map, drawn here and nowhere else: one sheet, 8 to a row.
Run it after changing one: python3 tools/make-map-icons.py. The order is the one of NAMES in
godot/scripts/ui/map_icons.gd, and the script checks that."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "godot"
K = "#101214"                                  # ink
W, R, B, Y, G, O = "#f4f1ea", "#e2483a", "#4aa3ff", "#ffc93a", "#4fc47a", "#f08a34"
S, D, N, P = "#b9c0c8", "#6b7480", "#8a5a34", "#c87af0"      # steel, dark steel, brown, purple


def p(d, fill, w=4.5):                         # a path with an ink line around it
    return f'<path d="{d}" fill="{fill}" stroke="{K}" stroke-width="{w}"/>'


def l(d, col=K, w=4):                          # a line alone
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}"/>'


def c(x, y, r, fill, w=4.5):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{K}" stroke-width="{w}"/>'


def r(x, y, a, b, fill, w=4.5, q=2):
    return f'<rect x="{x}" y="{y}" width="{a}" height="{b}" rx="{q}" fill="{fill}" stroke="{K}" stroke-width="{w}"/>'


def rod(d, col, w=6):                          # a line with ink on both sides
    return l(d, K, w + 8) + l(d, col, w)


def front(col):                                # a car from ahead
    return p("M12 36 L18 20 Q19 17 22 17 H42 Q45 17 46 20 L52 36 V50 H12 Z", col) + p("M20 33 L23 23 H41 L44 33 Z", "#cfe6f5", 3) + \
        c(20, 42, 3.4, W, 2.5) + c(44, 42, 3.4, W, 2.5) + l("M28 43 H36", K, 3.5) + r(13, 48, 9, 7, D, 3.5) + r(42, 48, 9, 7, D, 3.5)


def house(col, roof):
    return r(14, 28, 36, 26, col) + p("M7 31 L32 9 L57 31 Z", roof)


ICONS = {
    # ---------- places ----------
    "garage": '<g transform="rotate(45 32 32)">' + p("M26 22 V50 Q26 57 32 57 Q38 57 38 50 V22 Q46 18 45 9 L43 5 L37 11 H27 L21 5 L19 9 Q18 18 26 22 Z", S) + c(32, 49, 2.5, K, 0) + "</g>",
    "guns": p("M8 18 H54 V30 H38 Q37 38 31 38 H27 L24 54 H11 L15 31 H8 Z", S) + l("M28 31 Q30 36 35 31", K, 3) + l("M13 24 H48", K, 3) + p("M15 33 L11 54 H24 L27 36 Z", N),
    "food": p("M9 27 Q10 11 32 11 Q54 11 55 27 Z", O) + p("M7 33 Q12 28 17 33 T28 33 T39 33 T50 33 L57 31 V37 H7 Z", G, 3.5) + r(9, 37, 46, 7, "#7a4226", 3.5, 3) + p("M9 45 H55 Q55 54 47 54 H17 Q9 54 9 45 Z", O) + l("M22 19 L24 18 M32 17 L34 18 M42 20 L43 21", W, 3),
    "medic": p("M23 9 H41 V23 H55 V41 H41 V55 H23 V41 H9 V23 H23 Z", G) + l("M32 21 V43 M21 32 H43", W, 5),
    "clothes": p("M22 11 Q32 20 42 11 L58 21 L51 34 L46 31 V54 H18 V31 L13 34 L6 21 Z", P),
    "jewel": p("M18 13 H46 L58 27 L32 55 L6 27 Z", "#8fe8ff") + l("M8 27 H56 M24 14 L21 27 L32 52 L43 27 L40 14", K, 2.8) + l("M17 20 L14 23", W, 3),
    "house": house(W, R) + r(27, 37, 11, 17, N, 3.5) + r(18, 34, 6, 7, Y, 2.5, 1) + r(41, 34, 6, 7, Y, 2.5, 1),
    "race": rod("M14 57 V9", W, 4) + p("M16 11 H56 V39 H16 Z", W) + f'<path d="M18 13h9v8h-9zM36 13h9v8h-9zM27 21h9v8h-9zM45 21h9v8h-9zM18 29h9v8h-9zM36 29h9v8h-9z" fill="{K}"/>',
    "firm": p("M23 20 V13 H41 V20", "none") + r(8, 20, 48, 34, N, 4.5, 4) + l("M9 35 H55", K, 3.5) + r(27, 31, 10, 9, Y, 3.5),
    "office": r(10, 23, 20, 32, D) + r(27, 8, 27, 47, "#9fc4ff") + l("M34 17 H37 M44 17 H47 M34 26 H37 M44 26 H47 M34 35 H37 M44 35 H47 M17 32 H21 M17 41 H21", K, 4.5) + r(36, 44, 9, 11, Y, 3),
    "depot": r(10, 13, 44, 41, "#d99a52") + l("M11 24 H53 M11 43 H53", K, 3) + l("M15 41 L49 26", K, 8) + l("M15 41 L49 26", "#f0c07c", 3),
    "station": p("M32 6 Q42 14 54 13 Q56 42 32 58 Q8 42 10 13 Q22 14 32 6 Z", "#3f74e0") + p("M32 18 L36 27 L46 28 L38.500 34.500 L41 44 L32 39 L23 44 L25.500 34.500 L18 28 L28 27 Z", Y, 3),
    "clinic": r(9, 17, 46, 38, W) + r(25, 42, 14, 13, B, 3.5) + p("M32 36 Q20 28 23 21 Q28 15 32 22 Q36 15 41 21 Q44 28 32 36 Z", R, 3) + l("M15 28 V31 M49 28 V31 M15 42 V45 M49 42 V45", B, 4.5),
    "stop": p("M13 15 Q13 8 20 8 H44 Q51 8 51 15 V49 H13 Z", Y) + r(18, 20, 28, 15, "#cfe6f5", 3.5) + l("M25 14 H39", K, 3.5) + c(21, 42, 3, W, 2.5) + c(43, 42, 3, W, 2.5) + l("M19 50 L14 57 M45 50 L50 57", K, 5),
    "bank": p("M6 24 L32 8 L58 24 V28 H6 Z", W) + "".join(r(x, 29, 7, 18, "#dfe3e0", 3.5, 1) for x in (12, 23, 34, 45)) + r(7, 47, 50, 8, W) + c(32, 20, 3, Y, 2.5),
    "trader": r(12, 30, 40, 24, N) + p("M9 12 H55 L59 27 Q59 33 53.500 33 Q48 33 48 28 Q48 33 42.500 33 Q37 33 37 28 Q37 33 32 33 Q27 33 27 28 Q27 33 21.500 33 Q16 33 16 28 Q16 33 10.500 33 Q5 33 5 27 Z", P, 4) + l("M20 14 L16 27 M29 14 L27 27 M36 14 L38 27 M45 14 L49 27", W, 3.5) + l("M13 42 H51", K, 3),
    "fuel": p("M42 24 Q50 24 50 32 V44 Q50 49 54 48 Q57 47 56 42 V22 L48 14", "none", 4.5) + r(11, 9, 31, 46, "#9be022") + r(17, 15, 19, 13, W, 3.5) + p("M26.500 34 Q33 42 26.500 46 Q20 42 26.500 34 Z", K, 1) + l("M7 55 H46", K, 5),
    "rank": r(23, 9, 18, 9, W, 3.5) + front(Y),
    "wash": front("#7fd8ff") + "".join(p(f"M{x} {y} q5 7 0 9 q-5 -2 0 -9 z", "#2f7de0", 2.500) for x, y in ((18, 3), (32, 2), (46, 3))),
    "buyer": p("M33 9 H55 V31 L31 55 L9 33 Z", "#35c4b4") + c(47, 17, 3.5, W, 3) + l("M36 27 Q29 23 27 29 Q26 34 32 34 Q38 35 36 40 Q33 45 27 40 M38 23 L25 44", K, 3.5),
    "bar": p("M8 11 H56 L34 36 V50 H45 V55 H19 V50 H30 V36 Z", "#d8f0f5") + p("M17 20 H47 L32 35 Z", "#ff8a4a", 2.5) + l("M30 29 L46 6", K, 3.5) + c(36, 21, 4.5, G, 3),
    "barber": r(20, 15, 24, 34, W) + f'<path d="M22 24 L42 16 V24 L22 32 Z M22 41 L42 33 V41 L29 46.500 H22 Z" fill="{R}"/><path d="M22 33 L42 25 V31 L22 39 Z" fill="#2f6fe0"/>' + r(17, 7, 30, 9, S, 4.5, 4) + r(17, 48, 30, 9, S, 4.5, 4),
    # ---------- what the sign says ----------
    "pizza": p("M8 17 Q32 3 56 17 L32 58 Z", Y) + p("M7 18 Q32 3 57 18 L54 24 Q32 12 10 24 Z", N, 3.5) + c(26, 29, 4, R, 2.5) + c(39, 30, 4, R, 2.5) + c(32, 42, 4, R, 2.5),
    "coffee": p("M44 26 H50 Q57 26 57 33 Q57 41 48 41 H44", "none") + p("M10 23 H46 V40 Q46 52 34 52 H22 Q10 52 10 40 Z", W) + l("M8 57 H48", K, 4.5) + l("M21 17 Q17 12 21 7 M33 17 Q29 12 33 7", K, 4) + l("M13 30 H43", N, 5),
    "bread": '<g transform="rotate(-35 32 32)">' + p("M6 32 Q6 20 32 20 Q58 20 58 32 Q58 44 32 44 Q6 44 6 32 Z", "#e0a050") + l("M18 25 L24 37 M29 24 L35 36 M40 25 L46 36", K, 3.500) + "</g>",
    "ice": p("M18 31 L32 59 L46 31 Z", "#e0a050") + l("M25 35 L36 50 M39 35 L28 50", K, 2.5) + c(23, 24, 10, "#ff9ec4") + c(41, 24, 10, W) + c(32, 15, 10, "#a8e6c0"),
    "fish": p("M43 32 L58 19 V45 Z", O) + p("M5 32 Q14 15 31 16 Q44 18 50 32 Q44 46 31 48 Q14 49 5 32 Z", O) + c(17, 29, 2.5, K, 0) + l("M26 21 Q31 32 26 43", K, 3) + l("M36 28 L40 32 L36 36", W, 3),
    "bowl": l("M38 30 L54 7 M32 30 L44 5", K, 3.5) + p("M12 30 Q14 17 21 24 Q24 14 31 23 Q37 15 42 24 Q51 18 52 30 Z", Y, 3.5) + p("M6 30 H58 Q57 48 43 53 H21 Q7 48 6 30 Z", R) + l("M14 38 H50", W, 3),
    "basket": p("M6 12 H14 L21 41 H49 L56 20 H17", "none") + p("M16.500 20 H56 L49 41 H21 Z", S) + l("M28 22 L30 39 M37 22 V39 M46 22 L43 39 M20 30 H52", K, 2.5) + c(25, 51, 4.5, W, 4) + c(45, 51, 4.5, W, 4),
    "beer": p("M42 24 H49 Q55 24 55 30 V39 Q55 45 49 45 H42", "none") + r(13, 20, 30, 36, Y) + l("M21 31 V47 M28 31 V47 M35 31 V47", K, 3) + p("M11 24 Q6 15 15 13 Q18 5 27 9 Q36 4 40 12 Q50 14 44 24 Q39 29 35 23 Q30 30 25 23 Q17 30 11 24 Z", W, 4),
    "music": p("M23 12 L52 7 V43 Q52 51 44 51 Q36 51 37 44 Q39 38 46 38 V20 L29 23 V49 Q29 57 21 57 Q12 57 13 50 Q15 43 23 44 Z", P),
    "film": r(9, 25, 46, 30, W) + '<g transform="rotate(-12 10 24)">' + r(9, 13, 46, 11, W, 4.500, 1) + l("M17 23 L23 14 M28 23 L34 14 M39 23 L45 14", K, 4.5) + "</g>" + p("M27 33 L40 40 L27 47 Z", R, 3),
    "dice": '<g transform="rotate(-10 32 32)">' + r(12, 12, 40, 40, R, 4.5, 8) + "".join(f'<circle cx="{x}" cy="{y}" r="4.300" fill="{W}"/>' for x, y in ((22, 22), (42, 22), (32, 32), (22, 42), (42, 42))) + "</g>",
    "gym": '<g transform="rotate(-35 32 32)">' + rod("M8 32 H56", S, 4) + r(13, 18, 8, 28, D) + r(43, 18, 8, 28, D) + r(7, 23, 6, 18, D, 4) + r(51, 23, 6, 18, D, 4) + "</g>",
    "laundry": r(11, 8, 42, 48, W, 4.5, 4) + l("M12 20 H52", K, 3.5) + c(20, 14, 1.800, R, 0) + l("M34 14 H46", K, 3) + c(32, 37, 12, "#7fc4f0") + l("M24 38 Q28 33 32 38 T40 38", W, 3.5),
    "theatre": p("M12 12 Q32 20 52 12 V30 Q51 50 32 57 Q13 50 12 30 Z", Y) + p("M19 28 Q24 22 29 28 Q24 32 19 28 Z M35 28 Q40 22 45 28 Q40 32 35 28 Z", K, 1) + p("M21 38 Q32 42 43 38 Q40 50 32 50 Q24 50 21 38 Z", K, 1),
    "needle": '<g transform="rotate(45 32 32)">' + l("M32 42 V60", K, 4) + p("M26 20 H38 V38 L34 45 H30 L26 38 Z", P) + r(22, 8, 20, 12, S) + "</g>" + l("M8 50 Q14 46 18 51", P, 4),
    # ---------- what moves, and the rest ----------
    "heli": l("M7 14 H51", K, 5.500) + l("M29 14 V22", K, 5) + p("M36 29 L57 26 V18 H61 V34 L40 41 Z", "#7fe0d0", 4) + p("M8 35 Q9 21 27 21 Q43 21 43 34 Q43 46 28 46 H17 Q8 46 8 35 Z", "#7fe0d0") + p("M13 34 Q14 26 25 26 V34 Z", W, 3) + l("M19 47 V53 M33 47 V53 M10 54 H42", K, 4),
    "boat": p("M31 7 V37 H11 Z", W) + p("M36 14 L52 37 H36 Z", R) + p("M6 42 H58 L49 55 H15 Z", "#bfe6ff"),
    "taxi": r(23, 9, 18, 9, W, 3.5) + front(Y),
    "siren": p("M17 42 V29 Q17 14 32 14 Q47 14 47 29 V42 Z", R) + r(11, 42, 42, 11, D) + l("M25 36 V29 Q25 22 32 22", W, 4) + l("M32 3 V6 M10 12 L13 15 M54 12 L51 15", R, 4),
    "sight": p("M8 20 H20 L24 12 H40 L44 20 H56 V51 H8 Z", S) + c(32, 35, 10.500, D) + c(32, 35, 4, "#cfe6f5", 2.5) + c(49, 26, 2, R, 0),
    "metro": r(8, 8, 48, 48, "#2f6fe0", 4.5, 7) + l("M21 19 V35 Q21 46 32 46 Q43 46 43 35 V19", W, 7),
    "event": p("M32 7 L59 54 H5 Z", Y) + l("M32 24 V37", K, 6) + c(32, 46, 3.5, K, 0),
    "money": p("M24 20 L18 9 Q25 12 32 9 Q39 12 46 9 L40 20 Q55 31 54 44 Q53 56 32 56 Q11 56 10 44 Q9 31 24 20 Z", G) + l("M23 21 H41", K, 4) + l("M37 33 Q32 29 28 32 Q26 37 32 38 Q39 39 36 45 Q32 48 26 44 M32 27 V50", K, 3.5),
    "tank": l("M30 21 H59", K, 9) + l("M30 21 H57", "#9bb06a", 3) + p("M18 29 L22 14 H37 L42 29 Z", "#9bb06a") + p("M9 29 H52 L57 37 H5 Z", "#9bb06a") + r(6, 37, 50, 17, D, 4.5, 8) + "".join(c(x, 45.5, 3.500, W, 2.5) for x in (16, 26, 36, 46)),
    "phone": p("M13 8 L24 8 L28 21 L21 27 Q26 38 37 43 L43 36 L56 40 V51 Q55 57 47 56 Q11 51 8 17 Q7 9 13 8 Z", Y),
    "goal": p("M32 59 Q11 36 11 25 Q11 6 32 6 Q53 6 53 25 Q53 36 32 59 Z", "#ffffff") + c(32, 25, 8, K, 0),
    "cctv": l("M14 54 V41 L26 36", K, 7) + '<g transform="rotate(15 32 26)">' + r(9, 15, 37, 18, W, 4.5, 3) + r(46, 18, 8, 12, D, 4) + c(18, 24, 2.800, R, 0) + "</g>",
    "mall": p("M8 24 H56 L52 56 H12 Z", "#ffc46a") + l("M22 31 V19 Q22 9 32 9 Q42 9 42 19 V31", K, 9) + l("M22 30 V19 Q22 9 32 9 Q42 9 42 19 V30", W, 3.5) + l("M21 41 Q32 51 43 41", K, 4),
}

names = re.search(r"const NAMES := \[(.*?)\]", (ROOT / "scripts/ui/map_icons.gd").read_text(), re.S)
if not names or re.findall(r'"(\w+)"', names[1]) != list(ICONS):
    sys.exit("NAMES in map_icons.gd should be: " + ", ".join(f'"{n}"' for n in ICONS))
rows = (len(ICONS) + 7) // 8
out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="{rows * 64}" viewBox="0 0 512 {rows * 64}" stroke-linejoin="round" stroke-linecap="round">']
out += [f'<g transform="translate({i % 8 * 64} {i // 8 * 64})">{body}</g>' for i, body in enumerate(ICONS.values())]
(ROOT / "assets/icons/map.svg").write_text("\n".join(out + ["</svg>", ""]))
print(len(ICONS), "pictures")
