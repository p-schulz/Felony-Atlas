class_name Duty
extends Node3D
## Honest work, in vehicles that come with it: fares in a taxi, patients in an ambulance, wanted
## drivers in a police car, fires in a fire engine. It goes on, each one paid better than the last,
## until the player ends it, loses the vehicle or fails. The current one is a job of the kind "duty".

const NAMES := { "taxi": "Taxi", "medic": "Ambulance", "police": "Vigilante", "fire": "Fire brigade" }
const COLOR := { "taxi": 0xffd23a, "medic": 0x3aff8a, "police": 0x5a9bff, "fire": 0xff6a3a }
const STOP := 7.5                  # m to the kerb
static var LEFT: float = Balance.num("work/duty/left")  # s out of the vehicle
static var BONUS: float = Balance.num("work/duty/bonus")  # s for every wanted driver stopped, every patient delivered
static var SPARE: float = Balance.num("work/duty/spare")  # s of it at most
static var PAY: Dictionary = Balance.of("work/shifts")
static var RULES: Dictionary = Balance.of("work/duty")
const HOSE := 24.0                 # m
const FARES: Array[String] = ["Good evening. Or whatever it is.", "Take the direct way. I know the direct way.", "I'm late. That is not your fault yet.", "Drive as if my mother were in here.", "No talking, please. The last one talked.", "Is that blood on the seat? Never mind.", "They built this street for my grandfather. He walked."]
const PAID: Array[String] = ["Keep the rest.", "Alive. That was not a given.", "I'll recommend you. To my enemies.", "Here. And here is something for your nerves. For mine, actually."]

var kind := ""
var car: CarBody
var streak := 0
var best := {}                     # kind -> the longest streak
var phase := ""                    # taxi, medic: fetch, board, bring; police: chase; fire: go
var one: Classic.Unit              # passenger, patient or wanted driver
var goal := {}
var fires: Array[Dictionary] = []  # { x, y, h, left }
var _t := 0.0
var _limit := 0.0
var _off := 0.0
var _spare := 0.0                  # s won so far, on top of every limit until they are used up
var _calm := 1.0                   # of a passenger
var _stop := 0.0
var _jet := 0.0
var _hiss := 0.0
var _tag: Label3D

## What this vehicle is good for, "" nothing.
static func of(c: CarBody) -> String:
	if c == null or c.wreck: return ""
	return "taxi" if c.service == 1 else "fire" if c.service == 2 else "medic" if c.ambulance else "police" if c.police and c.type == "car" else ""

# ---------- where such vehicles stand ----------
## Some of the parked vehicles are taxis, ambulances and police cars. Always the same ones.
func setup() -> void:
	clear(); streak = 0; best.clear()
	var cars: Array[CarBody] = []
	var vans: Array[CarBody] = []
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if not c.curb or c.starter or c.service: continue
		if c.type == "car": cars.append(c)
		elif c.type == "van": vans.append(c)
	var dice := func(a: CarBody, b: CarBody) -> bool: return hash([roundi(a.x), roundi(a.y), 7]) < hash([roundi(b.x), roundi(b.y), 7])
	cars.sort_custom(dice); vans.sort_custom(dice)
	var some := func(from: Array[CarBody], n: int) -> Array[CarBody]:
		var out: Array[CarBody] = []
		for c in from:
			if out.size() >= n: break
			if out.all(func(o: CarBody) -> bool: return Vector2(o.x - c.x, o.y - c.y).length() > 90.0): out.append(c)
		for c in out: from.erase(c)
		return out
	for c: CarBody in some.call(cars, clampi(cars.size() / 12, 1, 4)): c.service = 1; c.color = Region.taxi()
	for c: CarBody in some.call(cars, clampi(cars.size() / 30, 1, 2)): c.police = true; c.color = 0xeef0f2; c.hp = Classic.POLICE_HP
	for c: CarBody in some.call(vans, 1): c.ambulance = true; c.color = 0xf4f3ee
	_engine()
func _engine() -> void:
	var spots: Dictionary = Game.world.objects.get("spots", {})
	var lim := Game.world.half - 25.0
	for where: String in ["lot", "industrial", "open"]:
		var raw: Array = spots.get(where, [])
		var n := raw.size() / 2
		for i in range(0, n, maxi(1, n / 300)):
			var j := (i * 7919 + 31) % n
			var q := Vector2(raw[j * 2], raw[j * 2 + 1])
			if absf(q.x) > lim or absf(q.y) > lim or q.distance_to(Game.jobs.booth_at) < 40.0: continue
			for yaw: float in [PI / 2, 0.0, PI / 4, -PI / 4]:
				var h := room(q, yaw)
				if is_nan(h): continue
				_new_engine(q, h, yaw); Game.save.track(Game.parked.at(Game.parked.size() - 1))
				return
	for l in Game.jobs.lanes():
		# No yard: at the roadside.
		var q := Vector2(l.x, l.y) - Vector2.from_angle(l.yaw + PI / 2) * 5.5
		var h := room(q, l.yaw)
		if not is_nan(h): _new_engine(q, h, l.yaw); Game.save.track(Game.parked.at(Game.parked.size() - 1)); return
func _new_engine(q: Vector2, h: float, yaw: float) -> void:
	var c := Game.new_car("truck", q.x, q.y, h, yaw, 0xb01c14, -8800)
	c.service = 2; c.lights_off = true; c.curb = true; c.loose = false
	Game.parked.add(c)
## A cheat: one stands next to the player. False: there is no room.
func deliver() -> bool:
	var p := Game.player
	for r: float in [7.0, 10.0, 14.0, 19.0]: for a in 12:
		var q := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw + a * TAU / 12.0) * r
		for yaw: float in [p.yaw, p.yaw + PI / 2]:
			var h := Game.map.height(q.x, q.y, p.h, 1.0)
			if is_nan(h) or Game.map.car_blocked(q.x, q.y, yaw, 9.0, 3.0, h, 1e6) or not Game.boxes_near(q.x, q.y, 6.0, null).is_empty(): continue
			_new_engine(q, h, yaw)
			Game.parked.at(Game.parked.size() - 1).curb = false
			return true
	return false
## Level ground without walls for a long vehicle, off the lanes, reachable from a street.
static func room(at: Vector2, yaw: float) -> float:
	var m := Game.map
	var h := m.height(at.x, at.y, 0.0, 50.0)
	if is_nan(h) or m.car_blocked(at.x, at.y, yaw, 9.5, 3.4, h, 1e6) or m.near_lane(at.x, at.y, 3.2, false) >= 0 or not m.nav_free(at.x, at.y): return NAN
	for i in 5:
		var q := at + Vector2.from_angle(yaw) * (i - 2) * 2.2
		var g := m.height(q.x, q.y, h, 1.0)
		if is_nan(g) or absf(g - h) > 0.6 or m.wet(q.x, q.y) == 1: return NAN
	if not Game.parked.near(at.x, at.y, 7.0).is_empty(): return NAN
	var l := Game.jobs.near_lane(at.x, at.y, 45.0)
	return h if l and m.nav_path(at.x, at.y, l.x, l.y).size() > 0 else NAN

# ---------- on and off ----------
func on() -> bool: return kind != ""
func toggle() -> void:
	var p := Game.player
	if on(): Game.jobs.fail(tr("End of shift.")); return
	var what := of(p.car) if p.mode == PlayerBody.CAR else ""
	if what == "": Bus.note.emit("That takes a taxi, an ambulance, a police car or a fire engine."); return
	if not Game.classic.on: Bus.note.emit("In classic mode only."); return
	if Game.jobs.state == "active" and not Game.story.wants("work"): Bus.note.emit("One job at a time."); return
	if Game.classic.level() > 0: Bus.note.emit("Not with the police behind you."); return
	Game.story.lend()
	kind = what; car = p.car; streak = 0; _off = 0.0; _spare = 0.0
	if not _next(): kind = ""; car = null; Bus.note.emit("Nothing to do right now."); return
	Bus.banner.emit(tr(NAMES[kind]), tr({ "taxi": "Pick them up, bring them there, spare the lamp posts", "medic": "To the hospital before it is too late", "police": "Stop the wanted driver", "fire": "Fire button: water" }[kind]), "")
## The next one. False: there is no place for it.
func _next() -> bool:
	_drop()
	_t = 0.0; _calm = 1.0; _stop = 0.0; goal = {}
	var ok := false
	match kind:
		"taxi", "medic": ok = _fare()
		"police": ok = _wanted()
		"fire": ok = _blaze()
	if not ok: return false
	_limit += _spare
	Game.jobs.state = "active"
	Game.jobs.job = { "kind": "duty", "title": NAMES[kind], "who": "dispatch", "steps": [], "i": 0, "time": 0.0, "limit": _limit, "reward": 0 }
	return true
func clear() -> void: _drop(); kind = ""; car = null; fires.clear(); goal = {}
func _drop() -> void:
	if one: Game.classic.others.erase(one); one = null
	if _tag: _tag.queue_free(); _tag = null
	fires.clear()
func _paid(n: int, text: String) -> void:
	streak += 1
	best[kind] = maxi(best.get(kind, 0), streak)
	Game.money += n
	Game.feats.note("taxi" if kind == "taxi" else "service")
	var won := ""
	if kind in ["police", "medic"]:
		_spare = minf(SPARE, _saved() + BONUS)
		won = " · " + tr("+%d s") % roundi(BONUS)
	Bus.banner.emit("+" + Game.money_text(n), text + " · " + tr("%d in a row") % streak + won, "good")
	Game.sound.ui("good", -6.0)
	Game.save.due = true
	if not _next(): Game.jobs._end(); clear()
## What is left of the seconds won: the regular time goes first.
func _saved() -> float: return clampf(_limit - _t, 0.0, _spare)
func _miles(ax: float, ay: float, bx: float, by: float) -> float:
	var l := 0.0
	var way := Game.map.street_route(ax, ay, bx, by)
	for i in way.size() - 1: l += way[i].distance_to(way[i + 1])
	return l if l > 0.0 else Vector2(bx - ax, by - ay).length() * 1.4

# ---------- taxi, ambulance ----------
## A lane where one can stop, with a pavement beside it: { x, y, h, side }.
func _kerb(d0: float, d1: float) -> Dictionary:
	var m := Game.map
	for i in 40:
		var q := Game.jobs._pick(Game.jobs.lanes(), car.x, car.y, d0, d1)
		if q.is_empty() or not m.nav_free(q.x, q.y) or m.nav_path(car.x, car.y, q.x, q.y).is_empty(): continue
		for r: float in [4.0, 5.0, 6.2]:
			for s: float in [-1.0, 1.0]:
				var at := Vector2(q.x, q.y) + Vector2.from_angle(q.yaw + PI / 2) * r * s
				var h := m.height(at.x, at.y, q.h + 0.3, 1.0)
				if is_nan(h) or m.near_lane(at.x, at.y, 2.6, false) >= 0 or not Jobs.roomy(m, at.x, at.y, h) or not m.nav_clear(at.x, at.y, q.x, q.y): continue
				q.side = Vector3(at.x, at.y, h)
				return q
	return {}
func _fare() -> bool:
	var q := _kerb(60.0, 260.0)
	if q.is_empty(): return false
	one = Game.witness.person(null, q.side, atan2(q.y - q.side.y, q.x - q.side.x))
	goal = q; phase = "fetch"
	_limit = Game.secs(_miles(car.x, car.y, q.x, q.y) / RULES.fetch_pace + RULES.fetch_secs)
	_tag = Game.witness.tag(tr("TAXI!") if kind == "taxi" else tr("Help!"), Game.hex(COLOR[kind]))
	return true
func _on_board() -> void:
	Game.classic.others.erase(one); one = null
	Game.sound.play("door_shut", car.x, car.y, car.h + 1.0, -5.0)
	if _tag: _tag.queue_free(); _tag = null
	var from := Vector2(car.x, car.y)
	if kind == "medic":
		var p := Game.places.nearest("clinic")
		var l := Game.jobs.near_lane(p.x, p.y, 60.0) if p else {}
		goal = l if l else p
	else: goal = _kerb(180.0, 650.0)
	if goal.is_empty(): Game.jobs.fail(tr("End of shift.")); return
	_spare = _saved()
	phase = "bring"; _t = 0.0
	goal.way = _miles(from.x, from.y, goal.x, goal.y)
	_limit = Game.secs(goal.way / PAY[kind].pace + PAY[kind].secs) + _spare
	Game.jobs.job.limit = _limit
	if kind == "taxi": Bus.said.emit([{ "who": "fare", "text": FARES[randi() % FARES.size()] }, { "who": "fare", "text": tr("To %s, please.") % Game.jobs.place_name(goal.x, goal.y) }], true)
	else: Bus.say("fare", "It only hurts when we stop.")
func _carry(dt: float) -> void:
	var p := Game.player
	var near := Vector2(car.x - goal.x, car.y - goal.y).length()
	var stands := p.car == car and p.speed() < 1.2
	if phase in ["fetch", "board"]:
		if one not in Game.classic.others: Game.jobs.fail(tr("Your customer is lying in the street.")); return
		var o := one.officer
		var side := Vector2(o.x - car.x, o.y - car.y).length()
		if _tag: _tag.position = World.to_godot(o.x, o.y, o.h + 2.5 * Game.size); _tag.visible = phase == "fetch"
		if stands and minf(near, side) < STOP + 2.0:
			phase = "board"
			var door := Classic._nearest_on_box(o.x, o.y, car)
			o.aim = 0
			Game.classic._step_officer(one, door, dt, 1.4 if kind == "medic" else 2.6)
			_stop += dt
			if car.distance_to_point(o.x, o.y) < 0.8 or _stop > 9.0: _on_board()
			return
		phase = "fetch"; _stop = 0.0
		o.state = 7 if kind == "medic" else 1
		o.pace = 0.0
		o.aim = 7 if kind == "taxi" else 0
		o.place(o.x, o.y, o.h, (Vector2(p.x, p.y) - Vector2(o.x, o.y)).angle())
		return
	if near < STOP and stands:
		_stop += dt
		if _stop < 0.4: return
		var left := maxf(0.0, _limit - _t)
		if kind == "taxi":
			var tip := roundi(left * RULES.tip * _calm)
			var n := roundi((PAY.taxi.base + goal.way * PAY.taxi.per_m) * (1.0 + PAY.taxi.row * minf(streak, 10))) + tip
			_walk_off()
			Bus.say("fare", PAID[randi() % PAID.size()] if _calm > 0.4 else tr("I'll walk home, thank you."))
			_paid(n, tr("Fare") + (" · " + tr("tip %s") % Game.money_text(tip) if tip else ""))
		else: _paid(roundi((PAY.medic.base + goal.way * PAY.medic.per_m) * (1.0 + PAY.medic.row * minf(streak, 10))), tr("Patient delivered"))
	else: _stop = 0.0
## The passenger gets out and goes on foot.
func _walk_off() -> void:
	var a := car.yaw - PI / 2 * (-1.0 if Game.left_hand else 1.0)
	var at := Vector2(car.x, car.y) + Vector2.from_angle(a) * (car.W / 2 + 0.7)
	if Game.map.blocked(at.x, at.y, car.h): return
	var q := Witness.Person.new()
	q.unit = Game.witness.person(null, Vector3(at.x, at.y, car.h), a)
	Game.witness.people.append(q)
	Game.witness._give_up(q)
	Game.sound.play("door_open", car.x, car.y, car.h + 1.0, -5.0)

# ---------- police ----------
func _wanted() -> bool:
	for i in 30:
		var q := Game.jobs._pick(Game.jobs.lanes(), car.x, car.y, 90.0, 220.0)
		if q.is_empty() or not Game.map.nav_free(q.x, q.y) or not Game.boxes_near(q.x, q.y, 5.0, null).is_empty(): continue
		var c := Game.new_car("car", q.x, q.y, q.h, q.yaw, Game.CAR_COLORS[randi() % Game.CAR_COLORS.size()], -8900 - randi() % 90)
		c.hp = Classic.max_hp(c)
		one = Classic.Unit.new()
		one.car = c; one.side_of = "target"
		one.driver = PlayerBody.new(Game.map, q.x, q.y, q.yaw)
		one.driver.enter(c); one.driver.crash = Game.crash
		one.pace = minf(19.0, 14.0 + streak * 0.6)
		one.to = Game.story._flee(c)
		Game.classic.others.append(one)
		car.siren = true
		_limit = Game.secs(PAY.police.secs); phase = "chase"
		Bus.say("dispatch", Lang.vehicle(tr("Wanted driver in a {car}. Push it off the road or shoot it to pieces."), c.color, c.type))
		return true
	return false
func _chase(dt: float) -> void:
	var c := one.car
	if c.wreck: _paid(roundi(PAY.police.base * (1.0 + PAY.police.row * minf(streak, 10))), tr("Wanted driver stopped")); return
	if Vector2(c.x, c.y).distance_to(one.to) < 14.0: one.to = Game.story._flee(c)
	var close := Vector2(c.x - car.x, c.y - car.y).length() < 9.0
	_stop = _stop + dt if close and c.v < 1.5 else 0.0
	if Classic.hp_of(c) < Classic.max_hp(c) * 0.4 or _stop > 2.5:
		# Gives up: the car stays, the driver walks off with the hands up.
		var k := Game.classic
		k.others.erase(one)
		c.loose = true; c.lights_off = true; c.v = 0.0
		Game.parked.add(c)
		var side := Vector2.from_angle(c.yaw + PI / 2) * (c.W / 2 + 0.7)
		var q := Witness.Person.new()
		q.unit = Game.witness.person(null, Vector3(c.x + side.x, c.y + side.y, c.h), c.yaw + PI / 2)
		q.role = "caught"
		Game.witness.people.append(q)
		one = null
		_paid(roundi(PAY.police.alive * (1.0 + PAY.police.row * minf(streak, 10))), tr("Arrested alive"))

# ---------- fire ----------
func _blaze() -> bool:
	var q := _kerb(110.0, 420.0)
	if q.is_empty(): return false
	goal = q; phase = "go"; car.siren = true
	var n := 3 + mini(4, streak / 2)
	for i in 40:
		if fires.size() >= n: break
		var at := Vector2(q.side.x, q.side.y) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 6.0)
		var h := Game.map.height(at.x, at.y, q.side.z, 1.0)
		if is_nan(h) or Game.map.blocked(at.x, at.y, h) or Game.map.near_lane(at.x, at.y, 1.6, false) >= 0 or not Game.map.nav_clear(q.x, q.y, at.x, at.y): continue
		if fires.any(func(f: Dictionary) -> bool: return Vector2(f.x, f.y).distance_to(at) < 1.8): continue
		fires.append({ "x": at.x, "y": at.y, "h": h, "left": 1.0 })
	if fires.is_empty(): return false
	_limit = Game.secs(_miles(car.x, car.y, q.x, q.y) / PAY.fire.pace + PAY.fire.secs)
	Bus.say("dispatch", tr("Fire %s. Take the big red one.") % Game.jobs.on(q.x, q.y))
	return true
func _burn(dt: float) -> void:
	var p := Game.player
	for f in fires:
		if Vector2(f.x - p.x, f.y - p.y).length() > 120.0: continue
		Game.fx.fire(f.x, f.y, f.h + 0.1, 0.5 + 0.9 * f.left, 0.4 + 1.1 * f.left, dt)
		if p.mode == PlayerBody.FOOT and Vector2(p.x - f.x, p.y - f.y).length() < 1.3: Game.classic.hurt_player(12.0 * dt)
		f.left = minf(1.0, f.left + dt * 0.04)
	if fires.is_empty(): _paid(roundi((PAY.fire.base + maxf(0.0, _limit - _t)) * (1.0 + PAY.fire.row * minf(streak, 10))), tr("Fire is out"))
## The water cannon of a fire engine, held.
func hose() -> void: _jet = 0.12
func _water(dt: float) -> void:
	_jet -= dt; _hiss -= dt
	if _jet <= 0.0: return
	var p := Game.player
	if p.car == null or p.car.service != 2: _jet = 0.0; return
	var dir := Game.weapons._dir()
	var from := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * (p.car.L / 2 - 1.6)
	var reach := HOSE
	if Game.classic.aim != Vector2.INF and Game.classic.aim.distance_to(from) > 0.5: dir = (Game.classic.aim - from).normalized(); reach = clampf(from.distance_to(Game.classic.aim), 2.0, HOSE)
	var t := 0.75
	var top := 2.6
	var v := Vector3(dir.x * reach / t, dir.y * reach / t, (9.81 * t * t / 2.0 - top) / t)
	for i in 3: Game.fx.spray(from.x + dir.x * i * 0.4, from.y + dir.y * i * 0.4, p.h + top, v, dt * 240.0)
	var end := from + dir * reach
	for i in range(4, 25):
		var q := from + dir * reach * i / 24.0
		if Game.map.shot_blocked(q.x, q.y, p.h + top * 0.7): end = q; break
	Game.fx.particles.add(Particles.SMOKE, Vector3(end.x, end.y, p.h + 0.3), Vector3(randf_range(-1, 1), randf_range(-1, 1), 1.2), Vector2(0.5, 1.8), 0.7, Color(Effects.WATER, 0.3), 2.0, -0.3, 0.2)
	if _hiss <= 0.0: _hiss = 0.55; Game.sound.play("splash", end.x, end.y, p.h, -12.0, randf_range(1.2, 1.5))
	for f: Dictionary in fires.duplicate():
		if Geometry2D.get_closest_point_to_segment(Vector2(f.x, f.y), from + dir.limit_length(minf(1.5, from.distance_to(end))), end + dir).distance_to(Vector2(f.x, f.y)) > 2.6: continue
		f.left -= dt * 0.75
		Game.fx.smoke(f.x, f.y, f.h + 0.4, 0.8, 1.6, Effects.STEAM, 0.25)
		if f.left <= 0.0: fires.erase(f); Game.sound.play("good", f.x, f.y, f.h, -16.0)
	Game.blaze.wet(end.x, end.y, 2.6, dt, 1.6)
	for c: CarBody in Game.classic.burning.duplicate():
		if not c.wreck and Vector2(c.x, c.y).distance_to(end) < 3.5: c.burn = 0.0; c.hp = maxf(c.hp, Classic.max_hp(c) * 0.2); Game.classic.burning.erase(c)
	if Game.traffic: Game.traffic.scare(end.x, end.y, 4.0, 3.0)

# ---------- frame ----------
func update(dt: float) -> void:
	_water(dt)
	if not on(): return
	if Game.jobs.job.get("kind", "") != "duty": clear(); return
	var p := Game.player
	if not Game.feats.on("clock"): _t += dt
	Game.jobs.job.time = _t
	if car.wreck or p.soak > 1.0 and p.car == car: Game.jobs.fail(tr("The vehicle is gone. So is the job.")); return
	_off = 0.0 if p.car == car else _off + dt
	if _off > LEFT: Game.jobs.fail(tr("You left the vehicle.")); return
	if _t > _limit: Game.jobs.fail("Out of time."); return
	if Game.classic.level() >= 3 and kind == "taxi" and phase == "bring": Game.jobs.fail(tr("Your customer jumped out. Something about the sirens.")); return
	match kind:
		"taxi", "medic": _carry(dt)
		"police": _chase(dt)
		"fire": _burn(dt)
## The vehicle hit something: passengers notice.
func bumped(speed: float) -> void:
	if phase != "bring" or speed < 5.0: return
	_calm = maxf(0.0, _calm - speed * 0.02)
	if kind == "medic": _t += speed * 0.25
func target() -> Dictionary:
	var c: int = COLOR[kind]
	if _off > 0.5: return { "x": car.x, "y": car.y, "h": car.h, "color": c, "label": tr("Back to the vehicle: %d") % ceili(LEFT - _off), "booth": false }
	match phase:
		"fetch", "board":
			var o := one.officer
			return { "x": o.x, "y": o.y, "h": o.h, "color": c, "label": (tr("Pick up the fare") if kind == "taxi" else tr("Pick up the patient")) + " · " + Game.jobs.place_name(goal.x, goal.y), "booth": false }
		"bring": return { "x": goal.x, "y": goal.y, "h": goal.h, "color": c, "label": (tr("Bring them to %s") % Game.jobs.place_name(goal.x, goal.y)) if kind == "taxi" else tr("To the hospital"), "booth": false }
		"chase": return { "x": one.car.x, "y": one.car.y, "h": one.car.h, "color": c, "label": tr("Stop the wanted driver"), "booth": false }
	return { "x": goal.x, "y": goal.y, "h": goal.h, "color": c, "label": tr("Put out the fire: %d left") % fires.size(), "booth": false }
