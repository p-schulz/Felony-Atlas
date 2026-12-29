extends SceneTree
## Simpler meshes of vehicles, people, hair and hats for the distance: assets/models/lods.res, named
## <pool of TrafficView>@<level>. Again after tools/build-models.py or tools/build-people.py:
##     godot --headless --path godot --script res://tests/pack_lods.gd

const BODY: Array[float] = [0.018, 0.06, 0.16]     # m a surface may be off, per level
const HEAD: Array[float] = [0.012, 0.035, 0.075]   # what sits on people
const FAR: Array[float] = [0.016, 0.075]           # people beyond level 1 (body_far)
const NAMES := { "body_far": "person_far", "body": "", "body_mid": "" }

func _init() -> void:
	var lib := MeshLibrary.new()
	var file: Node = load("res://assets/models/vehicles.glb").instantiate()
	for q: MeshInstance3D in file.find_children("*", "MeshInstance3D"): if not q.name.begins_with("wheel") and not q.name.begins_with("hoop"): _add(lib, "body_" + q.name, q.mesh, BODY)
	file.free()
	var people: MeshLibrary = load("res://assets/models/people.res")
	for i in people.get_item_list():
		var n := people.get_item_name(i)
		if NAMES.get(n, n): _add(lib, NAMES.get(n, n), people.get_item_mesh(i), FAR if n == "body_far" else HEAD)
	print("lods.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/lods.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
func _add(lib: MeshLibrary, name: String, m: ArrayMesh, off: Array[float]) -> void:
	var a := m.surface_get_arrays(0)
	a[Mesh.ARRAY_CUSTOM1] = null      # the fine form is for close by
	var extra := m.surface_get_format(0) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", extra)
	im.generate_lods(180.0, 60.0, [])
	var said := "%s %d" % [name, a[Mesh.ARRAY_INDEX].size() / 3]
	for level in off.size():
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in im.get_surface_lod_count(0): if im.get_surface_lod_size(0, i) <= off[level]: ix = im.get_surface_lod_indices(0, i)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, ix), [], {}, extra)
		var id := lib.get_last_unused_item_id()
		lib.create_item(id); lib.set_item_name(id, "%s@%d" % [name, level + 1]); lib.set_item_mesh(id, out)
		said += "  %d" % (ix.size() / 3)
	print(said)
## The arrays with only the points that `ix` uses.
func _only(a: Array, ix: PackedInt32Array) -> Array:
	var now := {}
	var used := PackedInt32Array()
	var to := PackedInt32Array()
	for i in ix:
		if not now.has(i): now[i] = used.size(); used.append(i)
		to.append(now[i])
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX: continue
		var each: int = a[k].size() / n
		var l: Variant = a[k].duplicate()
		l.resize(used.size() * each)
		for i in used.size(): for e in each: l[i * each + e] = a[k][used[i] * each + e]
		out[k] = l
	out[Mesh.ARRAY_INDEX] = to
	return out
