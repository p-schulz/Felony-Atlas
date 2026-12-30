extends Node
## Two games on this computer in one session, over FakeSteam. Started twice, by tests.gd or by hand:
## godot --headless --path . res://tests/two.tscn -- host    and the same with guest

var main: Node
var steam: FakeSteam
var bad := 0
var t := 0.0
var heard: Array[String] = []
var host := "host" in OS.get_cmdline_user_args()

func ok(cond: bool, what: String, detail: Variant = "") -> void:
	if not cond: bad += 1
	print("  %s  %s: %s  %s" % ["ok  " if cond else "FAIL", "host" if host else "guest", what, "" if cond else detail])
func until(what: String, f: Callable, secs := 20.0) -> void:
	var end := t + secs
	while t < end and not f.call(): await get_tree().process_frame
	ok(f.call(), what)
func pause(secs: float) -> void: await get_tree().create_timer(secs).timeout
func _process(dt: float) -> void:
	t += dt
	if host and Game.session: for g: Session.Guest in Game.session.guests.values(): g.spoke.clear()      # these two talk a lot
	if t > 85.0: ok(false, "in time"); get_tree().quit(1)
func other() -> Others.Peer:
	var l := Game.session.others.shown() if Game.session else []
	return l[0] if l else null
func hears(what: String) -> bool: return heard.any(func(s: String) -> bool: return s.contains(what))
func listen() -> void: Game.session.said.connect(func(_s: int, text: String, _to: int) -> void: heard.append(text))

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-two-%d/" % OS.get_process_id()
	Engine.max_fps = 60
	Settings.values.merge({ "setup": true, "intro": "none", "event": "none", "time": "day", "weather": "clear", "classic": true, "size": 80 if host else 100, "music": false, "real_time": false }, true)
	Lang.apply("en")
	steam = FakeSteam.new(1 if host else 2)
	steam.late = 0.06; steam.lossy = 0.05
	Wire.use(steam)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if host: await _host()
	else: await _guest()
	print("%s: %d failed, %.1f KB sent" % ["host" if host else "guest", bad, steam.sent / 1024.0])
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(bad)

func _host() -> void:
	await main.play("res://maps/test-town.fmap", { "seed": 5, "film": true })
	Game.world.set_hour(15.0); Game.world.weather.set_preset("rain")
	Game.world.day = 40
	main.open_session(); listen()
	await until("a guest comes", func() -> bool: return other() != null, 40.0)
	if other() == null: return
	Game.session.say("Hello there")
	await until("hears the guest", func() -> bool: return hears("Hello **** host"))
	await until("sees the guest drive", func() -> bool: return other() != null and other().car != null)
	var c := other().car
	ok(c != null and c in Game.boxes_near(c.x, c.y, 5.0, null), "their car is in the way")
	ok(c != null and Game.session._cars.size() > 0 and Game.session.changes.values().any(func(b: PackedByteArray) -> bool: return b[0] == Packets.TOOK), "the car is no longer parked")
	if c:
		# Into it.
		Game.crash.kick(c, Vector2(6, 0), 0.0)
	await until("sees the guest on foot", func() -> bool: return other() != null and other().car == null)
	await pause(1.0)
	ok(Game.parked.near(other().x, other().y, 8.0).any(func(o: CarBody) -> bool: return o.used), "the car stands where the guest left it")
	await _host_more()
	await until("the guest is gone", func() -> bool: return Game.session.others.peers.is_empty())
	ok(hears("has left"), "and that is said")
	main.end_session()
	ok(Game.running and Game.session == null, "the city goes on alone")
func _guest() -> void:
	await until("there is a session", steam.look, 40.0)
	main.join_session(77); listen()
	await until("in the city", func() -> bool: return Game.running and other() != null, 40.0)
	if not Game.running: return
	var p := Game.player
	ok(Game.size == 0.8 and Game.save.seed_ == 5 and Game.save.head.is_empty(), "size and seed of the host, nothing kept", [Game.size, Game.save.seed_])
	ok(Vector2(p.x - other().x, p.y - other().y).length() < 12.0, "near the host", Vector2(p.x - other().x, p.y - other().y))
	await until("clock and weather", func() -> bool: return absf(Game.world.hour - 15.0) < 0.5 and Game.world.day == 40 and Game.world.weather.state == "rain")
	await until("sees the host's traffic", func() -> bool: return Game.traffic.is_mirror() and Game.traffic.vehicle_count() > 5 and Game.traffic.ped_count() > 5)
	await until("hears the host", func() -> bool: return hears("Hello there"))
	Game.session.say("Hello damn host")
	await pause(0.5)
	var c: CarBody = Game.parked.near(p.x, p.y, 60.0)[0]
	p.enter(c); Game.parked.erase(c)
	var v := Vector2(p.vx, p.vy)
	var jolt := func() -> bool: return Vector2(p.vx, p.vy).distance_to(v) > 0.5
	await until("feels the host's push", jolt)
	p.vx = 0.0; p.vy = 0.0
	Game.parked.add(c); p.exit(true)
	await pause(3.0)
	ok(p.car == null, "on foot")
	await _guest_more()
	main.to_title()
	ok(Game.session == null and not Game.running, "back at the title")

# ---------- one city, a squad, a job ----------
func word(what: String) -> String:
	for l in heard: if l.begins_with(what): return l.substr(what.length())
	return ""
func comes(what: String) -> bool:
	var end := t + 20.0
	while t < end and not heard.any(func(l: String) -> bool: return l.begins_with(what)): await get_tree().process_frame
	if t >= end: ok(false, "waits for " + what)
	return t < end
func beside(q: Others.Peer) -> void: Game.player.stand(q.x + 1.2, q.y, q.h, 0.0)
func _host_more() -> void:
	var s := Game.session
	var p := Game.player
	var k := Game.classic
	k.set_enabled(true)
	if not await comes("took "): return
	ok(Game.traffic.vehicle_by_id(int(word("took "))) == null, "what the guest took is no longer driven")
	await until("someone the guest ran over falls here", func() -> bool: return k.downed.any(func(d: Dictionary) -> bool: return d.ped.id == int(word("fell "))))
	await until("sees the guest's police", func() -> bool: return not s.shared.cars.is_empty() and s.shared.cars[0].police)
	Game.map.knock_near(p.x, p.y, 40.0, 8.0)
	await pause(0.5)
	s.say("broke %d" % Game.save.poles.size())
	s.say("/invite player 2")
	await until("a squad", func() -> bool: return s.squad.mates().size() == 1 and s.squad.leader())
	await comes("down now")
	beside(other())
	await comes("up again")
	k.heat = 2.4; k.known = Vector2(p.x, p.y)
	await comes("wanted too")
	k.police.clear(); k.heat = 0.0
	var c := main.spawn_car_near() as CarBody
	Game.parked.erase(c); p.enter(c)
	s.say("get in")
	await until("the guest rides along", func() -> bool: return other() == null and s.others.peer(1).aboard == 0)
	p.vx = 5.0 * cos(p.yaw); p.vy = 5.0 * sin(p.yaw)
	await pause(1.0)
	p.vx = 0.0; p.vy = 0.0
	s.say("get out")
	await until("and gets out", func() -> bool: return other() != null)
	p.exit(true); Game.parked.add(c)
	s.together.offer("corners")
	await until("a job for both", s.together.on)
	if not s.together.on(): return
	var had := Game.money
	var spots: Array = s.together.view.spots
	ok(spots.size() == 2, "a switch for each")
	p.stand(spots[0].x, spots[0].y, spots[0].h, 0.0); s.together.use()
	await until("both switches", func() -> bool: return s.together._i == 1)
	if s.together._i != 1: return
	var at: Dictionary = s.together.view.spots[0]
	p.stand(at.x, at.y, at.h, 0.0)
	await until("the share", func() -> bool: return Game.money >= had + 900)
	await until("the host's world keeps what the guest has", func() -> bool: return not Game.save.guests.is_empty() and Game.save.guests.values()[0].get("money", 0) >= 900)
	s.say("done")
func _guest_more() -> void:
	var s := Game.session
	var p := Game.player
	var k := Game.classic
	var c := Game.traffic.vehicles_near(p.x, p.y, 220.0)[0] as CarBody
	var id := c.id
	Game.crash.kick(c, Vector2(4, 0), 0.0)
	await pause(0.4)
	ok(Game.traffic.vehicle_by_id(id) == null and Game.parked.has(c), "a car pushed out of the traffic stays out")
	s.say("took %d" % id)
	var man := Game.traffic.peds_near(p.x, p.y, 200.0).filter(func(q: PedBody) -> bool: return q.ride == 0)[0] as PedBody
	k.knockdown(man, man.x - 1.0, man.y)
	s.say("fell %d" % man.id)
	var u := k.police_car(p.x + 30.0, p.y, p.h, 0.0); u.post = true
	await comes("broke ")
	await until("what the host broke is broken", func() -> bool: return Game.save.poles.size() >= int(word("broke ")) and int(word("broke ")) > 0)
	await until("is asked into a squad", func() -> bool: return s.squad.asked_by == 0)
	k.police.clear()
	s.say("/accept")
	await until("a squad", func() -> bool: return s.squad.mates().size() == 1)
	k.heat = 0.0
	k.hurt_player(500.0)
	ok(k.down == "help", "down, but somebody is there", k.down)
	s.say("down now")
	await until("helped up", func() -> bool: return k.down == "")
	s.say("up again")
	await until("the police want both", func() -> bool: return k.level() == 2)
	await until("and are shared out", func() -> bool: return k.quota() == 1)
	s.say("wanted too")
	k.heat = 0.0
	await comes("get in")
	await pause(0.3)
	beside(other())
	await until("there is a seat", func() -> bool: return s.squad.seat_near() == 0)
	s.squad.get_in(0)
	var from := Vector2(p.x, p.y)
	await comes("get out")
	ok(s.squad.riding == 0 and Vector2(p.x, p.y).distance_to(from) > 2.0, "along with the host", Vector2(p.x, p.y).distance_to(from))
	s.squad.alight(true)
	await until("is asked for a job", func() -> bool: return not Game.story.asking.is_empty())
	Game.story.choose(0)
	await until("a job for both", s.together.on)
	if not s.together.on(): return
	var had := Game.money
	var at: Dictionary = s.together.view.spots[1]
	p.stand(at.x, at.y, at.h, 0.0); s.together.use()
	await until("the next step", func() -> bool: return s.together.view.get("i", 0) == 1)
	at = s.together.view.spots[0]
	p.stand(at.x, at.y, at.h, 0.0)
	await until("the share", func() -> bool: return Game.money >= had + 900)
	await comes("done")
