class_name Metro
extends RefCounted
## The underground as mapped: platforms get a hall, a level above them with stairs down to every
## platform, and passages to the entrances; tracks get tunnels. This works out the plan, the kit
## (rooms.gd) builds it. Levels lie 8 m apart, by the layer of the map.

const TOP := -60.0                 # platforms of layer -1
const LEVEL := 8.0
const UP := 3.9                    # the level above, over the platforms
const BED := 0.95                  # platforms over the tracks
const TUBE := 2.35                 # half a tunnel
const GAP := 1.5                   # from the middle of the track to the platform
const REACH := 130.0
const LOOK_HALL := ["slabs", "tiles", "cap"]
const LOOK_UP := ["slabs", "tiles_green", "cap"]
const LOOK_TUBE := ["ballast", "concrete", "cap"]

var plan := Rooms.Plan.new()
var stations: Array[Dictionary] = []            # { name, z, storey, platforms: [{ poly, at, dir, half, len }], u, at (middle of the upper level), long, wide }
var tracks: Array[PackedVector3Array] = []      # joined, with their height
var doors: Array[Dictionary] = []  # { x, y, h, bx, by, bh, yaw, name, well }: well: { x, y, h, yaw, len, deep } or null
var lines: Array[PackedVector2Array] = []
var spots := PackedVector3Array()  # where something may lie
var escalators: Array[Array] = []  # [top, end, width]: each a pair, with traffic on the usual side
var _blocks: Array = []            # stairs and flights: [middle, yaw, half length, half width, storey]

static func _layer(q: Dictionary) -> int: return clampi(-int(q.get("layer", -1.0)), 1, 4)
static func _z(layer: int) -> float: return TOP - LEVEL * (layer - 1)

## False: nothing here that could be called an underground.
func design(below: Array, wells: Array, gates: Array) -> bool:
	var rails: Array = []
	var pads: Array = []
	for q: Dictionary in below:
		var l := PackedVector2Array()
		for i in range(0, q.p.size() - 1, 2): l.append(Vector2(q.p[i], q.p[i + 1]))
		if l.size() < 2: continue
		if q.kind == "rail": rails.append([l, _layer(q)])
		elif q.kind == "platform":
			var poly := PackedVector2Array()
			var o: Array = q.get("outline", [])
			for i in range(0, o.size() - 1, 2): poly.append(Vector2(o[i], o[i + 1]))
			if poly.size() > 3 and poly[0].distance_to(poly[-1]) < 0.1: poly.remove_at(poly.size() - 1)
			if poly.size() < 4 or absf(_area(poly)) < 60.0:
				var w := Geometry2D.offset_polyline(l, float(q.r), Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
				if w.is_empty(): continue
				poly = w[0]
			pads.append({ "poly": poly, "layer": _layer(q), "name": q.get("name", "") })
	if rails.is_empty(): return false
	# The layer of a platform is that of the tracks beside it, whatever the map says.
	for p: Dictionary in pads:
		var beside := {}
		for r: Array in rails:
			for i in r[0].size() - 1:
				var a: Vector2 = r[0][i]
				var b: Vector2 = r[0][i + 1]
				for k in maxi(1, ceili(a.distance_to(b) / 8.0)):
					var c := a.lerp(b, k / ceilf(a.distance_to(b) / 8.0))
					if absf(c.x - p.poly[0].x) < 260.0 and absf(c.y - p.poly[0].y) < 260.0 and not Geometry2D.is_point_in_polygon(c, p.poly) and _near(c, p.poly) < 3.2: beside[r[1]] = beside.get(r[1], 0) + 1
		var most := 3
		for k: int in beside: if beside[k] > most: most = beside[k]; p.layer = k
	_lay_tracks(rails)
	# Stairs far from every mapped platform (it may lie outside the map) get a small station of their own.
	pads += _invent(rails, wells.filter(func(q: Dictionary) -> bool: return not pads.any(func(p: Dictionary) -> bool: return _far(Vector2(q.x, q.y), p.poly) < REACH)), gates if pads.is_empty() else [])
	if pads.is_empty(): return false
	_gather(pads)
	if stations.is_empty(): return false
	_dig()
	for s in stations: _build(s)
	_ways_in(wells, gates)
	return not doors.is_empty()
static func _triangles(p: PackedVector2Array) -> Array:
	var o := []
	var t := Geometry2D.triangulate_polygon(p)
	for i in range(0, t.size() - 2, 3): o.append([p[t[i]], p[t[i + 1]], p[t[i + 2]], absf((p[t[i + 1]] - p[t[i]]).cross(p[t[i + 2]] - p[t[i]])) / 2.0])
	return o
static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return a / 2.0

# ---------- tracks ----------
func _lay_tracks(rails: Array) -> void:
	var ends := {}
	var key := func(p: Vector2) -> Vector2i: return Vector2i((p * 2.0).round())
	for r: Array in rails:
		for p: Vector2 in [r[0][0], r[0][-1]]:
			var k: Vector2i = key.call(p)
			if not ends.has(k): ends[k] = {}
			ends[k][r[1]] = true
	var rest: Array = []
	for r: Array in rails:
		var own := _z(r[1])
		var z := PackedFloat64Array()
		for p: Vector2 in [r[0][0], r[0][-1]]:
			var at: Dictionary = ends[key.call(p)]
			var sum := 0.0
			for k: int in at: sum += _z(k)
			z.append(sum / at.size())
		var l: PackedVector2Array = r[0]
		var total := 0.0
		for i in l.size() - 1: total += l[i].distance_to(l[i + 1])
		var slope := minf(60.0, total)
		var flat := absf(z[0] - own) < 0.1 and absf(z[1] - own) < 0.1
		var o := PackedVector3Array()
		var s := 0.0
		for i in l.size():
			var n := 1 if i == l.size() - 1 or flat else maxi(1, ceili(l[i].distance_to(l[i + 1]) / 15.0))
			for k in n:
				var p := l[i] if k == 0 else l[i].lerp(l[i + 1], float(k) / n)
				if k or i: s += p.distance_to(Vector2(o[-1].x, o[-1].y))
				o.append(Vector3(p.x, p.y, own + (z[0] - own) * maxf(0.0, 1.0 - s / slope) + (z[1] - own) * maxf(0.0, 1.0 - (total - s) / slope)))
		rest.append(o)
	# One line of all pieces that follow each other.
	while rest:
		var l: PackedVector3Array = rest.pop_back()
		var more := true
		while more:
			more = false
			for back in 2:
				var dir := (l[-1] - l[-2]).normalized()
				for q: PackedVector3Array in rest:
					var w := q
					if q[-1].distance_to(l[-1]) < 0.6: w = q.duplicate(); w.reverse()
					if w[0].distance_to(l[-1]) > 0.6 or (w[1] - w[0]).normalized().dot(dir) < 0.8: continue
					rest.erase(q); l.append_array(w.slice(1)); more = true
					break
				l.reverse()
		tracks.append(l)
static func flat(l: PackedVector3Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in l: o.append(Vector2(p.x, p.y))
	return o
static func strip(l: PackedVector2Array, r: float, square := true) -> PackedVector2Array:
	var w := Geometry2D.offset_polyline(l, r, Geometry2D.JOIN_MITER, Geometry2D.END_SQUARE if square else Geometry2D.END_BUTT)
	var best := PackedVector2Array()
	for q in w: if absf(_area(q)) > absf(_area(best)): best = q
	return best
func _dig() -> void:
	for l in tracks:
		lines.append(flat(l))
		# In pieces: a line that comes back to itself would lose its middle.
		var i := 0
		while i < l.size() - 1:
			var j := i + 1
			var turn := 0.0
			var len_ := l[i].distance_to(l[j])
			while j < l.size() - 1 and len_ < 160.0:
				turn += absf(Vector2(l[j].x - l[j - 1].x, l[j].y - l[j - 1].y).angle_to(Vector2(l[j + 1].x - l[j].x, l[j + 1].y - l[j].y)))
				if turn > 2.0: break
				len_ += l[j].distance_to(l[j + 1]); j += 1
			var part := l.slice(i, j + 1)
			var mean := 0.0
			for p in part: mean += p.z / part.size()
			var poly := strip(flat(part), TUBE)
			var bed := part.duplicate()
			for k in bed.size(): bed[k].z -= BED
			if poly.size() > 2: plan.slab(poly, bed, LOOK_TUBE, { "tall": 4.3, "storey": -2 * roundi((TOP - mean) / LEVEL) - 2, "link": true })
			i = j
		# Lamps on the walls, sleepers and rails.
		var s := 0.0
		var next := 4.0
		for k in l.size() - 1:
			var a := l[k]
			var b := l[k + 1]
			var d := Vector2(b.x - a.x, b.y - a.y)
			var len_ := d.length()
			if len_ < 0.05: continue
			while next < s + len_:
				var q := a.lerp(b, (next - s) / len_)
				var side := d.normalized().orthogonal() * 2.1
				plan.lamp("tube", q.x + side.x, q.y + side.y, q.z + 2.1, d.angle() + PI / 2.0, 0.5)
				next += 14.0
			var n := maxi(1, ceili(len_ / 6.6))
			for m in n:
				var q := a.lerp(b, (m + 0.5) / n)
				plan.prop("track", q.x, q.y, q.z - BED, d.angle())
			s += len_

# ---------- stations ----------
## Entrances and tracks, but nobody has mapped a platform: one beside the straightest piece.
func _invent(rails: Array, wells: Array, gates: Array) -> Array:
	var out := []
	for g: Dictionary in wells + gates:
		var at := Vector2(g.x, g.y)
		if out.any(func(o: Dictionary) -> bool: return o.at.distance_to(at) < 160.0): continue
		var best := {}
		var far := 90.0
		for r: Array in rails:
			var l: PackedVector2Array = r[0]
			for i in l.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])
				if l[i].distance_to(l[i + 1]) > 30.0 and c.distance_to(at) < far: far = c.distance_to(at); best = { "a": l[i], "b": l[i + 1], "c": c, "layer": r[1] }
		if best.is_empty(): continue
		var d: Vector2 = (best.b - best.a).normalized()
		var half := minf(35.0, best.a.distance_to(best.b) / 2.0 - 1.0)
		var t := clampf((best.c - best.a).dot(d), half + 1.0, best.a.distance_to(best.b) - half - 1.0)
		var m: Vector2 = best.a + d * t
		var n := d.orthogonal()
		# On the side where no other track runs.
		for r: Array in rails: for i in r[0].size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(m + n * 5.0, r[0][i], r[0][i + 1])
			if c.distance_to(m + n * 5.0) < 4.5 and c.distance_to(m) > 1.5: n = -n; break
		var c := m + n * 4.9
		out.append({ "at": at, "layer": best.layer, "name": g.get("name", ""), "poly": PackedVector2Array([c - d * half - n * 2.2, c + d * half - n * 2.2, c + d * half + n * 2.2, c - d * half + n * 2.2]) })
	return out
func _gather(pads: Array) -> void:
	for p: Dictionary in pads:
		var poly: PackedVector2Array = p.poly
		var a := Vector2.ZERO
		var b := Vector2.ZERO
		for u in poly: for v in poly: if u.distance_to(v) > a.distance_to(b): a = u; b = v
		# Along the long sides, not from corner to corner.
		var dir := Vector2.ZERO
		for i in poly.size():
			var e := poly[(i + 1) % poly.size()] - poly[i]
			if e.length() > dir.length() and absf(e.normalized().dot((b - a).normalized())) > 0.9: dir = e
		dir = (dir if dir else b - a).normalized()
		if dir.dot((b - a)) < 0.0: dir = -dir
		p.dir = dir; p.at = (a + b) / 2.0; p.len = absf((b - a).dot(dir))
		p.half = absf(_area(poly)) / maxf(1.0, p.len) / 2.0
	pads = pads.filter(func(p: Dictionary) -> bool: return p.len > 24.0)
	pads.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.len > b.len)
	for p: Dictionary in pads:
		var home := {}
		for s in stations:
			var u: Vector2 = s.u
			var d: Vector2 = p.at - s.platforms[0].at
			if s.layer != p.layer or absf(p.dir.dot(u)) < 0.92 or absf(d.dot(u.orthogonal())) > 34.0: continue
			var lo: float = maxf(s.lo, d.dot(u) - p.len / 2.0)
			var hi: float = minf(s.hi, d.dot(u) + p.len / 2.0)
			if hi - lo < 26.0: continue
			home = s; s.lo = lo; s.hi = hi
			break
		if home: home.platforms.append(p); home.name = home.name if home.name else p.name
		elif not stations.any(func(s: Dictionary) -> bool: return s.layer == p.layer and s.platforms.any(func(o: Dictionary) -> bool: return Geometry2D.intersect_polygons(o.poly, p.poly).size() > 0)):
			stations.append({ "name": p.name, "layer": p.layer, "z": _z(p.layer), "storey": -2 * int(p.layer), "platforms": [p], "u": p.dir, "lo": -p.len / 2.0, "hi": p.len / 2.0, "stops": [] })

func _build(s: Dictionary) -> void:
	var z: float = s.z
	var u: Vector2 = s.u
	var w := u.orthogonal()
	var o: Vector2 = s.platforms[0].at
	var st: int = s.storey
	var mid: float = (s.lo + s.hi) / 2.0
	var a := INF
	var b := -INF
	var near: Array[PackedVector2Array] = []
	for l in tracks:
		for p: Dictionary in s.platforms:
			var part := _along_platform(l, p, z)
			if part.size() < 2: continue
			near.append(part)
			# As far as the nearest track, and over the gap where it bends away.
			for q in part: p.grow = clampf(minf(p.get("grow", INF), _near(q, p.poly) + GAP - 0.2), 0.6, 5.0)
	for p: Dictionary in s.platforms:
		# The hall over the tracks beside it, then the platform up to them.
		for g: PackedVector2Array in Geometry2D.offset_polygon(p.poly, 6.5, Geometry2D.JOIN_MITER):
			for l in near:
				for q: PackedVector2Array in Geometry2D.intersect_polygons(g, strip(l, TUBE + 0.25)): if q.size() > 2 and not Geometry2D.is_polygon_clockwise(q): plan.level(q, z - BED, ["ballast", "tiles", "cap"], { "ceil": z + 3.4, "storey": st, "link": true })
	for p: Dictionary in s.platforms:
		var big: Array = Geometry2D.offset_polygon(p.poly, p.get("grow", 0.6), Geometry2D.JOIN_MITER)
		p.big = big[0] if big else p.poly
		plan.level(p.big, z, LOOK_HALL, { "ceil": z + 3.4, "storey": st, "yaw": p.dir.angle() })
		for l in near: for q: PackedVector2Array in Geometry2D.intersect_polygons(p.big, strip(l, GAP + 0.6)): if q.size() > 2 and not Geometry2D.is_polygon_clockwise(q): plan.level(q, z, ["tactile", "tiles", "cap"], { "ceil": z + 3.4, "storey": st, "yaw": p.dir.angle() })
		for q: Vector2 in p.big: a = minf(a, (q - o).dot(w)); b = maxf(b, (q - o).dot(w))
	for l in near: plan.level(strip(l, GAP), z - BED, ["ballast", "tiles", "cap"], { "ceil": z + 3.4, "storey": st, "link": true })
	# The level above, across all platforms, and the stairs from its edges.
	a -= 2.5; b += 2.5
	s.at = o + u * mid + w * (a + b) / 2.0; s.wide = b - a; s.long = 9.0
	var room := Rooms.Room.new()
	room.kind = "concourse"; room.at = s.at; room.yaw = w.angle(); room.long = b - a; room.wide = 9.0; room.z = z + UP
	plan.level(room.corners(), z + UP, LOOK_UP, { "tall": 2.9, "storey": st + 1, "yaw": u.angle() })
	s.room = room
	for p: Dictionary in s.platforms:
		# What is left of it beside the tracks.
		var rest: PackedVector2Array = p.big
		for l in near:
			var best := PackedVector2Array()
			for q: PackedVector2Array in Geometry2D.clip_polygons(rest, strip(l, GAP + 0.65)): if absf(_area(q)) > absf(_area(best)): best = q
			if best.size() > 2: rest = best
		var c := Vector2.ZERO
		for t in _triangles(rest): c += (t[0] + t[1] + t[2]) / 3.0 * t[3]
		p.at = c / maxf(0.01, absf(_area(rest))); p.half = absf(_area(rest)) / p.len / 2.0; p.free = rest
		var hall := Rooms.Room.new()
		hall.kind = "platform"; hall.at = p.at; hall.yaw = p.dir.angle(); hall.long = p.len - 2.0; hall.wide = p.half * 2.0 + 1.0; hall.z = z; hall.poly = rest
		var here: Vector2 = o + u * mid + w * ((p.at - o).dot(w) + ((o + u * mid - p.at).dot(p.dir) * p.dir).dot(w))
		var done := false
		for side: float in [1.0, -1.0]:
			var top: Vector2 = here + u * side * 4.5
			var end: Vector2 = top + u * side * 7.4
			var ok := true
			for l: float in [0.0, 4.0, 8.8]: for q: float in [-2.0, 2.0]: ok = ok and Geometry2D.is_point_in_polygon(top + u * side * l + w * q, rest)
			if not ok and (side > 0.0 or done): continue
			_stairs(top, end, 2.4, z + UP, z, st, LOOK_HALL, not done)
			if not done: escalators.append([Vector3(top.x, top.y, z + UP), Vector3(end.x, end.y, z), 2.4])
			done = true
			hall.keep.append([(top + end) / 2.0 + u * side * 0.6, u.angle(), 5.0, 1.3])
			room.keep.append([top - u * side * 0.6, u.angle(), 1.4, 1.3])
		s.stops.append(p.at)
		plan.furnish(hall)
		p.room = hall
		# Its name, hung across, where one gets off.
		for k: float in [-0.3, 0.3]:
			var q := hall.point(k * p.len, 0.0)
			plan.prop("panel", q.x, q.y, z + 2.45, hall.yaw)
			s.get_or_add("signs", []).append([Vector3(q.x, q.y, z + 2.66), hall.yaw])
		for i in 3: spots.append(Vector3(hall.point((i - 1) * p.len * 0.4, 0.9).x, hall.point((i - 1) * p.len * 0.4, 0.9).y, z))
func _along_platform(l: PackedVector3Array, p: Dictionary, z: float) -> PackedVector2Array:
	# The piece of the track that runs beside it.
	var o := PackedVector2Array()
	for i in l.size() - 1:
		if absf(l[i].z - z) > 1.0 and absf(l[i + 1].z - z) > 1.0: continue
		var a := Vector2(l[i].x, l[i].y)
		var b := Vector2(l[i + 1].x, l[i + 1].y)
		var n := maxi(1, ceili(a.distance_to(b) / 4.0))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			var d: Vector2 = q - p.at
			if absf(d.dot(p.dir)) < p.len / 2.0 + 9.0 and absf(d.dot(p.dir.orthogonal())) < p.half + 9.0 and _near(q, p.poly) < 5.2 and (o.is_empty() or o[-1].distance_to(q) > 0.5): o.append(q)
	return o
## m from a platform, 0 on it.
static func _far(q: Vector2, poly: PackedVector2Array) -> float: return 0.0 if Geometry2D.is_point_in_polygon(q, poly) else _near(q, poly)
static func _near(q: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size(): d = minf(d, Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q))
	return d
## From top to end, as a flight that is open to the level above.
func _stairs(top: Vector2, end: Vector2, wide: float, z0: float, z1: float, storey: int, looks: Array, moving := false) -> void:
	var u := (end - top).normalized()
	var w := u.orthogonal() * wide / 2.0
	var poly := PackedVector2Array([top - w, end - w, end + w, top + w])
	var line := PackedVector3Array([Vector3(top.x, top.y, z0), Vector3(end.x, end.y, z1)])
	plan.slab(poly, line, looks, { "tall": 3.6, "storey": storey, "link": true, "rail": true, "steps": true, "bare": true, "ghost": moving })
	plan.slab(poly, line, looks, { "tall": 3.6, "storey": storey + 1, "link": true, "rail": true, "steps": true, "ghost": true })
	_blocks.append([(top + end) / 2.0, u.angle(), top.distance_to(end) / 2.0, wide / 2.0, storey + 1])

# ---------- the ways in ----------
func _ways_in(wells: Array, gates: Array) -> void:
	var ins: Array = []
	for q: Dictionary in wells: ins.append({ "x": q.x, "y": q.y, "h": q.h, "name": q.get("name", ""), "well": q })
	for g: Dictionary in gates:
		if ins.any(func(o: Dictionary) -> bool: return Vector2(o.x - g.x, o.y - g.y).length() < 16.0): continue
		ins.append({ "x": g.x, "y": g.y, "h": 0.0, "name": g.get("name", ""), "well": null })
	# Every station gets one first, then the rest go where they are nearest.
	var pick := func(e: Dictionary, bare: bool, far := REACH) -> Dictionary:
		var best := {}
		for s in stations:
			if bare and s.has("doors"): continue
			# From its platforms: they are long, and the stairs are often at their far end.
			var d := INF
			for p: Dictionary in s.platforms: d = minf(d, _far(Vector2(e.x, e.y), p.poly))
			d += minf(20.0, Vector2(e.x, e.y).distance_to(s.at) * 0.05) + (40.0 if e.name and s.name and e.name != s.name else 0.0)
			if d < far: far = d; best = s
		return best
	ins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.well != null) and b.well == null)
	for bare: bool in [true, false]:
		for e: Dictionary in ins.duplicate():
			var s: Dictionary = pick.call(e, bare)
			if s.is_empty(): continue
			ins.erase(e)
			if e.well and _passage(e, s): s.doors = s.get("doors", 0) + 1
			elif _hatch(e, s): s.doors = s.get("doors", 0) + 1
	# The hole in the street is there: no stairs without an end, however far it is.
	for e: Dictionary in ins: if e.well:
		var s: Dictionary = pick.call(e, false, INF)
		_hatch(e, s); s.doors = s.get("doors", 0) + 1
	for s in stations: plan.furnish(s.room)
## A door that is used with the button: no room for stairs.
func _hatch(e: Dictionary, s: Dictionary) -> bool:
	var at := Vector2(e.x, e.y)
	# With a well the hole in the street is there already; its last step leads where the button would.
	if e.well == null and doors.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.y).distance_to(at) < 14.0): return false
	var r: Rooms.Room = s.room
	var n := int(s.get("hatches", 0))
	if e.well == null and n > 3: return false
	s.hatches = n + 1
	@warning_ignore("integer_division")
	var q := r.point((r.long / 2.0 - 1.0 - fmod(2.5 * (n / 4), maxf(2.5, r.long / 2.0 - 1.0))) * (1 if n % 2 == 0 else -1), 2.6 if n % 4 < 2 else -2.6)
	doors.append({ "x": e.x, "y": e.y, "h": e.h, "bx": q.x, "by": q.y, "bh": s.z + UP, "yaw": e.well.yaw if e.well else r.yaw, "name": e.name if e.name else s.name, "well": e.well, "cut": e.well != null })
	r.keep.append([q, r.yaw, 1.0, 1.0])
	return true
func _free(a: Vector2, b: Vector2, storey: int, wide: float) -> bool:
	var me := [(a + b) / 2.0, (b - a).angle(), a.distance_to(b) / 2.0, wide]
	for k: Array in _blocks: if k[4] == storey and not Rooms.Plan._apart(k, me): return false
	return true
## The flight goes on below the street, and a passage to the station.
func _passage(e: Dictionary, s: Dictionary) -> bool:
	var q: Dictionary = e.well
	var z: float = s.z + UP
	var d := Vector2.from_angle(q.yaw)
	var top := Vector2(q.x, q.y)
	var foot: Vector2 = top + d * q.len
	var st: int = int(s.storey) + 1
	var from := foot + d * 1.6
	var u: Vector2 = s.u
	var w := u.orthogonal()
	var to: Vector2 = s.at
	var rel := (from - to)
	var ends := [w * (s.wide / 2.0), -w * (s.wide / 2.0)]
	ends.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(rel) < b.distance_to(rel))
	var me := [(top - d * 1.6 + foot) / 2.0, d.angle(), q.len / 2.0 + 0.8, q.wide / 2.0 + 0.2]
	if not Rooms.Plan._apart(me, [to, u.angle(), 4.5, s.wide / 2.0]): return false
	for k: Array in _blocks: if k[4] == st and not Rooms.Plan._apart(k, me): return false
	var way := PackedVector2Array()
	for shift: float in [0.0, 5.0, -5.0, 9.0, -9.0]:
		for end: Vector2 in ends:
			var out := end + end.normalized() * 1.9
			var hop := from + d.orthogonal() * shift
			for mode in 4:
				var l := PackedVector2Array([from])
				if shift: l.append(hop)
				var h := hop - to
				if mode == 0: l.append(to + end * 0.6)
				elif mode == 1: l.append(to + u * h.dot(u) + out); l.append(to + out)
				elif mode == 2: l.append(to + w * h.dot(w)); l.append(to + end * 0.6)
				else: l.append(to + out + u * signf(h.dot(u)) * 14.0 ); l.append(to + out)
				l.append(to + end * 0.5)
				var ok := true
				var len_ := 0.0
				for i in l.size() - 1:
					len_ += l[i].distance_to(l[i + 1])
					# The own flight is not in the way of what starts at its foot, unless it leads back.
					ok = ok and (l[i].distance_to(l[i + 1]) < 0.3 or _free(l[i], l[i + 1], st, 1.95) and (i == 0 and (l[1] - l[0]).dot(d) > -0.3 or i > 0 and Rooms.Plan._apart(me, [(l[i] + l[i + 1]) / 2.0, (l[i + 1] - l[i]).angle(), l[i].distance_to(l[i + 1]) / 2.0, 1.9])))
				if ok and len_ < 190.0: way = l; break
			if way: break
		if way: break
	if way.is_empty(): return false
	var clean := PackedVector2Array()
	for p in way: if clean.is_empty() or clean[-1].distance_to(p) > 0.4: clean.append(p)
	for i in clean.size() - 1:
		var r := Rooms.Room.new()
		var g := (clean[i + 1] - clean[i]).normalized()
		r.kind = "corridor"; r.at = (clean[i] + clean[i + 1]) / 2.0; r.yaw = g.angle(); r.long = clean[i].distance_to(clean[i + 1]) + 3.6; r.wide = 3.6; r.z = z
		plan.slabs.push_front({ "poly": r.corners(), "line": PackedVector3Array([Vector3(0, 0, z)]), "floor": Rooms.look("slabs"), "wall": Rooms.look("tiles_green"), "cap": Rooms.look("cap"), "top": Rooms.look("concrete"), "tall": 2.8, "storey": st, "yaw": r.yaw })
		# Furniture keeps away from where passages meet.
		for c: Vector2 in [clean[i], clean[i + 1]]: r.keep.append([c, r.yaw, 2.2, 2.2])
		r.long -= 3.6
		if r.long > 3.0: plan.furnish(r)
		else: plan.lamp("tube", r.at.x, r.at.y, z + 2.7, r.yaw + PI / 2.0)
		s.room.keep.append([clean[i + 1], r.yaw, 2.4, 1.9])
		lines.append(PackedVector2Array([clean[i], clean[i + 1]]))
		if i % 2 == 0: spots.append(Vector3(r.at.x, r.at.y, z))
	var wide: Vector2 = d.orthogonal() * q.wide / 2.0
	var high: float = z + q.deep
	var opt := { "tall": 3.0, "storey": st, "link": true, "rail": true, "steps": true }
	plan.slab(PackedVector2Array([top - wide, foot - wide, foot + wide, top + wide]), PackedVector3Array([Vector3(top.x, top.y, high), Vector3(foot.x, foot.y, z)]), LOOK_UP, opt)
	plan.level(PackedVector2Array([top - d * 1.6 - wide, top - wide, top + wide, top - d * 1.6 + wide]), high, LOOK_UP, { "tall": 2.6, "storey": st, "link": true })
	plan.lamp("tube", foot.x, foot.y, z + 2.7, q.yaw)
	var x := foot + d * 0.3
	plan.prop("exit", x.x, x.y, z + 2.2, q.yaw)
	_blocks.append(me + [st])
	doors.append({ "x": q.x, "y": q.y, "h": q.h, "bx": foot.x + d.x, "by": foot.y + d.y, "bh": z, "yaw": q.yaw, "name": e.name if e.name else s.name, "well": q, "high": high })
	return true
