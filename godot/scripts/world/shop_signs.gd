class_name ShopSigns
extends Node3D
## Signs of shops, with the names the map knows: a board over every shop window and a blade with a
## pictogram beside it. All of them are two MultiMeshes; the lettering of the nearest ones is painted
## on a sheet (a SubViewport) whenever others become the nearest.

const COLS := 4
const ROWS := 16
const SLOT := Vector2(512, 128)
const REACH := 95.0                # m: farther signs show their pictogram
const FONTS := { "plain": "oswald", "hand": "pacifico", "fat": "lobster", "round": "righteous", "old": "playfair-display", "slab": "alfa-slab-one", "tall": "bebas-neue" }
## Per word of the map: pictogram (tools/make-ads.mjs, ICONS), the line under a name, fonts, boards
## (colour, letters: 0 cream, 1 gold, 2 black, 3 red), styles (0 board, 1 light box, 2 neon).
const FOOD := [["8c1c1c", 0], ["1f4a34", 1], ["241a16", 1], ["b5471b", 0], ["f1e6cf", 3]]
const COOL := [["17406b", 0], ["0f6a6a", 0], ["2a2d35", 0], ["ece8de", 2]]
const DARK := [["120d1c", 0], ["0c1420", 0], ["1c0c10", 1]]
const KINDS := {
	"FOOD": [0, "Restaurant", "old fat slab", FOOD, "013"], "CAFE": [1, "Coffee & cake", "hand fat old", [["4a2d1c", 0], ["ead9bb", 2], ["2f5148", 0], ["b8757a", 0]], "01"],
	"BAR": [2, "Bar", "round hand tall", DARK, "2"], "PUB": [3, "Pub", "old slab", [["16341f", 1], ["3a1712", 1], ["1a1a1a", 1]], "02"], "CLUB": [4, "Club", "round tall", DARK, "2"],
	"CINEMA": [5, "Cinema", "tall slab", [["6d0f16", 1], ["15151b", 1]], "12"], "+": [6, "Pharmacy", "plain", [["f4f4ef", 3], ["0c7a3e", 0]], "1"], "BANK": [7, "Bank", "plain old", [["123a68", 0], ["7a1420", 0], ["1c4a3c", 0]], "1"],
	"GAS": [8, "Fuel", "plain tall", [["f0b81c", 2], ["0f4c9a", 0], ["c7241c", 0]], "1"], "CASINO": [9, "Casino", "round slab", DARK, "2"], "ICE": [10, "Ice cream", "hand fat", [["f3b6c3", 2], ["9fd6d2", 2], ["f6ead0", 3]], "01"],
	"EXCHANGE": [11, "Exchange", "plain", [["f0c52a", 2]], "1"], "THEATRE": [12, "Theatre", "old", [["5a0f1c", 1], ["16161c", 1]], "1"], "PIZZA": [13, "Pizza & pasta", "fat hand", [["1c6b34", 0], ["c22a1e", 0], ["f3ead6", 3]], "012"],
	"BURGER": [14, "Burgers", "slab round", [["d98a16", 2], ["7a1c14", 0], ["1b1b1b", 1]], "12"], "SUSHI": [15, "Sushi", "round tall", [["151518", 3], ["a81e26", 0]], "12"], "KEBAB": [16, "Kebab", "fat plain", [["c9261d", 0], ["f1c232", 3], ["166b3a", 0]], "12"],
	"NOODLES": [17, "Noodles", "round tall", [["b51f1f", 1], ["1a1a1c", 1]], "12"], "CHICKEN": [18, "Chicken", "slab fat", [["d42a1f", 0], ["f0b429", 3]], "1"], "MARKET": [19, "Supermarket", "plain slab", [["1d7a38", 0], ["c91f26", 0], ["12519c", 0], ["f0c81e", 2]], "1"],
	"24/7": [20, "Open late", "tall plain", [["15502f", 0], ["c23a16", 0], ["1b3a78", 0]], "12"], "BAKERY": [21, "Bakery", "old hand fat", [["6b3d1c", 1], ["e9d3a8", 2], ["8a2f1c", 0]], "01"], "MEAT": [22, "Butcher", "slab old", [["8e1b1f", 0], ["f1ece2", 3]], "01"],
	"HAIR": [23, "Hair", "round hand tall", [["1b1b20", 0], ["c9a6a0", 2], ["275b66", 0]], "012"], "BEAUTY": [24, "Beauty", "hand old", [["d9a3b1", 2], ["2a1a24", 1]], "12"], "FASHION": [25, "Fashion", "tall old plain", [["111113", 0], ["efeae2", 2], ["7b2b3a", 0]], "01"],
	"SHOES": [26, "Shoes", "tall fat", [["3a2a20", 0], ["1d3a5a", 0]], "01"], "GARAGE": [27, "Car repair", "slab tall", [["1c3f7a", 0], ["f0b41c", 2], ["2a2a2c", 1]], "01"], "CARS": [28, "Cars", "tall plain", COOL, "1"], "ELECTRO": [29, "Electronics", "plain round", COOL, "12"],
	"PHONES": [30, "Phones & repair", "plain round", [["0f7fa8", 0], ["d8281f", 0], ["6a1f8a", 0]], "12"], "LIQUOR": [31, "Wine & spirits", "old slab", [["3a0f1e", 1], ["1a2a1e", 1]], "02"], "TATTOO": [32, "Tattoo", "fat tall", DARK, "2"], "OPTIC": [33, "Optician", "plain round", COOL, "1"],
	"FLOWERS": [34, "Flowers", "hand fat", [["2c6b45", 0], ["f1e3e6", 3], ["6a3a72", 0]], "0"], "BOOKS": [35, "Books", "old", [["1f3c33", 1], ["5a1a1c", 1], ["e8ddc6", 2]], "0"], "GOLD": [36, "Jeweller", "old", [["101318", 1], ["2b1420", 1]], "01"], "KIOSK": [37, "Newsagent", "plain slab", [["f2cf1e", 2], ["c9201c", 0], ["1b4a8f", 0]], "1"],
	"LAUNDRY": [38, "Laundry", "round", [["1c7fb8", 0], ["e8f1f4", 2]], "12"], "PAWN": [39, "Pawnbroker", "slab", [["1a1a1c", 1], ["8a1a1a", 1]], "02"], "HOTEL": [40, "Hotel", "old tall", [["141b2c", 1], ["5a1420", 1], ["ece6d8", 2]], "12"], "MOTEL": [41, "Motel", "round hand", DARK, "2"],
	"HOSTEL": [42, "Hostel", "round plain", [["e06a1c", 0], ["1f7a78", 0]], "1"], "ROOMS": [41, "Rooms", "old", [["3a4a3a", 0], ["ece3cf", 2]], "0"], "GYM": [43, "Fitness", "tall slab", [["141416", 1], ["c8201c", 0], ["f0c81c", 2]], "12"], "SHOP": [45, "Shop", "plain round old tall", COOL + FOOD, "01"] }
const INKS: Array[Color] = [Color("f6f1e2"), Color("f0c04a"), Color("15161c"), Color("c1281f")]
const NEON: Array[Color] = [Color("ff5fb4"), Color("4fe9ff"), Color("8dff8f"), Color("ffd75a"), Color("ff9550"), Color("c58cff"), Color("ff6b62")]

## Who hangs letters down the front, builds a canopy over the door, puts the name on the roof.
const TALL: Array[String] = ["BAR", "PUB", "CLUB", "CINEMA", "CASINO", "THEATRE", "HOTEL", "HOSTEL", "PIZZA", "KEBAB", "SUSHI", "NOODLES", "BURGER", "CHICKEN", "24/7", "TATTOO", "LIQUOR", "GYM", "FOOD", "GAMES", "PAWN"]
const CANOPY: Array[String] = ["CINEMA", "THEATRE", "CASINO", "CLUB", "HOTEL"]
const ROOF: Array[String] = ["HOTEL", "BANK", "CASINO", "CINEMA", "MARKET", "THEATRE", "ELECTRO", "FASHION"]
enum { BOARD, BOX, NEON_BOARD, BLADE, DOWN, OVER_DOOR, ON_ROOF }        # shop_sign.gdshader knows them
const LAMPS := 10                  # signs next to the player whose light is a light of the engine

var real := false                  # they are allowed (Forward+)
var night := 0.0
var pool: MultiMesh                # the light on the ground of all signs
var list: Array[Dictionary] = []
var _lamps: Array[OmniLight3D] = []
var _lit := {}                     # pool index -> its colour, where a real light replaces it
const BLOCK := 400.0               # m: signs are drawn by blocks of the city
var _blocks: Array[MultiMeshInstance3D] = []
var _seats: Array[Array] = []      # sign -> [MultiMesh of its board, number there, of its blade or null, number there]
var _box: ArrayMesh
var _skin: ShaderMaterial
var _poles := MultiMeshInstance3D.new()     # striped, beside the board of a hairdresser
var _sheet: SubViewport
var _painter: Control
var _cells := {}                   # 10 m -> signs that throw light there
var _slots: Array[int] = []        # which sign is painted where, -1 none
var _fonts := {}
var _icons: Texture2D
var _wait := 0.0
var _own := {}                    # how they look in another time (eras/<id>.json, signs)
var _size := 1.0

func _init(mats: Materials) -> void:
	for k: String in FONTS:
		var f: FontFile = load("res://assets/fonts/signs/%s.woff2" % FONTS[k])
		f.fallbacks = [Signs.font(), ThemeDB.fallback_font] as Array[Font]
		_fonts[k] = f
	_icons = Materials.texture("shop_icons")
	_sheet = SubViewport.new()
	_sheet.size = Vector2i(2048, 2048) if not Settings.light else Vector2i(1024, 1024)
	_sheet.size_2d_override = Vector2i(2048, 2048); _sheet.size_2d_override_stretch = true
	_sheet.disable_3d = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_painter = Control.new()
	_painter.size = Vector2(2048, 2048)
	_painter.draw.connect(_paint)
	_sheet.add_child(_painter); add_child(_sheet)
	_slots.resize(COLS * ROWS); _slots.fill(-1)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var m := mats.wet(Materials.shader("shop_sign", { "icons": _icons, "class_colour": mats.class_colour("signage") }))
	m.set_shader_parameter("sheet", _sheet.get_texture())
	_box = _shifted(box); _skin = m

	var c := CylinderMesh.new()
	c.top_radius = 0.085; c.bottom_radius = 0.085; c.height = 0.95; c.radial_segments = 14; c.rings = 1
	_poles.multimesh = MultiMesh.new(); _poles.multimesh.transform_format = MultiMesh.TRANSFORM_3D; _poles.multimesh.mesh = c
	_poles.material_override = mats.shader("barber_pole", { "class_colour": mats.class_colour("signage") })
	add_child(_poles)

## The box stands on y = 0 with its back at z = 0.
static func _shifted(b: BoxMesh) -> ArrayMesh:
	var a := b.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i] += Vector3(0, 0.5, 0.5)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## signs: OsmMap.signs(), shops: what places.json knows about them.
func build(signs: Array, shops: Array, map: OsmMap = null) -> void:
	_own = Era.now.data.get("signs", {})
	pool = null; _lit.clear()
	for l in _lamps: l.visible = false
	list.clear(); _cells.clear(); _slots.fill(-1); _wait = 0.0
	var cells := {}
	var known := {}
	for s: Dictionary in shops: known[Vector2i(roundi(s.x), roundi(s.y))] = s
	for s: Dictionary in signs:
		if s.get("stand", false): continue
		var it := { "x": s.x, "y": s.y, "h": s.h, "nx": s.nx, "ny": s.ny, "word": s.word, "name": "", "slot": -1 }
		var room: float = s.get("w", 3.0)
		for i in range(-1, 2): for j in range(-1, 2):
			var q: Dictionary = known.get(Vector2i(roundi(s.x) + i, roundi(s.y) + j), {})
			if q and absf(q.x - s.x) < 0.6 and absf(q.y - s.y) < 0.6: it.name = str(q.get("name", "")).strip_edges(); room = maxf(room, q.get("room", 0.0))
		var k: Array = KINDS.get(s.word, KINDS.SHOP)
		var dice := hash([it.name, s.word, roundi(s.x), roundi(s.y)])
		it.icon = k[0]; it.line = k[1]
		var fonts: PackedStringArray = k[2].split(" ")
		it.font = fonts[dice % fonts.size()]
		var board: Array = k[3][(dice >> 4) % k[3].size()]
		it.board = Color(board[0]); it.ink = board[1]
		it.style = int(k[4][(dice >> 9) % k[4].length()]) % 3
		it.neon = NEON[(dice >> 13) % NEON.size()]
		if _own: _other_time(it, dice)
		# Every firm has another way of writing its name.
		it.text = it.name if it.name else tr(k[1])
		it.under = tr(k[1]) if it.name and it.name.to_lower().find(tr(k[1]).to_lower()) < 0 and (dice >> 17) % 3 else ""
		it.side = 1.0 if (dice >> 20) & 1 else -1.0
		it.H = 0.78 + 0.16 * ((dice >> 21) % 4) / 3.0
		it.W = clampf(minf(room, it.H * (1.7 + 0.36 * maxf(4.0, it.text.length()))), 1.6, 8.5)
		var c := Vector2i(floori(s.x / 10.0), floori(s.y / 10.0))
		var lit := Vector2i(floori((s.x + s.nx * 2.08) / 10.0), floori((s.y + s.ny * 2.08) / 10.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(it); list.append(it)
		for i in range(-1, 2): for j in range(-1, 2):
			var q := lit + Vector2i(i, j)
			if not _cells.has(q): _cells[q] = []
			_cells[q].append(it)
	# Neighbours on one wall share it.
	for it in list:
		for i in range(-1, 2): for j in range(-1, 2):
			for q: Dictionary in cells.get(Vector2i(floori(it.x / 10.0) + i, floori(it.y / 10.0) + j), []):
				if is_same(q, it) or q.nx * it.nx + q.ny * it.ny < 0.9: continue
				var d := Vector2(q.x - it.x, q.y - it.y)
				if absf(d.dot(Vector2(it.nx, it.ny))) < 0.6: it.W = clampf(minf(it.W, d.length() - 0.15), 0.8, it.W)
	if map: _grow(map)
	_place()
## Another time: all of them black boxes with tubes in few colours.
func _other_time(it: Dictionary, dice: int) -> void:
	var inks: Array = _own.inks
	var fonts: PackedStringArray = str(_own.fonts).split(" ")
	it.board = Color(_own.board); it.neon = Color(inks[(dice >> 13) % inks.size()])
	it.ink = 3 if it.neon.g < 0.4 else 0
	it.font = fonts[dice % fonts.size()]; it.style = NEON_BOARD
## More of them, where the house is high enough: down the front, over the door, on the roof.
func _grow(map: OsmMap) -> void:
	var more: Array[Dictionary] = []
	for it in list:
		var dice := hash([it.text, roundi(it.x * 3.0), roundi(it.y * 3.0), "more"])
		var up := 0.0                      # m of wall above the board
		while up < 34.0 and map.shot_blocked(it.x - it.nx * 0.9, it.y - it.ny * 0.9, it.h + 4.4 + up): up += 1.0
		var at := { "x": it.x, "y": it.y, "h": it.h, "nx": it.nx, "ny": it.ny, "word": it.word, "slot": -1, "icon": it.icon, "line": it.line, "under": "", "side": it.side, "board": it.board, "ink": it.ink, "neon": NEON[(dice >> 3) % NEON.size()], "font": it.font, "of": it }
		if it.word in CANOPY and it.W > 2.4 and (dice >> 8) % 4 and not map.shot_blocked(it.x + it.nx * 1.3, it.y + it.ny * 1.3, it.h + 3.6): it.style = OVER_DOOR
		if _own: at.neon = it.neon
		if (it.word in TALL or _own) and up >= 4.0 and (dice >> 12) % 100 < int(_own.get("down", 62)):
			var t: String = tr(it.line).to_upper()
			if t.length() > 8 or " " in t: t = str(it.word)
			var q := at.duplicate()
			q.text = t; q.style = DOWN; q.H = clampf(t.length() * (1.1 if _own else 0.74) + 0.5, 2.6, minf(up - 0.6, 11.0 if _own else 7.0)); q.W = q.H / 5.2; q.icon = it.icon
			more.append(q)
		if it.word in ROOF and up >= 6.0 and up < 34.0 and (dice >> 20) % 100 < 45:
			var q := at.duplicate()
			q.text = it.text if it.text.length() < 15 else tr(it.line); q.style = ON_ROOF; q.H = 2.1; q.up = up + 4.4
			q.W = clampf(q.H * (0.5 + 0.5 * str(q.text).length()), 3.5, 8.4)
			more.append(q)
	list.append_array(more)

## What the sign over (x, y) throws on the pavement, `else_` where there is none.
func light_of(x: float, y: float, else_: Color, index := -1) -> Color:
	for it: Dictionary in _cells.get(Vector2i(floori(x / 10.0), floori(y / 10.0)), []):
		if Vector2(it.x + it.nx * 2.08 - x, it.y + it.ny * 2.08 - y).length() > 0.4: continue
		it.pool = index
		if it.style == 2: return it.neon.srgb_to_linear()
		var c: Color = it.board if it.board.get_luminance() > INKS[it.ink].get_luminance() else INKS[it.ink]
		return c.srgb_to_linear().lerp(Color(1.0, 0.75, 0.45), 0.5) * 0.55
	return else_

func _many(n: int) -> MultiMesh:
	if n == 0: return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = _box; mm.instance_count = n
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm; o.material_override = _skin; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(o); _blocks.append(o)
	return mm
## Signs are as large as people, and hang as high as the shop windows end.
func fit(size: float) -> void:
	if size != _size: _size = size; _place()
func _place() -> void:
	for o in _blocks: o.queue_free()
	_blocks.clear(); _seats.clear()
	var parts := {}                # block -> [signs, those with a blade]
	for i in list.size():
		var c := Vector2i(floori(list[i].x / BLOCK), floori(list[i].y / BLOCK))
		if not parts.has(c): parts[c] = [0, 0]
		_seats.append([c, parts[c][0], null, parts[c][1]]); parts[c][0] += 1
		if list[i].style < DOWN: _seats[i][2] = c; parts[c][1] += 1
	for c: Vector2i in parts: parts[c] = [_many(parts[c][0]), _many(parts[c][1])]
	for s in _seats: s[2] = parts[s[0]][1] if s[2] != null else null; s[0] = parts[s[0]][0]
	var salons := list.filter(func(q: Dictionary) -> bool: return q.word == "HAIR" and q.style < DOWN)
	_poles.multimesh.instance_count = salons.size()
	for i in salons.size():
		var it: Dictionary = salons[i]
		var out := Vector3(it.nx, 0, -it.ny)
		_poles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _size), World.to_godot(it.x, it.y, it.h + (3.12 + it.H * 0.5) * _size) + out * 0.16 * _size - Vector3.UP.cross(out) * it.side * (it.W * 0.5 + 0.14) * _size))
	for i in list.size():
		var it := list[i]
		var boards: MultiMesh = _seats[i][0]
		var blades: MultiMesh = _seats[i][2]
		var j: int = _seats[i][1]
		var k: int = _seats[i][3]
		var out := Vector3(it.nx, 0, -it.ny)
		var side := Vector3.UP.cross(out)
		var at := World.to_godot(it.x, it.y, it.h + 3.12 * _size) - out * 0.11
		var paint := Color(it.board.srgb_to_linear(), [0.1, 0.4, 0.6, 0.9][it.ink])
		if it.style >= DOWN:
			var deep := 1.75 if it.style == OVER_DOOR else 0.2
			if it.style == OVER_DOOR: boards.set_instance_transform(j, Transform3D(Basis(side * it.W * _size, Vector3.UP * it.H * _size, out * deep * _size), at))
			elif it.style == ON_ROOF: boards.set_instance_transform(j, Transform3D(Basis(side * it.W, Vector3.UP * it.H, out * deep), World.to_godot(it.x, it.y, it.h + it.up + 0.5) - out * 0.7))
			else:
				var from: float = it.side * (it.of.W * 0.5 - 0.1) * _size
				boards.set_instance_transform(j, Transform3D(Basis(side * 0.2, Vector3.UP * it.H, out * it.W), at + side * from + Vector3.UP * 1.15 + out * 0.25))
			boards.set_instance_color(j, paint if it.style == OVER_DOOR else Color(it.neon.srgb_to_linear(), 0.1))
			_tell(i); continue
		boards.set_instance_transform(j, Transform3D(Basis(side * it.W * _size, Vector3.UP * it.H * _size, out * 0.17 * _size), at))
		var b: float = 0.72 * _size
		blades.set_instance_transform(k, Transform3D(Basis(side * 0.12 * _size, Vector3.UP * b, out * b), at + side * it.side * (it.W * 0.5 - 0.1) * _size + Vector3.UP * (it.H + 0.1) * _size + out * 0.1 * _size))
		var ink: float = [0.1, 0.4, 0.6, 0.9][it.ink]
		boards.set_instance_color(j, Color(it.board.srgb_to_linear(), ink))
		blades.set_instance_color(k, Color(it.board.srgb_to_linear(), ink))
		blades.set_instance_custom_data(k, Color(-1, 3, it.icon, 1))
		_tell(i)
func _tell(i: int) -> void: _seats[i][0].set_instance_custom_data(_seats[i][1], Color(list[i].slot, list[i].style, list[i].icon, list[i].W / list[i].H))

func step(dt: float, focus: Vector3) -> void:
	_wait -= dt
	if _wait > 0.0 or list.is_empty(): return
	_wait = 0.4
	var near: Array[Vector2] = []
	for i in list.size():
		var d := Vector2(list[i].x - focus.x, -list[i].y - focus.z).length()
		if list[i].style == ON_ROOF: d *= 0.6
		if d < REACH: near.append(Vector2(d - (8.0 if list[i].slot >= 0 else 0.0), i))       # who has a place keeps it for a while
	near.sort()
	_shine(near)
	if near.size() > _slots.size(): near.resize(_slots.size())
	var want := {}
	for q in near: want[int(q.y)] = true
	var fresh := false
	for k in _slots.size():
		var i := _slots[k]
		if i >= 0 and not want.has(i): list[i].slot = -1; _tell(i); _slots[k] = -1
		elif i >= 0: want.erase(i)
	var free := 0
	for i: int in want:
		while _slots[free] >= 0: free += 1
		_slots[free] = i; list[i].slot = free; fresh = true
	if not fresh: return
	_painter.queue_redraw()
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	# The new ones show their letters once they are painted.
	await RenderingServer.frame_post_draw
	for i: int in want: if i < list.size(): _tell(i)

## The nearest signs light their street for real; their painted light on the ground steps back.
func _shine(near: Array[Vector2]) -> void:
	var used := {}
	var n := 0
	if real and night > 0.05:
		while _lamps.size() < LAMPS:
			var l := OmniLight3D.new()
			l.omni_attenuation = 0.9; l.light_specular = 1.0; l.visible = false
			_lamps.append(l); add_child(l)
		var taken: Array[Vector3] = []
		for q in near:
			if n >= LAMPS: break
			var it := list[int(q.y)]
			if it.style == ON_ROOF: continue
			var out := Vector3(it.nx, 0, -it.ny)
			var at := World.to_godot(it.x, it.y, it.h + (4.2 if it.style == DOWN else 2.7)) + out * (2.4 if it.style == OVER_DOOR else 1.5)
			if taken.any(func(p: Vector3) -> bool: return p.distance_to(at) < 3.2): continue
			taken.append(at)
			var bright: bool = it.style in [NEON_BOARD, DOWN]
			var c: Color = it.neon if bright else Color("ffd9a0").lerp(it.board.lightened(0.4), 0.35)
			var l := _lamps[n]
			l.position = at; l.light_color = c; l.omni_range = 10.0 if bright else 8.0
			l.light_energy = night * (9.0 if bright else 6.0 if it.style == OVER_DOOR else 3.2) / PI * smoothstep(70.0, 45.0, q.x)
			l.visible = true; n += 1
			if it.get("pool", -1) >= 0: used[it.pool] = true
	for i in range(n, _lamps.size()): _lamps[i].visible = false
	if pool == null: return
	for k: int in _lit.keys(): if not used.has(k): pool.set_instance_color(k, _lit[k]); _lit.erase(k)
	for k: int in used: if not _lit.has(k): _lit[k] = pool.get_instance_color(k); pool.set_instance_color(k, _lit[k] * 0.12)

func _paint() -> void:
	for k in _slots.size():
		if _slots[k] < 0 or _slots[k] >= list.size(): continue
		@warning_ignore("integer_division")
		var at := Vector2(k % COLS, k / COLS) * SLOT
		var it := list[_slots[k]]
		if it.style == DOWN:           # lies on its side
			_painter.draw_set_transform_matrix(Transform2D(Vector2(0, -1), Vector2(SLOT.x / (SLOT.y * it.H / it.W), 0), at + Vector2(0, SLOT.y)))
			_down(it, SLOT.y, SLOT.y * it.H / it.W); continue
		# Painted as wide as it will be, squeezed into its place on the sheet.
		var W: float = SLOT.y * it.W / it.H
		_painter.draw_set_transform(at, 0.0, Vector2(SLOT.x / W, 1.0))
		_sign(it, W, SLOT.y)
	_painter.draw_set_transform(Vector2.ZERO)

## A frame with stepped corners, as tubes: every corner goes in twice.
func _steps(r: Rect2, s: float, ink: Color) -> void:
	var p := PackedVector2Array()
	for q: Array in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
		var l: Array[Vector2] = [Vector2(0, 2), Vector2(1, 2), Vector2(1, 1), Vector2(2, 1), Vector2(2, 0)]
		if q[1].x * q[1].y < 0.0: l.reverse()
		for v in l: p.append(q[0] + v * s * q[1])
	p.append(p[0])
	for k: Array in [[11.0, 0.14], [7.0, 0.28]]: _painter.draw_polyline(p, Color(ink, k[1]), k[0])
	_painter.draw_polyline(p, ink.lightened(0.25), 3.0)
## Letters one below the other in a frame of tubes.
func _down(it: Dictionary, W: float, H: float) -> void:
	var c := _painter
	var ink: Color = it.neon
	c.draw_rect(Rect2(0, 0, W, H), Color("100e16"))
	if _own: _steps(Rect2(9, 9, W - 18, H - 18), 9.0, ink)
	else:
		for r in 3: c.draw_rect(Rect2(9 - r * 2, 9 - r * 2, W - 18 + r * 4, H - 18 + r * 4), Color(ink, 0.26 - 0.07 * r), false, 4.0 + 4.0 * r)
		c.draw_rect(Rect2(9, 9, W - 18, H - 18), ink.lightened(0.4), false, 4.0)
	var f: FontFile = _fonts.round if _own else _fonts.tall
	var step: float = (H - 50.0) / str(it.text).length()
	var size := int(minf(step * 1.12, W * 1.05))
	for i in str(it.text).length():
		var ch: String = it.text[i]
		var at := Vector2((W - f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) / 2.0, 25.0 + step * (i + 0.5) + size * 0.35)
		c.draw_string_outline(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, Color(ink, 0.18)); c.draw_string_outline(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(ink, 0.45))
		c.draw_string(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink.lightened(0.5))

func _sign(it: Dictionary, W: float, H: float) -> void:
	var c := _painter
	if it.style == ON_ROOF:            # nothing but letters; black is cut away
		var f: FontFile = _fonts[it.font]
		var size := int(H * 0.8)
		size = int(size * minf(1.0, (W - 16.0) / f.get_string_size(it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x))
		var at := Vector2((W - f.get_string_size(it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) / 2.0, H - 18.0)
		c.draw_rect(Rect2(0, 0, W, H), Color.BLACK)
		c.draw_string_outline(f, at, it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, it.neon.darkened(0.25))
		c.draw_string(f, at, it.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, it.neon.lightened(0.45))
		return
	var neon: bool = it.style == 2
	var board: Color = it.board
	if _own: pass
	elif neon: board = board.darkened(0.55) if board.get_luminance() < 0.3 else Color("17151c")
	var ink: Color = it.neon if neon else INKS[it.ink]
	c.draw_rect(Rect2(0, 0, W, H), board)
	# Light falls from above; below it the board is darker.
	c.draw_polygon([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)], [board.lightened(0.16), board.lightened(0.1), board.darkened(0.16), board.darkened(0.1)])
	var kind := hash(it.text) & 3
	if _own: _steps(Rect2(8, 8, W - 16, H - 16), 7.0, ink)
	elif neon:
		for r in 3: c.draw_rect(Rect2(8 - r * 2, 8 - r * 2, W - 16 + r * 4, H - 16 + r * 4), Color(ink, 0.28 - 0.08 * r), false, 3.0 + 4.0 * r)
		c.draw_rect(Rect2(8, 8, W - 16, H - 16), ink.lightened(0.35), false, 2.5)
	elif kind == 0: c.draw_rect(Rect2(7, 7, W - 14, H - 14), ink, false, 3.0); c.draw_rect(Rect2(13, 13, W - 26, H - 26), Color(ink, 0.6), false, 1.5)
	elif kind == 1: c.draw_rect(Rect2(0, H - 13, W, 7), ink); c.draw_rect(Rect2(0, 6, W, 3), Color(ink, 0.7))
	elif kind == 2: c.draw_colored_polygon([Vector2(0, 0), Vector2(H * 1.12, 0), Vector2(H * 0.9, H), Vector2(0, H)], ink)
	else: c.draw_rect(Rect2(0, 0, W, H), board.darkened(0.45), false, 9.0)
	# Pictogram on the left, where there is room.
	var left := 16.0
	var words: String = it.text
	if W > H * 2.6 or words.length() < 5:
		var s := H * 0.66
		var tone := board if kind == 2 and not neon else ink
		var src := Rect2(Vector2(it.icon % 8, floori(it.icon / 8.0)) * 128.0, Vector2(128, 128))
		if neon: c.draw_texture_rect_region(_icons, Rect2(H * 0.19 - 4, (H - s) / 2 - 4, s + 8, s + 8), src, Color(ink, 0.35))
		c.draw_texture_rect_region(_icons, Rect2(H * 0.19, (H - s) / 2, s, s), src, tone.lightened(0.3) if neon else tone)
		left = H * 1.08 if kind != 2 else H * 1.2
	var f: FontFile = _fonts[it.font]
	var wide := W - left - 16.0
	if it.font == "tall" or it.font == "slab" and words.length() < 9: words = words.to_upper()
	var top: float = H * (0.6 if it.under else 0.74)
	var size := int(top)
	var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# Long names get smaller first, then a second row.
	var rows: Array[String] = [words]
	if w > wide and wide / w < 0.62 and words.contains(" "):
		var cut := 0
		for i in words.length(): if words[i] == " " and absi(i * 2 - words.length()) < absi(cut * 2 - words.length()): cut = i
		if cut > 0: rows = [words.left(cut), words.substr(cut + 1)]; it.under = ""; size = int(H * 0.42)
		w = 0.0
		for r in rows: w = maxf(w, f.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	if w > wide: size = maxi(12, int(size * wide / w))
	var step := size * 1.02
	var block := step * rows.size() + (H * 0.2 if it.under else 0.0)
	var y := (H - block) / 2.0 + f.get_ascent(size) * 0.98 - (f.get_height(size) - step) / 2.0
	for r in rows:
		var x := left + (wide - minf(wide, f.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)) / 2.0
		if neon:
			c.draw_string_outline(f, Vector2(x, y), r, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 13, Color(ink, 0.16)); c.draw_string_outline(f, Vector2(x, y), r, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(ink, 0.4))
		elif it.ink != 2: c.draw_string(f, Vector2(x + 2.5, y + 3), r, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.42))
		c.draw_string(f, Vector2(x, y), r, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink.lightened(0.45) if neon else ink)
		y += step
	if it.under:
		var u: FontFile = _fonts.plain
		var s := int(H * 0.17)
		var line: String = it.under.to_upper()
		var x := left + (wide - u.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x) / 2.0
		c.draw_string(u, Vector2(maxf(left, x), H - (24 if kind == 1 else 19)), line, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(ink, 0.85))
