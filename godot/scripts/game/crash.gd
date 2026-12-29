class_name Crash
## What happens when vehicles hit each other: both get their share of the blow by mass, spin when
## hit off centre, and slide until the tyres stop them. A vehicle of the traffic that is struck
## hard leaves the simulation and stays where it ends up; out of sight it is cleared away later.

const MASS := { "car": 1400.0, "van": 2200.0, "bus": 11000.0, "truck": 9000.0, "tank": 45000.0, "heli": 2300.0, "speedboat": 1300.0, "rowboat": 230.0, "trailer": 700.0, "caravan": 1100.0, "motorcycle": 290.0, "bicycle": 95.0, "scooter": 92.0 }   # two-wheelers with their rider
const TAP := 3.0                   # m/s: slower knocks do not take a car out of the traffic
const BOUNCE := 0.22
const RUB := 0.35                  # friction between bodywork

class Moving:
	var car: CarBody
	var v := Vector2.ZERO
	var spin := 0.0                # rad/s
	var fall := 0.0
	var hurt := -9.0
	var lie := 0.0                 # two-wheelers: which side they fall on

var bodies: Array[Moving] = []
var drivers := {}                  # CarBody -> the PlayerBody that moves it
var _of := {}                      # CarBody -> Moving
var _shunted: Array[Dictionary] = []

static func mass(c: CarBody) -> float: return MASS.tank if c == Game.player.car and Game.feats.on("heavy") else MASS.get(c.type, 1400.0)
## Is there no room for it here? What gives way at `push` m/s is then in map.smashed().
static func stuck(c: CarBody, x: float, y: float, yaw: float, push := -1.0) -> bool:
	if Boats.is_boat(c.type): return not Game.map.afloat(x, y, yaw, c.L, c.W, maxf(c.H, 1.0))
	return Game.map.car_blocked(x, y, yaw, c.L, c.W, c.h, c.H, push)
## The point of the outline that goes ahead when c moves along `v`, from its middle.
static func edge(c: CarBody, v: Vector2) -> Vector2:
	var q := v.rotated(-c.yaw) / Vector2(c.L, c.W)
	return (q / maxf(1e-4, maxf(absf(q.x), absf(q.y))) * Vector2(c.L, c.W) / 2.0).rotated(c.yaw)
static func inertia(c: CarBody) -> float: return mass(c) * (c.L * c.L + c.W * c.W) / 12.0
## x, y: velocity, z: spin.
func motion(c: CarBody) -> Vector3:
	if drivers.has(c): var d: PlayerBody = drivers[c]; return Vector3(d.vx, d.vy, d.spin)
	if Game.session:
		var q := Game.session.others.owner(c)
		if q: return Vector3(q.v.x, q.v.y, 0.0)
	if _of.has(c): var m: Moving = _of[c]; return Vector3(m.v.x, m.v.y, m.spin)
	return Vector3(cos(c.yaw) * c.v, sin(c.yaw) * c.v, 0.0)
static func movable(c: CarBody, speed: float) -> bool: return not c.rail and not c.solid_only and (speed > TAP or not c.is_simulated())

func kick(c: CarBody, dv: Vector2, dspin: float) -> void:
	if drivers.has(c):
		var d: PlayerBody = drivers[c]
		d.vx += dv.x; d.vy += dv.y; d.spin = clampf(d.spin + dspin, -5.0, 5.0); d.bump = 0.0
		d.jolt = maxf(d.jolt, dv.length())
		return
	if Game.session and (Game.session.others.owner(c) or Game.session.shared.owner(c) >= 0): Game.session.strike(c, dv, dspin); return
	var m: Moving = _of.get(c)
	if m == null:
		if dv.length() < 0.05 and absf(dspin) < 0.05: return
		if c.is_simulated():
			Game.traffic.remove_vehicle(c)
			c.settle(); c.out = 0.0; c.brake = 1
			Game.parked.add(c)
			forget_later(c)
		m = Moving.new()
		m.car = c
		var was := motion(c)
		if c.rider: _unseat(c, Vector2(was.x, was.y), dv)
		m.v = Vector2(was.x, was.y)
		c.curb = false; c.loose = true
		bodies.append(m); _of[c] = m
	m.v += dv
	m.spin = clampf(m.spin + dspin, -6.0, 6.0)

func forget_later(c: CarBody) -> void: _shunted.append({ "car": c, "at": Game.now })
## A two-wheeler falls on its side.
func topple(c: CarBody) -> void:
	var m: Moving = _of.get(c)
	if m: m.lie = 1.0 if m.spin > 0.0 else -1.0
	else: c.roll = 1.35
## The rider of a two-wheeler of the traffic goes flying.
func _unseat(c: CarBody, v: Vector2, dv: Vector2) -> void:
	c.rider = 0
	Game.classic.unseat(c, v, dv)
## How hard it counts for posts and props: a bicycle fells no lamp post.
static func force(c: CarBody, speed: float) -> float: return speed * PlayerBody.SPECS.get(c.type, {}).get("push", 1.0)

## a hits b; p: CarBody.push_apart's answer for a against b. Returns what a gets (x, y: change of
## velocity, z: of spin); b is kicked. w: how much of the overlap b gives way.
func strike(a: CarBody, va: Vector3, b: CarBody, p: PackedFloat64Array) -> Vector4:
	var n := Vector2(p[2], p[3])
	var at := Vector2(p[4], p[5])
	var ra := at - Vector2(a.x, a.y)
	var rb := at - Vector2(b.x, b.y)
	var vb := motion(b)
	var rel := Vector2(va.x - va.z * ra.y, va.y + va.z * ra.x) - Vector2(vb.x - vb.z * rb.y, vb.y + vb.z * rb.x)
	var into := -rel.dot(n)
	var ma := mass(a)
	var mb := mass(b)
	var give := movable(b, into)
	var share := ma / (ma + mb) if give else 0.0
	if give and not stuck(b, b.x - p[0] * share, b.y - p[1] * share, b.yaw) and not b.is_simulated():
		b.place(b.x - p[0] * share, b.y - p[1] * share, b.h, b.yaw, b.pitch)
		if drivers.has(b): var d: PlayerBody = drivers[b]; d.x = b.x; d.y = b.y
	else: share = 0.0
	if into <= 0.0: return Vector4(0, 0, 0, share)
	if into > Alarms.KNOCK: Game.alarms.knock(a); Game.alarms.knock(b)
	# The heavier one gets off lightly.
	Game.damage.hit(a, at, into * clampf(2.0 * mb / (ma + mb), 0.3, 1.15))
	Game.damage.hit(b, at, into * clampf(2.0 * ma / (ma + mb), 0.3, 1.15))
	var ia := 1.0 / ma
	var ib := 1.0 / mb if give else 0.0
	var ja := 1.0 / inertia(a)
	var jb := 1.0 / inertia(b) if give else 0.0
	var ca := ra.cross(n)
	var cb := rb.cross(n)
	var j := (1.0 + (BOUNCE if into > 1.5 else 0.0)) * into / (ia + ib + ca * ca * ja + cb * cb * jb)
	var t := n.orthogonal()
	var ta := ra.cross(t)
	var tb := rb.cross(t)
	var f := clampf(-rel.dot(t) / (ia + ib + ta * ta * ja + tb * tb * jb), -RUB * j, RUB * j)
	var push := n * j + t * f
	if give: kick(b, -push * ib, -rb.cross(push) * jb)
	return Vector4(push.x * ia, push.y * ia, ra.cross(push) * ja, share)

## Who sits at a wheel this frame.
func seats(list: Dictionary) -> void:
	drivers = list
	for m in bodies.duplicate(): if drivers.has(m.car) or not Game.parked.has(m.car): _drop(m)
func _drop(m: Moving) -> void:
	bodies.erase(m); _of.erase(m.car)
	m.car.roll = 0.0 if m.lie == 0.0 else 1.35 * m.lie
	if Game.session: Game.session.shared.touched(m.car)

func update(dt: float) -> void:
	for m: Moving in bodies.duplicate():
		var near := Game.boxes_near(m.car.x, m.car.y, 22.0, m.car)
		var n := ceili(dt / 0.02)
		for i in n: _slide(m, dt / n, near)
		var sp := m.v.length()
		m.car.v = sp
		if Game.traffic and sp > 3.0:
			for q: PedBody in Game.traffic.peds_near(m.car.x, m.car.y, 8.0):
				if m.car.distance_to_point(q.x + q.ox, q.y + q.oy) < 0.25: Game.classic.knockdown(q, q.x - m.v.x, q.y - m.v.y, false, sp / 7.0)
		if sp < 0.12 and absf(m.spin) < 0.06 and m.fall == 0.0 and (m.lie == 0.0 or absf(m.car.roll) > 1.3): m.car.v = 0.0; _drop(m)
	for q: Dictionary in _shunted.duplicate():
		var c: CarBody = q.car
		if c.used or c.wreck or not Game.parked.has(c): _shunted.erase(q); continue
		if Game.now - q.at > 20.0 and Vector2(c.x - Game.player.x, c.y - Game.player.y).length() > 110.0: Game.parked.erase(c); _shunted.erase(q)

func _slide(m: Moving, dt: float, near: Array[CarBody]) -> void:
	var c := m.car
	var grip := (1.0 - 0.45 * Game.world.weather.wet) * (1.0 - 0.4 * Game.world.weather.cover)
	var u := Vector2.from_angle(c.yaw)
	var fwd := m.v.dot(u)
	var lat := m.v.dot(u.orthogonal() * -1.0)           # to the left
	var boat := Boats.is_boat(c.type)
	if boat: fwd *= exp(-0.4 * dt); lat *= exp(-1.2 * dt); m.spin *= exp(-1.0 * dt)
	elif m.fall == 0.0:
		fwd = move_toward(fwd, 0.0, (2.2 if not c.wreck else 6.0) * grip * dt)
		lat = move_toward(lat, 0.0, 7.5 * grip * dt)
		m.spin = move_toward(m.spin * exp(-0.8 * dt), 0.0, 2.4 * grip * dt)
	if c.is_two_wheeled() and m.lie == 0.0 and m.v.length() + absf(m.spin) > 0.8: m.lie = 1.0 if lat < 0.0 else -1.0
	c.roll = move_toward(c.roll, 1.35 * m.lie, dt * 4.5) if m.lie != 0.0 else lerpf(c.roll, clampf(-lat * 0.02, -0.09, 0.09), minf(1.0, dt * 8.0))
	m.v = u * fwd - u.orthogonal() * lat
	var x := c.x + m.v.x * dt
	var y := c.y + m.v.y * dt
	var yaw := c.yaw + m.spin * dt
	var sp := m.v.length()
	var push := force(c, sp)
	var map := Game.map
	if stuck(c, x, y, yaw, push) and not stuck(c, c.x, c.y, c.yaw, push):
		if not stuck(c, x, y, c.yaw, push): yaw = c.yaw; m.spin *= -0.3
		else:
			yaw = c.yaw
			if not stuck(c, x, c.y, yaw, push): y = c.y; m.v = Vector2(m.v.x * 0.8, m.v.y * -0.25)
			elif not stuck(c, c.x, y, yaw, push): x = c.x; m.v = Vector2(m.v.x * -0.25, m.v.y * 0.8)
			else: x = c.x; y = c.y; m.v *= -0.25
			Game.damage.hit(c, Vector2(c.x, c.y) + edge(c, u * fwd - u.orthogonal() * lat), sp)
			m.spin += randf_range(-0.6, 0.6) * minf(1.0, sp / 8.0)
			_bang(m, sp - m.v.length())
	stuck(c, x, y, yaw, push)
	for s in map.smashed():
		var k := map.drag(s)
		if map.knock_down(s, m.v.x, m.v.y, sp): m.v *= k
	c.place(x, y, c.h, yaw, c.pitch)
	for o in near:
		if absf(o.h - c.h) > 2.5 or absf(o.x - x) > 14.0 or absf(o.y - y) > 14.0: continue
		var p := CarBody.push_apart(c.x, c.y, c.yaw, c.L, c.W, o)
		if p.is_empty(): continue
		var before := m.v
		var got := strike(c, Vector3(m.v.x, m.v.y, m.spin), o, p)
		m.v += Vector2(got.x, got.y); m.spin = clampf(m.spin + got.z, -6.0, 6.0)
		var qx := c.x + p[0] * (1.0 - got.w)
		var qy := c.y + p[1] * (1.0 - got.w)
		if not stuck(c, qx, qy, c.yaw): c.place(qx, qy, c.h, c.yaw, c.pitch)
		var hit := (m.v - before).length() * (1.0 + mass(c) / mass(o) if not o.rail else 1.0)
		if hit > 3.0:
			_bang(m, hit)
			if not o.rail and not o.solid_only: Game.classic.bump(o, hit, 0.7)
	if boat: return
	# The ground under the axles; over an edge it falls.
	var a := Vector2.from_angle(c.yaw) * c.L * 0.3
	var hf := map.height(c.x + a.x, c.y + a.y, c.h, 1.2)
	var hr := map.height(c.x - a.x, c.y - a.y, c.h, 1.2)
	if is_nan(hf): hf = c.h
	if is_nan(hr): hr = c.h
	var g := (hf + hr) / 2.0
	if g < c.h - 0.3:
		m.fall += 9.8 * dt
		c.h = maxf(g, c.h - m.fall * dt)
		if c.h == g: _bang(m, m.fall); m.fall = 0.0
	else: c.h = g; m.fall = 0.0
	c.place(c.x, c.y, c.h, c.yaw, atan2(hf - hr, c.L * 0.6))
func _bang(m: Moving, speed: float) -> void:
	if speed < 2.5 or Game.now - m.hurt < 0.25: return
	m.hurt = Game.now
	Game.sound.play("crash_1" if speed < 7.0 else "crash_2", m.car.x, m.car.y, m.car.h, clampf(speed - 12.0, -9.0, 0.0))
	Game.classic.bump(m.car, speed, 0.7)
