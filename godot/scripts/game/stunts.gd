class_name Stunts
extends Node3D
## Ramps on open ground with room before and behind them. Whoever takes one at speed flies, in slow
## motion, and is paid by the metre. Vehicles leave the ground elsewhere too (PlayerBody._drive).

const LONG := 6.5                  # m
const WIDE := 3.6
const HIGH := 1.75
const MOST := 8
static var LEAST: float = Balance.num("work/stunts/least")  # m of flight that count
static var PLAIN: float = Balance.num("work/stunts/plain")  # without a ramp
static var PAY: Dictionary = Balance.of("work/stunts")

var ramps: Array[Dictionary] = []  # { x, y, h, yaw, node, box }, x and y in the middle
var best := 0.0                    # m
var done := {}                     # ramp -> true, taken for the first time
var slow := false
var _from := Vector2.INF
var _over := 0.0
var _ramp := -1
var _top := 0.0
var _mesh: ArrayMesh
var _mat: ShaderMaterial

func clear() -> void:
	for q in ramps: if q.node: q.node.queue_free()
	ramps.clear(); done.clear(); best = 0.0; _from = Vector2.INF; slow = false
func setup() -> void:
	clear()
	var spots: Dictionary = Game.world.objects.get("spots", {})
	var lim := Game.world.half - 45.0
	var list: Array[Vector2] = []
	for kind: String in ["lot", "industrial", "open"]:
		var raw: Array = spots.get(kind, [])
		var n := raw.size() / 2
		for i in range(0, n, maxi(1, n / 900)):
			var j := (i * 7919 + 13) % n
			var q := Vector2(raw[j * 2], raw[j * 2 + 1])
			if absf(q.x) < lim and absf(q.y) < lim and not Game.world.works.floodlit(q): list.append(q)
	for room: Vector2 in [Vector2(34, 32), Vector2(22, 24)]:
		for q in list:
			if ramps.size() >= MOST or room.x < 30.0 and ramps.size() >= 3: return
			if ramps.any(func(r: Dictionary) -> bool: return Vector2(r.x, r.y).distance_to(q) < 110.0): continue
			for i in 8:
				var yaw := i * PI / 4.0
				var h := _fits(q, yaw, room)
				if not is_nan(h): add(q, yaw, h); break
## Free ground from room.x metres before the middle to room.y behind it.
static func _fits(at: Vector2, yaw: float, room: Vector2) -> float:
	var m := Game.map
	var h := m.height(at.x, at.y, 0.0, 50.0)
	if is_nan(h) or m.near_lane(at.x, at.y, 7.0, false) >= 0 or not m.nav_free(at.x, at.y): return NAN
	var u := Vector2.from_angle(yaw)
	var s := -room.x
	while s <= room.y:
		var q := at + u * s
		var g := m.height(q.x, q.y, h, 1.0)
		if is_nan(g) or absf(g - h) > (0.35 if absf(s) < 5.0 else 0.9) or not m.nav_free(q.x, q.y) or m.wet(q.x, q.y) == 1: return NAN
		s += 2.0
	for k: float in [-room.x + 3.0, -room.x / 2, -4.0, 0.0, 4.0, room.y / 3, room.y * 0.66, room.y - 3.0]:
		var q := at + u * k
		if m.car_blocked(q.x, q.y, yaw, 7.0, WIDE + 0.4, h, 1e6) or not Game.parked.near(q.x, q.y, 6.0).is_empty(): return NAN
	return h
func add(at: Vector2, yaw: float, h: float) -> void:
	var box := CarBody.new()
	box.L = LONG * 0.45; box.W = WIDE; box.H = HIGH; box.solid_only = true
	var c := at + Vector2.from_angle(yaw) * (LONG / 2 - box.L / 2)
	box.place(c.x, c.y, h, yaw)
	ramps.append({ "x": at.x, "y": at.y, "h": h, "yaw": yaw, "node": null, "box": box })
## The top of a ramp at a place, or what was given.
func top(x: float, y: float, g: float, ref: float) -> float:
	for q in ramps:
		if absf(x - q.x) > LONG or absf(y - q.y) > LONG: continue
		var l := Vector2(x - q.x, y - q.y).rotated(-q.yaw)
		if absf(l.x) > LONG / 2 or absf(l.y) > WIDE / 2: continue
		var r: float = q.h + HIGH * (l.x / LONG + 0.5)
		if r > g and r < ref + 0.75: return r
	return g
func boxes(x: float, y: float) -> Array[CarBody]:
	var out: Array[CarBody] = []
	for q in ramps: if absf(x - q.x) < 25.0 and absf(y - q.y) < 25.0: out.append(q.box)
	return out

func update(dt: float) -> void:
	var p := Game.player
	for q in ramps:
		var near := Vector2(q.x - p.x, q.y - p.y).length() < 140.0
		if near and q.node == null: q.node = _ramp_node(q)
		elif not near and q.node: q.node.queue_free(); q.node = null
		if q.node: q.node.visible = not Game.world.semantic
	var here := Vector2(p.x, p.y)
	var flies := p.mode == PlayerBody.CAR and p.hang
	if flies and _from == Vector2.INF:
		_from = here; _over = 0.0; _ramp = -1; _top = p.h
		for i in ramps.size(): if here.distance_to(Vector2(ramps[i].x, ramps[i].y)) < LONG + 3.0: _ramp = i
	if _from == Vector2.INF: slow = false; return
	_over += dt; _top = maxf(_top, p.h)
	slow = flies and _over > 0.06 and (_ramp >= 0 or _over > 0.35) and p.speed() > 8.0
	if flies: return
	var d := here.distance_to(_from)
	var ramp := _ramp
	_from = Vector2.INF
	if p.mode != PlayerBody.CAR or p.soak > 0.0 or p.car.wreck or d < (LEAST if ramp >= 0 else PLAIN): return
	var n: int = roundi(d) * PAY.per_m
	var text := tr("%s m far") % str(snappedf(d, 0.1)).replace(".", "," if Lang.german() else ".")
	if ramp >= 0 and not done.has(ramp): done[ramp] = true; n += PAY.ramp; text += " · " + tr("ramp %d of %d") % [done.size(), ramps.size()]
	if d > best + 0.05:
		if best > 0.0: text += " · " + tr("record"); n += PAY.record
		best = d
	Game.money += n
	Game.feats.note("stunt")
	Bus.banner.emit(tr("Stunt") + "  +" + Game.money_text(n), text, "good")
	Game.sound.ui("good", -6.0)
	Game.save.due = true
func _ramp_node(q: Dictionary) -> Node3D:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var L := LONG / 2
		var W := WIDE / 2
		var face := func(pts: Array, c: Color) -> void:
			st.set_color(c.srgb_to_linear()); st.set_smooth_group(-1)
			for i in pts.size() - 2: for v: Vector3 in [pts[0], pts[i + 1], pts[i + 2]]: st.add_vertex(v)
		# Planks across, a yellow arrow of stripes.
		for i in 13:
			var a := float(i) / 13.0
			var b := (i + 0.9) / 13.0
			var c := Color("d8a21c") if i in [5, 6, 10, 11] else Color("6d5236") if i % 2 else Color("7c5f40")
			face.call([Vector3(-L + LONG * a, HIGH * a + 0.02, -W), Vector3(-L + LONG * b, HIGH * b + 0.02, -W), Vector3(-L + LONG * b, HIGH * b + 0.02, W), Vector3(-L + LONG * a, HIGH * a + 0.02, W)], c)
		# Boarded up on the sides, with a gap between the boards.
		face.call([Vector3(-L, 0, W - 0.03), Vector3(L, HIGH, W - 0.03), Vector3(L, 0, W - 0.03)], Color("2c2f34"))
		face.call([Vector3(-L, 0, 0.03 - W), Vector3(L, 0, 0.03 - W), Vector3(L, HIGH, 0.03 - W)], Color("2c2f34"))
		for i in 13:
			var a := float(i) / 13.0
			var b := (i + 0.93) / 13.0
			var c := Color("a5835a") if i % 3 else Color("8d6d48")
			for z: float in [-W, W]:
				var l := [Vector3(-L + LONG * a, 0, z), Vector3(-L + LONG * b, 0, z), Vector3(-L + LONG * b, HIGH * b, z), Vector3(-L + LONG * a, HIGH * a, z)]
				if z > 0.0: l.reverse()
				face.call(l, c)
		face.call([Vector3(L, 0, -W), Vector3(L, 0, W), Vector3(L, HIGH, W), Vector3(L, HIGH, -W)], Color("8d6d48"))
		st.generate_normals()
		_mesh = st.commit()
		_mat = Materials.shader("part", { "rough": 0.85 })      # not a plain material: those get no light from the sky
	var n := MeshInstance3D.new()
	n.mesh = _mesh; n.material_override = _mat
	n.position = World.to_godot(q.x, q.y, q.h); n.rotation.y = q.yaw
	add_child(n)
	return n
