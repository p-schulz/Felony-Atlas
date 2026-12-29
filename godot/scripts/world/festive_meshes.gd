class_name FestiveMeshes
## The meshes of Festive, made when they are first needed. x along or to the side, y up, z toward who
## looks at it. COLOR: linear, a: swings in the wind. UV.x: how much it shines (-1: takes the colour of
## a bauble from the dice of the instance), UV.y: when it twinkles.

const FIR := Festive.FIR
const RED := Festive.RED
const GOLD := Festive.GOLD
const WARM := Festive.WARM

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _r := RandomNumberGenerator.new()
var _rough := false

## rough: for the distance, with a few wide twigs for many slim ones and without what is smaller than a pixel.
static func one(k: String, rough := false) -> ArrayMesh:
	var b := FestiveMeshes.new()
	b._rough = rough
	b._r.seed = hash(k)
	b.call("_" + k)
	return b._done()
func _done() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p; a[Mesh.ARRAY_NORMAL] = _n; a[Mesh.ARRAY_COLOR] = _c; a[Mesh.ARRAY_TEX_UV] = _u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# ---------- parts ----------
func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, shine := 0.0, n := Vector3.ZERO) -> void:
	if n == Vector3.ZERO: n = (c - a).cross(b - a).normalized()
	var t := _r.randf()
	for v: Vector3 in [a, b, c]: _p.append(v); _n.append(n); _c.append(col); _u.append(Vector2(shine, t))
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, shine := 0.0, n := Vector3.ZERO) -> void:
	_tri(a, b, c, col, shine, n); _tri(a, c, d, col, shine, n)
func _box(at: Vector3, s: Vector3, col: Color, shine := 0.0) -> void:
	for ax in 3:
		for e: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = e
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = s[(ax + 1) % 3] * 0.5
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = s[(ax + 2) % 3] * 0.5
			var o := at + n * s[ax] * 0.5
			_quad(o - u - v, o + u - v, o + u + v, o - u + v, col, shine, n)
func _ball_at(at: Vector3, r: float, col: Color, shine := 0.0, k := 6) -> void:
	if _rough: k = 6 if k > 8 else 4
	for i in k:
		for j in range(-k / 2, k / 2):
			var q: Array[Vector3] = []
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var a := e.x * TAU / k
				var b := e.y * PI / k
				q.append(Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)))
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var ph := _r.randf() if shine > 0.0 else 0.0
				for v: int in t: _p.append(at + q[v] * r); _n.append(q[v]); _c.append(col); _u.append(Vector2(shine, ph))
## A light: eight faces are round enough.
func _bulb(at: Vector3, r: float, col: Color) -> void:
	if _rough and r < 0.035: return
	var t := _r.randf()
	for sx: float in [-1.0, 1.0]: for sy: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]:
		for v: Vector3 in [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)]: _p.append(at + v * r); _n.append(v); _c.append(col); _u.append(Vector2(1.0, t))
func _tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, k := 5) -> void:
	if _rough: k = clampi(k / 2, 3, 5)
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := d.cross(u)
	for i in k:
		var p := u * cos(i * TAU / k) + v * sin(i * TAU / k)
		var q := u * cos((i + 1) * TAU / k) + v * sin((i + 1) * TAU / k)
		_quad(a + p * r0, a + q * r0, b + q * r1, b + p * r1, col, 0.0, ((p + q) * 0.5).normalized())
## A twig: a slim leaf with needles to both sides, d long.
func _twig(at: Vector3, d: Vector3, wide: float, col: Color) -> void:
	var s := d.cross(Vector3(_r.randf() - 0.5, _r.randf() - 0.5, _r.randf() - 0.5)).normalized() * wide
	var n := s.cross(d).normalized()
	if n.y < 0.0: n = -n
	var tone := col * _r.randf_range(0.6, 1.5)
	tone.a = 0.0
	_tri(at - s * 0.4, at + d * 0.55 + s, at + d, tone, 0.0, (n + d.normalized() * 0.5).normalized())
	_tri(at + s * 0.4, at + d, at + d * 0.55 - s, tone, 0.0, (n + d.normalized() * 0.5).normalized())
## Fir round the line from a to b.
func _green(a: Vector3, b: Vector3, r: float, many: int) -> void:
	var d := (b - a).normalized()
	var wide := 0.2
	if not _rough or many > 10: _tube(a, b, r * 0.35, r * 0.35, FIR * 0.5, 4)
	if _rough: wide = 0.55; many = maxi(2, many / 5)
	for i in many:
		var t := (i + _r.randf()) / many
		var w := Vector3(_r.randf() - 0.5, _r.randf() - 0.5, _r.randf() - 0.5)
		w = (w - d * w.dot(d)).normalized()
		_twig(a.lerp(b, t) + w * r * 0.2, (w * 0.9 + d * _r.randf_range(0.2, 0.8)) * r, r * wide, FIR)
## A ribbon through points, across: the way it is wide.
func _ribbon(pts: Array[Vector3], across: Vector3, col: Color, swing := 0.0) -> void:
	var c := Color(col, swing)
	for i in pts.size() - 1: _quad(pts[i] - across, pts[i] + across, pts[i + 1] + across, pts[i + 1] - across, c)

# ---------- things ----------
func _fir() -> void:
	_green(Vector3.ZERO, Vector3.RIGHT, 0.17, 46)
	for i in 5:
		var a := i * 2.4
		_bulb(Vector3(0.1 + i * 0.2, cos(a) * 0.12, sin(a) * 0.12), 0.026, WARM)
	_ball_at(Vector3(0.5, -0.13, 0.03), 0.045, RED, 0.0, 4)
func _bulbs() -> void:
	_tube(Vector3.ZERO, Vector3.RIGHT, 0.008, 0.008, Color(0.01, 0.012, 0.01), 3)
	for i in 3: _bulb(Vector3(0.17 + i / 3.0, -0.06, 0), 0.04, Festive.BULBS[(i * 2 + 1) % 5])
func _bow() -> void:
	var w := Vector3(0, 0, 0.035)
	for s: float in [-1.0, 1.0]:
		var loop: Array[Vector3] = []
		for i in 9:
			var a := i * TAU / 8.0
			loop.append(Vector3(s * (0.1 - 0.1 * cos(a)), 0.03 * s * 0.0 + 0.055 * sin(a) + 0.05 * (0.1 - 0.1 * cos(a)) / 0.2, 0.03))
		_ribbon(loop, w, RED)
		_ribbon([Vector3(0, 0, 0.03), Vector3(s * 0.05, -0.14, 0.05), Vector3(s * 0.11, -0.3, 0.03)] as Array[Vector3], Vector3(0.032, 0.012 * s, 0), RED * 0.85, 0.3)
		# Flat too, so that it can be seen from the front.
		_quad(Vector3(0, 0.02, 0.05), Vector3(s * 0.19, 0.1, 0.045), Vector3(s * 0.21, 0.0, 0.045), Vector3(0, -0.02, 0.05), RED * 1.15, 0.0, Vector3(0, 0.3, 0.95))
	_ball_at(Vector3(0, 0, 0.05), 0.036, RED * 1.2, 0.0, 6)
func _star() -> void: _shape(10, func(i: int) -> float: return 1.0 if i % 2 == 0 else 0.42, WARM)
## An outline of light on a frame, with a smaller one inside.
func _shape(n: int, far: Callable, col: Color) -> void:
	for k: float in ([1.0] if _rough else [1.0, 0.55]):
		for i in n:
			var a := PI / 2 + i * TAU / n
			var b := PI / 2 + (i + 1) * TAU / n
			var p := Vector3(cos(a), sin(a), 0) * float(far.call(i)) * k
			var q := Vector3(cos(b), sin(b), 0) * float(far.call(i + 1)) * k
			_line(p, q, 0.035 * k, col)
	for i in n / 2: _line(Vector3.ZERO, Vector3(cos(PI / 2 + i * 2 * TAU / n), sin(PI / 2 + i * 2 * TAU / n), 0) * 0.55, 0.018, col)
func _line(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := (b - a).normalized()
	var s := d.cross(Vector3.BACK) * r
	if _rough: _quad(a - s, a + s, b + s, b - s, col, 1.0, Vector3.BACK); _quad(a + s, a - s, b - s, b + s, col, 1.0, Vector3.FORWARD); return
	var z := Vector3(0, 0, r)
	_quad(a - s, a + z, b + z, b - s, col, 1.0, Vector3.BACK); _quad(a + z, a + s, b + s, b + z, col, 1.0, Vector3.BACK)
	_quad(a - s, a - z, b - z, b - s, col, 1.0, Vector3.FORWARD); _quad(a - z, a + s, b + s, b - z, col, 1.0, Vector3.FORWARD)
func _flake() -> void:
	var c := Festive.WHITE
	for i in 6:
		var a := i * TAU / 6.0 + PI / 2
		var d := Vector3(cos(a), sin(a), 0)
		_line(Vector3.ZERO, d, 0.032, c)
		for q: Vector2 in [Vector2(0.38, 0.26), Vector2(0.62, 0.24), Vector2(0.82, 0.14)]:
			for s: float in [-1.0, 1.0]: _line(d * q.x, d * q.x + Vector3(cos(a + s * 0.9), sin(a + s * 0.9), 0) * q.y, 0.024, c)
func _ball() -> void:
	_ball_at(Vector3.ZERO, 0.1, Color(1, 1, 1, 0.0), -1.0, 8)
	_tube(Vector3(0, 0.09, 0), Vector3(0, 0.13, 0), 0.025, 0.02, GOLD, 5)
	_tube(Vector3(0, 0.13, 0), Vector3(0, 0.34, 0), 0.006, 0.006, GOLD * 0.4, 3)
func _cord() -> void: _tube(Vector3.ZERO, Vector3(0, -1, 0), 0.008, 0.008, Color(0.02, 0.02, 0.02), 3)
func _drops() -> void:
	for i in 7:
		var x := -0.5 + (i + 0.5) / 7.0
		var l: float = [0.5, 0.75, 0.35, 0.65, 0.8, 0.42, 0.6][i]
		_tube(Vector3(x, 0, 0), Vector3(x, -l, 0), 0.004, 0.004, Color(0.02, 0.02, 0.02), 3)
		var y := 0.06
		while y < l: _bulb(Vector3(x, -y, 0), 0.019, WARM); y += 0.115
func _wreath() -> void:
	for i in 12:
		var a := i * TAU / 12.0
		var b := (i + 1) * TAU / 12.0
		_green(Vector3(cos(a), sin(a), 0) * 0.42, Vector3(cos(b), sin(b), 0) * 0.42, 0.15, 16)
		if i % 2: _bulb(Vector3(cos(a) * 0.42, sin(a) * 0.42, 0.13), 0.028, WARM)
		else: _ball_at(Vector3(cos(a) * 0.44, sin(a) * 0.44, 0.12), 0.042, RED if i % 4 else GOLD, 0.0, 5)
func _cone(low: float, high: float, r: float, layers: int, twigs: int, long: float, wide: float) -> void:
	for j in layers:
		var t := float(j) / layers
		var y := lerpf(low, high, t)
		var q := r * (1.0 - t) + 0.02 * r
		var n := maxi(5, int(twigs * (1.0 - 0.8 * t)))
		if _rough: n = maxi(3, n / 3)
		for i in n:
			var a := (i + _r.randf()) * TAU / n
			var d := Vector3(cos(a), -0.35, sin(a)).normalized()
			_twig(Vector3(cos(a) * q * 0.45, y + 0.12 * q, sin(a) * q * 0.45), d * maxf(long * 0.5, q * 0.62) * _r.randf_range(0.8, 1.15), wide * (0.5 + 0.5 * (1.0 - t)) * (2.2 if _rough else 1.0), FIR)
		# What one would see through the gaps.
		for i in 7:
			var a := i * TAU / 7.0
			var b := (i + 1) * TAU / 7.0
			var top := lerpf(low, high, minf(1.0, t + 1.6 / layers))
			_tri(Vector3(cos(a) * q * 0.72, y - 0.1 * q, sin(a) * q * 0.72), Vector3(cos(b) * q * 0.72, y - 0.1 * q, sin(b) * q * 0.72), Vector3(0, top, 0), FIR * 0.55, 0.0, Vector3(cos((a + b) / 2), 0.5, sin((a + b) / 2)).normalized())
func _pot() -> void:
	_tube(Vector3.ZERO, Vector3(0, 0.3, 0), 0.15, 0.2, RED * 0.8, 10)
	_tube(Vector3(0, 0.27, 0), Vector3(0, 0.33, 0), 0.215, 0.215, GOLD * 0.7, 10)
	_cone(0.38, 1.4, 0.36, 7, 15, 0.16, 0.06)
	for i in 14:
		var t := (i + 0.5) / 14.0
		var a := i * 2.4
		_bulb(Vector3(cos(a) * 0.35 * (1.0 - 0.9 * t), 0.42 + t * 0.9, sin(a) * 0.35 * (1.0 - 0.9 * t)), 0.022, WARM)
	_bulb(Vector3(0, 1.45, 0), 0.055, WARM)
func _wrap() -> void:
	const HIGH := 2.5
	const R := 0.13
	var n := 34
	for i in n:
		var a := i * TAU * 4.0 / n
		var b := (i + 1) * TAU * 4.0 / n
		_green(Vector3(cos(a) * R, HIGH * i / n, sin(a) * R), Vector3(cos(b) * R, HIGH * (i + 1) / n, sin(b) * R), 0.085, 8)
		if i % 2: _bulb(Vector3(cos(a) * (R + 0.08), HIGH * i / n, sin(a) * (R + 0.08)), 0.022, WARM)
		# The ribbon runs between.
		var u := Vector3(cos(a + PI), 0, sin(a + PI))
		var v := Vector3(cos(b + PI), 0, sin(b + PI))
		var y := Vector3(0, HIGH * i / n, 0)
		var z := Vector3(0, HIGH * (i + 1) / n, 0)
		_quad(u * 0.115 + y, u * 0.115 + y + Vector3(0, 0.11, 0), v * 0.115 + z + Vector3(0, 0.11, 0), v * 0.115 + z, RED, 0.0, ((u + v) * 0.5).normalized())
func _arm() -> void:
	_tube(Vector3.ZERO, Vector3(1.05, 0, 0), 0.018, 0.014, Color(0.05, 0.05, 0.055), 4)
	_tube(Vector3(0.88, 0, 0), Vector3(0.88, -0.12, 0), 0.008, 0.008, Color(0.05, 0.05, 0.055), 3)
func _rim() -> void:
	for i in 16:
		var p: Array[Vector3] = []
		for e: int in [i, i + 1]:
			# Straight from rib to rib, eight of them.
			var a := floorf(e / 2.0) * TAU / 8.0
			var b := a + TAU / 8.0
			p.append((Vector3(cos(a), 0, sin(a)).lerp(Vector3(cos(b), 0, sin(b)), 0.5 * (e % 2))) * 1.46 - Vector3(0, 0.05 * (e % 2), 0))
		_green(p[0], p[1], 0.085, 16)
		_bulb(p[0] - Vector3(0, 0.09, 0), 0.03, WARM); _bulb((p[0] + p[1]) * 0.5 - Vector3(0, 0.11, 0), 0.026, WARM)
func _candle() -> void:
	for i in 14: _twig(Vector3(0, 0.02, 0), Vector3(cos(i * TAU / 14.0), 0.25, sin(i * TAU / 14.0)) * 0.13, 0.028, FIR)
	_tube(Vector3.ZERO, Vector3(0, 0.13, 0), 0.035, 0.035, RED * 1.1, 8)
	_tube(Vector3(0, 0.13, 0), Vector3(0, 0.131, 0), 0.035, 0.0, RED * 1.3, 8)
	_bulb(Vector3(0, 0.16, 0), 0.018, WARM)
	for i in 3: _ball_at(Vector3(cos(i * 2.1) * 0.075, 0.04, sin(i * 2.1) * 0.075), 0.02, GOLD, 0.0, 4)
func _sprig() -> void:
	for i in 12: _twig(Vector3(0, 0.0, 0), Vector3((_r.randf() - 0.5) * 0.7, -0.5 - 0.3 * _r.randf(), 0.35 * _r.randf()).normalized() * 0.3, 0.05, FIR)
	_bow()
func _gift() -> void:
	_box(Vector3(0, 0.15, 0), Vector3(0.42, 0.3, 0.34), Color(1, 1, 1, 0.0), -1.0)
	_box(Vector3(0, 0.153, 0), Vector3(0.07, 0.31, 0.35), GOLD); _box(Vector3(0, 0.153, 0), Vector3(0.43, 0.31, 0.06), GOLD)
	for s: float in [-1.0, 1.0]: _quad(Vector3(0, 0.31, 0), Vector3(s * 0.12, 0.4, 0.05), Vector3(s * 0.15, 0.35, 0), Vector3(s * 0.12, 0.33, -0.05), GOLD * 1.1)
func _band() -> void:
	for i in 10:
		var a := Vector3(cos(i * TAU / 10.0), 0, sin(i * TAU / 10.0)) * 0.21
		var b := Vector3(cos((i + 1) * TAU / 10.0), 0, sin((i + 1) * TAU / 10.0)) * 0.21
		_quad(a, a + Vector3(0, 0.14, 0), b + Vector3(0, 0.14, 0), b, RED, 0.0, (a + b).normalized())
func _snowman() -> void:
	var snow := Color(0.72, 0.77, 0.84)
	_ball_at(Vector3(0, 0.36, 0), 0.42, snow, 0.0, 12); _ball_at(Vector3(0, 0.93, 0), 0.3, snow, 0.0, 12); _ball_at(Vector3(0, 1.34, 0), 0.2, snow, 0.0, 12)
	var coal := Color(0.012, 0.012, 0.014)
	for s: float in [-1.0, 1.0]:
		_ball_at(Vector3(s * 0.075, 1.39, 0.18), 0.022, coal, 0.0, 4)
		_tube(Vector3(s * 0.25, 1.0, 0), Vector3(s * 0.62, 1.22, 0.06), 0.018, 0.01, Color(0.06, 0.035, 0.02), 4)
		_tube(Vector3(s * 0.52, 1.16, 0.045), Vector3(s * 0.6, 1.32, 0.08), 0.01, 0.006, Color(0.06, 0.035, 0.02), 3)
	for i in 3: _ball_at(Vector3(0, 0.82 + i * 0.11, 0.3 - 0.015 * absi(i - 1)), 0.022, coal, 0.0, 4)
	for i in 5: _ball_at(Vector3((i - 2) * 0.035, 1.27 + 0.008 * absi(i - 2) ** 2, 0.185), 0.012, coal, 0.0, 4)
	_tube(Vector3(0, 1.34, 0.18), Vector3(0, 1.32, 0.42), 0.03, 0.002, Color(0.75, 0.19, 0.02), 6)
	_tube(Vector3(0, 1.5, 0), Vector3(0, 1.52, 0), 0.25, 0.25, coal, 12); _tube(Vector3(0, 1.52, 0), Vector3(0, 1.525, 0), 0.25, 0.0, coal, 12)
	_tube(Vector3(0, 1.52, 0), Vector3(0, 1.8, 0), 0.16, 0.155, coal, 12); _tube(Vector3(0, 1.8, 0), Vector3(0, 1.805, 0), 0.155, 0.0, coal, 12)
	_tube(Vector3(0, 1.53, 0), Vector3(0, 1.59, 0), 0.165, 0.165, RED, 12)
	_tube(Vector3(0, 1.13, 0), Vector3(0, 1.21, 0), 0.21, 0.19, RED, 10)
	_ribbon([Vector3(0.1, 1.16, 0.18), Vector3(0.13, 1.0, 0.29), Vector3(0.15, 0.8, 0.32)] as Array[Vector3], Vector3(0.045, 0, 0), RED)
func _tree() -> void:
	_tube(Vector3(0, -0.1, 0), Vector3(0, 1.6, 0), 0.24, 0.2, Color(0.07, 0.042, 0.025), 8)
	# A wooden box round its foot, with a ribbon.
	_box(Vector3(0, 0.28, 0), Vector3(1.5, 0.66, 1.5), Color(0.13, 0.07, 0.035)); _box(Vector3(0, 0.4, 0), Vector3(1.53, 0.14, 1.53), RED)
	_cone(1.2, 10.3, 3.3, 17, 60, 0.6, 0.17)
	_tube(Vector3(0, 10.0, 0), Vector3(0, 10.6, 0), 0.05, 0.03, FIR, 5)

# ---------- the other festivals ----------
const STRAW := Color(0.55, 0.34, 0.09)
const WOOD := Color(0.13, 0.07, 0.035)
const PUMPKIN := Color(0.72, 0.17, 0.012)
const DARK := Color(0.012, 0.012, 0.014)
const PALE := Color(0.72, 0.7, 0.64)
const LEAF := Color(0.05, 0.16, 0.03)
const AUTUMN: Array[Color] = [Color(0.55, 0.06, 0.01), Color(0.7, 0.22, 0.015), Color(0.75, 0.42, 0.04), Color(0.28, 0.1, 0.02), Color(0.4, 0.3, 0.04)]
const PASTEL: Array[Color] = [Color(0.85, 0.3, 0.42), Color(0.9, 0.68, 0.12), Color(0.22, 0.5, 0.85), Color(0.35, 0.68, 0.2), Color(0.55, 0.3, 0.75), Color(0.9, 0.42, 0.14)]
const PETALS: Array[Color] = [Color(0.85, 0.83, 0.78), Color(0.85, 0.5, 0.03), Color(0.75, 0.1, 0.25), Color(0.08, 0.14, 0.6)]

## Something round, with its own size on each axis. bands: colours from the bottom to the top.
func _egg_at(at: Vector3, r: Vector3, bands: Array, k := 12, shine := 0.0) -> void:
	var m := maxi(bands.size(), 6)
	for j in m:
		var col: Color = bands[j * bands.size() / m]
		for i in k:
			var q: Array[Vector3] = []
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var a := e.x * TAU / k
				var b := (e.y / m - 0.5) * PI
				q.append(Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)))
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				for v: int in t: _p.append(at + q[v] * r); _n.append((q[v] / r).normalized()); _c.append(col); _u.append(Vector2(shine, 0.0))
func _disc(at: Vector3, r: float, col: Color, up := Vector3.UP, k := 12, shine := 0.0) -> void:
	var u := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	var v := up.cross(u)
	for i in k: _tri(at, at + (u * cos(i * TAU / k) + v * sin(i * TAU / k)) * r, at + (u * cos((i + 1) * TAU / k) + v * sin((i + 1) * TAU / k)) * r, col, shine, up)
## Ribs round a stalk, and if it has one, a face that glows.
func _pumpkin(at: Vector3, r: float, face := true, k := 9) -> void:
	for i in k:
		var a := i * TAU / k
		var b := Basis(Vector3.UP, a)
		for j in 6:
			for s in 4:
				var q: Array[Vector3] = []
				for e: Vector2 in [Vector2(s, j), Vector2(s + 1, j), Vector2(s + 1, j + 1), Vector2(s, j + 1)]:
					var w := (e.x / 4.0 - 0.5) * TAU / k
					var h := (e.y / 6.0 - 0.5) * PI
					var out := (1.0 - 0.13 * pow(absf(e.x / 2.0 - 1.0), 2.5)) * cos(h)
					q.append(b * Vector3(cos(w) * out, 0.78 * sin(h) * (1.0 - 0.14 * smoothstep(0.7, 1.5, h)), sin(w) * out))
				for t: Array in [[0, 1, 2], [0, 2, 3]]: for v: int in t: _p.append(at + q[v] * r); _n.append(q[v].normalized()); _c.append(PUMPKIN * (0.75 + 0.25 * sin(v + s))); _u.append(Vector2.ZERO)
	_tube(at + Vector3(0, 0.6, 0) * r, at + Vector3(0.1, 0.98, 0.04) * r, 0.12 * r, 0.07 * r, LEAF * 1.2, 6)
	if not face: return
	var on := func(x: float, y: float) -> Vector3: return at + Vector3(x, y, 0.05 + 1.0 * sqrt(maxf(0.0, 1.0 - x * x - y * y * 1.5))) * r
	var hot := Color(1.0, 0.5, 0.08)
	for s: float in [-1.0, 1.0]: _tri(on.call(s * 0.16, 0.12), on.call(s * 0.5, 0.16), on.call(s * 0.36, 0.42), hot, 1.0, Vector3.BACK)
	_tri(on.call(-0.07, -0.04), on.call(0.07, -0.04), on.call(0, 0.1), hot, 1.0, Vector3.BACK)
	for i in 6:
		var x := -0.54 + i * 0.18
		var y := -0.34 + 0.55 * x * x
		var z := -0.34 + 0.55 * (x + 0.18) * (x + 0.18)
		_quad(on.call(x, y + 0.1), on.call(x + 0.18, z + 0.1), on.call(x + 0.18, z - (0.12 if i % 2 else 0.02)), on.call(x, y - (0.02 if i % 2 else 0.12)), hot, 1.0, Vector3.BACK)
func _flower(at: Vector3, r: float, col: Color, up := Vector3.UP) -> void:
	_disc(at, r, col, up, 5); _disc(at + up * r * 0.25, r * 0.36, Color(0.75, 0.5, 0.05), up, 5)
## Flat, both sides, from an outline.
func _flat(pts: PackedVector2Array, col: Color, thick := 0.0, edge := Color.BLACK, shine := 0.0) -> void:
	for i in range(0, pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		for s: float in ([1.0, -1.0] if thick > 0.0 else [1.0]):
			var z := Vector3(0, 0, thick * 0.5 * s)
			_tri(z, Vector3(a.x, a.y, 0) + z, Vector3(b.x, b.y, 0) + z, col, shine, Vector3(0, 0, s))
		if thick > 0.0: _quad(Vector3(a.x, a.y, thick * 0.5), Vector3(b.x, b.y, thick * 0.5), Vector3(b.x, b.y, -thick * 0.5), Vector3(a.x, a.y, -thick * 0.5), edge)

# strands, a metre along x
func _flags() -> void:
	_tube(Vector3.ZERO, Vector3.RIGHT, 0.007, 0.007, DARK, 3)
	for i in 3:
		var x := (i + 0.5) / 3.0
		_tri(Vector3(x - 0.13, 0, 0), Vector3(x + 0.13, 0, 0), Vector3(x, -0.34, 0), Color(1, 1, 1, 0.6) if i != 1 else Color(0.85, 0.85, 0.85, 0.6), 0.0, Vector3.BACK)
func _paper() -> void:
	for s in 2:
		var pts: Array[Vector3] = []
		for i in 17: pts.append(Vector3(i / 16.0, cos(i * TAU / 8.0 + s * PI) * 0.1, sin(i * TAU / 8.0 + s * PI) * 0.1))
		_ribbon(pts, Vector3(0.03, 0, 0), Color.WHITE if s == 0 else Color(0.75, 0.75, 0.75), 0.4)
func _leaves() -> void:
	_tube(Vector3.ZERO, Vector3.RIGHT, 0.018, 0.018, WOOD, 4)
	for i in 34:
		var w := Vector3(_r.randf() - 0.5, _r.randf_range(-0.7, 0.3), _r.randf() - 0.5).normalized()
		var at := Vector3((i + _r.randf()) / 34.0, 0, 0)
		var s := w.cross(Vector3.RIGHT.rotated(Vector3.UP, _r.randf())).normalized() * 0.055
		_quad(at, at + w * 0.1 + s, at + w * 0.2, at + w * 0.1 - s, Color(AUTUMN[i % 5], 0.3))
func _petals() -> void:
	_green(Vector3.ZERO, Vector3.RIGHT, 0.12, 30)
	for i in 9:
		var a := _r.randf() * TAU
		var d := Vector3(0, cos(a), sin(a))
		_flower(Vector3((i + 0.5) / 9.0, 0, 0) + d * 0.095, 0.05, PETALS[i % 4], d)
# what hangs from them; one unit is their half height
func _egg() -> void: _egg_at(Vector3.ZERO, Vector3(0.72, 1.0, 0.72), [Color(1, 1, 1), Color(1, 1, 1), Color(0.45, 0.45, 0.45), Color(1, 1, 1), Color(1.6, 1.6, 1.6), Color(1, 1, 1), Color(0.45, 0.45, 0.45), Color(1, 1, 1), Color(1, 1, 1)], 12)
func _jack() -> void: _pumpkin(Vector3.ZERO, 1.0)
func _jack0() -> void: _pumpkin(Vector3.ZERO, 1.0, false)
func _bat() -> void:
	_egg_at(Vector3.ZERO, Vector3(0.16, 0.3, 0.14), [DARK], 6); _ball_at(Vector3(0, 0.34, 0.03), 0.15, DARK, 0.0, 5)
	for s: float in [-1.0, 1.0]:
		_tri(Vector3(s * 0.03, 0.44, 0), Vector3(s * 0.14, 0.44, 0), Vector3(s * 0.11, 0.64, 0), DARK, 0.0, Vector3.BACK)
		var top: Array[Vector3] = [Vector3(s * 0.1, 0.2, 0), Vector3(s * 0.5, 0.46, -0.1), Vector3(s * 0.85, 0.36, -0.12), Vector3(s * 1.2, 0.08, -0.2)]
		var low: Array[Vector3] = [Vector3(s * 0.1, -0.2, 0), Vector3(s * 0.45, 0.0, -0.08), Vector3(s * 0.8, -0.06, -0.12), Vector3(s * 1.2, 0.08, -0.2)]
		for i in 3: _quad(top[i], top[i + 1], low[i + 1], low[i], Color(DARK, 0.5)); _tri(low[i], low[i + 1], (low[i] + low[i + 1]) * 0.5 + Vector3(0, -0.16, 0), Color(DARK, 0.5))
		_bulb(Vector3(s * 0.06, 0.37, 0.16), 0.03, Color(1.0, 0.08, 0.02))
func _lantern() -> void:
	_egg_at(Vector3.ZERO, Vector3(0.9, 0.8, 0.9), [Color.WHITE, Color(0.8, 0.8, 0.8), Color.WHITE, Color(0.8, 0.8, 0.8), Color.WHITE, Color(0.8, 0.8, 0.8), Color.WHITE], 12, 0.5)
	for s: float in [-1.0, 1.0]: _tube(Vector3(0, s * 0.74, 0), Vector3(0, s * 0.86, 0), 0.3, 0.3, DARK, 8)
	_tube(Vector3(0, -0.86, 0), Vector3(0, -1.4, 0), 0.05, 0.02, Color(0.6, 0.4, 0.05), 4)
static func _heart_line(k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24: var a := i * TAU / 24.0; out.append(Vector2(pow(sin(a), 3.0), (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 16.0) * k)
	return out
func _heart() -> void:
	_flat(_heart_line(1.0), Color(0.22, 0.075, 0.02), 0.16, Color(0.16, 0.05, 0.015))
	var l := _heart_line(0.86)
	for i in l.size():
		for s: float in [-1.0, 1.0]: _ball_at(Vector3(l[i].x, l[i].y, 0.09 * s), 0.055, PALE * 1.1 if i % 2 else Color(0.8, 0.2, 0.3), 0.0, 4)
	for s: float in [-1.0, 1.0]: for i in 3: _flower(Vector3(-0.35 + i * 0.35, 0.12 - 0.15 * (i % 2), 0.1 * s), 0.13, PETALS[i + 1], Vector3(0, 0, s))
func _ring() -> void:
	for i in 14:
		var a := i * TAU / 14.0
		var b := (i + 1) * TAU / 14.0
		_green(Vector3(cos(a), sin(a), 0) * 0.85, Vector3(cos(b), sin(b), 0) * 0.85, 0.2, 14)
		for s: float in [-1.0, 1.0]: _flower(Vector3(cos(a) * 0.85, sin(a) * 0.85, 0.13 * s), 0.14, PETALS[i % 4], Vector3(0, 0, s))
func _leaf() -> void:
	var pts := PackedVector2Array()
	for q: Vector2 in [Vector2(0, -0.55), Vector2(0.3, -0.62), Vector2(0.28, -0.42), Vector2(0.85, -0.3), Vector2(0.68, -0.08), Vector2(1.0, 0.22), Vector2(0.55, 0.24), Vector2(0.52, 0.44), Vector2(0.26, 0.34), Vector2(0.32, 0.75), Vector2(0.12, 0.68), Vector2(0, 1.0)]: pts.append(q)
	for i in range(10, 0, -1): pts.append(Vector2(-pts[i].x, pts[i].y))
	_flat(pts, Color(1, 1, 1, 0.3)); _tube(Vector3(0, -0.5, 0), Vector3(0.05, -1.0, 0), 0.03, 0.02, WOOD, 4)
	for q: Vector2 in [Vector2(0, 0.85), Vector2(0.75, 0.15), Vector2(-0.75, 0.15)]: _tube(Vector3(0, -0.3, 0), Vector3(q.x, q.y, 0), 0.025, 0.008, Color(0.4, 0.4, 0.4), 4)
func _jester() -> void:
	const C: Array[Color] = [Color(0.6, 0.02, 0.05), Color(0.04, 0.16, 0.6), Color(0.75, 0.45, 0.03)]
	_tube(Vector3(0, -0.45, 0), Vector3(0, -0.2, 0), 0.52, 0.56, C[2], 14)
	for i in 3:
		var d := Vector3(sin(i * TAU / 3.0 + 0.5), 0, cos(i * TAU / 3.0 + 0.5))
		var was := d * 0.12 + Vector3(0, -0.15, 0)
		for k in 6:
			var t := (k + 1) / 6.0
			var at := d * (0.12 + 1.0 * t) + Vector3(0, -0.15 + 1.5 * t - 1.45 * t * t, 0)
			_tube(was, at, 0.44 * (1.0 - (k / 6.0) * 0.86), 0.44 * (1.0 - t * 0.86), C[i], 9); was = at
		_ball_at(was - Vector3(0, 0.08, 0), 0.12, Color(0.8, 0.5, 0.06), 0.0, 6)
func _clock() -> void:
	for s: float in [-1.0, 1.0]:
		_disc(Vector3(0, 0, 0.08 * s), 0.86, Color(0.95, 0.9, 0.75), Vector3(0, 0, s), 24, 0.6)
		for i in 12:
			var d := Vector3(sin(i * TAU / 12.0), cos(i * TAU / 12.0), 0)
			_box(d * 0.72 + Vector3(0, 0, 0.09 * s), Vector3(0.06, 0.06, 0.02), DARK)
		# A minute to.
		_box(Vector3(0, 0.22, 0.1 * s), Vector3(0.07, 0.5, 0.02), DARK)
		_quad(Vector3(-0.03, 0, 0.11 * s), Vector3(0.03, 0, 0.11 * s), Vector3(-0.05 * s, 0.68, 0.11 * s), Vector3(-0.1 * s, 0.68, 0.11 * s), Color(0.5, 0.02, 0.02), 0.0, Vector3(0, 0, s))
	for i in 24:
		var a := i * TAU / 24.0
		var b := (i + 1) * TAU / 24.0
		_quad(Vector3(cos(a), sin(a), 0.1), Vector3(cos(b), sin(b), 0.1), Vector3(cos(b), sin(b), -0.1), Vector3(cos(a), sin(a), -0.1), GOLD); 
		for s: float in [-1.0, 1.0]: _quad(Vector3(cos(a), sin(a), 0.1 * s), Vector3(cos(b), sin(b), 0.1 * s), Vector3(cos(b) * 0.86, sin(b) * 0.86, 0.1 * s), Vector3(cos(a) * 0.86, sin(a) * 0.86, 0.1 * s), GOLD, 0.0, Vector3(0, 0, s))
# on lamps, parasols, tables
func _coil() -> void:
	for i in 48:
		var a := i * TAU * 5.0 / 48.0
		var b := (i + 1) * TAU * 5.0 / 48.0
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		_quad(u * 0.125 + Vector3(0, i * 0.052, 0), u * 0.125 + Vector3(0, i * 0.052 + 0.13, 0), v * 0.125 + Vector3(0, i * 0.052 + 0.182, 0), v * 0.125 + Vector3(0, i * 0.052 + 0.052, 0), Color.WHITE, 0.0, (u + v).normalized())
func _fringe() -> void:
	for i in 24:
		var a := Vector3(cos(i * TAU / 24.0), 0, sin(i * TAU / 24.0)) * 1.45
		var b := Vector3(cos((i + 1) * TAU / 24.0), 0, sin((i + 1) * TAU / 24.0)) * 1.45
		_tri(a, b, (a + b) * 0.5 - Vector3(0, 0.26, 0), Color(1, 1, 1, 0.3) if i % 2 else Color(0.8, 0.8, 0.8, 0.3), 0.0, (a + b).normalized())
func _tealight() -> void:
	_tube(Vector3.ZERO, Vector3(0, 0.1, 0), 0.045, 0.05, Color(1, 1, 1), 8); _bulb(Vector3(0, 0.12, 0), 0.02, WARM)
func _band2() -> void:
	for i in 10:
		var a := Vector3(cos(i * TAU / 10.0), 0, sin(i * TAU / 10.0)) * 0.21
		var b := Vector3(cos((i + 1) * TAU / 10.0), 0, sin((i + 1) * TAU / 10.0)) * 0.21
		for k in 2: _quad(a + Vector3(0, k * 0.2, 0), a + Vector3(0, 0.12 + k * 0.2, 0), b + Vector3(0, 0.12 + k * 0.2, 0), b + Vector3(0, k * 0.2, 0), Color.WHITE if k else Color(0.7, 0.7, 0.7), 0.0, (a + b).normalized())
# beside doors
func _nest() -> void:
	_tube(Vector3.ZERO, Vector3(0, 0.36, 0), 0.16, 0.22, Color(0.36, 0.11, 0.04), 10); _disc(Vector3(0, 0.34, 0), 0.21, WOOD * 0.6)
	for i in 9:
		var a := i * 2.4
		var top := Vector3(cos(a) * (0.16 + 0.03 * i), 0.95 + 0.07 * (i % 5), sin(a) * (0.16 + 0.03 * i))
		_tube(Vector3(cos(a), 0, sin(a)) * 0.05 + Vector3(0, 0.33, 0), top, 0.014, 0.006, WOOD * 1.4, 4)
		for k in 4: _ball_at(top.lerp(Vector3(0, 0.5, 0), k * 0.16) + Vector3(0.02 * sin(k * 5.0), 0, 0.02), 0.022, Color(0.6, 0.62, 0.5), 0.0, 4)
		_egg_at(top - Vector3(0, 0.12, 0), Vector3(0.05, 0.07, 0.05), [PASTEL[i % 6], PASTEL[i % 6] * 1.4, PASTEL[(i + 2) % 6], PASTEL[i % 6]], 7)
func _bale(at: Vector3, s: Vector3) -> void:
	_box(at, s, STRAW)
	for i in 60:
		var f := Vector3(_r.randf_range(-0.5, 0.5), _r.randf_range(-0.4, 0.52), (0.5 if i % 2 else -0.5)) * s
		var d := Vector3(_r.randf() - 0.5, (_r.randf() - 0.5) * 0.5, 0.25 * signf(f.z)) * 0.16
		_tri(at + f, at + f + d, at + f + d * 0.5 + Vector3(0, 0.018, 0), STRAW * _r.randf_range(0.5, 1.6))
	for x: float in [-0.25, 0.25]: _box(at + Vector3(x * s.x, 0, 0), Vector3(0.02, s.y + 0.01, s.z + 0.01), Color(0.3, 0.04, 0.02))
func _hay() -> void:
	_bale(Vector3(0, 0.2, 0), Vector3(0.8, 0.4, 0.42)); _pumpkin(Vector3(-0.17, 0.55, 0), 0.19, false); _pumpkin(Vector3(0.2, 0.5, 0.05), 0.13, false)
	for i in 5: _tube(Vector3(0.32 + 0.02 * i, 0.38, -0.12), Vector3(0.3 + 0.06 * i, 1.25 + 0.05 * (i % 2), -0.16), 0.012, 0.006, STRAW * 0.8, 3); _egg_at(Vector3(0.305 + 0.045 * i, 0.95 + 0.06 * (i % 3), -0.13), Vector3(0.035, 0.12, 0.035), [Color(0.75, 0.45, 0.04)], 6)
func _jacks() -> void:
	_pumpkin(Vector3(0, 0.22, 0), 0.29); _pumpkin(Vector3(0.38, 0.14, 0.1), 0.18); _pumpkin(Vector3(0.04, 0.61, 0), 0.2)
func _barrel() -> void:
	for i in 4:
		var r: Array[float] = [0.24, 0.29, 0.30, 0.29, 0.24]
		_tube(Vector3(0, i * 0.22, 0), Vector3(0, (i + 1) * 0.22, 0), r[i], r[i + 1], Color(0.24, 0.12, 0.045), 14)
	for y: float in [0.1, 0.3, 0.58, 0.78]: _tube(Vector3(0, y - 0.02, 0), Vector3(0, y + 0.02, 0), 0.305 if y in [0.3, 0.58] else 0.278, 0.305 if y in [0.3, 0.58] else 0.278, Color(0.05, 0.05, 0.055), 14)
	_disc(Vector3(0, 0.87, 0), 0.24, Color(0.3, 0.16, 0.06)); _mug(Vector3(-0.08, 0.88, 0.04), 1.0); _mug(Vector3(0.1, 0.88, -0.05), 1.0)
func _mug(at: Vector3 = Vector3(0, -0.6, 0), k := 5.0) -> void:
	_tube(at, at + Vector3(0, 0.17, 0) * k, 0.055 * k, 0.055 * k, Color(0.75, 0.36, 0.03), 9); _tube(at + Vector3(0, 0.17, 0) * k, at + Vector3(0, 0.205, 0) * k, 0.058 * k, 0.045 * k, Color(0.9, 0.88, 0.8), 9); _disc(at + Vector3(0, 0.205, 0) * k, 0.045 * k, Color(0.9, 0.88, 0.8))
	for i in 4: var a := -PI / 2 + i * PI / 4.0; var b := a + PI / 4.0; _tube(at + Vector3(0.05 + 0.045 * cos(a), 0.09 + 0.055 * sin(a), 0) * k, at + Vector3(0.05 + 0.045 * cos(b), 0.09 + 0.055 * sin(b), 0) * k, 0.009 * k, 0.009 * k, Color(0.8, 0.8, 0.78), 4)
func _birch() -> void:
	_tube(Vector3.ZERO, Vector3(0, 1.9, 0), 0.035, 0.012, Color(0.68, 0.67, 0.62), 6)
	for i in 9: _box(Vector3(0.02 * sin(i * 3.0), 0.15 + i * 0.13, 0.03 * cos(i * 3.0)), Vector3(0.035, 0.02, 0.03), DARK)
	for i in 120:
		var t := _r.randf()
		var a := _r.randf() * TAU
		var d := Vector3(cos(a), _r.randf_range(-0.5, 0.6), sin(a)).normalized()
		_twig(Vector3(0, 0.75 + 1.15 * t, 0) + d * 0.3 * (1.0 - t * 0.6) * _r.randf(), d * 0.16, 0.05, Color(0.13, 0.36, 0.05))
	_ribbon([Vector3(0, 0.7, 0.06), Vector3(0.05, 0.5, 0.1), Vector3(0.03, 0.25, 0.09)] as Array[Vector3], Vector3(0.03, 0, 0), Color(0.75, 0.1, 0.15), 0.4)
func _balloons() -> void:
	_box(Vector3(0, 0.05, 0), Vector3(0.12, 0.1, 0.12), DARK)
	for i in 6:
		var a := i * TAU / 5.0
		var at := Vector3(cos(a) * 0.24, 1.75 + 0.1 * (i % 3), sin(a) * 0.24) if i < 5 else Vector3(0, 2.15, 0)
		var c := PASTEL[i]
		_tube(Vector3(0, 0.1, 0), at - Vector3(0, 0.2, 0), 0.004, 0.004, Color(0.4, 0.4, 0.4), 3)
		_egg_at(at, Vector3(0.17, 0.21, 0.17), [Color(c, 0.6)], 10)
# in parks
func _bunny() -> void:
	var fur := Color(0.2, 0.1, 0.045)
	_egg_at(Vector3(0, 0.42, -0.05), Vector3(0.3, 0.42, 0.34), [fur], 12); _egg_at(Vector3(0, 0.95, 0.05), Vector3(0.2, 0.22, 0.23), [fur], 12); _ball_at(Vector3(0, 0.3, -0.4), 0.11, PALE, 0.0, 7)
	_egg_at(Vector3(0, 0.4, 0.17), Vector3(0.18, 0.28, 0.16), [Color(0.5, 0.36, 0.22)], 10)
	for s: float in [-1.0, 1.0]:
		_egg_at(Vector3(s * 0.085, 1.33, -0.02), Vector3(0.06, 0.28, 0.035), [fur], 8); _egg_at(Vector3(s * 0.085, 1.33, 0.012), Vector3(0.035, 0.21, 0.02), [Color(0.6, 0.25, 0.25)], 6)
		_ball_at(Vector3(s * 0.09, 1.0, 0.235), 0.026, DARK, 0.0, 5); _egg_at(Vector3(s * 0.17, 0.09, 0.2), Vector3(0.1, 0.09, 0.2), [fur], 8); _egg_at(Vector3(s * 0.2, 0.6, 0.2), Vector3(0.06, 0.16, 0.07), [fur], 7)
	_ball_at(Vector3(0, 0.94, 0.285), 0.028, Color(0.6, 0.2, 0.2), 0.0, 5)
	_egg_at(Vector3(0, 0.55, 0.36), Vector3(0.13, 0.18, 0.13), [PASTEL[2], PASTEL[1], PASTEL[2], PASTEL[0], PASTEL[2]], 10)
	for i in 5: _egg_at(Vector3(cos(i * 1.25) * 0.55, 0.07, sin(i * 1.25) * 0.55), Vector3(0.075, 0.1, 0.075), [PASTEL[i], PASTEL[i] * 1.3, PASTEL[(i + 3) % 6], PASTEL[i]], 8)
func _scarecrow() -> void:
	_tube(Vector3.ZERO, Vector3(0, 1.5, 0), 0.035, 0.03, WOOD, 6); _tube(Vector3(-0.72, 1.22, 0), Vector3(0.72, 1.28, 0), 0.028, 0.024, WOOD, 5)
	var shirt := Color(0.28, 0.035, 0.03)
	_tube(Vector3(0, 0.72, 0), Vector3(0, 1.36, 0), 0.24, 0.17, shirt, 9)
	for s: float in [-1.0, 1.0]:
		_tube(Vector3(s * 0.1, 1.27, 0), Vector3(s * 0.62, 1.25, 0), 0.1, 0.085, shirt, 7); _tube(Vector3(s * 0.1, 0.8, 0), Vector3(s * 0.14, 0.2, 0), 0.1, 0.09, Color(0.05, 0.08, 0.17), 7)
		for i in 7: _tri(Vector3(s * 0.6, 1.25, 0), Vector3(s * 0.8, 1.25 + (i - 3) * 0.035, (i % 3 - 1) * 0.05), Vector3(s * 0.8, 1.27 + (i - 3) * 0.035, (i % 3 - 1) * 0.05), STRAW); _tri(Vector3(s * 0.14, 0.22, 0), Vector3(s * 0.14 + (i - 3) * 0.03, 0.05, (i % 3 - 1) * 0.06), Vector3(s * 0.16 + (i - 3) * 0.03, 0.05, (i % 3 - 1) * 0.06), STRAW)
	_pumpkin(Vector3(0, 1.58, 0), 0.23)
	_tube(Vector3(0, 1.74, 0), Vector3(0, 1.755, 0), 0.36, 0.34, STRAW * 0.6, 12); _tube(Vector3(0, 1.75, 0), Vector3(0.05, 2.0, 0), 0.19, 0.06, STRAW * 0.6, 10); _tube(Vector3(0, 1.76, 0), Vector3(0, 1.8, 0), 0.198, 0.185, shirt, 10)
func _grave() -> void:
	for q: Array in [[Vector3(-0.55, 0, 0.1), 0.62, 0.1], [Vector3(0.35, 0, -0.15), 0.78, -0.07], [Vector3(1.1, 0, 0.2), 0.5, 0.16]]:
		var from := _p.size()
		var stone := Color(0.2, 0.21, 0.2) * _r.randf_range(0.7, 1.2)
		_box(Vector3(0, q[1] * 0.5, 0), Vector3(0.5, q[1], 0.12), stone)
		for i in 8:
			var a := i * PI / 8.0
			var b := (i + 1) * PI / 8.0
			var u := Vector3(cos(a) * 0.25, q[1] + sin(a) * 0.2, 0)
			var v := Vector3(cos(b) * 0.25, q[1] + sin(b) * 0.2, 0)
			for s: float in [0.06, -0.06]: _tri(Vector3(0, q[1], s), u + Vector3(0, 0, s), v + Vector3(0, 0, s), stone, 0.0, Vector3(0, 0, signf(s)))
			_quad(u + Vector3(0, 0, 0.06), v + Vector3(0, 0, 0.06), v - Vector3(0, 0, 0.06), u - Vector3(0, 0, 0.06), stone)
		_box(Vector3(0, q[1] + 0.02, 0.063), Vector3(0.04, 0.22, 0.01), stone * 0.35); _box(Vector3(0, q[1] + 0.05, 0.063), Vector3(0.15, 0.04, 0.01), stone * 0.35)
		_egg_at(Vector3(0, 0.0, 0.45), Vector3(0.3, 0.09, 0.45), [WOOD * 0.6], 9)
		var turn := Basis(Vector3.FORWARD, q[2])
		for i in range(from, _p.size()): _p[i] = turn * _p[i] + q[0]; _n[i] = turn * _n[i]
	_pumpkin(Vector3(-0.1, 0.12, 0.55), 0.17)
	_tube(Vector3(0.85, 0, -0.1), Vector3(0.85, 0.75, -0.1), 0.025, 0.02, DARK, 4); _bulb(Vector3(0.85, 0.8, -0.1), 0.05, Color(0.3, 1.0, 0.25))
# in the middle of squares
func _maypole() -> void:
	_tube(Vector3.ZERO, Vector3(0, 9.4, 0), 0.13, 0.07, WOOD * 1.5, 8); _box(Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 1.0), WOOD)
	for i in 70:
		var a := i * 0.5
		var b := a + 0.5
		_green(Vector3(cos(a) * 0.11, 0.5 + i * 0.125, sin(a) * 0.11), Vector3(cos(b) * 0.11, 0.625 + i * 0.125, sin(b) * 0.11), 0.17, 7)
		if i % 2: _flower(Vector3(cos(a) * 0.24, 0.55 + i * 0.125, sin(a) * 0.24), 0.08, PETALS[(i / 2) % 4], Vector3(cos(a), 0, sin(a)))
	_green(Vector3(-1.9, 7.6, 0), Vector3(1.9, 7.6, 0), 0.2, 110)
	for s: float in [-1.0, 1.0]:
		_green(Vector3(s * 1.8, 7.6, 0), Vector3(0, 9.0, 0), 0.16, 60)
		for i in 18:
			var a := Vector3(s * 1.45 + cos(i * TAU / 18.0) * 0.62, 6.85 + sin(i * TAU / 18.0) * 0.62, 0)
			var b := Vector3(s * 1.45 + cos((i + 1) * TAU / 18.0) * 0.62, 6.85 + sin((i + 1) * TAU / 18.0) * 0.62, 0)
			_green(a, b, 0.16, 12)
			for z: float in [-1.0, 1.0]: _flower(a + Vector3(0, 0, 0.12 * z), 0.1, PETALS[i % 4], Vector3(0, 0, z))
	for i in 10:
		var u := Vector3(cos(i * TAU / 10.0), 0, sin(i * TAU / 10.0))
		var pts: Array[Vector3] = []
		for k in 7: var t := k / 6.0; pts.append(u * (0.15 + 3.0 * t) + Vector3(0, 6.2 - 5.7 * t - 1.2 * sin(PI * t) * 0.6, 0))
		_ribbon(pts, Vector3(-u.z, 0, u.x) * 0.05, PASTEL[i % 6], 0.7)
func _tent() -> void:
	const N := 12
	for i in N:
		var a := Vector3(cos(i * TAU / N), 0, sin(i * TAU / N))
		var b := Vector3(cos((i + 1) * TAU / N), 0, sin((i + 1) * TAU / N))
		var col := Color(0.8, 0.78, 0.72) if i % 2 == 0 else Color(0.03, 0.17, 0.6)
		if i != 3: _quad(a * 3.0, b * 3.0, b * 3.0 + Vector3(0, 2.3, 0), a * 3.0 + Vector3(0, 2.3, 0), col, 0.0, (a + b).normalized())
		_quad(a * 3.25 + Vector3(0, 2.2, 0), b * 3.25 + Vector3(0, 2.2, 0), b * 0.12 + Vector3(0, 4.9, 0), a * 0.12 + Vector3(0, 4.9, 0), col, 0.0, ((a + b).normalized() + Vector3(0, 1.1, 0)).normalized())
		for k in 2: var u := a.lerp(b, k * 0.5) * 3.25; var v := a.lerp(b, k * 0.5 + 0.5) * 3.25; _tri(u + Vector3(0, 2.2, 0), v + Vector3(0, 2.2, 0), (u + v) * 0.5 + Vector3(0, 1.85, 0), Color(0.03, 0.17, 0.6) if i % 2 == 0 else Color(0.8, 0.78, 0.72), 0.0, (a + b).normalized())
		_bulb(a * 3.27 + Vector3(0, 2.25, 0), 0.06, WARM)
	_tube(Vector3(0, 4.8, 0), Vector3(0, 6.2, 0), 0.04, 0.03, WOOD, 5); _ribbon([Vector3(0, 6.0, 0), Vector3(0.5, 5.95, 0.08), Vector3(1.1, 6.02, -0.06)] as Array[Vector3], Vector3(0, 0.17, 0), Color(0.6, 0.03, 0.03), 0.8)
	# What one sees through the opening.
	_box(Vector3(0, 0.75, 1.7), Vector3(2.0, 0.08, 0.6), WOOD * 1.8); for i in 4: _mug(Vector3(-0.7 + i * 0.45, 0.79, 1.7), 1.4)
	_bulb(Vector3(0, 2.6, 0), 0.2, WARM)
func _bigegg() -> void:
	var rows: Array = [PASTEL[2], PASTEL[2], Color(0.85, 0.83, 0.78), PASTEL[1], Color(0.85, 0.83, 0.78), PASTEL[0], PASTEL[0], PASTEL[0], Color(0.85, 0.83, 0.78), PASTEL[3], Color(0.85, 0.83, 0.78), PASTEL[4], PASTEL[4], PASTEL[4], PASTEL[4]]
	_egg_at(Vector3(0, 2.3, 0), Vector3(1.25, 1.75, 1.25), rows, 24)
	for i in 14:
		var a := i * TAU / 14.0
		_ball_at(Vector3(cos(a) * 1.25, 2.12, sin(a) * 1.25), 0.13, PALE, 0.0, 6)
		var u := Vector3(cos(a), 0, sin(a)) * 1.5
		var v := Vector3(cos(a + TAU / 14.0), 0, sin(a + TAU / 14.0)) * 1.5
		_green(u + Vector3(0, 0.35, 0), v + Vector3(0, 0.35, 0), 0.5, 30); _flower(u * 1.2 + Vector3(0, 0.7, 0), 0.16, PETALS[i % 4], (u.normalized() + Vector3.UP).normalized())
	for r in 2:
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, r * PI / 2.0 + 0.4)
		for i in 16:
			var a := i * PI / 16.0
			var b := (i + 1) * PI / 16.0
			_green(d * cos(a) * 2.1 + Vector3(0, sin(a) * 4.6, 0), d * cos(b) * 2.1 + Vector3(0, sin(b) * 4.6, 0), 0.22, 26)
			if i % 2: _egg_at(d * cos(a) * 2.1 + Vector3(0, sin(a) * 4.6 - 0.32, 0), Vector3(0.12, 0.17, 0.12), [PASTEL[i % 6], PASTEL[(i + 2) % 6], PASTEL[i % 6]], 8)
func _bigjack() -> void:
	_pumpkin(Vector3(0, 1.45, 0), 1.95, true, 12)
	for i in 7: var a := 1.1 + i * 0.7; _pumpkin(Vector3(sin(a) * 2.7, 0.3 + 0.08 * (i % 3), cos(a) * 2.7), 0.38 + 0.1 * (i % 3), false)
func _heap() -> void:
	for y in 3: for i in 3 - y: for k in 2: _bale(Vector3((i - (2 - y) * 0.5) * 1.05, 0.24 + y * 0.48, (k - 0.5) * 0.62), Vector3(1.0, 0.46, 0.58))
	for q: Array in [[-1.75, 0.3, 0.5, 0.4], [1.8, 0.28, 0.4, 0.36], [0.6, 0.34, 1.05, 0.44], [-0.6, 0.24, 1.1, 0.3], [1.15, 0.72, 0.3, 0.27], [-1.1, 0.76, 0.2, 0.3], [0, 1.66, 0, 0.34], [0.1, 0.3, -1.1, 0.4]]: _pumpkin(Vector3(q[0], q[1], q[2]), q[3], false)
	for s: float in [-1.0, 1.0]:
		for i in 14: var x := s * (1.5 + 0.03 * (i - 7)); _tube(Vector3(x * 0.95, 0, -0.35), Vector3(x + s * 0.03 * (i - 7), 2.1 + 0.05 * (i % 4), -0.4 + 0.02 * (i % 5)), 0.016, 0.008, STRAW * 0.9, 3)
		for i in 6: _egg_at(Vector3(s * (1.35 + 0.06 * i), 1.5 + 0.12 * (i % 3), -0.25), Vector3(0.06, 0.17, 0.06), [Color(0.75, 0.42, 0.03)], 6)
func _bigjester() -> void:
	_tube(Vector3.ZERO, Vector3(0, 3.0, 0), 0.16, 0.16, WOOD * 1.5, 8); _box(Vector3(0, 0.3, 0), Vector3(1.6, 0.6, 1.6), Color(0.04, 0.16, 0.6)); _box(Vector3(0, 0.45, 0), Vector3(1.64, 0.12, 1.64), GOLD)
	var from := _p.size()
	_egg_at(Vector3(0, -1.0, 0), Vector3(0.52, 0.68, 0.55), [Color(0.8, 0.6, 0.48)], 14); _ball_at(Vector3(0, -1.0, 0.6), 0.12, Color(0.75, 0.02, 0.02), 0.0, 8)
	for s: float in [-1.0, 1.0]: _egg_at(Vector3(s * 0.2, -0.82, 0.45), Vector3(0.09, 0.13, 0.08), [Color(0.9, 0.9, 0.9)], 8); _ball_at(Vector3(s * 0.19, -0.83, 0.53), 0.045, DARK, 0.0, 6); _ball_at(Vector3(s * 0.33, -1.1, 0.36), 0.1, Color(0.7, 0.12, 0.08), 0.0, 7)
	for i in 7: var a := -0.9 + i * 0.3; _ball_at(Vector3(sin(a) * 0.34, -1.28 - 0.14 * cos(a), 0.42), 0.06, Color(0.65, 0.02, 0.02), 0.0, 5)
	for i in 10: var a := i * TAU / 10.0; _tri(Vector3(0, -1.65, 0), Vector3(cos(a), -1.9, sin(a)) * Vector3(0.9, 1, 0.9), Vector3(cos(a + TAU / 10.0), -1.9, sin(a + TAU / 10.0)) * Vector3(0.9, 1, 0.9), [Color(0.6, 0.02, 0.05), Color(0.75, 0.45, 0.03)][i % 2])
	_jester()
	for i in range(from, _p.size()): _p[i] = _p[i] * 1.5 + Vector3(0, 5.6, 0)
func _tower() -> void:
	for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		_tube(Vector3(c.x * 0.9, 0, c.y * 0.9), Vector3(c.x * 0.5, 7.0, c.y * 0.5), 0.06, 0.05, Color(0.3, 0.31, 0.33), 5)
		var d := Vector2(-c.y, c.x)
		for i in 6:
			var u := lerpf(0.9, 0.5, i / 6.0)
			var v := lerpf(0.9, 0.5, (i + 1) / 6.0)
			_tube(Vector3(c.x * u, i * 7.0 / 6.0, c.y * u), Vector3(d.x * v, (i + 1) * 7.0 / 6.0, d.y * v), 0.028, 0.028, Color(0.3, 0.31, 0.33), 4)
			_bulb(Vector3(c.x * u * 1.06, i * 7.0 / 6.0 + 0.6, c.y * u * 1.06), 0.07, WARM)
	for k in 4:
		var from := _p.size()
		_clock()
		var b := Basis(Vector3.UP, k * PI / 2.0)
		for i in range(from, _p.size()): _p[i] = b * (_p[i] * 0.95 + Vector3(0, 7.6, 0.85)); _n[i] = b * _n[i]
	_box(Vector3(0, 7.6, 0), Vector3(1.6, 1.9, 1.6), Color(0.04, 0.05, 0.09)); _box(Vector3(0, 0.2, 0), Vector3(2.2, 0.4, 2.2), Color(0.1, 0.1, 0.11))
	_tube(Vector3(0, 8.5, 0), Vector3(0, 10.4, 0), 0.05, 0.03, GOLD, 5)
	for i in 26: var y := 1.0 - 2.0 * (i + 0.5) / 26.0; var r := sqrt(1.0 - y * y); _bulb(Vector3(cos(i * 2.4) * r, y, sin(i * 2.4) * r) * 0.42 + Vector3(0, 9.9, 0), 0.11, Festive.BULBS[i % 5].lerp(WARM, 0.3))
# to pick up
func _sweet() -> void:
	_egg_at(Vector3.ZERO, Vector3(0.6, 0.5, 0.5), [Color(0.8, 0.8, 0.8), Color.WHITE, Color(0.5, 0.5, 0.5), Color.WHITE, Color(0.8, 0.8, 0.8)], 10)
	for s: float in [-1.0, 1.0]: for i in 6: var a := i * TAU / 6.0; _tri(Vector3(s * 0.52, 0, 0), Vector3(s * 1.05, cos(a) * 0.42, sin(a) * 0.42), Vector3(s * 0.95, cos(a + 1.0) * 0.42, sin(a + 1.0) * 0.42), Color.WHITE if i % 2 else Color(0.7, 0.7, 0.7))
func _bottle() -> void:
	var g := Color(0.015, 0.07, 0.02)
	_tube(Vector3(0, -1.0, 0), Vector3(0, 0.1, 0), 0.32, 0.32, g, 12); _tube(Vector3(0, 0.1, 0), Vector3(0, 0.45, 0), 0.32, 0.12, g, 12); _tube(Vector3(0, 0.45, 0), Vector3(0, 0.95, 0), 0.13, 0.12, GOLD, 10); _ball_at(Vector3(0, 0.98, 0), 0.16, GOLD, 0.0, 8)
	_tube(Vector3(0, -0.65, 0), Vector3(0, -0.1, 0), 0.33, 0.33, Color(0.8, 0.74, 0.55), 12)
func _turkey() -> void:
	var body := Color(0.12, 0.05, 0.02)
	_egg_at(Vector3(0, 0.42, 0), Vector3(0.27, 0.24, 0.21), [body], 10); _tube(Vector3(0.2, 0.5, 0), Vector3(0.33, 0.78, 0), 0.07, 0.045, Color(0.5, 0.08, 0.06), 7); _egg_at(Vector3(0.36, 0.82, 0), Vector3(0.075, 0.06, 0.055), [Color(0.35, 0.3, 0.4)], 7)
	_tri(Vector3(0.42, 0.84, 0.02), Vector3(0.42, 0.84, -0.02), Vector3(0.51, 0.8, 0), GOLD); _egg_at(Vector3(0.41, 0.72, 0), Vector3(0.025, 0.07, 0.02), [Color(0.65, 0.02, 0.02)], 5)
	for s: float in [-1.0, 1.0]:
		_ball_at(Vector3(0.4, 0.84, s * 0.045), 0.012, DARK, 0.0, 4); _egg_at(Vector3(-0.03, 0.43, s * 0.2), Vector3(0.18, 0.13, 0.045), [body * 1.8], 7)
		_tube(Vector3(0, 0.24, s * 0.08), Vector3(0.02, 0, s * 0.08), 0.02, 0.014, GOLD, 4); _box(Vector3(0.06, 0.01, s * 0.08), Vector3(0.12, 0.02, 0.07), GOLD)
	for i in 11:
		var a := (i - 5) * 0.27
		var d := Vector3(-0.25, cos(a), sin(a)).normalized()
		var w := Vector3(0, -sin(a), cos(a)) * 0.055
		var o := Vector3(-0.2, 0.42, 0)
		_quad(o, o + d * 0.3 + w, o + d * 0.42 + w, o + d * 0.42 - w, AUTUMN[3], 0.0, Vector3.RIGHT); _tri(o, o + d * 0.42 - w, o + d * 0.3 - w, AUTUMN[3], 0.0, Vector3.RIGHT)
		_quad(o + d * 0.42 + w, o + d * 0.49 + w * 0.8, o + d * 0.49 - w * 0.8, o + d * 0.42 - w, AUTUMN[2], 0.0, Vector3.RIGHT); _quad(o + d * 0.36 + w * 1.02, o + d * 0.41 + w * 1.02, o + d * 0.41 - w * 1.02, o + d * 0.36 - w * 1.02, DARK, 0.0, Vector3.RIGHT)
func _logs() -> void:
	for i in 8: var a := i * TAU / 8.0; _tube(Vector3(cos(a), 0.02, sin(a)) * 0.55, Vector3(-cos(a) * 0.06, 0.55, -sin(a) * 0.06), 0.06, 0.05, WOOD, 6)
	for i in 14: var a := i * TAU / 14.0; _egg_at(Vector3(cos(a) * 0.8, 0.04, sin(a) * 0.8), Vector3(0.13, 0.1, 0.11), [Color(0.17, 0.17, 0.17) * _r.randf_range(0.6, 1.4)], 6)
