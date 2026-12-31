extends Node
## Pictures of smoke and fire: godot --path . res://tests/effects.tscn -- out=/tmp/e [night] [size=WxH] what=blast|burn|ail|skid|molotov at=0.1,0.5,1.5
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.merge({ "event": "none", "time": "night" if a.has("night") else "day", "weather": "clear", "classic": true, "inked": a.get("inked", "off") if a.get("inked") != "1" else "always" }, true)
	get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1))) if a.has("size") else Vector2i(1000, 700)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find("test-town"))
	main.start({ "seed": 7 }); main.menu.visible = false; main.set_process(false); main.hud.visible = false
	main._ring.visible = false; main.tilt = true; main.zoom = 0.55
	var p := Game.player
	var k := Game.classic
	var c := Game.new_car("car", p.x + 2.0, p.y + 4.0, p.h, 0.4, 0x8c1c1c, 77)
	Game.parked.add(c)
	var run := func(secs: float, keys: Intent) -> void: for i in roundi(secs * 60): main.advance(1.0 / 60, keys)
	var keys := Intent.new()
	run.call(0.5, keys)
	match a.get("what", "blast"):
		"blast": c.hp = 1.0; k.damage(c, 5.0); run.call(2.25, keys)
		"burn": c.hp = 1.0; k.damage(c, 5.0); c.burn = 60.0
		"ail": k.hp_of(c); k.damage(c, c.hp * 0.7)
		"molotov": Game.weapons.ignite(p.x + 4.0, p.y - 3.0, p.h, 2.6, 7.0)
		"skid":
			var q := Game.jobs.near_lane(p.x, p.y, 200.0)
			p.stand(q.x, q.y, q.h, q.yaw); c.place(q.x, q.y, q.h, q.yaw); Game.parked.erase(c); p.enter(c)
			p.vx = cos(q.yaw) * 17.0; p.vy = sin(q.yaw) * 17.0; keys.left = true; keys.brake = true; keys.up = true
	var t := 0.0
	for s: String in str(a.get("at", "0.1,0.5,1.5")).split(","):
		run.call(float(s) - t, keys); t = float(s)
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [a.get("out", "/tmp/e"), s])
	get_tree().quit()
