class_name Trailers
extends Node3D
## Trailers and caravans behind cars, and vehicles on a rope behind vans and lorries. Backing up to a
## coupling couples; the horn lets go, or takes the vehicle right behind on the rope.

const MASS := { "trailer": 0.86, "caravan": 0.78 }      # what is left of the acceleration
const PULLS: Array[String] = ["car", "van", "truck", "bus"]
const ROPE := 1.6                  # m
const COUNT := 6

var on: CarBody
var rope := false
var _d := 0.0                      # coupling to axle
var _free := Vector2.INF           # let go here: not again at once
var _views := {}                   # CarBody -> MeshInstance3D
var _line := MeshInstance3D.new()
var _meshes := {}
var _odo := 0.0
var _at := Vector2.INF

static func is_trailer(type: String) -> bool: return type in ["trailer", "caravan"]
func _ready() -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.025; m.bottom_radius = 0.025; m.height = 1.0; m.radial_segments = 6; m.rings = 0
	_line.mesh = m; _line.material_override = Materials.shader("part", { "tint": Vector3(0.5, 0.35, 0.05), "rough": 0.8 }); _line.visible = false
	add_child(_line)
func clear() -> void:
	on = null; _free = Vector2.INF; _at = Vector2.INF; _line.visible = false
	for c: CarBody in _views: _views[c].queue_free()
	_views.clear()
## A few stand at kerbs where cars could, always the same ones.
func setup() -> void:
	var all: Array[CarBody] = []
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if c.curb and c.type in ["car", "van"] and hash([roundi(c.x), roundi(c.y), 5]) % 9 == 0: all.append(c)
	all.sort_custom(func(a: CarBody, b: CarBody) -> bool: return hash([roundi(a.x), roundi(a.y), 6]) < hash([roundi(b.x), roundi(b.y), 6]))
	var n := 0
	for c in all:
		if n >= COUNT: break
		if _views.keys().any(func(o: CarBody) -> bool: return Vector2(o.x - c.x, o.y - c.y).length() < 120.0): continue
		var type := "caravan" if n % 3 == 1 else "trailer"
		var t := Game.new_car(type, c.x, c.y, c.h, c.yaw, [0xe9e6da, 0x8f979d, 0x2f5a8a, 0xa03a2a][n % 4], -8000 - n)
		t.lights_off = true; t.starter = true
		Game.parked.erase(c); Game.parked.add(t)
		_views[t] = _view(t); n += 1
static func hitch(c: CarBody, back := 0.0) -> Vector2: return Vector2(c.x, c.y) - Vector2.from_angle(c.yaw) * (c.L / 2.0 + back)
static func eye(t: CarBody) -> Vector2: return Vector2(t.x, t.y) + Vector2.from_angle(t.yaw) * (t.L / 2.0)
func couple(t: CarBody, by_rope := false) -> void:
	on = t; rope = by_rope; _free = Vector2.INF; _at = Vector2.INF
	_d = t.L / 2.0 if not by_rope else t.L * 0.72 + ROPE
	Game.parked.erase(t)
	t.curb = false; t.loose = false; t.used = true; t.v = 0.0
	Game.sound.play("hit_metal", t.x, t.y, t.h + 0.5, -5.0, 0.8)
	Bus.note.emit("On the rope. Horn: let go." if by_rope else "Coupled. Horn: let go.")
	Game.feats.note("tow")
func let_go() -> void:
	if on == null: return
	on.loose = true; on.v = 0.0
	Game.parked.add(on); _free = Vector2(on.x, on.y); on = null; _line.visible = false
	Game.sound.play("hit_metal", Game.player.x, Game.player.y, Game.player.h + 0.5, -8.0, 0.6)
## The horn, driving slowly. True: it did something here.
func horn() -> bool:
	var p := Game.player
	if on: let_go(); return true
	if p.mode != PlayerBody.CAR or p.car.type not in ["van", "truck"] or p.speed() > 1.5: return false
	var h := hitch(p.car, 1.0)
	var best: CarBody = null
	for c: CarBody in Game.parked.near(h.x, h.y, 9.0):
		if c == p.car or c.type in ["tank", "heli", "bus", "truck"] or Boats.is_boat(c.type) or is_trailer(c.type) or c.is_two_wheeled() or c.burn > 0.0: continue
		if c.distance_to_point(h.x, h.y) < 1.6: best = c
	if best: couple(best, true)
	return best != null
func load_factor() -> float: return 1.0 if on == null or Game.feats.on("strong") else 0.8 if rope else MASS[on.type]
func update(dt: float) -> void:
	var p := Game.player
	if p.mode != PlayerBody.CAR or p.car.wreck or p.aloft or p.rides:
		if on: let_go()
		return
	if on == null:
		if p.car.type not in PULLS or p.speed() > 2.5: return
		var h := hitch(p.car)
		if _free != Vector2.INF and _free.distance_to(h) < 7.0: return
		_free = Vector2.INF
		for t: CarBody in Game.parked.near(h.x, h.y, 8.0):
			if is_trailer(t.type) and not t.wreck and eye(t).distance_to(h) < 1.1 and absf(angle_difference(p.yaw, t.yaw)) < 1.2: couple(t); return
		return
	if on.wreck or on.burn > 0.0: let_go(); return
	var c := p.car
	var h := hitch(c)
	var axle := Vector2(on.x, on.y) - Vector2.from_angle(on.yaw) * on.L * 0.06
	var way := h - axle
	var len := maxf(0.01, way.length())
	var yaw := way.angle()
	var reach := on.L * 0.56 if not rope else _d
	var to := axle
	# A bar pushes and pulls, a rope only pulls.
	if not rope or len > reach: to = h - way / len * reach
	# Jack-knifed: the bar stops the turn.
	var bend := angle_difference(c.yaw, yaw)
	if not rope and absf(bend) > 1.35: yaw = c.yaw + signf(bend) * 1.35; to = h - Vector2.from_angle(yaw) * reach
	if rope and absf(p.forward_speed()) < 0.2: yaw = on.yaw
	var mid := to + Vector2.from_angle(yaw) * on.L * 0.06
	var g := Game.map.height(mid.x, mid.y, on.h, 1.5)
	var gh := on.h if is_nan(g) else g
	if Game.map.car_blocked(mid.x, mid.y, yaw, on.L * 0.94, on.W * 0.9, gh, on.H, 6.0, false):
		# Caught on something: it holds the car, or tears off.
		if p.speed() > 9.0: Bus.note.emit("It tore off."); let_go(); return
		p.vx *= 0.6; p.vy *= 0.6
		if h.distance_to(axle) > reach + 1.4: let_go()
		return
	for o in Game.boxes_near(mid.x, mid.y, 14.0, c):
		if o == on or o.solid_only or absf(o.h - gh) > 2.0: continue
		var a := CarBody.push_apart(mid.x, mid.y, yaw, on.L, on.W, o)
		if a.is_empty(): continue
		Game.crash.kick(o, Vector2(-a[0], -a[1]) * 3.0 + Vector2(p.vx, p.vy) * 0.25, 0.0)
		p.vx *= 0.94; p.vy *= 0.94
	var moved := Vector2(on.x, on.y).distance_to(mid)
	on.place(mid.x, mid.y, gh, yaw)
	on.v = moved / maxf(dt, 0.001)
	_odo += moved
	if _odo > 1000.0: _odo = 0.0; Game.feats.note("haul")
	p.vx *= 1.0 - (1.0 - load_factor()) * 0.35 * dt; p.vy *= 1.0 - (1.0 - load_factor()) * 0.35 * dt
	c.brake = maxi(c.brake, 0); on.brake = c.brake
func draw() -> void:
	var now := {}
	if on: now[on] = true
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if is_trailer(c.type): now[c] = true
	for c: CarBody in _views.keys(): if not now.has(c): _views[c].queue_free(); _views.erase(c)
	for c: CarBody in now:
		if not is_trailer(c.type): continue
		if not _views.has(c): _views[c] = _view(c)
		var o: MeshInstance3D = _views[c]
		o.position = World.to_godot(c.x, c.y, c.h); o.rotation = Vector3(0, c.yaw, c.pitch); o.scale = Vector3.ONE * (c.L / (4.2 if c.type == "trailer" else 6.6))
		o.visible = not Game.world.semantic
	_line.visible = on != null and rope
	if _line.visible:
		var p := Game.player
		var a := hitch(p.car)
		var b := eye(on)
		var A := World.to_godot(a.x, a.y, p.h + 0.55)
		var B := World.to_godot(b.x, b.y, on.h + 0.45)
		var d := B - A
		_line.position = (A + B) / 2.0
		_line.basis = Basis(Quaternion(Vector3.UP, d.normalized() if d.length() > 0.01 else Vector3.RIGHT)) * Basis.from_scale(Vector3(1, maxf(0.05, d.length()), 1))
func _view(c: CarBody) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	var key := "%s%x" % [c.type, c.color]
	if not _meshes.has(key): _meshes[key] = _build(c.type, Game.hex(c.color))
	o.mesh = _meshes[key]
	add_child(o)
	return o
static func _build(type: String, paint: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var part := func(m: PrimitiveMesh, at: Vector3, c: Color, b := Basis.IDENTITY) -> void:
		var a := m.get_mesh_arrays()
		var l := c.srgb_to_linear()
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(l); st.set_normal((b * a[Mesh.ARRAY_NORMAL][i]).normalized()); st.add_vertex(b * a[Mesh.ARRAY_VERTEX][i] + at)
	var box := func(at: Vector3, s: Vector3, c: Color, b := Basis.IDENTITY) -> void:
		var m := BoxMesh.new()
		m.size = s; part.call(m, at, c, b)
	var dark := Color("1b1d20")
	var steel := Color("8c9298")
	var red := Color("c0231a")
	# The coupling is at x = half the length, the wheels a little behind the middle.
	var half := 2.1 if type == "trailer" else 3.3
	var wide := 0.88 if type == "trailer" else 1.08
	var w := CylinderMesh.new()
	w.top_radius = 0.32; w.bottom_radius = 0.32; w.height = 0.2; w.radial_segments = 16; w.rings = 0
	var rim := CylinderMesh.new()
	rim.top_radius = 0.19; rim.bottom_radius = 0.19; rim.height = 0.215; rim.radial_segments = 12; rim.rings = 0
	var lie := Basis(Vector3.RIGHT, PI / 2)
	for s: float in [-1.0, 1.0]:
		part.call(w, Vector3(-0.35, 0.32, s * (wide - 0.06)), dark, lie); part.call(rim, Vector3(-0.35, 0.32, s * (wide - 0.06)), steel, lie)
		box.call(Vector3(-0.35, 0.7, s * (wide - 0.05)), Vector3(0.86, 0.05, 0.28), dark)
		box.call(Vector3(half - 0.6, 0.45, s * 0.22), Vector3(1.25, 0.07, 0.07), steel, Basis(Vector3.UP, s * 0.34))
		box.call(Vector3(-half + 0.02, 0.62, s * (wide - 0.16)), Vector3(0.05, 0.13, 0.24), red)
	box.call(Vector3(half - 0.1, 0.45, 0), Vector3(0.24, 0.1, 0.1), dark)
	if type == "trailer":
		var len := 2.9
		var x := -half + len / 2
		box.call(Vector3(x, 0.58, 0), Vector3(len, 0.08, wide * 1.7), Color("6f5a3c"))
		for s: float in [-1.0, 1.0]: box.call(Vector3(x, 0.82, s * wide * 0.85), Vector3(len, 0.42, 0.04), paint)
		for s: float in [-1.0, 1.0]: box.call(Vector3(x + s * len / 2, 0.82, 0), Vector3(0.04, 0.42, wide * 1.7), paint)
		box.call(Vector3(x + 0.4, 0.86, 0.1), Vector3(0.9, 0.5, 0.8), Color("9a7442")); box.call(Vector3(x - 0.6, 0.76, -0.25), Vector3(0.7, 0.3, 0.6), Color("4d6b52"))
	else:
		var len := 5.3
		var x := -half + len / 2
		# A rounded box: slices along it.
		var ribs := [[-0.5, 0.62, 2.1], [-0.46, 0.5, 2.38], [-0.3, 0.46, 2.56], [0.25, 0.46, 2.58], [0.42, 0.48, 2.4], [0.5, 0.7, 1.7]]
		for i in ribs.size() - 1:
			var a: Array = ribs[i]
			var b: Array = ribs[i + 1]
			var q := func(r: Array, y: float, z: float) -> Vector3: return Vector3(x + r[0] * len, y, z)
			var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, c: Color) -> void:
				var t := [p0, p1, p2, p0, p2, p3] if (p1 - p0).cross(p2 - p0).dot(n) < 0.0 else [p0, p2, p1, p0, p3, p2]
				var l := c.srgb_to_linear()
				for v: Vector3 in t: st.set_color(l); st.set_normal(n); st.add_vertex(v)
			for s: float in [-1.0, 1.0]:
				quad.call(q.call(a, a[1], s * wide), q.call(b, b[1], s * wide), q.call(b, b[2], s * wide), q.call(a, a[2], s * wide), Vector3(0, 0, s), paint)
			var up := Vector3(-(b[2] - a[2]), (b[0] - a[0]) * len, 0).normalized()
			quad.call(q.call(a, a[2], -wide), q.call(b, b[2], -wide), q.call(b, b[2], wide), q.call(a, a[2], wide), up, paint.lightened(0.15))
		for e: Array in [[-0.5, 0.62, 2.1, -1.0], [0.5, 0.7, 1.7, 1.0]]: box.call(Vector3(x + e[0] * len, (e[1] + e[2]) / 2, 0), Vector3(0.03, e[2] - e[1], wide * 2), paint)
		for s: float in [-1.0, 1.0]:
			box.call(Vector3(x, 0.98, s * wide), Vector3(len * 0.96, 0.14, 0.03), Color("a5542e"))
			box.call(Vector3(x - 1.2, 1.72, s * wide), Vector3(1.1, 0.55, 0.04), Color("20303a")); box.call(Vector3(x + 1.1, 1.72, s * wide), Vector3(0.9, 0.55, 0.04), Color("20303a"))
		box.call(Vector3(x + 0.05, 1.35, -wide), Vector3(0.62, 1.7, 0.05), Color("d8d4c6")); box.call(Vector3(x + 0.5 * len, 1.3, 0), Vector3(0.05, 0.5, 1.2), Color("20303a"))
		box.call(Vector3(x, 2.66, 0), Vector3(0.6, 0.14, 0.5), Color("e8e8e4"))
	st.set_material(Game.world.mats.wet(Materials.shader("mast")))
	return st.commit()
