class_name Blocks
extends Node3D
## Roadblocks and spike strips. From heat 4 the police close the street ahead of a driver: two cars
## across it with officers beside them, a strip of spikes, or both. Passed or left alone, the cars
## join the chase; the strip is rolled up.

const LEAST := 4                   # heat
const PAUSE := Vector2(14.0, 24.0) # s between two
const STRIP := 7.0                 # m wide

class Block:
	var units: Array[Classic.Unit] = []
	var at := Vector3.ZERO
	var yaw := 0.0
	var strip: Node3D
	var strip_at := Vector2.INF
	var t := 0.0

var list: Array[Block] = []
var _next := 5.0
var _before := Vector2.INF
var _mesh: ArrayMesh
var _mat := Materials.shader("part", { "tint": Vector3(0.06, 0.06, 0.065), "rough": 0.5 })

func clear() -> void:
	for b in list: if b.strip: b.strip.queue_free()
	list.clear(); _next = 5.0; _before = Vector2.INF
func update(dt: float) -> void:
	var k := Game.classic
	var p := Game.player
	var here := Vector2(p.x, p.y)
	var driving := p.mode == PlayerBody.CAR and not p.aloft and not p.rides and not Boats.is_boat(p.car.type)
	_next -= dt
	if k.on and k.level() >= LEAST and driving and p.speed() > 7.0 and k.seen < 4.0 and list.size() < 2 and _next <= 0.0:
		_next = randf_range(PAUSE.x, PAUSE.y) if set_up(clampf(p.speed() * 6.0, 80.0, 150.0)) else 1.5
	for b: Block in list.duplicate():
		b.t += dt
		var to := here - Vector2(b.at.x, b.at.y)
		var past := to.dot(Vector2.from_angle(b.yaw))
		if b.strip_at != Vector2.INF and driving and _before.distance_to(here) < 6.0 and _crossed(b): _burst(p.car)
		b.units = b.units.filter(func(u: Classic.Unit) -> bool: return u in k.police and not u.car.wreck)
		for u in b.units:
			var o := u.officer
			if o == null: continue
			o.state = 1; o.pace = 0.0
			if k.seen < 1.5: o.place(o.x, o.y, o.h, (here - Vector2(o.x, o.y)).angle())
			k._shoot_back(u, dt)
		var over := past > 22.0 and to.length() > 22.0 or to.length() > 190.0 or b.t > 60.0 or k.level() < LEAST - 1 or not driving and to.length() < 60.0
		if not over: continue
		for u in b.units: u.post = false; u.car.siren = true
		if b.strip and to.length() < 60.0 and b.t < 90.0: b.units.clear(); continue
		if b.strip: b.strip.queue_free()
		list.erase(b)
	_before = here
## Across the street `dist` metres ahead. False: there is no room for it.
func set_up(dist: float) -> bool:
	var p := Game.player
	var m := Game.map
	var k := Game.classic
	var q := m.street_ahead(p.x, p.y, p.yaw, dist)
	if q.is_empty() or not m.nav_free(q.x, q.y): return false
	if Vector2(q.x - p.x, q.y - p.y).length() < 55.0: return false
	var b := Block.new()
	b.at = Vector3(q.x, q.y, q.h); b.yaw = q.yaw
	var fwd := Vector2.from_angle(q.yaw)
	var side := fwd.orthogonal() * (1.0 if Game.left_hand else -1.0)      # to the oncoming lane
	var cars := randf() < 0.65
	if cars:
		for i in 2:
			var at := Vector2(q.x, q.y) + side * (0.6 if i == 0 else 5.4) + fwd * 0.8 * i
			var h := m.height(at.x, at.y, q.h, 1.0)
			if is_nan(h) or m.car_blocked(at.x, at.y, q.yaw + PI / 2.0, 4.6, 1.9, h, 1e6): continue
			if Game.boxes_near(at.x, at.y, 12.0, null).any(func(c: CarBody) -> bool: return not c.is_simulated() and c.distance_to_point(at.x, at.y) < 2.4): continue
			if Game.traffic: for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 9.0): Game.traffic.remove_vehicle(c)
			var u := k.police_car(at.x, at.y, h, q.yaw + PI / 2.0 * (1.0 if i else -1.0) + randf_range(-0.2, 0.2))
			u.post = true
			k._get_out(u)
			var o := at + fwd * 1.9 + side * randf_range(-1.0, 1.0)
			if not m.blocked(o.x, o.y, h): u.officer.place(o.x, o.y, h, q.yaw + PI)
			b.units.append(u)
	if not cars or b.units.is_empty() or randf() < 0.5:
		b.strip_at = Vector2(q.x, q.y) - fwd * (15.0 if b.units else 0.0) + side * 1.6
		b.strip = _strip()
		var h := m.height(b.strip_at.x, b.strip_at.y, q.h, 1.5)
		b.strip.position = World.to_godot(b.strip_at.x, b.strip_at.y, (q.h if is_nan(h) else h) + 0.03)
		b.strip.rotation.y = q.yaw
	list.append(b)
	if list.size() == 1: Bus.say("scanner", "They are closing the street ahead.")
	return true
func _crossed(b: Block) -> bool:
	var p := Game.player
	var n := Vector2.from_angle(b.yaw)
	var half := p.car.L / 2.0
	for s: float in [half, -half]:
		var a := _before + Vector2.from_angle(p.yaw) * s - b.strip_at
		var c := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * s - b.strip_at
		if signf(a.dot(n)) != signf(c.dot(n)) and absf(c.dot(n.orthogonal())) < STRIP / 2.0 + p.car.W / 2.0 and absf(p.h - b.at.z) < 2.0: return true
	return false
func _burst(c: CarBody) -> void:
	if c.flat or c.type == "tank" or Game.feats.on("cover"): return
	if Tuning.solid(c): Bus.note.emit("The tyres did not even notice."); return
	c.flat = true
	Game.sound.play("shot", c.x, c.y, c.h, -4.0, 0.6)
	Game.sound.play("skid", c.x, c.y, c.h, -4.0)
	Game.fx.sparks(c.x, c.y, c.h + 0.1, 18, 4.0)
	Bus.note.emit("Flat tyres. A garage can fix that.")
func _strip() -> Node3D:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.3, 0.05, STRIP)
		st.append_from(bar, 0, Transform3D.IDENTITY)
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0; spike.bottom_radius = 0.035; spike.height = 0.13; spike.radial_segments = 4; spike.rings = 0; spike.cap_bottom = false
		for i in 40: st.append_from(spike, 0, Transform3D(Basis.IDENTITY, Vector3(-0.09 if i % 2 else 0.09, 0.08, (i + 0.5) / 40.0 * STRIP - STRIP / 2.0)))
		_mesh = st.commit()
	var n := MeshInstance3D.new()
	n.mesh = _mesh; n.material_override = _mat
	var frame := MeshInstance3D.new()
	var glow := BoxMesh.new()
	glow.size = Vector3(0.07, 0.03, STRIP)
	frame.mesh = glow; frame.position = Vector3(-0.19, 0.0, 0.0)
	frame.material_override = Materials.shader("part", { "tint": Vector3(0.75, 0.5, 0.05), "rough": 0.6 })
	n.add_child(frame)
	add_child(n)
	return n
