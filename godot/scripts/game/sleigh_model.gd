class_name SleighModel
extends Node3D
## The sleigh and its four reindeer. Same measures and tools as HeliModel; the bow looks along +x.

static var _hull: ArrayMesh
static var _deer: ArrayMesh
static var _leg: ArrayMesh
static var _nose: ArrayMesh

var spool := 0.0
var _mat := Materials.shader("heli")
var _team: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _gait := 0.0

func _init() -> void:
	if _hull == null: _build()
	HeliModel._part(self, _hull, _mat)
	for i in 4:
		var d := Node3D.new()
		d.position = Vector3(0.6 + 2.2 * (i / 2), 0, 0.62 * (1 if i % 2 else -1)); add_child(d); _team.append(d)
		HeliModel._part(d, _deer, _mat)
		if i == 3: HeliModel._part(d, _nose, _mat)
		for l in 4:
			var o := Node3D.new()
			o.position = Vector3(0.5 if l < 2 else -0.5, 0.86, 0.15 * (1 if l % 2 else -1)); d.add_child(o); _legs.append(o)
			HeliModel._part(o, _leg, _mat)
func show_at(c: CarBody, dt: float) -> void:
	position = World.to_godot(c.x, c.y, c.h)
	rotation_order = EULER_ORDER_YZX; rotation = Vector3(c.roll, c.yaw, c.pitch * 0.6)
	scale = Vector3.ONE * (c.L / HeliModel.LENGTH * maxf(0.01, 1.0 - c.out / 1.2))
	var l := Game.hex(c.color).srgb_to_linear()
	_mat.set_shader_parameter("paint", Vector3(l.r, l.g, l.b)); _mat.set_shader_parameter("burnt", 0.0); _mat.set_shader_parameter("powered", 1.0)
	# In the air they gallop, on the ground they wait.
	var run := smoothstep(0.3, 0.9, spool) if c == Game.player.car and Game.player.aloft else 0.0
	_gait += dt * (5.0 + absf(c.v) * 0.25) * run
	for i in _legs.size(): _legs[i].rotation.z = sin(_gait + (i / 4) * 0.9 + (0.0 if i % 4 < 2 else 2.4) + (i % 2) * 0.5) * 0.75 * run
	for i in 4: _team[i].position.y = sin(_gait + i * 0.9) * 0.09 * run; _team[i].rotation.z = cos(_gait + i * 0.9) * 0.07 * run
	if run > 0.5 and not Game.paused and randf() < dt * 30.0: Magic.sparkle(c.x - cos(c.yaw) * 3.5, c.y - sin(c.yaw) * 3.5, c.h + 0.3, 1)

static func _build() -> void:
	var P := HeliModel.WHITE
	var gold := Color(0.75, 0.46, 0.09, 0)
	var fur := Color(0.17, 0.085, 0.04, 0)
	var pale := Color(0.4, 0.3, 0.2, 0)
	var dark := Color(0.03, 0.02, 0.015, 0)
	var horn := Color(0.36, 0.25, 0.13, 0)
	var st := SurfaceTool.new()
	var box := func(at: Vector3, s: Vector3, col: Color, turn := Vector3.ZERO, lamp := 0.0, rough := 0.35) -> void:
		var m := BoxMesh.new()
		m.size = s
		var a := m.get_mesh_arrays()
		var b := Basis.from_euler(turn)
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(col); st.set_uv(Vector2(rough, 0)); st.set_uv2(Vector2(lamp, 0)); st.set_normal(b * (a[Mesh.ARRAY_NORMAL][i] as Vector3)); st.add_vertex(b * (a[Mesh.ARRAY_VERTEX][i] as Vector3) + at)
	var ball := func(at: Vector3, s: Vector3, col: Color, turn := Vector3.ZERO, lamp := 0.0) -> void:
		var m := SphereMesh.new()
		m.radius = 0.5; m.height = 1.0; m.radial_segments = 14; m.rings = 8
		var a := m.get_mesh_arrays()
		var b := Basis.from_euler(turn)
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(col); st.set_uv(Vector2(0.75, 0)); st.set_uv2(Vector2(lamp, 0)); st.set_normal(b * ((a[Mesh.ARRAY_NORMAL][i] as Vector3) / s).normalized()); st.add_vertex(b * ((a[Mesh.ARRAY_VERTEX][i] as Vector3) * s) + at)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Runners, curled up at the bow.
	for s: float in [-1.0, 1.0]:
		var z := s * 0.62
		box.call(Vector3(-2.7, 0.05, z), Vector3(2.9, 0.07, 0.08), gold)
		var at := Vector3(-1.25, 0.05, z)
		for i in 9:
			var a := i * 0.36
			var step := Vector3(cos(a), sin(a), 0) * 0.2
			box.call(at + step / 2.0, Vector3(0.23, 0.07, 0.08), gold, Vector3(0, 0, a)); at += step
		for x: float in [-3.7, -2.8, -1.9]: box.call(Vector3(x, 0.24, z * 0.95), Vector3(0.06, 0.36, 0.06), gold)
		# The sides rise in a curve to the back.
		for i in 9:
			var t := i / 8.0
			var tall := 0.5 + 0.55 * t * t + 0.28 * maxf(0.0, 1.0 - t * 4.0)
			box.call(Vector3(-1.55 - t * 2.5, 0.4 + tall / 2.0, s * 0.66), Vector3(0.34, tall, 0.07), P); box.call(Vector3(-1.55 - t * 2.5, 0.42 + tall, s * 0.66), Vector3(0.34, 0.07, 0.11), gold)
		# Reins.
		box.call(Vector3(1.0, 1.12, s * 0.62), Vector3(4.6, 0.03, 0.03), Color(0.3, 0.03, 0.02, 0))
	box.call(Vector3(-2.8, 0.42, 0), Vector3(2.8, 0.08, 1.3), P); box.call(Vector3(-4.15, 0.95, 0), Vector3(0.09, 1.1, 1.32), P); box.call(Vector3(-1.38, 0.72, 0), Vector3(0.09, 0.62, 1.32), P)
	box.call(Vector3(-2.75, 0.72, 0), Vector3(0.55, 0.12, 1.15), dark); box.call(Vector3(-3.05, 1.0, 0), Vector3(0.12, 0.6, 1.15), dark)
	# The sack, and what does not fit in.
	ball.call(Vector3(-3.6, 1.05, 0), Vector3(0.95, 1.15, 1.1), Color(0.16, 0.09, 0.04, 0))
	var n := 0
	for q: Vector3 in [Vector3(-3.5, 1.65, 0.2), Vector3(-3.75, 1.62, -0.24), Vector3(-3.35, 1.5, -0.3)]:
		box.call(q, Vector3(0.32, 0.3, 0.32), [Color(0.03, 0.25, 0.06, 0), Color(0.04, 0.12, 0.4, 0), Color(0.6, 0.5, 0.05, 0)][n], Vector3(0.2 * n, 0.7 * n, 0.15)); box.call(q, Vector3(0.335, 0.315, 0.07), Color(0.7, 0.05, 0.04, 0), Vector3(0.2 * n, 0.7 * n, 0.15)); n += 1
	_hull = st.commit()
	st.clear(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ball.call(Vector3(0, 1.05, 0), Vector3(1.5, 0.6, 0.48), fur); ball.call(Vector3(0.62, 1.32, 0), Vector3(0.36, 0.8, 0.3), fur, Vector3(0, 0, -0.6)); ball.call(Vector3(0.95, 1.66, 0), Vector3(0.52, 0.27, 0.24), fur, Vector3(0, 0, -0.25))
	ball.call(Vector3(0.55, 1.12, 0), Vector3(0.36, 0.5, 0.36), pale); ball.call(Vector3(-0.77, 1.16, 0), Vector3(0.2, 0.2, 0.12), pale); ball.call(Vector3(1.19, 1.59, 0), Vector3(0.09, 0.09, 0.09), dark)
	box.call(Vector3(0.3, 1.05, 0), Vector3(0.09, 0.64, 0.51), Color(0.45, 0.03, 0.02, 0))
	for s: float in [-1.0, 1.0]:
		ball.call(Vector3(0.8, 1.75, s * 0.17), Vector3(0.08, 0.1, 0.2), fur); ball.call(Vector3(1.03, 1.72, s * 0.1), Vector3(0.05, 0.05, 0.05), dark)
		box.call(Vector3(0.78, 1.97, s * 0.16), Vector3(0.045, 0.42, 0.045), horn, Vector3(s * 0.45, 0, 0.35)); box.call(Vector3(0.62, 2.28, s * 0.3), Vector3(0.04, 0.4, 0.04), horn, Vector3(s * 0.2, 0, -0.35)); box.call(Vector3(0.84, 2.2, s * 0.26), Vector3(0.035, 0.26, 0.035), horn, Vector3(s * 0.2, 0, -0.9)); box.call(Vector3(0.76, 2.42, s * 0.33), Vector3(0.035, 0.22, 0.035), horn, Vector3(s * 0.5, 0, -0.8))
	_deer = st.commit()
	st.clear(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box.call(Vector3(0, -0.4, 0), Vector3(0.09, 0.84, 0.09), fur); box.call(Vector3(0.01, -0.81, 0), Vector3(0.12, 0.09, 0.1), dark)
	_leg = st.commit()
	st.clear(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ball.call(Vector3(1.21, 1.6, 0), Vector3(0.15, 0.15, 0.15), Color(0.9, 0.02, 0.01, 0), Vector3.ZERO, 1.0)
	_nose = st.commit()
