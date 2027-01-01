class_name AirshipModel
extends Node3D
## The airship of the police in Nocturne, as it is drawn: a hull of cloth over ribs, fins in steps, a cabin
## with lit windows, two engines. Built from code once with the tools of HeliModel. Its nose looks along +x, the cabin's
## floor is y = 0. When it burns the cloth goes first; what comes down is the cabin and some bent rings.

const LENGTH := 34.0
const AXIS := 6.2                  # m, the middle of the hull above the floor
const LAMP := Vector3(8.6, 0.1, 0.0)
const WRECK := Vector3(8.0, 2.6, 2.4)       # what is left: long, wide, high
const BONE := Color(0.36, 0.32, 0.25, 0)
const BLACK := Color(0.020, 0.018, 0.026, 0)
const CHROME := Color(0.42, 0.42, 0.44, 0)

static var _cloth: ArrayMesh
static var _cabin: ArrayMesh
static var _ribs: ArrayMesh
static var _screw: ArrayMesh

var spool := 1.0
var gone := 0.0                    # of the cloth, 0 .. 1
var _skin := Materials.shader("heli")
var _burning := Materials.shader("heli", { "bare": true, "near": 15.0 })       # no line round it: that would be drawn round the holes, too
var _mat := Materials.shader("heli")
var _bones: MeshInstance3D
var _hull: MeshInstance3D
var _screws: Array[MeshInstance3D] = []
var _turned := 0.0
var _k := 0.0

func _init() -> void:
	if _cloth == null: _build()
	_hull = HeliModel._part(self, _cloth, _skin)
	HeliModel._part(self, _cabin, _mat)
	_bones = HeliModel._part(self, _ribs, _mat)
	for s: float in [-1.0, 1.0]:
		var o := HeliModel._part(self, _screw, _mat); o.position = Vector3(-5.1, 2.7, s * 4.3); _screws.append(o)
	for m: ShaderMaterial in [_skin, _mat]: m.set_shader_parameter("near", 15.0)
	_mat.set_shader_parameter("powered", 1.0)

func lamp() -> Vector3: return to_global(LAMP)
func show_at(c: CarBody, dt: float) -> void:
	if _k == 0.0: _k = c.L / (WRECK.x if c.wreck else LENGTH); if c.wreck: gone = 1.0
	position = World.to_godot(c.x, c.y, c.h)
	rotation = Vector3(c.roll, c.yaw, c.pitch); rotation_order = EULER_ORDER_YZX
	scale = Vector3.ONE * _k * maxf(0.01, 1.0 - c.out / 1.2)
	if c.burn > 0.0 or c.wreck: gone = minf(1.0, gone + dt * 0.22)
	if gone > 0.0: _hull.material_override = _burning; _burning.set_shader_parameter("gone", gone)
	_hull.visible = gone < 1.0
	_bones.visible = gone > 0.02
	if c.wreck: _bones.scale = Vector3(0.45, 0.28, 0.9); _bones.position = Vector3(1.5, 0.0, 0.0)
	_mat.set_shader_parameter("burnt", 1.0 if c.wreck else gone * 0.8)
	_mat.set_shader_parameter("powered", 0.0 if c.wreck else 1.0)
	_turned = fmod(_turned + (0.0 if c.wreck else 15.0 * dt), TAU)
	for o in _screws: o.rotation.x = _turned

static func _r(x: float) -> float:
	# Full in front, long behind.
	var q := (x - 4.0) / (13.0 if x > 4.0 else 21.0)
	return 4.3 * pow(maxf(0.0, 1.0 - pow(absf(q), 2.3)), 0.62)
static func _build() -> void:
	var st := HeliModel._start()
	const SEG := 24
	var rings := []
	for x: float in [17.0, 16.7, 16.0, 14.6, 12.4, 9.6, 6.0, 2.0, -2.0, -6.0, -9.5, -12.5, -15.0, -16.6, -17.0]:
		var r := maxf(0.05, _r(x))
		rings.append([x, AXIS, r, r, r])
	HeliModel._loft(st, rings, SEG, func(x: float, _y: float, k: float) -> Color:
		var a := absf(k - SEG / 2.0) / (SEG / 2.0)      # 1 at the top, 0 underneath
		if x > 15.8: return CHROME
		return BONE if a > 0.64 else BLACK, 0.55)
	# Three lines along each side, shorter and shorter.
	for s: float in [-1.0, 1.0]: for i in 3:
		var a := 0.16 - 0.15 * i
		var pts := []
		for x: float in [14.0 - i * 1.3, 11.0, 7.0, 2.0, -3.0, -8.0 + i * 1.6]: pts.append(Vector3(x, AXIS + sin(a) * _r(x) * 1.01, s * cos(a) * _r(x) * 1.01))
		HeliModel._tube(st, pts, 0.07, CHROME)
	# Fins in three steps, a cross.
	for i in 4:
		var b := Basis(Vector3.RIGHT, i * PI / 2.0)
		for q: Array in [[-7.5, 4.0], [-9.8, 5.3], [-12.0, 6.4]]:
			var face := func(z: float) -> Array: return [Vector3(q[0], 0.8, z), Vector3(q[0] - 1.6, q[1], z), Vector3(-16.4, q[1], z), Vector3(-16.4, 0.8, z)].map(func(v: Vector3) -> Vector3: return b * v + Vector3(0, AXIS, 0))
			var thick: float = 0.20 - 0.02 * (q[1] - 4.0)
			HeliModel._block(st, face.call(-thick), face.call(thick), BLACK if q[1] < 6.0 else BONE, 0.5)
	_cloth = HeliModel._done(st)
	st = HeliModel._start()
	# The cabin under the nose: a black boat with a band of windows.
	HeliModel._loft(st, [[9.0, 1.1, 0.1, 0.1, 0.1], [8.6, 1.1, 0.7, 0.55, 0.6], [7.6, 1.1, 1.05, 0.9, 1.0], [5.5, 1.1, 1.15, 1.0, 1.15], [2.0, 1.1, 1.15, 1.0, 1.15], [0.2, 1.2, 1.0, 0.8, 0.9], [-1.2, 1.5, 0.6, 0.4, 0.3]], 16, func(_x: float, _y: float, _k: float) -> Color: return BLACK, 0.3)
	for s: float in [-1.0, 1.0]: for i in 6: HeliModel._box(st, Vector3(7.0 - i * 1.05, 1.45, s * 1.06), Vector3(0.8, 0.5, 0.12), Color(0.6, 0.4, 0.2, 0), 0.2, 3.0)
	HeliModel._box(st, Vector3(8.55, 1.45, 0), Vector3(0.2, 0.42, 0.9), Color(0.6, 0.4, 0.2, 0), 0.2, 3.0)
	for x: float in [1.0, 4.5, 7.5]: for s: float in [-1.0, 1.0]: HeliModel._tube(st, [Vector3(x, 1.9, s * 0.7), Vector3(x - 0.3, 3.4, s * 1.4)], 0.07, CHROME)
	HeliModel._box(st, LAMP, Vector3(0.5, 0.45, 0.6), Color(0.6, 0.6, 0.58, 0), 0.2, 2.0)
	HeliModel._box(st, Vector3(-3.0, AXIS - 4.35, 0), Vector3(0.4, 0.25, 0.4), Color(0.25, 0.01, 0.01, 0), 0.3, 1.0)
	# Engines on struts.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(-4.0, 2.7, s * 4.3)
		HeliModel._box(st, at, Vector3(2.0, 0.8, 0.8), BLACK, 0.3); HeliModel._box(st, at + Vector3(0.1, 0, s * 0.42), Vector3(1.5, 0.12, 0.05), CHROME)
		HeliModel._tube(st, [at, Vector3(-4.0, 4.6, s * 3.2)], 0.1, CHROME); HeliModel._tube(st, [at, Vector3(-4.0, 2.6, s * 1.4)], 0.08, CHROME)
	_cabin = HeliModel._done(st)
	st = HeliModel._start()
	for x: float in [12.4, 7.0, 1.0, -5.0, -11.0]:
		var pts := []
		for i in 13: pts.append(Vector3(x, AXIS + cos(i * TAU / 12.0) * _r(x) * 0.97, sin(i * TAU / 12.0) * _r(x) * 0.97))
		HeliModel._tube(st, pts, 0.09, HeliModel.DARK)
	for i in 6:
		var pts := []
		for x: float in [16.5, 12.4, 7.0, 1.0, -5.0, -11.0, -16.5]: pts.append(Vector3(x, AXIS + cos(i * TAU / 6.0) * _r(x) * 0.97, sin(i * TAU / 6.0) * _r(x) * 0.97))
		HeliModel._tube(st, pts, 0.07, HeliModel.DARK)
	_ribs = HeliModel._done(st)
	st = HeliModel._start()
	HeliModel._box(st, Vector3.ZERO, Vector3(0.1, 2.4, 0.16), CHROME); HeliModel._box(st, Vector3.ZERO, Vector3(0.1, 0.16, 2.4), CHROME)
	_screw = HeliModel._done(st)
