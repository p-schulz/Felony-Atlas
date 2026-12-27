class_name Crossings
extends Node3D
## Level crossings: arms that come down, red lights, and trains that do not stop for anybody. Where the
## barriers stand says the map (objects.json: gates, core/src/gen/sites.cpp), when they are shut the
## simulation of the rails.

const UP := 1.44                   # rad, open
const REPAIR := 90.0               # s until a broken arm is back
var _gates: Array[Dictionary] = []
var _lamps: MultiMesh
var _mat: ShaderMaterial
var _hit := {}

func clear() -> void:
	for c in get_children(): c.queue_free()
	_gates.clear(); _hit.clear(); _lamps = null; _mat = null
func setup() -> void:
	clear()
	var list: Array = Game.world.objects.get("gates", [])
	if list.is_empty(): return
	_mat = Materials.shader("beacon"); _mat.render_priority = 6
	_lamps = MultiMesh.new()
	_lamps.transform_format = MultiMesh.TRANSFORM_3D; _lamps.use_colors = true; _lamps.use_custom_data = true
	_lamps.mesh = World.flat_quad(); _lamps.instance_count = list.size() * 2
	var paint := Materials.shader("part", { "rough": 0.5 })
	for i in list.size():
		var g: Dictionary = list[i]
		var arm := MeshInstance3D.new()
		arm.mesh = _arm(g.len); arm.material_override = paint; arm.visibility_range_end = 260.0
		arm.position = World.to_godot(g.x, g.y, g.h + 1.02)
		add_child(arm)
		var u := Vector2.from_angle(g.yaw)
		var post := Vector2(g.x, g.y) - u * 0.55
		_lamps.set_instance_transform(i * 2, Transform3D(Basis(), World.to_godot(post.x, post.y, g.h + 1.95)))
		_lamps.set_instance_transform(i * 2 + 1, Transform3D(Basis(), arm.position))
		for k in 2: _lamps.set_instance_color(i * 2 + k, Color(1.0, 0.07, 0.03)); _lamps.set_instance_custom_data(i * 2 + k, Color(1, 0, 0, 0))
		_gates.append({ "at": Vector2(g.x, g.y), "h": g.h, "u": u, "len": g.len, "nodes": Array(g.nodes).map(func(n: float) -> int: return int(n)), "arm": arm, "a": UP, "shut": false, "broken": 0.0 })
		_turn(_gates[-1])
	var o := MultiMeshInstance3D.new()
	o.multimesh = _lamps; o.material_override = _mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.extra_cull_margin = 40.0
	add_child(o)
static func _arm(l: float) -> Mesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar := func(x0: float, x1: float, w: float, c: Color) -> void:
		var b := BoxMesh.new()
		b.size = Vector3(x1 - x0, w, w * 0.6)
		var a := b.surface_get_arrays(0)
		for i: int in a[Mesh.ARRAY_INDEX]:
			s.set_color(c); s.set_normal(a[Mesh.ARRAY_NORMAL][i]); s.add_vertex(a[Mesh.ARRAY_VERTEX][i] + Vector3((x0 + x1) / 2, 0, 0))
	var n := maxi(3, roundi(l / 0.7))
	for i in n: bar.call(l * i / n, l * (i + 1) / n, 0.13, Color(0.55, 0.02, 0.015) if i % 2 == 0 else Color(0.75, 0.75, 0.72))
	bar.call(-0.75, -0.25, 0.3, Color(0.05, 0.05, 0.055)); bar.call(-0.3, 0.0, 0.16, Color(0.2, 0.2, 0.2))
	return s.commit()
func _turn(g: Dictionary) -> void:
	g.arm.basis = Basis(Vector3.UP, (g.u as Vector2).angle()) * Basis(Vector3.BACK, g.a)

func update(dt: float) -> void:
	if Game.traffic == null: return
	_trains()
	if _gates.is_empty(): return
	_mat.set_shader_parameter("night", Game.world.night); _mat.set_shader_parameter("flicker", 1.0 if Settings.get_value("flashes") else 0.0)
	var shut := Game.traffic.crossings_shut()
	var p := Game.player
	for i in _gates.size():
		var g := _gates[i]
		var now: bool = g.nodes.any(func(n: int) -> bool: return shut.has(n)) or g.get("forced", 0.0) > Game.now
		if now != g.shut:
			g.shut = now
			for k in 2: _lamps.set_instance_custom_data(i * 2 + k, Color(1, 0.5 * k, 0.32 if now and k == 0 else 0.0, 0.9))
			if now and g.at.distance_to(Vector2(p.x, p.y)) < 60.0: Game.sound.play("tram_bell", g.at.x, g.at.y, g.h + 2.0, -6.0, 1.3)
		if g.broken > 0.0:
			g.broken -= dt
			if g.broken <= 0.0 and not now: g.arm.visible = true
			elif g.broken <= 0.0: g.broken = 1.0
			continue
		var want := 0.0 if now else UP
		if g.a != want: g.a = move_toward(g.a, want, dt * 0.55); _turn(g)
		if g.a < 0.35 and g.at.distance_to(Vector2(p.x, p.y)) < 50.0: _try(g)
## Whoever drives through takes the arm along.
func _try(g: Dictionary) -> void:
	for c: CarBody in Game.boxes_near(g.at.x, g.at.y, g.len + 6.0, null):
		if c.rail or c.solid_only or absf(c.h - g.h) > 1.5: continue
		var v := Vector2(Game.player.vx, Game.player.vy).length() if c == Game.player.car else c.v
		if v < 1.5: continue
		for t: float in [0.15, 0.4, 0.65, 0.9]:
			var q: Vector2 = g.at + g.u * g.len * t
			if c.distance_to_point(q.x, q.y) > 0.05: continue
			g.broken = REPAIR; g.arm.visible = false
			var m: Vector2 = g.at + g.u * g.len * 0.5
			var id: int = Game.fx.loose.put_box(Vector3(m.x, m.y, g.h + 0.9), g.u.angle(), Vector3(g.len, 0.12, 0.12), 12.0)
			Game.fx.loose.sim.hit(id, Vector3(q.x, q.y, g.h + 1.0), Vector3(cos(c.yaw), sin(c.yaw), 0.25) * v * 1.2, 40.0)
			Game.sound.play("hit_metal", q.x, q.y, g.h + 1.0, -2.0)
			if c == Game.player.car: Game.feats.note("barrier")
			return

## What stands on the track does not stand there for long.
func _trains() -> void:
	var p := Game.player
	for t: CarBody in Game.traffic.rail_near(p.x, p.y, 70.0):
		if t.type == "tram" or t.lights_off or t.v < 1.0 or (p.car and p.car.rail and Game.ride.on() and Vector2(t.x - p.x, t.y - p.y).length() < 1.0): continue
		plough(t.x, t.y, t.yaw, t.h, t.L, t.W, t.v, t, _hit)
		if p.mode == PlayerBody.FOOT and absf(p.h - t.h) < 2.0 and t.distance_to_point(p.x, p.y) < 0.45 and not Game.tumble.active and not Game.classic.frozen():
			var fwd := Vector2.from_angle(t.yaw)
			var side := signf(fwd.cross(Vector2(p.x - t.x, p.y - t.y)))
			Game.tumble.start(fwd * t.v * 0.9 + fwd.orthogonal() * side * 3.0, Vector3(0, 0, 3.0), 1.1, 2.5)
			Game.sound.play("body", p.x, p.y, p.h + 1.0, 0.0); Game.classic.hurt_player(t.v * 7.0, Vector2(t.x, t.y), 1.0)
	if _hit.size() > 40: _hit.clear()
## A train at speed v with its nose ahead: vehicles in its way are thrown aside. hit: who was already, and when.
static func plough(x: float, y: float, yaw: float, h: float, l: float, w: float, v: float, own: CarBody, hit: Dictionary) -> void:
	var fwd := Vector2.from_angle(yaw)
	var nose := Vector2(x, y) + fwd * l / 2
	for c: CarBody in Game.boxes_near(nose.x, nose.y, 9.0, own):
		if c.rail or c.solid_only or absf(c.h - h) > 2.0 or (c != Game.player.car and Game.player.mode == PlayerBody.FOOT and c.distance_to_point(Game.player.x, Game.player.y) < 0.01): continue
		var key: Variant = Vector2i(roundi(c.L * 100), c.color) if c.is_simulated() else c      # simulated ones are new objects every time
		if Game.now - hit.get(key, -9.0) < 0.5: continue
		if CarBody.push_apart(x, y, yaw, l + 0.6, w, c).is_empty(): continue
		hit[key] = Game.now
		var off := signf((Vector2(c.x, c.y) - Vector2(x, y)).cross(fwd)) * -1.0
		Game.crash.kick(c, fwd * v * 1.15 + fwd.orthogonal() * -off * minf(5.0, v * 0.5), randf_range(-2.0, 2.0))
		if v <= 3.0: continue
		Game.damage.hit(c, nose, v * 1.6)
		Game.classic.damage(c, v * 9.0, "impact")
		if own == Game.player.car: Game.classic.crime("ram", c.x, c.y)
		if c == Game.player.car: Game.feats.note("train")
		Game.sound.play("hit_metal", nose.x, nose.y, h + 1.0, -1.0); Game.fx.flash(nose.x, nose.y, h + 0.8, 0.25)
