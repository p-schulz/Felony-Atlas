class_name Events
extends Node3D
## A street belongs to people for a day: a festival, a flea market, a demonstration, or a building
## site. The traffic finds another way. Whoever walks in the crowd is hard to make out for the
## police; whoever drives through it is not.

const KINDS := {
	"festival": { "name": "Street festival", "from": 11.0, "to": 23.5, "crowd": 22, "color": 0xff8ad0, "text": "Stalls, lights, and no cars." },
	"market": { "name": "Flea market", "from": 7.0, "to": 16.0, "crowd": 18, "color": 0xffc060, "text": "Everything here belonged to someone once. Some of it recently." },
	"demo": { "name": "Demonstration", "from": 13.0, "to": 19.0, "crowd": 30, "color": 0xff6a5a, "text": "They are against it. A good place not to be recognised." },
	"works": { "name": "Roadworks", "from": 0.0, "to": 24.0, "crowd": 3, "color": 0xffa02a, "text": "Until further notice, says the sign from last year." } }
const CROWD := 14.0                # m around someone of them

var kind := ""
var at := Vector3.ZERO
var street := ""
var line := PackedVector2Array()   # the closed piece
var people: Array[Classic.Unit] = []
var props: Array[Dictionary] = []  # { node, body, light, gone, v, spin }
var _wait := 6.0
var _told := false
var _scared := 0.0
var _day := -1
var _places: Array[Dictionary] = []
var _lamps: Array[OmniLight3D] = []
var _meshes := {}
var towed: Array[CarBody] = []       # no parking today; back afterwards
var _count := 0.0
var _listen := 6.0
var _jams := 0

func clear() -> void: end(); _wait = 6.0; _day = -1
func end() -> void:
	for q in props: q.node.queue_free()
	for l in _lamps: l.queue_free()
	for q in _places:
		Game.places.list.erase(q)
		if Game.places._nodes.has(q.id): Game.places._nodes[q.id].queue_free(); Game.places._nodes.erase(q.id)
	for c in towed: Game.parked.add(c)
	towed.clear()
	if Game.classic: for u in people: Game.classic.others.erase(u)
	if Game.traffic: Game.traffic.open_streets()
	props.clear(); people.clear(); _places.clear(); _lamps.clear(); line.clear(); kind = ""; street = ""
## What is on today; the same for a day of a world.
static func today() -> String:
	var r := hash([Game.world.day, Game.places.list.size(), 77]) % 100
	match Atlas.weekday():
		5: return "market" if r < 60 else "demo"
		6: return "festival" if r < 75 else "market"
		_: return "works" if r < 45 else "demo" if r < 60 else "festival" if r < 70 and Atlas.weekday() == 4 else ""
func due() -> bool: return kind != "" and Game.world.hour >= KINDS[kind].from and Game.world.hour < KINDS[kind].to
func update(dt: float) -> void:
	_news(dt)
	var p := Game.player
	_wait -= dt
	if kind == "":
		if _wait > 0.0: return
		_wait = 15.0
		var k := today()
		if k == "" or _day == Game.world.day or Game.jobs.state == "active" or Game.classic.level() > 1: return
		if Game.world.hour < KINDS[k].from or Game.world.hour > KINDS[k].to - 1.5: return
		if start(k): _day = Game.world.day
		return
	var d := Vector2(at.x - p.x, at.y - p.y).length()
	if not due() and d > 90.0 or d > 700.0: end(); _wait = 30.0; return
	if not _told and d < 170.0:
		_told = true
		Bus.note.emit(Lang.t(KINDS[kind].name) + (": " + Lang.t("%s is closed") % street if street else ""))
	_move(dt)
	_crowd(dt)
	var dark := Game.world.night > 0.4
	for l in _lamps: l.visible = dark and d < 140.0
## Standing traffic is on the radio, and in the paper.
func _news(dt: float) -> void:
	_listen -= dt
	if _listen > 0.0 or Game.traffic == null: return
	_listen = 6.0
	var j: Array = Game.traffic.jams(0.6)
	if j.size() < 5: _jams = 0; return
	if j.size() < _jams + 5: return
	if _jams == 0:
		var l: PackedVector2Array = j[0].line
		var name := News._street(l[0].x, l[0].y)
		Bus.note.emit(Lang.t("Traffic news: nothing moves on %s.") % name)
	_jams = j.size()
	Game.feats.note("jam")
func start(k: String, near := 90.0, far := 420.0) -> bool:
	if Game.traffic == null: return false
	var p := Game.player
	var ok := Game.jobs.lanes().filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d > near and d < far and q.h < 1.5)
	for tries in 40:
		if ok.is_empty(): return false
		var q: Dictionary = ok[randi() % ok.size()]
		var c: Dictionary = Game.traffic.close_street(q.x, q.y, 38.0, 170.0)
		if c.is_empty(): continue
		kind = k; line = c.line; street = q.name; _told = false; _scared = 0.0; people.clear()
		var m := line[line.size() / 2]
		at = Vector3(m.x, m.y, q.h)
		_furnish(c.gates)
		return true
	return false
## A point of the closed street, s metres along and off to the side; empty: something is there.
func _spot(s: float, off: float, r := 0.7) -> Dictionary:
	for i in line.size() - 1:
		var l := line[i].distance_to(line[i + 1])
		if s > l: s -= l; continue
		var dir := (line[i + 1] - line[i]) / maxf(l, 0.01)
		var q := line[i] + dir * s + dir.orthogonal() * off
		var h := Game.map.height(q.x, q.y, at.z, 2.0)
		if is_nan(h) or Game.map.blocked(q.x, q.y, h): return {}
		for c: CarBody in Game.parked.near(q.x, q.y, 9.0): if c.distance_to_point(q.x, q.y) < r: return {}
		for o in props: if Vector2(o.body.x - q.x, o.body.y - q.y).length() < r + o.body.L * 0.5: return {}
		return { "x": q.x, "y": q.y, "h": h, "yaw": dir.angle() }
	return {}
func _furnish(gates: Array) -> void:
	for g: Dictionary in gates: _put("barrier", g.x, g.y, g.h, g.yaw)
	var len := 0.0
	for i in line.size() - 1: len += line[i].distance_to(line[i + 1])
	var crowd: int = roundi(KINDS[kind].crowd * clampf(len / 70.0, 0.6, 1.3) * (0.6 if Settings.light else 1.0))
	if kind in ["festival", "market"]:
		for c: CarBody in Game.parked.near(at.x, at.y, len / 2.0 + 20.0):
			if not c.curb or c.used or c.wreck: continue
			for i in line.size() - 1:
				if Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), line[i], line[i + 1]).distance_to(Vector2(c.x, c.y)) < 6.0: towed.append(c); Game.parked.erase(c); break
		var s := 7.0
		var i := 0
		while s < len - 6.0:
			for side: float in [-2.9, 2.9]:
				var q := _spot(s, side, 1.4)
				if q.is_empty(): continue
				_put("stall_%d" % (i % 3), q.x, q.y, q.h, q.yaw + (PI if side > 0.0 else 0.0))
				# In front of some of them something can be bought.
				var f := _spot(s, side * 0.42, 0.3)
				if f and _places.size() < 3: _places.append({ "id": "event:%d:%d" % [Game.world.day, i], "kind": "trader" if kind == "market" and i % 2 else "food", "x": f.x, "y": f.y, "h": f.h, "yaw": 0.0, "word": "KEBAB" if i % 2 else "PIZZA", "price": 0, "name": Lang.t(KINDS[kind].name) })
				i += 1
			s += 6.5
		Game.places.list.append_array(_places)
		for j in 3:
			var l := OmniLight3D.new()
			var q := _spot(len * (j + 0.5) / 3.0, 0.0, 0.0)
			if q.is_empty(): continue
			l.position = World.to_godot(q.x, q.y, q.h + 4.0); l.omni_range = 13.0; l.light_energy = 3.0; l.light_color = Color("ffb060")
			add_child(l); _lamps.append(l)
	elif kind == "works":
		for s in range(6, int(len) - 5, 5):
			for side: float in [-3.4, 0.3]:
				var q := _spot(s, side, 0.6)
				if q: _put("cone", q.x, q.y, q.h, 0.0)
		for s: float in [0.35, 0.6]:
			var q := _spot(len * s, -1.6, 2.0)
			if q: _put("heap", q.x, q.y, q.h, q.yaw)
	for i in crowd:
		for tries in 8:
			var q := _spot(randf_range(4.0, len - 4.0), randf_range(-1.7, 1.7) if kind != "demo" else randf_range(-2.8, 2.8), 0.6)
			if q.is_empty(): continue
			var u := Game.witness.person(null, Vector3(q.x, q.y, q.h), q.yaw + (randf_range(-0.3, 0.3) if kind == "demo" else (PI / 2 if randf() < 0.5 else -PI / 2) + randf_range(-0.8, 0.8)))
			if kind == "demo": u.officer.aim = 13 if i % 9 == 4 and Weapons.arm("megaphone") else 6 if randf() < 0.3 else 7 if randf() < 0.4 else 0; if u.officer.aim == 13: Weapons.hand(u.officer, "megaphone")
			elif kind == "works":
				u.officer.shirt_hex = 0xff7a1a
				# One drills, one hammers, the others have an opinion.
				if i < 2 and Weapons.arm("drill"): Weapons.hand(u.officer, ["drill", "hammer"][i]); Deed.play(u.officer, Deed.FIX)
			else: u.officer.aim = 5 if randf() < 0.12 else 0
			people.append(u); break
func _put(what: String, x: float, y: float, h: float, yaw: float) -> void:
	var o := MeshInstance3D.new()
	if not _meshes.has(what): _meshes[what] = _build(what)
	o.mesh = _meshes[what]; o.position = World.to_godot(x, y, h); o.rotation.y = yaw
	add_child(o)
	var b := CarBody.new()
	_count += 1.0
	b.id = -60000 - int(_count); b.solid_only = true
	var s: Vector3 = { "barrier": Vector3(0.4, 2.6, 1.1), "cone": Vector3(0.35, 0.35, 0.6), "heap": Vector3(2.4, 2.0, 0.9) }.get(what, Vector3(2.5, 1.7, 2.4))
	b.L = s.x; b.W = s.y; b.H = s.z
	b.place(x, y, h, yaw)
	props.append({ "node": o, "body": b, "gone": false, "v": Vector3.ZERO, "spin": Vector3.ZERO, "t": 0.0, "what": what })
## What the traffic must not drive into, and on foot nobody walks through.
func bodies() -> Array[CarBody]:
	var out: Array[CarBody] = []
	for q in props: if not q.gone: out.append(q.body)
	return out
func stalls_near(x: float, y: float, r: float) -> Array[CarBody]:
	var out: Array[CarBody] = []
	for q in props: if not q.gone and q.what != "cone" and absf(q.body.x - x) < r and absf(q.body.y - y) < r: out.append(q.body)
	return out
## Vehicles take things along; they tumble and stay where they end up.
func _move(dt: float) -> void:
	var fast: Array[CarBody] = []
	var p := Game.player
	if p.mode == PlayerBody.CAR and not p.aloft and not p.rides: fast.append(p.car)
	for u in Game.classic.police: if u.car and Vector2(u.car.x - p.x, u.car.y - p.y).length() < 80.0: fast.append(u.car)
	for q in props:
		if q.gone:
			if q.t <= 0.0: continue
			q.t -= dt
			q.v.y -= 9.8 * dt
			var o: Node3D = q.node
			o.position += q.v * dt
			o.rotate_x(q.spin.x * dt); o.rotate_y(q.spin.y * dt); o.rotate_z(q.spin.z * dt)
			var ground: float = q.body.h + 0.12
			if o.position.y < ground: o.position.y = ground; q.v = Vector3(q.v.x * 0.55, absf(q.v.y) * 0.3, q.v.z * 0.55); q.spin *= 0.5
			continue
		var b: CarBody = q.body
		for c in fast:
			if absf(c.x - b.x) > 5.0 + c.L / 2 or absf(c.y - b.y) > 5.0 + c.L / 2 or absf(c.h - b.h) > 2.0: continue
			var mine := c == p.car
			var v := Vector2(p.vx, p.vy) if mine else Vector2.from_angle(c.yaw) * c.v
			if c.distance_to_point(b.x, b.y) > maxf(b.W, b.L) * 0.42 or v.length() < 1.0: continue
			q.gone = true; q.t = 2.2
			q.v = Vector3(v.x, 0.0, -v.y) * randf_range(0.7, 1.05) + Vector3(randf_range(-1, 1), randf_range(1.5, 3.5) + v.length() * 0.1, randf_range(-1, 1))
			q.spin = Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5))
			Game.sound.play("pole" if q.what == "barrier" else "crash_1", b.x, b.y, b.h, -5.0)
			Game.fx.sparks(b.x, b.y, b.h + 0.6, 6, 3.0)
			if mine:
				Game.feats.note("props")
				if q.what.begins_with("stall"): Game.classic.damage(c, 12.0, "impact"); p.vx *= 0.8; p.vy *= 0.8
			break
func _crowd(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	var me := Vector2(p.x, p.y)
	people = people.filter(func(u: Classic.Unit) -> bool: return u in k.others)
	if people.is_empty(): return
	var driving := p.mode == PlayerBody.CAR and p.speed() > 3.0 and not p.aloft and not p.rides
	var near := false
	for u in people:
		var d := me.distance_to(Vector2(u.officer.x, u.officer.y))
		if k.fired < 0.3 and d < 40.0 or driving and d < 15.0: near = true; break
	if near: _scared = 12.0
	_scared -= dt
	for u: Classic.Unit in people.duplicate():
		var o := u.officer
		var here := Vector2(o.x, o.y)
		if _scared > 0.0:
			o.aim = 0
			var away := (here - me).normalized()
			var i := people.find(u)
			k._step_officer(u, here + away.rotated((i % 5 - 2) * 0.35) * 12.0, dt, 4.6)
			if here.distance_to(me) > 75.0: k.others.erase(u)
		else: o.state = 1; o.pace = 0.0
## Among people a face is one of many.
func hidden() -> bool:
	var p := Game.player
	if people.size() < 8 or p.mode != PlayerBody.FOOT or _scared > 0.0: return false
	var n := 0
	for u in people: if Vector2(u.officer.x - p.x, u.officer.y - p.y).length() < CROWD: n += 1
	return n >= 6

func _build(what: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(at_: Vector3, size: Vector3, c: String, turn := 0.0) -> void:
		var m := BoxMesh.new()
		m.size = size
		var a := m.get_mesh_arrays()
		var b := Basis(Vector3.RIGHT, turn)
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(c).srgb_to_linear()); st.set_normal(b * a[Mesh.ARRAY_NORMAL][i]); st.add_vertex(b * a[Mesh.ARRAY_VERTEX][i] + at_)
	var round_ := func(at_: Vector3, r0: float, r1: float, h: float, c: String) -> void:
		var m := CylinderMesh.new()
		m.bottom_radius = r0; m.top_radius = r1; m.height = h; m.radial_segments = 10; m.rings = 1
		var a := m.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(c).srgb_to_linear()); st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + at_)
	match what:
		"barrier":
			for i in 8: box.call(Vector3(0, 0.95, (i - 3.5) * 0.325), Vector3(0.05, 0.24, 0.325), "d8261c" if i % 2 else "f4f4f0"); box.call(Vector3(0, 0.55, (i - 3.5) * 0.325), Vector3(0.05, 0.16, 0.325), "f4f4f0" if i % 2 else "d8261c")
			for s: float in [-1.0, 1.0]: box.call(Vector3(0, 0.5, s), Vector3(0.06, 1.0, 0.06), "9aa0a6"); box.call(Vector3(0, 0.04, s), Vector3(0.7, 0.08, 0.2), "26282b"); round_.call(Vector3(0, 1.17, s), 0.09, 0.09, 0.18, "ffb020")
		"cone":
			box.call(Vector3(0, 0.02, 0), Vector3(0.38, 0.04, 0.38), "26282b")
			round_.call(Vector3(0, 0.14, 0), 0.15, 0.115, 0.2, "f0501a"); round_.call(Vector3(0, 0.31, 0), 0.115, 0.08, 0.14, "f4f4f0"); round_.call(Vector3(0, 0.47, 0), 0.08, 0.03, 0.18, "f0501a")
		"heap":
			round_.call(Vector3(0, 0.35, 0), 1.15, 0.25, 0.7, "7a5c3a"); round_.call(Vector3(0.7, 0.2, 0.5), 0.7, 0.15, 0.4, "6d5233"); box.call(Vector3(-0.9, 0.12, -0.8), Vector3(0.9, 0.24, 0.6), "9a9a96")
		_:
			var c: Array = [["d23b32", "f4efe2"], ["2f6fb0", "f4efe2"], ["2f8a4a", "f2d24a"]][int(what.right(1))]
			for x: float in [-1.15, 1.15]: for z: float in [-0.75, 0.75]: box.call(Vector3(x, 1.1, z), Vector3(0.05, 2.2, 0.05), "d8d8d4")
			box.call(Vector3(0, 0.84, 0.25), Vector3(2.4, 0.06, 0.9), "a87d4c"); box.call(Vector3(0, 0.42, 0.68), Vector3(2.4, 0.8, 0.03), c[0])
			for i in 8:
				for s: float in [-1.0, 1.0]: box.call(Vector3((i - 3.5) * 0.32, 2.36, s * 0.46), Vector3(0.32, 0.04, 1.0), c[i % 2], s * 0.36)
				box.call(Vector3((i - 3.5) * 0.32, 2.08, 0.94), Vector3(0.32, 0.22, 0.02), c[i % 2])
			for i in 9: box.call(Vector3((i % 5 - 2) * 0.46, 0.97, 0.05 + (i / 5) * 0.34), Vector3(0.3, 0.2 + 0.05 * (i % 3), 0.24), ["c8452e", "e2a53a", "6d9a3c", "5a6ea8", "b58a5c", "d8cfc0"][i * 5 % 6])
	st.set_material(Game.world.mats.wet(Materials.shader("mast", { "class_colour": Game.world.mats.class_colour("furniture") })))
	return st.commit()
func capture() -> int: return _day
func restore(d: int) -> void: _day = d
