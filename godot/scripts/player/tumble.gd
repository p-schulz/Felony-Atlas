class_name Tumble
## The player loses their footing for a moment: a ragdoll takes over, then they get up where it
## came to rest. After a fall from two wheels, or when someone on an e-scooter runs into them.

const GRACE := 2.5                 # s after getting up in which no e-scooter hits again

var active := false
var ped: PedBody
var _t := 0.0
var _secs := 0.0
var _grace := 0.0
var _bell := {}                    # rider -> when they rang

## v: how the player moved, push: the blow on top (x, y, up), at_h: how high it hit.
func start(v: Vector2, push: Vector3, at_h: float, secs: float) -> void:
	var p := Game.player
	if active or Game.classic.frozen(): return
	var o := PedBody.new()
	var c := p.car
	o.id = p.ped.id; o.size = p.ped.size; o.shirt_hex = p.ped.shirt_hex; o.scale = 1.0; o.gait = p.ped.gait; o.pace = p.ped.pace; o.state = p.ped.state
	if c: o.ride = { "motorcycle": 1, "bicycle": 2, "scooter": 3 }.get(c.type, 0); o.gait = c.gait
	o.place(p.x, p.y, p.h, p.yaw)
	if c: _drop(c, v)
	p.stand(p.x, p.y, p.h, p.yaw)
	o.go_limp(Vector3(v.x, v.y, 0.0), push, at_h)
	ped = o; active = true; _t = 0.0; _secs = secs
	Game.sound.play("body", p.x, p.y, p.h + 0.5, -4.0)

## The machine slides on by itself and falls over.
func _drop(c: CarBody, v: Vector2) -> void:
	c.rider = 0; c.lights_off = true; c.curb = false; c.loose = true; c.brake = 0
	if not Game.parked.has(c): Game.parked.add(c)
	Game.crash.drivers.erase(c)
	c.v = 0.0
	Game.crash.kick(c, v * 0.8, randf_range(-2.0, 2.0))
	Game.crash.topple(c)

func update(dt: float) -> void:
	_grace = maxf(0.0, _grace - dt)
	if not active: return
	var p := Game.player
	_t += dt
	var moving := ped.step_limp(dt, Game.map, Game.boxes_near(ped.x, ped.y, 9.0, null).filter(func(c: CarBody) -> bool: return not c.solid_only))
	p.x = ped.x; p.y = ped.y; p.v = 0.0
	if _t < _secs or moving and _t < _secs + 1.5: return
	# Up again, on the nearest spot with room.
	active = false; _grace = GRACE
	for r: float in [0.0, 0.5, 1.0, 1.8, 3.0]:
		for i in (1 if r == 0.0 else 8):
			var x := ped.x + cos(i * TAU / 8) * r
			var y := ped.y + sin(i * TAU / 8) * r
			var h := Game.map.height(x, y, ped.h + 0.3, 1.0)
			if is_nan(h) or Game.map.blocked(x, y, h): continue
			p.stand(x, y, h, p.yaw); ped = null
			return
	p.stand(ped.x, ped.y, p.surface(ped.x, ped.y, ped.h, 2.0), p.yaw); ped = null

## Someone else takes over the body (the player is out cold), or it is not needed any more.
func give() -> PedBody:
	var o := ped
	active = false; ped = null
	return o

## E-scooters on the pavement: they ring, and if the player stays in the way, run them over. No
## harm done, except to dignity.
func scooters() -> void:
	var p := Game.player
	if active or p.mode != PlayerBody.FOOT or Game.traffic == null or Game.classic.frozen() or Game.paused: return
	for q: PedBody in Game.traffic.peds_near(p.x, p.y, 9.0):
		if q.ride != 3 or absf(q.h - p.h) > 1.0: continue
		var v := q.going()
		if v.length() < 1.5: continue
		var u := v.normalized()
		var d := Vector2(p.x - q.x - q.ox, p.y - q.y - q.oy)
		var ahead := d.dot(u)
		var side := absf(d.cross(u))
		if side > 0.55 * Game.size or ahead < -0.1: continue
		if ahead < 0.95 * Game.size:
			if _grace > 0.0: continue
			var out := signf(u.cross(d)) if d.cross(u) != 0.0 else 1.0
			var away := u * (2.2 + v.length() * 0.45) + u.orthogonal() * -out * 0.8
			start(Vector2(p.vx, p.vy), Vector3(away.x, away.y, 1.8), 0.45, 1.6)
			Game.feats.note("scooter")
			return
		if Game.now - _bell.get(q.id, -9.0) > 4.0:
			if _bell.size() > 50: _bell.clear()
			_bell[q.id] = Game.now
			Game.sound.play("tram_bell", q.x, q.y, q.h + 1.0, -9.0, 2.3)

## Too hard a knock for someone on two wheels: over the handlebars.
func check_fall() -> void:
	var p := Game.player
	if p.mode != PlayerBody.CAR or not p.car.is_two_wheeled(): p.jolt = 0.0; return
	var hit := p.jolt
	p.jolt = 0.0
	for im: Dictionary in p.impacts: hit = maxf(hit, im.speed)
	if hit < PlayerBody.SPECS[p.car.type].hold or Game.classic.frozen(): return
	# What is left of the speed after the crash points anywhere; the body keeps the old one.
	var v := p.before
	start(v * 0.75, Vector3(p.vx - v.x, p.vy - v.y, 0.0) * 0.15 + Vector3(0, 0, 1.5 + hit * 0.12), 1.1, 1.8)
	Game.classic.hurt_player((hit - 4.0) * 3.0, Vector2(p.x, p.y) - v, 0.8)
