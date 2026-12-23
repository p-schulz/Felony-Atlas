class_name BoatModel
extends Node3D
## A boat as it is drawn: a speedboat with an outboard, or a rowing boat with its oars. Built from code
## once, shared by all. The bow looks along +x, the water stands at y = 0. Uses HeliModel's tools.

const LENGTH := { "speedboat": 6.4, "rowboat": 3.9 }
const LOCK := Vector3(-0.34, 0.5, 0.72)     # where an oar turns; the rower sits at x = 0.1 and looks back
const ENGINE := Vector3(-3.1, 0.35, 0.0)

static var _hulls := {}
static var _oar: ArrayMesh
static var _motor: ArrayMesh

var _mat := Materials.shader("heli")
var _oars: Array[Node3D] = []
var _outboard: Node3D

func _init(type: String) -> void:
	if _hulls.is_empty(): _speedboat(); _rowboat()
	HeliModel._part(self, _hulls[type], _mat)
	if type == "rowboat":
		for s: float in [1.0, -1.0]:
			var o := Node3D.new()
			o.position = Vector3(LOCK.x, LOCK.y, LOCK.z * s); add_child(o); _oars.append(o)
			HeliModel._part(o, _oar, _mat).scale.z = s
	else:
		_outboard = Node3D.new(); _outboard.position = ENGINE; add_child(_outboard)
		HeliModel._part(_outboard, _motor, _mat)

## Up and down, roll and pitch on the waves; more with speed.
static func bob(c: CarBody, fast := 0.0) -> Vector3:
	var t := Game.now + (c.id % 97) * 1.7
	return Vector3(sin(t * 1.3) * 0.025 + sin(t * 8.0) * 0.03 * fast, sin(t * 0.9 + 1.0) * 0.035, sin(t * 1.1 + 2.0) * 0.014 + sin(t * 7.0) * 0.012 * fast)
func show_at(c: CarBody, mine: bool, steer: float) -> void:
	var w := Vector3.ZERO if mine or c.wreck else bob(c)
	position = World.to_godot(c.x, c.y, c.h + w.x)
	rotation_order = EULER_ORDER_YZX
	rotation = Vector3(c.roll + w.y, c.yaw, c.pitch + w.z)
	scale = Vector3.ONE * (c.L / LENGTH[c.type])
	var l := Game.hex(c.color).srgb_to_linear()
	_mat.set_shader_parameter("paint", Vector3(l.r, l.g, l.b))
	_mat.set_shader_parameter("burnt", 1.0 if c.wreck else 0.0)
	_mat.set_shader_parameter("powered", 1.0 if mine and not c.wreck and Game.world.night > 0.15 else 0.0)
	if _outboard: _outboard.rotation.y = -steer * 0.5
	for i in _oars.size():
		var s := 1.0 if i == 0 else -1.0
		# Pulling: the blade is in the water and goes aft; then it is lifted and swung forward.
		if mine: _oars[i].rotation = Vector3(s * (0.24 if sin(c.gait) > 0.0 else 0.24 + 0.34 * sin(c.gait)), s * atan(0.2 * cos(c.gait) / 0.5) * -1.0, 0)
		else: _oars[i].rotation = Vector3(s * -0.03, s * 1.32, 0)        # shipped, along the side

# ---------- meshes ----------
const WOOD := Color(0.23, 0.12, 0.05, 0)
const PALE := Color(0.36, 0.22, 0.1, 0)
const CREAM := Color(0.62, 0.58, 0.48, 0)
## An open hull. ribs: [x, half width at the gunwale, height of the gunwale, half width at the chine, depth of the
## keel], stern to bow; inside it is a wall and a floor `floor_y` up. band: the paint starts here.
static func _hull(st: SurfaceTool, ribs: Array, floor_y: float, wall: float, look: Callable, inner: Color) -> void:
	st.set_smooth_group(-1)
	const N := 6
	# One side of the outline, from the gunwale to the keel.
	var side := func(r: Array, k: int) -> Vector2:
		var t := k / float(N)
		if t < 0.6: var q := t / 0.6; return Vector2(lerpf(r[1], r[3], q * q), lerpf(r[2], -0.04, q))
		var q := (t - 0.6) / 0.4
		return Vector2(lerpf(r[3], 0.0, q), lerpf(-0.04, -r[4], q))
	for i in ribs.size() - 1: for s: float in [-1.0, 1.0]:
		var a: Array = ribs[i]
		var b: Array = ribs[i + 1]
		for k in N:
			var q: Array[Vector3] = []
			for e: Array in [[a, k], [a, k + 1], [b, k], [b, k + 1]]: var p: Vector2 = side.call(e[0], e[1]); q.append(Vector3(e[0][0], p.y, p.x * s))
			var out := Vector3(0.1, -0.35 if k > 2 else 0.0, s)
			var col: Color = look.call((q[0].y + q[1].y) / 2.0, k)
			HeliModel._tri(st, q[0], q[1], q[2], out, col, 0.3); HeliModel._tri(st, q[1], q[3], q[2], out, col, 0.3)
		# Gunwale, inner wall, floor.
		var ia := maxf(0.0, a[1] - wall)
		var ib := maxf(0.0, b[1] - wall)
		var top: Array[Vector3] = [Vector3(a[0], a[2], a[1] * s), Vector3(b[0], b[2], b[1] * s), Vector3(a[0], a[2], ia * s), Vector3(b[0], b[2], ib * s)]
		HeliModel._tri(st, top[0], top[1], top[2], Vector3.UP, inner, 0.5); HeliModel._tri(st, top[1], top[3], top[2], Vector3.UP, inner, 0.5)
		var fa := Vector3(a[0], floor_y, minf(ia, a[3]) * s)
		var fb := Vector3(b[0], floor_y, minf(ib, b[3]) * s)
		HeliModel._tri(st, top[2], top[3], fa, Vector3(0, 0.2, -s), inner * 0.8, 0.6); HeliModel._tri(st, top[3], fb, fa, Vector3(0, 0.2, -s), inner * 0.8, 0.6)
		HeliModel._tri(st, fa, fb, Vector3(a[0], floor_y, 0), Vector3.UP, inner * 0.65, 0.8); HeliModel._tri(st, fb, Vector3(b[0], floor_y, 0), Vector3(a[0], floor_y, 0), Vector3.UP, inner * 0.65, 0.8)
	# Transom.
	var r: Array = ribs[0]
	for s: float in [-1.0, 1.0]: for k in N:
		var p: Vector2 = side.call(r, k)
		var q: Vector2 = side.call(r, k + 1)
		for x: float in [0.0, 0.07]:
			var out := Vector3(-1.0 if x == 0.0 else 1.0, 0, 0)
			var col: Color = look.call((p.y + q.y) / 2.0, k) if x == 0.0 else inner * 0.8
			HeliModel._tri(st, Vector3(r[0] + x, p.y, p.x * s), Vector3(r[0] + x, q.y, q.x * s), Vector3(r[0] + x, p.y, 0), out, col, 0.4)
			HeliModel._tri(st, Vector3(r[0] + x, q.y, q.x * s), Vector3(r[0] + x, q.y, 0), Vector3(r[0] + x, p.y, 0), out, col, 0.4)
static func _speedboat() -> void:
	var st := HeliModel._start()
	const RIBS := [[-3.0, 1.0, 0.62, 0.86, 0.2], [-2.0, 1.1, 0.64, 0.95, 0.24], [-0.8, 1.14, 0.67, 0.96, 0.27], [0.4, 1.1, 0.71, 0.86, 0.28], [1.4, 0.92, 0.76, 0.62, 0.26], [2.2, 0.64, 0.81, 0.34, 0.2], [2.8, 0.32, 0.86, 0.12, 0.1], [3.2, 0.03, 0.9, 0.01, 0.0]]
	_hull(st, RIBS, 0.13, 0.16, func(y: float, _k: int) -> Color: return HeliModel.WHITE if y > 0.42 else Color(0.8, 0.8, 0.78, 0) if y > 0.02 else HeliModel.DARK, CREAM)
	# Foredeck with a stripe, a little rounded.
	for i in range(3, RIBS.size() - 1):
		var a: Array = RIBS[i]
		var b: Array = RIBS[i + 1]
		for s: float in [-1.0, 1.0]: for q: Array in [[0.0, 0.3, HeliModel.WHITE], [0.3, 1.0, Color(0.78, 0.78, 0.76, 0)]]:
			var at := func(e: Array, f: float) -> Vector3: return Vector3(e[0], e[2] + 0.1 * (1.0 - f * f) * minf(1.0, e[1]), e[1] * f * s)
			HeliModel._tri(st, at.call(a, q[0]), at.call(b, q[0]), at.call(a, q[1]), Vector3.UP, q[2], 0.2); HeliModel._tri(st, at.call(b, q[0]), at.call(b, q[1]), at.call(a, q[1]), Vector3.UP, q[2], 0.2)
	# Dashboard, windscreen, wheel.
	HeliModel._block(st, [Vector3(0.42, 0.13, 0.92), Vector3(0.42, 0.13, -0.92), Vector3(0.3, 0.13, -0.92), Vector3(0.3, 0.13, 0.92)], [Vector3(0.5, 0.84, 0.92), Vector3(0.5, 0.84, -0.92), Vector3(0.12, 0.76, -0.92), Vector3(0.12, 0.76, 0.92)], HeliModel.DARK, 0.6)
	for w: Array in [[Vector3(0.95, 0.86, 0.0), Vector3(0.55, 1.2, 0.0), 0.55, 0.5], [Vector3(0.95, 0.86, 0.55), Vector3(0.55, 1.2, 0.5), 0.0, 0.0]]:
		if w[2] > 0.0:
			var l := [Vector3(w[0].x, w[0].y, w[2]), Vector3(w[0].x, w[0].y, -w[2]), Vector3(w[0].x - 0.03, w[0].y, -w[2]), Vector3(w[0].x - 0.03, w[0].y, w[2])]
			HeliModel._block(st, l, [Vector3(w[1].x, w[1].y, w[3]), Vector3(w[1].x, w[1].y, -w[3]), Vector3(w[1].x - 0.03, w[1].y, -w[3]), Vector3(w[1].x - 0.03, w[1].y, w[3])], HeliModel.GLASS, 0.06)
		else:
			for s: float in [-1.0, 1.0]:
				HeliModel._block(st, [Vector3(0.95, 0.86, 0.55 * s), Vector3(0.92, 0.86, 0.53 * s), Vector3(0.0, 0.7, 1.0 * s), Vector3(0.0, 0.7, 1.04 * s)], [Vector3(0.55, 1.2, 0.5 * s), Vector3(0.52, 1.2, 0.48 * s), Vector3(-0.1, 0.98, 0.94 * s), Vector3(-0.1, 0.98, 0.98 * s)], HeliModel.GLASS, 0.06)
	var hub := Vector3(0.06, 0.86, 0.45)
	var rim: Array = []
	for i in 13: var a := i * TAU / 12; rim.append(hub + Vector3(sin(a) * 0.06, sin(a) * 0.17, cos(a) * 0.17))
	HeliModel._tube(st, rim, 0.016, HeliModel.DARK); HeliModel._tube(st, [hub, hub + Vector3(0.16, -0.07, 0)], 0.025, HeliModel.METAL)
	# Two seats and a bench across the stern.
	for z: float in [-0.45, 0.45]:
		HeliModel._box(st, Vector3(-0.42, 0.38, z), Vector3(0.52, 0.5, 0.52), CREAM, 0.7); HeliModel._box(st, Vector3(-0.42, 0.62, z), Vector3(0.5, 0.05, 0.5), HeliModel.WHITE, 0.6)
		HeliModel._block(st, [Vector3(-0.62, 0.6, z + 0.25), Vector3(-0.62, 0.6, z - 0.25), Vector3(-0.72, 0.6, z - 0.25), Vector3(-0.72, 0.6, z + 0.25)], [Vector3(-0.72, 1.08, z + 0.22), Vector3(-0.72, 1.08, z - 0.22), Vector3(-0.8, 1.08, z - 0.22), Vector3(-0.8, 1.08, z + 0.22)], CREAM, 0.7)
	HeliModel._box(st, Vector3(-2.45, 0.34, 0), Vector3(0.6, 0.42, 1.7), CREAM, 0.7); HeliModel._box(st, Vector3(-2.45, 0.56, 0), Vector3(0.58, 0.05, 1.68), HeliModel.WHITE, 0.6)
	# Rail, cleats, lamp on the bow.
	for s: float in [-1.0, 1.0]: HeliModel._tube(st, [Vector3(1.3, 0.8, 0.86 * s), Vector3(1.5, 1.02, 0.8 * s), Vector3(2.4, 1.08, 0.5 * s), Vector3(3.0, 1.1, 0.1 * s)], 0.018, HeliModel.METAL, 0.15)
	HeliModel._tube(st, [Vector3(3.0, 1.1, 0.1), Vector3(3.0, 1.1, -0.1)], 0.018, HeliModel.METAL, 0.15)
	HeliModel._box(st, Vector3(2.75, 0.98, 0), Vector3(0.1, 0.08, 0.12), Color(0.6, 0.6, 0.58, 0), 0.2, 2.0)
	_hulls.speedboat = HeliModel._done(st)
	st = HeliModel._start()
	HeliModel._block(st, [Vector3(0.12, 0.28, 0.17), Vector3(0.12, 0.28, -0.17), Vector3(-0.4, 0.28, -0.15), Vector3(-0.4, 0.28, 0.15)], [Vector3(0.08, 0.72, 0.13), Vector3(0.08, 0.72, -0.13), Vector3(-0.34, 0.66, -0.11), Vector3(-0.34, 0.66, 0.11)], HeliModel.DARK, 0.25)
	HeliModel._box(st, Vector3(-0.13, 0.42, 0), Vector3(0.5, 0.07, 0.345), HeliModel.WHITE, 0.3)
	HeliModel._box(st, Vector3(-0.12, -0.1, 0), Vector3(0.2, 0.8, 0.12), HeliModel.DARK, 0.4)
	_motor = HeliModel._done(st)
static func _rowboat() -> void:
	var st := HeliModel._start()
	const RIBS := [[-1.8, 0.46, 0.5, 0.36, 0.08], [-1.2, 0.62, 0.46, 0.5, 0.12], [-0.4, 0.71, 0.44, 0.58, 0.14], [0.4, 0.69, 0.45, 0.54, 0.14], [1.1, 0.5, 0.5, 0.36, 0.12], [1.65, 0.24, 0.57, 0.14, 0.08], [1.95, 0.03, 0.64, 0.01, 0.0]]
	# Planks, each a little lighter or darker; the topmost one is painted.
	_hull(st, RIBS, 0.1, 0.06, func(_y: float, k: int) -> Color: return HeliModel.WHITE if k == 0 else PALE * (0.8 if k % 2 else 1.0), WOOD * 1.5)
	for q: Array in [[-1.45, 0.42, 0.3], [0.1, 0.4, 0.28], [1.15, 0.42, 0.24]]:
		var w := 0.0
		for i in RIBS.size() - 1: if q[0] >= RIBS[i][0] and q[0] <= RIBS[i + 1][0]: w = lerpf(RIBS[i][1], RIBS[i + 1][1], (q[0] - RIBS[i][0]) / (RIBS[i + 1][0] - RIBS[i][0]))
		HeliModel._box(st, Vector3(q[0], q[1] - 0.03, 0), Vector3(q[2], 0.04, w * 1.86), PALE, 0.7)
	for x: float in [-1.0, -0.6, -0.2, 0.55, 0.85]: HeliModel._box(st, Vector3(x, 0.115, 0), Vector3(0.05, 0.03, 0.9), PALE, 0.8)
	for s: float in [-1.0, 1.0]: HeliModel._tube(st, [LOCK * Vector3(1, 1, s) - Vector3(0, 0.08, 0), LOCK * Vector3(1, 1, s) + Vector3(0, 0.03, 0)], 0.03, HeliModel.METAL)
	_hulls.rowboat = HeliModel._done(st)
	st = HeliModel._start()
	# From the grip inboard to the blade.
	HeliModel._tube(st, [Vector3(0, 0.04, -0.56), Vector3(0, 0.02, 1.35)], 0.024, PALE, 0.6)
	HeliModel._block(st, [Vector3(0.05, 0.01, 1.3), Vector3(-0.05, 0.01, 1.3), Vector3(-0.09, -0.02, 1.95), Vector3(0.09, -0.02, 1.95)], [Vector3(0.05, 0.035, 1.3), Vector3(-0.05, 0.035, 1.3), Vector3(-0.09, 0.0, 1.95), Vector3(0.09, 0.0, 1.95)], HeliModel.WHITE, 0.5)
	_oar = HeliModel._done(st)
