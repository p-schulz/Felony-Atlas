extends SceneTree
## Runs the generator in the engine inside osmcore, for tools/parity-generator.mjs:
## godot --headless --path godot -s res://tests/generate.gd -- <prelude.js> <map data> <options.json> <out folder>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var js: RefCounted = ClassDB.instantiate("OsmScript")
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = js.run(FileAccess.get_file_as_string(a[0]) + FileAccess.get_file_as_string("res://assets/generator/generator.js"), "generate", FileAccess.get_file_as_string(a[2]), FileAccess.get_file_as_bytes(a[1]))
	if r.has("error"): printerr(r.error); quit(1); return
	print("generated in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for n: String in r.files:
		DirAccess.make_dir_recursive_absolute(a[3].path_join(n).get_base_dir())
		FileAccess.open(a[3].path_join(n), FileAccess.WRITE).store_buffer(r.files[n])
	quit()
