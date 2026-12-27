class_name Damage
## What a crash leaves on a vehicle: dents where it was hit, a bonnet that comes up, doors that hang, bumpers that drag,
## glass that breaks, and in the end panels lying in the road. Looks only: how much a vehicle still takes is
## Classic's business. The state sits in CarBody.dents, glass and torn (agents.h), AgentView draws it.

enum { BONNET, LEFT, RIGHT, BOOT, FRONT, REAR }
const BODIES: Array[String] = ["car", "van", "bus", "truck"]
const FLOOR := 5.0                 # m/s: slower knocks leave nothing (as Classic.SOFT)
const MOST := 16                   # panels lying about
const LIFE := 90.0

class Piece:
	var body: CarBody
	var v := Vector3.ZERO
	var turn := Vector3.ZERO       # yaw, pitch, roll per second
	var flat := 0.0                # the roll it comes to rest at
	var t := 0.0
	var still := false

var pieces: Array[Piece] = []
var _last := {}                    # CarBody -> [when, dents before, m/s]: a crash is reported many times
static var able := ClassDB.class_has_method("CarBody", "panel")       # not a library from before

static func takes(c: CarBody) -> bool: return able and c != null and c.type in BODIES and not c.rail and not c.solid_only
static func sound(c: CarBody) -> bool: return not able or c.dents == 0 and c.glass == 0 and c.torn == 0
static func mend(c: CarBody) -> void: if able: c.dents = 0; c.glass = 0; c.torn = 0
static func state(c: CarBody, i: int) -> int: return c.torn >> 2 * i & 3 if able else 0
## 0 as new .. 1 nothing left to break.
static func worst(c: CarBody) -> float:
	if sound(c): return 0.0
	var n := 0.0
	for i in 8: n += c.dents >> 2 * i & 3
	for i in 6: n += state(c, i) * 1.5
	for i in 4: n += 1.0 if c.glass >> i & 1 else 0.0
	return minf(1.0, n / 32.0)
func clear() -> void: pieces.clear(); _last.clear()
func bodies() -> Array[CarBody]:
	var o: Array[CarBody] = []
	for q in pieces: o.append(q.body)
	return o

func _spared(c: CarBody) -> bool: return not takes(c) or Game.magic.safe(c) or Game.player != null and c == Game.player.car and Game.feats.on("cover")
## c was hit at `at` with `speed` m/s.
func hit(c: CarBody, at: Vector2, speed: float) -> void:
	if speed < FLOOR or _spared(c) or Game.session and Game.session.others.owner(c): return
	var q := (at - Vector2(c.x, c.y)).rotated(-c.yaw) / Vector2(c.L / 2.0, c.W / 2.0)       # ahead, to the left
	# Of one crash only the hardest blow counts.
	var l: Array = _last.get(c, [-9.0, 0, 0.0])
	if Game.now - l[0] > 0.6 or Game.now < l[0]: l = [Game.now, c.dents, 0.0]
	if speed <= l[2] + 0.5: return
	var again: bool = l[2] > 0.0
	_last[c] = [l[0], l[1], speed]
	if _last.size() > 60: _last.clear()
	var much := 1 if speed < 9.0 else (2 if speed < 15.0 else 3)
	var ends := absf(q.x) >= 0.72
	var sides := absf(q.y) >= 0.72 and absf(q.x) < 0.9
	if not ends and not sides: ends = absf(q.x) >= absf(q.y); sides = not ends
	var ahead := q.x > 0.0
	if ends:
		if q.y > -0.35: _dent(c, 0 if ahead else 5, much, l[1])
		if q.y < 0.35: _dent(c, 1 if ahead else 4, much, l[1])
	if sides:
		if q.x > -0.3: _dent(c, 7 if q.y > 0.0 else 2, much, l[1])
		if q.x < 0.3: _dent(c, 6 if q.y > 0.0 else 3, much, l[1])
	if again and speed < 9.0: return
	var bang := clampf((speed - 6.0) / 14.0, 0.0, 1.0)
	if ends:
		_tear(c, BONNET if ahead else BOOT, bang)
		_tear(c, FRONT if ahead else REAR, bang * 0.8 + 0.1)
		if ahead and speed > 9.0: _crack(c, 2 if speed > 17.0 else 1)
		if not ahead and speed > 10.0: _smash(c, 4)
	if sides:
		if absf(q.x) < 0.6: _tear(c, LEFT if q.y > 0.0 else RIGHT, bang)
		if speed > 8.0: _smash(c, 8 if q.y > 0.0 else 16)
	if speed > 19.0: _smash(c, [4, 8, 16].pick_random())
func _dent(c: CarBody, i: int, much: int, was: int) -> void:
	var n := clampi((was >> 2 * i & 3) + much, c.dents >> 2 * i & 3, 3)
	c.dents = c.dents & ~(3 << 2 * i) | n << 2 * i
## odds 0..1: a shut panel comes loose, a loose one comes off.
func _tear(c: CarBody, i: int, odds: float) -> void:
	var s := state(c, i)
	if s >= 2 or c.panel(i).is_empty() or randf() > odds: return
	if s == 0 and randf() < odds - 0.75: s = 1            # both at once
	c.torn += 1 << 2 * i if s == state(c, i) else 2 << 2 * i
	if s == 1: _fly(c, i)
func _crack(c: CarBody, n: int) -> void:
	var s := c.glass & 3
	if s >= 2: return
	c.glass += maxi(s + 1, n) - s
	_tinkle(c, Vector2(c.L * 0.2, 0.0), 14.0 if c.glass & 3 == 2 else 5.0)
func _smash(c: CarBody, bit: int) -> void:
	if c.glass & bit: return
	c.glass |= bit
	_tinkle(c, { 4: Vector2(-c.L * 0.4, 0.0), 8: Vector2(0.0, c.W * 0.45), 16: Vector2(0.0, -c.W * 0.45) }[bit], 9.0)
func _tinkle(c: CarBody, off: Vector2, n: float) -> void:
	var q := off.rotated(c.yaw) + Vector2(c.x, c.y)
	Game.sound.play("glass", q.x, q.y, c.h + 1.0, -6.0, randf_range(1.0, 1.3))
	Game.fx.splinters(Vector3(q.x, q.y, c.h + c.H * 0.7), n, Vector3(cos(c.yaw), sin(c.yaw), 0.0) * c.v)

## A bullet from there: a pane on that side goes, sooner or later.
func shot(c: CarBody, from: Vector2) -> void:
	if _spared(c) or randf() > 0.4: return
	var q := (from - Vector2(c.x, c.y)).rotated(-c.yaw)
	if absf(q.y) > absf(q.x) * 0.8: _smash(c, 8 if q.y > 0.0 else 16)
	elif q.x > 0.0: _crack(c, 1)
	else: _smash(c, 4)
## An explosion at `at`. k: 1 right beside it.
func blast(c: CarBody, at: Vector2, k: float) -> void:
	if k < 0.15 or _spared(c): return
	hit(c, at, 6.0 + 16.0 * k)
	_crack(c, 2 if k > 0.4 else 1)
	for bit in [4, 8, 16]: if randf() < k + 0.3: _smash(c, bit)
	for i in 6: _tear(c, i, k * 0.7)
## Burnt out: what was loose is thrown off. The view crumples the rest by itself.
func wreck(c: CarBody) -> void:
	if not takes(c): return
	for i in 6: _tear(c, i, 0.55)
## Driving fast with the bonnet up is a short pleasure.
func _wind(dt: float) -> void:
	var c := Game.player.car
	if not takes(c) or c.torn == 0: return
	var v := Game.player.speed()
	if state(c, BONNET) == 1 and v > 26.0 and randf() < dt * 0.12: _lose(c, BONNET)
	for i: int in [LEFT, RIGHT, FRONT, REAR]: if state(c, i) == 1 and v > 17.0 and randf() < dt * 0.02: _lose(c, i)
func _lose(c: CarBody, i: int) -> void: c.torn += 1 << 2 * i; _fly(c, i)

func _fly(c: CarBody, i: int) -> void:
	var at := c.panel(i)
	var o := CarBody.new()
	o.type = c.type; o.id = c.id; o.color = c.color; o.L = c.L; o.W = c.W; o.H = c.H
	o.police = c.police; o.ambulance = c.ambulance; o.service = c.service; o.dents = c.dents; o.only = i + 1; o.lights_off = true; o.wreck = c.wreck
	var q := Vector2(at[0], at[1]).rotated(c.yaw)
	o.place(c.x + q.x, c.y + q.y, c.h + at[2], c.yaw)
	var p := Piece.new()
	p.body = o
	var m := Game.crash.motion(c) if Game.crash else Vector3(cos(c.yaw), sin(c.yaw), 0.0) * c.v
	var out := q.normalized() * randf_range(1.0, 2.6)
	p.v = Vector3(m.x * 0.6 + out.x, m.y * 0.6 + out.y, randf_range(2.0, 4.5))
	p.turn = Vector3(randf_range(-4.0, 4.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))
	p.flat = PI / 2.0 if i in [LEFT, RIGHT] else (0.0 if i in [FRONT, REAR] else PI * float(randi() % 2))
	pieces.append(p)
	if pieces.size() > MOST: pieces.pop_front()
	Game.sound.play("pole", o.x, o.y, o.h, -7.0, randf_range(1.2, 1.6))
func update(dt: float) -> void:
	_wind(dt)
	for p: Piece in pieces.duplicate():
		p.t += dt
		var b := p.body
		if p.t > LIFE and Vector2(b.x - Game.player.x, b.y - Game.player.y).length() > 40.0: pieces.erase(p); continue
		if p.still: continue
		var low := (0.1 if p.flat == PI / 2.0 else 0.06) * Game.size
		var g := Game.map.height(b.x, b.y, b.h + 0.3, 0.8)
		if is_nan(g): g = b.h - 5.0
		p.v.z -= 9.8 * dt
		var x := b.x + p.v.x * dt
		var y := b.y + p.v.y * dt
		var h := b.h + p.v.z * dt
		if Game.map.blocked(x, y, maxf(h, g)): x = b.x; y = b.y; p.v.x *= -0.3; p.v.y *= -0.3
		var pitch := b.pitch + p.turn.y * dt
		var roll := b.roll + p.turn.z * dt
		if h <= g + low:
			h = g + low
			if p.v.z < -2.0: Game.sound.play("pole", x, y, h, clampf(-14.0 - p.v.z, -14.0, -5.0), randf_range(1.4, 1.9)); Game.fx.sparks(x, y, h, 4.0, 2.5)
			p.v = Vector3(p.v.x * 0.6, p.v.y * 0.6, -p.v.z * 0.3) if p.v.z < -1.0 else Vector3(p.v.x, p.v.y, 0.0) * exp(-3.5 * dt)
			p.turn *= 0.6 if p.v.z > 0.0 else exp(-6.0 * dt)
			# It settles on the nearest flat side.
			var k := 1.0 - exp(-9.0 * dt)
			pitch = lerp_angle(pitch, 0.0, k)
			roll = lerp_angle(roll, p.flat, k)
			if Vector2(p.v.x, p.v.y).length() < 0.15 and absf(angle_difference(pitch, 0.0)) + absf(angle_difference(roll, p.flat)) < 0.03: p.still = true
		b.roll = roll
		b.place(x, y, h, b.yaw + p.turn.x * dt, pitch)
