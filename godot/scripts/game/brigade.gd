class_name Brigade
extends Medics
## The fire brigade. When something has been burning for a while an engine may come (odds), once per
## fire. Three people get out, run hoses from it, put out what burns, and drive home. The way there and
## back is that of the paramedics; everyone can be hit, and the engine can be stolen in the meantime.

static var odds := 0.55
const NOTICE := 7.0                # seconds of fire until somebody has called
const PAUSE := 60.0                # after an arrival, for the next one
const REACH := 9.0                 # m from a hose to the fire
const COAT := 0x2a2c33             # core/src/view/agent_view.cpp gives this one a helmet
const ROOM := 13.5                 # the engine stops that far from the fire

class Hoses extends Medics.Team:
	var at := Vector2.ZERO
	var idle := 0.0
	var aims: Array[Vector3] = []
	var hoses: Array[MeshInstance3D] = []
	var laid := 0.0
	var hiss := 0.0

var _asked := false                # this fire had its roll of the dice

func update(dt: float) -> void:
	var b := Game.blaze
	if b.since <= 0.0: _asked = false
	elif b.since > NOTICE and not _asked:
		_asked = true
		if randf() < odds and Game.now >= quiet_until and teams.is_empty(): call_out()
	for m: Hoses in teams.duplicate():
		if m.phase in ["drive", "fight"]: _toll(m); _work(m, dt)
		else: _step(m, dt)
		if m not in teams or m.phase not in ["fight"]: for o in m.hoses: o.queue_free()
		if m not in teams or m.phase not in ["fight"]: m.hoses.clear()
## An engine to the fire nearest to the player. False: there is no fire, or no way.
func call_out() -> bool:
	var near := _nearest(Vector2(Game.player.x, Game.player.y))
	if near == Vector3.INF: return false
	var at := Vector2(near.x, near.y)
	var q := _from(at, "")
	if q.is_empty(): return false
	var c := Game.new_car("truck", q.x, q.y, q.h, q.yaw, 0xb01c14, -6800 - _next)
	_next += 1
	c.service = 2; c.siren = true
	var m := Hoses.new()
	m.van = _drives(c); m.at = at
	teams.append(m)
	return true
func _nearest(here: Vector2, except: Array = []) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for q in Game.blaze.targets():
		var d := here.distance_to(Vector2(q.x, q.y)) + (0.0 if except.all(func(o: Vector3) -> bool: return o.distance_to(q) > 2.0) else 6.0)
		if d < least: least = d; best = q
	return best

func _work(m: Hoses, dt: float) -> void:
	var k := Game.classic
	var c := m.van.car
	m.t += dt
	if m.phase == "drive":
		if m.van not in k.others: _end(m); return
		var here := Vector2(c.x, c.y)
		var q := _nearest(m.at)
		if q == Vector3.INF: _to(m, "leave"); return      # out before they got there
		m.at = Vector2(q.x, q.y)
		var d := here.distance_to(m.at)
		m.van.to = m.at; m.van.pace = clampf((d - ROOM + 2.0) * 0.6, 1.5, 16.0)
		k._run_car(m.van, dt, k._drive(m.van, dt) if d > ROOM and m.close < 7.0 and m.held < HELD else Intent.parked())
		if d < 34.0: m.close += dt
		if d < m.best - 2.0: m.best = d; m.held = 0.0
		elif d < RUN: m.held += dt
		if (d < ROOM + 1.0 or m.close > 7.0 or m.held >= HELD) and m.van.driver.speed() < 1.0: _get_out(m)
		elif m.t > GIVE_UP + 10.0: _to(m, "leave")
		return
	if m.crew.is_empty(): _end(m); return
	m.laid -= dt; m.hiss -= dt
	var busy := false
	var taken := []
	for i in m.crew.size():
		var u := m.crew[i]
		var o := u.officer
		var me := Vector2(o.x, o.y)
		var q := _nearest(me, taken)
		if q == Vector3.INF or me.distance_to(Vector2(q.x, q.y)) > 60.0: o.state = 1; o.aim = 0; m.aims[i] = Vector3.INF; continue
		busy = true; taken.append(q)
		var to := Vector2(q.x, q.y)
		var d := me.distance_to(to)
		if d > REACH or d > 3.5 and not Game.map.nav_clear(o.x, o.y, to.x, to.y) and u.stuck < 3.0 and Game.map.nav_free(to.x, to.y):
			o.state = 0; o.aim = 0; m.aims[i] = Vector3.INF
			_walk(m, u, to, 4.2, dt)
			continue
		if d < 3.5:                # too hot: a step back, the hose still on
			var back := me + (me - to).normalized() * 1.5
			if not Game.map.blocked(back.x, back.y, o.h): k._step_officer(u, back, dt, 2.0)
		o.place(o.x, o.y, o.h, (to - me).angle()); o.state = 1; o.aim = 2; o.pace = 0.0; Weapons.hand(o, "nozzle")
		m.aims[i] = q if m.aims[i] == Vector3.INF else m.aims[i].lerp(q, minf(1.0, dt * 3.0))
		_jet(m, o, m.aims[i], dt)
	m.idle = 0.0 if busy else m.idle + dt
	if m.laid <= 0.0: m.laid = 0.12; _lay(m)
	if m.idle > 2.5 or m.t > 100.0 or not _ours(c): _to(m, "board" if _ours(c) else "strand"); quiet_until = Game.now + PAUSE
func _get_out(m: Hoses) -> void:
	_arrive(m)
	quiet_until = Game.now + PAUSE
	# The third sits behind the others.
	var c := m.van.car if m.van else null
	var u := Classic.Unit.new()
	var o := PedBody.new()
	o.id = -6500 - _next; _next += 1
	o.size = Game.size; o.scale = 1.0; o.state = 1
	var at := _place(c, 0.0, c.W / 2.0 + 0.45)
	if Game.map.blocked(at.x, at.y, c.h): at = _place(c, 0.0, -c.W / 2.0 - 0.45)
	o.place(at.x, at.y, c.h, c.yaw)
	u.officer = o; u.side_of = "medic"; u.hp = 2
	m.crew.append(u); Game.classic.others.append(u)
	for q in m.crew: q.officer.shirt_hex = COAT
	m.aims.resize(m.crew.size()); m.aims.fill(Vector3.INF)
	m.phase = "fight"; m.t = 0.0
## Water from a nozzle to a place, and what it does there.
func _jet(m: Hoses, o: PedBody, to: Vector3, dt: float) -> void:
	var dir := Vector2.from_angle(o.yaw)
	var from := Vector3(o.x + dir.x * 0.6 * Game.size, o.y + dir.y * 0.6 * Game.size, o.h + 1.25 * Game.size)
	var way := to + Vector3(0, 0, 0.3) - from
	var t := 0.3 + 0.045 * way.length()
	var v := Vector3(way.x / t, way.y / t, way.z / t + 9.81 * t / 2.0)
	for i in Game.fx.particles.many(dt * 95.0): Game.fx.particles.add(Particles.DROP, from, v * randf_range(0.94, 1.03) + Effects._around(0.35), Vector2.ONE * randf_range(0.025, 0.05), t * 1.15, Effects._with(Effects.WATER, 0.85), 0.0, 0.0, 0.1)
	for i in Game.fx.particles.many(dt * 14.0): Game.fx.particles.add(Particles.SMOKE, Vector3(to.x, to.y, to.z + 0.3), Effects._around(1.0) + Vector3(0, 0, 0.9), Vector2(0.3, randf_range(0.9, 1.5)), 0.8, Effects._with(Effects.WATER, 0.3), 2.0, 0.2, 0.2)
	if m.hiss <= 0.0: m.hiss = 0.5; Game.sound.play("splash", to.x, to.y, to.z, -14.0, randf_range(1.2, 1.5))
	Game.blaze.wet(to.x, to.y, 1.5, dt)
## The hoses, on the ground from the engine to each of them.
func _lay(m: Hoses) -> void:
	while m.hoses.size() < m.crew.size():
		var o := MeshInstance3D.new()
		var tint := Color("c9b25a").srgb_to_linear()
		o.material_override = Materials.shader("part", { "tint": Vector3(tint.r, tint.g, tint.b), "rough": 0.9 })
		Game.fx.add_child(o); m.hoses.append(o)
	while m.hoses.size() > m.crew.size(): m.hoses.pop_back().queue_free()
	var c := m.van.car
	for i in m.crew.size():
		var o := m.crew[i].officer
		var a := _place(c, -c.L * 0.25, (c.W / 2.0 + 0.1) * (1.0 if i % 2 == 0 else -1.0))
		var b := Vector2(o.x, o.y) + Vector2.from_angle(o.yaw) * 0.45 * Game.size
		var side := (b - a).orthogonal().normalized() * minf(1.4, a.distance_to(b) * 0.12)
		var pts := PackedVector3Array()
		for j in 15:
			var t := j / 14.0
			var q := a.lerp(b, t) + side * sin(t * TAU * 1.2)
			var g := Game.map.height(q.x, q.y, c.h + (o.h - c.h) * t, 1.5)
			var h := (o.h if is_nan(g) else g) + 0.05
			if j == 0: h = c.h + 0.9
			elif j == 13: h = o.h + 0.5 * Game.size
			elif j == 14: h = o.h + 1.2 * Game.size
			pts.append(World.to_godot(q.x, q.y, h))
		m.hoses[i].mesh = _tube(pts, 0.045)
static func _tube(pts: PackedVector3Array, r: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in pts.size():
		var along := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := along.cross(Vector3.UP)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		var y := x.cross(along)
		for k in 6: var u := x * cos(k * TAU / 5.0) + y * sin(k * TAU / 5.0); v.append(pts[i] + u * r); n.append(u)
		if i: for k in 5: var q := i * 6 + k; idx.append_array([q - 6, q - 5, q, q - 5, q + 1, q])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
