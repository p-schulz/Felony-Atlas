extends SceneTree
## Simpler meshes of vehicles, people, hair and hats for the distance: assets/models/lods.res, named
## <pool of TrafficView>@<level>. From what tools/reduce-models.py wrote: -- <folder>

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var lib := MeshLibrary.new()
	for n: String in JSON.parse_string(FileAccess.get_file_as_string(dir + "/info.json")):
		if "@" in n: _add(lib, n, load("res://tests/pack_people.gd").read(dir + "/" + n + ".raw", n))
	for n: String in JSON.parse_string(FileAccess.get_file_as_string(dir + "/vehicles.json")): _add(lib, "body_" + n, _vehicle(dir + "/v-" + n + ".raw"))
	print("lods.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/lods.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
func _add(lib: MeshLibrary, n: String, m: ArrayMesh) -> void:
	var id := lib.get_last_unused_item_id()
	lib.create_item(id); lib.set_item_name(id, n); lib.set_item_mesh(id, m)
func _vehicle(file: String) -> ArrayMesh:
	var f := FileAccess.open(file, FileAccess.READ)
	var points := f.get_32()
	var count := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(points * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(points * 12).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = f.get_buffer(points * 8).to_vector2_array(); a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(points * 8).to_vector2_array()
	var ix := f.get_buffer(count * 4).to_int32_array()
	for i in range(0, count, 3): var t := ix[i]; ix[i] = ix[i + 1]; ix[i + 1] = t      # glTF winds the other way
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
