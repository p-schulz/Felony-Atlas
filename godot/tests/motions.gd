extends Node
## How people move, as pictures of a film: the walkers of the test site from the side, then the player who runs and leaps.
## godot --path . --fixed-fps 30 res://tests/motions.tscn -- out=/tmp/m secs=5 [scene=walk|run|leap] size=1280x720

func _ready() -> void:
	Settings.volatile = true
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	var size := str(a.get("size", "1280x720")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.menu.visible = false
	Settings.values.merge({ "time": "day", "weather": "clear", "event": "none", "quality": "high", "outline_width": 60 }, true)
	await main.world.load_map(MapPackage.find("test-site"))
	main.start({ "seed": 1, "sandbox": true })
	main.menu.visible = false; main.hud.visible = false
	var p := Game.player
	var leap: bool = a.get("scene", "walk") == "leap"
	if leap: p.stand(Sandbox.AT.x - 17.0, Sandbox.AT.y - 6.2, p.h, 0.0)
	else: p.stand(Sandbox.AT.x, Sandbox.AT.y - 14.0, p.h, 0.0)
	for i in 20: await get_tree().process_frame
	main.set_process(false)                          # from here on nobody else moves the camera or the player
	for q: String in ["tags", "halo"]: get_tree().set_group(q, "visible", false)
	if Game.fx.booth: Game.fx.booth.halo.visible = false
	RenderingServer.render_loop_enabled = false
	var keys := Intent.new()
	keys.move = Vector2(1, 0); keys.run = true; keys.face = 0.0
	var c: Camera3D = main.camera
	c.projection = Camera3D.PROJECTION_PERSPECTIVE; c.near = 0.1; c.fov = 30.0
	const DT := 1.0 / 30.0
	var time := 50.0
	var lane := 2 if a.get("scene", "walk") == "run" else 0
	var pair: Array = Game.sandbox.dummies.filter(func(d: Sandbox.Dummy) -> bool: return d.lane in [lane, lane + 1])
	for d: Sandbox.Dummy in pair: d.way = 1.5 * (d.lane - lane); d.ped.place(d.home.x + d.way, d.home.y, d.home.z, 0.0)
	for i in int(float(a.get("secs", "5")) * 30.0):
		time += DT
		var row: Array[PedBody] = []
		if leap:
			if i % 55 == 25: p.jump()
			p._walk(DT, keys, [] as Array[CarBody])
			p.ped.aim = 0; row.append(p.ped)
			c.look_at_from_position(World.to_godot(p.x + 0.8, p.y - 9.0, 1.7), World.to_godot(p.x + 0.3, p.y, 1.75))
		else:
			Game.sandbox.update(DT)
			for d in Game.sandbox.dummies: row.append(d.ped)
			var x: float = (pair[0].ped.x + pair[1].ped.x) / 2.0
			c.look_at_from_position(World.to_godot(x + 0.6, pair[1].home.y - 6.6, 2.7 if lane else 1.5), World.to_godot(x, pair[1].home.y, 0.95))
		main.view.set_eye(c.position, main.world.air())
		main.view.view.set_look(0.0, time, false)
		main.view.view.update(Game.traffic, 1.0, null, [], row); main.view.hide_empty()
		await get_tree().process_frame
		RenderingServer.force_draw(false, DT)
		get_viewport().get_texture().get_image().save_jpg("%s-%04d.jpg" % [a.get("out", "/tmp/m"), i], 0.92)
	get_tree().quit()
