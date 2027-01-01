class_name House
extends RefCounted
## The ground floor of a building, drawn up from a "house" in assets/rooms.json: a rectangle that is
## cut into rooms, and cut again, until every piece has a kind. Every room gets one door, to the
## corridor if it touches one. The same door always leads to the same rooms.
## A cut: { cut: deep | wide, at: [m from the front or, below 0, from the back; below 1: a share],
## of: [rooms or cuts] }, or { cut, every: m, of } for a row of rooms.

const DEPTH := -46.0               # above the underground, below the streets
const DOOR := 1.06
const GAP := 0.1                   # half of a wall
const TALL := 3.0

var kind := ""
var data: Dictionary
var plan := Rooms.Plan.new()
var rooms: Array[Rooms.Room] = []  # the first is the one with the way out
var spec: Array[Dictionary] = []   # of each: its entry in "kinds"
var links: Array[Vector2] = []     # doors between rooms
var at := Vector2.ZERO             # the way out
var inward := 0.0                  # the direction from there
var k := 1.0                       # everything here is made for people of this size
var way := AStarGrid2D.new()
var _cells: Array[Array] = []      # [u0, u1, v0, v1, kind] in metres before `k`

## With a different throw of the dice where furniture stands in the way.
static func make(name: String, door: Vector2, yaw: float, salt: int) -> House:
	var best: House = null
	var least := 1000
	for i in 8:
		var h := House.new(name, door, yaw, salt + i * 1013)
		h.chart()
		var bad := 0
		for r in h.rooms.size(): if h.spot(r) == Vector2.INF: bad += 1
		if h.desk().is_empty(): bad += 2
		if bad < least: best = h; least = bad
		if bad == 0: break
	return best
func _init(name: String, door: Vector2, yaw: float, salt: int) -> void:
	if name == "": return           # a Mall makes its own
	Rooms.open()
	kind = name; data = Rooms.data.houses[name]; at = door; inward = yaw; k = Game.size
	plan.unit = k; plan.size = k; plan.rng.seed = salt
	var r := plan.rng
	var wide := r.randf_range(data.wide[0], data.wide[1])
	var deep := r.randf_range(data.deep[0], data.deep[1])
	var side := r.randf_range(0.36, 0.64) * wide
	_cut(data.lay, 0.0, deep, -side, wide - side)
	# The room behind the door comes first.
	var first := _cells.find_custom(func(c: Array) -> bool: return c[0] < 0.01 and c[2] < -0.8 and c[3] > 0.8)
	if first > 0: _cells.push_front(_cells.pop_at(first))
	for c in _cells: _room(c)
	var holes := _doors()
	var yard := PackedVector2Array([point(-0.6, -0.6), point(0.0, -0.6), point(0.0, 0.6), point(-0.6, 0.6)])
	plan.level(_turned(yard), DEPTH, [spec[0].floor, spec[0].wall, "cap_house"], { "tall": 2.3 * k, "yaw": inward })
	_prop("door_out", -0.6, 0.0, 0.0); _prop("mat", 0.45, 0.0, 0.0)
	rooms[0].keep.append([point(1.0, 0.0), inward, 1.1 * k, 0.75 * k])
	for r2 in rooms: plan.furnish(r2)
	_hang(holes)
	plan.work()
func point(u: float, v: float) -> Vector2: return at + Vector2.from_angle(inward) * u * k + Vector2.from_angle(inward + PI / 2) * v * k
func _prop(name: String, u: float, v: float, yaw: float) -> void: var q := point(u, v); plan.prop(name, q.x, q.y, DEPTH, inward + yaw)
static func _turned(p: PackedVector2Array) -> PackedVector2Array:
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	return p

func _cut(q: Variant, u0: float, u1: float, v0: float, v1: float) -> void:
	if q is String: _cells.append([u0, u1, v0, v1, q]); return
	var deep: bool = q.cut == "deep"
	var a := u0 if deep else v0
	var b := u1 if deep else v1
	var marks: Array[float] = [a]
	if q.has("every"):
		var n := maxi(1, floori((b - a) / float(q.every)))
		for i in range(1, n + 1): marks.append(lerpf(a, b, float(i) / n))
	else:
		for m: float in q.at: marks.append(b + m if m < 0.0 else lerpf(a, b, m) if m < 1.0 else marks[-1] + m if marks.size() > 1 else a + m)
		marks.append(b)
	for i in marks.size() - 1:
		var what: Variant = q.of[i % q.of.size()]
		if deep: _cut(what, marks[i], marks[i + 1], v0, v1)
		else: _cut(what, u0, u1, marks[i], marks[i + 1])
## Its walls stand half on this side of the line, except those outside.
func _inner(c: Array) -> Array[float]:
	var o: Array[float] = []
	for i in 4:
		var s := 1.0 if i % 2 == 0 else -1.0
		o.append(c[i] + s * GAP if _cells.any(func(d: Array) -> bool: return absf(d[i ^ 1] - c[i]) < 0.01) else c[i])
	return o
func _room(c: Array) -> void:
	var e := _inner(c)
	var m: Dictionary = Rooms.data.kinds[c[4]]
	plan.level(_turned(PackedVector2Array([point(e[0], e[2]), point(e[1], e[2]), point(e[1], e[3]), point(e[0], e[3])])), DEPTH, [m.floor, m.wall, "cap_house"], { "tall": m.get("tall", TALL) * k, "yaw": inward })
	var r := Rooms.Room.new()
	r.kind = c[4]; r.yaw = inward; r.at = point((e[0] + e[1]) / 2.0, (e[2] + e[3]) / 2.0); r.long = (e[1] - e[0]) * k; r.wide = (e[3] - e[2]) * k; r.z = DEPTH
	rooms.append(r); spec.append(m)
## A tree from the first room: along corridors if possible.
func _doors() -> Array:
	var done: Array[int] = [0]
	var holes: Array = []          # [u, v, deep, the rooms on both sides]
	while done.size() < _cells.size():
		var best := []
		for i in done:
			for j in _cells.size():
				if j in done: continue
				var w := _between(_cells[i], _cells[j])
				if w.is_empty(): continue
				var cost := (0.0 if spec[i].get("hub", false) else 2.0 if i == 0 and spec[j].get("hub", false) else 4.0) - minf(w[3], 3.0) * 0.1 + (3.0 if spec[i].get("hub", false) and i == 0 else 0.0)
				if best.is_empty() or cost < best[0]: best = [cost, j, w, i]
		if best.is_empty(): push_warning("A room without a door: " + kind); break
		done.append(best[1])
		var w: Array = best[2]
		var u: float = w[0]
		var v: float = w[1]
		var deep: bool = w[2]
		var a := Vector2(GAP, DOOR / 2.0) if deep else Vector2(DOOR / 2.0, GAP)
		plan.level(_turned(PackedVector2Array([point(u - a.x, v - a.y), point(u + a.x, v - a.y), point(u + a.x, v + a.y), point(u - a.x, v + a.y)])), DEPTH, [spec[best[3]].floor, spec[best[3]].wall, "cap_house"], { "tall": 2.15 * k, "yaw": inward })
		holes.append([u, v, deep, best[1], best[3]])
		links.append(point(u, v))
		for r: Rooms.Room in [rooms[best[1]], rooms[best[3]]]: r.keep.append([point(u, v), inward if deep else inward + PI / 2, 1.25 * k, 0.6 * k])
	return holes
## A door opens into the room, not into the corridor, and to the side where it hits no wall, no other
## door, nobody's way through one and nobody at a desk. Where none of the four ways is free there is only the frame.
func _hang(holes: Array) -> void:
	var leaves: Array[PackedVector2Array] = []
	var people: Array[Vector2] = []
	for p in posts(): people.append(p.serve); if p.staff != Vector2.INF: people.append(p.staff)
	for h: Array in holes:
		var here := point(h[0], h[1])
		var yaw: float = inward + (0.0 if h[2] else PI / 2)
		var best := []
		for way in 4:
			var turn := yaw + (PI if way > 1 else 0.0)
			var side := 0.48 if way % 2 else -0.48
			var on := func(x: float, y: float) -> Vector2: return here + Vector2(x, y).rotated(turn) * k
			var leaf := PackedVector2Array([on.call(0.12, side - 0.06), on.call(1.12, side - 0.06), on.call(1.12, side + 0.06), on.call(0.12, side + 0.06)])
			var into := -1
			for i: int in [h[3], h[4]]: if Array(leaf).all(func(q: Vector2) -> bool: return Geometry2D.is_point_in_polygon(q, rooms[i].corners())): into = i
			if into < 0 or leaves.any(func(l: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(l, leaf).is_empty()): continue
			if people.any(func(q: Vector2) -> bool: return q.distance_to(Geometry2D.get_closest_point_to_segment(q, on.call(0.12, side), on.call(1.12, side))) < 0.65 * k): continue
			if holes.any(func(o: Array) -> bool: return o != h and not Geometry2D.intersect_polygons(_way_through(o), leaf).is_empty()): continue
			var cost := (2.0 if spec[into].get("hub", false) else 0.0) + (1.0 if into == 0 else 0.0) - 0.1 * minf(rooms[into].long * rooms[into].wide / 30.0, 5.0)
			if best.is_empty() or cost < best[0]: best = [cost, "door_r" if way % 2 else "door", turn - inward, leaf]
		if best.is_empty(): _prop("doorway", h[0], h[1], yaw - inward)
		else: _prop(best[1], h[0], h[1], best[2]); leaves.append(best[3])
func _way_through(h: Array) -> PackedVector2Array:
	var a := Vector2(0.9, 0.42) if h[2] else Vector2(0.42, 0.9)
	return PackedVector2Array([point(h[0] - a.x, h[1] - a.y), point(h[0] + a.x, h[1] - a.y), point(h[0] + a.x, h[1] + a.y), point(h[0] - a.x, h[1] + a.y)])
## Where two rooms share enough wall for a door: [u, v, whether one goes deeper, how long the wall is].
func _between(a: Array, b: Array) -> Array:
	for deep: bool in [true, false]:
		var i := 0 if deep else 2
		var j := 2 - i
		for s in 2:
			if absf(a[i + s] - b[i + 1 - s]) > 0.01: continue
			var lo := maxf(a[j], b[j]) + 0.25
			var hi := minf(a[j + 1], b[j + 1]) - 0.25
			if hi - lo < DOOR + 0.1: continue
			# Not in the middle, where the furniture of most rooms is.
			var c := lerpf(lo + DOOR / 2.0, hi - DOOR / 2.0, [0.12, 0.5, 0.88][plan.rng.randi() % 3] if hi - lo < 5.0 else [0.2, 0.8][plan.rng.randi() % 2])
			return [a[i + s], c, true, hi - lo] if deep else [c, a[i + s], false, hi - lo]
	return []

# ---------- walking ----------
func chart() -> void:
	var box := Rect2(at, Vector2.ZERO)
	for r in rooms: for q in r.corners(): box = box.expand(q)
	way.cell_size = Vector2.ONE * 0.4 * k
	way.offset = box.position
	way.region = Rect2i(0, 0, ceili(box.size.x / way.cell_size.x) + 1, ceili(box.size.y / way.cell_size.y) + 1)
	way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	way.update()
	for i in way.region.size.x: for j in way.region.size.y:
		var q := way.get_point_position(Vector2i(i, j))
		if not plan.rooms.inside(q.x, q.y, DEPTH, 0.27 * k): way.set_point_solid(Vector2i(i, j))
	# Only what can be reached from the door counts as floor.
	var from := near(point(0.9, 0.0))
	var seen := {}
	var open: Array[Vector2i] = [from]
	seen[from] = true
	while open:
		var c: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if way.region.has_point(n) and not way.is_point_solid(n) and not seen.has(n): seen[n] = true; open.append(n)
	for i in way.region.size.x: for j in way.region.size.y: if not seen.has(Vector2i(i, j)): way.set_point_solid(Vector2i(i, j))
func near(q: Vector2) -> Vector2i:
	var c := Vector2i(((q - way.offset) / way.cell_size).round())
	for r in 7:
		var best := Vector2i(-1, -1)
		var d := INF
		for i in range(-r, r + 1): for j in range(-r, r + 1):
			var n := c + Vector2i(i, j)
			if maxi(absi(i), absi(j)) != r or not way.region.has_point(n) or way.is_point_solid(n): continue
			var e := way.get_point_position(n).distance_squared_to(q)
			if e < d: d = e; best = n
		if best.x >= 0: return best
	return Vector2i(-1, -1)
## The heights only matter where there is more than one floor (Mall).
func path(a: Vector2, b: Vector2, _ha := NAN, _hb := NAN) -> PackedVector2Array:
	var i := near(a)
	var j := near(b)
	return PackedVector2Array() if i.x < 0 or j.x < 0 else way.get_point_path(i, j)
## Nothing but floor between the two.
func clear(a: Vector2, b: Vector2, _ha := NAN, _hb := NAN) -> bool:
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n): var q := a.lerp(b, float(i) / n); if not plan.rooms.inside(q.x, q.y, DEPTH, 0.1): return false
	return true
## Somewhere in a room where one can stand; INF: nowhere.
func spot(room: int, rng: RandomNumberGenerator = null) -> Vector2:
	var r := rooms[room]
	for i in 20:
		var a := rng.randf() if rng else randf()
		var b := rng.randf() if rng else randf()
		var q := r.point((a - 0.5) * r.long, (b - 0.5) * r.wide)
		var c := Vector2i(((q - way.offset) / way.cell_size).round())
		if way.region.has_point(c) and not way.is_point_solid(c): return way.get_point_position(c)
	return Vector2.INF
func floor_at(_q: Vector2, _h: float) -> float: return DEPTH
## Something stands there now that was not in the plan.
func bar(q: Vector2, yaw: float, half: Vector2, _h: float) -> void:
	for i in way.region.size.x: for j in way.region.size.y:
		var o := (way.get_point_position(Vector2i(i, j)) - q).rotated(-yaw)
		if absf(o.x) < half.x and absf(o.y) < half.y: way.set_point_solid(Vector2i(i, j))
## Where one is served: a counter, else a desk or the bed. {}: nowhere.
func desk() -> Dictionary:
	var best := INF
	var o := {}
	for q in posts():
		var c := near(q.serve)
		if c.x < 0 or way.get_point_position(c).distance_to(q.serve) > 1.2 * k: continue
		var d: float = q.serve.distance_to(at) + (100.0 if q.desk else 0.0)
		if d < best: best = d; o = q
	if o: o.serve = way.get_point_position(near(o.serve))
	return o
## Furniture at which somebody sits or serves: { name, at, yaw, staff, serve }.
func posts() -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for name: String in plan.props:
		var d: Dictionary = Rooms.data.props[name]
		if not d.has("serve"): continue
		for q: Array in plan.props[name]:
			var here := Vector2(q[0].x, q[0].y)
			var s := here + Vector2(d.serve[0], d.serve[1]).rotated(q[1]) * k
			var t: Vector2 = here + Vector2(d.staff[0], d.staff[1]).rotated(q[1]) * k if d.has("staff") else Vector2.INF
			o.append({ "name": name, "at": here, "yaw": q[1], "serve": s, "staff": t, "desk": name.begins_with("desk"), "room": rooms.find_custom(func(r: Rooms.Room) -> bool: return absf(r.z - q[0].z) < 1.0 and Geometry2D.is_point_in_polygon(here, r.corners())) })
	return o
