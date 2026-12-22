class_name CityLights
extends Node3D
## Street lamps, headlights, tail lights and sirens as lights of the engine: a SpotLight3D per lamp
## and headlight, an OmniLight3D per tail light and siren.
## Forward+ takes hundreds of them ("full"). The mobile and compatibility renderers take eight per
## mesh, and a tile of the city is one mesh: there only the nearest are real ("near") and the
## others are painted on the ground (World._lamp_pool, the beams of OsmAgentView).

const LAMP := Color("ffc278")
const HEAD := Color("ffe9c0")
const SHADOWS := 4                 # lamps next to the player that cast shadows
const NEAR_LAMPS := 4

var full := false
var shadows := false
var painted: MultiMesh = null     # the light on the ground of all lamps, where not all are real
var _real := PackedInt32Array()   # near: which are
var _all := PackedFloat32Array()  # x, y, h, H per lamp
var _dead := {}
var _lamps: Array[SpotLight3D] = [] # full: one per lamp; near: a few that move
var _heads: Array[SpotLight3D] = []
var _glows: Array[OmniLight3D] = []
var _night := 0.0
var _at := -1.0
var _shaded: Array[SpotLight3D] = []

func setup(lamps: PackedFloat32Array, everything: bool) -> void:
	for l: Node in _lamps + _heads + _glows: l.queue_free()
	_lamps.clear(); _heads.clear(); _glows.clear(); _shaded.clear(); _dead.clear(); _real.clear()
	_all = lamps; full = everything; _at = -1.0; _night = 0.0
	@warning_ignore("integer_division")
	for i in (lamps.size() / 4 if full else NEAR_LAMPS):
		var l := SpotLight3D.new()
		l.light_color = LAMP; l.spot_angle = 69.0; l.spot_angle_attenuation = 0.7; l.spot_attenuation = 0.9
		l.rotation.x = -PI / 2; l.visible = false; l.light_specular = 1.0
		l.shadow_bias = 0.06; l.shadow_blur = 1.5
		if full:
			l.distance_fade_enabled = true; l.distance_fade_begin = 260.0; l.distance_fade_length = 60.0
			_place(l, i)
		_lamps.append(l); add_child(l)
func _place(l: SpotLight3D, i: int) -> void:
	var tall := _all[i * 4 + 3]
	l.position = World.to_godot(_all[i * 4], _all[i * 4 + 1], _all[i * 4 + 2] + tall - 0.35)
	l.spot_range = tall * 3.2
	l.light_energy = 0.55 * tall * tall * _night / PI        # as bright on the ground whatever the height

func lamp_off(i: int) -> void:
	_dead[i] = true; _at = -1.0
	if full: _lamps[i].visible = false
func set_night(k: float) -> void:
	if absf(k - _night) < 0.004 and (k > 0.05) == (_night > 0.05): return
	_night = k; _at = -1.0
	if full:
		for i in _lamps.size():
			_lamps[i].visible = k > 0.05 and not _dead.has(i)
			_lamps[i].light_energy = 0.55 * _all[i * 4 + 3] * _all[i * 4 + 3] * k / PI

## Which lamps are next to the player (they move there, or cast shadows), a few times per second.
func update(clock: float, focus: Vector3) -> void:
	if clock <= _at and clock > _at - 1.0: return
	_at = clock + 0.15
	var want := (SHADOWS + 1 if shadows else 0) if full else NEAR_LAMPS
	var best: Array[Vector2] = []            # distance, index
	if _night > 0.05 and want:
		@warning_ignore("integer_division")
		for i in _all.size() / 4:
			var dx := _all[i * 4] - focus.x
			var dy := _all[i * 4 + 1] + focus.z
			var d := dx * dx + dy * dy
			if d < 14400.0 and not _dead.has(i): best.append(Vector2(d, i))
		best.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	if not full:
		if painted: for i in _real: painted.set_instance_color(i, Color.WHITE)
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
				l.light_energy = (38.0 if side else 52.0) * _night / PI
				l.shadow_enabled = shadows and own and full
		else:
			var g := _glow(ng); ng += 1
			g.position = at
			g.omni_range = v[i + 6]
			match int(v[i]):
				1: g.light_color = Color(1, 0.09, 0.05); g.light_energy = 5.0 * _night / PI
				2: g.light_color = Color(1, 0.09, 0.05); g.light_energy = 16.0 * _night / PI
				3: g.light_color = Color(1, 0.1, 0.08); g.light_energy = (3.0 + 9.0 * _night) / PI
				4: g.light_color = Color(0.15, 0.3, 1); g.light_energy = (4.0 + 14.0 * _night) / PI
	for i in range(nh, _heads.size()): _heads[i].visible = false
	for i in range(ng, _glows.size()): _glows[i].visible = false
func _head(i: int) -> SpotLight3D:
	if i == _heads.size():
		var l := SpotLight3D.new()
		l.light_color = HEAD; l.spot_attenuation = 0.7; l.spot_angle_attenuation = 1.3; l.light_specular = 1.0; l.shadow_bias = 0.05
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
