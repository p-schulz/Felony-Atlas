class_name Classic
## Classic mode (port of web/src/play/classic.js): heat 0-5, police cars that chase on the
## streets and officers who arrest on foot, a pistol, vehicle damage with burning wrecks,
## people who are knocked down and fade, health, and a tank parked somewhere on the map.

const HP := { "car": 260.0, "van": 320.0, "bus": 520.0, "truck": 520.0, "tank": 2500.0 }
const POLICE_HP := 340.0
const WITNESS := 45.0              # police within this distance see a crime
const TANK_HINT := 45.0            # seconds the arrow points to the tank
const SCANNER: Array[String] = ["", "All units: suspect wanted for questioning in the area.", "All units: suspect is armed. Approach with care.",
	"All units: pursuit in progress. Requesting backup.", "All units: shots fired. Roadblocks authorised.", "All units: use every means available."]
const CRIMES := { "shot": 0.1, "knockdown": 0.6, "carjack": 0.0, "wreck": 0.7, "police": 1.0, "cannon": 0.5, "ram": 0.15 }

class Unit:
	var car: CarBody
	var driver: PlayerBody
	var officer: PedBody
	var path := PackedVector2Array()
	var path_at := -9.0
	var goal := Vector2.ZERO
	var foot_path := PackedVector2Array()
	var foot_path_at := -9.0
	var stuck := 0.0
	var rev := 0.0
	var side := 0.0
	var side_aim := Vector2.ZERO
	var leaving := false
	var grab := 0.0

signal respawned

var on := false
var heat := 0.0
var seen := 99.0                   # seconds since the police last saw the player
var health := 100.0
var hurt := 99.0
var police: Array[Unit] = []
var downed: Array[Dictionary] = [] # { ped, t }
var shells: Array[Dictionary] = []
var burning: Array[CarBody] = []
var smoking: Array[CarBody] = []
var cool := 0.0
var down := ""                     # "arrest" or "knockout" until the respawn
var tank: CarBody
var tank_hint := 0.0
var turret := 0.0                  # -1 .. 1
var aim := Vector2.INF             # the crosshair on the ground, with mouse aim
var stats := { "shots": 0, "shells": 0, "knockdowns": 0, "wrecks": 0, "arrests": 0, "knockouts": 0, "units": 0 }
var _spawn_at := 0.0
var _down_t := 0.0
var _t := 0.0
var _next := 1

static func max_hp(c: CarBody) -> float: return POLICE_HP if c.police else float(HP.get(c.type, 260.0))
static func hp_of(c: CarBody) -> float:
	if c.hp < 0.0 and not c.wreck and c.burn <= 0.0: c.hp = max_hp(c)
	return c.hp
func level() -> int: return clampi(floori(heat), 0, 5)
func frozen() -> bool: return down != ""

func set_enabled(value: bool) -> bool:
	var p := Game.player
	if not value and p.mode == PlayerBody.CAR and (p.car.police or p.car.type == "tank"): Bus.note.emit("Leave this vehicle first."); return false
	on = value
	if on:
		if not tank: _place_tank()
		if tank:
			tank_hint = TANK_HINT
			var d := Vector2(tank.x - p.x, tank.y - p.y)
			var area: String = { "military": ", on the army grounds", "industrial": ", on industrial land", "lot": ", in a car park", "open": ", in the open" }.get(tank.where, "")
			var names := Game.world.district_names(Game.world.district_at(tank.x, tank.y))
			var where := "%d m %s%s%s" % [roundi(d.length() / 10.0) * 10, Jobs.compass(d.x, d.y), area, " in " + names[0] if names else ""]
			Bus.said.emit([{ "who": "tipster", "text": "Word is an army tank stands unguarded, %s." % where },
				{ "who": "tipster", "text": "Nobody's watching it. Follow the green arrow. You didn't hear it from me." }], false)
	else:
		tank_hint = 0.0; heat = 0.0; health = 100.0
		police.clear()
		if tank and p.car != tank: Game.parked.erase(tank); tank = null
	return true

# ---------- crimes and heat ----------
func _witnessed(x: float, y: float) -> bool:
	for u in police:
		if u.leaving: continue
		if Vector2(u.car.x - x, u.car.y - y).length() < WITNESS or (u.officer and Vector2(u.officer.x - x, u.officer.y - y).length() < WITNESS): return true
	return false
func crime(kind: String, x: float, y: float) -> void:
	if not on: return
	var base: float = CRIMES.get(kind, 0.3)
	var saw := _witnessed(x, y)
	var before := level()
	heat = minf(5.99, heat + (base if kind == "police" or not saw else maxf(base * 2.0, 1.0 if kind == "carjack" else 0.6)))
	if saw or kind == "police": seen = 0.0
	Game.radio.crime(kind, level() > before, saw or kind == "police")
	if level() > before: Bus.say("scanner", SCANNER[level()])

# ---------- police ----------
func _spawn_unit() -> void:
	var p := Game.player
	var far: Array[Dictionary] = []
	for q in Game.jobs.lanes():
		var d := Vector2(q.x - p.x, q.y - p.y).length()
		if d > 90.0 and d < 170.0 and Game.map.nav_free(q.x, q.y): far.append(q)
	if far.is_empty(): return
	var q := far[Game.rng.randi() % far.size()]
	var u := Unit.new()
	u.car = Game.new_car("car", q.x, q.y, q.h, q.yaw, 0xeef0f2, -5000 - _next)
	_next += 1
	u.car.L = 4.8; u.car.W = 1.9; u.car.H = 1.5; u.car.police = true; u.car.siren = true; u.car.hp = POLICE_HP
	u.driver = PlayerBody.new(Game.map, q.x, q.y, q.yaw)
	u.driver.enter(u.car)
	police.append(u)
	stats.units += 1
func _get_out(u: Unit) -> void:
	var c := u.car
	var d := c.W / 2.0 + 0.6
	var o := PedBody.new()
	o.id = -7000 - _next; _next += 1
	o.size = 1.02; o.shirt_hex = 0x22345e; o.scale = 1.0
	o.place(c.x - sin(c.yaw) * d, c.y + cos(c.yaw) * d, c.h, c.yaw)
	u.officer = o
	u.foot_path_at = -9.0
## Steers a police car toward the player over the streets.
func _drive(u: Unit, dt: float) -> Intent:
	var p := Game.player
	var c := u.car
	var here := Vector2(c.x, c.y)
	var k := Intent.new()
	var goal := Vector2(p.x, p.y)
	if u.leaving: goal = here * 2.0 - goal
	elif p.mode == PlayerBody.CAR: goal += Vector2(p.vx, p.vy) * 0.4
	var d := here.distance_to(goal)
	if not u.leaving and (u.path.is_empty() or _t - u.path_at > 1.0 or u.goal.distance_to(goal) > 8.0):
		u.path = Game.map.nav_path(c.x, c.y, goal.x, goal.y)
		if u.path.is_empty(): u.path = PackedVector2Array([goal])
		u.path_at = _t; u.goal = goal
	var to := goal
	if u.side > 0.0: u.side -= dt; to = u.side_aim
	elif not u.leaving and not (d < 20.0 and Game.map.nav_clear(c.x, c.y, goal.x, goal.y)):
		while u.path.size() > 1 and here.distance_to(u.path[0]) < 6.0: u.path.remove_at(0)
		to = u.path[0]
	var e := angle_difference(u.driver.yaw, (to - here).angle())
	var fwd := u.driver.forward_speed()
	var want := 5.0 if absf(e) > 1.2 else (9.0 if absf(e) > 0.5 else 22.0)
	# Close in on a driver; pull up short of someone on foot.
	if not u.leaving and d < 15.0: want = minf(want, 8.0 + p.speed())
	if not u.leaving and d < 25.0 and (p.mode == PlayerBody.FOOT or p.speed() < 2.0): want = minf(want, maxf(0.0, (d - 7.0) * 0.8))
	k.left = e > 0.06; k.right = e < -0.06
	k.up = fwd < want and absf(e) < 2.3
	k.down = fwd > want + 2.5
	k.brake = absf(e) > 1.0 and fwd > 9.0
	# Stuck: back up with the wheel the other way, then aim to the side for a moment.
	if u.rev > 0.0:
		u.rev -= dt
		if u.rev <= 0.0: u.side = 1.6; u.side_aim = here + Vector2.from_angle(u.driver.yaw + (0.9 if Game.rng.randf() < 0.5 else -0.9)) * 10.0
		var back := Intent.new()
		back.down = true; back.left = e < 0.0; back.right = e > 0.0
		return back
	if k.up and u.driver.speed() < 1.0:
		u.stuck += dt
		if u.stuck > 1.2: u.stuck = 0.0; u.rev = 1.2; u.path.clear()
	else: u.stuck = 0.0
	if absf(e) >= 2.3 and absf(fwd) < 2.0: u.rev = 0.9
	return k
func _step_officer(u: Unit, to: Vector2, dt: float) -> void:
	const SPEED := 5.3
	var o := u.officer
	var m := Game.map
	var here := Vector2(o.x, o.y)
	if not m.nav_clear(o.x, o.y, to.x, to.y):
		if u.foot_path.is_empty() or _t - u.foot_path_at > 0.8:
			u.foot_path = m.nav_path(o.x, o.y, to.x, to.y)
			if u.foot_path.is_empty(): u.foot_path = PackedVector2Array([to])
			u.foot_path_at = _t
		while u.foot_path.size() > 1 and here.distance_to(u.foot_path[0]) < 1.5: u.foot_path.remove_at(0)
		to = u.foot_path[0]
	var d := here.distance_to(to)
	if d < 0.05: o.state = 1; return
	var yaw := (to - here).angle()
	var s := Vector2.from_angle(yaw) * minf(d, SPEED * dt)
	if not m.blocked(here.x + s.x, here.y + s.y, o.h): here += s
	elif not m.blocked(here.x + s.x, here.y, o.h): here.x += s.x
	elif not m.blocked(here.x, here.y + s.y, o.h): here.y += s.y
	var g := m.height(here.x, here.y, o.h, 1.0)
	o.place(here.x, here.y, o.h if is_nan(g) else g, yaw)
	o.state = 0
	o.gait += SPEED * dt * 3.6
static func _nearest_on_box(x: float, y: float, c: CarBody) -> Vector2:
	var q := Vector2(x - c.x, y - c.y).rotated(-c.yaw)
	return Vector2(clampf(q.x, -c.L / 2 - 0.4, c.L / 2 + 0.4), clampf(q.y, -c.W / 2 - 0.4, c.W / 2 + 0.4)).rotated(c.yaw) + Vector2(c.x, c.y)
func _update_police(dt: float) -> void:
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	var active: Array[Unit] = police.filter(func(u: Unit) -> bool: return not u.leaving)
	if active.size() < level() and _t > _spawn_at: _spawn_unit(); _spawn_at = _t + 2.5
	for i in range(level(), active.size()): active[i].leaving = true; active[i].car.siren = false
	for u: Unit in police.duplicate():
		var c := u.car
		if c.wreck: police.erase(u); continue
		var d := Vector2(c.x - p.x, c.y - p.y).length()
		if u.officer:
			var o := u.officer
			if u.leaving or (driving and p.speed() > 4.0 and Vector2(o.x - p.x, o.y - p.y).length() > 8.0):
				# Back to the car.
				_step_officer(u, Vector2(c.x, c.y), dt)
				if c.distance_to_point(o.x, o.y) < 1.0: u.officer = null
			else:
				_step_officer(u, _nearest_on_box(o.x, o.y, p.car) if driving else Vector2(p.x, p.y), dt)
				var reach := absf(o.h - p.h) < 1.5 and (p.car.distance_to_point(o.x, o.y) < 0.9 and p.speed() < 1.5 if driving else Vector2(o.x - p.x, o.y - p.y).length() < 1.0)
				u.grab = u.grab + dt if reach else 0.0
				if u.grab > (0.8 if driving else 0.5): bust("arrest"); return
			_run_car(u, dt, Intent.parked())
			continue
		if u.leaving and (d > 110.0 or c.out > 0.0):
			c.out += dt
			if c.out >= 1.2: police.erase(u)
			continue
		var keys := _drive(u, dt)
		# Close, and the player on foot or stopped: an officer gets out.
		if not u.leaving and d < 14.0 and (not driving or p.speed() < 2.0) and u.driver.speed() < 3.0: _get_out(u); keys = Intent.parked()
		_run_car(u, dt, keys)
func _run_car(u: Unit, dt: float, keys: Intent) -> void:
	var near := Game.boxes_near(u.car.x, u.car.y, 25.0, u.car)
	var steps := ceili(dt / 0.02)
	for i in steps: u.driver.update(dt / steps, keys, near)
	Game.sound.impacts(u.driver)
	u.driver.impacts.clear()       # collisions count from the player's side

# ---------- damage ----------
## cause: "shot", "blast", "impact" or "self". Shooting or blowing up police is a crime.
func damage(c: CarBody, amount: float, cause := "shot") -> void:
	if c == null or c.wreck or c.rail or amount <= 0.0: return
	hp_of(c)
	c.hp -= amount
	if (cause == "shot" or cause == "blast") and c.police and _t - c.crime_at > 3.0: c.crime_at = _t; crime("police", c.x, c.y)
	if c.hp <= 0.0 and c.burn <= 0.0:
		var mine := c == Game.player.car
		c.hp = 0.0
		c.burn = 4.0 if mine else 2.2
		c.siren = false
		burning.append(c)
		if mine: Bus.say("self", "It's on fire. Get out, now.", true)
func _wreck(c: CarBody) -> void:
	c.wreck = true; c.lights_off = true; c.siren = false; c.brake = 0; c.v = 0.0; c.burn = 0.0
	if c.is_simulated():
		# It leaves the simulation and stays where it is.
		Game.traffic.remove_vehicle(c)
		c.out = 0.0
		c.settle()
		Game.parked.add(c)
	else:
		for u: Unit in police.duplicate():
			if u.car != c: continue
			police.erase(u)
			if not Game.parked.has(c): Game.parked.add(c)
			if u.officer: knockdown(u.officer, c.x, c.y, true)
	c.curb = false; c.loose = true; c.smoke = 10.0
	smoking.append(c)
	stats.wrecks += 1
	Game.fx.explosion(c.x, c.y, c.h, 1.6 if c.type == "tank" else 1.0)
	blast(c.x, c.y, c.h, 6.0, 280.0, c)
func blast(x: float, y: float, h: float, r: float, dmg: float, source: CarBody) -> void:
	var p := Game.player
	Game.map.knock_near(x, y, r * 0.8, 10.0)
	if Game.traffic:
		Game.traffic.scare(x, y, 60.0, 14.0)
		for q: PedBody in Game.traffic.peds_near(x, y, r):
			if Vector2(q.x - x, q.y - y).length() < r: knockdown(q, x, y, false, 1.4); crime("knockdown", q.x, q.y)
	for u in police:
		if u.officer and Vector2(u.officer.x - x, u.officer.y - y).length() < r: knockdown(u.officer, x, y, true); u.officer = null; crime("police", x, y)
	for c in Game.boxes_near(x, y, r + 8.0, source):
		if c.wreck or c.solid_only: continue
		var d := c.distance_to_point(x, y)
		if d < r: damage(c, dmg * (1.0 - d / r) * (0.1 if c.type == "tank" else 1.0), "blast")
	if p.mode == PlayerBody.FOOT:
		var d := Vector2(p.x - x, p.y - y).length()
		if d < r and absf(p.h - h) < r: hurt_player(75.0 * (1.0 - d / r))
func hurt_player(n: float) -> void:
	if not on or frozen() or n <= 0.0: return
	health -= n; hurt = 0.0
	if health <= 0.0: health = 0.0; bust("knockout")
## Someone falls over, pushed away from (fx, fy), and fades after a while.
func knockdown(q: PedBody, fx: float, fy: float, officer := false, power := 1.0) -> void:
	var x := q.x + q.ox
	var y := q.y + q.oy
	var yaw := atan2(q.y - fy, q.x - fx) if q.x != fx or q.y != fy else q.yaw
	if Game.traffic:
		if not officer: Game.traffic.remove_ped(q)
		Game.traffic.scare(x, y, 30.0, 10.0)
	if Settings.get_value("blood"): Game.blood.hit(x, y, q.h, cos(yaw), sin(yaw), power)
	var o := PedBody.new()
	o.id = q.id; o.size = q.size; o.state = 1; o.shirt = q.shirt; o.shirt_hex = q.shirt_hex; o.scale = q.scale; o.fall = 0.01
	o.place(x, y, q.h, yaw)
	downed.append({ "ped": o, "t": 0.0 })
	stats.knockdowns += 1
	Game.sound.play("body", x, y, q.h + 0.5, -2.0 + 2.0 * power)

# ---------- weapons ----------
func fire() -> void:
	if not on or frozen() or cool > 0.0: return
	var p := Game.player
	if p.mode == PlayerBody.CAR:
		if p.car.type == "tank": _cannon()
		else: Bus.note.emit("No shooting from the wheel."); cool = 1.0
		return
	cool = 0.32
	stats.shots += 1
	Game.sound.play("shot", Game.player.x, Game.player.y, Game.player.h + 1.3, -3.0)
	if Game.traffic: Game.traffic.scare(p.x, p.y, 40.0, 9.0)
	var me := Vector2(p.x, p.y)
	# The target nearest the line of fire within 12 degrees and 30 m; with the mouse, what is
	# under the crosshair comes first.
	var best := { "score": INF, "kind": "" }
	var consider := func(o: RefCounted, at: Vector2, kind: String, r: float) -> void:
		var d := me.distance_to(at)
		if d > 30.0 or d < 0.3: return
		var a := absf(angle_difference(p.yaw, (at - me).angle()))
		if a > maxf(0.21, atan2(r, d)): return
		var s := a * 30.0 + d * 0.05
		if aim != Vector2.INF and at.distance_to(aim) < r + 1.2: s = -10.0 + at.distance_to(aim)
		if s < best.score: best.score = s; best.o = o; best.kind = kind; best.at = at
	if Game.traffic:
		for q: PedBody in Game.traffic.peds_near(p.x, p.y, 31.0): consider.call(q, Vector2(q.x + q.ox, q.y + q.oy), "ped", 0.4)
		for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 31.0): consider.call(c, Vector2(c.x, c.y), "vehicle", c.W / 2 + 0.3)
	for u in police:
		if u.officer: consider.call(u.officer, Vector2(u.officer.x, u.officer.y), "officer", 0.4)
		consider.call(u.car, Vector2(u.car.x, u.car.y), "vehicle", 1.2)
	for c: CarBody in Game.parked.near(p.x, p.y, 31.0): if not c.wreck: consider.call(c, Vector2(c.x, c.y), "vehicle", c.W / 2 + 0.3)
	# Buildings stop the shot.
	var to: Vector2 = best.at - me if best.kind else Vector2.from_angle(p.yaw) * 30.0
	var dir := to.normalized()
	var end := to.length()
	var s := 0.5
	while s < end:
		if Game.map.blocked(p.x + dir.x * s, p.y + dir.y * s, p.h + 0.8): end = s; best.kind = ""; break
		s += 0.5
	var muzzle := Vector3(p.x + cos(p.yaw) * 0.55, p.y + sin(p.yaw) * 0.55, p.h + 1.3)
	Game.fx.flash(muzzle.x, muzzle.y, muzzle.z)
	Game.fx.tracer(muzzle, Vector3(p.x + dir.x * end, p.y + dir.y * end, p.h + 1.0 if best.kind == "vehicle" else muzzle.z - 0.2))
	crime("shot", p.x, p.y)
	match best.kind:
		"ped":
			knockdown(best.o, p.x, p.y, false, 0.6)
			crime("knockdown", best.at.x, best.at.y)
		"officer":
			for u: Unit in police.duplicate():
				if u.officer != best.o: continue
				knockdown(best.o, p.x, p.y, true, 0.6)
				# The car is left standing and can be taken.
				u.officer = null; u.car.siren = false
				police.erase(u)
				u.car.lights_off = true; u.car.loose = true; u.car.v = 0.0
				Game.parked.add(u.car)
			crime("police", p.x, p.y)
		"vehicle":
			Game.sound.play("hit_metal", best.at.x, best.at.y, p.h + 1.0, -4.0)
			damage(best.o, 22.0, "shot")
func _cannon() -> void:
	cool = 1.4
	stats.shells += 1
	var p := Game.player
	var a := p.yaw + p.car.turret_yaw
	var x := p.x - cos(p.yaw) * 0.4 + cos(a) * 5.3
	var y := p.y - sin(p.yaw) * 0.4 + sin(a) * 5.3
	Game.fx.flash(x, y, p.h + 1.86, 0.9)
	Game.sound.play("cannon", x, y, p.h + 1.86, 1.0)
	Game.fx.smoke(x, y, p.h + 1.86, 0.8, 1.2)
	shells.append({ "x": x, "y": y, "h": p.h + 1.86, "a": a, "d": 0.0, "mesh": Game.fx.shell() })
	crime("cannon", p.x, p.y)
func _update_shells(dt: float) -> void:
	for s: Dictionary in shells.duplicate():
		var near := Game.boxes_near(s.x, s.y, 16.0, Game.player.car)
		var hit := false
		for k in 8:
			s.x += cos(s.a) * 8.75 * dt; s.y += sin(s.a) * 8.75 * dt; s.d += 8.75 * dt
			hit = s.d > 90.0 or Game.map.blocked(s.x, s.y, s.h - 0.5)
			for c in near: hit = hit or c.distance_to_point(s.x, s.y) < 0.2
			if not hit and Game.traffic: hit = not Game.traffic.peds_near(s.x, s.y, 0.7).is_empty()
			if hit: break
		s.mesh.position = World.to_godot(s.x, s.y, s.h)
		if hit:
			Game.fx.explosion(s.x, s.y, s.h - 1.5, 1.3)
			blast(s.x, s.y, s.h - 1.5, 7.0, 560.0, Game.player.car)
			s.mesh.queue_free()
			shells.erase(s)

# ---------- tank ----------
func _tank_fits(x: float, y: float, yaw: float) -> float:
	var m := Game.map
	var h0 := m.height(x, y, 0.0, 50.0)
	if is_nan(h0): return NAN
	for i in 9:
		for j in 5:
			var q := Vector2(-4.2 + i, -2.2 + j * 1.1).rotated(yaw) + Vector2(x, y)
			var h := m.height(q.x, q.y, h0, 1.0)
			if is_nan(h) or absf(h - h0) > 0.7 or m.blocked(q.x, q.y, h0): return NAN
	for c: CarBody in Game.parked.near(x, y, 7.0): if Vector2(c.x - x, c.y - y).length() < 7.0: return NAN
	return NAN if m.near_lane(x, y, 4.0, false) >= 0 else h0
func _place_tank() -> void:
	var spots: Dictionary = Game.world.objects.get("spots", {})
	var lim := Game.world.half - 20.0
	for kind: String in ["military", "industrial", "lot", "open"]:
		var raw: Array = spots.get(kind, [])
		var list: Array[Vector2] = []
		for i in range(0, raw.size(), 2):
			var q := Vector2(raw[i], raw[i + 1])
			if absf(q.x) < lim and absf(q.y) < lim and q.distance_to(Game.jobs.booth_at) > 60.0: list.append(q)
		# Spread the search over the area, not just its first corner.
		for i in range(0, list.size(), maxi(1, floori(list.size() / 600.0))):
			var q := list[(i * 7919) % list.size()]
			for yaw: float in [0.0, PI / 2, PI / 4, -PI / 4]:
				var h := _tank_fits(q.x, q.y, yaw)
				if is_nan(h): continue
				tank = Game.new_car("tank", q.x, q.y, h, yaw, 0x66744a, -9000)
				tank.lights_off = true; tank.where = kind; tank.hp = HP.tank
				Game.parked.add(tank)
				return
## The player took a vehicle.
func entered(c: CarBody, from_traffic: bool) -> void:
	if not on: return
	if c == tank: heat = maxf(heat, 3.0); seen = 0.0; Bus.say("tipster", "That's army property. They'll send everything they have.", true)
	elif from_traffic: crime("carjack", c.x, c.y)
	elif c.police: crime("police", c.x, c.y)

# ---------- arrest and knock-out ----------
func bust(kind: String) -> void:
	if frozen(): return
	var arrest := kind == "arrest"
	var fine := mini(Game.money, maxi(100, roundi(Game.money * 0.1)) if arrest else 150 + roundi(Game.money * 0.05))
	Game.money -= fine
	down = kind; _down_t = 0.0
	stats["arrests" if arrest else "knockouts"] += 1
	Game.jobs.fail("You were arrested." if arrest else "You were knocked out.")
	Bus.banner.emit("Arrested" if arrest else "Knocked out", ("%s %s" % ["Fine" if arrest else "Hospital bill", Game.money_text(fine)]) if fine else "", "bad")
func _respawn() -> void:
	var p := Game.player
	if p.mode == PlayerBody.CAR:
		var c := p.car
		c.lights_off = true; c.loose = true; c.curb = false; c.v = 0.0
		if not c.wreck and c.burn > 0.0: c.burn = 0.01
		if not Game.parked.has(c): Game.parked.add(c)
	var at := Game.jobs.booth_front
	p.stand(at.x, at.y, p.surface(at.x, at.y, Game.jobs.booth_h, 50.0), (at - Game.jobs.booth_at).angle())
	heat = 0.0; health = 100.0; down = ""
	police.clear()
	respawned.emit()

# ---------- frame ----------
func update(dt: float) -> void:
	_t += dt
	cool = maxf(0.0, cool - dt)
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	if tank_hint > 0.0:
		tank_hint -= dt
		if not on or not tank or p.car == tank or Vector2(tank.x - p.x, tank.y - p.y).length() < 20.0: tank_hint = 0.0
	for d: Dictionary in downed.duplicate():
		var q: PedBody = d.ped
		d.t += dt
		q.fall = minf(1.0, q.fall + dt * 3.5)
		if d.t > 6.0: q.scale = maxf(0.0, 7.0 - d.t)
		if d.t > 7.0: downed.erase(d)
	# Burning vehicles explode; wrecks smoke for a while.
	for c: CarBody in burning.duplicate():
		c.burn -= dt
		if Game.rng.randf() < dt * 6.0: Game.fx.smoke(c.x, c.y, c.h + 1.2, 0.7, 1.6)
		if c.burn > 0.0: continue
		burning.erase(c)
		var inside := driving and p.car == c
		_wreck(c)
		if inside: bust("knockout")
	for c: CarBody in smoking.duplicate():
		c.smoke -= dt
		if Game.rng.randf() < dt * 2.5: Game.fx.smoke(c.x, c.y, c.h + 1.0, 0.6, 2.2)
		if c.smoke <= 0.0: smoking.erase(c)
	_update_shells(dt)
	if not on: return
	if frozen():
		_down_t += dt
		if _down_t > 2.6: _respawn()
		return
	# Collisions the player caused or suffered.
	for im in p.impacts:
		var ref: CarBody = im.ref
		if im.foot:
			if ref and _t - ref.hit_at > 0.6: ref.hit_at = _t; hurt_player((im.speed - 3.0) * 9.0)
			continue
		# Bumps under 4 m/s are free; the player's own vehicle takes a bit less.
		var dmg := maxf(0.0, im.speed - 4.0) * 7.0
		var in_tank := p.car != null and p.car.type == "tank"
		if p.car: damage(p.car, dmg * (0.03 if in_tank else 0.8), "self")
		if ref and not ref.rail:
			damage(ref, maxf(60.0, dmg * 4.0) if in_tank else dmg, "impact")
			if im.speed > 6.0 and p.speed() > 5.0: crime("ram", ref.x, ref.y)
	if p.landed > 4.0: hurt_player((p.landed - 4.0) * 11.0)
	hurt += dt
	if hurt > 8.0: health = minf(100.0, health + dt * 2.0)
	if p.car and p.car.type == "tank": p.car.turret_yaw = wrapf(p.car.turret_yaw + turret * 1.6 * dt, -PI, PI)
	_update_police(dt)
	# Heat cools down when nobody has seen the player for a while.
	var saw := false
	for u in police:
		if u.leaving: continue
		for at: Vector2 in [Vector2(u.car.x, u.car.y), Vector2(u.officer.x, u.officer.y) if u.officer else Vector2.INF]:
			if at.distance_to(Vector2(p.x, p.y)) < 50.0 and Game.map.nav_clear(at.x, at.y, p.x, p.y): saw = true
	seen = 0.0 if saw else seen + dt
	if heat > 0.0 and (seen > 25.0 or heat < 1.0): heat = maxf(0.0, heat - dt * (0.05 if heat < 1.0 else 0.12))
