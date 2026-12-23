class_name Blood
extends Node3D
## Opt-in (off by default): stains where someone was hit, and tyre marks through them. Stylised,
## no wounds. They dry to brown and go after about two minutes. Port of web/src/play/fx.js.

class Pool:
	var mm := MultiMesh.new()
	var items: Array[Dictionary] = []
	var next := 0
	var cap: int
	var _scan := 0
	func _init(parent: Node3D, texture: String, n: int) -> void:
		cap = n
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = World.flat_quad()
		mm.instance_count = n
		mm.visible_instance_count = 0
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		o.material_override = Materials.shader("stain", { "map": Materials.texture(texture) })
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
		parent.add_child(o)
	## it: { x, y, h, yaw, sx, sz, grow, life, a }
	func add(it: Dictionary) -> void:
		it.at = Game.now
		if items.size() < cap: items.append(it)
		else: items[next] = it
		_draw(next)
		next = (next + 1) % cap
		mm.visible_instance_count = items.size()
	func _draw(i: int) -> void:
		var it := items[i]
		var t: float = Game.now - it.at
		var g: float = minf(1.0, 0.3 + 0.7 * t / it.grow) if it.grow > 0.0 else 1.0
		var dry := minf(1.0, t / 70.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, it.yaw).scaled_local(Vector3(it.sx * g, 1, it.sz * g)), World.to_godot(it.x, it.y, it.h)))
		mm.set_instance_color(i, Color(1.0 - 0.45 * dry, 1.0 - 0.55 * dry, 1.0 - 0.5 * dry, it.a * clampf((it.life - t) / 6.0, 0.0, 1.0)))
	## Growing stains every frame, the slow drying a few at a time.
	func update() -> void:
		for i in items.size(): if Game.now - items[i].at < items[i].grow + 0.2: _draw(i)
		for k in mini(20, items.size()): _scan = (_scan + 1) % items.size(); _draw(_scan)

var pools: Pool
var splats: Pool
var tracks: Pool
var _drops: Array[PackedFloat32Array] = []       # x, y, h, vx, vy, vh, floor
var _drop_mesh := MultiMesh.new()

func _ready() -> void:
	pools = Pool.new(self, "blood_pool", 160)
	splats = Pool.new(self, "blood_splat", 320)
	tracks = Pool.new(self, "blood_track", 600)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.1
	_drop_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_drop_mesh.mesh = box
	_drop_mesh.instance_count = 400
	_drop_mesh.visible_instance_count = 0
	var o := MultiMeshInstance3D.new()
	o.multimesh = _drop_mesh
	o.material_override = Materials.shader("part", { "tint": Vector3(0.25, 0.004, 0.004), "rough": 0.5 })
	o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	add_child(o)

func _ground(x: float, y: float, h: float) -> float:
	var g := Game.map.height(x, y, h, 1.5)
	return h if is_nan(g) else g
## A hit at (x, y, h) pushed along (dx, dy); power 0.5 (a shot) .. 2 (a fast car).
func hit(x: float, y: float, h: float, dx: float, dy: float, power := 1.0, pool := true) -> void:
	power = minf(2.0, power)
	var u := Vector2(dx, dy).normalized()
	var g := _ground(x, y, h)
	for k in roundi(30.0 + 40.0 * power):
		if _drops.size() >= 400: break
		var sp := randf_range(1.5, 5.5) * (0.6 + power * 0.5)
		var side := randf_range(-0.7, 0.7)
		_drops.append(PackedFloat32Array([x, y, h + randf_range(0.6, 1.3), (u.x - u.y * side) * sp, (u.y + u.x * side) * sp, randf_range(1.0, 4.0), g]))
	for k in 2 + roundi(power * 2.0):
		var d := 0.6 + randf() * (1.2 + 2.0 * power)
		var a := u.angle() + randf_range(-0.35, 0.35)
		var sx := x + cos(a) * d
		var sy := y + sin(a) * d
		splats.add({ "x": sx, "y": sy, "h": _ground(sx, sy, h) + 0.03, "yaw": a, "sx": 1.6 + randf() * 1.6 * power, "sz": 0.9 + randf() * 0.8, "grow": 0.15, "life": randf_range(110, 130), "a": 1.0 })
	if pool: puddle(x + u.x * 0.5, y + u.y * 0.5, g, power)
func puddle(x: float, y: float, g: float, power: float) -> void:
	pools.add({ "x": x, "y": y, "h": g + 0.035, "yaw": randf() * TAU, "sx": 1.7 + 0.6 * power, "sz": 1.5 + 0.6 * power, "grow": 3.0, "life": 120.0, "a": 1.0 })
func _near_pool(x: float, y: float, r: float) -> bool:
	for it in pools.items: if Game.now - it.at < 90.0 and Vector2(it.x - x, it.y - y).length() < r: return true
	return false
## A vehicle driven through a fresh pool prints red tyre marks for about 15 m.
func tyres(dt: float) -> void:
	var p := Game.player
	var c := p.car
	if c and (c.type == "heli" or Boats.is_boat(c.type)): return
	if c == null: return
	if p.speed() > 0.8 and _near_pool(p.x, p.y, maxf(1.6, c.W * 0.8)): c.blood_m = 15.0
	if c.blood_m <= 0.0 or p.speed() < 0.5: return
	c.track_acc += p.speed() * dt
	while c.track_acc > 0.7 and c.blood_m > 0.0:
		c.track_acc -= 0.7; c.blood_m -= 0.7
		for s: float in [-1.0, 1.0]:
			var q := Vector2(-(c.L / 2 - 0.7), (c.W / 2 - 0.25) * s).rotated(p.yaw) + Vector2(p.x, p.y)
			tracks.add({ "x": q.x, "y": q.y, "h": _ground(q.x, q.y, p.h) + 0.025, "yaw": p.yaw, "sx": 0.75, "sz": 0.24, "grow": 0.0, "life": 90.0, "a": 0.9 * maxf(0.0, c.blood_m / 15.0) })
func update(dt: float) -> void:
	if not visible: return
	pools.update(); splats.update(); tracks.update()
	var n := 0
	for i in range(_drops.size() - 1, -1, -1):
		var d := _drops[i]
		d[5] -= 9.8 * dt
		d[0] += d[3] * dt; d[1] += d[4] * dt; d[2] += d[5] * dt
		_drops[i] = d
		if d[2] <= d[6]: _drops.remove_at(i)
	for d in _drops: _drop_mesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, World.to_godot(d[0], d[1], d[2]))); n += 1
	_drop_mesh.visible_instance_count = n
