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
	var ped := func(name: String, rough := 0.9) -> ShaderMaterial: return Materials.shader("ped", { "map": Materials.texture("ped_" + name), "rough": rough })
	_shadow = Materials.shader("contact_shadow", { "map": Materials.texture("vehicle_shadow") })
	_shadow.render_priority = 1
	_pool("paint", box, skin.call(Color.WHITE, 0.5, 0.12))
	_pool("cabin", face_box(true), skin.call(Color("1b2530"), 0.18, 0.25))
	_pool("dark", box, skin.call(Color("222222"), 0.8, 0.0))
	_pool("glass", plain, part.call(Color("1b2530"), 0.12, 0.3))
	_pool("wheel", _turned(wheel, Basis(Vector3.RIGHT, PI / 2)), part.call(Color("151515"), 0.9))
	_pool("tail", plain, lamp, false)
	_pool("head", plain, lamp, false)
	_pool("torso", ped_box([0, 1, 3, 2, 2, 2], 4), ped.call("torso"))
	_pool("leg", ped_box([0, 1, 2, 3, 2, 2], 4), ped.call("leg"))
	_pool("arm", ped_box([0, 0, 1, 1, 0, 0], 2), ped.call("arm"))
	_pool("skin", _sphere(12, 8), ped.call("head", 0.7))
	_pool("hand", _sphere(6, 4), part.call(Color.WHITE, 0.7))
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
## A unit box whose faces (+x, -x, +y, -y, +z, -z) show the given columns of an n-column sheet.
static func ped_box(cols: Array, n: int) -> ArrayMesh:
	var list := []
	# Per face: normal, the way u runs, the way v runs down.
	var faces := [[Vector3.RIGHT, Vector3(0, 0, -1), Vector3.DOWN], [Vector3.LEFT, Vector3(0, 0, 1), Vector3.DOWN], [Vector3.UP, Vector3.RIGHT, Vector3(0, 0, 1)],
		[Vector3.DOWN, Vector3.RIGHT, Vector3(0, 0, -1)], [Vector3(0, 0, 1), Vector3.RIGHT, Vector3.DOWN], [Vector3(0, 0, -1), Vector3.LEFT, Vector3.DOWN]]
	for f in 6:
		var o: Vector3 = faces[f][0]
		var u: Vector3 = faces[f][1]
		var v: Vector3 = faces[f][2]
		var c := float(cols[f])
		list.append([[(o - u - v) / 2, (o + u - v) / 2, (o + u + v) / 2, (o - u + v) / 2], [Vector2(c / n, 0), Vector2((c + 1) / n, 0), Vector2((c + 1) / n, 1), Vector2(c / n, 1)], o, 0])
	return _quads(list)
