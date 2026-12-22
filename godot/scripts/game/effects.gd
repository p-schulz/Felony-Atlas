class_name Effects
extends Node3D
## Short-lived effects (explosions, smoke, tracers, flashes, shells), the target marker, the
## phone booth and poles that were knocked over. Port of web/src/play/fx.js and the pole code
## of web/src/play/main.js.

const FALLEN_LIFE := 120.0
const FALLEN_MAX := 80

var marker := Marker.new()
var booth := Booth.new()
var loose := Loose.new()
var _items: Array[Dictionary] = [] # { node, mat, life, t, fn }
var _fallen: Array[Dictionary] = []
var _ball: SphereMesh

static func additive(tint: Color, strength := 1.0) -> ShaderMaterial:
	var c := tint.srgb_to_linear()
	return Materials.shader("glow", { "tint": Vector3(c.r, c.g, c.b), "strength": strength })
static func _tint(m: ShaderMaterial, tint: Color) -> void:
	var c := tint.srgb_to_linear()
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))

func _ready() -> void:
	_ball = SphereMesh.new()
	_ball.radius = 1.0; _ball.height = 2.0; _ball.radial_segments = 14; _ball.rings = 8
	add_child(marker); add_child(booth); add_child(loose)

func _add(mesh: Mesh, mat: ShaderMaterial, at: Vector3, life: float, fn: Callable) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh; o.material_override = mat; o.position = at
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	if life > 0.0: _items.append({ "node": o, "mat": mat, "life": life, "t": 0.0, "fn": fn })
	return o
func explosion(x: float, y: float, h: float, size := 1.0) -> void:
	Game.sound.play("explosion", x, y, h, 0.0, 1.1 - 0.15 * size)
	var fire := func(o: Node3D, m: ShaderMaterial, k: float, _dt: float) -> void:
		o.scale = Vector3.ONE * size * (1.5 + 5.0 * k)
		m.set_shader_parameter("strength", 1.0 - k)
		_tint(m, Color.from_ok_hsl(0.11 - 0.05 * k, 1.0, 0.75 - 0.3 * k))
	_add(_ball, additive(Color("ffa030")), World.to_godot(x, y, h + 1.0), 0.7, fire)
	var l := OmniLight3D.new()
	l.light_color = Color("ffa040"); l.omni_range = 30.0 * size; l.omni_attenuation = 2.0; l.light_energy = 60.0 * size / PI
	l.position = World.to_godot(x, y, h + 3.0)
	add_child(l)
	_items.append({ "node": l, "mat": null, "life": 0.5, "t": 0.0, "fn": func(o: OmniLight3D, _m: ShaderMaterial, k: float, _dt: float) -> void: o.light_energy = 60.0 * size * (1.0 - k) / PI })
	for i in 7: smoke(x + randf_range(-1.5, 1.5) * size, y + randf_range(-1.5, 1.5) * size, h + 0.5, 1.2 * size, randf_range(2.5, 4.5))
func smoke(x: float, y: float, h: float, size := 1.0, life := 2.5) -> void:
	if _items.size() > 160: return
	var v := Vector3(randf_range(-0.4, 0.4), 1.6, randf_range(-0.4, 0.4))
	_add(_ball, Materials.shader("smoke"), World.to_godot(x, y, h), life, func(o: Node3D, m: ShaderMaterial, k: float, dt: float) -> void:
		o.position += v * dt
		o.scale = Vector3.ONE * size * (0.6 + 1.8 * k)
		m.set_shader_parameter("opacity", 0.55 * (1.0 - k))).scale = Vector3.ONE * size * 0.6
## A tongue of fire that rises or flies along v (x, y, h per second).
func flame(x: float, y: float, h: float, size: float, v: Vector3, life: float) -> void:
	if _items.size() > 260: return
	var g := Vector3(v.x, v.z, -v.y)
	_add(_ball, additive(Color("ff9a30"), 0.8), World.to_godot(x, y, h), life, func(o: Node3D, m: ShaderMaterial, k: float, dt: float) -> void:
		o.position += g * dt
		o.scale = Vector3.ONE * size * (0.7 + 1.3 * k)
		_tint(m, Color("ffc050").lerp(Color("d02a08"), k))
		m.set_shader_parameter("strength", 0.85 * (1.0 - k))).scale = Vector3.ONE * size * 0.7
## From and to as (x, y, h).
func tracer(from: Vector3, to: Vector3) -> void:
	var a := World.to_godot(from.x, from.y, from.z)
	var b := World.to_godot(to.x, to.y, to.z)
	if a.distance_to(b) < 0.1: return
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, a.distance_to(b))
	var o := _add(box, additive(Color("fff2b0"), 0.9), (a + b) / 2.0, 0.08, func(_o: Node3D, m: ShaderMaterial, k: float, _dt: float) -> void: m.set_shader_parameter("strength", 0.9 * (1.0 - k)))
	o.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
func flash(x: float, y: float, h: float, size := 0.35) -> void:
	_add(_ball, additive(Color("ffe080")), World.to_godot(x, y, h), 0.06, func(_o: Node3D, m: ShaderMaterial, k: float, _dt: float) -> void: m.set_shader_parameter("strength", 1.0 - k)).scale = Vector3.ONE * size
## A glowing slug the caller moves and frees.
func shell() -> MeshInstance3D:
	var o := _add(_ball, additive(Color("ffd080")), Vector3.ZERO, 0.0, Callable())
	o.scale = Vector3.ONE * 0.22
	return o

## A lamp or sign post or a traffic light that was run over (an entry of OsmMap.take_fallen()): its
## triangles leave the city's meshes and topple as one piece, slide a little and lie there for two
## minutes. Props come loose instead.
func topple(k: Dictionary) -> void:
	if k.kind == "prop":
		Game.save.poles.append(Vector2(k.x, k.y))
		loose.take(k)
		return
	var lamp: bool = k.kind == "lamp"
	var light: bool = k.kind == "signal"
	var mesh: ArrayMesh = _signal(Game.map.signal(k.lamp), k.H) if light else Game.map.detach(k.feature, k.x, k.y, k.h, 2.0 if lamp else 1.2)
	if lamp: Game.world.lamp_off(k.lamp)
	Game.save.poles.append(Vector2(k.x, k.y))
	Game.sound.play("pole", k.x, k.y, k.h + 1.0, -2.0 if lamp else -7.0, 1.0 if lamp else 1.6)
	smoke(k.x, k.y, k.h + 0.4, 0.35, 1.2)
	if light or lamp and Game.world.night > 0.1: flash(k.x, k.y, k.h + k.H, 0.6)
	if mesh == null: return
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = _dark if light else Game.world.mats.surface.solid
	o.position = World.to_godot(k.x, k.y, k.h)
	add_child(o)
	var sp := maxf(k.speed, 2.0)
	var d := Vector2(k.vx, k.vy)
	d = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
	_fallen.append({ "node": o, "x": k.x, "y": k.y, "h": k.h, "H": maxf(1.5, k.H), "d": d, "axis": Vector3(-d.y, 0, -d.x),
		"th": 0.0, "om": minf(3.2, sp / k.H * 0.9), "slide": 0.0, "sv": minf(6.0, sp * 0.3), "t": 0.0, "rest": false })
	while _fallen.size() > FALLEN_MAX: _fallen.pop_front().node.queue_free()
var _dark := Materials.shader("part", { "tint": Vector3(0.05, 0.055, 0.06), "rough": 0.6 })
## A traffic light as it lies in the street: the pole and its housing.
func _signal(q: Dictionary, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06; pole.bottom_radius = 0.07; pole.height = tall; pole.radial_segments = 10; pole.rings = 0
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.62, 0.32) if q.ped else Vector3(0.28, 0.9, 0.34)
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, tall / 2.0, 0)))
	st.append_from(box, 0, Transform3D(Basis(Vector3.UP, q.yaw), Vector3(0, 2.45 if q.ped else 3.1, 0)))
	return st.commit()
func _update_fallen(dt: float) -> void:
	const LIE := PI / 2 - 0.04
	for f: Dictionary in _fallen.duplicate():
		f.t += dt
		if f.t > FALLEN_LIFE: f.node.queue_free(); _fallen.erase(f); continue
		if f.rest: continue
		# A toppling rod: faster the further it leans; it bounces once on the ground.
		f.om += 14.7 / f.H * sin(maxf(f.th, 0.05)) * dt
		f.th += f.om * dt
		if f.th >= LIE:
			f.th = LIE; f.om *= -0.25
			if absf(f.om) < 0.35: f.om = 0.0
		f.slide += f.sv * dt
		f.sv *= exp(-5.0 * dt)
		f.rest = f.sv < 0.05 and f.th >= LIE - 1e-3 and f.om == 0.0
		var x: float = f.x + f.d.x * f.slide
		var y: float = f.y + f.d.y * f.slide
		var g := Game.map.height(x, y, f.h, 0.6)
		f.node.transform = Transform3D(Basis(f.axis, f.th), World.to_godot(x, y, (f.h if is_nan(g) else g) + 0.09 * sin(f.th)))
func fallen_count() -> int: return _fallen.size()

func update(dt: float) -> void:
	for it: Dictionary in _items.duplicate():
		it.t += dt
		var k := minf(1.0, it.t / it.life)
		it.fn.call(it.node, it.mat, k, dt)
		if k >= 1.0: it.node.queue_free(); _items.erase(it)
	_update_fallen(dt)
	loose.update(dt)
func clear() -> void:
	for it in _items: it.node.queue_free()
	for f in _fallen: f.node.queue_free()
	_items.clear(); _fallen.clear()
	loose.clear()

## A column of light over a pulsing ring on the ground.
class Marker extends Node3D:
	var _beam := Effects.additive(Color.WHITE, 0.55)
	var _ring := Effects.additive(Color.WHITE, 0.9)
	var _ring_node := MeshInstance3D.new()
	var _t := 0.0
	func _ready() -> void:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.65, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.9)])
		var t := GradientTexture2D.new()
		t.gradient = g; t.width = 4; t.height = 64; t.fill_from = Vector2(0, 0); t.fill_to = Vector2(0, 1)
		_beam.set_shader_parameter("map", t)
		# An open cylinder, v 0 at the top.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 21:
			var d := Vector3(cos(i * TAU / 20) * 1.1, 0, sin(i * TAU / 20) * 1.1)
			st.set_uv(Vector2(0.5, 0)); st.add_vertex(d + Vector3(0, 60, 0))
			st.set_uv(Vector2(0.5, 1)); st.add_vertex(d)
			if i < 20: for k: int in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
		var beam := MeshInstance3D.new()
		beam.mesh = st.commit(); beam.material_override = _beam
		var ring := TorusMesh.new()
		ring.inner_radius = 2.2; ring.outer_radius = 2.7; ring.rings = 48; ring.ring_segments = 4
		_ring_node.mesh = ring; _ring_node.material_override = _ring; _ring_node.position.y = 0.06
		_beam.render_priority = 6; _ring.render_priority = 6
		for o: MeshInstance3D in [beam, _ring_node]: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
		visible = false
	func show_at(target: Dictionary, dt: float) -> void:
		visible = not target.is_empty()
		if not visible: return
		_t += dt
		position = World.to_godot(target.x, target.y, target.h)
		var c := Game.hex(target.color)
		Effects._tint(_beam, c); Effects._tint(_ring, c)
		var k := 1.0 + 0.15 * sin(_t * 5.0)
		_ring_node.scale = Vector3(k, 0.2, k)
		_beam.set_shader_parameter("strength", 0.45 + 0.15 * sin(_t * 3.0))

## A slim box with glass panels, a lit sign on top and a lamp that flashes while it rings.
class Booth extends Node3D:
	var _lamp: MeshInstance3D
	var _lamp_mat := Materials.shader("lamp")
	var _glow := Effects.additive(Color("ffb000"), 0.0)
	func _box(m: Material, at: Vector3, size: Vector3, cast := true) -> MeshInstance3D:
		var b := BoxMesh.new()
		b.size = size
		var o := MeshInstance3D.new()
		o.mesh = b; o.material_override = m; o.position = at
		if not cast: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(o)
		return o
	func _part(c: String, rough: float) -> ShaderMaterial:
		var l := Color(c).srgb_to_linear()
		return Materials.shader("part", { "tint": Vector3(l.r, l.g, l.b), "rough": rough })
	func _ready() -> void:
		var frame := _part("2f7d6d", 0.5)
		for sx: float in [-0.48, 0.48]: for sz: float in [-0.48, 0.48]: _box(frame, Vector3(sx, 1.15, sz), Vector3(0.07, 2.3, 0.07))
		_box(frame, Vector3(0, 2.36, 0), Vector3(1.06, 0.14, 1.06))
		_box(frame, Vector3(0, 0.04, 0), Vector3(1, 0.08, 1))
		var glass := Materials.shader("smoke", { "tint": Vector3(0.35, 0.55, 0.67), "opacity": 0.35 })
		for q: Array in [[Vector3(0, 1.25, -0.48), Vector3(0.9, 1.9, 0.02)], [Vector3(-0.48, 1.25, 0), Vector3(0.02, 1.9, 0.9)], [Vector3(0.48, 1.25, 0), Vector3(0.02, 1.9, 0.9)]]: _box(glass, q[0], q[1], false)
		_box(_part("1b1d20", 0.6), Vector3(0, 1.35, -0.42), Vector3(0.34, 0.5, 0.1))
		_box(Materials.shader("lamp", { "tint": Vector3(0.88, 0.88, 0.8) }), Vector3(0, 2.52, 0), Vector3(0.9, 0.18, 0.9))
		_lamp = _box(_lamp_mat, Vector3(0, 2.7, 0), Vector3(0.22, 0.18, 0.22), false)
		var halo := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 1.4; ball.height = 2.8; ball.radial_segments = 16; ball.rings = 10
		halo.mesh = ball; halo.material_override = _glow; halo.position.y = 2.7
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)
		visible = false
	## Open side toward `front` (map frame).
	func place(at: Vector2, h: float, front: Vector2) -> void:
		position = World.to_godot(at.x, at.y, h)
		rotation.y = atan2(front.x, -front.y)
		visible = true
	func ring(on: bool, t: float) -> void:
		var blink := on and int(t * 4.0) % 2 == 0
		Effects._tint(_lamp_mat, Color("ffd040") if blink else (Color("8a5a00") if on else Color("3a3020")))
		_glow.set_shader_parameter("strength", 0.35 if blink else 0.0)
		_lamp.scale = Vector3.ONE * (1.0 + 0.25 * sin(t * 25.0) if on else 1.0)
