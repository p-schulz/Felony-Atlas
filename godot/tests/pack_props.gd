extends SceneTree
## Weapons and things in hands: assets/models/props.res from what tools/build-props.py wrote: -- <folder>
## One mesh a thing. The simple one for the distance is a second list of corners in it, which the engine
## takes as soon as the difference is smaller than a pixel.

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/info.json"))
	var lib := MeshLibrary.new()
	for n: String in info:
		var f := FileAccess.open(dir + "/" + n + ".raw", FileAccess.READ)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lists: Array[PackedInt32Array] = []
		var before := 0
		var box := AABB()
		for level in 2:
			var points := f.get_32()
			var count := f.get_32()
			for i in points:
				var v: Array[float] = []
				for k in 9: v.append(f.get_float())
				st.set_normal(Vector3(v[3], v[4], v[5])); st.set_uv(Vector2(v[6], v[7])); st.set_uv2(Vector2(v[8], 0.0)); st.add_vertex(Vector3(v[0], v[1], v[2]))
				box = AABB(Vector3(v[0], v[1], v[2]), Vector3.ZERO) if level == 0 and i == 0 else box.expand(Vector3(v[0], v[1], v[2]))
			var ix := f.get_buffer(count * 4).to_int32_array()
			for i in range(0, count, 3): var t := ix[i]; ix[i] = ix[i + 1] + before; ix[i + 1] = t + before; ix[i + 2] += before
			lists.append(ix); before += points
		for ix in lists: for i in ix: st.add_index(i)
		st.generate_tangents()
		var a := st.commit_to_arrays()
		a[Mesh.ARRAY_INDEX] = lists[0]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], { box.get_longest_axis_size() * 0.012: lists[1] } if lists[1].size() < lists[0].size() else {})
		m.set_meta("icon", int(info[n].icon)); m.set_meta("far", lists[1] if lists[1].size() < lists[0].size() else lists[0])      # for what is put together of several
		var id := lib.get_last_unused_item_id()
		lib.create_item(id); lib.set_item_name(id, n); lib.set_item_mesh(id, m)
	print("props.res: %d meshes, error %d" % [lib.get_item_list().size(), ResourceSaver.save(lib, "res://assets/models/props.res", ResourceSaver.FLAG_COMPRESS)])
	quit()
