class_name CityLights
extends Node3D
## Street lamps, headlights, tail lights and sirens as lights of the engine: a SpotLight3D per lamp
## and headlight, an OmniLight3D per tail light and siren.
## Forward+ takes hundreds of them ("full"). The mobile and compatibility renderers take eight per
## mesh, and a tile of the city is one mesh: there only the nearest are real ("near") and the
## others are painted on the ground (World._lamp_pool, the beams of OsmAgentView).

const LAMP := Color("ffc278")
const AMBER := Color("ffb055")     # lamps of the gritty style
const HEAD := Color("ffe9c0")
const SHADOWS := 4                 # lamps next to the player that cast shadows
const NEAR_LAMPS := 4
const AFAR := 2                    # layer of what is too far from the camera for the shadows of lamps

var full := false
var shadows := false
var painted: MultiMesh = null     # the light on the ground of all lamps, where not all are real
var crisp := false:                # a round of light with an edge, for the painted styles of Nocturne
	set(v): if v != crisp: crisp = v; for l in _lamps: _shape(l)
var _real := PackedInt32Array()   # near: which are
var _all := PackedFloat32Array()  # x, y, h, H per lamp
var _dead := {}
var _lamps: Array[SpotLight3D] = [] # full: one per lamp; near: a few that move
var _heads: Array[SpotLight3D] = []
var _glows: Array[OmniLight3D] = []
var _night := 0.0
var _at := -1.0
var _shaded: Array[SpotLight3D] = []
var drops := false                 # it rains or snows: what is around is wanted by around()
var extra: Array[Light3D] = []     # lights of others that rain and snow show too
var _focus := Vector3.ZERO
var _close: Array[Light3D] = []    # of vehicles, this frame
var _standing := PackedInt32Array()# lamps, a few times per second
const REACH := 70.0                # m
var _air := 0.0                    # how much there is in the air for light to show in
var _grit := false
var _shafts: Node3D                # light in the air: below lamps, a MultiMesh per block of the city
var _shaft: Array[Array] = []      # lamp -> [its MultiMesh, number there]
const BLOCK := 240.0               # m
var _rays: MultiMeshInstance3D     # and before headlights
var _streaks: MultiMeshInstance3D  # flat flares of sirens
var _sweeps: Array[SpotLight3D] = []
const SWEEPS := 6                  # vehicles with a siren whose light turns
const RAYS := 48

func setup(lamps: PackedFloat32Array, everything: bool) -> void:
	for l: Node in _lamps + _heads + _glows: l.queue_free()
	_lamps.clear(); _heads.clear(); _glows.clear(); _shaded.clear(); _dead.clear(); _real.clear()
	_all = lamps; full = everything; _at = -1.0; _night = 0.0
	_air_lights()
	@warning_ignore("integer_division")
	for i in (lamps.size() / 4 if full else NEAR_LAMPS):
		var l := SpotLight3D.new()
		l.light_color = LAMP; l.spot_angle = 69.0; l.spot_angle_attenuation = 0.7; l.spot_attenuation = 0.9
		_lamps.append(l); _shape(l)
		l.rotation.x = -PI / 2; l.visible = false; l.light_specular = 1.0
		l.shadow_bias = 0.06; l.shadow_blur = 1.5; l.shadow_caster_mask = 0xffffffff & ~AFAR
		if full:
			l.distance_fade_enabled = true; l.distance_fade_begin = 260.0; l.distance_fade_length = 60.0
			_place(l, i)
		add_child(l)
## Another time may have its own colours, one lamp after the other.
func _tint(i: int) -> Color:
	var own := Era.now.lamps()
	return own[posmod(i, own.size())] if own else AMBER if _grit else LAMP
## What a cone of amber light has to be multiplied with to get the colour of its lamp.
func _beam(i: int) -> Color:
	if Era.now.lamps().is_empty(): return Color.WHITE
	var c := _tint(i).srgb_to_linear()
	var a := AMBER.srgb_to_linear()
	return Color(c.r / a.r, c.g / a.g, c.b / a.b)
## Clean: a bright spot below the lamp. Gritty: a wide even pool with an edge.
func _shape(l: SpotLight3D) -> void:
	l.light_color = _tint(_lamps.find(l))
	if crisp: l.light_color = l.light_color.lerp(Color("e8eeff"), 0.75)
	l.spot_angle = 52.0 if crisp else 66.0 if _grit else 69.0
	l.spot_angle_attenuation = 0.10 if crisp else 0.42 if _grit else 0.7
	l.spot_attenuation = 0.35 if _grit else 0.9
func _power(tall: float) -> float: return (0.21 * pow(tall, 1.55) if _grit else 0.55 * tall * tall) * _night / PI   # as bright on the ground whatever the height
## Light that shows in the air: air 0 .. 1.
func set_air(air: float, grit: bool) -> void:
	if grit != _grit:
		_grit = grit; _at = -1.0
		for l in _lamps: _shape(l)
		for i in _lamps.size(): if full: _lamps[i].light_energy = _power(_all[i * 4 + 3])
	_air = air; _show_air()
func _show_air() -> void:
	if not _shafts: return
	for o: Node3D in [_shafts, _rays]: o.visible = _night > 0.05 and _air > 0.02
	if _shafts.get_child_count(): (_shafts.get_child(0).material_override as ShaderMaterial).set_shader_parameter("strength", minf(1.0, _air * _night * 0.55))
	(_rays.material_override as ShaderMaterial).set_shader_parameter("strength", minf(1.0, _air * _night * 0.4))
func _cone(n: int, top: float, bottom: float, tint: Color, name_: String) -> MultiMeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top; c.bottom_radius = bottom; c.height = 1.0; c.radial_segments = 20; c.rings = 0; c.cap_top = false; c.cap_bottom = false
	var o := _many(n, c, "shaft", name_)
	(o.material_override as ShaderMaterial).set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	return o
func _many(n: int, mesh: Mesh, shader: String, name_: String) -> MultiMeshInstance3D:
	var o := MultiMeshInstance3D.new()
	o.name = name_
	o.multimesh = MultiMesh.new(); o.multimesh.transform_format = MultiMesh.TRANSFORM_3D; o.multimesh.use_colors = true
	o.multimesh.mesh = mesh; o.multimesh.instance_count = n; o.multimesh.visible_instance_count = 0
	o.material_override = Materials.shader(shader)
	(o.material_override as ShaderMaterial).render_priority = 5
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	add_child(o)
	return o
func _air_lights() -> void:
	for o in [_shafts, _rays, _streaks]: if o: o.queue_free()
	for l in _sweeps: l.queue_free()
	_sweeps.clear(); _shafts = null; _rays = null; _streaks = null
	@warning_ignore("integer_division")
	var n := _all.size() / 4
	if n == 0: return
	_rays = _cone(RAYS, 0.02, 0.30, HEAD, "Rays")
	_shafts = Node3D.new(); _shafts.name = "Shafts"; add_child(_shafts)
	_shaft.resize(n)
	var blocks := {}
	for i in n:
		var c := Vector2i(floori(_all[i * 4] / BLOCK), floori(_all[i * 4 + 1] / BLOCK))
		if not blocks.has(c): blocks[c] = PackedInt32Array()
		blocks[c].append(i)
	var skin: Material
	for c: Vector2i in blocks:
		var o := _cone(blocks[c].size(), 0.03, 0.85, AMBER, "Block")
		if skin: o.material_override = skin
		skin = o.material_override; o.custom_aabb = AABB(); o.reparent(_shafts)
		for j in blocks[c].size():
			var i: int = blocks[c][j]
			var tall := _all[i * 4 + 3]
			_shaft[i] = [o.multimesh, j]
			o.multimesh.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(tall, tall, tall)), World.to_godot(_all[i * 4], _all[i * 4 + 1], _all[i * 4 + 2] + tall * 0.5 - 0.2)))
			o.multimesh.set_instance_color(j, _beam(i))
		o.multimesh.visible_instance_count = -1
	_streaks = _many(16, World.flat_quad(), "streak", "Streaks")
func _place(l: SpotLight3D, i: int) -> void:
	var tall := _all[i * 4 + 3]
	l.position = World.to_godot(_all[i * 4], _all[i * 4 + 1], _all[i * 4 + 2] + tall - 0.35)
	l.spot_range = tall * 3.2
	l.light_energy = _power(tall)

func lamp_off(i: int) -> void:
	_dead[i] = true; _at = -1.0
	if full: _lamps[i].visible = false
	if _shafts: _shaft[i][0].set_instance_color(_shaft[i][1], Color.BLACK)
## For a while only.
func dim(i: int, off: bool) -> void:
	_at = -1.0
	if off: _dead[i] = true
	else: _dead.erase(i)
	if full: _lamps[i].visible = not off and _night > 0.05
	if _shafts: _shaft[i][0].set_instance_color(_shaft[i][1], Color.BLACK if off else _beam(i))
func set_night(k: float) -> void:
	if absf(k - _night) < 0.004 and (k > 0.05) == (_night > 0.05): return
	_night = k; _at = -1.0; _show_air()
	if full:
		for i in _lamps.size():
			_lamps[i].visible = k > 0.05 and not _dead.has(i)
			_lamps[i].light_energy = _power(_all[i * 4 + 3])

## Which lamps are next to the player (they move there, or cast shadows), a few times per second.
var _clock := 0.0
func update(clock: float, focus: Vector3) -> void:
	_clock = clock; _focus = focus
	if clock <= _at and clock > _at - 1.0: return
	_at = clock + 0.15
	var want := (SHADOWS + 1 if shadows else 0) if full else NEAR_LAMPS
	var best: Array[Vector2] = []            # distance, index
	_standing.clear()
	if _night > 0.05 and (want or drops):
		@warning_ignore("integer_division")
		for i in _all.size() / 4:
			var dx := _all[i * 4] - focus.x
			var dy := _all[i * 4 + 1] + focus.z
			var d := dx * dx + dy * dy
			if d < 14400.0 and not _dead.has(i): best.append(Vector2(d, i))
		best.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		if drops: for q in best: if q.x < REACH * REACH: _standing.append(int(q.y))
	if not full:
		if painted: for i in _real: painted.set_instance_color(i, Color.BLACK if _dead.has(i) else _beam(i))
		_real.clear()
		for j in _lamps.size():
			_lamps[j].visible = j < best.size()
			if j >= best.size(): continue
			_place(_lamps[j], int(best[j].y))
			_real.append(int(best[j].y))
			if painted: painted.set_instance_color(int(best[j].y), Color(0.12, 0.12, 0.12))
		return
	var now: Array[SpotLight3D] = []
	var edge := sqrt(best[SHADOWS].x) if best.size() > SHADOWS else 120.0
	for j in mini(SHADOWS, best.size()):
		var l := _lamps[int(best[j].y)]
		l.shadow_enabled = true
		l.shadow_opacity = clampf((edge - sqrt(best[j].x)) / 8.0, 0.0, 1.0)      # fades in, does not pop
		now.append(l)
	for l in _shaded: if not l in now: l.shadow_enabled = false
	_shaded = now

## How many vehicles have real lights.
func vehicles() -> int: return 150 if full else 2
## v: OsmAgentView.lights(), 8 numbers each: kind (0 head, 1 tail, 2 brake, 3 red, 4 blue), x, y,
## h, yaw, half width, range, whether it is the player's.
func show_vehicles(v: PackedFloat32Array) -> void:
	var nh := 0
	var ng := 0
	var nr := 0
	var ns := 0
	_close.clear()
	for i in range(0, v.size(), 8):
		var at := World.to_godot(v[i + 1], v[i + 2], v[i + 3])
		if v[i] == 0.0:
			var own := v[i + 7] > 0.5
			# The player's car has two lamps that point a little outward, the others one wide one.
			for side: int in ([1, -1] if own and full else [0]):
				var l := _head(nh); nh += 1
				var yaw := v[i + 4] + side * 0.12
				# Higher than on a real car: at bumper height the light only grazes the road, and
				# from above nothing of it is seen.
				var from := at + Vector3(sin(v[i + 4]), 0, cos(v[i + 4])) * -side * v[i + 5] + Vector3(0, 1.1, 0)
				l.look_at_from_position(from, from + Vector3(cos(yaw), -0.27, -sin(yaw)))
				l.spot_angle = 27.0 if side else 33.0
				l.spot_range = v[i + 6] * (1.15 if own else 1.0)
				l.light_energy = (24.0 if side else 32.0 if full else 9.0) * _night / PI        # not full: the painted beam lies there as well
				l.shadow_enabled = shadows and own and full
				_note(l)
				if _rays and _rays.visible and nr < RAYS:
					var far := v[i + 6] * 0.55
					var ahead := Vector3(cos(yaw), -0.05, -sin(yaw)).normalized()
					var over := Vector3.UP.cross(ahead).normalized()
					_rays.multimesh.set_instance_transform(nr, Transform3D(Basis(over * far, -ahead * far, over.cross(-ahead) * far), at + Vector3(0, 0.05, 0) + ahead * far * 0.5 + (from - at) * Vector3(1, 0, 1)))
					_rays.multimesh.set_instance_color(nr, Color.WHITE); nr += 1
		else:
			var g := _glow(ng); ng += 1
			g.position = at
			g.omni_range = v[i + 6]
			match int(v[i]):
				1: g.light_color = Color(1, 0.09, 0.05); g.light_energy = 5.0 * _night / PI
				2: g.light_color = Color(1, 0.09, 0.05); g.light_energy = 16.0 * _night / PI
				3: g.light_color = Color(1, 0.1, 0.08); g.light_energy = (3.0 + 9.0 * _night) / PI
				4: g.light_color = Color(0.15, 0.3, 1); g.light_energy = (4.0 + 14.0 * _night) / PI
			g.omni_attenuation = 1.2
			_note(g)
			if v[i] >= 3.0 and _grit: g.position.y += 1.6; g.light_energy *= 0.3; g.omni_attenuation = 0.5     # the turning light does the work, the roof keeps its colour
			if v[i] >= 3.0 and _streaks and ns < 16:
				var red := v[i] == 3.0
				var tint := Color(1.0, 0.12, 0.1) if red else Color(0.2, 0.36, 1.0)
				_streaks.multimesh.set_instance_transform(ns, Transform3D(Basis.from_scale(Vector3(7.5, 1.0, 0.34)), at + Vector3(0, 0.1, 0)))
				_streaks.multimesh.set_instance_color(ns, tint * (0.5 + 0.9 * _night))
				if full and ns < SWEEPS:
					# Two mirrors that turn: the light runs over road and fronts.
					for side in 2:
						var l := _sweep(ns * 2 + side)
						var turn := (_clock * 7.5 if Settings.get_value("flashes") else v[i + 4]) + side * PI + i
						l.look_at_from_position(at + Vector3(cos(turn) * 1.6, 0.6, sin(turn) * 1.6), at + Vector3(cos(turn) * 2.6, 0.25, sin(turn) * 2.6))
						l.light_color = tint; l.light_energy = (6.0 + 30.0 * _night) / PI
				ns += 1
	if _rays: _rays.multimesh.visible_instance_count = nr
	if _streaks: _streaks.multimesh.visible_instance_count = ns
	for i in range(ns * 2 if full else 0, _sweeps.size()): _sweeps[i].visible = false
	for i in range(nh, _heads.size()): _heads[i].visible = false
	for i in range(ng, _glows.size()): _glows[i].visible = false
func _note(l: Light3D) -> void: if drops and _night > 0.05 and l.position.distance_squared_to(_focus) < REACH * REACH: _close.append(l)
## Tells the material of rain or snow which lights are around it, the nearest first. The last of them come in and go
## out softly, as they change while one drives.
func around(m: ShaderMaterial, most: int) -> void:
	var l: Array[Array] = []           # distance, Light3D or number of a lamp
	for i in _standing: l.append([Vector2(_all[i * 4] - _focus.x, _all[i * 4 + 1] + _focus.z).length(), i])
	for o in _close + extra: if is_instance_valid(o) and o.is_visible_in_tree() and o.light_energy > 0.01: l.append([o.global_position.distance_to(_focus) * 0.8, o])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var edge: float = minf(REACH, l[most][0]) if l.size() > most else REACH
	var at := PackedVector4Array(); var to := PackedVector4Array(); var rgb := PackedVector4Array(); var rim := PackedVector2Array()
	for q in l.slice(0, most):
		var share := clampf((edge - q[0]) / 10.0, 0.0, 1.0)
		if q[1] is int:
			var i: int = q[1]
			var tall := _all[i * 4 + 3]
			var c := _tint(i).srgb_to_linear() * _power(tall)
			var p := World.to_godot(_all[i * 4], _all[i * 4 + 1], _all[i * 4 + 2] + tall - 0.35)
			at.append(Vector4(p.x, p.y, p.z, tall * 3.2)); to.append(Vector4(0, -1, 0, cos(deg_to_rad(66.0 if _grit else 69.0))))
			rgb.append(Vector4(c.r, c.g, c.b, 0.35 if _grit else 0.9)); rim.append(Vector2(0.42 if _grit else 0.7, share))
			continue
		var o: Light3D = q[1]
		var c := o.light_color.srgb_to_linear() * o.light_energy
		var p := o.global_position
		if o is SpotLight3D:
			var d := -o.global_basis.z.normalized()
			at.append(Vector4(p.x, p.y, p.z, o.spot_range)); to.append(Vector4(d.x, d.y, d.z, cos(deg_to_rad(o.spot_angle))))
			rgb.append(Vector4(c.r, c.g, c.b, o.spot_attenuation)); rim.append(Vector2(o.spot_angle_attenuation, share))
		else:
			at.append(Vector4(p.x, p.y, p.z, o.omni_range)); to.append(Vector4(0, 0, 0, -2.0))
			rgb.append(Vector4(c.r, c.g, c.b, o.omni_attenuation)); rim.append(Vector2(1.0, share))
	m.set_shader_parameter("lamp_n", at.size())
	if at.is_empty(): return
	for q: Array in [["lamp_at", at], ["lamp_to", to], ["lamp_rgb", rgb], ["lamp_edge", rim]]: q[1].resize(32); m.set_shader_parameter(q[0], q[1])
func _sweep(i: int) -> SpotLight3D:
	while i >= _sweeps.size():
		var l := SpotLight3D.new()
		l.spot_angle = 24.0; l.spot_range = 26.0; l.spot_attenuation = 0.8; l.spot_angle_attenuation = 1.2; l.light_specular = 0.4
		_sweeps.append(l); add_child(l)
	_sweeps[i].visible = true
	return _sweeps[i]
func _head(i: int) -> SpotLight3D:
	if i == _heads.size():
		var l := SpotLight3D.new()
		l.light_color = HEAD; l.spot_attenuation = 0.7; l.spot_angle_attenuation = 1.3; l.light_specular = 0.015; l.shadow_bias = 0.05; l.shadow_caster_mask = 0xffffffff & ~AFAR
		_heads.append(l); add_child(l)
	_heads[i].visible = true
	return _heads[i]
func _glow(i: int) -> OmniLight3D:
	if i == _glows.size():
		var l := OmniLight3D.new()
		l.omni_attenuation = 1.2; l.light_specular = 0.4
		_glows.append(l); add_child(l)
	_glows[i].visible = true
	return _glows[i]
