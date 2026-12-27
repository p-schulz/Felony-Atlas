extends Node
## A line-up of vehicles for a look at the models: godot --path . res://tests/vehicles.tscn -- out=/tmp/a.png [set=0|1|2|3] [night] [low] [yaw=0.6]
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.merge({ "event": "none", "time": "night" if a.has("night") else "day", "weather": "clear", "classic": false, "glow": false }, true)
	if a.has("size"): get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1)))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find("test-town"))
	main.start({ "seed": 7 }); main.menu.visible = false; main.set_process(false); main.hud.visible = false
	main.advance(0.001, Intent.new())
	main._ring.visible = false
	var p := Game.player
	var cars: Array[CarBody] = []
	var sets := [["car", 12, 4, 2.6, 6.0], ["van,bus,truck", 6, 3, 4.6, 14.0], ["motorcycle,bicycle,scooter,car,tank,van", 6, 6, 2.6, 5.0], ["tank", 2, 2, 6.4, 0.0]]
	var w: Array = sets[int(a.get("set", "0"))]
	var types: PackedStringArray = w[0].split(",")
	var paint := [0xb8bcc2, 0x8c1c1c, 0x2c4a7a, 0xe8e4da, 0x1f2326, 0x4d6b45, 0xc77f22, 0x6b7f8f]
	for i in w[1]:
		var c: CarBody = Game.new_car(types[i % types.size()], p.x + (i % w[2] - (w[2] - 1) * 0.5) * w[3], p.y - (i / w[2]) * w[4], p.h, -PI / 2 + float(a.get("yaw", "0.5")), paint[i % 8], 100 + i)
		if w[0] == "tank": c.color = 0x66744a; c.turret_yaw = 0.5 * i; c.wreck = a.has("wreck") and i == 1; c.yaw += PI * 0.72 * i
		c.police = w[0] == "car" and i == w[1] - 1
		c.lights_off = not a.has("night"); c.brake = i % 2
		cars.append(c)
	var none: Array[CarBody] = []
	var nobody: Array[PedBody] = []
	var v: OsmAgentView = main.view.view
	v.set_cull(p.x, p.y, 90.0)
	v.set_eye(World.to_godot(p.x, p.y, p.h + 2.0), 18.0)
	v.update(null, 1.0, CarSet.new(), cars, nobody)
	main.view.hide_empty()
	var k: float = [1.0, 2.2, 1.0, 0.95][int(a.get("set", "0"))]
	var at := World.to_godot(p.x, p.y - w[4] * (0.8 if w[1] > w[2] else 0.0), p.h + 0.6)
	main.camera.look_at_from_position(at + (Vector3(0, 1.6, 9.5) if a.has("low") else Vector3(0, 5.5, 9.5)) * k, at, Vector3.UP)
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/vehicles.png"))
	get_tree().quit()
