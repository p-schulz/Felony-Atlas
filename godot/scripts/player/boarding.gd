class_name Boarding
## Between the street and a vehicle, step by step: walk to the door, open it, sit down; whoever sits
## there already comes out first, at gunpoint if there is a gun in the hand. What follows from it
## (the crime, the engine) is only settled at the end, by whoever asked: enter(car, then).

const REACH := 0.45                # m between the door and who stands at it
const PACE := 4.6
const LATE := 2.6                  # s: a walk that takes longer is cut short

var live := false                  # tests take the vehicle at once, unless they want to see this
var active := false
var aims := false                  # the weapon may be seen
var _car: CarBody
var _then: Callable
var _side := 1.0                   # +1: on its left
var _way := PackedFloat64Array()   # CarBody.way_in()
var _steps: Array[Dictionary] = [] # { secs, each(k, dt) -> true when done early, first }
var _t := 0.0
var _path: Array[Vector2] = []     # in the frame of the vehicle
var _from := Vector3.ZERO          # where a step began: x, y in the frame of the vehicle, height above it
var _driver: PedBody
var _manned := false
var _held := true                  # the stick was already pushed when it began
var _doors: Array[CarBody] = []    # falling shut behind somebody
var _own := true                   # these doors are ours to move
var _tag: Label3D

static func able() -> bool: return ClassDB.class_has_method("CarBody", "way_in")
func busy() -> bool: return active
func people() -> Array[PedBody]:
	var l: Array[PedBody] = []
	if _driver: l.append(_driver)
	return l

# ---------- in ----------
## False: not this way; the caller goes on at once.
func enter(c: CarBody, manned: bool, then: Callable) -> bool:
	var p := Game.player
	if not live or not able() or active or p.air or p.swim or p.climbs > 0.0: return false
	_begin(c, then)
	_manned = manned
	var slim := c.is_two_wheeled()
	if _way[5] == 0.0 and not slim:
		# Tanks, boats, helicopters: over the edge in one go.
		var a := _local(p.x, p.y)
		_from = Vector3(a.x, a.y, p.h - c.h)
		_add(0.5, func(k: float, _dt: float) -> bool:
			var q := Vector2(_from.x, _from.y).lerp(Vector2(clampf(_from.x, -c.L * 0.2, c.L * 0.2), 0.0), _ease(k))
			_put(p.ped, q, lerpf(_from.z, _way[3], k) + sin(PI * k) * 0.55 * Game.size, _face(q * -1.0) if q.length() > 0.3 else 0.0)
			p.ped.air = k < 0.9
			return false)
		return true
	var here := _local(p.x, p.y)
	var first := signf(here.y) if here.y != 0.0 else 1.0
	if manned and not slim and _way[5] == 1.0: first = -1.0 if Game.left_hand else 1.0
	_path = []
	for s: float in [first, -first]:
		_side = s
		if _route(here): break
	if _path.is_empty(): _stop(); return false
	_add(LATE, _walk, func() -> void: if manned and _armed(): _shout())
	var gun := manned and _armed()
	if gun: _add(0.55, func(_k: float, dt: float) -> bool: return _threaten(dt), func() -> void: aims = true; _shout())
	if slim:
		if manned:
			_add(0.16, _reach)
			_add(0.3, _pull_rider)
		_add(0.42, _mount.bind(1.0))
		return true
	_add(0.24, _open, func() -> void: if _there(c): Game.sound.play("door_open", c.x, c.y, c.h + 1.0, -5.0))
	if manned:
		if gun: _add(0.4, func(_k: float, dt: float) -> bool: return _threaten(dt), func() -> void: aims = true)
		_add(0.22, _grab)
		_add(0.5, _drag)
	if _way[5] == 2.0: _add(0.45, _step_in)
	else:
		_add(0.46, _sit.bind(1.0))
		_add(0.14, func(k: float, _dt: float) -> bool: c.door = _side * (1.0 - k); _sit(1.0, 0.0, 1.0); return false)
	return true
## A train at a platform or in the street. own: the doors wait for us; those of the underground do not.
func enter_train(c: CarBody, own: bool, then: Callable) -> bool:
	var p := Game.player
	if not live or not able() or active or p.air or p.swim: return false
	_begin(c, then)
	_own = own
	var here := _local(p.x, p.y)
	_side = signf(here.y) if here.y != 0.0 else 1.0
	_way[0] = _door_near(here.x)
	_path = [Vector2(_way[0], _side * (c.W / 2.0 + REACH * Game.size))]
	_add(LATE, _walk)
	if own: _add(0.35, _open, func() -> void: Game.sound.play("door_open", c.x, c.y, c.h + 1.0, -5.0))
	_add(0.7, _step_in)
	return true
func _door_near(x: float) -> float:
	if _way[5] == 2.0: return _way[0] if absf(x - _way[0]) < absf(x - _way[6]) else _way[6]
	return signf(x) * minf(absf(x), _car.L * 0.32)         # coaches have doors painted at both ends

# ---------- out ----------
## The player already stands outside (at p.x, p.y); this shows how they got there.
func leave(c: CarBody, own := true) -> void:
	var p := Game.player
	if not live or not able() or active or p.mode != PlayerBody.FOOT or p.swim or p.air: return
	var to := Vector3(p.x, p.y, p.h)
	var yaw := p.yaw
	_begin(c, func() -> void: p.x = to.x; p.y = to.y; p.h = to.z; p.yaw = yaw; p.ped.place(p.x, p.y, p.h, p.yaw))
	_own = own
	var q := _local(p.x, p.y)
	_side = signf(q.y) if q.y != 0.0 else 1.0
	_from = Vector3(q.x, q.y, p.h - c.h)
	if c.is_two_wheeled(): _add(0.34, _mount.bind(-1.0))
	elif _way[5] == 1.0:
		_add(0.5, func(k: float, _dt: float) -> bool: c.door = _side * _ease(k / 0.3); return _sit(maxf(0.0, k - 0.12) / 0.88, 0.0, -1.0))
	elif _way[5] == 2.0 or c.rail:
		var x := _door_near(q.x) if c.rail else _way[0]
		_add(0.6, func(k: float, dt: float) -> bool:
			if own: c.door = _side * _ease(k / 0.4)
			var a := Vector2(x, _side * 0.2)
			var at := _world(a).lerp(Vector2(to.x, to.y), _ease(k))
			_stride(p.ped, at.distance_to(Vector2(p.x, p.y)), dt)
			p.x = at.x; p.y = at.y; p.h = lerpf(maxf(to.z, c.h + _way[4]), to.z, _ease((k - 0.5) * 2.0)); p.yaw = (Vector2(to.x, to.y) - _world(a)).angle(); yaw = p.yaw
			p.ped.place(p.x, p.y, p.h, p.yaw)
			return false)
	else: _stop(); return

# ---------- the steps ----------
func _begin(c: CarBody, then: Callable) -> void:
	active = true; aims = false; _car = c; _then = then; _steps.clear(); _t = 0.0; _held = true; _driver = null; _manned = false; _own = true
	_way = c.way_in()
	_doors.erase(c)
	Game.player.v = 0.0
func _add(secs: float, each: Callable, first := Callable()) -> void: _steps.append({ "secs": secs, "each": each, "first": first, "new": true })
func update(dt: float) -> void:
	for c in _doors.duplicate():
		c.door = move_toward(c.door, 0.0, dt * 5.0)
		if c.door == 0.0:
			_doors.erase(c)
			if not c.wreck and _there(c): Game.sound.play("door_shut", c.x, c.y, c.h + 1.0, -5.0)
	if _tag: _tag.position = World.to_godot(Game.player.x, Game.player.y, Game.player.h + 2.4 * Game.size)
	if not active: return
	var p := Game.player
	if p.mode != PlayerBody.FOOT or Game.classic.frozen() or Game.tumble.active or p.swim or _car.wreck or _car.burn > 0.0: abort(); return
	_brake(dt)
	var s := _steps[0]
	if s.new:
		s.new = false; aims = false
		if s.first.is_valid(): s.first.call()
	_t += dt
	var k: float = minf(1.0, _t / float(s.secs))
	if not s.each.call(k, dt) and k < 1.0: return
	if not active: return
	_steps.pop_front(); _t = 0.0
	if _steps: return
	var then := _then
	_stop()
	then.call()
## A car out of the traffic comes to a halt first.
func _brake(dt: float) -> void:
	var c := _car
	if c.rail or not _manned or c.v <= 0.0: return
	c.v = maxf(0.0, c.v - 14.0 * dt); c.brake = 1
	var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * c.v * dt
	if Game.map.car_blocked(q.x, q.y, c.yaw, c.L, c.W, c.h, c.H): c.v = 0.0
	else: c.place(q.x, q.y, Game.player.surface(q.x, q.y, c.h, 1.0), c.yaw, c.pitch)
## Something else wants the player while the way to the door is not over.
func wants(i: Intent) -> void:
	var push := i.move != Vector2.ZERO or i.up or i.down
	if not push: _held = false
	elif not _held and _path and _steps and not _steps[0].new: abort()
func _stop() -> void:
	var p := Game.player
	active = false; aims = false; _steps.clear(); _path.clear()
	p.ped.act = 0; p.ped.into = 0.0; p.ped.air = false; p.ped.move = 0; p.ped.strike = 0.0; p.ped.state = 1; p.v = 0.0
	if _car and _own and _car.door != 0.0: _doors.append(_car)
	if _tag: _tag.queue_free(); _tag = null
## In the middle of it: hit, arrested, or they changed their mind. Whoever sat in there runs.
func abort() -> void:
	if not active: return
	var p := Game.player
	var c := _car
	if _manned and _then.is_valid():
		if _driver == null and c.rider == 1 and not c.is_two_wheeled(): _seat_driver(); _put(_driver, Vector2(_way[0], _side * (c.W / 2.0 + REACH * Game.size)), 0.0, 0.0)
		if _driver: _let_go(1.2)
		elif c.rider == 1: c.rider = 0; Game.classic.unseat(c, Vector2.ZERO, Vector2.from_angle(c.yaw + PI / 2) * 1.5)
		c.rider = 0; c.brake = 0; c.v = 0.0; c.lights_off = true
	_stop()
	if p.mode != PlayerBody.FOOT or Game.tumble.active or Game.classic.frozen(): return
	p.h = p.surface(p.x, p.y, p.h, 1.0)
	if Game.map.blocked(p.x, p.y, p.h) or c.distance_to_point(p.x, p.y) <= 0.0:
		var q := _world(Vector2(_way[0], _side * (c.W / 2.0 + REACH * Game.size)))
		p.x = q.x; p.y = q.y; p.h = p.surface(q.x, q.y, p.h, 1.0)
	p.ped.place(p.x, p.y, p.h, p.yaw)
func clear() -> void:
	if active: _driver = null; _stop()
	for c in _doors: c.door = 0.0
	_doors.clear(); _car = null

static func _ease(k: float) -> float: return smoothstep(0.0, 1.0, k)
func _local(x: float, y: float) -> Vector2: return (Vector2(x, y) - Vector2(_car.x, _car.y)).rotated(-_car.yaw)
func _world(q: Vector2) -> Vector2: return Vector2(_car.x, _car.y) + q.rotated(_car.yaw)
func _face(d: Vector2) -> float: return d.angle()
## q, turn: in the frame of the vehicle; up: above its wheels.
func _put(o: PedBody, q: Vector2, up: float, turn: float) -> void:
	var at := _world(q)
	o.place(at.x, at.y, _car.h + up, _car.yaw + turn)
	if o == Game.player.ped: Game.player.x = at.x; Game.player.y = at.y; Game.player.h = _car.h + up; Game.player.yaw = _car.yaw + turn
func _stride(o: PedBody, way: float, dt: float) -> void:
	o.state = 0; o.course = 0.0; o.pace = clampf((way / maxf(dt, 0.001) - 2.0) / 2.5, 0.0, 1.0); o.gait += way * PedBody.stride(o.pace, 0) / Game.size
func _spot() -> Vector2: return Vector2(_way[0] if not _car.is_two_wheeled() else -0.1, _side * (_car.W / 2.0 + (REACH if not _car.is_two_wheeled() else 0.35) * Game.size))
func _ground(q: Vector2) -> float:
	var at := _world(q)
	return Game.player.surface(at.x, at.y, _car.h, 1.0) - _car.h
## Has it still got a door on this side?
func _there(c: CarBody) -> bool: return Damage.state(c, Damage.LEFT if _side > 0.0 else Damage.RIGHT) < 2
## The way round the vehicle to the door on _side. False: something stands in the way.
func _route(here: Vector2) -> bool:
	var c := _car
	var to := _spot()
	var free := func(q: Vector2) -> bool:
		var at := _world(q)
		return not Game.map.blocked(at.x, at.y, c.h, 1.9 * Game.size, 0.8, 0.22, true)
	if not free.call(to): return false
	var l := c.L / 2.0 + 0.4 * Game.size
	var w := c.W / 2.0 + 0.4 * Game.size
	_path = [to]
	if here.y * _side >= c.W / 2.0 - 0.1: return true
	for e: float in ([1.0, -1.0] if here.x > to.x else [-1.0, 1.0]):
		var near_ := Vector2(e * l, _side * w)
		var far := Vector2(e * l, -_side * w)
		if not free.call(near_): continue
		if absf(here.x) < c.L / 2.0:
			if not free.call(far): continue
			_path = [far, near_, to]
		else: _path = [near_, to]
		return true
	_path = []
	return false
func _walk(k: float, dt: float) -> bool:
	var p := Game.player
	var left := PACE * dt * maxf(0.7, Game.size)
	var was := Vector2(p.x, p.y)
	while left > 0.0 and _path:
		var to := _world(_path[0])
		var d := was.distance_to(to)
		if d > left: was += (to - was) / d * left; left = 0.0
		else: was = to; left -= d; _path.pop_front()
	if k >= 1.0 and _path: was = _world(_path[-1]); _path.clear()
	var way := was - Vector2(p.x, p.y)
	_stride(p.ped, way.length(), dt)
	if way.length() > 0.001: p.yaw = lerp_angle(p.yaw, way.angle(), minf(1.0, dt * 16.0))
	p.x = was.x; p.y = was.y; p.h = p.surface(p.x, p.y, p.h, 1.0)
	p.ped.place(p.x, p.y, p.h, p.yaw)
	return _path.is_empty()
func _turn_to_car(dt: float) -> void:
	var p := Game.player
	p.ped.state = 1; p.ped.pace = 0.0
	p.yaw = lerp_angle(p.yaw, _car.yaw - PI / 2 * _side, minf(1.0, dt * 18.0))
	p.ped.place(p.x, p.y, p.h, p.yaw)
func _armed() -> bool: return Game.classic.on and Weapons.LIST[Game.weapons.current].hands in [1, 2] and Weapons.LIST[Game.weapons.current].kind != "melee"
func _shout() -> void:
	if _tag or not Game.witness: return
	_tag = Game.witness.tag(Lang.t(["Out of the car!", "Get out!", "Out, now!"][absi(_car.id) % 3]) if not _car.is_two_wheeled() else Lang.t("Get off!"), Color("ffd84a"))
	_tag.position = World.to_godot(Game.player.x, Game.player.y, Game.player.h + 2.4 * Game.size)
	if Game.traffic: Game.traffic.scare(_car.x, _car.y, 10.0, 5.0)
func _threaten(dt: float) -> bool: _turn_to_car(dt); Game.player.ped.act = 0; return false
func _open(k: float, dt: float) -> bool:
	var p := Game.player
	_turn_to_car(dt)
	p.ped.act = 5; p.ped.into = sin(PI * minf(1.0, k * 1.1))
	_car.door = _side * _ease((k - 0.25) / 0.75)
	if k > 0.25 and _manned and _driver == null: _seat_driver()
	return false
func _reach(k: float, dt: float) -> bool:
	_turn_to_car(dt)
	Game.player.ped.act = 6; Game.player.ped.into = 0.4 * (1.0 - k)
	return false
## From here on they are someone of their own and no longer a face behind the glass.
func _seat_driver() -> void:
	var c := _car
	var o := PedBody.new()
	o.id = c.id; o.shirt = c.id & 7; o.size = Game.size; o.scale = 1.0; o.state = 4
	o.shirt_hex = 0x22345e if c.police else 0xe0561f if c.ambulance else -1
	o.act = -1 if _side > 0.0 else 1; o.into = 1.0
	if _armed(): o.aim = 6
	c.rider = 0
	_driver = o
	_put(o, _seat(), _seat_up(), 0.0)
func _seat() -> Vector2: return Vector2(_way[1], _side * _way[2])
func _seat_up() -> float: return _way[3] - 0.64 * Game.size
func _grab(k: float, dt: float) -> bool: _turn_to_car(dt); Game.player.ped.act = 6; Game.player.ped.into = 0.35 * (1.0 - _ease(k)); return false
func _drag(k: float, _dt: float) -> bool:
	var p := Game.player
	var c := _car
	if k <= 0.12: Game.sound.play("swing", c.x, c.y, c.h + 1.0, -8.0)
	var e := _ease(k)
	p.ped.act = 6; p.ped.into = e
	_put(p.ped, _spot() + Vector2(0.3 * e, _side * 0.3 * e) * Game.size, _ground(_spot()), -PI / 2 * _side - _side * 0.5 * e)
	var o := _driver
	if o == null: return true
	var out := Vector2(_way[0] - 0.55 * Game.size, _side * (c.W / 2.0 + 0.75 * Game.size))
	o.aim = 0; o.into = 1.0 - e
	_put(o, _seat().lerp(out, e), lerpf(_seat_up(), _ground(out), e), _side * PI * 0.6 * e)
	if k < 1.0: return false
	_let_go(2.9)
	return true
## They stumble away, find their feet and run.
func _let_go(push: float) -> void:
	var o := _driver
	_driver = null
	o.act = 0; o.into = 0.0; o.state = 1
	if _tag: _tag.queue_free(); _tag = null
	var gun := _armed()
	var u := Game.witness.runs(o, "caught" if gun and push > 2.0 else "go")
	var back := _world(Vector2(_way[0], 0.0))
	Game.classic.stagger(o, back.x, back.y, push, 1.25, u)
	Game.sound.play("body", o.x, o.y, o.h + 0.5, -8.0)
func _pull_rider(k: float, dt: float) -> bool:
	_turn_to_car(dt)
	Game.player.ped.act = 6; Game.player.ped.into = _ease(k)
	if k > 0.3 and _car.rider:
		_car.rider = 0
		Game.classic.unseat(_car, Vector2.ZERO, Vector2.from_angle(_car.yaw + PI / 2 * _side) * -3.0)
	return false
func _step_in(k: float, dt: float) -> bool:
	var p := Game.player
	var spot := Vector2(_way[0], _side * (_car.W / 2.0 + REACH * Game.size))
	if not _car.rail: spot = _spot()
	p.ped.act = 0
	if k * _steps[0].secs <= dt * 1.5: _from.z = p.h - _car.h
	var was := Vector2(p.x, p.y)
	_put(p.ped, spot.lerp(Vector2(_way[0], _side * 0.15), _ease(k)), lerpf(_from.z, maxf(_from.z, _way[4]), _ease(k * 2.0)), -PI / 2 * _side)
	_stride(p.ped, was.distance_to(Vector2(p.x, p.y)), dt)
	return false
## way: 1 in, -1 out.
func _sit(k: float, _dt: float, way: float) -> bool:
	var p := Game.player
	k = clampf(k, 0.0, 1.0) if way > 0.0 else 1.0 - clampf(k, 0.0, 1.0)
	var e := _ease(k)
	var spot := _spot() if way > 0.0 else Vector2(_from.x, _from.y)
	p.ped.state = 1; p.ped.aim = 0; p.ped.act = -1 if _side > 0.0 else 1; p.ped.into = k
	_put(p.ped, spot.lerp(_seat(), e), lerpf(_ground(spot), _seat_up(), e), lerp_angle(-PI / 2 * _side, 0.0, _ease(k / 0.4)) if way > 0.0 else 0.0)
	return false
func _mount(k: float, _dt: float, way: float) -> bool:
	var p := Game.player
	if way < 0.0: k = 1.0 - k
	var kind: int = { "motorcycle": 2, "bicycle": 3, "scooter": 4 }[_car.type]
	var spot := _spot() if way > 0.0 else Vector2(_from.x, _from.y)
	p.ped.state = 1; p.ped.act = -kind if _side > 0.0 else kind; p.ped.into = k
	_put(p.ped, spot.lerp(Vector2.ZERO, _ease(k)), lerpf(_ground(spot), 0.0, _ease(k)), lerp_angle(-PI / 2 * _side, 0.0, _ease(k / 0.3)) if way > 0.0 else 0.0)
	return false
