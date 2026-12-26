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

static func all() -> Dictionary:
	var out := {}
	for k: String in ["fir", "bulbs", "bow", "star", "flake", "ball", "cord", "drops", "wreath", "pot", "wrap", "arm", "rim", "candle", "sprig", "gift", "band", "snowman", "tree"]:
		var b := FestiveMeshes.new()
		b._r.seed = hash(k)
		b.call("_" + k)
		out[k] = b._done()
	return out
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
	var t := _r.randf()
	for sx: float in [-1.0, 1.0]: for sy: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]:
		for v: Vector3 in [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)]: _p.append(at + v * r); _n.append(v); _c.append(col); _u.append(Vector2(1.0, t))
func _tube(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, k := 5) -> void:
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
	_tube(a, b, r * 0.35, r * 0.35, FIR * 0.5, 4)
	for i in many:
		var t := (i + _r.randf()) / many
		var w := Vector3(_r.randf() - 0.5, _r.randf() - 0.5, _r.randf() - 0.5)
		w = (w - d * w.dot(d)).normalized()
		_twig(a.lerp(b, t) + w * r * 0.2, (w * 0.9 + d * _r.randf_range(0.2, 0.8)) * r, r * 0.2, FIR)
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
	for k: float in [1.0, 0.55]:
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
		for i in n:
			var a := (i + _r.randf()) * TAU / n
			var d := Vector3(cos(a), -0.35, sin(a)).normalized()
			_twig(Vector3(cos(a) * q * 0.45, y + 0.12 * q, sin(a) * q * 0.45), d * maxf(long * 0.5, q * 0.62) * _r.randf_range(0.8, 1.15), wide * (0.5 + 0.5 * (1.0 - t)), FIR)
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
