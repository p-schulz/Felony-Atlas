extends SceneTree
## Runs the generator for tools/parity-generator.mjs and tools/bake-map.mjs:
## godot --headless --path godot -s res://tests/generate.gd -- <map data> <options.json> <out folder>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var gen: RefCounted = ClassDB.instantiate("OsmGenerator")
	var t0 := Time.get_ticks_msec()
	var place: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	if not place.has("smooth"): place.smooth = 0.0
	if not place.has("more_stairs"): place.more_stairs = 0
	if not place.has("earthworks"): place.earthworks = 0
	if not place.has("ridged_roofs"): place.ridged_roofs = 0
	if not place.has("road_tunnels"): place.road_tunnels = 0
	for k: String in ["rail_tunnels", "joined_buildings", "curbstones", "adverts", "hydrants", "street_objects", "scenery", "works", "sites", "road_boards", "guard_rails", "turn_lanes", "highways", "subways", "churches", "merged_junctions", "clean_streets", "lifts"]: if not place.has(k): place[k] = 0
	gen.begin(place, FileAccess.get_file_as_bytes(a[0]), {})
	while gen.step(): pass
	var r: Dictionary = gen.take()
	if r.has("error"): printerr(r.error); quit(1); return
	print("generated in %.2f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for n: String in r.files:
		DirAccess.make_dir_recursive_absolute(a[2].path_join(n).get_base_dir())
		FileAccess.open(a[2].path_join(n), FileAccess.WRITE).store_buffer(r.files[n])
	quit()
