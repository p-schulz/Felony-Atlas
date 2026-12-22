extends Node
## Takes pictures of the running game: godot --path . res://tests/shot.tscn -- map=test-town
## out=/tmp/a.png time=night weather=rain secs=3 zoom=1 tilt car at=x,y size=1280x720 semantic retro menu

func _ready() -> void:
	Settings.volatile = true
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.xmas = a.has("xmas")
	Settings.values.time = a.get("time", "day")
	Settings.values.weather = a.get("weather", "clear")
	for k: String in ["retro", "blood"]: Settings.values[k] = a.has(k)
	if a.has("noglow"): Settings.values.glow = false
	if a.has("noshadow"): Settings.values.shadows = false
	if a.has("touch"): Settings.touch = true
	if a.has("size"): get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1)))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	if a.has("menu") and not a.has("map"):
		if a.menu != "1": main.menu._go(a.menu)
		if a.has("sel"): for i in int(a.sel): main.menu._step(1)
		main.menu._t = 7.0
		await _save(a.out); return
	var t0 := Time.get_ticks_msec()
	await main.world.load_map(MapPackage.find(a.get("map", "test-town")))
	var t1 := Time.get_ticks_msec()
	main.start({ "seed": 7 })
	main.menu.visible = false
	var t2 := Time.get_ticks_msec()
	main.set_process(false)
	main.zoom = float(a.get("zoom", "1")); main.tilt = a.has("tilt")
	if a.has("semantic"): main.world.set_semantic(true); main._apply_screen()
	if a.has("at"): Game.player.stand(float(a.at.get_slice(",", 0)), float(a.at.get_slice(",", 1)), 0.0, 1.0); Game.player.h = Game.player.surface(Game.player.x, Game.player.y, 0, 50)
	if a.has("wet"): main.world.weather.wet = 1.0; main.world.weather.puddles = 0.2
	if a.has("cover"): main.world.weather.cover = 1.0
	if a.has("car"): main.use(); main.use()
	var step := 0.0
	var n := int(float(a.get("secs", "3")) * 30)
	for i in n:
		var b := Time.get_ticks_usec()
		main.advance(1.0 / 30.0, Intent.new())
		step += (Time.get_ticks_usec() - b) / 1000.0
	main.cam_h = (46.0 if Game.player.mode == 1 else 32.0) * main.zoom
	main.advance(0.001, Intent.new())
	print("load %d ms, start %d ms, frame script %.2f ms, vehicles %d people %d" % [t1 - t0, t2 - t1, step / maxf(1, n), Game.traffic.vehicle_count() if Game.traffic else 0, Game.traffic.ped_count() if Game.traffic else 0])
	if a.has("menu"):
		main.menu.open()
		if a.menu != "1": main.menu._go(a.menu)
	await _save(a.get("out", "/tmp/shot.png"))

func _save(out: String) -> void:
	for i in 4: await RenderingServer.frame_post_draw
	var t := Time.get_ticks_usec()
	for i in 3: await RenderingServer.frame_post_draw
	print("frame %.0f ms, %d draw calls, %d k triangles" % [(Time.get_ticks_usec() - t) / 3000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
