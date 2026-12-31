extends SceneTree
## Furniture: assets/models/furniture.res from what tools/build-furniture.py wrote: -- <folder>
## COLOR: how light a corner is, and in a which of the mesh's own "looks"; Rooms puts the numbers of
## rooms.json there. "far": the list of corners for the distance.

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var info := {}
	for q in DirAccess.get_files_at(dir): if q.begins_with("info."): info.merge(JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + q)), true)
	var lib := MeshLibrary.new()
	for n: String in info:
		var f := FileAccess.open(dir + "/" + n + ".raw", FileAccess.READ)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var at := PackedVector3Array(); var normal := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var c := PackedColorArray()
		var lists: Array[PackedInt32Array] = []
		for level in 2:
			var points := f.get_32()
			var count := f.get_32()
			var before := at.size()
			for i in points:
				var v: Array[float] = []
				for k in 11: v.append(f.get_float())
				at.append(Vector3(v[0], v[1], v[2])); normal.append(Vector3(v[3], v[4], v[5])); uv.append(Vector2(v[6], v[7])); uv2.append(Vector2(v[10], 0.0)); c.append(Color(v[8], v[8], v[8], v[9] / 255.0))
			var ix := f.get_buffer(count * 4).to_int32_array()
			for i in range(0, count, 3): var t := ix[i]; ix[i] = ix[i + 1] + before; ix[i + 1] = t + before; ix[i + 2] += before
			lists.append(ix)
		a[Mesh.ARRAY_VERTEX] = at; a[Mesh.ARRAY_NORMAL] = normal; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = lists[0]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.set_meta("looks", info[n].looks); m.set_meta("far", lists[1] if lists[1].size() < lists[0].size() else lists[0])
		var id := lib.get_last_unused_item_id()
		lib.create_item(id); lib.set_item_name(id, n); lib.set_item_mesh(id, m)
	print("furniture.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/furniture.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
