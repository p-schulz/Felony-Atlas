extends Node
## Headless tests of the game: godot --headless --path . res://tests/tests.tscn [-- only=drive,start]
## Exits with the number of failures.

var main: Node
var failed := 0
var checks := 0
var none := Intent.new()

func ok(cond: bool, what: String, detail: Variant = "") -> void:
	checks += 1
	if cond: return
	failed += 1
	print("  FAIL  ", what, "  ", detail)

func _ready() -> void:
	Settings.volatile = true
	# Several of these may run side by side.
	SaveGame.dir = "user://test-worlds-%d/" % OS.get_process_id()
	Custom.dir = "user://test-missions-%d/" % OS.get_process_id()
	for w in SaveGame.list(): SaveGame.remove(w.id)
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("only="): only = a.substr(5)
	Brigade.odds = 0.0; Brigade.blasts = 0.0
	Medics.chance = 0.0            # they come when a test calls them
	Settings.values.merge({ "intro": "none", "event": "none", "time": "day", "weather": "clear", "classic": true, "blood": true, "controls": "standard", "camera": "above", "traffic_radius": 150, "language": "en" }, true)
	Lang.apply("en")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for t: String in ["live"] if only == "live" else ["packages", "balance", "textures", "daylight", "weather", "measure", "rehearsal", "small", "bench", "start", "enter", "jobs", "combat", "medics", "bumps", "corners", "reel", "sandbox", "deeds", "town", "sites", "police", "search", "duty", "beat", "stream", "finds", "tank", "heli", "water", "poles", "props", "bikes", "places", "trade", "rules", "rails", "news", "app", "money", "extras", "streets", "power", "load", "below", "furniture", "indoors", "tunnels", "santa", "festive", "feasts", "gifts", "race", "feats", "plants", "fire", "fronts", "german", "bail", "weapons", "crash", "ram", "rampage", "story", "ink", "pages", "scanner", "doubts", "again", "editor", "traffic", "input", "strafe", "answers", "teeth", "look", "choices", "signs", "works", "size", "ui", "film", "worlds", "sound", "maker", "boarding", "damage", "churches", "tracks", "outskirts", "clothes", "impact", "habits", "alarms", "horns", "drinks", "interface", "themes", "deco", "net", "company", "eras", "modes", "edges", "peek", "record", "skills", "rivals", "houses", "core", "regions", "unstuck", "nights", "drops", "garages", "malls", "obstacles", "console"]:
		if only and t not in only.split(",") and t != "start": continue
		var t0 := Time.get_ticks_msec()
		var f := failed
		await call("t_" + t)
		print("%s  %-9s %5d ms" % ["ok  " if failed == f else "FAIL", t, Time.get_ticks_msec() - t0])
	for d: String in [SaveGame.dir, Custom.dir]:
		for n in DirAccess.get_files_at(d): DirAccess.remove_absolute(d + n)
		DirAccess.remove_absolute(d)
	print("%d checks, %d failed" % [checks, failed])
	get_tree().quit(mini(failed, 100))

## Every number has a description and keeps to its limits; a changed file reaches everything that holds a value.
func t_balance() -> void:
	var schema: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://balance/schema.json"))
	var bad := []
	var n := [0]
	var fits := func(v: Variant, col: Array, where: String) -> void:
		for q: Variant in (v if v is Array else v.values() if v is Dictionary else [v]):
			n[0] += 1
			if not (q is int or q is float) or q < col[2] or q > col[3]: bad.append([where, q])
	for f in Balance.FILES:
		var all: Dictionary = Balance._file(f)
		for k: String in all:
			var g: Dictionary = schema.groups.get(f + "/" + k, {})
			var where := f + "/" + k
			if g.is_empty(): bad.append(where); continue
			match g.kind:
				"list":
					for c: String in all[k]:
						if g.cols.has(c): fits.call(all[k][c], g.cols[c], where + "/" + c)
						else: bad.append(where + "/" + c)
				"column": for r: String in all[k]: fits.call(all[k][r], g.cols, where + "/" + r)
				"array": for q: Variant in all[k]: fits.call(q, g.cols, where)
				"columns": for r: String in all[k]: fits.call(all[k][r], [r] + g.cols, where)
				"rows": for r: Array in all[k]: for i in r.size(): fits.call(r[i], g.cols[i], where)
				"table", "deep":
					for r: String in all[k]:
						var row: Variant = all[k][r].get("of", all[k][r]) if all[k][r] is Dictionary else all[k][r]
						for c: Variant in (row.keys() if row is Dictionary else range(row.size())):
							if g.cols.has(str(c)): fits.call(row[c], g.cols[str(c)], where + "/" + r + "/" + str(c))
							else: bad.append(where + "/" + r + "/" + str(c))
	for g: String in schema.groups: if Balance._at(g) == null: bad.append(g)
	ok(bad.is_empty() and n[0] > 500, "every balance value is described and within its limits", [n[0], bad.slice(0, 8)])
	var was := Balance.dir
	var at := "user://balance_test/"
	DirAccess.make_dir_recursive_absolute(at)
	for f in Balance.FILES: DirAccess.copy_absolute(was + f + ".json", at + f + ".json")
	var put := func(f: String, from: String, to: String) -> void:
		var t := FileAccess.get_file_as_string(at + f + ".json")
		bad.append(t.count(from)); FileAccess.open(at + f + ".json", FileAccess.WRITE).store_string(t.replace(from, to))
	Balance.dir = at; bad.clear()
	ok(not Balance.look(), "the same files are no news")
	var stamp := Balance.stamp()
	var held: Dictionary = Weapons.LIST.pistol
	put.call("weapons", '"pistol": { "cool": 0.32, "dmg": 22.0', '"pistol": { "cool": 0.32, "dmg": 44.0'); put.call("player", '"run": 5.0', '"run": 6.5'); put.call("player", "[100, 300,", "[50, 300,")
	put.call("vehicles", '"car": 260.0', '"car": 99.0')
	ok(bad == [1, 1, 1, 1] and Balance.look(), "changed files are", bad)
	ok(held.dmg == 44.0 and held.name == "Pistol" and PlayerBody.RUN == 6.5 and Skills.STEPS[0] == 50 and Classic.HP.car == 99.0 and Balance.stamp() != stamp, "tables, numbers and lists follow", [held.dmg, PlayerBody.RUN, Skills.STEPS[0], Classic.HP.car])
	FileAccess.open(at + "weapons.json", FileAccess.WRITE).store_string('{ "weapons": { "pis')
	ok(not Balance.look() and Weapons.LIST.pistol.dmg == 44.0, "half a file changes nothing")
	Balance.dir = was
	ok(Balance.look() and held.dmg == 22.0 and PlayerBody.RUN == 5.0 and Balance.stamp() == stamp, "and back", [held.dmg, PlayerBody.RUN])
	for f in Balance.FILES: DirAccess.remove_absolute(at + f + ".json")
	DirAccess.remove_absolute(at)
	ok(FileAccess.get_file_as_string("res://export_presets.cfg").count("balance/*.json") == 4, "all four exports ship the balance files")

## Developer mode writes down what a sitting was like, for the balance editor.
func t_measure() -> void:
	await fresh()
	Measure.leave(); Measure.dir = "user://measured_test"
	run(1.0)
	Game.money += 120; Game.money -= 20
	Game.jobs.job = { "kind": "parcel", "steps": [], "reward": 90 }; Game.jobs.state = "active"
	for i in 12: Measure.update(1.0)
	Measure.job(Game.jobs.job, 90, true); Game.jobs.state = "idle"
	Measure.gun("pistol", "shots"); Measure.gun("pistol", "hits"); Measure.end("arrest")
	Measure.leave()
	var l := DirAccess.get_files_at(Measure.dir)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Measure.dir + "/" + l[0])) if l else {}
	ok(l.size() == 1 and d.earned == { "tests": 120.0 } and d.spent == { "tests": 20.0 } and d.secs > 12.0, "money with where it came from", [l, d.get("earned"), d.get("spent"), d.get("secs")])
	ok(d.jobs.parcel.done == 1.0 and d.jobs.parcel.secs == 12.0 and d.guns.pistol == { "shots": 1.0, "hits": 1.0 } and d.ends.arrest == 1.0, "jobs, weapons, arrests", d.jobs)
	for f in l: DirAccess.remove_absolute(Measure.dir + "/" + f)
	DirAccess.remove_absolute(Measure.dir); Measure.dir = ""; Game.money = 0
	Measure.update(1.0); Game.money = 50; Game.money = 0
	ok(Measure._s.is_empty(), "and nobody else is measured")

## Whoever writes the story sees it in the running game: a scene, or the mission itself.
func t_rehearsal() -> void:
	await fresh()
	main.veil.off = true
	ok(not Rehearsal.look(), "nothing new")
	var was := Rehearsal.ask
	Rehearsal.ask = "user://ask_test.txt"; Rehearsal._asked = " "
	var put := func(q: Dictionary) -> void: var f := FileAccess.open(Rehearsal.ask, FileAccess.WRITE); f.store_string(JSON.stringify(q)); f.close()
	put.call({ "at": 1, "do": "pages", "mission": "legend", "part": "at", "n": 0 })
	Rehearsal.give(Rehearsal.asked())
	ok(main.pages.visible and Rehearsal.asked().is_empty(), "a scene, once")
	main.pages.stop(false)
	put.call({ "at": 2, "do": "play", "mission": "legend" })
	Rehearsal.give(Rehearsal.asked())
	ok(Game.jobs.state == "active" and Game.jobs.job.mission.id == "legend" and Game.story.done.has("total_loss"), "a mission, with what it needs")
	main.pages.stop(false); Game.story.clear(); Game.jobs._end(); Game.story.forget()
	DirAccess.remove_absolute(Rehearsal.ask); Rehearsal.ask = was

func run(secs: float, input: Intent = null, until := Callable()) -> bool:
	for i in int(secs * 30):
		main.advance(1.0 / 30.0, input if input else none)
		if until.is_valid() and until.call(): return true
	return false
func fresh(options := {}) -> void:
	if main.world.map == null or main.world.package.path.get_file() != "test-town.fmap": await main.world.load_map("res://maps/test-town.fmap")
	options.merge({ "seed": 5 })
	main.start(options)
	main.menu.visible = false
func pt(p: PlayerBody) -> Vector2: return Vector2(p.x, p.y)

# ---------- in company ----------
func t_net() -> void:
	var p := Game.player
	var me := Others.myself(3, false)
	var c := Game.new_car("van", 3.0, 4.0, 0.5, 1.2, 0x336699, -9)
	c.dents = 21; c.siren = true; me.car = [Others.vehicle(c)]; me.x = 812.25; me.yaw = -2.5; me.vx = -31.4
	var b := Packets.write(Packets.STATE, { "list": [me] })
	var d := Packets.read(b)
	ok(b.size() < 110, "small enough to send twenty times a second", b.size())
	ok(d.kind == Packets.STATE and d.list[0].slot == 3 and d.list[0].x == 812.25 and absf(d.list[0].yaw + 2.5) < 0.001 and absf(d.list[0].vx + 31.4) < 0.01 and d.list[0].car[0].dents == 21, "where one is survives the wire", d)
	var o := Others.new()
	o.peer(3).here = true; o.peer(3).name = "Kim"
	o.take(d.list[0]); o.update(0.03)
	ok(o.cars().size() == 1 and o.cars()[0].type == "van" and o.cars()[0].siren and o.owner(o.cars()[0]).name == "Kim", "a van with a siren comes out")
	d = Packets.read(Packets.write(Packets.CHAT, { "from": 1, "to": 255, "text": "Größe\n[b]x[/b]\u202e 你好" }))
	ok(d.text == "Größe[b]x[/b] 你好", "text without line breaks and tricks", d)
	ok(Packets.read(Packets.write(Packets.CHAT, { "text": "ä".repeat(400) })).text.length() == 160, "no longer than allowed")
	# Whatever arrives, nothing falls over, and what is not whole is not taken.
	for i in range(1, b.size()): if Packets.read(b.slice(0, i)): ok(false, "a part of a message is none", i); break
	ok(Packets.read(b + PackedByteArray([0])).is_empty() and Packets.read(PackedByteArray()).is_empty() and Packets.read(PackedByteArray([200, 1])).is_empty(), "nor one with something behind it")
	var nan_ := StreamPeerBuffer.new(); nan_.put_u8(Packets.WELCOME)
	var w := Packets.write(Packets.LEFT, { "id": 1, "x": 1.0, "car": [] }); w.encode_float(5, NAN)
	ok(Packets.read(w).is_empty(), "no place that is no number")
	seed(4)
	for i in 4000:
		var r := PackedByteArray([randi_range(1, Packets.DID + 1)])
		for k in randi_range(0, 120): r.append(randi() % 256)
		var q := Packets.read(r)
		if q.get("kind", 0) == Packets.STATE: for s: Dictionary in q.list: o.take(s)
		elif q.get("kind", 0) == Packets.LEFT: for s: Dictionary in q.car: Others.build(s, -8)
	o.update(0.03)
	# The menu, without Steam and with it.
	await fresh()
	p = Game.player
	Wire.use(null)
	if not Engine.has_singleton("Steam"):
		main.menu._go("party")
		ok(main.menu._rows.any(func(r: Dictionary) -> bool: return str(r.get("tip", "")).contains("WITHOUT STEAM")), "says that there is no Steam", main.menu._rows)
	var steam := FakeSteam.new(1)
	Wire.use(steam); main.wire = null
	main.menu.party = true; main.menu._root("create"); ok(main.menu.party, "a world for others stays one while the address is looked up")
	main.menu._root(); ok(not main.menu.party, "but not for whoever turns back")
	main.open_session()
	main.wire.poll(0.1); await get_tree().process_frame; await get_tree().process_frame
	ok(Game.session != null and main.wire.lobby == 77, "a session is open")
	ok(Game.session._cars.size() == Game.save._origin.size(), "every parked vehicle has a number")
	var hour := Game.world.hour
	main._action("pause"); ok(not Game.paused, "nobody stops the time of the others")
	# A guest who talks too much.
	var said: Array[String] = []
	Game.session.said.connect(func(s: int, t: String, _to: int) -> void: if s == 1: said.append(t))
	steam._in = [1, 2]
	Game.session._got(2, Packets.write(Packets.HELLO, { "protocol": Packets.PROTOCOL + 1, "version": Session.version() }))
	ok(Game.session.guests.is_empty(), "another version stays outside")
	Game.session._got(2, Packets.write(Packets.HELLO, { "protocol": Packets.PROTOCOL, "version": Session.version() }))
	Game.session._got(2, Packets.write(Packets.READY))
	for i in 9: Game.session._got(2, Packets.write(Packets.CHAT, { "from": 0, "to": 255, "text": "Line %d" % i }))
	ok(said.size() == Session.TALK[0], "five lines and then a rest", said)
	me.slot = 5; me.x = p.x + 5.0; me.y = p.y; Game.session._got(2, Packets.write(Packets.STATE, { "list": [me] }))
	ok(Game.session.others.peers[1].states.size() == 1 and not Game.session.others.peers.has(5), "nobody speaks for anyone else")
	var parked: int = Game.parked.size()
	Game.session._got(2, Packets.write(Packets.TOOK, { "id": 123456789 })); ok(Game.parked.size() == parked, "nor takes what is not there")
	run(0.2)
	# Every job from the first step to the last, with a guest who is always where they should be.
	var s := Game.session
	s.squad.of = { 0: 1, 1: 1 }; s.squad.leads = { 1: 0 }
	Game.classic.set_enabled(true)
	for which: String in Together.JOBS:
		Game.classic.fresh(); Game.classic.police.clear(); Game.jobs._end()
		var had := Game.money
		s.together.offer(which)
		s.together.hear({ "kind": Packets.DID, "slot": 1, "what": Together.YES, "n": 0 }); run(0.6)
		ok(s.together.on(), "%s begins" % which)
		ok(not Game.classic._hunted(Game.new_car("car", p.x, p.y, p.h, 0.0, 0, -13)), "a stranger's car is no target of it")
		var van := Game.new_car("van", p.x, p.y, p.h, 0.0, 0x808080, -12)
		var log_: Array[int] = []
		for i in 1500:
			if not s.together.on(): break
			var step: Dictionary = s.together._step
			if log_.is_empty() or log_[-1] != s.together._i: log_.append(s.together._i)
			var spots: Array = step.spots
			var a: Dictionary = spots[i / 12 % spots.size()]
			var other: Dictionary = spots[mini(1, spots.size() - 1)]
			var walk: bool = step.type in ["switch", "vault"]
			if walk and p.car: p.exit(true)
			elif not walk and p.car == null: p.enter(van)
			if p.car: van.x = a.x; van.y = a.y; van.h = a.h; p.vx = 0.0; p.vy = 0.0
			p.x = a.x; p.y = a.y; p.h = a.h
			var q := Others.myself(1, false); q.x = other.x + (12.0 if step.type == "vault" else 0.0); q.y = other.y; q.h = other.h; q.heat = 0; q.health = 1.0; q.aboard = 0
			if not walk: q.car = [Others.vehicle(van)]
			s.others.take(q)
			if step.type == "switch": s.together.use(); s.together._press(1)
			if step.type == "split": for u: Classic.Unit in s.together._units.duplicate(): Game.classic.others.erase(u)
			if step.type == "chase" and s.together._t > 1.0: s.together._units[0].car.wreck = true
			if step.type == "vault": step.got = maxf(step.get("got", 0.0), step.secs - 2.0)
			Game.classic.health = 100.0; Game.classic.heat = 0.0; Game.classic.police.clear()
			run(0.1)
		ok(not s.together.on() and Game.money > had + Together.JOBS[which].pay * 0.8, "%s ends with money" % which, [log_, Game.money - had, s.together._step])
		if p.car: p.exit(true)
	s.together.stop_all()
	# Anything that keeps to the layout, however senseless, and the game goes on.
	Game.session.squad.leads = { 1: 1 }
	var size := Game.traffic.ped_count()
	for i in 1500:
		var kind := randi_range(Packets.CITY, Packets.DID)
		var what := _senseless(Packets.ALL[kind])
		if what.has("to"): what.to = 0
		Game.session.guests[2].budget = 99.0
		Game.session._got(2, Packets.write(kind, what))
		if i % 30 == 0: run(0.05); Game.classic.fresh(); Game.story.asking = {}
	# Some of it takes people out of the city, as a guest may, and wrecks benches: who sat there (up to half of all) comes back slowly.
	# Those on foot are replaced at once, so well over a third have to be there.
	var left := Game.traffic.ped_count()
	run(4.0)
	ok(Game.running and left > 0 and Game.traffic.ped_count() > size / 3, "nonsense does no harm", [size, left, Game.traffic.ped_count()])
	Game.session.together.stop_all(); Game.session.squad.of.clear(); Game.session.squad.leads.clear()
	Game.session.shared.leave(1); Game.weapons.fires.clear(); Game.classic.fresh(); Game.classic.downed.clear()
	Game.session.say("/mute player 2"); said.clear(); Game.session._time += 20.0
	Game.session._got(2, Packets.write(Packets.CHAT, { "to": 255, "text": "Still here" })); ok(said.is_empty(), "who is muted is not heard")
	main.menu._go("party"); ok(main.menu._rows.any(func(r: Dictionary) -> bool: return r.label == "PLAYER 2"), "the menu lists who is there")
	Game.session.say("/kick player 2"); ok(Game.session.guests.is_empty() and Game.session.banned.has(2), "and the host sends them away")
	Game.session._got(2, Packets.write(Packets.HELLO, { "protocol": Packets.PROTOCOL, "version": Session.version() })); ok(Game.session.guests.is_empty(), "for good")
	main.end_session(); ok(Game.session == null and Game.running, "the city stays")
	var told := "\n".join(NetLog.tail)
	ok("player ..0002 gets slot 1" in told and "leaves lobby 77" in told and "Still here" not in told and "Player 2" not in told, "logged, without names and words", told.right(1500))
	Wire.use(null); main.wire = null; main.menu.visible = false
func _senseless(layout: Array) -> Dictionary:
	var d := {}
	for f: Array in layout:
		if f[1] is Array: d[f[0]] = range(randi_range(0, mini(8, f[1][1]))).map(func(_i: int) -> Dictionary: return _senseless(f[1][0])); continue
		match f[1]:
			"raw": var r := PackedByteArray([0xf7]); r.resize(randi_range(1, 300)); d[f[0]] = r
			"f32": d[f[0]] = randf_range(-600.0, 600.0) if randf() < 0.9 else randf_range(-9e4, 9e4)
			"unit": d[f[0]] = randf()
			"turn", "cm": d[f[0]] = randf_range(-4.0, 4.0) if randf() < 0.8 else randf_range(-327.0, 327.0)
			"u8": d[f[0]] = randi() % 8 if randf() < 0.8 else randi() % 256
			"u16", "u32", "i32": d[f[0]] = randi_range(0, 9000)
			_: d[f[0]] = ["", "Bank", "%s", "a|b|c"].pick_random()
	return d
## Two whole games against each other, with delay and losses.
func t_company() -> void:
	var pids := ["host", "guest"].map(func(r: String) -> int: return OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "res://tests/two.tscn", "--", r]))
	var end := Time.get_ticks_msec() + 95000
	while pids.any(func(q: int) -> bool: return OS.is_process_running(q)) and Time.get_ticks_msec() < end: await get_tree().create_timer(0.3).timeout
	for i in 2:
		if OS.is_process_running(pids[i]): OS.kill(pids[i])
		ok(OS.get_process_exit_code(pids[i]) == 0, "the %s is content" % ["host", "guest"][i], "godot --headless --path godot res://tests/two.tscn -- host, and guest, say why")

# ---------- data ----------
func t_eras() -> void:
	var menu: Node = main.menu
	var has := func(label: String) -> bool: return menu._rows.any(func(r: Dictionary) -> bool: return r.get("label", "") == label)
	Settings.values.dev = false
	menu._new_world()
	ok(not has.call("ERA") and not Era.allowed("2089") and Era.allowed(""), "without developer mode there is nothing of it")
	menu._root(); ok(not has.call("MULTIPLAYER"), "nor of multiplayer")
	menu._go("dev"); ok(has.call("DEVELOPER MODE"), "the switch is with the tools")
	Settings.values.dev = true
	menu._root(); ok(has.call("MULTIPLAYER"), "with it the title has multiplayer")
	menu._new_world(); ok(has.call("ERA") and Era.allowed("2089") and not Era.allowed("1066"), "with it there is")
	var near: int = menu._maps.size()
	menu._step_era(1)
	ok(menu._era == "2089" and menu._maps.all(func(m: Dictionary) -> bool: return m.era == "2089") and menu._maps.size() != near, "cities of that time only", menu._maps)
	# Today stays as it was, to the last bit.
	var mats: Materials = main.world.mats
	var w := Vector2(170, 12)
	var a := Daylight.at(w, 0.2, 0.1, 0, 0, true)
	var b := Daylight.at(w, 0.2, 0.1, 0, 0, true, Era.new())
	ok(a.sky == b.sky and a.fog == b.fog and a.hemi_intensity == b.hemi_intensity and Daylight.at(w, 0.2, 0.1, 0, 0, true, Era.of("2089")).fog != a.fog, "light of today, light of then")
	ok(mats.looks_of(Era.new()) == mats._today and mats.looks_of(Era.of("2089")).get_data() != mats._today.get_data(), "surfaces of today are not touched")
	for k: String in Era.of("2089").surfaces(): if not mats.table.has(k): ok(false, "a surface nobody knows", k)
	var maker: MapMaker = menu.maker
	var c: Dictionary = MapMaker.cities().filter(func(q: Dictionary) -> bool: return q.id == "karlsruhe")[0].duplicate()
	c.half = 150
	maker.era = Era.TODAY
	var now := await maker.make_city(c)
	maker.era = "2089"
	var then := await maker.make_city(c)
	maker.era = "nocturne"
	var dark := await maker.make_city(c)
	maker.era = Era.TODAY
	var n := MapPackage.new()
	ok(n.open(dark) and "era_wall" in n.manifest.materials, "towers in the painted city", [dark, maker.error])
	var lamps: int = n.json("objects.json").lamps.size(); n.close()
	var p := MapPackage.new()
	var q := MapPackage.new()
	ok(p.open(now) and q.open(then) and not p.manifest.has("era") and q.manifest.era == "2089" and now != then, "a package for each time", [now, then, maker.error])
	ok("era_cyan" in q.manifest.materials and not p.manifest.materials.any(func(n: String) -> bool: return n.begins_with("era_")), "light strips then, none today")
	ok(lamps > p.json("objects.json").lamps.size(), "more street lamps in the painted one", lamps)
	p.close(); q.close()
	# A bridge of four ways next to each other, two of them for cars and one for trams: no river shows between them.
	var z: Dictionary = MapMaker.cities().filter(func(q: Dictionary) -> bool: return q.id == "zurich")[0].duplicate()
	z.lon += 117.0 / (111320.0 * cos(deg_to_rad(z.lat))); z.lat += 489.0 / 110574.0; z.half = 70
	await main.play(await maker.make_city(z), { "seed": 5 })
	var holes := []
	for x: int in [-5, 0, 5, 10]: for k in 90:
		var y := -11.0 + k * 0.2 - x * 0.1
		if Game.map.wet(x, y) != 2: holes.append([x, y])
	ok(holes.is_empty(), "a wide bridge is one surface", holes.slice(0, 5))
	ok(not "era_stone" in main.world.package.manifest.materials, "no pillars on it today")
	maker.era = "nocturne"
	ok(n.open(await maker.make_city(z)) and "era_stone" in n.manifest.materials, "arches, pillars and guardians in Nocturne"); n.close()
	maker.era = Era.TODAY
	await main.play(then, { "seed": 5 })
	ok(Era.now.id == "2089" and mats.era == "2089" and main.world.night >= 0.25 and Game.running, "played there")
	# The painted one: its surfaces, its settings on F6, and what they do.
	var built := Era.now
	Era.now = Era.of("nocturne"); main.world.apply_lighting()
	for k: String in Era.now.surfaces(): if not mats.table.has(k): ok(false, "a surface nobody knows", k)
	ok(Era.now.paint().size() > 5 and built.paint().is_empty() and Era.new().paint().is_empty(), "one city is painted, the others are built")
	for k: String in Settings.PAINTED: if k != "deco_style": ok(Settings.RANGES[k][0] <= Settings.PAINTED[k] and Settings.RANGES[k][1] >= Settings.PAINTED[k], "within its range: " + k)
	var f6 := InputEventKey.new(); f6.keycode = KEY_F6; f6.pressed = true
	menu.visible = false
	main._unhandled_input(f6)
	ok(menu.painting() and not main._inked, "F6 there: the paint")
	var haze: Color = main.world.env.fog_light_color
	Settings.put("paint_far", 100)
	ok(main.world.env.fog_light_color.r > haze.r, "more of the sky in the distance")
	# Two more hands that paint it: in developer mode only.
	var dev: bool = Settings.values.dev
	Settings.values.dev = true
	for i in 2:
		Settings.put("deco_style", ["plate", "gouache"][i])
		ok(main.world.deco_style() == i + 1 and main.world._deco.x == i + 1 and main.world.lights.crisp and main.screen.material.get_shader_parameter("plate") == i + 1, "drawn another way", i)
	Era.now = built; ok(main.world.deco_style() == 0, "gouache nowhere else")
	Settings.put("deco_style", "plate"); ok(main.world.deco_style() == 1 and main.world._deco.x == 1, "a plate of any city")
	Era.now = Era.of("nocturne")
	Settings.values.dev = false; main.world.apply_lighting()
	ok(main.world.deco_style() == 0, "not without developer mode")
	Settings.values.dev = true; Settings.put("deco_style", "city"); Settings.values.dev = dev
	ok(main.world._deco.x == 0 and not main.world.lights.crisp, "and back")
	ok(mats.surface.solid.get_shader_parameter("deco") == null, "no painted walls in memory elsewhere")
	mats.set_era(Era.now)
	ok(mats.surface.solid.get_shader_parameter("deco") is TextureLayered and mats.surface.solid.get_shader_parameter("deco").get_layers() == 8, "six walls, their tops and their feet")
	mats.set_era(built)
	var signs := ShopSigns.new(mats)
	signs.build([{ "x": 0.0, "y": 0.0, "h": 0.0, "nx": 1.0, "ny": 0.0, "word": "CAFE" }], [])
	ok(signs.list[0].style == ShopSigns.NEON_BOARD and signs.list[0].board.get_luminance() < 0.05, "black boxes with tubes for signs")
	signs.free()
	# Its vehicles stand in the pools of today's, and go again.
	var cars: TrafficView = main.view
	var sedan: MultiMesh = cars.get_node("body_sedan").multimesh
	var today := sedan.mesh
	cars.set_country("DE")
	ok(sedan.mesh != today and cars._deco, "long bonnets in Nocturne")
	ok(cars._todays.size() > 40 and cars._todays.keys().all(func(m: MultiMesh) -> bool: return m.mesh and m.mesh != cars._todays[m]), "near and far", cars._todays.size())
	ok(Era.now.car_colours().size() == Game.CAR_COLORS.size() and Era.now.car_colour(Game.CAR_COLORS[0]) == 0x151518, "ten colours, black above all")
	# The city goes on beyond its border, and an airship does the work of the helicopter.
	var far: Outskirts = main.world.outskirts
	far.build(Game.map, main.world.half)
	var rows: Array = far.get_children().filter(func(o: Node) -> bool: return o is Skyline)
	ok(rows.size() == 1 and rows[0].count > 200 and rows[0].get_child_count() == Skyline.KINDS.size(), "towers on the horizon", rows[0].count if rows else 0)
	var hs := Game.helis
	var k := Game.classic
	var me := Game.player
	hs.clear(); k.set_enabled(true); k.heat = 0.0
	run(3.0)
	ok(hs.ship != null and hs.hunter == null and Helis.is_ship(hs.ship.car) and hs.ship.car.h > me.h + 40.0, "an airship on its rounds")
	var it: CarBody = hs.ship.car if hs.ship else null
	Game.feats.active.skin = true
	run(60.0, null, func() -> bool: k.heat = 4.5; k.police.clear(); k.health = 100.0; return hs.hunter != null and hs.hunter.saw and it.h < me.h + 50.0)
	ok(hs.hunter != null and hs.hunter.car == it and hs.hunter.saw, "the same one comes at heat 4", [it.h - me.h, Vector2(it.x - me.x, it.y - me.y).length()])
	var through := 0
	for i in 20: run(0.5, null, func() -> bool: k.heat = 4.5; k.police.clear(); return false); through += int(Helis.top(it.x, it.y) > it.h)
	ok(through == 0 and it.h > me.h + 15.0, "over the roofs, not through them", through)
	k.heat = 0.0
	run(40.0, null, func() -> bool: return hs.hunter == null)
	ok(hs.ship != null and hs.ship.car == it, "and goes back to its rounds")
	run(30.0, null, func() -> bool: k.heat = 4.5; k.police.clear(); return hs.hunter != null)
	if hs.hunter:
		k.damage(it, 1e4, "shot")
		run(45.0, null, func() -> bool: return it.wreck and hs.falling.is_empty())
		ok(it.wreck and hs.falling.is_empty() and it.L < 12.0 and hs.ship == null, "shot down it burns and only the cabin is left", [it.wreck, it.L, it.h])
	Game.feats.restore(); k.heat = 0.0; hs.clear()
	ok(not Intro._between().is_empty() or Intro.flight(Vector2(me.x, me.y), me.h).is_empty(), "a flight between towers, where there are any")
	Era.now = built; cars.set_country("DE"); far.build(Game.map, main.world.half)
	ok(far.get_children().all(func(o: Node) -> bool: return not o is Skyline or o.is_queued_for_deletion()) and not Helis.by_ship(), "none of it elsewhere")
	ok(sedan.mesh == today and not cars._deco and built.car_colour(0x123456) == 0x123456, "today's elsewhere")
	Era.now = Era.of("nocturne")
	menu._reset_paint(); ok(Settings.painted() == Settings.PAINTED.values(), "and all as it was")
	main._unhandled_input(f6); ok(not menu.visible, "F6 again: back to the game")
	var beams: Searchlights = main.world.beams
	beams.set_up(Vector2(Game.player.x, Game.player.y), Game.map, main.world.half); beams.step(0.1, 1.0, 0.0)
	var way := beams._heads[0].basis.y if beams.count else Vector3.ZERO
	beams.step(4.0, 1.0, 0.0)
	ok(beams.count >= 3 and beams.strength > 0.5 and way.y > 0.5 and beams._heads[0].basis.y.distance_to(way) > 0.02, "searchlights round the start, slowly on the move", beams.count)
	beams.step(0.0, 0.0, 0.0); ok(not beams.visible, "off by day")
	Era.now = built; main.world.apply_lighting()
	beams.set_up(Vector2.ZERO, Game.map, main.world.half); ok(beams.count == 0, "none in any other time")
	main.advance(0.1, none)
	var id := SaveGame.create("Neon", { "id": then.get_file().get_basename(), "title": "K", "half": 150.0, "era": "2089" })
	ok(SaveGame.read(id)[0].get("era") == "2089" and not SaveGame.read(SaveGame.create("Now", { "id": "test-town", "title": "T", "half": 150.0, "era": "" }))[0].has("era"), "a world remembers its time")
	Settings.values.dev = false
	Game.running = false
	await main.play_world(id)
	ok(not Game.running and menu._note != "", "and is not opened without developer mode")
	await main.world.load_map(MapPackage.find("test-town"))
	ok(Era.now.id == Era.TODAY and mats.era == Era.TODAY, "back to today")
	for f: String in [now, then, dark]: if f: DirAccess.remove_absolute(f)
	menu._new_world(); menu.visible = false
func t_packages() -> void:
	var l := MapPackage.list()
	ok(l.size() >= 2, "packages found", l)
	ok(MapPackage.find("test-town") != "" and MapPackage.find("nowhere") == "", "find by id")
	var m := FileAccess.open("user://broken.fmap", FileAccess.WRITE)
	m.store_string("not a zip"); m.close()
	ok(not MapPackage.new().open("user://broken.fmap"), "a broken package is refused")
	DirAccess.remove_absolute("user://broken.fmap")
	# The large Stuttgart once shipped two days older than the small one.
	var kinds := func(id: String) -> Array:
		var p := MapPackage.new(); p.open(MapPackage.find(id))
		return p.manifest.materials.filter(func(k: String) -> bool: return not k.begins_with("neon_"))
	var large: Array = kinds.call("stuttgart")
	var gone: Array = kinds.call("stuttgart-small").filter(func(k: String) -> bool: return k not in large)
	ok(large.size() > 50 and gone.is_empty(), "both Stuttgarts come from the same generator", gone)
func t_daylight() -> void:
	var noon := Daylight.sun_position(48.8, 12.0, 172)
	ok(absf(noon.x - 180.0) < 0.5 and absf(noon.y - 64.6) < 0.5, "midsummer noon", noon)
	var t := Daylight.sun_times(48.8, 172)
	ok(t.y - t.x > 15.9 and t.y - t.x < 16.4, "longest day", t)
	ok(Daylight.sun_position(48.8, 6.0, 172).x < 90.0, "sun in the east in the morning")
	ok(Daylight.at(Vector2(180, -20), 0, 0, 0, 0).night == 1.0 and Daylight.at(Vector2(180, 40), 0, 0, 0, 0).night == 0.0, "night and day")
	ok(Daylight.clock_text(23.999) == "00:00" and Daylight.clock_text(7.5) == "07:30", "clock text")
	await fresh()
	var w: World = main.world
	for q: Array in [[24, 1.0], [6, 4.0], [120, 0.2], [0, 0.0]]:
		Settings.put("day_minutes", q[0]); w.set_hour(10.0); run(6.0)
		ok(absf((w.hour - 10.0) * 60.0 - 6.0 * q[1]) < 0.15, "a day of %d minutes" % q[0], w.hour)
	Settings.put("day_minutes", 24)
	var day := w.day
	Settings.put("real_time", true)
	ok(absf(angle_difference(w.hour / 24.0 * TAU, World.system_hour() / 24.0 * TAU)) < 0.01, "the clock of the computer", w.hour)
	w.animate_to(w.hour + 5.0); w.pass_time(3.0); w.set_hour(4.0); run(0.2)
	ok(absf(angle_difference(w.hour / 24.0 * TAU, World.system_hour() / 24.0 * TAU)) < 0.01, "nothing else turns it", w.hour)
	Game.places._sleep(0.0)
	ok(w.day > day and Game.places.beds().size() == 1, "sleep still ends the day", w.day)
	main.menu._go("game")
	ok(main.menu._rows.filter(func(r: Dictionary) -> bool: return r.get("off", false)).size() >= 2, "no other clock to set in the menu")
	main.menu.visible = false
	Settings.put("real_time", false); w.day = 1; w.set_hour(23.9); w.pass_time(0.5)
	ok(w.day == 2 and absf(w.hour - 0.4) < 0.01, "a bus past midnight", [w.day, w.hour])
func t_weather() -> void:
	var w := Weather.new()
	w.set_preset("storm")
	for i in 600: w.step(0.1, 172, 0.5)
	ok(w.wet == 1.0 and w.puddles > 0.1 and w.soak() < 0.2, "rain makes puddles", w.puddles)
	for i in 1500: w.step(0.1, 172, 0.5)
	ok(w.soak() == 1.0, "long rain makes a sheet of them", w.puddles)
	w.set_preset("clear")
	for i in 6000: w.step(0.1, 172, 1.0)
	ok(w.puddles == 0.0 and w.wet == 0.0, "the ground dries", [w.wet, w.puddles])
	w.set_preset("blizzard")
	for i in 700: w.step(0.1, 10, 0.0)
	ok(w.cover > 0.95, "snow settles in about a minute", w.cover)
	# Without the sun nothing dries and nothing thaws: not under clouds, not in fog, not at night.
	for q: Array in [["overcast", 1.0], ["fog", 1.0], ["clear", 0.0]]:
		w.set_preset(q[0]); w.wet = 0.8; w.puddles = 0.5; w.cover = 0.6
		for i in 6000: w.step(0.1, 10, q[1])
		ok([w.wet, w.puddles, w.cover] == [0.8, 0.5, 0.6], "the ground stays as it is: " + q[0], [w.wet, w.puddles, w.cover])
	w.set_preset("wet"); w.step(0.1, 172, 1.0); ok(w.wet == 1.0 and w.soak() > 0.5 and w.cover == 0.0 and w.rain == 0.0 and w.label() == "overcast, wet", "clouds over wet streets", w.label())
	w.set_preset("snowy"); w.step(0.1, 172, 1.0); ok(w.wet == 0.0 and w.cover == 1.0 and w.snow == 0.0 and w.label() == "overcast, snowy", "clouds over snow", w.label())
	w.set_preset("overcast"); w.step(0.1, 172, 1.0); ok(w.wet + w.cover + w.puddles == 0.0 and w.label() == "overcast", "clouds over dry streets", w.label())
	ok(Weather.CHOICES.all(func(c: Array) -> bool: return c[0] in Weather.ORDER) and Weather.CHOICES.size() == Weather.ORDER.size(), "all of them in the menus")
	var noon := Vector2(180, 60); ok(Daylight.at(noon, 0, 0.12, 0, 0, true, null, 1.0).sun_intensity < 0.25 * Daylight.at(noon, 0, 0, 0, 0, true).sun_intensity and Daylight.at(noon, 0, 0.12, 0, 0, true, null, 1.0).dark < 0.15, "no sun under clouds, and no lamps at noon")
	w.xmas = true; w.set_preset("cycle")
	var rained := false
	for i in 20000: w.step(0.1, 358, 0.5); rained = rained or w.state in ["rain", "storm"]
	ok(not rained and w.cover >= 0.8, "Christmas: never rain, snow stays")

## Rain and snow send only the drops that fall, and the layer for the light of lamps only where there are lamps.
func t_drops() -> void:
	await fresh()
	var w: World = main.world
	var sent := func(o: MeshInstance3D) -> int: return (1 + o.get_children().filter(func(q: Node3D) -> bool: return q.visible).size()) if o.visible else 0
	var seen := []
	for q: Array in [["clear", 0], ["rain", 0], ["storm", 0], ["snow", 1], ["blizzard", 1]]: w.weather.set_preset(q[0]); w._update_drops(0.1); seen.append(sent.call([w._rain, w._snow][q[1]]))
	ok(seen == [0, 4, 8, 6, 8], "no more drops than fall", seen)
	var n := 0
	for o: MeshInstance3D in [w._rain] + w._rain.get_children(): n += o.mesh.surface_get_array_len(0) / 4
	ok(n == (26000 if Settings.light else 72000), "and none is lost", n)
	if w._sparks:
		var was := [w.night, w.lights._standing, w.lights._close, w.lights.extra]
		w.weather.set_preset("storm"); w.night = 1.0
		w.lights._standing = w.lights._standing.duplicate(); w.lights._standing.clear(); w.lights._close = w.lights._close.duplicate(); w.lights._close.clear(); w.lights.extra = w.lights.extra.duplicate(); w.lights.extra.clear()
		w._update_drops(0.1); ok(w._rain.visible and not w._sparks[0].visible, "no lamps, no second layer")
		w.night = was[0]; w.lights._standing = was[1]; w.lights._close = was[2]; w.lights.extra = was[3]
	w.weather.set_preset("clear"); w._update_drops(0.1)
# ---------- maps ----------
func t_small() -> void:
	var raw := FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://").path_join("../web/osm-files/map.osm.gz")).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var gen: RefCounted = ClassDB.instantiate("OsmGenerator")
	var place := { "lat": 48.778625000000005, "lon": 9.17824, "half": 500, "country": "de", "name": "stuttgart-straight", "title": "Stuttgart", "smooth": 0.0, "merged_junctions": 0, "clean_streets": 0, "lifts": 0, "more_stairs": 0, "earthworks": 0, "ridged_roofs": 0, "road_tunnels": 0, "rail_tunnels": 0, "joined_buildings": 0, "curbstones": 0, "adverts": 0, "hydrants": 0, "street_objects": 0, "scenery": 0, "works": 0, "road_boards": 0, "guard_rails": 0, "turn_lanes": 0, "highways": 0, "churches": 0, "subways": 0, "building_tags": 0 }
	gen.begin(place, raw, {})
	while gen.step(): pass
	var path := MapMaker.DIR + "stuttgart-straight.fmap"
	ok(not MapMaker._store(gen.take(), path).has("error"), "a large map from a file")
	DirAccess.remove_absolute(path)
	# Slopes beside a railway ramp, and a roof over a track that has no height of its own.
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../web/tests/fixtures/synthetic.json")))
	var ids: Array = []
	for q: Vector2 in [Vector2(-200, -268), Vector2(-180, -268), Vector2(-180, -252), Vector2(-200, -252)]:
		ids.append(990000 + ids.size())
		d.elements.append({ "type": "node", "id": ids.back(), "lat": 48.137 + q.y * 8.99337e-6, "lon": 11.575 + q.x * 1.343588e-5 })
	d.elements.append({ "type": "way", "id": 990010, "nodes": ids + [ids[0]], "tags": { "building": "roof" } })
	gen = ClassDB.instantiate("OsmGenerator")
	gen.begin({ "lat": 48.137, "lon": 11.575, "half": 300, "country": "de", "name": "slopes", "title": "Slopes" }, JSON.stringify(d).to_utf8_buffer(), {})
	while gen.step(): pass
	path = MapMaker.DIR + "slopes.fmap"
	ok(not MapMaker._store(gen.take(), path).has("error"), "a map with a ramp")
	await main.world.load_map(path)
	var m: OsmMap = main.world.map
	var side := [4.0, 6.0, 8.0, 10.0, 14.0, 20.0].map(func(o: float) -> float: return m.height(150.0, -264.0 - o, 50.0, 1.0))
	ok(side[0] > 3.0 and side[1] > side[2] and side[2] > side[3] and side[3] > 0.5 and side[5] < 0.1, "a slope beside the ramp", side)
	ok(absf(m.height(-190.0, -256.0, 50.0, 1.0) - 8.0) < 0.4, "the roof is clear of the wire", m.height(-190.0, -256.0, 50.0, 1.0))
	DirAccess.remove_absolute(path)
	# Two streets with two carriageways each: four nodes on the map, one crossing in the game.
	var cross: Array = [[-90, -6, {}], [-6, -6, {}], [6, -6, {}], [90, -6, {}], [-90, 6, {}], [-6, 6, {}], [6, 6, {}], [90, 6, {}], [-6, -90, {}], [6, -90, {}], [-6, 90, {}], [6, 90, {}]]
	var el: Array = []
	for i in cross.size(): el.append({ "type": "node", "id": i + 1, "lat": 48.137 + cross[i][1] * 8.99337e-6, "lon": 11.575 + cross[i][0] * 1.343588e-5 })
	var ways := [[1, 2, 3, 4], [8, 7, 6, 5], [11, 6, 2, 9], [10, 3, 7, 12]]
	for i in 4: el.append({ "type": "way", "id": 100 + i, "nodes": ways[i], "tags": { "highway": "secondary", "oneway": "yes", "lanes": "2", "name": "Test" } })
	var turns := func(merged: int) -> Array:
		var gg: RefCounted = ClassDB.instantiate("OsmGenerator")
		gg.begin({ "lat": 48.137, "lon": 11.575, "half": 150, "country": "de", "name": "cross", "title": "Cross", "merged_junctions": merged }, JSON.stringify({ "elements": el }).to_utf8_buffer(), {})
		while gg.step(): pass
		var paths: Array = JSON.parse_string((gg.take().files["traffic.json"] as PackedByteArray).get_string_from_utf8()).paths
		var at := {}; var stuck := 0
		for q: Dictionary in paths: if q.kind != "lane": at[int(q.junction)] = 1; stuck += int((q.next as Array).is_empty())
		return [at.size(), stuck]
	var one: Array = turns.call(1); var four: Array = turns.call(0)
	ok(one[0] == 1 and four[0] == 4 and one[1] == 0, "four nodes make one crossing", [one, four])
	# A crossing: the kerb is lowered there, and the footpath reaches the street.
	el = []
	var spots: Array = [[-90, 0], [0, 0], [90, 0], [0, -14], [0, 14], [0, -40], [0, 40]]
	for i in spots.size(): el.append({ "type": "node", "id": i + 1, "lat": 48.137 + spots[i][1] * 8.99337e-6, "lon": 11.575 + spots[i][0] * 1.343588e-5 })
	el.append({ "type": "way", "id": 100, "nodes": [1, 2, 3], "tags": { "highway": "secondary", "sidewalk": "both", "name": "Test" } })
	el.append({ "type": "way", "id": 101, "nodes": [4, 2, 5], "tags": { "highway": "footway", "footway": "crossing", "crossing": "zebra" } })
	for w: Array in [[102, 4, 6], [103, 5, 7]]: el.append({ "type": "way", "id": w[0], "nodes": [w[1], w[2]], "tags": { "highway": "footway", "footway": "sidewalk" } })
	gen = ClassDB.instantiate("OsmGenerator")
	gen.begin({ "lat": 48.137, "lon": 11.575, "half": 150, "country": "de", "name": "kerbs", "title": "Kerbs" }, JSON.stringify({ "elements": el }).to_utf8_buffer(), {})
	while gen.step(): pass
	path = MapMaker.DIR + "kerbs.fmap"
	ok(not MapMaker._store(gen.take(), path).has("error"), "a map with a crossing")
	await main.world.load_map(path)
	m = main.world.map
	var kerb := [0.0, 25.0].map(func(x: float) -> float: return m.height(x, 4.0, 5.0, 1.0))
	ok(kerb[1] > 0.12 and kerb[0] < kerb[1] - 0.02, "the kerb is lowered at a crossing", kerb)
	ok(m.height(0.0, 9.0, 5.0, 1.0) > 0.05 and m.height(25.0, 9.0, 5.0, 1.0) < 0.02, "paving from the crossing to the footpath", [m.height(0.0, 9.0, 5.0, 1.0), m.height(25.0, 9.0, 5.0, 1.0)])
	DirAccess.remove_absolute(path)
	# Waking up in front of a hospital, not in the wall beside the phone.
	await main.world.load_map("res://maps/stuttgart-small.fmap")
	main.start({ "seed": 5 }); main.menu.visible = false
	var bed := Game.places.nearest("clinic")
	var from := Vector2(bed.x, bed.y)
	Game.player.stand(from.x + 30.0, from.y, Game.player.h, 0.0)
	Game.classic.bust("knockout"); run(4.0)
	var q := Game.player
	ok(not Game.classic.frozen() and pt(q).distance_to(from) < 11.0 and Jobs.roomy(Game.map, q.x, q.y, q.h), "waking up at a hospital in Stuttgart", [from, pt(q)])
	ok(Jobs.roomy(Game.map, Game.jobs.booth_front.x, Game.jobs.booth_front.y, Game.jobs.booth_h), "room in front of the phone")
	var roofs := Game.helis.pads
	ok(roofs.size() >= 3 and roofs.all(func(r: Dictionary) -> bool: return Helis.flat(Game.map, r.x, r.y, r.h)), "helicopters on roofs in Stuttgart", roofs)

# ---------- the game ----------
func t_start() -> void:
	await fresh()
	var p := Game.player
	ok(Game.running and p.mode == PlayerBody.FOOT, "starts on foot")
	ok(Game.traffic.vehicle_count() > 10 and Game.traffic.ped_count() > 20, "traffic", [Game.traffic.vehicle_count(), Game.traffic.ped_count()])
	ok(pt(p).distance_to(Game.jobs.booth_at) < 32.0 and not Game.map.blocked(Game.jobs.booth_front.x, Game.jobs.booth_front.y, Game.jobs.booth_h), "booth near the start")
	var starter := main.nearest_vehicle(14.0) as CarBody
	ok(starter != null, "a car next to the start")
	var y := p.y
	var k := Intent.new()
	k.move = Vector2(0, 1); k.run = true; k.face = 0.0; k.snap = true
	run(1.5, k)
	ok(p.y - y > 2.0 and absf(p.yaw) < 0.01, "strafing", [y, p.y, p.yaw])
	p.jump()
	run(0.3)
	ok(p.air and p.h > 1.0, "jump")
	run(1.2)
	ok(not p.air, "landed")
func _goto_car(c: CarBody) -> void:
	var p := Game.player
	for s: float in [1.0, -1.0]:
		var at := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw + s * PI / 2) * (c.W / 2 + 0.7)
		if not Game.map.blocked(at.x, at.y, c.h): p.stand(at.x, at.y, c.h, c.yaw); return
func t_enter() -> void:
	await fresh()
	var p := Game.player
	var c: CarBody = null
	for i in Game.parked.size(): if Game.parked.at(i).starter: c = Game.parked.at(i)
	_goto_car(c)
	main.use()
	ok(p.mode == PlayerBody.CAR and p.car == c and not Game.parked.has(c), "took the starter car")
	var k := Intent.new()
	k.up = true
	run(2.0, k)
	ok(p.speed() > 3.0 or p.bump < 2.0, "drives", p.speed())
	run(6.0, Intent.parked())
	main.use()
	ok(p.mode == PlayerBody.FOOT and Game.parked.has(c), "got out")
	# Out of the traffic.
	var n := Game.traffic.vehicle_count()
	var t: CarBody = null
	for q: CarBody in Game.traffic.vehicles_near(p.x, p.y, 150.0): if q.out <= 0.0 and q.v < 6.0 and (t == null or q.v < t.v): t = q
	if t:
		_goto_car(t)
		main.use()
		ok(p.car != null and Game.traffic.vehicle_count() == n - 1, "took a car out of the traffic", [n, Game.traffic.vehicle_count()])
		ok(Game.classic.heat == 0.0, "an unseen carjack stays unseen", Game.classic.heat)
	else: ok(false, "a slow vehicle in the traffic")
func t_jobs() -> void:
	for kind: String in ["parcel", "car", "run"]:
		await fresh()
		Game.classic.set_enabled(false)
		var p := Game.player
		var j := Game.jobs
		p.stand(j.booth_front.x, j.booth_front.y, j.booth_h, 0.0)
		run(0.2)
		ok(j.near_booth(), "at the booth")
		ok(j.answer(kind) and j.job.kind == kind, "job offered: " + kind)
		if j.state != "active": continue
		var pay: int = j.job.reward
		for i in 6:
			if j.state != "active": break
			var s: Dictionary = j.job.steps[j.job.i]
			if s.car: _goto_car(s.car); main.use()
			elif p.mode == PlayerBody.CAR: p.x = s.x; p.y = s.y; p.h = s.h; p.vx = 0.0; p.vy = 0.0
			else: p.stand(s.x, s.y, s.h, 0.0)
			run(0.2)
		ok(Game.story.rep[Story.ODD[kind]] == 1, "standing rises after " + kind)
		ok(j.done == 1 and Game.money == pay + Game.tally.paid and j.state == "idle", kind + " pays", [j.done, Game.money, pay, j.state])
		ok(p.mode == PlayerBody.FOOT, "on foot after " + kind)
		run(7.0)
		ok(j.state == "ringing", "the phone rings again")
	await fresh()
	Game.classic.set_enabled(false)
	Game.jobs.answer("parcel")
	Game.jobs.job.time = Game.jobs.job.limit
	run(0.1)
	ok(Game.jobs.state == "idle" and Game.money == 0 and Game.story.rep.couriers == -1, "out of time")
func t_combat() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var c: CarBody = null
	for q: CarBody in Game.parked.near(p.x, p.y, 200.0): if q.curb and q.type == "car": c = q; break
	_goto_car(c)
	var away := Vector2(p.x - c.x, p.y - c.y).normalized()
	for d: float in [9.0, 7.0, 5.0, 3.0]:
		var at := Vector2(c.x, c.y) + away * d
		if not Game.map.blocked(at.x, at.y, c.h) and Game.map.nav_clear(at.x, at.y, c.x + away.x * 2, c.y + away.y * 2): p.stand(at.x, at.y, c.h, (-away).angle()); break
	for q: CarBody in Game.traffic.vehicles_near(c.x, c.y, 15.0): Game.traffic.remove_vehicle(q)      # nobody rides into the line of fire
	var before := Classic.hp_of(c)
	k.fire()
	ok(k.stats.shots == 1 and c.hp < before, "a shot damages the car", [before, c.hp])
	ok(k.heat > 0.0, "shooting raises heat")
	k.damage(c, 500.0)
	ok(c.burn > 0.0, "burning")
	p.stand(Game.jobs.booth_front.x, Game.jobs.booth_front.y, Game.jobs.booth_h, 0.0)
	run(3.0)
	ok(c.wreck and k.stats.wrecks >= 1, "explodes")
	var q: PedBody = Game.traffic.peds_near(p.x, p.y, 150.0)[0]
	var n := Game.traffic.ped_count()
	k.knockdown(q, q.x - 1, q.y)
	ok(k.downed.size() >= 1 and Game.traffic.ped_count() == n - 1, "someone goes down")
	run(3.0)
	ok(k.downed.any(func(d: Dictionary) -> bool: return d.pool), "comes to rest")
	ok(Game.blood.pools.items.size() >= 1 and Game.blood.splats.items.size() >= 2, "stains", [Game.blood.pools.items.size(), Game.blood.splats.items.size()])
	ok(Game.fx.particles._until > Game.fx.particles._clock and Game.fx._fire_lights[0].visible, "the wreck burns and smokes")
	k.downed[0].t = Classic.BODY_LIFE
	var lying := k.downed.size()
	run(1.5)
	ok(k.downed.size() < lying, "and fades")
	k.hurt_player(500.0)
	ok(k.frozen() and k.stats.knockouts == 1, "knocked out")
	run(3.0)
	var bed := Game.places.nearest("clinic")
	ok(not k.frozen() and k.health == 100.0 and pt(p).distance_to(Vector2(bed.x, bed.y)) < 11.0, "back from the hospital")
func t_medics() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var m := Game.medics
	var fell := func() -> void:
		var q: PedBody = null
		for o: PedBody in Game.traffic.peds_near(p.x, p.y, 200.0): if q == null or Vector2(o.x, o.y).distance_to(pt(p)) < Vector2(q.x, q.y).distance_to(pt(p)): q = o
		k.knockdown(q, q.x - 1.0, q.y)
	Medics.chance = 1.0
	fell.call(); run(4.5)
	ok(m.teams.is_empty(), "no ambulance before five seconds")
	run(1.0)
	ok(m.teams.size() == 1 and m.teams[0].van.car.ambulance, "an ambulance sets off")
	if m.teams.is_empty(): return
	var team := m.teams[0]
	var van := team.van.car
	var seen := {}
	var lost := 0
	# All their time limits together: in a traffic jam the way out alone may take the full 90 s.
	for i in 400:
		run(1.0); k.health = 100.0
		var before := seen.size()
		seen[team.phase] = true
		if team.phase == "walk" and before != seen.size():
			# Another death right after they arrived. Only this one calls: later accidents may rightly bring a team.
			fell.call(); Medics.chance = 0.0
			ok(not m._calls.is_empty() and m.quiet_until > Game.now + Medics.WAIT, "the next death falls into the quiet time")
		# A crash on the way there, or 45 s in a jam and they turn back: nobody arrived, so the next death brings another one.
		if m.teams.is_empty() and (van.wreck or seen.has("leave")) and not seen.has("walk") and lost < 3:
			lost += 1; seen.clear(); fell.call(); run(5.5)
			if m.teams.is_empty(): break
			team = m.teams[0]; van = team.van.car
			continue
		if m.teams.is_empty(): break
	ok(seen.has("walk") and seen.has("help") and seen.has("carry") and seen.has("leave"), "they help and take the body along", seen.keys())
	ok(m._next == 3 + lost, "nobody else is sent within half a minute", m._next)
	# Now and then the traffic makes a wreck of the ambulance; that ends their visit too.
	ok(m.teams.is_empty() and (van.wreck or not Game.parked.has(van)) and k.others.all(func(u: Classic.Unit) -> bool: return u.side_of != "medic"), "and drive off", [team.phase, team.t, van.wreck])
	Medics.chance = 0.0
	# On its way the ambulance may have knocked over what other tests look for.
	await main.world.load_map("res://maps/test-town.fmap")
func t_reel() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var walkers: Array = Game.traffic.peds_near(p.x, p.y, 200.0).filter(func(o: PedBody) -> bool: return o.state == 0 and not o.ride and not o.is_santa())
	var q: PedBody = walkers[0]
	var n := Game.traffic.ped_count()
	Game.traffic.set_density(0.0, 0.0)
	# How many blows of a kind someone takes; after each of them they stand again.
	var takes := func(o: PedBody, kind: String, most: int) -> int:
		for i in most:
			if k.blow(o, null, kind, o.x + o.ox - 1.0, o.y + o.oy): return i + 1
			for j in 500:
				k._t += 0.03; k._update_reeling(0.03)
				if k.reeling.is_empty(): break
			if o.is_limp() or not o.is_simulated() or not k.downed.is_empty(): return -i - 1
		return most + 1
	var got: Array = [takes.call(q, "push", 12), takes.call(walkers[1], "punch", 9), takes.call(walkers[2], "bat", 9)]
	print("  pushes, punches, bat: ", got)
	ok(got[0] == 13 and got[1] in [5, 6] and got[2] == 3, "many pushes, a few punches, and twice up again after the bat", got)
	var o: PedBody = walkers[3]
	k.stagger(o, o.x - 1.0, o.y, 9.0)
	var lay := false
	for i in 400:
		k._update_reeling(0.03); lay = lay or not o.on_feet() and o.is_limp()
		if k.reeling.is_empty(): break
	ok(lay and not o.is_limp() and o.is_simulated() and k.downed.is_empty(), "who falls gets up again")
	# Standing it is fists and a kick, on the move a push.
	Game.weapons.current = "fist"
	var ways: Array[int] = []
	for i in 4:
		p.v = 0.0 if i < 3 else 2.0; k._t += 0.5
		Game.weapons._hit(Weapons.LIST.fist); ways.append(p.ped.move)
	p.vx = 0.0
	ok(ways == [1, 2, 7, 6], "right, left, kick, push", ways)
	# Someone armed who takes a hit and stays up does not walk while they reel.
	var u := k.add_gang("harbour", p.x + 6.0, p.y, p.h, 0x333333)
	u.awake = true; k.shot(u, p.x, p.y, 0.5)
	ok(u in k.others and u.officer.on_feet(), "a hit that is not the last one")
	k._update_others(0.03); ok(u.officer.is_limp(), "keeps them busy")
	k.others.erase(u); k._update_reeling(0.03); ok(k.reeling.is_empty(), "nobody left")

## Building sites, level crossings, car parks and the rest of what stands around in a town.
func t_sites() -> void:
	await main.world.load_map(MapPackage.find("musterstadt"))
	main.start({ "seed": 3 })
	var p := Game.player
	ok(Game.world.objects.stairs.any(func(q: Dictionary) -> bool: return q.get("kind", "") == "scaffold"), "a scaffold with stairs")
	# Up the car park, as a driver would.
	p.stand(221.0, -60.0, 0.0, 0.0); p.enter(Game.new_car("car", 221.0, -60.0, 0.0, -PI / 2, 0xffffff, -78))
	var go := Intent.new()
	var top := 0.0
	for q: Vector2 in [Vector2(221, -80), Vector2(218.5, -86.5), Vector2(210, -88), Vector2(160, -88), Vector2(150, -80), Vector2(156, -77)]:
		run(20.0, go, func() -> bool:
			var to := q - pt(p)
			go.steer = clampf(wrapf(to.angle() - p.yaw, -PI, PI) * 2.5, -1.0, 1.0)
			var v := 3.0 if absf(go.steer) == 1.0 else 6.0      # slower where it is tight, or it circles the mark for good
			go.up = p.forward_speed() < v; go.down = p.forward_speed() > v + 1.5
			return to.length() < 3.0)
		top = maxf(top, p.h)
	ok(top > 8.0 and p.h > 8.0 and pt(p).distance_to(Vector2(156, -77)) < 4.0, "onto the top deck", [pt(p), p.h])
	p.exit(true); p.stand(246.0, 90.0, 0.0, 0.0)
	# The barrier comes down before the train does.
	var x: Dictionary = Game.crossings._gates[0]
	# (The next train is 10 to 180 s away, as it happens.)
	ok(run(500.0, null, func() -> bool: return x.shut and x.a == 0.0), "a barrier that shuts", [x.shut, x.a])
	var far := func() -> bool: return Game.traffic.rail_near(251.0, 100.0, 30.0).any(func(c: CarBody) -> bool: return c.type != "tram")
	ok(run(40.0, null, far), "and a train")
	# Terraces, barriers, plots, a wash, a rank.
	var o: Dictionary = Game.world.objects
	ok(o.get("huts", []).size() > 40 and o.get("washes", []).size() == 1 and o.get("ranks", []).size() == 2, "sheds, a wash, two ranks", [o.get("huts", []).size(), o.get("washes", []).size(), o.get("ranks", []).size()])
	var hut: Dictionary = o.huts[0]
	Game.classic.set_enabled(true)
	p.stand(hut.x, hut.y, hut.h, 0.0)
	Game.classic.heat = 1.6; Game.classic.seen = 40.0
	main.use()
	ok(Game.town.hidden(), "into the shed")
	var before := Game.classic.heat
	run(4.0)
	ok(Game.town.hidden() and Game.classic.heat < before - 0.5, "nobody finds them there", Game.classic.heat)
	main.use(); run(0.2)
	ok(not Game.town.hidden() and not Game.map.blocked(p.x, p.y, p.h), "and out again")
	Game.classic.heat = 1.6; Game.classic.seen = 40.0; Game.money = 100
	var w := Game.places.nearest("wash")
	p.enter(Game.new_car("car", w.x, w.y, w.h, w.yaw, 0xffffff, -79))
	Game.places.counter(w); Game.story.choose(0); run(Town.SOAP + 0.5)
	ok(Game.classic.heat < 0.2 and Game.money == 100 - Town.PRICE and not Game.town.washing(), "washed", [Game.classic.heat, Game.money])
	p.exit(true)
	var r := Game.places.nearest("rank")
	p.stand(r.x, r.y, r.h, 0.0)
	Game.town.go(r, Vector2(-60.0, 210.0), 10)
	ok(pt(p).distance_to(Vector2(-60.0, 210.0)) < 40.0 and Game.money == 90 - Town.PRICE, "driven for once", pt(p))
	# Up without a step.
	Game.below._build()
	var e: Array = Game.below.metro.escalators[0]
	var c: Vector3 = (e[0] as Vector3).lerp(e[1], 0.7)
	var side := Vector2(e[1].x - e[0].x, e[1].y - e[0].y).normalized().orthogonal() * -0.6
	p.stand(c.x + side.x, c.y + side.y, c.z, 0.0)
	run(3.0)
	ok(p.h > c.z + 0.7, "the escalator goes up", p.h - c.z)
	# Up a tall building on the outside, down again, and windows washed on the way.
	var L := Game.lifts
	ok(L.all.size() > 15 and L.all.size() == o.lifts.size(), "lifts that all lead to a roof", [L.all.size(), o.lifts.size()])
	var cab: Lifts.Cabin = L.all.filter(func(q: Lifts.Cabin) -> bool: return q.kind == "lift" and q.top > 40.0)[0]
	p.stand(cab.door().x, cab.door().y, cab.at.z, 0.0); cab.z = cab.at.z; cab.goal = cab.z
	main.use()
	ok(L.on() and L.cab == cab, "into the cabin")
	run(40.0, null, func() -> bool: return not L.on())
	ok(absf(p.h - cab.roof.z) < 0.6 and p.h > 40.0 and not Game.map.blocked(p.x, p.y, p.h), "out on the roof", [p.h, cab.roof.z])
	main.use(); run(40.0, null, func() -> bool: return not L.on())
	ok(p.h < 1.0 and not Game.map.blocked(p.x, p.y, p.h), "and down", p.h)
	cab = L.all.filter(func(q: Lifts.Cabin) -> bool: return q.kind == "cradle")[0]
	cab.z = cab.at.z; cab.goal = cab.z; p.stand(cab.door().x, cab.door().y, cab.at.z, 0.0)
	L.board(cab); L.wash(cab)
	var had := Game.money
	for i in 400:
		if not L.shift: break
		var to: float = L.shift.panes.filter(func(q: Dictionary) -> bool: return q.t < Lifts.SOAP)[0].z
		var keys := Intent.new()
		keys.up = to > cab.z + 0.3; keys.down = to < cab.z - 0.3
		run(0.1, keys)
	ok(Game.money == had + Lifts.PANES * Lifts.PANE + Lifts.BONUS and L.on(), "all panes clean", Game.money - had)
	p.stand(0.0, 0.0, 0.0, 0.0); run(0.1)
	ok(not L.on(), "nobody left in it")

## The town for learning: everything its missions send one to is there, and a jeweller can be emptied.
func t_town() -> void:
	await main.world.load_map(MapPackage.find("musterstadt"))
	main.start({ "seed": 3 })
	var p := Game.player
	var count := func(kind: String) -> int: return Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == kind).size()
	ok(count.call("jewel") >= 3 and count.call("trader") >= 1 and Game.below.metro and Game.helis.pads.size() > 0, "three jewellers, a trader, an underground, a helicopter", [count.call("jewel"), count.call("trader"), Game.helis.pads.size()])
	var boats := Game.parked.near(0.0, -330.0, 420.0).filter(func(c: CarBody) -> bool: return Boats.is_boat(c.type))
	ok(boats.size() >= 2, "boats on the lake", boats.size())
	var order: Array[String] = []
	while Game.story.lesson():
		var m := Game.story.lesson()
		order.append(m.id); Game.story.done[m.id] = true
		for st: Dictionary in m.steps:
			if not st.has("spot"): continue
			var at := Vector2(st.spot[0], st.spot[1])
			var h := Game.map.height(at.x, at.y, 1e4)
			var lane := Game.jobs.near_lane(at.x, at.y, st.get("r", 3.5))
			ok(not is_nan(h) and (not st.get("drive", false) or not lane.is_empty()), "%s: %s" % [m.id, st.label], [at, h, lane])
	ok(order.size() == 10 and order[2] == "tour_tube" and order[-1] == "tour_air", "Rosa's order", order)
	Game.story.done.clear()
	Game.classic.set_enabled(true)
	for m: Dictionary in Story.data.missions:
		if not m.has("map"): continue
		Game.goods.grab("gold", 1)
		var got: bool = Game.story.start(m, true)
		var n := 0
		while got and Game.jobs.state == "active" and n < 9: Game.story.target(); Game.story.update(0.03); if Game.jobs.state == "active": n += 1; Game.story.cut()
		ok(got and Game.story.done.has(m.id) and n >= m.steps.size() - 1, "%s can be played to its end" % m.id, [got, n])
		Game.classic.heat = 0.0; Game.jobs.state = "idle"
	Game.story.done.clear(); Game.goods.have.clear()
	# Three cases of glass.
	var shop := Game.places.nearest("jewel")
	Game.classic.set_enabled(true); Game.holdup.luck = 0.0
	ok(Game.indoors.enter(shop) and Game.marks.cases.size() >= 6 and not Game.indoors.house.desk().is_empty(), "showcases, and somebody behind the counter", Game.marks.cases.size())
	ok(Game.indoors.house.links.all(func(q: Vector2) -> bool: return not Game.indoors.house.path(Game.indoors.house.at, q).is_empty()), "the way to the back is free")
	for w: Marks.Ware in Game.marks.cases.slice(0, 3): Game.marks.strike(w, 26.0); Game.marks.strike(w, 26.0)
	var n: int = Game.goods.have.get("gold", {}).get("n", 0)
	ok(n >= 3 and n <= 6 and Game.classic.heat > 2.2, "jewellery in the pockets, the police on their way", [n, Game.classic.heat])
	Game.indoors.leave()
	ok(Game.marks.cases.is_empty() and Game.holdup.closed(shop) and not Game.indoors.on(), "closed after that")
	var had := Game.money
	Game.goods.sell(Game.places.nearest("trader"), "gold")
	ok(Game.money - had > n * 150, "a trader pays", Game.money - had)
	# At night there is nobody.
	Game.holdup.shut.clear(); Game.world.set_hour(2.0)
	Game.indoors.enter(shop); Game.indoors.alarm()
	ok(Game.indoors._clerk == null and Game.indoors._folk.is_empty() and Game.indoors._rang, "at night only the alarm")
	Game.indoors.leave(); Game.places.setup()
func t_deeds() -> void:
	await fresh()
	var p := Game.player
	var view: OsmAgentView = main.view.view
	var none: Array[CarBody] = []
	var clock := func(t: float) -> void: view.set_look(0.0, t, false); view.update(null, 1.0, CarSet.new(), none, [p.ped] as Array[PedBody])
	clock.call(100.0)
	p.stand(p.x, p.y, p.h, 0.0)
	Deed.me(Deed.USE)
	ok(Deed.of(p.ped) == Deed.USE, "a hand goes out")
	clock.call(100.0 + Deed.SECS[Deed.USE] + 0.1)
	ok(Deed.of(p.ped) == Deed.NONE, "and is back by itself")
	Deed.play(p.ped, Deed.DANCE); clock.call(140.0)
	ok(Deed.of(p.ped) == Deed.DANCE, "who dances goes on")
	Deed.play(p.ped, Deed.NONE)
	# Off a roof at a run: rolled off. From standing height: not.
	for m: float in [3.0, 1.0]:
		p.stand(p.x, p.y, p.h, 0.0)
		var g := p.h
		p.h += m; p.air = true; p.fall_top = p.h; p.v = 5.0
		var o := Intent.new()
		o.up = true; o.run = true
		for i in 80: if p.air: p.update(0.02, o, [])
		ok(not p.air and (Deed.of(p.ped) == Deed.ROLL) == (m > 2.0), "a fall of %d m" % roundi(m), [p.h - g, Deed.of(p.ped)])
		Deed.play(p.ped, Deed.NONE); p.v = 0.0
	# Six shots, a pause, a fresh magazine; the next shot does not wait for it.
	var w := Game.weapons
	w.give("pistol", 50); w.current = "pistol"; w._held_id = "pistol"; w._fired = 6; w._calm = 0.0
	for i in 40: w._reload(0.03)
	ok(Deed.of(p.ped) == Deed.RELOAD and w._fired == 0, "reloads when it is quiet")
	w._move(5, 0.2)
	ok(Deed.of(p.ped) == Deed.NONE, "and stops for a shot")
	# The others see it too.
	Deed.me(Deed.EAT)
	ok(Others.myself(1, false).act == 100 + Deed.EAT, "told to the others", Others.myself(1, false).act)
	for n: int in Deed.SECS: ok(Deed.SECS[n] > 0.2 and Deed.SECS[n] < 3.0, "clip %d ends" % n)

func t_sandbox() -> void:
	var caught := func(s: Sandbox, n: float) -> Array:
		# How many of nine stay up after a push of n m/s, and how many got it.
		s.place()
		for d in s.dummies: s.shove(d, Vector2.RIGHT, n)
		for i in 120: s.update(0.03)
		return [s.dummies.filter(func(d: Sandbox.Dummy) -> bool: return not d.ped.is_limp()).size(), s.dummies.size()]
	await main.world.load_map(MapPackage.find(Sandbox.MAP))
	main.start({ "seed": 3, "sandbox": true })
	var s := Game.sandbox
	var p := Game.player
	# Four who walk and run to and fro, after the clips and by formula; a leap at a run comes down in stride.
	var green: Sandbox.Dummy = s.dummies[11]
	var from := green.ped.x
	for i in 40: s.update(0.05)
	ok(s.dummies.size() == 15 and absf(green.ped.x - from - 2.7) < 0.1 and s.dummies[14].ped.motion == 1, "four walkers", [s.dummies.size(), green.ped.x - from])
	var keys := Intent.new()
	keys.move = Vector2(1, 0); keys.run = true; keys.face = 0.0
	p.stand(Sandbox.AT.x - 17.0, Sandbox.AT.y - 6.2, p.h, 0.0)
	for i in 20: p._walk(0.03, keys, [] as Array[CarBody])
	p.jump()
	var most := 0.0
	var steps := 0
	while p.air or steps == 0: p._walk(0.03, keys, [] as Array[CarBody]); most = maxf(most, absf(p.ped.vault)); steps += 1
	ok(most > 0.9 and p.ped.vault == 0.0 and steps < 60, "the leap", [most, steps])
	p.stand(Sandbox.AT.x, Sandbox.AT.y, p.h, PI / 2)
	s.put("walkers", false)
	ok(s.on and s.dummies.size() == 11 and Game.traffic.ped_count() == 0 and Game.traffic.vehicle_count() == 0, "nine on the square, two on the bridge, nobody else", [s.dummies.size(), Game.traffic.ped_count()])
	ok(s.dummies[-1].home.z > 3.0 and s.dummies[-2].home.z > 3.0, "at the top of the stairs", [s.dummies[-1].home, s.dummies[-2].home])
	s.v.again = 0
	var soft: Array = caught.call(s, 0.6)
	var hard: Array = caught.call(s, 6.0)
	ok(soft[0] >= 9 and hard[0] == 0, "a nudge and a blow", [soft, hard])
	s.put("balance", 0); ok(caught.call(s, 0.6)[0] == 0, "without balance"); s.put("balance", 100)
	s.place(); s.v.again = 2
	s.shove(s.dummies[0], Vector2.RIGHT, 6.0)
	for i in 300: s.update(0.03)
	ok(not s.dummies[0].ped.is_limp() and absf(s.dummies[0].ped.x - s.dummies[0].home.x) > 0.2, "up again, by themselves", s.dummies[0].ped.x - s.dummies[0].home.x)
	# The stack stands until something runs into it.
	for i in 60: Game.fx.loose.update(0.03)
	s.update(0.03)
	var top: float = s.boxes[5].h
	ok(s.boxes.size() > 25 and top > 1.9 * Game.size and s.boxes.all(func(b: Sandbox.Box) -> bool: return b.h > -0.1), "boxes stay where they were put", top)
	s.knock(s.boxes[1], Vector2(0.0, 9.0), 0.4)
	for i in 90: Game.fx.loose.update(0.03); s.update(0.03)
	ok(s.boxes[5].h < top - 0.2 or absf(s.boxes[1].y - 8.0) > 0.5, "until they are kicked", [s.boxes[5].h, s.boxes[1].y])
	# Carried by a joint.
	var d := s.dummies[4]
	p.yaw = (Vector2(d.ped.x, d.ped.y) - Vector2(p.x, p.y)).angle(); Game.main.hud.cross = Vector2.INF; Game.classic.aim = Vector2.INF
	for i in 60: s.fire(); s.update(0.02)
	ok(s._held != null and s._held.ped.bones()[s._joint].z > 1.4 * Game.size, "held up", s._held)
	for i in 10: s.update(0.05)
	ok(s._held == null, "let go")
	s.place(); s.tool = "car"; s.v.car = 50
	Game.classic.aim = Vector2(s.dummies[4].ped.x, s.dummies[4].ped.y); s.fire()
	for i in 60: Game.crash.update(0.03); s.update(0.03)
	ok(s.dummies.any(func(q: Sandbox.Dummy) -> bool: return q.ped.is_limp()), "a car")
	s.place(); s.tool = "blast"; s.fire(); ok(s.dummies.filter(func(q: Sandbox.Dummy) -> bool: return q.ped.is_limp()).size() >= 5, "a blast")
	s.tool = "drop"; s.fire(); s.v.again = 2
	for i in 260: s.update(0.03)
	ok(s.dummies.size() == 11, "who fell from above goes away again", s.dummies.size())
	ok(Game.classic.heat == 0.0 and Game.classic.health == 100.0 and Game.save.head.is_empty(), "no consequences")
	for id: String in Sandbox.TOOLS: s.next(1)
	ok(s.tool == "weapon", "the weapons come after the tools", s.tool)
	main.menu._go("sandbox"); ok(main.menu._rows.size() > 12, "a page of knobs"); main.menu._root()
	main.to_title(); await fresh()
	ok(not s.on and s.dummies.is_empty(), "and the city is itself again")

func t_bumps() -> void:
	await fresh()
	var k := Game.classic
	var c := Game.new_car("car", 0.0, 0.0, 0.0, 0.0, 0x808080, -88)
	var full := Classic.max_hp(c)
	k.bump(c, 4.5); ok(k.hp_of(c) == full, "a knock while parking is free")
	k.bump(c, 28.0); var once := full - k.hp_of(c)
	ok(once > full * 0.15 and once < full * 0.3, "a crash at 100 km/h: it takes several until it burns", once)
	for i in 20: k.bump(c, 20.0)
	ok(full - c.hp == once, "one crash counts once")
	k._t += 1.0; k.bump(c, 28.0); ok(absf(full - c.hp - 2.0 * once) < 0.01, "the next one counts again")
	var u := Classic.Unit.new()
	u.car = Game.new_car("car", 0.0, 0.0, 0.0, 0.0, 0x808080, -89); u.side_of = "target"; k.others.append(u)
	k.bump(u.car, 28.0); ok(full - u.car.hp > once * 2.0, "who has to be stopped gives in sooner", full - u.car.hp)
	k.others.erase(u)
func t_police() -> void:
	await fresh()
	var k := Game.classic
	k.heat = 3.5; k.seen = 0.0
	Game.money = 1000
	var hold := func() -> bool: k.seen = 0.0; k.health = 100.0; return k.stats.arrests > 0
	var got := run(70.0, none, hold)
	ok(k.stats.units >= 1, "police come", k.stats)
	# Their way is one for cars, there always is one, and it ends as near as a car gets.
	var ls := Game.jobs.lanes()
	var lost := 0; var thin := 0
	for i in 60:
		var a: Dictionary = ls[i * 37 % ls.size()]; var b: Dictionary = ls[(i * 53 + 11) % ls.size()]
		var way := Game.map.car_path(a.x, a.y, b.x, b.y)
		if way.is_empty() or way[-1].distance_to(Vector2(b.x, b.y)) > 12.0: lost += 1
		for j in way.size() - 1: if way[j].distance_to(way[j + 1]) > 4.0 and not Game.map.car_clear(way[j].x, way[j].y, way[j + 1].x, way[j + 1].y): thin += 1
	ok(lost == 0 and thin == 0, "police cars find a way with room for them", [lost, thin])
	ok(got and Game.money == 900, "an officer arrests someone standing still", [k.stats, Game.money, k.police.size()])
	run(4.0)
	ok(k.heat == 0.0 and k.police.is_empty() and not k.frozen(), "heat is gone after the arrest", k.heat)
	k.heat = 1.0; k.seen = 30.0
	run(12.0)
	ok(k.heat < 1.0, "heat cools", k.heat)
## What the police know, who tells them, and streets they close.
func t_search() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var r := Game.route
	r.set_marker(Vector2(p.x + 120.0, p.y + 90.0))
	ok(r.path.size() > 2 and r.length > 120.0, "a way to the marker", [r.path.size(), r.length])
	r.forget(); r.update()
	Game.witness.luck = 0.0
	k.crime("knockdown", p.x, p.y)
	ok(k.level() == 0 and k.known == Vector2.INF, "nobody saw it, nobody comes", k.heat)
	Game.witness.luck = 1.0
	var one: PedBody = Game.traffic.peds_near(p.x, p.y, 200.0)[0]
	p.stand(one.x + 8.0, one.y, one.h, 0.0)
	Game.witness.start(one, "call", "knockdown", 0.6, pt(p))
	run(14.0, none, func() -> bool: return k.level() >= 1)
	ok(k.level() == 1, "a witness called", k.heat)
	k.heat = 2.0; k.seen = 30.0
	k.changed(2)
	ok(k.heat == 1.0 and k.reach() == (Classic.CLOSE if p.mode == PlayerBody.FOOT else Classic.FAR), "other clothes", [k.heat, k.reach()])
	k.changed(1)
	ok(k.heat == 0.0, "and another car: nobody")
	var l := Game.jobs.lanes()
	var made := false
	for i in range(0, l.size(), 7):
		var q := l[i]
		p.stand(q.x, q.y, q.h, q.yaw)
		if p.mode == PlayerBody.FOOT: p.enter(Game.new_car("car", q.x, q.y, q.h, q.yaw, 0x223344, -77))
		p.car.place(q.x, q.y, q.h, q.yaw); p.x = q.x; p.y = q.y; p.h = q.h; p.yaw = q.yaw
		if Game.blocks.set_up(80.0): made = true; break
	ok(made, "a roadblock")
	Game.blocks._burst(p.car)
	ok(p.car.flat, "flat tyres")
	Game.blocks.clear(); k.police.clear(); k.heat = 0.0
func t_duty() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var d := Game.duty
	var found := {}
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if Duty.of(c) and not found.has(Duty.of(c)): found[Duty.of(c)] = c
	ok(found.size() == 4, "taxi, ambulance, police car and fire engine are parked", found.keys())
	var go := func(x: float, y: float, h: float) -> void:
		var c := p.car
		p.x = x; p.y = y; p.h = h; p.vx = 0.0; p.vy = 0.0; c.place(x, y, h, p.yaw)
	for what: String in found:
		var c: CarBody = found[what]
		Game.parked.erase(c)
		var q: Dictionary = Game.jobs.lanes()[40]
		c.place(q.x, q.y, q.h, q.yaw)
		p.enter(c)
		k.heat = 0.0; k.health = 100.0
		var had := Game.money
		d.toggle()
		ok(d.kind == what and Game.jobs.state == "active", "on duty: " + what, [d.phase, Duty.of(p.car), Game.jobs.state, k.heat, main.hud._note.text])
		if not d.on(): p.exit(false); continue
		if what in ["taxi", "medic"]:
			go.call(d.goal.x, d.goal.y, d.goal.h)
			run(12.0, Intent.parked(), func() -> bool: return d.phase == "bring")
			ok(d.phase == "bring", "someone got in: " + what, d.phase)
			if d.phase == "bring": go.call(d.goal.x, d.goal.y, d.goal.h); run(3.0, Intent.parked(), func() -> bool: return d.streak == 1)
		elif what == "police":
			run(1.0, Intent.parked())
			k.damage(d.one.car, Classic.max_hp(d.one.car) * 0.7)
			run(1.0, Intent.parked(), func() -> bool: return d.streak == 1)
		else:
			go.call(d.goal.x, d.goal.y, d.goal.h)
			for i in 40:
				if d.streak: break
				if d.fires: k.aim = Vector2(d.fires[0].x, d.fires[0].y)
				run(0.5, Intent.parked(), func() -> bool: d.hose(); return d.streak == 1)
			k.aim = Vector2.INF
		if what in ["medic", "police"]: ok(d._spare == Duty.BONUS and d.on() and d._limit > d._spare + 20.0 and Game.jobs.job.limit == d._limit, "seconds won: " + what, [d._spare, d._limit])
		else: ok(d._spare == 0.0, "none won: " + what)
		ok(d.streak == 1 and Game.money > had, "paid: " + what, [d.streak, Game.money - had, k.heat, d.fires, pt(p), d._jet])
		if d.on(): d.toggle()
		ok(not d.on() and Game.jobs.state == "idle", "off duty: " + what)
		c.v = 0.0; p.vx = 0.0; p.vy = 0.0
		if p.exit(false) == null: p.car = null; p.mode = PlayerBody.FOOT
## Ramps, packages, rampages.
func t_finds() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var f := Game.finds
	ok(f.packages.size() == Finds.COUNT and f.skulls.size() == Finds.SKULLS, "packages and skulls are hidden", [f.packages.size(), f.skulls.size()])
	var had := Game.money
	p.stand(f.packages[0].x, f.packages[0].y, f.packages[0].z, 0.0); run(1.0)
	ok(f.got.size() == 1 and Game.money == had + Finds.CASH, "a package", f.got)
	p.stand(f.skulls[0].x, f.skulls[0].y, f.skulls[0].z, 0.0); run(0.6)
	ok(not f.run.is_empty() and Game.weapons.current == "smg", "a rampage begins", f.run)
	k.health = 100.0
	for i in 40:
		if f.run.is_empty(): break
		k.health = 100.0
		run(0.5, none)
		for u in f._gang.duplicate(): k.shot(u, p.x, p.y, 2.0)
	ok(f.won.size() == 1 and Game.jobs.state != "active" and Game.weapons.current != "smg", "and is passed", [f.run, f.won])
	Game.jobs.state = "idle"; k.heat = 0.0
	var s := Game.stunts
	print("  %d ramps" % s.ramps.size())
	ok(s.ramps.size() >= 1, "ramps")
	if s.ramps.is_empty(): return
	var r := s.ramps[0]
	var u := Vector2.from_angle(r.yaw)
	var c := Game.new_car("car", r.x - u.x * 16.0, r.y - u.y * 16.0, r.h, r.yaw, 0x223344, -78)
	p.enter(c); p.vx = u.x * 19.0; p.vy = u.y * 19.0
	var gas := Intent.new(); gas.up = true
	var top := 0.0
	var flew := false
	for i in 90:
		main.advance(1.0 / 30.0, gas)
		top = maxf(top, p.h - r.h); flew = flew or p.hang
	ok(flew and top > 1.6 and s.best > 9.0, "a jump over it", [flew, top, s.best])
func t_tank() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	ok(k.tank != null and k.tank_hint > 0.0, "a tank is parked", k.tank.where if k.tank else "")
	if not k.tank: return
	_goto_car(k.tank)
	main.use()
	ok(p.car == k.tank and k.level() >= 3, "taking it raises the heat", k.heat)
	k.turret = 1.0
	run(1.0)
	k.turret = 0.0
	ok(p.car.turret_yaw > 1.0, "turret", p.car.turret_yaw)
	if OsmAgentView.pool_names().has("body_tank_hull"):
		main._process(0.016)
		ok(main.view.view.count("body_tank_hull") == 1 and main.view.view.count("body_tank_turret") == 1, "drawn as a hull and a turret")
	k.fire()
	ok(k.shells.size() == 1, "fires")
	run(4.0)
	ok(k.shells.is_empty() and k.stats.shells == 1, "the shell lands")
	ok(not k.set_enabled(false), "classic mode stays on in the tank")
func t_water() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var m := Game.map
	Game.feats.restore()
	var boats := {}
	for i in Game.parked.size(): if Boats.is_boat(Game.parked.at(i).type): boats[Game.parked.at(i).type] = Game.parked.at(i)
	ok(boats.size() == 2, "both kinds of boat lie at the shore", boats.keys())
	if boats.size() < 2: return
	Game.feats.active.cover = true
	for type: String in boats:
		var c: CarBody = boats[type]
		var land := Boats.ashore(c)
		ok(m.afloat(c.x, c.y, c.yaw, c.L, c.W, 2.0) and land != Vector3.INF, type + " floats next to dry land", land)
		p.stand(land.x, land.y, land.z, 0.0)
		main.use()
		ok(p.car == c, "one can step in")
		var from := pt(p)
		var go := Intent.new(); go.up = true
		var fast := 0.0
		for i in 60: run(0.1, go); fast = maxf(fast, p.speed())
		ok(fast > (7.0 if type == "speedboat" else 1.2) and p.soak == 0.0 and pt(p).distance_to(from) > 4.0, "it moves", [fast, pt(p).distance_to(from)])
		go.left = true
		run(6.0, go)
		ok(m.wet(p.x, p.y) > 0 and absf(p.h) < 0.4 and not c.wreck, "and stays on the water", [p.h, c.hp])
		# In the middle there is no way out.
		p.vx = 0.0; p.vy = 0.0
		if Boats.ashore(c) == Vector3.INF: main.use(); ok(p.car == null and p.swim, "far from the shore there is only the water"); p.breath = 1.0; main.use(); ok(p.car == c, "and the way back into the boat")
		c.place(land.x, land.y, 0.0, c.yaw); p.stand(land.x, land.y, land.z, 0.0); Game.parked.add(c)
	Game.feats.active.clear()
	# On foot, by car, with a jump.
	var q := Boats.ashore(boats.rowboat)
	var spot: Vector3 = Game.boats._shore[0]
	var into := Intent.new(); into.move = Vector2.from_angle(spot.z); into.run = true
	for how: String in ["walk", "jump", "car"]:
		k.health = 100.0; k.down = ""
		p.stand(spot.x, spot.y, 0.0, spot.z)
		if how == "jump": p.jump()
		p.breath = 0.05
		if how == "car":
			var c := Game.new_car("car", spot.x - cos(spot.z) * 4.0, spot.y - sin(spot.z) * 4.0, 0.0, spot.z, 0x3a6ad0, -90)
			p.enter(c); p.vx = cos(spot.z) * 12.0; p.vy = sin(spot.z) * 12.0
			into = Intent.new(); into.up = true
		run(9.0, into, func() -> bool: return k.frozen())
		ok(k.down == "drowned", how + ": the water takes them", [p.soak, p.h, k.down])
		run(4.0)
		ok(not k.frozen() and p.soak == 0.0 and m.wet(p.x, p.y) == 0, "and they wake up on land", [pt(p), p.h])
	ok(Game.feats.done.has("drown"), "for which there is an achievement")
	# In and out again.
	p.stand(spot.x, spot.y, 0.0, spot.z); p.breath = 1.0
	into = Intent.new(); into.move = Vector2.from_angle(spot.z)
	run(5.0, into)
	ok(p.swim and p.breath > 0.6 and p.breath < 0.95 and m.wet(p.x, p.y) == 1 and not k.frozen(), "swimming", [p.breath, p.swim])
	into.move = -into.move
	run(12.0, into, func() -> bool: return not p.swim)
	ok(not p.swim and m.wet(p.x, p.y) == 0 and p.soak == 0.0, "and back on land", [pt(p), p.h])
	Game.feats.active.water = true
	p.stand(spot.x, spot.y, 0.0, spot.z)
	into = Intent.new(); into.move = Vector2.from_angle(spot.z)
	run(3.0, into)
	ok(m.wet(p.x, p.y) == 1 and p.soak == 0.0 and not k.frozen(), "with the cheat it holds", [pt(p), p.h])
	Game.feats.active.clear()
	p.stand(q.x, q.y, q.z, 0.0)
func t_heli() -> void:
	await fresh()
	var k := Game.classic
	var p := Game.player
	var hs := Game.helis
	ok(not hs.pads.is_empty(), "a helicopter stands on a roof", hs.pads)
	if hs.pads.is_empty(): return
	var c: CarBody = null
	for i in Game.parked.size(): if Game.parked.at(i).type == "heli": c = Game.parked.at(i)
	_goto_car(c)
	ok(absf(p.h - c.h) < 0.5, "one can stand next to it", [p.h, c.h])
	main.use()
	ok(p.car == c and not p.aloft, "boards it")
	var up := Intent.new(); up.lift = 1.0
	run(1.0, up)
	ok(not p.aloft, "the rotor needs a moment", p.spool)
	run(5.0, up)
	ok(p.aloft and p.h > c.L + 5.0 and Game.feats.done.has("heli"), "takes off", p.h)
	var h := p.h
	run(1.5)
	h = p.h
	var from := pt(p)
	var east := Intent.new(); east.move = Vector2.LEFT; east.face = PI / 2
	run(2.0, east)
	ok(p.x < from.x - 15.0 and absf(p.y - from.y) < 3.0 and absf(p.h - h) < 1.0 and absf(angle_difference(p.yaw, PI / 2)) < 0.1, "flies sideways at the same height", [from, pt(p), p.h - h])
	main.use()
	ok(p.car == c, "nobody gets out up here")
	run(1.5)
	var down := Intent.new(); down.lift = -1.0
	run(40.0, down, func() -> bool: return not p.aloft)
	ok(not p.aloft and k.hp_of(c) == Classic.max_hp(c), "lands without a scratch", c.hp)
	run(0.5)
	main.use()
	ok(p.mode == PlayerBody.FOOT and Game.parked.has(c), "gets out")
	# The police.
	k.heat = 3.5; run(1.0)
	ok(hs.hunter == null, "none at heat 3")
	k.heat = 4.5; k.seen = 0.0; k.health = 100.0
	Game.feats.active.skin = true
	run(12.0, null, func() -> bool: k.heat = 4.5; k.police.clear(); return hs.hunter != null and hs.hunter.saw)
	ok(hs.hunter != null and hs.hunter.saw, "air support at heat 4")
	if hs.hunter:
		var u := hs.hunter.car
		run(3.0)
		ok(u.h > p.h + 10.0 and k.seen < 0.5, "it keeps an eye on the player", [u.h, k.seen])
		Game.weapons.give("rocket", 5); Game.weapons.current = "rocket"
		var hp := k.hp_of(u)
		for i in 5:
			k.aim = Vector2(u.x, u.y); k.cool = 0.0; p.yaw = (k.aim - pt(p)).angle()
			Game.weapons.fire()
			run(1.2)
			if hs.hunter == null or hs.hunter.car != u: break
		ok(u.hp < hp or u.wreck, "a rocket reaches it", [hp, u.hp])
		k.damage(u, 1e4, "shot")
		run(9.0)
		ok(u.wreck and hs.falling.is_empty() and u.h < 20.0, "shot down it falls", [u.h, u.wreck])
	Game.feats.restore()
	k.heat = 0.0
func t_poles() -> void:
	await fresh()
	Game.classic.set_enabled(false)
	var p := Game.player
	var lamps: Array = Game.world.objects.lamps
	var down := false
	# Drive at lamp posts from a few sides until one is reachable.
	for i in range(0, mini(lamps.size(), 200), 4):
		for a in 4:
			var yaw := a * PI / 2
			var at := Vector2(lamps[i], lamps[i + 1]) - Vector2.from_angle(yaw) * 7.0
			if Game.map.car_blocked(at.x, at.y, yaw, 4.6, 1.8, lamps[i + 2], 1.5): continue
			var c := Game.new_car("car", at.x, at.y, lamps[i + 2], yaw, 0xffffff, -77)
			c.v = 14.0
			p.enter(c)
			var k := Intent.new()
			k.up = true
			run(0.8, k)
			down = Game.fx.fallen_count() > 0
			if down: break
		if down: break
	ok(down, "a lamp post goes down")
	if not down: return
	var v := p.speed()
	ok(v > 5.0, "the car keeps going", v)
	run(3.0)
	ok(Game.fx._fallen[0].rest and Game.fx._fallen[0].node.mesh.get_surface_count() > 0, "it lies on the ground")
	run(122.0, Intent.parked())
	ok(Game.fx.fallen_count() == 0, "and is cleared away")
## Benches and the like: pushed slowly, broken fast, and what is heavy stands.
func t_props() -> void:
	await fresh()
	Game.classic.set_enabled(false)
	var p := Game.player
	var loose := Game.fx.loose.sim
	var kinds := {}
	for q: Dictionary in Game.map.props(): kinds[q.kind] = kinds.get(q.kind, 0) + 1
	ok(kinds.get("prop:bench", 0) == 6 and kinds.get("prop:container", 0) == 22 and kinds.has("shelter") and kinds.has("furniture:post_box"), "what can come loose", kinds)
	# Drives at one of a kind from a side where there is room.
	var ram := func(kind: String, speed: float, gas: bool, secs: float) -> Dictionary:
		for q: Dictionary in Game.map.props():
			if q.kind != kind: continue
			for a in 8:
				var yaw: float = q.yaw + a * PI / 4
				var at: Vector2 = Vector2(q.x, q.y) - Vector2.from_angle(yaw) * (q.hl + 4.0)
				var h := Game.map.height(at.x, at.y, q.h, 1.5)
				if is_nan(h) or Game.map.car_blocked(at.x, at.y, yaw, 5.2, 2.2, h, 1.5) or Game.map.car_blocked(at.x + cos(yaw) * 1.2, at.y + sin(yaw) * 1.2, yaw, 5.2, 2.2, h, 1.5): continue
				loose.clear()
				p.enter(Game.new_car("car", at.x, at.y, h, yaw, 0xffffff, -77))
				p.vx = cos(yaw) * speed; p.vy = sin(yaw) * speed
				var k := Intent.new()
				k.up = gas
				for i in int(secs * 20):
					run(0.05, k)
					if loose.count() and not q.has("n"): q.n = loose.count()
				q.speed = p.speed(); q.moved = 0.0; q.pieces = loose.count()
				for id in Game.fx.loose._nodes: q.moved = maxf(q.moved, Vector2(Game.fx.loose._nodes[id].position.x - q.x, -Game.fx.loose._nodes[id].position.z - q.y).length())
				return q
		return {}
	var b: Dictionary = ram.call("prop:bench", 2.5, true, 0.9)
	ok(b.get("pieces", 0) == 1 and b.moved > 0.7 and b.speed > 1.5, "a bench is pushed along", b)
	b = ram.call("prop:bench", 15.0, false, 0.8)
	ok(b.get("pieces", 0) >= 4 and b.speed > 8.0, "or breaks", b)
	b = ram.call("prop:crates", 14.0, false, 0.8)
	ok(b.get("pieces", 0) >= 4, "crates burst into boards", b)
	b = ram.call("prop:dumpster", 9.0, false, 1.0)
	if b: ok(b.moved > 0.5 and b.speed < 8.0, "a dumpster takes its share", b)
	b = ram.call("prop:container", 4.0, false, 0.6)
	ok(b.get("pieces", 0) == 0 or b.moved < 0.5, "a container stands", b)
	b = ram.call("shelter", 12.0, false, 0.8)
	ok(b.get("pieces", 0) > 10, "a bus shelter goes to pieces", b)
	run(6.0, Intent.parked())
	ok(loose.awake().size() * 4 <= loose.count(), "and they come to rest", [loose.awake().size(), loose.count()])
	var low := 0
	for o: MeshInstance3D in Game.fx.loose._nodes.values(): if o.position.y < Game.map.height(o.position.x, -o.position.z, o.position.y, 2.0) - 0.2: low += 1
	ok(low == 0, "on the ground, not in it", low)
	var signals := 0
	for i in range(0, 400, 25): for j in range(0, 400, 25): signals += Game.map.knock_near(i - 200.0, j - 200.0, 18.0, 9.0)
	run(1.0)
	ok(signals > 50 and loose.count() > 50, "a storm of blasts", [signals, loose.count()])
	# At night every lamp that stands is a light of its own when all are real.
	var l := Game.world.lights
	Game.world.set_hour(23.5)
	l.setup(Game.world._lamps, true)
	Game.world.update_lights()
	@warning_ignore("integer_division")
	ok(l._lamps.size() == Game.world._lamps.size() / 4 and l._lamps[0].visible and l._lamps[0].light_energy > 0.0, "a light per lamp")
	l.lamp_off(0)
	ok(not l._lamps[0].visible, "but not when it lies in the street")
	l.show_vehicles(PackedFloat32Array([0, 1, 2, 0.7, 0, 0.6, 40, 1, 2, -3, 2, 0.7, 0, 0.6, 6, 1]))
	ok(l._heads.size() == 2 and l._heads[0].basis.z.x < -0.9 and l._heads[0].basis.z.z * l._heads[1].basis.z.z < 0.0 and l._glows.size() == 1, "headlights point ahead and apart")
	Game.world.set_lights("near")
	await main.world.load_map("res://maps/test-town.fmap")
	# A saved world knows a prop by its place: each has to be found there, alone.
	var lost := []
	for q: Dictionary in Game.map.props():
		Game.map.knock_near(q.x, q.y, 0.1, 0.0)
		if not Game.map.take_fallen().any(func(g: Dictionary) -> bool: return g.kind == "prop" and is_equal_approx(g.x, q.x) and is_equal_approx(g.y, q.y)): lost.append(q)
	ok(lost.is_empty() and Game.map.props().is_empty(), "found again by its place", [lost.size(), lost.slice(0, 3)])
	await main.world.load_map("res://maps/test-town.fmap")
## Motorcycles, bicycles, e-scooters: riding, falling off, and being run over by one.
## The faster, the wider the curve; brakes in one bring the rear round, and the wheel catches it.
func t_corners() -> void:
	await fresh()
	Game.world.weather.cover = 0.0
	var p := Game.player
	var at := Vector2.INF
	for q in Game.jobs.lanes():
		if at == Vector2.INF and range(8).all(func(i: int) -> bool: return not Game.map.car_blocked(q.x, q.y, i * PI / 8.0, 7.0, 3.0, q.h, 2.0)): at = Vector2(q.x, q.y); p.stand(q.x, q.y, 0.0, 0.0)
	# How far it turns, how wide it slides, how tight the way it takes, how fast it still is.
	var curve := func(speed: float, how: String, secs: float, type := "car") -> Array:
		if p.car: p.exit(true)
		p.stand(at.x, at.y, 0.0, 0.0); p.enter(Game.new_car(type, at.x, at.y, p.h, 0.0, 0xffffff, -79))
		p.vx = speed; p.vy = 0.0; p.wet = 0.0
		var k := Intent.new()
		var got := [0.0, 0.0, 0.0, 0.0]
		var bent := 0.0
		var path := 0.0
		for i in int(secs * 50.0):
			var catch_it: bool = how == "catch" and i > 40
			k.down = how in ["brake", "straight"] or how == "catch" and not catch_it; k.up = how == "gas"
			k.left = how != "straight" and not catch_it; k.right = catch_it and p.swing > 0.03
			p.x = at.x; p.y = at.y      # as on an endless square
			var was := Vector2(p.vx, p.vy)
			var yaw := p.yaw
			p._drive(0.02, k, [] as Array[CarBody])
			var now := Vector2(p.vx, p.vy)
			got[0] += wrapf(p.yaw - yaw, -PI, PI); bent += absf(was.angle_to(now)); path += now.length() * 0.02
			if now.length() > 2.0: got[1] = maxf(got[1], absf(wrapf(p.yaw - now.angle(), -PI, PI)))
			if i == int(secs * 50.0) - 1: got[2] = path / maxf(bent, 1e-3); got[3] = now.length()
		return got
	ok(at != Vector2.INF, "room", at)
	var wide := [6.0, 12.0, 20.0, 32.0].map(func(v: float) -> float: return curve.call(v, "gas", 1.6)[2])
	ok(wide[0] < 11.0 and wide[1] > wide[0] * 1.4 and wide[2] > wide[1] * 1.5 and wide[3] > wide[2] * 1.6, "the faster, the wider", wide)
	var out := [curve.call(12.0, "brake", 1.0), curve.call(20.0, "brake", 1.6), curve.call(32.0, "brake", 1.6)].map(func(q: Array) -> float: return q[1])
	ok(out[0] < 0.12 and out[1] > 0.2 and out[2] > out[1] + 0.15 and out[2] < 1.1, "the brakes bring the rear round, not in town", out)
	ok(curve.call(32.0, "gas", 1.6)[1] < 0.1 and curve.call(32.0, "straight", 1.6)[1] < 0.01, "not without them, and not straight ahead")
	ok(curve.call(32.0, "catch", 1.6)[0] < curve.call(32.0, "brake", 1.6)[0] * 0.65 and absf(p.swing) < 1.0, "the wheel catches it")
	# Slowly round a corner: the rear axle goes where it points, the nose sweeps outside of it.
	for type: String in ["car", "van", "motorcycle"]:
		for back: bool in [false, true]:
			if p.car: p.exit(true)
			p.stand(at.x, at.y, 0.0, 0.0); p.enter(Game.new_car(type, at.x, at.y, p.h, 0.0, 0xffffff, -79))
			var k := Intent.new(); k.left = true; k.up = not back; k.down = back
			var slip := 0.0; var gone := 0.0
			for i in 50:
				var arm := p.pivot(); var was := Vector2(p.x, p.y) - Vector2.from_angle(p.yaw) * arm
				p._drive(0.02, k, [] as Array[CarBody])
				var step := Vector2(p.x, p.y) - Vector2.from_angle(p.yaw) * arm - was
				slip += absf(step.dot(Vector2.from_angle(p.yaw).orthogonal())); gone += step.length()
			ok(p.pivot() > 0.4 * Game.size and gone > 0.4 and slip < gone * 0.03 and absf(p.yaw) > 0.05, "round the rear axle", [type, back, slip, gone, p.yaw])
func t_bikes() -> void:
	await fresh()
	Game.classic.set_enabled(true)
	var p := Game.player
	var kinds := {}
	for i in Game.parked.size(): kinds[Game.parked.at(i).type] = kinds.get(Game.parked.at(i).type, 0) + 1
	ok(kinds.has("motorcycle") and kinds.has("bicycle") and kinds.has("scooter"), "they stand around", kinds)
	var best := {}
	var lane: Dictionary
	for q in Game.jobs.lanes(): if not Game.map.car_blocked(q.x + cos(q.yaw) * 30.0, q.y + sin(q.yaw) * 30.0, q.yaw, 66.0, 2.4, q.h, 1.5) and not is_nan(Game.map.height(q.x + cos(q.yaw) * 60.0, q.y + sin(q.yaw) * 60.0, q.h, 1.0)): lane = q; break
	ok(not lane.is_empty(), "a straight road")
	var gas := Intent.new()
	gas.up = true
	Game.traffic.set_focus(0, 0, 1.0, 0)
	for type: String in ["scooter", "bicycle", "motorcycle"]:
		p.enter(Game.new_car(type, lane.x, lane.y, lane.h, lane.yaw, 0xffffff, -77))
		Game.paused = true
		for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 90.0): Game.traffic.remove_vehicle(c)
		for i in 75: main.advance(1.0 / 30.0, gas); best[type] = maxf(best.get(type, 0.0), p.speed())
		var turn := Intent.new()
		turn.left = true; turn.up = true
		if type == "motorcycle":
			ok(p.car.rider == 2, "someone sits on it"); run(0.3, turn)
			ok(p.car.roll < -0.15, "it leans into the curve", p.car.roll)
	ok(best.scooter > 4.0 and best.scooter < 7.5 and best.bicycle > 4.5 and best.bicycle < 10.6 and best.motorcycle > 14.0, "their speeds", best)
	# Into a wall of metal: the rider flies on, the machine lies there; after a while they stand.
	p.enter(Game.new_car("motorcycle", lane.x, lane.y, lane.h, lane.yaw, 0xffffff, -78))
	var bike := p.car
	var bus := Game.new_car("truck", lane.x + cos(lane.yaw) * 14.0, lane.y + sin(lane.yaw) * 14.0, lane.h, lane.yaw + PI / 2, 0xffffff, -79)
	Game.parked.add(bus)
	p.vx = cos(lane.yaw) * 14.0; p.vy = sin(lane.yaw) * 14.0
	ok(run(1.5, gas, func() -> bool: return Game.tumble.active), "over the handlebars")
	ok(p.mode == PlayerBody.FOOT and Game.parked.has(bike) and bike.rider == 0 and not Game.classic.frozen(), "the motorcycle is left behind")
	ok(run(5.0, null, func() -> bool: return not Game.tumble.active) and not Game.map.blocked(p.x, p.y, p.h), "and up again")
	run(1.0)
	ok(absf(bike.roll) > 1.2, "it lies on its side", bike.roll)
	# The motorcycle may have blown up under them: back from the hospital first.
	run(6.0, null, func() -> bool: return not Game.classic.frozen())
	p.stand(0.0, 0.0, 0.0, 0.0)
	# E-scooters among the people; one is steered over the player: down, up, no harm.
	Game.paused = false
	var riders := 0
	var hit := false
	Game.traffic.set_focus(0, 0, 0.0, 0)
	Game.traffic.reseed()
	Game.classic.set_enabled(true)
	for i in 400:
		if hit: break
		var near := Game.traffic.peds_near(0, 0, 400.0).filter(func(q: PedBody) -> bool: return q.ride == 3)
		riders = maxi(riders, near.size())
		for q: PedBody in near:
			var v := q.going()
			if v.length() < 3.0 or Game.map.blocked(q.x + v.x * 0.3, q.y + v.y * 0.3, q.h): continue
			p.stand(q.x + v.x * 0.3, q.y + v.y * 0.3, q.h, 0.0)
			Game.classic.health = 100.0
			hit = run(0.4, null, func() -> bool: return Game.tumble.active)
			break
		run(0.1)
	ok(riders > 1, "people on e-scooters", riders)
	ok(hit and Game.classic.health == 100.0, "one runs the player over, without harm", Game.classic.health)
	var at := pt(p)
	run(0.7)
	ok(Game.tumble.active and pt(p).distance_to(at) > 0.3, "a ragdoll for a moment")
	ok(run(4.0, null, func() -> bool: return not Game.tumble.active) and p.mode == PlayerBody.FOOT, "back on their feet")
	# Knocked off, the scooter stays and can be taken.
	for q: PedBody in Game.traffic.peds_near(0, 0, 400.0):
		if q.ride != 3: continue
		var n := Game.parked.size()
		Game.classic.knockdown(q, q.x - 1.0, q.y)
		ok(Game.parked.size() == n + 1 and Game.parked.at(n).type == "scooter", "its scooter is left")
		break
	run(1.0)
func _pick_option(part: String) -> bool:
	var o: Array = Game.story.asking.get("options", [])
	for i in o.size(): if part in o[i]: Game.story.choose(i); return true
	return false
## What the real map says: limits, cameras, stations, opening hours.
func t_rules() -> void:
	Settings.values.interiors = false          # the counters alone
	ok(Atlas.open_at([[600, 1200], [], [], [], [], [1320, 1560], []], 0, 660.0) and not Atlas.open_at([[600, 1200], [], [], [], [], [], []], 1, 660.0), "open by day")
	ok(Atlas.open_at([[], [], [], [], [], [1320, 1560], []], 6, 60.0), "and past midnight")
	await fresh()
	var p := Game.player
	var k := Game.classic
	var c := Game.cameras
	var some: bool = not Game.world.city.is_empty()
	ok(c._radars() >= 1 and c.eyes.size() > c._radars(), "cameras hang about", [some, c.eyes.size(), c._radars()])
	var e: Cameras.Eye = c.eyes.filter(func(o: Cameras.Eye) -> bool: return o.radar)[0]
	p.enter(Game.new_car("car", e.x + 3.0, e.y, e.h, 0.0, 0xffffff, -77))
	p.vx = e.limit / 3.6 + 9.0; k.on = true
	c.update(0.01)
	ok(c.owed == 260 and k.level() == 0, "flashed, and a bill for 32 km/h", [c.owed, e.limit])
	c.owed = 990; e.rest = 0.0; c.update(0.01)
	ok(k.level() >= 1, "too many bills", k.heat)
	c.smash(e); c.owed = 0; e.rest = 0.0; c.update(0.01)
	ok(c.owed == 0 and c.capture().broken.size() == 1, "a broken one sees nothing")
	# Surveillance.
	k.heat = 0.0; k.known = Vector2.INF; p.exit(false)
	e = c.eyes.filter(func(o: Cameras.Eye) -> bool: return not o.radar)[0]
	p.stand(e.x + 1.0, e.y, e.h, 0.0); Game.witness.luck = 0.0
	k.crime("knockdown", p.x, p.y)
	ok(c._reports.size() == 1 and k.level() == 0, "recorded")
	for i in 40: c.update(0.1)
	ok(k.level() >= 1, "and reported", k.heat)
	c.smash(e); k.heat = 0.0
	ok(c.watching(e.x + 0.5, e.y, e.h) != e, "blind")
	# Hours.
	var q := Game.places.nearest("clothes")
	q.hours = Atlas.usual("FASHION")
	Game.world.day = 7; Game.world.set_hour(12.0)
	ok(not Game.places.is_open(q) and Atlas.opens(q.hours).ends_with(Daylight.clock_text(9.0)), "closed on Sunday", Atlas.opens(q.hours))
	ok(Game.places.list.any(func(o: Dictionary) -> bool: return o.kind == "medic" and Game.places.is_open(o)), "one pharmacy is on duty")
	p.stand(q.x, q.y, q.h, 0.0); Game.money = 0
	Game.places.use()
	ok(_pick_option("Break in") and Game.holdup.night, "one can break in", Game.story.asking)
	run(6.0, none, func() -> bool: k.police.clear(); k.health = 100.0; return false)
	ok(Game.money > 100 and k.level() >= 1, "it pays, loudly", [Game.money, k.heat])
	Game.holdup.clear(); k.heat = 0.0; k.police.clear(); Game.world.day = 1
	# Stations.
	ok(Game.places.nearest("station") and Game.places.nearest("clinic"), "a police station and a hospital")
	k.bust("arrest"); run(3.2)
	q = Game.places.nearest("station")
	ok(Vector2(p.x - q.x, p.y - q.y).length() < 11.0, "let go in front of the station", [p.x - q.x, p.y - q.y])
	p.stand(q.x, q.y, q.h, 0.0); c.owed = 70; Game.money = 100
	Game.places._enter(q)
	ok(_pick_option("Pay the bills") and c.owed == 0 and Game.money == 30, "bills are paid there", Game.money)
## Trams: along with them, and at the lever.
func t_rails() -> void:
	await fresh()
	var p := Game.player
	var r := Game.ride
	var ids := {}
	for c: CarBody in Game.traffic.rail_near(0, 0, 900.0): if c.h > -1.0: ids[Game.traffic.train_of(c.x, c.y, c.h, 1.0)] = c
	ids.erase(0)
	ok(ids.size() >= 1, "trains", ids.size())
	# The shortest: a long one may still have its end beyond the edge of the map.
	var id: int = ids.keys().reduce(func(a: int, b: int) -> int: return a if Game.traffic.train(a).cars.size() * Game.traffic.train(a).cars[0].L <= Game.traffic.train(b).cars.size() * Game.traffic.train(b).cars[0].L else b)
	var c: CarBody = ids[id]
	p.stand(c.x, c.y, c.h, 0.0)
	Game.classic.on = true
	r.board(id, true, true)
	ok(r.on() and p.mode == PlayerBody.CAR and Game.classic.level() >= 0, "at the lever")
	var up := Intent.new(); up.up = true
	var from := pt(p)
	run(0.2, up)
	if Game.traffic.train(id).at_end: Game.traffic.turn_train(id); run(0.1); from = pt(p)
	run(4.0, up)
	ok(p.speed() > 2.0 and pt(p).distance_to(from) > 5.0, "it goes", [p.speed(), pt(p).distance_to(from)])
	# All of it on the map: beyond the edge there is no other end.
	run(20.0, up, func() -> bool: return Game.traffic.train(id).cars.all(func(q: CarBody) -> bool: return q.out < 1.2 and maxf(absf(q.x), absf(q.y)) < Game.world.half - 12.0) or Game.traffic.train(id).at_end)
	var stop := Intent.new(); stop.down = true
	run(6.0, stop, func() -> bool: return p.speed() < 0.05)
	var cars: Array = Game.traffic.train(id).cars
	var tail: CarBody = cars[-1]
	var at := Vector2(tail.x, tail.y)
	var yaw := p.yaw
	ok(Game.traffic.turn_train(id), "to the other end")
	run(0.1)
	ok(pt(p).distance_to(at) < 1.5 and absf(absf(angle_difference(p.yaw, tail.yaw)) - PI) < 0.2, "facing back", [pt(p).distance_to(at), yaw, p.yaw])
	run(3.0, up)
	ok(p.speed() > 1.5, "and off again", p.speed())
	run(6.0, stop, func() -> bool: return p.speed() < 0.05)
	main.use()
	ok(not r.on() and p.mode == PlayerBody.FOOT and not Game.map.blocked(p.x, p.y, p.h), "out")
	r.board(id, false, false)
	ok(r.on() and not r.driving, "as a passenger")
	var kept: Dictionary = Game.save.capture()
	ok(not kept.cars.any(func(q: Dictionary) -> bool: return q.get("mine", false)), "a tram is not kept as a car")
	r.leave(true)
	# From stop to stop.
	var stops := Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == "stop")
	ok(stops.size() >= 2, "stops", stops.size())
	p.stand(stops[0].x, stops[0].y, stops[0].h, 0.0); Game.money = 10; Game.classic.heat = 0.0
	Game.places._enter(stops[0])
	ok(Game.story.asking.options.size() >= 1, "a timetable")
	r.travel(stops[0], stops[1])
	ok(Game.money == 7 and pt(p).distance_to(Vector2(stops[1].x, stops[1].y)) < 11.0, "there")
## The newspaper, the hours of the day, dogs and pigeons.
## Every style on every page of menu and scanner, and the casing of the two languages.
func t_themes() -> void:
	var menu: StartMenu = main.menu
	var was: String = Settings.get_value("theme")
	var h: Handset = main.app
	for id: String in Look.ORDER:
		Settings.put("theme", id)
		ok(Look.id == id and FileAccess.file_exists("res://assets/guide/theme_%s.webp.import" % id), "it can be worn: " + id)
		menu.visible = true
		for page: String in ["main", "options", "game", "graphics", "themes", "cams", "ctl", "first", "status", "credits", "ask"]:
			if page == "ask": menu._ask("DELETE THIS WORLD?", func() -> void: pass)
			else: menu._root(page)
			await get_tree().process_frame
		menu.visible = false
		h.open(); h.size = Vector2(1280, 720); h._lay()
		var room := Rect2(Vector2.ZERO, h._view.size).grow(1.0)
		ok(h._wide == (id != "street") and (not h._wide or h._items.all(func(q: Dictionary) -> bool: return room.encloses(q.r))), "the first page of the scanner fits: " + id, h._items.map(func(q: Dictionary) -> Rect2: return q.r))
		for page: String in ["missions", "messages", "contacts", "quick", "cheats", "skills"]: h._to(page); await get_tree().process_frame
		h._put_away()
	Settings.put("theme", "sheet")
	ok(Look.say("SAVE AND QUIT") == "Save and quit" and Look.say("24 H") == "24 h" and Look.say("ALSO ALT + ENTER") == "Also Alt + Enter", "small letters in English", Look.say("ALSO ALT + ENTER"))
	var lang: String = Settings.get_value("language")
	Settings.put("language", "de")
	ok(Look.say("ZUM ANSEHEN") == "Zum Ansehen" and Look.say("WEG ZUR TELEFONZELLE") == "Weg zur Telefonzelle", "and in German", Look.say("ZUM ANSEHEN"))
	Settings.put("language", lang); Settings.put("theme", was)
func t_app() -> void:
	await fresh()
	Game.classic.set_enabled(true)
	var h: Handset = main.app
	Bus.said.emit([{ "who": "garage", "text": "One." }, { "who": "self", "text": "Two." }], true)
	Bus.say("self", "Nobody hears this.")
	ok(Game.inbox.threads.garage.unread == 1 and Game.inbox.threads.garage.lines.size() == 2 and Game.inbox.order.size() == Game.inbox.threads.size(), "what was said is a message", Game.inbox.threads)
	main._action("app")
	ok(h.visible and main.away() and not main.hud.visible, "it opens and the game waits")
	for w: Vector2 in [Vector2(390, 844), Vector2(812, 375), Vector2(1280, 720)]:
		h.size = w
		for q: Array in Handset.TITLES.keys().map(func(p: String) -> Array: return [p, "garage" if p in ["thread", "contact"] else Story.data.missions[0].id if p == "brief" else ""]):
			h._to(q[0], q[1])
			var wrong: Array = h._items.filter(func(o: Dictionary) -> bool: return o.r.end.x > h._view.size.x + 0.5 or o.r.size.y < 1.0)
			if wrong or h._items.is_empty(): ok(false, "everything has its place", [w, q, wrong.size()])
	ok(Game.inbox.threads.garage.unread == 0, "read is read")
	h._knob("home")
	ok(h._page == "home" and h._items.filter(func(o: Dictionary) -> bool: return o.k == "app").size() == Handset.APPS.size(), "home")
	h._start("map"); ok(main.city.visible and not h.visible, "to the map"); main.city.close(); ok(h.visible, "and back into the hand")
	h._keys = true; h._sel = 0; h._move(Vector2.DOWN); ok(h._items[h._sel].id == "contacts" if h._items[0].r.size.x > 100 else true, "down is down", h._items[h._sel].get("id"))
	h._to("quick")
	var w := Game.world
	if w.weather.event: main.celebrate("")
	w.set_season("summer"); ok(w.winter() < 0.01 and w.air() > 10.0, "summer", w.air())
	w.set_season("winter"); ok(w.winter() > 0.99, "winter")
	var kept := Game.save.capture()
	ok(kept.season == "winter" and kept.inbox.threads.has("garage"), "both are kept")
	w.set_season("")
	h.close(); ok(not h.visible and main.hud.visible and not main.away(), "away with it")
func t_news() -> void:
	await fresh()
	var n := Game.news
	n.note("people", 7); n.note("robber")
	n.update(0.1)
	ok(n.paper.is_empty(), "nothing before midnight")
	Game.world.day = 2; n.update(0.1)
	ok("{" not in n.paper.head and n.paper.items.size() == 5 and n.fresh, "a front page", n.paper)
	var kept := n.capture()
	Game.news = News.new(); Game.news.restore(kept)
	ok(Game.news.paper.head == n.paper.head, "kept")
	main.read_paper()
	ok(main.paper.visible, "it opens"); main.paper.close()
	Game.world.day = 1
	Game.world.set_hour(3.0)
	var night := Rhythm.cars()
	Game.world.set_hour(17.0)
	ok(night < 0.4 and Rhythm.cars() > 1.2, "rush hour and night", [night, Rhythm.cars()])
	Game.world.set_hour(13.0)
	ok(is_equal_approx(Rhythm.cars(), 1.0), "noon as ever")
	# Animals.
	var a := Game.animals
	for q: PedBody in Game.traffic.peds_near(0, 0, 900.0).slice(0, 60):
		Game.player.stand(q.x, q.y, q.h, 0.0)
		for i in 3: a._look = 0.0; a.update(0.05)
		if a.dogs and a.flocks: break
	ok(a.dogs.size() + a.flocks.size() > 0, "animals about", [a.dogs.size(), a.flocks.size()])
	var d := Animals.Beast.new()
	var p := Game.player
	d.x = p.x + 3.0; d.y = p.y; d.h = p.h; d.mode = Animals.MAD; d.t = 9.0; d.size = 0.9
	a.dogs.append(d); Game.classic.on = true; Game.classic.health = 100.0
	run(3.0)
	ok(Game.classic.health < 100.0, "an angry dog bites", Game.classic.health)
## Christmas: Santas, and what they leave.
## What is put up at Christmas, and what stands on the roofs all year.
func t_festive() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap")
	var w: World = main.world
	var f := w.festive
	w.set_xmas(false)
	for i in 30: f.step(0.1, w)
	ok(not f.visible, "nothing out of season")
	w.set_xmas(true)
	for i in 250: f.step(0.1, w)
	var none := ["fir", "bow", "star", "ball", "pot", "wrap", "candle", "tree", "glow"].filter(func(k: String) -> bool: return f.count(k) == 0)
	ok(w.winter() == 1.0, "only firs and pines keep their leaves")
	ok(f.visible and none.is_empty(), "fir, bows, stars, trees and candles", none)
	var before := f.count("wrap")
	var c: Array = f._poles.values()[0]
	for l: Array in f._poles.values(): if f._cells.has(Vector2i((Vector2(l[0][0], l[0][1]) / Festive.CELL).floor())): c = l
	for l: Array in c: w._broken[l[5]] = true; f.fell(l[0], l[1])
	for i in 250: f.step(0.1, w)
	ok(f.count("wrap") < before, "a lamp that falls takes its ribbon along", [before, f.count("wrap")])
	var at := Vector3.INF
	for q: Variant in f._squares.values(): if q is Vector3 and f._cells.has(Vector2i((Vector2(q.x, q.y) / Festive.CELL).floor())): at = q
	ok(at != Vector3.INF and w.map.blocked(at.x, at.y, at.z), "one does not walk through the big tree", at)
	w.set_xmas(false); f.step(0.1, w)
	ok(not f.visible and not w.map.blocked(at.x, at.y, at.z), "and all of it is gone after")
	for i in 80: w.fronts._later = 0.0; w.fronts._aerials(w.map, w._nodes, func(_i: int) -> float: return 0.0)
	var n := w.map.aerial_count()
	var masts := w.map.masts()
	ok(n[0] + n[1] > 20 and n[2] > 0 and n[3] > 0, "aerials, dishes, masts and towers on the roofs", n)
	ok(Array(masts).all(func(q: Vector3) -> bool: return w.map.blocked(q.x, q.y, q.z - 3.0)), "masts are solid", masts.size())
	ok(Array(masts).all(func(q: Vector3) -> bool: return Game.helis.pads.all(func(o: Dictionary) -> bool: return Vector2(o.x - q.x, o.y - q.y).length() > 10.0)), "and clear of the helicopters")
	await main.world.load_map("res://maps/test-town.fmap")
func t_feasts() -> void:
	ok(Seasons.easter(2026) == [4, 5] and Seasons.easter(2027) == [3, 28] and Seasons.easter(2038) == [4, 25], "Easter Sundays")
	var days := { [2026, 12, 31]: "newyear", [2027, 1, 1]: "newyear", [2027, 2, 8]: "carnival", [2027, 3, 28]: "easter", [2027, 6, 21]: "midsummer", [2027, 9, 25]: "fair", [2027, 10, 31]: "halloween", [2027, 12, 24]: "xmas", [2027, 8, 10]: "" }
	ok(days.keys().all(func(d: Array) -> bool: return Seasons.on(d[0], d[1], d[2], "de") == days[d]), "the calendar", days.keys().map(func(d: Array) -> String: return Seasons.on(d[0], d[1], d[2], "de")))
	ok(Seasons.on(2027, 11, 25, "us") == "thanks" and Seasons.on(2027, 11, 25, "de") == "" and Seasons.on(2027, 9, 25, "us") == "", "Thanksgiving over there, the fair over here")
	for q: String in Seasons.ORDER:
		if q == "xmas": continue
		for v: String in [Feast.KINDS[q].what, Feast.KINDS[q].hint, Seasons.LIST[q].tip]: ok(TranslationServer.get_translation_object("de").get_message(v) != "", "in German", v) if TranslationServer.get_translation_object("de") else null
	await main.world.load_map("res://maps/stuttgart-small.fmap")
	main.start({ "seed": 5 }); main.menu.visible = false
	var w: World = main.world
	var f := w.festive
	var x := Game.feast
	var q := PedBody.new()
	main.celebrate("")
	for id: String in Seasons.ORDER:
		main.celebrate(id)
		for i in 60: f.step(0.1, w)
		x.update(0.02)
		var theme: Dictionary = Festive.THEMES.get(id, {})
		if theme: ok(f.visible and f.count(theme.big) + f.count(theme.door) + f.count("coil") > 3, "put up for " + id, [f.count(theme.big), f.count(theme.door), f.count("coil")])
		ok(w.weather.event == id and w.weather.xmas == (id == "xmas"), "it is " + id, w.weather.event)
		if Feast.KINDS.has(id): ok(x.spots.size() == Feast.KINDS[id].many, "all there is to find", [id, x.spots.size()])
		var n := 0
		for i in 4000: q.id = i; n += int(q.get_costume() > 0)
		ok(n > 40 and n < 3200, "some dress up", [id, n])
		if id in ["easter", "midsummer"]: ok(w.winter() == 0.0, "no snow after Christmas")
	# Find them all.
	main.celebrate("easter"); x.got.clear(); x.won.clear(); x._lay()
	var p := Game.player
	var money := Game.money
	for i in x.spots.size():
		p.stand(x.spots[i].x, x.spots[i].y, x.spots[i].z, 0.0); x.update(0.02)
	ok(x.left() == 0 and Game.money == money + 15 * Feast.CASH + Feast.ALL, "eggs pay", [x.left(), Game.money - money])
	ok(x.outfit() == Feast.KINDS.easter.costume and x.dots().is_empty(), "and one is dressed for it", x.outfit())
	var kept: Dictionary = JSON.parse_string(JSON.stringify(x.capture()))
	x.got.clear(); x.won.clear(); x.restore(kept)
	ok(x.left() == 0 and x.outfit() > 0, "saved and loaded", kept)
	w.day += 1; x.update(0.02)
	ok(x.left() == 15, "new ones the day after", x.left())
	main.celebrate("halloween"); ok(x.outfit() == 0 and x.left() == 15, "other festivals have their own")
	# From the menu.
	main.menu._go("feasts")
	var row: Array = main.menu._rows.filter(func(r: Dictionary) -> bool: return r.get("label", "") == main.menu._feast_name("carnival"))
	ok(row.size() == 1, "in the menu"); row[0].act.call()
	ok(Settings.get_value("event") == "carnival" and w.weather.event == "carnival", "switched while playing", w.weather.event)
	Settings.put("event", "none")
	ok(w.weather.event == "" and x.spots.is_empty(), "and off again")
	f.step(0.1, w); ok(not f.visible, "all of it is taken down")
	main.menu.visible = false
	await main.world.load_map("res://maps/test-town.fmap")
func t_santa() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	k.on = true
	var q := PedBody.new()
	var n := 0
	for i in 5000: q.id = i; n += int(q.is_santa())
	ok(n == 0, "nobody out of season", n)
	Game.world.set_xmas(true)
	for i in 5000: q.id = i; n += int(q.is_santa())
	ok(n > 60 and n < 140, "two in a hundred at Christmas", n)
	# The next pedestrian who is one.
	var s: PedBody = null
	for i in 400:
		for w: PedBody in Game.traffic.peds_near(p.x, p.y, 500.0): if w.is_santa(): s = w
		if s: break
		for w: PedBody in Game.traffic.peds_near(p.x, p.y, 500.0).slice(0, 5): Game.traffic.remove_ped(w)
		Game.traffic.step(0.5)
	ok(s != null, "one walks by")
	if s == null: return
	k.hurt_player(10.0); ok(k.health < 100.0, "before, it hurts")
	k.knockdown(s, s.x - 1.0, s.y); k.health = 100.0
	ok(Game.magic.on() and Game.weapons.current == "gift", "magic, and the cannon")
	k.hurt_player(500.0); ok(k.health == 100.0, "nothing hurts")
	ok(Game.magic.call_sleigh() and Game.magic.sleigh != null, "the sleigh comes")
	var c := Game.magic.sleigh
	if p.car != c: Game.parked.erase(c); p.enter(c)
	k.damage(c, 1e5, "blast"); ok(not c.wreck and c.burn <= 0.0, "it takes no damage")
	var i := Intent.new(); i.lift = 1.0
	for a in 250: p.update(0.02, i, [])
	ok(p.aloft and p.h > 5.0, "it flies", p.h)
	k.aim = Vector2(p.x + 12.0, p.y); k.cool = 0.0; k.fire()
	ok(Game.weapons._thrown.size() == 1, "a present is on its way")
	for a in 300: Game.weapons._fly(0.02)
	ok(Game.weapons._thrown.is_empty(), "and arrives")
	k.aim = Vector2.INF
	ok(Game.save.capture().magic, "kept with the world")
	p.exit(false)
	Game.world.set_xmas(false)
	Game.magic.clear()
## The Christmas round, from the sleigh and on foot.
func t_gifts() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5 }); main.menu.visible = false
	var p := Game.player
	var g := Game.gifts
	Game.classic.on = true
	Game.jobs._end()
	ok(not g.start(), "only with the costume")
	Game.world.set_xmas(true)
	Game.magic.has = true; Game.magic.update()
	ok(Game.magic._worn, "the costume is on")
	var roofs := 0
	var doors := 0
	for i in 40:
		if not g._next(Vector2(p.x, p.y)): continue
		if g.goal.roof: roofs += int(g.goal.h > 2.0)
		else: doors += 1
	ok(roofs > 5 and doors > 5, "chimneys and doors", [roofs, doors])
	ok(Game.magic.call_sleigh(), "a sleigh")
	if not Magic.is_sleigh(p.car): Game.parked.erase(Game.magic.sleigh); p.enter(Game.magic.sleigh)
	var had := Game.money
	main._action("duty")
	ok(g.on and Game.jobs.state == "active" and g.n == Gifts.FIRST, "the round begins", [g.on, g.n])
	# Off target it explodes, on target it does not.
	ok(not g.takes(g.goal.x + 40.0, g.goal.y, 0.0), "not on the list")
	for i in Gifts.FIRST:
		if not g.on: break
		var to: Dictionary = g.goal
		# A door under an overhang cannot be hit from above: that one is brought in person.
		var open: bool = to.roof or range(4).all(func(k: int) -> bool: return Helis.top_below(to.x - k * cos(to.face), to.y - k * sin(to.face), 200.0) < to.h + 3.0)
		if i % 2 == 0 and open:
			p.aloft = true; p.x = to.x - 10.0 * cos(to.face); p.y = to.y - 10.0 * sin(to.face); p.h = to.h
			# Above the neighbours: a taller house on the way would catch it.
			for k in 13: p.h = maxf(p.h, Helis.top_below(to.x - k * cos(to.face), to.y - k * sin(to.face), 200.0))
			p.h += 12.0
			Game.classic.aim = Vector2(to.x, to.y); Game.classic.cool = 0.0; Game.weapons.current = "gift"
			Game.classic.fire()
			for k in 400: if Game.weapons._thrown: Game.weapons._fly(0.02)
		elif to.roof: p.x = to.x; p.y = to.y; p.h = to.h + 2.0; g.update(0.02)
		else:
			p.exit(false); p.stand(to.x, to.y, to.h, 0.0); g.update(0.02)
			p.enter(Game.magic.sleigh)
		ok(g.i == i + 1 or not g.on, "delivered %d, %s" % [i + 1, "chimney" if to.roof else "door"], [g.i, to, p.h])
	Game.classic.aim = Vector2.INF
	ok(not g.on and g.rounds == 1 and Game.money > had + 700 and Game.jobs.state != "active", "sack empty, paid", [g.rounds, Game.money - had])
	ok(g.start() and g.n == Gifts.FIRST + 2, "the next sack is bigger", g.n)
	g._t = 1e4; g.update(0.02)
	ok(not g.on and Game.jobs.state != "active" and g.rounds == 0, "out of time")
	g.start(); Game.world.set_xmas(false); g.update(0.02); Game.magic.update()
	ok(not g.on and not Game.magic._worn, "Christmas is over, and the costume is off")
	Game.magic.clear()
## Under the streets.
func t_peek() -> void:
	await fresh()
	var m := Game.map
	var p := Game.player
	var before := [main.tilt, main.follow, main.pitch, Settings.values.peek, Settings.values.peek_size]
	main.set_camera("tilt"); main.pitch = deg_to_rad(55.0); main._turn_to = 0.0; main.cam_turn = 0.0
	# In the open, and with a high house to the south, where the camera is.
	var free := Vector2.INF
	var behind := Vector2.INF
	for i in 40000:
		var q := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (float(main.world.half) - 60.0)
		var h := m.height(q.x, q.y, 0.0)
		if is_nan(h) or h > 1.0 or m.blocked(q.x, q.y, h) or m.height(q.x, q.y, 1e4) > h + 1.0: continue
		var top := 0.0
		for d in range(1, 26): top = maxf(top, m.height(q.x, q.y - d, 1e4))
		if top < 1.0: free = q
		elif m.height(q.x, q.y - 2.0, 1e4) > h + 9.0:
			# The middle of a long wall, and open ground to walk away over: at a corner the opening stays small, as it should.
			var fits := true
			for d: float in [-6.0, -3.0, 3.0, 6.0]: fits = fits and m.height(q.x + d, q.y - 2.0, 1e4) > h + 9.0
			for d in range(1, 31): for e: float in [-1.0, 0.0, 1.0]: fits = fits and m.height(q.x + e, q.y + d, 1e4) < h + 1.0      # false for nan too
			if fits: behind = q
		if free.is_finite() and behind.is_finite(): break
	ok(free.is_finite() and behind.is_finite(), "both places", [free, behind])
	Settings.put("peek", "open")
	p.stand(free.x, free.y, m.height(free.x, free.y, 0.0), 0.0); main.snap_camera(); main.peek._warm = 0.0; main.follow_player(0.01)
	ok(main.peek.wide == 0.0 and not main.world.mats.open, "nothing opens in the open")
	p.stand(behind.x, behind.y, m.height(behind.x, behind.y, 0.0), 0.0); main.snap_camera()
	ok(main.peek.wide == 1.0 and main.world.mats.open and main._climb == 0.0, "a house opens, the camera stays")
	var t0 := Time.get_ticks_usec()
	for i in 200: main.peek.hidden(main.camera.position)
	print("peek: %.0f us a look" % ((Time.get_ticks_usec() - t0) / 200.0))
	p.stand(free.x, free.y, m.height(free.x, free.y, 0.0), 0.0); main.follow_player(0.05)
	ok(main.peek.wide > 0.9, "not shut at once")
	for i in 40: main.follow_player(0.05)
	ok(main.peek.wide == 0.0 and not main.world.mats.open, "but soon")
	# Walking in behind the house: small at the edge, then wider, and never by a jump.
	var wide: Array[float] = []
	var way := Vector2(behind.x, behind.y)
	while way.y < behind.y + 60.0 and not is_nan(m.height(way.x, way.y, 0.0)):
		p.stand(way.x, way.y, 0.0, 0.0); main.follow_player(0.0)
		if main.peek.wide == 0.0: break
		wide.append(main.peek.radius); way.y += 0.25
	ok(wide.size() > 8 and wide[-1] < 2.5 and wide.max() > wide[-1] + 1.0, "small at the edge", [wide.size(), snappedf(wide[-1], 0.1), snappedf(wide.max(), 0.1)])
	t0 = Time.get_ticks_usec()
	for i in 100: main.peek.depth(main.camera.position, 5.0)
	print("peek: %.0f us a measure" % ((Time.get_ticks_usec() - t0) / 100.0))
	Settings.put("peek", "shift")
	p.stand(behind.x, behind.y, m.height(behind.x, behind.y, 0.0), 0.0)
	for i in 40: main.follow_player(0.05)
	ok(main.peek.wide == 0.0 and main._climb > 0.1, "or the camera moves and the house stays shut", main._climb)
	main.set_camera("above"); main.snap_camera()
	ok(main._climb == 0.0, "from above there is nowhere to move to")
	Settings.put("peek_size", 200)
	ok(Peek.size() == 2.0 and main.world.plants.material.get_shader_parameter("you").w < 7.0, "wider")
	main.snap_camera()
	ok(absf(main.world.plants.material.get_shader_parameter("you").w - 6.8) < 0.01, "trees too")
	Settings.put("peek", before[3]); Settings.put("peek_size", before[4]); main.tilt = before[0]; main.follow = before[1]; main.pitch = before[2]; main.snap_camera()
func t_tunnels() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5 }); main.menu.visible = false
	var m := Game.map
	var p := Game.player
	var lanes: Array = m.tunnels()
	ok(lanes.size() > 20, "road tunnels have lanes", lanes.size())
	# All along them there is a floor, a roof, and room for a car.
	var bad := []
	var mid := Vector2.INF
	var most := 0.0
	for l in lanes:
		var long := 0.0
		for i in l.size() - 1:
			var a := Vector2(l[i].x, -l[i].y)
			var b := Vector2(l[i + 1].x, -l[i + 1].y)
			long += a.distance_to(b)
			var c := a.lerp(b, 0.5)
			if absf(c.x) > main.world.half - 4.0 or absf(c.y) > main.world.half - 4.0: continue
			var h := m.height(c.x, c.y, -5.5)
			# Some pass below the tracks.
			if m.height(c.x, c.y, -12.8) < -10.0 and m.car_blocked(c.x, c.y, (b - a).angle(), 4.6, 1.9, h, 1.5): h = m.height(c.x, c.y, -12.8)
			if is_nan(h) or h > -4.0 or m.car_blocked(c.x, c.y, (b - a).angle(), 4.6, 1.9, h, 1.5) or m.wet(c.x, c.y) == 1 and not m.covered(c.x, c.y, h): bad.append([c.round(), h, m.covered(c.x, c.y, h), m.car_blocked(c.x, c.y, (b - a).angle(), 4.6, 1.9, h, 1.5)])
		if long > most: most = long; mid = Vector2(l[l.size() / 2].x, -l[l.size() / 2].y)
	ok(bad.is_empty(), "one can drive through all of them", [bad.size(), bad.slice(0, 12)])
	ok(m.height(mid.x, mid.y, 0.0) > -1.0 and not m.covered(mid.x, mid.y, 0.0), "the street above is still the street")
	var k := Game.classic
	p.stand(mid.x, mid.y, -5.5, 0.0); p.h = p.surface(mid.x, mid.y, -5.5)
	run(0.5)
	ok(Game.tunnels.on and main.world.under and p.h < -4.0, "the player is in one", p.h)
	ok(not Helis.open_sky(), "no helicopter sees them there")
	var s: Dictionary = Game.save.capture()
	ok(s.player.h < -4.0, "and it is saved so", s.player.h)
	# Tracks go down as well, and trains with them.
	var tubes: Array = m.rail_tunnels()
	var off := []
	for l: PackedVector2Array in tubes: for i in range(1, l.size() - 1, 5):
		var h := m.height(l[i].x, -l[i].y, -6.5)
		if maxf(absf(l[i].x), absf(l[i].y)) < main.world.half - 4.0 and (is_nan(h) or h > -4.0 or not m.covered(l[i].x, -l[i].y, h)): off.append([l[i], h])
	ok(tubes.size() >= 4 and off.is_empty(), "tracks have tunnels with a floor", [tubes.size(), off.size(), off.slice(0, 5)])
	var trips := {}
	var both := func() -> bool:
		for c: CarBody in Game.traffic.rail_near(0.0, 0.0, 2000.0): trips[c.id] = int(trips.get(c.id, 0)) | (1 if c.h < -4.0 else 2 if c.h > -0.5 else 0)
		return trips.values().has(3)
	ok(run(240.0, null, both), "a train goes from the street into the tunnel or back", trips)
	p.stand(mid.x, mid.y, -5.5, 0.0); p.h = p.surface(mid.x, mid.y, -5.5)
	# The police come after them, by the lanes.
	k.heat = 2.5; k.known = mid
	var came := func() -> bool:
		k.seen = 0.0; k.heat = 2.5; k.health = 100.0
		if k.down: return true
		return k.police.any(func(u: Classic.Unit) -> bool: return m.covered(u.car.x, u.car.y, u.car.h))
	# (23 to 72 s in 24 runs, as the traffic lets them.)
	ok(run(180.0, null, came), "the police follow into the tunnel", k.police.map(func(u: Classic.Unit) -> Array: return [roundi(u.car.x), roundi(u.car.y), u.car.h]))
	var o := Game.jobs.lanes()[0]
	p.stand(o.x, o.y, o.h, 0.0); run(1.0)
	ok(not Game.tunnels.on and not main.world.under, "and out again")
func t_below() -> void:
	await fresh()
	var p := Game.player
	var u := Game.below
	ok(u.sewer and u.doors.size() >= 2, "sewers, where there is no underground", u.doors.size())
	var d: Dictionary = u.doors[0]
	p.stand(d.x, d.y, d.h, 0.0)
	Game.classic.heat = 3.0
	ok(u.use() and u.on() and not Game.map.blocked(p.x, p.y, p.h), "down")
	var seen := 0
	for q in u.doors: if Game.map.below_wall(q.bx, q.by) > 1.0: seen += 1
	ok(seen == u.doors.size(), "every door leads there", [seen, u.doors.size()])
	var i := Intent.new(); i.move = Vector2.from_angle(d.yaw); i.run = true
	for n in 150: p.update(0.02, i, [])
	ok(u.on() and Vector2(p.x - d.bx, p.y - d.by).length() > 2.0 and Game.map.below_wall(p.x, p.y) > 0.2, "one walks, and stops at the wall", Vector2(p.x - d.bx, p.y - d.by).length())
	ok(not Game.classic._sees(p.x + 1.0, p.y, p.h), "nobody sees")
	ok(u._bags.size() > 0, "lost bags", u._bags.size())
	var s: Dictionary = Game.save.capture()
	ok(s.player.h > -5.0, "the save is on the surface")
	p.stand(d.bx, d.by, Below.DEPTH, 0.0)
	ok(u.use() and not u.on() and not Game.map.blocked(p.x, p.y, p.h), "and up")
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5 })
	ok(not u.sewer and u.metro != null and u.doors.size() > 5, "the real one in Stuttgart", u.doors.size())
	WorkerThreadPool.wait_for_task_completion(u._task); u._task = -1
	u._build(0.0); u._build(0.0)
	ok(u._begun and not u._stood, "the stations are not put up all at once")
	for n in 20000: if not u._stood: u._build(0.0)
	ok(u._stood and u._root.get_child_count() > 100, "but bit by bit", u._root.get_child_count())
	# No stairs without an end: every hole in the pavement takes whoever walks into it below.
	p = Game.player
	var shut := []
	for w: Dictionary in Game.world.city.wells:
		var v := Vector2.from_angle(w.yaw)
		var k := Intent.new(); k.move = v
		p.stand(w.x - v.x * 1.2, w.y - v.y * 1.2, w.h, w.yaw)
		for n in 160:
			p.update(0.03, k, []); u.update(0.03)
			if u.on(): break
		if not u.on(): shut.append([roundi(w.x), roundi(w.y)])
	ok(Game.world.city.wells.size() > 10 and shut.is_empty(), "all its stairs lead down", shut)
	var view: TrafficView = main.view
	ok(view.get_children().all(func(o: GeometryInstance3D) -> bool: return o.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or o.material_override.next_pass == null), "no ink lines in the shadows")
	u.dive()
	ok(u.on() and not Game.map.blocked(p.x, p.y, p.h), "down by cheat", p.h)
	# From the upper level one walks to a platform by the stairs.
	var st: Dictionary = u.metro.stations.filter(func(o: Dictionary) -> bool: return o.platforms.size() > 0)[0]
	var hall: Rooms.Room = st.platforms[0].room
	var q := u._spot(hall)
	ok(q != Vector3.INF and absf(Game.map.height(q.x, q.y, q.z + 0.3, 0.5) - q.z) < 0.05, "a platform to stand on")
	ok(not Game.map.height(st.at.x, st.at.y, st.z + Metro.UP + 0.2, 0.5) < st.z + Metro.UP - 0.1, "and a level above it")
	# At the middle and at both ends: long platforms reach far beyond the middle of the station.
	var fewest := 99
	for w: float in [-0.48, 0.0, 0.48]:
		var e := hall.point(w * hall.long, 0.0)
		u._home(); p.stand(e.x, e.y, hall.z, 0.0); u._hidden = true
		for n in 20: u.update(0.05)
		fewest = mini(fewest, u._guests.size())
	ok(fewest > 4, "people wait, whichever end one stands at", [fewest, hall.long])
	Game.classic.on = false
	# Trains stop at the middle of the platform, so ask where the platform is, not where the player is.
	var halted := false
	var beside := []
	for w: float in [-0.48, 0.48, 0.0]:
		var e := hall.point(w * hall.long, 0.0)
		p.stand(e.x, e.y, hall.z, 0.0)
		u._train.clear(); u._next = 0.0; halted = false
		for n in 2400:
			u.update(0.05)
			if u._halt <= 0.0: continue
			var c := u._train[0]
			var near := Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), hall.point(-hall.long / 2.0, 0.0), hall.point(hall.long / 2.0, 0.0))
			if near.distance_to(Vector2(c.x, c.y)) < hall.wide / 2.0 + 4.0 and absf(c.h - hall.z) < 2.0: halted = true; break
		beside.append(halted)
	ok(false not in beside, "a train stops at the platform, whichever end one stands at", beside)
	if halted:
		var c := u._train[0]
		var e := u._edge(hall, Vector2(c.x, c.y))
		if e != Vector3.INF: p.stand(e.x, e.y, e.z, 0.0)
		if e != Vector3.INF and u._stops.any(func(o: float) -> bool: return o > u._s + 1.0):
			ok(u.use() and p.rides < 0, "one gets on")
			for n in 3000:
				u.update(0.05)
				if u._halt > 0.0 and u._v == 0.0 and n > 100: break
			ok(u.use() and p.rides == 0 and p.mode == PlayerBody.FOOT and not Game.map.blocked(p.x, p.y, p.h), "and off at the next station", p.h)
	# On the tracks one should not stand there.
	u._train.clear(); u._next = 0.0; u._start()
	ok(not u._train.is_empty(), "the next one comes")
	if u._train:
		var t := u._at(u._s + 40.0)
		p.stand(t.x, t.y, t.z - Metro.BED, 0.0); u._stops.clear()
		Game.classic.on = true
		var h := Game.classic.health
		for n in 300:
			u.update(0.05)
			if Game.classic.health < h: break
		ok(Game.classic.health < h, "trains run, and one should not stand there")
	# Stairs in the street: down and up on foot, where this map has them.
	for w: Dictionary in u.doors:
		if not w.well or w.get("cut", false): continue
		var v := Vector2.from_angle(w.yaw)
		p.stand(w.x + v.x * 0.5, w.y + v.y * 0.5, w.h - 0.3, w.yaw); p.h = Game.map.height(p.x, p.y, w.h, 0.2)
		var k := Intent.new(); k.move = v
		for n in 300: p.update(0.02, k, []); u.update(0.02)
		var down := u.on()
		k.move = -v
		for n in 400: p.update(0.02, k, []); u.update(0.02)
		ok(down and not u.on(), "down the stairs and up again", [down, u.on(), p.h])
		break
## Trailers, the rope, and walls.
func t_load() -> void:
	await fresh()
	var p := Game.player
	var l: Dictionary = {}
	for q in Game.jobs.lanes():
		var u := Vector2.from_angle(q.yaw)
		if q.h < 0.5 and range(-14, 40, 3).all(func(d: int) -> bool: return Game.map.nav_free(q.x + u.x * d, q.y + u.y * d)): l = q; break
	ok(not l.is_empty(), "a straight street")
	var u := Vector2.from_angle(l.yaw)
	if Game.traffic: for c: CarBody in Game.traffic.vehicles_near(l.x, l.y, 60.0): Game.traffic.remove_vehicle(c)
	for type: String in ["trailer", "car"]:
		var c := Game.new_car("van", l.x, l.y, l.h, l.yaw, 0xffffff, -79)
		var len: float = Game.VEHICLES[type][1]
		var d := c.L / 2.0 + len / 2.0 + (0.4 if type == "trailer" else 1.2)
		var t := Game.new_car(type, l.x - u.x * d, l.y - u.y * d, l.h, l.yaw, 0xffffff, -80)
		Game.parked.add(t); p.enter(c); c.used = true
		var tr_ := Game.trailers
		tr_.update(0.02)
		if type == "car": ok(tr_.on == null and tr_.horn(), "on the rope")
		ok(tr_.on == t and not Game.parked.has(t), "coupled: " + type)
		var up := Intent.new(); up.up = true
		for i in 150: p.update(0.02, up, []); tr_.update(0.02)
		ok(Vector2(t.x - l.x, t.y - l.y).dot(u) > 1.0 and Trailers.eye(t).distance_to(Trailers.hitch(p.car)) < 2.4, "it follows", [Vector2(t.x - l.x, t.y - l.y).dot(u), Trailers.eye(t).distance_to(Trailers.hitch(p.car))])
		tr_.horn()
		ok(tr_.on == null and Game.parked.has(t), "let go"); Game.parked.erase(t); tr_.clear()
	# Up a wall.
	Settings.values.dev = true; Settings.values.climb_all = true
	var got := false
	var spots := Game.jobs._walks
	for i in spots.size():
		var q: Dictionary = spots[i]
		for a in 8:
			var dir := Vector2.from_angle(a * TAU / 8.0)
			for s in 100:
				var at := Vector2(q.x, q.y) + dir * s * 0.4
				if Game.map.blocked(at.x, at.y, q.h): break
				p.stand(at.x, at.y, q.h, dir.angle())
				if p._wall():
					# Not a parked van, not a fence: something that stays.
					var roof := Game.map.height(p._top.x, p._top.y, p.climbs, 0.6)
					if absf(roof - p.climbs) < 0.1: got = true; break
					p.climbs = 0.0
			if got: break
		if got: break
	ok(got, "a wall to climb")
	var h := p.h
	for i in 700: if p.climbs > 0.0: p.update(0.02, Intent.new(), [])
	ok(p.climbs == 0.0 and p.h > h + 0.9 and not Game.map.blocked(p.x, p.y, p.h), "on top", [h, p.h])
	for i in 60: p.update(0.02, Intent.new(), [])
	ok(p.h > h + 0.9, "and it holds", p.h)
	ok(p.climbed > 0.9, "counted")
	Settings.values.dev = false; Settings.values.climb_all = false
## Turf wars, a crew, endless work, a bank.
func t_power() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	k.on = true
	var w := Game.war
	Game.jobs.state = "idle"; Game.jobs._cool = 1e9
	var q: Dictionary = Game.jobs._walks.filter(func(o: Dictionary) -> bool: return Game.turf.at(Vector2(o.x, o.y)) != "" and o.h < 1.0)[0]
	p.stand(q.x, q.y, q.h, 0.0)
	var a := Game.turf.area(pt(p))
	w.provoke(Game.turf.at(pt(p)), pt(p))
	ok(w.on() and Game.jobs.job.kind == "war", "a war")
	for i in 3:
		w.update(10.0); w.update(10.0)
		ok(w.fight.units.size() >= 3 and Game.jobs.target().label.length() > 5, "wave", w.fight.units.size())
		for u: Classic.Unit in w.fight.units: k.others.erase(u)
	w.update(0.1); w.update(0.1)
	ok(not w.on() and Game.turf.taken.has(a) and Game.jobs.state == "idle" and Game.turf.at(pt(p)) == "", "won", Game.turf.taken)
	var had := Game.money
	Game.world.day += 1; w.update(0.1)
	ok(Game.money == had + War.RENT, "rent")
	ok(w.attack(), "they come back"); Game.jobs.fail("x")
	ok(Game.turf.taken.is_empty() and not w.on(), "and take it")
	# Crew.
	Game.jobs.state = "idle"; Game.jobs._cool = 1e9; k.others.clear(); k.police.clear(); k.heat = 0.0
	Game.money = 1000
	ok(Game.crew.hire() and Game.money == 700, "hired")
	var m := Game.crew.list[0]
	var foe := k.add_gang("garage", m.unit.officer.x + 5.0, m.unit.officer.y, p.h, 0xff0000)
	foe.awake = true
	for i in 200: Game.crew.update(0.05); if foe not in k.others: break
	ok(foe not in k.others or not Game.map.nav_clear(m.unit.officer.x, m.unit.officer.y, foe.officer.x, foe.officer.y), "they shoot")
	k.others.erase(foe)
	var c := Game.new_car("car", m.unit.officer.x, m.unit.officer.y + 1.5, p.h, 0.0, 0xffffff, -78)
	p.enter(c); Game.crew.update(0.05)
	ok(m.aboard and m.unit not in k.others, "they get in")
	p.exit(false); Game.crew.update(0.05)
	ok(not m.aboard and m.unit in k.others, "and out")
	Game.money = 0; Game.world.day += 1; Game.crew.update(0.05)
	ok(Game.crew.list.is_empty(), "no pay, no crew")
	# Every kind of made-up mission can begin here.
	k.others.clear(); k.police.clear(); k.heat = 0.0; p.stand(q.x, q.y, q.h, 0.0)
	for kind: String in Endless.ASK:
		for lvl: int in [0, 12]:
			Game.endless.level = lvl; Game.jobs.state = "idle"
			var got := false
			for i in 4: got = got or Game.story.start(Game.endless.make(kind), true)
			ok(got, "a mission: " + kind)
			if got: Game.jobs.target(); Game.jobs.fail("x")
			k.others.clear()
	Game.jobs.state = "idle"
	t_marks()
	ok(Game.story.start(Game.endless.make("clear"), true), "one of them")
	var lvl := Game.endless.level
	var counted := Game.story.count
	while Game.jobs.state == "active" and Game.jobs.job.steps.size() > 1: Game.jobs.job.steps.pop_back()
	for u in Game.story._foes: k.others.erase(u)
	Game.story.update(0.1)
	ok(Game.jobs.state == "idle" and Game.endless.level == lvl + 1 and not Game.story.done.has("endless"), "done, and harder next time")
	ok(Game.story.count == counted + 1, "a contract counts as a mission", [counted, Game.story.count])
	# The bank.
	var banks := Game.places.list.filter(func(o: Dictionary) -> bool: return o.kind == "bank")
	ok(banks.size() > 0, "a bank")
	var h := Game.heist
	h.counter(banks[0]); Game.story.choose(0)
	ok(h.bank == banks[0].id, "looked round")
	for what: String in ["van", "tools"]:
		Game.jobs.state = "idle"
		if h._prep(what): Game.jobs.fail("x")
		k.others.clear()
	h.van = true; h.tools = true; Game.jobs.state = "idle"
	p.stand(banks[0].x, banks[0].y, banks[0].h, 0.0)
	ok(h.go(banks[0], false), "in")
	Game.story.update(0.1)
	for i in 70: Game.story.update(1.0)
	ok(Game.jobs.job.steps[Game.jobs.job.i].type == "lose_heat" and Game.jobs.job.reward > 4000 and k.level() >= 3, "out, with", Game.jobs.job.get("reward"))
	k.heat = 0.0; Game.story.update(0.1)
	var s: Dictionary = Game.jobs.job.steps[Game.jobs.job.i]
	had = Game.money
	p.stand(s.x, s.y, s.h, 0.0); Game.story.update(0.1)
	ok(Game.money > had + 4000 and Game.jobs.state == "idle", "divided", Game.money - had)
	h.counter(banks[0]); ok(Game.story.asking.is_empty(), "nothing left in it")
## Closed streets, jams that spread.
func t_streets() -> void:
	await fresh()
	var p := Game.player
	var e := Game.events
	# Up a ramp too, and that in both directions.
	var ramp: Dictionary = Game.traffic.close_street(-118.5, -60.0, 38.0, 170.0)
	ok(ramp.get("gates", []).size() == 2, "a street that climbs is closed from both ends", ramp)
	Game.traffic.open_streets()
	ok(e.start("market", 20.0, 900.0), "a street can be closed")
	ok(e.line.size() > 1 and e.props.size() >= 3 and e.people.size() > 5, "stalls, barriers, people", [e.props.size(), e.people.size()])
	ok(e.props.filter(func(q: Dictionary) -> bool: return q.what == "barrier").size() >= 1, "barriers")
	var mid := Vector2(e.at.x, e.at.y)
	# In the thick of it: where people stand is random.
	var close := func(u: Classic.Unit) -> int: return e.people.filter(func(o: Classic.Unit) -> bool: return Vector2(o.officer.x - u.officer.x, o.officer.y - u.officer.y).length() < Events.CROWD).size()
	var crowd: Classic.Unit = e.people[0]
	for u in e.people: if close.call(u) > close.call(crowd): crowd = u
	p.stand(crowd.officer.x, crowd.officer.y, e.at.z, 0.0)
	# Two minutes later nobody has driven in who was not there.
	var inside := func() -> Array: return Array(Game.traffic.vehicles_near(mid.x, mid.y, 60.0)).filter(func(c: CarBody) -> bool: return range(e.line.size() - 1).any(func(i: int) -> bool: return Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.y), e.line[i], e.line[i + 1]).distance_to(Vector2(c.x, c.y)) < 2.5 and Vector2(c.x, c.y).distance_to(e.line[0]) > 9.0 and Vector2(c.x, c.y).distance_to(e.line[-1]) > 9.0)).map(func(c: CarBody) -> int: return c.id)
	var early: Array = inside.call()
	for i in 1500: Game.traffic.step(0.08)
	ok((inside.call() as Array).all(func(id: int) -> bool: return id in early), "nobody drives in", [early, inside.call()])
	e._scared = 0.0
	ok(e.hidden(), "one face of many")
	var n := e.people.size()
	var gap := func() -> float: return e.people.reduce(func(q: float, u: Classic.Unit) -> float: return q + Vector2(u.officer.x - p.x, u.officer.y - p.y).length(), 0.0) / maxi(1, e.people.size())
	var was: float = gap.call()
	Game.classic.fired = 0.0
	for i in 200: e.update(0.05)
	ok(e.people.size() < n or gap.call() > was + 8.0, "they run from shots", [was, gap.call()])
	e.end()
	ok(e.props.is_empty() and Game.places.list.all(func(q: Dictionary) -> bool: return not q.id.begins_with("event")), "cleared away")
	# A lorry across the road.
	var l: Dictionary = {}
	for q in Game.jobs.lanes(): if q.h < 1.0 and Vector2(q.x, q.y).length() < 120.0: l = q; break
	for s: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		var c := Game.new_car("truck", l.x - sin(l.yaw) * s, l.y + cos(l.yaw) * s, l.h, l.yaw + PI / 2, 0xffffff, -900 - int(s)); Game.parked.add(c)
	p.stand(l.x, l.y + 30.0, l.h, 0.0)
	Game.traffic.set_external(p.body(), Game.parked, [] as Array[CarBody])
	for i in 2500: Game.traffic.step(0.08)
	ok(Game.traffic.jams(0.3).size() > 0, "a jam behind it", Game.traffic.jams(0.05).size())
## Sights, the replay, the task of the day, one's own address.
func t_extras() -> void:
	await fresh({ "head": { "home": [60.0, -40.0] } })
	var p := Game.player
	ok(Vector2(p.x - 60.0, p.y + 40.0).length() < 60.0 and Game.places.owned.has("house:home"), "home", pt(p))
	var l := MapPackage.local({ "lat": 48.7786, "lon": 9.1782 }, 48.7876, 9.1782)
	ok(absf(l.y - 1000.8) < 1.5 and l.x == 0.0, "0.009 degrees north", l)
	var s := Game.sights
	ok(s.list.size() > 0, "something to see", s.list.size())
	var q: Dictionary = s.list[0]
	p.stand(q.x, q.y, q.h, 0.0); s._look = 0.0; s.update(0.01)
	var had := Game.money
	ok(s.use() and s.seen.size() == 1 and Game.money > had, "photographed")
	var v: Object = main.view.view
	v.watch(0.0, Vector3.ZERO, false)
	p.stand(p.x, p.y, p.h, 0.0)
	var from := Vector3(p.x, p.y, p.h)
	for i in 60: v.watch(1000.0 + i * 0.05, from + Vector3(i * 0.1, 0, 0), true); v.update(Game.traffic, 1.0, Game.parked, [] as Array[CarBody], [p.ped] as Array[PedBody])
	ok(absf(v.replay_length() - 2.95) < 0.1, "the last seconds are kept", v.replay_length())
	var at: Vector3 = v.replay(1.0)
	ok(absf(at.x - from.x - 3.9) < 0.15, "and played back", at.x - from.x)
	var d := Daily.new()
	d.day = Daily.today(); d.what = "taxi"; d.n = 0; d.done = false; d.row = 0
	d.note("taxi", 1); d.note("race", 1)
	ok(d.n == 1 and not d.done, "one of two")
	had = Game.money
	d.note("taxi", 1); d.note("taxi", 1)
	ok(d.done and d.row == 1 and Game.money == had + 400, "paid once", Game.money - had)
	DirAccess.remove_absolute(Daily.FILE)
	ok(Daily.LIST.keys().all(func(k: String) -> bool: return Feats.LIST.has(k) or k in ["photo"]), "tasks count what is counted", Daily.LIST.keys().filter(func(k: String) -> bool: return not Feats.LIST.has(k)))
## Armoured vans, goods with prices, fuel.
func t_money() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	k.on = true
	var made := false
	for i in 10: made = made or Game.vans.send()
	ok(made, "an armoured van sets out")
	var v := Game.vans.van
	var from := Vector2(v.car.x, v.car.y)
	for i in 15:        # it may have to wait at a junction first
		run(2.0)
		if Vector2(v.car.x, v.car.y).distance_to(from) > 8.0: break
	ok(Vector2(v.car.x, v.car.y).distance_to(from) > 8.0, "and drives", Vector2(v.car.x, v.car.y).distance_to(from))
	k.damage(v.car, 400.0, "impact"); Game.vans.update(0.01)
	ok(Game.vans.bags.size() >= 3 and k.level() >= 1 and Game.vans.van == null, "it opens", [Game.vans.bags.size(), k.heat])
	var b: Dictionary = Game.vans.bags[0]
	Game.money = 0; p.stand(b.x, b.y, b.h, 0.0); Game.vans.update(0.01)
	ok(Game.money >= 180, "a bag", Game.money)
	k.others.clear(); k.police.clear(); k.heat = 0.0
	# Goods.
	var g := Game.goods
	var all := Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == "trader")
	ok(all.size() >= 3, "traders", all.size())
	var q: Dictionary = all[0]
	p.stand(q.x, q.y, q.h, 0.0); Game.money = 10000
	ok(g.room() >= 8, "pockets")
	g.buy(q, "smokes", 5)
	ok(g.count() == 5 and Game.money == 10000 - 5 * Goods.rate(q, "smokes"), "bought")
	var dear: Dictionary = all[1]
	var there := Goods.rate(dear, "smokes")
	var had := Game.money
	g.sell(dear, "smokes")
	ok(g.count() == 0 and Game.money == had + 5 * there, "sold")
	g.trader(q)
	ok(Game.story.asking.options.size() == 5, "a list of prices", Game.story.asking)
	Game.story.asking = {}
	ok(range(1, 9).map(func(d: int) -> int: return Goods.rate(q, "watches", d)).max() > 1.3 * range(1, 9).map(func(d: int) -> int: return Goods.rate(q, "watches", d)).min(), "prices move")
	# Fuel.
	Settings.put("fuel", true)
	await fresh()
	p = Game.player
	ok(Fuel.on(), "filling stations")
	var l := Game.jobs.lanes()[0]
	var c := Game.new_car("car", l.x, l.y, l.h, l.yaw, 0xffffff, -77)
	p.enter(c); Game.fuel._left[c] = 0.0001
	var up := Intent.new(); up.up = true
	run(3.0, up)
	ok(Game.fuel.empty(c), "dry", Game.fuel.left(c))
	Settings.put("fuel", false)
## Robberies, businesses, the buyer and whose streets they are.
func t_trade() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var pl := Game.places
	var go := func(q: Dictionary) -> void: k.heat = 0.0; k.health = 100.0; p.stand(q.x, q.y, q.h, 0.0)
	var q := pl.nearest("food")
	go.call(q); Game.weapons.current = "pistol"; Game.holdup.luck = 0.0
	var had := Game.money
	pl.use()
	ok(_pick_option("Hands up"), "one can rob a shop", Game.story.asking)
	run(5.5, none, func() -> bool: k.health = 100.0; k.police.clear(); return false)
	ok(Game.money > had + 40 and k.level() >= 1, "money comes, and the police", [Game.money - had, k.heat])
	p.stand(Game.jobs.start.x, Game.jobs.start.y, Game.jobs.start.z, 0.0); run(0.2)
	ok(not Game.holdup.on() and Game.holdup.closed(q), "it is shut afterwards")
	# A business.
	q = pl.nearest("firm"); go.call(q); Game.money = Trade.cost(q)
	pl.use()
	ok(_pick_option("Buy it") and Game.trade.firms.has(q.id) and Game.money == 0, "a business bought", Game.money)
	k.on = true; Game.world.day += 1; seed(3)
	Game.trade._pay(1.0)
	ok(Game.money == Trade.income(q), "it pays", Game.money)
	Game.trade._day = Game.world.day
	ok(Game.trade.attack(q.id) and Game.jobs.target().x == q.x, "it is attacked")
	run(0.2)
	ok(Game.trade.raid.units.size() >= 3, "by several", Game.trade.raid)
	for u: Classic.Unit in Game.trade.raid.units.duplicate(): k.shot(u, p.x, p.y, 2.0); k.shot(u, p.x, p.y, 2.0)
	run(0.2)
	ok(Game.trade.raid.is_empty() and not Game.trade.firms[q.id].hurt and Game.jobs.state == "idle", "and defended", Game.trade.firms)
	# The buyer.
	q = pl.nearest("buyer"); go.call(q); pl._enter(q)
	ok(Game.trade.wants.size() == 3 and _pick_option("Where is") and Game.route.marker != Vector2.INF, "a list of three", Game.trade.wants)
	var w: Dictionary = Game.trade.wants[0]
	p.enter(Game.new_car(w.type, q.x, q.y, q.h, q.yaw, w.hex, -79)); p.car.hp = Classic.max_hp(p.car) / 2.0
	had = Game.money; pl._enter(q)
	ok(w.done and absi(Game.money - had - roundi(Trade.WORTH[w.type] * 0.05) * 10) <= 10, "half the car, half the price", Game.money - had)
	# Territory.
	var t := Game.turf
	var all := {}
	for c in t._cell: all[c] = true
	ok(range(5).all(func(i: int) -> bool: return all.has(i)), "every faction holds something", all.keys())
	t.clear()
	ok(t.gather(5.0, 200.0) and t._group.size() >= 2 and t._group[0].side_of == "turf", "their people stand about")
	var rep: int = Game.story.rep[t._of]
	var f := t._of
	k.knockdown(t._group[0].officer, p.x, p.y, true); p.stand(t._group[0].officer.x + 6.0, t._group[0].officer.y, 0.0, 0.0); k.others.erase(t._group[0]); run(0.1)
	ok(Game.story.rep[f] == rep - 1 and t._group.all(func(u: Classic.Unit) -> bool: return u.side_of == f), "and do not forgive", [Game.story.rep[f], rep])
	t.clear(); k.heat = 0.0
## Garages, shops and safe houses.
## Pieces with a shape of their own: they exist, keep to their budget, fit what is solid of them and stand in some room.
func t_furniture() -> void:
	Rooms.open()
	var lib: MeshLibrary = load("res://assets/models/furniture.res")
	var used := {}
	var put := {}
	for k: Dictionary in Rooms.data.kinds.values(): for q: Dictionary in k.get("put", []): for n: String in (q.prop if q.prop is Array else [q.prop]): put[n] = true
	put.planter = true                # halls of malls
	var wrong := []
	for n: String in put: if not Rooms.data.props.has(n): wrong.append(n)
	for n: String in Rooms.data.props:
		var d: Dictionary = Rooms.data.props[n]
		for q: Array in d.get("mesh", []): used[q[0]] = true; if lib.find_item_by_name(q[0]) < 0: wrong.append(q[0])
		if not d.has("mesh") or not d.has("solid"): continue
		if not put.has(n): wrong.append("nowhere: " + n)
		# Nobody walks into what is drawn, and nobody runs into what is not. Fronds give way, and at a bar one leans between the stools.
		if n.begins_with("bar") and n != "barber_chair" or d.mesh.any(func(q: Array) -> bool: return q[0] == "plant_fern"): continue
		var b := Rooms.mesh_of(n).get_aabb()
		for i in 2:
			var half := maxf(absf(b.position[i * 2]), absf(b.end[i * 2]))
			if absf(half - d.solid[i] / 2.0) > 0.16: wrong.append([n, "deep" if i == 0 else "wide", snappedf(half * 2.0, 0.01), d.solid[i]])
	ok(wrong.is_empty(), "furniture is there and as big as it is solid", wrong)
	var heavy := []
	for i in lib.get_item_list():
		var m := lib.get_item_mesh(i) as ArrayMesh
		if m.surface_get_array_index_len(0) > 4500 or m.get_meta("far").size() > 2400 or not used.has(lib.get_item_name(i)): heavy.append(lib.get_item_name(i))
		for l: String in m.get_meta("looks"): if not Rooms.data.looks.has(l): heavy.append(l)
	ok(heavy.is_empty(), "within the budget, and all of it in use", heavy)
func t_indoors() -> void:
	await fresh()
	var p := Game.player
	var u := Game.indoors
	var k := Game.classic
	Settings.values.interiors = true
	# Every kind of house: all rooms connected, one place where one is served.
	Rooms.open()
	var shut: Array[String] = []
	for name: String in Rooms.data.houses:
		for salt in 6:
			var h := House.make(name, Vector2.ZERO, salt * 1.1, salt)
			if h.desk().is_empty() or h.links.size() != h.rooms.size() - 1: shut.append("%s %d" % [name, salt])
			for r in h.rooms.size(): if h.spot(r) == Vector2.INF and r == 0: shut.append("%s %d entrance" % [name, salt])
	ok(shut.is_empty(), "houses to walk through", shut)
	ok(Places.KINDS.keys().all(func(q: String) -> bool: return q in ["fuel", "race", "garage"] or not Indoors.HOUSES.has(q) or Rooms.data.houses.has(Indoors.HOUSES[q])), "every door has its house")
	var q := Game.places.nearest("food")
	Game.world.hour = 12.0; Game.money = 500; k.health = 40.0
	p.stand(q.x, q.y, q.h, 0.0); run(0.1)
	ok(Game.places.use() and u.on() and p.h < Below.EDGE and not Game.map.blocked(p.x, p.y, p.h), "in", p.h)
	ok(not Game.world._tiles.visible, "the city is not drawn")
	ok(u._clerk != null and u._folk.size() > 0, "somebody is there", u._folk.size())
	ok(Game.save.capture().player.h > -5.0, "the save is in front of the door")
	var way := u.house.path(pt(p), u._desk.serve)
	ok(way.size() > 1, "a way to the counter", way.size())
	p.stand(u._desk.serve.x, u._desk.serve.y, House.DEPTH, 0.0); run(0.1)
	ok(u.near() == "desk" and u.use() and _pick_option("Meal") and k.health == 100.0, "a meal at the counter", k.health)
	# The police in the street above does not reach through the ceiling.
	k.heat = 2.0
	var o := k.add_gang("nightshift", p.x + 0.5, p.y, q.h, 0xffffff, "pistol"); o.awake = true
	run(2.0)
	ok(u.on() and k.health == 100.0 and not k.frozen(), "nobody shoots through the ceiling", k.health)
	k.others.erase(o); k.heat = 0.0
	# A haircut.
	var pl := Game.places
	k.heat = 2.0; k.seen = 30.0; k._changed = 0; Game.money = 500
	pl.counter({ "id": "barber:0:0", "kind": "barber", "word": "HAIR", "x": p.x, "y": p.y, "h": p.h, "yaw": 0.0 })
	ok(_pick_option("Haircut") and _pick_option("Short") and pl.hair.cut == "crop" and k.heat == 1.0, "a haircut, and half the police look for somebody else", [pl.hair, k.heat])
	ok(_pick_option("Beard") and _pick_option("Moustache") and _pick_option("Colour") and _pick_option("Black") and k.heat == 1.0 and Game.money == 380, "the second one fools nobody", [pl.hair, k.heat, Game.money])
	ok(pl.capture().hair == pl.hair and Cast.looks(pl.hair).size() == Cast.looks().size() + 20, "kept, and shown")
	pl.hair = {}; pl.groom(); k.heat = 0.0; Game.story.asking = {}
	# A robbery, and out.
	var clerk := u._clerk
	Game.holdup.start(Game.places._at if Game.places._at else q); run(0.2)
	ok(Game.holdup.on() and Game.holdup.owner == clerk and u._clerk == null, "the one behind the counter is robbed")
	Game.holdup._end(); k.heat = 0.0
	p.stand(u.house.at.x, u.house.at.y, House.DEPTH, 0.0)
	ok(u.near() == "door" and u.use() and not u.on() and p.h > -5.0 and Game.world._tiles.visible, "out")
	ok(k.others.filter(func(v: Classic.Unit) -> bool: return v.officer and v.officer.h < Below.EDGE).is_empty(), "and nobody is left below")
	# Something to fetch, with guards.
	u.goal = { "id": q.id, "guards": 2, "faction": "nightshift", "guns": ["pistol"], "taken": false }
	Settings.values.interiors = false
	p.stand(q.x, q.y, q.h, 0.0); run(0.1); Game.places.use()
	ok(u.on() and u._loot != null and u.goal.foes.size() > 0, "a mission opens the door anyway", u.goal.get("foes", []).size())
	p.stand(u._loot_at.x, u._loot_at.y, House.DEPTH, 0.0); u.update(0.05)
	ok(u.goal.taken, "the case")
	u.leave(); u.goal = {}
	Settings.values.interiors = true
	var job := Game.endless.make("inside")
	ok(job.steps[0].type == "fetch" and Game.story._begin(job.steps[0]) and u.goal.has("id"), "a job behind a door", job.steps[0])
	u.goal = {}
	for kind: String in ["office", "depot"]: ok(Game.places.list.any(func(v: Dictionary) -> bool: return v.kind == kind), "there is a door to: " + kind)
func t_places() -> void:
	await fresh({ "head": { "id": "places-1", "name": "P", "map": "test-town", "place": "T", "half": 300.0, "seed": 5, "secs": 0.0, "day": 1, "money": 0, "missions": 0, "played": 0.0, "format": 1, "picture": PackedByteArray() } })
	var p := Game.player
	var k := Game.classic
	var pl := Game.places
	Settings.values.interiors = false          # the counters alone; the rooms have a test of their own (indoors)
	var n := {}
	for q in pl.list: n[q.kind] = n.get(q.kind, 0) + 1
	ok((Places.KINDS.keys().filter(func(k: String) -> bool: return k != "fuel")).all(func(kind: String) -> bool: return n.get(kind, 0) >= Places.KINDS[kind].n[0]), "every city has them all", n)
	ok(pl.list.any(func(q: Dictionary) -> bool: return q.word != ""), "shops stand at their signs", Game.map.signs().size())
	var go := func(kind: String) -> Dictionary:
		var q := pl.nearest(kind)
		p.stand(q.x, q.y, q.h, 0.0); run(0.1)
		return q
	Game.money = 5000
	var guns: Dictionary = go.call("guns")
	ok(pl.use() and _pick_option("Body armour") and k.armour == 100.0 and Game.money == 4700, "body armour bought", Game.money)
	run(0.1); go.call("food"); k.health = 40.0; pl.use()
	ok(_pick_option("Meal") and k.health == 100.0, "a meal", k.health)
	go.call("clothes"); pl.use(); k.heat = 2.0; k.seen = 30.0
	ok(_pick_option("Jacket") and k.heat == 1.0 and p.ped.shirt_hex != Places.JACKETS[0], "a new jacket: half the heat", k.heat)
	var look: int = p.ped.shirt_hex
	# The garage: repair, paint, leave, take.
	var g: Dictionary = go.call("garage")
	p.enter(Game.new_car("van", g.x, g.y, g.h, g.yaw, 0x123456, -66)); p.car.hp = 60.0
	run(0.2)
	ok(_pick_option("Repair") and p.car.hp == Classic.max_hp(p.car), "repaired", Game.story.asking)
	ok(_pick_option("New paint") and p.car.color != 0x123456, "painted")
	var paint := p.car.color
	pl._enter(g)
	ok(_pick_option("Leave it here") and p.mode == PlayerBody.FOOT and pl.stored.size() == 1, "left in the garage")
	run(1.5)
	# A bed of one's own.
	var home: Dictionary = go.call("house")
	Game.money = home.price; pl.use()
	ok(_pick_option("Buy it") and pl.owned.has(home.id) and Game.money == 0, "a safe house")
	run(0.1); var day: int = Game.world.day
	pl.use()
	ok(_pick_option("morning") and Game.world.hour == 8.0 and Game.world.day >= day, "slept")
	k.bust("knockout"); run(4.0)
	ok(pt(p).distance_to(Vector2(home.x, home.y)) < 3.0, "waking up at home")
	Game.save.write()
	var s := SaveGame.read("places-1")
	await fresh({ "head": s[0], "state": s[1] })
	p = Game.player
	ok(pl.owned.has(home.id) and pl.stored.size() == 1 and p.ped.shirt_hex == look, "kept with the world", [pl.owned, pl.stored.size()])
	g = go.call("garage"); pl._enter(g)
	ok(_pick_option("van") and p.mode == PlayerBody.CAR and p.car.type == "van" and p.car.color == paint and pl.stored.is_empty(), "taken out again")
	SaveGame.remove("places-1")
	ok(guns.size() > 0, "found")
## The garage of a safe house: a door that opens for a vehicle, a room in the wall, and what stands in it. And the tow truck.
## Courtyards nobody gets into, what one can jump onto and climb over.
func t_obstacles() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5 }); main.menu.visible = false
	var m := Game.map
	var p := Game.player
	p.wades = false
	ok(Game.jobs._every.size() > Game.jobs._walks.size() and Game.jobs._walks.size() > Game.jobs._every.size() * 0.9, "some courtyards are closed", [Game.jobs._every.size(), Game.jobs._walks.size()])
	ok(Game.places.list.all(func(q: Dictionary) -> bool: return m.on_foot_to_street(q.x, q.y, q.h)), "every place can be walked to from a street")
	var houses: Array = Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == "house")
	Game.places.restore({ "owned": ["house:1:1", houses[0].id] })
	ok(Game.places.owned.size() == 2 and Game.places.owned.has(houses[0].id), "a house that is gone is replaced", Game.places.owned.keys())
	# How high a jump goes: over a car, not onto a van.
	var lane := Game.jobs.near_lane(p.x, p.y, 200.0)
	p.stand(lane.x, lane.y, lane.h, lane.yaw)
	var none: Array[CarBody] = []
	var top := 0.0
	p.air = true; p.vz = PlayerBody.JUMP * sqrt(Game.size); p.fall_top = p.h
	while p.air: p.update(0.01, Intent.new(), none); top = maxf(top, p.h - lane.h)
	ok(top > 1.5 * Game.size and top < 1.9 * Game.size, "a jump", top)
	# Onto a car at a run, and it holds; then the car drives off with the player on it.
	var u := Vector2.from_angle(lane.yaw)
	var c := Game.new_car("car", lane.x + u.x * 6.5, lane.y + u.y * 6.5, lane.h, lane.yaw, 0xffffff, -8500)
	var cars: Array[CarBody] = [c]
	var go := Intent.new(); go.up = true; go.run = true
	p.v = 5.0
	while absf(Vector2(c.x - p.x, c.y - p.y).length()) > c.L / 2.0 + 1.6: p.update(0.02, go, cars)
	p.air = true; p.vz = PlayerBody.JUMP * sqrt(Game.size); p.fall_top = p.h
	for i in 200:
		p.update(0.02, go if p.air else Intent.new(), cars)
		if not p.air and absf(p.v) < 0.1: break
	ok(p.h > lane.h + 0.5, "on the car", p.h - lane.h)
	var at := Vector2(p.x, p.y)
	c.v = 3.0
	for i in 20: c.place(c.x + u.x * 0.06, c.y + u.y * 0.06, c.h, c.yaw); p.update(0.02, Intent.new(), cars)
	ok(Vector2(p.x, p.y).distance_to(at) > 0.9 and p.h > lane.h + 0.5, "it rides along", Vector2(p.x, p.y).distance_to(at))
	# A van is climbed from standing.
	c = Game.new_car("van", lane.x + u.x * 4.0, lane.y + u.y * 4.0, lane.h, lane.yaw + PI, 0xffffff, -8501)
	Game.parked.add(c); cars = [c]
	p.stand(c.x - u.x * (c.L / 2.0 + 0.45), c.y - u.y * (c.L / 2.0 + 0.45), lane.h, lane.yaw)
	ok(p.jump() and p.climbs > 0.0, "up the van")
	for i in 300: if p.climbs > 0.0: p.update(0.02, Intent.new(), cars)
	for i in 30: p.update(0.02, Intent.new(), cars)
	ok(p.h > lane.h + 1.0, "on the van", p.h - lane.h)
	Game.parked.erase(c)
	# Over a fence, down behind it.
	var over := 0; var tried := 0
	for q: Dictionary in Game.jobs._walks:
		if tried >= 8: break
		for a in 8:
			var d := Vector2.from_angle(a * TAU / 8.0)
			var hit := NAN
			var s := 0.0
			while s < 6.0 and is_nan(hit):
				s += 0.3
				hit = m.fence_top(q.x + d.x * s, q.y + d.y * s, q.h, 0.1)
				if is_nan(hit) and m.blocked(q.x + d.x * s, q.y + d.y * s, q.h): break
			if is_nan(hit) or s < 0.9 or hit < q.h + 0.9 or hit > q.h + 3.0: continue
			p.stand(q.x + d.x * (s - 0.6), q.y + d.y * (s - 0.6), q.h, d.angle())
			if not p._over_fence(d): continue
			tried += 1
			for i in 300: p.update(0.02, Intent.new(), none)
			if (Vector2(p.x - q.x, p.y - q.y)).dot(d) > s and absf(p.h - q.h) < 1.5 and not p.air: over += 1
			break
	ok(tried > 2 and over == tried, "over the fence", [over, tried])
	# Every place on the map has a picture, and the sheet holds them all.
	var shown := Places.KINDS.keys().filter(func(id: String) -> bool: return id != "store")      # a shop in a mall is on no map
	ok(shown.all(func(id: String) -> bool: return id in MapIcons.NAMES) and MapIcons.SIGNS.values().all(func(t: String) -> bool: return t in MapIcons.NAMES), "pictures for all places")
	ok(MapIcons.SHEET.get_width() == MapIcons.CELL * 8 and MapIcons.SHEET.get_height() == MapIcons.CELL * ceili(MapIcons.NAMES.size() / 8.0), "the sheet", MapIcons.SHEET.get_size())
	ok(shown.all(func(id: String) -> bool: return id in MapIcons.RANK), "and a rank")
	# Whole houses only for developers.
	ok(is_equal_approx(p._reach(), 3.05), "three metres")
	Settings.values.dev = true; Settings.values.climb_all = true
	ok(p._reach() == 21.0, "fronts for developers")
	Settings.values.dev = false; Settings.values.climb_all = false
	p.wades = true
func t_console() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5 }); main.menu.visible = false
	var c: Console = main.console
	Settings.values.dev = false; main.open_console()
	ok(not c.writing, "not without developer mode")
	Settings.values.dev = true; main.open_console()
	ok(c.writing, "open")
	for k: String in Console.COMMANDS: ok(c.has_method("_c_" + k), "there is " + k)
	var p := Game.player
	c.enter("tp garage")
	var g := Game.places.nearest("garage")
	ok(Vector2(p.x - g.x, p.y - g.y).length() < 12.0, "there", [p.x, p.y])
	Game.money = 0; c.enter("money 500"); ok(Game.money == 500, "money")
	c.enter("time 21:30"); ok(absf(Game.world.hour - 21.5) < 0.01, "late", Game.world.hour)
	NetLog.note("http", "hello"); c._process(0.1); ok("hello" in c._said[-1], "the network in the console", c._said[-1])
	c.enter("net off"); NetLog.note("http", "again"); c._process(0.1); ok("again" not in c._said[-1] and "again" in c.enter("net 1"), "only when asked"); c.enter("net on")
	c.enter("weather rain"); ok(Game.world.weather.preset == "rain", "rain")
	c.enter("weather clear")
	var n := Game.parked.size()
	ok(c.enter("car van") == "van" and Game.parked.size() == n + 1, "a van")
	ok(c.enter("tow") == "1" and Game.parked.size() == n, "towed")
	ok(c.enter("set pitch 900") == "pitch = 85", "within its range", c.enter("set pitch")); c.enter("set pitch 55")
	ok(c.enter("set theme nonsense") != "theme = nonsense" and Settings.values.theme != "nonsense", "no theme that is not there")
	ok("nonsense" in c.enter("nonsense"), "no such command")
	ok(c.complete("weat") == "weather " and c.complete("weather sto") == "weather storm ", "completed", [c.complete("weat"), c.complete("weather sto")])
	for k: String in ["help", "help tp", "places", "pos", "missions", "health", "heat", "own", "set", "cheat", "give", "season", "climb", "climb", "god", "god", "speed 50", "speed 100", "up 5", "fix", "skip", "fail", "tp home", "tp mission", "tp car", "tp marker"]: ok(c.enter(k) != "", "answers " + k)
	c.enter("close"); ok(not c.writing, "closed")
	Settings.values.dev = false
func t_malls() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap")
	main.start({ "seed": 5 }); main.menu.visible = false
	var p := Game.player
	var u := Game.indoors
	var k := Game.classic
	Settings.values.interiors = true
	Game.world.hour = 12.0
	var q := Game.places.nearest("mall")
	ok(not q.is_empty(), "a mall in the city")
	if q.is_empty(): return
	var gates := Malls.doors(q)
	ok(gates.size() > 1 and gates.all(func(g: Dictionary) -> bool: return not Game.map.blocked(g.x, g.y, g.h) and Game.map.on_foot_to_street(g.x, g.y, g.h)), "with more than one entrance", gates.size())
	# However the dice fall.
	var bad := []
	for salt in 5:
		var h := Mall.build(Vector2.ZERO, salt * 0.9, salt, 2 + salt % 3)
		var from := h.point(1.2, 0.0)
		for s in h.shops: if s.desk.is_empty() or h.path(from, s.desk.serve, h.low, s.z).is_empty(): bad.append([salt, s.word, s.up, s.wide])
		for e in h.exits.slice(1): if h.path(from, e.at, h.low, h.low).is_empty(): bad.append([salt, "exit"])
		if not h.shops.any(func(s: Dictionary) -> bool: return s.kind == "jewel"): bad.append([salt, "no jeweller"])
	ok(bad.is_empty(), "every shop and every exit can be reached", bad)
	p.stand(gates[0].x, gates[0].y, gates[0].h, 0.0); run(0.1)
	ok(u.enter(gates[0]) and u.mall and p.h < Below.EDGE and not Game.world._tiles.visible and not Game.map.blocked(p.x, p.y, p.h), "in, and the city is gone", p.h)
	var m := u.mall
	for i in 200: u.update(0.05)
	var off := u._folk.filter(func(g: Dictionary) -> bool: var o: PedBody = g.unit.officer; return absf(o.h - m.low) > 0.1 and absf(o.h - Mall.UP) > 0.1 and absf(m.local(Vector2(o.x, o.y)).y) > 1.3)
	ok(u._folk.size() > 20 and off.is_empty(), "people on both floors", [u._folk.size(), off.size()])
	# A meal, on whichever floor it is.
	var one: Dictionary = m.shops.filter(func(s: Dictionary) -> bool: return s.kind == "food")[0]
	Game.money = 500; k.health = 40.0
	p.stand(one.desk.serve.x, one.desk.serve.y, one.z, 0.0); u.update(0.05)
	ok(u.shop.id == one.q.id and u.near() == "desk" and u.use() and _pick_option("Meal") and k.health == 100.0, "served in one of its shops", k.health)
	# The jeweller upstairs.
	var gold: Dictionary = m.shops.filter(func(s: Dictionary) -> bool: return s.kind == "jewel")[0]
	p.stand(gold.desk.serve.x, gold.desk.serve.y, gold.z, 0.0); u.update(0.05)
	ok(Game.marks.cases.size() >= 4 and absf(Game.marks.cases[0].h - Mall.UP) < 0.1, "with showcases", Game.marks.cases.size())
	k.heat = 0.0; Game.marks.strike(Game.marks.cases[0], 999.0)
	ok(u._rang and k.heat > 2.0, "the alarm", k.heat)
	for i in 80: u.update(0.05)
	ok(Game.map.blocked(m.point(one.u, one.side * 7.12).x, m.point(one.u, one.side * 7.12).y, one.z) and not Game.map.blocked(m.point(gold.u, gold.side * 7.12).x, m.point(gold.u, gold.side * 7.12).y, gold.z), "shutters on all shops but this one")
	ok(u._angry.size() == 3 and u._guards.is_empty(), "security is no longer polite")
	# The police come in by the door next to their car, and up the escalator.
	for g in u._angry: k.others.erase(g)
	u._angry.clear()
	var car := k.police_car(gates[1].x, gates[1].y, gates[1].h, 0.0)
	k.heat = 1.0; u._police(3.0)
	ok(car.officer != null and absf(car.officer.h - m.low) < 0.1, "police inside")
	if car.officer:
		for i in 900:
			k._step_officer(car, pt(p), 0.05); k._t += 0.05
			if absf(car.officer.h - p.h) < 0.1 and Vector2(car.officer.x, car.officer.y).distance_to(pt(p)) < 1.0: break
		ok(absf(car.officer.h - p.h) < 0.1 and Vector2(car.officer.x, car.officer.y).distance_to(pt(p)) < 1.0, "upstairs, and next to the player", m.local(Vector2(car.officer.x, car.officer.y)))
	# Out by another door.
	var last: Dictionary = m.exits[-1]
	p.stand(last.at.x, last.at.y, m.low, 0.0); u.update(0.05)
	ok(u.near() == "door", "the way out")
	u._pick_gate(); u.leave()
	ok(not u.on() and Vector2(p.x - gates[-1].x, p.y - gates[-1].y).length() < 0.1 and p.h > -5.0 and Game.world._tiles.visible, "out in another street")
	ok(car.officer == null and k.others.filter(func(v: Classic.Unit) -> bool: return v.officer and v.officer.h < Below.EDGE).is_empty() and Game.marks.cases.is_empty(), "nobody is left below")
	k.police.clear(); k.heat = 0.0
	# Lamps that throw shadows stay at their place while nobody goes anywhere.
	var all_real: bool = Game.world.lights.full
	Game.world.lights.full = true; Settings.values.room_shadows = true
	u.enter(gates[0]); u.update(0.2)
	var lit := u._lights._spots.filter(func(l: SpotLight3D) -> bool: return l.visible and l.shadow_enabled)
	var spots := lit.map(func(l: SpotLight3D) -> Vector3: return l.position)
	p.x += 0.3; u.update(0.2)
	ok(lit.size() in range(3, 9) and lit.map(func(l: SpotLight3D) -> Vector3: return l.position).filter(func(v: Vector3) -> bool: return v in spots).size() >= lit.size() - 1, "lamps with shadows", lit.size())
	Settings.values.room_shadows = false; u.update(0.2)
	ok(not u._lights._spots.any(func(l: SpotLight3D) -> bool: return l.shadow_enabled), "and without")
	Settings.values.room_shadows = true; Game.world.lights.full = all_real; u.leave()
	# At night.
	Game.world.hour = 2.0
	ok(not Game.places.is_open(q), "shut at night")
	ok(Game.holdup.closed(gates[1]) and Game.holdup.closed(gold.q), "and for a while after a robbery")
	u.enter(gates[0])
	ok(u._folk.size() == 3 and m != u.mall, "only security", u._folk.size())
	for i in 3: u.update(0.05)
	if not u._rang:               # one may have stood at the door
		var eye: PedBody = u._guards[0].officer
		p.stand(eye.x + 0.1, eye.y, eye.h, 0.0); u.update(0.05)
	ok(u._rang, "until one of them looks")
	u.leave()
func t_garages() -> void:
	await main.world.load_map("res://maps/stuttgart-small.fmap")
	var head := { "id": "garage-1", "name": "G", "map": "stuttgart-small", "place": "S", "half": 600.0, "seed": 5, "secs": 0.0, "day": 1, "money": 0, "missions": 0, "played": 0.0, "format": 1, "mode": "story", "created": 0.0, "picture": PackedByteArray() }
	main.start({ "seed": 5, "head": head }); main.menu.visible = false
	var p := Game.player
	var g := Game.garages
	var pl := Game.places
	Game.classic.set_enabled(false)
	var q := pl.find("house:home")
	p.stand(q.x, q.y, q.h, q.yaw)
	for i in 200: run(0.1); await get_tree().process_frame; if g.all.has("house:home"): break
	var o: Garages.Bay = g.all.get("house:home")
	ok(o != null and o.at.distance_to(Vector2(q.x, q.y)) < 30.0, "a garage next to the entrance", o.at if o else null)
	if o == null: return
	var spot := func(t: float) -> Vector2: return o.at + o.into * t
	var inside: Vector2 = spot.call(3.6)
	ok(Game.map.blocked(inside.x, inside.y, o.h), "shut: a wall")
	# In, with a dented car.
	var far: Vector2 = spot.call(-5.5)
	for c: CarBody in Game.boxes_near(far.x, far.y, 7.0, null): if c.is_simulated(): Game.traffic.remove_vehicle(c)
	var c := Game.new_car("car", far.x, far.y, o.h, o.into.angle(), 0x2f5d8a, -77)
	p.enter(c); c.hp = 20.0; c.dents = 21; c.used = true
	run(0.2)
	ok(Game.towing.last == c, "the last vehicle is known")
	run(2.0, Intent.parked())
	ok(o.open == 1.0 and not Game.map.blocked(inside.x, inside.y, o.h) and absf(Game.map.height(inside.x, inside.y, o.h) - o.h) < 0.01, "the door opens for a vehicle", o.open)
	var gas := Intent.new(); gas.up = true; gas.gas = 0.5
	run(6.0, gas, func() -> bool: return o.t(p.x, p.y) > 2.2)
	run(2.0, Intent.parked())
	ok(g.bay_at(p.x, p.y, p.h) == o and c.hp == Classic.max_hp(c) and c.dents == 0, "in, and repaired", [o.t(p.x, p.y), c.hp, c.dents])
	main.use(); run(2.5)
	ok(p.mode == PlayerBody.FOOT and o.open == 1.0, "no door shuts on the player")
	var s := Game.save.capture()
	ok(s.places.housed["house:home"].size() == 1 and not s.cars.any(func(d: Dictionary) -> bool: return d.color == 0x2f5d8a), "saved meanwhile, it counts as put away")
	ok(Vector2(s.player.x, s.player.y).distance_to(o.at) < 2.0 and o.t(s.player.x, s.player.y) < 0.0, "and the player as standing outside")
	var out: Vector2 = spot.call(-7.0); p.stand(out.x, out.y, o.h, 0.0); run(3.0)
	ok(o.open == 0.0 and pl.housed["house:home"].size() == 1 and not Game.parked.has(c) and Game.map.blocked(inside.x, inside.y, o.h), "shut, and kept", pl.housed)
	# Back on foot, and out with it.
	out = spot.call(-2.0); p.stand(out.x, out.y, o.h, 0.0); run(2.0)
	ok(o.open == 1.0 and o.car and o.car.color == 0x2f5d8a and pl.housed["house:home"].is_empty(), "there it stands")
	var mine := o.car
	Game.parked.erase(mine); p.enter(mine)
	run(7.0, gas, func() -> bool: return o.t(p.x, p.y) < -5.0)
	ok(o.t(p.x, p.y) < -4.0, "and out again", o.t(p.x, p.y))
	# Left somewhere, and the world saved.
	p.exit(true); Game.parked.add(mine); p.stand(p.x + 1.0, p.y, p.h, 0.0); run(3.0)
	s = Game.save.capture()
	var at := Vector2(mine.x, mine.y)
	main.start({ "seed": 5, "head": head, "state": s }); main.menu.visible = false
	var l := Game.towing.last
	ok(l and l.type == "car" and l.color == 0x2f5d8a and Vector2(l.x, l.y).distance_to(at) < 0.1, "the last vehicle stands where it was left", l)
	# The tow truck: not at once, not before the door, but from the middle of the street.
	Game.classic.set_enabled(false)
	var lane := {}
	for w: Dictionary in Game.jobs.lanes(): if Vector2(w.x, w.y).distance_to(at) > 300.0: lane = w; break
	p = Game.player
	run(2.5); Game.towing.left[l] = Game.now - 9999.0; Game.parked.erase(l); l.place(q.x, q.y, q.h, 0.0); Game.parked.add(l)
	var b: Vector2 = Vector2(lane.x, lane.y)
	p.stand(b.x, b.y, lane.h, 0.0); run(3.0)
	ok(Game.parked.has(l) or Towing.blocks(l), "at the own door it may stand")
	if not Game.parked.has(l): Game.towing.last = l
	Game.parked.erase(l); l.place(lane.x, lane.y, lane.h, lane.yaw); Game.parked.add(l)
	p.stand(at.x, at.y, o.h, 0.0); Game.towing.left[l] = Game.now - Towing.BLOCKS + 20.0
	var said: Array[String] = []
	var ear := func(t: String) -> void: said.append(t)
	Bus.note.connect(ear)
	run(5.0); ok(Game.parked.has(l), "not at once")
	run(25.0); Bus.note.disconnect(ear)
	ok(not Game.parked.has(l) and said.any(func(t: String) -> bool: return "towed" in t), "towed away, and said so", said)
## A race the player drives like the rivals do, and what cyclists do meanwhile.
func t_race() -> void:
	for type: String in ["car", "bicycle"]:
		await fresh()
		var p := Game.player
		Game.classic.set_enabled(type == "car")
		var q := Game.places.nearest("race")
		p.enter(Game.new_car(type, q.x, q.y, q.h, q.yaw, 0xffffff, -77))
		run(0.2)
		ok(_pick_option("Race for"), "the start of a race asks", Game.story.asking)
		var c := Game.race
		ok(c.on and c._riders.size() == 3 and c._pts.size() >= 3 and Game.jobs.target().label != "", "three rivals", [c._riders.size(), c._pts.size()])
		var at := pt(p)
		var gas := Intent.new()
		gas.up = true
		run(1.0, gas)
		ok(pt(p).distance_to(at) < 0.5, "nobody starts early")
		# On the bicycle the player only watches: the rivals must get there. In the car: from point to point.
		var bikes := 0
		var home := 0
		for i in 30 * 330:
			if not c.on: break
			if type == "car" and i % 60 == 59: var g := c._pts[c._i]; p.car.place(g.x, g.y, g.h, p.yaw); p.enter(p.car)
			main.advance(1.0 / 30.0, Intent.parked())
			if i % 300 == 0: bikes = maxi(bikes, Game.traffic.metrics().bicycles)
			home = maxi(home, c._riders.filter(func(r: Dictionary) -> bool: return r.done).size())
		ok(not c.on and Game.jobs.state == "idle", "over", [c._t, c._i])
		ok(bikes > 1, "cyclists in the traffic", bikes)
		if type == "car": ok(c.best.size() == 1 and Game.money == 120, "a time to beat", [c.best, Game.money])
		else: ok(home == 3, "all rivals finish", [home, c._t])
## Every material has its layers in both sizes of the sheets.
func t_textures() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Materials.DIR + "materials.json")).materials
	var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Materials.DIR + "surfaces.json"))
	var sheets := {}
	for n: String in ["fine", "mid"]:
		var a: TextureLayered = load(Materials.DIR + n + ".webp")
		var b: TextureLayered = load(Materials.DIR + n + "_half.webp")
		ok(a.get_layers() == b.get_layers() and a.get_width() == b.get_width() * 2, "%s sheet in two sizes" % n, [a.get_layers(), a.get_width(), b.get_layers(), b.get_width()])
		sheets[n] = a.get_layers()
	var bad := []
	for k: String in m:
		if m[k].mode == "painted" and not p.materials.has(k): bad.append(k)
		if m[k].mode == "prop" and m[k].layer + p.first_prop >= sheets.mid: bad.append(k)
	for k: String in p.materials:
		if not m.has(k) and not Materials.MORE.has(k): bad.append(k)
		for l: float in p.materials[k].layers: if l >= sheets[p.materials[k].sheet]: bad.append(k)
	ok(bad.is_empty(), "every material finds its layers", bad)

## Every text has a German one, and vehicles bend as they should.
## Questions by controller: D-pad and stick, A takes, B leaves, and nothing else happens by it.
func t_answers() -> void:
	await fresh()
	var pad := Gamepad.new(); var s := Game.story; var got := [-1]
	var none: Array[String] = []
	var frame := func(held: Array, stick := Vector2.ZERO, free := true, others := none, dt := 0.02) -> Array[String]:
		var d := {}
		for b: int in held: d[b] = true
		var r: Array[String] = pad.answer(s.asking, d, stick, free, others, dt)
		for w in r: if w.begins_with("ask_"): main._action(w)
		return r
	var open := func() -> void:
		got[0] = -1; var o: Array[Array] = []
		for i in 3: o.append([str(i), func() -> void: got[0] = i])
		Game.places._ask("Shop", o); frame.call([]); pad._since -= 1000
	open.call(); frame.call([JOY_BUTTON_DPAD_DOWN]); frame.call([JOY_BUTTON_DPAD_DOWN]); ok(s.asking.at == 1, "the D-pad steps once", s.asking.at)
	frame.call([]); frame.call([], Vector2(0, 1)); ok(s.asking.at == 2, "so does the stick")
	frame.call([], Vector2(0, 1), true, none, 0.5); ok(s.asking.at == 3, "held it goes on")
	frame.call([]); frame.call([JOY_BUTTON_DPAD_UP]); frame.call([]); frame.call([Keys.yes()])
	ok(got[0] == 2 and s.asking.is_empty(), "A takes it", got)
	open.call(); frame.call([Keys.no()]); ok(got[0] == -1 and s.asking.is_empty(), "B leaves", got)
	open.call(); var left: Array[String] = frame.call([JOY_BUTTON_DPAD_UP], Vector2.ZERO, true, ["zoom_in", "jump", "app"] as Array[String])
	ok(left == (["ask_prev", "app"] as Array[String]), "no zoom, no jump", left)
	frame.call([]); frame.call([Keys.yes()], Vector2.ZERO, false); ok(not s.asking.is_empty(), "the handbrake is no answer")
	frame.call([JOY_BUTTON_Y], Vector2.ZERO, false, ["use"] as Array[String]); ok(s.asking.is_empty(), "Y is, at the wheel too")
	Game.places._ask("Shop", [["a", Callable()]] as Array[Array]); frame.call([Keys.yes()], Vector2(0, 1)); frame.call([Keys.yes()], Vector2(0, 1))
	ok(s.asking.at == 0, "what was held before it came is none")
	s.ask("Which?", ["a", "b"], func(_i: int) -> void: pass); frame.call([]); pad._since -= 1000; frame.call([Keys.no()]); ok(not s.asking.is_empty(), "a choice of the story has to be made"); s.asking = {}
	# The right stick in the ring, as before; the buttons turn it as well.
	Settings.values.swap_ab = true; open.call(); frame.call([JOY_BUTTON_B]); ok(got[0] == 0, "swapped"); Settings.values.swap_ab = false
## Turn mode: held, Ctrl or LT keep the view where it is, and they walk sideways.
func t_teeth() -> void:
	await fresh()
	var w := Game.weapons
	var o := PedBody.new()
	Weapons.act(o, 5, 0.2)
	ok(o.move == 5 and o.strike > 0.0, "who shoots is seen to")
	for i in 10: w.update(0.03)
	ok(o.move == 5 and o.strike > 0.9 and o.strike < 1.0, "and stays grim for a moment")
	for i in 15: w.update(0.03)
	ok(o.move == 0 and o.strike == 0.0 and Weapons._acts.is_empty(), "then it is over")
	w._move(1, 0.3)
	for i in 12: w.update(0.03)
	ok(Game.player.ped.strike > 0.9, "the player too")
	for i in 15: w.update(0.03)
	ok(Game.player.ped.move == 0, "until it is over")
func t_strafe() -> void:
	await fresh()
	var p := Game.player
	Settings.values.controls = "turn"
	var way := func(keys: Array) -> Vector2:
		for a: String in keys: Input.action_press(a)
		var k: Intent = main._read_input(0.02)
		for a: String in keys: Input.action_release(a)
		if k.left or k.right or k.up or k.down or not is_nan(k.face): return Vector2.INF
		return k.move.rotated(-p.yaw)
	ok(way.call(["left"]) == Vector2.INF, "without it A turns")
	ok(way.call(["strafe", "left"]).is_equal_approx(Vector2(0, 1)) and way.call(["strafe", "right"]).is_equal_approx(Vector2(0, -1)) and way.call(["strafe", "down"]).is_equal_approx(Vector2(-1, 0)), "to the sides and back")
	var at := Vector2(p.x, p.y); var yaw := p.yaw
	for i in 40:
		Input.action_press("strafe"); Input.action_press("right")
		p._walk(0.02, main._read_input(0.02), [] as Array[CarBody])
	Input.action_release("strafe"); Input.action_release("right")
	var went := (Vector2(p.x, p.y) - at).rotated(-yaw)
	ok(p.yaw == yaw and went.y < -0.5 and absf(went.x) < 0.1, "it walks, and looks where it looked", went)
	# A controller, seen from above: LT holds the view, without it the stick turns them.
	var pad: Gamepad = Gamepad.new(); var k := Intent.new()
	pad.walk(k, p, Vector2(0, 1), Vector2.ZERO, 1.0); var held := p.yaw; p.yaw += 0.5
	k = Intent.new(); pad.walk(k, p, Vector2(1, 0), Vector2.ZERO, 1.0)
	ok(k.face == held and k.snap and k.move == Vector2(1, 0) and not k.up, "LT", k.face)
	k = Intent.new(); pad.walk(k, p, Vector2(1, 0), Vector2.ZERO, 0.0); ok(k.up and k.move == Vector2.ZERO and k.face == 0.0, "let go")
	Settings.values.controls = "standard"

func t_plants() -> void:
	await fresh()
	var g: Plants = main.world.plants
	var n := 0
	for o: MultiMeshInstance3D in g.get_children(): n += o.multimesh.instance_count
	ok(n >= main.world.objects.trees.size() / 7 * 2 and n > 0, "a tree at every place", [n / 2, main.world.objects.trees.size() / 7])
	for k in 14:
		var m := OsmPlants.mesh(k, 0, false)
		var far := OsmPlants.mesh(k, 0, true)
		var box := m.get_aabb()
		var s := OsmPlants.size(k)
		var tris := [m.surface_get_array_index_len(0) / 3, far.surface_get_array_index_len(0) / 3]
		if absf(box.end.y / s.y - 1.0) > 0.2 or box.size.x > s.x * 2.9 or tris[0] > 2200 or tris[1] > 450: ok(false, "kind %d" % k, [box, s, tris])
		if k in [0, 6]: print("  plant %d: %d triangles, %d from afar" % [k, tris[0], tris[1]])
	ok(OsmPlants.mesh(4, 1, false).get_aabb() == OsmPlants.mesh(4, 1, false).get_aabb(), "the same again")
	# Ink around what has leaves.
	var was := Materials.outline
	var inked := func() -> Array: return g._trees.filter(func(o: MultiMeshInstance3D) -> bool: return o.material_overlay != null).map(func(o: MultiMeshInstance3D) -> int: return o.get_meta("kind"))
	main.world.set_outline(true); g.set_season(172); var summer: Array = inked.call()
	g.set_season(172, 1.0); var winter: Array = inked.call()
	ok(summer.size() == g._trees.size() and summer.size() > 0 and winter.all(func(k: int) -> bool: return k in [Plants.SPRUCE, Plants.PINE]), "lines around trees with leaves, none around bare ones", [summer.size(), winter.size()])
	g.set_season(172); main.world.set_outline(false); ok(inked.call().is_empty(), "none when switched off")
	main.world.set_outline(was)
	# The wires of trains and trams: held up nearly everywhere.
	var w: Dictionary = main.world.overhead
	var holds: int = w.arms + w.spans
	ok(w.metres > 100.0 and w.masts > 0 and w.bare < (holds + w.bare) * 0.2, "overhead lines", w)
func t_feats() -> void:
	Game.feats.restore()
	await fresh()
	var f := Game.feats
	var p := Game.player
	var k := Game.classic
	var seen: Array[String] = []
	var listen := func(id: String) -> void: seen.append(id)
	Bus.achieved.connect(listen)
	ok(Feats.LIST.values().map(func(q: Dictionary) -> String: return q.cheat).all(func(c: String) -> bool: return Feats.CHEATS.has(c)) and Feats.LIST.size() == Feats.CHEATS.size(), "a cheat for each achievement")
	ok(not f.use("punch") and not f.on("punch"), "locked at first")
	# The first crash in a car.
	var c := Game.new_car("car", p.x, p.y, p.h, 0.0, 0xffffff, -78)
	p.enter(c)
	p.impacts.append({ "ref": null, "speed": 9.0, "foot": false, "pole": false })
	f.update(0.02); f.update(0.02)
	p.impacts.clear()
	ok(seen == ["crash"], "objects in the rear view mirror", seen)
	var light := Crash.mass(c)
	ok(f.use("heavy") and Crash.mass(c) > light * 20.0, "heavy metal", Crash.mass(c))
	p.stand(p.x, p.y, p.h, 0.0)
	# How far a punch carries, without and with the cheat.
	Game.jobs.answer("parcel")
	Game.jobs.complete()
	ok("job" in seen, "the first job", seen)
	Game.weapons.current = "fist"
	var far: Array[float] = []
	for i in 2:
		if i == 1: f.use("punch")
		var u := k.add_gang("harbour", p.x + 1.0, p.y, p.h, 0x333333)
		u.hp = 1; k.worn[u.officer.id] = [9.0, k._t]
		k.cool = 0.0; k.aim = Vector2.INF; p.yaw = 0.0
		# Down a line that is free for as long as possible.
		var best := -1.0
		for a in 24:
			var d := 0.0
			while d < 60.0 and not Game.map.blocked(p.x + cos(a * TAU / 24) * d, p.y + sin(a * TAU / 24) * d, p.h + 1.0): d += 1.0
			if d > best: best = d; p.yaw = a * TAU / 24
		u.officer.place(p.x + cos(p.yaw), p.y + sin(p.yaw), p.h, 0.0)
		k.fire()
		var q: PedBody = k.downed.back().ped
		for n in 300: q.step_limp(0.02, Game.map, [] as Array[CarBody])
		far.append(Vector2(q.x - p.x, q.y - p.y).length())
	print("  a punch carries %.1f m, a super punch %.1f m" % far)
	ok(far[0] < 8.0 and far[1] > 20.0, "super punch", far)
	# Counted ones, and the rest of the cheats.
	for i in 9: f.note("wrecks")
	ok(not f.done.has("wrecks") and not f.use("cover"), "nine are not ten", f.progress)
	f.note("wrecks")
	for id: String in Feats.LIST: if id != "all": f.note(id, 9999)
	ok(f.done.size() == Feats.LIST.size() and seen.size() == Feats.LIST.size(), "each is told once", seen)
	for id: String in ["cover", "skin", "police", "ammo", "jump"]: f.use(id)
	var hp := Classic.hp_of(c); p.enter(c); k.damage(c, 50.0, "self"); p.stand(p.x, p.y, p.h, 0.0)
	k.heat = 0.0; k.hurt_player(50.0); k.crime("wreck", p.x, p.y)
	ok(c.hp == hp and k.health == 100.0 and k.heat == 0.0, "no damage, no pain, no police", [c.hp, k.health, k.heat])
	var had := Game.money
	f.use("money"); f.use("weapons")
	ok(Game.money == had + 1000 and Game.weapons.owned().size() == Weapons.LIST.size() - Weapons.SEASONAL.size(), "money and weapons, all but the seasonal ones")
	var rockets: int = Game.weapons.ammo.rocket
	Game.weapons.current = "rocket"; Game.weapons._spend()
	ok(Game.weapons.ammo.rocket == rockets, "without end")
	p.jump(); var top := p.h
	for n in 200: p.update(0.02, none, [] as Array[CarBody]); top = maxf(top, p.h)
	ok(top - p.h > 6.0, "moon boots", top - p.h)
	# High up, and everything at once in the running game.
	f.done.erase("roof"); f.progress.erase("roof"); f._look = 0.0; f.update(0.02)
	ok(not f.done.has("roof"), "the street is not a roof")
	p.h += 30.0; f._look = 0.0; f.update(0.02); p.h -= 30.0
	ok(f.done.has("roof"), "but this is high up")
	f.use("police"); f.use("wanted"); f.use("wanted")
	ok(k.level() == 2 and not f.on("police"), "more heat", k.heat)
	k.health = 20.0; f.use("health")
	ok(k.health == 100.0 and k.armour == 100.0, "health and armour")
	ok(f.use("tank") == (k.tank != null and k.tank.where == "cheat"), "a tank, or no room")
	var o := Game.new_car("car", p.x + 9.0, p.y, p.h, 0.0, 0xffffff, -79)
	Game.parked.add(o)
	f.use("cars")
	ok(o.burn > 0.0, "all cars blow up")
	f.use("quake"); k.heat = 0.0
	for id: String in Feats.CHEATS: if not Feats.CHEATS[id].has("once") and not f.on(id): f.use(id)
	_goto_car(c); p.enter(c)
	var gas := Intent.new(); gas.up = true; gas.left = true
	for n in 150: main.advance(0.03, gas)
	ok(c.hp == hp and k.pace() < 0.5 and k.heat == 0.0, "all of them at once", [c.hp, k.pace(), k.heat])
	if p.car: p.stand(p.x, p.y, p.h, 0.0)
	main.menu._go("feats"); main.menu._go("cheats")
	ok(main.menu._rows.size() == Feats.LIST.size() + 1, "in the menu")
	main.menu._root()
	Bus.achieved.disconnect(listen)
	f.restore()
	ok(f.active.is_empty() and f.done.is_empty(), "and off again")
func t_german() -> void:
	var de: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Lang.PATH))
	var want := {}
	var d: Dictionary = Story.data
	for k: String in d.factions: want[d.factions[k].name] = 1
	for k: String in d.characters: want[d.characters[k].name] = 1
	for a: String in d.acts: want[a] = 1
	var scan := func(v: Variant, me: Callable) -> void:
		if v is Array:
			if v.size() in [2, 3] and v[0] is String and v[1] is String and d.characters.has(v[0]) and not d.characters.has(v[1]): want[v[1]] = 1
			else: for q: Variant in v: me.call(q, me)
		elif v is Dictionary:
			for k: String in v:
				if k in ["title", "label", "text"]: want[v[k]] = 1
				elif not k in ["guns", "car"]: me.call(v[k], me)
	scan.call(d.missions, scan)
	var comic := ComicPages.table()
	for q: Dictionary in comic.prologue: for p: Dictionary in q.panels: want[p.nar if p.has("nar") else p.say[1] if p.has("say") else "START"] = 1
	for q: Dictionary in comic.acts: for t: String in q.lines: want[t] = 1
	for q: Dictionary in comic.missions.values(): want[q.open] = 1; for t: String in q.get("meet", []): if t: want[t] = 1
	for q: Dictionary in comic.missions.values(): for l: Array in q.get("laid", {}).values(): for one: Dictionary in l: for p: Dictionary in one.panels: if p.has("nar"): want[p.nar] = 1
	for q: Dictionary in [Turf.HELLO, Turf.STARE]: for t: String in q.values(): want[t] = 1
	for t: String in ["friends", "enemies", "neutral", "Body armour", "First aid", "Money for a coffee. A good one."]: want[t] = 1
	for id: String in Places.KINDS: for t: String in Places.KINDS[id].get("signs", []) if id == "firm" else []: want[t.capitalize()] = 1
	for id: String in Weapons.LIST: want[Weapons.LIST[id].name] = 1
	for id: String in Weapons.EXTRAS: want[Weapons.EXTRAS[id]] = 1
	for id: String in Places.KINDS: want[Places.KINDS[id].name] = 1
	for t: String in Endless.TITLES.values() + Marks.LOOKS.keys() + MissionPages.WAYS.map(func(q: Array) -> String: return q[1]) + MissionPages.GOODS.map(func(q: Array) -> String: return q[1]): want[t] = 1
	for q: Dictionary in Endless.TRADES.values(): want[q.name] = 1
	for kind: String in Endless.ASK: for s: Dictionary in Endless.new().make(kind).steps: want[s.label] = 1
	for v: Array in Endless.ASK.values(): for w: Array in v: for t: String in w: want[t] = 1
	for v: Dictionary in Custom.TYPES.values(): want[v.name] = 1
	for t: String in ["Get the case from inside", "Get out", "ANY DOOR", "Bring it in"]: want[t] = 1
	for id: String in Atlas.DAYS: want[id] = 1
	for q: Array in Keys.LIST + Keys.PAD + Handset.APPS: want[q[1]] = 1
	for l: Array in Rivals.LINES.values(): for t: String in l: want[t] = 1
	for l: Array in Tour.TASKS.values(): want[l[0]] = 1
	for l: Dictionary in Tour.WAYS.values(): want[l.name] = 1
	for t: String in Tour.MEDALS: want[t] = 1
	for q: Dictionary in Weapons.PARTS.values() + Skills.LIST.values() + Tuning.PARTS.values(): for t: Variant in q.values(): if t is String: want[t] = 1
	for q: Array in Console.COMMANDS.values(): want[q[1]] = 1
	for t: String in Waiting.all() + Waiting.STAGES.keys().filter(func(k: String) -> bool: return k not in ["Elevation", "Downloading", "Asking"]): want[t] = 1
	for q: String in Handset.TITLES.values() + Handset.ABLE.values() + ["Select", "SPRING", "SUMMER", "AUTUMN", "WINTER"]: want[q] = 1
	for q: Dictionary in d.missions: want[q.brief] = 1
	for q: String in Story.ODDITIES + ["Plus-minus one. I have never been so proud."]: want[q] = 1
	for q: Dictionary in d.characters.values(): if q.has("card"): want[q.card] = 1
	for q: String in Keys.MOUSE.values(): want[q] = 1
	for q: Array in News.STORIES.values() + News.QUIET: want[q[-2]] = 1; want[q[-1]] = 1
	for q: String in News.FILL + StartMenu.TIPS: want[q] = 1
	for t: String in Benchmark.SCENES + Benchmark.NAMES.values() + ["THE SCREEN", "PROCESSOR", "GRAPHICS CARD", "NOT KNOWN"]: want[t] = 1
	for id: String in Feats.LIST: want[Feats.LIST[id].name] = 1; want[Feats.LIST[id].how] = 1
	for id: String in Feats.CHEATS: want[Feats.CHEATS[id].name] = 1; want[Feats.CHEATS[id].what] = 1
	for q: Array in [Jobs.COMPASS, Jobs.THANKS.values(), Jobs.GRIPE.values(), Classic.SCANNER.slice(1), Lang.HUES.keys(), Lang.NOUNS.keys()]: for t: String in q: want[t] = 1
	for k: String in Game.world.weather.STATES: want[Game.world.weather.STATES[k].label] = 1
	for q: Dictionary in Together.JOBS.values():
		want[q.name] = 1; want[q.what] = 1
		for s: Dictionary in q.steps: want[s.text] = 1; for w: Dictionary in s.get("tasks", []): want[w.text] = 1
	for t: String in Squad.LINES + ["Switch", "The armoured van", "All together", "Everybody is down.", "Called off.", "Count me in", "Not today", "The squad has broken up.", "They divided it up without you.", "%s is with %s now", "%s goes alone again", "%s was knocked out", "%s was arrested", "%s drowned"]: want[t] = 1
	# What the code shows: calls that take text, and the capitals of the menu.
	var shown := RegEx.create_from_string('(?:\\btr\\(|_tell_me\\(|Lang\\.t\\(|note\\.emit\\(|\\bfail\\(|failed\\(|banner\\.emit\\(|stamp\\(|progress\\.emit\\(|error = |"text": |say\\("[a-z]+", )"((?:[^"\\\\]|\\\\.)+)"')
	var other := RegEx.create_from_string(' else "((?:[^"\\\\]|\\\\.)+)"')
	var caps := RegEx.create_from_string('"([A-Z0-9(%.][A-Z0-9 ,.:?%\'()/-]*[A-Z]{2}[A-Z0-9 ,.:?%\'()/-]*)"')
	for dir: String in ["ui", "game", "world", "player", "net"]:
		for f in DirAccess.get_files_at("res://scripts/" + dir):
			if not f.ends_with(".gd"): continue
			var code := FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f])
			for m in shown.search_all(code): want[m.get_string(1).c_unescape()] = 1
			for line in code.split("\n"):
				if "emit(" in line or "tr(" in line: for m in other.search_all(line): want[m.get_string(1).c_unescape()] = 1
			if f == "start_menu.gd": for m in caps.search_all(code): want[m.get_string(1)] = 1
	const SAME: Array[String] = ["C", "FELONY ATLAS", "FELONY", "ATLAS", "GODOT", "DEUTSCH", "ENGLISH", "L STICK", "R STICK", "LB RB", "RT", "START", "D-PAD", "TAB", "ESC", "ALT ENTER", "PRESS START 2P, CODEMAN38", "BANGERS, VERNON ADAMS", "SIL OPEN FONT LICENSE",
		"OPENSTREETMAP.ORG/COPYRIGHT", "150 M", "250 M", "400 M", "600 M", "wasted", "bad", "E", "Y", "%d m", "  %d", "%s · %s", "%s|%s", "Radio: ", "siren_hilo", "%d X %d M", "%d M", "%d %%", "2 X", "4 X", "8 X", "%.1f X %.1f KM"]
	var lack := want.keys().filter(func(t: String) -> bool: return not de.has(t) and t not in SAME and t.to_lower() != t.to_upper())
	if OS.has_environment("LACK"): FileAccess.open(OS.get_environment("LACK"), FileAccess.WRITE).store_string(JSON.stringify(lack, " "))
	ok(lack.is_empty(), "everything is translated", [lack.size(), lack.slice(0, 8)])
	var holes := RegEx.create_from_string("%[+.0-9]*[a-z%]")
	var odd := de.keys().filter(func(t: String) -> bool: return holes.search_all(t).map(func(m: RegExMatch) -> String: return m.get_string()) != holes.search_all(de[t]).map(func(m: RegExMatch) -> String: return m.get_string()) or ("{at}" in t) != ("{at}" in de[t]))
	ok(odd.is_empty(), "with the same blanks", odd)
	Settings.put("language", "de")
	ok(Lang.vehicle("{Der}, {den}, {dem}, {ein}", 0xf4f4f4, "van") == "Der weiße Transporter, den weißen Transporter, dem weißen Transporter, ein weißer Transporter", "declined", Lang.vehicle("{Der}, {den}, {dem}, {ein}", 0xf4f4f4, "van"))
	ok(Lang.vehicle("{einen}", 0xd02020, "motorcycle") == "ein rotes Motorrad", "neuter", Lang.vehicle("{einen}", 0xd02020, "motorcycle"))
	await fresh()
	Game.jobs.answer("car")
	ok("{" not in Game.jobs.target().label and "parked" not in Game.jobs.job.lines[0], "a job in German", Game.jobs.job.lines)
	Settings.put("language", "en")
func t_bail() -> void:
	await fresh()
	var p := Game.player
	var done := false
	for i in Game.map.lane_count():
		var q := Game.map.lane(i)
		if absf(q.x) > 200 or absf(q.y) > 200 or Game.map.car_blocked(q.x, q.y, q.yaw, 4.6, 1.8, q.h, 1.5): continue
		var c := Game.new_car("car", q.x, q.y, q.h, q.yaw, 0xffffff, -78)
		c.v = 14.0
		p.enter(c)
		main.use()
		if p.mode != PlayerBody.FOOT: continue
		done = main.coasting.size() == 1
		run(20.0, none, func() -> bool: return main.coasting.is_empty())
		ok(main.coasting.is_empty() and Vector2(c.x - q.x, c.y - q.y).length() > 2.0, "the car rolls on and stops")
		break
	ok(done, "jumped out at speed")
func t_weapons() -> void:
	await fresh()
	var k := Game.classic
	var w := Game.weapons
	var p := Game.player
	ok(w.finds.size() >= 6, "weapons lie around", w.finds.size())
	p.stand(w.finds[0].x, w.finds[0].y, w.finds[0].h, 0.0)
	run(0.2)
	ok(w.ammo.has(w.finds[0].id), "picked up")
	for id: String in Weapons.LIST:
		w.give(id, 20); w.current = id; k.cool = 0.0; k.health = 100.0; k.heat = 0.0; k.police.clear()
		k.aim = Vector2(p.x + 12.0, p.y)
		k.fire()
		run(0.4)
		ok(k.cool > 0.0 or Weapons.LIST[id].cool < 0.45, "fires: " + id)
	ok(w.fires.size() >= 1 or run(2.0, none, func() -> bool: return w.fires.size() > 0), "a fire burns")
	var bad: Array = (Weapons.LIST.keys() + Weapons.EXTRAS.keys()).filter(func(id: String) -> bool: return id != "fist" and not Props.has(id))
	bad.append_array(Props.names().filter(func(id: String) -> bool: return Props.mesh(id).surface_get_array_index_len(0) > 3600))
	ok(bad.is_empty() and Weapons.arm("pistol") == 1 and Weapons.arm("umbrella") > Weapons.arm("wrench"), "a mesh for everything, none with more than 1200 triangles", bad)
	w.ammo.smg = 5; w.refill()
	ok(w.ammo.smg == 95 and w.ammo.bat == -1, "a box of rounds", w.ammo)
	await fresh()
	p = Game.player; k = Game.classic
	var u := k.add_gang("ring", p.x + 6.0, p.y, p.h, 0xffffff)
	k.shot(u, p.x, p.y, 1.0)
	ok(_enemies().is_empty() and k.downed.size() == 1, "a gang member goes down")
func t_crash() -> void:
	# A struck car gives way, a lorry gives more; momentum is shared.
	for type: String in ["car", "truck"]:
		await fresh()
		Game.classic.set_enabled(false)
		var p := Game.player
		var done := false
		for q in Game.jobs.lanes():
			if not Game.map.car_blocked(q.x + cos(q.yaw) * 7.0, q.y + sin(q.yaw) * 7.0, q.yaw, 20.0, 2.6, q.h, 1.5, false) and Game.boxes_near(q.x + cos(q.yaw) * 6.0, q.y + sin(q.yaw) * 6.0, 11.0, null).is_empty():
				var a := Game.new_car(type, q.x, q.y, q.h, q.yaw, 0xffffff, -78)
				var b := Game.new_car("car", q.x + cos(q.yaw) * 9.0, q.y + sin(q.yaw) * 9.0, q.h, q.yaw, 0xffffff, -79)
				a.v = 12.0
				Game.parked.add(b)
				p.enter(a)
				run(1.0)
				var moved := Vector2(b.x - q.x, b.y - q.y).length() - 9.0
				ok(moved > (1.0 if type == "car" else 3.0) and p.forward_speed() < 12.0, "a %s shoves a parked car" % type, [moved, p.forward_speed()])
				done = true
				break
		if not done: ok(false, "room for a crash")
## A driver of the traffic is rammed from behind: their car leaves the simulation and slides.
func t_ram() -> void:
	await fresh()
	Game.classic.set_enabled(false)
	var p := Game.player
	var struck := 0
	for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 200.0):
		var u := Vector2.from_angle(c.yaw)
		var at := Vector2(c.x, c.y) - u * (c.L / 2 + 4.0)
		if struck or Game.map.car_blocked(at.x, at.y, c.yaw, 4.6, 1.9, c.h, 1.5, false) or Game.boxes_near(at.x, at.y, 20.0, c).any(func(o: CarBody) -> bool: return not CarBody.push_apart(at.x, at.y, c.yaw, 5.2, 1.9, o).is_empty()): continue
		var a := Game.new_car("van", at.x, at.y, c.h, c.yaw, 0xffffff, -90)
		a.v = c.v + 12.0
		p.enter(a)
		var n := Game.traffic.vehicle_count()
		var from := Vector2(c.x, c.y)
		run(1.2)
		if c.is_simulated(): continue
		struck += 1
		ok(Game.parked.has(c) and Vector2(c.x, c.y).distance_to(from) > 2.0, "a rammed car slides", [n, Game.traffic.vehicle_count(), Vector2(c.x, c.y).distance_to(from)])
	ok(struck > 0, "a car is rammed out of the traffic")
## A lorry at full throttle through the traffic with the police behind it.
func t_rampage() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var q := Game.jobs.lanes()[0]
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 24:
		if p.mode == PlayerBody.FOOT: k.down = ""; p.enter(Game.new_car("truck", q.x, q.y, q.h, q.yaw, 0xffffff, -80 - i))
		var g := Intent.new()
		g.up = i % 6 != 5; g.down = i % 6 == 5; g.left = i % 4 == 1; g.right = i % 4 == 3
		k.heat = 3.5; k.health = 100.0; p.car.hp = 9999.0
		run(2.5, g)
		for m in Game.crash.bodies: worst = maxf(worst, m.v.length())
	ok(p.x == p.x and absf(p.h) < 100.0 and worst < 45.0, "the city survives a rampage", [p.x, p.y, p.h, worst])
	print("  rampage: %.2f ms per frame, %d cars out of the traffic, hit at up to %.0f m/s, %d down, %d wrecks" % [(Time.get_ticks_usec() - t0) / 1000.0 / 1800, Game.crash._shunted.size(), worst, k.downed.size(), k.stats.wrecks])
## Those a mission or a test brought in: without witnesses and the people of a district, who come and go by themselves.
func _enemies() -> Array[Classic.Unit]: return Game.classic.others.filter(func(u: Classic.Unit) -> bool: return u.side_of != "civil" and u not in Game.turf._group)
## Another try after a failure, marks of tyres, and what a crash leaves behind.
func t_again() -> void:
	await fresh({ "classic": true })
	Game.classic.set_enabled(true)
	var story := Game.story
	var j := Game.jobs
	var m: Dictionary = Story.data.missions.filter(func(q: Dictionary) -> bool: return q.id == "return_to_sender")[0]
	ok(story.start(m, true) and story._points.size() == 1, "a mission remembers where it began")
	var from := pt(Game.player)
	Game.player.stand(from.x, from.y, Game.player.h, 0.0)
	story.cut()
	ok(j.job.i == 1 and story._points.size() == 2, "and its last checkpoint", story._points.size())
	var foes: int = story._alive()
	Game.classic.heat = 3.0
	j.fail("Out of time.")
	ok(j.state == "idle" and story._alive() == 0 and story.asking.is_empty(), "failed")
	run(2.0)
	ok(story.asking.get("options", []).size() == 3, "it offers another try", story.asking)
	story.choose(0)
	ok(j.state == "active" and j.job.i == 1 and story._alive() == foes and Game.classic.heat == 0.0, "from the checkpoint", [j.state, j.job.get("i"), story._alive(), foes])
	j.fail("Out of time."); run(2.0); story.choose(1)
	ok(j.state == "active" and j.job.i == 0 and pt(Game.player).distance_to(from) < 32.0, "from the beginning", j.job.get("i"))
	j.fail("Cut."); run(2.0)
	ok(story.asking.is_empty(), "not when the player ended it")
	# Rubber.
	var p := Game.player
	var car := Game.new_car("car", p.x, p.y, p.h, 0.0, 0x336699, -77)
	p.enter(car)
	var s: Skids = Game.fx.skids
	s.clear()
	var hand := Intent.new(); hand.brake = true
	for i in 20: car.x += 0.3; p.x = car.x; p.vx = 12.0; p.vy = 0.0; s.player(p, hand, 0.0)
	ok(s.laid >= 10, "the handbrake leaves marks", s.laid)
	var n := s.laid
	for i in 20: car.x += 0.3; p.x = car.x; p.vx = 12.0; s.player(p, none, 0.0)
	ok(s.laid <= n + 2, "rolling wheels do not", s.laid - n)
	# Across the grass and back on the road.
	var r: Ruts = Game.fx.ruts
	var lawn := Vector2.INF
	for i in 90000:
		var q := Vector2(i % 300 - 150, i / 300 - 150) * 2.0
		var g := Game.map.height(q.x, q.y, 0.0, 3.0)
		if Game.map.lawn(q.x, q.y) > 3.0 and Ruts.turf(q.x, q.y, g) and Game.map.lawn(q.x + 14.0, q.y) <= 0.0: lawn = q; break
	ok(lawn != Vector2.INF, "a lawn")
	Game.world.weather.cover = 0.0; r.clear()
	for i in 100: car.x = lawn.x + i * 0.3; car.y = lawn.y; car.h = Game.map.height(car.x, car.y, car.h if i else 0.0, 3.0); car.yaw = 0.0; r.car(car)
	ok(r.laid - r.prints >= 8 and r.prints >= 4, "tracks on the grass, mud on the road", [r.laid, r.prints])
	ok(r._seen.is_empty(), "and then the wheels are clean", r._seen.size())
	p.leave() if p.has_method("leave") else p.stand(p.x, p.y, p.h, 0.0)
	# The report.
	var home := OS.get_environment("HOME")
	var text := BlackBox.compose({ "pid": 1, "doing": "x" }, "all well\nERROR: it broke\n   at: there (%s/a.gd:3)\nend" % home)
	ok("secret" not in BlackBox.compose({}, "a\n" + NetLog.MARK + "secret\nb"), "the network stays out of it")
	ok("ERRORS\nERROR: it broke\n   at: there" in text and "doing: x" in text and "pid" not in text and (home.length() < 4 or home not in text), "a report", text)

## The ink look: always, in films only, never.
func t_deco() -> void:
	await fresh()
	var c: Comic = main.hud.comic
	var menu: StartMenu = main.menu
	for how: Array in [[true, true], [false, true], [true, false]]:
		Settings.put("comic", how[0]); Settings.put("flashes", how[1])
		menu.visible = true; menu._root("main"); menu._ink.visible = false; menu._go("options")
		ok(menu._ink.visible == (how[0] and how[1]), "ink runs off a new page of the menu, unless switched off", how)
		for i in 4: menu._process(0.1)
		ok(not menu._ink.visible, "and is gone soon")
		menu.visible = false
	Settings.put("comic", true); Settings.put("flashes", true)
	Bus.district.emit("Hafen", "Musterstadt")
	ok(c._card.get("text", "") == "HAFEN", "a card names the district")
	c.card("Two", "Act 2", true); Bus.district.emit("Hafen", "")
	ok(c._card.text == "TWO", "and does not cover that of an act")
	for i in 60: c._process(0.1)
	ok(c._card.is_empty(), "both go")
	await main.world.load_map(MapPackage.find("musterstadt")); main.start({ "seed": 5 }); menu.visible = false      # that one has houses
	Game.classic.set_enabled(true)
	var wall := {}
	for i in 60: if wall.is_empty(): wall = Posters.wall(Vector2(Game.player.x, Game.player.y) + Vector2.from_angle(i) * (3.0 + i), Game.player.h)
	ok(not wall.is_empty() and absf(wall.n.length() - 1.0) < 0.01, "there is a wall for a bill", wall)
	Game.classic.heat = 2.0
	for i in 40: Game.posters.update(1.0)
	ok(Game.posters.count() == 0, "nobody hangs up bills for a small thing")
	Game.classic.heat = 4.0
	for i in 200: Game.posters.update(1.0)
	ok(Game.posters.count() > 0 and Game.posters.count() <= Posters.MOST, "for more they do", Game.posters.count())
	c._heat = 3; c._process(0.02)
	ok(c._bill > 0.0, "and it is slapped onto the screen")
	Game.classic.heat = 0.0; main.camera.look_at_from_position(Vector3(0, 900, 0), Vector3(0, 2000, 1)); Game.posters.update(1.0)
	ok(Game.posters.count() == 0, "they come off when the chase is over")
func t_ink() -> void:
	await fresh()
	main.veil.off = false
	# Pictures of this city for the story pages: the camera stands where the drawn figure has its feet on the street.
	var seen := []
	for place: String in Stills.PLACES:
		var sp := Stills.spot(place)
		if sp.is_empty() or place == "tower": continue
		seen.append(place)
		var g: Array = ComicPages.GROUND[place]
		var side: float = (g[0] - 800.0) / 1000.0 * 2.0 * tan(deg_to_rad(sp.fov) / 2.0) * sp.far
		var b: Transform3D = sp.at
		var flat := Vector3(-b.basis.z.x, 0, -b.basis.z.z).normalized()
		var foot: Vector3 = b.affine_inverse() * (b.origin + flat * sp.far + b.basis.x * side - Vector3(0, Stills.PLACES[place].eye * Game.size, 0))
		var y: float = 500.0 - foot.y / -foot.z / tan(deg_to_rad(sp.fov) / 2.0) * 500.0
		ok(absf(y - g[1]) < 25.0, "feet on the ground: " + place, [y, g[1]])
	ok("street" in seen and seen.size() >= 3, "the city has most of them", seen)
	var held: Dictionary = main.world._nodes
	main.world._nodes = {}
	ok(main.world._boxes.is_empty() or Stills.spot("street").is_empty(), "no picture of a city that is not loaded")
	main.world._nodes = held
	ok(not Stills.spot("booth").is_empty() and Stills.spot("cellar").is_empty() and not Stills.wanted(), "only places of the city, and only when asked for")
	# Whoever stands in a panel is the 3D person: two turn to each other, and the pages' names find the story's people.
	var two: Dictionary = Game.main.pages._drawn({ "in": "street", "far": ["self", "dex"], "nar": "x" }, 0)
	ok(two.stand.size() == 2 and two.stand[0].turn > 0.0 and two.stand[1].turn < 0.0 and two.stand[1].who == "dex", "two who talk look at each other", two.stand)
	ok(Stills._body("dex").id == 30036 and Stills._body("self").id == -1 and Stills._body("mira").id == 30034, "dex is the runner")
	# Films have the light of Nocturne in any city, unless one wants ink or the city as it is.
	var reel: Array[Dictionary] = [{ "secs": 9.0, "eye": func(_k: float, _t: float) -> Array: return [Vector3(0, 0, 20), Vector3(9, 9, 0)] }]
	var w: World = main.world
	ok(Settings.get_value("films") == "dark" and w.dusk == 0.0 and w.gloom == 0.0, "a city as it is while one plays")
	var noon := w.light.sky[2]
	main.film.play(reel); await run(0.5)
	ok(w.dusk > 0.0 and w.dusk < 1.0, "a film makes it dark", w.dusk)
	await run(1.5); ok(w.dusk == 1.0 and w.gloom > 0.3 and w.light.sky[2] != noon and w.inked == 0.0, "black houses under a sky like rust")
	main.film.title = true; await run(2.0); ok(w.dusk == 0.0, "not in a trailer")
	main.film.dark = true; await run(2.0); ok(w.dusk == 1.0, "unless it is asked for")
	main.film.title = false; main.film.dark = false; main.film.stop(); await run(2.0)
	ok(w.dusk == 0.0 and w.gloom == 0.0 and absf(w.light.sky[2].g - noon.g) < 0.02, "and light again after it", [w.dusk, w.gloom, w.light.sky[2], noon])      # the clock goes on meanwhile
	Settings.put("films", "city"); main.film.play(reel); await run(2.0); ok(w.dusk == 0.0 and w.inked == 0.0, "or never dark at all")
	main.film.stop(); Settings.put("films", "ink")
	Settings.put("inked", "always"); await run(0.1)
	ok(main._inked and main.world.inked == 1.0 and main.screen.visible, "the city is drawn in ink")
	Settings.put("inked", "films"); await run(0.1)
	ok(not main._inked and main.world.inked == 0.0, "in films only: not while one plays")
	main.film.play([{ "secs": 9.0, "eye": func(_k: float, _t: float) -> Array: return [Vector3(0, 0, 20), Vector3(9, 9, 0)] }] as Array[Dictionary]); await run(0.6)
	ok(main._inked and main.world.inked < 1.0, "but in a film, into which it turns")
	main.film.title = true; await run(1.5)
	ok(not main._inked, "and not in a trailer")
	main.film.title = false; main.film.stop(); await run(1.5)
	ok(not main._inked and main.film.on == false, "and gone after it")
	# F6 while one plays: its settings beside the city, which is drawn in ink meanwhile.
	Settings.put("inked", "off"); await run(0.1)
	main.menu.visible = false
	var e := InputEventKey.new(); e.keycode = KEY_F6; e.pressed = true
	main._unhandled_input(e); await run(0.1)
	ok(main.menu.inking() and main._inked and main.world.inked == 1.0, "F6 shows it, with its settings")
	var m: ShaderMaterial = main.screen.material
	for k: String in Settings.INKED:
		if Settings.INKED[k] is int:
			var span: Array = Settings.RANGES[k]
			ok(span[0] <= Settings.INKED[k] and span[1] >= Settings.INKED[k], "within its range: " + k)
			Settings.put(k, span[1])
			if k != "ink_ground": ok(m.get_shader_parameter(k) > 0.0, "arrives: " + k, m.get_shader_parameter(k))
	for k: String in Settings.CHOICES.ink_tint: Settings.put("ink_tint", k); ok(m.get_shader_parameter("ink_tint")[0] == main.INKS[k][0], "inks: " + k)
	for k: String in Settings.CHOICES.ink_accent: Settings.put("ink_accent", k); ok(m.get_shader_parameter("ink_accent")[1] == main.ACCENTS[k][1], "for red: " + k)
	main.menu._reset_inks()
	ok(Settings.INKED.keys().all(func(k: String) -> bool: return Settings.get_value(k) == Settings.INKED[k]), "and all as it was")
	main._unhandled_input(e); await run(0.1)
	ok(not main.menu.visible and not main._inked, "F6 again: back to the game")
	Settings.put("inked", "films")
	# What moves only: the picture stays as it is, one quad draws on what is marked; films are ink as a whole.
	Settings.put("inked", "moves"); await run(0.1)
	var pen: MeshInstance3D = main.world.pen
	ok(pen.visible and main.world.inked == 0.0 and not main._inked, "only what moves")
	ok(main.pens()[1].get_shader_parameter("ink_dark") < main.pens()[0].get_shader_parameter("ink_dark"), "and lighter than the whole city would be")
	ok(main.world.mats.marking and main.world.mats.over() != null, "with the furniture of the streets")
	for k: String in Materials.MOVING:
		var c: String = (load("res://shaders/%s.gdshader" % k) as Shader).code
		ok("stencil_mode write" in c and (k == "outline" or "render_mode" in c), "marks its pixels: " + k)
	main.film.play([{ "secs": 9.0, "eye": func(_k: float, _t: float) -> Array: return [Vector3(0, 0, 20), Vector3(9, 9, 0)] }] as Array[Dictionary]); await run(2.0)
	ok(main.world.inked == 1.0 and not pen.visible, "a film is ink as a whole")
	main.film.stop(); await run(2.0)
	ok(main.world.inked == 0.0 and pen.visible, "and after it only what moves again")
	Settings.put("inked", "films"); await run(0.1)
	ok(not pen.visible and not main.world.mats.marking, "gone when switched off")
	Settings.put("films", "dark")
	# One name in two places once took the outlines away.
	var names := {}
	for l in FileAccess.get_file_as_string("res://project.godot").get_slice("[shader_globals]", 1).split("\n"): if l.ends_with("={"): ok(not names.has(l), "a shader's global has one meaning", l); names[l] = 1
func t_pages() -> void:
	await fresh()
	var g: ComicPages = main.pages
	main.veil.off = true
	var d := ComicPages.table()
	var seen := {}
	for m: Dictionary in Story.data.missions:
		if not d.missions.has(m.id): ok(m.has("lesson") or m.has("map"), "every mission of the story is drawn", m.id); continue
		var meets: Array = m.steps.filter(func(s: Dictionary) -> bool: return s.type == "meet")
		for how: Dictionary in [{ "part": "in", "l": m.intro, "act": int(m.act) }, { "part": "out", "l": m.get("outro", []), "end": true }] + meets.map(func(s: Dictionary) -> Dictionary: return { "part": "at", "l": s.scene, "n": meets.find(s), "cast": [s.with] + s.get("also", []) }):
			how.l = Game.story.live(how.l); how.mission = m; how.raw = how.l.map(func(l: Array) -> String: return l[1])
			var lines := Game.story._lines(how.l, { "x": 0.0, "y": 0.0 })
			var told := ""
			for p in g._write(lines, how):
				if p.panels.size() > 5: ok(false, "no more than five panels", m.id)
				for b: Dictionary in p.boxes: told += b.text
				for q: Dictionary in p.panels:
					seen[q.pic] = 1
					for f: Dictionary in q.figs + q.stand: seen[f.pic] = 1; seen[f.get("rim", f.pic)] = 1
			for l: Dictionary in lines: if l.text not in told: ok(false, "every line is on a page", l.text)
	for p in g._prologue(): for q: Dictionary in p.panels:
		seen[q.pic] = 1
		for f: Dictionary in q.figs + q.stand: seen[f.pic] = 1; seen[f.get("rim", f.pic)] = 1
	ok(seen.size() > 90, "many pictures", seen.size())
	for n: String in seen: if not ResourceLoader.exists(ComicPages._file(n)): ok(false, "a picture", n)
	# Laid out by hand: with a condition that does not hold, with a line forgotten, with a face where somebody put it.
	var own := { "id": "legend", "intro": [["mira", "One."], ["self", "Two."], ["mira", "Three.", "nobody_knows"]], "steps": [] }
	d = d.duplicate(true); var kept: Dictionary = ComicPages.data; ComicPages.data = d
	d.missions.legend.laid = { "in": [{ "torn": true, "panels": [{ "in": "roof", "nar": "On my own." }, { "in": "roof", "line": 0, "figs": [{ "who": "mira-worn", "x": 0.3, "y": 0.5, "k": 0.7 }] }, { "in": "alley", "line": 2 }, { "in": "alley", "line": 1, "thought": true, "mid": [400, 500, 700] }] }] }
	var how2 := { "part": "in", "mission": own, "raw": Story.raw(own.intro, Game.story), "nth": Story.nth(own.intro, Game.story) }
	var laid := g._write(Game.story._lines(own.intro, { "x": 0.0, "y": 0.0 }), how2)
	var ps: Array = laid[0].panels
	ok(how2.nth == [0, 1] and laid.size() == 1 and ps.size() == 3 and laid[0].torn and ps[1].figs[0].x == 0.3 and not ps[1].figs[0].flip and ps[1].say == [["mira", "One."]] and ps[2].nar == ["Two."] and ps[2].wide == 700.0, "pages laid out by hand", [how2.nth, laid.size(), ps.size()])
	d.missions.legend.laid["in"][0].panels.pop_back()
	laid = g._write(Game.story._lines(own.intro, { "x": 0.0, "y": 0.0 }), how2)
	ok(laid[0].boxes.any(func(b: Dictionary) -> bool: return b.text == "Two."), "not if a line is missing on them")
	ComicPages.data = kept
	for id: String in kept.missions:
		var m2: Dictionary = Story.data.missions.filter(func(q: Dictionary) -> bool: return q.id == id)[0]
		for part: String in kept.missions[id].get("laid", {}):
			var all: Array = m2.intro if part == "in" else m2.outro if part == "out" else m2.steps.filter(func(s: Dictionary) -> bool: return s.type == "meet")[part.to_int()].scene
			var on := []
			for q: Dictionary in kept.missions[id].laid[part]: for l: Dictionary in q.panels: if l.has("line"): on.append(int(l.line))
			if range(all.size()).any(func(i: int) -> bool: return i not in on): ok(false, "every line is on a page laid out by hand", [id, part])
	# Read through, and put away.
	var m: Dictionary = Story.data.missions.filter(func(q: Dictionary) -> bool: return q.id == "legend")[0]
	var ends := [0]
	main.show_pages(Game.story._lines(m.intro, { "x": 0.0, "y": 0.0 }), { "part": "in", "mission": m }, func() -> void: ends[0] += 1)
	ok(g.visible and main.away() and not main.hud.visible, "the city waits")
	for i in 400:
		if not g.visible: break
		await get_tree().process_frame
		if g._here(): g._t = 9.0; g.next()
	ok(not g.visible and ends[0] == 1 and main.hud.visible and not main.away(), "and goes on after the last page", ends)
	main.show_pages(Game.story._lines(m.intro, { "x": 0.0, "y": 0.0 }), { "part": "in", "mission": m }, func() -> void: ends[0] += 1)
	main._escape()
	ok(not g.visible and ends[0] == 2, "Escape skips all of it")
	main.veil.off = false
	# Out of the picture of the city, and back into it.
	Settings.put("inked", "films")
	main.show_pages(Game.story._lines(m.intro, { "x": 0.0, "y": 0.0 }), { "part": "in", "mission": m }, func() -> void: ends[0] += 1)
	g.set_process(false)
	ok(g._stage == ComicPages.TURN and not main.veil.visible and g._pages[0].panels[0].has("city"), "the city turns to ink, without the dark")
	for i in 400:
		if g._stage == ComicPages.READ: break
		g._process(0.05); if not g._here(): await get_tree().process_frame
	ok(g._stage == ComicPages.READ and main.world.inked == 1.0 and g._full == 0.0 and g._shown == 1, "and is the first picture of the page")
	main._escape(); ok(g.visible and g._stage == ComicPages.BACK, "it comes back over the page")
	for i in 40: if g.visible: g._process(0.05)
	ok(not g.visible and ends[0] == 3 and main.world.inked == 1.0 and not main.veil.visible, "still in ink when the game goes on")
	await run(2.0); ok(main.world.inked == 0.0 and not main._inked, "which runs off")
	# Whoever does not want ink gets the dark.
	ends[0] = 2; Settings.put("inked", "off")
	main.show_pages(Game.story._lines(m.intro, { "x": 0.0, "y": 0.0 }), { "part": "in", "mission": m }, func() -> void: ends[0] += 1)
	ok(g._stage == ComicPages.SINK and main.veil.visible, "first the city goes dark")
	main.veil.k = 1.0
	for i in 200: if not g._here() or g._stage == ComicPages.SINK: await get_tree().process_frame
	ok(g._stage == ComicPages.RISE and g._shown == 1, "then the first picture comes out of it")
	main.veil.k = 0.2; main._escape(); ok(g.visible and ends[0] == 2, "it does not end at once")
	main.veil.k = 1.0; await get_tree().process_frame
	ok(not g.visible and ends[0] == 3 and main.veil.k > 0.9 and main.away(), "but in the dark, where the city still waits")
	main.veil.clear(); main.veil.off = true; Settings.put("inked", "films")
	main.menu.visible = true
	main.tell_prologue()
	ok(g.visible and not main.menu.visible and g._pages.size() > 5, "the prologue")
	await get_tree().process_frame
	ok(Engine.max_fps == 24, "at the pace of a film", Engine.max_fps)
	main._escape()
	ok(Engine.max_fps == Settings.get_value("fps"), "and back at that of the game", Engine.max_fps)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(not g.visible and main.menu.visible, "and back to the menu")
	Settings.put("dev", true); main.menu.open(); main.menu._go("options"); main.menu._go("graphics"); main.menu._go("dev"); main.menu._go("inks"); main.menu._layout()
	await get_tree().process_frame
	ok(g.visible and g._sample and not g._grade.visible and not main.menu._back.visible, "a page behind the menu, for its settings")
	Settings.put("comic_saturation", 0); await get_tree().process_frame
	ok(g._grade.visible, "which are to be seen on it")
	main.menu._reset_comic(); ok(Settings.get_value("comic_saturation") == 100, "and forgotten again")
	main._escape(); main.menu._layout(); await get_tree().process_frame
	ok(not g.visible and main.menu.visible and main.menu._page == "dev", "Escape leads back to the tools", main.menu._page)
	main.menu.visible = false
	main.show_pages([], { "part": "prologue" }, Callable())
	for i in 200: if g._stage != ComicPages.READ: await get_tree().process_frame
	var f6 := InputEventKey.new(); f6.keycode = KEY_F6; f6.pressed = true
	g._input(f6)
	await get_tree().process_frame
	ok(main.menu.visible and main.menu._page == "inks" and g.visible and not g._sample, "F6 puts the settings over the page one reads")
	main._escape()
	ok(not main.menu.visible and g.visible and main.menu._page == "dev", "Escape closes them, not the story", main.menu._page)
	main._escape(); ok(not g.visible, "and then the story")
	main.menu.visible = true
	Settings.put("dev", false)
	ok(ComicPages.held(0.99) == 0.875 and ComicPages.held(1.0) == 1.0, "poses are held")
	main.menu.visible = false
	Game.classic.heat = 2.0
	ok(not ComicPages.fits(m), "not with the police about")
	Game.classic.heat = 0.0
	ok(ComicPages.fits(m), "otherwise yes")
	Settings.put("scenes", "film"); ok(not ComicPages.fits(m), "nor if films are wanted"); Settings.put("scenes", "comic")
func t_story() -> void:
	await fresh()
	var s := Game.story
	var j := Game.jobs
	var k := Game.classic
	var p := Game.player
	var names: Dictionary = Story.data.characters
	for who: String in names: ok(ResourceLoader.exists("res://assets/faces/%s.png" % who), "a portrait", who)
	ok(main.hud.dialog._cur.get("who", "") == "phone" and not main.hud._objective.visible, "the ringing phone speaks in the dialog box")
	for m: Dictionary in Story.data.missions:
		for l: Array in m.intro + m.outro if m.has("outro") else m.intro: ok(names.has(l[0]), "a known speaker", l)
		for f: String in m.rep: ok(Story.data.factions.has(f), "a known faction", f)
	var played := 0
	var talks := 0
	var why: Array[String] = []
	var hear := func(a: String, b: String, c: String) -> void: if c == "bad": why.append(a + ": " + b)
	Bus.banner.connect(hear)
	for branch in 2:
		s.done.clear()
		for f: String in s.rep: s.rep[f] = 0
		var favours := {}
		while s.available() or s.favour():
			if s.available().is_empty():
				# Standing is in the way: a favour opens the mission.
				var w := s.favour()
				favours[w.m.id] = true
				var before: int = s.rep[w.f]
				if p.mode == PlayerBody.CAR: p.exit(false)
				j.state = "ringing"
				if not j.answer(w.kind) or j.job.kind != w.kind: ok(false, "a favour is on offer", w.kind); return
				if j.job.has("car"): j.job.erase("car")
				j.job.kind = w.kind if w.kind != "car" else "parcel"
				j.job.who = "dispatch"
				j.state = "active"
				j._end()
				s.odd_job(w.kind, true)
				ok(s.rep[w.f] == before + 1, "a favour is remembered")
				continue
			var m: Dictionary = s.available()[0]
			j.state = "ringing"
			ok(s.start(m), "starts: " + m.id)
			if j.state != "active": return
			for i in 90:
				if j.state != "active" or s.done.has(m.id): break
				var q: Dictionary = j.job.steps[j.job.i]
				k.health = 100.0; k.down = ""
				if main.pages.visible: talks += 1; main.pages.stop()
				if Cinema.on: main.film.stop(); ok(false, "no film where there are pages", m.id)
				match q.type:
					"go": if p.mode == PlayerBody.CAR and not q.get("drive", false): p.exit(false)
					"steal": _goto_car(q.target); main.use()
				if q.type == "go" and not q.get("drive", false): p.stand(q.x, q.y, q.h, 0.0)
				if q.type == "deliver": p.x = q.x; p.y = q.y; p.h = q.h; p.vx = 0.0; p.vy = 0.0
				if q.type == "meet": if p.mode == PlayerBody.CAR: p.exit(false)
				if q.type == "meet" and q.get("met", 0) == 0: ok(Game.cast.here(q.with), "someone waits", [m.id, q.with]); p.stand(q.x + 0.9, q.y, q.h, 0.0); k.heat = 0.0
				if q.type == "ride":
					if p.mode == PlayerBody.FOOT: p.enter(Game.new_car("car", p.x, p.y, p.h, 0, 0, -77))
					if q.aboard: p.car.x = q.to_x; p.car.y = q.to_y
					elif Game.cast.here(q.with): var o: PedBody = Game.cast.units[q.with].officer; p.car.x = o.x + 2.0; p.car.y = o.y; p.car.h = o.h; q.wait = 9.0
					p.x = p.car.x; p.y = p.car.y; p.h = p.car.h; p.vx = 0.0; p.vy = 0.0
					if q.get("whole", false): Game.cast._told = 99; main.hud.dialog.clear()
				if q.type == "hack" and Game.marks.wares:
					if p.mode == PlayerBody.CAR: p.exit(false)
					var w := Game.marks.wares[0]
					for tries in 4:        # a scooter that happens to come by knocks the player down, and the scanner off
						run(9.0, null, func() -> bool: return not Game.tumble.active)
						p.stand(w.x + 2.5, w.y, w.h, PI); Game.scanner.set_on(true); run(0.2)
						if Game.scanner.on: break
					ok(Game.scanner.target.get("kind", "") == "box", "a box to switch", [m.id, Game.scanner.on, Game.scanner.target]); main.use()
				if q.type == "scan": var o: PedBody = Game.cast.units[q.with].officer; if p.mode == PlayerBody.CAR: p.exit(false)
				if q.type == "scan": var o: PedBody = Game.cast.units[q.with].officer; p.stand(o.x + 9.0, o.y, o.h, PI); Game.scanner.set_on(true); run(1.2); if j.state != "active" or j.job.steps[j.job.i] != q: continue
				if q.type == "tail": q.on = 999.0; p.x = q.target.x - 30.0; p.y = q.target.y
				if q.type in ["fetch", "hand_in"]: Game.indoors.goal.taken = true
				if q.type == "smash": for w in Game.marks.wares.duplicate(): Game.marks.strike(w, 999.0)
				if q.type == "hit" and Game.marks.man: k.shot(Game.marks.man, q.x, q.y, 2.0); k.heat = 0.0
				if q.type == "hold": q.in = 999.0
				if q.type in ["wreck", "chase"]: k.damage(q.target, 9999.0); q.target.burn = 0.01
				if q.type == "take_out": for u in s._foes.duplicate(): k.shot(u, u.officer.x - 1.0, u.officer.y, 2.0)
				if q.type == "survive": q.t = 99.0
				if q.type == "lose_heat": k.heat = 0.5
				if q.type == "do": match q.what:
					"enter": _goto_car(Game.parked.near(p.x, p.y, 400.0).filter(func(c: CarBody) -> bool: return c.type == "car" and not c.wreck)[0]); main.use()
					"leave": p.exit(false)
					"speed": p.vx = cos(p.yaw) * 20.0; p.vy = sin(p.yaw) * 20.0
					"marker", "arrive": Game.route.set_marker(pt(p) + Vector2(9.0 if q.what == "arrive" else 40.0, 0))
					"work": k.heat = 0.0; main._action("duty"); ok(Game.duty.on() and not s._held.is_empty(), "a shift within a job", [m.id, Duty.of(p.car), main.hud._note.text]); Game.feats.note("taxi")
					"photo": Game.feats.note("photo")
					"rob": ok(s.wants("rob"), "the till is on offer"); Game.feats.note("robber")
				if q.type == "go" and q.get("drive", false):
					if p.mode == PlayerBody.FOOT: p.enter(Game.new_car("car", q.x, q.y, q.h, 0, 0, -77))
					p.car.x = q.x; p.car.y = q.y; p.x = q.x; p.y = q.y; p.h = q.h; p.vx = 0.0; p.vy = 0.0
				if s.asking: s.choose(branch)
				run(0.1)
			ok(s.done.has(m.id), "can be finished: " + m.id, [j.job.get("i", -1), k.down, main.hud._note.text, why])
			if Game.finds.run: Game.finds.end(false); j.state = "idle"      # the last step was on a skull
			if not s.done.has(m.id): return
			played += 1
		ok(s.done.has("moving_day" if branch == 0 else "first_day") and s.done.has("last_shift" if branch == 0 else "day_shift") and s.done.has("letters_page" if branch == 0 else "the_bidder"), "the story ends, one way or the other")
		ok(favours.has("house_call") == (branch == 0), "the deal with Brandt costs Rosa's trust", favours)
		ok(s.done.has("overtime") == (branch == 0), "Brandt calls only her friends")
		ok(s.done.has("correction") and s.done.has("family_discount"), "missions by standing")
	Bus.banner.disconnect(hear)
	ok(talks > 40, "calls and talks are pages", talks)
	# The guards of a cash van that happens to pass have nothing to do with it.
	var stay := _enemies().filter(func(u: Classic.Unit) -> bool: return u.side_of != "guards")
	ok(played >= 100 and stay.is_empty(), "all missions", [played, stay.map(func(u: Classic.Unit) -> String: return u.side_of)])
	j.state = "ringing"
	s.done.clear()
	p.stand(j.booth_front.x, j.booth_front.y, j.booth_h, 0.0)
	main.use()
	ok(s.asking.size() > 0, "the phone asks")
	main.use()
	ok(j.job.get("kind", "") == "story", "and the story begins")
## What depends on the run: the counters, the lines, the eraser that asks, the scanner that is less sure.
func t_doubts() -> void:
	await fresh()
	var s := Game.story
	var c := Game.scanner
	s.done.clear(); s.noes.clear(); s.tidied = 0
	ok(s.friction() == 0 and s.holds("n<6") and not s.holds("n>5"), "a zero")
	for id: String in ["receipt", "fixed_points", "posters", "the_line"]: s.done[id] = true
	ok(s.friction() == 5, "who only does what is needed", s.friction())
	for id: String in ["clean", "night_mail", "furniture", "brandt_out", "read_212"]: s.done[id] = true
	ok(s.friction() == 13 and s.holds("n>10,read_212,!read_211") and not s.holds("!read_212"), "who does all of it on paper", s.friction())
	ok(s.live([["self", "a"], ["self", "b", "n<6"], ["self", "c", "n>10"]]).map(func(l: Array) -> String: return l[1]) == ["a", "c"], "lines of this run")
	ok(c.margin() == 0 and c.own().ends_with("± 1"), "the plus-minus is hidden", [c.margin(), c.own()])
	s.done.below_zero = true; ok(c.margin() == 35, "and then it is not", c.margin())
	c.cells = 4.0; s.done[Scanner.FROM.eraser] = true
	c.erase_street(); ok(c.holes.is_empty(), "the eraser asks"); run(0.5); c.erase_street()
	ok(c.holes.size() == 1 and s.tidied == 1 and s.noes.is_empty(), "twice is a yes")
	c.erase_street(); run(Scanner.ASKS + 0.5); ok(s.noes.size() == 1 and c.holes.size() == 1 and s.friction() == 14, "nothing is a no", s.noes)
	c.erase_street(); run(Scanner.ASKS + 0.5); ok(s.noes.size() == 1, "counted once a mission")
	var kept: Dictionary = Game.save.world_state().story if Game.save.has_method("world_state") else { "noes": s.noes.keys(), "tidied": s.tidied }
	ok(kept.noes.size() == 1 and kept.tidied == 1, "kept with the world")
	s.done.erase("receipt"); s.done.deleted = true
	var heard := []
	var hear := func(l: Array, _r: bool) -> void: heard.append(l[0].text)
	Bus.said.connect(hear); s._odd = 0.0; main.hud.dialog.clear(); Game.classic.heat = 0.0; s.asking = {}; s._oddity(0.1); Bus.said.disconnect(hear)
	ok(heard.size() == 1, "the city corrects what was right", heard)
	s.done.clear(); s.noes.clear(); s.tidied = 0; c.clear()
## The survey view: who may use it when, and what it switches.
func t_scanner() -> void:
	await fresh()
	var s := Game.scanner
	var p := Game.player
	var k := Game.classic
	Game.story.done.clear(); s.press()
	ok(not s.on, "at first the scanner only beeps")
	for id: String in Scanner.FROM.values(): Game.story.done[id] = true
	ok(s._junctions.size() > 0, "junctions with lights", s._junctions.size())
	if s._junctions:
		p.stand(s._junctions[0] - 14.0, s._junctions[1], Game.map.height(s._junctions[0] - 14.0, s._junctions[1], 1e4), 0.0)
		s.press(); run(0.3)
		ok(s.on and s.amount > 0.0 and s.cells >= Scanner.CELLS, "the view is on")
		s.target = { "kind": "signals", "at": Vector3(s._junctions[0], s._junctions[1], p.h + 3.0), "it": 0, "key": 0 }
		ok(s.act() and s.cells < Scanner.CELLS, "lights take power")
		ok(Game.traffic.force_signals(s._junctions[0], s._junctions[1], 40.0, 2, 1.0) and not Game.traffic.force_signals(1e5, 1e5, 40.0, 2, 1.0), "only where there are lights")
	var one := s.profile(4711)
	ok(one == s.profile(4711) and one.score > 0 and one.score < 100, "everybody has one life", one)
	ok(range(300).all(func(i: int) -> bool: return Scanner.FIRST.find(s.profile(i * 37).name.get_slice(" ", 0)) % 2 == (0 if Scanner.woman(i * 37) else 1)), "and a name that goes with the body")
	s.cells = Scanner.CELLS
	k.heat = 3.0; s.erase_street(); ok(s.holes.is_empty(), "are you sure?"); s.erase_street()
	ok(s.holes.size() == 1 and s.unseen() and s.around(pt(p) + Vector2(300, 0), pt(p)).distance_to(pt(p)) > Scanner.HOLE, "the street is gone, patrols stop at its edge")
	s.set_on(false); k.heat = 0.0
	Game.story.done["deleted"] = true; s.press(); ok(not s.on and s.nobody(), "deleted: dark, and unseen")
	Game.story.done["campaign_trail"] = true; s.press(); ok(s.on, "Mira built another one"); s.set_on(false)
	Game.story.done["ending_law"] = true; s.press(); ok(not s.on, "the Atlas is off")
	Game.story.done.clear(); s.clear()
## The editor's pages, a mission played from it, and one from a stranger.
func t_editor() -> void:
	await fresh()
	for q in Custom.list(): Custom.remove(q)
	var u: StartMenu = main.menu
	u.open(); u._go("missions")
	var press := func(label: String, by := 0) -> void:
		var i := u._rows.find_custom(func(r: Dictionary) -> bool: return r.label.to_upper() == label)
		ok(i >= 0, "a row " + label, u._rows.map(func(r: Dictionary) -> String: return r.label))
		if i < 0: return
		u._sel = i
		if by: u._shift(by)
		else: u._enter()
	press.call("NEW MISSION")
	ok(u._page == "mission" and Custom.list().size() == 1, "a new one, written at once")
	u._pool[0].text = "Größer & besser"; u._pool[0].text_changed.emit(u._pool[0].text)
	press.call("WHO CALLS", 1); press.call("ADD A STEP")
	ok(u._page == "step" and u.missions.m.steps.size() == 2, "a second step")
	for i in Custom.TYPES.size() - 1:
		for r in u._rows.duplicate(): if r.k == "value" and r.label != "KIND": press.call(r.label, 1)
		press.call("KIND", 1)
	ok(u.missions.m.steps[1].type == "go", "round once", u.missions.m.steps[1])
	press.call("WHERE I STAND")
	ok(u.missions.m.map == "test-town" and u.missions.m.steps[1].has("fixed"), "a place on the map", u.missions.m)
	u.locate.emit(func(q: Vector2) -> void: u.missions._fix(u.missions.m.steps[1], q))
	ok(main.city.visible and not u.visible, "the city map asks")
	main.city._mark(main.city.size / 2 + Vector2(30, 0))
	ok(u.visible and u._page == "step" and not main.city.visible, "and answers", u.missions.m.steps[1])
	press.call("BACK")
	var text := Custom.text(u.missions.m)
	press.call("PLAY IT NOW")
	var j := Game.jobs
	ok(not u.visible and j.job.get("kind", "") == "story" and j.job.title == "Größer & besser", "played", u._note)
	var had := Game.money
	for i in 2:
		var q: Dictionary = j.job.steps[j.job.i]
		if q.get("drive", false): Game.player.enter(Game.new_car("car", q.x, q.y, q.h, 0, 0, -77))
		Game.player.x = q.x; Game.player.y = q.y; Game.player.h = q.h
		run(0.1)
	ok(j.state == "idle" and Game.money == had + 300 + Game.tally.paid and Game.story.done.is_empty(), "and paid, without a trace in the story", [j.state, Game.money - had])
	ok(Custom.offered().size() == 1, "the phone has it")
	ok(Custom.parse("[1]").is_empty() and Custom.parse('{"felony_atlas_mission":1}').steps.is_empty(), "no mission at all")
	var odd := Custom.parse('{"felony_atlas_mission":1,"title":7,"giver":"nobody","reward":1e99,"steps":[{"type":"take_out","n":9000,"guns":["nuke"],"near":["a",null]},{"type":"rm"},4,{"type":"do","what":"x"},{"type":"deliver","fixed":{"x":"a"}},{"type":"choice","options":[]}]}')
	ok(odd.steps.size() == 3 and odd.reward == Custom.RICH and odd.steps[0].n == 12.0 and odd.steps[0].guns == ["pistol", "bat"], "what is odd is put right", odd)
	ok(u.missions.take(text) and Custom.list().size() == 2, "from the clipboard")
	for q in Custom.list(): Custom.remove(q)
	u._resume()
## A shift with the police: a stop, a verdict, an arrest, complaints.
func t_beat() -> void:
	await fresh()
	var b := Game.beat
	var p := Game.player
	var k := Game.classic
	var q := Game.places.nearest("station")
	p.stand(q.x, q.y, q.h, 0.0)
	var cars := Game.parked.size()
	b.join(); b.start(q)
	ok(b.on and b.sworn and Game.jobs.state == "active" and Game.places.jacket == Beat.UNIFORM and Game.parked.size() == cars + 1, "on patrol, with a car", Game.parked.size() - cars)
	var c := Game.parked.at(Game.parked.size() - 1)
	ok(c.police and Vector2(c.x - p.x, c.y - p.y).length() < 20.0, "next to the station")
	Game.parked.erase(c); p.enter(c); main._action("horn")
	ok(p.car == c and c.siren, "siren on the horn")
	ok(b.next("stop") and b.one != null, "someone drives too fast")
	b._tale = 0
	var o := b.one.car
	seed(3)
	for i in 120:
		if b.phase != "follow": break
		c.x = o.x - cos(o.yaw) * 12.0; c.y = o.y - sin(o.yaw) * 12.0; p.x = c.x; p.y = c.y; p.vx = 0.0; p.vy = 0.0
		run(0.1)
	if b.phase == "chase": b.phase = "pull"; b.kind = "stop"; b._t = 5.0
	run(6.0, null, func() -> bool: return b.phase == "window")
	ok(b.phase == "window", "stops at the kerb", [b.phase, b.one.driver.speed() if b.one else -1.0])
	p.exit(false); p.stand(o.x - sin(o.yaw) * 1.8, o.y + cos(o.yaw) * 1.8, o.h, 0.0); run(0.2)
	ok(Game.story.asking.get("options", []).size() == 4, "a talk at the window", Game.story.asking)
	Game.story.choose(0)
	ok(b.merit == 2 and b.kind == "" and b._off.size() == 1, "the right verdict", [b.merit, b._off.size()])
	ok(b.next("thief") and b.one.side_of == "suspect", "a thief on foot")
	var from := Vector2(b.one.officer.x, b.one.officer.y)
	p.stand(from.x + 6.0, from.y, b.one.officer.h, 0.0); run(1.5)
	ok(Vector2(b.one.officer.x, b.one.officer.y).distance_to(from) > 3.0, "runs")
	p.x = b.one.officer.x; p.y = b.one.officer.y; p.h = b.one.officer.h; run(0.1)
	ok(b.merit == 4 and Game.witness.people.any(func(w: Witness.Person) -> bool: return w.role == "caught"), "is caught", b.merit)
	b.merit = 16
	ok(b.rank() == 2 and b.next("armed") and b._foes.size() == 4, "armed ones", b._foes.size())
	for u in b._foes.duplicate(): k.shot(u, u.officer.x - 1.0, u.officer.y, 2.0)
	run(0.1)
	ok(b.merit == 19 and k.heat == 0.0, "no crime in it", [b.merit, k.heat])
	b.end()
	ok(not b.on and Game.places.jacket != Beat.UNIFORM and Game.jobs.state == "idle", "home in one's own clothes")
	ok(b.start() and Game.crew.list.size() == 1 and Game.crew.capture().is_empty(), "a sergeant has a partner")
	for i in 3: b._late = -9.0; k.crime("robbery", p.x, p.y)
	ok(not b.on and not b.sworn and Game.crew.list.is_empty() and k.heat == 0.0, "three complaints", [b.strikes, b.sworn])
## The ground is kept, the meshes come and go, and what was run over stays away.
func t_stream() -> void:
	var w: World = main.world
	var path := "res://maps/stuttgart-small.fmap"
	var pack := MapPackage.new()
	pack.open(path); pack.forget_ground()
	w.reach = 900.0
	await w.load_map(path)
	var spots: Array[Vector3] = []
	for i in 4000: spots.append(Vector3(randf_range(-490, 490), randf_range(-490, 490), randf_range(0, 12)))
	var ask := func() -> Array: return spots.map(func(q: Vector3) -> String: return "%.2f %s %s %d" % [w.map.height(q.x, q.y, q.z), w.map.blocked(q.x, q.y, q.z), w.map.nav_free(q.x, q.y), w.map.wet(q.x, q.y)])
	var before: Array = ask.call()
	var signs := w.map.signs().size()
	w._settle()
	ok(pack.ground() != null, "the ground is kept")
	var t := Time.get_ticks_msec()
	# The kept one is only taken together with a painted map; this one comes with the package.
	await w.load_map(path, Vector2(-300, -300))
	print("  loaded in %d ms with the ground of the last time" % (Time.get_ticks_msec() - t))
	var after: Array = ask.call()
	var same := range(spots.size()).filter(func(i: int) -> bool: return before[i] == after[i]).size()
	ok(same >= spots.size() - 8 and w.map.signs().size() == signs, "the same ground", same)
	ok(w.tiles_here() > 3 and w.tiles_here() < w._boxes.size(), "the streets around the player first", w.tiles_here())
	var visit := func(at: Vector2) -> void:
		w.focus = Vector3(at.x, 0, -at.y)
		# Between two batches nothing is on the way for a moment.
		var idle := 0
		# Seconds, not frames: on a busy machine the frames are quicker than the threads.
		var end := Time.get_ticks_msec() + 30000
		while Time.get_ticks_msec() < end:
			w._stream(0.1); await get_tree().process_frame
			idle = idle + 1 if w._loads.is_empty() else 0
			if idle > 8: break
	await visit.call(Vector2.ZERO)
	ok(w.tiles_here() == w._boxes.size(), "then all of them", [w.tiles_here(), w._boxes.size()])
	main.start({ "seed": 3 })
	var p := Game.player
	var lamp: Dictionary = Game.map.props()[0]
	Game.map.knock_near(lamp.x, lamp.y, 0.5, 5.0)
	var fallen: Array = Game.map.take_fallen()
	ok(fallen.size() > 0, "something falls")
	for f: Dictionary in fallen: if f.kind == "prop": Game.map.erase_prop(f.knock)
	w.reach = 60.0
	await visit.call(Vector2(400 if lamp.x < 0 else -400, 400 if lamp.y < 0 else -400))
	ok(w.tiles_here() < 12, "far tiles go", w.tiles_here())
	w.reach = 900.0
	await visit.call(Vector2(p.x, p.y))
	ok(w.tiles_here() == w._boxes.size(), "and come back", w.tiles_here())
	Game.running = false
## What stands out from the facades, and hydrants.
func t_fire() -> void:
	await fresh()
	var w: World = main.world
	var p := Game.player
	var b := Game.blaze
	var k := Game.classic
	# Something green to burn, and what grows there.
	var sum := 0
	var bad := 0
	for i in w._boxes.size():
		for q: Dictionary in w.map.greens(i): sum += q.count
	var spot := Vector2.INF
	var best := -1.0
	for x in range(-200, 201, 3): for y in range(-200, 201, 3):
		var n := w.map.plants_near(x, y, 4.0, true).size() / 9.0 + w.map.lawn(x, y)
		if w.map.lawn(x, y) > 2.0 and n - 0.01 * Vector2(x - p.x, y - p.y).length() > best: best = n - 0.01 * Vector2(x - p.x, y - p.y).length(); spot = Vector2(x, y)
	var a := w.map.plants_near(0.0, 0.0, 200.0, false)
	for i in range(0, a.size(), 9): if w.map.lawn(a[i + 4], a[i + 5]) < 0.2: bad += 1
	ok(sum > 100 and bad == 0 and spot != Vector2.INF, "bushes and flowers on the green, none on paving", [sum, bad, spot])
	if spot == Vector2.INF: return
	var h := w.map.height(spot.x, spot.y, 0.0, 5.0)
	ok(not b.catch_fire(p.x, p.y, p.h, true) or w.map.lawn(p.x, p.y) > 0.0, "paving does not burn")
	b.clear()
	var light := func() -> void: for i in 8: b.catch_fire(spot.x + randf_range(-2, 2), spot.y + randf_range(-2, 2), h, true)
	var dry := func(rain: float) -> void: w.weather.rain = rain; w.weather.wet = rain; w.weather.snow = 0.0; w.weather.cover = 0.0
	dry.call(0.0); light.call()
	var first := b.spots.size()
	for i in 200: b.update(0.05)
	ok(first > 0 and b._count > first, "fire spreads over grass", [first, b._count])
	ok(w.herbs._state.values().has(2) or w.map.plants_near(spot.x, spot.y, 3.0, false).is_empty(), "and chars what grows there")
	for i in 3000: b.update(0.1)
	ok(b.spots.is_empty() and b.since == 0.0, "until nothing is left to burn", b.spots.size())
	b.clear(); light.call()
	for i in 60: b.wet(spot.x, spot.y, 6.0, 0.1)
	ok(b.spots.is_empty(), "water puts it out")
	b.clear(); dry.call(1.0); seed(7); light.call(); first = b.spots.size()
	for i in 400: b.update(0.05)
	ok(b._count <= first + 1, "it does not get far in the rain", [first, b._count])
	# Someone catches fire: runs for five seconds, falls, is black.
	b.clear(); k.torches.clear(); k.downed.clear()
	var q0: PedBody = Game.traffic.peds_near(p.x, p.y, 400.0)[0]
	var at0 := Vector2(q0.x + q0.ox, q0.y + q0.oy)
	ok(k.knockdown(q0, at0.x + 1.0, at0.y, false, 0.3, 1.0, true) and k.torches.size() == 1 and k.downed.is_empty(), "who catches fire runs")
	var far := 0.0
	for i in 48:
		k._update_torches(0.1)
		if k.torches: far = maxf(far, at0.distance_to(Vector2(k.torches[0].ped.x, k.torches[0].ped.y)))
	ok(k.torches.size() == 1 and far > 4.0, "for a few seconds", far)
	for i in 4: k._update_torches(0.1)
	ok(k.torches.is_empty() and k.downed.size() == 1 and k.downed[0].ped.is_limp(), "and falls")
	for i in 40: k._update_downed(0.1)
	ok(k.downed[0].ped.burnt == 1.0, "burnt black", k.downed[0].ped.burnt)
	# The brigade.
	b.clear(); dry.call(0.0); light.call()
	var o := Game.brigade
	ok(o.call_out() and o.teams[0].van.car.service == 2, "an engine sets off")
	if o.teams.is_empty(): return
	var team: Brigade.Hoses = o.teams[0]
	var engine := team.van.car
	var seen := {}
	var crew := 0
	for i in 200:
		if team.phase == "drive": b.clear(); light.call()
		run(1.0); k.health = 100.0
		seen[team.phase] = true; crew = maxi(crew, team.crew.size())
		if o.teams.is_empty(): break
	ok(crew == 3 and seen.has("fight") and b.spots.is_empty(), "three of them put it out", [crew, seen.keys(), b.spots.size()])
	ok(o.teams.is_empty() and (engine.wreck or not Game.parked.has(engine)) and team.hoses.is_empty(), "and drive home", [team.phase, team.t])
	# A call waits while an engine is still cleaning up, and is not lost.
	b.clear(); o._call = {}; o.quiet_until = Game.now + 8.0; Brigade.odds = 1.0; light.call()
	for i in 400:
		if b.spots.size() < 3: b.clear(); light.call()
		run(0.1)
		if o.teams: break
	ok(not o.teams.is_empty() and Game.now >= o.quiet_until, "they come to the next fire, too")
	Brigade.odds = 0.0; k.others.clear(); Game.brigade = Brigade.new(); o = Game.brigade; b.clear()
	# A car blows up.
	Brigade.blasts = 1.0
	var l := Game.jobs.near_lane(p.x, p.y, 200.0)
	var boom := Game.new_car("car", l.x, l.y, l.h, l.yaw, 0xffffff, -92)
	Game.parked.add(boom)
	p.stand(p.x, p.y, p.h, 0.0); k.health = 100.0
	k._wreck(boom); o.quiet_until = 0.0
	var came := false
	var still := 0.0
	for i in 900:
		still = boom.smoke; run(0.1); k.health = 100.0
		if o.teams and o.teams[0].phase == "fight": came = true; break
	ok(came and still > 8.0, "and to a car that blew up, while it still burns", [came, still, o.teams.size()])
	for i in 40:
		if boom.smoke <= 8.0: break
		run(1.0)
	ok(boom.smoke <= 8.0, "which they put out", boom.smoke)
	Brigade.blasts = 0.0; k.others.clear(); Game.brigade = Brigade.new()
	b.clear()
	await main.world.load_map("res://maps/test-town.fmap")
func t_fronts() -> void:
	await fresh()
	var w: World = main.world
	var f := w.fronts
	var settle := func() -> void: for i in 900: f.step(1.0, w.map, w._nodes, func(_i: int) -> float: return 0.0); if i % 3 == 0: await get_tree().process_frame
	await settle.call()
	var points := func() -> int: return f._tiles.values().reduce(func(n: int, o: Variant) -> int: return n + (o.mesh.surface_get_array_len(0) if o else 0), 0)
	var full: int = points.call()
	ok(f.count() > 0 and full > 1000 and w.map.balconies() > 0, "facades have depth", [f.count(), full, w.map.balconies()])
	f.fit(0.5)
	await settle.call()
	ok(points.call() > full * 2, "smaller people, more storeys and balconies", [full, points.call()])
	f.fit(1.0)
	var p := Game.player
	var car := Game.new_car("car", p.x + 3.0, p.y, p.h, 0.0, 0xffffff, -91)
	var J := Game.fx.fountains
	var some: Dictionary = Game.map.props()[0]
	Game.map.knock_near(some.x, some.y, 0.5, 5.0)
	for k: Dictionary in Game.map.take_fallen().filter(func(k: Dictionary) -> bool: return k.kind == "prop").slice(0, 1):
		ok(k.what != "", "a thing that falls says what it is", k)
		k.what = "prop:fire_hydrant"; Game.fx.topple(k)
		car.x = k.x + 3.0; car.y = k.y; car.h = k.h
	ok(J.list.size() == 1, "a broken hydrant spouts")
	Game.classic.damage(car, 9999.0, "self")
	ok(car in Game.classic.burning, "a car burns")
	for i in 20: J.update(0.05)
	ok(car not in Game.classic.burning and not car.wreck, "and puts out what burns beside it")
	for i in 800: J.update(0.1)
	ok(J.list.is_empty(), "until someone turns it off")
## Industry, port, airport parts and motorway signs, from a made-up town (tests/works.osm).
func t_works() -> void:
	var raw := FileAccess.get_file_as_bytes("res://tests/works.osm")
	var rails := func(o: Dictionary) -> int: return o.lines.filter(func(l: Dictionary) -> bool: return absf(l.get("h", 0.0) - 0.75) < 0.001).size()
	for on: int in [1, 0]:
		var gen: RefCounted = ClassDB.instantiate("OsmGenerator")
		gen.begin({ "lat": 48.7, "lon": 9.2, "half": 400, "country": "de", "name": "works", "title": "Works", "works": on, "road_boards": on, "guard_rails": on }, raw, {})
		while gen.step(): pass
		var path := MapMaker.DIR + "works-test.fmap"
		ok(not MapMaker._store(gen.take(), path).has("error"), "a town of factories")
		var pack := MapPackage.new()
		pack.open(path)
		var o: Dictionary = pack.json("objects.json")
		DirAccess.remove_absolute(path)
		if not on:
			ok(rails.call(o) == 0 and not o.has("boards") and not o.has("stacks") and not o.has("movers"), "nothing of it when switched off")
			continue
		ok(o.stacks.size() >= 3 and o.movers.size() >= 1 and o.work_lights.size() > 40, "smoke, turning parts, lamps", [o.stacks.size(), o.movers.size(), o.work_lights.size()])
		var kinds: Array = o.boards.map(func(b: Dictionary) -> String: return b.text.get_slice("|", 0))
		ok(["beacon", "ahead", "exit", "through"].all(func(k: String) -> bool: return k in kinds), "signs before the exit", kinds)
		var signs := RoadBoards.new(main.world.mats)
		signs.build(o.boards, "de")
		var ahead: Dictionary = signs.list.filter(func(b: Dictionary) -> bool: return b.kind == "ahead")[0]
		ok(ahead.ref == "A 8" and ahead.number == "53a" and "Osthafen" in ahead.off and "Stuttgart" in ahead.names, "they say where it goes", ahead)
		ok(o.boards.all(func(b: Dictionary) -> bool: return b.y > -270.0), "beside the right carriageway")
		signs.free()
		ok(rails.call(o) > 300, "guard rails beside the motorway", rails.call(o))
## A church, its bell tower and a square tower, with and without what makes them that.
func t_churches() -> void:
	var els := []
	var put := func(x: float, y: float, w: float, d: float, tags: Dictionary) -> void:
		var ids := []
		for q: Vector2 in [Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + d), Vector2(x, y + d)]:
			els.append({ "type": "node", "id": els.size() + 1, "lat": 48.4 + q.y / 111200.0, "lon": 10.2 + q.x / 73900.0 }); ids.append(els.size())
		els.append({ "type": "way", "id": els.size() + 1, "nodes": ids + [ids[0]], "tags": tags })
	put.call(-40, 0, 34, 12, { "building": "church" }); put.call(20, 0, 7, 7, { "building": "bell_tower", "height": "30" }); put.call(50, 0, 8, 8, { "building": "tower", "height": "24" })
	els.append({ "type": "node", "id": 9001, "lat": 48.4 - 0.0002, "lon": 10.1995 }); els.append({ "type": "node", "id": 9002, "lat": 48.4 - 0.0002, "lon": 10.2005 }); els.append({ "type": "way", "id": 9003, "nodes": [9001, 9002], "tags": { "highway": "residential", "name": "Kirchweg" } })
	var tris := []
	for on: int in [1, 0]:
		var gen: RefCounted = ClassDB.instantiate("OsmGenerator")
		gen.begin({ "lat": 48.4, "lon": 10.2, "half": 100, "country": "de", "name": "churches", "title": "Churches", "churches": on }, JSON.stringify({ "version": 0.6, "elements": els }).to_utf8_buffer(), {})
		while gen.step(): pass
		var path := MapMaker.DIR + "churches-test.fmap"
		var stored := MapMaker._store(gen.take(), path)
		ok(not stored.has("error"), "a parish", stored.get("error", ""))
		var pack := MapPackage.new()
		pack.open(path)
		var names: Array = pack.json("manifest.json").materials
		DirAccess.remove_absolute(path)
		var has := names.filter(func(n: String) -> bool: return n.begins_with("church_"))
		tris.append(has.size())
		if on: ok(["church_glass", "church_door", "church_louvre", "church_clock", "church_gold", "church_trim"].all(func(n: String) -> bool: return n in has) and has.all(func(n: String) -> bool: return main.world.mats.table.has(n)), "windows, a door, a belfry, a clock, something golden on top", has)
	ok(tris[1] == 0, "plain houses when switched off", tris)
## Tracks in the snow: only where it lies, and gone when wiped.
func t_tracks() -> void:
	await fresh()
	var T: SnowTracks = main.world.snow_tracks
	main.world.weather.cover = 0.0
	run(0.3)
	ok(not T.on, "none on bare ground")
	main.world.weather.cover = 1.0
	run(0.1)
	T.blast(Game.player.x, Game.player.y, 3.0)
	ok(T.on and T._list.any(func(q: Dictionary) -> bool: return q.kind == SnowTracks.CRATER), "a crater in the snow")
	main.world.weather.cover = 0.0; run(0.1)
	ok(not T.on, "and gone with it")
## The border holds whoever comes along, and there is land behind it.
func t_outskirts() -> void:
	await fresh()
	var p := Game.player
	var O: Outskirts = main.world.outskirts
	var lim: float = main.world.half - PlayerBody.BORDER
	while not O.is_ready(): await get_tree().process_frame; main.world._process(0.0)
	ok(O.get_child_count() > 8, "land beyond the edge", O.get_child_count())
	var worst := 0.0
	for side in 4: for k: float in [-0.7, -0.2, 0.3, 0.8]:
		var q := O._at(side, k * main.world.half, -0.8)
		var g: float = main.world.map.height(q.x, q.y, 0.0, 60.0)
		worst = maxf(worst, absf(O.land_at(O._at(side, k * main.world.half, 0.0)).x - g))
	ok(worst < 1.2, "it begins at the height of the ground", worst)
	for side in 4:
		var q := O._at(side, 0.0, -9.0); var out := O._at(side, 0.0, 1.0) - O._at(side, 0.0, 0.0)
		p.stand(q.x, q.y, p.surface(q.x, q.y, 0.0, 60.0), out.angle())
		var h0 := p.h
		for i in 240: p.update(1.0 / 30.0, _towards(out), [] as Array[CarBody])
		ok(maxf(absf(p.x), absf(p.y)) <= lim + 0.01 and p.h > h0 - 3.0, "on foot no further, side %d" % side, [p.x, p.y, p.h])
	var c := Game.new_car("car", lim - 25.0, 0.0, p.surface(lim - 25.0, 0.0, 0.0, 60.0), 0.0, 0xffffff, -50)
	p.enter(c); p.vx = 40.0; p.vy = 0.0
	var gas := Intent.new(); gas.up = true
	for i in 150: p.update(1.0 / 30.0, gas, [] as Array[CarBody])
	ok(p.x <= lim + 0.01 and p.h > -5.0, "nor in a car", [p.x, p.h])
	# Thrown over it.
	p.stand(lim - 1.0, 40.0, p.surface(lim - 1.0, 40.0, 0.0, 60.0), 0.0)
	var h1 := p.h
	Game.tumble.start(Vector2(14.0, 0.0), Vector3(6.0, 0.0, 4.0), 1.0, 1.5)
	var least := 1e4
	for i in 240: main.advance(1.0 / 30.0, none); least = minf(least, p.h)
	ok(not Game.tumble.active and p.x <= lim + 0.01 and least > h1 - 4.0, "nor flying", [p.x, least, h1])
	# From the middle of the town it is there as well while the haze lets something through.
	var style: Variant = Settings.values.style
	Settings.values.style = "gritty"; main.world._key = ""; main.world.apply_lighting()
	main.world.outskirts.step(Vector2.ZERO, INF if main.world.env.fog_density < 1.0 else main.world.env.fog_depth_end + 60.0)
	ok(main.world.env.fog_density < 1.0 and main.world.outskirts.get_children().all(func(c: Node3D) -> bool: return c.visible), "thin haze hides nothing", main.world.env.fog_density)
	Settings.values.style = style; main.world._key = ""; main.world.apply_lighting()

func _towards(d: Vector2) -> Intent:
	var i := Intent.new(); i.move = d; i.run = true
	return i
## Warm at noon in July, cold in January, and never a thaw under snow.
func t_clothes() -> void:
	await fresh()
	# Shapes of heads: what the scripts send has to be what the library takes apart.
	var all := Cast.looks({ "cut": "bob" })
	ok(OsmAgentView.people_row() == 108 and all.size() % 20 == 0 and all[-20] == -1 and all[-4] == -1, "looks and shapes of heads, twenty numbers each", all.size())
	for c: Dictionary in Story.data.characters.values(): if c.has("looks") and c.has("body"): ok(c.looks.get("skull", {}).keys().all(func(k: String) -> bool: return k in Cast.SKULLS) and c.looks.has("skull"), "a head of their own: " + str(c.name))
	ok(Materials.skulls().get_depth() == Materials.SKULL.z, "the fields that bend them")
	var w: World = main.world
	var was := [w.doy, w.hour, w.lat, w.weather.cover]
	w.lat = 48.8; w.weather.cover = 0.0; w.doy = 200; w.hour = 15.0
	var july := w.air()
	w.doy = 15; w.hour = 4.0
	var january := w.air()
	ok(july > 22.0 and july < 30.0 and january < 0.0 and january > -10.0, "a German year", [july, january])
	w.doy = 200; w.weather.cover = 1.0
	ok(w.air() <= 0.0, "snow means cold")
	w.doy = was[0]; w.hour = was[1]; w.lat = was[2]; w.weather.cover = was[3]
func t_traffic() -> void:
	await fresh()
	var worst := 0.0
	var total := 0.0
	for i in 300:
		var t := Time.get_ticks_usec()
		main.advance(1.0 / 60.0, none)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		total += ms; worst = maxf(worst, ms)
	print("  a frame takes %.2f ms of script and simulation, at most %.1f" % [total / 300, worst])
	ok(total / 300 < 8.0, "frame time", total / 300)
	ok(Game.traffic.vehicle_count() > 10, "still traffic")
	main.world.set_semantic(true)
	run(0.2)
	main.world.set_semantic(false)
	for t: String in Daylight.PRESETS: main.world.set_hour(main.world.preset_hour(t)); run(0.1)
	ok(main.world.night == 1.0 and main.world._lamp_pool.visible != main.world.lights.full, "lamps at night", main.world.night)
	ok(main.world.lights._lamps.any(func(l: SpotLight3D) -> bool: return l.visible) or main.world._lamps.is_empty(), "street lights")

# ---------- input and interface ----------
## The sliders for shade, contrast and saturation.
## The search for the best settings, on machines that do not exist, and the profiler.
func t_bench() -> void:
	# A machine: what each thing costs in ms, on top of `base`, scaled with the resolution.
	var asked := [0]
	var machine := func(base: float, k: float) -> Callable: return func(v: Dictionary) -> float:
		asked[0] += 1
		var ms := base
		for q: Array in [["shadows", true, 2.5], ["contact", true, 2.0], ["mirrors", true, 1.5], ["traffic_shadows", true, 2.0], ["lighting", "full", 2.0]]: if v[q[0]] == q[1]: ms += q[2]
		ms += v.msaa * 0.6 + v.view / 50.0 + v.objects / 100.0 + v.shadow_size / 4096.0
		return ms * k * pow(v.scale3d / 100.0, 1.4)
	var best := func(k: float, from: String, goal := 60.0) -> Dictionary:
		var out: Dictionary = await Benchmark.search(machine.call(2.0, k), from, goal)
		return out
	var q: Dictionary = await best.call(0.3, "medium")
	ok(q.preset == "ultra" and q.goal == 60.0 and not q.values.has("fps"), "a fast machine gets everything", q)
	q = await best.call(1.0, "ultra")
	ok(q.preset == "high" and q.ms <= 15.4, "down to what fits", q)
	q = await best.call(1.6, "high")
	ok(q.preset == "medium" and q.ms <= 15.4 and Benchmark.LESS.keys().any(func(k: String) -> bool: return Graphics.PRESETS.medium.has(k) and q.values[k] != Graphics.PRESETS.medium[k]), "something of the next one is added", q)
	q = await best.call(6.0, "medium")
	ok(q.goal == 30.0 and q.values.fps == 30 and q.ms <= 30.7, "thirty where sixty are out of reach", q)
	q = await best.call(60.0, "low")
	ok(q.values.scale3d == 50 and q.values.view == 25, "less than low for the slowest", q)
	ok(asked[0] < 60, "without asking too often", asked[0])
	for v: Array in [["llvmpipe (LLVM 20)", 4, 8, 16.0, 2.0, false, "low"], ["Apple M2", 1, 8, 16.0, 5.0, false, "high"], ["Intel(R) UHD Graphics 620", 1, 8, 16.0, 2.0, false, "medium"], ["NVIDIA GeForce RTX 4080", 2, 16, 32.0, 8.3, false, "ultra"], ["NVIDIA GeForce RTX 3060", 2, 12, 16.0, 2.0, false, "high"], ["Adreno (TM) 740", 1, 8, 11.5, 2.0, true, "medium"], ["Mali-G52", 1, 8, 3.7, 2.0, true, "low"]]:
		var got := Hardware.rate(v[0], v[1], v[2], v[3], v[4], v[5])
		ok(got == v[6], "%s: %s" % [v[0], v[6]], got)
	var held := { "mid": 16.7, "p95": 17.2, "ms": 16.7, "gpu": 6.0, "script": 2.0, "draw": 1.0 }
	ok(Benchmark.held(held, 60.0) and Benchmark.load_of(held, 60.0) < 8.0 and Benchmark.brake(held, 60.0) == "THE SCREEN", "held back by the screen, not by the work")
	ok(Benchmark.points([{ "fps": 60.0 }, { "fps": 60.0 }]) == 600, "points")
	Benchmark.last = { "mode": "tune", "preset": "low", "goal": 60.0, "ms": 12.0, "values": { "view": 75 }, "before": { "view": 50 } }
	var had: int = Settings.get_value("view")
	main.menu.show_results()
	ok(main.menu._rows.any(func(r: Dictionary) -> bool: return r.label == "USE THESE SETTINGS"), "a suggestion to take or leave")
	main.menu._use_these()
	ok(Settings.get_value("view") == 75 and main.menu._page == "graphics", "taken", main.menu._page)
	Settings.put("view", had); main.menu.title(); main.menu.visible = false; Benchmark.last = {}
	# The profiler: every part of a frame has its mark, and a recording is a table.
	await fresh()
	Settings.put("perf", "full")
	ok(Prof.on, "somebody looks")
	Prof.record()
	for i in 5: Prof.start(); main.advance(0.02, Intent.new()); Prof.finish()
	ok(Prof.parts.size() >= 12 and Prof.frames.size() == 4, "the parts of a frame", [Prof.parts.keys(), Prof.frames.size()])
	var path := Prof.record()
	var rows := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	ok(rows.size() == 5 and rows[0].split(",").size() == rows[1].split(",").size(), "a table", [path, rows.size()])
	DirAccess.remove_absolute(path)
	Settings.put("perf", "off")
	ok(not Prof.on, "and nobody any more")
	# Ramming someone on a job that has no steps: a taxi, a patrol, a race.
	Game.jobs.state = "active"; Game.jobs.job = { "kind": "duty", "steps": [], "i": 0 }
	var c := Game.new_car("car", 0.0, 0.0, 0.0, 0.0, 0xffffff, -77)
	Game.classic.hp_of(c); var hp: float = c.hp
	Game.classic.bump(c, 20.0)
	ok(c.hp < hp, "a taxi can dent others", [hp, c.hp])
	Game.jobs.state = "idle"; Game.jobs.job = {}

## Names, keys, sizes, lights, graphics.
func t_choices() -> void:
	await fresh()
	var shop := { "word": "BAKERY", "x": 10.0, "y": 20.0, "name": "Real Bakery Ltd" }
	var c := { "shops": [shop.duplicate()], "list": [{ "kind": "bank", "x": 1.0, "y": 2.0, "name": "Real Bank" }, { "kind": "sight", "x": 3.0, "y": 4.0, "name": "Tower" }] }
	Names.apply(c, "de")
	ok(c.shops[0].name != shop.name and c.list[0].name != "Real Bank" and c.list[1].name == "Tower" and c.shops[0].name == Names.invented("BAKERY", "de", 10.0, 20.0), "invented firms, real sights", c)
	var salons := { "shops": range(20).map(func(i: int) -> Dictionary: return { "word": "HAIR", "x": i * 31.0, "y": 5.0 }) }
	Names.apply(salons, "de"); var jokes := {}
	for s: Dictionary in salons.shops: jokes[s.name] = 1
	ok(jokes.size() == 20, "twenty hairdressers, twenty puns", jokes.keys())
	Settings.values.names = "real"; c.shops[0].name = shop.name; Names.apply(c, "de")
	ok(c.shops[0].name == shop.name, "or the real ones"); Settings.values.names = "invented"
	var key := func(code: int) -> InputEventKey: var e := InputEventKey.new(); e.physical_keycode = code as Key; e.pressed = true; return e
	Keys.bind("use", KEY_G)
	ok(key.call(KEY_G).is_action("use") and not key.call(KEY_E).is_action("use") and key.call(KEY_ENTER).is_action("use") and key.call(KEY_E).is_action("weather") and Keys.label("use") == "G", "keys change places")
	ok(Signs.plain(Story._key("{use}")) == "G", "and texts know")
	var m: StartMenu = main.menu
	m.open(); m._go("options"); m._go("keys")
	m._sel = m._rows.find_custom(func(q: Dictionary) -> bool: return q.label == tr("HORN, TOW ROPE")); m._enter()
	m._unhandled_input(key.call(KEY_5)); ok(m._asked == "horn", "digits are taken")
	m._unhandled_input(key.call(KEY_F7)); ok(m._asked == null and Keys.code("horn") == KEY_F7 and m._page == "keys", "asked for in the menu")
	var tap := func(b: int) -> void:
		var e := InputEventJoypadButton.new(); e.button_index = b as JoyButton; e.pressed = true; m._unhandled_input(e)
	m._root("options"); m._trail = [["main", 0]]; m._sel = m._rows.find_custom(func(q: Dictionary) -> bool: return q.k == "item" and q.label != "BACK")
	tap.call(JOY_BUTTON_A); ok(m._page != "options", "A selects"); tap.call(JOY_BUTTON_B); ok(m._page == "options", "B goes back", m._page)
	Settings.put("swap_ab", true)
	tap.call(JOY_BUTTON_B); ok(m._page != "options", "or the other way round"); tap.call(JOY_BUTTON_A); ok(m._page == "options", "both of them")
	Settings.put("swap_ab", false)
	Keys.bind_pad(JOY_BUTTON_Y, JOY_BUTTON_X)
	ok(Keys.button(JOY_BUTTON_Y) == JOY_BUTTON_X and Keys.button(JOY_BUTTON_X) == JOY_BUTTON_Y, "buttons too")
	Keys.reset(); ok(key.call(KEY_E).is_action("use") and Keys.label("horn") == "H", "as it was")
	for p: String in Graphics.PRESETS: Graphics.choose(p); ok(Graphics.preset() == p and get_window().msaa_3d == Graphics.PRESETS[p].msaa, "graphics: " + p)
	ok(main.world.reach > 900.0, "a longer view", main.world.reach)
	Graphics.choose("high")
	# Far away: simpler meshes; behind the camera: none.
	var q := OsmAgentView.new()
	for n: String in ["body_sedan", "body_sedan@1", "body_sedan@2", "body_sedan@3"]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = TrafficView.plain_box(); q.attach(n, mm); q.set_meta(n.replace("@", "_"), mm)
	var set_ := CarSet.new()
	for i in 4: set_.add(Game.new_car("car", i * 30.0, 0.0, 0.0, 0.0, 0, 0))
	q.set_eye(Vector3(0, 2, 0), 11.0); q.update(null, 1.0, set_, [], [])
	var had := range(4).map(func(i: int) -> int: return (q.get_meta("body_sedan" + ("_%d" % i if i else "")) as MultiMesh).visible_instance_count)
	ok(q.count("body_sedan") == 0 or had == [1, 1, 1, 1], "a level for every distance", had)
	var all := 0
	for n: String in OsmAgentView.pool_names(): if n.begins_with("body_"): all += q.count(n)
	q.set_frustum([Plane(Vector3.LEFT, -45.0)], Vector3.ZERO, 0.0); q.update(null, 1.0, set_, [], [])
	var left := 0
	for n: String in OsmAgentView.pool_names(): if n.begins_with("body_"): left += q.count(n)
	ok(all == 4 and left == 2, "nothing behind the camera", [all, left])
	Settings.put("objects", 30); ok(is_equal_approx(Settings.object_reach(), 48.0 if Settings.light else 78.0) and Graphics.preset() == "", "things end sooner"); Settings.put("objects", 100)
	Settings.put("text_size", 200); ok(main.hud._note.get_theme_font_size("font_size") == 28, "large text")
	Settings.put("text_size", 100)
	Settings.put("flashes", false); ok(Settings.blink(4.0) == Settings.blink(0.5), "nothing flashes"); Settings.put("flashes", true)
	m._resume()
func t_look() -> void:
	await fresh()
	Game.world.set_hour(12.0)
	var m: StartMenu = main.menu
	m.open(); m._go("options"); m._go("look"); m._layout()
	await get_tree().process_frame
	ok(m._rows.size() == 6 and not m._back.visible and m._view.position.y > m._h * 0.4, "low, with the game above", m._view)
	var sun: float = Game.world.sun.light_energy
	m._sel = 0; m._shift(1); m._shift(1)
	ok(Settings.values.shade == Settings.LOOK.shade + 20 and Game.world.sun.light_energy > sun, "deeper shade")
	m._rows[1].set.call(1.0); m._build(); m._sel = 1; m._shift(1)
	m._rows[2].set.call(0.0)
	ok(Settings.values.contrast == 160 and main.screen.material.get_shader_parameter("contrast") == 1.6 and main.screen.material.get_shader_parameter("saturation") == 0.0, "to the ends, not round", Settings.values.contrast)
	# The buttons beside a value, with the mouse or a finger.
	var send := func(at: Vector2, down: bool, moved := false) -> void:
		var e: InputEventMouse = InputEventMouseMotion.new() if moved else InputEventMouseButton.new()
		e.position = at * m._u
		if moved: e.button_mask = MOUSE_BUTTON_MASK_LEFT
		else: e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		m._gui_input(e)
	var knob := func(i: int, part: int) -> Vector2: return m._knob(part, m._tops[i] - m._scroll, m._tall(m._rows[i])).get_center()
	var click := func(at: Vector2) -> void: send.call(at, true); send.call(at, false)
	m._reset_look()
	for hand: bool in [false, true]:
		Settings.touch = hand; m._layout()
		click.call(knob.call(0, -1)); var less: int = Settings.values.shade
		click.call(knob.call(0, 1)); click.call(knob.call(0, 1))
		ok(less == Settings.LOOK.shade - 10 and Settings.values.shade == less + 20, "back is back, on is on", [hand, less, Settings.values.shade])
		send.call(knob.call(0, 0), true); send.call(knob.call(0, 0) + Vector2(500, 0), true, true); send.call(knob.call(0, 0) + Vector2(500, 0), false)
		ok(Settings.values.shade == Settings.RANGES.shade[1], "a gauge can be pulled", Settings.values.shade)
		send.call(knob.call(0, -1), true)
		for i in 12: m._process(0.1)
		send.call(knob.call(0, -1), false)
		ok(Settings.values.shade <= Settings.RANGES.shade[1] - 40, "held down it goes on", Settings.values.shade)
		m._reset_look()
	m._go("game"); m._layout()
	var at := m._rows.find_custom(func(q: Dictionary) -> bool: return q.label == tr("WEATHER"))
	var sky: String = Settings.values.weather
	click.call(knob.call(at, 1)); var other: String = Settings.values.weather
	click.call(knob.call(at, -1))
	ok(other != sky and Settings.values.weather == sky, "one on, one back", [sky, other, Settings.values.weather])
	m._go_back(); Settings.touch = false; m._layout()
	m._reset_look()
	ok(Settings.values.shade == Settings.LOOK.shade and Settings.values.saturation == 100 and absf(Game.world.sun.light_energy - sun) < 0.001, "and back")
	m._resume()
func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = at * get_window().content_scale_factor; e.pressed = down
		Input.parse_input_event(e); Input.flush_buffered_events()
## Half-size cars and people, from the start and while playing.
## Names over the shops, posters, and lines around things.
func t_signs() -> void:
	await fresh()
	var g: ShopSigns = main.world.shops
	ok(not g.list.is_empty() and g.list.all(func(q: Dictionary) -> bool: return q.text != ""), "shops have signs", g.list.size())
	ok(g.list.all(func(q: Dictionary) -> bool: return q.style == ShopSigns.DOWN or q.W >= 0.8 and q.W <= 8.5), "signs are as wide as their walls allow")
	ok(g.list.all(func(q: Dictionary) -> bool: return q.style != ShopSigns.DOWN or q.W < 1.5 and q.H > 2.5), "what hangs down a front is narrow")
	await run(1.0)
	ok(g.list.filter(func(q: Dictionary) -> bool: return q.slot >= 0).size() <= 64, "only near signs are painted")
	var body: ShaderMaterial = main.view._body
	Settings.values.outline = true; main._setting_changed("outline"); await run(0.3)
	ok(body.next_pass != null and main.world._nodes.values().any(func(l: Array) -> bool: return l.any(func(o: MeshInstance3D) -> bool: return o.material_overlay != null)), "outlines on")
	var inked := func() -> bool: main.menu._go("graphics"); return main.menu._rows.any(func(q: Dictionary) -> bool: return q.label == "THICKNESS OF OUTLINES")
	ok(inked.call(), "how thick can be set")
	Settings.put("ink", 150); main.menu._go("graphics"); ok(main.menu._rows.any(func(q: Dictionary) -> bool: return q.get("value", "") == "150 %" and q.has("gauge")), "and is shown"); Settings.put("ink", 100)
	Settings.values.outline = false; main._setting_changed("outline")
	ok(not inked.call(), "without lines there is nothing to set")
	ok(body.next_pass == null and main.world._nodes.values().all(func(l: Array) -> bool: return l.all(func(o: MeshInstance3D) -> bool: return o.material_overlay == null)), "outlines off")
func t_size() -> void:
	await fresh()
	var p := Game.player
	var sum := func() -> float:
		var n := 0.0
		for i in Game.parked.size(): n += Game.parked.at(i).L
		return n
	var full: float = sum.call()
	var rail := Game.traffic.rail_near(0, 0, 1e4).map(func(c: CarBody) -> float: return c.L)
	Settings.put("size", 50)
	ok(is_equal_approx(sum.call(), full / 2.0) and is_equal_approx(p.ped.size, 0.51), "everyone shrinks at once", [sum.call(), full])
	var cars := Game.traffic.vehicles_near(0, 0, 1e4)
	ok(cars.size() > 3 and cars.all(func(c: CarBody) -> bool: return c.W <= 1.3), "the traffic too", cars.size())
	ok(Game.traffic.rail_near(0, 0, 1e4).map(func(c: CarBody) -> float: return c.L) == rail, "trams stay on their gauge")
	run(8.0)
	ok(Game.traffic.vehicle_count() > 3 and Game.traffic.metrics().overlaps == 0, "the traffic runs", Game.traffic.metrics())
	# The same turn takes half the room.
	var turn := func() -> float:
		var d := PlayerBody.new(Game.map, 0, 0)
		d.enter(Game.new_car("car", 0, 0, 0, 0, 0, -9)); d.steer = 0.5; d.vx = 1.0
		d.update(0.01, Intent.new(), [])
		return absf(d.yaw)
	var small: float = turn.call()
	Settings.put("size", 100)
	ok(small > 1.7 * turn.call(), "a tighter turn", small)
	ok(is_equal_approx(sum.call(), full) and is_equal_approx(p.ped.size, 1.02), "and grows back")
	run(3.0)
	# A world keeps its cars at full size, whatever is set.
	var c := Game.new_car("car", 0, 0, 0, 0, 0, -9)
	Game.resize(0.5)
	ok(is_equal_approx(Game.save._pack(Game.new_car("car", 0, 0, 0, 0, 0, -9)).L, c.L), "saved at full size")
	Game.resize(1.0)
	Settings.put("size", 60)
	await fresh()
	ok(is_equal_approx(sum.call(), full * 0.6), "a city that starts small", [sum.call(), full])
	run(5.0)
	Settings.put("size", 100)
func t_input() -> void:
	await fresh()
	# A finger works the menu, on its rows and on the button that opens it.
	var m: StartMenu = main.menu
	var before := get_window().size
	get_window().size = Vector2i(824, 1784)     # the headless window is a stamp
	main._enable_touch()
	await get_tree().process_frame
	_tap(main.touch._knobs.menu.rect.get_center())
	ok(m.visible, "a tap opens the menu")
	await get_tree().process_frame
	for label: String in ["OPTIONS", "BACK", "RESUME"]:
		var i := m._rows.find_custom(func(q: Dictionary) -> bool: return q.label == label)
		m._sel = i; m._follow()
		_tap(Vector2(m._view.position.x + 30, m._tops[i] - m._scroll + 8) * m._u)
	ok(not m.visible, "taps lead through it", m._page)
	var said := [-1]
	Game.story.ask("Tea?", ["Yes", "No"], func(i: int) -> void: said[0] = i)
	for i in 3: await get_tree().process_frame
	_tap((main.hud.find_children("*", "ChoiceBox", true, false)[0]._col.get_child(2) as Control).get_global_rect().get_center())
	ok(said[0] == 1 and not Input.emulate_mouse_from_touch, "a tap answers a question", str(said))
	Game.story.asking = {}
	Game.touch = false; main.touch.set_active(false)
	get_window().size = before
	var p := Game.player
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = true
	Input.parse_input_event(e); Input.flush_buffered_events()
	ok(main._keys().up, "W")
	e = e.duplicate(); e.pressed = false
	Input.parse_input_event(e); Input.flush_buffered_events()
	ok(not main._keys().up, "W released")
	# Touch: the stick points where to go, at any heading.
	var t: TouchControls = main.touch
	t.size = Vector2(390, 844); t._layout(); t.visible = true
	t._touch(0, Vector2(110, 640), true)
	t._off = Vector2(0, -56)
	var k := t.read(p, 0.02)
	ok(k != null and k.up and k.run and absf(k.face - PI / 2) < 0.01, "stick up walks north")
	p.enter(Game.new_car("car", p.x, p.y, p.h, 0.0, 0, -79))
	k = t.read(p, 0.02)
	ok(k.up and k.steer > 0.9, "stick up steers a car heading east to the left", k.steer)
	t._off = Vector2(-56, 0)
	k = t.read(p, 0.02)
	ok(k.down and not k.up, "stick back reverses")
	t._touch(1, t._knobs.fire.rect.get_center(), true)
	ok(t.firing, "fire button")
	t.release()
	ok(t.read(p, 0.02) == null and not t.firing, "released")
	t.visible = false
	# Mouse aim turns A and D into sidesteps.
	p.stand(p.x, p.y, p.h, 0.0)
	main._aim = pt(p) + Vector2(0, 10)
	var q := Intent.new()
	q.right = true
	var r: Intent = main._aim_keys(q)
	ok(r.snap and absf(r.face - PI / 2) < 0.01 and r.move == Vector2(1, 0), "mouse aim")
	var at := pt(p)
	for i in 10: p.update(0.02, r, [] as Array[CarBody])
	ok(p.x > at.x + 0.2 and absf(p.y - at.y) < 0.05 and p.ped.course < -0.5, "D goes right while looking up", [pt(p) - at, p.ped.course])
	Game.touch = true
	r = main._aim_keys(q)
	ok(r.move == Vector2(1, 0) and r.face == 0.0, "the same after the screen was touched")
	Game.touch = false
	# The camera that turns with the player: the mouse turns both, keys stay screen directions.
	p.stand(p.x, p.y, p.h, PI / 2)
	Settings.put("camera", "follow")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(300, 0); motion.screen_relative = motion.relative
	main._input(motion)
	for i in 30: main._camera(0.03)
	ok(absf(main.cam_turn + 1.05) < 0.01, "the mouse turns the camera to the right", main.cam_turn)
	main._update_aim()
	var fwd := Vector2.from_angle(main.cam_turn + PI / 2)
	r = main._aim_keys(q)
	ok(absf(angle_difference(r.face, fwd.angle())) < 0.05 and r.move.distance_to(fwd.rotated(-PI / 2)) < 0.01, "looks up the screen, D goes right on it", [r.face, r.move])
	var a := main.camera.unproject_position(World.to_godot(p.x, p.y, p.h)) as Vector2
	ok(main.camera.unproject_position(World.to_godot(p.x + r.move.x, p.y + r.move.y, p.h)).x > a.x + 1.0, "as seen by the camera")
	# The right stick turns and tilts the tilted camera, whether it turns along or not.
	for mode: String in ["tilt", "follow"]:
		Settings.put("camera", mode); main._turn_to = 0.0; main.cam_turn = 0.0; main.pitch = deg_to_rad(55.0)
		main.pad.active = true; main.pad.look = 1.0; main.pad.tip = 1.0
		for i in 10: main._camera(0.03)
		main.pad.look = 0.0; main.pad.tip = 0.0
		for i in 20: main._camera(0.03)
		ok(absf(main.cam_turn + 0.84) < 0.03 and absf(main.pitch - deg_to_rad(55.0) + 0.33) < 0.02, "right stick, camera: " + mode, [main.cam_turn, rad_to_deg(main.pitch)])
		for i in 40: main._camera(0.03)
		ok(Settings.get_value("pitch") == 36, "the angle is kept", Settings.get_value("pitch"))
		main.pad.active = false
	Settings.put("pitch", 55)
	ok(absf(main.pitch - deg_to_rad(55.0)) < 0.001, "the menu sets it too")
	# Nearly level: low behind the player, and never inside a house.
	Settings.put("camera", "tilt"); Settings.put("pitch", 10); main._turn_to = 0.0; main.cam_turn = 0.0
	var buried := 0; var low := 99.0; var lain := 0; var mid := int(main.world.half) - 40
	Settings.put("peek", "shift")          # the camera gets out of the way
	for n in 3000:
		if lain >= 40: break
		var x := float(n * 41 % (2 * mid) - mid); var y := float(n * 97 % (2 * mid) - mid)
		var g: float = Game.map.height(x, y)
		if is_nan(g) or g > 2.0 or Game.map.height(x, y, 1e4) > g + 1.0 or Game.map.blocked(x, y, g): continue
		lain += 1
		p.stand(x, y, g, 0.0); main._reach = 14.0
		for i in 60: main.follow_player(0.05)
		var eye: Vector3 = main.camera.position
		if Game.map.height(eye.x, -eye.z, 1e4) > eye.y + 0.05: buried += 1
		low = minf(low, eye.y - g)
	ok(lain >= 40 and buried == 0 and low > 0.5 and low < 5.0, "ten degrees: at eye level, in no house", [lain, buried, low])
	Settings.put("pitch", 55); Settings.put("camera", "follow")
	# Every country has its services: a sheet, lamps, clothes.
	var bare: Array = Livery.LOOKS.keys().filter(func(c: String) -> bool: return Livery.numbers(c).size() != 18 or not ResourceLoader.exists("res://assets/textures/livery_%s_half.webp" % c))
	ok(bare.is_empty() and Livery.of("de") == "de" and Livery.of("ca") == "us" and Livery.of("<null>") == "int", "liveries by country", bare)
	# Against a house wall behind the player the camera rises until nothing is in between.
	var behind := 0; var shut := 0
	var hidden := 0; var walls := 0; var half := int(main.world.half) - 40
	for n in 4000:
		if walls >= 60: break
		var x := float(n * 37 % (2 * half) - half); var y := float(n * 101 % (2 * half) - half)
		var g: float = Game.map.height(x, y)
		if is_nan(g) or g > 2.0 or Game.map.height(x, y, 1e4) > g + 1.0 or Game.map.blocked(x, y, g): continue
		for side in 4:
			var out := Vector2.from_angle(side * PI / 2.0)
			if not Game.map.height(x + out.x * 4.0, y + out.y * 4.0, 1e4) > g + 6.0: continue
			walls += 1
			p.stand(x, y, g, 0.0)
			main._turn_to = angle_difference(PI / 2.0, out.angle() + PI)
			for i in 60: main._camera(0.03)
			var body := World.to_godot(x, y, g + 1.0)
			for i in range(1, 80):
				var w: Vector3 = body.lerp(main.camera.position, i / 80.0)
				if Game.map.height(w.x, -w.z, 1e4) > w.y + 0.3: hidden += 1; break
			# The same place where houses open instead: hidden there means open.
			Settings.put("peek", "open")
			for i in 60: main._camera(0.03)
			for i in range(1, 80):
				var w: Vector3 = body.lerp(main.camera.position, i / 80.0)
				if Game.map.height(w.x, -w.z, 1e4) > w.y + 0.3:
					behind += 1
					if main.peek.wide < 1.0: shut += 1
					break
			Settings.put("peek", "shift")
	ok(hidden == 0 and walls > 0, "never behind a house", [hidden, walls])
	ok(behind > 5 and shut == 0, "or the house opens", [shut, behind])
	Settings.put("peek", "open")
	Settings.put("camera", "above")
	main._camera(0.03)
	ok(main.cam_turn == 0.0 and not main.tilt, "and back to north up")
func t_ui() -> void:
	await fresh()
	Bus.said.emit([{ "who": "self", "text": "One." }, { "who": "garage", "text": "Two." }], true)
	var d: DialogBox = main.hud.dialog
	ok(d.visible and d.current() == "One.", "dialog shows the first line")
	d.skip(); d.skip()
	ok(d.current() == "Two.", "and the second")
	d.clear()
	ok(Game.money_text(1234567) == "$1,234,567" and Game.money_text(90) == "$90", "money")
	ok(Jobs.color_name(0x8c1c1c) in ["maroon", "red"] and Jobs.color_name(0xe8e8e8) == "white" and Jobs.color_name(0x1f6fb2) == "blue" and Jobs.color_name(0xd8d2c4) == "white", "colour names")
	ok(Jobs.compass(0, 1) == "north" and Jobs.compass(-1, -1) == "south-west", "compass")
	run(1.5)
	ok(main.hud._district.text != "", "district", main.hud._district.text)
	ok(main.menu._maps.size() >= 2, "maps in the menu")
	ok(not get_tree().quit_on_go_back, "Android's back button does not quit")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.menu.visible and Game.running, "it opens the menu")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not main.menu.visible, "and closes it")
	var c: Comic = main.hud.comic
	c.clear()
	Game.sound.play("explosion", Game.player.x, Game.player.y, Game.player.h)
	ok(c._words.size() == 1 and c.shake > 0.0, "an explosion has a word and shakes the picture")
	Bus.banner.emit("Busted", "", "busted")
	ok(c._big.get("text", "") == "BUSTED", "and an arrest a page")
	c.clear()
	# Every page has rows and leads back.
	var m: StartMenu = main.menu
	m.open()
	for page: String in ["status", "options", "game", "graphics", "ease", "keys", "dev"]:
		m._go(page)
		ok(m._rows.size() > 3, "menu page " + page)
		m.back()
		ok(m._page == "main", "back from " + page)
	m._go("game")
	var at := m._rows.find_custom(func(q: Dictionary) -> bool: return q.label == "WEATHER")
	m._sel = at; m._shift(1)
	ok(Settings.get_value("weather") != "clear" and Game.world.weather.preset == Settings.get_value("weather"), "the weather changes from the menu")
	Settings.put("weather", "clear")
	m.leave.emit()
	ok(not Game.running and m.visible and m._rows[0].label == "NEW GAME", "to the title")
## The film before a new world: from the first shot to the player's own camera, and gone at a key.
func t_film() -> void:
	await fresh({ "film": true })
	var f: Cinema = main.film
	ok("phone" not in main.hud.dialog.current() and not Cinema.on, "the phone waits for the film", main.hud.dialog.current())
	f.play(Intro.shots())
	ok(Cinema.on and not main.hud.visible and f._shots.size() >= 4, "it runs", f._shots.size())
	var most := 0.0
	var low := INF
	for i in 1200:
		f.tick(1.0 / 30.0)
		if not Cinema.on: break
		main.advance(1.0 / 30.0, f.keys)
		var c: Vector3 = main.camera.position
		most = maxf(most, c.y); low = minf(low, c.y - Cinema.roof(c.x, -c.z))
	ok(not Cinema.on and main.hud.visible and f.time > 15.0 and f.time < 30.0, "it ends by itself", f.time)
	ok(most > 40.0 and low > 0.1, "over the roofs, never in a house", [most, low])
	ok("phone" in main.hud.dialog.current(), "then it is explained", main.hud.dialog.current())
	var at: Vector3 = main.camera.position
	run(0.1)
	ok(at.distance_to(main.camera.position) < 2.0, "the last shot ends where the game's camera is", [at, main.camera.position])
	f.play(Intro.shots())
	for i in 30: f.tick(1.0 / 30.0); main.advance(1.0 / 30.0, f.keys)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_SPACE; e.pressed = true
	f._input(e)
	ok(not Cinema.on and not f.visible and main.camera.fov == 42.0, "any key ends it", [Cinema.on, f.visible, main.camera.fov, f._fov, f._i, f._shots.size()])
	# The second trailer quotes the story, word for word: a voice recorded for one fits the other.
	var l := StoryTrailer.shots()
	var secs: float = l.reduce(func(n: float, q: Dictionary) -> float: return n + q.secs, 0.0)
	ok(secs > 60.0 and secs < 90.0, "between 60 and 90 seconds", secs)
	var book := FileAccess.get_file_as_string(Story.FILE)
	var said: Array = l.filter(func(q: Dictionary) -> bool: return q.has("said")).map(func(q: Dictionary) -> Array: return q.said)
	for q in l: for p: Dictionary in q.get("page", { "panels": [] }).panels: if p.has("say"): said.append(p.say)
	var odd := said.filter(func(q: Array) -> bool: return not (Story.data.characters.has(q[0]) and JSON.stringify(q[1]).trim_prefix("\"").trim_suffix("\"") in book))
	ok(said.size() >= 9 and odd.is_empty(), "nobody says what is not in the script", odd)
	# Drawn scenes: every picture is there, and the city is back after them.
	f.play(l.filter(func(q: Dictionary) -> bool: return q.has("page")))
	var drawn := 0
	while Cinema.on:
		f.tick(0.1)
		if f._sheet.visible: for p in f._sheet._frames: if f._sheet.pic(p.spec.pic): drawn += 1
	ok(drawn > 100 and not f._sheet.visible and not get_viewport().disable_3d, "people are drawn", drawn)
	# Nobody in front of the scanner walks through a shop.
	await main.world.load_map("res://maps/stuttgart-small.fmap"); main.start({ "seed": 5, "film": true }); main.menu.visible = false
	f.play([l[2], l[l.size() - 4]])
	var inside := {}
	var folk := {}
	while Cinema.on:
		f.tick(0.1)
		for u in StoryTrailer._team:
			var o := u.officer
			folk[o.id] = true
			if Game.map.blocked(o.x, o.y, o.h, 1.7, 0.3, 0.2): inside[o.id] = [snappedf(o.x, 0.1), snappedf(o.y, 0.1)]
	var names := {}
	for i in 4: names[Game.scanner.profile(30060 + i * 37).name.get_slice(" ", 0)] = true          # those with a tag
	ok(names.size() == 4, "four people, four first names", names.keys())
	ok(folk.size() == 6 and inside.is_empty(), "nobody walks through a wall", [folk.size(), inside])
## What was done in a world is still done after leaving and coming back.
func t_worlds() -> void:
	var m: StartMenu = main.menu
	var id := SaveGame.create("Old Town!", { "id": "test-town", "title": "Test town", "half": 200.0 }, "a word")
	ok(id == "old-town" and SaveGame.list().size() == 1, "a new world", id)
	await main.play_world(id)
	ok(Game.running and Game.save.head.name == "Old Town!", "it opens")
	run(2.0)
	# Take a parked car, move it, wreck another, run over a post, earn something.
	var mine: CarBody = Game.save._origin[0][0]
	Game.parked.erase(mine)
	Game.player.enter(mine)
	var wreck: CarBody = Game.save._origin[1][0]
	Game.classic.damage(wreck, 9999.0, "impact"); run(3.0)
	var fell := 0
	for i in range(0, 400, 20): fell += Game.map.knock_near(i - 200.0, 0.0, 40.0, 5.0)
	run(0.2)
	Game.money = 4321; Game.weapons.give("smg", 77); Game.classic.health = 55.0; Game.story.done["x"] = true; Game.story.earn("ring", 3); Game.jobs.done = 4
	Game.story.done["lesson_wheels"] = true; Game.story.count = 3
	Game.world.set_hour(23.99); run(1.0)
	ok(fell > 0 and Game.save.poles.size() >= fell and Game.world.day == 2, "posts and days", [fell, Game.save.poles.size(), Game.world.day])
	fell = Game.save.poles.size()
	var at := pt(Game.player)
	var n: int = Game.parked.size() - Game.crash._shunted.filter(func(q: Dictionary) -> bool: return not q.car.wreck and not q.car.used).size()
	var now := Game.now
	var t0 := Time.get_ticks_usec()
	ok(Game.save.write(), "it is written")
	print("      saved in %.1f ms, %d bytes" % [(Time.get_ticks_usec() - t0) / 1000.0, FileAccess.get_file_as_bytes(SaveGame.dir + id + ".world").size()])
	main.to_title()
	ok(m._rows[0].label == "CONTINUE" and m._worlds[0].money == 4321, "it is offered on the title")
	await main.play_world(id)
	var p := Game.player
	ok(p.mode == PlayerBody.CAR and pt(p).distance_to(at) < 0.5 and p.car.color == mine.color, "in the same car at the same place", [pt(p), at])
	ok(Game.parked.size() == n and Game.parked.near(wreck.x, wreck.y, 0.5).any(func(c: CarBody) -> bool: return c.wreck), "the wreck is still there", [Game.parked.size(), n])
	ok(Game.map.knock_near(0.0, 0.0, 40.0, 0.0) == 0 and Game.save.poles.size() == fell and Game.fx.fallen_count() == 0, "the posts are still gone")
	var says := func(label: String) -> String: return m._status_rows().filter(func(q: Dictionary) -> bool: return q.label == label)[0].value
	ok(SaveGame.list()[0].missions == 3 and says.call("MISSIONS DONE") == "3" and says.call("ODD JOBS") == "1", "missions are counted, odd jobs apart", [SaveGame.list()[0].missions, says.call("MISSIONS DONE"), says.call("ODD JOBS")])
	# A world from before there was a counter: a lesson, two contracts.
	var old := SaveGame.read(id); old[1].jobs.erase("missions"); old[1].endless = 2; old[1].story.done = ["lesson_wheels", "x"]
	Game.story.count = 0; Game.save.restore({ "story": old[1].story }); ok(Game.story.count == 1, "the story of an old world counts", Game.story.count)
	Game.endless.level = 2; Game.story.recount(); ok(Game.story.count == 3, "and its contracts", Game.story.count)
	Game.endless.level = 0; Game.story.count = 3
	ok(Game.money == 4321 and Game.weapons.ammo.smg == 77 and Game.classic.health > 54.0 and Game.story.done.has("x") and Game.story.rep.ring == 3 and Game.jobs.done == 4 and Game.world.day == 2 and absf(Game.now - now) < 0.1, "money, weapons, health, story, days")
	run(1.0)
	# A copy goes its own way; a broken file falls back to the one before.
	m.open(); m._copy_running()
	ok(SaveGame.list().size() == 2, "a copy", m._note)
	main.to_title()
	FileAccess.open(SaveGame.dir + id + ".world", FileAccess.WRITE).store_string("broken")
	ok(SaveGame.read(id).size() == 2 and SaveGame.read(id)[0].money == 4321, "a broken file")
	SaveGame.rename(id, "New name")
	for w in SaveGame.list():
		m.refresh_worlds(); m._look(w)
		ok(m._page == "world" and m._rows.size() > 8, "its page")
	SaveGame.reset(id)
	ok(SaveGame.read(id)[0].name == "New name" and SaveGame.read(id)[1].is_empty(), "start over")
	for w in SaveGame.list(): SaveGame.remove(w.id)
	ok(SaveGame.list().is_empty(), "deleted")
func t_sound() -> void:
	# Every sound exists, loops loop, and the police band has all it may be asked to say.
	var bad: Array[String] = []
	for n in Sound.names():
		var a: AudioStreamWAV = load(Sound.DIR + n + ".wav") if ResourceLoader.exists(Sound.DIR + n + ".wav") else null
		if a == null or (a.loop_mode == AudioStreamWAV.LOOP_FORWARD) != (n in Sound.loops()): bad.append(n)
	for n in Classic.CRIMES: if not ResourceLoader.exists(Radio.BAND + "crime_" + n + ".ogg"): bad.append(n)
	for n in PlayerBody.SPECS: if not ResourceLoader.exists(Radio.BAND + "in_" + n + ".ogg"): bad.append(n)
	ok(bad.is_empty(), "sounds and police lines", bad)
	var on := func(l: Array) -> Array: return Sound.files("punch", func(f: String) -> bool: return f in l)
	ok(on.call(["punch.wav"]) == ["punch.wav"] and on.call(["punch.wav", "punch_2.wav", "punch_3.wav", "punch_5.wav"]).size() == 3, "versions of a sound")
	ok(on.call(["punch.wav", "punch_2.ogg", "punch_3.ogg"]) == ["punch_2.ogg", "punch_3.ogg"] and on.call(["punch.wav", "punch.ogg"]) == ["punch.ogg"], "a recording silences the synthetic one")
	var steps := {}
	var twice := false
	for i in 40:
		var was: Variant = Game.sound._last.get("step")
		Game.sound._pick("step"); twice = twice or was == Game.sound._last.step; steps[Game.sound._last.step] = true
	ok(steps.size() == 3 and not twice, "three steps, never one twice in a row", steps)
	var plain := AudioStreamWAV.new()
	var second := PackedByteArray()
	second.resize(48000)
	plain.format = AudioStreamWAV.FORMAT_16_BITS; plain.mix_rate = 24000; plain.data = second
	ok(Sound.looped(plain).loop_end == 24000 and plain.loop_mode == AudioStreamWAV.LOOP_FORWARD and Sound.looped(AudioStreamOggVorbis.new()).loop, "loops loop by themselves")
	var r := Game.radio
	ok(r.stations.size() >= 6 and r.stations[-1] == Radio.POLICE, "radio stations", r.stations)
	r.stop()
	Game.classic.heat = 1.0
	r.crime("shot", true, true)
	ok(r._queue.size() >= 4 and r._queue[0] == "level_1", "the police talk when heat rises", r._queue)
	Game.classic.heat = 0.0
	r.stop()
	await t_acoustics()
	t_first()
func t_acoustics() -> void:
	await fresh()
	var u := Game.sound.space
	var bus := func(n: String) -> int: return AudioServer.get_bus_index(n)
	var hear := func() -> void: for i in 40: u.update(0.05)
	hear.call()
	ok(u.place == "" and not AudioServer.is_bus_effect_enabled(bus.call("Space"), 0) and not AudioServer.is_bus_effect_enabled(bus.call("Outside"), 0), "in the open nothing is added")
	Game.tunnels.on = true; hear.call()
	ok(u.place == "tunnel" and u._echo.wet > 0.3 and AudioServer.is_bus_effect_enabled(bus.call("Space"), 0), "a tunnel echoes", u._echo.wet)
	Settings.put("echo", false); hear.call(); ok(u._echo.wet == 0.0, "unless switched off"); Settings.put("echo", true)
	Game.tunnels.on = false
	var shop: Dictionary = {}
	for q: Dictionary in Game.places.list: if shop.is_empty() and Game.indoors.can(q): shop = q
	if Game.indoors.enter(shop):
		hear.call()
		ok(u.place in ["room", "hall"] and u._wall.cutoff_hz < 700.0 and Acoustics.lift() < -40.0, "the street is behind a wall", [u.place, u._wall.cutoff_hz, Acoustics.lift()])
		Settings.put("muffle", false); hear.call(); ok(u.walls == 0.0, "unless switched off"); Settings.put("muffle", true)
		Game.indoors.leave()
	else: ok(false, "a shop to go into")
	Game.player.soak = 0.5; hear.call(); ok(u._water.cutoff_hz < 450.0, "under water", u._water.cutoff_hz); Game.player.soak = 0.0; hear.call()
	ok(u._water.cutoff_hz > 20000.0, "and up again")
	ok(Acoustics.shift(20.0) > 1.1 and Acoustics.shift(-20.0) < 0.92 and Acoustics.rush(25.0, 3.0) > 0.4 and Acoustics.rush(25.0, 17.0) == 0.0, "cars rush past")
	Settings.put("passing", false); ok(Acoustics.shift(20.0) == 1.0, "unless switched off"); Settings.put("passing", true)
	var m := Game.sound.chase
	var k := Game.classic
	var play := func(n: float) -> void: k.seen = 0.0; for i in roundi(n / 0.05): m.update(0.05, false)
	Game.radio._tune("")
	k.heat = 1.5; play.call(3.0); ok(not m._live, "no music for one star")
	k.heat = 2.5; play.call(3.0); var soft := m.force; k.heat = 5.0; play.call(3.0)
	ok(m._live and soft > 0.2 and m.force == 1.0, "more of it with every star", [soft, m.force])
	Settings.put("chase", false); play.call(6.0); ok(not m._live and not m._out.playing, "unless switched off"); Settings.put("chase", true)
	k.heat = 0.0; m.stop()
	Settings.put("effects", false); ok(AudioServer.is_bus_mute(bus.call("World")), "all effects off")
	Settings.put("effects", true); ok(not AudioServer.is_bus_mute(bus.call("World")), "and on")
## The questions of the first start.
func t_first() -> void:
	var m: StartMenu = main.menu
	m.ask_first()
	ok(m._page == "first" and m._rows.any(func(q: Dictionary) -> bool: return q.has("gauge")) and m._rows[-1].label in ["NEXT", tr("NEXT")], "questions at the first start")
	m._go("cams"); m._shift(1); ok(Settings.get_value("camera") == "tilt" and m._rows[0].at == 1, "a camera by its picture"); m._shift(-1)
	m._go("ctl"); m._shift(1); ok(Settings.get_value("controls") == "turn", "and the controls"); m._shift(1)
	ok(m._rows[-1].label in ["READY", tr("READY")], "then it is done"); m._go_back(); m._go_back()
	Settings.values.setup = false; m._go_back()
	ok(Settings.get_value("setup") and m._page == "main", "leaving them is an answer too")
## Tutorial, story and sandbox: who has a story, and who may cheat.
func t_modes() -> void:
	var f := Game.feats
	var was := [f.done.duplicate(), f.told, f.active.duplicate()]
	var head := func(mode: String) -> Dictionary: return { "head": { "id": "modes-1", "name": "M", "map": "test-town", "place": "T", "half": 300.0, "seed": 5, "secs": 0.0, "day": 1, "money": 0, "missions": 0, "played": 0.0, "format": 1, "version": "0", "mode": mode } }
	var cheat: String = Feats.CHEATS.keys().filter(func(c: String) -> bool: return not Feats.CHEATS[c].has("once") and not Feats.CHEATS[c].has("armed"))[0]
	for id: String in Feats.LIST: f.done[id] = 1
	f.told = false; f.active[cheat] = true
	var kinds := func() -> Array: return [Story.data.missions.filter(func(m: Dictionary) -> bool: return m.has("lesson") and Story._in_mode(m)).size(), Story.data.missions.filter(func(m: Dictionary) -> bool: return not m.has("lesson") and Story._in_mode(m)).size()]
	await fresh(head.call("story"))
	ok(Game.mode == "story" and kinds.call()[1] > 50 and not f.on(cheat) and not f.usable(cheat) and Game.classic.on, "a story without cheats", [Game.mode, kinds.call(), f.on(cheat), Game.classic.on])
	f.finished()
	ok(f.told and f.on(cheat), "until its end was seen once")
	f.told = false
	await fresh(head.call("free"))
	ok(kinds.call() == [0, 0] and f.on(cheat), "a sandbox with cheats and without a story", [kinds.call(), f.on(cheat)])
	await fresh(head.call("learn"))
	ok(kinds.call()[0] >= 10 and kinds.call()[1] == 0, "a tutorial with nothing but lessons", kinds.call())
	await fresh()
	ok(Game.mode == "" and kinds.call()[1] > 50 and f.on(cheat), "a world from before has everything, as before", [Game.mode, kinds.call(), f.on(cheat)])
	f.done = was[0]; f.told = was[1]; f.active = was[2]
	main.menu._go("modes"); ok(main.menu._rows[0].k == "cards" and main.menu._rows[0].cards.size() == 3, "three cards"); main.menu._root()
## A story is saved in a safe house and nowhere else: not on leaving, not during a mission, not with the police about.
func t_nights() -> void:
	Settings.values.interiors = false
	for city: String in ["test-town", "stuttgart-small", "musterstadt"]:
		if MapPackage.find(city) == "": continue
		var m := MapPackage.new(); m.open(MapPackage.find(city)); var half: float = m.manifest.half; m.close()
		var id := SaveGame.create("Nights", { "id": city, "title": city, "half": half }, "7", [], "story")
		await main.play_world(id)
		var p := Game.player
		var q := Game.places.find("house:home")
		var far := pt(p).distance_to(Vector2(q.x, q.y))
		print("      %s: home %.0f m from the start" % [city, far])
		ok(Game.places.owned.has("house:home") and far < 80.0 and not Game.map.blocked(q.x, q.y, q.h), "a house from the start, close by: " + city, [q, far])
		var u := Vector2.from_angle(q.yaw + PI)
		if city != "test-town": ok(Game.map.height(q.x + u.x * 4.0, q.y + u.y * 4.0, 1e4) > q.h + 2.5, "with a building behind its door: " + city)      # the test town has none
		if city != "test-town": SaveGame.remove(id); continue
		var kept := func() -> int: return SaveGame.read(id)[0].money
		var asks := func() -> bool: p.stand(q.x, q.y, q.h, 0.0); Game.story.asking = {}; Game.places.use(); return _pick_option("Save the game")
		Game.money = 100; Game.save.due = true; main._keep(99.0); Game.save.write(); main.menu.open()
		ok(kept.call() == 0 and main.menu._rows[-1].label == "QUIT TO TITLE" and not main.menu._rows.any(func(r: Dictionary) -> bool: return r.label == "SAVE A COPY"), "nothing is saved by itself")
		main.menu.visible = false
		Game.classic.heat = 1.5; ok(asks.call() and kept.call() == 0, "nor with the police about"); Game.classic.heat = 0.0
		var was := Game.jobs.state
		Game.jobs.state = "active"; ok(asks.call() and kept.call() == 0, "nor on a mission")
		Game.jobs.state = was; ok(asks.call() and kept.call() == 100, "but at home", kept.call())
		Game.money = 200; p.stand(q.x, q.y, q.h, 0.0); Game.places.use()
		ok(_pick_option("morning") and kept.call() == 200, "and by going to bed", kept.call())
		Game.money = 300; main.to_title(); await main.play_world(id)
		ok(Game.money == 200 and pt(Game.player).distance_to(Vector2(q.x, q.y)) < 1.0, "leaving saves nothing, one wakes up at home", Game.money)
		# With an address it is that one.
		SaveGame.remove(id); main.to_title()
		id = SaveGame.create("Nights", { "id": city, "title": city, "half": half }, "7", [60.0, 40.0], "story")
		await main.play_world(id)
		q = Game.places.find("house:home")
		ok(Game.places.owned.has("house:home") and Vector2(q.x, q.y).distance_to(Vector2(60, 40)) < 60.0 and pt(Game.player).distance_to(Vector2(q.x, q.y)) < 5.0, "the address of the player", [q])
		SaveGame.remove(id); main.to_title()
	Settings.values.interiors = true
	await fresh()
## What stops one, and where it ends: handrails, the parapet of an underground entrance.
func t_edges() -> void:
	await main.world.load_map(MapPackage.find("stuttgart-small")); main.start({ "seed": 5 }); main.menu.visible = false
	var m := Game.map
	var open := 0
	var sides := 0
	for s: Dictionary in Game.world.objects.stairs:
		for i in s.path.size() - 1:
			var a := Vector3(s.path[i].x, s.path[i].y, s.path[i].h)
			var b := Vector3(s.path[i + 1].x, s.path[i + 1].y, s.path[i + 1].h)
			var c := (a + b) / 2.0
			if a.distance_to(b) < 2.5 or absf(a.z - b.z) < 0.5 or c.z < s.path[0].h + 1.2: continue
			for k: float in [-0.75, 0.75]:
				var q := Vector2(c.x, c.y) + Vector2(b.x - a.x, b.y - a.y).normalized().orthogonal() * k
				sides += 1; open += int(not m.blocked(q.x, q.y, c.z, 1.5, 0.8, 0.25))
	ok(sides > 300 and open < sides / 50, "nobody falls off the stairs to a roof", [open, sides])
	var low := 0
	var high := 0
	var wells: Array = Game.world.city.get("wells", [])
	for w: Dictionary in wells:
		var q := Vector2(w.x, w.y) + Vector2.from_angle(w.yaw) * 3.0
		low += int(m.car_blocked(q.x, q.y, w.yaw, 4.0, 1.8, w.h, 1.5)); high += int(m.car_blocked(q.x, q.y, w.yaw, 4.0, 1.8, w.h + 9.0, 1.5))
	# The mapped stairs at the start in Stuttgart: walked down, not lying on the pavement beside a hole.
	ok(wells.any(func(w: Dictionary) -> bool: return Vector2(w.x, w.y).distance_to(Vector2(6.1, -2.8)) < 1.0 and w.len > 8.0), "the way down is where the city has it")
	ok(wells.size() > 5 and low == wells.size() and high <= wells.size() / 4, "an underground entrance stops a car, not a helicopter", [low, high, wells.size()])
	await fresh()
## Contracts: someone in the street, goods, a counter behind a door.
func t_marks() -> void:
	var j := Game.jobs
	var k := Game.classic
	var a := Game.marks
	var u := Game.indoors
	var at := Vector3(Game.player.x, Game.player.y, Game.player.h)
	Game.endless.level = 0
	Game.weapons.select("fist")
	Game.story.start(Game.endless.make("manners"), true)
	var pay: int = j.job.reward
	var was := Vector2(a.man.officer.x, a.man.officer.y)
	for i in 200: a.update(0.1)
	ok(a.man != null and Vector2(a.man.officer.x, a.man.officer.y).distance_to(was) > 0.5 and not a._runs, "somebody strolls about", was)
	ok(a.man.officer.shirt_hex == Marks.LOOKS[j.job.steps[0].look] and "{" not in Game.story.target().label, "as described", Game.story.target().label)
	var money := Game.money
	for i in 2: k.shot(a.man, at.x, at.y, 0.5)
	Game.story.update(0.05)
	ok(j.state == "idle" and Game.money > money + pay, "with fists: the bonus", [money, pay, Game.money])
	k.heat = 0.0; Game.weapons.select("pistol")
	Game.story.start(Game.endless.make("manners"), true); money = Game.money; pay = j.job.reward
	k.shot(a.man, at.x, at.y, 0.9); Game.story.update(0.05)
	ok(j.state == "idle" and Game.money == money + pay, "with a gun: none", [money, pay, Game.money])
	ok(range(60).all(func(_i: int) -> bool: return Game.endless.make("smash").steps[0].what != "showcase"), "showcases stay with the jeweller")
	Game.story.start(Game.endless.make("smash"), true)
	var n := a.wares.size()
	ok(n == int(j.job.steps[0].n) and Game.boxes_near(a.wares[0].x, a.wares[0].y, 1.0, null).has(a.wares[0].box), "goods in the street", n)
	a.strike(a.wares[0], 20.0); ok(a.wares.size() == n, "it takes more than one blow")
	var far := a.wares.back() as Marks.Ware
	k.blast(far.x, far.y, far.h, 5.0, 300.0, null)
	ok(a.wares.size() < n, "or one explosion")
	while a.wares: a.strike(a.wares[0], 500.0)
	Game.story.update(0.05)
	ok(j.job.i == 1, "all of it broken"); j.fail("x"); k.heat = 0.0
	var enter := func() -> bool:
		Game.player.stand(j.job.steps[j.job.i].x, j.job.steps[j.job.i].y, j.job.steps[j.job.i].h, 0.0); Game.places.update()
		return u.enter(Game.places.list.filter(func(q: Dictionary) -> bool: return q.id == u.goal.id)[0])
	Game.story.start(Game.endless.make("raid"), true)
	ok(enter.call() and a.wares.size() == int(j.job.steps[0].n), "goods behind a door", a.wares.size())
	a.strike(a.wares[0], 500.0); u.update(0.05); u.leave()
	ok(enter.call() and a.wares.size() == int(j.job.steps[0].n) - 1, "what is broken stays broken", a.wares.size())
	while a.wares: a.strike(a.wares[0], 500.0)
	u.update(0.05); ok(u.goal.taken, "none left"); u.leave(); Game.story.update(0.05)
	ok(j.state == "idle", "out, and done"); k.heat = 0.0
	Game.story.start(Game.endless.make("visit"), true)
	ok(enter.call() and a.man != null and a.man.officer.h < Below.EDGE, "somebody behind a door")
	k.shot(a.man, at.x, at.y, 1.0); u.update(0.05); u.leave(); Game.story.update(0.05)
	ok(j.job.i == 1, "and no more"); j.fail("x"); k.heat = 0.0
	Game.story.start(Game.endless.make("parcels"), true)
	ok(enter.call() and j.job.limit < 1000.0, "a parcel", j.job.limit)
	Game.player.stand(u._loot_at.x, u._loot_at.y, House.DEPTH, 0.0); u.update(0.05); Game.story.update(0.05)
	ok(j.job.i == 1, "on the counter"); u.leave(); j.fail("x")
	j.near_booth(1.0)
	j.state = "ringing"; Game.story._work()
	ok(Game.story.asking.options.size() == Endless.TRADES.size(), "four kinds of work", Game.story.asking); Game.story.asking = {}; j.state = "idle"
	var m := Custom.fresh()
	for t: String in ["hit", "smash", "hand_in"]: m.steps.append(Custom.step(t))
	var back := Custom.parse(Custom.text(m))
	ok(back.steps.size() == 4 and back.steps[1].way == "any" and back.steps[2].what == "crates" and not back.steps[2].inside, "the editor has them", back.steps)
	a.clear(); k.others.clear(); k.heat = 0.0; Game.player.stand(at.x, at.y, at.z, 0.0)
## What the map says about a house is what it looks like: a street with one house per tag (building_tags of the generator).
## Who does not get on is told of FIX ME, and it puts them on the street, also with a car.
func t_unstuck() -> void:
	await fresh()
	var p := Game.player
	var u := Game.unstuck
	var told: Array[String] = []
	var hear := func(t: String) -> void: told.append(t)
	Bus.note.connect(hear)
	var go := Intent.new(); go.up = true
	u._quiet = 0.0
	for i in 40: u.update(0.1, go); p.x += 0.2
	for i in 50: u.update(0.1, go)
	ok(told.is_empty(), "on the way, or not long enough", told)
	for i in 30: u.update(0.1, go)
	ok(told.size() == 1 and "FIX ME" in told[0], "six seconds on the spot", told)
	for i in 100: u.update(0.1, go)
	ok(told.size() == 1, "said once")
	u._quiet = 0.0; u._tried = 0.0
	for i in 100: u.update(0.1, none)
	ok(told.size() == 1, "who stands still is not stuck")
	var at := pt(p)
	ok(u.fix() == "" and Jobs.roomy(Game.map, p.x, p.y, p.h) and pt(p).distance_to(at) > 1.5, "a free spot", pt(p).distance_to(at))
	at = pt(p); u.fix()
	ok(pt(p).distance_to(at) > 15.0, "asked again at once: further away", pt(p).distance_to(at))
	var c: CarBody = main.spawn_car_near(); p.enter(c); Game.now += 60.0
	ok(u.fix() == "" and p.car == c and Game.map.near_lane(p.x, p.y, 2.0, false) >= 0 and not Crash.stuck(c, c.x, c.y, c.yaw), "with the car, on a lane")
	Bus.note.disconnect(hear)

func t_houses() -> void:
	var m := MapMaker.new()
	add_child(m)
	var path: String = await m._generate({ "lat": 48.5, "lon": 9.0, "half": 230, "country": "de", "title": "Houses" }, FileAccess.get_file_as_bytes("res://tests/overpass-houses.json"))
	ok(path != "", "a street of houses", m.error)
	m.queue_free()
	var cpp := FileAccess.get_file_as_string("res://core/src/gen/walls.cpp").get_slice("PALETTE[] = {", 1).get_slice("}", 0)
	ok(cpp == "" or Array(cpp.split(",")).map(func(c: String) -> String: return c.strip_edges().trim_prefix("0x")) == Materials.PALETTE, "generator and game have the same colours")
	if path == "": return
	await main.world.load_map(path)
	main.start(); main.menu.visible = false
	var w: World = main.world
	var used := {}
	var zip := ZIPReader.new(); zip.open(path)
	for n in zip.get_files(): if n.ends_with(".glb"):
		var b := zip.read_file(n)
		for q: Dictionary in JSON.parse_string(b.slice(20, 20 + b.decode_u32(12)).get_string_from_utf8()).materials: used[q.name] = true
	zip.close()
	var lost := used.keys().filter(func(k: String) -> bool: return not w.mats.table.has(k))
	ok(lost.is_empty(), "every material of the houses is known", lost)
	for k: String in ["facade_timber", "facade_stone", "facade_masonry", "facade_wood", "facade_glass", "facade_metal", "facade_stucco", "facade_modern", "facade_residential@27", "roof_pan", "roof_glass"]: ok(used.has(k), "built of " + k)
	ok(w.objects.doors.size() == 7 * 23, "doors where the map has them", w.objects.doors.size())
	# Under the arcade, between the columns and through the passage one can walk; not through a pier.
	for q: Array in [[Vector2(-125.0, -14.0), true, "arcade"], [Vector2(-77.0, -14.5), true, "colonnade"], [Vector2(-38.0, -19.0), true, "passage"], [Vector2(-125.0, -20.0), false, "house"], [Vector2(-145.0 + 40.0 / 11, -12.3), false, "pier"], [Vector2(31.4, -25.1), false, "column"]]:
		ok(w.map.blocked(q[0].x, q[0].y, 0.1) != q[1], "%s: %s" % [q[2], "free" if q[1] else "solid"])
	DirAccess.remove_absolute(path)

## Streets without a single house: what story and jobs need is built beside them (core_houses.cpp).
func t_core() -> void:
	var e: Array[Dictionary] = []
	var id := 1
	for q: Array in [[[-0.0019, 0.0], [0.0, 0.0002], [0.0019, 0.0]], [[0.0, -0.0026], [0.0, 0.0002], [0.0001, 0.0026]]]:
		var n: Array = q.map(func(c: Array) -> int: return 2 if c[0] == 0.0 and c[1] == 0.0002 else 100 + id * 10 + q.find(c))
		for i in 3: e.append({ "type": "node", "id": n[i], "lat": 48.5 + q[i][0], "lon": 9.0 + q[i][1] })
		e.append({ "type": "way", "id": id, "nodes": n, "tags": { "highway": "residential", "name": "Street %d" % id } }); id += 1
	for c: Array in [[0.0003, 0.0003], [0.0003, 0.0009], [0.0008, 0.0009], [0.0008, 0.0003]]: e.append({ "type": "node", "id": 500 + e.size(), "lat": 48.5 + c[0], "lon": 9.0 + c[1] })
	var l := e.slice(-4).map(func(o: Dictionary) -> int: return o.id)
	e.append({ "type": "way", "id": 9, "nodes": l + [l[0]], "tags": { "natural": "water" } })
	var m := MapMaker.new()
	add_child(m)
	var path: String = await m._generate({ "lat": 48.5, "lon": 9.0, "half": 200, "country": "de", "title": "Nowhere", "has_buildings": true }, JSON.stringify({ "elements": e }).to_utf8_buffer())
	ok(path != "", "a crossing in the fields", m.error)
	m.queue_free()
	if path == "": return
	await main.world.load_map(path)
	main.start({ "seed": 3 }); main.menu.visible = false
	var words := {}
	for s: Dictionary in Game.map.signs(): words[s.word] = true
	for w: String in ["HOTEL", "GARAGE", "PUB", "FOOD", "PAWN", "+", "FASHION", "BANK", "HAIR", "GOLD"]: ok(words.has(w), "a house for " + w, words.keys())
	ok(Game.atlas.of("police").size() == 1 and Game.atlas.of("hospital").size() == 1, "police and hospital")
	var rooms := Game.places.list.filter(func(q: Dictionary) -> bool: return Indoors.kind_of(q) != "")
	ok(rooms.size() >= 8, "doors with rooms behind them", rooms.map(func(q: Dictionary) -> String: return q.kind))
	for k: String in ["garage", "guns", "food", "medic", "clothes", "house", "station", "clinic", "office", "depot", "bank"]: ok(not Game.places.nearest(k).is_empty(), "somewhere to go: " + k)
	DirAccess.remove_absolute(path)

## The same crossing in Chicago and in Stuttgart (regions/*.json, gen/region.cpp).
func t_regions() -> void:
	ok(Region.of("de", 48.78, 9.18).is_empty() and Region.generator("de", 48.78, 9.18) == "", "no region: houses as ever")
	ok(Region.of("us", 40.7, -74.0).kinds.block.tank > Region.of("us", 41.9, -87.6).kinds.block.tank, "New York has its own ways")
	ok(Region.of("ca", 45.4285, -75.7135).name == "Québec" and Region.of("ca", 45.52, -73.58).name == "Québec" and Region.of("ca", 46.81, -71.21).name == "Québec", "French signs in Gatineau, Montréal and Québec")
	ok(Region.of("ca", 45.4236, -75.7009).name != "Québec" and Region.of("ca", 43.65, -79.38).name != "Québec" and Region.of("us", 44.48, -73.21).name != "Québec", "none in Ottawa, Toronto and Burlington")
	ok(Region.of("gb", 55.95, -3.19).name == "Edinburgh" and Region.of("gb", 57.48, -4.22).name == "Scotland" and Region.of("gb", 54.97, -1.61).name != "Scotland" and Region.of("es", 37.39, -5.99).name == "The white South", "Edinburgh, Inverness, Newcastle, Seville")
	ok(Region.of("de", 52.52, 13.41).name == "Berlin" and Region.of("de", 53.55, 10.0).name == "Hamburg" and Region.of("se", 59.33, 18.07).name == "Stockholm" and Region.of("se", 63.83, 20.26).name == "Sweden" and Region.of("no", 69.65, 18.96).name == "Norway", "capitals, and the North")
	var table: Dictionary = main.world.mats.table
	for f in DirAccess.get_files_at(Region.DIR): if f.get_extension() == "json":
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Region.DIR + f))
		for p: Dictionary in [d] + d.get("places", []):
			for k: Dictionary in p.get("kinds", {}).values(): for l: String in ["walls", "roofs", "trims", "flats", "spires"]: for m: String in k.get(l, {}): ok(table.has(m.trim_prefix("dome:")), "%s: %s" % [f, m])
			if p.get("streets", {}).has("cycle"): ok(table.has(p.streets.cycle), f + ": cycle lanes")
	var e: Array[Dictionary] = []
	var at := func(la: float, lo: float, tags := {}) -> int: e.append({ "type": "node", "id": e.size() + 1, "lat": la, "lon": lo, "tags": tags }); return e.size()
	var way := func(nodes: Array, tags: Dictionary) -> void: e.append({ "type": "way", "id": e.size() + 1, "nodes": nodes, "tags": tags })
	var made := {}
	for place: Array in [["us", 41.5, -81.7], ["de", 48.78, 9.18], ["fr", 47.32, 5.04], ["gb", 51.448, -0.993]]:
		e.clear()
		var la: float = place[1]
		var lo: float = place[2]
		var mid: int = at.call(la, lo, { "highway": "traffic_signals" })
		way.call([at.call(la, lo - 0.002), mid, at.call(la, lo + 0.002)], { "highway": "residential", "name": "West Elm Street" })
		way.call([at.call(la - 0.0015, lo), mid, at.call(la + 0.0015, lo)], { "highway": "residential", "name": "Ash Avenue" })
		for i in 8:
			var x := lo + (i - 3.5) * 0.0004
			var q := [at.call(la + 0.00015, x - 0.00006), at.call(la + 0.00015, x + 0.00006), at.call(la + 0.00024, x + 0.00006), at.call(la + 0.00024, x - 0.00006)]
			way.call(q + [q[0]], { "building": "house" })
		var ring := func(x: float, y: float, w: float, h: float) -> Array:
			var q := [[-w, -h], [w, -h], [w, h], [-w, h]].map(func(o: Array) -> int: return at.call(la + (y + o[1]) / 110574.0, lo + (x + o[0]) / (111320.0 * cos(deg_to_rad(la)))))
			return q + [q[0]]
		way.call(ring.call(65, -70, 55, 45), { "leisure": "stadium", "name": "Old Ground" })
		way.call(ring.call(65, -70, 34, 22), { "leisure": "pitch", "sport": "soccer" })
		way.call(ring.call(65, -37, 40, 9), { "building": "grandstand" }); way.call(ring.call(65, -112, 40, 16), { "building": "grandstand" })
		way.call(ring.call(-65, -70, 35, 30), { "building": "stadium", "name": "Ice Palace" })
		var spot := func(x: float, tags: Dictionary) -> int: return at.call(la + 60.0 / 110574.0, lo + x / (111320.0 * cos(deg_to_rad(la))), tags)
		spot.call(-60, { "tourism": "artwork", "artwork_type": "statue", "name": "Old Mayor" }); spot.call(20, { "amenity": "fountain" }); spot.call(60, { "man_made": "obelisk" }); spot.call(90, { "historic": "memorial", "memorial": "statue", "name": "Den Opfern" })
		way.call(ring.call(-20, 60, 7, 6), { "amenity": "fountain", "natural": "water" })
		var m := MapMaker.new()
		add_child(m)
		var path: String = await m._generate({ "lat": la, "lon": lo, "half": 130, "country": place[0], "title": "Crossing", "has_buildings": true }, JSON.stringify({ "elements": e }).to_utf8_buffer())
		ok(path != "", "built in " + place[0], m.error)
		m.queue_free()
		if path == "": return
		var p := MapPackage.new()
		p.open(path)
		var heads: Array = p.json("traffic.json").heads
		var things: Dictionary = p.json("objects.json")
		var near := func(l: Array, x: float) -> int: return range(0, l.size(), 7).filter(func(i: int) -> bool: return Vector2(l[i] - x, l[i + 1] - 60.0).length() < 9.0).size()
		var who: Array = things.get("statues", [])
		ok(near.call(who, -60.0) == 1 and near.call(who, 90.0) == 0, "a statue where the map has one, none of the dead")
		ok(near.call(things.get("jets", []), -20.0) > 0 and near.call(things.get("jets", []), 20.0) > 0, "fountains run")
		made[place[0]] = [p.json("objects.json").get("boards", []).filter(func(b: Dictionary) -> bool: return str(b.text).begins_with("street")).size(), heads.filter(func(h: Dictionary) -> bool: return h.get("arm", 0.0) != 0.0).size(), p.text("features.json").contains("pole:utility"), heads.size(), p.json("objects.json").get("doors", []).size()]
		var played: Array = p.json("objects.json").get("boards", []).map(func(b: Dictionary) -> String: return str(b.text).get_slice("|", 0))
		ok(played.count("arena") == 2 and played.count("score") == 2, "a stadium and a hall in " + place[0], played)
		p.close()
		if place[0] == "us":
			# From the grass to the last row of the upper tier, on foot.
			await main.world.load_map(path)
			while main.world._state.has(0): await get_tree().process_frame
			var b := Game.player
			var old := b.map
			b.map = main.world.map
			var top := 0.0
			for x in range(30, 100):
				b.stand(x, -89.0, main.world.map.height(x, -89.0, 0.0, 9.0), 0.0)
				var start := b.h
				while b.y > -130.0 and b._can_stand(b.x, b.y - 0.25): b.y -= 0.25; b.h = b.surface(b.x, b.y, b.h, PlayerBody.CLIMB); top = maxf(top, b.h - start)
			ok(top > 15.0, "the stairs lead up to the last row", top)
			b.map = old
			await main.world.load_map("res://maps/test-town.fmap")
		DirAccess.remove_absolute(path)
	ok(made.us[0] >= 4 and made.us[1] >= 3 and made.us[2], "names at the corner, signals beyond it, wires along it", made.us)
	ok(made.de[0] == 0 and made.de[1] == 0 and not made.de[2] and made.de[3] > 0, "nothing of that in Stuttgart", made.de)
	ok(made.fr[0] >= 2 and made.gb[0] >= 3 and made.fr[1] == 0, "names on the houses in France and England", [made.fr, made.gb])
	main.world.road_boards._country = "us"
	ok(main.world.road_boards._short("West Elm Street") == "W Elm St", "short names", main.world.road_boards._short("West Elm Street"))

func t_maker() -> void:
	var net := FakeNet.new()
	add_child(net)
	var base := "http://127.0.0.1:%d" % net.port
	ProjectSettings.set_setting("felony/map_server", "")
	MapMaker.nominatim = base + "/search"; MapMaker.overpass = [base + "/a", base + "/b"] as Array[String]; MapMaker.tile_host = base
	MapMaker.kept = "user://test-cache/"
	for d: String in ["", "tiles/"]: for f in DirAccess.get_files_at(MapMaker.kept + d): DirAccess.remove_absolute(MapMaker.kept + d + f)
	var menu: StartMenu = main.menu
	var m := menu.maker
	ok(MapMaker.parse_lat_lon(" 48.1, 11.5 ") == [48.1, 11.5] and MapMaker.parse_lat_lon("Main St 5").is_empty(), "coordinates")
	ok((await m.search("Nowhere")).is_empty() and m.error != "", "an unknown place", m.error)
	var at := await m.search("48.137,11.575")
	ok(at.get("lat") == 48.137 and at.title == "48.1370, 11.5750", "coordinates as a place", at)
	var place := await m.search("Testheim")
	ok(place.get("title") == "Testheim" and place.get("country") == "de", "place search", place)
	net.log.clear(); net.refuse = 1
	var path := await m.make_online(place, 200, true)
	ok(path != "", "map from the internet", m.error)
	var told := FileAccess.get_file_as_string(NetLog.FILE)
	ok("POST %s/a: 429" % base in told and "POST %s/b: 200" % base in told and "\n".join(NetLog.tail) in told.replace("\r", ""), "and the log says so", told.right(1500))
	ok(net.log.size() > 2 and net.log[0].begins_with("/a data=") and net.log[1].begins_with("/b"), "the next server when one refuses", net.log.slice(0, 3))
	if path:
		ok(await main.world.load_map(path), "it loads")
		var mf: Dictionary = main.world.package.manifest
		ok(mf.terrain and mf.title == "Testheim" and mf.half == 200.0 and mf.country == "de", "manifest", mf.title)
		main.start({ "seed": 5 }); menu.visible = false
		run(3.0)
		ok(Game.traffic != null and Game.traffic.vehicle_count() > 3, "traffic on it")
		DirAccess.remove_absolute(path)
	net.log.clear()
	path = await m.make_online(place, 200, false)
	ok(path != "" and net.log.is_empty(), "asked once, kept", net.log)
	if path: DirAccess.remove_absolute(path)
	# A map server of one's own is asked first, the public ones when it fails.
	Settings.values.map_server = base + "/"; MapMaker._well.clear()
	path = await m.make_online(place, 300, false)
	ok(path != "" and net.log.size() == 2 and net.log[0].begins_with("/v1/health") and net.log[1].begins_with(("/v1/map?lat=48.137000&lon=11.575000&half=300&q=%d" % MapMaker.QUERY)), "the game's own map server", net.log)
	if path: DirAccess.remove_absolute(path)
	net.log.clear(); net.refuse = 1
	path = await m.make_online(place, 500, false)
	ok(path != "" and net.log.size() == 2 and net.log[0].begins_with("/v1/map") and net.log[1].begins_with("/a data="), "it refuses: a public one", net.log)
	if path: DirAccess.remove_absolute(path)
	MapMaker.pictures = base + "/pic/%d/%d/%d.png"; MapMaker._well.clear(); net.log.clear(); net.refuse = 1
	ok(await m.picture(15, 17, 11) != null and net.log.size() == 2 and net.log[1].begins_with("/pic/15/17/11"), "it is down: nobody waits for it", net.log)
	net.log.clear()
	ok(await m.picture(15, 17, 11) != null and net.log.is_empty(), "a picture is fetched once", net.log)
	var spot := await m.name_at(48.2, 11.6)
	ok(spot.title == "Testdorf" and spot.country == "de" and spot.lat == 48.2, "what a point is called", spot)
	# The frame on the map: what is chosen is what lies in the middle.
	var k := menu.picker
	menu.visible = true; k.sizes = StartMenu._sizes(); k.half = 300; k.built = []
	k.open(); k._go(48.137, 11.575); k._fit_zoom(300.0)
	ok(absf(k.lat() - 48.137) < 1e-6 and absf(k.lon() - 11.575) < 1e-6, "there and back", [k.lat(), k.lon()])
	var px: float = 600.0 * k._scale_at(k.lat())
	ok(px > k.size.y * 0.4 and px < k.size.y, "the frame fits", [px, k.size])
	var before := k._on_screen(48.14, 11.58)
	k._zoom_by(1.0, before); ok(k._on_screen(48.14, 11.58).distance_to(before) < 1.0, "what is under the cursor stays there")
	k._size_by(1); ok(k.half == 500, "larger")
	k.close(); k.open({ "lat": 48.137, "lon": 11.575, "half": 300.0, "title": "Testheim" })
	ok(k._inside(), "a pin in the city"); k._go(48.2, 11.575); ok(not k._inside(), "and one outside"); k.close()
	menu.visible = false
	net.refuse = 0; Settings.values.map_server = ""; MapMaker._well.clear()
	# What that server asks for is what the generator would.
	var plan: Dictionary = ClassDB.instantiate("OsmGenerator").plan({ "lat": 48.0, "lon": 11.0, "half": 300.0, "country": null, "title": "" })
	var form := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../server/queries/%d.txt" % MapMaker.QUERY))
	var boxes := RegEx.create_from_string("\\(-?[0-9.]+,-?[0-9.]+,-?[0-9.]+,-?[0-9.]+\\)")
	ok(form != "" and boxes.sub(str(plan.query), "()", true).strip_edges() == form.replace("{bbox}", "").replace("{wide}", "").strip_edges(), "server/queries asks what the generator needs: a changed question needs a new number")
	var there := MapMaker.cities()
	ok(there.size() >= 10, "cities that came with the game", there.size())
	path = await m.make_city(there.filter(func(c: Dictionary) -> bool: return c.id == "karlsruhe")[0])
	ok(path != "", "one of them is built without a network", m.error)
	if path: DirAccess.remove_absolute(path)
	path = await m.make_file("res://tests/overpass-test-town.json")
	ok(path != "" and MapPackage.find(path.get_file().get_basename()) == path, "map from a file", m.error)
	if path: DirAccess.remove_absolute(path)
	ok(await m.make_file("res://lang/de.json") == "" and m.error != "", "a file that is no map", m.error)
	m.cancel.call_deferred()
	ok(await m.make_file("res://tests/overpass-test-town.json") == "" and m.error == "Cancelled." and not m.busy, "cancel", m.error)
	net.queue_free()
## Only on request (only=live): the real services. Be sparing, they are free.
func t_live() -> void:
	var m: MapMaker = main.menu.maker
	m.progress.connect(func(t: String) -> void: print("      ", t))
	var place := await m.search("Marktplatz, Tübingen")
	ok(place.get("country") == "de" and absf(place.get("lat", 0.0) - 48.52) < 0.02, "Nominatim", [place, m.error])
	if place.is_empty(): place = { "lat": 48.5203, "lon": 9.0536, "title": "Tübingen", "country": "de" }
	var path := await m.make_online(place, 200, true)
	ok(path != "", "Overpass", m.error)
	if path == "": return
	ok(await main.world.load_map(path), "it loads")
	ok(main.world.package.manifest.terrain, "elevation tiles")
	main.start({ "seed": 5 }); main.menu.visible = false
	run(5.0)
	ok(Game.traffic != null and Game.traffic.vehicle_count() > 3, "traffic")
	print("      ", path)

## Doors, step by step: getting in, throwing somebody out, trains, and the cut in between.
func t_boarding() -> void:
	await fresh()
	var p := Game.player
	var b := Game.boarding
	var k := Game.classic
	Medics.chance = 0.0
	var l := Game.jobs.near_lane(p.x, p.y, 60.0)
	Game.traffic = null
	for i in Game.parked.size(): if Game.parked.at(i).distance_to_point(l.x, l.y) < 14.0: Game.parked.at(i).place(9e4, 9e4, 0, 0, 0)
	b.live = true
	var put := func(type: String, driven: bool, side: float) -> CarBody:
		var c := Game.new_car(type, l.x, l.y, l.h, l.yaw, 0xb3202a, -90)
		c.rider = 1 if driven else 0
		Game.parked.add(c)
		var q := Vector2(c.x, c.y) + Vector2(-0.6, side * (c.W / 2.0 + 1.2)).rotated(c.yaw)
		p.stand(q.x, q.y, c.h, c.yaw)
		return c
	var away := func(c: CarBody) -> void: Game.parked.erase(c); p.stand(l.x, l.y, l.h, 0.0); run(0.6)
	for type: String in ["car", "van", "bus", "truck", "motorcycle", "bicycle", "scooter", "tank"]:
		var c: CarBody = put.call(type, false, 1.0)
		main.use()
		ok(b.active and p.car == null, "%s: a way in" % type)
		var wide := 0.0
		for i in 240:
			main.advance(1.0 / 60.0, Intent.new()); wide = maxf(wide, absf(c.door))
			if p.car: break
		ok(p.car == c and not b.active and (wide > 0.9) == (type in ["car", "van", "bus", "truck"]), "%s: in" % type, wide)
		p.vx = 0.0; p.vy = 0.0
		main.use(); run(2.0)
		ok(p.mode == PlayerBody.FOOT and not b.active and c.door == 0.0 and c.distance_to_point(p.x, p.y) < 2.0 and p.ped.act == 0, "%s: out" % type, [c.door, p.ped.act])
		away.call(c)
	# Somebody sits in there. The gun is only for show, and they come out alive.
	for gun: bool in [false, true]:
		var c: CarBody = put.call("car", true, 1.0)
		if gun: Game.weapons.give("pistol", 30)
		Game.weapons.current = "pistol" if gun else "fist"
		k.others.clear(); Game.witness.people.clear()
		main.use()
		var hands := false; var aimed := false
		for i in 400:
			main.advance(1.0 / 60.0, Intent.new())
			if b.people(): hands = hands or b.people()[0].aim == 6
			aimed = aimed or (b.active and p.ped.aim in [1, 2])
			if p.car: break
		ok(p.car == c and c.rider == 0 and hands == gun and aimed == gun, "a driver is pulled out %s" % ("at gunpoint" if gun else "by hand"), [hands, aimed])
		ok(Game.witness.people.size() == 1 and k.others.size() == 1, "and runs", Game.witness.people.size())
		run(3.0)
		p.vx = 0.0; p.vy = 0.0
		main.use(); run(1.5); away.call(c)
	# Knocked over in the middle of it: the driver gets away, the player is on the ground.
	var c: CarBody = put.call("car", true, 1.0)
	main.use(); run(0.7)
	Game.tumble.start(Vector2(3, 0), Vector3(0, 0, 1.0), 0.9, 1.0); run(0.1)
	ok(not b.active and b.people().is_empty() and c.rider == 0 and p.car == null, "interrupted")
	b.live = false
	# The cut: dark first, then the other side. Nobody goes through a door lying down.
	run(4.0); run(30.0, null, func() -> bool: return not Game.tumble.active and not k.frozen())
	var s := Game.shutter
	var gone := [0]
	s.live = true
	s.through(func() -> void: gone[0] += 1)
	s.through(func() -> void: gone[0] += 10)
	ok(s.busy() and gone[0] == 0, "it closes first")
	for i in 30: s._process(0.02)
	ok(gone[0] == 1 and not s.busy(), "then one is through, once", gone[0])
	for i in 60: s._process(0.02)
	ok(not s._rect.visible, "and it is open again")
	s.live = false

## What a crash leaves on a car, and what the garage takes away again.
func t_damage() -> void:
	await fresh()
	var p := Game.player
	var d := Game.damage
	Medics.chance = 0.0
	var l := Game.jobs.near_lane(p.x, p.y, 60.0)
	Game.traffic = null
	for i in Game.parked.size(): if Game.parked.at(i).distance_to_point(l.x, l.y) < 40.0: Game.parked.at(i).place(9e4, 9e4, 0, 0, 0)
	var u := Vector2.from_angle(l.yaw)
	var a := Game.new_car("car", l.x, l.y, l.h, l.yaw, 0xb3202a, -90)
	var b := Game.new_car("car", l.x + u.x * 8.0, l.y + u.y * 8.0, l.h, l.yaw, 0x2040a0, -93)
	Game.parked.add(a); Game.parked.add(b)
	p.enter(a); p.vx = u.x * 22.0; p.vy = u.y * 22.0
	run(1.0)
	ok(a.dents & 15 and not a.dents & 0xf00 and a.glass & 3, "into the back of somebody: the front is bent, the windscreen cracked", [a.dents, a.glass])
	ok(b.dents & 0xf00 and not b.dents & 15, "the other one got it in the back", b.dents)
	ok(a.hp > 0.0 and not a.wreck, "it still drives", a.hp)
	var c := Game.new_car("car", 0.0, 0.0, l.h, 0.0, 0, -95)
	d.hit(c, Vector2(0.2, 0.9), 4.0); ok(Damage.sound(c), "a tap leaves nothing")
	d.hit(c, Vector2(0.2, 0.9), 12.0)
	ok(c.dents == (2 << 14 | 2 << 12) and c.glass == 8, "the left side", [c.dents, c.glass])
	d.hit(c, Vector2(0.2, 0.9), 12.0); ok(c.dents == (2 << 14 | 2 << 12), "one crash counts once", c.dents)
	c.place(l.x, l.y, l.h, l.yaw)
	d._tear(c, Damage.LEFT, 1.0); d._tear(c, Damage.BONNET, 0.7 + 0.3); while Damage.state(c, Damage.BONNET) < 2: d._tear(c, Damage.BONNET, 1.0)
	var n := d.pieces.size()
	ok(n > 0, "what comes off lies about", n)
	for i in 200: d.update(1.0 / 30.0)
	ok(d.pieces.all(func(q: Damage.Piece) -> bool: return q.still and absf(q.body.h - l.h) < 1.0), "and lies still")
	var o := SaveGame.unpack(JSON.parse_string(JSON.stringify(SaveGame._pack(c))), -97)
	ok(o.dents == c.dents and o.torn == c.torn and o.glass == c.glass, "kept in the saved game")
	Damage.mend(c); ok(Damage.sound(c) and Damage.worst(c) == 0.0, "as new")
	var t := Game.new_car("tank", 0.0, 0.0, 0.0, 0.0, 0, -96)
	d.hit(t, Vector2(4.0, 0.0), 20.0); ok(Damage.sound(t), "not a tank")

func t_impact() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var i := Game.impact
	i.clear(); k.on = true; k.health = 100.0
	i.landed(Vector3(p.x + 1.0, p.y, p.h + 1.0), false, 0.05)
	ok(i.pace() < 0.1, "a hit holds the clock")
	i.landed(Vector3(p.x + 1.0, p.y, p.h + 1.0), true, 0.05)
	ok(i._marks.size() == 1 and i._marks[0].down, "one mark for one opponent")
	i._process(0.2)
	ok(i.pace() == 1.0, "and lets it go")
	k.hurt_player(10.0, Vector2(p.x + 5.0, p.y)); k.hurt_player(0.2, Vector2(p.x, p.y + 9.0))
	ok(i._arcs.size() == 1, "an arc for a blow, none for a scratch")
	i.clear(); i.last()
	ok(i.pace() < 0.5, "slow motion for the last one")
	k.health = 6.0
	for n in 60: i._process(0.05)
	ok(i.low > 0.7 and i.pace() == 1.0, "low health shows", [i.low])
	k.health = 100.0
	for n in 60: i._process(0.05)
	ok(i.low == 0.0, "and passes")
	Settings.values.impact = false; i.landed(Vector3(p.x, p.y, p.h), true, 0.05); ok(i.pace() == 1.0, "switched off"); Settings.values.impact = true; i.clear()

func t_interface() -> void:
	await fresh()
	# Letters that are pictures.
	var a := Signs.pad(JOY_BUTTON_A)
	ok(a.length() == 1 and Signs.pad(JOY_BUTTON_A) == a and Signs.plain(a) == "0" and Signs.key("use") != a, "one letter each", Signs.plain(a))
	var drawn := func() -> bool: return Grit.text().get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 12.0 and Grit.text().has_char(a.unicode_at(0))
	ok(drawn.call(), "with a width, also after the shop signs were painted")
	for scale: float in [3.0, 1.0]:
		Signs.fit(scale)
		ok(drawn.call() and Signs.font().get_size_cache_list(0).size() == 1, "and at another size of the window", [scale, Signs._px])
	ok(Signs.kin("PS5 Controller") == "sony" and Signs.kin("Nintendo Switch Pro Controller") == "nintendo" and Signs.kin("Xbox Series") == "xbox", "three kinds of controller")
	# The wheel: short takes the next, long opens it.
	var w: Wheel = main.hud.wheel
	Game.classic.set_enabled(true); Game.weapons.give("smg", 50); Game.weapons.give("shotgun", 8); Game.weapons.current = "pistol"
	w.press(1, true); w.tick(0.1, true); w.tick(0.05, false)
	ok(Game.weapons.current == "smg" and not w.open, "a short press", Game.weapons.current)
	w.press(1, true); w.tick(0.3, true)
	ok(w.open and w.pace() < 0.2, "a long one opens it")
	w.pull(Vector2.from_angle(w._slots.find("rocket") * TAU / w._slots.size() - PI / 2.0) * 60.0); ok(w.at == "smg", "what one does not have cannot be taken", w.at)
	w.tick(0.1, true, Vector2.from_angle(w._slots.find("shotgun") * TAU / w._slots.size() - PI / 2.0)); w.tick(0.1, false)
	ok(Game.weapons.current == "shotgun" and not w.open and w.pace() == 1.0, "pointing and letting go", Game.weapons.current)
	# The sum after a job.
	var j := Game.jobs
	j.state = "active"; j.job = { "kind": "parcel", "i": 0, "steps": [{}], "title": "x", "who": "phone", "reward": 200 }
	var t := Game.tally
	t.update(1.0); Game.classic.stats.shots += 10
	for i in 7: t._last = -1; t.hit()
	var before := Game.money
	ok(t.close(j.job, 200) == 70 and Game.money == before + 70 and t.visible == false and t._left > 0.0, "quick, steady and unhurt", [t.hits, t.secs, t.par, Game.money - before])
	t.update(1.0); t.wound(20.0); t.secs = 999.0; ok(t.close(j.job, 200) == 0, "or none of it")
	j.job = {}; j.state = "idle"
func t_alarms() -> void:
	await fresh()
	var l: Array[CarBody] = []
	var all := 0
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if c.type in ["car", "van"] and c.curb: all += 1; if Alarms.armed(c): l.append(c)
	ok(l.size() > all * 0.35 and l.size() < all * 0.65, "about every second parked car has an alarm", [l.size(), all])
	var c := l[0]
	var o := Game.new_car("car", c.x, c.y, c.h, c.yaw, 0xffffff, 77)
	var u := Vector2.from_angle(c.yaw)
	var hit := func(v: float) -> void: Game.crash.strike(o, Vector3(u.x * v, u.y * v, 0.0), c, PackedFloat64Array([0.0, 0.0, -u.x, -u.y, c.x, c.y]))
	hit.call(0.5); ok(not Game.alarms.rings(c), "a touch wakes nobody")
	hit.call(4.0); ok(Game.alarms.rings(c), "a car runs into it")
	var lit := 0
	for i in 95: run(0.1); lit += int(c.hazard)
	ok(Game.alarms.rings(c) and lit > 30 and lit < 65, "beeps and flashes", lit)
	run(0.8); ok(not Game.alarms.rings(c) and not c.hazard, "for ten seconds")
	# Broken into; the second time the player has the key.
	c = l[1]; Game.alarms.break_in(c); run(0.2); ok(not Game.alarms.rings(c), "nobody got in: silence")
	var p := Game.player
	Game.alarms.break_in(c); p.enter(c); c.used = true; Game.parked.erase(c); run(5.0); ok(Game.alarms.rings(c), "broken in, and it goes on while driving")
	run(5.5); Game.alarms.break_in(c); ok(not Game.alarms.rings(c), "once"); p.exit(true)
func t_horns() -> void:
	await fresh()
	var h := Game.habits
	var tr_: Object = Game.traffic
	# In front of the horn they hurry, beside it they look.
	var hooted := 0
	var ran := 0
	var looked := 0
	for o: PedBody in tr_.peds_near(Game.player.x, Game.player.y, 400.0):
		if o.ride or o.state != 0 or o.is_stopped(): continue
		var at := Vector2(o.x + o.ox, o.y + o.oy)
		if hooted <= looked and hooted < 3:
			hooted += 1
			h.honked(at - Vector2(9, 0), o.h, 0.0, 1.8)
			if not o.stop_for(1.0, 0, 0.0): ran += 1
		else:
			h.honked(at - Vector2(0, 9), o.h, 0.0, 1.8)
			if o.is_stopped(): looked += 1
	ok(ran > 0 and ran == hooted and looked > 0, "out of the way, or a look", [hooted, ran, looked])
	# A siren behind someone: they stand aside, let it pass and drive on.
	var gave := 0
	var on := 0
	var tried := 0
	for c: CarBody in tr_.vehicles_near(Game.player.x, Game.player.y, 400.0):
		if c.type != "car" or c.v < 5.0 or not c.is_simulated() or tried >= 12: continue
		tried += 1
		var u := Vector2.from_angle(c.yaw)
		var s := Game.new_car("car", c.x - u.x * 24.0, c.y - u.y * 24.0, c.h, c.yaw, 0xffffff, -9200)
		s.siren = true; s.v = 9.0
		var least: float = c.v
		for i in 45:
			tr_.set_external(null, Game.parked, [s] as Array[CarBody]); tr_.step(0.1)
			if not c.is_simulated(): break
			least = minf(least, c.v)
			# It follows them wherever they go.
			u = Vector2.from_angle(c.yaw); s.place(c.x - u.x * 14.0, c.y - u.y * 14.0, c.h, c.yaw); s.v = 9.0
		if not c.is_simulated(): continue
		if least < 0.5: gave += 1
		for i in 60: tr_.set_external(null, Game.parked, [] as Array[CarBody]); tr_.step(0.1)
		if least < 0.5 and c.is_simulated() and c.v > 1.0: on += 1
	ok(gave >= 2 and on >= 1, "traffic gives way to a siren and drives on", [tried, gave, on])
func t_drinks() -> void:
	await fresh()
	var p := Game.player
	var b := Game.tipsy
	Settings.values.interiors = false
	Game.money = 100
	var o: Array[Array] = Game.places.drinks({ "kind": "bar", "word": "PUB" })
	ok(o.size() == 2 and Game.places.drinks({ "kind": "food", "word": "BAKERY" }).is_empty() and Game.places.drinks({ "kind": "food", "word": "FOOD" }).size() == 1 and Game.places.drinks({ "kind": "firm", "word": "GYM" }).is_empty(), "a pub has drinks, a bakery has not")
	o[0][1].call()
	ok(b.glasses == 1 and Game.money == 95 and b.left == Tipsy.LASTS, "a beer", [Game.money, b.left])
	b.drink(2); b.drink(2); o[1][1].call()
	ok(b.glasses == Tipsy.MOST and Game.money == 95, "at some point there is nothing more", [b.glasses, Game.money])
	for i in 40: b.update(0.1)
	var k := Intent.new()
	k.move = Vector2(1, 0)
	ok(b.amount > 0.9 and b.sway(k).move.is_equal_approx(k.move) == false and k.move == Vector2(1, 0), "not where one wanted to go", b.amount)
	Game.tumble.active = true          # no falling over in here
	for i in 1170: b.update(0.1)
	Game.tumble.active = false
	ok(b.amount == 0.0 and b.glasses == 0 and b.sway(k) == k, "sober after two minutes", [b.left, b.amount])
	Settings.values.interiors = true
	p.v = 0.0
func t_habits() -> void:
	await fresh()
	var p := Game.player
	var h := Game.habits
	var far := Game.traffic.peds_near(p.x, p.y, 400.0)
	var q: PedBody = null
	for o: PedBody in far: if o.state == 0 and o.ride == 0: q = o; break
	ok(q != null, "someone walks there")
	if q == null: return
	var at := Vector2(q.x, q.y)
	ok(q.stop_for(1.0, Habits.TALKS, 1.0) and q.is_stopped(), "stops for a chat")
	for i in 8: Game.traffic.step(0.1)
	ok(Vector2(q.x, q.y).distance_to(at) < 0.01 and absf(angle_difference(q.yaw, 1.0)) < 0.05 and q.aim == Habits.TALKS, "stands and looks there", [q.x - at.x, q.yaw, q.aim])
	for i in 20: Game.traffic.step(0.1)
	ok(not q.is_stopped() and q.aim == 0 and Vector2(q.x, q.y).distance_to(at) > 0.3, "and walks on")
	q.stop_for(9.0, Habits.TALKS, 1.0); Game.traffic.scare(q.x, q.y, 5.0, 8.0)
	ok(not q.is_stopped() and not q.stop_for(9.0, 5, 0.0), "fright comes first")
	# A car at speed: they jump, or are among those who freeze.
	var jumped := 0
	for o: PedBody in far:
		if o.ride or not o.state in [0, 4] or not o.is_simulated(): continue
		var c := Game.new_car("car", o.x - 9.0, o.y, o.h, 0.0, 0xffffff, -9100)
		for i in 60: Game.traffic.dodge(0.02, c, 14.0, 0.0)
		jumped += Game.traffic.missed().size()
		if jumped > 2: break
	ok(jumped > 0, "some jump out of the way", [jumped])
	var kinds := {}
	for o: PedBody in far: kinds[o.errand()] = true
	ok(kinds.size() > 2, "people are busy with different things", [kinds.keys()])
	h._heard("crash_3", p.x, p.y, 0.0); h._heard("crash_3", p.x + 1.0, p.y, 0.0)
	ok(h.scenes.size() == 1, "one accident, one crowd")

# ---------- difficulty and statistics ----------
func t_record() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var o := k.record
	k.health = 100.0; k.armour = 0.0
	Settings.put("hard_damage", 50); k.hurt_player(20.0)
	ok(absf(k.health - 90.0) < 0.1, "half the damage", [k.health])
	Settings.put("hard_damage", 200); k.hurt_player(20.0)
	ok(absf(k.health - 50.0) < 0.1, "twice the damage", [k.health])
	Settings.put("hard_damage", 100); k.health = 100.0
	Settings.put("hard_time", 150); ok(Game.secs(60.0) == 90.0, "more time")
	Settings.put("hard_time", 100)
	k.heat = 0.0; Settings.put("hard_police", 50); k.crime("arson", p.x, p.y); var soft := k.heat
	k.heat = 0.0; Settings.put("hard_police", 100); k.crime("arson", p.x + 200.0, p.y)
	ok(soft > 0.0 and k.heat > soft * 1.8, "stars come slower", [soft, k.heat])
	k.heat = 0.0
	o.clear(); Game.money = 0; o.of.earned = 0; o.of.spent = 0
	Game.money += 70; Game.money -= 30
	ok(o.of.earned == 70 and o.of.spent == 30, "money in and out", [o.of.earned, o.of.spent])
	k.crime("arson", p.x, p.y); k.crime("arson", p.x + 2.0, p.y); k.crime("arson", p.x + 90.0, p.y)
	ok(o.crimes() == 2 and o.places.size() == 2, "one fire is one crime", [o.places])
	p.vx = 3.0; p.vy = 0.0
	for i in 10: o.update(0.1)
	var kept := o.capture(); o.clear(); o.restore(bytes_to_var(var_to_bytes(kept)))
	ok(o.crimes() == 2 and o.places.size() == 2 and o.of.earned == 70, "and it is kept", [o.of])
	k.heat = 0.0; p.vx = 0.0
	# A taxi by scanner, to the marker.
	Game.money = 1000
	Game.route.set_marker(Vector2(p.x + 220.0, p.y + 60.0)); Game.town.call_taxi()
	ok(Game.story.asking.get("options", []).size() > 1, "it asks where to", [Game.story.asking])
	Game.story.asking = {}

# ---------- skills and upgrades ----------
func t_skills() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic.skills
	ok(k.edge("drive", "grip") == 1.0 and k.edge("shoot", "spread") == 1.0, "nothing at the start")
	k.more("drive", 99.0); ok(k.level("drive") == 0, "not yet")
	k.more("drive", 250.0); ok(k.level("drive") == 2 and absf(k.part("drive") - 49.0 / 400.0) < 0.01, "two levels", [k.level("drive"), k.part("drive")])
	k.more("drive", 1e6); ok(k.level("drive") == 5 and k.part("drive") == 1.0, "and the last")
	var kept := k.capture(); k.restore({}); ok(k.level("drive") == 0, "forgotten"); k.restore(kept); ok(k.level("drive") == 5, "kept")
	k.restore({})
	# The same car, before and after the garage: how fast after eight seconds, and what a hit does.
	var c := Game.new_car("car", p.x, p.y, p.h, 0.0, 0x303030, -9300)
	var plain := Classic.hp_of(c)
	Game.classic.damage(c, 50.0); var bare := plain - c.hp
	for part: String in Tuning.PARTS: for i in 4: Tuning.fit(c, part)
	ok(Tuning.stage(c, "engine") == 3 and Tuning.solid(c), "three stages, no more", [Tuning.of(c)])
	c.hp = plain; Game.classic.damage(c, 50.0)
	ok(plain - c.hp < bare * 0.6, "armour", [bare, plain - c.hp])
	var o := bytes_to_var(var_to_bytes(SaveGame._pack(c))) as Dictionary
	ok(Tuning.of(SaveGame.unpack(o, -9301)) == Tuning.of(c), "the parts are saved with it")
	ok(Tuning.pull(c) > 1.3 and Tuning.of(Game.new_car("car", 0, 0, 0, 0, 0, -9302)).is_empty(), "others have none")
	var said: Array = []
	Game.places._tune({ "id": "x" }, Game.new_car("car", p.x, p.y, p.h, 0.0, 0x303030, -9303)); said = Game.story.asking.options
	ok(said.size() == 4, "the garage offers them", [said]); Game.story.asking = {}

# ---------- rivals, parts of guns, the city's challenge ----------
func t_rivals() -> void:
	await fresh()
	var p := Game.player
	var k := Game.classic
	var r := Game.rivals
	k.on = true; Game.jobs.state = "idle"; Game.jobs._cool = 1e9
	var q: Dictionary = Game.jobs._walks.filter(func(o: Dictionary) -> bool: return o.h < 1.0)[0]
	p.stand(q.x, q.y, q.h, 0.0)
	var one := func() -> Classic.Unit: return k.add_gang("ring", p.x + 8.0, p.y, p.h, 0xff0000)
	for i in Rivals.AFTER:
		ok(r.of.ring.state == "", "nobody yet", i)
		var u: Classic.Unit = one.call()
		k.shot(u, p.x, p.y, 1.0)
	ok(r.of.ring.state == "grudge" and r.about("apex") != "" and r.of.garage.state == "", "one of them ran", [r.of.ring])
	k.heat = 0.0; k.others.clear(); r.of.ring.due = 0.0
	ok(r.come("ring") and r.fight.helpers.size() == 1 and r.fight.officer.id == 30466, "and is back")
	var had := Game.money
	Game.money = 1000; r.won()
	ok(not r.on() and Game.money == 900 and r.of.ring.took == 100, "they win, and take something", [Game.money, r.of.ring])
	k.others.clear(); r.come("ring")
	k.shot(r.fight.unit, p.x, p.y, 1.0); k.shot(r.fight.unit, p.x, p.y, 1.0); r.update(0.05)
	ok(r.fight.ran != null and r.fight.unit not in k.others, "hurt, they run")
	r.fight.t = 30.0; r.update(0.05)
	ok(not r.on() and r.of.ring.round == 1, "and get away", [r.of.ring])
	for i in 2:
		k.others.clear(); r.come("ring")
		ok(r.fight.officer.id == 30467 and r.fight.helpers.size() >= 2, "with a bandage")
		r.fight.unit.hp = 1; r.update(0.05)
		k.shot(r.fight.ran, p.x, p.y, 1.0)
		ok(not r.on() and r.of.ring.downs == i + 1, "caught", [r.of.ring])
	ok(r.of.ring.state == "even" and r.of.ring.took == 0, "settled")
	var kept := r.capture(); var other := Rivals.new(); other.restore(JSON.parse_string(JSON.stringify(kept)))
	ok(other.of.ring.state == "even" and other.of.ring.downs == 2, "kept")
	k.others.clear(); k.heat = 0.0; Game.money = had
	# A silencer: nobody sees it, nobody hears it.
	var w := Game.weapons
	w.give("smg", 90); w.select("smg")
	ok(w.fits("smg").size() == 3 and w.fits("fist").is_empty(), "what fits")
	k.record.of.crimes.clear(); k.fired = 99.0
	w.fit("silencer"); w.fire()
	ok(k.fired == 99.0 and k.heat == 0.0 and not k.record.of.crimes.has("shot"), "quiet", [k.fired, k.heat])
	w.parts = {}; w.fire()
	ok(k.fired == 0.0 and k.record.of.crimes.has("shot"), "loud")
	w.fit("magazine"); var n: int = w.ammo.smg; w.give("smg", 90); ok(w.ammo.smg == n + 135, "more in a box")
	w.fit("sight"); ok(w.reach("smg") == 35.0 and w.fits("smg") == ["silencer"], "further")
	w.select("pistol")
	# The round through this city.
	var g := Game.tour
	ok(g.plan(), "there is one", [Game.sights.list.size()])
	var same := Tour.new(); same.plan()
	ok(same._pts.map(func(o: Dictionary) -> String: return o.name) == g._pts.map(func(o: Dictionary) -> String: return o.name), "always the same")
	Tour._best = { "x": {} }
	ok(g.start() and Game.jobs.job.kind == "tour", "started")
	var c := Game.new_car("car", p.x, p.y, p.h, 0.0, 0xffffff, -99)
	for i in g._pts.size():
		var o: Dictionary = g._pts[i]
		if Tour.way() == "car": c.place(o.x, o.y, o.h, 0.0); p.enter(c)
		else: p.stand(o.x, o.y, o.h, 0.0)
		g._at = Vector2.INF; g.update(1.0)
	ok(not g.on and Tour.best().get("m", -1) == 0 and Game.jobs.state == "idle", "gold", [Tour.best(), Tour.way()])
	DirAccess.remove_absolute(Tour.FILE); Tour._best = {}
