class_name Animals
extends Node3D
## Dogs on their walk, pigeons on squares, foxes at night. None of it pays anything. A dog whose
## owner is knocked down takes it personally for a while.

const DOGS := 11                   # one in so many walkers has one
const COATS: Array[String] = ["6b4a2c", "2a2522", "c79a5c", "d8cfc0", "8a6a48", "4a4a4e"]
enum { LEASH, MAD, STRAY }

class Beast:
	var x := 0.0
	var y := 0.0
	var h := 0.0
	var yaw := 0.0
	var v := 0.0
	var gait := 0.0
	var size := 1.0
	var coat := Color.WHITE
	var owner: PedBody
	var id := 0
	var mode := LEASH
	var t := 0.0
	var bite := 0.0
	var side := 1.0
	var way := Vector2.ZERO
class Flock:
	var at := Vector2.ZERO
	var h := 0.0
	var up := 0.0                  # s in the air
	var birds: Array[Vector4] = [] # x, y off the middle, heading, phase
	var from := Vector2.ZERO       # what scared them

var dogs: Array[Beast] = []
var foxes: Array[Beast] = []
var flocks: Array[Flock] = []
var _seen := {}                    # walkers that were looked at
var _draw := {}
var _look := 0.0
var _t := 0.0
var _yap := 0.0

func _ready() -> void:
	for k: String in ["dog", "fox", "pigeon"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = _shape(k); mm.instance_count = 80 if k == "pigeon" else 24; mm.visible_instance_count = 0
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm; o.custom_aabb = AABB(Vector3(-4000, -100, -4000), Vector3(8000, 400, 8000))
		add_child(o); _draw[k] = mm
func clear() -> void:
	dogs.clear(); foxes.clear(); flocks.clear(); _seen.clear()
	for k: String in _draw: _draw[k].visible_instance_count = 0

# ---------- looks ----------
static func _shape(k: String) -> ArrayMesh:
	# [middle, size, colour, UV]: x forward, z to the side.
	var white := "ffffff"
	var b: Array = []
	if k == "pigeon": b = [[Vector3(0, 0.12, 0), Vector3(0.2, 0.1, 0.1), white, Vector2.ZERO], [Vector3(-0.15, 0.11, 0), Vector3(0.14, 0.03, 0.08), "8a8e96", Vector2.ZERO], [Vector3(0.11, 0.19, 0), Vector3(0.07, 0.08, 0.06), "5f7a78", Vector2(-1, 0)], [Vector3(0.16, 0.19, 0), Vector3(0.05, 0.02, 0.02), "d8a060", Vector2(-1, 0)],
		[Vector3(-0.01, 0.16, 0.14), Vector3(0.15, 0.015, 0.2), "b4b8c0", Vector2(2, 0)], [Vector3(-0.01, 0.16, -0.14), Vector3(0.15, 0.015, 0.2), "b4b8c0", Vector2(2, 0)], [Vector3(0, 0.03, 0.025), Vector3(0.015, 0.07, 0.015), "d06a50", Vector2(0.01, 0.07)], [Vector3(0, 0.03, -0.025), Vector3(0.015, 0.07, 0.015), "d06a50", Vector2(0.51, 0.07)]]
	else:
		var fox := k == "fox"
		var dark := "3a2a22" if fox else "d0d0d0"
		b = [[Vector3(0, 0.42, 0), Vector3(0.62, 0.22, 0.2), white, Vector2.ZERO], [Vector3(0.3, 0.44, 0), Vector3(0.12, 0.26, 0.21), white if not fox else "f4e8d8", Vector2.ZERO], [Vector3(0.42, 0.62, 0), Vector3(0.22, 0.17, 0.17), white, Vector2.ZERO], [Vector3(0.57, 0.58, 0), Vector3(0.16, 0.09, 0.09), white if not fox else "f4e8d8", Vector2.ZERO], [Vector3(0.65, 0.61, 0), Vector3(0.03, 0.04, 0.05), "141010", Vector2.ZERO],
			[Vector3(0.38, 0.75, 0.06), Vector3(0.05, 0.12 if fox else 0.08, 0.05), dark, Vector2.ZERO], [Vector3(0.38, 0.75, -0.06), Vector3(0.05, 0.12 if fox else 0.08, 0.05), dark, Vector2.ZERO],
			[Vector3(-0.42, 0.46 if fox else 0.56, 0), Vector3(0.36 if fox else 0.22, 0.13 if fox else 0.06, 0.13 if fox else 0.05), white, Vector2.ZERO]]
		if fox: b.append([Vector3(-0.63, 0.46, 0), Vector3(0.1, 0.1, 0.1), "f4f0e8", Vector2.ZERO])
		for q: Array in [[0.24, 0.07, 0.01], [0.24, -0.07, 0.51], [-0.24, 0.07, 0.51], [-0.24, -0.07, 0.01]]: b.append([Vector3(q[0], 0.17, q[1]), Vector3(0.07, 0.34, 0.06), dark, Vector2(q[2], 0.34)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in b:
		var m := BoxMesh.new()
		m.size = q[1]
		var a := m.get_mesh_arrays()
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(str(q[2])).srgb_to_linear()); st.set_uv(q[3]); st.set_normal(nor[i]); st.add_vertex(pos[i] + q[0])
	st.set_material(Materials.shader("animal"))
	return st.commit()
func _show(list: Array[Beast], mm: MultiMesh) -> void:
	var n := mini(list.size(), mm.instance_count)
	mm.visible_instance_count = n
	for i in n:
		var d := list[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, d.yaw).scaled(Vector3.ONE * d.size * Game.size), World.to_godot(d.x, d.y, d.h)))
		mm.set_instance_color(i, d.coat); mm.set_instance_custom_data(i, Color(d.gait, clampf(d.v * 0.28, 0.0, 0.75), 0.0, 0.0))

# ---------- frame ----------
func update(dt: float) -> void:
	_t += dt; _look -= dt; _yap -= dt
	var p := Game.player
	if _look <= 0.0: _look = 0.7; _find(p)
	for d: Beast in dogs.duplicate(): _dog(d, dt)
	for d: Beast in foxes.duplicate(): _fox(d, dt)
	_show(dogs, _draw.dog); _show(foxes, _draw.fox)
	var mm: MultiMesh = _draw.pigeon
	var n := 0
	for f: Flock in flocks.duplicate():
		_birds(f, dt)
		for b in f.birds:
			if n >= mm.instance_count: break
			var a := b.z
			var q := f.at + Vector2(b.x, b.y)
			var z := f.h
			if f.up > 0.0:
				var out := (Vector2(b.x, b.y) * 0.6 + f.at - f.from).normalized().rotated(sin(b.w * 9.0) * 0.5)
				q += out * f.up * f.up * 2.6; z += f.up * (3.2 + sin(b.w * 5.0)); a = out.angle()
			else: a += sin(_t * 0.4 + b.w) * 1.2
			var peck := maxf(0.0, sin(_t * 5.0 + b.w * 7.0)) if f.up == 0.0 and sin(_t * 0.7 + b.w * 3.0) > 0.0 else 0.0
			mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 1.15 * Game.size), World.to_godot(q.x, q.y, z)))
			mm.set_instance_color(n, Color(0.2, 0.22, 0.27) if fmod(b.w, 1.0) < 0.8 else Color(0.75, 0.72, 0.68))
			mm.set_instance_custom_data(n, Color(_t + b.w, 0.0, 1.0 if f.up > 0.0 else 0.0, peck)); n += 1
	mm.visible_instance_count = n
func _find(p: PlayerBody) -> void:
	if Game.traffic and dogs.size() < 10:
		for q: PedBody in Game.traffic.peds_near(p.x, p.y, 70.0):
			if _seen.has(q.id): continue
			_seen[q.id] = true
			if q.ride or q.state != 0 or hash([q.id, 77]) % DOGS: continue
			var d := Beast.new()
			d.owner = q; d.id = q.id; d.x = q.x; d.y = q.y; d.h = q.h; d.yaw = q.yaw
			d.coat = Color(COATS[hash([q.id, 5]) % COATS.size()]).srgb_to_linear() * 1.6; d.size = 0.62 + 0.45 * (hash([q.id, 6]) % 100) / 100.0; d.side = 1.0 if q.id % 2 else -1.0
			dogs.append(d)
	if _seen.size() > 3000: _seen.clear()
	# Foxes: from eleven to five, one at a time.
	var hour: float = Game.world.hour
	if (hour > 22.5 or hour < 5.0) and foxes.is_empty() and randf() < 0.05 and Game.jobs:
		var spots := Game.jobs._walks.filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d > 35.0 and d < 60.0)
		if spots:
			var s: Dictionary = spots[randi() % spots.size()]
			var f := Beast.new()
			f.x = s.x; f.y = s.y; f.h = s.h; f.yaw = randf() * TAU; f.coat = Color("c8581c").srgb_to_linear() * 1.2; f.size = 0.72; f.way = Vector2(p.x - s.x, p.y - s.y).normalized().rotated(randf_range(-1.0, 1.0))
			foxes.append(f)
	# Pigeons by day, where there is room.
	flocks = flocks.filter(func(f: Flock) -> bool: return f.at.distance_to(Vector2(p.x, p.y)) < 95.0 and f.up < 4.5)
	if hour < 6.5 or hour > 20.5 or Game.world.weather.rain > 0.3 or flocks.size() >= 3 or Game.jobs._walks.is_empty(): return
	for i in 12:
		var q: Dictionary = Game.jobs._walks[randi() % Game.jobs._walks.size()]
		var at := Vector2(q.x, q.y)
		var d := at.distance_to(Vector2(p.x, p.y))
		if d < 28.0 or d > 85.0 or Game.map.near_lane(q.x, q.y, 9.0, false) >= 0 or not Jobs.roomy(Game.map, q.x, q.y, q.h) or flocks.any(func(f: Flock) -> bool: return f.at.distance_to(at) < 25.0): continue
		var f := Flock.new()
		f.at = at; f.h = q.h
		for k in randi_range(6, 16):
			var o := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 2.8)
			if Game.map.blocked(at.x + o.x, at.y + o.y, q.h) or absf(Game.map.height(at.x + o.x, at.y + o.y, q.h, 0.5) - q.h) > 0.06: continue
			f.birds.append(Vector4(o.x, o.y, randf() * TAU, randf() * 20.0))
		if f.birds.size() > 3: flocks.append(f)
		break
func _birds(f: Flock, dt: float) -> void:
	if f.up > 0.0: f.up += dt; return
	var p := Game.player
	var d := f.at.distance_to(Vector2(p.x, p.y))
	var fast := p.speed() if p.mode == PlayerBody.CAR else absf(p.v)
	if d < 4.0 + fast * 0.6 and absf(p.h - f.h) < 6.0 or Game.classic.fired < 0.2 and d < 50.0: f.from = Vector2(p.x, p.y)
	elif Game.traffic and fposmod(_t, 0.5) < dt:
		var c := Game.traffic.vehicles_near(f.at.x, f.at.y, 5.0)
		if c.is_empty(): return
		f.from = Vector2(c[0].x, c[0].y)
	else: return
	f.up = 0.01
	Game.sound.play("flutter", f.at.x, f.at.y, f.h + 1.0, -4.0)
func _go(d: Beast, to: Vector2, most: float, dt: float) -> void:
	var way := to - Vector2(d.x, d.y)
	var l := way.length()
	var want := clampf(l * 2.4, 0.0, most) if l > 0.12 else 0.0
	d.v = move_toward(d.v, want, dt * 12.0)
	if l > 0.05: d.yaw = lerp_angle(d.yaw, way.angle(), minf(1.0, dt * 9.0))
	var step := way.normalized() * minf(l, d.v * dt)
	d.gait = fmod(d.gait + d.v * dt * 1.25, 1000.0)
	if d.mode != LEASH and Game.map.blocked(d.x + step.x, d.y + step.y, d.h + 0.1): d.way = d.way.rotated(1.3); d.v *= 0.5; return
	d.x += step.x; d.y += step.y
	var h := Game.map.height(d.x, d.y, d.h, 0.8)
	if not is_nan(h) and absf(h - d.h) < 1.5: d.h = h
func _dog(d: Beast, dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	var far := Vector2(d.x - p.x, d.y - p.y).length()
	if far > 95.0: dogs.erase(d); _seen.erase(d.id); return
	match d.mode:
		LEASH:
			if not d.owner.is_simulated():
				# Struck down: somebody pays. Just out of the picture: so is the dog.
				var down := k.downed.any(func(q: Dictionary) -> bool: return q.ped.id == d.id)
				d.owner = null
				if not down: dogs.erase(d); return
				d.mode = MAD if k.on and far < 25.0 else STRAY; d.t = 11.0; d.way = Vector2.from_angle(randf() * TAU)
				return
			var q := d.owner
			var f := Vector2.from_angle(q.yaw)
			var lead := 0.9 + 0.5 * sin(_t * 0.5 + d.id)
			_go(d, Vector2(q.x + q.ox, q.y + q.oy) + f * lead + f.orthogonal() * d.side * 0.75, 4.5, dt)
			d.h = q.h if absf(d.h - q.h) > 0.7 else d.h
			if far < 7.0 and _yap <= 0.0 and randf() < dt * 0.12: _yap = 4.0; Game.sound.play("bark", d.x, d.y, d.h + 0.5, -8.0, 1.5 - 0.6 * d.size)
		MAD:
			d.t -= dt; d.bite -= dt
			_go(d, Vector2(p.x, p.y), 6.4, dt)
			if _yap <= 0.0: _yap = 1.3; Game.sound.play("bark", d.x, d.y, d.h + 0.5, -2.0, 1.4 - 0.6 * d.size)
			if far < 1.1 and d.bite <= 0.0 and p.mode == PlayerBody.FOOT and absf(p.h - d.h) < 1.0: d.bite = 1.1; k.hurt_player(4.0)
			if d.t <= 0.0 or k.frozen(): d.mode = STRAY; d.way = Vector2(d.x - p.x, d.y - p.y).normalized()
		STRAY: _go(d, Vector2(d.x, d.y) + d.way * 4.0, 5.0, dt)
	# Too slow for a car, too quick to be hurt.
	if p.mode == PlayerBody.CAR and not p.aloft and p.speed() > 3.0 and p.car.distance_to_point(d.x, d.y) < 0.8:
		var side := signf(Vector2.from_angle(p.yaw).cross(Vector2(d.x - p.x, d.y - p.y)))
		var o := Vector2.from_angle(p.yaw).orthogonal() * -side * -1.0
		d.x += o.x * dt * 9.0; d.y += o.y * dt * 9.0
func _fox(d: Beast, dt: float) -> void:
	var p := Game.player
	var far := Vector2(d.x - p.x, d.y - p.y).length()
	d.t += dt
	if far > 75.0 or d.t > 90.0 and far > 30.0: foxes.erase(d); return
	d.mode = STRAY
	if far < 11.0: d.way = Vector2(d.x - p.x, d.y - p.y).normalized().rotated(0.3); _go(d, Vector2(d.x, d.y) + d.way * 4.0, 8.0, dt)
	elif sin(d.t * 0.6) > -0.35: _go(d, Vector2(d.x, d.y) + d.way * 4.0, 2.4, dt)
	else: d.v = move_toward(d.v, 0.0, dt * 6.0)
