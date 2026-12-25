class_name TrafficView
extends Node3D
## Draws everything that moves: one MultiMesh per kind of part, filled by OsmAgentView (C++).

static var one: TrafficView
var view := OsmAgentView.new()
var _glow := {}                    # pool -> [material, strength at full night]
var _shadow: ShaderMaterial
var _body: ShaderMaterial
var _boxes: ShaderMaterial
var _look := ""                    # Livery: the country whose services drive here

func _ready() -> void:
	one = self
	var box := round_box()
	var models := {}
	var file: Node = load("res://assets/models/vehicles.glb").instantiate()
	for q: MeshInstance3D in file.find_children("*", "MeshInstance3D"): models[str(q.name)] = q.mesh
	file.free()
	var quad := World.flat_quad()
	var mats: Materials = Game.world.mats
	var lamp := Materials.shader("lamp")
	var lamp_box := Materials.shader("lamp", { "boxed": true })
	var skin := func(tint: Color, rough: float, metal: float) -> ShaderMaterial:
		var t := tint.srgb_to_linear()
		return mats.wet(Materials.shader("vehicle", { "skin": Materials.texture("vehicles"), "mask": Materials.texture("vehicles_mask"), "tint": Vector3(t.r, t.g, t.b), "rough": rough, "metal": metal }))
	var part := func(tint: Color, rough: float, metal := 0.0, boxed := false) -> ShaderMaterial:
		var t := tint.srgb_to_linear()
		return Materials.shader("part", { "tint": Vector3(t.r, t.g, t.b), "rough": rough, "metal": metal, "boxed": boxed })
	_shadow = Materials.shader("contact_shadow", { "map": Materials.texture("vehicle_shadow") })
	_shadow.render_priority = 1
	_boxes = skin.call(Color.WHITE, 0.5, 0.12)
	_pool("paint", box, _boxes)
	_pool("dark", box, skin.call(Color("222222"), 0.8, 0.0))
	_pool("glass", box, part.call(Color("1b2530"), 0.12, 0.3, true))
	_pool("tail", box, lamp_box, false)
	_pool("head", box, lamp_box, false)
	var turning := Materials.shader("wheel")
	_pool("wheel", models.wheel_steel, turning)
	_pool("alloy", models.wheel_alloy, turning)
	_pool("hoop", models.hoop, turning)
	_body = mats.wet(Materials.shader("body"))
	set_detail()
	for n: String in ["sedan", "hatch", "estate", "suv", "coupe", "van", "bus", "cab", "tram", "saloon80", "wagon80", "coupe70", "compact70"]: _pool("body_" + n, models[n], _body)
	# People: one skin per person that follows their bones (shaders/person.gdshaderinc), and what is stiff.
	var people := ImageTexture.create_from_image(Image.create_empty(76, 64, false, Image.FORMAT_RGBAF))
	if view.has_method("set_people"): view.set_people(people)
	else: push_warning("The library in godot/bin is older than the people: build it again (docs/building.md)")
	Materials.people = people
	var lib: MeshLibrary = load("res://assets/models/people.res")
	var mesh := func(name: String) -> Mesh: return lib.get_item_mesh(lib.find_item_by_name(name))
	var body := Materials.shader("person", { "people": people, "faces": _people("people_faces"), "tops": _people("people_tops"), "limbs": _people("people_limbs") })
	for q: Array in [["person", "body"], ["person_mid", "body_mid"], ["person_far", "body_far"], ["skirt", "skirt"], ["coat", "coat"]]: _pool(q[0], mesh.call(q[1]), body)
	get_node("person_far").layers = CityLights.AFAR
	var stiff := func(rough: float, strands: float) -> ShaderMaterial: return Materials.shader("part", { "tint": Vector3.ONE, "rough": rough, "strands": strands })
	var hair: ShaderMaterial = stiff.call(0.55, 1.0)
	for n: String in ["crop", "parted", "long", "bob", "bun", "tail", "curls"]: _pool("hair_" + n, mesh.call("hair_" + n), hair, false)      # the head casts the shadow
	_pool("beard", mesh.call("beard"), stiff.call(0.8, 1.0), false)
	var felt: ShaderMaterial = stiff.call(0.9, -1.0)
	for n: String in ["hat_beanie", "hat_cap", "hat_felt", "hat_peaked", "hood", "collar", "backpack"]: _pool(n, mesh.call(n), felt, n in ["hat_felt", "hat_peaked", "backpack"])
	_pool("helmet", mesh.call("helmet"), stiff.call(0.25, -1.0))
	_pool("ball", _sphere(14, 10), part.call(Color.WHITE, 0.75))
	_pool("bag", loft([[-0.5, 0.42, 0.42, 0.42, 1.0], [-0.42, 0.5, 0.5, 0.5, 0.9], [0.3, 0.48, 0.48, 0.48, 0.2], [0.44, 0.36, 0.42, 0.42, 0.05], [0.5, 0.2, 0.2, 0.3, 0.0]], [0, 0, 0], 1, 2, 0.3), part.call(Color.WHITE, 0.7))
	_pool("umbrella", loft([[-0.5, 0.5, 0.5, 0.5, 1.0], [0.0, 0.4, 0.4, 0.4, 0.6], [0.32, 0.22, 0.22, 0.22, 0.3], [0.5, 0.01, 0.01, 0.01, 0.0]], [0, 0, 0], 1, 2, 0.0), part.call(Color.WHITE, 0.55))
	_pool("lamp", _sphere(8, 6), lamp, false)
	_light("beam", quad, "glow_beam", Color(1.0, 0.88, 0.62), 1.1, 0.06, 4)
	_light("glare", quad, "glow_spot", Color.WHITE, 0.75, 0.0, 6)
	_light("glow", quad, "glow_spot", Color.WHITE, 1.1, 0.06, 4)
	_pool("shadow", quad, _shadow, false)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06; pole.bottom_radius = 0.07; pole.height = 1.0; pole.radial_segments = 10; pole.rings = 0
	_pool("sig_pole", _turned(pole, Basis.IDENTITY, Vector3(0, 0.5, 0)), part.call(Color("5b6066"), 0.6, 0.3))
	_pool("sig_head", box, part.call(Color("23272b"), 0.6, 0.0, true))

## TEXTURES in the options: the sheets of the vehicles at full or half size.
func set_detail() -> void:
	_body.set_shader_parameter("skin", Materials.sheet("bodies"))
	_body.set_shader_parameter("mask", Materials.sheet("bodies_mask"))
	if _look: for m: ShaderMaterial in [_body, _boxes]: m.set_shader_parameter("livery", Materials.sheet("livery_" + _look))
static func _people(n: String) -> Texture2D: return load(Materials.DIR + n + ".webp")
## Police, ambulances and fire engines as in this country.
func set_country(code: String) -> void:
	if not view.has_method("set_livery"): return      # a library from before
	_look = Livery.of(code)
	view.set_livery(Livery.numbers(_look))
	set_detail()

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
	if not cast or not view.has_method("set_casters") or not (pool in ["paint", "dark", "glass", "wheel", "alloy", "hoop"] or pool.begins_with("body_")): return
	# The player's vehicle once more, seen by lights only: the others need not cast a shadow then.
	var own: MultiMeshInstance3D = o.duplicate()
	own.name = "cast_" + pool
	own.multimesh = MultiMesh.new(); own.multimesh.transform_format = MultiMesh.TRANSFORM_3D; own.multimesh.mesh = mesh
	own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(own)
	view.attach("cast_" + pool, own.multimesh)
	_casts.append([o, own])
func _light(pool: String, mesh: Mesh, tex: String, tint: Color, strength: float, lift: float, priority: int) -> void:
	var m := Materials.shader("glow", { "map": Materials.texture(tex), "tint": Vector3(tint.r, tint.g, tint.b), "lift": lift })
	m.render_priority = priority
	_glow[pool] = [m, strength]
	_pool(pool, mesh, m, false)

## Where the camera is: who is near gets the finer mesh. In winter they wear woollen hats.
func set_eye(at: Vector3, cold: bool) -> void:
	if view.has_method("set_eye"): view.set_eye(at, 5.0 if OS.has_feature("mobile") else 11.0); view.set_cold(cold)
## Sirens that shine instead of flashing.
func set_steady(on: bool) -> void: if view.has_method("set_steady"): view.set_steady(on)
func set_night(k: float) -> void:
	# The gritty style exposes nights for longer: what shines by itself must not burn out.
	var k2 := 0.45 if Settings.get_value("style") == "gritty" else 1.0
	for n: String in _glow: _glow[n][0].set_shader_parameter("strength", minf(1.0, k * _glow[n][1]) * (1.0 if n == "beam" else k2))
## Whose shadows are real: no vehicle's (0), the player's (1) or all of them (2). The others keep the
## soft one under them, darker where it is the only one.
var _casts: Array[Array] = []      # vehicles, the player's once more
func set_casters(n: int) -> void:
	if not view.has_method("set_casters"): _shadow.set_shader_parameter("strength", 0.42 if n else 0.7); return
	view.set_casters(n)
	for q in _casts:
		q[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q[1].visible = n == 1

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
## A ball: u runs round the vertical axis, v down.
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

## A box whose edges scaled.gdshaderinc rounds off: the points are corners of the unit cube, the normals
## say where on the rounding they are. The face id is in UV2.x.
static func round_box() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	var faces := [[Vector3.BACK, 0], [Vector3.FORWARD, 0], [Vector3.RIGHT, 1], [Vector3.LEFT, 2], [Vector3.UP, 3], [Vector3.DOWN, 4]]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u := Vector3.RIGHT
		var v := Vector3.BACK
		if n.x != 0.0: u = Vector3.UP; v = Vector3.BACK
		elif n.z != 0.0: v = Vector3.UP
		for j in 4: for i in 4:
			var su := -1.0 if i < 2 else 1.0
			var sv := -1.0 if j < 2 else 1.0
			st.set_normal((n + u * su * float(i % 3 == 0) + v * sv * float(j % 3 == 0)).normalized())
			st.set_uv(Vector2(0, 0)); st.set_uv2(Vector2(f[1], 0)); st.add_vertex((n + u * su + v * sv) * 0.5)
		for j in 3: for i in 3:
			var a := base + j * 4 + i
			# Drawn as if the rounding were there, so that the winding can be told.
			var out := u.cross(v).dot(n) > 0.0
			for k: int in ([a, a + 4, a + 1, a + 1, a + 4, a + 5] if out else [a, a + 1, a + 4, a + 1, a + 5, a + 4]): st.add_index(k)
		base += 16
	return st.commit()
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
