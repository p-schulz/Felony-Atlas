class_name Loose
extends Node3D
## Benches, bins, crates, food stands and the like once a vehicle or a blast got hold of them:
## OsmLoose (C++) moves the pieces, this draws them, plays their sounds and lets them hit people.

const FAR := 110.0                 # m: out of sight, where old pieces are cleared away
const LIFE := 120.0

var sim := OsmLoose.new()
var _nodes := {}                   # id -> MeshInstance3D
var _most := 90 if Settings.light else 180
var _heard := {}                   # sound -> when
var _tidy := 0.0

func take(k: Dictionary) -> void:
	sim.take(Game.map, k)
	if Game.traffic: Game.traffic.close_seats(k.x, k.y, k.r + 0.3)
	Game.world.neon_off(k.x, k.y)

func update(dt: float) -> void:
	if sim.count() == 0 and _nodes.is_empty(): return
	var cars: Array[CarBody] = []
	var data := PackedFloat64Array()
	var list := {}
	for c: CarBody in Game.crash.drivers: list[c] = true
	for m in Game.crash.bodies: list[m.car] = true
	for c: CarBody in list:
		var v := Game.crash.motion(c)
		cars.append(c)
		data.append_array([c.x, c.y, c.yaw, c.L, c.W, c.h, c.H, v.x, v.y, v.z, Crash.mass(c)])
	# Whoever walks into it pushes it along, and people fall over it.
	var p := Game.player
	if p.mode == PlayerBody.FOOT and not p.swim: data.append_array([p.x, p.y, p.yaw, 0.45 * Game.size, 0.5 * Game.size, p.h, 1.75 * Game.size, p.vx, p.vy, 0.0, 0.0])
	var fall: Array[PedBody] = []
	for d in Game.classic.downed + Game.classic.reeling: if d.ped.is_limp(): fall.append(d.ped)
	for d in Game.sandbox.dummies: if d.ped.is_limp(): fall.append(d.ped)
	sim.people(fall)
	var back := sim.step(dt, Game.map, Game.traffic, data)
	for i in cars.size():
		var dv := Vector2(back[i * 3], back[i * 3 + 1])
		if dv == Vector2.ZERO: continue
		Game.crash.kick(cars[i], dv, back[i * 3 + 2])
		if dv.length() > 3.0 and Game.crash.drivers.has(cars[i]): Game.crash.drivers[cars[i]].impacts.append({ "ref": null, "speed": dv.length(), "foot": false, "pole": false })
	_show()
	_noise()
	# What flies about knocks people over.
	var f := sim.flying(5.0)
	if Game.traffic: for i in range(0, f.size(), 6):
		if f[i + 5] < 10.0: continue
		for q: PedBody in Game.traffic.peds_near(f[i], f[i + 1], 0.8):
			if absf(q.h + 0.8 - f[i + 2]) < 1.3: Game.classic.knockdown(q, q.x - f[i + 3], q.y - f[i + 4], false, minf(1.2, f[i + 5] * 0.012 + 0.3))
	_tidy += dt
	if _tidy > 1.0: _tidy = 0.0; sim.trim(Game.player.x, Game.player.y, FAR, LIFE, _most)

## A wooden box: size along, across, up; it can be stacked. Returns its id.
func put_box(at: Vector3, yaw: float, size: Vector3, kg: float) -> int:
	var id := sim.put_box(at, yaw, size, kg)
	var o := MeshInstance3D.new()
	o.mesh = _box(Vector3(size.x, size.z, size.y), kg)
	o.transform = sim.transform(id)
	if Materials.outline: o.material_overlay = Game.world.mats.city_line()
	_nodes[id] = o
	add_child(o)
	return id
## Boards with a frame around the edges; the heavier, the darker.
static func _box(size: Vector3, kg: float) -> Mesh:
	var out := ArrayMesh.new()
	var wood := Color("c08a4c").lerp(Color("6f4a2a"), clampf(kg / 60.0, 0.0, 1.0))
	var t := minf(0.07, size[size.min_axis_index()] * 0.16)
	for part in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var add := func(at: Vector3, s: Vector3) -> void:
			var b := BoxMesh.new()
			b.size = s
			st.append_from(b, 0, Transform3D(Basis.IDENTITY, at))
		if part == 0:
			# Boards with gaps, all around.
			var n := maxi(2, roundi(size.y / 0.16))
			for i in n: add.call(Vector3(0.0, size.y * ((i + 0.5) / n - 0.5), 0.0), Vector3(size.x - t * 0.6, size.y / n - 0.012, size.z - t * 0.6))
			add.call(Vector3.ZERO, size - Vector3.ONE * t * 1.4)
		else:
			for a in 3: for i in 4:
				var s := Vector3.ONE * t
				s[a] = size[a]
				var at := Vector3.ZERO
				at[(a + 1) % 3] = (size[(a + 1) % 3] - t) * (0.5 if i & 1 else -0.5); at[(a + 2) % 3] = (size[(a + 2) % 3] - t) * (0.5 if i & 2 else -0.5)
				add.call(at, s)
		st.commit(out)
		var c := (wood if part == 0 else wood.darkened(0.28)).srgb_to_linear()
		out.surface_set_material(part, Materials.shader("part", { "tint": Vector3(c.r, c.g, c.b), "rough": 0.8 }))
	return out

func set_outline(on: bool) -> void: for id: int in _nodes: _nodes[id].material_overlay = Game.world.mats.city_line() if on else null
func _show() -> void:
	for id in sim.take_gone(): if _nodes.has(id): _nodes[id].queue_free(); _nodes.erase(id)
	var fresh := sim.take_new()
	for i in range(0, fresh.size(), 2):
		var o := MeshInstance3D.new()
		o.mesh = fresh[i + 1]
		for s in o.mesh.get_surface_count(): o.set_surface_override_material(s, Game.world.mats.surface[o.mesh.surface_get_name(s)])
		if Materials.outline: o.material_overlay = Game.world.mats.city_line()
		o.transform = sim.transform(fresh[i])
		_nodes[fresh[i]] = o
		add_child(o)
	for id in sim.awake(): if _nodes.has(id): _nodes[id].transform = sim.transform(id)

func _noise() -> void:
	var h := sim.take_hits()
	for i in range(0, h.size(), 6):
		var kind := int(h[i + 4]) + (10 if h[i + 5] else 0)
		if Game.now - _heard.get(kind, -9.0) < 0.12 and Game.now >= _heard.get(kind, -9.0): continue
		_heard[kind] = Game.now
		var db := clampf(h[i + 3] * 1.2 - 14.0, -13.0, -1.0)
		var s: Array = { 0: ["crash_1", 1.7], 1: ["pole", 1.9], 2: ["crash_1", 0.8], 3: ["glass", 0.9], 4: ["body", 1.4], 10: ["crash_2", 1.8], 11: ["crash_2", 1.4], 12: ["crash_2", 1.0], 13: ["glass", 0.8] }.get(kind, ["body", 1.2])
		Game.sound.play(s[0], h[i], h[i + 1], h[i + 2], db, s[1])
		if h[i + 5]: Game.fx.smoke(h[i], h[i + 1], h[i + 2], 0.7, 1.0, Effects.DUST, 0.35)

func clear() -> void: sim.clear(); _show(); _heard.clear()
