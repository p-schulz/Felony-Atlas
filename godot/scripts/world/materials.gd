class_name Materials
## The look of the world: textures, the look table and the shader materials made from them
## (assets/textures, written by tools/paint-textures.py and tools/bake-textures.mjs).

const DIR := "res://assets/textures/"
## Drawn by the shader (surface.gdshaderinc, PANEL): which kind of wall.
const MASONRY := { "church_stone": 1, "church_stone_grey": 1, "church_plaster": 2, "church_trim": 2, "church_brick": 3, "church_slate": 4, "church_glass": 5, "church_door": 6, "church_copper": 7, "concrete_smooth": 8, "concrete_foot": 9, "wall_plain": 2, "era_wall": 2, "era_trim": 2 }
## The colours a house can have, as "facade_stone@07": the same list as in core/src/gen/walls.cpp.
const PALETTE := ["1c1b1b", "521f14", "34507e", "3b3939", "8a3a32", "5f5e5f", "7d5043", "3f7a5a", "947171", "a9644f", "7d807d", "a83a30", "cf6d50", "a78f74",
	"c58b72", "a3a49f", "93a9c4", "c0ae91", "7fb39c", "e3ab55", "e6a896", "c2c2bc", "ded0b0", "d7dad7", "dccb72", "f3ebd3", "f0e3ac", "f4f4f0"]
const COLOURED := ["facade_residential", "facade_masonry", "facade_concrete", "facade_industrial", "facade_timber", "facade_stone", "facade_wood", "facade_modern", "facade_stucco", "facade_metal", "wall_plain",
	"roof_pan", "roof_slate", "roof_metal", "roof_flat"]
const PASSES := { "solid": 0, "cut": 1, "blend": 2 }
const SHEETS := { "flat": 0, "fine": 1, "mid": 2, "atlas": 3 }

## Made from others: which, and a colour (linear), roughness, metal, light by day and at night.
const MORE := {
	"cycleway_green": ["cycleway", [0.14, 1.9, 1.05]], "marking_blue": ["marking_yellow", [0.03, 0.14, 0.5]], "floodlight": ["shelter_glass", [0.95, 0.96, 1.0], 0.3, 0.0, 0.25, 2.2, [0.95, 0.97, 1.0]], "beacon": ["shelter_glass", [0.95, 0.36, 0.02], 0.3, 0.0, 0.12, 1.4, [1.0, 0.42, 0.03]],
	"runway": ["road", [0.62, 0.64, 0.68]], "taxiway": ["road", [0.8, 0.8, 0.82]], "apron": ["road_industrial", [1.5, 1.5, 1.48]], "marking_rubber": ["marking_yellow", [0.012, 0.012, 0.013]],
	"hall_white": ["pole_metal", [0.6, 0.6, 0.58], 0.55, 0.1], "hall_grey": ["pole_metal", [0.3, 0.32, 0.34], 0.5, 0.2], "hall_blue": ["pole_metal", [0.13, 0.22, 0.33], 0.5, 0.2],
	"concrete": ["soot", [0.36, 0.35, 0.33], 0.9], "steel": ["pole_metal", [0.09, 0.1, 0.11]], "steel_light": ["pole_metal", [0.36, 0.38, 0.4], 0.45, 0.4], "steel_white": ["pole_metal", [0.68, 0.69, 0.69], 0.5, 0.1], "steel_blue": ["pole_metal", [0.1, 0.2, 0.3], 0.5, 0.3],
	"heap_sand": ["soot", [0.47, 0.34, 0.17], 0.95], "heap_earth": ["soot", [0.15, 0.1, 0.065], 0.95], "scaffold_plate": ["pole_metal", [0.13, 0.2, 0.15], 0.6, 0.2], "basin": ["water", [0.24, 0.42, 0.40]], "pool": ["water", [0.1, 0.75, 0.85]], "scaffold_net": ["net", [0.03, 0.17, 0.09]], "plane_white": ["pole_metal", [0.78, 0.79, 0.8], 0.22, 0.05], "rubber": ["soot", [0.02, 0.02, 0.022], 0.9], "roof_sheet": ["pole_metal", [0.08, 0.16, 0.13], 0.6, 0.2],
	"paint_white": ["pole_metal", [0.72, 0.72, 0.7], 0.55, 0.0], "paint_red": ["pole_metal", [0.5, 0.028, 0.02], 0.5, 0.0], "paint_yellow": ["pole_metal", [0.72, 0.36, 0.015], 0.5, 0.0], "paint_blue": ["pole_metal", [0.02, 0.09, 0.32], 0.45, 0.0],
	"paint_black": ["pole_metal", [0.015, 0.016, 0.02], 0.5, 0.0], "paint_green": ["pole_metal", [0.02, 0.22, 0.1], 0.5, 0.0], "paint_orange": ["pole_metal", [0.75, 0.16, 0.01], 0.5, 0.0], "paint_purple": ["pole_metal", [0.14, 0.03, 0.26], 0.5, 0.0],
	"road_motorway": ["road", [1.0, 1.0, 0.98], 0.9], "road_concrete": ["road", [1.0, 1.0, 0.98], 0.9], "road_shoulder": ["road", [1.25, 1.27, 1.32]], "road_country": ["road", [1.5, 1.5, 1.52]],
	"concrete_smooth": ["soot", [0.6, 0.6, 0.585], 0.82], "concrete_foot": ["soot", [0.55, 0.55, 0.53], 0.85],
	"concrete_wall": ["soot", [0.62, 0.61, 0.58], 0.85], "zinc": ["pole_metal", [0.42, 0.45, 0.47], 0.38, 0.55], "reflector": ["shelter_glass", [0.7, 0.7, 0.68], 0.2, 0.2, 0.0, 0.8, [1.0, 0.97, 0.9]],
	"church_stone": ["soot", [0.53, 0.455, 0.35], 0.9], "church_stone_grey": ["soot", [0.47, 0.45, 0.4], 0.9], "church_brick": ["soot", [0.29, 0.092, 0.05], 0.9], "church_plaster": ["soot", [0.72, 0.66, 0.52], 0.9],
	"church_trim": ["soot", [0.62, 0.57, 0.48], 0.85], "church_slate": ["soot", [0.055, 0.062, 0.075], 0.6], "church_copper": ["soot", [0.16, 0.34, 0.28], 0.6], "church_door": ["soot", [0.1, 0.045, 0.018], 0.6], "church_louvre": ["soot", [0.02, 0.018, 0.016], 0.9],
	"church_gold": ["pole_metal", [0.75, 0.47, 0.1], 0.3, 0.6], "church_clock": ["shelter_glass", [0.75, 0.73, 0.66], 0.5, 0.0, 0.0, 0.2, [1.0, 0.85, 0.6]], "church_glass": ["shelter_glass", [1.0, 1.0, 1.0], 0.25, 0.0, 0.0, 0.5, [1.0, 0.9, 0.75]],
	"glass_dim": ["shelter_glass", [0.06, 0.1, 0.13], 0.08, 0.4, 0.0, 0.4, [1.0, 0.76, 0.5]], "glass_dark": ["shelter_glass", [0.02, 0.035, 0.05], 0.08, 0.5, 0.0, 0.03], "glass_cab": ["shelter_glass", [0.06, 0.13, 0.15], 0.08, 0.5, 0.0, 0.25], "glass_lit": ["shelter_glass", [0.09, 0.15, 0.19], 0.08, 0.4, 0.0, 1.3, [1.0, 0.8, 0.52]],
	# What the map says a house is built of (core/src/gen/walls.cpp).
	"facade_masonry": ["facade_brick", [1, 1, 1]], "facade_timber": ["facade_residential", [1, 1, 1]], "facade_stone": ["facade_residential", [1, 1, 1]], "facade_wood": ["facade_residential", [1, 1, 1]], "facade_modern": ["facade_residential", [1, 1, 1]],
	"facade_stucco": ["facade_residential", [1, 1, 1]], "facade_glass": ["facade_commercial", [1, 1, 1]], "facade_metal": ["facade_commercial", [1, 1, 1]], "wall_plain": ["soot", [0.62, 0.58, 0.5], 0.9],
	"roof_pan": ["roof_red", [1, 1, 1]], "roof_slate": ["roof_red", [1, 1, 1], 0.6], "roof_metal": ["roof_red", [1, 1, 1], 0.5, 0.25], "roof_grass": ["roof_flat", [1, 1, 1]],
	"roof_glass": ["shelter_glass", [0.09, 0.15, 0.18], 0.1, 0.35, 0.0, 0.05, [1.0, 0.8, 0.55]],
	# Of other times (core/src/gen/era.cpp).
	"era_wall": ["soot", [0.16, 0.16, 0.2], 0.8], "era_trim": ["soot", [0.9, 0.88, 0.9], 0.8], "era_stone": ["soot", [0.5, 0.46, 0.44], 0.85], "era_copper": ["soot", [0.1, 0.3, 0.24], 0.65], "era_deep": ["pole_metal", [0.012, 0.01, 0.018], 0.6, 0.0], "era_lit": ["shelter_glass", [0.14, 0.09, 0.06], 0.3, 0.0, 0.6, 0.9, [1.0, 0.56, 0.3]],
	"era_cyan": ["shelter_glass", [0.03, 0.1, 0.12], 0.3, 0.0, 0.45, 0.75, [0.02, 0.62, 1.0]], "era_pink": ["shelter_glass", [0.12, 0.03, 0.08], 0.3, 0.0, 0.45, 0.75, [1.0, 0.03, 0.36]],
	"era_amber": ["shelter_glass", [0.12, 0.07, 0.02], 0.3, 0.0, 0.45, 0.75, [1.0, 0.3, 0.02]], "era_violet": ["shelter_glass", [0.06, 0.03, 0.12], 0.3, 0.0, 0.45, 0.75, [0.36, 0.08, 1.0]],
	"era_pipe": ["pole_metal", [0.15, 0.13, 0.12], 0.55, 0.5], "era_pipe_2": ["pole_metal", [0.2, 0.09, 0.045], 0.75, 0.3], "era_deck": ["pole_metal", [0.075, 0.08, 0.095], 0.45, 0.5], "era_glass": ["shelter_glass", [0.02, 0.04, 0.055], 0.15, 0.5, 0.02, 0.45, [0.3, 0.75, 1.0]]
}

var table: Dictionary              # what OsmMap.set_materials wants
var groups: Dictionary
var surface: Dictionary            # pass name -> ShaderMaterial
var puddle_levels: Array
var neon_colors: Array[Color]
var _wet: Array[ShaderMaterial] = []
var _today: Image                  # one row per material, as the files say
var _looks: ImageTexture
var _rows := {}                    # material -> row
var _classes := {}                 # class -> colour in the semantic view

static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for k: String in params: m.set_shader_parameter(k, params[k])
	if name in MOVING: m.render_priority = 1               # after the city, which hides their marks where it hides them
	if OUTLINED.has(name) and not params.has("bare"):      # too thin for a line round it
		m.set_meta("shape", 5 if params.get("worn", false) else 1 if params.get("boxed", OUTLINED[name] == 1) else OUTLINED[name])
		if _outlined.size() > 400: _outlined = _outlined.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
		_outlined.append(weakref(m)); _ink(m)
	return m

## Ink lines around things. What is made of parts has a second pass; the furniture of the streets
## shares its meshes with the houses, so its tiles are drawn again by world.gd (city_line).
const OUTLINED := { "vehicle": 1, "wheel": 0, "person": 3, "body": 4, "tank": 0, "part": 0, "prop": 0, "heli": 0, "animal": 2, "mast": 0, "lamp": 0, "planter": 0 }      # shape, see outline.gdshader
const LINED := ["pole", "furniture", "street_light", "traffic_sign", "traffic_light", "car", "vehicle", "bicycle", "prop", "guard_rail"]
## What the ink look can be kept to: these shaders mark their pixels (ink_things.gdshader), and of the city these classes.
const MOVING := ["vehicle", "wheel", "person", "body", "tank", "part", "prop", "heli", "animal", "lamp", "outline"]
const MOVABLE := ["furniture", "street_light", "traffic_sign", "traffic_light", "car", "vehicle", "bicycle", "prop"]
static var outline := false
static var _outlined: Array[WeakRef] = []
static var _lines := {}            # shape -> ShaderMaterial
static var people: ImageTexture    # the bones of everyone (TrafficView)
## The shapes of heads (shaders/skull.gdshaderinc): one picture whose rows are layer above layer, as Godot stores no such texture.
const SKULL := Vector3i(21, 23, 54)
static var _skulls: ImageTexture3D
static func skulls() -> ImageTexture3D:
	if _skulls == null:
		var all: Image = load("res://assets/models/skulls.res")
		var l: Array[Image] = []
		for i in SKULL.z: l.append(all.get_region(Rect2i(0, i * SKULL.y, SKULL.x, SKULL.y)))
		_skulls = ImageTexture3D.new(); _skulls.create(all.get_format(), SKULL.x, SKULL.y, SKULL.z, false, l)
	return _skulls
static func _ink(m: ShaderMaterial) -> void:
	var k: int = m.get_meta("shape")
	if outline and not _lines.has(k): _lines[k] = shader("outline", { "shape": k, "people": people, "skulls": skulls() })
	m.next_pass = _lines[k] if outline else null
static func set_outline(on: bool) -> void:
	if on == outline: return
	outline = on
	for r in _outlined:
		var m: ShaderMaterial = r.get_ref()
		if m: _ink(m)
var _city_line: ShaderMaterial
func city_line() -> ShaderMaterial:
	if _city_line == null:
		_city_line = shader("outline_city", { "which": _bits(LINED) })
		if marking: _city_line.next_pass = city_mark()
	return _city_line
func _bits(l: Array) -> int:
	var bits := 0
	for g: String in l: if groups.has(g): bits |= 1 << (int(groups[g]) - 16)
	return bits
var marking := false               # the furniture of the streets is marked for the ink
var _city_mark: ShaderMaterial
func city_mark() -> ShaderMaterial:
	if _city_mark == null: _city_mark = shader("mark_city", { "which": _bits(MOVABLE) }); _city_mark.render_priority = -110
	return _city_mark
func set_marking(on: bool) -> void:
	marking = on
	if _city_line: _city_line.next_pass = city_mark() if on else null
## What goes over street furniture: its lines, its marks, both or nothing.
func over(lines := true) -> ShaderMaterial: return city_line() if outline and lines else city_mark() if marking else null
static func texture(name: String) -> Texture: return load(DIR + name + ".png")
## A layered sheet: the full one where it is part of the game (desktop) and wanted.
static func sheet(name: String) -> TextureLayered:
	var full := DIR + name + ".webp"
	return load(full if Settings.get_value("textures") == "fine" and ResourceLoader.exists(full) else DIR + name + "_half.webp")
## TEXTURES in the options: fine adds relief and, on the desktop, the sheets at full size.
func set_detail() -> void:
	for p: String in surface:
		surface[p].set_shader_parameter("fine", sheet("fine"))
		surface[p].set_shader_parameter("mid", sheet("mid"))
		surface[p].set_shader_parameter("relief", 1.0 if Settings.get_value("textures") == "fine" else 0.0)

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "materials.json"))
	var mats: Dictionary = data.materials
	var painted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "surfaces.json"))
	var P: Dictionary = painted.materials
	for k: String in MORE:
		var from: Array = MORE[k]
		var m: Dictionary = mats[from[0]].duplicate(true)
		m.color = from[1]
		if from.size() > 2: m.rough = from[2]
		if from.size() > 3: m.metal = from[3]
		if from.size() > 5: m.emit_day = from[4]; m.emit_night = from[5]
		if from.size() > 6: m.emit_color = from[6]
		if k == "scaffold_net": m.layer = 4
		mats[k] = m
		if P.has(from[0]) and not P.has(k):
			P[k] = P[from[0]].duplicate(true)
			for i in 3: P[k].color[i] = from[1][i] * (P[k].color[i] if k not in ["road_motorway", "road_concrete"] else 1.0)
			P[k].macro = 0.05
			if k.begins_with("road_"):
				P[k].kind = { "road_motorway": 12, "road_concrete": 14 }.get(k, 13); P[k].macro = 0.1
	for k: String in COLOURED: for i in PALETTE.size():
		var c := Color(PALETTE[i]).srgb_to_linear() * 0.9
		var n := "%s@%02d" % [k, i]
		mats[n] = mats[k].duplicate()
		if not P.has(k): mats[n].color = [c.r, c.g, c.b]
		else:
			P[n] = P[k].duplicate()
			if k.begins_with("roof_"): P[n].color = [c.r / P[k].mean[0], c.g / P[k].mean[1], c.b / P[k].mean[2]]
			else: P[n].tint = c
	var names := mats.keys()
	puddle_levels = data.puddle_levels
	for c: String in data.neon_colours: neon_colors.append(Color(c).srgb_to_linear())
	# One row per material, see shaders/surface.gdshaderinc.
	var img := Image.create_empty(10, names.size(), false, Image.FORMAT_RGBAF)
	for i in names.size():
		var m: Dictionary = mats[names[i]]
		var glow := 0
		match m.emit:
			"self": glow = 1
			"windows": glow = 2
			"prop": glow = 3; m.emit_layer += painted.first_prop
			"flat": glow = 4
		var flags: int = (1 if m.unit else 0) + (2 if m.lift else 0) + (4 if m.spin else 0) + (8 if names[i] in ["grass", "ground", "forest_floor"] else 16 if names[i].begins_with("road") or names[i] == "bus_lane" else 32 if names[i].begins_with("marking") else 64 if names[i] == "stair_steel" else 128 if names[i] == "steps" else 256 if names[i].begins_with("roller_door") else 0)
		if flags & 256: m.pass = "cut"
		var a := Color(0, 0, 1, 0)
		var layers := [0, 0, 0, 0, 0, 0, 0, 0]
		if P.has(names[i]):
			var q: Dictionary = P[names[i]]
			m.mode = q.sheet; m.color = q.color; m.su = 1.0 / q.tile; m.sv = m.su
			a = Color(q.kind, q.relief, q.tile, q.macro)
			for k in q.layers.size(): layers[k] = q.layers[k]
			if q.layers.size() < 8: layers[7] = q.wall
			# Walls in a colour the map gives: that, and how light the pictures are as painted.
			if q.has("tint"): img.set_pixel(8, i, Color(q.tint.r, q.tint.g, q.tint.b, q.tones[4])); img.set_pixel(9, i, Color(q.tones[0], q.tones[1], q.tones[2], q.tones[3]))
			if q.layers.size() == 4 and q.kind == 9: m.emit_layer = 1        # billboards: two to a sheet
		elif m.mode == "prop": m.mode = "mid"; m.layer += painted.first_prop; a = Color(painted.prop_kind, 0.02, 1.0 if m.unit else 1.0 / m.su, 0.0)
		elif names[i].begins_with("hall_"): a = Color(11, 0, 1, 0.12)
		elif MASONRY.has(names[i].get_slice("@", 0)): m.su = 1.0; m.sv = 1.0; a = Color(11, MASONRY[names[i].get_slice("@", 0)], 1, 0.0 if names[i] in ["church_glass", "church_door"] else 0.06)
		elif m.mode == "net": m.mode = "flat"; a = Color(10, 0, 1, 0)
		img.set_pixel(5, i, a)
		img.set_pixel(6, i, Color(layers[0], layers[1], layers[2], layers[3]))
		img.set_pixel(7, i, Color(layers[4], layers[5], layers[6], layers[7]))
		img.set_pixel(0, i, Color(SHEETS[m.mode], m.layer, glow, m.emit_layer))
		img.set_pixel(1, i, Color(m.color[0], m.color[1], m.color[2], m.rough))
		img.set_pixel(2, i, Color(m.wet[0], m.wet[1], m.wet[2], m.wet[3]))
		img.set_pixel(3, i, Color(m.emit_day, m.emit_night, m.metal, m.wet[4]))
		img.set_pixel(4, i, Color(m.emit_color[0], m.emit_color[1], m.emit_color[2], flags))
		table[names[i]] = { "index": i, "pass": PASSES[m.pass], "su": m.su, "sv": m.sv, "unit": m.unit }
		if m.has("rect"): table[names[i]].rect = m.rect
		# For what stands out from the walls (core/src/view/fronts.h, Pic): the first picture of a facade is number 0.
		if P.has(names[i]) and P[names[i]].kind == 2: table[names[i]].layers = P[names[i]].layers.map(func(k: float) -> int: return int(k) - int(P.facade_residential.layers[0])) + [int(P[names[i]].wall)]
	var sem: Dictionary = data.semantic
	var pal := Image.create_empty(sem.size() + 1, 1, false, Image.FORMAT_RGBAF)
	pal.set_pixel(0, 0, Color(0.2, 0.2, 0.2))
	var n := 1
	for g: String in sem:
		groups[g] = n
		_classes[g] = Vector3(sem[g][0], sem[g][1], sem[g][2])
		pal.set_pixel(n, 0, Color(sem[g][0], sem[g][1], sem[g][2]))
		n += 1
	groups["tunnel"] = groups.road; groups["tunnel_rail"] = groups.rail; groups["tunnel_marking"] = groups.marking; groups["tunnel_wall"] = groups.bridge; groups["tunnel_skin"] = groups.bridge; groups["ramp_base"] = groups.bridge
	_today = img; _looks = ImageTexture.create_from_image(img)
	for i in names.size(): _rows[names[i]] = i
	var common := { "looks": _looks, "classes": ImageTexture.create_from_image(pal), "signs": texture("signs"), "tag_layer": float(painted.tags) }
	for p: String in PASSES:
		surface[p] = wet(shader({ "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p], common))
		_kept("res://shaders/%s.gdshader" % { "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p])
	set_detail()

## The skin of another time over what the files say: tint and lit are colours, rough, day and night numbers.
var era := Era.TODAY
func set_era(e: Era) -> void:
	if e.id == era: return
	era = e.id
	# The walls of a painted city are a sheet of their own, in memory only as long as it is there.
	var walls: TextureLayered = load(DIR + "deco.webp") if e.paint() else null
	for p: String in surface: surface[p].set_shader_parameter("deco", walls)
	_looks.update(looks_of(e))
func looks_of(e: Era) -> Image:
	if e.id == Era.TODAY: return _today
	var img: Image = _today.duplicate()
	var all := {}
	for k: String in e.surfaces():
		if not _rows.has(k): push_warning("Era %s: there is no material %s" % [e.id, k]); continue
		all[k] = e.surfaces()[k]
		if k in COLOURED: for c in PALETTE.size(): all["%s@%02d" % [k, c]] = all[k]
	for k: String in all:
		var i: int = _rows[k]
		var q: Dictionary = all[k]
		var c := img.get_pixel(1, i)
		var g := img.get_pixel(3, i)
		var l := img.get_pixel(4, i)
		if q.has("tint"): c.r *= q.tint[0]; c.g *= q.tint[1]; c.b *= q.tint[2]
		if q.has("rough"): c.a = q.rough
		if q.has("day"): g.r = q.day
		if q.has("night"): g.g = q.night
		if q.has("lit"): l.r = q.lit[0]; l.g = q.lit[1]; l.b = q.lit[2]
		img.set_pixel(1, i, c); img.set_pixel(3, i, g); img.set_pixel(4, i, l)
	return img

## Surfaces that can be cut open cost more to draw: only while the player is in a tunnel or behind something.
const BY_TUNNEL := 1
const BY_PEEK := 2
const BY_GARAGE := 4
var open := false
var _openers := 0
## Both stay loaded: to read and compile one again took 70 ms at every tunnel.
static var _shaders := {}
static func _kept(path: String) -> Shader:
	if not _shaders.has(path): _shaders[path] = load(path)
	return _shaders[path]
func set_open(on: bool, who := BY_TUNNEL) -> void:
	_openers = _openers | who if on else _openers & ~who
	on = _openers != 0
	if on == open: return
	open = on
	for p: String in surface: surface[p].shader = _kept("res://shaders/%s%s.gdshader" % [{ "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p], "_open" if on else ""])
func class_colour(g: String) -> Vector3: return _classes.get(g, Vector3.ONE * 0.2)
## Registers a material whose shader includes the weather.
func wet(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("wx_noise", texture("noise")); m.set_shader_parameter("wx_macro", texture("macro"))
	if _trails: m.set_shader_parameter("wx_trail", _trails)
	_wet.append(m)
	return m
## Who walked and drove through the snow (SnowTracks).
var _trails: Texture2D
func set_trails(t: Texture2D) -> void:
	_trails = t
	for m in _wet: m.set_shader_parameter("wx_trail", t)

## Where traffic drives and people walk, `half` metres around `at`.
func set_tracks(t: Texture2D, at: Vector2, half: float) -> void:
	for m in _wet: m.set_shader_parameter("wx_track", t)
	RenderingServer.global_shader_parameter_set("wx_track_box", Vector3(at.x - half, -at.y - half, 0.5 / half) if t else Vector3.ZERO)

## How far the grass is from its border, over the whole city.
func set_verges(img: Image, half: float) -> void:
	var t: Texture2D = ImageTexture.create_from_image(img) if img else null
	for p: String in surface: surface[p].set_shader_parameter("verges", t); surface[p].set_shader_parameter("verge_box", Vector3(-half, -half, 0.5 / half))

func puddle_level(share: float) -> float:
	if share <= 0.001: return 0.0
	var f := clampf(share * 100.0, 0.0, puddle_levels.size() - 1.001)
	return lerpf(puddle_levels[int(f)], puddle_levels[int(f) + 1], f - int(f))
