extends Node
## A line-up of people for a look at the models: godot --path . res://tests/people.tscn -- out=/tmp/a.png [top] [limp] [rain]
func _ready() -> void:
	Settings.volatile = true
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.merge({ "xmas": false, "time": "day", "weather": "clear", "classic": false, "glow": false }, true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find("test-town"))
	main.start({ "seed": 7 }); main.menu.visible = false; main.set_process(false); main.hud.visible = false
	main.advance(0.001, Intent.new())
	main._ring.visible = false
	var p := Game.player
	var peds: Array[PedBody] = []
	for i in 24:
		var o := PedBody.new()
		o.id = i * 7 + 1; o.shirt = i; o.shirt_hex = -1; o.size = 0.94 + (i * 5 % 12) / 100.0; o.scale = 1.0
		o.place(p.x + (i % 8 - 3.5) * 0.95, p.y - (i / 8) * 1.7 + 2.0, p.h, -PI / 2 + (i % 3 - 1) * 0.6)
		o.state = 0 if i < 16 else [1, 1, 3, 4, 1, 1, 1, 1][i % 8]; o.gait = i * 0.8; o.pace = 1.0 if i >= 8 and i < 16 else 0.0
		if i >= 22: o.aim = i - 21
		if a.has("limp"): o.go_limp(Vector3.ZERO, Vector3(randf_range(-4, 4), randf_range(-4, 4), 1.5), 1.0)
		peds.append(o)
	var none: Array[CarBody] = []
	for k in int(a.get("limp", "0")): for o in peds: o.step_limp(1.0 / 30, Game.map, none)
	if a.has("armed"):
		# The player with each weapon in turn, and the choice box.
		main.set_process(false); main.hud.visible = true
		Game.classic.set_enabled(true)
		Game.weapons.give(a.armed, 50); Game.weapons.current = a.armed
		main.tilt = true; main.zoom = 0.16; p.yaw = 0.6
		Game.weapons.drop("rifle", p.x + 2.0, p.y + 1.0, p.h); Game.weapons.drop("medkit", p.x + 1.0, p.y - 2.0, p.h)
		for i in 90: main.advance(1.0 / 30, Intent.new())
		if a.has("fire"):
			Game.classic.aim = Vector2(p.x + 8.0, p.y + 4.0); Game.weapons.ignite(p.x + 3.0, p.y + 2.5, p.h, 1.5, 9.0)
			for i in 14: Game.classic.fire(); main.advance(1.0 / 30, Intent.new())
		if a.has("ask"): Game.story.ask("Who is calling?", ["Rosa · dispatch: First Fare", "Dex: Three Lights", "Odd jobs"], func(_i: int) -> void: pass)
		main.hud.refresh()
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
		get_tree().quit()
		return
	var v: OsmAgentView = main.view.view
	v.set_rain(1.0 if a.has("rain") else 0.0)
	v.set_cull(p.x, p.y, 60.0)
	v.update(null, 1.0, CarSet.new(), none, peds)
	var at := World.to_godot(p.x, p.y + 0.4, p.h + 0.7)
	main.camera.look_at_from_position(at + (Vector3(0, 9, 0.01) if a.has("top") else Vector3(0, 2.6, 4.4)), at, Vector3.FORWARD if a.has("top") else Vector3.UP)
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
	get_tree().quit()
