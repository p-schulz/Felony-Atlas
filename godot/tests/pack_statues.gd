extends SceneTree
## Statues: assets/models/statues.res from what tools/build-statues.py wrote: -- <folder>
## COLOR.r: how much room there is in front of a corner. "far": the same one for the distance.

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var lib := MeshLibrary.new()
	for q in DirAccess.get_files_at(dir): if q.get_extension() == "raw":
		var f := FileAccess.open(dir + "/" + q, FileAccess.READ)
		var two: Array[ArrayMesh] = []
		for level in 2:
			var points := f.get_32()
			var count := f.get_32()
			var at := PackedVector3Array(); var normal := PackedVector3Array(); var c := PackedColorArray()
			for i in points:
				var v: Array[float] = []
				for k in 7: v.append(f.get_float())
				at.append(Vector3(v[0], v[1], v[2])); normal.append(Vector3(v[3], v[4], v[5])); c.append(Color(v[6], v[6], v[6]))
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = at; a[Mesh.ARRAY_NORMAL] = normal; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = f.get_buffer(count * 4).to_int32_array()
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			two.append(m)
		for level in 2:
			var id := lib.get_last_unused_item_id()
			lib.create_item(id); lib.set_item_name(id, q.get_basename() + ["", "_far"][level]); lib.set_item_mesh(id, two[level])
	print("statues.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/statues.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
