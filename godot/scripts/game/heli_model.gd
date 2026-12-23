class_name HeliModel
extends Node3D
## A helicopter as it is drawn: hull, two rotors, their discs. Built from code once, shared by all.
## Its nose looks along +x, the skids stand on y = 0. Measures are those of a light single-engine type.

const LENGTH := 9.0                # as in Game.VEHICLES
const MAST := Vector3(0.7, 3.06, 0.0)
const TAIL := Vector3(-4.95, 2.05, 0.2)
const RADIUS := 4.7
const LAMP := Vector3(2.5, 0.62, 0.0)

static var _hull: ArrayMesh
static var _blades: ArrayMesh
static var _tail: ArrayMesh
static var _disc: ArrayMesh

var spool := 0.0                   # 0 stands .. 1 flies
var _mat := Materials.shader("heli")
var _blur := Materials.shader("rotor")
var _main := Node3D.new()
var _rear := Node3D.new()
var _turned := 0.0

func _init() -> void:
	if _hull == null: _build()
	_part(self, _hull, _mat)
	_main.position = MAST; add_child(_main)
	_rear.position = TAIL; add_child(_rear)
	_part(_main, _blades, _mat); _part(_rear, _tail, _mat)
	_part(self, _disc, _blur).position = MAST
	var d := _part(self, _disc, _blur)
	d.position = TAIL; d.rotation.x = PI / 2; d.scale = Vector3.ONE * 0.86 / RADIUS
	_blur.render_priority = 3
static func _part(to: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh; o.material_override = mat
	to.add_child(o)
	return o

func show_at(c: CarBody, dt: float) -> void:
	position = World.to_godot(c.x, c.y, c.h)
	rotation = Vector3(c.roll, c.yaw, c.pitch)
	rotation_order = EULER_ORDER_YZX
	scale = Vector3.ONE * (c.L / LENGTH * maxf(0.01, 1.0 - c.out / 1.2))
	var l := Game.hex(c.color).srgb_to_linear()
	_mat.set_shader_parameter("paint", Vector3(l.r, l.g, l.b))
	_mat.set_shader_parameter("burnt", 1.0 if c.wreck else 0.0)
	_mat.set_shader_parameter("powered", 1.0 if spool > 0.05 and not c.wreck else 0.0)
	_blur.set_shader_parameter("speed", smoothstep(0.35, 0.9, spool))
	# Full speed is too fast to be seen; it turns as fast as the eye can follow.
	_turned = fmod(_turned + spool * 24.0 * dt, TAU)
	_main.rotation.y = _turned
	_rear.rotation.z = _turned * 2.0
	_main.visible = not c.wreck; _rear.visible = not c.wreck

# ---------- mesh ----------
const WHITE := Color(1, 1, 1, 1)
const TRIM := Color(0.75, 0.75, 0.73, 0)
const GLASS := Color(0.012, 0.02, 0.026, 0)
const DARK := Color(0.018, 0.019, 0.021, 0)
const METAL := Color(0.3, 0.31, 0.32, 0)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3, col: Color, rough: float, lamp := 0.0) -> void:
	# Front faces are clockwise.
	var pts := [a, c, b] if (b - a).cross(c - a).dot(out) > 0.0 else [a, b, c]
	if (b - a).cross(c - a).length_squared() < 1e-12: return
	for p: Vector3 in pts:
		st.set_color(col); st.set_uv(Vector2(rough, 1.0 if col == GLASS else 0.0)); st.set_uv2(Vector2(lamp, 0)); st.add_vertex(p)
## A body through rings along x: [x, height of the middle, up, down, half width]. look: (x, y, z, angle from the top) -> colour.
static func _loft(st: SurfaceTool, rings: Array, seg: int, look: Callable, rough := 0.3) -> void:
	st.set_smooth_group(0)
	var at := func(r: Array, k: int) -> Vector3:
		var a := TAU * k / seg
		var c := cos(a)
		var s := sin(a)
		return Vector3(r[0], r[1] + signf(c) * pow(absf(c), 0.85) * (r[2] if c > 0.0 else r[3]), signf(s) * pow(absf(s), 0.85) * r[4])
	for i in rings.size() - 1: for k in seg:
		var q: Array[Vector3] = [at.call(rings[i], k), at.call(rings[i], k + 1), at.call(rings[i + 1], k), at.call(rings[i + 1], k + 1)]
		var mid := (q[0] + q[1] + q[2] + q[3]) / 4.0
		var out := mid - Vector3(mid.x, (rings[i][1] + rings[i + 1][1]) / 2.0, 0)
		var col: Color = look.call(mid.x, mid.y - (rings[i][1] + rings[i + 1][1]) / 2.0, k + 0.5)
		var r := 0.06 if col == GLASS else rough
		_tri(st, q[0], q[1], q[2], out, col, r); _tri(st, q[1], q[3], q[2], out, col, r)
	for e: Array in [[rings[0], Vector3(signf(rings[0][0] - rings[1][0]), 0, 0)], [rings[-1], Vector3(signf(rings[-1][0] - rings[-2][0]), 0, 0)]]:
		for k in seg: _tri(st, Vector3(e[0][0], e[0][1], 0), at.call(e[0], k), at.call(e[0], k + 1), e[1], look.call(e[0][0], 0.0, k + 0.5), rough)
## A six-sided block from its bottom and top outlines (four points each, same order).
static func _block(st: SurfaceTool, low: Array, top: Array, col: Color, rough := 0.4, lamp := 0.0) -> void:
	st.set_smooth_group(-1)
	var mid := Vector3.ZERO
	for p: Vector3 in low + top: mid += p / 8.0
	var faces := [low, top]
	for k in 4: faces.append([low[k], low[(k + 1) % 4], top[(k + 1) % 4], top[k]])
	for f: Array in faces:
		var out: Vector3 = (f[0] + f[1] + f[2] + f[3]) / 4.0 - mid
		_tri(st, f[0], f[1], f[2], out, col, rough, lamp); _tri(st, f[0], f[2], f[3], out, col, rough, lamp)
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, rough := 0.4, lamp := 0.0) -> void:
	var s := size / 2.0
	var ring := [Vector3(s.x, 0, s.z), Vector3(s.x, 0, -s.z), Vector3(-s.x, 0, -s.z), Vector3(-s.x, 0, s.z)]
	_block(st, ring.map(func(q: Vector3) -> Vector3: return at + q - Vector3(0, s.y, 0)), ring.map(func(q: Vector3) -> Vector3: return at + q + Vector3(0, s.y, 0)), col, rough, lamp)
static func _tube(st: SurfaceTool, pts: Array, r: float, col: Color, rough := 0.35) -> void:
	st.set_smooth_group(0)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := d.cross(u)
		for k in 8:
			var e := (u * cos(k * TAU / 8) + w * sin(k * TAU / 8)) * r
			var f := (u * cos((k + 1) * TAU / 8) + w * sin((k + 1) * TAU / 8)) * r
			_tri(st, a + e, a + f, b + e, e + f, col, rough); _tri(st, a + f, b + f, b + e, e + f, col, rough)
			_tri(st, a, a + e, a + f, -d, col, rough); _tri(st, b, b + e, b + f, d, col, rough)
static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st
static func _done(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	return st.commit()

static func _build() -> void:
	var st := _start()
	const SEG := 24
	_loft(st, [[3.32, 0.98, 0.04, 0.04, 0.05], [3.22, 0.99, 0.22, 0.18, 0.28], [3.02, 1.02, 0.4, 0.3, 0.48], [2.7, 1.08, 0.6, 0.42, 0.66], [2.3, 1.17, 0.79, 0.52, 0.82], [1.85, 1.25, 0.93, 0.6, 0.93], [1.4, 1.3, 1.0, 0.65, 1.0],
		[1.28, 1.31, 1.01, 0.66, 1.01], [0.45, 1.34, 1.02, 0.69, 1.03], [0.33, 1.34, 1.02, 0.69, 1.03], [-0.45, 1.37, 0.99, 0.69, 0.99], [-0.6, 1.38, 0.97, 0.68, 0.97], [-1.1, 1.47, 0.84, 0.6, 0.8], [-1.6, 1.6, 0.64, 0.47, 0.55], [-2.1, 1.74, 0.42, 0.34, 0.34],
		[-2.6, 1.83, 0.28, 0.25, 0.23], [-3.6, 1.92, 0.22, 0.2, 0.18], [-4.9, 2.03, 0.15, 0.14, 0.12], [-5.12, 2.05, 0.05, 0.05, 0.04]], SEG,
		func(x: float, y: float, k: float) -> Color:
			var a := absf(k - SEG / 2.0) / (SEG / 2.0)        # 1 at the top, 0 underneath
			if x > 1.4: return GLASS if a > 0.42 and not (a > 0.92 and x < 1.85) else (TRIM if a > 0.33 else WHITE)
			# Doors: windows between the posts.
			if x > -0.45 and not (x > 1.28 or x > 0.33 and x < 0.45) and a > 0.5 and a < 0.75: return GLASS
			if x < -4.9: return DARK
			return TRIM if a > 0.33 and a < 0.42 else WHITE)
	# Engine and gearbox on the roof, intake, exhaust, mast.
	_loft(st, [[1.75, 2.3, 0.02, 0.05, 0.1], [1.45, 2.36, 0.2, 0.2, 0.36], [0.9, 2.42, 0.34, 0.3, 0.48], [-0.4, 2.4, 0.33, 0.4, 0.46], [-1.3, 2.2, 0.27, 0.4, 0.34], [-1.75, 2.08, 0.12, 0.2, 0.18]], 16, func(x: float, _y: float, _k: float) -> Color: return DARK if x > 1.45 else WHITE)
	_tube(st, [Vector3(-1.2, 2.3, 0.18), Vector3(-1.85, 2.42, 0.3)], 0.11, METAL)
	_tube(st, [Vector3(0.7, 2.6, 0), Vector3(0.7, 3.12, 0)], 0.085, METAL)
	# Fin, stabiliser, tail skid.
	_block(st, [Vector3(-4.35, 2.1, 0.05), Vector3(-4.35, 2.1, -0.05), Vector3(-5.05, 2.1, -0.03), Vector3(-5.05, 2.1, 0.03)], [Vector3(-5.05, 3.12, 0.035), Vector3(-5.05, 3.12, -0.035), Vector3(-5.5, 3.12, -0.02), Vector3(-5.5, 3.12, 0.02)], WHITE)
	_block(st, [Vector3(-4.5, 2.0, 0.04), Vector3(-4.5, 2.0, -0.04), Vector3(-5.0, 2.0, -0.03), Vector3(-5.0, 2.0, 0.03)], [Vector3(-4.95, 1.4, 0.03), Vector3(-4.95, 1.4, -0.03), Vector3(-5.25, 1.4, -0.02), Vector3(-5.25, 1.4, 0.02)], WHITE)
	_box(st, Vector3(-3.75, 1.98, 0), Vector3(0.5, 0.05, 2.1), WHITE)
	for s: float in [-1.0, 1.0]: _block(st, [Vector3(-3.45, 1.8, s * 1.06), Vector3(-3.45, 1.8, s * 1.02), Vector3(-4.1, 1.8, s * 1.02), Vector3(-4.1, 1.8, s * 1.06)], [Vector3(-3.7, 2.35, s * 1.06), Vector3(-3.7, 2.35, s * 1.02), Vector3(-4.2, 2.35, s * 1.02), Vector3(-4.2, 2.35, s * 1.06)], TRIM)
	# Skids.
	for s: float in [-1.0, 1.0]:
		_tube(st, [Vector3(-1.25, 0.06, s * 1.08), Vector3(2.1, 0.06, s * 1.08), Vector3(2.45, 0.16, s * 1.08), Vector3(2.62, 0.36, s * 1.08)], 0.06, DARK)
		for x: float in [-0.55, 1.45]: _tube(st, [Vector3(x, 0.06, s * 1.08), Vector3(x, 0.42, s * 0.92), Vector3(x, 0.72, s * 0.4)], 0.045, DARK)
		_box(st, Vector3(0.45, 0.36, s * 1.02), Vector3(1.5, 0.04, 0.2), DARK, 0.8)
	# Lamps: a beacon on fin and belly, the landing light under the nose.
	_box(st, Vector3(-5.28, 3.17, 0), Vector3(0.12, 0.1, 0.1), Color(0.25, 0.01, 0.01, 0), 0.3, 1.0)
	_box(st, Vector3(-0.2, 0.64, 0), Vector3(0.16, 0.12, 0.16), Color(0.25, 0.01, 0.01, 0), 0.3, 1.0)
	_box(st, LAMP, Vector3(0.22, 0.2, 0.26), Color(0.6, 0.6, 0.58, 0), 0.2, 2.0)
	_hull = _done(st)
	st = _start()
	_box(st, Vector3.ZERO, Vector3(0.5, 0.12, 0.5), METAL)
	for i in 3:
		var b := Basis(Vector3.UP, i * TAU / 3)
		for q: Array in [[0.2, RADIUS - 0.45, DARK], [RADIUS - 0.45, RADIUS, Color(0.7, 0.42, 0.02, 0)]]:
			var ring := func(y: float) -> Array: return [Vector3(q[0], y, 0.14), Vector3(q[0], y, -0.14), Vector3(q[1], y + 0.02, -0.13), Vector3(q[1], y + 0.02, 0.13)].map(func(v: Vector3) -> Vector3: return b * v)
			_block(st, ring.call(-0.015), ring.call(0.02), q[2], 0.6)
	_blades = _done(st)
	st = _start()
	_box(st, Vector3.ZERO, Vector3(0.16, 0.16, 0.14), METAL)
	_box(st, Vector3.ZERO, Vector3(1.6, 0.12, 0.03), DARK, 0.6)
	_box(st, Vector3.ZERO, Vector3(0.12, 1.6, 0.03), DARK, 0.6)
	_tail = _done(st)
	st = _start()
	for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]: st.set_normal(Vector3.UP); st.set_uv(v * 0.5 + Vector2(0.5, 0.5)); st.add_vertex(Vector3(v.x, 0, v.y) * RADIUS)
	_disc = st.commit()
