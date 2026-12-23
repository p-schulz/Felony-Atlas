class_name TrafficView
extends Node3D
## Draws everything that moves: one MultiMesh per kind of part, filled by OsmAgentView (C++).

var view := OsmAgentView.new()
var _glow := {}                    # pool -> [material, strength at full night]
var _shadow: ShaderMaterial

func _ready() -> void:
	var box := face_box(false)
	var plain := BoxMesh.new()
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.5; wheel.bottom_radius = 0.5; wheel.height = 1.0; wheel.radial_segments = 14; wheel.rings = 0
	var quad := World.flat_quad()
	var mats: Materials = Game.world.mats
	var lamp := Materials.shader("lamp")
	var skin := func(tint: Color, rough: float, metal: float) -> ShaderMaterial:
		var t := tint.srgb_to_linear()
		return mats.wet(Materials.shader("vehicle", { "skin": Materials.texture("vehicles"), "mask": Materials.texture("vehicles_mask"), "tint": Vector3(t.r, t.g, t.b), "rough": rough, "metal": metal }))
	var part := func(tint: Color, rough: float, metal := 0.0) -> ShaderMaterial:
		var t := tint.srgb_to_linear()
		return Materials.shader("part", { "tint": Vector3(t.r, t.g, t.b), "rough": rough, "metal": metal })
	var ped := func(name: String, rough := 0.9, cloth := 0.0) -> ShaderMaterial: return Materials.shader("ped", { "map": Materials.texture("ped_" + name), "rough": rough, "cloth": cloth })
	_shadow = Materials.shader("contact_shadow", { "map": Materials.texture("vehicle_shadow") })
	_shadow.render_priority = 1
	_pool("paint", box, skin.call(Color.WHITE, 0.5, 0.12))
	_pool("cabin", face_box(true), skin.call(Color("1b2530"), 0.18, 0.25))
	_pool("dark", box, skin.call(Color("222222"), 0.8, 0.0))
	_pool("glass", plain, part.call(Color("1b2530"), 0.12, 0.3))
	_pool("wheel", _turned(wheel, Basis(Vector3.RIGHT, PI / 2)), part.call(Color("151515"), 0.9))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.41; hoop.outer_radius = 0.5; hoop.rings = 18; hoop.ring_segments = 5
	_pool("hoop", _turned(hoop, Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, 3, 1))), part.call(Color("151515"), 0.9))
	_pool("tail", plain, lamp, false)
	_pool("head", plain, lamp, false)
	# People, from parts lofted through rings: [height, front, back, half width, v of the texture].
	_pool("torso", loft([[-0.5, 0.4, 0.42, 0.4, 1.0], [-0.42, 0.43, 0.45, 0.41, 0.94], [-0.12, 0.42, 0.4, 0.385, 0.62], [0.14, 0.5, 0.46, 0.44, 0.36], [0.29, 0.47, 0.47, 0.49, 0.18], [0.37, 0.4, 0.43, 0.46, 0.08], [0.42, 0.3, 0.37, 0.34, 0.05], [0.46, 0.22, 0.32, 0.22, 0.02], [0.5, 0.12, 0.2, 0.12, 0.0]], [0, 1, 2], 4, 3, 0.35), ped.call("torso", 0.9, 1.0))
	_pool("thigh", loft([[-0.5, 0.3, 0.3, 0.32, 0.5], [-0.36, 0.38, 0.35, 0.38, 0.44], [0.1, 0.46, 0.46, 0.45, 0.2], [0.4, 0.48, 0.5, 0.48, 0.04], [0.5, 0.3, 0.3, 0.3, 0.0]], [0, 1, 2], 4, 2), ped.call("leg", 0.9, 2.0))
	_pool("shin", loft([[-0.5, 0.34, 0.36, 0.34, 0.85], [-0.36, 0.37, 0.4, 0.38, 0.8], [0.16, 0.42, 0.56, 0.48, 0.62], [0.38, 0.48, 0.46, 0.48, 0.53], [0.5, 0.3, 0.3, 0.32, 0.5]], [0, 1, 2], 4, 2), ped.call("leg", 0.9, 2.0))
	_pool("foot", loft([[-0.5, 0.48, 0.42, 0.46, 0.995], [-0.28, 0.5, 0.45, 0.5, 0.965], [0.0, 0.45, 0.44, 0.47, 0.93], [0.25, 0.2, 0.42, 0.42, 0.9], [0.5, 0.02, 0.36, 0.36, 0.885]], [2, 2, 2], 4, 3, 0.5), ped.call("leg", 0.6))
	_pool("upper", loft([[-0.5, 0.32, 0.32, 0.32, 0.5], [-0.35, 0.39, 0.38, 0.38, 0.44], [0.2, 0.46, 0.44, 0.45, 0.15], [0.4, 0.44, 0.44, 0.46, 0.04], [0.5, 0.24, 0.24, 0.26, 0.0]], [0, 0, 0], 2, 2), ped.call("arm", 0.9, 1.0))
	_pool("fore", loft([[-0.5, 0.33, 0.33, 0.36, 1.0], [-0.4, 0.36, 0.35, 0.38, 0.93], [0.15, 0.48, 0.46, 0.46, 0.65], [0.38, 0.46, 0.46, 0.46, 0.53], [0.5, 0.28, 0.28, 0.28, 0.5]], [0, 0, 0], 2, 2), ped.call("arm"))
	_pool("skin", _head(16, 12), ped.call("head", 0.7))
	_pool("ball", _sphere(10, 7), part.call(Color.WHITE, 0.75))
	var hair: ShaderMaterial = part.call(Color.WHITE, 0.6)
	_pool("hair", _hair(0.0), hair)
	_pool("hair_long", _hair(1.0), hair)
	_pool("hat", _hair(-1.0), part.call(Color.WHITE, 0.85))
	_pool("bag", loft([[-0.5, 0.42, 0.42, 0.42, 1.0], [-0.42, 0.5, 0.5, 0.5, 0.9], [0.3, 0.48, 0.48, 0.48, 0.2], [0.44, 0.36, 0.42, 0.42, 0.05], [0.5, 0.2, 0.2, 0.3, 0.0]], [0, 0, 0], 1, 2, 0.3), part.call(Color.WHITE, 0.7))
	_pool("skirt", loft([[-0.5, 0.56, 0.58, 0.58, 1.0], [-0.1, 0.52, 0.53, 0.53, 0.6], [0.3, 0.47, 0.48, 0.48, 0.2], [0.5, 0.4, 0.4, 0.42, 0.0]], [0, 0, 0], 1, 2), part.call(Color.WHITE, 0.9))
	_pool("umbrella", loft([[-0.5, 0.5, 0.5, 0.5, 1.0], [0.0, 0.4, 0.4, 0.4, 0.6], [0.32, 0.22, 0.22, 0.22, 0.3], [0.5, 0.01, 0.01, 0.01, 0.0]], [0, 0, 0], 1, 2, 0.0), part.call(Color.WHITE, 0.55))
	_pool("lamp", _sphere(8, 6), lamp, false)
	_light("beam", quad, "glow_beam", Color(1.0, 0.88, 0.62), 1.1, 0.06, 4)
	_light("glare", quad, "glow_spot", Color.WHITE, 1.2, 0.0, 6)
	_light("glow", quad, "glow_spot", Color.WHITE, 1.1, 0.06, 4)
	_pool("shadow", quad, _shadow, false)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06; pole.bottom_radius = 0.07; pole.height = 1.0; pole.radial_segments = 10; pole.rings = 0
	_pool("sig_pole", _turned(pole, Basis.IDENTITY, Vector3(0, 0.5, 0)), part.call(Color("5b6066"), 0.6, 0.3))
	_pool("sig_head", plain, part.call(Color("23272b"), 0.6))

func _pool(pool: String, mesh: Mesh, mat: Material, cast := true) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var o := MultiMeshInstance3D.new()
	o.name = pool
	o.multimesh = mm
	o.material_override = mat
	o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	view.attach(pool, mm)
func _light(pool: String, mesh: Mesh, tex: String, tint: Color, strength: float, lift: float, priority: int) -> void:
	var m := Materials.shader("glow", { "map": Materials.texture(tex), "tint": Vector3(tint.r, tint.g, tint.b), "lift": lift })
	m.render_priority = priority
	_glow[pool] = [m, strength]
	_pool(pool, mesh, m, false)

func set_night(k: float) -> void:
	for p: Array in _glow.values(): p[0].set_shader_parameter("strength", minf(1.0, k * p[1]))
## How dark the soft shadow under vehicles is (lighter with real sun shadows).
func set_contact_shadow(k: float) -> void: _shadow.set_shader_parameter("strength", k)

# ---------- meshes ----------
static func _turned(m: PrimitiveMesh, b: Basis, shift := Vector3.ZERO) -> ArrayMesh:
	var a := m.get_mesh_arrays()
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in p.size(): p[i] = b * p[i] + shift; n[i] = b * n[i]
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = p; o[Mesh.ARRAY_NORMAL] = n; o[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	return out
## Head or hand: u runs round the vertical axis with the face (u 0.5) toward +x, v down.
static func _sphere(around: int, down: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in down + 1: for i in around + 1:
		var u := float(i) / around
		var v := float(j) / down
		var n := Vector3(-cos(u * TAU) * sin(v * PI), cos(v * PI), sin(u * TAU) * sin(v * PI))
		st.set_normal(n); st.set_uv(Vector2(u, v)); st.add_vertex(n * 0.5)
	for j in down: for i in around:
		var a := j * (around + 1) + i
		var b := a + around + 1
		for k: int in [a, b, a + 1, b, b + 1, a + 1]: st.add_index(k)
	return _wound(st)
## Builds quads as [corner x 4, uv x 4, normal, face id]; the winding follows the normal.
static func _quads(list: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for q: Array in list:
		for k in 4:
			st.set_normal(q[2]); st.set_uv(q[1][k]); st.set_uv2(Vector2(q[3], 0)); st.add_vertex(q[0][k])
		for k: int in [0, 1, 2, 0, 2, 3]: st.add_index(base + k)
		base += 4
	return _wound(st)
static func _wound(st: SurfaceTool) -> ArrayMesh:
	var a := st.commit_to_arrays()
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		# Front faces are clockwise: the cross product points away from the normal.
		var c := (p[ix[t + 1]] - p[ix[t]]).cross(p[ix[t + 2]] - p[ix[t]])
		if c.dot(n[ix[t]] + n[ix[t + 1]] + n[ix[t + 2]]) > 0.0:
			var s := ix[t + 1]
			ix[t + 1] = ix[t + 2]; ix[t + 2] = s
	a[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

const CABIN := [0.27, 0.18, 0.06]      # set in at the top: front, back, sides (web/src/traffic/shapes.js)
## A unit box (or the sloped car cabin) with UVs per face and the face id in UV2.x.
static func face_box(cabin: bool) -> ArrayMesh:
	var tf: float = 0.5 - CABIN[0] if cabin else 0.5
	var tb: float = -0.5 + CABIN[1] if cabin else -0.5
	var ts: float = 0.5 - CABIN[2] if cabin else 0.5
	var list := []
	for s: float in [1.0, -1.0]:
		var p := [Vector3(-0.5, -0.5, s * 0.5), Vector3(0.5, -0.5, s * 0.5), Vector3(tf, 0.5, s * ts), Vector3(tb, 0.5, s * ts)]
		list.append([p, [Vector2(0, 0), Vector2(1, 0), Vector2(tf + 0.5, 1), Vector2(tb + 0.5, 1)], Vector3(0, 0.5 - ts, s).normalized(), 0])
	for e: Array in [[0.5, tf, 1], [-0.5, tb, 2]]:
		var p := [Vector3(e[0], -0.5, -0.5), Vector3(e[0], -0.5, 0.5), Vector3(e[1], 0.5, ts), Vector3(e[1], 0.5, -ts)]
		list.append([p, [Vector2(0, 0), Vector2(1, 0), Vector2(ts + 0.5, 1), Vector2(0.5 - ts, 1)], Vector3(signf(e[0]), absf(e[0] - e[1]), 0).normalized(), e[2]])
	list.append([[Vector3(tb, 0.5, -ts), Vector3(tf, 0.5, -ts), Vector3(tf, 0.5, ts), Vector3(tb, 0.5, ts)],
		[Vector2(tb + 0.5, 0.5 - ts), Vector2(tf + 0.5, 0.5 - ts), Vector2(tf + 0.5, 0.5 + ts), Vector2(tb + 0.5, 0.5 + ts)], Vector3.UP, 3])
	list.append([[Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5)], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], Vector3.DOWN, 4])
	return _quads(list)
## A closed body through rings around the y axis: [y, front, back, half width, v]. cols: the
## texture columns (of n) for front, back and sides; seg: quads per quarter; square 0 gives an
## ellipse, larger values rounder boxes. The ends are capped.
static func loft(rings: Array, cols: Array, n: int, seg: int, square := 0.15) -> ArrayMesh:
	var at := func(r: Array, a: float) -> Vector3:
		var c := cos(a)
		var s := sin(a)
		return Vector3(signf(c) * pow(absf(c), 1.0 - square) * (r[1] if c > 0.0 else r[2]), r[0], signf(s) * pow(absf(s), 1.0 - square) * r[3])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for q in 4:                    # front, +z, back, -z
		var col: float = cols[[0, 2, 1, 2][q]]
		for i in rings.size():
			for k in seg + 1:
				var a := (q - 0.5 + float(k) / seg) * PI / 2
				var along: Vector3 = at.call(rings[mini(i + 1, rings.size() - 1)], a) - at.call(rings[maxi(i - 1, 0)], a)
				var round_: Vector3 = at.call(rings[i], a + 0.05) - at.call(rings[i], a - 0.05)
				st.set_normal(along.cross(round_).normalized())
				# u runs toward -z in front, +z behind, +x on the +z side, -x on the other.
				st.set_uv(Vector2((col + clampf(1.0 - float(k) / seg, 0.02, 0.98)) / n, rings[i][4]))
				st.add_vertex(at.call(rings[i], a))
		for i in rings.size() - 1:
			for k in seg:
				var a := base + i * (seg + 1) + k
				for j: int in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]: st.add_index(j)
		base += rings.size() * (seg + 1)
	for e: int in [0, rings.size() - 1]:
		var up := Vector3.UP if e else Vector3.DOWN
		var uv := Vector2((cols[0] + 0.5) / n, rings[e][4])
		st.set_normal(up); st.set_uv(uv); st.add_vertex(Vector3(0, rings[e][0], 0))
		for k in 4 * seg + 1: st.set_normal(up); st.set_uv(uv); st.add_vertex(at.call(rings[e], (k - seg * 0.5) / seg * PI / 2))
		for k in 4 * seg: for j: int in [base, base + k + 1, base + k + 2]: st.add_index(j)
		base += 4 * seg + 2
	return _wound(st)
## Moves the points of a unit sphere (as _sphere, with its UVs) and works out the normals again.
static func _moulded(around: int, down: int, fn: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(u: float, v: float) -> Vector3: return fn.call(Vector3(-cos(u * TAU) * sin(v * PI), cos(v * PI), sin(u * TAU) * sin(v * PI)))
	for j in down + 1: for i in around + 1:
		var u := float(i) / around
		var v := clampf(float(j) / down, 0.004, 0.996)
		var n: Vector3 = (at.call(u, v + 0.004) - at.call(u, v - 0.004)).cross(at.call(u + 0.004, v) - at.call(u - 0.004, v)).normalized()
		var p: Vector3 = at.call(u, v)
		st.set_normal(n if n.dot(p) > 0.0 or n == Vector3.ZERO else -n); st.set_uv(Vector2(u, float(j) / down)); st.add_vertex(p)
	for j in down: for i in around:
		var a := j * (around + 1) + i
		var b := a + around + 1
		for k: int in [a, b, a + 1, b, b + 1, a + 1]: st.add_index(k)
	return _wound(st)
## A skull that narrows to the jaw, with a chin and a nose; the face looks along +x.
static func _head(around: int, down: int) -> ArrayMesh:
	return _moulded(around, down, func(n: Vector3) -> Vector3:
		var low := clampf(-n.y, 0.0, 1.0)
		var p := Vector3(n.x * (1.0 - 0.22 * low), n.y, n.z * (1.0 - 0.34 * low))
		if n.x > 0.0: p.x += 0.12 * low * n.x
		else: p.x *= 1.0 - 0.2 * low
		p.x += 0.2 * exp(-pow(n.z / 0.16, 2.0) - pow((n.y + 0.12) / 0.17, 2.0)) * float(n.x > 0.0)
		return p * 0.5)
## What sits on the head, the same size as it: 0 short hair, 1 long hair, -1 a peaked cap.
static func _hair(kind: float) -> ArrayMesh:
	return _moulded(16, 10, func(n: Vector3) -> Vector3:
		var back := smoothstep(0.25, -0.35, n.x)
		# Below the hairline the shell goes inside the head.
		var line := lerpf(0.5, -0.45, back) if kind >= 0.0 else 0.16
		var over := smoothstep(line - 0.12, line + 0.1, n.y)
		var p := n * lerpf(0.4, 0.545, over)
		if kind > 0.0 and back > 0.0: p = p.lerp(Vector3(n.x * 0.5 - 0.1, n.y * 0.95 - 0.12, n.z * 0.56), back * smoothstep(0.5, -0.1, n.y))
		if kind < 0.0:
			if n.y > 0.5: p.y = lerpf(p.y, 0.5, 0.5)
			# The peak.
			if n.x > 0.3: p += Vector3(0.42 * smoothstep(0.3, 0.9, n.x), 0.0, 0.0) * exp(-pow((n.y - 0.2) / 0.13, 2.0))
		return p)
