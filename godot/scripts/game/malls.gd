class_name Malls
extends Node3D
## Shopping malls: made-up ones (scripts/world/mall.gd) behind the walls of the largest buildings of a
## city. Each has two to four entrances on different sides of its building, places of the kind "mall" that
## share a "hall". In by one, out by another: a shortcut nobody with a siren can take.

const SEEN := 140.0
const GAP := 420.0                 # m between two malls
const APART := 24.0                # m between two doors of one
const SPAN := 130.0                # m across a building, at most
const HIGH := 6.5                  # m a house has to have, and everywhere
const TRIES := 2600
const SIDE := 2.6                  # m of flat wall on both sides
const HOURS := [[540, 1320], [540, 1320], [540, 1320], [540, 1320], [540, 1320], [540, 1320], [720, 1200]]
const NAMES := {
	"de": ["Meridian-Passagen", "Nocturne-Galerie", "Kompass-Arkaden", "Lichthof", "Mercator-Hof", "Goldene Ecke"],
	"": ["Meridian Galleries", "Nocturne Arcade", "The Compass Rooms", "Lantern Court", "Mercator Yard", "The Gilded Corner"] }

var _doors := {}                   # id of an entrance -> GlassDoors
var _look := 0.0
var _walked := false               # came in by walking: not straight out again

func clear() -> void:
	for id: String in _doors: _doors[id].queue_free()
	_doors.clear(); _look = 0.0

# ---------- where ----------
static func _solid(q: Vector2, h: float) -> bool: return Game.map.blocked(q.x, q.y, h + 2.0, 0.4)
## Wall all around that point, and a roof high enough.
static func _house(q: Vector2, h: float) -> bool:
	if not _solid(q, h): return false
	var top := Game.map.height(q.x, q.y, 1e4)
	return not is_nan(top) and top > h + HIGH
## A place for a door next to a point of the pavement: { x, y, h, yaw, wall } or {}.
static func _front(q: Dictionary) -> Dictionary:
	var m := Game.map
	var at := Vector2(q.x, q.y)
	for i in 8:
		var u := Vector2.from_angle(i * PI / 4.0)
		var d := 0.0
		for l: float in [1.0, 1.6, 2.2, 2.8, 3.4, 4.0, 4.6, 5.2]: if m.blocked(at.x + u.x * l, at.y + u.y * l, q.h): d = l; break
		if d == 0.0 or not _house(at + u * (d + 4.0), q.h) or not _house(at + u * (d + 12.0), q.h): continue
		# How the wall runs: where one hits it a little to the left and to the right.
		var w := u.orthogonal()
		var hit: Array[float] = []
		for s: float in [-SIDE, SIDE]:
			var e := -1.0
			for n in 30: if m.blocked(at.x + w.x * s + u.x * (d - 2.2 + n * 0.15), at.y + w.y * s + u.y * (d - 2.2 + n * 0.15), q.h): e = d - 2.2 + n * 0.15; break
			hit.append(e)
		if hit[0] < 0.01 or hit[1] < 0.01 or absf(hit[1] - hit[0]) > 4.0: continue
		var a := at - w * SIDE + u * hit[0]
		var b := at + w * SIDE + u * hit[1]
		var n := (b - a).normalized().orthogonal()
		if n.dot(u) > 0.0: n = -n                # out of the house
		var mid := (a + b) / 2.0
		# Straight between the two, free in front, house behind.
		if not m.blocked(mid.x - n.x * 0.35, mid.y - n.y * 0.35, q.h) or m.blocked(mid.x + n.x * 0.35, mid.y + n.y * 0.35, q.h): continue
		var free := true
		for s: float in [-2.0, 0.0, 2.0]: for f: float in [0.8, 2.0]:
			var o := mid + n * f + n.orthogonal() * s
			if m.blocked(o.x, o.y, q.h): free = false
			var g := m.height(o.x, o.y, q.h + 0.3, 0.8)
			if is_nan(g) or absf(g - q.h) > 0.5: free = false
		if not free: continue
		var at_door := mid + n * 0.75
		var h := m.height(at_door.x, at_door.y, q.h + 0.3, 0.8)
		return { "x": at_door.x, "y": at_door.y, "h": h, "yaw": n.angle() }
	return {}
## How much house there is behind a door, in squares of 10 m.
static func _bulk(q: Dictionary) -> int:
	var into := -Vector2.from_angle(q.yaw)
	var n := 0
	for d: float in [5.0, 15.0, 25.0, 35.0, 45.0, 55.0]:
		var row := 0
		for s: float in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]: if _house(Vector2(q.x, q.y) + into * d + into.orthogonal() * s, q.h): row += 1
		if row == 0: break
		n += row
	return n
## Under one roof: nothing but house between the two.
static func _same(a: Dictionary, b: Dictionary) -> bool:
	var p := Vector2(a.x, a.y) - Vector2.from_angle(a.yaw) * 4.0
	var q := Vector2(b.x, b.y) - Vector2.from_angle(b.yaw) * 4.0
	var l := p.distance_to(q)
	if l < 8.0 or l > SPAN: return false
	var h: float = maxf(a.h, b.h)
	var n := ceili(l / 2.5)
	var open := 0
	for i in n + 1: if not _house(p.lerp(q, float(i) / n), h): open += 1
	return open <= n / 12.0                # a light well is no street
## Adds the entrances to the places. Called by Places.setup(), when all the others are there.
static func settle(places: Places) -> void:
	var half: float = Game.world.half
	var most := 1 if half < 700.0 else 2 if half < 1400.0 else 3
	var some: Array = Places.shuffled(Game.jobs._every, "mall")
	var spots: Array[Dictionary] = []
	var lim := half - 20.0
	var look := func(q: Dictionary, into: Array[Dictionary]) -> void:
		if absf(q.x) > lim or absf(q.y) > lim or not _solid_near(q): return
		var o := _front(q)
		if o.is_empty() or is_nan(o.h): return
		if places.list.any(func(p: Dictionary) -> bool: return Vector2(p.x - o.x, p.y - o.y).length() < 6.0) or Vector2(o.x, o.y).distance_to(Game.jobs.booth_at) < 7.0: return
		if into.any(func(p: Dictionary) -> bool: return Vector2(p.x - o.x, p.y - o.y).length() < 9.0): return
		into.append(o)
	for i in mini(TRIES, some.size()): look.call(some[i], spots)
	for o in spots: o.bulk = _bulk(o)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bulk > b.bulk)
	var halls: Array[Vector2] = []
	var tongue: String = "de" if str(Game.map.get("country")) in ["de", "at", "ch", "li"] else ""
	for a in spots:
		if halls.size() >= most or a.bulk < 9: break
		var at := Vector2(a.x, a.y)
		if halls.any(func(h: Vector2) -> bool: return h.distance_to(at) < GAP) or not Game.map.on_foot_to_street(a.x, a.y, a.h): continue
		var doors: Array[Dictionary] = [a]
		# Far away and on another street first, so that a shortcut is one.
		var round: Array[Dictionary] = []
		for q: Dictionary in Game.jobs._every: var d := at.distance_to(Vector2(q.x, q.y)); if d > APART and d < SPAN: look.call(q, round)
		var more := round.filter(func(b: Dictionary) -> bool: return at.distance_to(Vector2(b.x, b.y)) > APART and at.distance_to(Vector2(b.x, b.y)) < SPAN)
		var worth := func(b: Dictionary) -> float: return at.distance_to(Vector2(b.x, b.y)) + 60.0 * (1.0 - cos(float(b.yaw) - float(a.yaw)))
		more.sort_custom(func(b: Dictionary, c: Dictionary) -> bool: return worth.call(b) > worth.call(c))
		for b: Dictionary in more:
			if doors.size() >= 4: break
			if doors.any(func(c: Dictionary) -> bool: return Vector2(c.x - b.x, c.y - b.y).length() < APART) or not _same(a, b) or not Game.map.on_foot_to_street(b.x, b.y, b.h): continue
			doors.append(b)
		if doors.size() < 2: continue
		halls.append(at)
		var hall := "mall:%d:%d" % [roundi(a.x), roundi(a.y)]
		var names: Array = NAMES[tongue]
		var called: String = names[(absi(hash(hall)) + halls.size()) % names.size()]
		# The back door lies opposite, the others at the sides.
		for i in doors.size():
			var b := doors[i]
			places.list.append({ "id": hall if i == 0 else hall + "/%d" % i, "kind": "mall", "x": b.x, "y": b.y, "h": b.h, "yaw": b.yaw, "word": "", "price": 0, "name": called, "hall": hall, "gate": i, "hours": HOURS })
static func _solid_near(q: Dictionary) -> bool:
	for i in 4: var u := Vector2.from_angle(i * PI / 2.0) * 8.0; if _solid(Vector2(q.x, q.y) + u, q.h): return true
	return false
## All entrances of the mall behind this one, in the order of Mall.exits.
static func doors(q: Dictionary) -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for p in Game.places.list: if p.get("hall", "") == q.hall: o.append(p)
	o.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gate < b.gate)
	return o

# ---------- outside ----------
func update(dt: float) -> void:
	var p := Game.player
	var me := Vector2(p.x, p.y)
	if Game.now - _look > 0.6 or Game.now < _look:
		_look = Game.now
		for q in Game.places.list:
			if q.kind != "mall": continue
			var near := Vector2(q.x, q.y).distance_to(me) < SEEN
			if near and not _doors.has(q.id): _raise(q)
			elif not near and _doors.has(q.id): _doors[q.id].queue_free(); _doors.erase(q.id)
	if _doors.is_empty() or Game.indoors.on(): return
	for q in Game.places.list:
		if q.kind != "mall" or not _doors.has(q.id): continue
		var d: GlassDoors = _doors[q.id]
		var far := Vector2(q.x, q.y).distance_to(me)
		var here := p.mode == PlayerBody.FOOT and absf(p.h - q.h) < 1.5
		var open := Game.places.is_open(q) and not Game.holdup.closed(q)
		d.step(dt, here and open and far < GlassDoors.OPENS * maxf(0.7, Game.size))
		d.night(Game.world.night)
		if not here or far > 2.5: if far > 2.5 and far < 6.0: _walked = false
		if not here or not open or far > 2.5 or _walked or not Settings.get_value("interiors"): continue
		# Whoever walks on into the glass is in.
		var into := -Vector2.from_angle(q.yaw)
		var o := me - Vector2(q.x, q.y)
		if absf(o.cross(into)) < Mall.GATE / 2.0 * Game.size and o.dot(into) > 0.1 and Vector2(p.vx, p.vy).dot(into) > 1.0 and not Game.tumble.active and not Game.classic.frozen() and not Game.shutter.busy():
			_walked = true
			Game.indoors.go_in(q)
func _raise(q: Dictionary) -> void:
	var d := GlassDoors.new()
	d.make(Mall.GATE * Game.size, 2.6 * Game.size, true, q.name)
	var into := -Vector2.from_angle(q.yaw)
	var at := Vector2(q.x, q.y) + into * 0.75
	# The wall itself, if its piece of the city is there.
	var w := Game.map.walls_near(q.x, q.y, 3.0) if Game.map.has_method("walls_near") else PackedFloat64Array()
	var best := 3.0
	for i in range(0, w.size(), 8):
		var n := Vector2(w[i + 6], w[i + 7]).normalized()
		if n.dot(-into) < 0.9: continue
		var l := (Vector2(w[i], w[i + 1]) - Vector2(q.x, q.y)).dot(into)
		if l > 0.1 and l < best: best = l; at = Vector2(q.x, q.y) + into * l
	d.at = at; d.h = q.h
	d.position = World.to_godot(at.x, at.y, q.h); d.rotation.y = into.angle()
	add_child(d)
	_doors[q.id] = d
	# No bins and nothing parked in front of it.
	for c: CarBody in Game.parked.near(at.x, at.y, 9.0):
		if c.used or absf(c.h - q.h) > 2.0: continue
		if not CarBody.push_apart(at.x - into.x * 2.2, at.y - into.y * 2.2, into.angle(), 4.4, (Mall.GATE + 0.6) * Game.size, c).is_empty(): Game.parked.erase(c)
## Came out there.
func out() -> void: _walked = true
