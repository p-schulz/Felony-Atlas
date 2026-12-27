extends Node
## Getting in and out, as a strip of pictures: godot --path . res://tests/steps.tscn -- map=test-town
## do=in|gun|pull|out|bike|shove|metro|alight|cut type=car at=0.2,0.5,0.8 out=/tmp/a.png side=-1 (stands on its right)

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	Custom.dir = "user://test-missions/"
	var a := { "do": "in", "map": "test-town", "type": "car", "at": "0.2,0.5,0.7,0.9,1.1,1.4", "out": "/tmp/a.png", "side": "1", "far": "4.6", "night": "", "turn": "0.6", "up": "2.2", "id": "-90", "dents": "0", "glass": "0", "torn": "0" }
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.time = "night" if a.night else "day"; Settings.values.weather = "clear"; Settings.values.event = "none"; Settings.values.outline = true
	Settings.values.style = "gritty"
	get_window().size = Vector2i(720, 480)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find(a.map))
	main.start({ "seed": 7 })
	main.world.doy = 170; main.world.set_hour(13.0); main.world.weather.cover = 0.0; Game.fx.booth.halo.visible = false
	main.menu.visible = false; main.set_process(false); main.hud.visible = false
	Medics.chance = 0.0
	var p := Game.player
	var side := float(a.side)
	var c: CarBody
	var l_at := Vector2(p.x, p.y)
	Game.boarding.live = true
	if a.do in ["metro", "alight"]:
		var u := Game.below
		u._build()
		var all := []
		for st: Dictionary in u.metro.stations: for f: Dictionary in st.platforms: all.append(f.room)
		var r: Rooms.Room
		for n in all.size() * 3:
			r = all[n / 3]
			var w: float = [0.48, -0.48, 0.0][n % 3]
			var q := r.point(w * r.long, 0.0)
			p.stand(q.x, q.y, r.z, r.yaw)
			u._train.clear(); u._next = 0.0
			for i in 1600:
				u.update(0.05)
				if u._halt > 0.0 and u._halt < 8.0 and u._train[0].out == 0.0 and absf(u._train[0].h - r.z) < 2.0 and Vector2(u._train[0].x - p.x, u._train[0].y - p.y).length() < r.long: break
			if u._halt > 0.0 and u._stops.any(func(s: float) -> bool: return s > u._s + 1.0): break
		c = u._train[0]
		var e := u._edge(r, Vector2(c.x, c.y))
		print("frame train ", [c.x, c.y, c.h, c.v, u._halt], " edge ", e, " ", u._edges)
		p.stand(e.x, e.y, e.z, 0.0)
		if a.do == "alight": Game.boarding.live = false; u.use(); Game.boarding.live = true
		u.use()
		side = 1.0 if (Vector2(p.x, p.y) - Vector2(c.x, c.y)).rotated(-c.yaw).y > 0.0 else -1.0
	else:
		var l := Game.jobs.near_lane(p.x, p.y, 60.0)
		c = Game.new_car(a.type, l.x, l.y, l.h, l.yaw, 0xb3202a, int(a.id))
		if a.do in ["gun", "pull", "shove"]: c.rider = 1
		Game.parked.add(c)
		var off := Vector2(-0.9, side * (c.W / 2.0 + 1.5)).rotated(c.yaw)
		p.stand(c.x + off.x, c.y + off.y, c.h, c.yaw)
		for i in Game.parked.size(): if Game.parked.at(i) != c and Game.parked.at(i).distance_to_point(p.x, p.y) < 14.0: Game.parked.at(i).place(9e4, 9e4, 0, 0, 0)
		if a.do == "gun": Game.weapons.give("pistol", 30); Game.weapons.current = "pistol"
		if a.do == "out": Game.boarding.live = false; main.use(); Game.boarding.live = true
		Game.traffic = null
		if a.do == "tracks": side = 0.0
		elif a.do == "boom": side = 0.0; c.place(9e4, 9e4, 0.0, 0.0, 0.0); p.stand(l.x + 12.0, l.y, l.h, 0.0); Game.fx.explosion(l.x, l.y, l.h, 1.5)
		elif a.do == "dent":
			side = 0.0; p.stand(c.x + 12.0, c.y, c.h, 0.0); c.dents = int(a.dents); c.glass = int(a.glass); c.torn = int(a.torn)
			if a.has("wreck"): c.wreck = true
			if a.has("fly"):
				for k in 6: if not c.panel(k).is_empty(): Game.damage._lose(c, k)
		elif a.do != "cut": main.use()
	if a.has("cover"): main.world.weather.cover = float(a.cover); main.world.weather.preset = "clear"
	if a.do == "boom": c = Game.new_car("car", p.x - 12.0, p.y, p.h, 0.0, 0, -90)
	if a.do == "tracks":
		# Walk a bow, then a car comes by in a bend.
		Game.damage._last.clear(); c.place(l_at.x - 14.0, l_at.y - 9.0, p.h, 0.0)
		for i in 260:
			var k := i / 260.0
			p.stand(l_at.x - 6.0 + 12.0 * k, l_at.y + 3.0 + 1.5 * sin(k * 6.0), p.h, 0.0)
			c.place(l_at.x - 9.0 + 18.0 * k, l_at.y - 2.0 + 5.0 * k * k, p.h, atan2(10.0 * k, 18.0))
			main.world.snow_tracks.update(0.03, main.world.mats)
			if i % 6 == 0: await RenderingServer.frame_post_draw
		Game.fx.explosion(l_at.x + 5.0, l_at.y - 6.0, p.h, 1.0)
	var times := str(a.at).split_floats(",")
	var sheet := Image.create(720 * mini(3, times.size()), 480 * ceili(times.size() / 3.0), false, Image.FORMAT_RGB8)
	var t := 0.0
	for i in times.size():
		while t < times[i]: main.advance(1.0 / 60.0, Intent.new()); t += 1.0 / 60.0
		main._ring.visible = false; get_tree().set_group("tags", "visible", false)
		main.camera.fov = 45.0; main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE; main.camera.near = 0.05; main.camera.far = 2000.0
		var way := Vector2.from_angle(c.yaw + (side * PI / 2 - side * float(a.turn) if side else float(a.turn) + (0.0 if a.has("still") else i * TAU / times.size()))) * float(a.far)
		main.camera.look_at_from_position(World.to_godot(c.x + way.x, c.y + way.y, c.h + float(a.up)), World.to_godot(c.x, c.y, c.h + 0.9))
		for k in (12 if i == 0 else 3): await RenderingServer.frame_post_draw
		var pic := get_viewport().get_texture().get_image(); pic.convert(Image.FORMAT_RGB8)
		if a.do == "cut":
			main.advance(0.001, Intent.new()); main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			Game.shutter._rect.visible = true; Game.shutter._show(times[i])
			for k in 3: await RenderingServer.frame_post_draw
			pic = get_viewport().get_texture().get_image(); pic.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(pic, Rect2i(0, 0, 720, 480), Vector2i(720 * (i % 3), 480 * (i / 3)))
		print("frame car ", [c.x, c.y, c.h, c.yaw, Game.parked.has(c), c.torn, way])
		print("frame %.2f mode %d active %s act %d into %.2f door %.2f others %d" % [t, p.mode, Game.boarding.active, p.ped.act, p.ped.into, c.door, Game.classic.others.size()])
	sheet.save_png(a.out)
	get_tree().quit()
