class_name Works
extends Node3D
## What moves, blinks and smokes at works, ports and airports: core/src/gen/works.cpp and airport.cpp
## say where (objects.json: work_lights, movers, stacks).

## Per light: colour, rhythm (beacon.gdshader), radius (m), how much of it shows by day.
const LIGHTS := [[Color(1.0, 0.93, 0.78), 0, 0.42, 0.35], [Color(0.16, 0.32, 1.0), 0, 0.4, 0.3], [Color(0.12, 1.0, 0.42), 0, 0.45, 0.35], [Color(1.0, 0.1, 0.06), 0, 0.45, 0.35],
	[Color(1.0, 0.08, 0.05), 1, 0.9, 0.3], [Color(0.95, 0.97, 1.0), 2, 1.1, 0.7], [Color(0.75, 1.0, 0.85), 3, 2.0, 0.5], [Color(1.0, 0.62, 0.12), 1, 0.5, 0.4]]
const WIND := Vector2(0.8, 0.35)

var _lights: ShaderMaterial
var _plumes: ShaderMaterial
var _movers: Array[Dictionary] = []
var _floods: Array[OmniLight3D] = []        # over the pitches of stadiums (kind 8)
var _t := 0.0

func build(mats: Materials, objects: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	_movers.clear(); _floods.clear(); _lights = null; _plumes = null
	var l: Array = []
	var all: Array = objects.get("work_lights", [])
	for i in range(0, all.size(), 4):
		if int(all[i + 3]) != 8: l.append_array(all.slice(i, i + 4)); continue
		var o := OmniLight3D.new()
		o.position = World.to_godot(all[i], all[i + 1], all[i + 2])
		o.light_color = Color(0.93, 0.96, 1.0)
		o.omni_range = 68.0; o.omni_attenuation = 0.7; o.light_specular = 0.2; o.light_volumetric_fog_energy = 0.0
		o.distance_fade_enabled = true; o.distance_fade_begin = 320.0; o.distance_fade_length = 80.0
		o.visible = false
		add_child(o); _floods.append(o)
	if l:
		_lights = Materials.shader("beacon")
		_lights.render_priority = 6
		@warning_ignore("integer_division")
		var mm := _many(l.size() / 4, _lights)
		for i in mm.instance_count:
			var k: Array = LIGHTS[clampi(int(l[i * 4 + 3]), 0, LIGHTS.size() - 1)]
			mm.set_instance_transform(i, Transform3D(Basis(), World.to_godot(l[i * 4], l[i * 4 + 1], l[i * 4 + 2])))
			mm.set_instance_color(i, k[0])
			# Strobes run toward the runway; warning lights of one thing blink together.
			mm.set_instance_custom_data(i, Color(k[1], fposmod((l[i * 4] + l[i * 4 + 1]) * (0.004 if k[1] == 2 else 0.0007), 1.0), k[2], k[3]))
	var s: Array = objects.get("stacks", [])
	if s:
		const PUFFS := 16
		_plumes = Materials.shader("plume", { "noise": Materials.texture("noise"), "wind": WIND })
		_plumes.render_priority = 4
		@warning_ignore("integer_division")
		var mm := _many(s.size() / 5 * PUFFS, _plumes)
		for i in mm.instance_count:
			@warning_ignore("integer_division")
			var o := i / PUFFS * 5
			var r: float = s[o + 3]
			mm.set_instance_transform(i, Transform3D(Basis(), World.to_godot(s[o], s[o + 1], s[o + 2])))
			mm.set_instance_custom_data(i, Color((i % PUFFS + 0.4 * randf()) / PUFFS, r, s[o + 4], clampf(9.0 + r * 9.0, 10.0, 75.0)))
	for m: Dictionary in objects.get("movers", []):
		var o := MeshInstance3D.new()
		var k: String = m.kind
		o.mesh = _blades(m.r) if k == "turbine" else _dish(m.r) if k == "radar" else _brush(m.r) if k == "brush" else _sock(m.r)
		o.material_override = mats.wet(Materials.shader("part", { "tint": Vector3.ONE, "rough": 0.5 }))
		o.position = World.to_godot(m.x, m.y, m.h)
		if k == "turbine": o.position += Vector3(cos(m.yaw), 0, -sin(m.yaw)) * (m.r * 0.05 + 2.0); o.rotation.y = m.yaw
		add_child(o)
		_movers.append({ "o": o, "kind": k, "yaw": m.yaw, "at": m.x + m.y })

## In a stadium: no place for a ramp.
func floodlit(q: Vector2) -> bool: return _floods.any(func(o: OmniLight3D) -> bool: return Vector2(o.position.x, -o.position.z).distance_to(q) < 75.0)
func _many(n: int, mat: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = World.flat_quad()
	mm.instance_count = n
	for i in n: mm.set_instance_color(i, Color.WHITE)
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm; o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.extra_cull_margin = 90.0
	add_child(o)
	return mm

func step(dt: float, night: float, light: Vector3) -> void:
	_t = fmod(_t + dt, 3600.0)
	if _lights: _lights.set_shader_parameter("night", night); _lights.set_shader_parameter("flicker", 1.0 if Settings.get_value("flashes") else 0.0)
	if _plumes: _plumes.set_shader_parameter("light", light)
	for o in _floods: o.visible = night > 0.05; o.light_energy = 9.0 * night
	for m in _movers:
		var o: Node3D = m.o
		match m.kind:
			"turbine": o.basis = Basis(Vector3.UP, m.yaw) * Basis(Vector3.RIGHT, _t * 1.15 + m.at)
			"brush": o.rotation.y = _t * 2.6 * (1.0 if m.at > 0 else -1.0)
			"radar": o.rotation.y = -_t * 1.4 + m.at
			"windsock":
				var gust := 0.5 * sin(_t * 0.9 + m.at) + 0.3 * sin(_t * 2.3)
				o.rotation = Vector3(0, -atan2(WIND.y, WIND.x) + 0.25 * gust, -0.35 + 0.16 * gust)

# ---------- meshes ----------
## An upright brush of a car wash: strips around a shaft, two colours.
static func _brush(r: float) -> Mesh:
	var s := _tool()
	for i in 18:
		var a := TAU * i / 18.0
		var u := Vector3(cos(a), 0, sin(a))
		var w := Vector3(-u.z, 0, u.x) * 0.075
		for k in 3:
			var c := Color(0.02, 0.09, 0.4) if (i + k) % 2 else Color(0.5, 0.03, 0.03)
			var y0 := 0.1 + 0.8 * k
			var q: Array[Vector3] = [u * 0.06 - w * 0.4, u * r * (0.92 + 0.08 * (i % 2)) - w, u * r * (0.92 + 0.08 * (i % 2)) + w, u * 0.06 + w * 0.4]
			for side in 2:
				var p0 := q[1 if side == 0 else 3]; var p1 := q[0 if side == 0 else 2]
				var up := Vector3.UP * 0.8; var at := Vector3.UP * y0
				for v: Vector3 in [p0 + at, p1 + at, p1 + at + up, p0 + at, p1 + at + up, p0 + at + up]: s.set_color(c); s.add_vertex(v)
				if side == 0:
					for v: Vector3 in [q[1] + at, q[1] + at + up, q[2] + at + up, q[1] + at, q[2] + at + up, q[2] + at]: s.set_color(c); s.add_vertex(v)
	s.generate_normals()
	return s.commit()
static func _tool() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_smooth_group(-1)
	return s
static func _four(s: SurfaceTool, c: Color, p: Array[Vector3]) -> void:
	s.set_color(c)
	for i: int in [0, 2, 1, 0, 3, 2, 0, 1, 2, 0, 2, 3]: s.add_vertex(p[i])      # from both sides
static func _done(s: SurfaceTool) -> ArrayMesh:
	s.generate_normals()
	return s.commit()
## Three blades that turn round X.
static func _blades(r: float) -> ArrayMesh:
	var s := _tool()
	const P := [[0.02, 0.045, 0.02], [0.18, 0.085, 0.012], [0.45, 0.055, 0.007], [0.8, 0.032, 0.004], [1.0, 0.008, 0.002]]       # how far out, how wide, how thick
	for b in 3:
		var turn := Basis(Vector3.RIGHT, TAU * b / 3.0)
		for i in P.size() - 1:
			var ring := func(q: Array) -> Array[Vector3]:
				var tw: float = 0.5 * (1.0 - q[0])
				var w: Vector3 = Vector3(sin(tw), 0, cos(tw)) * q[1] * r
				var n: Vector3 = Vector3(cos(tw), 0, -sin(tw)) * q[2] * r
				var at: Vector3 = Vector3(0, q[0] * r, 0) + w * 0.2
				return [turn * (at - w * 0.5), turn * (at + n), turn * (at + w * 0.5), turn * (at - n)]
			var a: Array[Vector3] = ring.call(P[i])
			var c: Array[Vector3] = ring.call(P[i + 1])
			var tint := Color(0.8, 0.8, 0.79) if i != 3 else Color(0.75, 0.13, 0.09)
			for k in 4: _four(s, tint, [a[k], a[(k + 1) % 4], c[(k + 1) % 4], c[k]])
	for k in 8:                    # the nose
		var a := TAU * k / 8.0
		var c := TAU * (k + 1) / 8.0
		var q := r * 0.035 + 0.5
		_four(s, Color(0.7, 0.7, 0.7), [Vector3(q * 1.4, 0, 0), Vector3(-q * 0.6, cos(a) * q, sin(a) * q), Vector3(-q * 0.6, cos(c) * q, sin(c) * q), Vector3(q * 1.4, 0, 0)])
	return _done(s)
## A wide bent grid on a post, with its horn in front.
static func _dish(r: float) -> ArrayMesh:
	var s := _tool()
	const N := 12
	var red := Color(0.72, 0.16, 0.05)
	var at := func(i: float, j: float) -> Vector3:
		var u := i / N * 2.0 - 1.0
		var h := 0.62 * sqrt(maxf(0.0, 1.0 - 0.55 * u * u))
		return Vector3(-0.28 + 0.42 * u * u + 0.18 * j * j, 0.62 + j * h, u) * r * Vector3(1, 0.5, 1) + Vector3(0, r * 0.12, 0)
	for i in N: for j in 5:
		var a := j / 5.0 * 2.0 - 1.0
		_four(s, red if (i + j) % 2 else Color(0.8, 0.78, 0.74), [at.call(i, a), at.call(i + 1, a), at.call(i + 1, a + 0.32), at.call(i, a + 0.32)])
	var rod := func(a: Vector3, b: Vector3, w: float) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * w
		var y := d.cross(x).normalized() * w
		for k in 4:
			var p := x * cos(k * PI / 2) + y * sin(k * PI / 2)
			var q := x * cos((k + 1) * PI / 2) + y * sin((k + 1) * PI / 2)
			_four(s, Color(0.42, 0.44, 0.46), [a + p, a + q, b + q, b + p])
	rod.call(Vector3(0, -0.2, 0), Vector3(0, r * 0.3, 0), 0.3)
	rod.call(Vector3(0, r * 0.22, 0), Vector3(r * 0.62, r * 0.3, 0), 0.09)
	rod.call(Vector3(r * 0.5, r * 0.3, 0), Vector3(r * 0.74, r * 0.36, 0), 0.24)
	for z: float in [-0.5, 0.5]: rod.call(Vector3(0, r * 0.2, 0), Vector3(-r * 0.15, r * 0.4, z * r), 0.07)
	return _done(s)
## Red and white, along X.
static func _sock(l: float) -> ArrayMesh:
	var s := _tool()
	for i in 5: for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var r0 := 0.34 - 0.036 * i
		var r1 := 0.34 - 0.036 * (i + 1)
		var x := l * i / 5.0
		_four(s, Color(0.8, 0.13, 0.05) if i % 2 == 0 else Color(0.85, 0.84, 0.8), [Vector3(x, cos(a) * r0, sin(a) * r0), Vector3(x, cos(b) * r0, sin(b) * r0), Vector3(x + l / 5, cos(b) * r1, sin(b) * r1), Vector3(x + l / 5, cos(a) * r1, sin(a) * r1)])
	return _done(s)
