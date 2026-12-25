class_name Materials
## The look of the world: textures, the look table and the shader materials made from them
## (assets/textures, written by tools/paint-textures.py and tools/bake-textures.mjs).

const DIR := "res://assets/textures/"
const PASSES := { "solid": 0, "cut": 1, "blend": 2 }
const SHEETS := { "flat": 0, "fine": 1, "mid": 2, "atlas": 3 }

var table: Dictionary              # what OsmMap.set_materials wants
var groups: Dictionary
var surface: Dictionary            # pass name -> ShaderMaterial
var puddle_levels: Array
var neon_colors: Array[Color]
var _wet: Array[ShaderMaterial] = []
var _classes := {}                 # class -> colour in the semantic view

static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for k: String in params: m.set_shader_parameter(k, params[k])
	if OUTLINED.has(name):
		m.set_meta("shape", 1 if params.get("boxed", OUTLINED[name] == 1) else OUTLINED[name])
		if _outlined.size() > 400: _outlined = _outlined.filter(func(r: WeakRef) -> bool: return r.get_ref() != null)
		_outlined.append(weakref(m)); _ink(m)
	return m

## Ink lines around things. What is made of parts has a second pass; the furniture of the streets
## shares its meshes with the houses, so its tiles are drawn again by world.gd (city_line).
const OUTLINED := { "vehicle": 1, "wheel": 0, "person": 3, "body": 0, "part": 0, "heli": 0, "animal": 2, "mast": 0, "lamp": 0, "planter": 0 }      # shape, see outline.gdshader
const LINED := ["pole", "furniture", "street_light", "traffic_sign", "traffic_light", "car", "vehicle", "bicycle", "prop", "guard_rail"]
static var outline := false
static var _outlined: Array[WeakRef] = []
static var _lines := {}            # shape -> ShaderMaterial
static var people: ImageTexture    # the bones of everyone (TrafficView)
static func _ink(m: ShaderMaterial) -> void:
	var k: int = m.get_meta("shape")
	if outline and not _lines.has(k): _lines[k] = shader("outline", { "shape": k, "people": people })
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
		var bits := 0
		for g: String in LINED: if groups.has(g): bits |= 1 << (int(groups[g]) - 16)
		_city_line = shader("outline_city", { "which": bits })
	return _city_line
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
	var names := mats.keys()
	puddle_levels = data.puddle_levels
	for c: String in data.neon_colours: neon_colors.append(Color(c).srgb_to_linear())
	# One row per material, see shaders/surface.gdshaderinc.
	var img := Image.create_empty(8, names.size(), false, Image.FORMAT_RGBAF)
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
			if q.layers.size() == 4 and q.kind == 9: m.emit_layer = 1        # billboards: two to a sheet
		elif m.mode == "prop": m.mode = "mid"; m.layer += painted.first_prop; a = Color(painted.prop_kind, 0.02, 1.0 if m.unit else 1.0 / m.su, 0.0)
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
	groups["tunnel"] = groups.road; groups["tunnel_marking"] = groups.marking; groups["tunnel_wall"] = groups.bridge; groups["tunnel_skin"] = groups.bridge; groups["ramp_base"] = groups.bridge
	var common := { "looks": ImageTexture.create_from_image(img), "classes": ImageTexture.create_from_image(pal), "signs": texture("signs"), "tag_layer": float(painted.tags) }
	for p: String in PASSES:
		surface[p] = wet(shader({ "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p], common))
	set_detail()

## Surfaces that can be cut open over a tunnel cost more to draw: only while the player is in one.
var open := false
func set_open(on: bool) -> void:
	if on == open: return
	open = on
	for p: String in surface: surface[p].shader = load("res://shaders/%s%s.gdshader" % [{ "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p], "_open" if on else ""])
func class_colour(g: String) -> Vector3: return _classes.get(g, Vector3.ONE * 0.2)
## Registers a material whose shader includes the weather.
func wet(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("wx_noise", texture("noise")); m.set_shader_parameter("wx_macro", texture("macro"))
	_wet.append(m)
	return m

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
