extends Node
## Runs the game: loads a map, reads the input, steps player, traffic, police and jobs in the
## order of web/src/play/main.js, moves the camera and keeps the interface up to date.
##
## Command line (after --): map=<id or file> starts at once, place=<name or
## latitude,longitude> fetches that place first.

const BAIL_V := 4.0                # m/s; faster, you jump out and the car rolls on
const ZOOM_MIN := 0.35
const ZOOM_MAX := 3.0

@onready var world: World = $World
@onready var camera: Camera3D = $Camera
@onready var hud: Hud = $Ui/Hud
@onready var touch: TouchControls = $Ui/Touch
@onready var menu: StartMenu = $Ui/StartMenu
@onready var screen: ColorRect = $Screen/Picture

var city := CityMap.new()
var paper := Paper.new()
var app := Handset.new()
var photo := PhotoMode.new()
var peek := Peek.new()
var film := Cinema.new()
var pages := ComicPages.new()
var console := Console.new()
var stills := Stills.new()
var veil := Veil.new()
var _tune := AudioStreamPlayer.new()
var _rhythm := 0.0
var view: TrafficView
var zoom := 1.0
var tilt := false
var follow := false                # tilted, and turning with the player
var cam_turn := 0.0                # radians from north at the top, counter-clockwise
var _turn_to := 0.0                # where the mouse or the right stick has turned it
var _reach := 40.0                 # how far the flat camera is from the player, m
var _perch := 0.0                  # seconds it stays up there after the last roof
var _climb := 0.0                  # how far the camera rises to see over roofs, radians
var _cross := 0.3                  # the crosshair's height on the screen while the mouse turns the camera
var cam_h := 40.0
var pad := Gamepad.new()
var _told := 0.0                   # when they may be told again that the map ends here
var coasting: Array[Dictionary] = []
var pitch := deg_to_rad(Settings.get_value("pitch"))      # the tilted view, radians below the horizon
var _pitched := 0.0                # seconds until a new angle is kept
var _free := 0.0                   # seconds the camera stays where it was turned by hand
const FLAT := 34.0                 # degrees; below that it looks over the player's shoulder
const CLOSE := 5.0                 # m, nearer than this it rises instead
const STEEP := 1.565               # as good as straight down
const SAVE_EVERY := 30.0           # seconds
var _save_in := SAVE_EVERY
var frame_ms := 0.0                # script time of the last frame, for measurements
var _look := Vector2.ZERO
var _arm := 0.0                    # how far behind the middle of the car the camera holds on to it
var _aim := Vector2.INF
var _aim_firing := false
var _mouse := false                # the mouse was used last
var _ring := MeshInstance3D.new()
var _hud_at := 0.0
var _car_seq := 0
var _district := -2
var _district_new := -2
var _district_at := 0.0

func _ready() -> void:
	Game.world = world
	Game.save = SaveGame.new()
	get_window().size_changed.connect(_fit)
	_fit()
	view = TrafficView.new()
	add_child(view)
	Game.view = view.view
	Game.boats = Boats.new()
	Game.crossings = Crossings.new()
	Game.town = Town.new(); add_child(Game.town)
	Game.lifts = Lifts.new(); add_child(Game.lifts)
	add_child(Game.boats)
	add_child(Game.crossings)
	Game.helis = Helis.new()
	add_child(Game.helis)
	Game.places = Places.new()
	add_child(Game.places)
	Game.garages = Garages.new(); add_child(Game.garages)
	Game.malls = Malls.new(); add_child(Game.malls)
	Game.witness = Witness.new()
	add_child(Game.witness)
	Game.marks = Marks.new()
	add_child(Game.marks)
	Game.cast = Cast.new()
	add_child(Game.cast)
	Game.scanner = Scanner.new()
	add_child(Game.scanner)
	Game.blocks = Blocks.new()
	add_child(Game.blocks)
	Game.duty = Duty.new()
	add_child(Game.duty)
	Game.habits = Habits.new()
	Game.gifts = Gifts.new()
	add_child(Game.gifts)
	Game.feast = Feast.new()
	add_child(Game.feast)
	Game.stunts = Stunts.new()
	add_child(Game.stunts)
	Game.finds = Finds.new()
	add_child(Game.finds)
	Game.main = self
	Game.cameras = Cameras.new()
	add_child(Game.cameras)
	Game.posters = Posters.new(world.mats)
	add_child(Game.posters)
	Game.animals = Animals.new()
	add_child(Game.animals)
	Game.vans = Vans.new()
	add_child(Game.vans)
	Game.sights = Sights.new()
	add_child(Game.sights)
	Game.trailers = Trailers.new()
	add_child(Game.trailers)
	Game.indoors = Indoors.new(); add_child(Game.indoors)
	Game.below = Below.new()
	add_child(Game.below)
	Game.tunnels = Tunnels.new()
	add_child(Game.tunnels)
	Game.events = Events.new()
	add_child(Game.events)
	Game.shutter = Shutter.new()
	add_child(Game.shutter)
	Keys.apply()
	Graphics.apply(get_window())
	var fx := Effects.new()
	add_child(fx)
	Game.fx = fx
	Game.blood = Blood.new()
	add_child(Game.blood)
	Game.sound = Sound.new()
	add_child(Game.sound)
	Game.radio = Radio.new()
	add_child(Game.radio)
	Game.weapons = Weapons.new()
	add_child(Game.weapons)
	Game.sandbox = Sandbox.new()
	add_child(Game.sandbox)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75; ring.outer_radius = 0.95; ring.rings = 40; ring.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(Color("ffb000"), 0.85); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true; m.disable_fog = true; m.render_priority = 5         # seen through roofs and passages
	_ring.mesh = ring; _ring.material_override = m; _ring.scale.y = 0.1; _ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	$Ui.add_child(app); $Ui.move_child(app, menu.get_index())
	app.closed.connect(_city_closed)
	app.go.connect(_from_app)
	Bus.said.connect(func(lines: Array, _replace: bool) -> void: if Game.running and not Cinema.on: Game.inbox.hear(lines))
	$Ui.add_child(city); $Ui.move_child(city, menu.get_index())
	city.closed.connect(_city_closed)
	$Ui.add_child(paper); $Ui.move_child(paper, menu.get_index())
	paper.closed.connect(_city_closed)
	$Ui.add_child(photo); $Ui.move_child(photo, menu.get_index())
	photo.closed.connect(_city_closed)
	add_child(_tune); _tune.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	add_child(stills)
	$Ui.add_child(pages); $Ui.move_child(pages, menu.get_index())
	$Ui.add_child(console); $Ui.move_child(console, menu.get_index())
	$Ui.add_child(veil)
	$Ui.add_child(film); $Ui.move_child(film, menu.get_index())
	film.over.connect(_film_over)
	menu.trailer.connect(Showreel.run)
	menu.prologue.connect(tell_prologue)
	menu.photo.connect(func() -> void: menu.visible = false; take_photos())
	menu.read.connect(func() -> void: menu.visible = false; read_paper())
	world.progress.connect(menu.progress)
	world.lighting_changed.connect(func() -> void:
		view.set_night(world.night)
		_apply_screen())
	Game.feats.restore()
	menu.play.connect(play)
	menu.play_world.connect(play_world)
	menu.open_party.connect(open_session)
	menu.join_party.connect(join_session)
	menu.sandbox.connect(func() -> void: play(MapPackage.find(Sandbox.MAP), { "seed": 1, "sandbox": true }))
	menu.leave.connect(to_title)
	menu.locate.connect(func(done: Callable) -> void:
		menu.visible = false
		hud.visible = false; touch.set_active(false)
		Game.pad_active = pad.active
		city.open(func(at: Vector2) -> void: menu.visible = true; done.call(at)))
	menu.visibility_changed.connect(_menu_shown)
	Input.emulate_mouse_from_touch = true
	touch.action.connect(_action)
	Settings.changed.connect(_setting_changed)
	PedBody.clips(Settings.get_value("clips"))
	for o: Control in [hud, touch]: o.visible = false
	if Settings.touch: _enable_touch()
	$Ui.add_child(PerfView.new())
	menu.bench.connect(func(mode: String) -> void:
		menu.visible = false
		await Benchmark.start(mode)
		if Benchmark.last: menu.show_results())
	if get_tree().current_scene != self: return       # under test
	Game.boarding.live = true; Game.shutter.live = true
	# The first start of all: what this machine will probably manage.
	# Not for a trailer or a benchmark, which are the same everywhere.
	if Settings.fresh and not Settings.light and OS.get_cmdline_user_args().is_empty(): Graphics.choose(Hardware.first())
	var plain := OS.get_cmdline_user_args().is_empty()
	if plain: add_child(BlackBox.new())
	if plain and not Settings.get_value("setup"): menu.ask_first()
	elif BlackBox.last: menu.ask_crash()
	Prof.refresh()
	var args := OS.get_cmdline_user_args()
	print("Felony Atlas ready")
	if Wire.from_start(): join_session.call_deferred(Wire.from_start())
	elif ProjectSettings.get_setting("felony/steam_app", 0): steam()
	for a in args:
		if a in ["trailer", "story-trailer"]: film.drawn = "ink" in args; _only_trailer.call_deferred(a == "story-trailer")
		if a.begins_with("benchmark"): _only_benchmark.call_deferred(a.get_slice("=", 1) if "=" in a else "run", args)
		if a.begins_with("map="): play.call_deferred(MapPackage.find(a.substr(4)))
		if a.begins_with("place="): menu.get_place.call_deferred(a.substr(6).uri_decode())

## For a recording: the trailer and nothing else (tools/record-trailer.sh).
func _only_trailer(story: bool) -> void:
	menu.visible = false; Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	await Showreel.run(story)
	get_tree().quit()

## Measures, says what came of it, and ends: `-- benchmark[=tune|costs] [preset=low] [out=file]`.
func _only_benchmark(mode: String, args: PackedStringArray) -> void:
	menu.visible = false; Settings.volatile = true
	var file := ""
	for a in args:
		if a.begins_with("preset=") and Graphics.PRESETS.has(a.substr(7)): Graphics.choose(a.substr(7))
		if a.begins_with("out="): file = a.substr(4)
	var out := await Benchmark.start(mode)
	var text := JSON.stringify(out, "\t")
	if file: var f := FileAccess.open(file, FileAccess.WRITE); f.store_string(text)
	print("BENCHMARK ", text)
	get_tree().quit(0 if out else 1)

## Interface size: a phone's shorter side counts as about 390 pixels, a desktop window's height
## as 800.
func _fit() -> void:
	var s := Vector2(get_window().size)
	var k := minf(s.x, s.y) / 390.0 if Game.touch or Settings.touch else maxf(1.0, s.y / 800.0)
	get_window().content_scale_factor = clampf(k * Settings.get_value("ui_scale"), 0.75, 5.0)
	Signs.fit(get_window().content_scale_factor)
	hud._layout.call_deferred()

## Into a world that is kept.
func play_world(id: String) -> void:
	Game.save.write()
	var q := SaveGame.read(id)
	if q.is_empty(): menu.failed("This world cannot be read."); return
	if not Era.allowed(q[0].get("era", Era.TODAY)): menu.failed("THIS WORLD IS EXPERIMENTAL: IT NEEDS DEVELOPER MODE"); return
	var file := MapPackage.find(q[0].map)
	if file == "": menu.failed(tr("The city of this world is missing: %s") % q[0].place); return
	var first: String = Settings.get_value("intro") if not q[1].has("player") else "none"
	menu.show_world(q[0])
	await play(file, { "seed": q[0].seed, "head": q[0], "state": q[1], "film": first != "none" })
	if not Game.running: return
	Game.save.write()
	if first in ["both", "comic"] and Game.mode not in ["learn", "free"]: await tell_prologue()
	if not Game.running: return
	if first in ["both", "film"]: film.play(Intro.shots(), Intro.SONG if Settings.get_value("music") else ""); await film.over
	if not Game.running: return
	if menu.party: menu.party = false; open_session()
	get_tree().create_timer(9.0).timeout.connect(func() -> void: if Game.running: Game.daily.greet())
	if Game.save.by_hand() and not q[1].has("player"): get_tree().create_timer(16.0).timeout.connect(func() -> void: if Game.running and Game.save.by_hand(): Bus.note.emit("You live at the H on the map. The game is saved there, or in a house you buy, and nowhere else."))
## Into a city; without options nothing of it is kept.
func play(file: String, options := {}) -> void:
	Game.running = false
	if file == "" or not await world.load_map(file, _where(options)): menu.failed("This map package cannot be read."); return
	start(options)
	menu.visible = false
	_menu_shown()
	print("Playing ", world.package.manifest.title)

## Where the player will be: the streets there are loaded first.
static func _where(options: Dictionary) -> Vector2:
	var p: Dictionary = options.get("state", {}).get("player", {})
	if p: return Vector2(p.x, p.y)
	var home: Array = options.get("head", {}).get("home", [])
	return Vector2(home[0], home[1]) if home else Vector2.ZERO

## The game stands still while the menu is open.
func _menu_shown() -> void:
	var over := menu.visible
	# A finger works the menu as a mouse would; in the game the touch controls want it raw.
	Input.emulate_mouse_from_touch = over
	hud.process_mode = Node.PROCESS_MODE_DISABLED if over else Node.PROCESS_MODE_INHERIT
	if not Game.running: return
	touch.set_active(Game.touch and not over)
	_aim_firing = false
	if over: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; Game.save.write(); Game.feats.store_later()
	Game.sound.hush(over)
	Game.radio.update(0.0, over)
	Game.sound.chase.update(0.0, over)
## Leaves the city.
func to_title() -> void:
	end_session()
	Game.save.write()
	Game.running = false; Game.mode = ""
	console.close(); Engine.time_scale = 1.0
	Game.boarding.clear(); Game.shutter.clear()
	film.stop(); pages.stop(false)
	Game.save = SaveGame.new()
	for o: Control in [hud, touch]: o.visible = false
	screen.visible = false
	Game.sound.hush(true)
	Game.radio.off()
	get_viewport().disable_3d = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.title()

# ---------- with others ----------
var wire: Wire                     # to Steam; made when it is first needed
var _last := 0                     # the lobby of the session one was in
var cut_at := -1e9                 # when it broke off, s
var _lost := ""                    # why the last session ended
## Steam, if it is there. Under Valve's test number only when someone asks for it: Steam would show it to the friends.
func steam() -> Wire:
	if wire == null and Wire.there():
		wire = Wire.new()
		wire.asked.connect(join_session)
	return wire
func _begin_session() -> Session:
	var s := Session.new(wire)
	s.said.connect(hud.chat.add)
	s.over.connect(_session_over)
	Game.session = s
	add_child(s)
	return s
## Lets friends into the city that is running.
func open_session() -> void:
	if not Game.running or Game.session or Game.sandbox.on or steam() == null or not Shared.able(): return
	hud.chat.clear()
	Game.paused = false
	_begin_session().open(int(Settings.get_value("party_size")), Settings.get_value("party_who") == "invited")
func join_session(lobby: int) -> void:
	if lobby == 0 or steam() == null: return
	if not Shared.able(): menu.failed("THE LIBRARIES OF THIS COPY ARE TOO OLD FOR THAT"); return
	_last = lobby
	if Game.running: to_title()
	end_session()
	menu.visible = true; menu.wait_for("CONNECTING")
	var s := _begin_session()
	s.invited.connect(_travel)
	s.join(lobby)
## To the host's city, if it is here as well.
func _travel(w: Dictionary) -> void:
	var s := Game.session
	var file := MapPackage.find(w.map) if w.map.is_valid_filename() else ""
	var p := MapPackage.new()
	if file == "" or not p.open(file) or p.mark() != w.mark:
		p.close(); s.end(tr("YOU DO NOT HAVE THIS CITY, OR ANOTHER VERSION OF IT: %s") % w.title); return
	p.close()
	if not Era.allowed(p.manifest.get("era", Era.TODAY)): s.end("THIS CITY IS EXPERIMENTAL: IT NEEDS DEVELOPER MODE"); return
	menu.show_world({ "id": "", "name": w.title })
	var id := s.get_instance_id()
	_lost = ""
	await play(file, { "seed": w.seed, "guest": w })
	if Game.session == null or Game.session.get_instance_id() != id:
		# It ended while the city was loading.
		if Game.running: to_title(); menu.failed(_lost)
		return
	if Game.running: s.arrive()
	else: s.end("THIS MAP PACKAGE CANNOT BE READ.")
func end_session() -> void: if Game.session: Game.session.end()
func _session_over(why: String) -> void:
	var s := Game.session
	Game.session = null
	hud.chat.close()
	if s == null: return
	s.queue_free()
	if s.host:
		if why and Game.running: Bus.note.emit(why)
	elif why:
		_lost = why
		if why == "THE CONNECTION TO THE HOST IS LOST": cut_at = Time.get_ticks_msec() / 1000.0
		if Game.running: to_title()
		menu.failed(why)

## Sets the game up on the loaded map.
func start(options := {}) -> void:
	var s := Settings
	var map := world.map
	var state: Dictionary = options.get("state", {})
	Game.save = SaveGame.new()
	Game.save.head = options.get("head", {})
	var guest: Dictionary = options.get("guest", {})        # in someone else's session: what the host said
	world.day = 1
	Game.map = map
	Measure.leave()
	Game.money = 0; Game.now = 0.0; Game.paused = false
	Game.left_hand = world.package.manifest.get("left_hand", false)
	Game.fx.clear()
	Game.mode = options.get("head", {}).get("mode", "")
	var classic: bool = s.get_value("classic") or Game.mode in ["story", "learn"]
	Game.sandbox.clear(); Game.sandbox.on = options.get("sandbox", false)
	coasting.clear(); Game.fading.clear(); Game.helis.clear(); Game.boats.clear(); Game.crossings.clear(); Game.town.clear(); Game.lifts.clear(); Game.garages.clear(); Game.towing = Towing.new()
	if Game.classic: Game.witness.clear(); Game.marks.clear(); Game.cast.clear(); Game.scanner.clear(); Game.alarms.clear(); Game.blocks.clear(); Game.duty.clear(); Game.gifts.clear(); Game.feast.clear(); Game.habits.clear()
	Game.indoors.clear(); Game.stunts.clear(); Game.finds.clear(); Game.cameras.clear(); Game.posters.clear(); Game.animals.clear(); Game.vans.clear(); Game.sights.clear(); Game.events.clear(); Game.crew.clear(); Game.trailers.clear(); Game.below.clear(); Game.tunnels.clear(); Game.magic.clear()
	Game.holdup.clear(); Game.holdup = Holdup.new(); Game.trade = Trade.new()
	if Game.turf: Game.turf.clear()
	Game.turf = null
	Game.classic = null; Game.jobs = null
	Game.crash = Crash.new()
	Game.damage.clear(); world.snow_tracks.clear()
	Game.tumble = Tumble.new(); Game.tipsy.clear()
	Game.boarding.clear(); Game.shutter.clear()
	Game.race = Race.new()
	Game.route = Route.new()
	Game.ride = Ride.new()
	Game.news = News.new(); Game.inbox = Inbox.new()
	Game.beat.clear(); Game.beat = Beat.new()
	Game.rivals.clear(); Game.rivals = Rivals.new(); Game.tour = Tour.new()
	Game.war = War.new(); Game.crew = Crew.new(); Game.endless = Endless.new(); Game.heist = Heist.new()
	Game.goods = Goods.new(); Game.fuel = Fuel.new()
	Game.weapons.reset()
	world.glow = s.get_value("glow"); world.retro = s.get_value("retro"); world.grit = s.get_value("style") == "gritty"; world.contact = s.get_value("contact"); world.mirrors = s.get_value("mirrors")
	var feast := "" if Game.sandbox.on else Seasons.chosen(str(world.package.manifest.get("country")))
	world.season = ""
	world.doy = world.date_for(feast)
	world.set_shadows(s.get_value("shadows"))
	world.set_lights(s.get_value("lighting"))
	world.set_outline(s.get_value("outline")); world.set_ink(s.get_value("ink") / 100.0)
	world.weather = Weather.new()
	world.weather.rng.seed = options.get("seed", randi())
	world.weather.set_preset("cycle" if feast == "xmas" else s.get_value("weather"))
	world.set_event(feast)
	world.set_clock(s.get_value("day_minutes"), s.get_value("real_time"))
	world.set_hour(world.preset_hour(s.get_value("time")))
	Game.blood.visible = s.get_value("blood")
	view.set_casters(_casters())
	# On the sidewalk closest to the middle, or to the player's own front door.
	var home: Array = options.get("head", {}).get("home", [])
	var mid := Vector2(home[0], home[1]) if home else Vector2.ZERO
	var nodes := map.walk_nodes()
	var at := Vector2.ZERO
	var best := INF
	for i in range(0, nodes.size(), 3):
		var d := mid.distance_squared_to(Vector2(nodes[i], nodes[i + 1]))
		if d < best and Jobs.roomy(map, nodes[i], nodes[i + 1], nodes[i + 2]) and map.on_foot_to_street(nodes[i], nodes[i + 1], nodes[i + 2]): best = d; at = Vector2(nodes[i], nodes[i + 1])
	var seed_: int = options.get("seed", 0)
	if seed_: Game.rng.seed = seed_
	else: Game.rng.randomize()
	Game.save.seed_ = seed_
	Game.size = (guest.size if guest else s.get_value("size")) / 100.0; Game.fit_houses()
	view.view.set_size(Game.size)
	view.set_steady(not Settings.get_value("flashes"))
	view.set_country(str(world.package.manifest.get("country")))
	Game.traffic = OsmTraffic.new()
	var stands := PackedFloat64Array()
	for q: Dictionary in world.objects.get("parked", []): stands.append_array([q.x, q.y, q.yaw, q.L, q.W])
	var ok := Game.traffic.setup(map, { "colours": Era.now.car_colours(), "taxi": Region.taxi(), "seed": seed_ if seed_ else 1, "vehicle_density": Rhythm.cars(), "ped_density": Rhythm.people(), "jaywalk": true, "jams": true, "warmup": 20.0, "motorcycles": 0.07, "scooters": 0.09, "bicycles": 0.0 if Game.sandbox.on or guest else 5.0, "parked": stands, "focus_x": state.player.x if state.has("player") else at.x, "focus_y": state.player.y if state.has("player") else at.y, "focus_r": float(s.get_value("traffic_radius")), "size": Game.size })
	if not ok: Game.traffic = null
	view.view.build_signals(map)
	Game.player = PlayerBody.new(map, at.x, at.y, PI / 2)
	Game.player.wades = true
	Game.player.crash = Game.crash
	# Parked cars can be taken. At the curb they stand off the lanes, so the traffic does not
	# need to look out for them until someone moved them.
	Game.parked = CarSet.new()
	var nav := PackedFloat64Array()
	var id := -1000
	for q: Dictionary in world.objects.get("parked", []):
		var c := Game.new_car(q.type, q.x, q.y, q.h, q.yaw, Era.now.car_colour(int(q.color)), id)
		id -= 1
		c.L = q.L * Game.size; c.W = q.W * Game.size; c.H = q.H * Game.size
		c.lights_off = true; c.curb = true; c.loose = true
		if q.get("kind", "") == "taxi": c.service = 1
		Game.parked.add(c)
		Game.save.track(c)
		nav.append_array([c.x, c.y, c.yaw, c.L, c.W])
	map.build_nav(nav)
	_park_two_wheelers(id)
	Game.trailers.setup()
	Game.jobs = Jobs.new()
	Game.jobs.car_delivered.connect(_deliver)
	pages.stop(false)
	Game.story = Story.new()
	Game.atlas = Atlas.new()
	Game.places.setup()
	Game.below.setup()
	Game.tunnels.setup()
	peek.warm()
	if home: Game.places.move_in(at)
	elif Game.save.by_hand(): Game.places.move_in_near(Vector3(at.x, at.y, Game.player.h))
	Game.turf = Turf.new()
	Game.duty.setup()
	Game.stunts.setup()
	Game.helis.setup()
	Game.boats.setup()
	Game.crossings.setup()
	Game.town.setup()
	Game.lifts.setup()
	world.beams.set_up(Vector2(at.x, at.y), map, world.half)
	Game.finds.setup()
	Game.cameras.setup()
	Game.scanner.setup()
	Game.sights.setup()
	if not Game.sandbox.on: Game.weapons.scatter()
	Game.classic = Classic.new()
	Game.medics = Medics.new()
	Game.blaze = Blaze.new(); Game.brigade = Brigade.new()
	if Game.world.herbs: Game.world.herbs.renew()
	if Game.world.plants: Game.world.plants.renew()
	Game.classic.respawned.connect(func() -> void: if Game.jobs.job.get("kind", "") == "story": Game.jobs.fail("You were stopped."))
	Game.classic.respawned.connect(func() -> void: Game.beat.end())
	Game.classic.respawned.connect(spawn_car_near)
	cam_h = 40.0; _look = Vector2.ZERO; zoom = 1.0
	_district = -2; _district_new = -2
	if guest: Game.player.stand(guest.x, guest.y, guest.h, PI / 2)
	spawn_car_near()
	hud.dialog.clear()
	if not options.get("film", false) and not Game.sandbox.on and not guest: Game.jobs.announce(classic and not state.has("player"))
	if (guest.classic > 0 if guest else classic) and not state.has("player") and not Game.sandbox.on: Game.classic.set_enabled(true)
	Game.save.restore(state)
	hud.toast.clear()
	Game.feast.begin(feast)
	Game.feats.credit()
	set_camera(s.get_value("camera")); cam_turn = _turn_to; _climb = 0.0
	view.view.build_signals(map)
	for o: Control in [hud]: o.visible = true
	touch.set_active(Game.touch)
	hud._layout()
	hud.comic.clear(); hud.impact.clear(); hud.tally.clear(); hud.wheel.clear(); hud.chat.clear()
	get_viewport().disable_3d = false
	Game.running = true
	if Game.sandbox.on: Game.sandbox.begin()

## Motorcycles, bicycles and rental e-scooters on the pavement next to parked cars and along the
## walkways, at most one group in 50 m. The same ones every time: what happens to them is saved.
func _park_two_wheelers(id: int) -> void:
	var taken := {}
	var spots: Array[Array] = []   # x, y, h, yaw
	for q: Dictionary in world.objects.get("parked", []):
		for side: float in [1.0, -1.0]:
			var d: float = (q.W / 2.0 + 1.1) * side
			spots.append([q.x - sin(q.yaw) * d, q.y + cos(q.yaw) * d, q.h, q.yaw + PI / 2 * side, true])
	var nodes := world.map.walk_nodes()
	for i in range(0, nodes.size(), 3): spots.append([nodes[i] + 0.9, nodes[i + 1] + 0.9, nodes[i + 2], i * 0.7, false])
	for i in spots.size():
		var s := spots[i]
		var cell := Vector2i(floori(s[0] / 50.0), floori(s[1] / 50.0))
		if taken.has(cell) or hash(Vector2i(i, 77)) % 3 != 0: continue
		var pick := hash(cell) % 10
		var type := "scooter" if pick < 4 else ("bicycle" if pick < 7 else "motorcycle")
		var n := 1 + hash(cell + Vector2i(5, 9)) % (3 if type == "scooter" else 2)
		for k in n:
			var c := Game.new_car(type, 0, 0, 0, 0, Game.SCOOTER_COLORS[hash(cell) % 3] if type == "scooter" else Game.CAR_COLORS[hash(cell + Vector2i(k, 3)) % 10], id)
			var along := Vector2.from_angle(s[3] + PI / 2) * k * (0.75 if type != "motorcycle" else 1.1)
			var x: float = s[0] + along.x
			var y: float = s[1] + along.y
			var h := world.map.height(x, y, s[2] + 0.2, 0.5)
			# Next to a car: up on the pavement, not out in the lane.
			if is_nan(h) or s[4] and h < s[2] + 0.04 or world.map.car_blocked(x, y, s[3], c.L / Game.size + 0.3, c.W / Game.size + 0.2, h, 1.5): break
			c.place(x, y, h, s[3])
			# Judged at full size: a saved world has the same ones whatever size is set.
			if Game.parked.near(x, y, 6.0).any(func(o: CarBody) -> bool:
				var full := CarBody.new()
				full.L = o.L / Game.size; full.W = o.W / Game.size; full.place(o.x, o.y, o.h, o.yaw)
				return not CarBody.push_apart(x, y, s[3], c.L / Game.size, c.W / Game.size, full).is_empty()): break
			id -= 1
			c.lights_off = true; c.curb = true; c.loose = true
			Game.parked.add(c)
			Game.save.track(c)
			taken[cell] = true

func _enable_touch() -> void:
	if Game.touch: return
	Game.touch = true
	_fit()
	if Game.running: touch.set_active(true)

func _disable_touch() -> void:
	Game.touch = false
	touch.release(); touch.set_active(false)
	_fit()

# ---------- input ----------
const MOVES := ["up", "down", "left", "right"]
var _touched := 0                  # ms, the last touch
var _finger := false
## Whoever goes back to the keyboard or a real mouse gets their controls back. Browsers and Godot make up
## mouse events for every touch: a mouse only counts a while after the last finger.
func _hands_back(e: InputEvent) -> bool:
	if e is InputEventKey: return e.pressed and MOVES.any(func(a: String) -> bool: return e.is_action(a))
	return e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.relative.length() > 1.0 and not _finger and Time.get_ticks_msec() - _touched > 1000
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_touched = Time.get_ticks_msec()
		if e is InputEventScreenTouch: _finger = e.pressed; _enable_touch()
	elif Game.touch and not Settings.touch and _hands_back(e): _disable_touch()
	if e is InputEventScreenTouch: pad.active = false
	elif e is InputEventKey or e is InputEventMouseButton:
		if e.device != InputEvent.DEVICE_ID_EMULATION: pad.active = false
	if e is InputEventMouseMotion and e.relative != Vector2.ZERO:
		_mouse = true
		if e.device != InputEvent.DEVICE_ID_EMULATION and mouse_turns() and not menu.visible and not hud.wheel.open:
			_turn_to = wrapf(_turn_to - e.screen_relative.x * 0.0035, -PI, PI)
			_cross = clampf(_cross + e.relative.y / maxf(1.0, get_viewport().get_visible_rect().size.y), 0.08, 0.46)
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.alt_pressed and e.physical_keycode == KEY_ENTER: _fullscreen(); return
	if hud.chat.writing or console.writing: return
	if Game.session and Game.running and not away() and not Cinema.on and e.is_action_pressed("chat"): hud.chat.open(); get_viewport().set_input_as_handled(); return
	# Not every ui_cancel: B on a controller is the brake.
	if e is InputEventKey and e.is_action_pressed("ui_cancel") or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START: _escape(); return
	if not Game.running: return
	if e is InputEventKey and e.keycode == KEY_F6 and e.pressed and not e.echo and not Cinema.on and (menu.inking() or menu.painting() or not away()): menu.over_city(); return
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
				if e.alt_pressed: _tip(-0.05 if up else 0.05)
				else: _zoom(1.0 / 1.1 if up else 1.1)
			MOUSE_BUTTON_LEFT: if aim_on() and not hud.wheel.open: _aim_firing = true
			_: _by_key(e)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _aim_firing = false
	elif e is InputEventMagnifyGesture: _zoom(1.0 / e.factor)
	elif e is InputEventKey and not e.pressed and e.is_action("scan"): Game.scanner.release()
	elif e is InputEventKey and e.pressed and not e.echo and not e.alt_pressed:
		if _by_key(e): return
		var digit: int = e.physical_keycode - KEY_0
		if digit > 0 and digit <= 9 and Game.story.asking: Game.story.choose(digit - 1)
		elif digit >= 0 and digit <= 9 and Game.sandbox.on: Game.sandbox.choose(Weapons.LIST.keys()[(digit + 9) % 10])
		elif digit >= 0 and digit <= 9: Game.weapons.select(Weapons.LIST.keys()[(digit + 9) % 10])
## What happens once when a key goes down; what is held is asked for elsewhere.
func _by_key(e: InputEvent) -> bool:
	for a: String in ["use", "fire", "classic", "shadows", "tilt", "follow", "semantic", "map", "app", "pause", "controls", "radius", "next_time", "hour_back", "hour_forward", "weather", "retro", "blood", "glow", "trees", "zoom_in", "zoom_out", "skip", "horn", "radio", "sound", "weapon_next", "duty", "photo", "perf", "profile", "scan", "console"]:
		if e.is_action(a): _action(a); get_viewport().set_input_as_handled(); return true
	if e.is_action("brake"): _action("jump"); return true
	return false
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and Game.save: Game.save.write(); Game.feats.store_later()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready(): _escape()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT: _aim_firing = false
## Escape, Start or Android's back button: into the menu, a page back, out of the game.
func _escape() -> void:
	if Benchmark.on: film.stop()
	elif Cinema.on: film.skip()
	elif pages.visible and not menu.visible: pages.leave()
	elif menu.visible: menu.back()
	elif app.visible: app.back()
	elif city.visible: city.close()
	elif paper.visible: paper.close()
	elif photo.visible: photo.close()
	elif console.writing: console.close()
	elif Game.running:
		Game.save.take_picture(get_viewport())
		menu.open()
func _fullscreen() -> void:
	var w := get_window()
	Settings.values.fullscreen = w.mode == Window.MODE_FULLSCREEN      # the green button of a Mac may have been quicker
	Settings.put("fullscreen", not Settings.values.fullscreen)
## Steeper (positive) or flatter; kept once it rests.
func _tip(by: float) -> void:
	if not tilt or by == 0.0: return
	pitch = clampf(pitch + by, deg_to_rad(Settings.RANGES.pitch[0]), deg_to_rad(Settings.RANGES.pitch[1]))
	_pitched = 0.8
func _zoom(f: float) -> void: zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)

## A cheat: whatever is in front of the horn is somewhere else a moment later.
func _part_the_sea() -> void:
	var p := Game.player
	for c in Game.boxes_near(p.x + cos(p.yaw) * 14.0, p.y + sin(p.yaw) * 14.0, 16.0, p.car):
		if c.solid_only or c.rail or c.type == "tank": continue
		var side := signf(Vector2(c.x - p.x, c.y - p.y).cross(Vector2.from_angle(p.yaw)))
		Game.crash.kick(c, Vector2.from_angle(p.yaw - side * 1.0) * 13.0, -side * 1.5)
## For developers only.
func open_console() -> void:
	if not Game.running or Cinema.on: return
	if not Settings.get_value("dev"): Bus.note.emit("The console is for developer mode: Options, Developers."); return
	_aim_firing = false
	console.open()
func take_photos() -> void:
	if not Game.running or menu.visible: return
	hud.visible = false; touch.set_active(false); _aim_firing = false
	photo.open()
func read_paper() -> void:
	if not Game.running or Game.news.paper.is_empty(): return
	hud.visible = false; touch.set_active(false); _aim_firing = false
	paper.open()
## The story on comic pages; the city stands still and is silent meanwhile.
func show_pages(lines: Array, how: Dictionary, then: Callable) -> void:
	if Game.running: if not how.has("rehearsal"): Game.inbox.hear(lines)
	if Game.running: Game.scanner.set_on(false)
	hud.dialog.clear(); hud.visible = false; touch.set_active(false); _aim_firing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.sound.hush(true)
	pages.open(lines, how, then)
## How it all began, in no town in particular: before the first day of a world, or read again from the title.
func tell_prologue() -> void:
	var menu_: bool = menu.visible
	menu.visible = false
	show_pages([], { "part": "prologue" }, Callable())
	if Settings.get_value("music"): _tune.stream = load(Intro.SONG); _tune.volume_db = -10.0; _tune.play()
	while pages.visible: await get_tree().process_frame
	_tune.stop()
	if menu_: menu.visible = true
func pages_closed() -> void:
	if not Game.running: return
	Game.sound.hush(false)
	_city_closed()
## The scanner in the hand. What it opens on the whole screen comes back to it.
var _in_hand := false
func open_app(page := "home") -> void:
	if not Game.running or menu.visible or Cinema.on or Game.classic.frozen(): return
	hud.visible = false; touch.set_active(false); _aim_firing = false
	Game.pad_active = pad.active
	app.open(page)
func _from_app(what: String, at: Vector2) -> void:
	match what:
		"map": _in_hand = true; city.open(); if at != Vector2.INF: city.at = at
		"news": _in_hand = true; read_paper()
		"survey": _city_closed(); Game.scanner.press()
func _city_closed() -> void:
	if _in_hand: _in_hand = false; app.open(); return
	hud.visible = true
	touch.set_active(Game.touch)
	pad.hold()
func _toggle(key: String) -> void: Settings.put(key, not Settings.get_value(key))
func _action(a: String) -> void:
	if not Game.running: return
	if Game.session:
		if a == "photo": Bus.note.emit("Not while others are here."); return
		if a in ["pause", "classic"] or not Game.session.host and a in ["next_time", "hour_back", "hour_forward", "weather"]: Bus.note.emit("The host decides that." if not Game.session.host else "Not while others are here."); return
	match a:
		"use": use()
		"jump": if not Game.classic.frozen() and not Game.tumble.active and not Game.boarding.active and not Game.shutter.busy() and not Game.lifts.on(): Game.player.jump()
		"fire": Game.classic.fire()
		"classic": Game.classic.set_enabled(not Game.classic.on)
		"tilt": Settings.put("camera", "above" if tilt else "tilt")
		"follow": Settings.put("camera", "tilt" if follow else "follow")
		"camera": Settings.put("camera", "follow" if tilt and not follow else ("above" if tilt else "tilt"))        # one button for all three
		"semantic": world.set_semantic(not world.semantic); _apply_screen()
		"duty":
			if Game.sandbox.on: Game.sandbox.place(); return
			if Game.magic.on() and Game.player.mode == PlayerBody.FOOT and not Game.duty.on() and not Game.beat.on: Game.magic.call_sleigh()
			elif Magic.is_sleigh(Game.player.car) and not Game.beat.on and not Game.duty.on(): Game.gifts.toggle()
			elif Game.beat.on: Game.beat.end()
			elif Game.beat.sworn and Game.player.car and Game.player.car.police and Duty.of(Game.player.car) == "police" and Game.classic.on: Game.beat.start()
			else: Game.duty.toggle()
		"scan": Game.scanner.press()
		"map" when Game.scanner.on: Game.scanner.erase_street()
		"map":
			if menu.visible or Game.classic.frozen(): return
			hud.visible = false; touch.set_active(false); _aim_firing = false
			Game.pad_active = pad.active
			city.open()
		"app": open_app()
		"photo": take_photos()
		"perf": Settings.put("perf", { "off": "short", "short": "full", "full": "off" }[Settings.get_value("perf")])
		"profile": record_profile()
		"console": open_console()
		"pause": Game.paused = not Game.paused; Bus.note.emit("Traffic paused" if Game.paused else "Traffic running")
		"controls": Settings.put("controls", "turn" if Settings.get_value("controls") == "standard" else "standard")
		"radius": Settings.put("traffic_radius", Settings.RADII[(Settings.RADII.find(Settings.get_value("traffic_radius")) + 1) % Settings.RADII.size()])
		"next_time", "hour_back", "hour_forward" when world.real_time: Bus.note.emit("The clock is your computer's")
		"next_time": world.next_time()
		"hour_back": world.animate_to(world.hour - 1.0, 0.8, true)
		"hour_forward": world.animate_to(world.hour + 1.0, 0.8, true)
		"weather": world.weather.set_preset(world.weather.next_preset()); Bus.note.emit(world.weather.STATES[world.weather.state].label if world.weather.preset != "cycle" else "Changing weather")
		"horn":
			if Game.feats.on("clear") and Game.player.mode == PlayerBody.CAR: _part_the_sea()
			if Game.player.mode == PlayerBody.CAR and not Game.classic.frozen() and not Game.player.car.wreck:
				if Game.beat.siren(): return
				Game.sound.horn(Game.player.car); Game.trailers.horn()
				if Game.session: Game.session.shared.honk(Game.player.car)
				if Game.feats.on("bluelight"): Game.player.car.siren = not Game.player.car.siren
		"radio": Game.radio.switch()
		"weapon_next", "weapon_prev":
			var by := 1 if a == "weapon_next" else -1
			if Game.story.asking: Game.story.move(by)
			elif Game.sandbox.on: Game.sandbox.next(by)
			elif Game.classic.on: hud.wheel.press(by, _arms_held())
		"ask_next", "ask_prev": if Game.story.asking: Game.story.move(1 if a == "ask_next" else -1); Game.sound.ui("click", -18.0)
		"ask_take": if Game.story.asking: use()
		"ask_leave": Game.story.leave()
		"shadows", "retro", "blood", "glow", "sound": _toggle(a)
		"trees": world.set_trees_visible(not world.trees_visible())
		"zoom_in": _zoom(1.0 / 1.2)
		"zoom_out": _zoom(1.2)
		"skip": hud.dialog.skip()
		"menu": _escape()
## Whether the button for the next weapon is still down, wherever it is.
func _arms_held() -> bool:
	if Input.is_action_pressed("weapon_next") or touch.holds("weapon_next"): return true
	return pad.active and Game.player.mode == PlayerBody.FOOT and (pad.down(JOY_BUTTON_LEFT_SHOULDER) or pad.down(JOY_BUTTON_RIGHT_SHOULDER))
## F4, once to begin and once to end.
func record_profile() -> void:
	var path := Prof.record()
	Bus.note.emit(tr("Profile kept: %s") % path.get_file() if path else tr("Recording a profile"))
func _setting_changed(key: String) -> void:
	if key == "perf": Prof.refresh()
	if key in Graphics.KEYS: Graphics.apply(get_window(), key)
	match key:
		"ui_scale": _fit()
		"text_size": hud._layout()
		"theme": hud._layout(); touch.queue_redraw(); hud.queue_redraw()
		"keys": Keys.apply()
		"flashes": view.set_steady(not Settings.get_value("flashes"))
		"clips": PedBody.clips(Settings.get_value("clips"))
	if not Game.running: return
	# From the next city on: here it is as it was when the others came, or as the host has it.
	if Game.session and (key in ["classic", "size"] or not Game.session.host and key in ["day_minutes", "real_time", "time", "weather", "event"]): return
	var v: Variant = Settings.get_value(key)
	match key:
		"shadows": world.set_shadows(v); view.set_casters(_casters())
		"traffic_shadows": view.set_casters(_casters())
		"retro": world.retro = v; world.apply_lighting(); _apply_screen()
		"glow": world.glow = v; world.apply_lighting(); _apply_screen()
		"mirrors": world.mirrors = v; world._key = ""; world.apply_lighting()
		"sky": world._key = ""; world.apply_lighting()
		"contact": world.contact = v; world._key = ""; world.apply_lighting()
		"style": world.grit = v == "gritty"; world.apply_lighting(); _apply_screen()
		"minimap": hud._layout()
		"outline": world.set_outline(v); Game.fx.loose.set_over()
		"ink": world.set_ink(v / 100.0)
		"brightness", "contrast", "saturation": _apply_screen()
		_ when key in Settings.INKED: _apply_screen()
		_ when key in Settings.PAINTED: world.apply_lighting(); _apply_screen()
		"view": world.reach = 0.0; world._key = ""; world.apply_lighting(); world.set_ranges()
		"objects", "detail": world.set_ranges()
		"shade": world.apply_lighting()
		"blood": Game.blood.visible = v
		"sound": Bus.note.emit("Sound on" if v else "Sound off")
		"controls": Game.classic.aim = Vector2.INF; Game.classic.turret = 0.0; Bus.note.emit("Controls: mouse aim" if v == "standard" else "Controls: turn and walk")
		"pitch": if absf(rad_to_deg(pitch) - v) > 0.51: pitch = deg_to_rad(v)
		"camera": set_camera(v); Bus.note.emit("Camera: turns with you" if v == "follow" else ("Camera: tilted" if v == "tilt" else "Camera: from above"))
		"day_minutes", "real_time": world.set_clock(Settings.get_value("day_minutes"), Settings.get_value("real_time"))
		"time": world.animate_to(world.preset_hour(v), 1.5, true)
		"weather": if not world.weather.xmas: world.weather.set_preset(v)
		"event": celebrate(Seasons.chosen(str(world.package.manifest.get("country"))))
		"classic": Game.classic.set_enabled(v)
		"size": Game.resize(v / 100.0); view.view.set_size(Game.size)
		"lighting": world.set_lights(v); Game.indoors.paint(); Game.below.paint()
		"room_shadows": Game.indoors.paint(); Game.below.paint()
		"textures": world.mats.set_detail(); view.set_detail()
		"leaves": world._key = ""
		"traffic_radius":
			if Game.traffic and v == 0: Game.traffic.set_focus(0, 0, 0, 0); Game.traffic.reseed()
			Bus.note.emit(tr("Traffic simulated %d m around you") % v if v else "Traffic simulated on the whole map")
## Another festival, or none, from this moment on.
func celebrate(id: String) -> void:
	if id == world.weather.event or Game.sandbox.on: return
	var was := world.weather.xmas
	world.doy = world.date_for(id)
	if id == "xmas": world.weather.set_preset("cycle")
	elif was: world.weather.set_preset(Settings.get_value("weather"))
	world.set_event(id)
	Game.feast.begin(id)
	if was or id == "xmas": Game.magic.changed()
	world.apply_lighting()
	if id: Bus.banner.emit(tr(Seasons.LIST[id].name), "", "")
## Light shafts from a low sun, while it is in the picture or just outside.
func _rays() -> void:
	var s := world.sky
	var k := 0.0
	if s and s.visible and s.low_sun > 0.02 and world.glow and not world.retro and s.sun.dot(-camera.global_basis.z) > 0.3:
		var at := camera.unproject_position(camera.global_position + s.sun * 1000.0) / get_viewport().get_visible_rect().size
		k = s.low_sun * (1.0 - smoothstep(0.55, 1.1, at.distance_to(Vector2(0.5, 0.5))))
		(screen.material as ShaderMaterial).set_shader_parameter("sun_at", at)
	if k != _shine: _shine = k; (screen.material as ShaderMaterial).set_shader_parameter("rays", k)
var _shine := 0.0
## The ink look (Settings "inked", shaders/ink.gdshaderinc): black, two tones and red. On all the time, before the story pages, or in films (Settings "films");
## the trailers show the city as it is. "moves": while playing only what moves is drawn in ink, films are ink as a whole.
var _inked := false
## It turns to ink and back again, in the steps of the comic: before a page (paged, ComicPages), and with a film.
var paged := false
var turned := 0.0
## Shade, half tone and light by day; the shader makes the night out of them.
const INKS := {
	"pages": [Vector3(0.225, 0.19, 0.265), Vector3(0.53, 0.465, 0.475), Vector3(0.95, 0.915, 0.847)], "cold": [Vector3(0.14, 0.19, 0.30), Vector3(0.40, 0.49, 0.58), Vector3(0.89, 0.93, 0.96)],
	"sepia": [Vector3(0.25, 0.18, 0.12), Vector3(0.60, 0.47, 0.33), Vector3(0.96, 0.90, 0.76)], "grey": [Vector3(0.20, 0.20, 0.21), Vector3(0.48, 0.48, 0.49), Vector3(0.93, 0.93, 0.92)],
	"petrol": [Vector3(0.09, 0.21, 0.22), Vector3(0.34, 0.52, 0.50), Vector3(0.92, 0.93, 0.84)] }
## What red is drawn with.
const ACCENTS := {
	"red": [Vector3(0.40, 0.05, 0.05), Vector3(0.784, 0.094, 0.078), Vector3(0.95, 0.36, 0.20)], "amber": [Vector3(0.44, 0.22, 0.03), Vector3(0.90, 0.52, 0.09), Vector3(0.98, 0.76, 0.34)],
	"petrol": [Vector3(0.03, 0.24, 0.27), Vector3(0.07, 0.55, 0.58), Vector3(0.42, 0.82, 0.78)], "violet": [Vector3(0.24, 0.08, 0.36), Vector3(0.52, 0.20, 0.72), Vector3(0.80, 0.52, 0.92)],
	"none": [Vector3(0.40, 0.05, 0.05), Vector3(0.784, 0.094, 0.078), Vector3(0.95, 0.36, 0.20)] }
const TURN := 1.3                  # s
## Films in any city have the light of Nocturne: black houses, a sky like rust (Settings "films", World.dusk). It comes and goes
## like the ink. Trailers only with film.dark.
var _dim := 0.0
func _dusks(dt: float) -> void:
	var to := 1.0 if menu.painting() or Settings.get_value("films") == "dark" and Cinema.on and (not film.title or film.dark) and not film.homeward() else 0.0
	_dim = to if veil.off or Cinema.on and to > 0.0 and film.rising() else move_toward(_dim, to, dt / TURN)
	var k := snappedf(smoothstep(0.0, 1.0, _dim), 0.05)
	if k != world.dusk: world.dusk = k; world.apply_lighting()
func _inks(dt := 0.0) -> void:
	var look: String = Settings.get_value("inked")
	var to := 1.0 if paged or Settings.get_value("films") == "ink" and Cinema.on and not film.title and not film.homeward() else 0.0
	# A film that comes out of the dark is ink from its first picture on.
	turned = to if veil.off or Cinema.on and to > 0.0 and film.rising() else move_toward(turned, to, dt / TURN)
	_dusks(dt)
	var k: float = 0.0 if world.semantic else 1.0 if look == "always" or menu.inking() and look != "moves" or turned >= 1.0 else ComicPages.held(turned * TURN) / TURN
	if k != world.inked: _inked = k > 0.0; world.inked = k; world.apply_lighting(); _apply_screen()
	var moves := look == "moves" and k < 1.0 and not world.semantic and not (Cinema.on and (film.title and not film.drawn or film.homeward()))
	if moves != world.pen.visible: world.set_moving_ink(moves); Game.fx.loose.set_over(); _apply_screen()
	if not _inked and not moves: return
	# Nobody drew rings and arrows into the panels.
	if paged and k >= 1.0: _ring.visible = false; Game.fx.marker.visible = false; Game.fx.booth.halo.visible = false
	# The strokes lie on the ground: where it is, and which way each corner of the picture looks.
	var b := camera.global_basis
	var up := tan(deg_to_rad(camera.fov) / 2.0)
	var size := get_viewport().get_visible_rect().size
	var side := up * size.x / maxf(1.0, size.y)
	var at := camera.global_position
	for m: ShaderMaterial in pens():
		m.set_shader_parameter("ray_00", b * Vector3(-side, up, -1.0)); m.set_shader_parameter("ray_10", b * Vector3(side, up, -1.0))
		m.set_shader_parameter("ray_01", b * Vector3(-side, -up, -1.0)); m.set_shader_parameter("ray_11", b * Vector3(side, -up, -1.0))
		m.set_shader_parameter("eye", Vector3(fposmod(at.x, 1024.0), at.y - world.focus.y, fposmod(at.z, 1024.0)))
		m.set_shader_parameter("ink_beat", floorf((film.time if Cinema.on and film.title else fmod(Time.get_ticks_msec() / 1000.0, 600.0)) * (8.0 if Settings.get_value("flashes") else 2.0)))
	if moves:
		# Where the engine's curve will take what is drawn (world.gd, apply_lighting).
		var e := world.env
		var w := e.tonemap_white * 1.8
		var m: ShaderMaterial = world.pen.material_override
		m.set_shader_parameter("exposure", e.tonemap_exposure); m.set_shader_parameter("glowing", e.glow_enabled); m.set_shader_parameter("white", (w * (w + 0.0245786) - 0.000090537) / (w * (0.983729 * w + 0.432951) + 0.238081))
## All that draws with ink: over the whole picture, and over what moves.
func pens() -> Array[ShaderMaterial]: return [screen.material, world.pen.material_override]
func _casters() -> int: return (2 if Settings.get_value("traffic_shadows") else 1) if Settings.get_value("shadows") else 0
var _drained := 0.0                # of colour, at low health
var _drunk := 0.0
var _survey := 0.0                 # the view of the scanner
## Ink on what moves only: how it differs from the same settings over the whole picture.
const LIGHTER := { "ink_dark": 0.45, "ink_mid": 0.62, "ink_light": 0.74, "ink_hue": 2.0, "ink_hatch": 0.8 }
## What the player set for it.
func _dip(m: ShaderMaterial) -> void:
	for k: String in Settings.INKED: if Settings.INKED[k] is int: m.set_shader_parameter(k, Settings.get_value(k) / 100.0 * (0.35 if k == "ink_hue" else 1.0))
	m.set_shader_parameter("ink_tint", PackedVector3Array(INKS[Settings.get_value("ink_tint")]))
	m.set_shader_parameter("ink_accent", PackedVector3Array(ACCENTS[Settings.get_value("ink_accent")]))
	if Settings.get_value("ink_accent") == "none": m.set_shader_parameter("ink_red", 0.0)
	m.set_shader_parameter("ink_px", maxf(1.0, get_window().size.y / 800.0))
	m.set_shader_parameter("night", world.night)
func _apply_screen() -> void:
	screen.visible = not world.semantic and (world.glow or world.retro or Settings.get_value("contrast") != 100 or Settings.get_value("brightness") != 100 or Settings.get_value("saturation") != 100 or _drained > 0.0 or _survey > 0.0 or _drunk > 0.0 or _inked or world.deco_style() > 0)
	var m: ShaderMaterial = screen.material
	m.set_shader_parameter("ink", world.inked); m.set_shader_parameter("plate", float(world.deco_style()))
	for q in pens(): _dip(q)
	# Glow, which lifts everything, comes after this one; and beside a city in all its colours black cars and people are holes.
	var pen: ShaderMaterial = world.pen.material_override
	for k: String in LIGHTER: pen.set_shader_parameter(k, pen.get_shader_parameter(k) * LIGHTER[k])
	pen.set_shader_parameter("ink_px", maxf(1.0, get_window().size.y / 800.0) * get_viewport().scaling_3d_scale)
	RenderingServer.global_shader_parameter_set("wx_ink_ground", Settings.get_value("ink_ground") / 100.0)
	for k: String in ["brightness", "contrast", "saturation"]: m.set_shader_parameter(k, Settings.get_value(k) / 100.0)
	m.set_shader_parameter("drain", _drained); m.set_shader_parameter("survey", _survey)
	m.set_shader_parameter("drunk", _drunk); m.set_shader_parameter("sway", 1.0 if Settings.get_value("shake") else 0.0)
	m.set_shader_parameter("veil", 0.08 if world.compat else 0.05)
	m.set_shader_parameter("grade", 1.0 if world.glow else 0.0)
	m.set_shader_parameter("grit", 1.0 if world.grit else 0.0); m.set_shader_parameter("snow", world.weather.cover)
	m.set_shader_parameter("retro", 3.0 * maxf(1.0, get_window().content_scale_factor) if world.retro else 0.0)

func aim_on() -> bool: return Game.running and Settings.get_value("controls") == "standard" and not Game.touch and not pad.active
## On foot with the camera turning along, the mouse turns both; the crosshair stays straight ahead.
func mouse_turns() -> bool: return tilt and follow and aim_on() and (Game.player.mode == PlayerBody.FOOT or flying())
func flying() -> bool: return Game.player.car != null and Game.player.car.type == "heli"
## Somewhere else at once.
func snap_camera() -> void: _free = 0.0; _look = Vector2.ZERO; _camera(0.0)
func set_camera(mode: String) -> void:
	tilt = mode != "above"
	follow = mode == "follow"
	_turn_to = angle_difference(PI / 2.0, Game.player.yaw) if follow else 0.0
	touch.show_camera(mode)
## The crosshair's point on a level plane at chest height, map frame.
func _update_aim() -> void:
	var at := get_viewport().get_mouse_position()
	if mouse_turns(): at = get_viewport().get_visible_rect().size * Vector2(0.5, _cross)
	var from := camera.project_ray_origin(at)
	var dir := camera.project_ray_normal(at)
	var p := Game.player
	# From the air it lies on the ground below.
	var level := p.h + 1.0
	if p.aloft: level = maxf(Helis.top_below(p.x, p.y, p.h), 0.0) + 1.0
	var hit: Variant = Plane(Vector3.UP, level).intersects_ray(from, dir)
	if hit != null and Vector2(hit.x - p.x, -hit.z - p.y).length() < 150.0: _aim = Vector2(hit.x, -hit.z)
	elif tilt and not p.aloft: _aim = Vector2(p.x, p.y) + Vector2(dir.x, -dir.z).normalized() * 150.0          # at the horizon or the sky
	elif hit != null: _aim = Vector2(hit.x, -hit.z)
	# A helicopter is far above that plane: the crosshair on it means it.
	for c in Game.helis.aloft():
		var q := World.to_godot(c.x, c.y, c.h + 1.5)
		if not camera.is_position_behind(q) and camera.unproject_position(q).distance_to(at) < 60.0: _aim = Vector2(c.x, c.y)
	hud.cross = at
	var armed := Game.classic.on and (p.mode == PlayerBody.FOOT or p.car.type == "tank" or Game.weapons.current in Weapons.FROM_CAR)
	hud.cross_color = Color("ff6a5a") if armed else Color(1, 1, 1, 0.35 if p.mode == PlayerBody.CAR else 0.9)
func _keys() -> Intent:
	var k := Intent.new()
	k.up = Input.is_action_pressed("up"); k.down = Input.is_action_pressed("down"); k.left = Input.is_action_pressed("left"); k.right = Input.is_action_pressed("right")
	k.run = Input.is_action_pressed("run"); k.brake = Input.is_action_pressed("brake")
	k.lift = float(k.brake) - float(k.run)
	return k
## Turn mode, with the key held: they keep looking where they look, and the keys walk ahead, back and to the sides.
static func _sideways(k: Intent) -> Intent:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.swim or not Input.is_action_pressed("strafe"): return k
	k.move = Vector2(float(k.up) - float(k.down), float(k.left) - float(k.right)).normalized().rotated(p.yaw)
	k.up = false; k.down = false; k.left = false; k.right = false
	return k
func _aim_keys(k: Intent) -> Intent:
	var p := Game.player
	if p.mode != PlayerBody.FOOT and not flying(): return k
	var o := Intent.new()
	o.run = k.run; o.lift = k.lift
	if _aim != Vector2.INF and _aim.distance_to(Vector2(p.x, p.y)) > 0.3: o.face = (_aim - Vector2(p.x, p.y)).angle(); o.snap = true
	# Screen directions, wherever the crosshair is and however the camera is turned.
	o.move = Vector2(float(k.right) - float(k.left), float(k.up) - float(k.down)).normalized().rotated(cam_turn)
	if not aim_on() or flying() and not mouse_turns() and _aim.distance_to(Vector2(p.x, p.y)) < 6.0: o.face = o.move.angle() if o.move != Vector2.ZERO else NAN; o.snap = false
	return o
func _turret_toward(at: Vector2, dt: float) -> float:
	var c := Game.player.car
	var e := angle_difference(c.yaw + c.turret_yaw, (at - Vector2(c.x, c.y)).angle())
	return 0.0 if absf(e) < 0.02 else clampf(e / (1.6 * maxf(dt, 1e-3)), -1.0, 1.0)
## This frame's input from whatever is in use, and what it does to the weapons.
func _read_input(dt: float) -> Intent:
	var p := Game.player
	var k := Game.classic
	pad.view_turn = cam_turn; pad.orbit = tilt; touch.view_turn = cam_turn
	var from_pad := pad.read(p)
	from_pad = pad.ask(Game.story.asking, p, from_pad, dt)
	if from_pad and Game.touch: _disable_touch()          # until the screen is touched again
	Game.pad_active = pad.active
	for a in pad.pressed: _action(a)
	var std := aim_on()
	hud.cross = Vector2.INF
	var mouse := Input.MOUSE_MODE_VISIBLE
	if std and not menu.visible: mouse = Input.MOUSE_MODE_CAPTURED if mouse_turns() else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mouse: Input.mouse_mode = mouse
	var in_tank := p.car != null and p.car.type == "tank"
	k.aim = Vector2.INF
	k.turret = Input.get_axis("turret_right", "turret_left")
	if Input.is_action_pressed("fire"): k.fire()
	if from_pad:
		if pad.fire: k.fire()
		if in_tank: k.turret = _turret_toward(pad.aim, dt) if pad.aim != Vector2.INF else pad.turret
		return from_pad
	if Game.touch:
		if touch.firing: k.fire()
		if touch.turret != 0.0: k.turret = touch.turret
		var t := touch.read(p, dt)
		if t: return t
	var keys := _keys()
	if Settings.get_value("controls") != "standard": return _sideways(keys)
	if not std: return _aim_keys(keys)
	_update_aim()
	k.aim = _aim
	if _aim_firing: k.fire()       # held: the weapon's cooldown sets the rate
	if in_tank and k.turret == 0.0: k.turret = _turret_toward(_aim, dt)
	return _aim_keys(keys)

# ---------- vehicles ----------
func nearest_vehicle(reach := 2.2) -> CarBody:
	var p := Game.player
	var best: CarBody = null
	var list: Array = Game.parked.near(p.x, p.y, 20.0)
	if Game.traffic: list.append_array(Game.traffic.vehicles_near(p.x, p.y, 20.0))
	for c: CarBody in list:
		if c.wreck or c.burn > 0.0 or c.out > 0.0 or Trailers.is_trailer(c.type) or absf(c.h - p.h) > 2.5: continue
		var d := c.distance_to_point(p.x, p.y)
		if d < reach: reach = d; best = c
	return best
## E or the Use button: answer a ringing phone, else enter or leave a vehicle.
func use() -> void:
	if not Game.running or Game.classic.frozen() or Game.tumble.active or Game.boarding.active or Game.shutter.busy(): return
	if Game.story.asking: Game.story.choose(Game.story.asking.at); return
	if Game.jobs.state == "ringing" and Game.jobs.near_booth(): Game.story.pick_up(); return
	if Game.scanner.act(): return
	var p := Game.player
	if Game.indoors.on(): Game.indoors.use(); return
	if Game.below.use(): return
	if Game.below.on(): Bus.note.emit("Nothing here. Way out: the green signs."); return
	if Game.town.holds(): Game.town.use(); return
	if Game.lifts.on(): Game.lifts.use(); return
	if not p.aloft and Game.places.use(): return
	if Game.ride.on(): Game.ride.leave(); return
	if Game.session and Game.session.squad.riding >= 0: Game.session.squad.alight(); return
	if Game.session and Game.session.together.use(): return
	if p.mode == PlayerBody.FOOT:
		if Game.lifts.use(): return
		var seat := Game.session.squad.seat_near() if Game.session else -1
		if seat >= 0: Game.session.squad.get_in(seat); return
		var c := nearest_vehicle()
		if c == null and Game.crew.use(): return
		if c == null and _caravan(): return
		if c == null and Game.ride.near(): Game.ride.ask(Game.ride.near()); return
		if c == null and Game.sights.use(): return
		if c == null and Game.town.use(): return
		if c == null: Bus.note.emit("No vehicle within reach."); return
		if c.type == "heli": Bus.note.emit("Left stick flies. RT up, LT down." if pad.active else "Stick flies. Buttons go up and down." if Game.touch else "Space up, Shift down.")
		var from_traffic := c.is_simulated()
		if from_traffic: Game.traffic.remove_vehicle(c); c.out = 0.0
		var manned := from_traffic or c.rider == 1
		if manned and not c.is_two_wheeled(): c.rider = 1
		if not manned: Game.alarms.break_in(c)
		if Game.boarding.enter(c, manned, _get_in.bind(c, from_traffic)):
			coasting = coasting.filter(func(q: Dictionary) -> bool: return q.car != c)
			c.curb = false; c.used = true
			if from_traffic: c.settle(); Game.parked.add(c)
			return
		_get_in(c, from_traffic)
		return
	_get_out()
## The end of it: whoever was in there is gone, and the vehicle is the player's.
func _get_in(c: CarBody, from_traffic: bool) -> void:
	var p := Game.player
	if c.rider and c.is_two_wheeled(): c.rider = 0; Game.classic.unseat(c, Vector2.ZERO, Vector2.from_angle(atan2(c.y - p.y, c.x - p.x)) * 3.0)
	Game.parked.erase(c); c.rider = 0
	coasting = coasting.filter(func(q: Dictionary) -> bool: return q.car != c)    # still rolling: take it over moving
	c.out = 0.0; c.brake = 0; c.lights_off = false; c.used = true
	p.enter(c)
	if not c.is_two_wheeled() and not Boats.is_boat(c.type): Game.sound.play("door_shut", c.x, c.y, c.h + 1.0, -5.0)
	if not from_traffic and not c.type in ["bicycle", "scooter", "rowboat"]: Game.sound.play("starter", c.x, c.y, c.h + 1.0, -7.0, 1.0 if c.type == "car" else (1.4 if c.type == "motorcycle" else 0.75))
	Game.classic.entered(c, from_traffic)
func _get_out() -> void:
	var p := Game.player
	if p.aloft and p.car.burn <= 0.0 and p.h - Helis.top_below(p.x, p.y, p.h) > 1.5: Bus.note.emit("Land first."); return
	var up := p.aloft
	var vx := p.vx
	var vy := p.vy
	var sp := p.speed()
	if p.car.is_two_wheeled() and sp > BAIL_V:
		# Jumping off: the machine slides on by itself.
		Game.tumble.start(Vector2(vx, vy) * 0.8, Vector3(0, 0, 1.6), 0.9, 1.4)
		if sp > 8.0: Game.classic.hurt_player((sp - 8.0) * 2.5)
		return
	var under := p.soak
	var ph := p.h
	var c := p.exit(Game.left_hand, up)
	if c == null: Bus.note.emit("Too far from the shore." if Boats.is_boat(p.car.type) else "No room to get out here."); return
	c.lights_off = true; c.curb = false; c.loose = c.type not in ["tank", "heli"]
	if up:
		p.air = true; p.fall_top = p.h
		Game.helis.drop(c, Vector2(vx, vy))
		return
	Game.parked.add(c)
	if sp <= BAIL_V and under <= 0.0: Game.boarding.leave(c)
	if not c.is_two_wheeled() and not Boats.is_boat(c.type): Game.sound.play("door_open", c.x, c.y, c.h + 1.0, -5.0)
	if (sp > BAIL_V or under > 0.0) and c.type != "heli":
		var d := PlayerBody.new(Game.map, c.x, c.y, c.yaw)
		d.enter(c)
		d.wades = true; d.soak = under
		if under > 0.0: c.h = ph
		d.crash = Game.crash
		d.h = c.h; d.vx = vx; d.vy = vy
		coasting.append({ "driver": d, "car": c })
		if sp > 8.0: Game.classic.hurt_player((sp - 8.0) * 2.5)
## A caravan is a bed on wheels.
func _caravan() -> bool:
	var p := Game.player
	for c: CarBody in Game.parked.near(p.x, p.y, 8.0):
		if c.type != "caravan" or c.wreck or c.distance_to_point(p.x, p.y) > 1.6: continue
		Game.places._at = { "x": p.x, "y": p.y, "kind": "caravan", "id": "caravan" }
		Game.places._ask(tr("Caravan"), Game.places.beds(), tr("Somebody else's holiday. The bed is made."))
		return true
	return false
## Cars left at speed roll on with no one at the wheel, hit what is in the way and stop.
func _coast(dt: float) -> void:
	for q: Dictionary in coasting.duplicate():
		var d: PlayerBody = q.driver
		var c: CarBody = q.car
		if c.wreck or not Game.parked.has(c): coasting.erase(q); continue
		var near := Game.boxes_near(c.x, c.y, 25.0, c)
		var n := ceili(dt / 0.02)
		for i in n: d.update(dt / n, Intent.new(), near)
		c.brake = 0
		if Game.classic.on: for im in d.impacts: if im.ref: Game.classic.bump(im.ref, im.speed)
		Game.sound.impacts(d)
		d.impacts.clear()
		if Game.traffic and d.speed() > 4.0:
			for w: PedBody in Game.traffic.peds_near(c.x, c.y, 6.0):
				if c.distance_to_point(w.x + w.ox, w.y + w.oy) < 0.25: Game.classic.knockdown(w, w.x - d.vx, w.y - d.vy, false, d.speed() / 7.0)
		if d.soak > 0.0:
			if d.sunk(): Game.parked.erase(c); coasting.erase(q)
			continue
		if d.speed() < 0.2: c.v = 0.0; coasting.erase(q)
## A delivered car is driven into the garage: the player gets out and it fades away.
func _deliver(c: CarBody) -> void:
	var p := Game.player
	if p.car == c and p.exit(Game.left_hand) == null: p.stand(p.x, p.y, p.h, p.yaw)
	Game.parked.erase(c)
	c.lights_off = true; c.out = 0.01
	Game.fading.append(c)

func _car_fits(x: float, y: float, yaw: float, l: float, w: float, others: Array[CarBody]) -> float:
	var p := Game.player
	var m := Game.map
	var h0 := m.height(x, y, p.h, 1.0)
	if is_nan(h0) or absf(h0 - p.h) > 1.2: return NAN
	for i in 5:
		for j in 3:
			var q := Vector2(l * (i / 4.0 - 0.5), w * (j / 2.0 - 0.5)).rotated(yaw)
			var h := m.height(x + q.x, y + q.y, h0, 0.6)
			if is_nan(h) or absf(h - h0) > 0.35: return NAN
	if m.car_blocked(x, y, yaw, l + 0.4, w + 0.4, h0, 2.0): return NAN
	for o in others: if CarBody.push_apart(x, y, yaw, l + 0.8, w + 0.8, o): return NAN
	return h0
## A car next to the player, at the start and after every respawn: a level spot 3-11 m away,
## clear of everything, off the lanes where possible, lined up with the street.
func spawn_car_near() -> CarBody:
	var p := Game.player
	if p.mode != PlayerBody.FOOT: return null
	for i in range(Game.parked.size() - 1, -1, -1):
		var o := Game.parked.at(i)
		if o.starter and not o.used: Game.parked.erase(o)
	var type := "car" if Game.rng.randf() < 0.8 else "van"
	var car := Game.new_car(type, 0, 0, 0, 0, Game.CAR_COLORS[Game.rng.randi() % Game.CAR_COLORS.size()], -2000 - _car_seq)
	_car_seq += 1
	car.lights_off = true; car.loose = true; car.starter = true
	var others := Game.boxes_near(p.x, p.y, 24.0, null)
	for rule: Vector2i in [Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0)]:      # off the lanes, not straight ahead
		for r: float in [3.0, 4.0, 5.5, 7.0, 9.0, 11.0]:
			for k in 16:
				var a := k * TAU / 16
				if rule.y and absf(angle_difference(p.yaw, a)) < 1.0: continue
				var x := p.x + cos(a) * r
				var y := p.y + sin(a) * r
				var lane := Game.jobs.near_lane(x, y, 15.0)
				if rule.x and lane and Vector2(lane.x - x, lane.y - y).length() < 2.6: continue
				for yaw: float in ([lane.yaw, lane.yaw + PI] if lane else [p.yaw, p.yaw + PI / 2]):
					car.place(x, y, p.h, yaw)
					if car.distance_to_point(p.x, p.y) < 1.0: continue
					var h := _car_fits(x, y, yaw, car.L, car.W, others)
					if is_nan(h): continue
					car.place(x, y, h, yaw)
					Game.parked.add(car)
					return car
	return null

# ---------- frame ----------
var _balance := 0.0                # s until the next look at the files
func _process(delta: float) -> void:
	if wire: wire.poll(delta)
	if Balance.live():
		_balance -= delta
		if _balance <= 0.0:
			_balance = 1.0
			if Balance.look(): Bus.note.emit("New balance values.")
			if Rehearsal.look(): Bus.note.emit("New story texts.")
			var asked := Rehearsal.asked()
			if asked: Rehearsal.give(asked)
	# With others in the city it does not wait for anyone.
	var busy := away()
	if not Game.running or busy and Game.session == null: return
	Prof.start()
	if Cinema.on:
		film.tick(minf(0.1, delta))
		if Cinema.on: advance(minf(0.1, delta) * film.pace, film.keys); Prof.finish(); return
	var t0 := Time.get_ticks_usec()
	busy = busy or hud.chat.writing or console.writing
	hud.wheel.tick(delta, not busy and _arms_held(), pad.right() if pad.active else Vector2.ZERO)
	if hud.wheel.open: hud.wheel.pull(touch.pulled); _aim_firing = false
	touch.pulled = Vector2.ZERO
	var pace: float = Game.classic.pace() * hud.impact.pace() * hud.wheel.pace()
	advance(minf(0.1, delta) * (1.0 if Game.session else pace), Intent.new() if busy else null)      # nobody slows down the others
	frame_ms = (Time.get_ticks_usec() - t0) / 1000.0
	Prof.finish()
	_keep(delta)
## Busy with something that hides the city.
func away() -> bool: return menu.visible or app.visible or city.visible or paper.visible or photo.visible or pages.visible or veil.k > 0.6          # nobody drives in the dark
## The world saves itself: now and then, and when something was achieved. A story does not (SaveGame.by_hand).
func _keep(delta: float) -> void:
	_save_in -= delta
	if _save_in <= 0.0 or Game.save.due:
		_save_in = SAVE_EVERY
		if Game.save.head and not Game.save.head.get("picture"): Game.save.take_picture(get_viewport())
		Game.save.write(); Game.feats.store_later()

## One frame of the game. input: null reads the devices (tests pass their own).
func advance(dt: float, input: Intent) -> void:
	var p := Game.player
	var k := Game.classic
	Game.now += dt
	if Game.session: Game.session.update(dt)
	if input == null: input = _read_input(dt)
	if Game.boarding.active: Game.boarding.wants(input)
	if k.frozen() or menu.visible or Game.tumble.active or Game.boarding.active or Game.shutter.busy(): input = Intent.new()
	elif Game.race.holding() or Game.town.holds(): input = Intent.parked()
	elif Game.lifts.on(): input = Game.lifts.steer(input)
	else: input = Game.tipsy.sway(input)
	if p.car and Game.fuel.empty(p.car): input.up = false; if p.forward_speed() < 0.5: input.down = false
	p.before = Vector2(p.vx, p.vy)
	if p.car: p.car.rider = 2
	# Substeps keep collisions solid at low frame rates.
	var near := Game.boxes_near(p.x, p.y, 25.0, p.car)
	if p.mode == PlayerBody.FOOT: near = near.filter(func(c: CarBody) -> bool: return not (c.solid_only and c != Game.jobs.booth_box)) + Game.events.stalls_near(p.x, p.y, 12.0)
	else:
		if Game.feats.on("ghost"): near = near.filter(func(c: CarBody) -> bool: return c.rail or c.solid_only)
		near.append_array(Game.stunts.boxes(p.x, p.y))
	p.wet = world.weather.wet
	var seats := {}
	if p.car and not p.rides: seats[p.car] = p
	for u in k.police + k.others: if u.driver: seats[u.car] = u.driver
	for q in coasting: seats[q.car] = q.driver
	Game.crash.seats(seats)
	var steps := ceili(dt / 0.02)
	if Game.tumble.active or Game.boarding.active or Game.lifts.on(): pass
	else: for i in steps: p.update(dt / steps, input, near)
	Game.unstuck.update(dt, input)
	if p.held >= 0.5 and world.clock > _told: _told = world.clock + 45.0; Bus.note.emit("The map ends here. The rest is scenery.")
	Game.tumble.update(dt)
	Game.boarding.update(dt)
	_coast(dt)
	Prof.mark("player")
	Game.crash.update(dt)
	Game.damage.update(dt)
	world.snow_tracks.update(dt, world.mats)
	Prof.mark("collisions")
	if Game.traffic:
		var others: Array[CarBody] = []
		for u in k.police + k.others: if u.car: others.append(u.car)
		others.append_array(Game.events.bodies())
		if Game.trailers.on: others.append(Game.trailers.on)
		if Game.session: others.append_array(Game.session.others.bodies()); others.append_array(Game.session.shared.cars)
		Game.traffic.set_external(null if p.aloft or p.rides or Game.below.on() else p.body(), Game.parked, others)
		if not Game.paused: Game.traffic.step(dt)
		Game.ride.update(dt, input)
		for q: PedBody in Game.traffic.dodge(dt, null if p.rides >= Squad.SEAT or p.aloft and p.h - Helis.top_below(p.x, p.y, p.h) > 2.2 else p.car, p.vx, p.vy):
			# At speed the pedestrian is run over (classic mode: a crime); slower, the car stops.
			if p.speed() > 4.0:
				k.knockdown(q, q.x - p.vx, q.y - p.vy, false, p.speed() / 7.0)
				k.crime("knockdown", q.x, q.y)
				p.vx *= 0.85; p.vy *= 0.85
			else: k.nudge(q, Vector2(p.vx, p.vy)); p.vx *= 0.4; p.vy *= 0.4; p.bump = 0.0
		# They jump aside for the others' vehicles too; who gets run over is known where those are driven.
		if Game.session and Game.session.host:
			for o: Others.Peer in Game.session.others.shown():
				if o.car and o.car.type != "heli": Game.traffic.dodge(dt, o.car, o.v.x, o.v.y)
	Game.tumble.scooters()
	Game.habits.update(dt)
	Game.tipsy.update(dt)
	Game.tally.update(dt)
	Measure.update(dt)
	Prof.mark("traffic")
	Game.helis.update(dt)
	Game.boats.update(dt)
	Game.trailers.update(dt)
	Game.indoors.update(dt)
	Game.below.update(dt)
	Game.tunnels.update(dt)
	Prof.mark("boats, rooms, tunnels")
	k.update(dt)
	Prof.mark("police, fallen people")
	Game.sandbox.update(dt)
	Game.medics.update(dt)
	Game.blaze.update(dt)
	Game.brigade.update(dt)
	if p.mode == PlayerBody.CAR and Game.world.herbs: Game.world.herbs.drive(p.car, p.speed())
	Game.tumble.check_fall()
	var dark := false
	var broke: Array[Dictionary] = []
	for f: Dictionary in Game.map.take_fallen():
		Game.fx.topple(f); dark = dark or f.kind == "signal"
		if Game.session and Game.session.shared.is_told(f): continue
		Game.feats.note("props"); broke.append(f)
	if Game.session: Game.session.shared.broke(broke)
	if dark: view.view.build_signals(Game.map)
	Prof.mark("fire, medics, things")
	Game.fx.update(dt)
	Prof.mark("effects")
	Game.sound.impacts(p)
	Game.feats.update(dt)
	for im: Dictionary in p.impacts: Game.fx.crash(im, p)
	p.impacts.clear()
	Game.marks.update(dt)
	Game.cast.update(dt)
	Game.scanner.update(dt)
	Game.alarms.update(dt)
	if absf(Game.scanner.amount - _survey) > 0.001: _survey = Game.scanner.amount; _apply_screen()
	Game.jobs.update(dt)
	Game.places.update()
	Game.garages.update(dt); Game.malls.update(dt); Game.towing.update()
	Game.stunts.update(dt)
	Game.finds.update(dt)
	Game.cameras.update(dt)
	Game.posters.update(dt)
	Game.animals.update(dt)
	Game.feast.update(dt)
	Game.vans.update(dt)
	Game.sights.update(dt)
	Game.classic.record.update(dt)
	Game.classic.skills.update(dt)
	Game.events.update(dt)
	Game.fuel.update(dt, input)
	Game.crossings.update(dt)
	Game.town.update(dt)
	Game.lifts.update(dt)
	Game.news.update(dt)
	Prof.mark("jobs and town life")
	_rhythm -= dt
	if _rhythm <= 0.0 and Game.traffic: _rhythm = 3.0; Game.traffic.set_density(Rhythm.cars(), Rhythm.people())
	Game.route.update()
	Game.sound.update(dt, input, menu.visible)
	Game.radio.update(dt, menu.visible)
	Prof.mark("route and sound")
	p.landed = 0.0
	Game.blood.update(dt)
	if Settings.get_value("blood"): Game.blood.tyres(dt)
	for c: CarBody in Game.fading.duplicate():
		c.out += dt
		if c.out >= 1.2: Game.fading.erase(c)
	world.step(dt)
	Prof.mark("sky and city")
	_camera(dt)
	Prof.mark("camera and streaming")
	_draw_agents()
	Prof.mark("drawing traffic")
	Game.helis.draw(dt)
	Game.boats.draw(dt)
	Game.trailers.draw()
	if Game.now - _hud_at > 0.1 or Game.now < _hud_at:
		_hud_at = Game.now
		hud.refresh()
		_district_check()
		if Game.touch:
			var phone := Game.jobs.state == "ringing" and Game.jobs.near_booth()
			var car := p.mode == PlayerBody.CAR
			var door := not Game.places.here().is_empty() or Game.indoors.near() != ""
			touch.sync(car, "Exit" if car else ("Answer" if phone else "Enter"), car or phone or door or nearest_vehicle() != null or Game.ride.near() != 0 or Game.town.hidden() or Game.lifts.on() or Game.lifts.near() != null or not Game.town.near().is_empty() or not Game.sights.here().is_empty() or not Game.below.near().is_empty() or Game.below.on() and Game.below.can_board(), k.on, car and p.car.type == "tank", flying(), Duty.of(p.car) != "" or Game.duty.on() or Game.beat.on or Game.magic.on() and (not car or Magic.is_sleigh(p.car)))
	_arrow()
	Prof.mark("interface")

func _draw_agents() -> void:
	var p := Game.player
	var k := Game.classic
	var cars: Array[CarBody] = Game.fading.duplicate()
	var peds: Array[PedBody] = []
	for u in k.police + k.others:
		if u.car: cars.append(u.car)
		if u.officer: peds.append(u.officer)
	for d in k.torches + k.downed: peds.append(d.ped)
	for d in Game.sandbox.dummies: peds.append(d.ped)
	peds.append_array(Game.boarding.people())
	peds.append_array(Game.lifts.people())
	if Game.session: cars.append_array(Game.session.others.cars()); peds.append_array(Game.session.others.walkers()); cars.append_array(Game.session.shared.cars); peds.append_array(Game.session.shared.peds)
	if Game.trailers.on: cars.append(Game.trailers.on)
	cars.append_array(Game.below.cars())
	cars.append_array(Game.damage.bodies())
	if p.rides: pass
	elif p.mode == PlayerBody.CAR: cars.append(p.car)
	elif Game.tumble.active: peds.append(Game.tumble.ped)
	elif Game.town.hidden(): pass
	elif not k.frozen() and not (Cinema.on and film.alone): peds.append(p.ped)
	if Game.indoors.mall: peds = peds.filter(func(q: PedBody) -> bool: return Game.indoors.shows(q.h))
	view.view.set_rain(world.weather.rain)
	if view.view.has_method("set_held"): view.view.set_held(_inked and Cinema.on)       # not in libraries built before 1.5
	view.set_eye(get_viewport().get_camera_3d().global_position, world.air())
	view.set_frustum(get_viewport().get_camera_3d(), -world.sun.global_basis.z if world.sun.visible and world.sun.shadow_enabled else Vector3.ZERO)
	view.view.set_look(world.night, world.clock, world.semantic)
	var lamps := world.lights
	view.view.set_native(lamps.vehicles(), p.car if p.mode == PlayerBody.CAR else null)
	if not photo.visible: view.view.watch(Game.now, Vector3(p.x, p.y, p.h), Settings.get_value("replay"))
	view.view.update(Game.traffic, 1.0 if Game.paused or not Game.traffic else Game.traffic.alpha(), Game.parked, cars, peds)
	view.hide_empty()
	lamps.show_vehicles(view.view.lights())
	_ring.visible = not Cinema.on and p.mode == PlayerBody.FOOT and not world.semantic and not k.frozen() and not Game.tumble.active
	_ring.position = World.to_godot(p.x, p.y, p.h + 0.04)

func _camera(dt: float) -> void:
	if Cinema.on: peek.close(); film.frame(dt)
	else: follow_player(dt)
	_inks(dt)
## A film is over. After the first one the phone may say why it rings.
func _film_over() -> void:
	if not Game.running or film.title: return
	if film.has_meta("scene"): Game.cast.done(); return
	snap_camera()
	# The phone first, then what others wanted to say meanwhile.
	var d := hud.dialog
	var later: Array = ([d._cur] if d._cur else []) + d._queue.duplicate()
	d.clear()
	Game.jobs.announce(Settings.get_value("classic") and Game.classic.on)
	if later: d.say(later)
func follow_player(dt: float) -> void:
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	cam_h += ((52.0 + p.speed() * 0.6 if flying() else 46.0 + p.speed() * 1.7 if driving else 32.0) * zoom * (1.3 if Game.helis.hunter and Game.helis.hunter.saw else 1.0) - cam_h) * minf(1.0, dt * 1.5)
	# Look ahead in the direction of travel.
	var ahead := Vector2(clampf(p.vx * 0.7, -25, 25), clampf(p.vy * 0.7, -25, 25)) if driving else Vector2.ZERO
	_look += (ahead - _look) * minf(1.0, dt * 2.0)
	if Game.indoors.on(): cam_h = minf(cam_h, 24.0 * maxf(0.75, Game.size))
	elif Game.below.on(): cam_h = minf(cam_h, 30.0)          # not up through the city
	# On what the car turns round, or it would seem to turn round the middle all the same.
	_arm += (p.pivot() - _arm) * minf(1.0, dt * 3.0)
	var hold := Vector2(p.x, p.y) - Vector2.from_angle(p.yaw) * _arm
	var x := hold.x + _look.x
	var y := hold.y + _look.y
	var at := World.to_godot(x, y, p.h)
	_turn_camera(dt)
	if tilt:
		var a := pitch + _climb
		var back := Vector2.from_angle(cam_turn - PI / 2.0) * cos(a)
		# Flat: closer, tied to the player and not to the road ahead, and in front of what stands in the way.
		var flat := _flat()
		var far := cam_h * 0.987
		if flat > 0.0: far = _clear_way(a, far * lerpf(1.0, 0.45, flat)) if peek.shifts() else far * lerpf(1.0, 0.45, flat)
		_reach = far if flat == 0.0 else _reach + (far - _reach) * minf(1.0, dt * (12.0 if far < _reach else 1.5))
		var here := World.to_godot(hold.x, hold.y, p.h + 1.2 * Game.size)
		at = at.lerp(here, flat * 0.7)
		camera.look_at_from_position(at.lerp(here, flat) + Vector3(back.x, sin(a), -back.y) * _reach, at, Vector3.UP)
	else: camera.look_at_from_position(at + Vector3(0, cam_h, 0.01), at, Vector3.FORWARD)
	if world.plants: world.plants.show_player(World.to_godot(p.x, p.y, p.h + 0.8), true)
	if world.fronts: world.fronts.show_player(World.to_godot(p.x, p.y, p.h + 0.8), true, cam_h * 0.97 if tilt and Game.map.height(camera.position.x, -camera.position.z, 1e4) > camera.position.y else 0.0)
	var drunk := Game.tipsy.amount
	if hud.impact.low != _drained or drunk != _drunk: _drained = hud.impact.low; _drunk = drunk; _apply_screen()
	if drunk > 0.0 and Settings.get_value("shake"): camera.rotate_object_local(Vector3.BACK, Game.tipsy.lean() * 0.07 * drunk)
	var j := hud.comic.shake * cam_h / 40.0 if Settings.get_value("shake") else 0.0
	if j > 0.0: camera.position += Vector3(sin(Time.get_ticks_msec() * 0.071), 0.0, cos(Time.get_ticks_msec() * 0.053)) * j
	_rays()
	world.focus = at
	world.view_height = cam_h
	# Traffic and people are drawn only around the view, with a margin for their shadows.
	# From the air more of the ground is seen.
	var up := p.h - maxf(0.0, Helis.top_below(p.x, p.y, 0.0)) if p.aloft else 0.0
	var hh := (cam_h + up) * tan(deg_to_rad(camera.fov / 2.0))
	var s := get_viewport().get_visible_rect().size
	var r := Vector2(hh, hh * s.x / maxf(1.0, s.y)).length() * (2.0 if tilt else 1.0) + 25.0
	if tilt:
		# To the upper corners of the picture, further away the flatter the view.
		var low := pitch + _climb
		var half := deg_to_rad(camera.fov / 2.0)
		# With the horizon in the picture that is far too much: people end where nobody sees them any more.
		var slant := sin(low) / sin(maxf(low - half, 0.05))
		r = maxf(r, minf(Vector2(slant * cos(low - half) - cos(low), slant * sin(half) * s.x / maxf(1.0, s.y)).length() * (cam_h + up) + 25.0, 1000.0))
	r = minf(r, maxf(Settings.object_reach(), cam_h + up))
	view.view.set_cull(x, y, r)
	peek.update(camera.position, dt, cam_h)
	Game.tunnels.view(hh)
	var radius: int = Settings.get_value("traffic_radius")
	if Game.traffic and radius > 0: Game.traffic.set_focus(x, y, radius, r)
	world.sun.directional_shadow_max_distance = (minf((minf(cam_h, _reach * 1.02) + up) * 1.6 * maxf(1.0, 0.83 / sin(pitch)), 230.0) if tilt else (cam_h + up) * 1.1) + 25.0
	world.follow(dt)
	world.update_lights()

## Where the top of the screen points, and how steep the view has to be.
func _turn_camera(dt: float) -> void:
	var p := Game.player
	var on := tilt and follow
	# By hand: the right stick, a finger on the right half of the screen, or the keys.
	if hud.wheel.open: pad.look = 0.0; pad.tip = 0.0
	var by := -(pad.look * 2.8 * dt if pad.active else 0.0) - touch.turned.x * 0.006
	_tip((-pad.tip * 1.1 * dt if pad.active else 0.0) + touch.turned.y * 0.004 + (float(Input.is_action_pressed("tip_down")) - float(Input.is_action_pressed("tip_up"))) * 0.8 * dt if not menu.visible else 0.0)
	touch.turned = Vector2.ZERO
	_free = 1.6 if by != 0.0 else maxf(0.0, _free - dt)
	if not on:
		_turn_to = wrapf(_turn_to + by, -PI, PI) if tilt else 0.0
		cam_turn = lerp_angle(cam_turn, _turn_to, minf(1.0, dt * (25.0 if _free > 0.0 else 8.0))) if tilt and absf(angle_difference(cam_turn, _turn_to)) > 0.002 else _turn_to
	elif mouse_turns(): cam_turn = lerp_angle(cam_turn, _turn_to, minf(1.0, dt * 25.0))
	elif not Game.tumble.active and not Game.classic.frozen():
		var off := angle_difference(cam_turn + PI / 2.0, p.yaw)
		if _free > 0.0: cam_turn += by
		elif flying() and Settings.get_value("controls") == "standard":
			if p.speed() > 3.0: cam_turn += sin(off) * 1.2 * dt
		elif p.mode == PlayerBody.CAR and not (pad.active and p.speed() < 1.0): cam_turn += off * minf(1.0, dt * 2.5)
		elif Settings.get_value("controls") != "standard" and not Game.touch and not pad.active: cam_turn += off * minf(1.0, dt * 6.0)
		elif p.speed() > 0.3: cam_turn += sin(off) * 1.8 * dt        # a stick: swings round slowly, and not at all when walking toward the camera
		_turn_to = cam_turn
	if _pitched > 0.0:
		_pitched -= dt
		if _pitched <= 0.0: Settings.put("pitch", roundi(rad_to_deg(pitch)))
	cam_turn = wrapf(cam_turn, -PI, PI)
	hud.minimap.turn = cam_turn
	var up := tilt and peek.shifts()          # otherwise what is in the way opens
	var want := clampf(_over_roofs() - pitch, 0.0, STEEP - pitch) if up else 0.0
	_perch = 0.7 if want >= _climb - 0.02 and want > 0.0 else maxf(0.0, _perch - dt)
	if want < _climb and _perch > 0.0 and dt > 0.0: want = _climb
	if tilt and Game.below.on(): want = maxf(want, deg_to_rad(FLAT) - pitch)          # below ground there are walls all round
	_climb += (want - _climb) * minf(1.0, dt * (7.0 if want > _climb else 2.0)) if up else -_climb
## 0: from above, 1: over the shoulder.
func _flat() -> float: return smoothstep(FLAT, FLAT - 12.0, rad_to_deg(pitch))
## How far back the camera can go, up to `far`, before a house or a hill is between it and the player.
func _clear_way(a: float, far: float) -> float:
	var p := Game.player
	var from := p.h + 1.2 * Game.size
	if Game.map.height(p.x, p.y, 1e4) > p.h + 2.5: return minf(far, 9.0)
	var back := Vector2.from_angle(cam_turn - PI / 2.0)
	var d := 1.5
	while d < far * cos(a) + 1.0:
		for side: float in [-0.6, 0.6]:
			var q := Vector2(p.x, p.y) + back * d + back.orthogonal() * side
			if Game.map.height(q.x, q.y, 1e4) > from + d * tan(a) - 0.3: return maxf(CLOSE, (d - 1.2) / cos(a))
		d += 0.8
	return far
## The angle at which the player can be seen over the houses behind them.
func _over_roofs() -> float:
	var p := Game.player
	var from := p.h + 1.0
	var covered: float = Game.map.height(p.x, p.y, 1e4)
	if covered > p.h + 2.5: return 0.0          # under a roof or a bridge: rising would not help
	var back := Vector2.from_angle(cam_turn - PI / 2.0)
	var need := 0.0
	for side: float in [-1.2, 0.0, 1.2]:
		var d := 1.0
		while d < lerpf(cam_h * 0.55, CLOSE + 1.0, _flat()):
			var q := Vector2(p.x, p.y) + back * d + back.orthogonal() * side
			var top: float = Game.map.height(q.x, q.y, 1e4)
			if top > from: need = maxf(need, atan2(top + 0.5 - from, maxf(0.4, d - 0.7)))
			d += 1.0
	return need
func _district_check() -> void:
	var id := world.district_at(Game.player.x, Game.player.y)
	if id != _district_new: _district_new = id; _district_at = Game.now
	if id == _district or Game.now - _district_at < (0.0 if _district == -2 else 0.9): return
	_district = id
	var names := world.district_names(id)
	var whose: String = Game.turf.about(Vector2(Game.player.x, Game.player.y)) if Game.classic.on else ""
	if names: Bus.district.emit(names[0], " · ".join(names.slice(1) + ([whose] if whose else [])))
## Points from the screen edge to the job's target, the tank or the ringing booth.
func _arrow() -> void:
	var t := Game.jobs.target()
	var k := Game.classic
	if (t.is_empty() or t.booth) and k.tank_hint > 0.0 and k.tank: t = { "x": k.tank.x, "y": k.tank.y, "h": k.tank.h, "color": 0x9bb06a }
	if (t.is_empty() or t.get("booth", false)) and Game.route.marker != Vector2.INF: t = { "x": Game.route.marker.x, "y": Game.route.marker.y, "h": Game.player.h, "color": 0xff4fd8, "booth": false }
	hud.arrow = {}
	hud.tags.clear()
	var signs := Game.beat.tags()
	signs.append_array(Game.scanner.tags())
	if Game.session: signs.append_array(Game.session.others.tags())
	var job: Dictionary = Game.jobs.job
	if Game.jobs.state == "active" and job.steps and job.i < job.steps.size():
		# In a story `car` lists the kinds that will do, and the one that was chosen is the `target`.
		var step: Dictionary = job.steps[job.i]
		var it: Variant = step.get("target") if job.kind == "story" else step.get("car")
		var c: CarBody = it if it is CarBody else null
		if c and c != Game.player.car and not c.wreck: signs.append({ "pos": Vector3(c.x, c.y, c.h + c.H + 0.4), "lines": [Lang.vehicle("{Car}" if Lang.german() else "{car}", c.color, c.type).to_upper(), "%d m" % roundi(Vector2(c.x - Game.player.x, c.y - Game.player.y).length())], "color": Game.hex(t.get("color", 0xeaa53c)) })
	for q in signs:
		var top := World.to_godot(q.pos.x, q.pos.y, q.pos.z)
		if camera.is_position_behind(top): continue
		q.at = camera.unproject_position(top)
		if Rect2(Vector2.ZERO, hud.size).has_point(q.at): hud.tags.append(q)
	if t.is_empty() or t.has("hidden"): return
	var s := hud.size
	var at := World.to_godot(t.x, t.y, t.h + 1.0)
	var behind := camera.is_position_behind(at)
	var q := camera.unproject_position(at) / s * 2.0 - Vector2.ONE
	if behind: q = -q
	if not behind and absf(q.x) < 0.9 and absf(q.y) < 0.85: return
	var e := q / maxf(maxf(absf(q.x) / 0.9, absf(q.y) / 0.82), 1e-6)
	hud.arrow = { "at": (e * 0.5 + Vector2(0.5, 0.5)) * s, "angle": (q * s).angle(), "color": Game.hex(t.color), "text": "%d m" % roundi(Vector2(t.x - Game.player.x, t.y - Game.player.y).length()) }
