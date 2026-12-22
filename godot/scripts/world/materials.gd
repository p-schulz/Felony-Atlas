class_name Materials
## The look of the world: textures, the look table and the shader materials made from them
## (assets/textures, written by tools/bake-textures.mjs).

const DIR := "res://assets/textures/"
const PASSES := { "solid": 0, "cut": 1, "blend": 2 }
const MODES := { "flat": 0, "big": 1, "small": 2, "atlas": 3 }

var table: Dictionary              # what OsmMap.set_materials wants
var groups: Dictionary
var surface: Dictionary            # pass name -> ShaderMaterial
var puddle_levels: Array
var neon_colors: Array[Color]
var _wet: Array[ShaderMaterial] = []

static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m
static func texture(name: String) -> Texture: return load(DIR + name + ".png")

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "materials.json"))
	var mats: Dictionary = data.materials
	var names := mats.keys()
	puddle_levels = data.puddle_levels
	for c: String in data.neon_colours: neon_colors.append(Color(c).srgb_to_linear())
	# One row per material, see shaders/surface.gdshaderinc.
	var img := Image.create_empty(5, names.size(), false, Image.FORMAT_RGBAF)
	for i in names.size():
		var m: Dictionary = mats[names[i]]
		var glow := 0
		match m.emit:
			"self": glow = 1
			"windows": glow = 2
			"small": glow = 3
			"flat": glow = 4
		var flags: int = (1 if m.unit else 0) + (2 if m.lift else 0) + (4 if m.spin else 0)
		img.set_pixel(0, i, Color(MODES[m.mode], m.layer, glow, m.emit_layer))
		img.set_pixel(1, i, Color(m.color[0], m.color[1], m.color[2], m.rough))
		img.set_pixel(2, i, Color(m.wet[0], m.wet[1], m.wet[2], m.wet[3]))
		img.set_pixel(3, i, Color(m.emit_day, m.emit_night, m.metal, m.wet[4]))
		img.set_pixel(4, i, Color(m.emit_color[0], m.emit_color[1], m.emit_color[2], flags))
		table[names[i]] = { "index": i, "pass": PASSES[m.pass], "su": m.su, "sv": m.sv, "unit": m.unit }
		if m.has("rect"): table[names[i]].rect = m.rect
	var sem: Dictionary = data.semantic
	var pal := Image.create_empty(sem.size() + 1, 1, false, Image.FORMAT_RGBAF)
	pal.set_pixel(0, 0, Color(0.2, 0.2, 0.2))
	var n := 1
	for g: String in sem:
		groups[g] = n
		pal.set_pixel(n, 0, Color(sem[g][0], sem[g][1], sem[g][2]))
		n += 1
	var common := { "looks": ImageTexture.create_from_image(img), "classes": ImageTexture.create_from_image(pal),
		"big": texture("surfaces_big"), "small": texture("surfaces_small"), "signs": texture("signs") }
	for p: String in PASSES:
		surface[p] = wet(shader({ "solid": "surface", "cut": "surface_cut", "blend": "surface_blend" }[p], common))

## Registers a material whose shader includes the weather.
func wet(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("wx_noise", texture("noise"))
	_wet.append(m)
	return m

## Where traffic drives and people walk, over [-half, half]^2.
func set_tracks(t: Texture2D, half: float) -> void:
	for m in _wet: m.set_shader_parameter("wx_track", t)
	RenderingServer.global_shader_parameter_set("wx_track_box", Vector3(-half, -half, 0.5 / half) if t else Vector3.ZERO)

func puddle_level(share: float) -> float:
	if share <= 0.001: return 0.0
	var f := clampf(share * 100.0, 0.0, puddle_levels.size() - 1.001)
	return lerpf(puddle_levels[int(f)], puddle_levels[int(f) + 1], f - int(f))
