class_name Sandbox extends Node3D
## The ragdoll test site: crash test dummies on a square of their own, tools to knock them over,
## and knobs for what holds a body together. No police, no damage, nothing is saved or counted.
## Those who fall get up by themselves, and there are boxes and stairs to fall over.
## The ground: tools/make-test-site.mjs. The menu page: StartMenu._sandbox_rows.

const MAP := "test-site"
const TOOLS := { "grab": "GRAB", "shove": "SHOVE", "car": "CAR", "blast": "BLAST", "drop": "DROP", "weapon": "WEAPONS" }
const USUAL := { "shove": 1.5, "car": 30, "dummies": 9, "again": 1, "slow": 100, "balance": 100, "muscle": 100, "gravity": 100, "boxes": true, "walkers": true, "deeds": false, "joints": true, "weight": true, "bones": false }
const YELLOW := 0xe8b91c
const LANES := [[1.35, 2], [1.35, 1], [4.6, 2], [4.6, 1]]      # the walkers: m/s, and how (Person.motion): 2 after the clips, 1 by formula
const SHOWN: Array[int] = [Deed.TALK, Deed.ARMS, Deed.NO, Deed.YES, Deed.PHONE, Deed.DANCE, Deed.FIX, Deed.PICK_UP, Deed.GATHER, Deed.USE, Deed.OPEN, Deed.EAT, Deed.HIT_CHEST, Deed.HIT_HEAD, Deed.ROLL]
const LANE := 13.0                 # m to and fro
const BONES: Array[int] = [0, 1, 0, 2, 1, 2, 3, 4, 1, 3, 2, 4, 1, 5, 2, 6, 5, 7, 6, 8, 3, 9, 4, 10, 9, 11, 10, 12]      # pairs of joints (Joint in ragdoll.h)
const EXTRAS := 12                 # dropped from above, at a time
const CARS := 5
const AT := Vector2(-22.0, 0.0)   # where the player starts, the dummies ahead: clear of the phone booth

class Dummy extends RefCounted:
	var ped: PedBody
	var home := Vector4.ZERO       # x, y, h, yaw
	var extra := false             # has no place of its own
	var reels := false
	var t := 0.0                   # s lying still
	var back := false              # gets up
	var deed := -1                 # what they show, and for how long already
	var show := 0.0
	var lane := -1                 # goes to and fro there (LANES)
	var way := 0.0                 # m gone

## A wooden box; OsmLoose moves it.
class Box extends RefCounted:
	var id := 0
	var x := 0.0
	var y := 0.0
	var h := 0.0
	var kg := 0.0

var on := false
var tool := "grab"
var v := USUAL.duplicate()
var dummies: Array[Dummy] = []
var boxes: Array[Box] = []
var _cars: Array[Dictionary] = []  # { car, t }
var _held: Dummy = null
var _box: Box = null               # the box in the hand
var _joint := 0
var _grip := 0.0                   # s until the hand opens, unless fire is still pressed
var _id := 70000
var _mesh := ImmediateMesh.new()

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.no_depth_test = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.render_priority = 20
	m.material_override = mat
	add_child(m)

# ---------- opening and closing ----------
func begin() -> void:
	on = true; tool = "grab"
	Game.jobs.state = "idle"; Game.jobs._cool = INF           # nobody rings
	Game.classic.on = true
	for id: String in Weapons.LIST: if id not in Weapons.SEASONAL: Game.weapons.give(id, 999)
	tuned(); place()
	Game.player.stand(AT.x, AT.y, _ground(AT, 0.0), PI / 2)
	Game.main.snap_camera()
	Bus.said.emit([{ "who": "phone", "text": tr("Welcome to the test site. The people in yellow are paid for this. %s: the next tool. %s: everyone back on their feet.") % [Signs.hint("weapon_next", JOY_BUTTON_RIGHT_SHOULDER), Signs.hint("duty", JOY_BUTTON_RIGHT_SHOULDER)] },
		{ "who": "phone", "text": "Gravity, muscles, joints and slow motion are in the menu." }], true)
func clear() -> void:
	if on: PedBody.tune({})
	on = false; v = USUAL.duplicate()
	dummies.clear(); boxes.clear(); _cars.clear(); _held = null; _box = null; _grip = 0.0
	_mesh.clear_surfaces()
func tuned() -> void: PedBody.tune({ "gravity": v.gravity / 100.0, "muscle": v.muscle / 100.0, "balance": v.balance / 100.0, "joints": v.joints, "weight": v.weight })
func put(key: String, value: Variant) -> void:
	v[key] = value
	tuned()
	if key in ["dummies", "boxes", "walkers"]: place()

func _dummy(at: Vector4) -> Dummy:
	var d := Dummy.new()
	d.home = at
	_stand(d)
	dummies.append(d)
	return d
func _stand(d: Dummy) -> void:
	var o := PedBody.new()
	_id += 1
	o.id = _id; o.size = Game.size; o.scale = 1.0; o.shirt_hex = YELLOW; o.state = 1
	o.place(d.home.x, d.home.y, d.home.z, d.home.w)
	d.ped = o; d.t = 0.0; d.reels = false; d.back = false
## Everyone where they belong.
func place() -> void:
	dummies.clear(); _held = null; _box = null
	Game.classic.worn.clear()
	Game.fx.loose.clear(); boxes.clear()
	if v.boxes: _put_boxes()
	for q in _cars: Game.parked.erase(q.car)
	_cars.clear()
	var n: int = v.dummies
	var cols := ceili(sqrt(n))
	for i in n:
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		_at(AT.x + (i % cols - (in_row - 1) / 2.0) * 2.4, AT.y + 7.0 + row * 2.4, 0.0, -PI / 2)
	# Two at the top of the stairs, one on each side.
	for q: Array in [[-31.4, 26.0, PI], [-14.6, 26.0, 0.0]]: _at(q[0], q[1], 7.0, q[2])
	# Beside each other, so that one sees the difference.
	if v.walkers: for i in LANES.size():
		_at(AT.x - LANE / 2.0, AT.y - 4.0 - 1.5 * i, 0.0, 0.0)
		var d: Dummy = dummies.back()
		d.lane = i; d.ped.id = 70004 + i / 2; d.ped.motion = LANES[i][1]; d.ped.shirt_hex = 0x3f8f4a if LANES[i][1] == 2 else 0x7d8288
func _walk(d: Dummy, dt: float) -> void:
	var o := d.ped
	var speed: float = LANES[d.lane][0]
	# Whoever was knocked over goes on from there.
	var due := d.home.x + (LANE * 2.0 - d.way if d.way > LANE else d.way)
	if absf(o.x - due) > 0.5: d.way = clampf(o.x - d.home.x, 0.0, LANE)
	d.way = fmod(d.way + speed * dt, LANE * 2.0)
	var back := d.way > LANE
	var x := d.home.x + (LANE * 2.0 - d.way if back else d.way)
	o.state = 0; o.pace = clampf((speed - 2.0) / 2.5, 0.0, 1.0); o.gait += speed * dt * PedBody.stride(o.pace, o.motion) / o.size
	var y := move_toward(o.y, d.home.y, dt * 0.7)
	var g := Game.map.height(x, y, o.h, 0.6)
	o.place(x, y, o.h if is_nan(g) else g, lerp_angle(o.yaw, PI if back else 0.0, minf(1.0, dt * 12.0)))
func _at(x: float, y: float, from: float, yaw: float) -> void:
	var h := Game.map.height(x, y, from, 1.0)
	if not is_nan(h): _dummy(Vector4(x, y, h, yaw))

# ---------- tools ----------
func next(by: int) -> void:
	# The tools, then every weapon.
	var all: Array[String] = []
	for id: String in TOOLS: if id != "weapon": all.append(id)
	all.append_array(Game.weapons.owned())
	choose(all[posmod(all.find(Game.weapons.current if tool == "weapon" else tool) + by, all.size())])
func choose(id: String) -> void:
	_let_go()
	if TOOLS.has(id): tool = id; Game.sound.ui("click", -10.0); Bus.note.emit(label())
	else: tool = "weapon"; Game.weapons.select(id)
func label() -> String:
	match tool:
		"shove": return tr("SHOVE") + "  %s M/S" % v.shove
		"car": return tr("CAR") + "  %d KM/H" % v.car
		"weapon": return Game.weapons.label()
	return tr(TOOLS[tool])

## Fire is pressed. False: the weapon in the hand is meant.
func fire() -> bool:
	if tool == "weapon": return false
	var p := Game.player
	var aim := _aim()
	if tool == "grab":
		_grip = 0.12
		if _held == null and _box == null: _take()
		return true
	Game.classic.cool = 0.4
	match tool:
		"shove":
			var got := _pick()
			if got: shove(got[0], Vector2(got[0].ped.x - p.x, got[0].ped.y - p.y), v.shove)
		"car": _car(aim)
		"blast":
			var h := _ground(aim, p.h)
			Game.fx.explosion(aim.x, aim.y, h, 1.0); Game.classic.blast(aim.x, aim.y, h, 6.0, 0.0, null)
		"drop":
			var old := dummies.filter(func(q: Dummy) -> bool: return q.extra)
			if old.size() >= EXTRAS: dummies.erase(old[0])
			var d := _dummy(Vector4(aim.x, aim.y, _ground(aim, p.h) + 9.0, randf() * TAU))
			d.extra = true
			d.ped.go_limp(Vector3.ZERO, Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), 0.0), randf_range(0.2, 1.6))
	return true
func _aim() -> Vector2:
	var p := Game.player
	return Game.classic.aim if Game.classic.aim != Vector2.INF else Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * 6.0
func _ground(at: Vector2, near: float) -> float:
	var h := Game.map.height(at.x, at.y, near, 1.2)
	return near if is_nan(h) else h
## Who is under the crosshair, and which joint: [Dummy, joint], or nothing. Without a crosshair the
## nearest one ahead.
func _pick(with_boxes := false) -> Array:
	var p := Game.player
	var camera: Camera3D = Game.main.camera
	var cross: Vector2 = Game.main.hud.cross
	var best := 90.0 if cross != Vector2.INF else 9.0
	var out: Array = []
	for d in dummies:
		var o := d.ped
		if cross == Vector2.INF:
			var to := Vector2(o.x - p.x, o.y - p.y)
			if to.length() < best and absf(o.h - p.h) < 3.0 and absf(angle_difference(p.yaw, to.angle())) < 0.8: best = to.length(); out = [d, 1]
			continue
		var at := o.bones()
		# Standing dummies have no joints yet: head, shoulder, hip and foot will do.
		if at.is_empty(): for q: Array in [[0, 1.63], [1, 1.4], [3, 0.92], [11, 0.1]]: at.resize(13); at[q[0]] = Vector3(o.x, o.y, o.h + q[1] * o.size)
		for i in 13:
			if at[i] == Vector3.ZERO: continue
			var s := World.to_godot(at[i].x, at[i].y, at[i].z)
			if camera.is_position_behind(s): continue
			var far := camera.unproject_position(s).distance_to(cross)
			if far < best: best = far; out = [d, i]
	if with_boxes: for b in boxes:
		var near := best
		if cross == Vector2.INF:
			var to := Vector2(b.x - p.x, b.y - p.y)
			if absf(b.h - p.h) > 3.0 or absf(angle_difference(p.yaw, to.angle())) > 0.8: continue
			near = to.length()
		else:
			var s := World.to_godot(b.x, b.y, b.h)
			if camera.is_position_behind(s): continue
			near = camera.unproject_position(s).distance_to(cross)
		if near < best: best = near; out = [b, 0]
	return out
func _take() -> void:
	var got := _pick(true)
	if got.is_empty(): return
	if got[0] is Box: _box = got[0]; Game.sound.ui("click", -10.0); return
	_held = got[0]; _joint = got[1]
	if not _held.ped.is_limp(): _held.ped.go_limp(Vector3.ZERO, Vector3.ZERO, 1.0)
	_held.reels = false; _held.t = 0.0
	Game.sound.ui("click", -10.0)
func _let_go() -> void:
	if _held: _held.ped.pull(-1, Vector3.ZERO)
	_held = null; _box = null

## By hand: as in the city, but nobody is ever down for good.
func blow(d: Dummy, kind: String, fx: float, fy: float) -> void:
	var b: Array = Classic.BLOWS[kind]
	var k := Game.classic
	var had := k.weariness(d.ped)
	k.worn[d.ped.id] = [had + b[0], k._t]
	if b[0] > 0.0 and had + b[0] >= Classic.stamina(d.ped): k.worn.erase(d.ped.id); hit(d, fx, fy, 1.0, b[2]); return
	shove(d, Vector2(d.ped.x - fx, d.ped.y - fy), b[1] * randf_range(0.85, 1.15), b[2])
## A stack, a wall and a few to fall over: x, y, h, size, kg.
func _put_boxes() -> void:
	var s := Game.size
	var l: Array = []
	for row in 3: for i in 3 - row: l.append([-32.0 + (i + row * 0.5) * 0.86, 8.0, row * 0.8, 0.8, 18.0])
	for row in 4: for i in 4: l.append([-13.0, 5.5 + i * 0.64, row * 0.6, 0.6, 8.0])
	for i in 4: l.append([-25.0 + i * 2.0, 15.4, 0.0, 0.42, 14.0])
	for q: Array in [[-29.5, 3.5, 0.0, 1.1, 45.0], [-16.0, 2.5, 0.0, 1.1, 45.0], [-34.5, 23.8, 0.0, 0.6, 8.0], [-24.0, 26.8, 6.0, 0.6, 8.0], [-22.0, 25.6, 6.0, 0.8, 18.0]]: l.append(q)
	for q: Array in l:
		var g := Game.map.height(q[0], q[1], q[2] + 0.5 if q[2] > 5.0 else 0.0, 1.2)
		if is_nan(g): continue
		var b := Box.new()
		b.kg = q[4]; b.x = q[0]; b.y = q[1]; b.h = g + ((q[2] if q[2] < 5.0 else 0.0) + q[3] * 0.5) * s
		b.id = Game.fx.loose.put_box(Vector3(b.x, b.y, b.h - q[3] * 0.5 * s), 0.0, Vector3.ONE * q[3] * s, q[4])
		boxes.append(b)
func knock(b: Box, v: Vector2, h: float) -> void: Game.fx.loose.sim.hit(b.id, Vector3(b.x - v.normalized().x * 0.2, b.y - v.normalized().y * 0.2, minf(h, b.h + 0.2)), Vector3(v.x, v.y, v.length() * 0.25), 40.0)

## A push of so many m/s: they keep their balance or they do not.
func shove(d: Dummy, away: Vector2, speed: float, at_h := 1.2, up := 0.0) -> void:
	var u := (away.normalized() if away.length() > 0.05 else Vector2.from_angle(Game.player.yaw)) * speed
	d.t = 0.0
	if d.ped.is_limp(): d.ped.hit(Vector3(u.x, u.y, up), at_h, INF)
	else: d.ped.go_limp(Vector3.ZERO, Vector3(u.x, u.y, up), at_h, INF); d.reels = true
	Game.sound.play("punch", d.ped.x, d.ped.y, d.ped.h + 1.0, -6.0)
## As hard as a blow of this power throws people in the city.
func hit(d: Dummy, fx: float, fy: float, power: float, at_h := 1.2) -> void:
	var away := Vector2(d.ped.x - fx, d.ped.y - fy)
	var k := minf(power, 3.2)
	if power < 0.8: shove(d, away, k * 3.0, at_h); return
	var u := away.normalized() * k * 5.5
	var push := Vector3(u.x, u.y, 0.6 + k * 1.7)
	d.t = 0.0; d.reels = false
	if d.ped.is_limp(): d.ped.hit(push, at_h)
	else: d.ped.go_limp(Vector3.ZERO, push, at_h)
	Game.sound.play("body", d.ped.x, d.ped.y, d.ped.h + 0.5, -4.0)
func blast(x: float, y: float, h: float, r: float) -> void:
	for d in dummies:
		var far := Vector2(d.ped.x - x, d.ped.y - y).length()
		if absf(d.ped.h - h) > r or far > r * 1.6: continue
		if far > r: shove(d, Vector2(d.ped.x - x, d.ped.y - y), 1.2)
		else: hit(d, x, y, 1.5 * (1.2 - 0.6 * far / r))
## A car without a driver comes from the side.
func _car(at: Vector2) -> void:
	var p := Game.player
	var side := (at - Vector2(p.x, p.y)).normalized().orthogonal()
	if side == Vector2.ZERO: side = Vector2.RIGHT
	for u: Vector2 in [side, -side]:
		var from := at - u * 11.0
		var h := _ground(from, p.h)
		if Game.map.blocked(from.x, from.y, h): continue
		var c := Game.new_car("car", from.x, from.y, h, u.angle(), [0xb3202a, 0x2a5fb0, 0xd8d8d4, 0x3a3d42].pick_random(), -60000 - _id)
		_id += 1
		c.lights_off = true; c.loose = true
		Game.parked.add(c); Game.crash.kick(c, u * (v.car / 3.6), 0.0)
		_cars.append({ "car": c, "t": 0.0 })
		Game.sound.horn(c)
		break
	while _cars.size() > CARS: Game.parked.erase(_cars.pop_front().car)

# ---------- frame ----------
func update(dt: float) -> void:
	if not on: return
	var p := Game.player
	Game.classic.health = 100.0
	_grip -= dt / maxf(0.05, v.slow / 100.0)
	if (_held or _box) and _grip <= 0.0: _let_go()
	for b in boxes:
		var at := Game.fx.loose.sim.transform(b.id).origin
		b.x = at.x; b.y = -at.z; b.h = at.y
	if _box:
		var to := _aim() if Game.classic.aim != Vector2.INF else Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * 1.8
		Game.fx.loose.sim.pull(_box.id, Vector3(to.x, to.y, _ground(to, p.h) + 1.5 * Game.size))
	# A box that comes flying.
	var f := Game.fx.loose.sim.flying(2.0)
	for i in range(0, f.size(), 6): for d in dummies:
		if d.ped.is_limp() or absf(d.ped.x - f[i]) > 0.7 or absf(d.ped.y - f[i + 1]) > 0.7 or f[i + 2] < d.ped.h or f[i + 2] > d.ped.h + 1.9: continue
		shove(d, Vector2(f[i + 3], f[i + 4]), Vector2(f[i + 3], f[i + 4]).length() * f[i + 5] / (f[i + 5] + 40.0) + 0.3, clampf(f[i + 2] - d.ped.h, 0.4, 1.5))
	if _held:
		var at := _aim() if Game.classic.aim != Vector2.INF else Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * 1.6
		_held.ped.pull(_joint, Vector3(at.x, at.y, _ground(at, p.h) + 1.75 * Game.size))
	for q: Dictionary in _cars.duplicate():
		q.t += dt
		if q.t > 9.0 and p.car != q.car and not q.car.used: Game.parked.erase(q.car); _cars.erase(q)
	var fast: Array = Game.crash.bodies.map(func(m: Crash.Moving) -> Array: return [m.car, m.v])
	if p.mode == PlayerBody.CAR: fast.append([p.car, Vector2(p.vx, p.vy)])
	for d: Dummy in dummies.duplicate(): _step(d, dt, fast)
	_draw_bones()
func _step(d: Dummy, dt: float, fast: Array) -> void:
	var o := d.ped
	if not o.is_limp():
		for q: Array in fast:
			var sp: float = q[1].length()
			if sp < 0.8 or absf(q[0].h - o.h) > 1.5 or q[0].distance_to_point(o.x, o.y) > 0.25: continue
			if sp > 4.0: hit(d, o.x - q[1].x, o.y - q[1].y, sp / 7.0, 0.5)
			else: shove(d, q[1], minf(0.9, sp * 0.3), 0.7)
			return
		if d.lane >= 0: _walk(d, dt)
		elif v.deeds:
			# Everything they can, each somewhere else in the list.
			d.show += dt
			if Deed.of(o) == 0 or d.show > 3.6: d.show = 0.0; d.deed = (d.deed + 1) % SHOWN.size(); Deed.play(o, SHOWN[(d.deed + o.id * 5) % SHOWN.size()])
		elif d.deed >= 0: d.deed = -1; Deed.play(o, Deed.NONE)
		return
	var near := Game.boxes_near(o.x, o.y, 9.0, null)
	if d.reels or d.back:
		var state := o.step_reel(dt, Game.map, near)
		if state == 1 or state == 2: d.reels = false; d.back = false; d.t = 0.0
		return
	if o.step_limp(dt, Game.map, near) or v.again == 0 or d == _held: return
	d.t += dt
	if d.extra:
		o.scale = clampf(v.again + 1.0 - d.t, 0.0, 1.0)
		if d.t > v.again + 1.0: dummies.erase(d)
	# Where they lie, by themselves.
	elif d.t > v.again: d.back = o.rise(Game.map)

## What the solver sees: joints and sticks; of someone who reels the weight (white) and where it
## would come to rest: green as long as the feet are near, red when a step is due.
func _draw_bones() -> void:
	_mesh.clear_surfaces()
	if not v.bones: return
	var lines := PackedVector3Array()
	var cols := PackedColorArray()
	var eye: Vector3 = Game.main.camera.global_position
	# Ribbons that face the camera: lines are a pixel wide on every screen.
	var line := func(a: Vector3, b: Vector3, c: Color) -> void:
		var p := World.to_godot(a.x, a.y, a.z)
		var q := World.to_godot(b.x, b.y, b.z)
		var w := (q - p).cross(eye - p).normalized() * clampf(eye.distance_to(p) * 0.0016, 0.008, 0.06)
		lines.append_array([p - w, p + w, q + w, p - w, q + w, q - w])
		for i in 6: cols.append(c)
	for d in dummies:
		var q := d.ped.bones()
		if q.is_empty(): continue
		var tint := Color("5ad0ff") if q.size() > 13 else Color("ff8a3a")
		for i in range(0, BONES.size(), 2): line.call(q[BONES[i]], q[BONES[i + 1]], tint)
		if q.size() < 17: continue
		var under := Vector3(q[13].x, q[13].y, q[14].z)
		var mid := Geometry2D.get_closest_point_to_segment(Vector2(q[14].x, q[14].y), Vector2(q[15].x, q[15].y), Vector2(q[16].x, q[16].y))
		var c := Color("6fd36f") if mid.distance_to(Vector2(q[14].x, q[14].y)) < 0.12 * Game.size else Color("ff4a3a")
		line.call(q[13], under, Color.WHITE); line.call(under, q[14], c)
		for i in 12: line.call(q[14] + Vector3(cos(i * TAU / 12), sin(i * TAU / 12), 0.0) * 0.12, q[14] + Vector3(cos((i + 1) * TAU / 12), sin((i + 1) * TAU / 12), 0.0) * 0.12, c)
	if lines.is_empty(): return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in lines.size(): _mesh.surface_set_color(cols[i]); _mesh.surface_add_vertex(lines[i])
	_mesh.surface_end()
