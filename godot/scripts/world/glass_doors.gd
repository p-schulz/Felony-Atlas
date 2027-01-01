class_name GlassDoors
extends Node3D
## Two panes that slide apart when somebody comes, in a frame of brass. Inside a mall it is the way out;
## outside it is the entrance, with black stone around it, a canopy and light behind the glass.
## x: into the building, z: along the wall.

const OPENS := 4.2                 # m
static var _glass: StandardMaterial3D
var at := Vector2.ZERO
var h := 0.0
var open := 0.0
var wide := 0.0
var _panes: Array[MeshInstance3D] = []
var _lamp: OmniLight3D

static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.62, 0.82, 0.88, 0.22); _glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass.roughness = 0.06; _glass.metallic_specular = 0.9; _glass.disable_fog = true
	return _glass
static func _paint(c: String, rough := 0.5, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c); m.roughness = rough; m.metallic = metal
	if glow > 0.0: m.emission_enabled = true; m.emission = Color(c); m.emission_energy_multiplier = glow
	return m
func _box(x: float, y: float, z: float, a: float, b: float, c: float, m: Material) -> MeshInstance3D:       # middle, underside; size
	var o := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(a, b, c); q.material = m
	o.mesh = q; o.position = Vector3(x, y + b / 2.0, z); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o
func make(w: float, tall: float, street: bool, title := "", lit := Color("ffd59a")) -> void:
	wide = w
	var s := tall / 2.6
	var brass := _paint("b9904a", 0.35, 0.5)
	var x := -0.06 if street else 0.0
	# Four panes: the outer ones stand, the inner ones slide in front of them.
	for i in 4:
		var o := _box(x + (0.03 if i in [0, 3] else -0.03) * s, 0.03, (i - 1.5) * w / 4.0, 0.02, tall - 0.06, w / 4.0 - 0.03, glass())
		if i in [1, 2]:
			_panes.append(o)
			for z: float in [-1.0, 1.0]:
				var b := MeshInstance3D.new()
				var q := BoxMesh.new()
				q.size = Vector3(0.05, tall - 0.06, 0.045 * s); q.material = brass
				b.mesh = q; b.position.z = z * w / 8.0; o.add_child(b)
	for z: float in [-w / 2.0, w / 2.0]: _box(x, 0, z, 0.14 * s, tall, 0.1 * s, brass)
	for z: float in [-w / 4.0, w / 4.0]: _box(x + 0.03 * s, 0, z, 0.05 * s, tall, 0.05 * s, brass)
	_box(x, tall, 0, 0.18 * s, 0.1 * s, w + 0.1 * s, brass)
	if not street: return
	var stone := _paint("15171b", 0.28)
	# Light from inside, in steps, as if a hall were behind it.
	_box(0.0, 0.0, 0, 0.02, tall, w, _paint(lit.darkened(0.45).to_html(false), 0.9, 0.0, 0.55))
	for z: float in [-w / 2.0 + 0.35 * s, w / 2.0 - 0.35 * s, 0.0]: _box(-0.02, tall * 0.1, z, 0.01, tall * 0.8, 0.16 * s, _paint(lit.to_html(false), 0.9, 0.0, 1.4))
	# Three pilasters on each side, each a bit lower and a bit further back: the old trick.
	for i in 3:
		for z: float in [-1.0, 1.0]:
			_box(-0.22 * s + i * 0.07 * s, 0, z * (w / 2.0 + (0.24 + i * 0.36) * s), (0.5 - i * 0.13) * s, tall + (1.5 - i * 0.55) * s, 0.34 * s, stone)
			_box(-0.48 * s + i * 0.135 * s, 0.2 * s, z * (w / 2.0 + (0.24 + i * 0.36) * s), 0.02 * s, tall + (1.1 - i * 0.55) * s, 0.05 * s, brass)
	_box(-0.18 * s, tall + 0.1 * s, 0, 0.36 * s, 0.95 * s, w, stone)
	_box(-0.38 * s, tall + 0.95 * s, 0, 0.03, 0.05 * s, w, brass); _box(-0.38 * s, tall + 0.18 * s, 0, 0.03, 0.05 * s, w, brass)
	# A canopy one reads from above.
	_box(-0.85 * s, tall + 0.02 * s, 0, 1.4 * s, 0.16 * s, w + 0.2 * s, stone)
	_box(-1.56 * s, tall + 0.03 * s, 0, 0.04, 0.12 * s, w + 0.24 * s, _paint(lit.to_html(false), 0.5, 0.0, 1.6))
	for place: Array in [[Vector3(-0.92 * s, tall + 0.2 * s, 0), Vector3(-PI / 2, -PI / 2, 0)], [Vector3(-0.4 * s, tall + 0.56 * s, 0), Vector3(0, -PI / 2, 0)]]:
		var t := Label3D.new()
		t.text = title.to_upper(); t.font = Comic.face(); t.font_size = 72; t.outline_size = 12; t.pixel_size = minf(0.0075 * s, (w - 0.2) / maxf(1.0, title.length() * 42.0))
		t.modulate = lit.lightened(0.2); t.outline_modulate = Color(0.05, 0.03, 0.01)
		t.position = place[0]; t.rotation = place[1]
		add_child(t)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(-1.2 * s, tall * 0.75, 0); _lamp.omni_range = 7.0 * s; _lamp.light_color = lit; _lamp.light_energy = 1.3
	add_child(_lamp)
## Somebody at q wants through.
func step(dt: float, wanted: bool) -> void:
	var was := open
	open = move_toward(open, 1.0 if wanted else 0.0, dt * 2.4)
	if was == open: return
	if was == 0.0 or was == 1.0: Game.sound.play("roll", at.x, at.y, h + 1.5, -16.0, 1.9)
	for i in 2: _panes[i].position.z = (-1.0 if i == 0 else 1.0) * wide / 8.0 * (1.0 + smoothstep(0.0, 1.0, open) * 2.0)
func night(dark: float) -> void: if _lamp: _lamp.visible = dark > 0.25; _lamp.light_energy = 1.3 * dark
