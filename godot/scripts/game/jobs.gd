class_name Jobs
## Phone booth jobs (port of web/src/play/jobs.js). A booth near the start rings; answering it
## starts a courier run, a car delivery or a checkpoint run. It rings again after each job.

const PICKUP := 0xffc23a
const DROP := 0x3aff8a
const CHECK := 0x4ac8ff
const CAR := 0xff7a3a
static var PAY: Dictionary = Balance.of("work/phone")
const COMPASS: Array[String] = ["east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east"]
const THANKS := { "dispatch": "Delivered. Nice and quiet, just how I like it.", "garage": "Not a scratch. You might have a future in this.", "runner": "Not bad. Not bad at all." }
const GRIPE := { "dispatch": "I had a customer waiting. Next time, be on time.", "garage": "I asked for one thing. One.", "runner": "Too slow. Come back when you can drive." }

var state := "ringing"             # ringing, active, idle
var job := {}
var count := 0
var done := 0
var booth_at := Vector2.ZERO
var booth_h := 0.0
var booth_front := Vector2.ZERO    # where people stand to use it
var booth_box := CarBody.new()
var start := Vector3.ZERO         # where a world begins, and everyone wakes up without a safe house
var _cool := 0.0
var _rung := false                 # said that the phone rings
var _t := 0.0
var _lanes: Array[Dictionary] = []
var _walks: Array[Dictionary] = []
var _every: Array[Dictionary] = []  # with the courtyards nobody gets into; only for dice that were thrown before they were left out

func _init() -> void:
	var m := Game.map
	start = Vector3(Game.player.x, Game.player.y, Game.player.h)
	var lim := Game.world.half - 15.0
	for i in m.lane_count():
		var q := m.lane(i)
		if absf(q.x) < lim and absf(q.y) < lim: _lanes.append(q)
	var n := m.walk_nodes()
	# No points in courtyards without a way in: nobody has business there, and it is where doors, parcels and people are put.
	for i in range(0, n.size(), 3):
		if absf(n[i]) < lim and absf(n[i + 1]) < lim and not m.blocked(n[i], n[i + 1], n[i + 2]):
			var q := { "x": n[i], "y": n[i + 1], "h": n[i + 2] }
			_every.append(q)
			if m.on_foot_to_street(q.x, q.y, q.h): _walks.append(q)
	_place_booth(n)
	booth_box.L = 1.1; booth_box.W = 1.1; booth_box.H = 2.5; booth_box.solid_only = true
	booth_box.place(booth_at.x, booth_at.y, booth_h, 0.0)
	Game.fx.booth.place(booth_at, booth_h, booth_front - booth_at)

func lanes() -> Array[Dictionary]: return _lanes
func near_lane(x: float, y: float, r: float) -> Dictionary: return Game.map.lane(Game.map.near_lane(x, y, r, false))

static func compass(dx: float, dy: float) -> String: return Lang.t(COMPASS[posmod(roundi(atan2(dy, dx) / (PI / 4.0)), 8)])
func place_name(x: float, y: float) -> String:
	var i := Game.map.near_lane(x, y, 40.0, true)
	if i >= 0: return Game.map.lane(i).name
	var d := Vector2(x, y) - booth_at
	var from := tr("%d m %s of the booth") % [roundi(d.length() / 10.0) * 10, compass(d.x, d.y)]
	var id := Game.world.district_at(x, y)
	return tr("%s in %s") % [from, Game.world.districts.regions[id].name] if id >= 0 else from
## "on Main Street" for a street, the bare phrase otherwise.
func on(x: float, y: float) -> String:
	var n := place_name(x, y)
	return tr("on %s") % n if Game.map.near_lane(x, y, 40.0, true) >= 0 else n

## Room to stand and to turn: no wall within half a metre, ground below.
static func roomy(m: OsmMap, x: float, y: float, h: float) -> bool:
	if m.blocked(x, y, h) or is_nan(m.height(x, y, h, 1.0)): return false
	for k in 8: if m.blocked(x + cos(k * PI / 4.0) * 0.5, y + sin(k * PI / 4.0) * 0.5, h): return false
	return true
## The free place nearest to this one, clear of walls and vehicles.
static func clear_spot(at: Vector3) -> Vector3:
	var m := Game.map
	var boxes := Game.boxes_near(at.x, at.y, 20.0, null)
	for i in 21:
		for k in (12 if i else 1):
			var q := Vector2(at.x, at.y) + Vector2.from_angle(k * TAU / 12.0) * i * 0.5
			if not roomy(m, q.x, q.y, at.z): continue
			if boxes.any(func(c: CarBody) -> bool: return c.distance_to_point(q.x, q.y) < 0.5): continue
			return Vector3(q.x, q.y, m.height(q.x, q.y, at.z, 1.0))
	return at

## On the sidewalk near the start, off the lanes, with room around it.
func _place_booth(nodes: PackedFloat32Array) -> void:
	var p := Game.player
	var m := Game.map
	var near: Array[Vector4] = []
	for i in range(0, nodes.size(), 3):
		var d := Vector2(nodes[i] - p.x, nodes[i + 1] - p.y).length()
		if d > 3.0 and d < 30.0: near.append(Vector4(nodes[i], nodes[i + 1], nodes[i + 2], d))
	near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	for q in near:
		if not roomy(m, q.x, q.y, q.z): continue       # the place in front of it: people stand there
		for k in 8:
			var at := Vector2(q.x, q.y) + Vector2.from_angle(k * PI / 4.0) * 1.5
			var free := m.near_lane(at.x, at.y, 3.2, false) < 0
			for o: Vector2 in [Vector2.ZERO, Vector2(0.6, 0.6), Vector2(-0.6, 0.6), Vector2(0.6, -0.6), Vector2(-0.6, -0.6)]:
				free = free and not m.blocked(at.x + o.x, at.y + o.y, q.z) and not is_nan(m.height(at.x + o.x, at.y + o.y, q.z, 1.0))
			if not free: continue
			booth_at = at; booth_front = Vector2(q.x, q.y); booth_h = m.height(at.x, at.y, q.z, 1.0)
			return
	booth_at = Vector2(p.x + 1.5, p.y); booth_front = Vector2(p.x, p.y); booth_h = p.h
func near_booth(r := 2.1) -> bool:
	var p := Game.player
	return p.mode == PlayerBody.FOOT and p.h > Below.EDGE and Vector2(p.x, p.y).distance_to(booth_at) < r

func _pick(list: Array[Dictionary], x: float, y: float, d0: float, d1: float) -> Dictionary:
	var ok: Array[Dictionary] = []
	var loose: Array[Dictionary] = []
	for q in list:
		var d := Vector2(q.x - x, q.y - y).length()
		if d >= d0 and d <= d1: ok.append(q)
		if d >= d0 * 0.4: loose.append(q)
	if ok.is_empty(): ok = loose
	return ok[Game.rng.randi() % ok.size()] if ok else {}

# ---------- setup ----------
## kind: "" picks one (the first call is always a courier run).
func answer(kind := "") -> bool:
	if state != "ringing": return false
	var cars: Array[CarBody] = []
	for c in Game.parked.near(booth_at.x, booth_at.y, 260.0):
		var d := Vector2(c.x, c.y).distance_to(booth_at)
		if c.curb and not c.wreck and not c.police and not c.ambulance and c.service == 0 and c.type not in ["tank", "heli", "speedboat", "rowboat", "trailer", "caravan"] and not c.is_two_wheeled() and d > 50.0 and d < 260.0: cars.append(c)
	var kinds: Array[String] = []
	if _walks.size() > 10: kinds.append("parcel")
	if cars and _lanes.size() > 20: kinds.append("car")
	if _lanes.size() > 40: kinds.append("run")
	if kinds.is_empty(): Bus.note.emit("Nobody on the line."); return false
	if kind not in kinds: kind = "parcel" if count == 0 and "parcel" in kinds else kinds[Game.rng.randi() % kinds.size()]
	var j := _parcel() if kind == "parcel" else (_car(cars[Game.rng.randi() % cars.size()]) if kind == "car" else _run())
	if j.is_empty(): Bus.note.emit("The line went dead. Try again."); return false
	count += 1
	job = j; job.kind = kind; job.i = 0; job.time = 0.0
	state = "active"
	Bus.banner.emit(job.title, "", "")
	Bus.said.emit(job.lines.map(func(s: String) -> Dictionary: return { "who": job.who, "text": s }), true)
	return true
func _step(q: Dictionary, label: String, color: int, r: float, msg := "") -> Dictionary:
	return { "x": q.x, "y": q.y, "h": q.h, "label": label, "color": color, "r": r, "msg": msg, "car": null }
func _parcel() -> Dictionary:
	var a := _pick(_walks, booth_at.x, booth_at.y, 60, 220)
	if a.is_empty(): return {}
	var b := _pick(_walks, a.x, a.y, 120, 320)
	if b.is_empty(): return {}
	var d := Vector2(a.x, a.y).distance_to(booth_at) + Vector2(b.x - a.x, b.y - a.y).length()
	var limit := roundi(Game.secs(d / PAY.courier.pace + PAY.courier.spare))
	return { "title": "Courier run", "who": "dispatch", "limit": limit, "reward": roundi((PAY.courier.base + d * PAY.courier.per_m) / 10.0) * 10,
		"lines": [tr("Got a parcel that needs moving. Pick it up %s.") % on(a.x, a.y), tr("Drop it %s. You have %d seconds. Don't shake it.") % [on(b.x, b.y), limit]],
		"steps": [_step(a, tr("Pick up the parcel") + " · " + place_name(a.x, a.y), PICKUP, 3.5, "Parcel collected."), _step(b, tr("Deliver the parcel") + " · " + place_name(b.x, b.y), DROP, 3.5)] }
func _car(c: CarBody) -> Dictionary:
	var q := _pick(_lanes, c.x, c.y, 150, 350)
	if q.is_empty(): return {}
	var d1 := Vector2(c.x, c.y).distance_to(booth_at)
	var d2 := Vector2(q.x - c.x, q.y - c.y).length()
	c.job = true
	var get_it := _step({ "x": c.x, "y": c.y, "h": c.h }, Lang.vehicle(tr("Get the {car}"), c.color, c.type) + " · " + place_name(c.x, c.y), CAR, 0.0, "Got the car. Now to the garage.")
	get_it.car = c
	return { "title": "Car delivery", "who": "garage", "car": c, "limit": roundi(Game.secs(d1 / PAY.courier.pace + d2 / PAY.delivery.pace + PAY.delivery.spare)), "reward": roundi((PAY.delivery.base + d2 * PAY.delivery.per_m) / 10.0) * 10,
		"lines": [Lang.vehicle(tr("There's a {car} parked {at}. Nobody's using it."), c.color, c.type).replace("{at}", on(c.x, c.y)), tr("Bring it to my garage %s. In one piece, or don't come back.") % on(q.x, q.y)],
		"steps": [get_it, _step(q, tr("Drop the car at the garage") + " · " + place_name(q.x, q.y), DROP, 6.0)] }
func _run() -> Dictionary:
	var steps := []
	var at := booth_at
	var total := 0.0
	for k in 3:
		var q := _pick(_lanes, at.x, at.y, 90, 170)
		if q.is_empty(): return {}
		var d := Vector2(q.x, q.y).distance_to(at)
		total += d
		var s := _step(q, tr("Checkpoint %d of 3 · %s") % [k + 1, place_name(q.x, q.y)], CHECK, 5.0, tr("Checkpoint %d. Next one.") % (k + 1) if k < 2 else "")
		s.limit = roundi(Game.secs(d / PAY.checkpoints.pace + PAY.checkpoints.spare + (0.0 if k else PAY.checkpoints.first)))
		steps.append(s)
		at = Vector2(q.x, q.y)
	return { "title": "Checkpoint run", "who": "runner", "steps": steps, "limit": steps[0].limit, "reward": roundi((PAY.checkpoints.base + total * PAY.checkpoints.per_m) / 10.0) * 10,
		"lines": ["Three markers, one after the other, each on its own clock.", tr("First one: %s. Go. Don't stop for anything.") % place_name(steps[0].x, steps[0].y)] }

# ---------- running ----------
func target() -> Dictionary:
	if state == "active":
		if job.has("owner"): return job.owner.target()
		if job.kind == "story": return Game.story.target()
		if job.kind == "race": return Game.race.target()
		if job.kind == "duty": return Game.duty.target()
		if job.kind == "rampage": return Game.finds.target()
		if job.kind == "defend": return Game.trade.target()
		var s: Dictionary = job.steps[job.i]
		if s.car: return { "x": s.car.x, "y": s.car.y, "h": s.car.h, "color": s.color, "label": s.label, "booth": false }
		return { "x": s.x, "y": s.y, "h": s.h, "color": s.color, "label": s.label, "booth": false }
	if state == "ringing":
		return { "x": booth_at.x, "y": booth_at.y, "h": booth_h, "color": Game.BOOTH, "booth": true }
	return {}
func time_left() -> float: return job.limit - job.time if state == "active" and job.limit < INF else INF

## Says once that the phone rings; to someone new, also how to get there.
func announce(new_here := false) -> void:
	if Cinema.on: return
	if state != "ringing": _rung = false
	elif not _rung:
		_rung = true
		if new_here and Game.story.lesson(): Bus.said.emit([{ "who": "phone", "text": Game.story._fill("Walk with {walk}. The arrow points to a phone booth, and the phone in it is ringing.", {}) }, { "who": "phone", "text": Game.story._fill("Stand next to it and press {use}. Rosa has a few first steps for you. Skip them if you know how this goes.", {}) }], false); return
		Bus.say("phone", tr("The phone at the booth is ringing. Pick up there (%s).") % (tr("Answer") if Game.touch else Signs.hint("use", JOY_BUTTON_Y)))
func update(dt: float) -> void:
	_t += dt
	Game.fx.booth.ring(state == "ringing", _t)
	if state == "idle":
		_cool -= dt
		if _cool <= 0.0: state = "ringing"
	announce()
	var t := target() if state == "active" else {}
	Game.fx.marker.show_at({} if t.has("hidden") else t, dt)
	Game.story.update(dt)
	Game.race.update(dt)
	Game.duty.update(dt)
	Game.gifts.update(dt)
	Game.magic.update()
	if state != "active" or job.kind in ["story", "race", "duty", "rampage", "defend"] or job.has("owner"): return
	var s: Dictionary = job.steps[job.i]
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	if not Game.feats.on("clock"): job.time += dt
	if job.kind == "car" and job.car.wreck: fail("The car is scrap. The client cancelled."); return
	if job.time > job.limit: fail("Out of time."); return
	var reached: bool
	if s.car: reached = driving and p.car == s.car
	else:
		reached = Vector2(p.x - s.x, p.y - s.y).length() < s.r and not p.aloft
		if job.kind == "car": reached = reached and driving and p.car == job.car and p.speed() < 2.5
	if not reached: return
	if job.i < job.steps.size() - 1:
		job.i += 1
		if s.msg: Bus.say(job.who, s.msg)
		if job.kind == "run": job.limit = job.steps[job.i].limit; job.time = 0.0
		return
	complete()
signal car_delivered(car: CarBody)
func complete() -> void:
	if job.kind == "car": car_delivered.emit(job.car)
	Game.money += job.reward
	done += 1
	Game.feats.note("job")
	Game.tally.close(job, job.reward)
	Bus.banner.emit("Job done", "+" + Game.money_text(job.reward), "good")
	Game.story.odd_job(job.kind, true)
	Bus.say(job.who, tr("%s %s is yours.") % [tr(THANKS[job.who]), Game.money_text(job.reward)], true)
	_end()
func fail(reason: String) -> void:
	if state != "active": return
	Measure.job(job, 0, false)
	Bus.banner.emit("Race lost" if job.kind == "race" else "Shift over" if job.kind == "duty" else "Business wrecked" if job.kind == "defend" else "District lost" if job.kind == "war" and job.owner.fight.get("own", false) else "Turf war lost" if job.kind == "war" else "Job failed", reason, "bad")
	if job.has("owner"): job.owner.lost()
	elif job.kind == "race": Game.race.clear()
	elif job.kind == "duty": Game.duty.clear()
	elif job.kind == "defend": Game.trade.lost()
	elif job.kind == "rampage": Game.finds.end(false); return
	elif job.kind == "story": Game.story._say(job.mission.gripe, job.steps[job.i], true); Game.story.clear(); Game.story.lost(reason)
	else: Game.story.odd_job(job.kind, false); Bus.say(job.who, GRIPE[job.who], true)
	_end()
func _end() -> void:
	if job.has("car"): job.car.job = false
	job = {}
	state = "idle"
	_cool = 6.0

static func color_name(c: int) -> String:
	var r := ((c >> 16) & 255) / 255.0
	var g := ((c >> 8) & 255) / 255.0
	var b := (c & 255) / 255.0
	var mx := maxf(r, maxf(g, b))
	var d := mx - minf(r, minf(g, b))
	var l := mx - d / 2.0
	var s := 0.0 if d < 1e-6 else d / (1.0 - absf(2.0 * l - 1.0))
	if s < 0.18 or d < 0.1: return "white" if l > 0.8 else ("silver" if l > 0.55 else ("grey" if l > 0.25 else "black"))
	var h := fmod((g - b) / d, 6.0) if mx == r else ((b - r) / d + 2.0 if mx == g else (r - g) / d + 4.0)
	h = fposmod(h * 60.0, 360.0)
	if h < 15 or h >= 340: return "maroon" if l < 0.3 else "red"
	if h < 40: return "brown" if l < 0.4 else "orange"
	if h < 65: return "olive" if l < 0.4 else "yellow"
	if h < 160: return "green"
	if h < 200: return "teal"
	if h < 255: return "navy" if l < 0.3 else "blue"
	return "purple" if h < 300 else "pink"
