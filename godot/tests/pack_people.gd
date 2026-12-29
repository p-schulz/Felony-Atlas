extends SceneTree
## Packs what tools/build-people.py wrote into one MeshLibrary: -- <folder>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/info.json"))
	var lib := MeshLibrary.new()
	for n: String in info:
		if "@" in n: continue      # for the distance: pack_lods.gd
		var m := read(dir + "/" + n + ".raw", n)
		var id := lib.get_last_unused_item_id()
		lib.create_item(id); lib.set_item_name(id, n); lib.set_item_mesh(id, m)
	print("people.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/people.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
static func read(file: String, n: String) -> ArrayMesh:
	var f := FileAccess.open(file, FileAccess.READ)
	var points := f.get_32()
	var count := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(points * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(points * 12).to_vector3_array()
	var bones := f.get_buffer(points * 16).to_float32_array()
	var bytes := PackedByteArray()
	for v in bones: bytes.append(int(v))
	a[Mesh.ARRAY_TEX_UV] = f.get_buffer(points * 8).to_vector2_array(); a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(points * 8).to_vector2_array()
	var bumps := f.get_buffer(points * 8).to_float32_array()
	a[Mesh.ARRAY_INDEX] = f.get_buffer(count * 4).to_int32_array()
	var skinned := n.begins_with("body") or n.begins_with("person") or n.get_slice("@", 0) in ["skirt", "coat"]
	if skinned: a[Mesh.ARRAY_CUSTOM0] = bytes
	if n == "body_hero": a[Mesh.ARRAY_CUSTOM1] = bumps
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, ((Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if skinned else 0) | ((Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) if n == "body_hero" else 0))
	return m
