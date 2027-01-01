class_name Medics
## Paramedics. When a pedestrian has died an ambulance may come (chance), a while after the death. Two people
## get out, try to help, carry the body to the ambulance on a stretcher and drive off. After an arrival
## no other team is sent for a while, and never a second one while the first is on its way.
## The vehicle and both medics are Classic.Units among the others ("medic"), so they can be hit like anyone.

static var chance := 0.25
const WAIT := 5.0                  # seconds from the death until they set off
const QUIET := 30.0                # seconds without another team after an arrival
const GIVE_UP := 45.0
const HELP := 7.0
const HELD := 8.0                  # seconds in a jam until they go on by foot
const RUN := 60.0                  # from at most this far
const JACKET := 0xe0561f

class Team:
	var van: Classic.Unit
	var crew: Array[Classic.Unit] = []
	var victim := {}               # an entry of Classic.downed
	var phase := "drive"           # drive, walk, help, carry, board, leave, strand
	var t := 0.0
	var close := 0.0               # seconds near the place without getting there
	var best := INF                # the nearest they came, and seconds since
	var held := 0.0
	var stretcher: Node3D

var teams: Array[Team] = []
var quiet_until := 0.0
var _calls: Array[Dictionary] = [] # { d, t }
var _next := 0

## Someone died: d is their entry in Classic.downed.
func died(d: Dictionary) -> void:
	if randf() < chance: _calls.append({ "d": d, "t": 0.0 })
func update(dt: float) -> void:
	for c: Dictionary in _calls.duplicate():
		c.t += dt
		if c.t < WAIT: continue
		_calls.erase(c)
		if Game.now >= quiet_until and not teams.any(func(m: Team) -> bool: return m.phase == "drive"): send(c.d)
	for m: Team in teams.duplicate(): _step(m, dt)

## An ambulance from a street out of sight that has a way there. False: there is none.
func send(d: Dictionary) -> bool:
	if d not in Game.classic.downed: return false
	var q := _from(Vector2(d.ped.x, d.ped.y), "clinic")
	if q.is_empty(): return false
	var m := Team.new()
	var c := Game.new_car("van", q.x, q.y, q.h, q.yaw, 0xf4f3ee, -6000 - _next)
	_next += 1
	c.ambulance = true; c.siren = true
	m.victim = d; m.van = _drives(c)
	teams.append(m)
	return true
## A place on a street out of sight with a way to `goal`, on the side of their house; {}: none. If at all possible
## nothing stands there and the lane leads the right way: many streets are too narrow to turn round in.
func _from(goal: Vector2, house: String) -> Dictionary:
	var p := Game.player
	var at := goal
	var from: Array[Dictionary] = []
	for q in Game.jobs.lanes():
		var far := Vector2(q.x - p.x, q.y - p.y).length()
		if far > 85.0 and far < 260.0 and Game.map.nav_free(q.x, q.y): from.append(q)
	var home := Game.places.nearest_to(house, at) if house else {}
	# From the side of the hospital, but not the long way round.
	if home and at.distance_to(Vector2(home.x, home.y)) > 60.0: at = at.lerp(Vector2(home.x, home.y), minf(0.5, 110.0 / at.distance_to(Vector2(home.x, home.y))))
	from.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(Vector2(a.x, a.y)) < at.distance_squared_to(Vector2(b.x, b.y)))
	var some := from.slice(0, 16)
	some.shuffle()
	var spare := {}
	for q: Dictionary in some:
		var here := Vector2(q.x, q.y)
		if Game.boxes_near(q.x, q.y, 14.0, null).any(func(c: CarBody) -> bool: return absf(c.h - q.h) < 2.0 and c.distance_to_point(q.x, q.y) < 4.0): continue
		var way := Game.map.nav_path(q.x, q.y, goal.x, goal.y)
		if way.is_empty(): continue
		var first := goal
		for v in way: if here.distance_to(v) > 9.0: first = v; break
		if absf(angle_difference(q.yaw, (first - here).angle())) < 0.9: return q
		if spare.is_empty(): spare = q
	return spare
func _drives(c: CarBody) -> Classic.Unit:
	var u := Classic.Unit.new()
	u.car = c; u.side_of = "medic"
	u.driver = PlayerBody.new(Game.map, c.x, c.y, c.yaw)
	u.driver.enter(c); u.driver.crash = Game.crash
	Game.classic.others.append(u)
	return u

func _step(m: Team, dt: float) -> void:
	var k := Game.classic
	var p := Game.player
	m.t += dt
	# The body waits for them.
	if m.victim: m.victim.t = minf(m.victim.t, Classic.BODY_LIFE - 1.0)
	_toll(m)
	var c := m.van.car
	match m.phase:
		"drive":
			if m.van not in k.others: _end(m); return
			if m.victim not in k.downed: _to(m, "leave"); return
			var at := Vector2(m.victim.ped.x, m.victim.ped.y)
			var d := Vector2(c.x, c.y).distance_to(at)
			m.van.to = at; m.van.pace = clampf((d - 8.0) * 0.6, 1.5, 17.0)
			k._run_car(m.van, dt, k._drive(m.van, dt) if d > 10.5 and m.close < 7.0 and m.held < HELD else Intent.parked())
			if d < 32.0: m.close += dt
			if d < m.best - 2.0: m.best = d; m.held = 0.0
			elif d < RUN: m.held += dt
			if (d < 11.5 or m.close > 7.0 or m.held >= HELD) and m.van.driver.speed() < 1.0: _arrive(m)
			elif m.t > GIVE_UP: _to(m, "leave")
		"walk", "help":
			var q: PedBody = m.victim.ped
			var at := Vector2(q.x, q.y)
			var side := (at - Vector2(c.x, c.y)).normalized().orthogonal() * 0.62 * Game.size
			var there := m.phase == "help" or m.t > 24.0
			var ready := true
			for i in m.crew.size():
				var u := m.crew[i]
				var o := u.officer
				var goal := at + side * (1.0 if i == 0 else -1.0)
				if not there and Vector2(o.x, o.y).distance_to(goal) > 0.12: ready = false; o.state = 0; _walk(m, u, goal, 4.6, dt); continue
				# On their knees: one presses, the other looks after the airway.
				o.place(o.x, o.y, o.h, (at - Vector2(o.x, o.y)).angle())
				o.state = 7; o.pace = 1.0 if i == 0 and m.phase == "help" else 0.0; o.gait += dt * 11.0
			if m.phase == "walk" and ready: _to(m, "help")
			elif m.phase == "help" and m.t > HELP: _lift(m)
		"carry":
			var a := m.crew[0].officer
			var b := m.crew[1].officer
			var back := _place(c, -c.L / 2.0 - 0.7, 0.0)
			_walk(m, m.crew[0], back, 1.8, dt)
			# The second is pulled along at the other end, like a trailer.
			var fr := Vector2(a.x, a.y)
			var to := fr + (Vector2(b.x, b.y) - fr).normalized() * 2.5 * Game.size
			var g := Game.map.height(to.x, to.y, b.h, 1.0)
			b.place(to.x, to.y, b.h if is_nan(g) else g, (fr - to).angle())
			b.state = 0; b.pace = a.pace; b.gait = a.gait + 0.6
			_put(m, fr, a.h, to, b.h)
			if fr.distance_to(back) < 0.4 or m.t > 40.0:
				m.stretcher.queue_free(); m.stretcher = null
				Game.sound.play("door_shut", c.x, c.y, c.h + 1.0, -4.0, 0.9)
				_to(m, "board")
		"board":
			if not _ours(c): _to(m, "strand"); return
			for i in range(m.crew.size() - 1, -1, -1):
				var u := m.crew[i]
				u.officer.aim = 0
				var door := _place(c, c.L / 2.0 - 1.5, (c.W / 2.0 + 0.35) * (1.0 if i == 0 else -1.0))
				_walk(m, u, door, 2.4, dt)
				if Vector2(u.officer.x, u.officer.y).distance_to(door) < 0.35 or m.t > 20.0: k.others.erase(u); m.crew.remove_at(i)
			if not m.crew.is_empty(): return
			Game.sound.play("door_shut", c.x, c.y, c.h + 1.0, -5.0)
			Game.parked.erase(c); m.van = _drives(c)
			c.loose = false
			_to(m, "leave")
		"leave":
			if m.van not in k.others: _end(m); return
			c.siren = false
			var here := Vector2(c.x, c.y)
			if m.van.to == Vector2.INF or m.victim or here.distance_to(m.van.to) < 14.0:
				m.victim = {}; m.van.to = _away(here)
			m.van.pace = 13.0
			k._run_car(m.van, dt, k._drive(m.van, dt))
			if here.distance_to(Vector2(p.x, p.y)) > 110.0 or m.t > 90.0: k.others.erase(m.van); Game.fading.append(c); _end(m)
		"strand":
			# Their vehicle is gone: they stand about, then leave the scene.
			for u in m.crew:
				u.officer.state = 1; u.officer.aim = 0
				u.officer.scale = clampf(9.0 - m.t, 0.0, 1.0)
				if m.t > 9.0: k.others.erase(u)
			if m.t > 9.0: _end(m)

## Who was run over or shot is not with them any more.
func _toll(m: Team) -> void:
	var k := Game.classic
	var p := Game.player
	for u: Classic.Unit in m.crew.duplicate():
		var o := u.officer
		if p.mode == PlayerBody.CAR and p.speed() > 4.0 and u in k.others and p.car.distance_to_point(o.x, o.y) < 0.2: k.shot(u, o.x - p.vx, o.y - p.vy, maxf(0.7, p.speed() / 7.0))
		if u not in k.others: m.crew.erase(u); if m.phase in ["walk", "help", "carry"]: _drop(m); _to(m, "board")
func _to(m: Team, phase: String) -> void:
	m.phase = phase; m.t = 0.0
	for u in m.crew: u.foot_path_at = -9.0; u.foot_path.clear()
	if phase == "board" and m.crew.is_empty(): _end(m)        # nobody left; the ambulance stands there
func _end(m: Team) -> void:
	if m.stretcher: _drop(m)
	teams.erase(m)
## Nobody has taken it or blown it up.
func _ours(c: CarBody) -> bool: return Game.parked.has(c) and not c.wreck and c.burn <= 0.0
func _arrive(m: Team) -> void:
	quiet_until = Game.now + QUIET
	var c := m.van.car
	Game.classic.others.erase(m.van)
	c.v = 0.0; c.brake = 0; c.loose = true
	Game.parked.add(c)
	Game.sound.play("door_shut", c.x, c.y, c.h + 1.0, -5.0, 1.1)
	for s: float in [1.0, -1.0]:
		var at := _place(c, c.L / 2.0 - 1.5, (c.W / 2.0 + 0.45) * s)
		if Game.map.blocked(at.x, at.y, c.h): at = _place(c, c.L / 2.0 - 1.5 - s, -(c.W / 2.0 + 0.45) * s)
		var u := Classic.Unit.new()
		var o := PedBody.new()
		o.id = -6500 - _next; _next += 1
		o.size = Game.size; o.shirt_hex = JACKET; o.scale = 1.0; o.state = 1
		o.place(at.x, at.y, c.h, c.yaw)
		u.officer = o; u.side_of = "medic"; u.hp = 2
		m.crew.append(u); Game.classic.others.append(u)
	_to(m, "walk")
## The body goes on the stretcher.
func _lift(m: Team) -> void:
	var q: PedBody = m.victim.ped
	Game.classic.downed.erase(m.victim); m.victim = {}
	var at := Vector2(q.x, q.y)
	var way := (Vector2(m.van.car.x, m.van.car.y) - at).normalized()
	for i in 2:
		var o := m.crew[i].officer
		var s := at + way * (1.25 if i == 0 else -1.25) * Game.size
		o.place(s.x, s.y, o.h, way.angle()); o.state = 1; o.aim = 3
	m.stretcher = _stretcher()
	Game.fx.add_child(m.stretcher)
	_to(m, "carry")
## Let go of the stretcher: it stays there for a while.
func _drop(m: Team) -> void:
	if m.stretcher == null: return
	var s := m.stretcher
	m.stretcher = null
	s.position.y -= 0.6 * Game.size
	s.create_tween().tween_callback(s.queue_free).set_delay(20.0)

# ---------- ways ----------
static func _place(c: CarBody, x: float, y: float) -> Vector2: return Vector2(c.x, c.y) + Vector2(x, y).rotated(c.yaw)
## Somewhere on the streets well away from the player.
func _away(here: Vector2) -> Vector2:
	var p := Game.player
	var best := here
	var far := -INF
	var lanes := Game.jobs.lanes()
	for i in 24:
		if lanes.is_empty(): break
		var q := lanes[randi() % lanes.size()]
		var d := minf(200.0, Vector2(q.x - p.x, q.y - p.y).length()) - here.distance_to(Vector2(q.x, q.y)) * 0.25
		if d > far and Game.map.nav_free(q.x, q.y): far = d; best = Vector2(q.x, q.y)
	return best
## On foot to a place, around the ambulance.
func _walk(m: Team, u: Classic.Unit, to: Vector2, v: float, dt: float) -> void:
	var c := m.van.car
	var o := u.officer
	var half := Vector2(c.L, c.W) / 2.0 + Vector2(0.25, 0.25)
	var a := (Vector2(o.x, o.y) - Vector2(c.x, c.y)).rotated(-c.yaw)
	var b := (to - Vector2(c.x, c.y)).rotated(-c.yaw)
	var clear := func(s: Vector2, e: Vector2) -> bool:
		for i in range(1, 13):
			var q := s.lerp(e, i / 13.0)
			if absf(q.x) < half.x and absf(q.y) < half.y: return false
		return true
	if not clear.call(a, b):
		var best := INF
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var q := corner * (half + Vector2(0.3, 0.3))
			var d := a.distance_to(q)
			var on := q.distance_to(b) + (0.0 if clear.call(q, b) else c.L)
			if d > 0.3 and clear.call(a, q) and d + on < best: best = d + on; to = _place(c, q.x, q.y)
	# Caught on a post or the like: a step to the side.
	var here := Vector2(o.x, o.y)
	if u.side > 0.0: u.side -= dt; to = u.side_aim
	Game.classic._step_officer(u, to, dt, v)
	u.stuck = u.stuck + dt if here.distance_to(Vector2(o.x, o.y)) < v * dt * 0.3 and here.distance_to(to) > 0.2 else 0.0
	if u.stuck > 0.2:
		u.stuck = 0.0; u.side = 0.5
		u.side_aim = here + (to - here).normalized().rotated((1.0 if randf() < 0.5 else -1.0) * randf_range(1.1, 1.9)) * 1.5

# ---------- the stretcher ----------
static func _stretcher() -> Node3D:
	var root := Node3D.new()
	var box := TrafficView.round_box()
	var add := func(at: Vector3, size: Vector3, tint: Color) -> void:
		var o := MeshInstance3D.new()
		o.mesh = box
		var l := tint.srgb_to_linear()
		o.material_override = Materials.shader("part", { "tint": Vector3(l.r, l.g, l.b), "rough": 0.85, "boxed": true })
		o.position = at; o.scale = size
		root.add_child(o)
	for s: float in [-1.0, 1.0]: add.call(Vector3(0, 0, 0.27 * s), Vector3(2.35, 0.045, 0.045), Color("c8ccd0"))
	add.call(Vector3(0, 0.03, 0), Vector3(1.9, 0.07, 0.5), Color("e07a1f"))
	add.call(Vector3(-0.12, 0.15, 0), Vector3(1.05, 0.24, 0.44), Color("ecebe4"))          # under the blanket
	add.call(Vector3(-0.68, 0.12, 0), Vector3(0.42, 0.2, 0.3), Color("ecebe4"))
	add.call(Vector3(0.62, 0.15, 0), Vector3(0.36, 0.22, 0.26), Color("e4e2da"))
	for x: float in [-0.5, 0.15]: add.call(Vector3(x, 0.17, 0), Vector3(0.06, 0.24, 0.5), Color("30343a"))
	return root
func _put(m: Team, a: Vector2, ah: float, b: Vector2, bh: float) -> void:
	var h := 0.8 * Game.size
	var u := World.to_godot(a.x, a.y, ah + h)
	var w := World.to_godot(b.x, b.y, bh + h)
	var x := (u - w).normalized()
	var z := x.cross(Vector3.UP).normalized()
	m.stretcher.transform = Transform3D(Basis(x, z.cross(x), z) * Game.size, (u + w) / 2.0)
