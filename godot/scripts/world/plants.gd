class_name Plants
extends Node3D
## Trees and shrubs at the places the map package lists: nine kinds with branches and leaves
## (OsmPlants makes the meshes, shaders/plant.gdshader their look), drawn as instances per block of
## the city, with a simpler mesh from afar.

enum { LINDEN, PLANE, BIRCH, POPLAR, OAK, CHERRY, SPRUCE, PINE, SHRUB, BLOOM, FERN, TUFT, WILD, PALM }
const NAMES := ["linden", "plane", "birch", "poplar", "oak", "cherry", "spruce", "pine"]     # in regions/*.json, "trees"; and "palm"
const GREEN := [SPRUCE, PINE, PALM]                # all year
const BLOCK := 96.0                # m
const SHAPES := 3                  # different trees of a kind
const NEAR := 130.0                # m from the camera to the middle of a block

var material: ShaderMaterial
var _line: ShaderMaterial          # ink around the trees near by (OUTLINES in the options)
var _pots: ShaderMaterial
var _where := {}                   # Vector2i(8 m) -> trees: { x, y, h, H, R, key, i }
var _drawn := {}                   # key of a block -> its MultiMeshes
var _burnt := {}                   # Vector2i(dm) of trees that fire took
var _meshes := {}                  # kind * 16 + shape * 2 + far -> ArrayMesh

func _init(mats: Materials) -> void:
	name = "Plants"
	_pots = mats.wet(Materials.shader("planter", { "class_colour": mats.class_colour("furniture") }))
	material = mats.wet(Materials.shader("plant", { "leaves": Materials.texture("leaves"), "class_colour": mats.class_colour("vegetation") }))
	_line = Materials.shader("outline_plant", { "leaves": Materials.texture("leaves") })
static func _hash(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## What grows there. A street has mostly one kind, a park a mix; the map knows needles, height and width.
static func kind_at(x: float, y: float, tall: float, r: float, conifer: bool, street: bool) -> int:
	var h := _hash(roundf(x * 10.0), roundf(y * 10.0))
	if not conifer:                # what a city is known for: a street has one of them
		var own: Dictionary = Region.now.get("trees", {})
		var l: Dictionary = own.get("street" if street else "park", {})
		if not l.is_empty():
			var dice := _hash(floorf(x / 85.0) + 11.0, floorf(y / 85.0) + 4.0) if street and h > 0.1 else fposmod(h * 9.7, 1.0)
			var sum := 0.0
			for w: float in l.values(): sum += w
			for k: String in l:
				dice -= l[k] / sum
				if dice < 0.0: return PALM if k == "palm" else NAMES.find(k)
	if conifer: return PINE if _hash(floorf(x / 60.0), floorf(y / 60.0) + 3.0) < 0.3 and h < 0.85 or h < 0.08 else SPRUCE
	if r / tall < 0.17 and tall > 9.0: return POPLAR
	var q := h if not street or h < 0.12 else _hash(floorf(x / 85.0) + 11.0, floorf(y / 85.0))
	if street: h = fposmod(q * 7.0, 1.0)
	if tall < 7.5: return CHERRY if q < 0.6 else BIRCH if q < 0.8 else LINDEN
	if street: return LINDEN if h < 0.4 else PLANE if h < 0.72 else OAK if h < 0.84 else CHERRY if h < 0.92 and tall < 10.0 else BIRCH
	return LINDEN if h < 0.28 else OAK if h < 0.52 else BIRCH if h < 0.72 else PLANE if h < 0.9 else POPLAR if tall > 12.0 else CHERRY

## trees: x, y, h, H, R, conifer, at a street; shrubs: x, y, h, H, R;
## planters (trees on pavement): number of the tree, h, half the width, yaw.
func build(trees: Array, shrubs: PackedFloat32Array, planters := PackedFloat32Array()) -> void:
	_where.clear(); _burnt.clear()
	var blocks := {}               # Vector4i(block x, y, kind, shape) -> [Transform3D, number, ...]
	for i in range(0, trees.size(), 7):
		var kind := kind_at(trees[i], trees[i + 1], trees[i + 3], trees[i + 4], trees[i + 5] != 0, trees[i + 6] != 0)
		if kind == PALM: trees[i + 3] = 7.5 + 9.0 * _hash(floorf(trees[i] / 85.0), floorf(trees[i + 1] / 85.0) + 9.0) + 2.0 * _hash(trees[i], trees[i + 1]); trees[i + 4] = 1.9 + 0.7 * _hash(trees[i + 1], trees[i])
		var key := _add(blocks, trees[i], trees[i + 1], trees[i + 2], trees[i + 3], trees[i + 4], kind)
		var c := Vector2i(floori(trees[i] / 8.0), floori(trees[i + 1] / 8.0))
		if not _where.has(c): _where[c] = []
		_where[c].append({ "x": trees[i], "y": trees[i + 1], "h": trees[i + 2], "H": trees[i + 3], "R": trees[i + 4], "key": key, "i": blocks[key].size() / 2 - 1 })
	for i in range(0, shrubs.size(), 5): _add(blocks, shrubs[i], shrubs[i + 1], shrubs[i + 2], shrubs[i + 3], shrubs[i + 4], SHRUB)
	var pots := {}                 # Vector3i(block x, y, round) -> [Transform3D, number, ...]
	for i in range(0, planters.size(), 4):
		var k := int(planters[i]) * 7
		var x: float = trees[k]; var y: float = trees[k + 1]; var half := planters[i + 2]
		# One street, one style; now and then something green grows around the trunk.
		var style := _hash(floorf(x / 85.0) + 5.0, floorf(y / 85.0) + 2.0)
		var key := Vector3i(floori(x / BLOCK), floori(y / BLOCK), int(style > 0.7))
		if not pots.has(key): pots[key] = []
		pots[key].append(Transform3D(Basis(Vector3.UP, planters[i + 3]).scaled_local(Vector3(half, 1.0, half)), World.to_godot(x, y, planters[i + 1])))
		pots[key].append(style)
		if _hash(x * 1.3, y * 2.9) < 0.45: _add(blocks, x, y, planters[i + 1] + 0.3, 0.5, half * 0.8, SHRUB)
	plant(blocks); set_outline()
	for key: Vector3i in pots:
		var list: Array = pots[key]
		var at := Vector3((key.x + 0.5) * BLOCK, 0.0, -(key.y + 0.5) * BLOCK)
		var o := MultiMeshInstance3D.new()
		o.multimesh = _instances(_pot(key.z == 1), list, at, 0.0)
		o.material_override = _pots
		o.position = at
		add_child(o)
		_ranges.append([o, 2])
## A box or a bowl without a bottom: outside, rim, inside, soil (COLOR.r 1). 1 m from the middle to a side.
func _pot(bowl: bool) -> ArrayMesh:
	const HIGH := 0.42
	const WALL := 0.86             # where the inside of the rim is
	if _meshes.has(bowl): return _meshes[bowl]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16 if bowl else 4
	var out := 1.0 if bowl else sqrt(2.0)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, soil: float) -> void:
		st.set_color(Color(soil, 0, 0)); st.set_normal((c - a).cross(b - a).normalized())
		for v: Vector3 in [a, b, c, a, c, d]: st.add_vertex(v)
	for i in n:
		var u := Vector3(cos((i + 0.5) * TAU / n), 0, sin((i + 0.5) * TAU / n)) * out
		var w := Vector3(cos((i + 1.5) * TAU / n), 0, sin((i + 1.5) * TAU / n)) * out
		var up := Vector3(0, HIGH, 0)
		var foot := 0.8 if bowl else 1.0
		var low := Vector3(0, -0.1, 0)
		var soil := Vector3(0, HIGH - 0.09, 0)
		quad.call(u * foot + low, w * foot + low, w + up, u + up, 0.0)
		quad.call(u + up, w + up, w * WALL + up, u * WALL + up, 0.0)
		quad.call(u * WALL + up, w * WALL + up, w * WALL + soil, u * WALL + soil, 0.0)
		quad.call(u * WALL + soil, w * WALL + soil, soil, soil, 1.0)
	_meshes[bowl] = st.commit()
	return _meshes[bowl]
func _instances(mesh: Mesh, list: Array, at: Vector3, kind: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true           # unset, OpenGL takes black for it
	mm.mesh = mesh
	mm.instance_count = list.size() / 2
	for i in mm.instance_count:
		var t: Transform3D = list[i * 2]
		mm.set_instance_transform(i, Transform3D(t.basis, t.origin - at))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(list[i * 2 + 1], kind, 0.0, 0.0))
	return mm
func plant(blocks: Dictionary) -> void:
	_drawn.clear()
	for c in get_children(): c.queue_free(); remove_child(c)
	_ranges.clear(); _trees.clear()
	for key: Vector4i in blocks:
		var list: Array = blocks[key]
		var at := Vector3((key.x + 0.5) * BLOCK, 0.0, -(key.y + 0.5) * BLOCK)
		_drawn[key] = []
		for far in 2:
			var o := MultiMeshInstance3D.new()
			o.multimesh = _instances(_mesh(key.z, key.w, far == 1), list, at, key.z / 16.0)
			o.material_override = material
			o.position = at
			_ranges.append([o, far])
			if far == 0 and (key.z < SHRUB or key.z == PALM): o.set_meta("kind", key.z); _trees.append(o)
			add_child(o); _drawn[key].append(o.multimesh)
var _trees: Array[MultiMeshInstance3D] = []     # with all their leaves
## Not around bare trees: those are not drawn a second time at all.
func set_outline() -> void:
	for o in _trees:
		var green: bool = _season.w < 0.7 or o.get_meta("kind") in GREEN
		o.material_overlay = _line if Materials.outline and green else null
## DRAW DISTANCE and LEVEL OF DETAIL in the options. reach: m to which there are streets.
var _ranges: Array[Array] = []     # [node, 0 all leaves, 1 simpler, 2 a planter]
var _reach := 900.0
func set_ranges(reach := _reach) -> void:
	_reach = reach
	var near := NEAR * (0.6 if Settings.light else 1.0) * Settings.detail_scale()
	for q in _ranges:
		var o: MultiMeshInstance3D = q[0]
		o.visibility_range_begin = near if q[1] == 1 else 0.0
		o.visibility_range_end = near if q[1] == 0 else maxf(near + BLOCK, reach) if q[1] == 1 else minf(Settings.object_reach(), 2.0 * NEAR)
func _add(blocks: Dictionary, x: float, y: float, h: float, tall: float, r: float, kind: int) -> Vector4i:
	var n := _hash(x * 3.1, y * 1.7)
	var key := Vector4i(floori(x / BLOCK), floori(y / BLOCK), kind, int(n * 97.0) % SHAPES)
	var s := OsmPlants.size(kind)
	if not blocks.has(key): blocks[key] = []
	blocks[key].append(Transform3D(Basis(Vector3.UP, n * TAU * 5.0).scaled_local(Vector3(r / s.x, tall / s.y, r / s.x)), World.to_godot(x, y, h)))
	blocks[key].append(n)
	return key
## The tree whose trunk is within r, or {}.
func tree_at(x: float, y: float, r: float) -> Dictionary:
	for i in range(floori((x - r) / 8.0), floori((x + r) / 8.0) + 1): for j in range(floori((y - r) / 8.0), floori((y + r) / 8.0) + 1):
		for t: Dictionary in _where.get(Vector2i(i, j), []): if Vector2(t.x - x, t.y - y).length() < r: return t
	return {}
func is_burnt(t: Dictionary) -> bool: return _burnt.has(t.key * 100000 + Vector4i(t.i, 0, 0, 0))
func char_tree(t: Dictionary) -> void: _burnt[t.key * 100000 + Vector4i(t.i, 0, 0, 0)] = t; _tint(t, 1.0)
func _tint(t: Dictionary, burnt: float) -> void:
	for mm: MultiMesh in _drawn.get(t.key, []): var c := mm.get_instance_custom_data(t.i); c.b = burnt; mm.set_instance_custom_data(t.i, c)
## A new game: they are green again.
func renew() -> void:
	for t: Dictionary in _burnt.values(): _tint(t, 0.0)
	_burnt.clear()
func _mesh(kind: int, shape: int, far: bool) -> ArrayMesh:
	var key := kind * 16 + shape * 2 + int(far)
	if not _meshes.has(key): _meshes[key] = OsmPlants.mesh(kind, shape, far)
	return _meshes[key]

## The time of the year, unless they stay green (LEAVES in the options).
## winter: 0 to 1, nothing but firs and pines keeps its leaves then.
## festive: the leaves of the season, whatever the setting says, at most this bare.
var _season := Vector4.ZERO
func set_season(doy: int, winter := 0.0, festive := false, bare_most := 1.0) -> void:
	var s := Vector4.ZERO
	if festive or Settings.get_value("leaves") == "season":
		var d := float(doy)
		var bare := maxf(1.0 - smoothstep(82.0, 118.0, d), smoothstep(292.0, 332.0, d))
		s = Vector4(smoothstep(92.0, 100.0, d) * (1.0 - smoothstep(118.0, 128.0, d)), smoothstep(80.0, 100.0, d) * (1.0 - smoothstep(125.0, 160.0, d)), smoothstep(258.0, 312.0, d), bare)
	s.w = minf(maxf(s.w, winter), bare_most)
	var bare := s.w >= 0.7 != (_season.w >= 0.7)
	_season = s
	for m: ShaderMaterial in [material, _line]: m.set_shader_parameter("season", s)
	if bare: set_outline()
## Where the crowns open.
func show_player(at: Vector3, on: bool) -> void:
	for m: ShaderMaterial in [material, _line]: m.set_shader_parameter("you", Vector4(at.x, at.y, at.z, 3.4 * Peek.size() if on else 0.0))
