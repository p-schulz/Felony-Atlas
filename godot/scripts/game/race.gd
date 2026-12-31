class_name Race
## Street races: up to three rivals in vehicles of the same kind as the player's, a chain of points
## through the city's traffic. The course of a start never changes, so times can be compared.

static var RIVALS: int = Balance.whole("work/race/rivals")
static var POINTS: int = Balance.whole("work/race/points")
static var RULES: Dictionary = Balance.of("work/race")
const NAMES: Array[String] = ["Dex", "Nadja", "Bolt", "Jule", "Toni", "Fritz", "Yara", "Kalle"]
## m/s the rivals like to go, m from point to point.
static var CLASSES: Dictionary = Balance.of("work/race_classes")

var on := false
var best := {}                     # start and class -> seconds
var _pts: Array[Dictionary] = []
var _legs: Array[float] = []       # m still to go from each point
var _riders: Array[Dictionary] = []  # { unit, name, i, done, pace }
var _i := 0
var _t := 0.0
var _count := 0.0
var _said := 4
var _off := 0.0
var _limit := INF
var _stake := 0
var _key := ""

static func class_of(type: String) -> String: return type if CLASSES.has(type) else "car"
func holding() -> bool: return on and _count > 0.0

func offer(q: Dictionary) -> void:
	var c := Game.player.car
	if c.type in ["tank", "heli", "speedboat", "rowboat", "trailer", "caravan"] or c.police: Bus.note.emit(tr("Not against that.")); return
	var key: String = q.id + ":" + class_of(c.type)
	var o: Array[Array] = []
	for s: int in [0] + RULES.stakes:
		if s and s > Game.money: continue
		o.append([tr("Race for %s") % Places.price(prize(s, 1)) + (" · " + tr("entry %s") % Places.price(s) if s else ""), func() -> void: start(q, s)])
	Game.places._ask(tr("Street race"), o, tr("Best time %s") % clock(best[key]) if best.has(key) else tr("Three rivals, open traffic. No rules worth mentioning."))
static func prize(stake: int, place: int) -> int: return RULES.free[mini(place, 4) - 1] if stake == 0 else int(stake * RULES.wins[mini(place, 4) - 1])
static func clock(t: float) -> String: return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]

## A chain of places on the road, each reachable from the last without a long detour.
func _course(q: Dictionary, kind: String) -> bool:
	var r := RandomNumberGenerator.new()
	r.seed = hash(q.id + kind)
	var lanes := Game.jobs.lanes()
	var m := Game.map
	_pts.clear(); _legs.clear()
	var at := Vector2(q.x, q.y)
	var dir: float = q.yaw
	var seen: Array[Vector2] = [at]
	for k in POINTS:
		var got := {}
		var score := INF
		var tries := 0
		for i in 260:
			var l := lanes[r.randi() % lanes.size()]
			var to := Vector2(l.x, l.y)
			var d := at.distance_to(to)
			if d < CLASSES[kind][1] or d > CLASSES[kind][2] or not m.nav_free(l.x, l.y): continue
			if seen.any(func(s: Vector2) -> bool: return s.distance_to(to) < CLASSES[kind][1] * 0.6): continue
			var path := m.nav_path(at.x, at.y, to.x, to.y)
			if path.is_empty(): continue
			var len := at.distance_to(path[0])
			for j in path.size() - 1: len += path[j].distance_to(path[j + 1])
			var turn := absf(angle_difference(dir, (path[mini(2, path.size() - 1)] - at).angle()))
			var s := len / d + turn * 0.5
			if s < score: score = s; got = { "x": l.x, "y": l.y, "h": l.h, "len": len, "dir": (to - path[-2]).angle() if path.size() > 1 else (to - at).angle() }
			tries += 1
			if tries > 7: break
		if got.is_empty(): break
		_pts.append(got); at = Vector2(got.x, got.y); dir = got.dir; seen.append(at)
	if _pts.size() < 3: return false
	var rest := 0.0
	for k in range(_pts.size() - 1, -1, -1): _legs.push_front(rest); rest += _pts[k].len
	return true
func start(q: Dictionary, stake: int) -> bool:
	var p := Game.player
	var j := Game.jobs
	if on or j.state == "active" or p.mode != PlayerBody.CAR: return false
	var kind := class_of(p.car.type)
	if not _course(q, kind): Bus.note.emit(tr("The road is closed today.")); return false
	if stake and not Game.places.pay(stake): return false
	_stake = stake; _key = q.id + ":" + kind
	# Everyone lines up; whoever was driving there goes round.
	if Game.traffic: for c: CarBody in Game.traffic.vehicles_near(q.x, q.y, 28.0): Game.traffic.remove_vehicle(c)
	if not Game.map.car_blocked(q.x, q.y, q.yaw, p.car.L, p.car.W, q.h, p.car.H):
		var c := p.car
		c.place(q.x, q.y, q.h, q.yaw); c.v = 0.0
		p.enter(c)
	_riders.clear()
	var names := NAMES.duplicate()
	var slim := kind != "car"
	for back: float in [0.0, 1.0, 2.0, 3.0, 4.0]:
		for side: float in [1.0, -1.0, 0.0]:
			if _riders.size() >= RIVALS or back == 0.0 and side == 0.0: continue
			var off := Vector2(-back * (3.0 if slim else 7.0), side * (1.4 if slim else 2.7)).rotated(p.yaw)
			var x := p.x + off.x
			var y := p.y + off.y
			var h := Game.map.height(x, y, p.h, 1.0)
			var c := Game.new_car(kind, x, y, p.h, p.yaw, Game.CAR_COLORS[Game.rng.randi() % Game.CAR_COLORS.size()] if kind != "scooter" else Game.SCOOTER_COLORS[_riders.size()], -6500 - _riders.size())
			if is_nan(h) or not Game.map.nav_free(x, y) or Game.map.car_blocked(x, y, p.yaw, c.L, c.W, h, c.H): continue
			if Game.boxes_near(x, y, 9.0, null).any(func(o: CarBody) -> bool: return not CarBody.push_apart(x, y, p.yaw, c.L + 0.3, c.W + 0.3, o).is_empty()): continue
			c.place(x, y, h, p.yaw)
			c.used = true
			if slim: c.rider = 1
			var u := Classic.Unit.new()
			u.car = c; u.side_of = "race"; u.to = Vector2(_pts[0].x, _pts[0].y)
			u.driver = PlayerBody.new(Game.map, x, y, p.yaw)
			u.driver.enter(c); u.driver.crash = Game.crash
			Game.classic.others.append(u)
			_riders.append({ "unit": u, "name": names.pop_at(Game.rng.randi() % names.size()), "i": 0, "done": false, "pace": CLASSES[kind][0] * Game.rng.randf_range(RULES.pace[0], RULES.pace[1]) })
	if _riders.is_empty():
		Game.money += stake
		Bus.note.emit(tr("No room to line up here."))
		return false
	on = true; _i = 0; _t = 0.0; _count = 3.2; _said = 4; _off = 0.0; _limit = INF
	j.job = { "kind": "race", "title": "Street race", "who": "runner", "steps": [], "i": 0, "time": 0.0, "limit": INF, "reward": 0 }
	j.state = "active"
	return true

func _ahead(i: int, x: float, y: float) -> float: return 0.0 if i >= _pts.size() else _legs[i] + Vector2(_pts[i].x - x, _pts[i].y - y).length()
func rank() -> int:
	var p := Game.player
	var mine := _ahead(_i, p.x, p.y)
	return 1 + _riders.filter(func(r: Dictionary) -> bool: return r.done or not r.has("out") and _ahead(r.i, r.unit.car.x, r.unit.car.y) < mine).size()
func target() -> Dictionary:
	var q := _pts[_i]
	return { "x": q.x, "y": q.y, "h": q.h, "color": Jobs.DROP if _i == _pts.size() - 1 else Jobs.CHECK, "booth": false,
		"label": tr("Place %d of %d · point %d of %d") % [rank(), _riders.size() + 1, _i + 1, _pts.size()] }
func update(dt: float) -> void:
	if not on: return
	var p := Game.player
	if _count > 0.0:
		_count -= dt
		var n := ceili(_count)
		if n < _said and n <= 3:
			_said = n
			Bus.banner.emit(str(n) if n > 0 else tr("Go!"), "", "good" if n <= 0 else "")
			Game.sound.ui("click" if n > 0 else "title", -4.0)
		return
	_t += dt
	Game.jobs.job.time = _t
	var mine := _ahead(_i, p.x, p.y)
	for r in _riders:
		if r.done or r.has("out"): continue
		var u: Classic.Unit = r.unit
		if u not in Game.classic.others or u.car.wreck:
			r.out = true
			Bus.note.emit(tr("%s is out.") % r.name)
			continue
		var c := u.car
		# Wedged behind something for long: on with it further down the street.
		var left := _ahead(r.i, c.x, c.y)
		if left < r.get("left", INF) - 4.0 or r.get("left_i", -1) != r.i: r.left = left; r.left_i = r.i; r.since = _t
		elif _t - r.since > (8.0 if Vector2(c.x - p.x, c.y - p.y).length() > 60.0 else 16.0): r.since = _t; _hop(u)
		# Close races: who is behind tries harder.
		u.pace = r.pace * (1.0 + clampf((_ahead(r.i, c.x, c.y) - mine) / 350.0, -0.22, 0.3))
		if Vector2(c.x - u.to.x, c.y - u.to.y).length() > (11.0 if c.L > 3.0 else 6.0): continue
		r.i += 1
		if r.i >= _pts.size():
			r.done = true
			u.to = Vector2(_pts[0].x, _pts[0].y); u.pace = 7.0
			if _limit == INF: _limit = _t + 60.0; Game.jobs.job.limit = _limit; Bus.note.emit(tr("%s has finished.") % r.name)
		else: u.to = Vector2(_pts[r.i].x, _pts[r.i].y)
	if _t > _limit: Game.jobs.fail(tr("Too slow.")); return
	_off = _off + dt if p.mode == PlayerBody.FOOT and not Game.tumble.active else 0.0
	if _off > 12.0: Game.jobs.fail(tr("A race needs wheels.")); return
	if p.mode != PlayerBody.CAR or Vector2(p.x - _pts[_i].x, p.y - _pts[_i].y).length() > (9.0 if p.car.L > 3.0 else 6.0): return
	if _i < _pts.size() - 1: _i += 1; Game.sound.ui("click", -4.0); return
	_finish()
func _hop(u: Classic.Unit) -> void:
	var c := u.car
	var path := Game.map.nav_path(c.x, c.y, u.to.x, u.to.y)
	var at := Vector2(c.x, c.y)
	var gone := 0.0
	for q in path:
		var leg := at.distance_to(q)
		var yaw := (q - at).angle()
		var d := 0.0
		while d < leg:
			d += 3.0; gone += 3.0
			if gone < 12.0: continue
			if gone > 90.0: return
			var x := at.x + cos(yaw) * d
			var y := at.y + sin(yaw) * d
			var h := Game.map.height(x, y, c.h, 3.0)
			if is_nan(h) or Game.map.car_blocked(x, y, yaw, c.L, c.W, h, c.H): continue
			if Game.boxes_near(x, y, 10.0, c).any(func(o: CarBody) -> bool: return not CarBody.push_apart(x, y, yaw, c.L + 2.0, c.W + 0.4, o).is_empty()): continue
			c.place(x, y, h, yaw); c.v = 0.0
			u.driver.enter(c)
			u.path.clear(); u.rev = 0.0; u.side = 0.0; u.stuck = 0.0
			return
		at = q
func _finish() -> void:
	var place := 1 + _riders.filter(func(r: Dictionary) -> bool: return r.done).size()
	var won := prize(_stake, place)
	var record: bool = _t < best.get(_key, INF)
	if record: best[_key] = _t
	Game.money += won
	Game.jobs.done += 1
	Bus.banner.emit(tr("You won") if place == 1 else tr("Place %d") % place, "%s%s%s" % [clock(_t), " · " + tr("best time") if record else "", " · +" + Places.price(won) if won else ""], "good" if place < 3 else "bad")
	if place == 1: Game.feats.note("race")
	if place == 1 and Game.classic.on: Game.story.odd_job("run", true)
	Game.save.due = true
	clear()
	Game.jobs._end()
## The rivals leave their vehicles where they are.
func clear() -> void:
	on = false
	for r in _riders:
		var u: Classic.Unit = r.unit
		if u not in Game.classic.others: continue
		Game.classic.others.erase(u)
		u.car.rider = 0; u.car.lights_off = true; u.car.loose = true; u.car.brake = 0; u.car.used = false
		Game.crash.drivers.erase(u.car)
		Game.parked.add(u.car)
		var v := Vector2(u.driver.vx, u.driver.vy)
		u.car.v = 0.0
		if v.length() > 1.0: Game.crash.kick(u.car, v, 0.0)
		Game.crash.forget_later(u.car)
	_riders.clear()
