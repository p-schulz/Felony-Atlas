class_name Vans
extends Node3D
## By day an armoured van goes from bank to bank. It stops for whoever stops it, and what is inside
## falls out once enough of it is bent.

const HP := 700.0
const OPEN := 0.45                 # share of it that has to go before the doors do
const BAGS := 5
const WAIT := 14.0                 # s at a bank

var van: Classic.Unit
var bags: Array[Dictionary] = []   # { x, y, h, n, node }
var _next := 50.0
var _stop := 0.0
var _banks: Array[Vector2] = []
var _i := 0
var _known := false
var _mesh: ArrayMesh

func clear() -> void:
	for b in bags: b.node.queue_free()
	bags.clear(); van = null; _banks.clear(); _next = randf_range(40.0, 120.0)
## Where money is; without a map that knows banks, the businesses.
static func banks() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Dictionary in Game.atlas.of("bank"): out.append(Vector2(q.x, q.y))
	if out.size() < 2: for q in Game.places.list: if q.kind in ["firm", "medic"]: out.append(Vector2(q.x, q.y))
	return out
func send() -> bool:
	var p := Game.player
	var far := Game.jobs.lanes().filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d > 110.0 and d < 230.0 and Game.map.nav_free(q.x, q.y))
	_banks = banks()
	if far.is_empty() or _banks.is_empty(): return false
	var q: Dictionary = far[randi() % far.size()]
	var k := Game.classic
	var u := Classic.Unit.new()
	u.car = Game.new_car("van", q.x, q.y, q.h, q.yaw, 0x2f5d50, -5000 - k._next); k._next += 1
	u.car.hp = HP
	u.driver = PlayerBody.new(Game.map, q.x, q.y, q.yaw)
	u.driver.enter(u.car); u.driver.crash = Game.crash
	u.side_of = "guards"; u.pace = 9.5
	var here := Vector2(p.x, p.y)
	_banks.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(here) < b.distance_squared_to(here))
	_banks = _banks.slice(0, 4); _i = randi() % _banks.size()
	_aim(u); _stop = 0.0; _known = false
	k.others.append(u); van = u
	return true
func _aim(u: Classic.Unit) -> void:
	var b := _banks[_i % _banks.size()]
	var l := Game.jobs.near_lane(b.x, b.y, 70.0)
	u.to = Vector2(l.x, l.y) if l else b; u.path.clear()
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	_pick(p)
	if van == null:
		_next -= dt
		if _next > 0.0 or not k.on or k.level() > 1 or Game.jobs.state == "active" or Atlas.weekday() > 5 or Game.world.hour < 8.0 or Game.world.hour > 18.0: return
		_next = randf_range(20.0, 40.0)
		send(); return
	var c := van.car
	var d := Vector2(c.x - p.x, c.y - p.y).length()
	if d > 420.0 or van not in k.others:
		# Blown up: some of it burnt.
		if van not in k.others and c.wreck: _spill(c, 3)
		k.others.erase(van); van = null; _next = randf_range(150.0, 300.0); return
	if not _known and d < 60.0:
		_known = true
		Bus.say("tipster", "Green van, two guards, regular route. I am only describing it.")
	if c.hp < HP * (1.0 - OPEN): _burst(); return
	if _stop > 0.0:
		_stop -= dt
		if _stop <= 0.0: _i += 1; _aim(van)
		return
	if Vector2(c.x, c.y).distance_to(van.to) < 9.0: _stop = WAIT
func _burst() -> void:
	var k := Game.classic
	var c := van.car
	k.others.erase(van); van = null; _next = randf_range(200.0, 400.0)
	c.loose = true; c.v = 0.0; c.lights_off = true
	Game.parked.add(c)
	_spill(c, BAGS)
	Game.sound.play("crash_2", c.x, c.y, c.h + 1.0, 0.0)
	for s: float in [1.0, -1.0]:
		var at := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw + PI / 2 * s) * (c.W / 2 + 0.7)
		if Game.map.blocked(at.x, at.y, c.h): continue
		var g := k.add_gang("guards", at.x, at.y, c.h, 0x24433a, "pistol")
		g.awake = true
	k.crime("robbery", c.x, c.y); k.heat = maxf(k.heat, 2.0)
	Game.feats.note("van")
	Bus.banner.emit(Lang.t("Open"), Lang.t("The doors gave way before the guards did"), "good")
func _spill(c: CarBody, n: int) -> void:
	for i in n:
		for tries in 10:
			var at := Vector2(c.x, c.y) - Vector2.from_angle(c.yaw + randf_range(-0.7, 0.7)) * (c.L / 2 + randf_range(0.6, 4.0))
			var h := Game.map.height(at.x, at.y, c.h + 0.3, 0.6)
			if is_nan(h) or Game.map.blocked(at.x, at.y, h) or Game.map.wet(at.x, at.y) == 1: continue
			drop(at.x, at.y, h, roundi(randf_range(18.0, 45.0)) * 10); break
func drop(x: float, y: float, h: float, n: int, stays := false) -> void:
	var o := MeshInstance3D.new()
	if _mesh == null: _mesh = _bag()
	o.mesh = _mesh; o.position = World.to_godot(x, y, h); o.rotation.y = randf() * TAU; o.scale = Vector3.ONE * 1.25 * Game.size
	add_child(o)
	bags.append({ "x": x, "y": y, "h": h, "n": n, "node": o, "stays": stays })
## A tied sack with a mark on it.
static func _bag() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector3(0, 0.2, 0), 0.23, 0.4, "b59a62"], [Vector3(0, 0.44, 0), 0.09, 0.14, "8a713e"], [Vector3(0, 0.53, 0), 0.14, 0.12, "b59a62"], [Vector3(0, 0.22, 0.0), 0.236, 0.12, "2f6b3c"]]:
		var m := SphereMesh.new()
		m.radius = q[1]; m.height = q[2]; m.radial_segments = 10; m.rings = 6
		var a := m.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(str(q[3])).srgb_to_linear()); st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + q[0])
	st.set_material(Game.world.mats.wet(Materials.shader("mast", { "class_colour": Game.world.mats.class_colour("furniture") })))
	return st.commit()
func _pick(p: PlayerBody) -> void:
	for b: Dictionary in bags.duplicate():
		var d := Vector2(b.x - p.x, b.y - p.y).length()
		if d > 300.0 and not b.stays: b.node.queue_free(); bags.erase(b); continue
		if d > (1.3 if p.mode == PlayerBody.FOOT else p.car.W / 2 + 0.6) or absf(b.h - p.h) > 1.5 or p.speed() > 6.0 or Game.classic.frozen(): continue
		Game.money += b.n; Game.save.due = true
		Bus.note.emit("+" + Game.money_text(b.n))
		Game.sound.play("pickup", b.x, b.y, b.h + 0.5, -3.0)
		b.node.queue_free(); bags.erase(b)
