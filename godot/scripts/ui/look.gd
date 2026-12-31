class_name Look
extends RefCounted
## What menus, scanner and display wear. Six styles; Settings "theme" says which one. The names of the
## colours are those of Grit, the look of films and signs, which stays as it is.
## What draws itself anew every time just asks here. Labels and boxes are dressed once (ink, title,
## clothe) and change with the rest when another style is put on.

const ORDER: Array[String] = ["street", "meridian", "sector", "telemetry", "sheet", "noir"]
const NAMES := { "street": "STREET", "meridian": "MERIDIAN", "sector": "SECTOR", "telemetry": "TELEMETRY", "sheet": "MAP SHEET", "noir": "NOIR" }
const ABOUT := { "street": "WORN LETTERS, BRUSH STROKES, RUST", "meridian": "HAIRLINES AND NO BOXES. HIDES THE LEAST OF THE CITY", "sector": "CUT CORNERS, PETROL AND AMBER, TILES", "telemetry": "MANY WINDOWS, FIXED-WIDTH LETTERS, NUMBERED CHOICES", "sheet": "INK ON LIGHT PAPER. BRIGHT AT NIGHT", "noir": "STEPPED FRAMES, FANS AND RAYS, IN THE INKS OF THE COMIC" }
const _WEAR := {
	"street": { "BONE": "e8e1d2", "DUST": "978f81", "ASH": "5d574e", "AMBER": "eaa53c", "RUST": "c4462a", "SOOT": "0c0b0c", "GREEN": "a3bf7c", "RED": "e2583f",
		"CARD": "1f1d1b", "PICK": "3a2a1c", "EDGE": "35312c", "BODY": "262421", "GLASS": "100f0f", "ON": "e8e1d2", "MONEY": "8ef0a0", "MINE": "4a3418", "THEIRS": "2b2825" },
	"meridian": { "BONE": "eef1f2", "DUST": "a0acb3", "ASH": "5b6870", "AMBER": "ff6a3d", "RUST": "ff6a3d", "SOOT": "0c1014", "GREEN": "8fd0a8", "RED": "ff5a4a",
		"CARD": "12181d", "PICK": "1d262d", "EDGE": "2c363d", "BODY": "0c1014", "GLASS": "0c1014", "ON": "ffffff", "MONEY": "ffffff", "MINE": "26323a", "THEIRS": "161d23" },
	"sector": { "BONE": "dfe7e8", "DUST": "8fa5ab", "ASH": "506870", "AMBER": "ffab2e", "RUST": "d9731f", "SOOT": "0b1216", "GREEN": "8cc98f", "RED": "f0654a",
		"CARD": "0f1d24", "PICK": "2a2414", "EDGE": "2b4a55", "BODY": "0b1216", "GLASS": "0b1216", "ON": "ffffff", "MONEY": "ffab2e", "MINE": "2a2414", "THEIRS": "14262f" },
	"telemetry": { "BONE": "d7e3ee", "DUST": "8299ad", "ASH": "4c6276", "AMBER": "4fd6ff", "RUST": "1f6f96", "SOOT": "060d17", "GREEN": "6fe3a1", "RED": "ff5c6c",
		"CARD": "0b1624", "PICK": "12273a", "EDGE": "1d3d57", "BODY": "04080f", "GLASS": "04080f", "ON": "ffffff", "MONEY": "ffc857", "MINE": "12273a", "THEIRS": "0b1624" },
	"sheet": { "BONE": "16181a", "DUST": "5a5e61", "ASH": "9a9993", "AMBER": "c8341a", "RUST": "c8341a", "SOOT": "f4f2ed", "GREEN": "2c7a45", "RED": "c8341a",
		"CARD": "eceae4", "PICK": "16181a", "EDGE": "16181a", "BODY": "f4f2ed", "GLASS": "f4f2ed", "ON": "ffffff", "MONEY": "16181a", "MINE": "dcd9cf", "THEIRS": "eceae4" },
	"noir": { "BONE": "f2ead8", "DUST": "aca392", "ASH": "625b51", "AMBER": "ee3b27", "RUST": "dc2a1c", "SOOT": "07060a", "GREEN": "93bf86", "RED": "ff4a36",
		"CARD": "141116", "PICK": "f2ead8", "EDGE": "c9c0ae", "BODY": "07060a", "GLASS": "07060a", "ON": "07060a", "MONEY": "f2ead8", "MINE": "34100f", "THEIRS": "1a161c" },
}
## Letters: for reading, for headings, and how large they are against Oswald and Bebas Neue.
const _FACES := {
	"street": ["signs/oswald", "signs/bebas-neue", 1.0, 1.0], "sector": ["signs/oswald", "signs/bebas-neue", 1.0, 1.0],
	"meridian": ["ui/barlow-condensed-500", "ui/barlow-condensed-600", 1.12, 0.98],
	"telemetry": ["ui/jetbrains-mono-400", "ui/jetbrains-mono-700", 0.82, 0.68],
	"sheet": ["ui/archivo-500", "ui/archivo-700", 0.9, 0.78], "noir": ["ui/archivo-500", "league-gothic", 0.9, 1.0],
}
static var id := "street"
static var kind := "street"        # whose shapes it has: noir is a sheet too
static var BONE: Color             # what one reads
static var DUST: Color             # what one may read
static var ASH: Color              # what cannot be chosen
static var AMBER: Color            # what matters
static var RUST: Color             # a filled mark
static var SOOT: Color             # the ground
static var GREEN: Color
static var RED: Color
static var CARD: Color             # a card on the ground, the chosen one, its edge
static var PICK: Color
static var EDGE: Color
static var BODY: Color             # of the handset, and its glass
static var GLASS: Color
static var ON: Color               # letters on a chosen or filled one
static var MONEY: Color
static var MINE: Color             # what one said oneself, and what others did
static var THEIRS: Color
static var caps := true            # everything in capitals
static var boxed := false          # figures over the game stand in a box
static var square := false         # so is the small map
static var _theme := Theme.new()
static var _fonts := {}
static var _case := {}
static var _said := {}
static var _map: ShaderMaterial

static func _static_init() -> void: _put("street")
static func _put(what: String) -> void:
	id = what if what in ORDER else "street"
	kind = "sheet" if id == "noir" else id
	var w: Dictionary = _WEAR[id]
	BONE = Color(w.BONE); DUST = Color(w.DUST); ASH = Color(w.ASH); AMBER = Color(w.AMBER); RUST = Color(w.RUST); SOOT = Color(w.SOOT); GREEN = Color(w.GREEN); RED = Color(w.RED)
	CARD = Color(w.CARD); PICK = Color(w.PICK); EDGE = Color(w.EDGE); BODY = Color(w.BODY); GLASS = Color(w.GLASS); ON = Color(w.ON); MONEY = Color(w.MONEY); MINE = Color(w.MINE); THEIRS = Color(w.THEIRS)
	caps = kind in ["street", "sector"]
	boxed = kind in ["sector", "telemetry", "sheet"]; square = boxed
	_said.clear()
## Another style, at once.
static func wear(what: String) -> void:
	_put(what)
	_theme.default_font = text()
	if _map: _tone()
	var tree := Engine.get_main_loop() as SceneTree
	if tree: for n in tree.get_nodes_in_group("look"): _dress(n)
static func theme() -> Theme:
	_theme.default_font = text()
	return _theme
static func text() -> Font: return _font(_FACES[id][0])
static func head() -> Font: return _font(_FACES[id][1])
static func _font(file: String) -> Font:
	if not _fonts.has(file):
		var f: FontFile = load("res://assets/fonts/%s.woff2" % file)
		f.fallbacks = [Signs.font(), ThemeDB.fallback_font] as Array[Font]
		_fonts[file] = f
	return _fonts[file]
## The letters of map and buttons: the engine's own with the old style.
static func plain() -> Font: return ThemeDB.fallback_font if id == "street" else text()
static func k(heading := false) -> float: return _FACES[id][3 if heading else 2]
## So large that it takes the room of the old letters.
static func px(n: float, heading := false) -> int: return roundi(n * _FACES[id][3 if heading else 2])
## The same for what one has to read in time.
static func letters(n: float, heading := false) -> int: return Settings.letters(n * _FACES[id][3 if heading else 2])
static func wide(f: Font, s: String, size: float) -> float: return Grit.wide(f, s, size)

# ---------- capitals ----------
## The menus are written in capitals. Where a style has small letters, this finds them: German nouns
## and names are in lang/case.json. Words that are not all capitals stay as they are.
static func say(s: String) -> String:
	if caps or s == "": return s
	if _said.has(s): return _said[s]
	if _case.is_empty(): _case = JSON.parse_string(FileAccess.get_file_as_string("res://lang/case.json"))
	var words: Dictionary = _case["de" if Lang.german() else "en"]
	if words["*"].has(s.to_upper()): _said[s] = words["*"][s.to_upper()]; return _said[s]
	var out := ""
	var word := ""
	var before := ""
	var begins := true
	var keys := " UND D " in s or " AND D " in s        # letters that are keys
	for i in s.length() + 1:
		var c := s[i] if i < s.length() else ""
		if c and (c.to_lower() != c.to_upper() or c == "ß" or c == "'" and word): word += c; continue
		if word:
			if word == word.to_upper():
				var unit := word in ["M", "KM", "S", "H", "MIN", "X"] and out.ends_with(" ") and out.rstrip(" ").right(1).is_valid_int() or word in ["S", "H"] and out.ends_with("m/")
				var new: String = word.to_lower() if unit else words[word] if words.has(word) else word.capitalize() if before.to_upper() in ["ZUM", "BEIM"] and Lang.german() and word.ends_with("EN") and word not in ["ERSTEN", "NÄCHSTEN", "LETZTEN"] else word if word.length() == 1 and (keys or word != "A" or Lang.german()) else word.to_lower()
				word = new.left(1).to_upper() + new.substr(1) if begins and not unit else new
			before = word
			out += word; word = ""; begins = false
		if c:
			out += c
			if c in ".?!\n" : begins = true
			elif c not in " \"'(„“{": begins = false
	if _said.size() > 4000: _said.clear()
	_said[s] = out
	return out
## The same for a text that may be a sentence with names and short forms in it: only what is all capitals.
static func word(s: String) -> String: return say(s) if s == s.to_upper() else s
## For places that wrote everything in capitals.
static func loud(s: String) -> String: return s.to_upper() if caps else say(s)

# ---------- things that are dressed once ----------
static func role(n: String) -> Color:
	match n:
		"BONE": return BONE
		"DUST": return DUST
		"AMBER": return AMBER
		"GREEN": return GREEN
		"SOOT": return SOOT
		"ON": return ON
		# Over the game itself: light, whatever the style, unless a box lies under it.
		"AIR": return BONE if boxed else Color("eef0f2")
		"AIR2": return DUST if boxed else Color("cfc6b5")
		"AIR3": return AMBER
		"MONEY": return MONEY
	return Color.WHITE
## A label takes its colour from the style: big, a heading; box: it may stand in a box, then without a shadow.
static func ink(l: Control, what: String, heading := false, loud_ := false, box := false) -> void:
	l.set_meta("look", { "role": what, "head": heading, "loud": loud_, "box": box })
	l.add_to_group("look"); _dress(l)
static func clothe(n: Control, names: Array, edge := "RUST", pad := 12.0, a := 0.86) -> void:
	for k: String in names:
		var b := Box.new(edge, pad, a)
		n.add_theme_stylebox_override(k, b)
	n.set_meta("look", { "names": names })
	n.add_to_group("look")
static func _dress(n: Control) -> void:
	var q: Dictionary = n.get_meta("look")
	if q.has("role"):
		if q.role: n.add_theme_color_override("font_color", role(q.role))
		if q.head: n.add_theme_font_override("font", head())
		if q.loud and n is Label: (n as Label).uppercase = caps
		if q.box:
			n.add_theme_constant_override("outline_size", 0 if boxed else 4)
			n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.0 if boxed else 0.8))
	n.queue_redraw()
## The colour of somebody's name, legible on the ground.
static func name(c: Color) -> Color: return c.darkened(0.45) if id == "sheet" else c.lightened(0.25)
## Letters on a chosen row.
static func over(c: Color, chosen: bool) -> Color: return ON if chosen and kind == "sheet" else c
## Around letters that lie on a map.
static func halo(a := 0.75) -> Color: return Color(SOOT if kind == "sheet" else Color.BLACK, a)

# ---------- shapes, in pixels ----------
class Box extends StyleBox:
	var edge: String
	var a: float
	func _init(edge_ := "RUST", pad := 12.0, a_ := 0.86) -> void:
		edge = edge_; a = a_
		set_content_margin_all(pad); content_margin_left = pad + 3.0
	func _draw(to: RID, r: Rect2) -> void: Look.frame(to, r, a, Look.role(edge) if edge != "RUST" else Look.RUST)
static func flat(to: RID, r: Rect2, c: Color, edge := Color.TRANSPARENT, thick := 0, cut := 0) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	if thick: b.border_color = edge; b.set_border_width_all(thick)
	if cut: b.corner_detail = 1; b.corner_radius_top_left = cut; b.corner_radius_bottom_right = cut
	b.draw(to, r)
## A sheet for something to stand on. u: the thickness of a line; edge: what it is about.
static func frame(to: RID, r: Rect2, a := 0.86, edge := RUST, u := 1.0) -> void:
	var line := maxi(1, roundi(u))
	if id == "noir": deco(to, r, Color(SOOT, maxf(a, 0.95)), EDGE, u, edge); return
	match kind:
		"street":
			flat(to, r, Color(SOOT, a))
			flat(to, Rect2(r.position, Vector2(3.0 * u, r.size.y)), edge)
		"meridian":
			flat(to, r, Color(SOOT, a * 0.86))
			flat(to, Rect2(r.position, Vector2(r.size.x, line)), Color(1, 1, 1, 0.22))
			flat(to, Rect2(r.position, Vector2(28.0 * u, line * 2)), edge)
		"sector": flat(to, r, Color(CARD, maxf(a, 0.9)), EDGE, line, roundi(minf(14.0 * u, r.size.y * 0.3)))
		"telemetry": flat(to, r, Color(SOOT, maxf(a, 0.9)), EDGE, line)
		"sheet": flat(to, r, Color(SOOT, maxf(a, 0.95)), EDGE, maxi(1, roundi(1.5 * u)))
## Noir: a sheet whose corners climb down in steps, like the top of a house from 1931. A strong line, a thin one inside it,
## and under the upper edge a short stroke of what it is about.
static func steps(r: Rect2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var way := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	for i in 4:
		var u: Vector2 = way[i]                # along the edge that begins here
		var v: Vector2 = -way[(i + 3) % 4]     # back along the one that ended here
		out.append(p[i] + v * s); out.append(p[i] + v * s + u * s / 2.0); out.append(p[i] + (u + v) * s / 2.0)
		out.append(p[i] + v * 0.0 + u * s + v * s / 2.0); out.append(p[i] + u * s)
	return out
static func deco(to: RID, r: Rect2, c: Color, edge: Color, u := 1.0, about := Color.TRANSPARENT) -> void:
	var s := minf(12.0 * maxf(1.0, u), minf(r.size.x, r.size.y) * 0.24)
	var q := steps(r, s)
	RenderingServer.canvas_item_add_polygon(to, q, PackedColorArray([c]))
	var ring := func(pts: PackedVector2Array, col: Color, w: float) -> void:
		pts.append(pts[0]); RenderingServer.canvas_item_add_polyline(to, pts, PackedColorArray([col]), w)
	ring.call(q, edge, maxf(1.0, 1.4 * u))
	if minf(r.size.x, r.size.y) > 34.0 * maxf(1.0, u): ring.call(steps(r.grow(-3.5 * maxf(1.0, u)), s), Color(edge, edge.a * 0.35), maxf(1.0, 0.7 * u))
	if about.a > 0.0 and r.size.x > 60.0: flat(to, Rect2(r.position + Vector2(s + 6.0 * u, 0), Vector2(minf(34.0 * u, r.size.x * 0.3), maxf(2.0, 2.2 * u))), about)
## Rays from a point, for what lies behind letters. from, to: angles; every second one is drawn.
static func rays(on: CanvasItem, at: Vector2, far: float, from: float, to: float, n: int, c: Color, near := 0.0, turn := 0.0) -> void:
	var w := (to - from) / (2 * n)
	for i in n:
		var a := from + w * (2 * i + 0.5) + turn
		on.draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(a) * near, at + Vector2.from_angle(a) * far, at + Vector2.from_angle(a + w) * far, at + Vector2.from_angle(a + w) * near]) if near > 0.0 else PackedVector2Array([at, at + Vector2.from_angle(a) * far, at + Vector2.from_angle(a + w) * far]), c)
## A fan: arcs one above the other and the ribs between them.
static func fan(on: CanvasItem, at: Vector2, r: float, from: float, to: float, c: Color, thick := 1.0) -> void:
	for k: float in [0.34, 0.67, 1.0]: on.draw_arc(at, r * k, from, to, 24, c, thick)
	for i in 7: var a := lerpf(from, to, i / 6.0); on.draw_line(at + Vector2.from_angle(a) * r * 0.34, at + Vector2.from_angle(a) * r, c, thick * 0.7)
## A card or button; round: how round it was with the old style.
static func card(to: RID, r: Rect2, c: Color, round := 8, edge := Color.TRANSPARENT, thick := 0) -> void:
	if id == "street":
		var b := StyleBoxFlat.new()
		b.bg_color = c; b.set_corner_radius_all(round); b.corner_detail = 6
		if thick: b.border_color = edge; b.set_border_width_all(thick)
		b.draw(to, r)
		return
	flat(to, r, c, edge, mini(thick, 1) if kind != "sheet" else thick, mini(round, 12) if kind == "sector" else 0)
## What is chosen in a list.
static func mark(to: RID, r: Rect2, u := 1.0) -> void:
	match kind:
		"meridian":
			flat(to, r, Color(1, 1, 1, 0.06))
			flat(to, Rect2(r.position, Vector2(2.0 * u, r.size.y)), AMBER)
		"sector":
			flat(to, r, PICK); flat(to, Rect2(r.position, Vector2(3.0 * u, r.size.y)), AMBER)
		"telemetry":
			flat(to, r, PICK); flat(to, Rect2(r.position, Vector2(3.0 * u, r.size.y)), AMBER)
		"sheet":
			flat(to, r, PICK)
			if id == "noir": flat(to, Rect2(r.position, Vector2(4.0 * u, r.size.y)), RUST)
## Hatching, for what is not there yet.
static func hatch(on: CanvasItem, r: Rect2, c: Color, step := 26.0) -> void:
	var x := r.position.x - r.size.y
	while x < r.end.x:
		var p := PackedVector2Array([Vector2(x, r.end.y), Vector2(x + r.size.y, r.position.y), Vector2(x + r.size.y + step / 2.0, r.position.y), Vector2(x + step / 2.0, r.end.y)])
		for q in Geometry2D.intersect_polygons(p, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])): on.draw_colored_polygon(q, c)
		x += step
## The corners of a drawing, and the net of a map behind it.
static func corners(on: CanvasItem, r: Rect2, s: float, c: Color, thick := 1.0) -> void:
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		var p := r.position + q * r.size
		var v := Vector2.ONE - q * 2.0
		on.draw_line(p, p + Vector2(v.x * s, 0), c, thick); on.draw_line(p, p + Vector2(0, v.y * s), c, thick)
static func net(on: CanvasItem, r: Rect2, step: float, thick := 1.0) -> void:
	var x := r.position.x + step
	while x < r.end.x: on.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.05), thick); x += step
	var y := r.position.y + step
	while y < r.end.y: on.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.05), thick); y += step

# ---------- the map ----------
static func map_paint() -> ShaderMaterial:
	if _map == null:
		_map = ShaderMaterial.new(); _map.shader = load("res://shaders/ui_map.gdshader"); _tone()
	return _map
static func _tone() -> void:
	_map.set_shader_parameter("colour", { "meridian": 0.4, "sector": 0.65, "telemetry": 0.6, "sheet": 0.0, "noir": 0.0 }.get(id, 1.0))
	_map.set_shader_parameter("light", { "meridian": 0.85, "sector": 0.85, "telemetry": 0.8 }.get(id, 1.0))
	_map.set_shader_parameter("paper", 1.0 if id == "sheet" else 0.0)
