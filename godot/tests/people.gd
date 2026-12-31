extends Node
## A line-up of people for a look at the models: godot --path . res://tests/people.tscn -- out=/tmp/a.png [top] [limp] [rain] [event=halloween]
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Settings.values.merge({ "event": "none", "time": "day", "weather": "clear", "classic": false, "glow": false }, true)
	if a.has("size"): get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1)))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await main.world.load_map(MapPackage.find("test-town"))
	if a.has("air"): main.world.air_fixed = float(a.air)
	main.start({ "seed": 7 }); main.menu.visible = false; main.set_process(false); main.hud.visible = false
	main.advance(0.001, Intent.new())
	main._ring.visible = false
	var p := Game.player
	var peds: Array[PedBody] = []
	for i in 24:
		var o := PedBody.new()
		o.id = i * 7 + 1; o.shirt = i; o.shirt_hex = -1; o.size = 0.94 + (i * 5 % 12) / 100.0; o.scale = 1.0
		o.place(p.x + (i % 8 - (3.5 if not a.has("habits") else 1.8)) * (0.95 if not a.has("habits") else 1.25), p.y - (i / 8) * 1.7 + 2.0, p.h, -PI / 2 + (i % 3 - 1) * 0.6)
		o.state = 0 if i < 16 else [1, 1, 3, 4, 1, 1, 1, 1][i % 8]; o.gait = i * 0.8; o.pace = 1.0 if i >= 8 and i < 16 else 0.0
		if i >= 22: o.aim = i - 21
		if a.has("event"):       # one festival: only those who dress up for it
			PedBody.set_feast(Seasons.number(a.event)); o.state = 1; o.pace = 0.0; o.aim = 0
			o.id = 1 + (peds[-1].id if peds else 0)
			while o.get_costume() == 0 or peds.size() >= 2 and i % 2 == 0 and o.get_costume() == peds[-1].get_costume() and o.id < 400: o.id += 1
		if a.has("limp"): o.go_limp(Vector3.ZERO, Vector3(randf_range(-4, 4), randf_range(-4, 4), 1.5), 1.0)
		peds.append(o)
	if a.has("air"): peds[3].id = -1; peds[3].shirt_hex = 0xff7a1a; peds[11].id = -9; peds[11].shirt_hex = 0x22345e; peds[12].id = -10; peds[12].shirt_hex = 0xe0561f      # the player, police, a medic
	var none: Array[CarBody] = []
	if a.has("habits"):          # two rows: errands standing and walking; fist, talk, talk, point, film, a jump in three steps
		for i in peds.size():
			var o := peds[i]
			o.aim = 0; o.state = 1; o.pace = 0.0; o.ride = 0
			if i < 8:
				o.id = 100 + i * 100
				while o.errand() != [3, 1, 2, 4][i % 4]: o.id += 1
				o.state = 1 if i < 4 else 0
			else:
				o.id = 1000 + i * 37; o.aim = [10, 11, 11, 12, 5, 0, 0, 0][(i - 8) % 8]
				if i > 12: o.leap = [0.8, 0.55, 0.25][(i - 13) % 3]
	if a.has("reel"):
		# One row per person: hit from the left, the front, behind; every column a moment later.
		peds.clear()
		for r in 3: for i in 8:
			var o := PedBody.new()
			o.id = r * 7 + 3; o.shirt = r; o.size = 1.0; o.scale = 1.0; o.state = 0; o.gait = 1.0
			o.place(p.x + (i - 3.5) * 1.5, p.y - r * 2.2 + 2.0, p.h, -PI / 2)
			o.go_limp(Vector3(0.0, -0.8, 0.0), [Vector3(1.6, 0, 0), Vector3(0, 1.8, 0), Vector3(0, -2.2, 0)][r] * float(a.reel), 1.2, INF if not a.has("feet") else float(a.feet))
			for n in i * 5 + 1: o.step_limp(1.0 / 30, Game.map, none)
			peds.append(o)
	if a.has("rise"):
		# Getting up, from the front, the back and the side; a column every third of a second.
		peds.clear()
		for r in 3: for i in 8:
			var o := PedBody.new()
			o.id = r * 7 + 3; o.shirt = r; o.size = 1.0; o.scale = 1.0; o.state = 1
			o.place(p.x + (i - 3.5) * 1.5, p.y - r * 2.2 + 2.0, p.h, 0.3)
			o.go_limp(Vector3.ZERO, [Vector3(2.5, 0, 0), Vector3(-2.5, 0, 0), Vector3(0, -2.5, 0)][r], 1.3)
			while o.step_limp(1.0 / 30, Game.map, none): pass
			if i: o.rise(Game.map)
			for n in i * 10: o.step_reel(1.0 / 30, Game.map, none)
			peds.append(o)
	if a.has("moves"):
		# A push, a kick, two punches in eight phases.
		peds.clear()
		for r in 3: for i in 8:
			var o := PedBody.new()
			o.id = r * 7 + 3; o.shirt = r; o.size = 1.0; o.scale = 1.0; o.state = 0 if r == 0 else 1; o.gait = i * 0.7
			o.place(p.x + (i - 3.5) * 1.5, p.y - r * 2.2 + 2.0, p.h, -0.5)
			o.move = [6, 7, 1 + i / 4][r]; o.strike = (i + 0.5) / 8.0 if r < 2 else (i % 4 + 0.5) / 4.0
			peds.append(o)
	if a.has("deeds"):           # deeds=5,6: a row each, eight phases of the clip; walk: over walking legs
		peds.clear()
		var list: PackedStringArray = a.deeds.split(",")
		main.view.view.set_look(0.0, 0.0, false); main.view.view.update(null, 1.0, CarSet.new(), none, peds)
		for r in list.size(): for i in 8:
			var o := PedBody.new()
			var n := int(list[r])
			o.id = 3 + 7 * (r % 2); o.shirt = r; o.size = 1.0; o.scale = 1.0; o.state = 0 if a.has("walk") else 3 if n in range(13, 16) else 1; o.gait = i * 0.7; o.motion = 2
			o.place(p.x + (i - 3.5) * 1.3, p.y - r * 2.0 + 1.0, p.h, float(a.get("face", "-60")) * PI / 180)
			if n in range(5, 15) and n != 8: o.id = 3 + 14 * i; o.play(n)
			else: o.play(n, 10.0 / maxf(0.02, i / 7.02))
			peds.append(o)
	if a.has("ledge"):           # over an edge a metre up, seen from the side; ledge=0.7: how far it goes ahead meanwhile
		peds.clear()
		main.view.view.set_look(0.0, 0.0, false); main.view.view.update(null, 1.0, CarSet.new(), none, peds)
		for i in 7:
			var o := PedBody.new()
			var k := i / 6.0
			var at: float = p.x + (i - 3) * 1.7
			o.id = 3; o.size = 1.0; o.scale = 1.0; o.state = 1; o.motion = 2
			o.place(at - float(a.ledge) + k * float(a.ledge), p.y, p.h + k, 0.0)
			o.play(Deed.CLIMB, 10.0 / maxf(0.02, k * 0.999))
			peds.append(o)
			var m := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 1.0, 1.4); m.mesh = box
			add_child(m); m.position = World.to_godot(at + 0.05 + float(a.get("edge", "0")), p.y, p.h + 0.5)
		a.deeds = "1"
	var close: String = a.get("close", "")
	if close:                    # portraits: close=-1,30001 (ids, -1 the player) or cast (all of the story); face=deg hands: the hands instead; aim= state=
		peds.clear()
		var l: Array = []
		if close == "cast": for q: Dictionary in Story.data.characters.values(): if q.has("body"): l.append([int(q.body[0]), ("0x" + str(q.body[1])).hex_to_int()])
		if close == "rivals": for q: Dictionary in Story.data.characters.values(): if q.has("hurt"): for id: int in [int(q.body[0]), int(q.hurt)]: l.append([id, ("0x" + str(q.body[1])).hex_to_int()])
		if close == "cast": l.push_front([-1, 0xff7a1a])
		elif close == "skulls":  # one face on every shape, the plain one first: [women] cut=0..11 cap=0..8 extras=bits [much=100] [two rows of hairs: cuts=0,1,2]
			var all := PackedInt32Array()
			var id := 31000
			for k in 7:
				id += 1
				while ((((id + 7) * 2654435761) & 0xffffffff) >> 16 & 1) != int(a.has("women")): id += 1
				all.append_array([id, int(a.get("mug", "9" if a.has("women") else "1")), int(a.get("cut", "0")), 0x3d2817, 0xd9a684, 0, 0, 0, -1, int(a.get("cap", "0")), 0x7c2320, int(a.get("extras", "0")), 0x17181a, -1, 0, 5, k - 1, int(a.get("much", "100")), 0, 0])
				l.append([all[k * 20], -1])
			main.view.view.set_cast(all)
		if not close in ["cast", "rivals", "skulls"]: for q in close.split(","): l.append([int(q), 0xff7a1a if q == "-1" else -1])
		l = l.slice(int(a.get("from", "0")), int(a.get("from", "0")) + int(a.get("many", "6")))
		var wide := float(a.get("gap", "0.62"))
		for i in l.size():
			var o := PedBody.new()
			o.id = l[i][0]; o.shirt_hex = l[i][1]; o.shirt = o.id & 7; o.size = 1.0; o.scale = 1.0; o.state = int(a.get("state", "1")); o.aim = int(a.get("aim", "0"))
			o.gait = float(a.get("gait", "0")) + (i * TAU / l.size() if a.has("strip") else 0.0); o.pace = float(a.get("pace", "0"))
			o.place(p.x + (i - (l.size() - 1) / 2.0) * wide, p.y, p.h, -PI / 2 + deg_to_rad(float(a.get("face", "0"))) + (deg_to_rad(i * 45.0) if a.has("round") else 0.0)); peds.append(o)
			if a.has("arms"):      # arms=pistol,rifle,...: one each
				var id: String = a.arms.split(",")[i % a.arms.split(",").size()]
				Weapons.hand(o, id); o.aim = Weapons.LIST[id].hands if Weapons.LIST.has(id) else 13 if id == "megaphone" else 2 if id == "nozzle" else o.aim
				if a.has("strike"): o.move = int(a.get("move", "3")); o.strike = float(a.strike)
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
		if a.has("ask"):
			# The phone in the middle of the story, after the deal with Brandt.
			for f: String in ["first_fare", "inventory", "three_lights", "return_to_sender", "total_loss", "legend", "night_shift", "badge"]: Game.story.done[f] = true
			Game.story.rep.merge({ "couriers": 3, "garage": 2, "ring": 1, "cartographers": -3, "nightshift": 2 }, true)
			Game.story.pick_up()
		main.hud.refresh()
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
		get_tree().quit()
		return
	if a.has("medics"):
		# The ambulance team at work: medics=help|carry|walk|drive, and=<seconds into it>.
		var q: PedBody = null
		for o: PedBody in Game.traffic.peds_near(p.x, p.y, 200.0): if q == null or Vector2(o.x - p.x, o.y - p.y).length() < Vector2(q.x - p.x, q.y - p.y).length(): q = o
		Game.classic.knockdown(q, q.x - 1.0, q.y)
		for i in 60: main.advance(1.0 / 30, Intent.new())
		var fallen: PedBody = Game.classic.downed[0].ped
		print("sent ", Game.medics.send(Game.classic.downed[0]))
		var m := Game.medics.teams[0]
		for i in 2400:
			main.advance(1.0 / 30, Intent.new())
			if m.phase == a.medics and m.t > float(a.get("and", "2")): break
		var c := m.van.car
		var mid := World.to_godot((c.x + fallen.x) / 2.0, (c.y + fallen.y) / 2.0, c.h + 0.8) if a.medics != "drive" else World.to_godot(c.x, c.y, c.h + 0.8)
		main.camera.look_at_from_position(mid + Vector3(4.5, 6.5, 8.0), mid, Vector3.UP)
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
		get_tree().quit()
		return
	var v: OsmAgentView = main.view.view
	if a.has("deeds"): v.set_look(0.0, 10.0, false)
	v.set_rain(1.0 if a.has("rain") else 0.0)
	v.set_cull(p.x, p.y, 60.0)
	v.set_eye(World.to_godot(p.x, p.y - 11.0, p.h + 7.0), 11.0)
	v.update(null, 1.0, CarSet.new(), none, peds)
	# Once more: the first time the buffers were made.
	await RenderingServer.frame_post_draw
	v.update(null, 1.0, CarSet.new(), none, peds)
	main.view.hide_empty()
	if close:
		var up := float(a.get("up", "1.56"))
		var m := World.to_godot(p.x, p.y, p.h + up)
		main.camera.fov = float(a.get("fov", "24"))
		main.camera.look_at_from_position(m + Vector3(0, float(a.get("rise", "0.1")), float(a.get("far", "4.2"))), m, Vector3.UP)
		v.set_eye(main.camera.position, 11.0); v.update(null, 1.0, CarSet.new(), none, peds); main.view.hide_empty()
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
		get_tree().quit(); return
	var at := World.to_godot(p.x, p.y + 0.4, p.h + 0.7)
	main.camera.look_at_from_position(at + (Vector3(0, 9, 0.01) if a.has("top") else Vector3(0, 4.2, 6.4) if a.has("reel") or a.has("rise") or a.has("moves") else Vector3(0, 2.4, 7.4) if a.has("deeds") else Vector3(0, 2.6, 4.4)), at, Vector3.FORWARD if a.has("top") else Vector3.UP)
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.get("out", "/tmp/people.png"))
	get_tree().quit()
