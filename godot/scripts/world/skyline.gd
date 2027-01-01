class_name Skyline
extends Node3D
## The city goes on: black towers beyond the edge of the map, one row behind the other, for times that
## ask for them (eras/*.json, "skyline": how many, from and to how many m beyond the border). They
## stand on the land of Outskirts, clear of its streets and rivers. Nobody gets there.

## Boxes and prisms from the ground up: [corners, half width and half depth below, the same above, from m, to m, (x), crown].
const KINDS: Array[Array] = [
	# A needle in five steps.
	[[4, 17, 17, 17, 17, 0, 66, 0, 0], [4, 13, 13, 13, 13, 66, 116, 0, 0], [4, 9, 9, 9, 9, 116, 156, 0, 0], [4, 5.5, 5.5, 5, 5, 156, 176, 0, 1], [4, 4.5, 4.5, 0.5, 0.5, 176, 205, 0, 1], [4, 0.5, 0.5, 0.2, 0.2, 205, 232, 0, 1]],
	# Two on one foot.
	[[4, 31, 15, 31, 15, 0, 46, 0, 0], [4, 9, 10, 9, 10, 46, 132, -18, 0], [4, 9, 10, 0.4, 0.4, 132, 156, -18, 1], [4, 9, 10, 9, 10, 46, 146, 18, 0], [4, 9, 10, 0.4, 0.4, 146, 170, 18, 1]],
	# Round, with a dome.
	[[12, 19, 19, 19, 19, 0, 74, 0, 0], [12, 14.5, 14.5, 14.5, 14.5, 74, 112, 0, 0], [12, 10, 10, 10, 10, 112, 130, 0, 1], [12, 10, 10, 7, 7, 130, 137, 0, 1], [12, 7, 7, 0.5, 0.5, 137, 142, 0, 1], [4, 0.5, 0.5, 0.2, 0.2, 142, 162, 0, 1]],
	# A slab with shoulders.
	[[4, 36, 9, 36, 9, 0, 78, 0, 0], [4, 27, 8, 27, 8, 78, 100, 0, 0], [4, 17, 7, 17, 7, 100, 122, 0, 0], [4, 6, 5, 6, 5, 122, 134, 0, 1]],
	# Steps like a pyramid.
	[[4, 29, 25, 29, 25, 0, 42, 0, 0], [4, 22, 19, 22, 19, 42, 74, 0, 0], [4, 15, 13, 15, 13, 74, 102, 0, 0], [4, 9, 8, 9, 8, 102, 122, 0, 0], [4, 9, 8, 0.6, 0.6, 122, 140, 0, 1]],
	# A crown of four horns.
	[[4, 15, 15, 15, 15, 0, 118, 0, 0], [4, 12, 12, 12, 12, 118, 134, 0, 0], [4, 3, 12, 0.5, 9, 134, 152, -10, 1], [4, 3, 12, 0.5, 9, 134, 152, 10, 1], [8, 5, 5, 3, 3, 134, 146, 0, 1]],
	# Chimneys of a power station.
	[[4, 34, 14, 34, 14, 0, 30, 0, 0], [8, 4.2, 4.2, 2.8, 2.8, 30, 104, -22, 1], [8, 4.2, 4.2, 2.8, 2.8, 30, 104, 0, 1], [8, 4.2, 4.2, 2.8, 2.8, 30, 104, 22, 1]],
	# What stands between them.
	[[4, 34, 17, 34, 17, 0, 26, 0, 0], [4, 18, 11, 18, 11, 26, 37, 0, 0]],
]
static var _meshes: Array[ArrayMesh] = []
var count := 0

func raise(land: Outskirts, half: float) -> void:
	var d: Dictionary = Era.now.data.get("skyline", {})
	var mat := Materials.shader("skyline")
	var lists: Array[Array] = []
	for k in KINDS: lists.append([])
	var r := RandomNumberGenerator.new(); r.seed = 4711
	var from := float(d.get("from", 240)); var to := float(d.get("to", 1500))
	var most := int(d.get("count", 260)) / (2 if Settings.light else 1)
	for i in most:
		var far := pow(r.randf(), 0.8)
		var out := lerpf(from, to, far)
		# Evenly round a square: as far beyond a corner as beyond a side.
		var u := Vector2.from_angle((i + r.randf()) * TAU * 0.618034)
		var p := u * (half / maxf(absf(u.x), absf(u.y)) + out)
		var n := r.randf(); var size := r.randf_range(0.62, 1.12); var turn := roundf(r.randf() * 4.0) * PI / 2.0 + r.randf_range(-0.25, 0.25)
		# Low ones in front, so that the land does not end in a wall.
		var kind := KINDS.size() - 1 if i % 5 > 1 else (6 if n < 0.04 else mini(int((n - 0.04) / 0.96 * 6.0), 5))
		var l := land.land_at(p)
		if l.w > 0.0 or out < Outskirts.ROAD and land._off_road(p) < 46.0: continue
		lists[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled_local(Vector3(size, size * (1.0 + 0.25 * far), size)), World.to_godot(p.x, p.y, l.x - 4.0)))
		lists[kind].append(Color(r.randf(), far, 0.0, 0.0)); count += 1
	if _meshes.is_empty(): for k in KINDS: _meshes.append(_mesh(k))
	for k in KINDS.size(): if lists[k]: add_child(land._many(_meshes[k], lists[k], mat))

static func _mesh(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in parts:
		var n: int = q[0]
		var at := func(k: int, top: bool) -> Vector3:
			var a := (k + 0.5) * TAU / n
			var w := 1.0 / cos(PI / n)
			return Vector3(cos(a) * q[3 if top else 1] * w + q[7], q[6 if top else 5], sin(a) * q[4 if top else 2] * w)
		st.set_color(Color(q[8], 0, 0))
		for k in n:
			var v: Array[Vector3] = [at.call(k, false), at.call(k, true), at.call(k + 1, true), at.call(k + 1, false)]
			st.set_normal((v[3] - v[0]).cross(v[1] - v[0]).normalized() * -1.0)
			for i: int in [0, 2, 1, 0, 3, 2]: st.add_vertex(v[i])
			st.set_normal(Vector3.UP)
			for c: Vector3 in [Vector3(q[7], q[6], 0), v[1], v[2]]: st.add_vertex(c)
	return st.commit()
