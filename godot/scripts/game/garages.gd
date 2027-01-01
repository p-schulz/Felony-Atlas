class_name Garages
extends Node3D
## The garage of a safe house: a roller door in the wall next to the entrance, and behind it a room one
## drives into. Where it fits says the map (OsmMap.walls_near): a stretch of wall with enough house behind
## it and a free way out to the street. While the door is open the house has a hole there, for bodies
## (WalkGrid::Hollow) and for the eye (bay_away() in shaders/cut.gdshaderinc). A vehicle inside is repaired,
## and kept once the door is shut: the last of Places.housed stands in the room.

const DOOR := 3.1                  # m wide, for people of full size
const TALL := 2.6
const DEEP := 7.0
const SIDE := 0.7                  # the room is that much wider than the door, on both sides
const LIFT := 0.35                 # and that much higher
const FAR: Array[float] = [26.0, 45.0, 60.0]      # m from the entrance: with a street before it; in a pedestrian area; with bins in the way
const SEEN := 110.0
const COMES := 15.0                # m: the door opens for a vehicle
const SECS := 1.3                  # to roll up
const SLATS := 9
const NOT := ["tank", "heli", "speedboat", "rowboat", "trailer", "caravan", "bus", "truck"]

class Bay:
	var id: String
	var at: Vector2                # the middle of the doorway
	var into: Vector2              # into the house
	var h: float
	var open := 0.0
	var node: Node3D
	var slats: Array[MeshInstance3D] = []
	var car: CarBody               # taken out of Places.housed, as long as the door is open
	var told := ""
	func t(x: float, y: float) -> float: return (Vector2(x, y) - at).dot(into)
	func s(x: float, y: float) -> float: return absf((Vector2(x, y) - at).cross(into))

var all := {}                      # id of a safe house -> Bay, null: there is no room for one
var _look := 0.0
var _cut: Bay                      # whose hole is drawn
var _shell: ArrayMesh
var _slat: ArrayMesh
var _lamp: ArrayMesh

func clear() -> void:
	for id: String in all: if all[id]: all[id].node.queue_free()
	all.clear(); _look = 0.0; _cut = null; _shell = null; _slat = null; _lamp = null
	_hole()

# ---------- where ----------
## The bay next to that door; null: none fits. Needs the walls around it to be loaded.
func find(q: Dictionary) -> Bay:
	for i in FAR.size():
		var o := _find(q, i)
		if o: return o
	return null
func _find(q: Dictionary, how: int) -> Bay:
	var k := Game.size
	var m := Game.map
	var w := m.walls_near(q.x, q.y, FAR[how])
	var spots: Array[Array] = []
	var door := Vector2(q.x, q.y)
	for i in range(0, w.size(), 8):
		var a := Vector2(w[i], w[i + 1])
		var b := Vector2(w[i + 2], w[i + 3])
		var l := a.distance_to(b)
		var need := DOOR * k + 0.8
		if l < need or absf(w[i + 4] - q.h) > 2.5 or absf(w[i + 5]) < 1.0: continue
		var n := Vector2(w[i + 6], w[i + 7]).normalized()
		var steps := int((l - need) / 0.7)
		for j in steps + 1:
			var at := a.lerp(b, (need / 2.0 + (l - need) * (j / maxf(1.0, steps))) / l)
			var d := at.distance_to(door)
			if d > FAR[how] or d < DOOR * k / 2.0 + 1.3: continue
			spots.append([d + (5.0 if w[i + 5] < 0.0 else 0.0) + (0.0 if n.dot(Vector2.from_angle(q.yaw)) > 0.7 else 6.0), at, -n])
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for s in spots:
		var h := _fits(s[1], s[2], q.h, how)
		if is_nan(h): continue
		var o := Bay.new()
		o.id = q.id; o.at = s[1]; o.into = s[2]; o.h = h
		return o
	return null
## The height of its floor; NaN: no.
func _fits(at: Vector2, into: Vector2, ref: float, how: int) -> float:
	var k := Game.size
	var m := Game.map
	var side := into.orthogonal()
	var front := at - into * 1.4
	var h := m.height(front.x, front.y, ref + 0.3, 1.0)
	if is_nan(h) or absf(h - ref) > 1.5: return NAN
	# A level doorstep, and nothing but house behind it.
	for u: float in [-0.5, 0.5]:
		var e := front + side * DOOR * k * u
		var g := m.height(e.x, e.y, h + 0.3, 0.8)
		if is_nan(g) or absf(g - h) > 0.16 or m.blocked(e.x, e.y, g): return NAN
	var wide := (DOOR / 2.0 + SIDE) * k
	for d: float in [1.0, 2.6, 4.3, DEEP * k]:
		for u: float in [-1.0, 0.0, 1.0]:
			var e := at + into * d + side * wide * u
			if not m.blocked(e.x, e.y, h, 0.4) or not m.blocked(e.x, e.y, h + 1.8 * k, 0.4) or m.height(e.x, e.y, 1e4) < h + (TALL + LIFT) * k + 0.1: return NAN
	for p: Dictionary in Game.places.list: if p.id != "" and Vector2(p.x, p.y).distance_to(front) < DOOR * k / 2.0 + 1.0: return NAN
	for p: Dictionary in m.signs(): if absf(p.h - h) < 8.0 and (Vector2(p.x, p.y) - at).length() < DOOR * k / 2.0 + 0.9: return NAN
	var booth := Game.jobs.booth_at - at
	if absf(booth.cross(into)) < DOOR * k / 2.0 + 0.8 and booth.dot(into) < 0.0 and booth.dot(into) > -12.0: return NAN
	# Straight out to a lane, in a vehicle as large as they come here.
	var yaw := (-into).angle()
	var last := h
	var d := 1.3 + 2.85 * k
	while d < (24.0 if how == 0 else 9.0):
		var e := at - into * d
		var g := m.height(e.x, e.y, last + 0.2, 0.6)
		if is_nan(g) or absf(g - last) > 0.3 or m.wet(e.x, e.y) == 1 or m.car_blocked(e.x, e.y, yaw, 5.6 * k, 2.3 * k, g, 2.0 * k, 9.0 if how == 2 else -1.0): return NAN
		last = g
		var l := Game.jobs.near_lane(e.x, e.y, 3.0)
		if l and absf(l.h - g) < 1.5: return h
		d += 1.0
	if how == 0: return NAN
	# Over the square, if a car gets from there to a street at all.
	var e := at - into * (d - 1.0)
	var l := Game.jobs.near_lane(e.x, e.y, 80.0)
	return h if l and m.nav_free(e.x, e.y) and m.car_joined(e.x, e.y, l.x, l.y) else NAN

# ---------- who may ----------
static func takes(c: CarBody) -> bool: return not c.type in NOT and not c.police and not c.job and not c.wreck and c.burn <= 0.0
## In its room, or in its doorway.
func bay_at(x: float, y: float, h: float) -> Bay:
	for id: String in all:
		var o: Bay = all[id]
		if o and absf(h - o.h) < 1.5 and o.t(x, y) > 0.0 and o.t(x, y) < DEEP * Game.size and o.s(x, y) < (DOOR / 2.0 + SIDE) * Game.size: return o
	return null
## Where a body that stands in a garage comes out again: x, y, height.
func outside(x: float, y: float, h: float, by := 1.6) -> Vector3:
	var o := bay_at(x, y, h)
	if o == null: return Vector3(x, y, h)
	var e := o.at - o.into * by
	return Vector3(e.x, e.y, o.h)
func _wanted(o: Bay) -> bool:
	var p := Game.player
	if absf(p.h - o.h) > 3.0: return false
	var t := o.t(p.x, p.y)
	if bay_at(p.x, p.y, p.h) == o: return true
	if not Game.places.owned.has(o.id) or Game.classic.heat >= 1.0 or Game.classic.frozen(): return false
	if p.mode == PlayerBody.CAR:
		if p.rides or p.aloft or not takes(p.car) or Game.trailers.on: return false
		return t < 0.0 and -t < COMES and o.s(p.x, p.y) < 7.0 and p.speed() < 14.0
	return t > -(4.5 if o.open > 0.0 else 3.5) and o.s(p.x, p.y) < 3.0 and (o.car != null or not Game.places.housed.get(o.id, []).is_empty())
## Is somebody or something in the way of the door?
func _in_door(o: Bay) -> Array[CarBody]:
	var out: Array[CarBody] = []
	for c: CarBody in Game.boxes_near(o.at.x, o.at.y, 9.0, null):
		if absf(c.h - o.h) > 2.0 or o.s(c.x, c.y) > DOOR: continue
		var t := o.t(c.x, c.y)
		var half := absf(Vector2.from_angle(c.yaw).dot(o.into)) * c.L / 2.0 + absf(Vector2.from_angle(c.yaw).cross(o.into)) * c.W / 2.0
		if t - half < 0.15 and t + half > -0.35: out.append(c)
	return out

# ---------- frame ----------
func update(dt: float) -> void:
	var p := Game.player
	if Game.now - _look > 0.5 or Game.now < _look:
		_look = Game.now
		for q in Game.places.list:
			if q.kind != "house": continue
			var d := Vector2(q.x - p.x, q.y - p.y).length()
			if d < SEEN and not all.has(q.id) and Game.map.walls_near(q.x, q.y, 6.0).size() > 0:
				var o := find(q)
				all[q.id] = o
				if o: _raise(o); _make_way(o)
				break                  # one at a time
			if all.get(q.id): all[q.id].node.visible = d < SEEN + 30.0
	var near: Bay = null
	var best := 60.0
	for id: String in all:
		var o: Bay = all[id]
		if o == null: continue
		var d := o.at.distance_to(Vector2(p.x, p.y))
		if o.open > 0.0: d -= 100.0      # its hole has to be seen before all others
		if d < best: best = d; near = o
		if d < 30.0 or o.open > 0.0: _run(o, dt)
	if near != _cut or _cut: _cut = near; _hole()
func _run(o: Bay, dt: float) -> void:
	var p := Game.player
	var up := _wanted(o)
	if up and o.open <= 0.0: _take_out(o)
	if not up and o.open > 0.0:
		var stuck := _in_door(o)
		# Whoever left it half way in does not want it half way out.
		if o.at.distance_to(Vector2(p.x, p.y)) > 12.0: for c in stuck: if c.used and Game.parked.has(c) and takes(c): _push_in(o, c); stuck = []; break
		if not stuck.is_empty() or p.mode == PlayerBody.FOOT and absf(o.t(p.x, p.y)) < 0.9 and o.s(p.x, p.y) < DOOR: up = true
	var was := o.open
	o.open = move_toward(o.open, 1.0 if up else 0.0, dt / SECS)
	if (was == 0.0) != (o.open == 0.0) or (was == 1.0) != (o.open == 1.0) and not up: Game.sound.play("roll", o.at.x, o.at.y, o.h + 2.0, -4.0, 0.7)
	if was != o.open:
		_roll(o)
		if (was > 0.7) != (o.open > 0.7) or (was == 0.0) != (o.open == 0.0): _holes()
		if o.open == 0.0: _put_away(o)
	if o.open == 0.0: o.told = ""; return
	_serve(o)
## Stands it in, for nothing. Only when it is all the way in.
func _serve(o: Bay) -> void:
	var p := Game.player
	if p.mode != PlayerBody.CAR or p.rides or p.speed() > 0.6:
		if p.mode == PlayerBody.CAR and o.told != "full" and o.car and o.car != p.car and o.t(p.x, p.y) < 0.0 and o.open > 0.5: o.told = "full"; Bus.note.emit("The garage is full.")
		return
	var c := p.car
	if bay_at(p.x, p.y, p.h) != o or not takes(c) or _in_door(o).has(c) or o.told == "in": return
	o.told = "in"
	mend(c)
	Game.sound.play("pickup", p.x, p.y, p.h + 1.0, -6.0)
	Bus.note.emit("Good as new. It stays here when the door is shut.")
	Game.save.due = true
static func mend(c: CarBody) -> void:
	c.hp = Classic.max_hp(c); c.flat = false; c.smoke = 0.0; c.blood_m = 0.0
	Damage.mend(c); Game.classic.smoking.erase(c)

# ---------- kept ----------
func _kept(o: Bay) -> Array:
	if not Game.places.housed.has(o.id): Game.places.housed[o.id] = []
	return Game.places.housed[o.id]
## What stood there last is there when the door goes up; for a vehicle there is room as long as there is.
func _take_out(o: Bay) -> void:
	var l := _kept(o)
	if o.car or l.is_empty() or Game.player.mode == PlayerBody.CAR and l.size() < Places.HOUSED: return
	var at := o.at + o.into * DEEP * Game.size * 0.52
	var c := SaveGame.unpack(l.pop_back(), -47000 - (Time.get_ticks_msec() % 4000))
	c.place(at.x, at.y, o.h, (-o.into).angle())
	c.curb = false; c.loose = true; c.used = true
	Game.parked.add(c); o.car = c
## All that stands in there when it is shut. More than fits is not possible: the door showed a full garage.
func _put_away(o: Bay) -> void:
	for c: CarBody in Game.parked.near(o.at.x, o.at.y, 12.0):
		if bay_at(c.x, c.y, c.h) != o or c.wreck: continue
		Game.parked.erase(c)
		if takes(c): mend(c); c.lights_off = true; _kept(o).append(SaveGame._pack(c))
		Game.save.due = true
	o.car = null
## Is it in a garage that counts it among its own once it is shut?
func holds(c: CarBody) -> bool: return takes(c) and bay_at(c.x, c.y, c.h) != null
## Places.housed as if all doors were shut: for a world that is saved meanwhile.
func kept() -> Dictionary:
	var out := Game.places.housed.duplicate(true)
	for id: String in all:
		var o: Bay = all[id]
		if o == null or o.open <= 0.0: continue
		for c: CarBody in Game.parked.near(o.at.x, o.at.y, 12.0): if bay_at(c.x, c.y, c.h) == o and takes(c):
			if not out.has(id): out[id] = []
			out[id].append(SaveGame._pack(c))
	return out
func _push_in(o: Bay, c: CarBody) -> void:
	var at := o.at + o.into * DEEP * Game.size * 0.52
	c.place(at.x, at.y, o.h, (-o.into).angle()); c.v = 0.0
## Nobody parks in front of it. The map did not know.
func _make_way(o: Bay) -> void:
	for c: CarBody in Game.parked.near(o.at.x, o.at.y, 24.0):
		if c.curb and not c.used and o.t(c.x, c.y) < 0.0 and o.s(c.x, c.y) < DOOR / 2.0 + c.L / 2.0 and absf(c.h - o.h) < 2.0:
			if not CarBody.push_apart(o.at.x - o.into.x * 8.0, o.at.y - o.into.y * 8.0, o.into.angle(), 16.0, DOOR * Game.size, c).is_empty(): Game.parked.erase(c)

# ---------- to see ----------
func _holes() -> void:
	var a := PackedFloat64Array()
	var k := Game.size
	for id: String in all:
		var o: Bay = all[id]
		if o and o.open > 0.7: a.append_array([o.at.x, o.at.y, o.into.x, o.into.y, DOOR * k, SIDE * k, DEEP * k, o.h, TALL * k])
	if Game.map: Game.map.set_hollows(a)
func _hole() -> void:
	var o := _cut
	var k := Game.size
	if Game.world and Game.world.mats: Game.world.mats.set_open(o != null and o.open > 0.0, Materials.BY_GARAGE)
	RenderingServer.global_shader_parameter_set("lx_bay", Vector4(o.at.x, o.h, -o.at.y, TALL * k) if o else Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("lx_bay_to", Vector4(o.into.x, -o.into.y, DOOR * k / 2.0, DEEP * k) if o else Vector4.ZERO)
func _raise(o: Bay) -> void:
	if _shell == null: _make()
	o.node = Node3D.new()
	o.node.position = World.to_godot(o.at.x, o.at.y, o.h)
	o.node.rotation.y = o.into.angle()
	o.node.scale = Vector3.ONE * Game.size
	var shell := MeshInstance3D.new()
	shell.mesh = _shell
	o.node.add_child(shell)
	for i in SLATS:
		var s := MeshInstance3D.new()
		s.mesh = _slat
		o.node.add_child(s); o.slats.append(s)
	var l := OmniLight3D.new()
	l.position = Vector3(3.4, TALL - 0.1, 0); l.omni_range = 7.0; l.light_color = Color("ffe9c4"); l.light_energy = 1.6; l.visible = false
	o.node.add_child(l); o.node.set_meta("lamp", l)
	add_child(o.node)
	_roll(o)
func _roll(o: Bay) -> void:
	var one := TALL / SLATS
	for i in SLATS:
		var y := i * one + smoothstep(0.0, 1.0, o.open) * TALL
		o.slats[i].position = Vector3(-0.07, y, 0)
		o.slats[i].visible = y < TALL - 0.02
	o.node.get_meta("lamp").visible = o.open > 0.0
## x points into the house, z along the wall; metres of full size.
func _make() -> void:
	var it: Array[SurfaceTool] = [SurfaceTool.new()]      # a lambda keeps the value a variable had
	var st := it[0]
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(x: float, y: float, z: float, a: float, b: float, d: float, c: String) -> void:       # middle, underside; size
		var m := BoxMesh.new()
		m.size = Vector3(a, b, d)
		var r := m.get_mesh_arrays()
		it[0].set_color(Color(c).srgb_to_linear())
		for i: int in r[Mesh.ARRAY_INDEX]: it[0].set_normal(r[Mesh.ARRAY_NORMAL][i]); it[0].add_vertex(r[Mesh.ARRAY_VERTEX][i] + Vector3(x, y + b / 2.0, z))
	# One side only: from above and from behind one looks into the room.
	var face := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, hue: String) -> void:
		st.set_color(Color(hue).srgb_to_linear()); st.set_normal(n)
		var l := [a, b, c, a, c, d]
		if (b - a).cross(c - a).dot(n) > 0.0: l.reverse()
		for v: Vector3 in l: st.add_vertex(v)
	var w := DOOR / 2.0 + SIDE
	var t := TALL + LIFT
	var f := 0.035
	var wall := "b9b4a8"
	var low := "5f6b66"
	var d0 := DOOR / 2.0
	face.call(Vector3(-0.1, f, -d0), Vector3(DEEP, f, -d0), Vector3(DEEP, f, d0), Vector3(-0.1, f, d0), Vector3.UP, "77756f")
	for s: float in [-1.0, 1.0]:
		face.call(Vector3(0.35, f, s * d0), Vector3(DEEP, f, s * d0), Vector3(DEEP, f, s * w), Vector3(0.35, f, s * w), Vector3.UP, "6e6c67")
		for b: Array in [[0.0, 1.1, low], [1.1, 1.18, "d8b21e"], [1.18, t, wall]]:
			face.call(Vector3(0.35, b[0], s * w), Vector3(DEEP, b[0], s * w), Vector3(DEEP, b[1], s * w), Vector3(0.35, b[1], s * w), Vector3(0, 0, -s), b[2])
			if s > 0.0: face.call(Vector3(DEEP, b[0], -w), Vector3(DEEP, b[0], w), Vector3(DEEP, b[1], w), Vector3(DEEP, b[1], -w), Vector3.LEFT, b[2])
		face.call(Vector3(0.35, 0, s * d0), Vector3(0.35, 0, s * w), Vector3(0.35, t, s * w), Vector3(0.35, t, s * d0), Vector3.RIGHT, wall)
		face.call(Vector3(0, 0, s * d0), Vector3(0.35, 0, s * d0), Vector3(0.35, TALL, s * d0), Vector3(0, TALL, s * d0), Vector3(0, 0, -s), "4a4d50")
		box.call(-0.06, 0, s * (d0 + 0.08), 0.16, TALL, 0.16, "4a4d50")                        # the rails of the door
		box.call(3.0, f, s * 1.15, 5.2, 0.006, 0.08, "d8b21e")
	face.call(Vector3(0.35, TALL, -d0), Vector3(0.35, TALL, d0), Vector3(0.35, t, d0), Vector3(0.35, t, -d0), Vector3.RIGHT, wall)
	face.call(Vector3(0, TALL, -d0), Vector3(0.35, TALL, -d0), Vector3(0.35, TALL, d0), Vector3(0, TALL, d0), Vector3.DOWN, "4a4d50")
	face.call(Vector3(0.35, t, -w), Vector3(DEEP, t, -w), Vector3(DEEP, t, w), Vector3(0.35, t, w), Vector3.DOWN, "8d8a83")
	box.call(-0.12, TALL, 0, 0.28, 0.34, DOOR + 0.32, "3a3d40")                               # the box it rolls into
	# A shelf with cans and a crate, tyres, tools on the wall.
	for y: float in [0.5, 1.15, 1.8]: box.call(DEEP - 0.22, y, -0.9, 0.38, 0.04, 2.0, "7d5a36")
	for z: float in [-1.88, 0.08]: box.call(DEEP - 0.22, f, z, 0.38, 1.84, 0.05, "5a6268")
	for q: Array in [[0.54, -1.6, 0.2, 0.26, "b8322a"], [0.54, -1.2, 0.3, 0.3, "2f5f9e"], [1.19, -1.5, 0.3, 0.22, "c9a13a"], [1.19, -0.5, 0.18, 0.28, "3c5a3a"], [1.19, -0.25, 0.18, 0.28, "b8322a"], [1.84, -1.0, 0.5, 0.24, "8a6f4a"], [0.54, -0.4, 0.4, 0.34, "8a6f4a"]]:
		box.call(DEEP - 0.22, q[0], q[1], 0.28, q[3], q[2], q[4])
	for i in 3: box.call(DEEP - 0.36, f + i * 0.21, 1.45, 0.62, 0.19, 0.62, "1c1d1f")
	box.call(DEEP - 0.03, 1.3, 1.3, 0.03, 0.9, 1.2, "8a6f4a")
	for i in 5: box.call(DEEP - 0.06, 1.55 + 0.08 * (i % 2), 0.85 + 0.22 * i, 0.03, 0.42 - 0.06 * (i % 3), 0.05, "c8ccd0" if i % 2 else "b8322a")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true; mat.roughness = 0.9
	st.set_material(mat)
	_shell = st.commit()
	st = SurfaceTool.new(); it[0] = st; st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box.call(3.4, t - 0.05, 0, 1.3, 0.05, 0.14, "fff3cf")
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("fff3cf"); lit.emission_enabled = true; lit.emission = Color("ffe9c4"); lit.emission_energy_multiplier = 1.5
	st.set_material(lit); st.commit(_shell)
	st = SurfaceTool.new(); it[0] = st; st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var one := TALL / SLATS
	box.call(0, 0.0, 0, 0.05, one - 0.03, DOOR, "9aa4a8"); box.call(0.008, one - 0.03, 0, 0.03, 0.03, DOOR, "2c3236")
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true; metal.roughness = 0.55; metal.metallic = 0.25
	st.set_material(metal)
	_slat = st.commit()
