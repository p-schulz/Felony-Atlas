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
const BIT := 1.5                   # ms per frame for putting up the stations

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

# The underground as mapped, see world/metro.gd: with stations, and trains that stop there.
var metro: Metro = null
var _task := -1
var _stood := false               # all of it is there
var _begun := false
var _lights := Rooms.Lights.new()
var _dark := ColorRect.new()
var _v := 0.0                      # of the train
var _z := PackedFloat64Array()     # the height of _way
var _stops: Array[float] = []      # m along it, where the front of the train stands
var _halt := 0.0                   # s it still stands
var _guests: Array[Dictionary] = []             # { unit, room, to, wait, v, leave }
var _crowd := {}                   # the station they are in

func _ready() -> void:
	add_child(_root); add_child(_signs); add_child(_lights); _root.visible = false
	var top := CanvasLayer.new()
	top.layer = 0; _dark.color = Color(0, 0, 0, 0); _dark.set_anchors_preset(Control.PRESET_FULL_RECT); _dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_dark); add_child(top)
func on() -> bool: return Game.player != null and Game.player.h < EDGE
func clear() -> void:
	doors.clear(); lines.clear(); _rails.clear(); _segs = PackedFloat64Array(); _starts = PackedFloat64Array(); _built = false; sewer = false
	_train.clear(); _next = 12.0; _bags.clear(); _took.clear(); _day = 0; _last = {}
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	metro = null; _stood = false; _begun = false; _home(); _dark.color.a = 0.0; _halt = 0.0; _stops.clear()
	for r: Node in [_root, _signs]: for c in r.get_children(): c.queue_free()
	_show(false)
func capture() -> Dictionary: return { "day": _day, "took": _took.keys() }
func restore(d: Dictionary) -> void:
	_day = int(d.get("day", 0)); _took.clear()
	for i: float in d.get("took", []): _took[int(i)] = true
## Where the player counts as being for the save: at the door taken last.
func surface() -> Vector3: return Vector3(_last.x - cos(_last.yaw) * _off(_last), _last.y - sin(_last.yaw) * _off(_last), _last.h) if _last else Game.jobs.start
func _off(d: Dictionary) -> float: return 1.1 if d.get("well") else 0.0

# ---------- the network ----------
func setup() -> void:
	clear()
	_pits()
	if _stations(): return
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
## The stairs in the street.
func _pits() -> void:
	var l := []
	for q: Dictionary in Game.world.city.get("wells", []):
		var a := Vector2(q.x, q.y)
		var u := Vector2.from_angle(q.yaw)
		var w: Vector2 = u.orthogonal() * q.wide / 2.0
		var b: Vector2 = a + u * q.len
		l.append({ "poly": PackedVector2Array([a - w, b - w, b + w, a + w]), "line": PackedVector3Array([Vector3(a.x, a.y, q.h), Vector3(b.x, b.y, q.h - q.deep)]), "pit": true })
	if l.is_empty(): return
	var r := OsmRooms.new()
	r.build(l, PackedFloat64Array())
	r.give(Game.map, 0)
func _stations() -> bool:
	var m := Metro.new()
	var gates: Array = Game.atlas.of("subway").filter(func(e: Dictionary) -> bool: return absf(e.x) < Game.world.half - 4.0 and absf(e.y) < Game.world.half - 4.0)
	if not m.design(Game.world.city.get("below", []), Game.world.city.get("wells", []), gates): return false
	metro = m
	lines = m.lines
	for d in m.doors:
		if d.well == null:
			var s := _foot(Vector2(d.x, d.y))
			if s == Vector3.INF: continue
			d.x = s.x; d.y = s.y; d.h = s.z
		doors.append(d)
		_signs.add_child(_post(d) if d.well else _sign(d))
	_task = WorkerThreadPool.add_task(m.plan.work)
	return true
## Where one can stand near an entrance; the mapped one may be inside a building here.
func _foot(at: Vector2) -> Vector3:
	var s := Vector3(at.x, at.y, Game.map.height(at.x, at.y, 1.0))
	if not is_nan(s.z) and Game.map.nav_free(s.x, s.y) and not Game.map.blocked(s.x, s.y, s.z, 1.9, 0.8, 0.9): return s
	var q := Game.atlas.door(at.x, at.y)
	return Vector3.INF if q.is_empty() or Vector2(q.x, q.y).distance_to(at) > 30.0 else Vector3(q.x, q.y, q.h)
## The light that is part of the walls.
func paint() -> void:
	if _mat: _mat.set_shader_parameter("lamp", Vector3(0.95, 1.08, 0.98) * Rooms.Lights.painted())
## Stations are put up a little per frame, from the first minute on; at once when somebody goes down before that.
func _build(ms := INF) -> void:
	if metro:
		if _stood: return
		if not _begun:
			_begun = true
			if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
			metro.plan.rooms.give(Game.map, 1)
			_mat = Rooms.material()
			paint(); _mat.set_shader_parameter("dim", Vector3(0.05, 0.06, 0.06))
			if ms < INF: return
		if not metro.plan.stand(_root, _mat, ms): return
		_stood = true
		for e: Array in metro.escalators: _root.add_child(Escalator.new(e, _mat))
		var font: Font = load("res://assets/fonts/signs/oswald.woff2")
		for s in metro.stations: for g: Array in s.get("signs", []): for side: int in [1, -1]:
			var l := Label3D.new()
			l.text = s.name if s.name else Lang.t("Underground"); l.font = font; l.font_size = 64; l.pixel_size = minf(0.0045, 2.4 / maxf(1.0, l.text.length() * 30.0)); l.outline_size = 0; l.double_sided = false
			l.position = World.to_godot(g[0].x + cos(g[1]) * 0.07 * side, g[0].y + sin(g[1]) * 0.07 * side, g[0].z); l.rotation.y = g[1] + side * PI / 2.0
			l.set_meta("low", s.z); _root.add_child(l)
		return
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
	if p.mode != PlayerBody.FOOT or Game.indoors.on(): return {}
	var down := on()
	for d in doors:
		if metro:
			# Stairs are walked; the button is for whoever finds something standing in the way.
			if d.well and not down:
				var q := (Vector2(p.x, p.y) - Vector2(d.x, d.y)).rotated(-float(d.yaw))
				var in_it: bool = q.x > 0.0 and q.x < float(d.well.len) and absf(q.y) < float(d.well.wide) / 2.0 and p.h < d.h + 0.5
				if in_it or absf(d.h - p.h) < 1.5 and q.length() < 1.3: return d
				continue
			if (Vector2(d.bx - p.x, d.by - p.y).length() < REACH and absf(d.bh - p.h) < 1.5) if down else (Vector2(d.x - p.x, d.y - p.y).length() < REACH and absf(d.h - p.h) < 1.5): return d
		elif Vector2(d.bx - p.x, d.by - p.y).length() < REACH and (down or absf(d.h - p.h) < 1.5): return d
	return {}
func use() -> bool:
	if _board(): return true
	var d := near()
	if d.is_empty(): return false
	Game.shutter.through(_pass.bind(d))
	return true
func _pass(d: Dictionary) -> void:
	var p := Game.player
	if metro:
		if on(): _up(d)
		else: _down(d)
	elif on(): p.stand(d.x, d.y, d.h, d.yaw + PI); _last = d
	else:
		_build()
		if Game.map.below_wall(d.bx, d.by) < 0.4: Bus.note.emit("Walled up."); return
		p.stand(d.bx + cos(d.yaw) * 1.2, d.by + sin(d.yaw) * 1.2, DEPTH, d.yaw); _last = d
		_next = minf(_next, 12.0)
		_loot()
		Bus.banner.emit(d.name if d.name else Lang.t("Sewer" if sewer else "Underground"), Lang.t("Nobody up there sees you"), "")
		Game.feats.note("below")
	Game.main.snap_camera()
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -3.0, 0.6)
## The cheat: to the nearest door, and down.
func dive() -> bool:
	var p := Game.player
	if on() or p.mode != PlayerBody.FOOT: return false
	var best := {}
	for d in doors: if best.is_empty() or Vector2(d.x - p.x, d.y - p.y).length() < Vector2(best.x - p.x, best.y - p.y).length(): best = d
	if best.is_empty(): return false
	p.stand(best.x, best.y, best.h, best.yaw)
	if metro: _down(best); Game.main.snap_camera(); return true
	return use()
## By the button, or where a well has no passage.
func _down(d: Dictionary) -> void:
	_build()
	Game.player.stand(d.bx, d.by, d.bh, d.yaw); _entered(d); _dark.color.a = 1.0
func _up(d: Dictionary) -> void:
	var w: Variant = d.well
	if w: Game.player.stand(d.x - cos(d.yaw) * 1.1, d.y - sin(d.yaw) * 1.1, d.h, d.yaw + PI)
	else: Game.player.stand(d.x, d.y, d.h, d.yaw + PI)
	_last = d; _dark.color.a = 1.0
func _entered(d: Dictionary) -> void:
	_last = d; _next = minf(_next, 6.0); _loot()
	Bus.banner.emit(d.name if d.name else Lang.t("Underground"), Lang.t("Nobody up there sees you"), "")
	Game.feats.note("below")
## On the stairs: below 2.2 m the street is out of sight, and the same step goes on underground.
## The nearer that step, the darker; behind it the light comes back.
func _step(dt: float) -> void:
	var p := Game.player
	_to_dark = INF
	_cross()
	var by := clampf(1.0 - _to_dark / 1.0, 0.0, 1.0)
	if _to_dark < _was_dark - 0.0005 and _to_dark < INF and p.mode == PlayerBody.FOOT: _dark.color.a = maxf(_dark.color.a, by * by * (3.0 - 2.0 * by)); _held_dark = 0.12
	_held_dark -= dt
	_was_dark = _to_dark
var _to_dark := INF                # m of height to the step
var _was_dark := INF
var _held_dark := 0.0
func _cross() -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT: return
	var down := on()
	for d in doors:
		if not d.well or absf(d.x - p.x) > 9.0 or absf(d.y - p.y) > 9.0: continue
		var q := (Vector2(p.x, p.y) - Vector2(d.x, d.y)).rotated(-float(d.yaw))
		if q.x < 0.0 or q.x > float(d.well.len) + 0.1 or absf(q.y) > float(d.well.wide) / 2.0: continue
		if d.get("cut", false):
			if not down: _to_dark = 2.2 - (d.h - p.h)
			if not down and d.h - p.h > 2.2: _down(d); Game.main.snap_camera(); _to_dark = INF
			continue
		var by := 0.0
		_to_dark = maxf(0.0, d.high - 1.4 - p.h if down else 2.2 - (d.h - p.h))
		if not down and d.h - p.h > 2.2: _build(); by = d.high - d.h
		elif down and p.h > d.high - 1.4 and p.h < d.high + 1.5: by = d.h - d.high
		if by == 0.0: continue
		p.h += by; p.fall_top += by; p.ped.place(p.x, p.y, p.h, p.yaw); _dark.color.a = 1.0; _to_dark = INF
		if down: _last = d
		else: _entered(d)
		return
## Dark for a moment.
func blink() -> void: _dark.color.a = 1.0
func lift() -> void: _dark.color.a = 0.0
func _show(yes: bool) -> void:
	_hidden = yes; _root.visible = yes
	if Game.world: Game.world.below = yes; Game.world.inside = yes and metro != null; Game.world.veil(yes); Game.world.apply_lighting()
## Lost bags, the same places every day.
func _loot() -> void:
	if _day != Game.world.day: _day = Game.world.day; _took.clear()
	for i: int in _bags.keys(): if is_instance_valid(_bags[i].node) and _bags[i] in Game.vans.bags: _bags[i].node.queue_free(); Game.vans.bags.erase(_bags[i])
	_bags.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_day, roundi(Game.jobs.start.x), 11])
	var n := 0
	if metro:
		for i in metro.spots.size():
			if n >= LOOT: break
			var at := metro.spots[rng.randi() % metro.spots.size()]
			var sum := rng.randi_range(3, 14) * 20
			if not metro.plan.rooms.inside(at.x, at.y, at.z, 0.3): continue
			n += 1
			if _took.has(n): continue
			Game.vans.drop(at.x, at.y, at.z, sum, true)
			_bags[n] = Game.vans.bags[-1]
		return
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
	if metro and not Game.indoors.on(): _step(dt)
	if _dark.color.a > 0.0 and _held_dark <= 0.0: _dark.color.a = maxf(0.0, _dark.color.a - dt * 2.4)
	var down := on() and not Game.indoors.on()
	if down != _hidden: _show(down)
	if metro and not _stood and (_begun or _task >= 0 and WorkerThreadPool.is_task_completed(_task)): _build(BIT)
	if not down:
		_train.clear()
		if not _guests.is_empty(): _home()
		if metro: _lights.off()
		return
	for i: int in _bags.keys(): if _bags[i] not in Game.vans.bags: _took[i] = true; _bags.erase(i)
	_hit -= dt
	if metro: for o: Node in _root.get_children(): if o is Escalator and o.visible: o.step(dt)
	if metro: _storeys(); _lights.step(dt, metro.plan.lamps, Color(0.86, 1.0, 0.9)); _people(dt); _line(dt); return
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
		if "last" in c: c.last = i == 1          # it ends with a cab, too
		_train.append(c)
func _along(s: float) -> Vector2:
	s = clampf(s, 0.0, _len)
	for i in _way.size() - 1:
		var l := _way[i].distance_to(_way[i + 1])
		if s <= l: return _way[i].lerp(_way[i + 1], s / maxf(l, 0.001))
		s -= l
	return _way[-1]

# ---------- stations ----------
func _storeys() -> void:
	var h := Game.player.h
	var k := clampf(roundf((Metro.TOP - h + 2.0) / Metro.LEVEL), 0.0, 3.0)
	var z := Metro.TOP - k * Metro.LEVEL
	var between := absf(h - z) > 1.4 and absf(h - z - Metro.UP) > 3.6
	for o: Node3D in _root.get_children():
		var low: float
		if o.has_meta("storey"): var s: int = o.get_meta("storey"); low = Metro.TOP - ceilf(-s / 2.0 - 1.0) * Metro.LEVEL + (Metro.UP if s & 1 else 0.0)
		else: low = o.get_meta("low", -1e3)
		o.visible = low < h + 1.7 and (low > z - 1.2 or between and low > h - 9.0)
## A train of two that stops at every platform.
func _line(dt: float) -> void:
	var p := Game.player
	var aboard := p.rides < 0
	if _train.is_empty():
		_next -= dt
		_mat.set_shader_parameter("beam", Vector4.ZERO)
		if _next <= 0.0: _next = 4.0; _start()
		return
	var goal := _len + 40.0
	for s in _stops: if s > _s - 0.05: goal = s; break
	if _halt > 0.0:
		_halt -= dt; _v = 0.0
		if _halt <= 0.0:
			_stops = _stops.filter(func(s: float) -> bool: return s > _s + 1.0)
			if _stops.is_empty() and aboard: alight(); Bus.note.emit("End of the line.")
			Game.sound.play("tram_bell", _train[0].x, _train[0].y, _train[0].h + 1.5, -6.0)
	else:
		var left := goal - _s
		_v = minf(_v + 1.1 * dt, minf(TRAIN_V, sqrt(maxf(0.0, 2.0 * 1.2 * left)) + 0.05))
		_s += _v * dt
		if goal < _len + 1.0 and goal - _s < 0.08: _halt = 9.0; _s = goal; _sides(); _change()
	if not aboard and (_s > _len + 40.0 or _halt <= 0.0 and Vector2(p.x, p.y).distance_to(_along(_s)) > AHEAD * 1.7): _train.clear(); _next = randf_range(6.0, 16.0); return
	# The doors slide while it stands, on the side of the platform.
	_leaves = move_toward(_leaves, 1.0 if _halt > 0.7 and _halt < 8.8 else 0.0, dt * 1.8)
	var gap := 0.0
	for c in _train:
		var s := _s - gap - c.L / 2.0
		gap += c.L + 0.6
		c.out = 0.0 if s > 0.0 and s < _len else 1.2
		if c.out > 0.0: c.place(1e5, 1e5, DEPTH, 0.0); continue
		var a := _at(s - c.L * 0.35)
		var b := _at(s + c.L * 0.35)
		c.place((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0 - Metro.BED + 0.28, Vector2(b.x - a.x, b.y - a.y).angle(), atan2(b.z - a.z, c.L * 0.7))
		c.v = _v; c.brake = 1 if _halt > 0.0 else 0
		if "door" in c: c.door = _leaves * float(_edges.get(c, 0.0))
		if p.mode != PlayerBody.FOOT or Game.classic.frozen() or p.h > c.h + 2.4 or p.h < c.h - 2.0: continue
		var o := CarBody.push_apart(p.x, p.y, p.yaw, 0.5, 0.5, c)
		if o.is_empty(): continue
		var side := Vector2.from_angle(c.yaw + PI / 2)
		var off := Vector2(p.x - c.x, p.y - c.y)
		if side.dot(off) < 0.0: side = -side
		for d: float in [1.75, 2.1, 2.6, 3.4]:
			var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * off.dot(Vector2.from_angle(c.yaw)) + side * d
			if not Game.map.blocked(q.x, q.y, p.h + 1.0): p.x = q.x; p.y = q.y; p.h = maxf(p.h, Game.map.height(q.x, q.y, p.h + 1.0, 1.0)); break
		if _hit > 0.0 or _v < 2.0: continue
		_hit = 1.0
		Game.sound.play("crash_2", p.x, p.y, p.h + 1.0, 0.0)
		Game.classic.hurt_player(65.0)
	if aboard:
		var c := p.car
		p.x = c.x; p.y = c.y; p.h = c.h + 0.9; p.yaw = c.yaw; p.vx = cos(c.yaw) * _v; p.vy = sin(c.yaw) * _v
	var nose := _along(minf(_s + 6.0, _len))
	_mat.set_shader_parameter("beam", Vector4(nose.x, -nose.y, 0.8 if _s < _len else 0.0, 0.0))
var _leaves := 0.0                 # how far the doors are open
var _edges := {}                   # carriage -> 1 platform on its left, -1 on its right
func _sides() -> void:
	_edges.clear()
	for c in _train:
		if c.out > 0.0: continue
		for side: float in [1.0, -1.0]:
			var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw + PI / 2 * side) * (c.W / 2.0 + 0.8)
			var h := Game.map.height(q.x, q.y, c.h + 1.2, 0.6)
			if not is_nan(h) and h > c.h + 0.3: _edges[c] = side; break
func _at(s: float) -> Vector3:
	s = clampf(s, 0.0, _len)
	for i in _way.size() - 1:
		var l := _way[i].distance_to(_way[i + 1])
		if s <= l: var k := s / maxf(l, 0.001); var q := _way[i].lerp(_way[i + 1], k); return Vector3(q.x, q.y, lerpf(_z[i], _z[i + 1], k))
		s -= l
	return Vector3(_way[-1].x, _way[-1].y, _z[-1])
func _start() -> void:
	var p := Game.player
	var from: Array = []
	for l in metro.tracks:
		var sum := 0.0
		for i in l.size() - 1: sum += Vector2(l[i].x - l[i + 1].x, l[i].y - l[i + 1].y).length()
		if sum < 70.0: continue
		for q in l: if absf(q.z - p.h) < 5.5 and Vector2(q.x - p.x, q.y - p.y).length() < 75.0: from.append(l); break
	if from.is_empty(): return
	var l: PackedVector3Array = from.pick_random().duplicate()
	if randf() < 0.5: l.reverse()
	_way = Metro.flat(l); _z.clear(); _len = 0.0; _stops.clear()
	for q in l: _z.append(q.z)
	for i in _way.size() - 1: _len += _way[i].distance_to(_way[i + 1])
	var here := 0.0
	var best := INF
	var marks := {}
	var sum := 0.0
	for i in _way.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.y), _way[i], _way[i + 1])
		if c.distance_to(Vector2(p.x, p.y)) < best: best = c.distance_to(Vector2(p.x, p.y)); here = sum + c.distance_to(_way[i])
		for s in metro.stations: for pad: Dictionary in s.platforms:
			var e := Geometry2D.get_closest_point_to_segment(pad.at, _way[i], _way[i + 1])
			var d: float = e.distance_to(pad.at)
			if d < pad.half + 4.5 and absf(_z[i] - s.z) < 1.0 and d < marks.get(pad.at, [INF])[0]: marks[pad.at] = [d, sum + e.distance_to(_way[i])]
		sum += _way[i].distance_to(_way[i + 1])
	_train.clear()
	var long := -0.6
	for i in 2:
		var c := Game.new_car("tram", 1e5, 1e5, DEPTH, 0.0, 0xf0c419, -7900 - i)
		c.lights_off = i == 1; c.rail = true
		if "last" in c: c.last = i == 1          # it ends with a cab, too
		_train.append(c); long += c.L + 0.6
	for k: Vector2 in marks:
		var s := clampf(marks[k][1] + long / 2.0, minf(long, _len), maxf(long, _len - 1.0))
		if not _stops.any(func(o: float) -> bool: return absf(o - s) < 25.0): _stops.append(s)
	_stops.sort()
	_s = maxf(0.0, here - AHEAD); _v = TRAIN_V; _halt = 0.0
	_stops = _stops.filter(func(s: float) -> bool: return s > _s + 5.0)
func _doors() -> CarBody:
	if metro == null or _halt <= 0.0: return null
	for c in _train: if c.out <= 0.0 and c.distance_to_point(Game.player.x, Game.player.y) < 1.7 and absf(c.h + 0.7 - Game.player.h) < 1.2: return c
	return null
func can_board() -> bool: return Game.player.mode == PlayerBody.FOOT and _doors() != null or Game.player.rides < 0
func _board() -> bool:
	var p := Game.player
	if p.rides < 0:
		if _halt > 0.0: alight()
		else: Bus.note.emit("Not while it moves.")
		return true
	if p.mode != PlayerBody.FOOT: return false
	var c := _doors()
	if c == null: return false
	if _stops.filter(func(s: float) -> bool: return s > _s + 1.0).is_empty(): Bus.note.emit("End of the line."); return true
	_halt = maxf(_halt, 3.5)
	if not Game.boarding.enter_train(c, false, _aboard.bind(c)): _aboard(c)
	return true
func _aboard(c: CarBody) -> void:
	if c not in _train or _halt <= 0.0: return
	Game.player.enter(c); Game.player.rides = -1; _halt = minf(_halt, 2.5)
	Game.feats.note("metro")
	Bus.note.emit("On board. Get off at any station.")
## To the nearest platform.
func alight() -> void:
	var p := Game.player
	var c := p.car
	if c == null: p.rides = 0; return
	var u := Vector2.from_angle(c.yaw)
	for l: float in [0.0, 3.0, -3.0, 6.0, -6.0]: for d: float in [2.1, 2.6, 3.2]: for side: float in [1.0, -1.0]:
		var q := Vector2(c.x, c.y) + u * l + u.orthogonal() * side * d
		var h := Game.map.height(q.x, q.y, c.h + 1.2, 0.6)
		if is_nan(h) or h < c.h + 0.3 or Game.map.blocked(q.x, q.y, h): continue
		p.stand(q.x, q.y, h, (u.orthogonal() * side).angle()); Game.boarding.leave(c, false); return
	p.stand(c.x + u.y * 1.8, c.y - u.x * 1.8, c.h - 0.2, c.yaw)

# Those who wait there.
func _home() -> void:
	for g in _guests: Game.classic.others.erase(g.unit)
	_guests.clear(); _crowd = {}
func _spot(r: Rooms.Room, edge := false) -> Vector3:
	for i in 14:
		var q := r.point((randf() - 0.5) * r.long, ((randf() - 0.5) if not edge else signf(randf() - 0.5) * 0.5) * (r.wide - 0.7))
		if (r.poly.is_empty() or Geometry2D.is_point_in_polygon(q, r.poly)) and metro.plan.rooms.inside(q.x, q.y, r.z, 0.4): return Vector3(q.x, q.y, r.z)
	return Vector3.INF
func _clear_line(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.5)
	for i in range(1, n + 1): var q := a.lerp(b, float(i) / n); if not metro.plan.rooms.inside(q.x, q.y, a.z, 0.3): return false
	return true
func _guest(r: Rooms.Room, at: Vector3) -> void:
	if at == Vector3.INF: return
	var u := Game.witness.person(null, at, randf() * TAU)
	_guests.append({ "unit": u, "room": r, "to": at, "wait": randf_range(0.0, 9.0), "v": randf_range(1.0, 1.4), "leave": false })
## How far the player is from a station: from its middle or the line along a platform, whichever is nearer.
static func _far(s: Dictionary, p: PlayerBody) -> float:
	var at := Vector2(p.x, p.y)
	var d: float = at.distance_to(s.at)
	for pad: Dictionary in s.platforms:
		var r: Rooms.Room = pad.room
		d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, r.point(-r.long / 2.0, 0.0), r.point(r.long / 2.0, 0.0))))
	return d
func _people(dt: float) -> void:
	var p := Game.player
	var here := {}
	var best := 45.0
	for s: Dictionary in metro.stations:
		if absf(s.z + 2.0 - p.h) >= 6.0: continue
		var d := _far(s, p)
		if d < best: best = d; here = s
	if here.is_empty():
		if _crowd and _far(_crowd, p) > 65.0: _home()
	elif here != _crowd:
		_home(); _crowd = here
		for pad: Dictionary in here.platforms: for i in 6: _guest(pad.room, _spot(pad.room))
		for i in 4: _guest(here.room, _spot(here.room))
	var fled: bool = Game.classic.fired < 0.4
	for g in _guests.duplicate():
		var u: Classic.Unit = g.unit
		if u not in Game.classic.others: _guests.erase(g); continue
		var o := u.officer
		var to: Vector3 = g.to
		if fled and Vector2(o.x - p.x, o.y - p.y).length() < 30.0 and g.v < 4.0:
			g.v = 4.6
			for i in 6:
				var q := _spot(g.room)
				if q != Vector3.INF and Vector2(q.x - p.x, q.y - p.y).length() > Vector2(o.x - p.x, o.y - p.y).length() + 5.0 and _clear_line(Vector3(o.x, o.y, o.h), q): g.to = q; break
		var d := Vector2(to.x - o.x, to.y - o.y)
		if d.length() < 0.15:
			if g.leave: Game.classic.others.erase(u); _guests.erase(g); continue
			o.state = 1; g.wait -= dt
			if g.wait <= 0.0:
				g.wait = randf_range(4.0, 16.0)
				var q := _spot(g.room, randf() < 0.4)
				if q != Vector3.INF and _clear_line(Vector3(o.x, o.y, o.h), q): g.to = q
			continue
		var m: float = minf(d.length(), g.v * dt)
		var dir := d.angle()
		o.state = 0; o.pace = clampf((g.v - 2.0) / 2.5, 0.0, 1.0); o.gait += m * PedBody.stride(o.pace, 0) / Game.size
		o.place(o.x + cos(dir) * m, o.y + sin(dir) * m, o.h, lerp_angle(o.yaw, dir, minf(1.0, dt * 8.0)))
## A train has stopped: some get on, some get off.
func _change() -> void:
	if _crowd.is_empty(): return
	var c := _train[0]
	for pad: Dictionary in _crowd.platforms:
		if Vector2(c.x, c.y).distance_to(pad.at) > pad.len / 2.0 + 10.0: continue
		var n := 0
		for g in _guests:
			if n >= 3 or g.room != pad.room: continue
			var o: PedBody = g.unit.officer
			var q := _edge(pad.room, Vector2(o.x, o.y))
			if q != Vector3.INF and _clear_line(Vector3(o.x, o.y, o.h), q): g.to = q; g.leave = true; n += 1
		for i in randi_range(1, 4): _guest(pad.room, _edge(pad.room, pad.room.point(randf_range(-9.0, 9.0), 0.0)))
func _edge(r: Rooms.Room, from: Vector2) -> Vector3:
	for c in _train:
		var u := Vector2.from_angle(c.yaw)
		var l := clampf((from - Vector2(c.x, c.y)).dot(u), -c.L * 0.4, c.L * 0.4)
		for side: float in [1.0, -1.0]:
			var q := Vector2(c.x, c.y) + u * l + u.orthogonal() * side * 2.05
			if metro.plan.rooms.inside(q.x, q.y, r.z, 0.3): return Vector3(q.x, q.y, r.z)
	return Vector3.INF
## The sign beside the stairs in the street.
func _post(d: Dictionary) -> Node3D:
	var p := []
	var y: float = float(d.well.wide) / 2.0 + 0.1
	p.append([Vector3(-0.3, 1.7, y), Vector3(0.1, 3.4, 0.1), Color("5d6266")]); p.append([Vector3(-0.3, 3.7, y), Vector3(0.16, 0.95, 0.95), Color("0b4ea2")])
	for x: float in [-0.09, 0.09]:
		for s: float in [-1.0, 1.0]: p.append([Vector3(-0.3 + x, 3.74, y + s * 0.2), Vector3(0.02, 0.52, 0.13), Color.WHITE])
		p.append([Vector3(-0.3 + x, 3.45, y), Vector3(0.02, 0.14, 0.53), Color.WHITE])
	var o := _mesh(p)
	o.position = World.to_godot(d.x, d.y, d.h); o.rotation.y = d.yaw
	return o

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
