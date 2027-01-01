class_name Helis
extends Node3D
## Helicopters: those that stand on flat roofs one can walk to, the one of the police from heat 4
## on, and those that fall out of the sky. PlayerBody._fly flies the player's. In times that have one
## (eras/*.json, "airship") an airship does the work of the police helicopter: it is always there, circles
## over the city and comes down when it is called.

const COLORS: Array[int] = [0xb3202a, 0x1f4f8c, 0xe0a21a, 0x2f6b45, 0xd9d9d4, 0xc8541e]
const POLICE := 0x1d3a72
const SHIP := 8                    # CarBody.service of an airship
const ROOM := 5.2                  # m of flat roof around the middle of a pad
const HIGH := 5.0                  # m above the street at least
static var SEEN: float = Balance.num("police/helicopter/sees")  # m from which the police see the player
static var FAST: float = Balance.num("police/helicopter/fast")  # m/s
static var NEXT: Array = Balance.row("police/helicopter/next")  # seconds until the next one after a crash, at heat 4 and 5

class Hunter:
	var car: CarBody
	var v := Vector2.ZERO
	var vz := 0.0
	var side := 1.0                # which way round it circles
	var a := 0.0
	var last := Vector2.ZERO       # where the player was last seen
	var light := Vector3.ZERO      # where the searchlight points
	var saw := false
	var leaving := false
	var cool := 3.0
	var burst := 0
	# An airship only:
	var push := Vector2.ZERO       # away from the towers around
	var low := 0.0                 # m, what is under the hull
	var look := 0.0                # s until it looks round again

var pads: Array[Dictionary] = []   # { x, y, h, yaw }
var hunter: Hunter
var ship: Hunter                   # the airship on its rounds; while it hunts it is the hunter
var falling: Array[Dictionary] = []# { car, v, vz, spin }
var _views := {}                   # CarBody -> HeliModel
var _marks: Array[Node3D] = []
var _next_at := 0.0
var _id := 1
var _spot := SpotLight3D.new()
var _own := SpotLight3D.new()
var _beam := MeshInstance3D.new()
var _beam_mat := Materials.shader("searchlight")
var _shade := MeshInstance3D.new() # under the player's helicopter: how high it is, and where
var _shade_mat: ShaderMaterial

func _ready() -> void:
	for l: SpotLight3D in [_spot, _own]:
		l.visible = false; l.spot_attenuation = 0.3; l.spot_angle_attenuation = 0.6; l.light_specular = 1.0; l.light_color = Color("e8f0ff"); add_child(l)
	_spot.spot_angle = 7.0; _spot.spot_range = 90.0; _spot.shadow_bias = 0.05
	_own.spot_angle = 24.0; _own.spot_range = 70.0
	_beam.mesh = _cone(); _beam.material_override = _beam_mat; _beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _beam_mat.render_priority = 5
	add_child(_beam)
	_shade.mesh = World.flat_quad()
	_shade_mat = Materials.shader("contact_shadow", { "map": Materials.texture("vehicle_shadow"), "strength": 0.5 })
	_shade.material_override = _shade_mat; _shade.visible = false
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
func clear() -> void:
	for c: CarBody in _views: _views[c].queue_free()
	for m in _marks: m.queue_free()
	_views.clear(); _marks.clear(); pads.clear(); falling.clear()
	hunter = null; ship = null; _next_at = 0.0

# ---------- roofs ----------
## Is there room to land around a point at this height?
static func flat(m: OsmMap, x: float, y: float, h: float) -> bool:
	for r: float in [ROOM, ROOM * 0.6, ROOM * 0.25]: for i in 16:
		var q := Vector2(x, y) + Vector2.from_angle(i * TAU / 16.0) * r
		var g: float = m.height(q.x, q.y, 1e4)       # from the sky: nothing above it either
		if is_nan(g) or absf(g - h) > 0.25 or m.blocked(q.x, q.y, g): return false
	return absf(m.height(x, y, 1e4) - h) < 0.25 and not m.blocked(x, y, h)
## Walks over the roofs from the top of a stair, step by step as the player would, bridges to other
## roofs included, and gives the widest open spot found: Vector3(x, y, h), or INF.
static func walk(m: OsmMap, from: Vector3, most := 700) -> Vector3:
	var seen := { Vector2i.ZERO: true }
	var todo: Array[Vector3] = [from]
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var i := 0
	while i < todo.size() and i < most:
		var at := todo[i]
		var c := cells[i]
		i += 1
		if i % 2 == 0 and flat(m, at.x, at.y, at.z): return at
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if seen.has(c + d): continue
			var x := at.x + d.x
			var y := at.y + d.y
			if m.blocked(x, y, at.z): continue
			var h := m.height(x, y, at.z, PlayerBody.CLIMB)
			if is_nan(h) or absf(h - at.z) > 0.8: continue
			seen[c + d] = true
			todo.append(Vector3(x, y, h)); cells.append(c + d)
	return Vector3.INF
## Finds roofs with a stair or a bridge and parks a helicopter on a few of them: the same ones every
## time, one of them near the start.
func setup() -> void:
	clear()
	var m := Game.map
	var o: Dictionary = Game.world.objects
	var ends: Array[Vector3] = []
	for s: Dictionary in o.get("stairs", []): ends.append(Vector3(s.path[-1].x, s.path[-1].y, s.top))
	for s: Dictionary in o.get("roof_links", []): for q: Dictionary in [s.path[0], s.path[-1]]: ends.append(Vector3(q.x, q.y, q.h))
	var home := Vector2(Game.jobs.start.x, Game.jobs.start.y)
	var lim := Game.world.half - 20.0
	ends = ends.filter(func(q: Vector3) -> bool: return absf(q.x) < lim and absf(q.y) < lim)
	var by_dice := ends.duplicate()
	by_dice.sort_custom(func(a: Vector3, b: Vector3) -> bool: return hash([roundi(a.x), roundi(a.y)]) < hash([roundi(b.x), roundi(b.y)]))
	ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x, a.y).distance_squared_to(home) < Vector2(b.x, b.y).distance_squared_to(home))
	var want := clampi(roundi(Game.world.half / 110.0), 2, 6)
	var tries := 0
	var stop := Time.get_ticks_msec() + 1500        # a slow phone does without the last ones
	for list: Array[Vector3] in [ends, by_dice]:
		for e in list:
			if pads.size() >= (1 if is_same(list, ends) else want) or tries > 260 or Time.get_ticks_msec() > stop: break
			var gap := Game.world.half * 0.45
			if pads.any(func(q: Dictionary) -> bool: return Vector2(q.x - e.x, q.y - e.y).length() < gap): continue
			var g := m.height(e.x, e.y, e.z, 0.6)
			if is_nan(g) or absf(g - e.z) > 0.6: continue
			tries += 1
			var at := walk(m, Vector3(e.x, e.y, g))
			if at == Vector3.INF or at.z - _street(at) < HIGH: continue
			_pad(at)
func _street(at: Vector3) -> float:
	var low := at.z
	@warning_ignore("integer_division")
	for i in 24:
		var q := Vector2(at.x, at.y) + Vector2.from_angle(i * TAU / 8.0) * (15.0 + 15.0 * (i / 8))
		var g := Game.map.height(q.x, q.y, 1e4)
		if not is_nan(g): low = minf(low, g)
	return low
func _pad(at: Vector3) -> void:
	# The tail over the edge that is nearest looks odd: along the axis with more room.
	var yaw := 0.0
	var best := -1.0
	for i in 8:
		var a := i * TAU / 8.0
		var d := ROOM
		while d < 12.0 and absf(Game.map.height(at.x - cos(a) * d, at.y - sin(a) * d, 1e4) - at.z) < 0.3: d += 1.0
		if d > best: best = d; yaw = a
	pads.append({ "x": at.x, "y": at.y, "h": at.z, "yaw": yaw })
	var c := spawn(at.x, at.y, at.z, yaw, COLORS[hash([roundi(at.x), roundi(at.y)]) % COLORS.size()])
	Game.save.track(c)
	var mark := _mark()
	mark.position = World.to_godot(at.x, at.y, at.z + 0.035); mark.rotation.y = yaw - PI / 2
	add_child(mark); _marks.append(mark)
func spawn(x: float, y: float, h: float, yaw: float, color: int) -> CarBody:
	var c := Game.new_car("heli", x, y, h, yaw, color, -7600 - _id); _id += 1
	c.lights_off = true; c.curb = true
	Game.parked.add(c)
	return c
## A cheat: a helicopter next to the player, on whatever is flat.
func deliver(sleigh := false) -> Variant:
	var p := Game.player
	if p.mode == PlayerBody.CAR and p.car.type == "heli": return false
	for r: float in [8.0, 11.0, 15.0, 20.0]: for a in 12:
		var q := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw + a * TAU / 12.0) * r
		var h := Game.map.height(q.x, q.y, p.h, 1.5)
		if is_nan(h) or absf(h - p.h) > 2.0 or not flat(Game.map, q.x, q.y, h) or not Game.boxes_near(q.x, q.y, 9.0, null).filter(func(c: CarBody) -> bool: return not c.solid_only).is_empty(): continue
		var c := spawn(q.x, q.y, h, p.yaw, COLORS[Game.rng.randi() % COLORS.size()])
		c.curb = false
		if sleigh: Magic.dress(c); return c
		return true
	return null if sleigh else false
## A ring and an H of white paint.
func _mark() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var quad := func(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void: for q: Vector2 in [a, b, c, a, c, d]: st.add_vertex(Vector3(q.x, 0, q.y))
	for i in 48:
		var u := Vector2.from_angle(i * TAU / 48.0)
		var v := Vector2.from_angle((i + 1) * TAU / 48.0)
		quad.call(u * 4.4, u * 4.7, v * 4.7, v * 4.4)
	for r: Rect2 in [Rect2(-1.5, -2.0, 0.55, 4.0), Rect2(0.95, -2.0, 0.55, 4.0), Rect2(-0.95, -0.28, 1.9, 0.56)]: quad.call(r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y))
	var o := MeshInstance3D.new()
	o.mesh = st.commit()
	o.material_override = Materials.shader("part", { "tint": Vector3(0.95, 0.94, 0.88), "rough": 0.9 })
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o
static func _cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		for q: Vector2i in [Vector2i(i, 0), Vector2i(i, 1), Vector2i(i + 1, 1), Vector2i(i, 0), Vector2i(i + 1, 1), Vector2i(i + 1, 0)]:
			var a := q.x * TAU / 32.0
			var r := 0.12 if q.y == 0 else 1.0
			st.set_normal(Vector3(cos(a), sin(a), 0)); st.set_uv(Vector2(0, q.y)); st.add_vertex(Vector3(cos(a) * r, sin(a) * r, -q.y))
	return st.commit()

# ---------- the police ----------
static func top(x: float, y: float) -> float:
	var g := Game.map.height(x, y, 1e4)
	return 0.0 if is_nan(g) else g
## Nothing between the sky and the player: not under a bridge or a roof.
static func open_sky() -> bool:
	var p := Game.player
	return top(p.x, p.y) < p.h + 2.5
static func is_ship(c: CarBody) -> bool: return c != null and c.type == "heli" and c.service == SHIP
static func by_ship() -> bool: return Era.now.data.has("airship")
func _send() -> void:
	if by_ship(): _call(); return
	var p := Game.player
	var u := Hunter.new()
	var a := Game.rng.randf() * TAU
	var at := Vector2(p.x, p.y) + Vector2.from_angle(a) * 150.0
	u.car = Game.new_car("heli", at.x, at.y, maxf(p.h, 0.0) + 45.0, a + PI, POLICE, -7900 - _id); _id += 1
	u.car.police = true; u.car.hp = Classic.HP.heli
	u.last = Vector2(p.x, p.y); u.light = Vector3(p.x, p.y, p.h)
	u.side = 1.0 if Game.rng.randf() < 0.5 else -1.0; u.a = a
	hunter = u
	Bus.say("scanner", "Air support is on the way. Keep the suspect in sight.")
## Where it starts its rounds, or where a film wants it: [place, height, heading].
func launch(at: Vector2, h: float, yaw: float) -> void:
	var u := Hunter.new()
	u.car = Game.new_car("heli", at.x, at.y, h, yaw, POLICE, -7900 - _id); _id += 1
	u.car.service = SHIP; u.car.police = true; u.car.hp = Classic.HP.heli
	u.car.L = float(Era.now.data.airship.get("long", AirshipModel.LENGTH)) * Game.size; u.car.W = 8.0 * Game.size; u.car.H = 10.0 * Game.size
	u.v = Vector2.from_angle(yaw) * 6.0; u.a = (at - Vector2(Game.player.x, Game.player.y)).angle(); u.light = Vector3(at.x, at.y, 0.0)
	u.low = top(at.x, at.y)
	ship = u
func _call() -> void:
	var p := Game.player
	if ship == null: launch(Vector2(p.x, p.y) + Vector2.from_angle(Game.rng.randf() * TAU) * 150.0, p.h + 95.0, 0.0)
	hunter = ship; ship = null
	hunter.leaving = false; hunter.last = Vector2(p.x, p.y); hunter.cool = 3.0
	Bus.say("scanner", "Air support is on the way. Keep the suspect in sight.")
## Slow and heavy. On its rounds it circles high up; on the hunt it hangs beyond the player as the camera sees it,
## so that it is in the picture and not in front of it. It goes round towers, and over what it cannot go round.
func _sail(u: Hunter, dt: float, hunts: bool) -> void:
	var c := u.car
	var p := Game.player
	var d: Dictionary = Era.now.data.airship
	var here := Vector2(c.x, c.y)
	var me := Vector2(p.x, p.y)
	var k := Game.size
	var goal: Vector2
	var high: float
	u.a += u.side * dt * (0.35 if hunts else 0.035)
	if hunts:
		var cam := get_viewport().get_camera_3d()
		var way := me - Vector2(cam.position.x, -cam.position.z) if cam else Vector2.ZERO
		if way.length() < 4.0: way = here - me
		goal = u.last + way.normalized().rotated(0.45 * sin(u.a)) * (44.0 if u.saw else 15.0) * k
		if u.saw and p.mode == PlayerBody.CAR: goal += Vector2(p.vx, p.vy) * 1.2
		high = maxf(p.h, 0.0) + 20.0 * k
	else:
		var lim := maxf(60.0, Game.world.half - 40.0)
		goal = (me + Vector2.from_angle(u.a) * float(d.get("round", 170))).clampf(-lim, lim)
		high = float(d.get("high", 95))
	u.look -= dt
	if u.look <= 0.0:
		u.look = 0.2
		u.push = Vector2.ZERO; u.low = -INF
		for i in 12: for r: float in [13.0, 24.0, 38.0]:
			var e := Vector2.from_angle(i * TAU / 12.0)
			var q := here + u.v * 0.8 + e * r * k
			if top(q.x, q.y) > c.h - 4.0: u.push -= e * (1.0 - r / 50.0); break
		for i in range(-3, 4):
			var q := here + Vector2.from_angle(c.yaw) * i * 5.5 * k
			for s: float in [0.0, 1.5]: u.low = maxf(u.low, top(q.x + u.v.x * s, q.y + u.v.y * s))
	var fast: float = FAST * float(d.get("fast", 0.75)) if hunts else 7.0
	var want := (((goal - here) * 0.3).limit_length(fast) + u.push * fast * 0.6).limit_length(fast)
	u.v = u.v.move_toward(want, (6.0 if hunts else 2.0) * dt)
	u.vz = move_toward(u.vz, clampf((maxf(high, u.low + 6.0 * k) - c.h) * 0.5, -8.0, 9.0), 5.0 * dt)
	var to := u.v.angle() if u.v.length() > 2.5 else c.yaw
	var turn := clampf(angle_difference(c.yaw, to), -1.0, 1.0) * (0.45 if hunts else 0.25)
	c.place(here.x + u.v.x * dt, here.y + u.v.y * dt, maxf(c.h + u.vz * dt, top(c.x, c.y) + 2.0), c.yaw + turn * dt, 0.0)
	c.pitch = lerpf(c.pitch, clampf(u.vz * 0.022, -0.16, 0.16), minf(1.0, dt)); c.roll = lerpf(c.roll, -turn * 0.2, minf(1.0, dt))
	c.v = u.v.length()
func _hunt(dt: float) -> void:
	if by_ship() and hunter == null:
		var p := Game.player
		if ship == null and Game.now >= _next_at: launch((Vector2(p.x, p.y) + Vector2.from_angle(_id * 2.4) * 240.0).clampf(-Game.world.half, Game.world.half), 130.0, _id * 2.4 + PI)
		elif ship: _sail(ship, dt, false)
	var k := Game.classic
	var p := Game.player
	if hunter == null:
		if k.on and not k.frozen() and k.quota() >= 4 and Game.now >= _next_at and (ship or not by_ship()): _send()
		return
	var u := hunter
	var c := u.car
	if not u.leaving and (k.level() < 3 or k.frozen() or not k.on): u.leaving = true
	elif u.leaving and k.level() >= 4 and not k.frozen(): u.leaving = false
	var here := Vector2(c.x, c.y)
	var me := Vector2(p.x, p.y)
	var d := here.distance_to(me)
	u.saw = not u.leaving and d < SEEN and open_sky()
	if u.saw: u.last = me
	if is_ship(c):
		_sail(u, dt, not u.leaving)
		if c.burn > 0.0 or c.wreck: _shot_down(); return
		if u.leaving and c.h > top(p.x, p.y) + 60.0: hunter = null; ship = u; _next_at = Game.now + 10.0; return
		_shoot(u, dt, d)
		return
	# Circles over the player and leads a moving one; out of sight it searches where they were.
	u.a += u.side * dt * 0.35
	var goal := u.last + Vector2.from_angle(u.a) * (7.0 if u.saw else 22.0)
	# High up it would be outside the picture: rather on the side the camera looks from.
	var cam := get_viewport().get_camera_3d()
	if u.saw and cam:
		var eye := Vector2(cam.position.x - p.x, -cam.position.z - p.y)
		goal += (eye * (c.h - p.h) / maxf(10.0, cam.position.y - p.h) * 0.8).limit_length(22.0)
	if u.saw and p.mode == PlayerBody.CAR: goal += Vector2(p.vx, p.vy) * 0.9
	if u.leaving: goal = here + (here - me).normalized() * 100.0
	var want := ((goal - here) * 0.7).limit_length(FAST)
	u.v = u.v.move_toward(want, 13.0 * dt)
	# Clear of every roof under it and on its way.
	var floor_ := (p.h if u.saw else top(c.x, c.y)) + 14.0
	for s: float in [0.0, 0.6, 1.2, 1.9]: floor_ = maxf(floor_, top(c.x + u.v.x * s, c.y + u.v.y * s) + 7.0)
	for i in 6: floor_ = maxf(floor_, top(c.x + cos(i * TAU / 6) * 6.0, c.y + sin(i * TAU / 6) * 6.0) + 5.0)
	if u.leaving: floor_ += 25.0
	u.vz = move_toward(u.vz, clampf((floor_ - c.h) * 1.1, -6.0, 11.0), 12.0 * dt)
	var to: float = (u.last - here).angle() if not u.leaving and d < 90.0 else u.v.angle()
	var yaw := c.yaw + clampf(angle_difference(c.yaw, to) * 2.0, -1.4, 1.4) * dt
	var h := maxf(c.h + u.vz * dt, top(c.x, c.y) + 2.0)
	c.place(c.x + u.v.x * dt, c.y + u.v.y * dt, h, yaw, 0.0)
	lean(c, u.v, dt)
	c.v = u.v.length()
	if c.burn > 0.0 or c.wreck: _shot_down(); return
	if u.leaving and d > 170.0: hunter = null; _next_at = Game.now + 10.0; return
	_shoot(u, dt, d)
func _shot_down() -> void:
	var u := hunter
	hunter = null
	_next_at = Game.now + NEXT[clampi(Game.classic.level() - 4, 0, 1)]
	drop(u.car, u.v, u.vz)
	Bus.say("scanner", "Air support is down. Repeat: air support is down.")
## At heat 5 they shoot, in bursts.
func _shoot(u: Hunter, dt: float, d: float) -> void:
	var k := Game.classic
	var p := Game.player
	u.cool -= dt
	if u.cool > 0.0 or not u.saw or k.level() < 5 or d > (55.0 if is_ship(u.car) else 45.0) or Game.tumble.active: return
	if u.burst <= 0: u.burst = 5
	u.burst -= 1
	u.cool = 0.12 if u.burst else randf_range(2.2, 3.6)
	var c := u.car
	var hit := randf() < clampf(0.34 - p.speed() * 0.014, 0.05, 0.34)
	var off := Vector2.ZERO if hit else Vector2.from_angle(randf() * TAU) * randf_range(0.9, 2.6)
	var from := Vector3(c.x + cos(c.yaw) * 1.2, c.y + sin(c.yaw) * 1.2, c.h + 0.9)
	Game.fx.flash(from.x, from.y, from.z)
	Game.fx.tracer(from, Vector3(p.x + off.x, p.y + off.y, p.h + (0.9 if hit else 0.05)))
	Game.sound.play("rifle", c.x, c.y, c.h, -4.0)
	if not hit: Game.fx.sparks(p.x + off.x, p.y + off.y, p.h + 0.05, 3.0, 3.0); return
	if p.mode == PlayerBody.CAR: k.damage(p.car, 9.0, "self"); Game.damage.shot(p.car, Vector2(c.x, c.y)); Game.sound.play("hit_metal", p.x, p.y, p.h + 1.0, -8.0)
	else: k.hurt_player(6.0, Vector2(c.x, c.y))

# ---------- in the air ----------
## The nose dips when it goes forward and it hangs into the turn.
static func lean(c: CarBody, v: Vector2, dt: float) -> void:
	var q := v.rotated(-c.yaw) / 30.0
	var s := minf(1.0, dt * 3.5)
	c.pitch = lerpf(c.pitch, clampf(-q.x * 0.3, -0.35, 0.3), s)
	c.roll = lerpf(c.roll, clampf(-q.y * 0.4, -0.4, 0.4), s)
## Nobody flies it any more.
func drop(c: CarBody, v := Vector2.ZERO, vz := 0.0) -> void:
	if Magic.is_sleigh(c): Game.parked.erase(c); Game.magic.home(c); return
	Game.parked.erase(c)
	falling.append({ "car": c, "v": v, "vz": vz, "spin": 0.0, "way": 1.0 if randf() < 0.5 else -1.0 })
func _fall(dt: float) -> void:
	for f: Dictionary in falling.duplicate():
		var c: CarBody = f.car
		if is_ship(c) and c.L > 20.0 * Game.size: _sink(f, dt); continue
		f.vz = maxf(-34.0, f.vz - 9.8 * dt)
		f.v *= exp(-0.35 * dt)
		f.spin = move_toward(f.spin, 6.0 * f.way, 5.0 * dt)
		var to: Vector2 = Vector2(c.x, c.y) + f.v * dt
		if Game.map.car_blocked(to.x, to.y, c.yaw, 3.0, 3.0, c.h, c.H, -1.0, true): f.v *= -0.3; to = Vector2(c.x, c.y)
		var g := top_below(to.x, to.y, c.h)
		var h: float = c.h + f.vz * dt
		c.place(to.x, to.y, maxf(h, g), wrapf(c.yaw + f.spin * dt, -PI, PI), lerpf(c.pitch, -0.45, minf(1.0, dt)))
		c.roll = lerpf(c.roll, 0.35 * f.way, minf(1.0, dt))
		if c.burn > 0.0 or c.wreck: Game.fx.fire(c.x, c.y, c.h + 1.8, 0.8, 1.0, dt); Game.fx.smoke(c.x, c.y, c.h + 2.4, 1.4, 2.6, Effects.SOOT, 0.5)
		if h > g: continue
		falling.erase(f)
		if g < 0.6 and Game.map.wet(c.x, c.y): Game.fx.splash(c.x, c.y, 5.0, f.v)
		c.pitch = 0.06; c.roll = 0.12 * f.way; c.v = 0.0
		if absf(f.vz) < 4.0 and c.burn <= 0.0 and not c.wreck: c.pitch = 0.0; c.roll = 0.0; Game.parked.add(c)
		elif c.wreck: Game.parked.add(c); Game.sound.play("crash_3", c.x, c.y, c.h, 2.0)
		else: Game.parked.add(c); Game.classic.burning.erase(c); Game.classic._wreck(c)
## An airship does not fall, it burns and settles. Down arrive the cabin and a few rings.
func _sink(f: Dictionary, dt: float) -> void:
	var c: CarBody = f.car
	var k := c.L / AirshipModel.LENGTH
	f.vz = move_toward(f.vz, -9.0, 3.5 * dt); f.v *= exp(-0.5 * dt)
	f.spin = move_toward(f.spin, 0.25 * f.way, 0.2 * dt)
	var to: Vector2 = Vector2(c.x, c.y) + f.v * dt
	var g := top_below(to.x, to.y, c.h)
	c.place(to.x, to.y, maxf(c.h + f.vz * dt, g), wrapf(c.yaw + f.spin * dt, -PI, PI), lerpf(c.pitch, -0.3, minf(1.0, dt * 0.35)))
	c.roll = lerpf(c.roll, 0.15 * f.way, minf(1.0, dt * 0.3))
	for x: float in [-11.0, -4.0, 4.0, 11.0]:
		var at := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * x * k
		Game.fx.fire(at.x, at.y, c.h + (AirshipModel.AXIS + 2.0) * k + x * k * sin(c.pitch), 2.2 * k, 1.3, dt)
	if c.h > g + 0.01: return
	for x: float in [-9.0, 9.0]: var at := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * x * k; Game.fx.explosion(at.x, at.y, c.h + 3.0, 1.3)
	c.L = AirshipModel.WRECK.x * k; c.W = AirshipModel.WRECK.y * k; c.H = AirshipModel.WRECK.z * k
	falling.erase(f)
	if g < 0.6 and Game.map.wet(c.x, c.y): Game.fx.splash(c.x, c.y, 7.0, f.v)
	c.pitch = 0.05; c.roll = 0.1 * f.way; c.v = 0.0
	Game.parked.add(c)
	if c.wreck: Game.sound.play("crash_3", c.x, c.y, c.h, 2.0)
	else: Game.classic.burning.erase(c); Game.classic._wreck(c)
## The highest ground that is not above h.
static func top_below(x: float, y: float, h: float) -> float:
	var g := Game.map.height(x, y, h, 0.8)
	if is_nan(g) and Game.map.wet(x, y): return Game.map.water_level()
	return h - 50.0 if is_nan(g) and h > 0.0 else (0.0 if is_nan(g) else g)

# ---------- frame ----------
## All that are in the air without the player: for shots, blasts and sounds.
func aloft() -> Array[CarBody]:
	var out: Array[CarBody] = []
	if hunter: out.append(hunter.car)
	for f in falling: out.append(f.car)
	return out
func update(dt: float) -> void: _hunt(dt); _fall(dt)
func draw(dt: float) -> void:
	var p := Game.player
	var now := {}
	for c in Game.parked.of(["heli"]): now[c] = 0.0
	for c: CarBody in Game.fading: if c.type == "heli": now[c] = 0.0
	for f in falling: now[f.car] = 0.5
	for u: Hunter in [hunter, ship]: if u: now[u.car] = 1.0
	if p.car and p.car.type == "heli": now[p.car] = p.spool
	for c: CarBody in _views.keys(): if not now.has(c): _views[c].queue_free(); _views.erase(c)
	for c: CarBody in now:
		if not _views.has(c): _views[c] = SleighModel.new() if Magic.is_sleigh(c) else AirshipModel.new() if is_ship(c) else HeliModel.new(); _views[c].spool = now[c]; add_child(_views[c])
		var v: Node3D = _views[c]
		v.spool = now[c] if c == p.car else move_toward(v.spool, now[c], dt * 0.25)
		v.show_at(c, dt)
	_lights(dt)
func _lights(dt: float) -> void:
	var p := Game.player
	var night := Game.world.night
	var dark := night > 0.15 and not Game.world.semantic
	var u := hunter if hunter and not hunter.leaving else ship
	if u and is_ship(u.car): dark = not Game.world.semantic; night = maxf(night, Era.now.number("gloom", 0.0))
	_beam.visible = dark and u != null and (_views.has(u.car) or u == hunter)
	_spot.visible = _beam.visible and u == hunter       # from high up there is nothing left of it down here
	if _beam.visible:
		var c := u.car
		# It follows the player a little late, and sweeps when it has lost them.
		var t := Time.get_ticks_msec() * 0.001
		if u == ship: u.last = Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * 45.0
		var to := Vector3(p.x, p.y, p.h) if u.saw and u == hunter else Vector3(u.last.x + sin(t * 0.9) * 13.0, u.last.y + cos(t * 0.6) * 13.0, 0.0)
		if not u.saw or u == ship: to.z = top_below(to.x, to.y, c.h)
		u.light = u.light.lerp(to, minf(1.0, dt * (3.5 if u.saw else 1.5)))
		var from := _views[c].to_global(AirshipModel.LAMP if is_ship(c) else HeliModel.LAMP) as Vector3 if _views.has(c) else World.to_godot(c.x, c.y, c.h)
		var at := World.to_godot(u.light.x, u.light.y, u.light.z)
		if from.distance_to(at) < 1.0: return
		var up := Vector3.UP if absf((at - from).normalized().y) < 0.98 else Vector3.RIGHT
		_spot.look_at_from_position(from, at, up)
		_spot.light_energy = (60.0 if is_ship(c) else 32.0) * night / PI
		_spot.shadow_enabled = Game.world.lights.shadows and Game.world.lights.full
		var l := from.distance_to(at)
		_beam.look_at_from_position(from, at, up)
		_beam.scale = Vector3(l * tan(deg_to_rad(6.0)), l * tan(deg_to_rad(6.0)), l)
		_beam_mat.set_shader_parameter("strength", night)
	var mine := p.car != null and p.car.type == "heli"
	_own.visible = dark and mine and not p.car.wreck and p.spool > 0.3
	if _own.visible and _views.has(p.car):
		var from: Vector3 = _views[p.car].to_global(HeliModel.LAMP)
		_own.look_at_from_position(from, from + Vector3(cos(p.yaw), -1.3, -sin(p.yaw)))
		_own.light_energy = 40.0 * night / PI
	_shade.visible = mine and p.aloft and not Game.world.semantic
	if _shade.visible:
		var g := top_below(p.x, p.y, p.h)
		var s := 1.0 + (p.h - g) * 0.012
		_shade.position = World.to_godot(p.x, p.y, g + 0.05); _shade.rotation.y = p.yaw
		_shade.scale = Vector3(p.car.L * s, 1, p.car.W * 1.8 * s)
		_shade_mat.set_shader_parameter("strength", 0.6 / s)
## The hunt is over at once. An airship stays and goes back to its rounds.
func call_off() -> void:
	if hunter and is_ship(hunter.car): ship = hunter; ship.saw = false
	hunter = null
