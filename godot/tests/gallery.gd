extends Node
## Takes the pictures of the README: loads a city once and visits several places.
## godot --path . res://tests/gallery.tscn -- out=/tmp/g time=night weather=rain size=1600x900 at=x,y;x,y
## scale=70 zoom=1.3 busy=90 stage=blast|skid|medics:carry after=0.4 tilt follow yaw=90 feat=crash heat=4 secs=6 hud boom doy=170 hour=9.5 (day of the year, hour) drive cops=2 (waits for that many police cars)
## train=60: waits for a train that near and looks at it.
## eye=x,up,z,x,up,z: the camera and what it looks at, m from the player. With --headless and `find=8` it only names busy streets.

var main: Node
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.time = a.get("time", "day"); Settings.values.weather = a.get("weather", "clear"); Settings.values.event = a.get("event", "xmas" if a.has("xmas") else "none"); Settings.values.size = int(a.get("scale", "100"))
	Lang.apply(a.get("lang", "en"))
	if a.has("textures"): Settings.values.textures = a.textures
	if a.has("leaves"): Settings.values.leaves = a.leaves
	var size: PackedStringArray = str(a.get("size", "800x450")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find(a.get("map", "stuttgart")))
	main.start({ "seed": 7 })
	main.menu.visible = false
	main.set_process(false)
	if a.has("doy"): main.world.doy = int(a.doy); main.world.set_hour(float(a.get("hour", str(main.world.preset_hour(Settings.values.time)))))
	main.zoom = float(a.get("zoom", "1.4")); main.tilt = a.has("tilt") or a.has("follow"); main.follow = a.has("follow")
	main.hud.visible = a.has("hud")
	main.hud.dialog.visible = false; main.hud.dialog.process_mode = PROCESS_MODE_DISABLED
	if a.get("weather", "") in ["rain", "snow"]: main.world.weather.wet = 1.0; main.world.weather.puddles = 0.3
	if a.get("weather", "") == "snow": main.world.weather.cover = 0.85; main.world.weather.wet = 0.2; main.world.weather.puddles = 0.0
	var spots: Array[Vector2] = []
	if a.has("at"):
		for s: String in str(a.at).split(";"): spots.append(Vector2(float(s.get_slice(",", 0)), float(s.get_slice(",", 1))))
	# ram=prop:bench,shelter: a car drives into one of each; with secs= as the time after the start.
	if a.has("ram"):
		for kind: String in str(a.ram).split(","): await _ram(kind, float(a.get("secs", "0.7")), "%s_%s.png" % [a.get("out", "/tmp/g"), kind.get_slice(":", 1)])
		get_tree().quit(); return
	# wheels: the two-wheelers, ridden and standing, up close.
	if a.has("wheels"):
		await _wheels(a.get("out", "/tmp/g") + ".png"); get_tree().quit(); return
	if a.has("find"):
		for q in _busy(int(a.find)): print("%.0f,%.0f" % [q.x, q.y])
		get_tree().quit(); return
	for i in spots.size():
		_go(spots[i], 1.0)
		if a.has("yaw"): Game.player.yaw = deg_to_rad(float(a.yaw)); main.set_camera("follow" if a.has("follow") else "above")
		if a.has("drive"): _take(spots[i])
		Game.classic.heat = float(a.get("heat", "0"))
		for k in int(float(a.get("secs", "3")) * 30):
			Game.classic.health = 100.0
			var keys := Intent.new()
			if a.has("drive"): keys.up = Game.player.forward_speed() < 7.0
			main.advance(1.0 / 30.0, keys)
			if a.has("cops") and k > 60 and Game.classic.police.filter(func(u: Classic.Unit) -> bool: return Vector2(u.car.x - Game.player.x, u.car.y - Game.player.y).length() < 30.0).size() >= int(a.cops): break
		if a.has("plants"): _plants(main)
		var train: CarBody = null
		if a.has("train"):
			# Waits for the head of a train within that many metres, and looks at it from its side.
			for k in 5400:
				for c: CarBody in Game.traffic.rail_near(spots[i].x, spots[i].y, float(a.train)): if not c.lights_off: train = c
				if train: break
				Game.classic.health = 100.0; main.advance(1.0 / 30.0, Intent.new())
		if a.has("feat"): main.hud.toast._queue.assign([a.feat]); main.hud.toast._t = 1.0
		if a.has("stage"): _stage(a.stage, float(a.get("after", "0.4")))
		if a.has("busy"):
			# Look at the thickest of the moving traffic within that many metres.
			var most := 0.0
			var p := Game.player
			for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, float(a.busy)):
				var n := 0.0
				for o: CarBody in Game.traffic.vehicles_near(c.x, c.y, 16.0): n += 2.0 if o.type in ["bus", "truck"] else 1.0
				for o: PedBody in Game.traffic.peds_near(c.x, c.y, 12.0): n += 0.3
				if n > most and Game.map.nav_free(c.x, c.y): most = n; main._look = Vector2(c.x - p.x, c.y - p.y)
		if a.has("boom"):
			for q: Vector2 in [Vector2(9, 5), Vector2(-10, 7)]: Game.classic.blast(Game.player.x + q.x, Game.player.y + q.y, Game.player.h, 6.0, 300.0, null)
			for k in 8: main.advance(1.0 / 30.0, Intent.new())
		main.hud.dialog.visible = false
		main.cam_h = (46.0 if Game.player.mode == 1 else 32.0) * main.zoom
		for k in 2: main.advance(0.001, Intent.new())
		if a.has("eye"):
			var q := PackedFloat64Array(Array(str(a.eye).split(",")).map(func(t: String) -> float: return float(t)))
			var at := World.to_godot(Game.player.x, Game.player.y, Game.player.h)
			main.camera.look_at_from_position(at + Vector3(q[0], q[1], q[2]), at + Vector3(q[3], q[4], q[5]), Vector3.UP)
		if train:
			var at := World.to_godot(train.x, train.y, train.h)
			var ahead := Vector3(cos(train.yaw), 0, -sin(train.yaw))
			main.camera.look_at_from_position(at + ahead * 9.0 + ahead.cross(Vector3.UP) * 11.0 + Vector3.UP * 6.5, at + Vector3.UP * 3.2, Vector3.UP)
		for k in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s%d.png" % [a.get("out", "/tmp/g"), i])
		print("%d at=%.0f,%.0f, %d cars, %d units" % [i, spots[i].x, spots[i].y, Game.traffic.vehicles_near(Game.player.x, Game.player.y, 45.0).size(), Game.classic.police.size()])
	get_tree().quit()

## stage=blast: a car next to the player went up, `after` seconds ago. stage=medics:carry (or help, drive): the
## ambulance team in that phase, the player watches from a few steps away. stage=skid: a hard turn.
func _stage(what: String, after: float) -> void:
	var p := Game.player
	var k := Game.classic
	var go := func(secs: float, keys: Intent) -> void: for i in roundi(secs * 30): k.health = 100.0; main.advance(1.0 / 30.0, keys)
	match what.get_slice(":", 0):
		"blast":
			var best := Game.new_car("car", p.x + 6.0, p.y + 2.5, p.h, 0.5, 0x8c1c1c, 77)
			Game.parked.add(best)
			k.damage(best, 9999.0); best.burn = 0.6
			go.call(0.6 + after, Intent.new())
		"skid":
			var keys := Intent.new()
			keys.up = true; go.call(1.6, keys)
			keys.left = true; keys.brake = true; go.call(after, keys)
		"medics":
			var q: PedBody = null
			for o: PedBody in Game.traffic.peds_near(p.x, p.y, 60.0):
				if q == null or Vector2(o.x - p.x, o.y - p.y).length() < Vector2(q.x - p.x, q.y - p.y).length(): q = o
			if q == null: print("nobody"); return
			k.knockdown(q, q.x - 1.0, q.y)
			go.call(2.0, Intent.new())
			var d: Dictionary = k.downed.back()
			if not Game.medics.send(d): print("no way"); return
			var m := Game.medics.teams[0]
			for i in 2700:
				main.advance(1.0 / 30.0, Intent.new())
				if m.phase == what.get_slice(":", 1) and m.t > after: break
			print("medics: ", m.phase)
			# The picture is about them.
			var at := Vector2(m.van.car.x, m.van.car.y)
			if m.crew: at = (at + Vector2(m.crew[0].officer.x, m.crew[0].officer.y)) / 2.0
			main._look = at - Vector2(p.x, p.y)
func _ram(kind: String, secs: float, out: String) -> void:
	for q: Dictionary in Game.map.props():
		if q.kind != kind or absf(q.x) > 600.0 or absf(q.y) > 600.0: continue
		for i in 8:
			var yaw: float = q.yaw + i * PI / 4
			var at: Vector2 = Vector2(q.x, q.y) - Vector2.from_angle(yaw) * (q.hl + 5.0)
			var h := Game.map.height(at.x, at.y, q.h, 1.5)
			if is_nan(h) or Game.map.car_blocked(at.x, at.y, yaw, 7.0, 2.4, h, 1.5) or is_nan(Game.map.height(q.x + cos(yaw) * 8.0, q.y + sin(yaw) * 8.0, h, 1.0)): continue
			_go(at, 0.5)
			Game.player.enter(Game.new_car("car", at.x, at.y, h, yaw, 0xc03020, -9))
			Game.player.vx = cos(yaw) * 14.0; Game.player.vy = sin(yaw) * 14.0
			var keys := Intent.new()
			keys.up = true
			for k in int(secs * 30): main.advance(1.0 / 30.0, keys)
			if Game.fx.loose.sim.count() == 0 or Game.player.speed() < 6.0: continue
			main.cam_h = 26.0; main._look = Vector2.ZERO
			main.advance(0.001, keys)
			for k in 4: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out)
			return
	print("no way to a ", kind)
func _wheels(out: String) -> void:
	var q: Dictionary = Game.jobs.lanes()[0]
	for l in Game.jobs.lanes(): if not Game.map.car_blocked(l.x, l.y, l.yaw, 16.0, 8.0, l.h, 1.5): q = l; break
	_go(Vector2(q.x, q.y), 0.1)
	for c: CarBody in Game.traffic.vehicles_near(q.x, q.y, 40.0): Game.traffic.remove_vehicle(c)
	var i := 0
	for type: String in ["motorcycle", "bicycle", "scooter"]:
		for ridden: int in [1, 2, 0]:
			var c := Game.new_car(type, q.x + (i % 3 - 1) * 2.6, q.y + (i / 3 - 1) * 2.0, q.h, 0.5, [0x8c1c1c, 0x2c4a7a, 0x9be022][i / 3], 50 + i * 7)
			c.rider = ridden; c.lights_off = true; c.gait = i
			if i == 1: c.roll = -0.5
			Game.parked.add(c)
			i += 1
	Game.player.stand(q.x + 40.0, q.y, q.h, 0.0)
	main.advance(0.001, Intent.new())
	main.camera.look_at_from_position(World.to_godot(q.x - 1.5, q.y - 7.5, q.h + 5.0), World.to_godot(q.x, q.y, q.h + 0.5), Vector3.UP)
	for k in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
func _go(at: Vector2, secs: float) -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT: main.use()
	p.stand(at.x, at.y, 0.0, 1.0); p.h = p.surface(at.x, at.y, 0, 50)
	for k in int(secs * 30): main.advance(1.0 / 30.0, Intent.new())
func _take(at: Vector2) -> void:
	var best: CarBody = null
	for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 60.0):
		if c.type == "car" and (best == null or c.distance_to_point(at.x, at.y) < best.distance_to_point(at.x, at.y)): best = c
	if best == null: return
	Game.traffic.remove_vehicle(best); Game.player.enter(best)
func _busy(count: int) -> Array[Vector2]:
	var found: Array = []
	for y in range(-700, 701, 200):
		for x in range(-700, 701, 200):
			_go(Vector2(x, y), 1.5)
			for c: CarBody in Game.traffic.vehicles_near(x, y, 110.0):
				found.append([Game.traffic.vehicles_near(c.x, c.y, 35.0).size(), Vector2(c.x + 4.0, c.y + 4.0)])
	found.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var out: Array[Vector2] = []
	for f: Array in found:
		if out.all(func(o: Vector2) -> bool: return o.distance_to(f[1]) > 90.0): out.append(f[1])
	return out.slice(0, count)

## One of each kind, side by side.
func _plants(main: Node) -> void:
	var p := Game.player
	var g: Plants = main.world.plants
	g.build([], PackedFloat32Array())
	var blocks := {}
	for k in 9:
		var s := OsmPlants.size(k)
		g._add(blocks, p.x + (k % 5 - 2.0) * 8.0 + 4.0 * floorf(k / 5.0), p.y + 8.0 - 11.0 * floorf(k / 5.0), p.h, s.y, s.x, k)
	g.plant(blocks)
