extends Node
## Takes pictures of the running game: godot --path . res://tests/shot.tscn -- map=test-town
## out=/tmp/a.png time=night weather=rain secs=3 zoom=1 tilt car at=x,y size=1280x720 semantic retro menu=feats feats=crash,job
## doy=170 hour=9.5 heat=3 nohud quiet (no dialogue)

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	Custom.dir = "user://test-missions/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Lang.apply(a.get("lang", "en"))
	Settings.values.event = a.get("event", "xmas" if a.has("xmas") else "none")
	Settings.values.time = a.get("time", "day")
	Settings.values.weather = a.get("weather", "clear")
	for k: String in ["retro", "blood", "dev"]: Settings.values[k] = a.has(k)
	for k: String in Settings.RANGES: if a.has(k): Settings.values[k] = int(a[k])
	if a.has("theme"): Settings.values.theme = a.theme; Look.wear(a.theme)
	if a.has("people"): Settings.values.size = int(a.people)
	if a.has("outline"): Settings.values.outline = true
	Settings.values.scenes = a.get("scenes", Settings.values.scenes); Settings.values.inked = a.get("inked", "off"); Settings.values.films = a.get("films", "dark")
	for q in str(a.get("set", "")).split(",", false):          # set=ink_dark:60,ink_tint:cold
		Settings.values[q.get_slice(":", 0)] = int(q.get_slice(":", 1)) if q.get_slice(":", 1).is_valid_int() else q.get_slice(":", 1)
	if a.has("set"): Settings._see(); Lang.apply(Settings.values.language)
	Settings.values.style = a.get("style", "gritty"); Settings.values.contact = not a.has("nocontact"); Settings.values.mirrors = not a.has("nomirrors")
	for k: String in ["view", "objects"]: if a.has(k): Settings.values[k] = int(a[k])
	if a.has("detail"): Settings.values.detail = a.detail
	if a.has("noglow"): Settings.values.glow = false
	if a.has("nosky"): Settings.values.sky = false
	if a.has("traffic_shadows"): Settings.values.traffic_shadows = true
	if a.has("noshadow"): Settings.values.shadows = false
	if a.has("touch"): Settings.touch = true
	if a.has("size"): get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1)))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	if a.has("feats"): for id in str(a.feats).split(","): Game.feats.note(id, 99)      # achievements for the picture of their page
	if a.has("bench"): Benchmark.last = JSON.parse_string(FileAccess.get_file_as_string(a.bench))       # results for the picture of their page
	if a.has("menu") and not a.has("map"):
		if a.menu == "worlds":   # three that were played
			var l: Array[Dictionary] = []
			for q: Array in [["Late Shift", "Stuttgart", 12, 48210, "night"], ["Winter Job", "Oakland", 4, 3150, "snow"], ["Sunday Driver", "Monaco", 1, 0, "city"]]:
				l.append({ "id": q[0], "name": q[0], "place": q[1], "day": q[2], "money": q[3], "picture": PackedByteArray() })
				main.menu._looks[q[0]] = load("res://assets/loading/%s.webp" % q[4])
			main.menu._worlds = l
		if a.menu == "load": main.menu._scene = load("res://assets/loading/%s.webp" % a.get("scene", "city")); main.menu._where = a.get("where", "Stuttgart"); main.menu.progress("Streets and traffic", 0.7)
		elif a.menu in ["first", "cams", "ctl"]: main.menu.ask_first(); if a.has("pad"): main.menu._device = "GAMEPAD"
		if a.menu in ["cams", "ctl"]: main.menu._go(a.menu); Settings.put("camera", a.get("cam", "above")); main.menu._build()
		if not a.menu in ["1", "first", "cams", "ctl", "load"]: main.menu._go(a.menu)
		if a.has("sel"): for i in int(a.sel): main.menu._step(1)
		main.menu._t = 7.0
		await _save(a.out); return
	var t0 := Time.get_ticks_msec()
	await main.world.load_map(a.file if a.has("file") else MapPackage.find(a.get("map", "test-town")))
	var t1 := Time.get_ticks_msec()
	main.start({ "seed": 7, "sandbox": a.has("sandbox") } if not a.has("home") else { "seed": 7, "head": { "id": "shot", "name": "Shot", "mode": "story", "secs": 0.0 } })      # home: a story, in front of its safe house
	if a.has("home"): var q := Game.places.find("house:home"); Game.player.stand(q.x, q.y, q.h, q.yaw)
	main.menu.visible = false
	var t2 := Time.get_ticks_msec()
	main.set_process(false)
	if a.has("doy"): main.world.doy = int(a.doy); main.world.set_hour(float(a.get("hour", "11")))
	main.zoom = float(a.get("zoom", "1")); main.tilt = a.has("tilt")
	if a.has("pitch"): main.pitch = deg_to_rad(float(a.pitch))
	if a.has("semantic"): main.world.set_semantic(true); main._apply_screen()
	if a.has("at"): Game.player.stand(float(a.at.get_slice(",", 0)), float(a.at.get_slice(",", 1)), 0.0, 1.0); Game.player.h = Game.player.surface(Game.player.x, Game.player.y, 0, 50)
	if a.has("h"):
		Game.player.stand(Game.player.x, Game.player.y, float(a.h), float(a.get("yaw", "1")))
		if a.has("drive"): Game.player.enter(Game.new_car("car", Game.player.x, Game.player.y, float(a.h), float(a.get("yaw", "1")), 0xb3202a, -90))
	# hidden=wall|roof[:n]: where a house (high or not) stands before the camera, or under a roof or bridge; the n-th such place.
	if a.has("hidden"):
		var m := Game.map
		var left := int(str(a.hidden).get_slice(":", 1)) if ":" in a.hidden else 0
		var found := false
		for i in 60000:
			if i == 0: seed(3)
			var q: Vector2 = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (main.world.half - 60.0)
			var h := m.height(q.x, q.y, 0.0)
			if is_nan(h) or h > 3.0 or m.blocked(q.x, q.y, h) or m.wet(q.x, q.y) == 1: continue
			var top := m.height(q.x, q.y, 1e4)
			if a.hidden.begins_with("roof") and (top < h + 3.0 or m.covered(q.x, q.y, h)): continue
			if a.hidden.begins_with("wall") and (top > h + 1.0 or m.height(q.x, q.y - 2.0, 1e4) < h + 9.0): continue
			if left == 0 and a.has("back"): q.y += float(a.back); h = m.height(q.x, q.y, 0.0)          # m away from the wall, to its edge
			left -= 1
			if left >= 0: continue
			Game.player.stand(q.x, q.y, h, -1.2); found = true; print("frame hidden at ", q, " h ", h, " top ", top); break
		if not found: print("frame hidden: nowhere")
	if a.has("wet"): main.world.weather.wet = 1.0; main.world.weather.puddles = 0.2
	if a.has("soak"): main.world.weather.wet = 1.0; main.world.weather.puddles = float(a.soak)      # soak=1: it has rained for long
	if a.has("cover"): main.world.weather.cover = 1.0
	if a.has("turn") or a.has("intro"): await _strip(main, a); return
	if a.has("garage"): await _garage(main, a); return
	if a.has("stills"): await _stills(main, a); return
	if a.has("guide"): await _guide(main, a.guide, float(a.get("yaw", "0")), int(a.get("nth", "0"))); return
	if a.has("drunk"): Game.tipsy.drink(4); Game.tipsy.amount = 1.0
	if a.has("car"): main.use(); main.use()
	if a.has("lineup"):          # cars of many ids, so that every body turns up
		var p0 := Game.player
		for i in 16:
			var c := Game.new_car("car", p0.x - 9.0 + (i % 8) * 2.7, p0.y + 4.0 - (i / 8) * 6.5, p0.h, PI / 2 + (0.0 if i % 3 else PI), [0xb3202a, 0x2f5d8a, 0xd8d4c8, 0x3c5a3a, 0xc88a2a, 0x24262a, 0x7a2f22, 0x9aa3ab][(i * 5) % 8], int(a.lineup) + i * 7)
			Game.parked.add(c); c.v = 1.0 if a.has("manned") else 0.0
	# place=garage | guns | house | race ...: at that door, with a van where one belongs; race also starts.
	# hair=long,b98f55,beard: from the barber
	if a.has("hair"): var w := str(a.hair).split(","); Game.places.hair = { "cut": w[0], "color": ("0x" + w[1]).hex_to_int(), "beard": w[2] if w.size() > 2 else "" }; Game.places.groom()
	if a.has("place"):
		var q := Game.places.nearest(a.place)
		Game.money = 5000
		Game.player.stand(q.x, q.y, q.h, q.yaw)
		if a.place in ["garage", "race"]: Game.player.enter(Game.new_car(a.get("type", "car"), q.x, q.y, q.h, q.yaw, 0x3a6ad0, -90)); Game.player.car.hp = 140.0
		print(q.id, " ", q.word)
		if a.place == "race": Game.race.start(q, 100)
	# heli[=height]: in the first helicopter, at that height above its roof.
	# ask=pad: a shop's questions, with a controller in use. ask=ring: in a ring. ask=keys: without a controller.
	if a.has("ask"):
		main.pad.active = a.ask != "keys"; Game.pad_active = main.pad.active
		Game.places._at = { "x": Game.player.x, "y": Game.player.y }
		Game.places._ask("Bakery", [["Snack", Callable()], ["Meal", Callable()], ["Newspaper", Callable()]] as Array[Array], "Health 62 %")
		Game.story.asking.at = 1
		if a.ask == "ring": Game.story.asking.ring = true
		main.hud._banner.modulate.a = 0.0; main.set_process(false)
	if a.has("heli") or a.has("pad"):
		var q: Dictionary = Game.helis.pads[int(a.get("pad", "0"))]
		Game.player.stand(q.x + 3.0, q.y - 4.0, q.h, 1.0)
		if a.has("heli"):
			for i in Game.parked.size(): if Game.parked.at(i).type == "heli" and absf(Game.parked.at(i).x - q.x) < 1.0: Game.player.enter(Game.parked.at(i)); Game.parked.erase(Game.player.car); break
			Game.player.h += float(a.heli); Game.player.spool = 1.0; Game.player.aloft = float(a.heli) > 1.0
			if Game.player.aloft: Game.player.vx = 14.0; Game.player.vy = 6.0
	# boat=speedboat | rowboat: in the first one; drive=1: with the throttle down.
	if a.has("boat"):
		for i in Game.parked.size():
			var c := Game.parked.at(i)
			if c.type == a.boat: Game.player.enter(c); Game.parked.erase(c); break
	# swim=foot | car: into the first water there is.
	if a.has("swim"):
		var q: Vector3 = Game.boats._shore[int(a.get("spot", "0"))]
		Game.player.stand(q.x - cos(q.z), q.y - sin(q.z), 0.0, q.z)
		if a.swim == "car": Game.player.enter(Game.new_car("car", q.x - cos(q.z) * 9.0, q.y - sin(q.z) * 9.0, 0.0, q.z, 0xb3202a, -90)); Game.player.vx = cos(q.z) * 14.0; Game.player.vy = sin(q.z) * 14.0; Game.player.yaw = q.z
	# scene=taxi | medic | police | fire: at that work; block: a roadblock ahead; ramp: over one;
	# package, skull: next to one; rob, turf: see there.
	if a.has("sandbox"):         # what happens to the dummies: sandbox=shove|car|blast|drop|grab after=<s> speed=<of it> bones
		var w := Game.sandbox
		w.tool = a.sandbox; w.v.bones = a.has("bones"); w.v.again = 0
		if a.has("speed"): w.v[a.sandbox] = float(a.speed)
		main.hud.dialog.clear()
		if a.sandbox == "shove": for i in w.dummies.size(): w.shove(w.dummies[i], Vector2.from_angle(i * 2.4), w.v.shove)
		Game.classic.aim = Vector2(-22.0, 9.5)
		for i in int(float(a.get("after", "0.5")) * 60.0):
			if a.sandbox == "grab" or i == 0 and a.sandbox != "shove": w.fire()
			main.advance(1.0 / 60.0, Intent.new()); Game.classic.aim = Vector2(-22.0, 9.5)
	var stage: String = a.get("scene", "")
	var p := Game.player
	if stage in ["taxi", "medic", "police", "fire"]:
		for i in Game.parked.size():
			var c := Game.parked.at(i)
			if Duty.of(c) == stage: Game.parked.erase(c); p.enter(c); break
		Game.duty.toggle()
		var g := Game.duty.goal
		if g: p.x = g.x - cos(g.yaw) * 5.0; p.y = g.y - sin(g.yaw) * 5.0; p.h = g.h; p.yaw = g.yaw; p.car.place(p.x, p.y, p.h, p.yaw)
		if stage == "fire": Game.classic.aim = Vector2(Game.duty.fires[0].x, Game.duty.fires[0].y)
	if a.has("noland"): main.world.outskirts.clear()      # the world ends at the edge of the map
	if a.has("air"): main.world.air_fixed = float(a.air)      # air=-5: degrees C
	if a.has("dress"): Era.now = Era.new(); Era.now.data = { "people": Era.of(a.dress).data.people }      # dress=nocturne: the clothes of an era, in a city and light of today
	if stage == "people":        # a row of them: ids=1,2,3 pose=walk|run|stand|sit|aim.. strip (one person, eight phases) face=degrees
		var ids := str(a.get("ids", "1,2,3,4,5,6,7,8")).split(",")
		for i in (8 if a.has("strip") else ids.size()):
			var o := PedBody.new()
			o.id = int(ids[0 if a.has("strip") else i]); o.size = Game.size; o.shirt = o.id & 7; o.gait = i * TAU / 8 if a.has("strip") else o.id * 1.7
			if o.id < -6000: o.shirt_hex = [0x22345e, 0xe0561f, 0x2a2c33][(-o.id) % 3]
			elif o.id < 0: o.shirt_hex = 0xff7a1a
			var pose := str(a.get("pose", "stand"))
			o.state = 0 if pose in ["walk", "run"] else {"sit": 3, "kneel": 7}.get(pose, 1); o.pace = 1.0 if pose == "run" else 0.0
			o.aim = int(a.get("aim", "0")); o.air = pose == "air"; o.course = deg_to_rad(float(a.get("course", "0")))
			o.motion = int(a.get("motion", "0"))
			if a.has("move"): o.move = int(a.move); o.strike = float(a.get("strike", "0.5"))
			if pose == "leap": o.air = true; o.pace = 1.0; o.vault = clampf(i / 7.0, 0.01, 1.0) * float(a.get("lead", "1"))
			o.place(p.x + float(a.get("gap", "0.8")) * (i - 3.5), p.y + 3.0, p.h, -PI / 2 + deg_to_rad(float(a.get("face", "0"))))
			var u := Classic.Unit.new(); u.officer = o; u.hp = 2; Game.classic.others.append(u); _row.append(o)
	if stage == "motions":       # walking and running by formula and after the clips, and the leap: a row of eight phases each. id=<whose> gap= face=
		for n in 5: for i in 8:
			var o := PedBody.new()
			o.id = int(a.get("id", "8")); o.size = Game.size; o.shirt = o.id & 7; o.motion = [1, 2, 1, 2, 2][n]; o.state = 0; o.gait = PI / 2 + i * TAU / 8
			o.pace = 0.0 if n < 2 else 1.0
			if n == 4: o.air = true; o.vault = clampf(i / 7.0, 0.01, 1.0) * float(a.get("lead", "1"))
			o.place(p.x + 1.45 * (i - 3.5), p.y + 3.0, p.h + 12.0 + 2.15 * (4 - n), deg_to_rad(float(a.get("face", "0")))); _row.append(o)
	if stage == "duty":          # the services in a row, as in country=xx
		main.view.set_country(a.get("country", "de"))
		for i in 3:
			var c := Game.new_car(["car", "van", "truck"][i], p.x + 5.5 * i, p.y + 7.0, p.h, PI / 2 + (PI if a.has("back") else 0.0) + (0.9 if a.has("turn") else 0.0), 0xb01c14, -90 - i)
			c.police = i == 0; c.ambulance = i == 1; c.service = 2 if i == 2 else 0; c.siren = a.has("siren"); Game.parked.add(c)
			var o := PedBody.new()
			o.id = -6500 - i; o.size = Game.size; o.shirt_hex = [0x22345e, 0xe0561f, 0x2a2c33][i]; o.state = 1
			o.place(p.x + 5.5 * i + 1.9, p.y + 2.5, p.h, -PI / 2 + (PI if a.has("back") else 0.0) + i * 0.3)
			var u := Classic.Unit.new(); u.officer = o; u.hp = 2; Game.classic.others.append(u)
	if stage == "block":
		for q in Game.jobs.lanes():
			p.enter(Game.new_car("car", q.x, q.y, q.h, q.yaw, 0xb3202a, -90)); Game.classic.heat = 4.0
			if Game.blocks.set_up(60.0): var b: Vector3 = Game.blocks.list[0].at; var u := Vector2.from_angle(Game.blocks.list[0].yaw); p.x = b.x - u.x * 14.0; p.y = b.y - u.y * 14.0; p.h = b.z; p.yaw = u.angle(); p.car.place(p.x, p.y, p.h, p.yaw); break
	if stage == "ramp":
		var q := Game.stunts.ramps[int(a.get("n", "0"))]
		var u := Vector2.from_angle(q.yaw)
		p.enter(Game.new_car("car", q.x - u.x * 12.0, q.y - u.y * 12.0, q.h, q.yaw, 0xb3202a, -90)); p.vx = u.x * 19.0; p.vy = u.y * 19.0
	if stage == "stop":
		var b := Game.beat
		b.sworn = true; b.merit = 8; b.start(); b.next("stop"); b._tale = 8
		var o := b.one.car
		b.one.halt = true; b.phase = "window"
		var c := Game.new_car("car", o.x - cos(o.yaw) * 8.0, o.y - sin(o.yaw) * 8.0, o.h, o.yaw, 0xeef0f2, -91)
		c.police = true; c.siren = true; c.hp = 340.0; Game.parked.add(c)
		p.stand(o.x - sin(o.yaw) * 1.8, o.y + cos(o.yaw) * 1.8, o.h, o.yaw - PI / 2)
	if stage == "chase" or stage == "thief":
		var b := Game.beat
		b.sworn = true; b.merit = 8; b.start(); hud_quiet(main)
		if stage == "thief": b._suspect(p.x + 5.0, p.y + 4.0, p.h); b.kind = "thief"; b.phase = "run"
		else: b.next("stop"); b._tale = 8; var o := b.one.car; p.stand(o.x - 7.0, o.y - 5.0, o.h, 0.0)
	if stage == "rob":
		var q := Game.places.nearest(a.get("shop", "food"))
		p.stand(q.x + cos(q.yaw) * 2.5, q.y + sin(q.yaw) * 2.5, q.h, q.yaw + PI); Game.holdup.luck = 0.0; Game.holdup.start(q)
	if stage == "turf":
		Game.story.rep[Game.turf.at(Vector2(p.x, p.y))] = int(a.get("rep", "0")); Game.turf.gather(5.0, 60.0)
		var o: PedBody = Game.turf._group[0].officer
		p.stand(o.x + 3.6, o.y - 2.0, o.h, 2.5)
	if stage == "call":
		var o: PedBody = Game.traffic.peds_near(p.x, p.y, 60.0)[0]
		p.stand(o.x + 9.0, o.y - 2.0, o.h, 2.5); Game.witness.start(o, a.get("role", "call"), "knockdown", 0.6, Vector2(p.x, p.y))
	if stage == "lever":
		for c: CarBody in Game.traffic.rail_near(0, 0, 900.0):
			if c.type != "tram" or c.h < -1.0 or c.h > 1.5: continue
			p.stand(c.x, c.y, c.h, 0.0)
			Game.ride.board(Game.traffic.train_of(c.x, c.y, c.h, 1.0), true, true)
			break
	if stage == "paper":
		for q: Array in [["people", 7], ["wrecks", 3], ["robber", 1], ["flash", 2], ["tram", 1]]: Game.news.note(q[0], q[1])
	if stage == "climb":
		Settings.values.dev = true; Settings.values.climb_all = true
		for q: Dictionary in Game.jobs._walks:
			if p.climbs > 0.0 or Vector2(q.x - p.x, q.y - p.y).length() > 260.0: continue
			for a_ in 8:
				var d := Vector2.from_angle(a_ * TAU / 8.0)
				for s in 30:
					var at := Vector2(q.x, q.y) + d * s * 0.4
					if Game.map.blocked(at.x, at.y, q.h): break
					p.stand(at.x, at.y, q.h, d.angle())
					if p._wall():
						if p.climbs > q.h + 7.0: break
						p.climbs = 0.0
				if p.climbs > 0.0: break
		print("climb ", p.climbs, " from ", p.h)
	if stage == "cars":          # with drivers: wipers in the rain, an elbow out of the window in summer (air=26)
		for i in 5:
			var c := Game.new_car("car" if i < 4 else "van", 8.0 + (i - 2) * 2.7, -9.0, p.h, -PI / 2 - float(a.get("yaw", "0")), [0xb3202a, 0x2a4fb0, 0xd8d4c8, 0x2f6b4a, 0xc8c8c8][i], -9200 - i)
			var id := 100 + i * 50
			while (((id + 5) * 2654435761) & 0xffffffff) >> 11 & 3: id += 1
			c.id = id; c.rider = 1; Game.parked.add(c)
	if stage == "hurt":          # badly beaten, from the left, and one blow returned
		Game.classic.health = 7.0; Game.impact.low = 0.77; Settings.values.impact = true
		Game.impact._arcs = [{ "from": Vector2(p.x - 5.0, p.y + 1.0), "t": -99.0, "n": 14.0 }] as Array[Dictionary]
		Game.impact._marks = [{ "at": Vector3(p.x + 1.6, p.y + 0.6, p.h + 1.2), "t": 0.02, "down": false }, { "at": Vector3(p.x + 3.6, p.y - 1.6, p.h + 1.2), "t": 0.02, "down": true }] as Array[Dictionary]
		Game.impact.set_process(false); Game.impact.queue_redraw()
	if stage in ["santa", "sleigh", "gifts"]:
		main.world.set_xmas(true); Game.magic.has = true; Game.weapons.give("gift", 1); Game.weapons.current = "gift"
		if stage == "santa":
			p.stand(p.x + float(a.get("dx", 0)), p.y + float(a.get("dy", 0)), p.h, p.yaw)
			for i in 3:
				var q := PedBody.new()
				q.id = 0; q.size = Game.size
				while not q.is_santa() or q.id % 3 != i: q.id += 1
				q.state = 1; q.place(p.x + [1.2, -1.3, 2.0][i], p.y + [0.7, 0.5, -0.5][i], p.h, -PI / 2 + 0.5 - i * 0.5)
				Game.classic.downed.append({ "ped": q, "t": 0.0, "power": 1.0, "pool": true, "fire": 0.0, "player": false })
		else:
			Game.magic.call_sleigh()
			var c := Game.magic.sleigh
			if p.car != c: Game.parked.erase(c); p.enter(c)
			p.h += float(a.get("up", 14)); p.aloft = true; p.spool = 1.0
			if stage == "gifts":       # on the way to the next chimney
				Game.gifts.start()
				while not Game.gifts.goal.roof: Game.gifts._next(Vector2(p.x, p.y))
				p.x = Game.gifts.goal.x - 14.0; p.y = Game.gifts.goal.y - 6.0; p.h = Game.gifts.goal.h + 9.0
	# scene=gifts: the Christmas round, over a roof.
	# scene=wash: in the first car wash; hide: at a shed.
	if stage == "wash":
		var q: Dictionary = Game.places.nearest("wash")
		var c := Game.new_car("car", q.x, q.y, q.h, q.yaw, 0x2a4fb0, -9000)
		p.enter(c); Game.classic.heat = 1.5; Game.classic.seen = 50.0
		Game.town.bath = { "q": q, "car": c, "t": 0.0 }
	if stage == "below":
		Game.below.dive()
		var q: Dictionary = Game.below._last
		if a.has("on"): p.stand(q.bx + cos(q.yaw) * float(a.on), q.by + sin(q.yaw) * float(a.on), Below.DEPTH, q.yaw)
		if a.has("train"):
			Game.below._next = 0.0; Game.below._send(); Game.below._s = float(a.train)
			if a.has("ride"): var w := Game.below._along(float(a.train) + 13.0 * float(a.get("secs", 1))); var v := Game.below._along(float(a.train) + 13.0 * float(a.get("secs", 1)) + 2.0); var o := (v - w).orthogonal() * 1.0; p.stand(w.x + o.x, w.y + o.y, Below.DEPTH, 0.0)
	if stage == "metro":
		# scene=metro i=station: on its platform; up: on the level above; train: one stands there.
		var m := Game.below.metro
		Game.below._build()
		var st: Dictionary = m.stations[int(a.get("i", 0))]
		var r: Rooms.Room = st.room if a.has("up") else st.platforms[0].room
		var q := r.point(float(a.get("l", 0)) * r.long / 2.0, float(a.get("w", 0.3)) * r.wide / 2.0)
		p.stand(q.x, q.y, r.z, r.yaw)
		# esc=0.4: that far down the first escalator, on the lane that goes up.
		if a.has("esc"):
			var e: Array = m.escalators[0]
			var c: Vector3 = (e[0] as Vector3).lerp(e[1], float(a.esc))
			var side := Vector2(e[1].x - e[0].x, e[1].y - e[0].y).normalized().orthogonal() * -0.6
			p.stand(c.x + side.x, c.y + side.y, c.z, 0.0)
		if a.has("train"):
			Game.below._start(); Game.below._s = Game.below._stops[0] - 0.02 if Game.below._stops else 0.0; Game.below._v = 0.1
		var most := 0
		for o in m.stations: print("frame station ", o.name, " z ", o.z, " platforms ", o.platforms.size(), " doors ", o.get("doors", 0)); most += 1
		print("frame doors ", Game.below.doors.size(), " by stairs ", Game.below.doors.filter(func(d: Dictionary) -> bool: return d.well and not d.get("cut", false)).size(), " lamps ", m.plan.lamps.size() / 4)
	if stage == "walk":          # down every stairwell on foot, as far as the platform's level, and up again
		var u := Game.below
		var good := 0
		var all := u.doors.filter(func(d: Dictionary) -> bool: return d.well != null)
		for d: Dictionary in all:
			var v := Vector2.from_angle(d.yaw)
			var stages := ""
			p.stand(d.x - v.x * 1.2, d.y - v.y * 1.2, Game.map.height(d.x - v.x * 1.2, d.y - v.y * 1.2, d.h + 1.0), d.yaw)
			var k := Intent.new(); k.move = v
			for n in 330:
				p.update(0.02, k, []); u.update(0.02)
				if u.on() and not d.get("cut", false) and absf(p.h - d.bh) < 0.05: break
				if u.on() and d.get("cut", false): break
			var down := u.on()
			var low := p.h
			if not down:
				var line := ""
				for l: float in [-1.2, -0.8, -0.4, -0.1, 0.2, 0.6, 1.0, 2.0, 3.0, 4.0, 5.0]:
					var c := Vector2(d.x, d.y) + v * l
					var g := Game.map.height(c.x, c.y, d.h - maxf(0.0, l) * 0.57 + 0.3)
					line += " %.1f:%.2f%s%s" % [l, g, "B" if Game.map.blocked(c.x, c.y, g, 1.9, 0.8, 0.25) else "", "b" if Game.map.blocked(c.x, c.y, g, 1.9, 0.8, 0.02) else ""]
				print("frame stairs at", line, " stuck ", (Vector2(p.x, p.y) - Vector2(d.x, d.y)).rotated(-float(d.yaw)))
			if d.get("cut", false): good += 1 if down else 0; stages = "cut"
			else:
				k.move = -v
				for n in 420:
					p.update(0.02, k, []); u.update(0.02)
				var up := not u.on() and absf(p.h - d.h) < 0.6
				good += 1 if down and up else 0
				stages = "%s %s" % [down, up]
			if not stages in ["true true", "cut"] or not down: print("frame stairs ", d.name, " ", [roundi(d.x), roundi(d.y)], " ", stages, " low ", low, " h ", p.h, " want ", d.bh)
		print("frame stairs that work: ", good, " of ", all.size())
	if stage == "work":          # kind=contract | raid ...: a made-up mission, the player beside what it is about; what=crates
		var m := Game.endless.make(a.get("kind", "contract"))
		if a.has("what"): m.steps[0].what = a.what
		if a.has("guards"): m.steps[0].guards = int(a.guards)
		m.steps[0].near = [10, 200]
		print("frame work ", Game.story.start(m, true), " ", m.title)
		var s: Dictionary = Game.jobs.job.steps[0]
		p.stand(s.x + 2.5, s.y + 1.5, s.h, 3.6)
		if Game.indoors.goal: Game.indoors.enter(Game.places.list.filter(func(q: Dictionary) -> bool: return q.id == Game.indoors.goal.id)[0]); var q := Game.indoors.house.spot(Game.indoors._folk.back().room if Game.marks.man else 0) if a.has("mid") else Vector2(p.x, p.y); if Game.marks.wares: q = Vector2(Game.marks.wares[0].x, Game.marks.wares[0].y) + Vector2(0.0, 1.5) * Game.size; p.stand(q.x, q.y, House.DEPTH, 0.0)
	if stage == "survey":        # the scanner's view at the first lights; person: on whoever is nearest
		for id: String in Scanner.FROM.values() + ["true_north"]: Game.story.done[id] = true
		if not a.has("at"): var o := Game.scanner._junctions; p.stand(o[0] - 12.0, o[1] - 7.0, Game.map.height(o[0] - 12.0, o[1] - 7.0, 1e4), 0.6)
		for i in 40: main.advance(0.05, Intent.new())
		Game.scanner.press()
		for i in 12: main.advance(0.05, Intent.new())
	if stage == "meet":          # mission=legend n=0 line=2: a talk of the story, this many lines in
		var m: Dictionary = Story.data.missions.filter(func(q: Dictionary) -> bool: return q.id == a.get("mission", "legend"))[0].duplicate(true)
		m.steps = m.steps.filter(func(q: Dictionary) -> bool: return q.type == "meet")
		print("frame meet ", Game.story.start(m, true))
		var s: Dictionary = Game.jobs.job.steps[0]
		p.stand(s.x + 1.5, s.y, s.h, PI); Game.classic.heat = 0.0
		for i in 12: main.advance(0.05, Intent.new())
		for i in int(a.get("line", "1")): main.film.tick(main.film._shots[main.film._i].secs)
		for i in 20: main.film.tick(0.05); main.advance(0.05, Intent.new()); main.film.frame(0.05)
	if stage == "inside":        # house=cafe salt=3
		var want: String = a.get("house", "cafe")
		var u := Vector2.from_angle(float(a.get("yaw", "0.6")))
		var fake := { "id": "x%s" % a.get("salt", "1"), "kind": "firm", "word": "", "x": p.x, "y": p.y, "h": p.h, "yaw": u.angle(), "price": 0, "name": "" }
		for key: String in Indoors.HOUSES: if Indoors.HOUSES[key] == want: fake.kind = key
		for key: String in Indoors.WORDS: if Indoors.WORDS[key] == want: fake.word = key; fake.kind = "food" if want == "market" else "firm"
		if a.has("guards"): Game.indoors.goal = { "id": fake.id, "guards": int(a.guards), "faction": "nightshift", "guns": ["pistol"] }
		var tb := Time.get_ticks_msec()
		print("frame inside ", Game.indoors.enter(fake), " ", Time.get_ticks_msec() - tb, " ms, rooms ", Game.indoors.house.rooms.size(), " doors ", Game.indoors.house.links.size(), " props ", Game.indoors.house.plan.props.keys())
		if a.has("broken"): for w: Marks.Ware in Game.marks.cases.slice(0, 3): Game.marks.strike(w, 99.0)
		if a.has("mid"): var q := Game.indoors.house.spot(int(a.mid)); p.stand(q.x, q.y, House.DEPTH, 0.0)
		if a.has("serve"): p.stand(Game.indoors._desk.serve.x, Game.indoors._desk.serve.y, House.DEPTH, Game.indoors._desk.yaw + PI)      # at the counter
	if stage == "mall":          # spot=u,v,floor[,gate] in the hall; rob: the shutters are down. Without spot: in front of it
		Game.world.hour = float(a.get("hour", "12"))
		var q := Game.places.nearest("mall")
		if a.has("gate"): q = Malls.doors(q)[int(a.gate)]
		if a.has("spot"):
			Game.indoors.enter(q)
			var e := str(a.spot).split_floats(",")
			var at := Game.indoors.mall.point(e[0], e[1])
			p.stand(at.x, at.y, Game.indoors.mall.z_of(int(e[2])), Game.indoors.mall.inward)
			if a.has("rob"): Game.indoors.alarm()
			for i in int(a.get("for", "60")): Game.indoors.update(0.05); Game.classic.update(0.05)
		else:
			var o := Vector2.from_angle(q.yaw) * float(a.get("off", "3"))
			p.stand(q.x + o.x, q.y + o.y, q.h, q.yaw + PI)
	if stage == "houses":        # can every room be reached
		Rooms.open()
		for name: String in Rooms.data.houses:
			var bad := 0; var none := 0; var most := 0; var empty := {}
			for salt in 25:
				var tb := Time.get_ticks_msec()
				var h := House.make(name, Vector2(p.x, p.y), salt * 0.7, salt)
				most = maxi(most, Time.get_ticks_msec() - tb)
				for i in h.rooms.size(): if h.spot(i) == Vector2.INF: bad += 1; empty[h.rooms[i].kind] = 1
				if h.desk().is_empty(): none += 1
			print("frame house ", name, " rooms out of reach ", bad, " ", empty.keys(), " without a desk ", none, " of 25, ms ", most)
	if stage == "door":
		var q: Dictionary = Game.below.doors[int(a.get("i", 0))]
		p.stand(q.x + cos(q.yaw + 2.6) * 3.0, q.y + sin(q.yaw + 2.6) * 3.0, q.h, q.yaw)
	if stage == "tow":
		var l := Game.map.lane(Game.map.near_lane(p.x, p.y, 90.0, true))
		var u := Vector2.from_angle(l.yaw)
		var v := Game.new_car("car", l.x, l.y, l.h, l.yaw, 0x8c1c1c, -79)
		var t := Game.new_car(str(a.get("kind", "caravan")), l.x - u.x * 5.9, l.y - u.y * 5.9, l.h, l.yaw, 0xe9e6da, -80)
		Game.parked.add(t); p.enter(v); v.used = true; Game.trailers.couple(t)
	if stage in ["festival", "market", "demo", "works"]:
		for i in 6: if Game.events.start(stage, 30.0, 400.0): break
		var q := Game.events._spot(14.0, 0.0, 0.3)
		if q: p.stand(q.x, q.y, q.h, q.yaw)
		print("event at ", Game.events.at, " ", Game.events.street, " ", Game.events.props.size())
	if stage in ["dog", "birds", "fox"]:
		if stage == "fox": Game.world.set_hour(23.5)
		for i in 400:
			var z := Game.animals
			z._look = 0.0
			z.update(0.02)
			if Game.traffic: Game.traffic.step(0.02)
			if stage == "dog" and z.dogs: var q := z.dogs[0]; p.stand(q.x + 1.6, q.y + 1.0, q.h, 0.0); break
			Game.classic.fired = 9.0
			if stage == "birds" and z.flocks: p.stand(z.flocks[0].at.x + 4.3, z.flocks[0].at.y, z.flocks[0].h, PI); break
			if stage == "fox" and z.foxes: p.stand(z.foxes[0].x + 13.0, z.foxes[0].y, z.foxes[0].h, 0.0); break
	if stage in ["dog", "birds"]:
		var st := {}
		for q: PedBody in Game.traffic.peds_near(p.x, p.y, 200.0): st[q.state] = st.get(q.state, 0) + 1
		print("frame: walkers ", st, " dogs ", Game.animals.dogs.size(), " flocks ", Game.animals.flocks.size(), " at ", Game.animals.flocks.map(func(f: Animals.Flock) -> Array: return [f.at - Vector2(p.x, p.y), f.h - p.h, f.up, f.birds.size()]), " drawn ", Game.animals._draw.pigeon.visible_instance_count)
	if stage in ["radar", "eye"]:
		var e: Cameras.Eye = Game.cameras.eyes.filter(func(o: Cameras.Eye) -> bool: return o.radar == (stage == "radar"))[int(a.get("n", "0"))]
		if stage == "eye": p.stand(e.x + 2.0, e.y - 2.0, e.h, 2.5)
		else:
			var l := Game.jobs.near_lane(e.x, e.y, 12.0)
			var u := Vector2.from_angle(l.yaw)
			p.enter(Game.new_car("car", l.x - u.x * 6.0, l.y - u.y * 6.0, l.h, l.yaw, 0xb3202a, -90)); p.vx = u.x * 24.0; p.vy = u.y * 24.0
		var kinds := {}
		for q in Game.places.list: kinds[q.kind] = kinds.get(q.kind, 0) + 1
		var ta := Time.get_ticks_usec(); Game.cameras.setup(); var tb := Time.get_ticks_usec(); Game.places.setup(); var tc := Time.get_ticks_usec(); Atlas.new()
		print("frame: ms cameras ", (tb - ta) / 1000, " places ", (tc - tb) / 1000, " atlas ", (Time.get_ticks_usec() - tc) / 1000)
		print("frame: eyes ", Game.cameras.eyes.size(), " radars ", Game.cameras._radars(), " ", kinds, " timed ", Game.places.list.filter(func(q: Dictionary) -> bool: return q.has("hours")).size(), " open ", Game.places.list.filter(func(q: Dictionary) -> bool: return q.has("hours") and Game.places.is_open(q)).size(), " ", Game.places.nearest("station"), Game.places.nearest("clinic"))
	if stage in ["package", "skull"]:
		var q: Vector3 = (Game.finds.packages if stage == "package" else Game.finds.skulls)[int(a.get("n", "0"))]
		p.stand(q.x + 1.6, q.y, q.z, PI)
	if stage == "busy":          # in a car in the busiest street
		var all: PackedVector2Array = []
		var dots: Variant = Game.traffic.dots(p.x, p.y, 600.0, false)
		for d: Variant in dots: all.append(Vector2(d.x, d.y))
		var best := Vector2(p.x, p.y)
		var many := 0
		for q in all:
			var n2 := 0
			for r in all: n2 += 1 if r.distance_squared_to(q) < 1600.0 else 0
			if n2 > many: many = n2; best = q
		var l := Game.jobs.near_lane(best.x, best.y, 12.0)
		print("frame busy ", many, " of ", all.size(), " ", best)
		p.enter(Game.new_car("car", l.x + sin(l.yaw) * 3.4, l.y - cos(l.yaw) * 3.4, l.h, l.yaw, 0xb3202a, -90))
	var keys := Intent.new()
	keys.up = a.has("drive"); keys.left = a.get("drive", "") == "left"
	# sign=4: in front of the first sign of that style (ShopSigns: 4 down the front, 5 canopy, 6 roof); nth=2 the third.
	if a.has("sign"):
		var some: Array = main.world.shops.list.filter(func(q: Dictionary) -> bool: return q.style == int(a.sign) and q.ny < -0.6)
		print("signs ", some.size(), " of ", main.world.shops.list.size())
		var q: Dictionary = some[int(a.get("nth", "0"))]
		var off := float(a.get("off", "9"))
		Game.player.stand(q.x + q.nx * off, q.y + q.ny * off, q.h, 1.0); Game.player.h = Game.player.surface(Game.player.x, Game.player.y, q.h, 3)
		print(q.text, " ", q.x, ",", q.y)
	# patrol: a police car with its siren on, next to the player.
	if a.has("patrol"):
		Game.classic.police_car(Game.player.x + 5.0, Game.player.y + 4.0, Game.player.h, float(a.patrol)).post = true
	# skid=speed: on the brakes and hard left at that speed, for as long as secs says.
	if a.has("skid"):
		p_skid(float(a.skid), float(a.get("yaw", "0"))); keys.down = true; keys.left = true
	if a.has("heat"): Game.classic.heat = float(a.heat)
	var step := 0.0
	var n := int(float(a.get("secs", "3")) * 30)
	for i in n:
		var b := Time.get_ticks_usec()
		if stage == "fire": Game.duty.hose()
		main.advance(1.0 / 30.0, keys)
		step += (Time.get_ticks_usec() - b) / 1000.0
	# wait=metres: until a train comes along that near.
	if a.has("wait"):
		for i in 5400:
			var some: Array = Game.traffic.rail_near(Game.player.x, Game.player.y, float(a.wait))
			if some.any(func(c: CarBody) -> bool: return c.type != "tram" and c.v > 2.0): print("frame train after ", i / 30, " s, v ", some[0].v, " shut ", Game.traffic.crossings_shut(), Game.crossings._gates.map(func(g: Dictionary) -> Array: return [g.nodes, g.shut, g.a, g.broken])); break
			main.advance(1.0 / 30.0, keys)
	# The tiles come in their own time, not in that of the game.
	var due := Time.get_ticks_msec() + 9000
	while not Game.below.on() and Time.get_ticks_msec() < due:
		var w: World = main.world
		var here := Vector2(w.focus.x, -w.focus.z)
		if not range(w._boxes.size()).any(func(i: int) -> bool: return not w._nodes.has(i) and w._far_to(i, here) < 130.0): break
		w._stream(0.3); await get_tree().process_frame
	main.cam_h = (52.0 if main.flying() else 46.0 if Game.player.mode == 1 else 32.0) * main.zoom * (1.3 if Game.helis.hunter and Game.helis.hunter.saw else 1.0)
	if a.has("roofs"):
		for i in 80: main.world.fronts._later = 0.0; main.world.fronts._aerials(main.world.map, main.world._nodes, func(k: int) -> float: return main.world._far_to(k, Vector2(main.world.focus.x, -main.world.focus.z)))
		print("frame aerials (homes, dishes, cells, towers) ", main.world.map.aerial_count(), " masts ", Array(main.world.map.masts()).slice(0, 14), " triangles ", main.world.fronts._roofs.values().map(func(o: Variant) -> int: return o.mesh.surface_get_array_index_len(0) / 3 if o else 0))
	if Settings.values.event != "none" and not Game.below.on():
		for i in 160: main.world.festive.step(0.05, main.world)
		var trees: Array = main.world.objects.get("trees", [])
		print("frame conifers ", range(5, trees.size(), 7).filter(func(k: int) -> bool: return trees[k]).slice(0, 8).map(func(k: int) -> Vector3: return Vector3(trees[k - 5], trees[k - 4], trees[k - 2])))
		var f: Festive = main.world.festive
		if a.has("spans"):
			for l: Array in f._shops.values(): for it: Dictionary in l: f._out = {}; f._garland(it, main.world)
			for l: Array in f._ways.values(): for q: Vector4 in l: f._out = {}; f._alley(q, main.world)
			var most := {}
			for q: Array in f._spans.values(): if q: var c := Vector2i(((q[0] + q[1]) * 0.5 / 60.0).floor()); most[c] = most.get(c, 0) + 1
			var top := most.keys(); top.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return most[x] > most[y])
			print("frame spans of ", f._spans.size(), ": ", f._spans.values().filter(func(q: Array) -> bool: return not q.is_empty()).size(), " ", top.slice(0, 5).map(func(c: Vector2i) -> String: return "%s %d" % [(Vector2(c) + Vector2(0.5, 0.5)) * 60.0, most[c]]))
		print("frame festive ", f._pools.keys().map(func(k: String) -> String: return "%s %d" % [k, f.count(k)]), " squares ", f._squares, " spans ", f._spans.values().filter(func(q: Array) -> bool: return not q.is_empty()).slice(0, 12), " walks ", f._ways.size())
	main.advance(0.001, Intent.new())
	print("frame tiles ", main.world._nodes.size(), " of ", main.world._boxes.size(), " loading ", main.world._loads.size(), " visible ", main.world._tiles.visible, " focus ", main.world.focus, " dark ", Game.below._dark.color.a, " p ", Vector3(p.x, p.y, p.h), " on ", Game.indoors.on(), " kids ", Game.indoors._root.get_child_count(), " under ", main.world.under, " below ", main.world.below, " sun ", main.world.sun.visible, " night ", main.world.night, " cam ", get_viewport().get_camera_3d().global_position)
	print("load %d ms, start %d ms, frame script %.2f ms, vehicles %d people %d" % [t1 - t0, t2 - t1, step / maxf(1, n), Game.traffic.vehicle_count() if Game.traffic else 0, Game.traffic.ped_count() if Game.traffic else 0])
	var wheels := {}
	for i in Game.parked.size(): if Game.parked.at(i).is_two_wheeled(): wheels[Game.parked.at(i).type] = wheels.get(Game.parked.at(i).type, 0) + 1
	print("parked ", wheels, ", ridden ", Game.traffic.peds_near(0, 0, 1e4).filter(func(q: PedBody) -> bool: return q.ride == 3).size() if Game.traffic else 0)
	if a.has("view"):            # view=x,y,up,x,y,up: the camera, from there to there
		var e := str(a.view).split_floats(",")
		main.camera.fov = 60.0; main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE; main.camera.near = 0.05
		main.camera.look_at_from_position(World.to_godot(e[0], e[1], e[2]), World.to_godot(e[3], e[4], e[5]))
	if a.has("eye"):             # eye=ahead,side,up,look up,angle of view: the camera, from the player
		var e := str(a.eye).split_floats(",")
		if a.get("scene", "") != "motions": for o in _row: o.state = 0 if a.get("pose", "") in ["walk", "run"] else 3 if a.get("pose", "") == "sit" else 7 if a.get("pose", "") == "kneel" else o.state; o.burnt = float(a.get("burnt", "0")); o.ride = int(a.get("ride", "0")); o.aim = int(a.get("aim", "0")); o.move = int(a.get("move", "0")); o.strike = o.gait / TAU + 0.06 if o.move else 0.0; o.pace = 1.0 if a.get("pose", "") == "run" else 0.0; o.air = a.get("pose", "") == "air"
		main.view.set_eye(World.to_godot(p.x + e[1], p.y + 3.0 - e[0], p.h + e[2]), main.world.air())
		main.view.view.set_look(Game.world.night, Game.world.clock + 5.0, false)
		if Game.indoors.on(): for u: Classic.Unit in Game.classic.others: _row.append(u.officer)
		p.x -= 400.0; main.view.view.update(Game.traffic, 1.0, null, [], _row); p.x += 400.0; main.view.hide_empty()
		main.camera.fov = e[4]; main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE; main.camera.near = 0.05
		main.camera.look_at_from_position(World.to_godot(p.x + e[1], p.y + 3.0 - e[0], p.h + e[2]), World.to_godot(p.x + e[1] + float(a.get("aside", "0")), p.y + 3.0, p.h + e[3]))
	if a.has("heat"): Game.classic.heat = float(a.heat)
	if a.has("cam"):             # cam=x,y,h,x,y,h[,angle]: from there to there
		var c := str(a.cam).split_floats(",")
		main.camera.fov = c[6] if c.size() > 6 else 50.0; main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE; main.camera.near = 0.3; main.camera.far = 3000.0
		main.camera.look_at_from_position(World.to_godot(c[0], c[1], c[2]), World.to_godot(c[3], c[4], c[5]))
		if stage == "people": main.set_process(false); main._draw_agents()      # as near as it looks
	if a.has("clean"): get_tree().set_group("tags", "visible", false); Game.fx.booth.halo.visible = false
	if a.has("logo"): _logo(float(a.logo))          # the banner of the README: logo=height of the letters
	if a.has("raw"): main.screen.visible = false; var b: Transform3D = main.camera.global_transform; print("frame camera ", [b.basis.x, b.basis.y, b.basis.z, b.origin, main.camera.fov, main.world.night, Game.player.h])
	if a.has("bills"):           # wanted posters on the walls round about, and the camera in front of one
		Game.classic.heat = float(a.get("heat", 4))
		for i in 200: Game.posters._wait = 0.0; Game.posters.update(0.0)
		print("bills: ", Game.posters.count())
		if a.has("near") and Game.posters.count():
			var o: MeshInstance3D = Game.posters._list[0]
			main.camera.fov = 45.0; main.camera.projection = Camera3D.PROJECTION_PERSPECTIVE; main.camera.near = 0.1
			main.camera.look_at_from_position(o.position + o.basis.z * 3.0 + o.basis.x * 1.4, o.position)
	if a.has("card"): main.hud.comic.card(a.card.get_slice("|", 0), a.card.get_slice("|", 1), a.has("act"))
	if a.has("city"): main.city.open(); main.city.k = float(a.city)           # city=2.0: the city map, that many pixels a metre
	if a.has("nohud"): main.hud.visible = false
	elif a.has("quiet"): main.hud.dialog.visible = false; main.hud.dialog.process_mode = PROCESS_MODE_DISABLED
	# say=who:text puts a line in the dialog box.
	if a.has("say"): main.hud.dialog.say([{ "who": a.say.get_slice(":", 0), "text": a.say.get_slice(":", 1) }], true); main.hud.dialog.skip()
	# comic=wasted | busted | words | title | fast
	match a.get("comic", ""):
		"wasted": Game.money = 900; Game.classic.bust("knockout")
		"busted": Game.money = 900; Game.classic.bust("arrest")
		"title": Bus.banner.emit("First fare", "Act 1 · Small change", ""); Game.classic.heat = 2.0
		"fast": Game.player.enter(Game.new_car("car", Game.player.x, Game.player.y, Game.player.h, 0.0, 0xc03020, -9)); Game.player.vx = 38.0
		"words":
			var i := 0
			for w: String in ["explosion", "crash_2", "punch", "smg", "pole", "crash_3"]:
				var q := Vector2.from_angle(i * 1.05 + 0.5) * Vector2(15.0, 8.0); i += 1
				Bus.heard.emit(w, Game.player.x + q.x, Game.player.y + q.y, Game.player.h)
			Bus.banner.emit("Job done", "+$250", "good")
	if a.has("comic"):
		# Its own clock: software rendering is too slow for words of a second.
		var c: Comic = main.hud.comic
		c.set_process(false)
		for i in 10: c._process(0.05)
	if a.has("dice"): seed(int(a.dice))
	# fire=secs: a fire 6 m north of the player that long ago; brigade: with the fire brigade at work.
	if a.has("fire"):
		var p2 := Game.player
		Medics.chance = 0.0; Brigade.odds = 0.0; Brigade.blasts = 0.0
		for i in 12: Game.blaze.catch_fire(p2.x + randf_range(-3, 3), p2.y + randf_range(4, 9), p2.h, true)
		RenderingServer.render_loop_enabled = false
		if a.has("brigade"): print("engine: ", Game.brigade.call_out())
		for i in int(float(a.fire) * 30.0):
			Game.classic.health = 100.0
			main.advance(1.0 / 30.0, Intent.parked())
			if i % 10 == 0: await get_tree().process_frame
			if a.has("brigade") and Game.brigade.teams and Game.brigade.teams[0].phase == "fight" and Game.brigade.teams[0].t > float(a.brigade): break
		RenderingServer.render_loop_enabled = true
		print("spots %d, plants %d" % [Game.blaze.spots.size(), Game.world.herbs.count()])
		for m: Brigade.Hoses in Game.brigade.teams: print("engine: ", [m.phase, m.t, m.van.car.x if m.van else 0.0, m.van.car.y if m.van else 0.0, m.crew.map(func(u: Classic.Unit) -> Vector2: return Vector2(u.officer.x, u.officer.y)), m.aims])
	# torch=secs: people beside the player that caught fire so long ago.
	if a.has("torch"):
		for i in 4:
			var q := PedBody.new()
			q.id = 20 + i * 7; q.shirt = i; q.size = Game.size; q.place(Game.player.x + i * 1.6 - 2.4, Game.player.y + 3.0, Game.player.h, i)
			Game.classic._torch(q, Vector2.from_angle(PI / 2 + i - 1.5))
		for i in int(float(a.torch) * 30.0):
			Game.classic._update_torches(1.0 / 30.0); Game.classic._update_downed(1.0 / 30.0); Game.fx.update(1.0 / 30.0)
			if i % 10 == 0: await get_tree().process_frame
		var one: PedBody = (Game.classic.torches + Game.classic.downed)[0].ped
		Game.player.stand(one.x + 1.6, one.y - 1.0, one.h, 1.0); main.snap_camera()
		main.advance(0.02, Intent.parked()); main.snap_camera()
		print("torches ", Game.classic.torches.map(func(m: Dictionary) -> Vector2: return Vector2(m.ped.x, m.ped.y)))
	# fountain=secs: a broken hydrant beside the player, so many seconds later.
	if a.has("fountain"):
		Game.fx.fountains.burst(Game.player.x + 4.0, Game.player.y + 2.0, Game.player.h)
		for i in int(float(a.fountain) * 30.0): Game.fx.update(1.0 / 30.0); if i % 10 == 0: await get_tree().process_frame
	# city[=zoom]: the city map, marker=x,y with a way to there.
	if a.has("noring"): main._ring.visible = false
	if a.has("marker"): Game.route.set_marker(Vector2(float(a.marker.get_slice(",", 0)), float(a.marker.get_slice(",", 1)))); print("way %d m, %d points" % [Game.route.length, Game.route.path.size()])
	if stage == "paper":
		await RenderingServer.frame_post_draw
		await Game.news._photo(); Game.world.day += 1; Game.news.update(0.0)
		main.read_paper()
		main.paper._age = 1.0; main.paper.queue_redraw()
	if stage == "photo":
		main.take_photos()
		main.photo.back = float(a.get("back", "2.0")); main.photo._look = int(a.get("look", "0")); main.photo._far = float(a.get("far", "11")); main.photo._tilt = float(a.get("rise", "0.25")); main.photo._turn = float(a.get("turn", "0.6"))
	if a.has("ring"):
		var o: CarBody = Game.beat.one.car
		Game.player.stand(o.x - sin(o.yaw) * 1.6, o.y + cos(o.yaw) * 1.6, o.h, o.yaw - PI / 2)
		Game.beat._hush = -9.0; Game.beat._window(); Game.story.asking.at = 2
	if a.has("wheel"):           # the ring of weapons, wheel=shotgun pointed at
		for id: String in ["bat", "smg", "shotgun", "grenade", "rocket"]: Game.weapons.give(id, int(Weapons.LIST[id].load) if Weapons.LIST[id].load > 0 else 1)
		main.hud.wheel.press(1, true); main.hud.wheel.tick(0.3, true); main.hud.wheel.at = a.wheel; main.hud.wheel.tick(1.0, true)
	if a.has("tally"):           # the sum after a job, and a line with buttons in it
		Game.jobs.state = "active"; Game.jobs.job = { "kind": "parcel", "i": 0, "steps": [{}], "title": "x", "who": "phone", "reward": 400 }
		Game.tally.update(94.0); Game.classic.stats.shots += 14; Game.tally.hits = 11; Game.tally.par = 200.0; Game.tally.close(Game.jobs.job, 400); Game.tally._left = 6.0; Game.jobs.job = {}; Game.jobs.state = "idle"
		Game.pad_active = a.tally == "pad"; main.pad.active = Game.pad_active
		main.hud.dialog.say([{ "who": "rosa", "text": Game.story._fill("Walk with {walk}, run with {run}, and press {use} next to a car. {fire} fires, {arms} held shows what you own, {map} opens the map.", {}) }], true); main.hud.dialog.skip()
	if a.has("city"):
		main._action("map")
		if a.city != "1": main.city.k *= float(a.city)
	# deeds: a life of crime for the statistics; plan: the city map (with the crimes, if there are some).
	if a.has("deeds"):
		var o := Game.classic.record
		seed(5)
		for i in 220:
			var q: Vector2 = Vector2(randfn(0.0, 0.3), randfn(0.1, 0.35)) * main.world.half
			Game.now += 20.0; o.crime(Record.NAMES.keys()[randi() % Record.NAMES.size()], q.x, q.y)
		o.of.merge({ "foot": 8421.0, "car": 132400.0, "bike": 9120.0, "air": 5400.0, "fastest": 164.0, "earned": 48250, "spent": 31900, "wanted": 5204.0, "chase": 412.0, "stars": 4 }, true)
	if a.has("skilled"): Game.classic.skills.restore({ "drive": 900.0, "foot": 230.0, "shoot": 3000.0, "scan": 40.0 })
	if a.has("tour"): var since := Time.get_ticks_msec(); Game.tour._of = ""; Game.tour.plan(); prints("tour", Tour.key(), Time.get_ticks_msec() - since, "ms", Game.tour._len, Game.tour._pts.map(func(q: Dictionary) -> String: return q.name))
	if a.has("parts"): Game.weapons.give(a.parts, 90); for q: String in Game.weapons.fits(a.parts): Game.weapons.fit(q, a.parts)
	if a.has("parts"): Game.weapons.select(a.parts)
	if a.has("rival"):           # all five have written; one comes
		for q: String in Rivals.LINES: Bus.said.emit([{ "who": q, "text": Rivals.LINES[q][0] }])
		Game.rivals.of.nightshift.state = "grudge"; Game.rivals.of.nightshift.round = 1; Game.rivals.of.nightshift.took = 340
		Game.rivals.of[a.rival].round = int(a.get("round", "0")); Game.rivals.come(a.rival)
	if a.has("app"): main.app.open(a.app); if a.has("to"): main.app._to(a.to, a.get("arg", ""))
	if a.has("plan"): main.city.open(); main.city.deeds = a.has("deeds")
	if a.has("home"): Game.places.counter(Game.places.find("house:home")) if not a.has("menu") else Game.save.head.set("secs", Game.now - 60.0 * float(a.get("lost", "47")))
	if a.has("menu"):
		main.menu.open()
		if a.menu in ["missions", "mission", "step"]:
			for q in Custom.list(): Custom.remove(q)
			var m := Custom.fresh()
			m.title = "The Mayor's Umbrella"; m.steps = [Custom.step("go"), Custom.step("steal"), Custom.step("deliver"), Custom.step("take_out"), Custom.step("lose_heat")]
			m.steps[2].place = "bank"; m.intro = [["dispatch", "He left it {at}. It is raining."]]
			Custom.write(m); main.menu.missions.m = m; main.menu.missions.at = int(a.get("n", "3"))
		if a.menu != "1": main.menu._go(a.menu)
		if a.has("home"): main.menu._step(-1)
	if a.has("perf"):
		Settings.put("perf", a.perf)
		for i in 45: Prof.start(); main.advance(0.03, Intent.new()); Prof.finish(); await get_tree().process_frame
	if a.has("con"):             # con=places;car_van: typed into the console, _ for a blank
		Settings.values.dev = true; main.open_console()
		for l: String in str(a.con).split(";", false): main.console.enter(l.replace("_", " "))
		main.hud.visible = true; await get_tree().process_frame
	await _save(a.get("out", "/tmp/shot.png"))

var _row: Array[PedBody] = []
static func _corners(m: Mesh) -> int: return m.surface_get_array_index_len(0) if m is ArrayMesh else (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
## What weighs most: triangles (thousands, without shadows) of what TrafficView draws.
func _groups() -> String:
	var l: Array[Array] = []
	for o: Node in TrafficView.one.get_children(): if o is MultiMeshInstance3D and not o.name.begins_with("cast_") and not o.name.begins_with("shade_"):
		var mm: MultiMesh = o.multimesh
		var n := maxi(0, mm.visible_instance_count) if mm.instance_count else 0
		if n: l.append([n * _corners(mm.mesh) / 3000.0, "%s %d x %d" % [o.name, n, _corners(mm.mesh) / 3]])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return "%.0f k: " % l.reduce(func(k: float, x: Array) -> float: return k + x[0], 0.0) + ", ".join(l.slice(0, 16).map(func(x: Array) -> String: return "%.0f k %s" % x))
func hud_quiet(main: Node) -> void: main.hud.dialog.clear()
## The pictures of the first start, assets/guide: the same car from all three cameras, and somebody on foot.
## guide=<folder> yaw=<which way the car goes> nth=<car>. They were made with map=musterstadt nth=15 size=960x720 hour=11 doy=170 quiet.
func _guide(main: Node, out: String, yaw: float, nth: int) -> void:
	main.set_process(false); main.hud.visible = false; main.touch.visible = false
	for i in 90: main.advance(1.0 / 30.0, Intent.parked())
	var p := Game.player
	var l := Game.traffic.vehicles_near(p.x, p.y, 400.0).filter(func(c: CarBody) -> bool: return c.type == "car" and absf(angle_difference(c.yaw, yaw)) < 0.2)
	l.sort_custom(func(m: CarBody, n: CarBody) -> bool: return Vector2(m.x - p.x, m.y - p.y).length() < Vector2(n.x - p.x, n.y - p.y).length())
	var c: CarBody = l[nth]
	print("car %d of %d at %.1f, %.1f" % [nth, l.size(), c.x, c.y])
	var at := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw) * 10.0          # ahead of it: it keeps to its rails
	p.enter(Game.new_car("car", at.x, at.y, c.h, c.yaw, 0xb3202a, -90)); p.x = at.x; p.y = at.y; p.h = c.h; p.yaw = c.yaw
	for i in range(Game.parked.size() - 1, -1, -1): if Vector2(Game.parked.at(i).x - p.x, Game.parked.at(i).y - p.y).length() < 11.0: Game.parked.erase(Game.parked.at(i))
	main._ring.visible = false
	for mode: String in ["above", "tilt", "follow", "foot"]:
		if mode == "foot":
			p.exit(true); p.stand(p.x + 5.5, p.y - 5.0, p.h, deg_to_rad(40.0))
			Game.weapons.give("smg", 30); Game.classic.aim = Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * 6.0
			for i in 12: main.advance(1.0 / 30.0, Intent.parked())
		main.pitch = deg_to_rad(42.0)
		main.set_camera("above" if mode == "foot" else mode); main.cam_turn = main._turn_to
		main.advance(0.001, Intent.parked()); main.cam_h = 8.0 if mode == "foot" else 34.0; main.snap_camera(); main._ring.visible = false
		for i in 3: await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(640, 480, Image.INTERPOLATE_LANCZOS); img.save_webp("%s/%s.webp" % [out, mode], true, 0.85)
	get_tree().quit()
## turn=<folder> mission=legend part=in|at|out act=1: the city becomes a page and comes back, picture by picture.
## stills=<folder>: pictures of this city for the story pages, as the camera sees them and as they are laid under a panel.
func _stills(main: Node, a: Dictionary) -> void:
	Settings.values.backdrops = "city"
	var until := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until or Time.get_ticks_msec() < until + 20000 and range(8).any(func(i: int) -> bool: var w := Stills._me() + Vector2.from_angle(i * TAU / 8.0) * 130.0; return not main.world.drawn(w.x, w.y)): main.world.follow(0.05); await get_tree().process_frame          # the tiles around a new place
	for i in 20: main.advance(0.05, Intent.new())
	for p: String in Stills.PLACES:
		if p == "dawn" or a.has("places") and not p in a.places.split(","): continue
		var t := Time.get_ticks_usec(); var s := Stills.spot(p); var t1 := Time.get_ticks_usec()
		await main.stills.take([p])
		if s.is_empty(): print("frame still   lanes near ", Stills._near(9999).size(), " of ", Game.jobs.lanes().size(), " player ", Stills._me(), " tiles ", main.world.tiles_here(), " drawn here ", main.world.drawn(Stills._me().x, Stills._me().y))
		print("frame still ", p, " spot ", (t1 - t) / 1000, " ms, all ", (Time.get_ticks_usec() - t) / 1000, " ms ", s.get("eye", "none"))
		if not main.stills.of(p): continue
		main.stills._lens.get_texture().get_image().save_png("%s/%s-0.png" % [a.stills, p]); main.stills.of(p).get_image().save_png("%s/%s-1.png" % [a.stills, p])
	if a.has("only"): get_tree().quit(); return
	# The people who stand in the panels; those of the prologue are baked from these: assets/comic/s-*.webp.
	var all := [["self", 0.35], ["krall", 0.35], ["courier", 0.35], ["mira", 0.35], ["viktor", 0.6], ["ama", -0.6], ["dex", 0.35], ["harms", -0.6]]
	var t0 := Time.get_ticks_usec()
	await main.stills.take([], all)
	print("frame still people ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	for q: Array in all:
		var t2: Texture2D = main.stills.person(q[0], q[1])
		if t2: t2.get_image().save_png("%s/man-%s.png" % [a.stills, q[0]])
	# The same page twice.
	for w: String in ["drawn", "city"]:
		Settings.values.backdrops = w
		var g: ComicPages = main.pages
		g.put_up([{ "in": "street", "far": ["self", "viktor"], "nar": "Half past eleven. He is late. They are always late." }, { "in": "booth", "far": ["self"], "nar": "The phone rings." },
			{ "in": "street", "face": "krall-hard", "say": ["krall", "You are standing on my street."] }, { "in": "tower", "far": ["self"], "nar": "Somebody up there keeps the map." }], false)
		g._shoot()
		while main.stills.busy: await get_tree().process_frame
		g.at(20.0, [0.0, 0.0, 0.0, 0.0], 20.0)
		for i in 30: await RenderingServer.frame_post_draw
		g.at(21.0, [0.0, 0.0, 0.0, 0.0], 21.0)
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/page-%s.png" % [a.stills, w]); g.put_down()
	get_tree().quit()
## intro=<folder>: the shots of the opening film, two pictures of each. Both with inked=films.
## garage=dir: into the garage of the nearest safe house and out of it on foot, eight pictures.
func _garage(main: Node, a: Dictionary) -> void:
	var g := Game.garages
	var q := Game.places.find("house:home") if a.has("home") else Game.places.nearest("house")
	Game.places.owned[q.id] = true
	Game.player.stand(q.x, q.y, q.h, q.yaw)
	for i in 300: main.advance(0.05, Intent.new()); await get_tree().process_frame; if g.all.has(q.id): break
	var o: Garages.Bay = g.all.get(q.id)
	if o == null: print("frame garage: none"); get_tree().quit(); return
	var p := Game.player
	var e := o.at - o.into * 11.0
	for c: CarBody in Game.boxes_near(e.x, e.y, 12.0, null): if c.is_simulated(): Game.traffic.remove_vehicle(c)
	var c := Game.new_car(a.get("type", "car"), e.x, e.y, o.h, o.into.angle(), 0xb3202a, -90)
	p.enter(c); c.hp = 200.0; c.used = true
	main.hud.visible = false; main.touch.visible = false
	var gas := Intent.new(); gas.up = true; gas.gas = 0.45
	var n := [0]
	var snap := func() -> void:
		for i in 2: await RenderingServer.frame_post_draw
		print("frame garage ", n[0], " open ", o.open, " in ", o.t(p.x, p.y), " housed ", Game.places.housed)
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [a.garage, n[0]]); n[0] += 1
	var go := func(secs: float, input: Intent, until := Callable()) -> void:
		for i in int(secs * 25): main.advance(0.04, input); if until.is_valid() and until.call(): break
	main.cam_turn = (-o.into).angle() + PI / 2.0 + float(a.get("aside", "0.25"))
	go.call(0.4, Intent.parked()); main.snap_camera(); await snap.call()
	go.call(0.5, Intent.parked()); await snap.call()
	go.call(5.0, gas, func() -> bool: return o.t(p.x, p.y) > -2.0); await snap.call()
	go.call(5.0, gas, func() -> bool: return o.t(p.x, p.y) > 2.3); go.call(1.5, Intent.parked()); await snap.call()
	main.use(); go.call(2.5, Intent.new()); await snap.call()
	e = o.at - o.into * 3.5; p.stand(e.x, e.y, o.h, o.into.angle()); go.call(0.3, Intent.new()); await snap.call()
	e = o.at - o.into * 7.0; p.stand(e.x, e.y, o.h, o.into.angle()); go.call(3.0, Intent.new()); await snap.call()
	get_tree().quit()
func _strip(main: Node, a: Dictionary) -> void:
	var g: ComicPages = main.pages
	var n := [0]
	var snap := func(name_: String) -> void:
		for i in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [a.get("turn", a.get("intro")), n[0], name_]); n[0] += 1
	main.tilt = true; main.hud.visible = false; main.touch.visible = false
	for i in 20: main.advance(0.05, Intent.new())
	if a.has("intro"):
		main.film.play(Intro.shots())
		var shots: Array = main.film._shots
		for i in shots.size():
			for k: float in ([0.27, 0.55] if i == 0 else [0.5]):
				var d: float = shots[i].secs * k - main.film.t
				for q in ceili(d / 0.1): main.film.tick(d / ceilf(d / 0.1)); main.advance(0.1 * main.film.pace, main.film.keys)
				await snap.call("shot%d" % i)
			main.film.tick(shots[i].secs - main.film.t + 0.001)
			if not main.film.on: break
			main.advance(0.05, main.film.keys)
		get_tree().quit(); return
	var m: Dictionary = Story.data.missions.filter(func(q: Dictionary) -> bool: return q.id == a.get("mission", "legend"))[0]
	var how := { "part": a.get("part", "in"), "mission": m, "n": 0, "cast": ["mira"] }
	if a.has("act"): how.act = int(a.act)
	if a.has("backdrops"): Settings.values.backdrops = a.backdrops
	main.show_pages(Game.story._lines(m.intro, { "x": 0.0, "y": 0.0 }), how, Callable())
	g.set_process(false)
	await snap.call("before")
	while main.stills.busy or not g._here(): await get_tree().process_frame
	for q: Array in [["ink", 6], ["ink", 5], ["ink", 5], ["full", 6], ["fly", 6], ["fly", 3], ["page", 24], ["page", 90]]:
		for i in q[1]: g._process(0.05)
		await snap.call(q[0])
	main._escape()
	for i in 2: for j in 4: g._process(0.05)
	await snap.call("back")
	for i in 20: if g.visible: g._process(0.05)
	for k in 3:
		main.advance(0.05, Intent.new()); await snap.call("lift")
		for i in 7: main.advance(0.05, Intent.new())
	main.hud.visible = false; await snap.call("after")
	get_tree().quit()
func _save(out: String) -> void:
	for i in (1 if _row else 4): await RenderingServer.frame_post_draw
	var t := Time.get_ticks_usec()
	for i in (1 if _row else 3): await RenderingServer.frame_post_draw
	var vp := get_viewport().get_viewport_rid()
	if Game.view:
		var ly: PackedFloat32Array = Game.view.lights()
		var tl := Time.get_ticks_usec()
		for i in 20: Game.world.lights.show_vehicles(ly)
		print("frame groups ", _groups())
		print("frame lights of vehicles ", ly.size() / 8.0, " in ", (Time.get_ticks_usec() - tl) / 20, " us")
	print("frame parts: seen ", RenderingServer.viewport_get_render_info(vp, 0, 1) / 1000, " k in ", RenderingServer.viewport_get_render_info(vp, 0, 2), " calls, shadows ", RenderingServer.viewport_get_render_info(vp, 1, 1) / 1000, " k in ", RenderingServer.viewport_get_render_info(vp, 1, 2))
	print("frame %.0f ms, %d draw calls, %d k triangles" % [(Time.get_ticks_usec() - t) / 3000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
## The name as in the main menu, in the middle of the picture.
func _logo(px: float) -> void:
	var layer := CanvasLayer.new(); layer.layer = 90; add_child(layer)
	var size := Vector2(get_window().size)
	var shade := TextureRect.new(); var g := GradientTexture2D.new()
	g.gradient = Gradient.new(); g.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.8), Color(0, 0, 0, 0.15)]); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	shade.texture = g; shade.size = size; layer.add_child(shade)
	var line := Control.new(); line.size = size; layer.add_child(line)
	line.draw.connect(func() -> void:
		var w := Grit.wide(Grit.head(), "FELONY ATLAS", px)
		Grit.stroke(line, Rect2((size.x - w) / 2.0, size.y / 2.0 + px * 0.46, w * 0.94, px * 0.055), Color("c8452c"), 5))
	var c := Control.new(); c.size = size
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/menu_logo.gdshader"); m.set_shader_parameter("h", px); m.set_shader_parameter("flicker", 0.0)
	c.material = m; layer.add_child(c)
	c.draw.connect(func() -> void:
		c.draw_string(Grit.head(), Vector2(0, size.y / 2.0 + px * 0.34), "FELONY ATLAS", HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(px), Color.WHITE))
func p_skid(speed: float, yaw: float) -> void:
	var p := Game.player
	p.enter(Game.new_car("car", p.x, p.y, p.h, deg_to_rad(yaw), 0xb3202a, -90))
	p.vx = speed * cos(p.yaw); p.vy = speed * sin(p.yaw)
