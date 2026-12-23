class_name Below
extends Node3D
## Under the streets: the real tunnels of the city as mapped, with the real entrances, or sewers
## under the main streets where there are none. Down there nobody on the surface sees anything, and
## trains run. The level lies 60 m under the map (core/src/world/below.h), so the height says who
## is there.

const DEPTH := -60.0
const EDGE := -40.0
const REACH := 2.0
const LINK := 90.0                 # m from an entrance to a tunnel
const LOOT := 9
const TRAIN_V := 13.0
const AHEAD := 130.0

var doors: Array[Dictionary] = []  # { x, y, h: on the surface; bx, by: below; name, yaw }
var sewer := false
var lines: Array[PackedVector2Array] = []       # for the maps
var _rails: Array[PackedVector2Array] = []
var _segs := PackedFloat64Array()
var _starts := PackedFloat64Array()
var _built := false
var _hidden := false
var _root := Node3D.new()
var _signs := Node3D.new()
var _mat: ShaderMaterial
var _train: Array[CarBody] = []
var _way := PackedVector2Array()
var _s := 0.0                      # m along it
var _len := 0.0
var _next := 12.0
var _hit := 0.0
var _day := 0                      # loot of this day is out ..
var _took := {}                    # .. except for this
var _bags := {}                    # number -> bag
var _last: Dictionary = {}

func _ready() -> void: add_child(_root); add_child(_signs); _root.visible = false
func on() -> bool: return Game.player != null and Game.player.h < EDGE
func clear() -> void:
	doors.clear(); lines.clear(); _rails.clear(); _segs = PackedFloat64Array(); _starts = PackedFloat64Array(); _built = false; sewer = false
	_train.clear(); _next = 12.0; _bags.clear(); _took.clear(); _day = 0; _last = {}
	for r: Node in [_root, _signs]: for c in r.get_children(): c.queue_free()
	_show(false)
func capture() -> Dictionary: return { "day": _day, "took": _took.keys() }
func restore(d: Dictionary) -> void:
	_day = int(d.get("day", 0)); _took.clear()
	for i: float in d.get("took", []): _took[int(i)] = true
## Where the player counts as being for the save: at the door taken last.
func surface() -> Vector3: return Vector3(_last.x, _last.y, _last.h) if _last else Game.jobs.start

# ---------- the network ----------
func setup() -> void:
	clear()
	var halls := []
	var all := []
	for q: Dictionary in Game.world.city.get("below", []):
		var l := PackedVector2Array()
		for i in range(0, q.p.size() - 1, 2): l.append(Vector2(q.p[i], q.p[i + 1]))
		if l.size() < 2: continue
		all.append([l, q.r])
		if q.kind == "rail": _rails.append(l)
		if q.kind == "platform": halls.append([l, q.r])
	var gates: Array = Game.atlas.of("subway")
	for e: Dictionary in gates: _gate(e, halls if halls else all, all)
	if doors.size() < 2: _sewers()
	else: for q: Array in all: _lay(q[0], q[1])
	for i in doors.size(): _signs.add_child(_sign(doors[i]))
func _lay(l: PackedVector2Array, r: float) -> void:
	lines.append(l)
	for i in l.size() - 1: _segs.append_array(PackedFloat64Array([l[i].x, l[i].y, l[i + 1].x, l[i + 1].y, r]))
func _gate(e: Dictionary, halls: Array, all: Array) -> void:
	var at := Vector2(e.x, e.y)
	if doors.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.y).distance_to(at) < 14.0): return
	var to := Vector2.INF
	for list: Array in [halls, all]:
		var d := LINK
		if to != Vector2.INF: break
		for q: Array in list:
			var l: PackedVector2Array = q[0]
			for i in l.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])
				if c.distance_to(at) < d: d = c.distance_to(at); to = c
	if to != Vector2.INF: _door(at, to, e.get("name", ""))
func _door(at: Vector2, to: Vector2, title: String) -> void:
	# On the surface it needs a place to stand; the mapped one may be inside a building here.
	var s := Vector3(at.x, at.y, Game.map.height(at.x, at.y, 1.0))
	if is_nan(s.z) or not Game.map.nav_free(s.x, s.y) or Game.map.blocked(s.x, s.y, s.z, 1.9, 0.8, 0.9):
		var q := Game.atlas.door(at.x, at.y)
		if q.is_empty() or Vector2(q.x, q.y).distance_to(at) > 30.0: return
		s = Vector3(q.x, q.y, q.h)
	var lim := Game.world.half - 4.0
	if absf(s.x) > lim or absf(s.y) > lim: return
	var b := Vector2(s.x, s.y)
	if to.distance_to(b) < 3.0: to = b + Vector2(5.0, 0.0)
	var yaw := (to - b).angle()
	doors.append({ "x": s.x, "y": s.y, "h": s.z, "bx": b.x, "by": b.y, "name": title, "yaw": yaw })
	_segs.append_array(PackedFloat64Array([b.x, b.y, to.x, to.y, 1.8])); lines.append(PackedVector2Array([b, to]))
	_starts.append_array(PackedFloat64Array([b.x, b.y]))
func _sewers() -> void:
	doors.clear(); lines.clear(); _rails.clear(); _segs = PackedFloat64Array(); _starts = PackedFloat64Array(); sewer = true
	var streets: Array = []
	for rank: int in [5, 4, 3]:
		streets = Game.map.main_streets(rank)
		var sum := 0.0
		for l: PackedVector2Array in streets: for i in l.size() - 1: sum += l[i].distance_to(l[i + 1])
		if sum > 900.0: break
	for l: PackedVector2Array in streets: _lay(l, 2.0)
	# Manholes where people walk along them.
	var walks: Array = Game.jobs._walks.filter(func(q: Dictionary) -> bool: return q.h < 1.5)
	walks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return hash([roundi(a.x), roundi(a.y), 3]) < hash([roundi(b.x), roundi(b.y), 3]))
	for q: Dictionary in walks:
		if doors.size() >= 24: break
		var at := Vector2(q.x, q.y)
		if doors.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.y).distance_to(at) < 90.0): continue
		var to := Vector2.INF
		var d := 14.0
		for l: PackedVector2Array in streets: for i in l.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(at, l[i], l[i + 1])
			if c.distance_to(at) < d: d = c.distance_to(at); to = c
		if to != Vector2.INF: _door(at, to, "")
## The first time somebody goes down.
func _build() -> void:
	if _built: return
	_built = true
	Game.map.below_build(_segs, _starts)
	_mat = Materials.shader("below", { "noise": load("res://assets/textures/noise.png"), "sewer": 1.0 if sewer else 0.0 })
	for a: Array in Game.map.below_mesh(_rails):
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var o := MeshInstance3D.new()
		o.mesh = m; o.material_override = _mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(o)
	for d in doors: _root.add_child(_stairs(d))
	# One line of all pieces that follow each other.
	var rest := _rails.duplicate()
	_rails.clear()
	while rest:
		var l: PackedVector2Array = rest.pop_back()
		var more := true
		while more:
			more = false
			for back in 2:
				var end := l[-1]
				var dir := (l[-1] - l[-2]).normalized()
				for q: PackedVector2Array in rest:
					var w := q
					if q[-1].distance_to(end) < 0.3: w = q.duplicate(); w.reverse()
					if w[0].distance_to(end) > 0.3 or (w[1] - w[0]).normalized().dot(dir) < 0.8: continue
					rest.erase(q); l.append_array(w.slice(1)); more = true
					break
				l.reverse()
		_rails.append(l)

# ---------- in and out ----------
func near() -> Dictionary:
	var p := Game.player
	if p.mode != PlayerBody.FOOT: return {}
	var down := on()
	for d in doors:
		if Vector2(d.bx - p.x, d.by - p.y).length() < REACH and (down or absf(d.h - p.h) < 1.5): return d
	return {}
func use() -> bool:
	var d := near()
	if d.is_empty(): return false
	var p := Game.player
	if on(): p.stand(d.x, d.y, d.h, d.yaw + PI); _last = d
	else:
		_build()
		if Game.map.below_wall(d.bx, d.by) < 0.4: Bus.note.emit("Walled up."); return true
		p.stand(d.bx + cos(d.yaw) * 1.2, d.by + sin(d.yaw) * 1.2, DEPTH, d.yaw); _last = d
		_next = minf(_next, 12.0)
		_loot()
		Bus.banner.emit(d.name if d.name else Lang.t("Sewer" if sewer else "Underground"), Lang.t("Nobody up there sees you"), "")
		Game.feats.note("below")
	Game.main.snap_camera()
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -3.0, 0.6)
	return true
## The cheat: to the nearest door, and down.
func dive() -> bool:
	var p := Game.player
	if on() or p.mode != PlayerBody.FOOT: return false
	var best := {}
	for d in doors: if best.is_empty() or Vector2(d.x - p.x, d.y - p.y).length() < Vector2(best.x - p.x, best.y - p.y).length(): best = d
	if best.is_empty(): return false
	p.stand(best.x, best.y, best.h, best.yaw)
	return use()
func _show(yes: bool) -> void:
	_hidden = yes; _root.visible = yes
	if Game.world: Game.world.below = yes; Game.world.apply_lighting()
## Lost bags, the same places every day.
func _loot() -> void:
	if _day != Game.world.day: _day = Game.world.day; _took.clear()
	for i: int in _bags.keys(): if is_instance_valid(_bags[i].node) and _bags[i] in Game.vans.bags: _bags[i].node.queue_free(); Game.vans.bags.erase(_bags[i])
	_bags.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_day, roundi(Game.jobs.start.x), 11])
	var n := 0
	for tries in 300:
		if n >= LOOT: break
		var l := lines[rng.randi() % lines.size()]
		var i := rng.randi() % (l.size() - 1)
		var q := l[i].lerp(l[i + 1], rng.randf()) + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 2.0
		var sum := rng.randi_range(3, 14) * 20
		if Game.map.below_wall(q.x, q.y) < 0.6 or doors.any(func(d: Dictionary) -> bool: return Vector2(d.bx, d.by).distance_to(q) < 18.0): continue
		n += 1
		if _took.has(n): continue
		Game.vans.drop(q.x, q.y, DEPTH, sum, true)
		_bags[n] = Game.vans.bags[-1]

# ---------- frame ----------
func update(dt: float) -> void:
	var down := on()
	if down != _hidden: _show(down)
	if not down: _train.clear(); return
	for i: int in _bags.keys(): if _bags[i] not in Game.vans.bags: _took[i] = true; _bags.erase(i)
	_hit -= dt
	if _train.is_empty():
		_next -= dt
		_mat.set_shader_parameter("beam", Vector4.ZERO)
		if _next <= 0.0: _next = 4.0; _send()
		return
	_s += TRAIN_V * dt
	if _s > _len + 40.0 or Vector2(Game.player.x, Game.player.y).distance_to(_along(_s)) > AHEAD * 1.6: _train.clear(); _next = randf_range(14.0, 30.0); return
	var p := Game.player
	var gap := 0.0
	for c in _train:
		var s := _s - gap - c.L / 2.0
		gap += c.L + 0.6
		c.out = 0.0 if s > 0.0 and s < _len else 1.2
		if c.out > 0.0: c.place(1e5, 1e5, DEPTH, 0.0); continue
		var a := _along(s - c.L * 0.35)
		var b := _along(s + c.L * 0.35)
		c.place((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, DEPTH + 0.1, (b - a).angle())
		c.v = TRAIN_V
		if _hit > 0.0 or p.mode != PlayerBody.FOOT or Game.classic.frozen(): continue
		var o := CarBody.push_apart(p.x, p.y, p.yaw, 0.6, 0.6, c)
		if o.is_empty(): continue
		_hit = 1.0
		var side := Vector2.from_angle(c.yaw + PI / 2)
		if side.dot(Vector2(p.x - c.x, p.y - c.y)) < 0.0: side = -side
		for d: float in [2.2, 1.9, 1.7]:
			var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * Vector2(p.x - c.x, p.y - c.y).dot(Vector2.from_angle(c.yaw)) + side * d
			if not Game.map.blocked(q.x, q.y, DEPTH): p.x = q.x; p.y = q.y; break
		Game.sound.play("crash_2", p.x, p.y, p.h + 1.0, 0.0)
		Game.classic.hurt_player(65.0)
	var nose := _along(minf(_s + 6.0, _len))
	_mat.set_shader_parameter("beam", Vector4(nose.x, -nose.y, 1.1 if _s < _len else 0.0, 0.0))
	if _train and fposmod(_s, 90.0) < TRAIN_V * dt: Game.sound.play("tram_bell", nose.x, nose.y, DEPTH + 1.5, -4.0)
func _send() -> void:
	var p := Vector2(Game.player.x, Game.player.y)
	var near_ := _rails.filter(func(l: PackedVector2Array) -> bool:
		for i in l.size() - 1: if Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) < 60.0: return true
		return false)
	if near_.is_empty(): return
	_way = near_.pick_random().duplicate()
	if randf() < 0.5: _way.reverse()
	_len = 0.0
	for i in _way.size() - 1: _len += _way[i].distance_to(_way[i + 1])
	if _len < 60.0: return
	# It comes from beyond the view, not from the other end of the line.
	var d := INF
	var here := 0.0
	var sum := 0.0
	for i in _way.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(p, _way[i], _way[i + 1])
		if c.distance_to(p) < d: d = c.distance_to(p); here = sum + c.distance_to(_way[i])
		sum += _way[i].distance_to(_way[i + 1])
	_s = maxf(0.0, here - AHEAD)
	for i in 2:
		var c := Game.new_car("tram", 1e5, 1e5, DEPTH, 0.0, 0xf0c419, -7900 - i)
		c.lights_off = i == 1; c.rail = true
		_train.append(c)
func _along(s: float) -> Vector2:
	s = clampf(s, 0.0, _len)
	for i in _way.size() - 1:
		var l := _way[i].distance_to(_way[i + 1])
		if s <= l: return _way[i].lerp(_way[i + 1], s / maxf(l, 0.001))
		s -= l
	return _way[-1]
func cars() -> Array[CarBody]: return _train.filter(func(c: CarBody) -> bool: return c.out <= 0.0)

# ---------- looks ----------
static func _mesh(parts: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in parts:
		var m := BoxMesh.new()
		m.size = q[1]
		var a := m.get_mesh_arrays()
		var l := (q[2] as Color).srgb_to_linear()
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(l); st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + q[0])
	st.set_material(Game.world.mats.wet(Materials.shader("mast")))
	var o := MeshInstance3D.new()
	o.mesh = st.commit()
	return o
## On the surface: steps into the dark with a sign, or a cover.
func _sign(d: Dictionary) -> Node3D:
	var p := []
	if sewer:
		var iron := Color("3a3c3e")
		for i in 8:
			var a := i * PI / 8.0
			p.append([Vector3(cos(a) * 0.26, 0.02, sin(a) * 0.26), Vector3(0.2, 0.03, 0.2), iron]); p.append([Vector3(-cos(a) * 0.26, 0.02, -sin(a) * 0.26), Vector3(0.2, 0.03, 0.2), iron])
		p.append([Vector3(0, 0.025, 0), Vector3(0.5, 0.03, 0.5), Color("55585b")]); p.append([Vector3(0, 0.05, 0), Vector3(0.09, 0.02, 0.34), Color("17181a")])
	else:
		for i in 9: p.append([Vector3(-1.5 + i * 0.36, 0.03, 0), Vector3(0.36, 0.012 + 0.002 * (i % 2), 1.9), Color("8a8780").darkened(clampf(i * 0.12, 0.0, 0.97))])
		for s: float in [-1.0, 1.0]: p.append([Vector3(0, 0.45, s * 1.05), Vector3(3.3, 0.9, 0.16), Color("8d8a84")]); p.append([Vector3(0, 1.0, s * 1.05), Vector3(3.3, 0.06, 0.06), Color("b9bec2")])
		p.append([Vector3(1.7, 0.45, 0), Vector3(0.16, 0.9, 2.26), Color("8d8a84")])
		p.append([Vector3(-1.75, 1.6, 1.05), Vector3(0.1, 3.2, 0.1), Color("5d6266")]); p.append([Vector3(-1.75, 3.5, 1.05), Vector3(0.16, 0.95, 0.95), Color("0b4ea2")])
		for x: float in [-0.09, 0.09]:
			for s: float in [-1.0, 1.0]: p.append([Vector3(-1.75 + x, 3.54, 1.05 + s * 0.2), Vector3(0.02, 0.52, 0.13), Color.WHITE])
			p.append([Vector3(-1.75 + x, 3.25, 1.05), Vector3(0.02, 0.14, 0.53), Color.WHITE])
	var o := _mesh(p)
	o.position = World.to_godot(d.x, d.y, d.h); o.rotation.y = d.yaw
	return o
## Below: up into daylight.
func _stairs(d: Dictionary) -> Node3D:
	var p := []
	if sewer:
		for s: float in [-0.25, 0.25]: p.append([Vector3(-1.3, 1.8, s), Vector3(0.05, 3.6, 0.05), Color("b98a2a")])
		for i in 11: p.append([Vector3(-1.3, 0.3 + i * 0.32, 0), Vector3(0.05, 0.05, 0.5), Color("b98a2a")])
	else: for i in 7: p.append([Vector3(-0.3 - i * 0.2, 0.1 + i * 0.1, 0), Vector3(0.22, 0.2 + i * 0.2, 2.2), Color("a9a59c").lightened(i * 0.08)])
	p.append([Vector3(-0.2, 2.6, 0), Vector3(0.08, 0.4, 1.1), Color("0f8a45")])
	var o := _mesh(p)
	o.position = World.to_godot(d.bx, d.by, DEPTH); o.rotation.y = d.yaw
	return o
