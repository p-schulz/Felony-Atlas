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
	if t > 62.0: ok(false, "in time"); get_tree().quit(1)
func other() -> Others.Peer:
	var l := Game.session.others.shown() if Game.session else []
	return l[0] if l else null
func hears(what: String) -> bool: return heard.any(func(s: String) -> bool: return s.contains(what))
func listen() -> void: Game.session.said.connect(func(_s: int, text: String, _to: int) -> void: heard.append(text))

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-two-%d/" % OS.get_process_id()
	Engine.max_fps = 60
	Settings.values.merge({ "setup": true, "intro": false, "event": "none", "time": "day", "weather": "clear", "classic": true, "size": 80 if host else 100, "music": false, "real_time": false }, true)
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
	var before := Game.session.changes.size()
	await until("a guest comes", func() -> bool: return other() != null, 40.0)
	if other() == null: return
	Game.session.say("Hello there")
	await until("hears the guest", func() -> bool: return hears("Hello **** host"))
	await until("sees the guest drive", func() -> bool: return other() != null and other().car != null)
	var c := other().car
	ok(c != null and c in Game.boxes_near(c.x, c.y, 5.0, null), "their car is in the way")
	ok(c != null and Game.session._cars.size() > 0 and Game.session.changes.size() == before + 1, "the car is no longer parked", Game.session.changes.size())
	if c:
		# Into it.

		Game.crash.kick(c, Vector2(6, 0), 0.0)
	await until("sees the guest on foot", func() -> bool: return other() != null and other().car == null)
	await pause(1.0)
	ok(Game.session.changes.size() == before + 1 and Game.parked.has(Game.session._cars[Game.session.changes.keys()[-1]]), "the car stands where the guest left it")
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
	ok(Game.traffic.vehicle_count() == 0 and Game.traffic.ped_count() == 0, "no traffic of one's own")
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
	main.to_title()
	ok(Game.session == null and not Game.running, "back at the title")
