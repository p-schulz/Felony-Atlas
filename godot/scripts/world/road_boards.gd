class_name RoadBoards
extends Node3D
## The faces of the big signs along motorways and trunk roads, as the country paints them. Where they
## stand and what they say comes from core/src/gen/roadboards.cpp (objects.json: boards). The letters
## of the nearest are painted on a sheet, as those of the shops are (shop_signs.gd).

const COLS := 4
const ROWS := 8
const SLOT := Vector2(512, 256)
const REACH := 260.0
const STREETS := 60.0              # names of streets are small
const BLUE := Color("1a66cc")
const GREEN := Color("0a7a49")
const YELLOW := Color("f7c600")
## Motorway, trunk road (false: like the motorway), the word for exit.
const LOOK := { "de": [BLUE, YELLOW, "Ausfahrt"], "at": [BLUE, BLUE, "Ausfahrt"], "ch": [GREEN, BLUE, "Ausfahrt"], "fr": [BLUE, GREEN, "Sortie"], "be": [BLUE, BLUE, "Uitrit"], "lu": [BLUE, BLUE, "Sortie"], "nl": [BLUE, BLUE, "Uit"], "it": [GREEN, BLUE, "Uscita"],
	"es": [BLUE, BLUE, "Salida"], "pt": [BLUE, GREEN, "Saída"], "gb": [BLUE, GREEN, "Exit"], "ie": [BLUE, GREEN, "Exit"], "us": [GREEN, GREEN, "EXIT"], "ca": [GREEN, GREEN, "EXIT"], "au": [GREEN, GREEN, "EXIT"], "nz": [GREEN, GREEN, "EXIT"], "jp": [GREEN, BLUE, "EXIT"],
	"pl": [BLUE, GREEN, "Zjazd"], "cz": [GREEN, BLUE, "Exit"], "sk": [GREEN, BLUE, "Výjazd"], "hu": [BLUE, GREEN, "Kijárat"], "si": [GREEN, BLUE, "Izhod"], "hr": [GREEN, BLUE, "Izlaz"], "gr": [GREEN, BLUE, "Exit"], "dk": [BLUE, BLUE, "Afkørsel"], "se": [GREEN, BLUE, "Avfart"], "no": [BLUE, YELLOW, "Avkjøring"], "fi": [GREEN, BLUE, "Exit"], "tr": [GREEN, BLUE, "Çıkış"] }

var list: Array[Dictionary] = []
var places: Array = []              # places.json, list: what stadiums are called
var _look: Array = LOOK.de
var _country := "de"
var _plate := Color("0b6b40")       # of street names, and their rim: regions/*.json
var _rim: Variant
var _caps := false
var _faces := MultiMeshInstance3D.new()
var _sheet := SubViewport.new()
var _painter := Control.new()
var _slots: Array[int] = []
var _font: FontFile
var _wait := 0.0

func _init(mats: Materials) -> void:
	_font = load("res://assets/fonts/signs/oswald.woff2")
	_font.fallbacks = [Signs.font(), ThemeDB.fallback_font] as Array[Font]
	_sheet.size = Vector2i(2048, 2048) if not Settings.light else Vector2i(1024, 1024)
	_sheet.size_2d_override = Vector2i(2048, 2048); _sheet.size_2d_override_stretch = true
	_sheet.disable_3d = true; _sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_painter.size = Vector2(2048, 2048)
	_painter.draw.connect(_paint)
	_sheet.add_child(_painter); add_child(_sheet)
	_slots.resize(COLS * ROWS); _slots.fill(-1)
	var q := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q
	_faces.multimesh = mm; _faces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := Materials.shader("road_board", { "class_colour": mats.class_colour("traffic_sign") })
	m.set_shader_parameter("sheet", _sheet.get_texture())
	_faces.material_override = m
	add_child(_faces)

func build(boards: Array, country: String) -> void:
	list.clear(); _slots.fill(-1); _wait = 0.0
	_country = country.to_lower(); _look = LOOK.get(_country, [BLUE, GREEN, "Exit"])
	var s: Dictionary = Region.now.get("streets", {})
	_plate = Color(str(s.get("names", "0b6b40"))); _rim = Color(str(s.rim)) if s.has("rim") else null
	_caps = s.get("caps", false)
	if s.has("exit"): _look = [_look[0], _look[1], s.exit]
	for b: Dictionary in boards:
		var it := { "x": b.x, "y": b.y, "h": b.h, "yaw": b.yaw, "w": b.w, "tall": b.tall, "slot": -1, "kind": "", "names": [], "off": [], "via": [], "ref": "", "number": "", "junction": "", "metres": 0, "arrow": "", "airport": false, "motorway": true }
		var parts := str(b.text).split("|")
		it.kind = parts[0]; it.motorway = parts.size() < 2 or parts[1] != "t"
		for p in parts.slice(2):
			var v := p.substr(2)
			match p.left(2):
				"n:": it.names.append(v)
				"e:": it.off.append(v)
				"q:": it.via.append(v)
				"r:": it.ref = v
				"x:": it.number = v
				"j:": it.junction = v
				"d:": it.metres = int(v)
				"a:": it.arrow = v
				"s:": it.airport = v == "airport"
		list.append(it)
	var mm := _faces.multimesh
	mm.instance_count = list.size(); visible = not list.is_empty()
	for i in list.size():
		var it := list[i]
		var out := Vector3(cos(it.yaw), 0, -sin(it.yaw))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(out) * it.w, Vector3.UP * it.tall, out), World.to_godot(it.x, it.y, it.h + it.tall / 2.0) + out * 0.02))
		mm.set_instance_color(i, Color(_board(it).srgb_to_linear(), 1.0 if _dark(_board(it)) else 0.0))
		_tell(i)
func _tell(i: int) -> void: _faces.multimesh.set_instance_custom_data(i, Color(list[i].slot, i, 0, 0))
func _board(it: Dictionary) -> Color: return Color("14161b") if it.kind in ["arena", "score"] else _plate if it.kind == "street" else _look[0] if it.motorway else _look[1]

## As the map of the game calls it, or what a stadium may be called.
func _arena(it: Dictionary) -> String:
	for p: Dictionary in places: if p.get("kind") == "stadium" and p.get("name", "") and Vector2(p.x - it.x, p.y - it.y).length() < 260.0: return p.name
	if it.names and it.names[0] and Settings.get_value("names") == "real": return it.names[0]
	return Names.invented("stadium", _country, snappedf(it.x, 400.0), snappedf(it.y, 400.0))
func _dark(board: Color) -> bool: return board == YELLOW or board.get_luminance() > 0.7      # dark letters on it

func step(dt: float, focus: Vector3) -> void:
	_wait -= dt
	if _wait > 0.0 or list.is_empty(): return
	_wait = 0.5
	var near: Array[Vector2] = []
	for i in list.size():
		var d := Vector2(list[i].x - focus.x, -list[i].y - focus.z).length()
		if d < (STREETS if list[i].kind == "street" else REACH): near.append(Vector2(d - (12.0 if list[i].slot >= 0 else 0.0), i))
	near.sort()
	if near.size() > _slots.size(): near.resize(_slots.size())
	var want := {}
	for q in near: want[int(q.y)] = true
	for k in _slots.size():
		var i := _slots[k]
		if i >= 0 and not want.has(i): list[i].slot = -1; _tell(i); _slots[k] = -1
		elif i >= 0: want.erase(i)
	if want.is_empty(): return
	var free := 0
	for i: int in want:
		while _slots[free] >= 0: free += 1
		_slots[free] = i; list[i].slot = free
	_painter.queue_redraw()
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	for i: int in want: if i < list.size(): _tell(i)

# ---------- painting, 100 units to a metre ----------
func _paint() -> void:
	for k in _slots.size():
		if _slots[k] < 0 or _slots[k] >= list.size(): continue
		var it := list[_slots[k]]
		@warning_ignore("integer_division")
		_painter.draw_set_transform(Vector2(k % COLS, k / COLS) * SLOT, 0.0, SLOT / (Vector2(it.w, it.tall) * 100.0))
		_face(it, it.w * 100.0, it.tall * 100.0)
	_painter.draw_set_transform(Vector2.ZERO)

func _wide(s: String, size: int) -> float: return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
## y: the middle of the line. Squeezed if it does not fit. Returns its width.
func _word(s: String, x: float, y: float, size: int, room: float, ink: Color, centred := false) -> float:
	while size > 10 and _wide(s, size) > room: size -= 2
	var w := _wide(s, size)
	_painter.draw_string(_font, Vector2(x - (w / 2.0 if centred else 0.0), y + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	return w
func _round(r: Rect2, c: Color, radius: float, width := 0.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c; s.set_corner_radius_all(int(radius)); s.anti_aliasing_size = 1.5
	if width > 0.0: s.draw_center = false; s.border_color = c; s.set_border_width_all(int(width))
	_painter.draw_style_box(s, r)
## The number of a road: a blue hexagon for the Autobahn, a yellow plate for a Bundesstraße; plain plates elsewhere.
func _badge(ref: String, x: float, y: float, high: float) -> float:
	var text := ref
	var size := int(high * 0.72)
	var kind := ref.left(1).to_upper()
	if _country in ["de", "at"] and kind == "A" and ref.substr(1).strip_edges().is_valid_int():
		text = ref.substr(1).strip_edges()
		var w := maxf(_wide(text, size) + high * 0.75, high * 1.35)
		var hex := func(e: float) -> PackedVector2Array:
			var c := high * 0.3
			return [Vector2(x + e, y), Vector2(x + c + e * 0.4, y - high / 2 + e), Vector2(x + w - c - e * 0.4, y - high / 2 + e), Vector2(x + w - e, y), Vector2(x + w - c - e * 0.4, y + high / 2 - e), Vector2(x + c + e * 0.4, y + high / 2 - e)]
		_painter.draw_colored_polygon(hex.call(0.0), Color.WHITE); _painter.draw_colored_polygon(hex.call(high * 0.07), BLUE)
		_word(text, x + w / 2, y, size, w, Color.WHITE, true)
		return w
	var back := GREEN if kind == "E" else YELLOW if _country == "de" else BLUE if _look[0] == GREEN else Color("c8202a") if _country in ["fr", "it", "es", "nl"] else GREEN
	if _country == "de" and kind == "B": text = ref.substr(1).strip_edges()
	var ink := Color("111111") if back == YELLOW else Color.WHITE
	var w := maxf(_wide(text, size) + high * 0.5, high * 1.1)
	_round(Rect2(x, y - high / 2, w, high), ink, high * 0.14); _round(Rect2(x + high * 0.05, y - high * 0.45, w - high * 0.1, high * 0.9), back, high * 0.11)
	_word(text, x + w / 2, y, size, w, ink, true)
	return w
## turn: 0 up, positive to the right (radians).
func _arrow(at: Vector2, high: float, turn: float, ink: Color) -> void:
	var m := Transform2D(turn, at)
	var p: PackedVector2Array = [Vector2(0, -0.5), Vector2(0.34, -0.14), Vector2(0.34, 0.06), Vector2(0.09, -0.2), Vector2(0.09, 0.5), Vector2(-0.09, 0.5), Vector2(-0.09, -0.2), Vector2(-0.34, 0.06), Vector2(-0.34, -0.14)]
	for i in p.size(): p[i] = m * (p[i] * high)
	_painter.draw_colored_polygon(p, ink)
## The mark of an exit with its number: a road that forks.
func _fork(x: float, y: float, high: float, ink: Color) -> float:
	_painter.draw_line(Vector2(x + high * 0.25, y + high * 0.45), Vector2(x + high * 0.25, y - high * 0.45), ink, high * 0.16)
	_painter.draw_polyline([Vector2(x + high * 0.25, y + high * 0.3), Vector2(x + high * 0.62, y - high * 0.1), Vector2(x + high * 0.62, y - high * 0.45)], ink, high * 0.13)
	return high * 0.85
func _plane(at: Vector2, r: float, ink: Color) -> void:
	var p: PackedVector2Array = [Vector2(1, 0), Vector2(0.75, 0.12), Vector2(0.3, 0.12), Vector2(-0.15, 0.85), Vector2(-0.38, 0.85), Vector2(-0.12, 0.12), Vector2(-0.6, 0.1), Vector2(-0.82, 0.36), Vector2(-0.98, 0.36), Vector2(-0.86, 0)]
	for i in range(p.size() - 2, 0, -1): p.append(p[i] * Vector2(1, -1))
	for i in p.size(): p[i] = at + p[i].rotated(-0.6) * r
	_painter.draw_colored_polygon(p, ink)

## As it stands on the signs over there: "West 11th Street" is "W 11th St".
const SHORT := { "street": "St", "avenue": "Ave", "boulevard": "Blvd", "road": "Rd", "drive": "Dr", "lane": "Ln", "court": "Ct", "place": "Pl", "square": "Sq", "parkway": "Pkwy", "highway": "Hwy", "terrace": "Ter", "west": "W", "east": "E", "north": "N", "south": "S" }
func _short(name: String) -> String:
	if _country not in ["us", "ca"]: return name
	var w := name.split(" ")
	for i in w.size(): if w.size() > 1 and (i == w.size() - 1 or i == 0 and w.size() > 2) and SHORT.has(w[i].to_lower()): w[i] = SHORT[w[i].to_lower()]
	return " ".join(w)
func _distance(m: int) -> String:
	if _country in ["us", "gb"]: return { 1000: "½ mile", 500: "¼ mile" }.get(m, "%d yd" % m) if _country == "us" else { 1000: "⅔ m", 500: "⅓ m" }.get(m, "%d yds" % m)
	return "%d m" % m

func _face(it: Dictionary, W: float, H: float) -> void:
	var c := _painter
	var board := _board(it)
	var ink := Color("111111") if _dark(board) else Color("f4f6f8")
	if it.kind == "street":
		c.draw_rect(Rect2(0, 0, W, H), board)
		if _rim != null:
			c.draw_rect(Rect2(0, 0, W, H), _rim); var e := minf(H * 0.09, 3.5)
			c.draw_rect(Rect2(e, e, W - 2 * e, H - 2 * e), board)
		_word(_short(it.names[0]).to_upper() if _caps else _short(it.names[0]), W / 2.0, H / 2.0, int(H * (0.72 if _rim == null else 0.56)), W * 0.9, ink, true)
		return
	c.draw_rect(Rect2(0, 0, W, H), ink)
	var e := minf(5.0, W * 0.05)
	if it.kind == "beacon":
		_round(Rect2(e, e, W - 2 * e, H - 2 * e), board, 4)
		var top := 0.0
		if it.number: top = 34.0; _word(it.number, W / 2, 20, 26, W - 8, ink, true)
		var s: float = 1.0 if it.arrow == "right" else -1.0
		var gap: float = (H - top) / (it.metres + 1.0)
		for i: int in it.metres:
			var y: float = top + gap * (i + 1)
			c.draw_colored_polygon([Vector2(e, y + s * 13 - 7), Vector2(W - e, y - s * 13 - 7), Vector2(W - e, y - s * 13 + 7), Vector2(e, y + s * 13 + 7)], ink)
		return
	if it.kind == "arena":
		c.draw_rect(Rect2(0, 0, W, H), Color("14161b"))
		c.draw_rect(Rect2(0, H * 0.88, W, H * 0.05), Color("d8b13c"))
		_word(_arena(it).to_upper(), W / 2.0, H * 0.45, int(H * 0.66), W * 0.94, Color("f6f3e6"), true)
		return
	if it.kind == "score":
		c.draw_rect(Rect2(0, 0, W, H), Color("08090b"))
		c.draw_rect(Rect2(W * 0.02, H * 0.04, W * 0.96, H * 0.92), Color("343840"), false, 6.0)
		_word(tr("HOME"), W * 0.25, H * 0.2, int(H * 0.15), W * 0.4, Color("e8e8e0"), true)
		_word(tr("GUESTS"), W * 0.75, H * 0.2, int(H * 0.15), W * 0.4, Color("e8e8e0"), true)
		for k in mini(2, it.names.size()): _word(it.names[k], W * (0.25 + 0.5 * k), H * 0.54, int(H * 0.46), W * 0.4, Color("ffb020"), true)
		_word(":", W * 0.5, H * 0.5, int(H * 0.4), W * 0.1, Color("ffb020"), true)
		_word("%d'" % it.metres, W * 0.5, H * 0.87, int(H * 0.14), W * 0.3, Color("7fe08a"), true)
		return
	_round(Rect2(e, e, W - 2 * e, H - 2 * e), board, 14)
	var right: bool = it.arrow != "left"
	var turn := PI / 4 if right else -PI / 4
	const PAD := 26.0
	match it.kind:
		"nose":
			_arrow(Vector2(W - 34 if right else 34.0, H / 2), 62, turn, ink)
			_word(_look[2], (W - 56) / 2 + (6.0 if right else 56.0), H / 2, 54, W - 78, ink, true)
		"announce":
			var x := W / 2 - (55.0 if it.number else 22.0)
			x += _fork(x, 58, 64, ink)
			if it.number: _word(it.number, x + 6, 58, 66, 160, ink)
			if it.ref: _badge(it.ref, PAD - 6, 52, 46)
			_word(it.junction, W / 2, 150, 66, W - 2 * PAD, ink, true)
			_word(_distance(it.metres), W / 2, 238, 58, W - 2 * PAD, ink, true)
		"ahead":
			var x := PAD + 62.0
			var y := 58.0
			var room := W - x - PAD
			if it.ref: _badge(it.ref, x, y, 50)
			var first := y
			for n: String in it.names: y += 62.0; _word(n, x, y, 54, room, ink)
			_arrow(Vector2(PAD + 22, (first + y) / 2), minf(118.0, y - first + 74), 0.0, ink)
			y += 40.0
			c.draw_line(Vector2(e + 6, y), Vector2(W - e - 6, y), ink, 4.0)
			var left := PAD if right else x
			var from := y
			y += 40.0
			var bx := left
			if it.number: bx += _fork(bx, y, 44, ink); bx += _word(it.number, bx + 2, y, 42, 90, ink) + 16
			for v: String in it.via: bx += _badge(v, bx, y, 44) + 10
			if it.airport: _plane(Vector2(bx + 24, y), 22, ink)
			for n: String in it.off: y += 58.0; _word(n, left, y, 54, room, ink)
			_arrow(Vector2(W - PAD - 26 if right else PAD + 26, (from + H) / 2), minf(104.0, H - from - 40), turn, ink)
		"exit":
			var ax := W - PAD - 24 if right else PAD + 24
			var x := PAD if right else PAD + 70
			var y := 50.0
			var bx := x
			if it.number: bx += _fork(bx, y, 46, ink); bx += _word(it.number, bx + 2, y, 44, 90, ink) + 16
			for v: String in it.via: bx += _badge(v, bx, y, 48) + 10
			if it.airport: _plane(Vector2(bx + 26, y), 24, ink)
			for n: String in it.names: y += 64.0; _word(n, x, y, 56, W - 2 * PAD - 72, ink)
			_arrow(Vector2(ax, H / 2 + 14), 100, turn, ink)
		"through":
			var y := 50.0
			if it.ref: _badge(it.ref, PAD, y, 50)
			for n: String in it.names: y += 60.0; _word(n, PAD, y, 56, W - 2 * PAD, ink)
			var n := maxi(1, int(str(it.arrow).substr(4)))
			for i in n: _arrow(Vector2(W * (i + 0.5) / n, H - 40), 58, PI, ink)
