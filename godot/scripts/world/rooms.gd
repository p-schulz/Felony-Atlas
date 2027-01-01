class_name Rooms
## A kit for everything that has rooms: stations, shops, offices, halls. A Plan is a list of slabs
## (floors with a height; walls come where two do not meet, see core/src/world/rooms.h), lamps and
## furniture. What things look like, how furniture is built and which room gets which is all in
## assets/rooms.json: a new kind of room is an entry there.

const FILE := "res://assets/rooms.json"
const PIECE := 24.0
static var data: Dictionary
static var _index := {}
static var _meshes := {}

static func open() -> void:
	if data: return
	data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for k: String in data.looks: _index[k] = _index.size()
static func look(name: String) -> int: return _index.get(name, 0)
static func _lin(hex: String) -> Color: return Color(hex).srgb_to_linear()
static func material() -> ShaderMaterial:
	open()
	var a := PackedVector4Array(); var b := PackedVector4Array(); var c := PackedVector4Array(); var d := PackedVector4Array(); var e2 := PackedVector4Array()
	for l: PackedVector4Array in [a, b, c, d, e2]: l.resize(64)
	for k: String in data.looks:
		var m: Dictionary = data.looks[k]
		var i := look(k)
		var q := _lin(m.color)
		var t: Array = m.get("tile", [1.0, 1.0])
		var w: Array = m.get("low", ["#000000", -1.0])
		var e := _lin(w[0])
		a[i] = Vector4(q.r, q.g, q.b, m.rough)
		b[i] = Vector4(t[0], t[1], m.get("joint", 0.0), { "bond": 2.0, "herringbone": 3.0, "ribs": 4.0 }.get(m.get("pattern", ""), 1.0 if m.has("tile") else 0.0))
		c[i] = Vector4(e.r, e.g, e.b, -2.0 if m.get("own", false) else w[1])
		var worn: Array = m.get("worn", [0.0, 0.3, 0.2, 0.6] if m.rough > 0.0 else [0.0, 0.0, 0.0, 0.0])
		e2[i] = Vector4(worn[0], worn[1], worn[2], worn[3])
		d[i] = Vector4(m.get("layer", -1.0), m.get("size", 4.0), m.get("vary", 0.0), m.get("dirt", 0.0))
	return Materials.shader("interior", { "m_a": a, "m_b": b, "m_c": c, "m_d": d, "m_e": e2, "fine": Materials.sheet("fine"), "noise": load("res://assets/textures/noise.png") })

## A piece of furniture as one mesh. x: away from the wall, y: along it.
static func mesh_of(name: String) -> ArrayMesh:
	open()
	if not _meshes.has(name): _meshes[name] = _with_pieces(mesh_from(data.props[name].get("parts", [])), data.props[name].get("mesh", []))
	return _meshes[name]
static var _pieces: MeshLibrary
## What tools/build-furniture.py made, put among the parts. l: [which one, x, y, z, turned by (degrees), tint].
static func _with_pieces(base: ArrayMesh, l: Array) -> ArrayMesh:
	if l.is_empty(): return base
	if _pieces == null: _pieces = load("res://assets/models/furniture.res")
	var at := PackedVector3Array(); var normal := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var c := PackedColorArray()
	var near := PackedInt32Array(); var far := PackedInt32Array()
	if base.get_surface_count():
		var a := base.surface_get_arrays(0)
		at = a[Mesh.ARRAY_VERTEX]; normal = a[Mesh.ARRAY_NORMAL]; uv = a[Mesh.ARRAY_TEX_UV]; uv2 = a[Mesh.ARRAY_TEX_UV2]; c = a[Mesh.ARRAY_COLOR]
		near.resize(at.size())
		for i in at.size(): near[i] = i
		far = near.duplicate()
	for q: Array in l:
		var m: ArrayMesh = _pieces.get_item_mesh(_pieces.find_item_by_name(q[0]))
		var a := m.surface_get_arrays(0)
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(q[4] if q.size() > 4 else 0.0)), Vector3(q[1], q[3], -q[2]))
		var tint := _lin(q[5]) if q.size() > 5 else Color.WHITE
		var nr := PackedFloat32Array()
		for k: String in m.get_meta("looks"): nr.append(look(k) / 63.0)
		var before := at.size()
		at.append_array(t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); normal.append_array(Transform3D(t.basis) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		uv.append_array(a[Mesh.ARRAY_TEX_UV]); uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
		for k: Color in a[Mesh.ARRAY_COLOR]: c.append(Color(k.r * tint.r, k.g * tint.g, k.b * tint.b, nr[roundi(k.a * 255.0)]))
		for i: int in a[Mesh.ARRAY_INDEX]: near.append(i + before)
		for i: int in m.get_meta("far"): far.append(i + before)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at; all[Mesh.ARRAY_NORMAL] = normal; all[Mesh.ARRAY_TEX_UV] = uv; all[Mesh.ARRAY_TEX_UV2] = uv2; all[Mesh.ARRAY_COLOR] = c; all[Mesh.ARRAY_INDEX] = near
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], { 0.06: far } if far.size() < near.size() else {})
	return out
## What lies or hangs on it (Props), as one mesh; null: nothing. things: [what, x, y, z of where a fist would
## be, how far it is tilted, turned and laid over in degrees]. The muzzle points along the wall.
static var _things := {}
static func things_of(name: String) -> Mesh:
	open()
	var l: Array = data.props[name].get("things", [])
	if l.is_empty() or not Props.has(l[0][0]): return null
	if _things.has(name): return _things[name]
	var st := SurfaceTool.new()
	for q: Array in l:
		var b := Basis(Vector3.UP, deg_to_rad(q[5] if q.size() > 5 else 0.0)) * Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)) * Basis(Vector3.RIGHT, deg_to_rad(q[6] if q.size() > 6 else 0.0)) * Basis(Vector3.BACK, deg_to_rad(q[4] if q.size() > 4 else 0.0))
		st.append_from(Props.mesh(q[0]), 0, Transform3D(b, Vector3(q[1], q[3], -q[2])))
	var far := PackedInt32Array()
	var before := 0
	for q: Array in l:
		var m := Props.mesh(q[0])
		for i: int in m.get_meta("far", m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]): far.append(i + before)
		before += m.surface_get_array_len(0)
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], { 0.006: far })
	_things[name] = one
	return _things[name]
## parts: [x, y, z of the underside, size x, y, z, look, tint, round]
static func mesh_from(parts: Array) -> ArrayMesh:
	open()
	var st := SurfaceTool.new()
	if parts.is_empty(): return ArrayMesh.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in parts:
		var size := Vector3(q[3], q[5], q[4])
		var at := Vector3(q[0], q[2] + q[5] / 2.0, -q[1])
		var m: PrimitiveMesh
		if q.size() > 8:
			var r := CylinderMesh.new()
			r.top_radius = 0.5; r.bottom_radius = 0.5; r.height = 1.0; r.radial_segments = 12; r.rings = 1
			m = r
		else: m = BoxMesh.new()
		var a := m.get_mesh_arrays()
		var tint := _lin(q[7]) if q.size() > 7 and q[7] else Color.WHITE
		tint.a = look(q[6]) / 63.0
		for i: int in a[Mesh.ARRAY_INDEX]:
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][i] * size
			var n: Vector3 = (a[Mesh.ARRAY_NORMAL][i] / size).normalized()
			if n.y < -0.9 and at.y - size.y / 2.0 < 0.01: continue
			st.set_color(tint); st.set_normal(n); st.set_uv2(Vector2(1, 0))
			st.set_uv(Vector2(v.x, v.z) if absf(n.y) > 0.5 else Vector2(v.z if absf(n.x) > 0.5 else v.x, v.y + at.y))
			st.add_vertex(at + v)
	return st.commit()

## What it takes up: [away from the wall, along it].
static var _reach := {}
static func reach(name: String) -> Array:
	if _reach.has(name): return _reach[name]
	var d: Dictionary = data.props[name]
	var o: Array = d.get("solid", [])
	if o.is_empty():
		var w := 0.2
		var l := 0.1
		for q: Array in d.get("parts", []): w = maxf(w, absf(q[1]) * 2.0 + q[4]); l = maxf(l, absf(q[0]) * 2.0 + q[3])
		o = [minf(l, 0.3) if not d.get("flat", false) else l, w]
	_reach[name] = o
	return o

## A room for furniture: a rectangle, and whatever it is cut by.
class Room:
	var kind := ""
	var at := Vector2.ZERO             # its middle
	var yaw := 0.0                     # along its long side
	var long := 0.0
	var wide := 0.0
	var z := 0.0
	var poly := PackedVector2Array()   # where it is not the whole rectangle
	var keep: Array = []               # [middle, yaw, half length, half width] nothing stands there
	var glass := false                 # its front is glass: nothing hangs or leans there
	func dir() -> Vector2: return Vector2.from_angle(yaw)
	func point(l: float, w: float) -> Vector2: return at + dir() * l + dir().orthogonal() * -w
	func corners(grow := 0.0) -> PackedVector2Array:
		var l := long / 2.0 + grow
		var w := wide / 2.0 + grow
		return PackedVector2Array([point(-l, -w), point(l, -w), point(l, w), point(-l, w)])

class Plan:
	var slabs: Array = []
	var lamps := PackedFloat64Array()  # x, y, z, power
	var props := {}                    # name -> [Vector3, yaw, colour]
	var solid := PackedFloat64Array()  # x, y, yaw, half length, half width, from, to
	var _taken: Array = []             # [middle, yaw, half length, half width, z]
	var rng := RandomNumberGenerator.new()
	var size := 1.0                    # of furniture and people
	var unit := 1.0                    # .. and of the distances in assets/rooms.json
	func _init() -> void: Rooms.open(); size = Game.size

	## look: [floor, wall, cap]. more: tall, ceil, storey, link, rail, steps, ghost, tint.
	func slab(poly: PackedVector2Array, line: PackedVector3Array, looks: Array, more := {}) -> Dictionary:
		var d := { "poly": poly, "line": line, "floor": Rooms.look(looks[0]), "wall": Rooms.look(looks[1]), "cap": Rooms.look(looks[2]) if looks[2] else 0, "top": Rooms.look("concrete") }
		d.merge(more)
		slabs.append(d)
		return d
	func level(poly: PackedVector2Array, z: float, looks: Array, more := {}) -> Dictionary: return slab(poly, PackedVector3Array([Vector3(0, 0, z)]), looks, more)
	func lamp(name: String, x: float, y: float, z: float, yaw := 0.0, power := 1.0) -> void:
		lamps.append_array(PackedFloat64Array([x, y, z, power * float(Rooms.data.props[name].get("lamp", 1.0))]))
		prop(name, x, y, z, yaw)
	func prop(name: String, x: float, y: float, z: float, yaw := 0.0, tint := Color.WHITE) -> void:
		if not props.has(name): props[name] = []
		props[name].append([Vector3(x, y, z), yaw, tint])
		var s: Array = Rooms.data.props[name].get("solid", [])
		if s: solid.append_array(PackedFloat64Array([x, y, yaw, s[0] * size / 2.0, s[1] * size / 2.0, z, z + s[2] * size]))
	static func _apart(a: Array, b: Array) -> bool:
		for q: float in [a[1], a[1] + PI / 2, b[1], b[1] + PI / 2]:
			var n := Vector2.from_angle(q)
			var r := 0.0
			for o: Array in [a, b]: r += absf(cos(o[1] - q)) * o[2] + absf(sin(o[1] - q)) * o[3]
			if absf((b[0] - a[0]).dot(n)) >= r: return true
		return false
	## Puts it there if there is room.
	func try_prop(r: Room, name: String, at: Vector2, yaw: float, tint := Color.WHITE, z := NAN) -> bool:
		var flat: bool = Rooms.data.props[name].get("flat", false)
		var s := Rooms.reach(name)
		var me := [at, yaw, s[0] * size / 2.0 + 0.02, s[1] * size / 2.0 + 0.02, r.z]
		var dir := Vector2.from_angle(yaw)
		for i in 4:
			var q: Vector2 = at + dir * me[2] * (1 if i & 1 else -1) + dir.orthogonal() * me[3] * (1 if i & 2 else -1)
			var o: Vector2 = (q - r.at).rotated(-r.yaw)
			if absf(o.x) > r.long / 2.0 + 0.04 or absf(o.y) > r.wide / 2.0 + 0.04 or r.poly and not Geometry2D.is_point_in_polygon(q, r.poly): return false
		if not flat: for k: Array in r.keep: if not _apart(k, me): return false
		if not flat:
			for k: Array in _taken: if absf(k[4] - r.z) < 1.0 and not _apart(k, me): return false
			_taken.append(me)
		prop(name, at.x, at.y, r.z if is_nan(z) else z, yaw, tint)
		# Where customers stand, nothing else does.
		var front: Array = Rooms.data.props[name].get("serve", [])
		if front: r.keep.append([at + Vector2(front[0], front[1]).rotated(yaw) * size, yaw, 0.4 * size, 0.6 * size])
		return true
	const TINTS: Array[String] = ["#a8322a", "#2f5f9e", "#d8b23a", "#3d7a4c", "#c9c2b0", "#5b4a7a", "#c8662a", "#2b3338", "#7a9aa0", "#8a5a3a"]
	func tint() -> Color: return Color(TINTS[rng.randi() % TINTS.size()]).srgb_to_linear()

	## Lamps and furniture as assets/rooms.json has it for this kind of room.
	func furnish(r: Room) -> void:
		var k: Dictionary = Rooms.data.kinds[r.kind]
		for p: Dictionary in k.get("put", []): _put(r, p)
		if not k.has("lamp"): return
		var gap: float = k.lamp_gap * unit
		var n := maxi(1, roundi(r.long / gap))
		var m := maxi(1, roundi(r.wide / (gap * 1.3)))
		for i in n: for j in m:
			var q := r.point((i + 0.5) / n * r.long - r.long / 2.0, (j + 0.5) / m * r.wide - r.wide / 2.0)
			if r.poly and not Geometry2D.is_point_in_polygon(q, r.poly): continue
			lamp(k.lamp, q.x, q.y, r.z + float(k.get("lamp_at", 2.75)) * unit, r.yaw + PI / 2 * float(k.get("lamp_turn", 1.0)))
	func _put(r: Room, p: Dictionary) -> void:
		var names: Array = p.prop if p.prop is Array else [p.prop]
		var most := int(p.get("most", 999))
		var from: float = p.get("from", 0.0) * unit
		var chance: float = p.get("chance", 1.0)
		var n := 0
		if p.get("same", false): names = [names[rng.randi() % names.size()]]      # one kind for the whole room
		var name := func() -> String: return names[rng.randi() % names.size()]
		var once := tint()
		var paint := func() -> Color: return once if p.get("same", false) else tint()
		if p.has("spot"):
			# So far from the front or, below 0, from the back; and across, -1 .. 1.
			var what: String = name.call()
			var u: float = p.spot[0]
			u = u * r.long - r.long / 2.0 if p.get("share", false) else (r.long / 2.0 + u * unit if u < 0.0 else u * unit - r.long / 2.0)
			var turned := absf(sin(deg_to_rad(p.get("yaw", 0.0)))) > 0.7
			var half: float = Rooms.reach(what)[0 if turned else 1] * size / 2.0
			for tries: float in [0.0, 0.3, -0.3, 0.6, -0.6, 1.0, -1.0, 1.5, -1.5]:
				var w := clampf(float(p.spot[1]) * r.wide / 2.0 + tries * unit, -r.wide / 2.0 + half + 0.05, r.wide / 2.0 - half - 0.05)
				if try_prop(r, what, r.point(u, w), r.yaw + deg_to_rad(p.get("yaw", 0.0)), tint()): return
			return
		if p.get("at", "") == "any":
			for i in ceili(r.long * r.wide / float(p.per)):
				var what: String = name.call()
				for t in 8: if try_prop(r, what, r.point((rng.randf() - 0.5) * r.long, (rng.randf() - 0.5) * r.wide), rng.randf() * TAU, tint()): break
			return
		if p.get("along", "") == "middle":
			var every: float = p.every * unit
			var room := r.long - 2.0 * float(p.get("margin", 1.0)) * unit
			var c := maxi(1, floori((room - from) / every) + 1)
			for i in c:
				if n >= most: return
				var l := -room / 2.0 + from + i * every
				if l > room / 2.0 or rng.randf() > chance: continue
				if try_prop(r, name.call(), r.point(l, float(p.get("side", 0.0))), r.yaw - PI / 2 * (1.0 if p.get("turn", "") != "swap" or i % 2 == 0 else -1.0), tint()): n += 1
			return
		if p.get("along", "") == "walls":
			# The long sides first, then the ends. Their backs to the wall.
			for side in 4:
				if p.has("sides") and side not in p.sides.map(func(q: float) -> int: return int(q)) or r.glass and side == 3: continue
				var end := side >= 2
				var len_ := r.wide if end else r.long
				var sgn := 1.0 if side % 2 == 0 else -1.0
				var yaw := r.yaw + (PI if sgn > 0.0 else 0.0) if end else r.yaw + PI / 2 * (-1.0 if sgn < 0.0 else 1.0) * -1.0
				var l := 0.6 * unit + from
				while l < len_ - 0.5 * unit:
					if n >= most: return
					var what: String = name.call()
					var s := Rooms.reach(what)
					l = maxf(l, s[1] * size / 2.0 + 0.04)
					var off: float = (r.long if end else r.wide) / 2.0 - s[0] * size / 2.0 - float(p.get("gap", 0.03)) if Rooms.data.props[what].has("solid") else (r.long if end else r.wide) / 2.0
					var q := r.point(off * sgn, l - len_ / 2.0) if end else r.point(l - len_ / 2.0, off * sgn)
					# In the way of a door or of something else: a little further along.
					var step := maxf(float(p.every) * unit, 0.3)
					if rng.randf() <= chance: if not try_prop(r, what, q - (Vector2.from_angle(yaw) * -0.055 if not Rooms.data.props[what].has("solid") else Vector2.ZERO), yaw, paint.call()): step = minf(step, 0.4 * unit) if p.has("most") else step
					else: n += 1
					l += step
			return
		if p.get("at", "") == "grid":
			var ex: float = p.every[0] * unit
			var ey: float = p.every[1] * unit
			var m: float = p.get("margin", 1.0) * unit
			var c := maxi(1, floori((r.long - 2.0 * m) / ex) + 1)
			var e := maxi(1, floori((r.wide - 2.0 * m) / ey) + 1)
			for i in c: for j in e:
				if n >= most or rng.randf() > chance: continue
				if try_prop(r, name.call(), r.point((i - (c - 1) / 2.0) * ex, (j - (e - 1) / 2.0) * ey), r.yaw + deg_to_rad(p.get("yaw", 0.0)) + (PI if p.get("turn", "") == "swap" and (i + j) % 2 else 0.0), tint()): n += 1

	# ---------- building ----------
	var rooms: OsmRooms
	var parts: Array
	var _sets: Array[Dictionary] = []  # furniture of one kind in one place, ready to be shown
	var _shown := 0
	## May run on any thread, and does all that can be done there.
	func work() -> void:
		rooms = OsmRooms.new()
		parts = rooms.build(slabs, lamps)
		rooms.add_boxes(solid)
		_sets.clear(); _shown = 0
		for name: String in props:
			var solid_ := bool(Rooms.data.props[name].has("solid"))
			var scale := size if solid_ or unit != 1.0 else 1.0
			var cells := {}
			for q: Array in props[name]:
				var k := Vector3i(floori(q[0].x / PIECE), floori(q[0].y / PIECE), roundi(q[0].z))
				if not cells.has(k): cells[k] = []
				cells[k].append(q)
			for k: Vector3i in cells:
				var buf := PackedFloat32Array()
				var low := INF
				for q: Array in cells[k]:
					var at: Vector3 = q[0]
					var under := rooms.floor_at(at.x, at.y, at.z, 0.1); low = minf(low, at.z if is_nan(under) else under)
					var b := Basis(Vector3.UP, q[1]).scaled(Vector3.ONE * scale)
					var o := World.to_godot(at.x, at.y, at.z)
					# As a MultiMesh keeps it: three rows of the transform, the colour, the custom data.
					buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, 1.0, 1.0, 1.0, 1.0,
						maxf(0.02, rooms.light(lamps, at.x, at.y, at.z + 0.6)), q[2].r, q[2].g, q[2].b])
				_sets.append({ "name": name, "n": cells[k].size(), "buffer": buf, "low": low, "solid": solid_ })
	## In the game's own. The nodes carry "low": the lowest floor a piece belongs to. ms: how long it may take;
	## true when all of it stands, else it wants to be called again.
	func stand(root: Node3D, mat: ShaderMaterial, ms := INF) -> bool:
		var t := Time.get_ticks_usec()
		while _shown < parts.size() + _sets.size():
			if (Time.get_ticks_usec() - t) / 1000.0 > ms: return false
			if _shown < parts.size(): root.add_child(_part(parts[_shown], mat))
			else: root.add_child(_group(_sets[_shown - parts.size()], mat))
			_shown += 1
		parts = []; _sets = []; _shown = 0
		return true
	func _part(p: Dictionary, mat: ShaderMaterial) -> MeshInstance3D:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p.arrays)
		var o := MeshInstance3D.new()
		o.mesh = m; o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		o.set_meta("storey", p.storey)
		return o
	func _group(q: Dictionary, mat: ShaderMaterial) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = Rooms.mesh_of(q.name)
		mm.instance_count = q.n; mm.buffer = q.buffer
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm; o.material_override = mat
		var on := Rooms.things_of(q.name)
		if on:
			var more := MultiMesh.new()
			more.transform_format = MultiMesh.TRANSFORM_3D; more.use_colors = true; more.use_custom_data = true; more.mesh = on
			more.instance_count = q.n; more.buffer = q.buffer
			var n := MultiMeshInstance3D.new()
			n.multimesh = more; n.material_override = Props.look(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o.add_child(n)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q.solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.set_meta("low", q.low)
		return o

## The lamps next to the player as lights of the engine.
class Lights extends Node3D:
	const CAST := 8                # lamps next to the player that throw shadows
	const FAR := 26.0              # m
	var _spots: Array[SpotLight3D] = []
	var _wait := 0.0
	## Shadows of walls, furniture and people. The engine keeps a shadow map until something moves in it,
	## so lamps over a room where all stands still cost nothing more.
	static func cast() -> bool: return Game.world.lights.full and Settings.get_value("room_shadows")
	## How much of the painted light stays. It has no shadows, and would fill those of the others.
	static func painted() -> float: return 0.42 if cast() else 1.0
	func step(dt: float, lamps: PackedFloat64Array, tint: Color, energy := 2.2) -> void:
		var full: bool = Game.world.lights.full
		var deep := cast()
		if _spots.size() != (12 if full else 4):
			for l in _spots: l.queue_free()
			_spots.clear()
			for i in 12 if full else 4:
				var l := SpotLight3D.new()
				l.spot_angle = 68.0; l.spot_angle_attenuation = 0.6; l.spot_attenuation = 0.8; l.rotation.x = -PI / 2
				l.shadow_bias = 0.08; l.shadow_normal_bias = 2.0; l.shadow_blur = 1.2; l.light_specular = 0.7; l.visible = false
				_spots.append(l); add_child(l)
		_wait -= dt
		if _wait > 0.0: return
		_wait = 0.12 if not deep else 0.05
		var p := Game.player
		var best: Array[Vector2] = []
		for i in range(0, lamps.size(), 4):
			var h := lamps[i + 2] - p.h
			if h < 0.5 or h > 5.5: continue
			var d := Vector2(lamps[i] - p.x, lamps[i + 1] - p.y).length_squared()
			if d < FAR * FAR: best.append(Vector2(d, i))
		best.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		# A light stays at its lamp as long as that is among the nearest: what does not move is not drawn again.
		var want := {}
		for j in mini(best.size(), _spots.size()): want[int(best[j].y)] = sqrt(best[j].x)
		var idle: Array[SpotLight3D] = []
		var kept := {}
		for l in _spots:
			var i: int = l.get_meta("lamp", -1)
			if l.visible and want.has(i) and l.position.is_equal_approx(World.to_godot(lamps[i], lamps[i + 1], lamps[i + 2] - 0.12)): kept[i] = l
			else: idle.append(l)
		var edge := sqrt(best[_spots.size()].x) if best.size() > _spots.size() else FAR
		var dark := sqrt(best[CAST].x) if best.size() > CAST else FAR
		for i: int in want:
			var l: SpotLight3D = kept[i] if kept.has(i) else idle.pop_back()
			if not kept.has(i): l.position = World.to_godot(lamps[i], lamps[i + 1], lamps[i + 2] - 0.12); l.set_meta("lamp", i)
			l.visible = true
			l.spot_range = 7.5; l.light_color = tint
			l.light_energy = energy * lamps[i + 3] * (2.1 * clampf((edge - want[i]) / 3.0, 0.0, 1.0) if deep else 1.0)
			l.shadow_opacity = clampf((dark - want[i]) / 3.0, 0.0, 1.0)      # fades in, does not pop
			l.shadow_enabled = deep and l.shadow_opacity > 0.0
		for l in idle: l.visible = false
	func off() -> void: for l in _spots: l.visible = false
