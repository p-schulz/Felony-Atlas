class_name Plants
extends Node3D
## Trees and shrubs at the places the map package lists: nine kinds with branches and leaves
## (OsmPlants makes the meshes, shaders/plant.gdshader their look), drawn as instances per block of
## the city, with a simpler mesh from afar.

enum { LINDEN, PLANE, BIRCH, POPLAR, OAK, CHERRY, SPRUCE, PINE, SHRUB }
const BLOCK := 96.0                # m
const SHAPES := 3                  # different trees of a kind
const NEAR := 130.0                # m from the camera to the middle of a block

var material: ShaderMaterial
var _meshes := {}                  # kind * 16 + shape * 2 + far -> ArrayMesh

func _init(mats: Materials) -> void:
	name = "Plants"
	material = mats.wet(Materials.shader("plant", { "leaves": Materials.texture("leaves"), "class_colour": mats.class_colour("vegetation") }))
static func _hash(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## What grows there. A street has mostly one kind, a park a mix; the map knows needles, height and width.
static func kind_at(x: float, y: float, tall: float, r: float, conifer: bool, street: bool) -> int:
	var h := _hash(roundf(x * 10.0), roundf(y * 10.0))
	if conifer: return PINE if _hash(floorf(x / 60.0), floorf(y / 60.0) + 3.0) < 0.3 and h < 0.85 or h < 0.08 else SPRUCE
	if r / tall < 0.17 and tall > 9.0: return POPLAR
	var q := h if not street or h < 0.12 else _hash(floorf(x / 85.0) + 11.0, floorf(y / 85.0))
	if street: h = fposmod(q * 7.0, 1.0)
	if tall < 7.5: return CHERRY if q < 0.6 else BIRCH if q < 0.8 else LINDEN
	if street: return LINDEN if h < 0.4 else PLANE if h < 0.72 else OAK if h < 0.84 else CHERRY if h < 0.92 and tall < 10.0 else BIRCH
	return LINDEN if h < 0.28 else OAK if h < 0.52 else BIRCH if h < 0.72 else PLANE if h < 0.9 else POPLAR if tall > 12.0 else CHERRY

## trees: x, y, h, H, R, conifer, at a street; shrubs: x, y, h, H, R.
func build(trees: Array, shrubs: PackedFloat32Array) -> void:
	var blocks := {}               # Vector4i(block x, y, kind, shape) -> [Transform3D, number, ...]
	for i in range(0, trees.size(), 7):
		var kind := kind_at(trees[i], trees[i + 1], trees[i + 3], trees[i + 4], trees[i + 5] != 0, trees[i + 6] != 0)
		_add(blocks, trees[i], trees[i + 1], trees[i + 2], trees[i + 3], trees[i + 4], kind)
	for i in range(0, shrubs.size(), 5): _add(blocks, shrubs[i], shrubs[i + 1], shrubs[i + 2], shrubs[i + 3], shrubs[i + 4], SHRUB)
	plant(blocks)
func plant(blocks: Dictionary) -> void:
	for c in get_children(): c.queue_free(); remove_child(c)
	var near := NEAR * (0.6 if Settings.light else 1.0)
	for key: Vector4i in blocks:
		var list: Array = blocks[key]
		var at := Vector3((key.x + 0.5) * BLOCK, 0.0, -(key.y + 0.5) * BLOCK)
		for far in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true           # unset, OpenGL takes black for it
			mm.mesh = _mesh(key.z, key.w, far == 1)
			mm.instance_count = list.size() / 2
			for i in mm.instance_count:
				var t: Transform3D = list[i * 2]
				mm.set_instance_transform(i, Transform3D(t.basis, t.origin - at))
				mm.set_instance_color(i, Color.WHITE)
				mm.set_instance_custom_data(i, Color(list[i * 2 + 1], key.z / 16.0, 0.0, 0.0))
			var o := MultiMeshInstance3D.new()
			o.multimesh = mm
			o.material_override = material
			o.position = at
			if far: o.visibility_range_begin = near
			else: o.visibility_range_end = near
			add_child(o)
func _add(blocks: Dictionary, x: float, y: float, h: float, tall: float, r: float, kind: int) -> void:
	var n := _hash(x * 3.1, y * 1.7)
	var key := Vector4i(floori(x / BLOCK), floori(y / BLOCK), kind, int(n * 97.0) % SHAPES)
	var s := OsmPlants.size(kind)
	if not blocks.has(key): blocks[key] = []
	blocks[key].append(Transform3D(Basis(Vector3.UP, n * TAU * 5.0).scaled_local(Vector3(r / s.x, tall / s.y, r / s.x)), World.to_godot(x, y, h)))
	blocks[key].append(n)
func _mesh(kind: int, shape: int, far: bool) -> ArrayMesh:
	var key := kind * 16 + shape * 2 + int(far)
	if not _meshes.has(key): _meshes[key] = OsmPlants.mesh(kind, shape, far)
	return _meshes[key]

## The time of the year, unless they stay green (LEAVES in the options).
func set_season(doy: int) -> void:
	var s := Vector4.ZERO
	if Settings.get_value("leaves") == "season":
		var d := float(doy)
		var bare := maxf(1.0 - smoothstep(82.0, 118.0, d), smoothstep(292.0, 332.0, d))
		s = Vector4(smoothstep(92.0, 100.0, d) * (1.0 - smoothstep(118.0, 128.0, d)), smoothstep(80.0, 100.0, d) * (1.0 - smoothstep(125.0, 160.0, d)), smoothstep(258.0, 312.0, d), bare)
	material.set_shader_parameter("season", s)
## Where the crowns open.
func show_player(at: Vector3, on: bool) -> void: material.set_shader_parameter("you", Vector4(at.x, at.y, at.z, 3.4 if on else 0.0))
