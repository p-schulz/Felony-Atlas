class_name Festive
extends Node3D
## What the city puts up for a festival (Seasons). At Christmas: garlands across the streets, fir and
## ribbons round the lamps, lights over shop windows and cafés, strings between the trees of parks,
## snowmen, and a big tree on some squares. The others put something else in the same places (THEMES).
## All of it follows from the map; it is worked out in cells round the view and drawn with one call per
## kind of thing. What is run over takes its decoration along.

const CELL := 48.0                 # m
const REACH := 190.0               # m from the view, less with a short draw distance
const PLAIN := 48.0                # m: cells further away have simpler things
const TRIFLES := 100.0             # m: ... and none of these
const TRIFLE: Array[String] = ["ball", "candle", "sprig", "cord", "arm"]
const BIG := 150.0                 # m: at most one big tree in a square that wide
const SPAN := Vector2(5.0, 30.0)   # m: how wide a street is that gets a garland
const HANG := 6.4                  # m over the street: busses pass below
const POLES := 10.0                # lamps higher than that light motorways and airports

const FIR := Color(0.020, 0.075, 0.028)
const RED := Color(0.52, 0.012, 0.018)
const GOLD := Color(0.75, 0.42, 0.07)
const WARM := Color(1.0, 0.62, 0.24)
const WHITE := Color(0.85, 0.92, 1.0)
const BULBS: Array[Color] = [Color(1.0, 0.12, 0.08), Color(1.0, 0.66, 0.2), Color(0.12, 0.85, 0.22), Color(0.16, 0.36, 1.0), Color(1.0, 0.8, 0.55)]

## strand: across streets and over shops, in turns of `tints`. hang: what hangs from it. coil: round lamp
## posts. sign: up there. door: beside shops. figure: in parks. big: on squares, and how wide its foot is.
## lawn: strings from tree to tree. shine: of all lights.
const P := FestiveMeshes.PASTEL
const THEMES := {
	"newyear": { "strand": "paper", "tints": [GOLD, Color(0.5, 0.52, 0.56), Color(0.05, 0.1, 0.4)], "hang": ["star", "lantern", "flake"], "coil": GOLD, "sign": "clock", "door": "balloons", "figure": "", "big": "tower", "foot": 1.2, "lawn": "bulbs", "shine": Color(1.0, 0.75, 0.35) },
	"carnival": { "strand": "flags", "tints": [P[0], P[1], P[2], P[3], P[4], P[5]], "hang": ["jester", "lantern", "jester"], "coil": Color(0.75, 0.1, 0.35), "sign": "jester", "door": "balloons", "figure": "", "big": "bigjester", "foot": 1.1, "lawn": "flags", "shine": Color(1.0, 0.6, 0.4) },
	"easter": { "strand": "flags", "tints": [P[0], P[1], P[2], P[3], P[4], P[5]], "hang": ["egg", "egg", "ring"], "coil": Color(0.8, 0.62, 0.1), "sign": "ring", "door": "nest", "figure": "bunny", "big": "bigegg", "foot": 1.7, "lawn": "flags", "shine": Color(1.0, 0.85, 0.5) },
	"midsummer": { "strand": "petals", "tints": [Color.WHITE], "hang": ["ring", "lantern", "ring"], "coil": Color(0.1, 0.32, 0.06), "sign": "ring", "door": "birch", "figure": "", "big": "maypole", "foot": 0.7, "lawn": "bulbs", "shine": WARM },
	"fair": { "strand": "flags", "tints": [Color(0.04, 0.22, 0.7), Color(0.85, 0.85, 0.82)], "hang": ["heart", "lantern", "heart"], "coil": Color(0.05, 0.25, 0.7), "sign": "heart", "door": "barrel", "figure": "", "big": "tent", "foot": 3.1, "lawn": "flags", "shine": WARM },
	"halloween": { "strand": "flags", "tints": [Color(0.7, 0.18, 0.01), DARK, Color(0.2, 0.03, 0.32)], "hang": ["jack", "bat", "jack"], "coil": Color(0.6, 0.15, 0.01), "sign": "jack", "door": "jacks", "figure": "grave", "big": "bigjack", "foot": 1.9, "lawn": "lantern", "shine": Color(1.0, 0.36, 0.06) },
	"thanks": { "strand": "leaves", "tints": [Color.WHITE], "hang": ["leaf", "jack0", "leaf"], "coil": Color(0.55, 0.2, 0.02), "sign": "leaf", "door": "hay", "figure": "scarecrow", "big": "heap", "foot": 1.9, "lawn": "bulbs", "shine": Color(1.0, 0.6, 0.25) },
}
const DARK := FestiveMeshes.DARK

var on := false
var event := ""                    # what is up
var _t := {}                       # its theme, {} at Christmas
var _size := 1.0
var _cells := {}                   # cell -> { kind: PackedFloat32Array } of what hangs there
var _near: Array[Vector2i] = []
var _ring := {}                    # cell -> 0 all of it, 1 simpler, 2 without trifles
var _dirty := false
var _wait := 0.0
var _pools := {}                   # kind -> MultiMeshInstance3D
const SHADES: Array[String] = ["tree", "snowman", "pot", "gift", "nest", "hay", "jacks", "barrel", "birch", "balloons", "bunny", "scarecrow", "grave", "maypole", "tent", "bigegg", "bigjack", "heap", "bigjester", "tower"]
var _paint: ShaderMaterial
var _glow: ShaderMaterial
var _pool: ShaderMaterial
var _spans := {}                   # shop -> [from, to] or []: garlands that start at it
var _gone := {}                    # dm: what was run over here
var _shops := {}                   # cell -> entries of ShopSigns.list
var _things := {}                  # cell -> entries of OsmMap.props()
var _poles := {}                   # cell -> [x, y, h, H, yaw, lamp]
var _ways := {}                    # cell -> places on footways: x, y, direction
var _trees := {}                   # cell -> [x, y, h, H, R, conifer]
var _squares := {}                 # BIG cell -> Vector3 of the tree there, or null
var _posts := {}                   # where trunks already stand in the way
var _stand: Array[Vector4] = []    # what stands on the ground and gives way: x, y, h, r

func _init() -> void: name = "Festive"

# ---------- frame ----------
func step(dt: float, w: World) -> void:
	if event != w.weather.event or on and _shops.is_empty() and _poles.is_empty(): _switch(w)
	visible = on and not w.semantic and not w.below and w._veiled.is_empty()
	if not visible or w.map == null: return
	if _size != Game.size: _size = Game.size; _cells.clear(); _dirty = true
	_glow.set_shader_parameter("strength", w.night * 0.8); _pool.set_shader_parameter("strength", w.night * 0.26)
	for k: String in ["glow", "pool"]: _pools[k].visible = w.night > 0.05
	_wait -= dt
	if _wait <= 0.0: _wait = 0.25; _look(w)
	# One cell per frame, the nearest first.
	for c in _near:
		if _cells.has(c): continue
		_cells[c] = _plan(c, w); _dirty = true
		if _wait < 0.2: break
	if _dirty and (_wait < 0.05 or _near.all(func(c: Vector2i) -> bool: return _cells.has(c))): _dirty = false; _show()
	_push()
func _look(w: World) -> void:
	var at := Vector2(w.focus.x, -w.focus.z)
	var r := minf(REACH, Settings.object_reach()) * (0.7 if Settings.light else 1.0)
	var c0 := Vector2i((at / CELL).floor())
	var n := ceili(r / CELL)
	var now: Array[Vector2i] = []
	for i in range(-n, n + 1): for j in range(-n, n + 1):
		var c := c0 + Vector2i(i, j)
		if ((Vector2(c) + Vector2(0.5, 0.5)) * CELL).distance_to(at) < r: now.append(c)
	now.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return ((Vector2(a) + Vector2(0.5, 0.5)) * CELL).distance_squared_to(at) < ((Vector2(b) + Vector2(0.5, 0.5)) * CELL).distance_squared_to(at))
	if now.size() != _near.size() or now.any(func(c: Vector2i) -> bool: return not c in _near): _dirty = true
	_near = now
	var k := Settings.detail_scale()
	var ring := {}
	for c in now:
		var d := (Vector2(maxf(maxf(c.x * CELL - at.x, at.x - (c.x + 1) * CELL), 0.0), maxf(maxf(c.y * CELL - at.y, at.y - (c.y + 1) * CELL), 0.0))).length()
		ring[c] = 0 if d < PLAIN * k else 1 if d < TRIFLES * k else 2
	if ring != _ring: _ring = ring; _dirty = true
	if _cells.size() > 400: for c: Vector2i in _cells.keys(): if not c in _near: _cells.erase(c)
func _switch(w: World) -> void:
	clear()
	if w.map and w.map.has_method("drop_posts"): w.map.drop_posts()
	event = w.weather.event; _t = THEMES.get(event, {})
	on = event != "" and w.map != null
	if not on: return
	if _pools.is_empty(): _make()
	for it: Dictionary in w.shops.list: if it.style < ShopSigns.DOWN: _sort(_shops, it.x, it.y, it)
	for q: Dictionary in w.map.props(): if q.kind in ["prop:parasol", "prop:cafe_table", "prop:bench", "furniture:bench"]: _sort(_things, q.x, q.y, q)
	for k: Dictionary in w.objects.get("knock", []):
		if k.kind != "lamp" or k.H > POLES or int(k.lamp) * 4 + 3 >= w._lamps.size(): continue
		var i := int(k.lamp) * 4
		_sort(_poles, k.x, k.y, [k.x, k.y, k.h, k.H, atan2(w._lamps[i + 1] - k.y, w._lamps[i] - k.x), int(k.lamp)])
	var t: Array = w.objects.get("trees", [])
	for i in range(0, t.size(), 7): _sort(_trees, t[i], t[i + 1], [t[i], t[i + 1], t[i + 2], t[i + 3], t[i + 4], t[i + 5], t[i + 6]])
	for l: PackedVector2Array in w.map.lines(2):
		for i in l.size() - 1:
			var d := l[i + 1] - l[i]
			for k in int(d.length() / 9.0):
				var at := l[i] + d * (k + 0.5) / int(d.length() / 9.0)
				_sort(_ways, at.x, -at.y, Vector4(at.x, -at.y, d.normalized().x, -d.normalized().y))
	_wait = 0.0
static func _sort(to: Dictionary, x: float, y: float, what: Variant) -> void:
	var c := Vector2i(floori(x / CELL), floori(y / CELL))
	if not to.has(c): to[c] = []
	to[c].append(what)
func clear() -> void:
	on = false; event = ""
	for d: Dictionary in [_cells, _spans, _gone, _shops, _things, _poles, _ways, _trees, _squares, _posts]: d.clear()
	_near.clear(); _stand.clear()
	for o: MultiMeshInstance3D in _pools.values(): o.multimesh.visible_instance_count = 0
static func _key(x: float, y: float) -> Vector2i: return Vector2i(roundi(x * 10.0), roundi(y * 10.0))
## Something was run over or carried off there.
func fell(x: float, y: float) -> void:
	if not on: return
	_gone[_key(x, y)] = true
	_cells.erase(Vector2i(floori(x / CELL), floori(y / CELL))); _dirty = true
## Snowmen and potted trees are no match for a car, and not for a running player either.
func _push() -> void:
	var p := Game.player
	if p == null or p.speed() < 2.5: return
	for q in _stand:
		if absf(q.x - p.x) > 4.0 or absf(q.y - p.y) > 4.0 or absf(q.z - p.h) > 1.5: continue
		var d: float = p.car.distance_to_point(q.x, q.y) if p.car else Vector2(q.x - p.x, q.y - p.y).length() - 0.3
		if d > q.w * 0.6: continue
		fell(q.x, q.y); _stand.erase(q)
		Game.fx.smoke(q.x, q.y, q.z + 0.5, 0.5, 0.9, Color(0.8, 0.84, 0.9), 0.6)
		return

# ---------- where things go ----------
var _out := {}                     # the cell that is being worked out
var _dice := RandomNumberGenerator.new()
## Puts one down. side, up, out: its axes in the frame of the engine, with their lengths.
func _put(kind: String, at: Vector3, b := Basis(), custom := Color(-1, 0, 0, 0), tint := Color.WHITE) -> void:
	var a: PackedFloat32Array = _out.get(kind, PackedFloat32Array())
	if custom.r < 0.0: custom = Color(_dice.randf(), 0, 0, 0)
	a.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z, custom.r, custom.g, custom.b, custom.a, custom.r, custom.g, custom.b, custom.a] if kind == "pool" else [b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z, tint.r, tint.g, tint.b, tint.a, custom.r, custom.g, custom.b, custom.a]))
	_out[kind] = a
func _shine(at: Vector3, size: float, c: Color) -> void: _put("glow", at, Basis.from_scale(Vector3.ONE * size), Color(c.r, c.g, c.b, _dice.randf()))
func _light(at: Vector3, r: float, c: Color) -> void: _put("pool", at + Vector3(0, 0.07, 0), Basis.from_scale(Vector3(r, 1, r) * Vector3(2.6, 1, 2.6)), Color(c.r, c.g, c.b, 1.0))
## A garland (kind: "fir") or a string of bulbs ("bulbs") from a to b, `sag` m lower in its middle.
## Returns points on it, one per metre.
func _hang(kind: String, a: Vector3, b: Vector3, sag: float, thick := 1.0, glow := 0.42) -> PackedVector3Array:
	var n := maxi(1, roundi(a.distance_to(b)))
	var pts := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	for i in n:
		var d := pts[i + 1] - pts[i]
		var z := d.normalized().cross(Vector3.UP).normalized()
		if z.length_squared() < 0.5: z = Vector3.BACK      # straight down
		_put(kind, pts[i], Basis(d, z.cross(d.normalized()) * thick, z * thick))
		if glow > 0.0: _shine((pts[i] + pts[i + 1]) * 0.5, glow, WARM if kind == "fir" else BULBS[(i + n) % 5].lerp(WARM, 0.45))
	return pts
func _plan(c: Vector2i, w: World) -> Dictionary:
	_out = {}
	_dice.seed = hash([c.x, c.y, "fir"])
	for it: Dictionary in _shops.get(c, []):
		if _t: _front(it, w)
		else: _shop(it, w)
	for q: Vector4 in _ways.get(c, []): _alley(q, w)
	for q: Array in _poles.get(c, []): if not w._broken.has(q[5]): _lamp(q) if _t.is_empty() else _post(q)
	for q: Dictionary in _things.get(c, []): if not _gone.has(_key(q.x, q.y)): _thing(q) if _t.is_empty() else _seat(q)
	if _t: _park(c, w)
	else: _green(c, w)
	# A cell may lie in two squares or four.
	var seen: Array[Vector2i] = []
	for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var b := Vector2i(((Vector2(c) + q * 0.999) * CELL / BIG).floor())
		if b in seen: continue
		seen.append(b)
		if not _squares.has(b): _squares[b] = _find_square(b, w)
		if _squares[b] is Vector3 and Vector2i(floori(_squares[b].x / CELL), floori(_squares[b].y / CELL)) == c: _big_tree(_squares[b], w) if _t.is_empty() else _big_thing(_squares[b], w)
	return _out

## Fir and lights along the sign, a curtain of lights and stars before the window, bows, small trees beside the door.
func _shop(it: Dictionary, w: World) -> void:
	var dice := hash([it.x, it.y, "xmas"])
	_garland(it, w)
	if dice % 100 >= 88: return    # there is always one
	var k := _size
	var out := Vector3(it.nx, 0, -it.ny)
	var side := Vector3.UP.cross(out)
	var at := World.to_godot(it.x, it.y, it.h)
	var half: float = it.W * 0.5 * k
	var top: float = (3.12 + it.H) * k + 0.08
	var a := at + side * -half + out * 0.2 + Vector3(0, top, 0)
	var b := at + side * half + out * 0.2 + Vector3(0, top, 0)
	_hang("fir", a, b, 0.0, 0.8 * k)
	for e: Vector3 in [a, b]:
		_hang("fir", e, e - Vector3(0, (it.H + 0.35) * k, 0), 0.0, 0.6 * k, 0.0)
		_put("bow", e + out * 0.12 * k, Basis(side, Vector3.UP, out) * 1.05 * k)
	var face := Basis(side, Vector3.UP, out)
	match (dice >> 8) % 3:
		0:                         # a curtain of lights
			var n := maxi(1, roundi(half * 2.0 / k))
			for i in n:
				var p := at + side * (-half + (i + 0.5) * half * 2.0 / n) + out * 0.16 + Vector3(0, 3.08 * k, 0)
				_put("drops", p, Basis(side * half * 2.0 / n, Vector3.UP * k, out * k))
				_shine(p - Vector3(0, 0.35 * k, 0), 0.5 * k, WARM)
		1:                         # stars in the window
			var n := clampi(roundi(half * 1.6 / k), 1, 6)
			for i in n:
				var p := at + side * (-half + (i + 0.5) * half * 2.0 / n) + out * 0.12 + Vector3(0, (2.72 - 0.3 * ((i * 5 + dice) % 3)) * k, 0)
				_put("star", p, face * 0.34 * k); _shine(p, 0.42 * k, WARM)
		2:                         # a wreath with a ribbon, and a string in arcs
			_put("wreath", at + out * 0.14 + Vector3(0, 2.55 * k, 0), face * 0.8 * k)
			_put("bow", at + out * 0.24 + Vector3(0, 2.24 * k, 0), face * 0.8 * k)
			for s: float in [-1.0, 1.0]:
				if half > 1.0 * k: _hang("bulbs", at + side * s * 0.45 * k + out * 0.16 + Vector3(0, 3.0 * k, 0), at + side * s * half + out * 0.16 + Vector3(0, 3.0 * k, 0), 0.3 * k, k, 0.22)
	if (dice >> 12) % 100 < 45:
		for s: float in [-1.0, 1.0]:
			var p := at + side * s * (half + 0.15 * k) + out * 0.5 * k
			if _gone.has(_key(p.x, -p.z)) or w.map.near_lane(p.x, -p.z, 1.6) >= 0: continue
			_put("pot", p, Basis(Vector3.UP, dice % 7) * k)
			_shine(p + Vector3(0, 0.95 * k, 0), 0.55 * k, WARM)
			_stand.append(Vector4(p.x, -p.z, it.h, 0.3))
	if (dice >> 20) % 2: _light(at + out * 1.6, 2.6, WARM * 0.45)
## From this shop to the house across the street.
func _garland(it: Dictionary, w: World) -> void:
	var n := Vector2(it.nx, it.ny)
	var a := Vector2(it.x, it.y)
	if not w.map.shot_blocked(a.x - n.x * 0.9, a.y - n.y * 0.9, it.h + HANG + 1.0): _spans[_key(a.x, a.y)] = []
	_across(_key(a.x, a.y), a, n, it.h, w)
## Over a footway or an alley, where shops are near.
func _alley(q: Vector4, w: World) -> void:
	var key := _key(q.x, q.y)
	var a := Vector2(q.x, q.y)
	var n := Vector2(-q.w, q.z)
	var h := NAN
	if not _spans.has(key):
		var least := 45.0
		var c := Vector2i((a / CELL).floor())
		for i in range(-1, 2): for j in range(-1, 2):
			for it: Dictionary in _shops.get(c + Vector2i(i, j), []):
				var d := Vector2(it.x - a.x, it.y - a.y).length()
				if d < least: least = d; h = it.h
		var d := 0.0
		while d < 18.0 and not is_nan(h) and not w.map.shot_blocked(a.x - n.x * d, a.y - n.y * d, h + HANG): d += 0.5
		if is_nan(h) or d >= 18.0 or d < 0.5: _spans[key] = []
		else: _across(key, a - n * d, n, h, w); return
	_across(key, a, n, 0.0, w)
## A garland from the wall at a along n to the next one, if there is one and no other garland near.
func _across(key: Vector2i, a: Vector2, n: Vector2, ground: float, w: World) -> void:
	if not _spans.has(key):
		_spans[key] = []
		var side := Vector2(-n.y, n.x)
		var h := ground + HANG
		var d := 1.0
		while d < SPAN.y and not w.map.shot_blocked(a.x + n.x * d, a.y + n.y * d, h): d += 0.5
		var b := a + n * d
		var solid: bool = d < SPAN.y and d > SPAN.x
		for q: Vector2 in [side * 0.8, side * -0.8, n * 0.8]: solid = solid and w.map.shot_blocked(b.x + q.x, b.y + q.y, h)
		solid = solid and not is_nan(w.map.height(a.x + n.x * d * 0.5, a.y + n.y * d * 0.5, ground, 1.5))
		if solid:
			for o: Array in _spans.values():
				if o.is_empty(): continue
				if ((o[0] + o[1]) * 0.5 as Vector2).distance_to((a + b) * 0.5) < 13.0 or Geometry2D.segment_intersects_segment(a, b, o[0], o[1]) != null: solid = false; break
		if solid: _spans[key] = [a, b, ground]
	var s: Array = _spans[key]
	if s.is_empty(): return
	var a3 := World.to_godot(s[0].x, s[0].y, s[2] + HANG)
	var b3 := World.to_godot(s[1].x, s[1].y, s[2] + HANG)
	var across := (b3 - a3).normalized()
	if _t: _string(key, a3, b3, across, s, w); return
	var pts := _hang("fir", a3 + across * 0.05, b3 - across * 0.05, a3.distance_to(b3) * 0.055, 1.25)
	var face := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	var m := pts.size() / 2
	var way := hash(key) % 3
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		if i == m:                 # what it is all about
			_put("cord", p, Basis.from_scale(Vector3(1, 0.5, 1)))
			_put("star" if way else "flake", p - Vector3(0, 1.15, 0), face * 0.85); _shine(p - Vector3(0, 1.15, 0), 1.5, WARM if way else WHITE)
		elif absi(i - m) % 3 == 0: _put("bow", p, face * 1.3); _put("bow", p, face.rotated(Vector3.UP, PI) * 1.3)
		elif absi(i - m) % 3 == 1: _put("ball", p - Vector3(0, 0.34, 0), Basis.from_scale(Vector3.ONE), Color((i * 0.37 + way * 0.2), 0, 0, 0))
		else:
			_put("cord", p, Basis.from_scale(Vector3(1, 0.4, 1)))
			_put("flake" if way else "star", p - Vector3(0, 0.62, 0), face * 0.34); _shine(p - Vector3(0, 0.62, 0), 0.6, WHITE if way else WARM)
	var g := w.map.height((s[0].x + s[1].x) * 0.5, (s[0].y + s[1].y) * 0.5, s[2], 1.5)
	if not is_nan(g): _light(World.to_godot((s[0].x + s[1].x) * 0.5, (s[0].y + s[1].y) * 0.5, g), minf(6.5, a3.distance_to(b3) * 0.45), WARM * 0.6)
## Fir and a ribbon wind round the pole, a bow, and up there a star, a snowflake or a wreath.
func _lamp(q: Array) -> void:
	var at := World.to_godot(q[0], q[1], q[2])
	var dice := hash([q[0], q[1]])
	var u := Vector3(cos(q[4]), 0, -sin(q[4]))       # toward the street
	_put("wrap", at + Vector3(0, 0.75, 0), Basis(Vector3.UP, dice % 6))
	for i in 3: _shine(at + Vector3(0.16 * cos(i * 2.2), 1.15 + i * 0.75, 0.16 * sin(i * 2.2)), 0.34, WARM)
	_put("bow", at + u * 0.2 + Vector3(0, 1.75, 0), Basis(u.cross(Vector3.UP) * -1.0, Vector3.UP, u) * 1.25)
	var p := at + u * 0.62 + Vector3(0, minf(q[3] - 1.5, 4.7), 0)
	# Seen by those who come along the street.
	var face := Basis(u, Vector3.UP, u.cross(Vector3.UP))
	match (dice >> 5) % 5:
		0, 1: _put("star", p, face * 0.55); _shine(p, 1.1, WARM)
		2, 3: _put("flake", p, face * 0.55); _shine(p, 1.1, WHITE)
		4:
			_put("wreath", p, face * 1.05); _shine(p, 0.8, WARM)
			for s: float in [0.0, PI]: _put("bow", p - Vector3(0, 0.42, 0), face.rotated(Vector3.UP, s) * 1.0)
	_put("arm", at + Vector3(0, p.y - at.y + 0.62, 0), Basis(u * 0.7, Vector3.UP, u.cross(Vector3.UP)))
## Cafés and benches.
func _thing(q: Dictionary) -> void:
	var at := World.to_godot(q.x, q.y, q.h)
	var dice := hash([q.x, q.y])
	match q.kind:
		"prop:parasol":
			_put("rim", at + Vector3(0, 2.02, 0), Basis(Vector3.UP, 0.3))
			for i in 8: _shine(at + Vector3(cos(i * TAU / 8.0 + 0.3) * 1.44, 1.94, -sin(i * TAU / 8.0 + 0.3) * 1.44), 0.36, WARM)
			_put("star", at + Vector3(0, 2.86, 0), Basis(Vector3.UP, dice % 6) * 0.2); _shine(at + Vector3(0, 2.86, 0), 0.4, WARM)
			_light(at, 2.3, WARM * 0.5)
		"prop:cafe_table":
			_put("candle", at + Vector3(0, 0.745, 0), Basis(Vector3.UP, dice % 6)); _shine(at + Vector3(0, 0.93, 0), 0.34, WARM)
		_:
			# A bow at one end; now and then somebody forgot a parcel.
			var l := Vector3(cos(q.yaw), 0, -sin(q.yaw)) * (1.0 if dice % 2 else -1.0)
			_put("sprig", at + l * (q.hl - 0.08) + Vector3(0, 0.62, 0), Basis(l.cross(Vector3.UP) * -1.0, Vector3.UP, l))
			if dice % 100 < 22: _put("gift", at + l * -0.35 + Vector3(0, 0.46, 0), Basis(Vector3.UP, dice % 6) * 0.7)
## Parks: strings of bulbs from tree to tree, ribbons round the trunks, snowmen.
func _green(c: Vector2i, w: World) -> void:
	var here: Array = _trees.get(c, [])
	var all := here.duplicate()
	for q: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]: all.append_array(_trees.get(c + q, []))
	for t: Array in here:
		if not t[6]: continue
		# Coloured bulbs on a spiral round the crowns along the streets.
		var at := World.to_godot(t[0], t[1], t[2])
		var ph := fmod(t[0] * 0.37 + t[1] * 0.71, TAU)
		for k in 16:
			var y := (k + 0.5) / 16.0
			var a := ph + y * 3.2 * TAU
			var r: float = t[4] * (0.7 - 0.55 * y if t[5] else sin(PI * (0.18 + 0.75 * y)))
			_shine(at + Vector3(cos(a) * r, t[3] * (0.25 + 0.7 * y if t[5] else 0.42 + 0.5 * y), -sin(a) * r), 0.24, BULBS[(k + int(ph * 9.0)) % 5])
	for i in mini(here.size(), 60):
		var t: Array = here[i]
		if w.map.lawn(t[0], t[1]) < 0.4: continue
		var at := World.to_godot(t[0], t[1], t[2])
		if t[3] > 4.0 and hash([t[0], t[1]]) % 3 and not t[5]:
			var u := Vector2.from_angle(hash([t[1], t[0]]) % 6)
			_put("band", at + Vector3(0, 1.35, 0), Basis.from_scale(Vector3.ONE * clampf(t[3] / 9.0, 0.7, 1.3)))
			_put("bow", at + Vector3(u.x, 0, u.y) * 0.3 * clampf(t[3] / 9.0, 0.7, 1.3) + Vector3(0, 1.42, 0), Basis(Vector3.UP.cross(Vector3(u.x, 0, u.y)), Vector3.UP, Vector3(u.x, 0, u.y)) * 1.5)
		if t[5]:                   # a fir: baubles all over it, a star on top
			for k in 14:
				var y := (k + 0.5) / 14.0
				var r: float = t[4] * 0.55 * (1.0 - 0.8 * y)
				_put("ball", at + Vector3(cos(k * 2.4) * r, t[3] * (0.22 + 0.7 * y), sin(k * 2.4) * r), Basis.from_scale(Vector3.ONE * 1.3), Color(fmod(k * 0.37, 1.0), 0, 0, 0))
			_put("star", at + Vector3(0, t[3] + 0.25, 0), Basis(Vector3.UP, 1.0) * 0.4); _shine(at + Vector3(0, t[3] + 0.25, 0), 0.9, WARM)
		var best := {}
		var least := 14.0
		for k in range(i + 1, all.size()):
			var o: Array = all[k]
			var d := Vector2(o[0] - t[0], o[1] - t[1]).length()
			if d > 4.5 and d < least and absf(o[2] - t[2]) < 1.5 and not o[5] and not t[5]: least = d; best = { "o": o }
		if best.is_empty() or w.map.near_lane((t[0] + best.o[0]) * 0.5, (t[1] + best.o[1]) * 0.5, 3.0) >= 0: continue
		_hang("bulbs", at + Vector3(0, minf(3.4, t[3] * 0.5), 0), World.to_godot(best.o[0], best.o[1], best.o[2] + minf(3.4, best.o[3] * 0.5)), least * 0.06, 1.3, 0.5)
	var men := 0
	for i in 5:
		var x := (c.x + _dice.randf()) * CELL
		var y := (c.y + _dice.randf()) * CELL
		var yaw := _dice.randf() * TAU
		if men >= 1 or _gone.has(_key(x, y)) or w.map.lawn(x, y) < 1.6 or w.map.wet(x, y): continue
		var h := w.map.height(x, y, 0.0, 60.0)
		if is_nan(h) or w.map.blocked(x, y, h, 1.9, 0.8, 0.9) or all.any(func(t: Array) -> bool: return Vector2(t[0] - x, t[1] - y).length() < 1.6): continue
		men += 1
		_put("snowman", World.to_godot(x, y, h), Basis(Vector3.UP, yaw) * _size * _dice.randf_range(0.85, 1.1))
		_stand.append(Vector4(x, y, h, 0.6))
## Room for a tree of ten metres: near shops if possible, else on a meadow. No streets, rails or people's way.
func _find_square(b: Vector2i, w: World) -> Variant:
	var r := RandomNumberGenerator.new()
	r.seed = hash([b.x, b.y, "tree"])
	var best: Variant = null
	var most := 0.0
	for i in 90:
		var x := (b.x + r.randf_range(0.08, 0.92)) * BIG
		var y := (b.y + r.randf_range(0.08, 0.92)) * BIG
		var h := w.map.height(x, y, 0.0, 60.0)
		if is_nan(h) or w.map.wet(x, y) or w.map.near_lane(x, y, 9.0) >= 0: continue
		if not absf(w.map.height(x, y, h + 200.0, 0.8) - h) < 2.0: continue      # under a roof, or a roof
		var free := true
		var shops := 0
		var c := Vector2i(floori(x / CELL), floori(y / CELL))
		for k in 13:
			var a := k * TAU / 6.0
			var d := 0.0 if k == 12 else 2.4 if k < 6 else 4.8
			var g := w.map.height(x + cos(a) * d, y + sin(a) * d, h, 1.0)
			if w.map.blocked(x + cos(a) * d, y + sin(a) * d, h) or is_nan(g) or absf(g - h) > 0.35: free = false; break
		if not free or w.map.has_method("near_rail") and w.map.near_rail(x, y, 6.0): continue
		for p in range(-1, 2): for q in range(-1, 2):
			var e := c + Vector2i(p, q)
			for t: Array in _trees.get(e, []): if Vector2(t[0] - x, t[1] - y).length() < 3.4 + t[4]: free = false
			for t: Dictionary in _things.get(e, []): if Vector2(t.x - x, t.y - y).length() < 4.0: free = false
			for t: Dictionary in _shops.get(e, []): if Vector2(t.x - x, t.y - y).length() < 45.0: shops += 1
		if not free: continue
		var worth := minf(shops, 6.0) + (1.0 if w.map.lawn(x, y) > 3.0 else 0.0)
		if worth > most: most = worth; best = Vector3(x, y, h)
	return best
func _big_tree(q: Vector3, w: World) -> void:
	var at := World.to_godot(q.x, q.y, q.z)
	_put("tree", at)
	if not _posts.has(q) and w.map.has_method("drop_posts"): _posts[q] = true; w.map.add_post(q.x, q.y, 0.9)
	for i in 120:
		var t := (i + 0.5) / 120.0
		var a := i * 2.39996
		var p := _on_tree(t, a, 1.03)
		if i % 4 == 0: _put("ball", at + p, Basis.from_scale(Vector3.ONE * 2.0), Color(fmod(i * 0.23, 1.0), 0, 0, 0))
		else: _shine(at + p, 0.42, WARM if i % 3 else BULBS[i % 5])
	_put("star", at + Vector3(0, 10.9, 0), Basis(Vector3.UP, 0.6) * 0.95); _put("star", at + Vector3(0, 10.9, 0), Basis(Vector3.UP, 0.6 + PI / 2) * 0.95); _shine(at + Vector3(0, 10.9, 0), 2.6, WARM)
	_light(at, 7.5, WARM * 0.8)
	for i in 9:
		var a := i * 0.698 + 0.2
		var d := 2.7 + 0.5 * (i % 3)
		var g := Vector2(q.x + cos(a) * d, q.y + sin(a) * d)
		if _gone.has(_key(g.x, g.y)): continue
		_put("gift", World.to_godot(g.x, g.y, q.z), Basis(Vector3.UP, a * 3.0) * (1.0 + 0.5 * (i % 3)))
		_stand.append(Vector4(g.x, g.y, q.z, 0.4))
## On the outside of the big tree, t of its height up.
static func _on_tree(t: float, a: float, k: float) -> Vector3:
	var y := 1.2 + 9.0 * pow(t, 1.25)
	var r := 3.3 * (1.0 - (y - 1.0) / 9.8) * k
	return Vector3(cos(a) * r, y, sin(a) * r)

# ---------- the other festivals ----------
## Something of the theme, which hangs or stands there; k: its half height or so. What has no colour of its own gets one.
func _piece(kind: String, at: Vector3, b: Basis, k: float, dice: int) -> void:
	var tint := Color.WHITE
	match kind:
		"egg", "lantern": tint = P[posmod(dice, 6)] if event != "halloween" else Color(0.85, 0.25, 0.02)
		"leaf": tint = FestiveMeshes.AUTUMN[posmod(dice, 5)]
		"star", "flake": k *= 1.1
	_put(kind, at, b * k, Color(-1, 0, 0, 0), tint)
	if kind in ["star", "flake", "lantern", "jack", "clock"]: _shine(at, k * 1.9, tint.lerp(_t.shine, 0.6) if kind == "lantern" else _t.shine)
## A strand of the theme. Returns points on it, one per metre.
func _line(kind: String, a: Vector3, b: Vector3, sag: float, thick := 1.0, light := 0.3) -> PackedVector3Array:
	if kind == "bulbs": return _hang("bulbs", a, b, sag, thick, light)
	var n := maxi(1, roundi(a.distance_to(b)))
	var pts := PackedVector3Array()
	for i in n + 1: var t := float(i) / n; pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	for i in n:
		var d := pts[i + 1] - pts[i]
		var z := d.normalized().cross(Vector3.UP).normalized()
		if z.length_squared() < 0.5: z = Vector3.BACK
		if kind == "lantern":
			_put("bulbs", pts[i], Basis(d, z.cross(d.normalized()), z))
			if i % 3 == 1: _piece("lantern", pts[i] - Vector3(0, 0.3, 0), Basis(), 0.24, i)
		else: _put(kind, pts[i], Basis(d, z.cross(d.normalized()) * thick, z * thick), Color(-1, 0, 0, 0), _t.tints[i % _t.tints.size()])
		if light > 0.0: _shine((pts[i] + pts[i + 1]) * 0.5, light, _t.shine)
	return pts
func _string(key: Vector2i, a: Vector3, b: Vector3, across: Vector3, s: Array, w: World) -> void:
	var pts := _line(_t.strand, a + across * 0.05, b - across * 0.05, a.distance_to(b) * 0.055, 1.25, 0.34)
	var face := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	var m := pts.size() / 2
	for i in range(1, pts.size() - 1):
		var mid := i == m
		if not mid and absi(i - m) % 3 != 0: continue
		var k := 0.8 if mid else 0.34
		var kind: String = _t.hang[0 if mid else 1 + (absi(i - m) / 3) % 2]
		_put("cord", pts[i], Basis.from_scale(Vector3(1, k * 0.6, 1)))
		_piece(kind, pts[i] - Vector3(0, k * 1.5, 0), face, k, i + key.x)
	var g := w.map.height((s[0].x + s[1].x) * 0.5, (s[0].y + s[1].y) * 0.5, s[2], 1.5)
	if not is_nan(g): _light(World.to_godot((s[0].x + s[1].x) * 0.5, (s[0].y + s[1].y) * 0.5, g), minf(6.5, a.distance_to(b) * 0.45), _t.shine * 0.55)
## A shop: a strand along the sign and down its sides, something in the window, something beside the door.
func _front(it: Dictionary, w: World) -> void:
	var dice := hash([it.x, it.y, event])
	_garland(it, w)
	if dice % 100 >= 80: return
	var k := _size
	var out := Vector3(it.nx, 0, -it.ny)
	var side := Vector3.UP.cross(out)
	var face := Basis(side, Vector3.UP, out)
	var at := World.to_godot(it.x, it.y, it.h)
	var half: float = it.W * 0.5 * k
	var top: float = (3.12 + it.H) * k + 0.08
	var a := at + side * -half + out * 0.2 + Vector3(0, top, 0)
	var b := at + side * half + out * 0.2 + Vector3(0, top, 0)
	_line(_t.strand, a, b, 0.0, 0.9 * k)
	if _t.strand != "flags": for e: Vector3 in [a, b]: _line(_t.strand, e, e - Vector3(0, (it.H + 0.35) * k, 0), 0.0, 0.7 * k, 0.0)
	var n := clampi(roundi(half * 1.4 / k), 1, 6)
	if (dice >> 8) % 3:
		for i in n:
			var p := at + side * (-half + (i + 0.5) * half * 2.0 / n) + out * 0.2 + Vector3(0, (2.66 - 0.26 * ((i * 5 + dice) % 3)) * k, 0)
			_put("cord", Vector3(p.x, at.y + 3.05 * k, p.z), Basis.from_scale(Vector3(1, at.y + 3.05 * k - p.y - 0.12 * k, 1)))
			_piece(_t.hang[(i + dice) % 3], p, face, 0.19 * k, i + dice)
	if (dice >> 12) % 100 < 55:
		for s: float in [-1.0, 1.0]:
			var p := at + side * s * (half + 0.2 * k) + out * 0.55 * k
			if _gone.has(_key(p.x, -p.z)) or w.map.near_lane(p.x, -p.z, 1.6) >= 0: continue
			_put(_t.door, p, Basis(Vector3.UP, atan2(out.x, out.z) + 0.35 * s) * k)
			if _t.door == "jacks": _shine(p + Vector3(0, 0.3 * k, 0) + out * 0.25, 1.1 * k, _t.shine)
			_stand.append(Vector4(p.x, -p.z, it.h, 0.35))
	if (dice >> 20) % 2: _light(at + out * 1.6, 2.6, _t.shine * 0.45)
func _post(q: Array) -> void:
	var at := World.to_godot(q[0], q[1], q[2])
	var dice := hash([q[0], q[1]])
	var u := Vector3(cos(q[4]), 0, -sin(q[4]))
	_put("coil", at + Vector3(0, 0.6, 0), Basis(Vector3.UP, dice % 6), Color(-1, 0, 0, 0), _t.coil)
	if dice % 5 == 0: return
	var p := at + u * 0.62 + Vector3(0, minf(q[3] - 1.5, 4.6), 0)
	_piece(_t.sign, p, Basis(u, Vector3.UP, u.cross(Vector3.UP)), 0.46, dice >> 4)
	_put("arm", at + Vector3(0, p.y - at.y + 0.62, 0), Basis(u * 0.7, Vector3.UP, u.cross(Vector3.UP)))
func _seat(q: Dictionary) -> void:
	var at := World.to_godot(q.x, q.y, q.h)
	var dice := hash([q.x, q.y])
	match q.kind:
		"prop:parasol":
			_put("fringe", at + Vector3(0, 2.06, 0), Basis(Vector3.UP, 0.3), Color(-1, 0, 0, 0), _t.tints[0] if _t.strand == "flags" or _t.strand == "paper" else _t.coil)
			for i in 8: _shine(at + Vector3(cos(i * TAU / 8.0 + 0.3) * 1.44, 1.94, -sin(i * TAU / 8.0 + 0.3) * 1.44), 0.3, _t.shine)
			_light(at, 2.3, _t.shine * 0.45)
		"prop:cafe_table":
			if event in ["halloween", "thanks"]: _piece("jack" if event == "halloween" else "jack0", at + Vector3(0, 0.84, 0), Basis(Vector3.UP, dice % 6), 0.12, 0)
			else: _put("tealight", at + Vector3(0, 0.745, 0), Basis(), Color(-1, 0, 0, 0), _t.coil); _shine(at + Vector3(0, 0.88, 0), 0.3, _t.shine)
		_:
			var l := Vector3(cos(q.yaw), 0, -sin(q.yaw)) * (1.0 if dice % 2 else -1.0)
			if dice % 100 < 35 and event in ["halloween", "thanks", "easter"]: _piece({ "halloween": "jack", "thanks": "jack0", "easter": "egg" }[event], at + l * -0.35 + Vector3(0, 0.6, 0), Basis(l.cross(Vector3.UP) * -1.0, Vector3.UP, l), 0.16, dice)
func _park(c: Vector2i, w: World) -> void:
	var here: Array = _trees.get(c, [])
	var all := here.duplicate()
	for q: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]: all.append_array(_trees.get(c + q, []))
	for i in mini(here.size(), 60):
		var t: Array = here[i]
		var dice := hash([t[0], t[1]])
		var at := World.to_godot(t[0], t[1], t[2])
		if t[3] > 4.0 and not t[5] and dice % 3 == 0: _put("band2", at + Vector3(0, 1.3, 0), Basis.from_scale(Vector3.ONE * clampf(t[3] / 9.0, 0.7, 1.3)), Color(-1, 0, 0, 0), _t.coil)
		# Eggs, leaves and lanterns in the lower branches.
		if not t[5] and t[3] > 4.0 and dice % 2 and event != "thanks":
			for j in 5:
				var a := j * TAU / 5.0 + dice % 6
				_piece(_t.hang[1], at + Vector3(cos(a) * t[4] * 0.8, t[3] * (0.42 + 0.05 * (j % 3)), sin(a) * t[4] * 0.8), Basis(Vector3.UP, a), 0.2, j + dice)
		if w.map.lawn(t[0], t[1]) < 0.4: continue
		var best: Array = []
		var least := 14.0
		for j in range(i + 1, all.size()):
			var o: Array = all[j]
			var d := Vector2(o[0] - t[0], o[1] - t[1]).length()
			if d > 4.5 and d < least and absf(o[2] - t[2]) < 1.5 and not o[5] and not t[5]: least = d; best = o
		if best.is_empty() or w.map.near_lane((t[0] + best[0]) * 0.5, (t[1] + best[1]) * 0.5, 3.0) >= 0: continue
		_line(_t.lawn, at + Vector3(0, minf(3.4, t[3] * 0.5), 0), World.to_godot(best[0], best[1], best[2] + minf(3.4, best[3] * 0.5)), least * 0.06, 1.3, 0.4)
	if _t.figure == "": return
	for i in 6:
		var x := (c.x + _dice.randf()) * CELL
		var y := (c.y + _dice.randf()) * CELL
		var yaw := _dice.randf() * TAU
		if _gone.has(_key(x, y)) or w.map.lawn(x, y) < 1.6 or w.map.wet(x, y): continue
		var h := w.map.height(x, y, 0.0, 60.0)
		if is_nan(h) or w.map.blocked(x, y, h, 1.9, 0.8, 0.9) or all.any(func(t: Array) -> bool: return Vector2(t[0] - x, t[1] - y).length() < 2.0): continue
		_put(_t.figure, World.to_godot(x, y, h), Basis(Vector3.UP, yaw) * _size * _dice.randf_range(0.9, 1.15)); _stand.append(Vector4(x, y, h, 0.6))
		if _t.figure != "bunny": _light(World.to_godot(x, y, h), 1.8, _t.shine * 0.6 if _t.figure == "scarecrow" else Color(0.15, 0.6, 0.12))
		return
func _big_thing(q: Vector3, w: World) -> void:
	var at := World.to_godot(q.x, q.y, q.z)
	var yaw := (hash([q.x, q.y]) % 8) * PI / 4.0
	_put(_t.big, at, Basis(Vector3.UP, yaw))
	if not _posts.has(q) and w.map.has_method("drop_posts"): _posts[q] = true; w.map.add_post(q.x, q.y, _t.foot)
	_light(at, 7.5, _t.shine * 0.8)
	if event == "halloween": _shine(at + Vector3(sin(yaw) * 2.2, 1.6, cos(yaw) * 2.2), 1.5, _t.shine)
	elif event == "newyear": _shine(at + Vector3(0, 9.9, 0), 2.6, _t.shine); for i in 4: _shine(at + Basis(Vector3.UP, yaw + i * PI / 2.0) * Vector3(0, 7.6, 1.1), 1.8, _t.shine)
	elif event in ["fair", "carnival", "midsummer"]:
		# Bulbs in a wide ring, on poles nobody has to look for: the strings end at the thing itself.
		var high: float = { "fair": 4.6, "carnival": 3.2, "midsummer": 5.6 }[event]
		var wide: float = 4.4 if event == "fair" else 3.4
		for i in 6:
			var a := i * TAU / 6.0 + 0.3
			var foot := Vector2(q.x + cos(a) * wide, q.y + sin(a) * wide)
			if _gone.has(_key(foot.x, foot.y)): continue
			var p := World.to_godot(foot.x, foot.y, q.z)
			_put("coil", p, Basis.from_scale(Vector3(0.5, 1.1, 0.5)), Color(-1, 0, 0, 0), _t.coil); _put("cord", p + Vector3(0, 2.9, 0), Basis.from_scale(Vector3(5, 2.9, 5)))
			_line("bulbs", p + Vector3(0, 2.85, 0), at + Vector3(0, high, 0), 0.25, 1.0, 0.4)

# ---------- drawing ----------
func _show() -> void:
	var all := {}
	for c in _near:
		for k: String in _cells.get(c, {}):
			var far: int = _ring.get(c, 0) if not k in ["glow", "pool"] else 0
			if far == 2 and k in TRIFLE: continue
			var to := k + "@1" if far else k
			var a: PackedFloat32Array = all.get(to, PackedFloat32Array())
			a.append_array(_cells[c][k]); all[to] = a
	# Shapes are made when the first of them is needed.
	for k: String in all: if not _pools.has(k): _add(k, FestiveMeshes.one(k.get_slice("@", 0), "@" in k), _paint, k.get_slice("@", 0) in SHADES)
	for k: String in _pools:
		var mm: MultiMesh = _pools[k].multimesh
		var a: PackedFloat32Array = all.get(k, PackedFloat32Array())
		@warning_ignore("integer_division")
		var n := a.size() / 20
		if n > mm.instance_count: mm.instance_count = n + n / 4 + 16
		mm.visible_instance_count = n
		if n == 0: continue
		a.resize(mm.instance_count * 20)
		mm.buffer = a
	var old := _stand
	_stand = []
	for q in old: if Vector2i(floori(q.x / CELL), floori(q.y / CELL)) in _near and not _gone.has(_key(q.x, q.y)) and not q in _stand: _stand.append(q)
func count(kind: String) -> int: return [kind, kind + "@1"].reduce(func(n: int, k: String) -> int: return n + (_pools[k].multimesh.visible_instance_count if _pools.has(k) else 0), 0)
func _make() -> void:
	_paint = Materials.shader("festive")
	_glow = Materials.shader("festive_glow", { "map": Materials.texture("glow_spot") }); _glow.render_priority = 6
	_pool = Materials.shader("glow", { "map": Materials.texture("glow_spot"), "lift": 0.05 }); _pool.render_priority = 3
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_add("glow", quad, _glow, false)
	_add("pool", World.flat_quad(), _pool, false)
func _add(kind: String, mesh: Mesh, mat: Material, shade: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true; mm.use_custom_data = true      # unset, OpenGL takes any colour
	mm.mesh = mesh
	var o := MultiMeshInstance3D.new()
	o.name = kind; o.multimesh = mm; o.material_override = mat
	o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o); _pools[kind] = o
