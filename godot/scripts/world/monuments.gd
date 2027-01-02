class_name Monuments
extends Node3D
## Statues and the water of fountains: core/src/gen/monuments.cpp says where (objects.json: statues,
## jets), and builds plinths and basins. The figures: tools/build-statues.py.

const WHO := ["statesman", "scholar", "victory", "guard", "thinker", "bust", "rider", "lion", "fish", "loop", "hollow", "sail", "walkers"]
const MADE := 7                    # materials, as in statue.gdshader
const NEAR := 34.0                 # m: the fine model up to here
const SEEN := 420.0
const WET := 170.0                 # how far jets are drawn
const HEARD := 26.0
static var _models := {}
static var _sheet: ArrayMesh

var jets := PackedVector3Array()   # x, y, h
var _mats: Array[ShaderMaterial] = []
var _water: ShaderMaterial
var _force := 1.0

func build(mats: Materials, objects: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	jets.clear()
	var s: Array = objects.get("statues", [])
	if s and _models.is_empty():
		var lib: MeshLibrary = load("res://assets/models/statues.res")
		for i in lib.get_item_list(): _models[lib.get_item_name(i)] = lib.get_item_mesh(i)
	if s and _mats.is_empty(): for i in MADE: _mats.append(mats.wet(Materials.shader("statue", { "class_colour": mats.class_colour("building"), "made": i })))
	for i in range(0, s.size(), 7):
		var who: String = WHO[clampi(int(s[i + 4]), 0, WHO.size() - 1)]
		var at := Transform3D(Basis(Vector3.UP, s[i + 3]).scaled(Vector3.ONE * float(s[i + 5])), World.to_godot(s[i], s[i + 1], s[i + 2]))
		var near := NEAR * maxf(1.0, float(s[i + 5]))
		for far in 2:
			var o := MeshInstance3D.new()
			o.mesh = _models[who + ("_far" if far else "")]; o.material_override = _mats[clampi(int(s[i + 6]), 0, MADE - 1)]
			o.transform = at
			if far: o.visibility_range_begin = near; o.visibility_range_end = SEEN
			else: o.visibility_range_end = near
			add_child(o)
	var j: Array = objects.get("jets", [])
	if j.is_empty(): return
	_water = Materials.shader("fountain", { "noise": Materials.texture("noise") })
	_water.render_priority = 5
	# Those of one fountain are one draw call.
	var groups := {}
	for i in range(0, j.size(), 7):
		jets.append(Vector3(j[i], j[i + 1], j[i + 2]))
		var key := Vector2i(floori(j[i] / 40.0), floori(j[i + 1] / 40.0))
		if not groups.has(key): groups[key] = []
		groups[key].append(i)
	for key: Vector2i in groups:
		var l: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _jet(); mm.instance_count = l.size()
		var mid := World.to_godot(key.x * 40.0 + 20.0, key.y * 40.0 + 20.0, j[l[0] + 2])
		for k in l.size():
			var i: int = l[k]
			mm.set_instance_transform(k, Transform3D(Basis(), World.to_godot(j[i], j[i + 1], j[i + 2]) - mid))
			mm.set_instance_custom_data(k, Color(j[i + 3], j[i + 4], j[i + 5], j[i + 6]))
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm; o.material_override = _water; o.position = mid
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.extra_cull_margin = 8.0; o.visibility_range_end = WET
		add_child(o)
## Nobody runs a fountain in the frost.
func step(dt: float, frost: bool) -> void:
	if jets.is_empty(): return
	_force = move_toward(_force, 0.0 if frost else 1.0, dt * 0.3)
	_water.set_shader_parameter("force", _force)
## What is to be heard of them at a place: where, and how loud (0: nothing).
func murmur(x: float, y: float, h: float) -> Array:
	var best := HEARD
	var at := Vector3.ZERO
	if visible and _force > 0.0: for q in jets:
		var d := q.distance_to(Vector3(x, y, h))
		if d < best: best = d; at = q
	return [at, 0.22 * _force if best < HEARD else 0.0]

static func _jet() -> ArrayMesh:
	if _sheet: return _sheet
	const ROUND := 14
	const ALONG := 15
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for k in ALONG + 1: for i in ROUND + 1: uv.append(Vector2(float(i) / ROUND, float(k) / ALONG)); v.append(Vector3(cos(TAU * i / ROUND), float(k) / ALONG, sin(TAU * i / ROUND)))
	for k in ALONG: for i in ROUND:
		var a := k * (ROUND + 1) + i
		idx.append_array([a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_TEX_UV] = uv; m[Mesh.ARRAY_INDEX] = idx
	_sheet = ArrayMesh.new()
	_sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	return _sheet
