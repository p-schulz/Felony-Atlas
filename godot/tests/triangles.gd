extends Node
## What the triangles of a picture are spent on: the views of the benchmark, held still, once with everything and once
## without each group of nodes. The difference is what that group costs, with levels of detail, ink lines and shadows as drawn.
##     godot --path godot res://tests/triangles.tscn -- view=1 [map=stuttgart] [preset=high] [turns=3] [event=xmas]
## out=/tmp/a: pictures of the same moments instead (a_0.png ...). models=1: only the meshes by themselves, per level.

func _ready() -> void:
	Settings.volatile = true
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	if a.has("models"): _models(); get_tree().quit(); return
	get_window().size = Vector2i(1280, 720) if a.has("out") else Vector2i(200, 112)
	SaveGame.dir = "user://test-worlds/"
	var main: Node = load("res://scenes/main.tscn").instantiate(); add_child(main)
	main.menu.visible = false
	for k: String in Graphics.PRESETS[a.get("preset", "high")]: Settings.put(k, Graphics.PRESETS[a.get("preset", "high")][k])
	Settings.put("scale3d", 100 if a.has("out") else 50)
	Settings.put("event", a.get("event", "none"))
	await main.world.load_map(MapPackage.find(a.get("map", "stuttgart")))
	print("loaded %d ms" % Time.get_ticks_msec())
	main.start({ "seed": 7, "film": true }); main.menu.visible = false
	var v := int(a.get("view", "1"))
	var p := Game.player
	var at := Benchmark._place()
	p.stand(at.x, at.y, p.surface(at.x, at.y, 0.0, 50.0), 0.0)
	main.world.weather.rain = 0.0; main.world.weather.snow = 0.0; main.world.weather.cover = 0.0
	var shot := {}
	Benchmark._go(v, shot, "")
	var none := Intent.new()
	main.set_process(false)
	var film: Cinema = main.film
	var list: Array[Dictionary] = [{ "secs": 1e6, "words": [], "eye": func(_k: float, _t: float) -> Array: return Benchmark._eye(), "each": func(_d: float, _t: float) -> void: pass, "far": shot.far }]
	film.title = true; film.play(list)
	print("playing %d ms" % Time.get_ticks_msec())
	var turns := int(a.get("turns", "3"))
	var sum := {}
	var all := [0, 0, 0]
	for turn in turns:
		Benchmark._t = Benchmark.SECS * (turn + 0.13) / turns
		main.set_process(true)
		for i in 14: await get_tree().process_frame
		var end := Time.get_ticks_msec() + 15000
		while not main.world._loads.is_empty() and Time.get_ticks_msec() < end: await get_tree().process_frame
		for i in 4: await get_tree().process_frame
		main.set_process(false)
		if a.has("out"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.out, turn]); continue
		var began := Time.get_ticks_msec()
		var groups := {}
		_sort(main, groups)
		var base := await _count()
		for i in 3: all[i] += base[i]
		for g: String in groups:
			for o: Node3D in groups[g]: o.visible = false
			var now := await _count()
			for o: Node3D in groups[g]: o.visible = true
			if not sum.has(g): sum[g] = [0, 0, 0, 0]
			for i in 3: sum[g][i] += base[i] - now[i]
			sum[g][3] = maxi(sum[g][3], groups[g].size())
		print("turn %d: %d groups, %.1f s, picture %d k, shadows %d k" % [turn, groups.size(), (Time.get_ticks_msec() - began) / 1000.0, base[0] / 1000, base[1] / 1000])
	if a.has("out"): get_tree().quit(); return
	var names := sum.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return sum[x][0] + sum[x][1] > sum[y][0] + sum[y][1])
	print("TRI view %d: picture %d k, shadows %d k, draw calls %d, vehicles %d" % [v, all[0] / turns / 1000, all[1] / turns / 1000, all[2] / turns, Game.traffic.vehicle_count()])
	for g: String in names:
		if absi(sum[g][0]) + absi(sum[g][1]) + absi(sum[g][2]) >= 500 * turns: print("TRI   %-34s %8.1f k  %8.1f k   calls %4d  nodes %d" % [g, sum[g][0] / 1000.0 / turns, sum[g][1] / 1000.0 / turns, sum[g][2] / turns, sum[g][3]])
	get_tree().quit()
func _count() -> Array[int]:
	await RenderingServer.frame_post_draw
	var r := get_viewport().get_viewport_rid()
	var ask := func(t: int, w: int) -> int: return RenderingServer.viewport_get_render_info(r, t, w)
	return [ask.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), ask.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		ask.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME) + ask.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]
## Group names: whose child it is, and what it is.
func _sort(root: Node, groups: Dictionary) -> void:
	for o: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if not o.is_visible_in_tree(): continue
		var up := o.get_parent()
		var g := ""
		if up is TrafficView:
			var n := str(o.name).trim_prefix("shade_").trim_prefix("cast_")
			var far := n.length() > 2 and n[-2] == "_" and n[-1].is_valid_int()      # "@" in a pool's name became "_"
			var l := n[-1] if far else "0"
			var w := n.left(-2) if far else n
			g = "people body " + w if w.begins_with("person") else "vehicles bodies" if w.begins_with("body_") else "vehicles wheels" if w in ["wheel", "alloy", "hoop"] else "vehicles boxes" if w in ["paint", "dark", "glass", "sig_head"] else "people hair" if w.begins_with("hair") or w in ["beard", "beard_long", "moustache"] else "people things" if w in ["skirt", "coat", "hood", "collar", "bag", "backpack", "phones", "glasses", "ball", "umbrella", "helmet"] or w.begins_with("hat_") else "traffic " + w
			g += " L" + l if w.begins_with("person") or w.begins_with("body_") else ""
		elif up is Plants: g = "trees near" if o.visibility_range_begin == 0.0 and o.material_override == up.material else "trees far" if o.material_override == up.material else "planters"
		else:
			var q: Node = up
			while q and q.get_script() == null: q = q.get_parent()
			var own := str(q.get_script().get_global_name()) if q else "?"
			var n := str(o.name)
			g = own + " " + ("(nameless)" if n.begins_with("@") else n.rstrip("0123456789_"))
		if not groups.has(g): groups[g] = []
		groups[g].append(o)

static func tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n
func _models() -> void:
	var far: MeshLibrary = load("res://assets/models/lods.res")
	var say := func(name: String, m: Mesh, pool: String) -> void:
		var t := "%-22s %6d" % [name, tris(m)]
		for l in [1, 2, 3]: var i := far.find_item_by_name("%s@%d" % [pool, l]); if i >= 0: t += " %6d" % tris(far.get_item_mesh(i))
		print("MOD ", t)
	var f: Node = load("res://assets/models/vehicles.glb").instantiate()
	for q: MeshInstance3D in f.find_children("*", "MeshInstance3D"): say.call(str(q.name), q.mesh, "body_" + str(q.name))
	f.free()
	var l: MeshLibrary = load("res://assets/models/people.res")
	for i in l.get_item_list(): say.call("people " + l.get_item_name(i), l.get_item_mesh(i), { "body_far": "person_far" }.get(l.get_item_name(i), l.get_item_name(i)))
	for k in 13: print("MOD tree %-17s %s" % [["linden", "plane", "birch", "poplar", "oak", "cherry", "spruce", "pine", "shrub", "bloom", "fern", "tuft", "wild"][k], [0, 1, 2].map(func(s: int) -> String: return "%d/%d" % [tris(OsmPlants.mesh(k, s, false)), tris(OsmPlants.mesh(k, s, true))])])
	Rooms.open()
	var r: Array = Rooms.data.props.keys().map(func(n: String) -> Array: return [tris(Rooms.mesh_of(n)), n])
	r.sort(); r.reverse(); print("MOD rooms ", r.slice(0, 12))
