class_name Mall
extends House
## A shopping mall: a hall with two floors, a void in the middle with escalators up to a bridge, shops
## along both sides, and up to four ways out. Nobody knows what the real ones look like inside (the map
## has outlines at best), so this is made up; the same mall always looks the same.
## Lengths are metres for people of full size, u from the front door into the building, v across.

const LONG := 58.0
const HALF := 7.0                  # half the width of the hall
const DEEP := 10.0                 # a shop
const LEVEL := 4.6                 # from floor to floor
const UP := -45.4                  # the upper one: a jump there stays under Below.EDGE
const VOID := 2.8                  # half the width of the hole in the upper floor
const HOLES: Array[Array] = [[7.0, 26.0], [32.0, 51.0]]
const RUN := 8.5                   # an escalator, seen from above
const WIDE := 2.4
const AISLE: Array[float] = [27.3, 30.7]           # to the side doors
const GATE := 3.2                  # a way out
const GLASS := 3.0
const CELL_ := 0.45
const PAD := 19.0                  # of the grid, across
## What a shop sells: kind of place (Places.KINDS), word for its name, kind of room, least width.
const SHOPS: Array[Array] = [
	["food", "MARKET", "market", 10.5], ["store", "HOME", "showroom", 10.5],
	["medic", "+", "pharmacy", 7.0], ["food", "CAFE", "cafe", 7.0], ["clothes", "FASHION", "boutique", 7.0], ["store", "ELECTRO", "electronics", 7.0], ["clothes", "SHOES", "shoes", 7.0],
	["store", "BOOKS", "books", 7.0], ["food", "ICE", "cafe", 7.0], ["store", "GAMES", "arcade", 7.0], ["clothes", "FASHION", "boutique", 7.0], ["store", "PHONES", "electronics", 7.0], ["food", "NOODLES", "cafe", 7.0]]
const UPSTAIRS: Array[Array] = [["jewel", "GOLD", "jeweller", 7.0], ["barber", "HAIR", "barber", 7.0]]

var low := 0.0                     # the height of the ground floor
var shops: Array[Dictionary] = []  # { kind, word, room, side, u (its middle), wide, z, desk, name }
var exits: Array[Dictionary] = []  # { at, yaw (inwards), u, v }
var stairs: Array[Array] = []      # [foot, head]: for those who walk
var escalators: Array[Array] = []  # as Escalator wants them
var ways: Array[AStarGrid2D] = [AStarGrid2D.new(), AStarGrid2D.new()]
var halls := 2                     # so many of the rooms are the hall
var _panes: Array[Array] = []      # [u0, u1, v, z, height, along v]

## ways_out: 1 to 4. The first is the front, then the back, then the sides.
static func build(door: Vector2, yaw: float, salt: int, ways_out := 4) -> Mall:
	var o := Mall.new(door, yaw, salt, ways_out)
	o._grids()
	o._desks()
	return o
func _init(door: Vector2, yaw: float, salt: int, ways_out: int) -> void:
	super("", door, yaw, salt)
	Rooms.open()
	kind = "mall"; at = door; inward = yaw; k = Game.size; low = UP - LEVEL * k
	data = { "light": "#ffe9c8", "guests": 26 }
	plan.unit = k; plan.size = k; plan.rng.seed = salt
	_hall(ways_out)
	_fill()
	_furnish()
	plan.work()
func _box(u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array: return _turned(PackedVector2Array([point(u0, v0), point(u1, v0), point(u1, v1), point(u0, v1)]))
func _slab(u0: float, u1: float, v0: float, v1: float, up: int, looks: Array, tall: float, more := {}) -> void:
	var d := { "tall": tall * k, "yaw": inward, "storey": up }
	d.merge(more, true)
	plan.level(_box(u0, u1, v0, v1), UP if up else low, looks, d)
func local(q: Vector2) -> Vector2: return (q - at).rotated(-inward) / k
func z_of(up: int) -> float: return UP if up else low
func level(h: float) -> int: return 1 if h > (UP + low) / 2.0 else 0
func _hall(ways_out: int) -> void:
	_slab(0, LONG, -HALF, HALF, 0, ["marble", "plaster_dark", "cap_house"], 3.4)
	for b: Array in [[0.0, LONG, -HALF, -VOID], [0.0, LONG, VOID, HALF], [0.0, HOLES[0][0], -VOID, VOID], [HOLES[0][1], HOLES[1][0], -VOID, VOID], [HOLES[1][1], LONG, -VOID, VOID]]:
		_slab(b[0], b[1], b[2], b[3], 1, ["herring", "plaster_dark", "cap_house"], 3.4)
	# The void belongs to both floors: no wall around it, and whoever jumps the rail lands below.
	for h in HOLES:
		plan.level(_box(h[0], h[1], -VOID, VOID), low + 0.005, ["marble", "plaster_dark", ""], { "ceil": UP + 3.4 * k, "storey": 1, "ghost": true, "link": true })
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var top: float = HOLES[0][1] if i == 0 else HOLES[1][0]
		var a := point(top, 0.0); var b := point(top - s * RUN, 0.0)
		plan.slab(_box(minf(top, top - s * RUN), maxf(top, top - s * RUN), -WIDE / 2.0, WIDE / 2.0), PackedVector3Array([Vector3(a.x, a.y, UP), Vector3(b.x, b.y, low)]), ["steel", "steel_dark", ""],
			{ "ceil": UP + 3.4 * k, "storey": 1, "link": true, "rail": true, "steps": true, "ghost": true })
		escalators.append([Vector3(a.x, a.y, UP), Vector3(b.x, b.y, low), WIDE * k])
		stairs.append([point(top - s * (RUN + 0.7), 0.0), point(top + s * 0.6, 0.0)])
		for n in 6:
			var t := (n + 0.5) / 6.0
			for v: float in [-1.0, 1.0]: _wall(top - s * RUN * t, v * (WIDE / 2.0 + 0.06), RUN / 12.0, 0.05, low, UP - LEVEL * k * t + 0.95 * k)
		_wall(top - s * 0.25, 0.0, 0.06, WIDE / 2.0, low, UP - 0.5 * k)
		# Who walks up to it from behind walks round it.
		for v: float in [-1.0, 1.0]: _rail(minf(top, top - s * 0.01), maxf(top, top - s * 0.01) + 0.0, v * (WIDE / 2.0 + 0.06), v * VOID, Vector2(s, 0))
	for h in HOLES:
		for v: float in [-VOID, VOID]: _rail(h[0], h[1], v, v, Vector2(0, signf(v)))
	_rail(HOLES[0][0], HOLES[0][0], -VOID, VOID, Vector2(-1, 0)); _rail(HOLES[1][1], HOLES[1][1], -VOID, VOID, Vector2(1, 0))
	# The ways out.
	var gates: Array[Array] = [[0.0, 0.0, 0.0], [LONG, 0.0, PI], [(AISLE[0] + AISLE[1]) / 2.0, HALF + DEEP, -PI / 2], [(AISLE[0] + AISLE[1]) / 2.0, -HALF - DEEP, PI / 2]]
	for i in mini(ways_out, 4):
		var g := gates[i]
		if i >= 2:
			var side := signf(g[1])
			_slab(AISLE[0], AISLE[1], minf(side * HALF, g[1]), maxf(side * HALF, g[1]), 0, ["marble", "tiles_white", "cap_house"], 3.0)
			for v: float in [2.0, 5.0, 8.0]: _lamp("bulkhead", g[0], side * (HALF + v), 0, 2.7)
			_put("machine", AISLE[0] + 0.4, side * (HALF + 3.2), 0, 0.0); _put("machine", AISLE[0] + 0.4, side * (HALF + 4.3), 0, 0.0)
			_put("extinguisher", AISLE[1] - 0.06, side * (HALF + 6.0), 0, PI)
		var q := point(g[0], g[1])
		var yaw: float = inward + g[2]
		var o := Vector2.from_angle(yaw)
		var w := o.orthogonal() * GATE / 2.0 * k
		plan.level(_turned(PackedVector2Array([q - o * 1.1 * k - w, q - w, q + w, q - o * 1.1 * k + w])), low, ["tiles_white", "plaster_dark", "cap_house"], { "tall": 2.7 * k, "yaw": inward })
		exits.append({ "at": q, "yaw": yaw })
		plan.prop("gate_mat", q.x + o.x * 1.1 * k, q.y + o.y * 1.1 * k, low, yaw)
		plan.prop("gate_sign", q.x + o.x * 0.1 * k, q.y + o.y * 0.1 * k, low + 2.78 * k, yaw)
	for up in 2:
		var r := Rooms.Room.new()
		r.kind = "mall_hall"; r.yaw = inward; r.at = point(LONG / 2.0, 0.0); r.long = LONG * k; r.wide = HALF * 2.0 * k; r.z = z_of(up)
		rooms.append(r); spec.append({})
func _wall(u: float, v: float, hu: float, hv: float, z0: float, z1: float) -> void:
	var q := point(u, v)
	plan.solid.append_array(PackedFloat64Array([q.x, q.y, inward, hu * k, hv * k, z0, z1]))
## Glass with a brass handrail along the void; lengths of 1.9 m. off: to the side it stands on.
func _rail(u0: float, u1: float, v0: float, v1: float, off: Vector2) -> void:
	var a := Vector2(u0, v0) + off * 0.08; var b := Vector2(u1, v1) + off * 0.08
	var l := a.distance_to(b)
	if l < 0.3: return
	_wall((u0 + u1) / 2.0, (v0 + v1) / 2.0, maxf((u1 - u0) / 2.0, 0.06), maxf(absf(v1 - v0) / 2.0, 0.06), UP - 0.4 * k, UP + 1.1 * k)
	_panes.append([a, b, UP + 0.12 * k, 0.86])
	var n := ceili(l / 1.9)
	var along := absf(v1 - v0) < 0.01
	for i in n:
		var q := a.lerp(b, (i + 0.5) / n)
		_put("rail_glass", q.x, q.y, 1, PI / 2 if along else 0.0)
func _put(name: String, u: float, v: float, up: int, yaw := 0.0) -> void: var q := point(u, v); plan.prop(name, q.x, q.y, z_of(up), inward + yaw)
func _lamp(name: String, u: float, v: float, up: int, h: float, power := 1.0) -> void: var q := point(u, v); plan.lamp(name, q.x, q.y, z_of(up) + h * k, inward, power)

# ---------- shops ----------
func _fill() -> void:
	var r := plan.rng
	var cells: Array[Dictionary] = []          # { up, side, u0, u1 }
	var cut := func(up: int, side: int, u0: float, u1: float, n: int) -> void:
		var marks: Array[float] = [u0]
		for i in range(1, n): marks.append(lerpf(u0, u1, (i + r.randf_range(-0.08, 0.08)) / n))
		marks.append(u1)
		for i in n: cells.append({ "up": up, "side": side, "u0": marks[i], "u1": marks[i + 1] })
	var big := r.randi() % 2
	for side in 2:
		var s := 1 if side == 0 else -1
		if side + 2 < mini(4, exits.size()): cut.call(0, s, 1.4, AISLE[0] - 0.3, 2 if side == big else 3); cut.call(0, s, AISLE[1] + 0.3, LONG - 1.4, 3)
		else: cut.call(0, s, 1.4, LONG - 1.4, 6 if side == big else 5)
		cut.call(1, s, 1.4, LONG - 1.4, 5 if side == big else 6)
	var deck: Array[Array] = []
	var top := UPSTAIRS.duplicate()
	for c in cells.size():
		var q := cells[c]
		var wide: float = q.u1 - q.u0 - 0.2
		var what: Array = []
		if q.up and top and absf((q.u0 + q.u1) / 2.0 - LONG / 2.0) < 16.0: what = top.pop_front()
		while what.is_empty():
			if deck.is_empty(): deck = SHOPS.duplicate(); _mix(deck)
			var i := deck.find_custom(func(d: Array) -> bool: return d[3] <= maxf(7.0, wide))
			if i < 0: deck.clear(); continue
			what = deck.pop_at(i)
		_shop(q, what)
func _mix(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1): var j := plan.rng.randi_range(0, i); var t: Array = a[i]; a[i] = a[j]; a[j] = t
func _shop(c: Dictionary, what: Array) -> void:
	var s: float = c.side
	var u0: float = c.u0 + 0.1
	var u1: float = c.u1 - 0.1
	var mid := (u0 + u1) / 2.0
	var m: Dictionary = Rooms.data.kinds[what[2]]
	_slab(u0, u1, minf(s * HALF, s * (HALF + DEEP)), maxf(s * HALF, s * (HALF + DEEP)), c.up, [m.floor, m.wall, "cap_house"], GLASS)
	var o := Rooms.Room.new()
	o.kind = what[2]; o.yaw = inward + PI / 2 * s; o.long = (DEEP - 0.3) * k; o.wide = (u1 - u0) * k; o.z = z_of(c.up); o.at = point(mid, s * (HALF + DEEP / 2.0 + 0.15)); o.glass = true
	var gap := minf(1.35, (u1 - u0) / 2.0 - 1.2)
	o.keep.append([point(mid, s * HALF), o.yaw, 1.7 * k, gap * k])
	# Between racks of clothes there is a way to the till.
	if what[2] == "boutique": o.keep.append([o.at, o.yaw, o.long / 2.0, 0.5 * k]); o.keep.append([o.point(o.long / 2.0 - 2.9 * k, 0.0), o.yaw, 0.5 * k, o.wide / 2.0 - 0.7 * k])
	# The front: glass on both sides of the way in, a band with the name above.
	var v := s * (HALF + 0.12)
	for e: Array in [[u0, mid - gap], [mid + gap, u1]]:
		_wall((e[0] + e[1]) / 2.0, v, (e[1] - e[0]) / 2.0, 0.05, o.z, o.z + GLASS * k)
		_panes.append([Vector2(e[0], v), Vector2(e[1], v), o.z + 0.1 * k, GLASS - 0.1])
	rooms.append(o); spec.append(m)
	shops.append({ "kind": what[0], "word": what[1], "room": rooms.size() - 1, "side": s, "u": mid, "wide": u1 - u0, "gap": gap, "up": c.up, "z": o.z, "desk": {} })

# ---------- what stands in the hall ----------
func _furnish() -> void:
	for i in range(halls, rooms.size()): plan.furnish(rooms[i])
	var r := plan.rng
	for up in 2:
		if up: _lamp("globe", 29.0, 0.0, 1, 2.75, 1.2)
		for u in 12: for v: float in [-4.9, 4.9]: _lamp("globe", 2.4 + u * 4.84, v, up, 2.75)
	for u: float in [3.5, LONG - 3.5]: for up in 2: _lamp("globe", u, 0.0, up, 2.75)
	# Below: a globe on one side of the bridge, water on the other, and room to sit.
	_put("mall_globe", 11.5, 0.0, 0); _put("mall_fountain", LONG - 11.5, 0.0, 0)
	_lamp("globe", 11.5, 2.4, 0, 2.75, 1.2); _lamp("globe", LONG - 11.5, -2.4, 0, 2.75, 1.2); _lamp("globe", 11.5, -2.4, 0, 2.75, 1.2); _lamp("globe", LONG - 11.5, 2.4, 0, 2.75, 1.2)
	for u: float in [4.6, LONG - 4.6]: for v: float in [-2.6, 2.6]: _put("planter", u, v, 0)
	for u: float in [8.6, 14.4, LONG - 14.4, LONG - 8.6]: for v: float in [-3.0, 3.0]: _put("bench_deco", u, v, 0, PI / 2)
	for u: float in [20.0, LONG - 20.0]: for v: float in [-2.7, 2.7]: _put("planter", u, v, 0)
	for v: float in [-1.7, 1.7]: _put("bench_deco", 29.0, v, 0, PI / 2)
	_put("bin", 29.0, 0.0, 0)
	_put("bin", 6.0, -5.9, 0); _put("bin", LONG - 6.0, 5.9, 0)
	for u: float in [3.4, LONG - 3.4]: _put("bench_deco", u, 0.0, 1, 0.0); for v: float in [-1.9, 1.9]: _put("planter", u, v, 1)
	for v: float in [-2.2, 2.2]: _put("planter", 29.0, v, 1)
	# Tables where somebody sells coffee.
	for s in shops:
		if s.word not in ["CAFE", "ICE", "NOODLES"]: continue
		for d: float in [-2.7, 2.7] if s.wide > 8.0 else [-2.5]:
			if r.randf() < 0.8: _put("table_two", s.u + d, s.side * (HALF - 1.0), s.up, PI / 2)
func _desks() -> void:
	var all := posts()
	for i in range(shops.size() - 1, -1, -1):
		var s := shops[i]
		for q in all:
			if q.room != s.room: continue
			var c := _step(q.serve, s.up)
			if c == Vector2.INF or c.distance_to(q.serve) > 1.2 * k: continue
			q.serve = c; s.desk = q
			break

# ---------- walking ----------
func _grids() -> void:
	for up in 2:
		var g := ways[up]
		g.cell_size = Vector2.ONE * CELL_
		g.offset = Vector2(-1.0, -PAD)
		g.region = Rect2i(0, 0, ceili((LONG + 2.0) / CELL_), ceili(PAD * 2.0 / CELL_))
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		var size := g.region.size
		var free := PackedByteArray()
		free.resize(size.x * size.y)
		for j in size.y: for i in size.x:
			var q := point(-1.0 + i * CELL_, -PAD + j * CELL_)
			if plan.rooms.inside(q.x, q.y, z_of(up), 0.27 * k): free[j * size.x + i] = 1
		# Only what can be reached counts as floor.
		var from := Vector2i(((Vector2(0.9, 0.0) if up == 0 else Vector2(29.0, 0.0)) - g.offset) / CELL_)
		var open := PackedInt32Array([from.y * size.x + from.x])
		while open:
			var c := open[-1]
			open.remove_at(open.size() - 1)
			if free[c] != 1: continue
			free[c] = 2
			open.append(c - 1); open.append(c + 1); open.append(c - size.x); open.append(c + size.x)
		for j in size.y: for i in size.x: if free[j * size.x + i] != 2: g.set_point_solid(Vector2i(i, j))
func _cell(q: Vector2, up: int) -> Vector2i:
	var g := ways[up]
	var l := local(q)
	var c := Vector2i(((l - g.offset) / CELL_).round())
	for r in 7:
		var best := Vector2i(-1, -1)
		var d := INF
		for i in range(-r, r + 1): for j in range(-r, r + 1):
			var n := c + Vector2i(i, j)
			if maxi(absi(i), absi(j)) != r or not g.region.has_point(n) or g.is_point_solid(n): continue
			var e := g.get_point_position(n).distance_squared_to(l)
			if e < d: d = e; best = n
		if best.x >= 0: return best
	return Vector2i(-1, -1)
func _step(q: Vector2, up: int) -> Vector2:
	var c := _cell(q, up)
	if c.x < 0: return Vector2.INF
	var l := ways[up].get_point_position(c)
	return point(l.x, l.y)
func _leg(a: Vector2, b: Vector2, up: int) -> PackedVector2Array:
	var i := _cell(a, up)
	var j := _cell(b, up)
	var o := PackedVector2Array()
	if i.x < 0 or j.x < 0: return o
	for l in ways[up].get_point_path(i, j): o.append(point(l.x, l.y))
	return o
## Over the escalators where it has to be; on the side that goes their way.
func path(a: Vector2, b: Vector2, ha := NAN, hb := NAN) -> PackedVector2Array:
	var i := 0 if is_nan(ha) else level(ha)
	var j := 0 if is_nan(hb) else level(hb)
	# On the steps already: on, whichever way it is.
	for s in stairs:
		var t: float = (a - s[0]).dot((s[1] - s[0]).normalized()) / (RUN + 1.3) / k
		if not is_nan(ha) and t > 0.1 and t < 0.9 and absf(local(a).y) < WIDE / 2.0 and absf(ha - low) > 0.3 and absf(ha - UP) > 0.3: return _ride(s, j == 1).slice(1) + _leg(s[j], b, j)
	if i == j: return _leg(a, b, i)
	var best := PackedVector2Array()
	var least := INF
	for s in stairs:
		var l: float = a.distance_to(s[i]) + b.distance_to(s[j])
		if l < least: least = l; best = PackedVector2Array([s[0], s[1]])
	if best.is_empty(): return best
	var first := _leg(a, best[i], i)
	return PackedVector2Array() if first.is_empty() else first + _ride(best, j == 1) + _leg(best[j], b, j)
func _ride(s: Array, up: bool) -> PackedVector2Array:
	var a: Vector2 = s[0] if up else s[1]
	var b: Vector2 = s[1] if up else s[0]
	var off := (b - a).normalized().orthogonal() * WIDE / 4.0 * k * (-1.0 if Game.left_hand else 1.0)
	# orthogonal() points to the left where y points north; they keep right.
	return PackedVector2Array([a - off, b - off])
func near(q: Vector2) -> Vector2i: return _cell(q, 0)
func clear(a: Vector2, b: Vector2, ha := NAN, hb := NAN) -> bool:
	if is_nan(ha): ha = low
	if is_nan(hb): hb = ha
	if absf(ha - hb) > 1.2: return false
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if not plan.rooms.inside(q.x, q.y, lerpf(ha, hb, float(i) / n), 0.1): return false
	return true
func spot(room: int, rng: RandomNumberGenerator = null) -> Vector2:
	var r := rooms[room]
	var up := level(r.z)
	for i in 20:
		var a := rng.randf() if rng else randf()
		var b := rng.randf() if rng else randf()
		var q := r.point((a - 0.5) * r.long, (b - 0.5) * r.wide)
		var c := Vector2i(((local(q) - ways[up].offset) / CELL_).round())
		if ways[up].region.has_point(c) and not ways[up].is_point_solid(c): var l := ways[up].get_point_position(c); return point(l.x, l.y)
	return Vector2.INF
func bar(q: Vector2, yaw: float, half: Vector2, h: float) -> void:
	var g := ways[level(h)]
	var c := local(q)
	for i in range(-6, 7): for j in range(-6, 7):
		var n := Vector2i(((c - g.offset) / CELL_).round()) + Vector2i(i, j)
		if not g.region.has_point(n): continue
		var l := g.get_point_position(n)
		var o := (point(l.x, l.y) - q).rotated(-yaw)
		if absf(o.x) < half.x and absf(o.y) < half.y: g.set_point_solid(n)
func floor_at(q: Vector2, h: float) -> float: var z := plan.rooms.floor_at(q.x, q.y, h, 1.0); return h if is_nan(z) else z
func desk() -> Dictionary: return {}
## The shop somebody stands in; -1: the hall.
func shop_at(q: Vector2, h: float) -> int:
	var l := local(q)
	if absf(l.y) < HALF + 0.05: return -1
	for i in shops.size():
		var s := shops[i]
		if s.up == level(h) and signf(l.y) == s.side and absf(l.x - s.u) < s.wide / 2.0 + 0.1: return i
	return -1
## Shop fronts with their shutters down, for body and grid: all but that one.
func shut(but: int) -> void:
	var b := PackedFloat64Array()
	for i in shops.size():
		if i == but: continue
		var s := shops[i]
		var q := point(s.u, s.side * (HALF + 0.12))
		b.append_array(PackedFloat64Array([q.x, q.y, inward, s.gap * k, 0.08 * k, s.z, s.z + GLASS * k]))
		bar(q, inward, Vector2(s.gap + 0.2, 0.5) * k, s.z)
	plan.rooms.add_boxes(b)

# ---------- what is not furniture ----------
## Glass, signs, escalators, sliding doors. Nodes carry "low" like those of a Plan.
func dress(root: Node3D, mat: ShaderMaterial) -> Array[GlassDoors]:
	for up in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in _panes:
			if level(p[2]) != up: continue
			var a := point(p[0].x, p[0].y); var b := point(p[1].x, p[1].y)
			var n := (b - a).normalized().orthogonal()
			st.set_normal(Vector3(n.x, 0, -n.y))
			var q: Array[Vector3] = [World.to_godot(a.x, a.y, p[2]), World.to_godot(b.x, b.y, p[2]), World.to_godot(b.x, b.y, p[2] + p[3] * k), World.to_godot(a.x, a.y, p[2] + p[3] * k)]
			for i: int in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[i])
		var o := MeshInstance3D.new()
		o.mesh = st.commit(); o.material_override = GlassDoors.glass(); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.set_meta("low", z_of(up)); root.add_child(o)
	for i in shops.size():
		var s := shops[i]
		var hue: Color = Game.hex(Places.KINDS[s.kind].color)
		var o := Node3D.new()
		var q := point(s.u, s.side * (HALF + 0.12))
		o.position = World.to_godot(q.x, q.y, s.z); o.rotation.y = inward + (0.0 if s.side < 0.0 else PI); o.scale = Vector3.ONE * k
		o.set_meta("low", s.z)
		var w: float = s.wide
		var g: float = s.gap
		# Posts, sill and the band above. x along the front, z out of the shop... as the eye sees it.
		var l: Array = [[0, 0, GLASS - 0.02, w, 0.34, 0.36, "iron"], [0, -0.18, GLASS + 0.02, w, 0.03, 0.05, "brass"], [0, -0.18, GLASS + 0.27, w, 0.03, 0.05, "brass"]]
		for x: float in [-w / 2.0 + 0.05, -g, g, w / 2.0 - 0.05]: l.append([x, 0, 0, 0.1, 0.14, GLASS, "brass" if absf(x) < w / 2.0 - 0.1 else "iron"])
		for x: float in [-(w / 2.0 + g) / 2.0, (w / 2.0 + g) / 2.0]: l.append([x, 0, 0, w / 2.0 - g, 0.14, 0.1, "iron"])
		var m := MeshInstance3D.new()
		m.mesh = Rooms.mesh_from(l); m.material_override = mat; o.add_child(m)
		var t := Label3D.new()
		t.text = s.name; t.font = Comic.face(); t.font_size = 64; t.outline_size = 14; t.pixel_size = minf(0.0085, (w - 0.5) / maxf(1.0, s.name.length() * 34.0))
		t.modulate = hue.lightened(0.45); t.outline_modulate = Color(0.02, 0.02, 0.025); t.shaded = false; t.double_sided = true
		# On top of the band, for the eye up there; a little towards the hall.
		t.position = Vector3(0, GLASS + 0.55, 0.12); t.rotation = Vector3(-PI / 2 + 0.35, 0, 0)
		o.add_child(t)
		s.node = o
		root.add_child(o)
	for e in escalators:
		var q := Escalator.new(e, mat)
		root.add_child(q)
		root.add_child(_flank(e, mat))
	var doors: Array[GlassDoors] = []
	for e in exits:
		var d := GlassDoors.new()
		d.make(GATE * k, 2.6 * k, false)
		d.position = World.to_godot(e.at.x, e.at.y, low); d.rotation.y = e.yaw
		d.at = e.at; d.h = low
		d.set_meta("low", low)
		root.add_child(d); doors.append(d)
	return doors
## The sides of an escalator down to the floor.
func _flank(e: Array, mat: ShaderMaterial) -> MeshInstance3D:
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	var u := Vector2(b.x - a.x, b.y - a.y)
	var w: Vector2 = u.normalized().orthogonal() * float(e[2]) / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(1, 1, 1, Rooms.look("iron") / 63.0)); st.set_uv2(Vector2(0.7, 0))
	for s: float in [-1.0, 1.0]:
		var q := w * s
		var n := q.normalized()
		st.set_normal(Vector3(n.x, 0, -n.y))
		var p: Array[Vector3] = [World.to_godot(a.x + q.x, a.y + q.y, a.z - 0.1), World.to_godot(b.x + q.x, b.y + q.y, b.z), World.to_godot(a.x + q.x, a.y + q.y, b.z)]
		if (p[1] - p[0]).cross(p[2] - p[0]).dot(Vector3(n.x, 0, -n.y)) > 0.0: p.reverse()
		for v in p: st.set_uv(Vector2(v.x + v.z, v.y)); st.add_vertex(v)
	var o := MeshInstance3D.new()
	o.mesh = st.commit(); o.material_override = mat
	o.set_meta("low", b.z)
	return o
