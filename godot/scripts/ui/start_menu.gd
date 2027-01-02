class_name StartMenu
extends Control
## The main menu and the game menu: a wet street at night (or the stopped game, out of focus),
## worn letters, brush strokes. Everything is laid out on a sheet of at least 440 x 270 units
## (304 wide when upright). Pages are lists of rows, made anew whenever something changes. Keyboard,
## mouse, touch and controller all move the same selection. Choices are kept (Settings).

signal play(path: String)            # a city that is not kept
signal play_world(id: String)
signal trailer(story: bool)
signal prologue()
signal open_party                  # let others into this city
signal join_party(lobby: int)
signal bench(mode: String)          # run, tune, costs: Benchmark

const TOWN := "musterstadt"

static var INK: Color:
	get: return Look.BONE
static var DIM: Color:
	get: return Look.DUST
static var OFF: Color:
	get: return Look.ASH
static var GOLD: Color:
	get: return Look.AMBER
static var FIRE: Color:
	get: return Look.RUST
static var RED: Color:
	get: return Look.RED
const PX := 9.0                    # letters, in units
const SONG := "res://assets/radio/techno"
## What cannot be changed; the rest is in Keys.
const SCENES: Array[String] = ["city", "night", "chase", "rain", "snow", "fire"]
## Said while it loads.
const TIPS: Array[String] = [
	"The police remember the car, not the driver. Cars can be swapped.",
	"A new jacket helps when they are looking for the old one.",
	"Out of sight for a while and the heat goes down. Tunnels are out of sight.",
	"Hold the button for the next weapon and all of them appear.",
	"A quick job pays more. So does one without a scratch.",
	"Hydrants put out burning cars. Park well.",
	"Ambulances and police cars come with work. So do taxis.",
	"Snow keeps your tracks for a while. Drive something with style.",
	"Achievements unlock cheats. Cheating has to be earned here.",
	"Trains keep to their timetable. That is how you know it is not real.",
	"The longer you rob a till, the more you get. The more you get, the more come.",
	"Speed cameras can be shot. They photograph that as well.",
	"Pedestrians film accidents. Be somewhere else.",
	"Photograph the sights. Someone pays for it.",
	"The handbrake is for corners.",
	"A flat roof that stairs lead to may have a helicopter on it.",
	"The tank is slow. Nobody has ever told it so.",
	"Safe houses save time. They also save you.",
	"Every street here exists. You were not there.",
	"Fire spreads over dry grass. Rain is on your side.",
	"Pressing the attack while running pushes. Standing still, it punches.",
	"Bicycles fit where police cars do not.",
	"The map shows shops, garages and people with work.",
	"The glass doors of a mall lead to other streets. The police know that too, but later.",
	"Boats lie at the shore of larger waters. You swim like a filing cabinet.",
]
const KEYS := {
	"KEYBOARD": [["MOUSE", "AIM, FIRE"], ["1 - 0", "CHOOSE WEAPON"], ["WHEEL", "ZOOM"], ["ALT WHEEL", "CAMERA ANGLE"], ["ALT ENTER", "FULL SCREEN"], ["ESC", "THIS MENU"]],
	"GAMEPAD": [["L STICK", "WALK, STEER"], ["R STICK", "TURN AND TILT THE CAMERA"], ["R STICK", "AIM, SEEN FROM ABOVE"], ["RT", "FIRE, THROTTLE"], ["LT", "WALK SIDEWAYS, BRAKE"], ["START", "THIS MENU"]],
	"TOUCH": [["LEFT", "STICK: WALK, STEER"], ["RIGHT", "DRAG: TURN AND TILT THE CAMERA"], ["ENTER", "ENTER, LEAVE, ANSWER"], ["FIRE", "FIRE"], ["ARMS", "NEXT WEAPON"], ["WORK", "TAXI, AMBULANCE ... : WORK"], ["JUMP", "JUMP, CLIMB A WALL"], ["3D", "TILTED, TURNING CAMERA"], ["MAP", "CITY MAP"], ["APP", "SCANNER"], ["+ -", "ZOOM"], ["MENU", "THIS MENU"]],
}

var maker := MapMaker.new()
var picker := MapPicker.new()
var _maps: Array[Dictionary] = []     # of the time that is chosen
var _era := Era.TODAY              # for a new world; only in developer mode another than today
var _era_map := ""                 # and the city there
var _page := "main"
var _rows: Array[Dictionary] = []
var _sel := 0
var _trail: Array = []             # the pages before this one: [page, selection]
var _scroll := 0.0
var _note := ""
var _note_color := RED
var _share := 0.0
var _busy_text := ""
var _stage := ""                    # the same as it is called in the code: Waiting has something to say about it
var _tip_at := 0.0
var _question := {}                # { text, yes }
var _half := 300
var _hills := false
var _device := "KEYBOARD"
var _t := 0.0
var _u := 3.0                      # interface pixels per unit
var _w := 304.0
var _h := 240.0
var _tops: Array[float] = []       # of the rows, on the sheet without scrolling
var _view := Rect2()               # where the rows are
var _press := Vector2.INF
var _dragged := false
var _sliding := false              # a gauge follows the finger
var _hold := 0                     # the button held down: -1 back, 1 on
var _held := 0.0                   # s until it goes on by itself
var _again := false                # it did
var _over_at := Vector2.INF        # the mouse
var _stick := false
var _place := LineEdit.new()
var _addr := LineEdit.new()          # where a new world begins
var _name := LineEdit.new()        # of a world
var _seed := LineEdit.new()
var _pool: Array[LineEdit] = [LineEdit.new(), LineEdit.new(), LineEdit.new(), LineEdit.new(), LineEdit.new()]     # for pages with fields of their own
var _puts: Array[Callable] = []    # what happens to their text
var _edits: Array[LineEdit] = [_place, _name, _seed, _addr]
var missions := MissionPages.new(self)
var party := false                 # the next world is opened for others
var _look_again := 0.0             # s until the page with the players is made anew
var _worlds: Array[Dictionary] = []
var _world := {}                   # the one looked at
var _picture: Texture2D
var _looks := {}                   # id of a world -> its picture
var _scene: Texture2D              # what one looks at while it loads
var _where := ""
var _tip := ""
var _last: Texture2D            # what the last world looked like
var _at_once := false              # play a city as soon as it is built, without a world
var _back := ColorRect.new()
var _sheet := Control.new()
var _logo := Control.new()
var _tube := ColorRect.new()
var _paint: ShaderMaterial          # of the title
var _music := AudioStreamPlayer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(maker)
	maker.progress.connect(func(t: String) -> void: _busy_text = tr(t); _stage = t)
	_edits.append_array(_pool)
	var parts: Array[Control] = [_back, _sheet, _logo]
	parts.append_array(_edits); parts.append(_ink); parts.append(_tube)
	for c in parts:
		add_child(c)
		if c is LineEdit: continue
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [[_back, "menu_back"], [_logo, "menu_logo"], [_tube, "menu_tube"], [_ink, "ink_wipe"]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % q[1])
		q[0].material = m
	(_back.material as ShaderMaterial).set_shader_parameter("street", load("res://assets/textures/menu_street.webp"))
	_sheet.draw.connect(_draw_sheet); _logo.draw.connect(_draw_logo)
	_paint = _logo.material; _ink.visible = false
	_edit(_place, "TOWN, ADDRESS OR LAT, LON", 80, _get_place)
	_edit(_name, "", 28, _name_done); _edit(_seed, "RANDOM", 24, func() -> void: pass); _edit(_addr, "ANYWHERE", 80, func() -> void: pass)
	_puts.resize(_pool.size())
	for i in _pool.size():
		_edit(_pool[i], "", 200, func() -> void: pass)
		_pool[i].text_changed.connect(func(t: String) -> void: if _puts[i].is_valid(): _puts[i].call(t))
	_name.focus_exited.connect(_name_done)
	_music.bus = "Master"; _music.volume_db = -14.0
	add_child(_music)
	add_child(picker)
	picker.left.connect(func() -> void: picker.close())
	picker.picked.connect(_picked)
	refresh_maps(); refresh_worlds()
	get_window().files_dropped.connect(func(f: PackedStringArray) -> void: if is_visible_in_tree() and not f.is_empty(): _open_file(f[0]))
	visibility_changed.connect(func() -> void: if not visible: _leave_edit(); picker.close(); _scene = null; _where = "")
	resized.connect(_layout)
	Settings.changed.connect(func(k: String) -> void: if k == "theme": _layout())
	_layout.call_deferred()
	_go("main")

func _edit(e: LineEdit, hint: String, most: int, done: Callable) -> void:
	e.placeholder_text = hint; e.max_length = most
	for n: String in ["normal", "focus", "read_only"]: e.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	e.caret_blink = true; e.visible = false
	e.text_submitted.connect(func(_s: String) -> void: e.release_focus(); done.call())
	e.focus_entered.connect(func() -> void: for i in _rows.size(): if _rows[i].get("edit") == e: _sel = i)
func _dress_edit(e: LineEdit) -> void:
	e.add_theme_font_override("font", Look.text()); e.add_theme_font_size_override("font_size", roundi(PX * _u * Look.k()))
	e.add_theme_color_override("font_color", GOLD); e.add_theme_color_override("font_placeholder_color", OFF); e.add_theme_color_override("caret_color", GOLD)
func _leave_edit() -> void: for e in _edits: if e.has_focus(): e.release_focus()

# ---------- pages ----------
func _field(label: String, e: LineEdit, tip := "") -> Dictionary: return { "k": "field", "label": label, "edit": e, "act": func() -> void: e.grab_focus(); e.edit(), "tip": tip, "off": false }
## One of the spare fields, showing a text that belongs elsewhere.
func field(i: int, label: String, now: String, put: Callable, tip := "", most := 200) -> Dictionary:
	var e := _pool[i]
	e.max_length = most
	if e.text != now: e.text = now
	e.placeholder_text = ""
	_puts[i] = put
	return _field(label, e, tip)
func _item(label: String, act: Callable, tip := "", off := false) -> Dictionary: return { "k": "item", "label": label, "act": act, "tip": tip, "off": off }
func _choice(label: String, key: String, options: Array, tip := "") -> Dictionary:
	var at := 0
	var now: Variant = Settings.get_value(key)
	if key == "classic" and Game.running: now = Game.classic.on
	for i in options.size(): if options[i][0] == now: at = i
	return { "k": "value", "label": label, "value": options[at][1], "tip": tip, "off": false, "step": func(by: int) -> void: Settings.put(key, options[posmod(at + by, options.size())][0]) }
## A gauge from Settings.RANGES: left and right move it, a click or a tap sets it.
func _slide(label: String, key: String, tip := "") -> Dictionary:
	var at: int = Settings.get_value(key)
	var span: Array = Settings.RANGES[key]
	var to := func(v: int) -> void: Settings.put(key, clampi(v, span[0], span[1]))
	var by_ := 2 if key == "paint_brightness" else 5 if key == "pitch" or key.begins_with("ink_") else 10
	return { "k": "value", "label": label, "value": ("%d°" if key == "pitch" else "%d %%") % at, "tip": tip, "off": false, "gauge": float(at - span[0]) / (span[1] - span[0]),
		"step": func(by: int) -> void: to.call(at + by * by_), "set": func(t: float) -> void: to.call(roundi(lerpf(span[0], span[1], t) / float(by_)) * by_) }
func _reset_look() -> void:
	for k: String in Settings.LOOK: Settings.put(k, Settings.LOOK[k])
	_build()
func _pace() -> String:
	var m: int = Settings.get_value("day_minutes")
	if m == 0: return "THE CLOCK STANDS STILL"
	if m == 1440: return "AS FAST AS THE REAL ONE, BUT NOT THE SAME TIME"
	if m == 24: return "1 SECOND IS 1 MINUTE IN THE GAME"
	return tr("1 SECOND IS %d MINUTES IN THE GAME" if m < 24 else "1 SECOND IS %d SECONDS IN THE GAME") % (24.0 / m if m < 24 else 1440.0 / m)
func _switch(label: String, key: String, tip := "") -> Dictionary: return _choice(label, key, [[false, "OFF"], [true, "ON"]], tip)
func _own(label: String, value: String, tip: String, step: Callable) -> Dictionary: return { "k": "value", "label": label, "value": value, "tip": tip, "off": false, "step": step }
func _fact(label: String, value: String, color := INK) -> Dictionary: return { "k": "fact", "label": label, "value": value, "color": color }
func _head(label: String) -> Dictionary: return { "k": "head", "label": label }
func _return() -> Dictionary: return _item("BACK", _go_back)

func _build() -> void:
	if _page in ["main", "party", "worlds"]: party = false        # whoever turned back wants to play alone
	_rows.clear()
	var r: Array[Dictionary] = []
	match _page:
		"main":
			if Game.running:
				var kept: bool = not Game.save.head.is_empty()
				r = [_item("RESUME", _resume, "" if kept else "THIS CITY IS NOT KEPT"), _item("STATUS", _go.bind("status"), "MONEY, CALLS, WHO LIKES YOU"), _item("STATISTICS", _go.bind("stats"), "DISTANCES, MONEY AND CRIMES IN THIS WORLD"), _achievements(), _item("OPTIONS", _go.bind("options")), _item("CONTROLS", _go.bind("keys")), _item("FIX ME", _fix_me, "STUCK? THE NEAREST FREE SPOT ON THE STREET. DIGNITY NOT INCLUDED")]
				r.insert(1, _item("PHOTO AND REPLAY", func() -> void: photo.emit(), "THE LAST 12 SECONDS, FROM ANY SIDE"))
				if Game.news.paper: r.insert(1, _item("NEWSPAPER", func() -> void: read.emit(), "WHAT YOU DID, ACCORDING TO OTHERS"))
				r.insert(-2, _feasts())
				r.insert(-2, _item("MISSIONS", _go.bind("missions"), "WRITE YOUR OWN AND PLAY THEM"))
				if _company() and not Game.sandbox.on: r.insert(1, _item("MULTIPLAYER", _go.bind("party"), tr("%d PLAYERS IN THIS CITY") % (Game.session.others.peers.size() + 1) if Game.session else "LET FRIENDS INTO THIS CITY, THROUGH STEAM"))
				if Game.sandbox.on: r.insert(1, _item("TEST SITE", _go.bind("sandbox"), "TOOLS, GRAVITY, MUSCLES, SLOW MOTION")); r[1].color = Look.GREEN
				var by_hand := Game.save.by_hand()
				if kept and not by_hand: r.insert(2, _item("SAVE A COPY", _copy_running, "THE WORLD SAVES ITSELF. A COPY IS A WAY BACK"))
				if by_hand: r.append(_item("QUIT TO TITLE", _ask.bind("LEAVE WITHOUT SAVING?", func() -> void: leave.emit()), tr("ONLY A SAFE HOUSE SAVES THE GAME. NOT SAVED: %d MIN") % Game.save.unsaved()))
				else: r.append(_item("SAVE AND QUIT", func() -> void: leave.emit()) if kept else _item("QUIT TO TITLE", _ask.bind("LEAVE THIS CITY?", func() -> void: leave.emit())))
			else:
				if _worlds:
					r = [_item("CONTINUE", func() -> void: play_world.emit(_worlds[0].id), tr("%s: DAY %d IN %s") % [_worlds[0].name, _worlds[0].day, _worlds[0].place]), _item("WORLDS", _go.bind("worlds"), tr("%d SAVED") % _worlds.size())]
				r.append_array([_item("NEW GAME", _new_game, "TUTORIAL, STORY OR SANDBOX", _maps.is_empty()), _feasts(), _item("MISSIONS", _go.bind("missions"), "WRITE YOUR OWN AND PLAY THEM"), _item("RAGDOLL TEST SITE", func() -> void: sandbox.emit(), "DUMMIES, TOOLS AND NO CONSEQUENCES", MapPackage.find(Sandbox.MAP) == ""), _achievements(), _item("OPTIONS", _go.bind("options")), _item("CONTROLS", _go.bind("keys")), _item("TRAILER", _go.bind("films"), "TWO OF THEM: THE CITY, AND THE STORY", not Showreel.possible()), _item("CREDITS", _go.bind("credits"))])
				if _company(): r.insert(2 if _worlds else 1, _item("MULTIPLAYER", _go.bind("party"), "ONE CITY, UP TO EIGHT PLAYERS, THROUGH STEAM"))
				r.append(_item("QUIT", func() -> void: get_tree().quit()))
		"worlds":
			for w in _worlds: r.append(_item(w.name, _look.bind(w), "")); r[-1].world = w
			r.append(_item("NEW GAME", _new_game)); r[-1].color = Look.GREEN
			r.append(_return())
		"world":
			var secs := int(_world.secs)
			r = [_item("PLAY", func() -> void: play_world.emit(_world.id)), _field("NAME", _name, "TYPE TO RENAME"),
				_item("COPY", func() -> void: _copied(SaveGame.copy(_world.id)), "A SECOND WORLD, THE SAME SO FAR"),
				_item("START OVER", _ask.bind("BACK TO DAY ONE?", func() -> void: SaveGame.reset(_world.id); _to_worlds(tr("%s STARTS ANEW") % _world.name)), "THE SAME CITY AND SEED, NOTHING DONE YET"),
				_item("DELETE", _ask.bind("DELETE THIS WORLD?", func() -> void: SaveGame.remove(_world.id); _to_worlds(tr("%s IS GONE") % _world.name)), "FOR GOOD. THE CITY'S MAP STAYS"),
				_return(), _head("SO FAR"), _fact("CITY", _world.place if not _world.has("era") else str(_world.place) + ", " + Era.of(_world.era).title()), _fact("MODE", _mode_name(_world.get("mode", "")) if _world.has("mode") else "EVERYTHING"), _fact("SIZE", _km(_world.half)), _fact("SEED", str(_world.seed)), _fact("DAY", str(_world.day)), _fact("PLAYED", "%d:%02d H" % [secs / 3600, secs / 60 % 60]),
				_fact("MONEY", Game.money_text(_world.money), Look.GREEN), _fact("MISSIONS", str(_world.missions)), _fact("ODD JOBS", str(_world.get("odd_jobs", 0))), _fact("LAST VISIT", Time.get_datetime_string_from_unix_time(int(_world.played) + Time.get_time_zone_from_system().bias * 60, true).left(16))]
			r[1].narrow = true
		"modes":
			r = [{ "k": "cards", "key": "mode", "cards": MODES.map(func(q: Array) -> Array: return q.duplicate()), "at": _mode, "tip": MODE_TIPS[_mode] if _mode != 1 or Game.feats.told else "SAVED IN YOUR SAFE HOUSE ONLY. NO CHEATS UNTIL YOU HAVE SEEN THE END ONCE", "off": false, "pick": func(i: int) -> void: _mode = posmod(i, MODES.size()) },
				_item("PLAY", _learn, "", MapPackage.find(TOWN) == "") if _mode == 0 else _item("CHOOSE A CITY", _new_world), _return()]
			r[1].color = Look.GREEN
		"create":
			var m := _map()
			_name.placeholder_text = str(m.get("title", "")).to_upper()
			r = [_field("NAME", _name), _item(tr("CITY: %s") % m.get("title", tr("NONE")), _go.bind("city"), tr("%s. CHOOSE ANOTHER OR BUILD ONE") % _km(m.get("half", 0.0))), _field("SEED", _seed, "THE SAME SEED, THE SAME START. WORDS WORK TOO"),
				_field("YOUR ADDRESS", _addr, "OPTIONAL: YOU START THERE, IN YOUR OWN SAFE HOUSE. LOOKED UP ON OPENSTREETMAP"),
				_item("POINT AT IT ON THE MAP", func() -> void: picker.open(_map()), "THE SAME, WITHOUT TYPING", m.get("lat", 0.0) == 0.0 and m.get("lon", 0.0) == 0.0),
				_own("MODE", MODES[_mode][1], MODES[_mode][2], func(_by: int) -> void: _mode = 3 - _mode),
				_item("CREATE", _create, "TIME, WEATHER AND CLASSIC MODE START AS IN OPTIONS", m.is_empty()), _return()]
			r[6].color = Look.GREEN
			if Settings.get_value("dev"):
				var e := Era.of(_era)
				r.insert(6, _own("ERA", e.title(), "EXPERIMENTAL. %s" % tr(e.about()) if _era else "IN WHICH TIME THE CITY LIES. FOR GOOD", _step_era))
		"city":
			for m in _maps:
				var q := _item(m.title, func() -> void: _choose(m.id); _go_back(), _km(m.half))
				q.mark = m.id == _map().id
				r.append(q)
			for c: Dictionary in MapMaker.cities():
				if _maps.any(func(m: Dictionary) -> bool: return m.title == c.title and m.half >= mini(int(c.half), MapMaker.max_half()) - 1.0): continue
				r.append(_item(c.title, _get_city.bind(c), "CAME WITH THE GAME. BUILT IN SECONDS, NO INTERNET")); r[-1].color = DIM
			r.append(_item("BUILD A NEW CITY", _go.bind("new"), "ANY PLACE ON OPENSTREETMAP")); r[-1].color = Look.GREEN
			r.append(_return())
		"new":
			var sizes := _sizes()
			r = [_item("CHOOSE ON THE MAP", _point, "MOVE THE MAP UNDER THE FRAME. THE FRAME IS THE CITY"), _field("PLACE", _place, "TYPE A NAME, THEN BUILD IT"),
				_own("SIZE", _km(_half), "LARGE AREAS TAKE MINUTES, ONCE", func(by: int) -> void: _half = sizes[posmod(sizes.find(_half) + by, sizes.size())]),
				_own("HILLS", "ON" if _hills else "OFF", "REAL ELEVATION", func(_by: int) -> void: _hills = not _hills),
				_item("BUILD IT", _get_place)]
			r[0].color = Look.GREEN
			r.append(field(0, "MAP SERVER", Settings.get_value("map_server"), func(t: String) -> void: Settings.put("map_server", t.strip_edges()), "LEAVE EMPTY UNLESS YOU RUN YOUR OWN. IF IT IS SILENT, OPENSTREETMAP'S PUBLIC ONES ARE ASKED"))
			_pool[0].placeholder_text = "AS PUBLISHED" if ProjectSettings.get_setting("felony/map_server", "") else "OPENSTREETMAP'S PUBLIC ONES"
			r.append(_item("OPEN A FILE", _pick_file, ".OSM, OVERPASS JSON OR .FMAP. DROPPING IT HERE WORKS TOO"))
			r.append(_return())
		"options":
			r = [_item("GAME", _go.bind("game"), "LANGUAGE, WEATHER, TRAFFIC, CAMERA, NAMES"), _item("GRAPHICS", _go.bind("graphics"), "QUALITY, WINDOW, STYLE, LIGHT"), _item("THEME", _go.bind("themes"), "OF THE MENUS, THE SCANNER AND THE DISPLAY"), _item("SOUND", _go.bind("sound"), "VOLUME, RADIO, MUSIC"),
				_item("CONTROLS", _go.bind("keys"), "WHICH KEY OR BUTTON DOES WHAT"), _item("SEEING AND READING", _go.bind("ease"), "SIZE OF TEXT, FLASHING LIGHTS, SHAKING")]
			if Game.running and Game.mode != "free": r.append(_item("FORGET MISSIONS", _ask.bind("START THE STORY OVER?", func() -> void: Game.story.forget(); _go_back(); _say("THE STORY BEGINS ANEW", GOLD)), "THE STORY STARTS FROM THE FIRST CALL"))
			r.append(_return())
		"stats": r = _stat_rows()
		"hard":
			var now := HARD.keys().filter(func(id: String) -> bool: return HARD[id].values() == [Settings.get_value("hard_damage"), Settings.get_value("hard_police"), Settings.get_value("hard_time")])
			var ids: Array = HARD.keys()
			var step := func(by: int) -> void:
				var l: Array = HARD[ids[posmod(ids.find(now[0]) + by, ids.size()) if now else 1]].values()
				Settings.put("hard_damage", l[0]); Settings.put("hard_police", l[1]); Settings.put("hard_time", l[2])
			r = [_own("HOW HARD", now[0] if now else "YOUR OWN", "SETS THE THREE BELOW", step),
				_slide("DAMAGE TO YOU", "hard_damage", "FISTS, BULLETS, FALLS, EXPLOSIONS"),
				_slide("POLICE", "hard_police", "HOW FAST THE STARS COME, AND HOW SLOWLY THEY GO"),
				_slide("TIME FOR JOBS", "hard_time", "MORE IS EASIER. FOR JOBS THAT START FROM NOW ON"), _return()]
			if Game.session: for q in r: if q.k == "value": q.off = true; q.tip = "IN COMPANY EVERYBODY PLAYS THE SAME"
		"game":
			r = [_choice("LANGUAGE", "language", [["auto", "AUTOMATIC"], ["en", "ENGLISH"], ["de", "DEUTSCH"]], "AUTOMATIC: AS THE SYSTEM"),
				_item("DIFFICULTY", _go.bind("hard"), "DAMAGE, POLICE, TIME"),
				_switch("CLASSIC MODE", "classic", "STORY, POLICE, WEAPONS AND A TANK"),
				_choice("TIME OF DAY", "time", [["dawn", "DAWN"], ["day", "DAY"], ["dusk", "DUSK"], ["night", "NIGHT"]]),
				_choice("LENGTH OF A DAY", "day_minutes", [[6, "6 MIN"], [12, "12 MIN"], [24, "24 MIN"], [48, "48 MIN"], [120, "2 H"], [240, "4 H"], [480, "8 H"], [1440, "24 H"], [0, "STOPPED"]], _pace()),
				_switch("REAL TIME", "real_time", "THE CLOCK OF YOUR DEVICE. SHOPS KEEP THEIR HOURS, SO DO YOU"),
				_choice("WEATHER", "weather", Weather.CHOICES),
				_choice("TRAFFIC", "traffic_radius", [[150, "150 M"], [250, "250 M"], [400, "400 M"], [600, "600 M"], [0, "ALL"]], "HOW FAR AROUND YOU THE CITY LIVES"),
				_choice("CAMERA", "camera", [["above", "FROM ABOVE"], ["tilt", "TILTED"], ["follow", "TURNING"]], "TURNING: TILTED, WITH YOUR VIEW AHEAD ALWAYS UP"),
				_slide("CAMERA ANGLE", "pitch", "OF THE TILTED CAMERA. LOWER: MORE HORIZON"),
				_choice("WHEN SOMETHING HIDES YOU", "peek", [["open", "IT OPENS"], ["shift", "CAMERA MOVES"]], "IT OPENS: A ROUND WINDOW, AS IN TREES. BELOW A ROOF AND FROM ABOVE ALWAYS"),
				_slide("RADIUS OF THE OPENING", "peek_size", "IN HOUSES AND IN TREES"),
				_item("COMPARE IN PICTURES", func() -> void: _find_device(); _go("cams"), "CAMERAS AND CONTROLS"),
				_choice("CARS AND PEOPLE", "size", [[100, "100 %"], [90, "90 %"], [80, "80 %"], [70, "70 %"], [60, "60 %"], [50, "50 %"]], "SMALLER: WIDER ROADS, MORE ROOM TO DRIVE"),
				_switch("FUEL", "fuel", tr("VEHICLES RUN DRY. FILLING STATIONS EARN SOMETHING") + (tr(". FROM THE NEXT START") if Game.running else "")),
				_choice("OPENING", "intro", [["both", "COMIC AND FILM"], ["comic", "COMIC"], ["film", "FILM"], ["none", "NONE"]], "BEFORE THE FIRST DAY OF A NEW WORLD"),
				_switch("MINIMAP", "minimap"),
				_switch("BLOOD", "blood"),
				_switch("ANIMATED MOVEMENTS", "clips", "WALKING, SITTING, TALKING, FIGHTING. OFF: CALCULATED, AS IT USED TO BE"),
				_choice("STORY SCENES", "scenes", [["comic", "COMIC"], ["film", "FILM"], ["dialog", "DIALOG BOX"]], "THE STORY AS A COMIC, ITS TALKS AS SHORT FILMS, OR ALL OF IT IN THE DIALOG BOX"),
				_switch("ROOMS BEHIND DOORS", "interiors", "SHOPS, OFFICES, WAREHOUSES. OFF: EVERYTHING IS SETTLED AT THE DOOR"),
				_choice("SHOP NAMES", "names", [["invented", "INVENTED"], ["real", "AS ON THE MAP"]], tr("OF SHOPS, BANKS AND OTHER FIRMS. STREETS AND SIGHTS ARE ALWAYS REAL") + (tr(". FROM THE NEXT START") if Game.running else "")),
				_return()]
			if not Settings.touch: r.insert(9, _choice("CONTROLS", "controls", [["standard", "MOUSE"], ["turn", "TURN"]], tr("MOUSE: FACE THE CROSSHAIR. TURN: A AND D TURN, W AND S WALK, %s HELD: SIDEWAYS") % Keys.label("strafe").to_upper()))
			if not Game.running: for q in r: if q.label in ["CLASSIC MODE", "TIME OF DAY", "WEATHER"]: q.tip = "FOR NEW WORLDS. SAVED ONES KEEP THEIR OWN"
			if Settings.get_value("real_time"): for q in r: if q.label in ["TIME OF DAY", "LENGTH OF A DAY"]: q.off = true; q.tip = "REAL TIME IS ON"
		"graphics": r = _graphics_rows()
		"feasts": r = _feast_rows()
		"party": r = _party_rows()
		"mate": r = _mate_rows()
		"works": r = _work_rows()
		"dev": r = _dev_rows()
		"bench": r = _bench_rows()
		"inks": r = _ink_rows()
		"tusche": r = _tusche_rows()
		"paint": r = _paint_rows()
		"sandbox": r = _sandbox_rows()
		"sound": r = [_choice("VOLUME", "volume", [[0, "0"], [25, "25"], [50, "50"], [80, "80"], [100, "100"]]), _switch("SOUND", "sound", "ALL OF IT"), _switch("CAR RADIO", "radio"), _switch("MENU MUSIC", "music"), _switch("CHASE MUSIC", "chase", "FROM TWO STARS ON, LOUDER WITH EACH. NOT WHILE THE CAR RADIO PLAYS"),
			_head("SOUND EFFECTS"), _switch("ALL EFFECTS", "effects", "OFF: ONLY RADIO, MUSIC AND THE MENU"), _switch("ECHO", "echo", "IN TUNNELS, STATIONS AND LARGE ROOMS"), _switch("MUFFLED SOUND", "muffle", "THE STREET FROM INDOORS, EVERYTHING UNDER WATER"),
			_switch("PASSING CARS", "passing", "HIGHER WHEN THEY COME, LOWER WHEN THEY LEAVE, AND THE AIR THEY MOVE"), _return()]
		"first": r = _first_rows()
		"themes": r = _theme_rows()
		"cams": r = _camera_rows()
		"ctl": r = _control_rows()
		"ease":
			var share := func(l: Array) -> Array: return l.map(func(v: Variant) -> Array: return [v, "%d %%" % (roundi(v * 100.0) if v is float else v)])
			r = [_choice("SIZE OF TEXT", "text_size", share.call(Settings.CHOICES.text_size), "WHAT PEOPLE SAY, MESSAGES, ORDERS"),
				_choice("SIZE OF THE INTERFACE", "ui_scale", share.call(Settings.CHOICES.ui_scale), "MAP, WEAPONS, MONEY AND ALL THE REST IN THE GAME"),
				_choice("COLOURS YOU SEE", "eyes", [["all", "ALL"], ["protan", "NO RED"], ["deutan", "NO GREEN"], ["tritan", "NO BLUE"]], "MOVES COLOURS THAT LOOK ALIKE APART: PICTURE, MAP AND MENUS"),
				_slide("STRENGTH", "eyes_much", "OF THE COLOURS MOVED APART"),
				_switch("FLASHING LIGHTS", "flashes", "OFF: SIRENS SHINE STEADILY, NO MUZZLE FLASH, NOTHING FLICKERS"),
				_switch("WEIGHT OF BLOWS", "impact", "A SHORT HALT WHEN SOMETHING HITS, SLOW MOTION FOR THE LAST ONE, NO COLOUR AT LOW HEALTH"),
				_switch("RUMBLE", "rumble", "CONTROLLERS AND PHONES"),
				_switch("SHAKING CAMERA", "shake", "WHEN SOMETHING BLOWS UP"),
				_switch("COMIC EFFECTS", "comic", "POW! INK, BIG WORDS AND A SHAKY CAMERA"),
				_switch("BLOOD", "blood"), _return()]
		"look": r = [_slide("SUN AND SHADE", "shade", "HOW MUCH DARKER SHADE IS THAN SUNLIGHT, BY DAY"), _slide("CONTRAST", "contrast", "OF THE WHOLE PICTURE"), _slide("SATURATION", "saturation", "0 %: BLACK AND WHITE"), _slide("BRIGHTNESS", "brightness", "FOR SCREENS THAT SWALLOW THE NIGHT"),
			_item("AS IT WAS", func() -> void: _reset_look(), "BACK TO THE DEFAULTS"), _return()]
		"status": r = _status_rows()
		"feats": r = _feat_rows()
		"cheats": r = _cheat_rows()
		"keys": r = _key_rows()
		"films":
			r = [_item("THE CITY", func() -> void: trailer.emit(false), "76 SECONDS. ESC ENDS IT"), _item("THE STORY", func() -> void: trailer.emit(true), "88 SECONDS. ESC ENDS IT"), _item("PROLOGUE", func() -> void: prologue.emit(), "THE COMIC BEFORE THE FIRST DAY"), _return()]
		"credits":
			for s: String in ["FELONY ATLAS", "", "MAP DATA", "(C) OPENSTREETMAP CONTRIBUTORS", "OPEN DATABASE LICENSE", "OPENSTREETMAP.ORG/COPYRIGHT", "", "ELEVATION", "TERRAIN TILES, AWS OPEN DATA", "", "ENGINE", "GODOT", "", "LETTERS", "BEBAS NEUE, DHARMA TYPE", "OSWALD, BANGERS, VERNON ADAMS", "LEAGUE GOTHIC, THE LEAGUE OF MOVEABLE TYPE", "BARLOW CONDENSED, THE BARLOW PROJECT", "JETBRAINS MONO, JETBRAINS", "ARCHIVO, OMNIBUS-TYPE", "SIL OPEN FONT LICENSE", "", "STEPS OF PEOPLE", "UNIVERSAL ANIMATION LIBRARY, QUATERNIUS", "HUMAN BASE MESHES, BLENDER STUDIO, DAN ULRICH", "SHAPES OF HEADS, MAKEHUMAN COMMUNITY", "", "SOUND, MUSIC AND VOICES", "SYNTHESISED", "", "NO CARTOGRAPHERS WERE HARMED"]:
				r.append({ "k": "text", "label": s, "color": GOLD if s in ["FELONY ATLAS", "MAP DATA", "ELEVATION", "ENGINE", "LETTERS", "STEPS OF PEOPLE", "SOUND, MUSIC AND VOICES"] else INK })
		"crash": r = _crash_rows()
		"ask": r = [_item("NO", _go_back), _item("YES", _question.yes)]
		"load": if maker.busy: r = [_item("CANCEL", maker.cancel)]
		"missions", "mission", "step": r = missions.rows(_page)
	for q in r:
		if q.k == "cards": for c: Array in q.cards: c[1] = tr(c[1]); c[2] = tr(c[2])
		for k: String in ["label", "value", "tip"]: if q.get(k) is String and q[k]: q[k] = tr(q[k])
	_rows = r
	_sel = clampi(_sel, 0, maxi(0, _rows.size() - 1))
	if _rows and not _can(_sel): _step(1)
	_place_rows()
## Asked once, before the first game: what one would otherwise look for in the options.
func ask_first() -> void:
	_find_device(); _asking = true
	_root("first")
func _find_device() -> void: _device = "TOUCH" if Settings.touch or Game.touch else ("GAMEPAD" if Input.get_connected_joypads() else "KEYBOARD")
func _first_rows() -> Array[Dictionary]:
	var r: Array[Dictionary] = [_choice("LANGUAGE", "language", [["auto", "AUTOMATIC"], ["en", "ENGLISH"], ["de", "DEUTSCH"]], "AUTOMATIC: AS THE SYSTEM"),
		_slide("BRIGHTNESS", "brightness", "UNTIL THE FIRST CAR IS HARD TO SEE AND THE SECOND IS NOT"), { "k": "dark" },
		_choice("SIZE OF TEXT", "text_size", Settings.CHOICES.text_size.map(func(v: int) -> Array: return [v, "%d %%" % v]), "WHAT PEOPLE SAY, MESSAGES, ORDERS"), { "k": "sample" }]
	r.append(_next("themes"))
	return r
func _theme_rows() -> Array[Dictionary]:
	var now: String = Settings.get_value("theme")
	return [_cards("theme", Look.ORDER.map(func(id: String) -> Array: return [id, Look.NAMES[id], "", "theme_" + id]), tr(Look.ABOUT[now])), _next("cams") if _asking else _return()]
var _asking := false               # these are the questions of the first start, not a look from the options
func _next(page: String) -> Dictionary: var q := _item("NEXT", _go.bind(page)); q.color = Look.GREEN; return q
func _ready_row() -> Dictionary: var q := _item("READY", _answered, "ALL OF THIS IS IN THE OPTIONS AS WELL"); q.color = Look.GREEN; return q
func _keys_row() -> Dictionary: return _item({ "KEYBOARD": "ALL KEYS", "GAMEPAD": "ALL BUTTONS", "TOUCH": "WHAT THE BUTTONS DO" }[_device], _go.bind("keys"), "TO LOOK AT" if _device == "TOUCH" else "TO LOOK AT OR TO CHANGE")
## Pictures to choose from, side by side. options: [value, name, what it is like, picture].
func _cards(key: String, options: Array, tip: String) -> Dictionary:
	var at := 0
	for i in options.size(): if options[i][0] == Settings.get_value(key): at = i
	return { "k": "cards", "key": key, "cards": options, "at": at, "tip": tip, "off": false, "pick": func(i: int) -> void: Settings.put(key, options[posmod(i, options.size())][0]) }
func _camera_rows() -> Array[Dictionary]:
	var how: String = { "KEYBOARD": tr("IN THE GAME: %s TILTS IT, %s MAKES IT TURN WITH YOU") % [Signs.key("tilt"), Signs.key("follow")], "GAMEPAD": tr("IN THE GAME: %s CHANGES IT") % Signs.pad(JOY_BUTTON_DPAD_RIGHT), "TOUCH": tr("IN THE GAME: THE BUTTON 3D CHANGES IT") }[_device]
	var r: Array[Dictionary] = [_cards("camera", [["above", "FROM ABOVE", "LIKE A MAP. THE SAME VIEW IN ALL DIRECTIONS. NORTH IS UP", "above"], ["tilt", "TILTED", "HOUSES HAVE FRONTS, AND YOU SEE FURTHER AHEAD. NORTH IS UP", "tilt"], ["follow", "TURNING", "TILTED, AND BEHIND YOU. WHERE YOU ARE HEADING IS UP", "follow"]], how)]
	if _device == "TOUCH": r.append(_keys_row())
	else: r.append(_next("ctl"))
	if not _asking: r.append(_return())
	elif _device == "TOUCH": r.append(_ready_row())
	return r
func _control_rows() -> Array[Dictionary]:
	var tip := "A CONTROLLER NEEDS NO CHOICE. THIS IS FOR KEYBOARD AND MOUSE" if _device == "GAMEPAD" else "WITH THE TURNING CAMERA THE MOUSE TURNS THE VIEW AS WELL" if Settings.get_value("camera") == "follow" and Settings.get_value("controls") == "standard" else "THIS IS FOR WALKING. CARS ARE STEERED THE SAME WAY IN BOTH"
	return [_cards("controls", [["standard", "MOUSE", "YOU LOOK AT THE CROSSHAIR. THE KEYS WALK UP, DOWN, LEFT AND RIGHT ON THE SCREEN, SO YOU CAN BACK OFF AND STILL AIM", "foot"],
		["turn", "TURN", tr("%s AND %s TURN YOU, %s WALKS WHERE YOU LOOK. SHOTS GO THERE TOO. HOLD %s TO WALK SIDEWAYS. NO AIMING BY MOUSE") % [Signs.key("left"), Signs.key("right"), Signs.key("up"), Signs.key("strafe")], "foot"]], tip), _keys_row(), _ready_row() if _asking else _return()]
## The last game did not end properly: what to do with the report. Nothing leaves this computer by itself.
var _report := ""
func ask_crash() -> void: _report = BlackBox.last; _root("crash")
func _problem() -> void: _report = BlackBox.now(); _go("crash")
func _crash_rows() -> Array[Dictionary]:
	var text := func(s: String, c := INK) -> Dictionary: return { "k": "text", "label": s, "color": c }
	var r: Array[Dictionary] = []
	if _report == BlackBox.last: r.append(text.call("LAST TIME THE GAME DID NOT END PROPERLY.", GOLD))
	r.append_array([text.call("THERE IS A REPORT NOW: THIS MACHINE, THE GAME, AND THE LOG."), text.call("IT HAS NOT BEEN SENT TO ANYONE."), text.call("")])
	if ProjectSettings.get_setting("felony/report_page", ""): r.append(_item("OPEN A REPORT ON GITHUB", func() -> void: OS.shell_open(BlackBox.form(_report)); _say("IN THE BROWSER. NOTHING IS SENT BEFORE YOU PRESS THE BUTTON THERE", Look.GREEN), "FILLED IN, TO READ AND CHANGE. PUBLIC, AND IT TAKES AN ACCOUNT"))
	r.append(_item("COPY AS TEXT", func() -> void: DisplayServer.clipboard_set(BlackBox._read(_report)); _say("COPIED. PASTE IT ANYWHERE", Look.GREEN)))
	if not OS.has_feature("mobile"): r.append(_item("READ IT", func() -> void: OS.shell_open(ProjectSettings.globalize_path(_report)), "AS A TEXT FILE"))
	r.append(_item("CARRY ON", func() -> void: if _trail: _go_back() else: _root()))
	return r
func _answered() -> void: 
	_asking = false; Settings.put("setup", true); _beep("menu_ok")
	if BlackBox.last: ask_crash()
	else: _root()
## Pixels of a line of dialog.
func _sample_px() -> int: return Settings.letters(16)
## Three parked cars at night, as dark as the game would draw them (brightness in shaders/screen.gdshader).
func _draw_dark(r: Rect2) -> void:
	_sheet.draw_rect(r, Color.BLACK)
	for i in 3:
		var v := pow([0.028, 0.085, 0.24][i], 100.0 / Settings.get_value("brightness"))
		var c := Color(v, v, v * 1.15)
		var m := Vector2(r.position.x + r.size.x * (i + 0.5) / 3.0, r.end.y - 7.0)
		_sheet.draw_colored_polygon(PackedVector2Array([m + Vector2(-26, 0), m + Vector2(-26, -8), m + Vector2(-14, -9.5), m + Vector2(-8, -17), m + Vector2(8, -17), m + Vector2(15, -9.5), m + Vector2(26, -7), m + Vector2(26, 0)]), c)
		for x: float in [-15.0, 15.0]: _sheet.draw_circle(m + Vector2(x, 0), 4.6, Color.BLACK); _sheet.draw_circle(m + Vector2(x, 0), 3.4, c)
## The test site's knobs (scripts/game/sandbox.gd).
func _sandbox_rows() -> Array[Dictionary]:
	var s := Game.sandbox
	var knob := func(label: String, key: String, options: Array, tip := "") -> Dictionary:
		var at := 0
		for i in options.size(): if options[i][0] == s.v[key]: at = i
		return _own(label, options[at][1], tip, func(by: int) -> void: s.put(key, options[posmod(at + by, options.size())][0]))
	var share := func(l: Array) -> Array: return l.map(func(q: int) -> Array: return [q, "%d %%" % q])
	var tools: Array = Sandbox.TOOLS.keys()
	return [_item("EVERYONE BACK ON THEIR FEET", func() -> void: s.place(); _resume()),
		_own("TOOL", Sandbox.TOOLS[s.tool], "GRAB: HOLD FIRE AND CARRY SOMEONE OR A BOX AROUND. LET GO TO THROW", func(by: int) -> void: s.tool = tools[posmod(tools.find(s.tool) + by, tools.size())]),
		knob.call("SHOVE", "shove", [0.5, 1.0, 1.5, 2.0, 3.0, 5.0, 8.0].map(func(q: float) -> Array: return [q, "%s M/S" % q]), "UP TO ABOUT 1.5 M/S MOST CATCH THEMSELVES"),
		knob.call("CAR", "car", [5, 10, 15, 30, 50, 70, 100].map(func(q: int) -> Array: return [q, "%d KM/H" % q])),
		knob.call("DUMMIES", "dummies", [1, 4, 9, 16, 25].map(func(q: int) -> Array: return [q, str(q)])),
		knob.call("BOXES", "boxes", [[true, "ON"], [false, "OFF"]], "A STACK, A WALL, AND A FEW TO FALL OVER"),
		knob.call("WALKERS", "walkers", [[true, "ON"], [false, "OFF"]], "IN GREEN: ANIMATED STEPS. IN GREY: CALCULATED ONES"),
		knob.call("MOVEMENTS", "deeds", [[true, "ON"], [false, "OFF"]], "THE DUMMIES SHOW EVERYTHING THEY CAN, ONE AFTER THE OTHER"),
		knob.call("GET UP AGAIN", "again", [[0, "NEVER"], [1, "1 S"], [2, "2 S"], [4, "4 S"], [10, "10 S"]], "AFTER LYING STILL FOR SO LONG"),
		_head("BODY"),
		knob.call("BALANCE", "balance", share.call([0, 50, 100, 200]), "HOW QUICKLY A FOOT GOES WHERE IT IS NEEDED. 0 %: NOT AT ALL"),
		knob.call("MUSCLES", "muscle", share.call([25, 50, 100, 200]), "HOW FIRMLY THEY HOLD THEMSELVES WHILE STAGGERING"),
		knob.call("JOINT LIMITS", "joints", [[true, "ON"], [false, "OFF"]], "OFF: KNEES BEND ANY WAY, AS THEY USED TO"),
		knob.call("WEIGHT", "weight", [[true, "REAL"], [false, "EVEN"]], "EVEN: A HAND WEIGHS AS MUCH AS A HIP"),
		_head("WORLD"),
		knob.call("GRAVITY", "gravity", [[17, "MOON"], [38, "MARS"], [100, "EARTH"], [250, "JUPITER"]], "FOR BODIES ONLY"),
		knob.call("SPEED", "slow", share.call([100, 50, 25, 10])),
		knob.call("SKELETON", "bones", [[false, "OFF"], [true, "ON"]], "JOINTS, WEIGHT, AND THE CIRCLE WHERE IT WOULD COME TO REST"),
		_item("AS IT WAS", func() -> void: s.v = Sandbox.USUAL.duplicate(); s.tuned(); s.place(); _build(), "BACK TO THE DEFAULTS"), _return()]
func _graphics_rows() -> Array[Dictionary]:
	var plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var sets := Graphics.PRESETS.keys()
	var now := Graphics.preset()
	var r: Array[Dictionary] = [_own("QUALITY", { "low": "LOW", "medium": "MEDIUM", "high": "HIGH", "ultra": "ULTRA" }.get(now, "YOUR OWN"), "SETS WHAT COSTS TIME, FURTHER DOWN. RAIN AND SNOW STAY AS THEY ARE",
		func(by: int) -> void: Graphics.choose(sets[posmod(sets.find(now) + by, sets.size())] if now else ("medium" if by > 0 else "low")))]
	var here := Game.running or not Benchmark.possible()
	r.append_array([_item("FIND THE BEST SETTINGS", func() -> void: bench.emit("tune"), "FROM THE TITLE SCREEN ONLY" if here else "TRIES THEM OUT ON THIS MACHINE FOR A MINUTE OR TWO. YOU DECIDE AFTERWARDS", here),
		_item("BENCHMARK", func() -> void: bench.emit("run"), "FROM THE TITLE SCREEN ONLY" if here else "FIVE VIEWS OF THE CITY WITH THE SETTINGS AS THEY ARE", here)])
	r.append(_head("SCREEN"))
	if not OS.has_feature("mobile"): r.append(_switch("FULL SCREEN", "fullscreen", "ALSO ALT + ENTER"))
	r.append_array([_switch("VSYNC", "vsync", "OFF: MORE FRAMES, SOME OF THEM TORN"),
		_choice("FRAME LIMIT", "fps", Settings.CHOICES.fps.map(func(n: int) -> Array: return [n, "%d" % n if n else "NO LIMIT"]), "FEWER: COOLER, QUIETER, LONGER ON BATTERY"),
		_choice("RESOLUTION", "scale3d", Settings.CHOICES.scale3d.map(func(n: int) -> Array: return [n, "%d %%" % n]), "OF THE CITY. THE INTERFACE STAYS SHARP. THE FIRST THING TO LOWER"),
		_choice("ANTIALIASING", "msaa", [[0, "OFF"], [1, "2 X"], [2, "4 X"], [3, "8 X"]]),
		_switch("SHOW FRAME RATE", "show_fps"),
		_head("CITY"),
		_choice("DRAW DISTANCE", "view", Settings.CHOICES.view.map(func(n: int) -> Array: return [n, "%d M" % roundi((4.5 if Settings.light else 9.0) * n)]), "HOW FAR AWAY STREETS AND HOUSES ARE STILL THERE"),
		_choice("TRAFFIC AND THINGS", "objects", Settings.CHOICES.objects.map(func(n: int) -> Array: return [n, "%d M" % roundi((1.6 if Settings.light else 2.6) * n)]), "HOW FAR AWAY CARS, PEOPLE, BUSHES, LAMPS AND BENCHES ARE DRAWN. SAVES MOST IN A TILTED VIEW"),
		_choice("LEVEL OF DETAIL", "detail", [["low", "LOW"], ["medium", "MEDIUM"], ["high", "HIGH"], ["ultra", "ULTRA"]], "HOW SOON THEY ARE DRAWN WITH FEWER TRIANGLES. LOW: FASTER, SIMPLER FROM CLOSE BY"),
		_switch("SHADOWS", "shadows"), _switch("SHADOWS OF TRAFFIC", "traffic_shadows", "OFF: ONLY YOUR OWN CAR CASTS A REAL ONE, THE OTHERS A SOFT SPOT. FASTER"), _choice("SHADOW DETAIL", "shadow_size", [[2048, "COARSE"], [4096, "FINE"], [8192, "FINEST"]]),
		_choice("TEXTURES", "textures", [["fine", "FINE"], ["plain", "PLAIN"]], "FINE: RELIEF AND FULL SIZE, TAKES MORE GRAPHICS MEMORY")])
	r.append(_switch("SKY", "sky", "CLOUDS, STARS, MOON AND LOW SUN IN THE TILTED VIEW. OFF: PLAIN HAZE"))
	r.append(_switch("CLOUD SHADOWS", "cloud_shadows", "CLOUDS KEEP THE SUN OFF WHOLE STREETS AND MOVE ON"))
	if plus: r.append_array([_choice("LAMPS", "lighting", [["full", "ALL REAL"], ["near", "NEAREST"]], "NEAREST: FASTER, LIGHT FURTHER AWAY IS PAINTED"), _switch("SHADOWS INDOORS", "room_shadows", "WALLS, FURNITURE AND PEOPLE IN THE LIGHT OF THE LAMPS. NEEDS ALL LAMPS REAL. DESKTOP ONLY"), _switch("REFLECTIONS", "mirrors", "LAMPS AND SIGNS IN WET STREETS. DESKTOP ONLY"), _switch("SOFT CORNERS", "contact", "DARKER WHERE THINGS MEET. DESKTOP ONLY")])
	r.append_array([_switch("GLOW", "glow", "BLOOM AND COLOUR GRADE"), _head("LOOK"), _choice("STYLE", "style", [["gritty", "GRITTY"], ["clean", "CLEAN"]], "GRITTY: DUST BY DAY, VIOLET NIGHTS. CLEAN: AS IT WAS"), _item("CONTRAST AND COLOUR", _go.bind("look"), "SUN AND SHADE, CONTRAST, SATURATION"),
		_choice("LEAVES", "leaves", [["green", "GREEN TILL WINTER"], ["season", "BY SEASON"]], "BY SEASON: BLOSSOM, AUTUMN, BARE IN WINTER"), _switch("OUTLINES", "outline", "INK LINES AROUND CARS, PEOPLE AND THINGS. LOOKS LIKE A COMIC"),
		_choice("INK LOOK", "inked", [["off", "OFF"], ["films", "BEFORE STORY PAGES"], ["moves", "WHAT MOVES"], ["always", "WHILE PLAYING TOO"]], "BLACK, TWO TONES AND RED, LIKE THE STORY PAGES. WHAT MOVES: CARS, PEOPLE, THINGS AND BLASTS IN A CITY AS IT IS. WHILE PLAYING TOO: YOU DRIVE THROUGH THE COMIC")])
	if Settings.get_value("inked") != "off": r.append(_item("ADJUST THE INK LOOK", _go.bind("tusche"), "TONES, SHADE AND COLOURS, WITH THE CITY TO LOOK AT. ALSO F6 WHILE YOU PLAY"))
	r.append(_choice("FILMS", "films", [["dark", "DARK CITY"], ["ink", "INK"], ["city", "CITY AS IT IS"]], "SCENES, TALKS AND THE OPENING FILM. DARK CITY: BLACK HOUSES, LIT WINDOWS, A SKY LIKE RUST"))
	if Settings.get_value("dev"): r.append(_choice("STORY BACKDROPS", "backdrops", [["drawn", "DRAWN"], ["city", "YOUR CITY"]], "WHAT IS BEHIND THE PEOPLE ON THE STORY PAGES. YOUR CITY: WHAT IS OUTDOORS IS PHOTOGRAPHED HERE. A TRIAL"))
	if Settings.get_value("outline"): r.append(_slide("THICKNESS OF OUTLINES", "ink", "100 %: AS IT WAS. MORE: A FATTER PEN"))
	r.append_array([_switch("PIXELS", "retro", "THE WHOLE GAME LIKE THIS MENU"), _head("DEVELOPERS"), _item("TOOLS", _go.bind("dev"), "PROFILER, RECORDINGS, WHAT COSTS WHAT"), _return()])
	return r

# ---------- measuring ----------
const VIEWS: Array[Array] = [[Viewport.DEBUG_DRAW_DISABLED, "NORMAL"], [Viewport.DEBUG_DRAW_UNSHADED, "WITHOUT LIGHT"], [Viewport.DEBUG_DRAW_LIGHTING, "LIGHT ALONE"], [Viewport.DEBUG_DRAW_OVERDRAW, "OVERDRAW"], [Viewport.DEBUG_DRAW_DIRECTIONAL_SHADOW_ATLAS, "SHADOW MAP"], [Viewport.DEBUG_DRAW_PSSM_SPLITS, "SHADOW STEPS"], [Viewport.DEBUG_DRAW_DISABLE_LOD, "ALWAYS FINE MESHES"]]
func _dev_rows() -> Array[Dictionary]:
	var v := get_viewport()
	var at := maxi(0, VIEWS.map(func(q: Array) -> int: return q[0]).find(v.debug_draw))
	var here := Game.running or not Benchmark.possible()
	var r: Array[Dictionary] = [_switch("DEVELOPER MODE", "dev", "SHOWS WHAT IS NOT FINISHED: MULTIPLAYER, OTHER ERAS. MAY LOOK ODD OR BREAK"), _head("MEASURING"),
		_choice("PROFILER", "perf", [["off", "OFF"], ["short", "GRAPH"], ["full", "ALL"]], "FRAME TIMES, SCRIPTS, GRAPHICS CARD, STUTTERS. ALSO F3"),
		_item("STOP RECORDING" if Prof.recording else "RECORD A PROFILE", _record, "EVERY FRAME INTO A TABLE, TWO MINUTES AT MOST. ALSO F4" if Game.running else "WHILE YOU PLAY", not Game.running),
		_item("WHAT COSTS WHAT", func() -> void: bench.emit("costs"), "FROM THE TITLE SCREEN ONLY" if here else "TURNS EVERY SETTING DOWN ONCE AND MEASURES WHAT IT SAVES", here)]
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		r.append(_own("PICTURE", VIEWS[at][1], "WHAT THE GRAPHICS CARD IS BUSY WITH. NOT KEPT", func(by: int) -> void: v.debug_draw = VIEWS[posmod(at + by, VIEWS.size())][0]))
	if not OS.has_feature("mobile"): r.append(_item("OPEN THE FOLDER", func() -> void: OS.shell_show_in_file_manager(ProjectSettings.globalize_path("user://")), "BENCHMARKS AND PROFILES ARE IN THERE"))
	r.append(_item("REPORT A PROBLEM", _problem, "WRITES DOWN WHAT THE GAME IS DOING. YOU DECIDE WHO GETS IT"))
	if Settings.get_value("dev"):
		r.append_array([_head("TESTING"), _switch("CLIMB HOUSES", "climb_all", "UP TO 21 M OF FRONT. OTHERWISE 3 M: WALLS, FENCES, SHEDS"),
			_item("CONSOLE", func() -> void: if Game.running: visible = false; Game.main.open_console(), "COMMANDS. ALSO F7. HELP LISTS THEM" if Game.running else "WHILE YOU PLAY", not Game.running)])
	if Settings.get_value("dev"): r.append(_item("COMIC PICTURE", _go.bind("inks"), "COLOURS, GRAIN AND PACE OF THE STORY PAGES, WITH ONE OF THEM TO LOOK AT. ALSO F6 WHILE YOU READ"))
	if Settings.get_value("dev"): r.append(_item("PAINT", _go.bind("paint"), "WALLS, WINDOWS AND DISTANCE IN NOCTURNE AND IN DARK FILMS. IN NOCTURNE ALSO ON F6"))
	r.append(_head("THIS MACHINE"))
	r.append_array(_machine()); r.append(_return())
	return r
## The picture of the comic pages, with one of them behind the menu.
var _leaf := 4
func _ink_rows() -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	if not _before: r.append(_own("PAGE", str(_leaf + 1), "ONE OF THE PROLOGUE, TO LOOK AT", func(by: int) -> void: _leaf = posmod(_leaf + by, 7)))
	r.append_array([_slide("BRIGHTNESS", "comic_brightness"), _slide("CONTRAST", "comic_contrast"), _slide("SATURATION", "comic_saturation"), _slide("WARMTH", "comic_warmth", "LESS: BLUE. MORE: ORANGE"),
		_slide("DARK CORNERS", "comic_vignette"), _slide("PAPER GRAIN", "comic_grain"), _slide("SPEED OF THE RAIN", "comic_rain"),
		_choice("POSES A SECOND", "comic_steps", Settings.CHOICES.comic_steps.map(func(n: int) -> Array: return [n, str(n)]), "HOW OFTEN ANYTHING MOVES. FEWER: MORE JERKY. 24: SMOOTH"),
		_choice("FRAME LIMIT", "comic_fps", Settings.CHOICES.comic_fps.map(func(n: int) -> Array: return [n, str(n)]), "WHILE PAGES ARE OPEN"),
		_item("AS IT WAS", func() -> void: _reset_comic(), "BACK TO THE DEFAULTS"), _return()])
	return r
## The ink look, with the city behind it: drawn in ink as long as this page is open, whatever else is chosen.
func inking() -> bool: return visible and _page == "tusche" and Game.running
func _tusche_rows() -> Array[Dictionary]:
	return [_head("PICTURE"), _slide("BRIGHTNESS", "ink_brightness", "OF THE DRAWING ONLY. WHAT IS SET UNDER LOOK COMES ON TOP"), _slide("CONTRAST", "ink_contrast"), _slide("SATURATION", "ink_saturation"),
		_head("TONES"), _slide("BLACK", "ink_dark", "WHERE SHADOW BECOMES INK. LESS: SHADOWS STAY READABLE"), _slide("SHADE", "ink_mid", "WHERE SHADE ENDS. LESS: MORE OF THE CITY IS LIT"), _slide("BARE PAPER", "ink_light", "WHERE LIGHT BEGINS. LESS: MORE OF IT IS WHITE"),
		_slide("HALF TONES", "ink_half", "A STEP IN THE MIDDLE OF EVERY TONE. 0 %: FEWER, HARDER ONES"), _slide("LIGHT IN BLACK", "ink_lift", "0 %: AS BLACK AS INK GETS"), _slide("ROAD AND PAVEMENT", "ink_ground", "HOW FAR WHAT YOU WALK AND DRIVE ON IS TOLD APART"),
		_head("INKS"), _choice("PALETTE", "ink_tint", [["pages", "STORY PAGES"], ["cold", "COLD"], ["sepia", "SEPIA"], ["grey", "GREY"], ["petrol", "PETROL"]]), _choice("SPOT COLOUR", "ink_accent", [["red", "RED"], ["amber", "AMBER"], ["petrol", "PETROL"], ["violet", "VIOLET"], ["none", "NONE"]], "WHAT RED IS DRAWN WITH, SKY INCLUDED"),
		_slide("AMOUNT OF IT", "ink_red", "HOW EASILY SOMETHING COUNTS AS RED"), _slide("OTHER COLOURS", "ink_hue", "WHAT IS LEFT OF THEM"),
		_head("PEN"), _slide("STROKES", "ink_hatch", "HATCHING BETWEEN SHADOW AND LIGHT"), _slide("SHAKY HAND", "ink_wobble", "HOW MUCH THE EDGES WAVER"),
		_item("AS IT WAS", func() -> void: _reset_inks(), "BACK TO THE DEFAULTS"), _return()] as Array[Dictionary]
func _reset_inks() -> void:
	for k: String in Settings.INKED: Settings.put(k, Settings.INKED[k])
	_build()
## A painted city (Era.paint), with the city to look at.
func painting() -> bool: return visible and _page == "paint" and Game.running
func _paint_rows() -> Array[Dictionary]:
	var r: Array[Dictionary] = [_choice("DRAWN AS", "deco_style", [["city", "PAINTED CITY"], ["plate", "BLACK AND WHITE PLATE"], ["gouache", "GOUACHE"]], "ON TRIAL. PLATE: INK AND AIRBRUSH, IN ANY ERA. GOUACHE: NOCTURNE ONLY, WALLS LIT FROM THE STREET, BLACK TOWARDS THE TOP"), _slide("BRIGHTNESS", "paint_brightness", "OF LIT WALLS AND ROOFS. 10 %: REALLY DARK"), _slide("SATURATION", "paint_saturation", "0 %: GREY WALLS"),
		_slide("WINDOW LIGHT", "paint_windows"), _slide("SKY IN THE DISTANCE", "paint_far", "HOW MUCH OF ITS COLOUR FAR HOUSES TAKE ON"),
		_item("AS IT WAS", func() -> void: _reset_paint(), "BACK TO THE DEFAULTS")]
	if Game.running: r.append(_item("ADJUST THE INK LOOK", _go.bind("tusche"), "TONES, SHADE AND COLOURS, WITH THE CITY TO LOOK AT"))
	r.append(_return())
	return r
func _reset_paint() -> void:
	for k: String in Settings.PAINTED: Settings.put(k, Settings.PAINTED[k])
	_build()
## F6 while one plays: these settings beside the city; again: back to it. In a painted one, its paint.
func over_city() -> void:
	if inking() or painting(): leave_page() if _before else _resume(); return
	over_page("paint" if Settings.get_value("dev") and (Era.now.paint() or Game.main.world.deco_style()) else "tusche")
func _reset_comic() -> void:
	for k: String in Settings.COMIC: Settings.put(k, Settings.COMIC[k])
	_build()
var _before := []                  # what was open when F6 put the settings over a page somebody reads
## F6 while pages are open, in developer mode: their settings beside them. Closed again, the story goes on where it was.
func over_page(page := "inks") -> void:
	_before = [_page, _sel, _trail.duplicate()]
	_trail.clear(); _page = page; _sel = 0; _scroll = 0.0; _note = ""
	_build(); visible = true; _beep("menu_ok")
func leave_page() -> void:
	if not _before: return
	_page = _before[0]; _sel = _before[1]; _trail.assign(_before[2]); _before = []; _scroll = 0.0; _note = ""
	visible = false; _build()
var _on_view := -1
func _show_leaf() -> void:
	var n := _leaf if visible and _page == "inks" else -1
	if n != _on_view and Game.main and Game.main.pages: _on_view = n; Game.main.pages.sample(n)
func _machine() -> Array[Dictionary]:
	var h := Hardware.facts()
	return [_fact("SYSTEM", h.system), _fact("PROCESSOR", "%s, %d" % [h.processor, h.cores]), _fact("MEMORY", "%.0f GB" % h.memory_gb), _fact("GRAPHICS CARD", h.graphics), _fact("DRAWN WITH", "%s, %s" % [h.driver, h.renderer]), _fact("SCREEN", "%s, %d HZ" % [h.screen, h.refresh])]
## After a benchmark: straight to what came of it.
func show_results() -> void:
	_trail = [["main", 0], ["options", 0], ["graphics", 0]]
	_page = "bench"; _sel = 0; _scroll = 0.0; _note = ""
	_build()
	for i in _rows.size(): if _rows[i].k == "item": _sel = i; break
const QUALITY := { "low": "LOW", "medium": "MEDIUM", "high": "HIGH", "ultra": "ULTRA" }
func _said(key: String, v: Variant) -> String:
	if v is bool: return tr("ON") if v else tr("OFF")
	match key:
		"msaa": return "%d X" % [0, 2, 4, 8][v] if v else tr("OFF")
		"detail": return tr(QUALITY[v])
		"textures": return tr(str(v).to_upper())
		"lighting": return tr("ALL REAL" if v == "full" else "NEAREST")
		"shadow_size": return tr({ 2048: "COARSE", 4096: "FINE", 8192: "FINEST" }[v])
		"scale3d": return "%d %%" % v
		"view": return "%d M" % roundi((4.5 if Settings.light else 9.0) * v)
		"objects": return "%d M" % roundi((1.6 if Settings.light else 2.6) * v)
		"fps": return str(v) if v else tr("NO LIMIT")
		"traffic_radius": return "%d M" % v if v else tr("ALL")
	return str(v)
func _use_these() -> void:
	for k: String in Benchmark.last.values: Settings.put(k, Benchmark.last.values[k])
	_go_back(); _say("SETTINGS CHANGED", GOLD)
func _record() -> void:
	Game.main.record_profile()
	if Prof.recording: _resume()
	else: _build()
func _bench_rows() -> Array[Dictionary]:
	var b := Benchmark.last
	var r: Array[Dictionary] = []
	match b.get("mode", ""):
		"run":
			r = [_fact("POINTS", str(b.points), GOLD)]
			if b.has("before"): r.append(_fact("LAST TIME", "%d  (%+d %%)" % [b.before, roundi((float(b.points) / b.before - 1.0) * 100.0)]))
			r.append_array([_fact("QUALITY", tr(QUALITY.get(b.preset, "YOUR OWN"))), _fact("PICTURE", "%d x %d" % b.pixels), _head("FRAMES A SECOND, SLOWEST IN BRACKETS")])
			for m: Dictionary in b.scenes: r.append(_fact(m.name, "%.0f  (%.0f)" % [m.fps, m.low], Look.GREEN if m.low >= 55.0 else (INK if m.low >= 28.0 else RED)))
			r.append(_head("HELD BACK BY"))
			for m: Dictionary in b.scenes: r.append(_fact(m.name, tr(m.brake)))
			r.append_array([_item("FIND THE BEST SETTINGS", func() -> void: bench.emit("tune")), _item("AGAIN", func() -> void: bench.emit("run"))])
		"tune":
			r = [_fact("AIM", tr("%d FRAMES A SECOND") % b.goal), _fact("SUGGESTION", tr(QUALITY[b.preset]), GOLD), _fact("A FRAME TAKES", "%.1f MS" % b.ms, INK if b.ms <= 1000.0 / b.goal else RED)]
			var new: Array = b.values.keys().filter(func(k: String) -> bool: return b.values[k] != b.before[k])
			if new.is_empty(): r.append({ "k": "text", "label": "YOU HAVE THE BEST ONES ALREADY", "color": Look.GREEN })
			else:
				r.append(_item("USE THESE SETTINGS", _use_these))
				r.append(_head("WHAT WOULD CHANGE"))
				for k: String in new: r.append(_fact(Benchmark.NAMES[k], "%s > %s" % [_said(k, b.before[k]), _said(k, b.values[k])]))
		"costs":
			r = [_fact("A FRAME TAKES", "%.2f MS" % b.ms, GOLD), _fact("UNCERTAIN BY", "%.2f MS" % b.drift), _head("TURNED DOWN, IT SAVES")]
			for q: Dictionary in b.costs: r.append(_fact(Benchmark.NAMES[q.key], "%.2f MS  (%s)" % [q.saves, _said(q.key, Benchmark.LESS[q.key])], INK if q.saves > maxf(0.1, b.drift) else OFF))
	r.append(_return())
	return r

# ---------- keys ----------
var _asked: Variant = null         # the action (String) or button (int) that waits for its key
func _key_rows() -> Array[Dictionary]:
	var r: Array[Dictionary] = [_own("DEVICE", _device, "", func(by: int) -> void: _device = KEYS.keys()[posmod(KEYS.keys().find(_device) + by, KEYS.size())])]
	if _device == "TOUCH": for q: Array in KEYS.TOUCH: r.append(_fact(q[0], q[1], GOLD))
	else:
		var pad := _device == "GAMEPAD"
		for q: Array in (Keys.PAD if pad else Keys.LIST):
			var key := Signs.pad(q[0]) if pad else Signs.key(q[0])
			r.append({ "k": "value", "label": q[1], "value": ("PRESS A BUTTON" if pad else "PRESS A KEY") if is_same(_asked, q[0]) else key.to_upper(), "tip": "ENTER OR CLICK, THEN PRESS WHAT YOU WANT. WHOEVER HAD IT GETS THE OLD ONE", "off": false, "act": _ask_key.bind(q[0]) })
		if pad:
			r.append(_head("IN MENUS"))
			r.append(_fact("SELECT", Signs.plate(Keys.yes()), GOLD)); r.append(_fact("GO BACK", Signs.plate(Keys.no()), GOLD))
			r.append(_switch("SWAP THESE TWO", "swap_ab", "NINTENDO STYLE: THE RIGHT BUTTON SELECTS, THE LOWER ONE GOES BACK"))
		r.append(_item("AS IT WAS", func() -> void: Keys.reset(); _build(); _say("DONE", GOLD), "BACK TO THE DEFAULTS"))
		r.append(_head("ALWAYS"))
		for q: Array in KEYS[_device]: r.append(_fact(q[0], q[1], GOLD))
	r.append(_return())
	return r
func _ask_key(what: Variant) -> void: _asked = what; _note = ""; _build()
## The next key, mouse button or button of a controller is the answer. True if this was one.
func _answer(e: InputEvent) -> bool:
	if _asked == null: return false
	if not e.is_pressed() or e.is_echo(): return true
	var pad := _asked is int
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE or e is InputEventJoypadButton and (not pad or e.button_index == JOY_BUTTON_START) or e is InputEventMouseButton and (pad or e.button_index == MOUSE_BUTTON_LEFT): pass
	elif pad:
		if not e is InputEventJoypadButton or not Keys.PAD_NAMES.has(e.button_index): return true
		Keys.bind_pad(_asked, e.button_index)
	else:
		var code := Keys.taken_from(e)
		if code == 0: _say("THIS ONE IS TAKEN FOR GOOD"); return true
		Keys.bind(_asked, code)
	_asked = null; _note = ""
	_beep("menu_ok"); _build()
	return true
func _achievements() -> Dictionary: return _item("ACHIEVEMENTS", _go.bind("feats"), tr("%d OF %d. EACH UNLOCKS A CHEAT") % [Game.feats.done.size(), Feats.LIST.size()])
func _country() -> String: return str(Game.world.package.manifest.get("country")) if Game.running and Game.world.package else ""
func _feast_name(id: String) -> String: return tr(Seasons.LIST[id].name).to_upper() if id else tr("NOTHING")
func _feasts() -> Dictionary: return _item("FESTIVALS", _go.bind("feasts"), tr("NOW: %s") % _feast_name(Seasons.chosen(_country())))
## All that can be celebrated. It takes effect at once, also in a running game.
func _feast_rows() -> Array[Dictionary]:
	var now: String = Settings.get_value("event")
	var r: Array[Dictionary] = []
	for id: String in ["auto"] + Seasons.ORDER + ["none"]:
		var q := _item("BY THE CALENDAR" if id == "auto" else "NO FESTIVAL" if id == "none" else _feast_name(id), func() -> void: Settings.put("event", id); _build(),
			tr("TODAY: %s") % _feast_name(Seasons.today(_country())) if id == "auto" else "AN ORDINARY DAY. IT HAPPENS" if id == "none" else Seasons.LIST[id].tip)
		q.mark = id == now
		r.append(q)
	if Game.running and not Game.world.real_time:
		r.append(_head("TIME OF DAY"))
		for q: Array in [["DAY", "day"], ["DUSK", "dusk"], ["NIGHT", "night"]]: r.append(_item(q[0], func() -> void: Game.world.set_hour(Game.world.preset_hour(q[1])); _say(tr("IT IS %s") % Daylight.clock_text(Game.world.hour), GOLD)))
	r.append(_return())
	return r
## Behind developer mode until it has met real Steam. A session that runs keeps its page.
static func _company() -> bool: return not OS.has_feature("mobile") and (Game.session != null or Settings.get_value("dev"))
func _party_rows() -> Array[Dictionary]:
	var s := Game.session
	if s:
		var l: Array[Dictionary] = [_item("INVITE", func() -> void: s.wire.invite(), "OPENS STEAM'S LIST OF YOUR FRIENDS")]
		l[0].color = Look.GREEN
		l.append(_head("IN THIS CITY"))
		l.append(_fact(s.name_of(s.slot).to_upper(), "HOST" if s.host else "YOU", s.color_of(s.slot)))
		for q: Others.Peer in s.others.peers.values():
			var state := ("HOST" if q.slot == 0 else tr("%d MS") % q.ping) if q.here else "LOADING"
			var id := q.slot
			l.append(_item(q.name.to_upper(), func() -> void: _mate = id; _go("mate"), tr(state) + (". " + tr("IN YOUR SQUAD") if s.squad.with(id) else ""))); l[-1].color = s.color_of(id)
		if s.squad.asked_by >= 0: l.insert(0, _item(tr("INTO THE SQUAD OF %s") % s.name_of(s.squad.asked_by).to_upper(), func() -> void: s.squad.accept(); _resume(), "SHARED POLICE, ONE CAR, JOBS TOGETHER")); l[0].color = Look.GREEN
		if s.squad.mine():
			l.append(_head("SQUAD"))
			l.append(_item("JOBS TOGETHER", _go.bind("works"), "THE ONE WHO LEADS CHOOSES" if not s.squad.leader() else "THE OTHERS ARE ASKED"))
			if s.together.on(): l.append(_item("CALL IT OFF", func() -> void: s.together.stop(); _resume()))
			l.append(_item("LEAVE THE SQUAD", func() -> void: s.squad.post(Squad.LEAVE); _resume()))
		l.append(_head("SAY"))
		for i in Squad.LINES.size(): l.append(_item(tr(Squad.LINES[i]).to_upper(), func() -> void: s.say("#%d" % (i + 1), true); _resume(), "EVERYBODY READS IT IN THEIR OWN LANGUAGE" if i == 0 else ""))
		if s.host: l.append(_item("END THE SESSION", _ask.bind("THE OTHERS HAVE TO LEAVE. YOUR CITY GOES ON", func() -> void: s.end(); _go_back())))
		l.append(_return())
		return l
	if not Shared.able(): return [{ "k": "text", "label": "THE LIBRARIES OF THIS COPY ARE TOO OLD FOR THAT", "color": DIM }, _return()]
	if Game.main.steam() == null:
		return [_item("TRY AGAIN", _build, Wire.trouble), _return()]
	var r: Array[Dictionary] = []
	if not Game.running:
		if Time.get_ticks_msec() / 1000.0 - Game.main.cut_at < Shared.LASTS: r.append(_item("BACK INTO THE SESSION", func() -> void: join_party.emit(Game.main._last), "YOUR PLACE IS KEPT FOR TWO MINUTES")); r[-1].color = Look.GREEN
		r.append(_head("FRIENDS IN A SESSION"))
		var l := Wire.friends()
		for q in l: r.append(_item(q.name.to_upper(), func() -> void: join_party.emit(q.lobby), "JOIN THEM")); r[-1].color = Look.GREEN
		if l.is_empty(): r.append({ "k": "text", "label": "NOBODY YET. AN INVITATION IN STEAM WORKS TOO", "color": DIM })
		r.append(_head("OPEN ONE YOURSELF"))
	r.append(_choice("PLAYERS", "party_size", range(2, Session.MOST + 1).map(func(n: int) -> Array: return [n, str(n)]), "AT MOST, YOU INCLUDED"))
	r.append(_choice("WHO MAY COME", "party_who", [["friends", "FRIENDS"], ["invited", "INVITED ONLY"]], "FRIENDS: THEY SEE THE SESSION AND CAN JOIN BY THEMSELVES"))
	r.append(_choice("EACH OTHER", "party_rule", [["friendly", "FRIENDLY"], ["open", "OPEN"]], "FRIENDLY: PLAYERS CANNOT HURT EACH OTHER. OPEN: THEY CAN, EXCEPT IN A SQUAD"))
	if Game.running: r.append(_item("OPEN THIS CITY", func() -> void: open_party.emit(); _resume(), "IT GOES ON WHILE THE MENU IS OPEN, AND CHEATS ARE OFF")); r[-1].color = Look.GREEN
	else:
		for w in _worlds.slice(0, 5): r.append(_item(w.name, func() -> void: party = true; play_world.emit(w.id), tr("DAY %d IN %s") % [w.day, w.place]))
		r.append(_item("NEW WORLD", func() -> void: _new_world(); party = true)); r[-1].color = Look.GREEN
	r.append(_return())
	return r
var _mate := 0
func _mate_rows() -> Array[Dictionary]:
	var s := Game.session
	if s == null or not s.others.peers.has(_mate): return [_return()]
	var id := _mate
	var name_ := s.name_of(id).to_upper()
	var l: Array[Dictionary] = [_head(name_)]
	if s.squad.with(id):
		if s.squad.leader(): l.append(_item("LET THEM LEAD", func() -> void: s.squad.post(Squad.LEAD, id); _go_back())); l.append(_item("OUT OF THE SQUAD", func() -> void: s.squad.post(Squad.REMOVE, id); _go_back()))
	else: l.append(_item("INVITE INTO MY SQUAD", func() -> void: s.squad.post(Squad.INVITE, id); _resume(), "SHARED POLICE, ONE CAR, JOBS TOGETHER", s.squad.of.get(id, 0) > 0 or s.squad.mine() > 0 and not s.squad.leader()))
	for n: int in [100, 1000]: l.append(_item(tr("GIVE %s") % Game.money_text(n), func() -> void: s.squad.give(id, n); _resume(), "HAND TO HAND", Game.money < n))
	l.append(_item("HEAR THEM AGAIN" if s.muted.has(id) else "MUTE", func() -> void: s.say("/mute " + s.name_of(id)); _build()))
	if s.host: l.append(_item("SEND AWAY", _ask.bind(tr("SEND %s AWAY?") % name_, func() -> void: s.kick(id); _go_back(); _go_back())))
	l.append(_return())
	return l
func _work_rows() -> Array[Dictionary]:
	var s := Game.session
	if s == null: return [_return()]
	var l: Array[Dictionary] = []
	for id: String in Together.JOBS:
		var q: Dictionary = Together.JOBS[id]
		l.append(_item(tr(q.name).to_upper(), func() -> void: s.together.offer(id); _resume(), tr(q.what) + " " + tr("%s each.") % Game.money_text(q.pay), not s.squad.leader() or s.squad.mates().size() + 1 < q.who[0] or s.together.on()))
	l.append(_return())
	return l
func _feat_rows() -> Array[Dictionary]:
	var f := Game.feats
	var r: Array[Dictionary] = [_item("CHEATS", _go.bind("cheats"), "AS MANY AS YOU EARNED" if f.allowed() else NO_CHEATS, f.done.is_empty())]
	r[0].color = Look.GREEN
	for id: String in Feats.LIST:
		var q: Dictionary = Feats.LIST[id]
		var got := f.done.has(id)
		var tip := tr(q.how)
		if got: tip += " " + tr("CHEAT: %s") % tr(Feats.CHEATS[q.cheat].name)
		elif f.goal(id) > 1: tip += " " + tr("%d OF %d") % [f.progress.get(id, 0), f.goal(id)]
		r.append(_item(tr(q.name).to_upper(), _to_cheat.bind(q.cheat) if got else func() -> void: pass, tip))
		r[-1].mark = got; r[-1].color = GOLD if got else DIM
	r.append(_return())
	return r
func _to_cheat(cheat: String) -> void:
	_go("cheats")
	for i in _rows.size(): if _rows[i].get("cheat", "") == cheat: _sel = i
	_follow()
func _use_cheat(cheat: String) -> void:
	if Game.feats.use(cheat): _beep("good"); _say("DONE", GOLD)
	else: _say("NOT HERE", DIM)
const NO_CHEATS := "NOT IN A STORY WHOSE END YOU HAVE NEVER SEEN"
func _cheat_rows() -> Array[Dictionary]:
	var f := Game.feats
	var r: Array[Dictionary] = []
	for id: String in Feats.LIST:
		var c: String = Feats.LIST[id].cheat
		var q: Dictionary = Feats.CHEATS[c]
		if not f.done.has(id): r.append(_item(tr(q.name).to_upper(), func() -> void: pass, tr("LOCKED: %s") % tr(Feats.LIST[id].how))); r[-1].color = DIM; continue
		if q.has("once"): r.append(_item(tr(q.name).to_upper(), _use_cheat.bind(c), q.what if f.usable(c) else NO_CHEATS if not f.allowed() else "IN A RUNNING GAME WITH CLASSIC MODE" if q.has("armed") else "IN A RUNNING GAME ONLY", not f.usable(c)))
		else: r.append(_own(tr(q.name).to_upper(), "ON" if f.on(c) else "OFF", q.what if f.allowed() else NO_CHEATS, func(_by: int) -> void: f.use(c))); r[-1].off = not f.allowed()
		r[-1].cheat = c
	r.append(_return())
	return r
func _status_rows() -> Array[Dictionary]:
	var k := Game.classic
	var j := Game.jobs
	var s := Game.story
	var secs := int(Game.now)
	var r: Array[Dictionary] = [_fact("CITY", Game.world.package.manifest.title), _fact("MONEY", Game.money_text(Game.money), Look.GREEN), _fact("DAY", str(Game.world.day)), _fact("TIME PLAYED", "%d:%02d" % [secs / 60, secs % 60]), _fact("ODD JOBS", str(s.odd_jobs()))]
	if Game.save.head: r.push_front(_fact("WORLD", Game.save.head.name))
	r.append(_fact("TASK OF THE DAY", Game.daily.text() + (" ✓" if Game.daily.done else " · %d/%d" % [Game.daily.n, Game.daily.goal()]), GOLD))
	if not k.on: return r
	r.append(_head("STORY" if Game.mode != "free" else "MISSIONS"))
	r.append(_fact("MISSIONS DONE", str(s.count)))
	if j.state == "active": r.append(_fact("NOW", j.job.title, GOLD))
	else: for m in s.available(): r.append(_fact("CALL WAITING", m.title, GOLD))
	r.append(_head("WHO LIKES YOU"))
	for f: String in s.rep: r.append({ "k": "bar", "label": Story.data.factions[f].name, "value": s.rep[f], "color": Color(Story.data.factions[f].color).lightened(0.25) })
	return r
static var HARD: Dictionary = Balance.of("difficulty/presets")
static func _far(m: float) -> String: return ("%d m" % m if m < 1000.0 else "%.1f km" % (m / 1000.0)).replace(".", "," if Lang.german() else ".")
static func _long(s: float) -> String: return "%d:%02d:%02d" % [int(s) / 3600, int(s) / 60 % 60, int(s) % 60] if s >= 3600.0 else "%d:%02d" % [int(s) / 60, int(s) % 60]
func _stat_rows() -> Array[Dictionary]:
	var k := Game.classic
	var o: Dictionary = k.record.of
	var r: Array[Dictionary] = [_head("DISTANCES")]
	for q: Array in [["ON FOOT", "foot"], ["IN CARS", "car"], ["ON TWO WHEELS", "bike"], ["ON RAILS", "rail"], ["ON THE WATER", "boat"], ["IN THE AIR", "air"]]: if o[q[1]] >= 1.0 or q[1] in ["foot", "car"]: r.append(_fact(q[0], _far(o[q[1]])))
	r.append(_fact("TOP SPEED", "%d km/h" % roundi(o.fastest)))
	r.append(_head("MONEY"))
	r.append(_fact("EARNED", Game.money_text(o.earned), Look.GREEN)); r.append(_fact("SPENT", Game.money_text(o.spent)))
	if not k.on: return r
	r.append(_head("RECORD"))
	for q: Array in [["SHOTS", "shots"], ["KNOCKED DOWN", "knockdowns"], ["WRECKS", "wrecks"], ["ARRESTED", "arrests"], ["HOSPITAL", "knockouts"]]: r.append(_fact(q[0], str(k.stats[q[1]])))
	r.append(_head("POLICE"))
	r.append(_fact("TIME WANTED", _long(o.wanted))); r.append(_fact("LONGEST CHASE", _long(o.chase))); r.append(_fact("MOST STARS", "%d / 5" % o.stars))
	r.append(_head("CRIMES")); r.append(_fact(tr("ON THE CITY MAP: BUTTON WITH THREE DOTS") if Game.touch else tr("ON THE CITY MAP: %s") % (Signs.plate(JOY_BUTTON_Y) if Game.pad_active else "C") , str(k.record.crimes()), GOLD))
	for id: String in Record.NAMES: if o.crimes.has(id): r.append(_fact(tr(Record.NAMES[id]).to_upper(), str(o.crimes[id])))
	return r
static func _km(half: float) -> String: return "%.1f X %.1f KM" % [half / 500.0, half / 500.0] if half >= 500.0 else "%d X %d M" % [2 * half, 2 * half]
func _chosen() -> String: return _era_map if _era else Settings.get_value("map")
func _choose(id: String) -> void:
	if _era: _era_map = id
	else: Settings.put("map", id)
func _map() -> Dictionary:
	for m in _maps: if m.id == _chosen(): return m
	return _maps[0] if _maps else {}
## Pages to read: up and down scroll.
func _reading() -> bool: return _page in ["status", "stats", "credits"] or _page == "keys" and _device == "TOUCH"
func _title() -> String:
	var of: Array = ["themes", "cams"] if _device == "TOUCH" else ["themes", "cams", "ctl"]
	var no := "  %d/%d" % [of.find(_page) + 2, of.size() + 1] if _asking and _page in of else ""
	return tr({ "cams": "CAMERA", "themes": "THEME", "ctl": "CONTROLS", "worlds": "WORLDS", "films": "TRAILER", "world": "WORLD", "modes": "NEW GAME", "create": "NEW WORLD", "city": "SELECT CITY", "new": "NEW CITY", "options": "OPTIONS", "game": "GAME", "feasts": "FESTIVALS", "party": "MULTIPLAYER", "mate": "PLAYER", "works": "JOBS TOGETHER", "graphics": "GRAPHICS", "dev": "TOOLS", "inks": "COMIC PICTURE", "tusche": "INK LOOK", "paint": "PAINT", "bench": "RESULT", "sandbox": "TEST SITE", "sound": "SOUND", "first": "BEFORE YOU START", "ease": "SEEING AND READING", "look": "LOOK", "status": "STATUS", "stats": "STATISTICS", "hard": "DIFFICULTY", "feats": "ACHIEVEMENTS", "cheats": "CHEATS", "keys": "CONTROLS", "credits": "CREDITS", "crash": "REPORT", "ask": "SURE?", "load": "PLEASE WAIT", "missions": "MISSIONS", "mission": "MISSION", "step": "STEP" }.get(_page, "")) + no

# ---------- moving around ----------
signal leave
signal sandbox                     # the ragdoll test site
signal photo
signal read                        # the newspaper
signal locate(done: Callable)      # a place on the city map
func _go(page: String) -> void:
	var other := page != _page
	if other: _trail.append([_page, _sel]); _beep("menu_ok")
	_page = page; _sel = 0; _scroll = 0.0; _note = ""
	_build()
	if other: _wipe(1.0)
func _go_back() -> void:
	_asked = null
	if _page == "load" and maker.busy: maker.cancel(); return
	_beep("menu_back")
	_leave_edit()
	if _trail.is_empty():
		if _before: leave_page(); return
		if _page == "first": _answered(); return
		if Game.running: _resume()
		elif OS.has_feature("mobile"): get_tree().quit()
		return
	var q: Array = _trail.pop_back()
	_page = q[0]; _sel = q[1]; _scroll = 0.0; _note = ""
	_build(); _follow(); _wipe(-1.0)
## Ink runs off the new page: to the right, or to the left on the way back. Nobody has to wait for it.
var _ink := ColorRect.new()
func _wipe(way: float) -> void:
	# The game or a comic page has to stay visible behind these.
	if not visible or not Comic.enabled() or not Settings.get_value("flashes") or _page in ["look", "inks", "tusche", "paint"]: return
	_ink.material.set_shader_parameter("way", way); _ink.material.set_shader_parameter("seed", randf() * 50.0)
	_wiped = 0.0; _ink.visible = true
var _wiped := 1.0
const WIPE := 0.26                 # s
func _root(page := "main") -> void: _trail.clear(); _page = page; _sel = 0; _scroll = 0.0; _note = ""; _build()
func _ask(text: String, yes: Callable) -> void: _question = { "text": tr(text), "yes": yes }; _go("ask")
func _say(text: String, color := RED) -> void: _note = tr(text); _note_color = color
func _beep(n: String) -> void: if Game.sound and visible: Game.sound.ui(n, -12.0)
## Opens over the running game.
func open() -> void:
	if not maker.busy: _root()
	visible = true
	_beep("menu_ok")
## Escape, B or Android's back button.
func back() -> void:
	if picker.visible: picker.close()
	else: _go_back()
func _resume() -> void: visible = false

# ---------- worlds ----------
func refresh_worlds() -> void:
	_worlds = SaveGame.list(); _last = null; _looks.clear()
	if _worlds: _last = _look_of(_worlds[0])
	_build()
## What a world looked like when it was left; null if nobody ever was there.
func _look_of(w: Dictionary) -> Texture2D:
	if not _looks.has(w.id): _looks[w.id] = SaveGame.picture(w)
	return _looks[w.id]
func _fix_me() -> void:
	var why := Game.unstuck.fix()
	if why: _say(why.to_upper())
	else: _resume()
func _step_era(by: int) -> void:
	var l := Era.all().map(func(e: Era) -> String: return e.id)
	_era = l[posmod(l.find(_era) + by, l.size())]; _era_map = ""
	refresh_maps()
const MODES: Array[Array] = [["learn", "TUTORIAL", "ONE SMALL TOWN WITH EVERYTHING IN IT, AND ROSA ON THE PHONE", "mode_learn"], ["story", "STORY", "MIKA, THE ATLAS AND SIX ACTS, IN A CITY OF YOUR CHOICE", "mode_story"], ["free", "SANDBOX", "A CITY, WORK AND TROUBLE, BUT NO STORY. EVERY ACHIEVEMENT BRINGS A CHEAT", "mode_free"]]
const MODE_TIPS: Array[String] = ["AN HOUR OF LESSONS, ONE AFTER THE OTHER", "SAVED IN YOUR SAFE HOUSE ONLY. CHEATS WORK: YOU HAVE SEEN THE END", "THE SCANNER CAN DO ALL IT WILL EVER DO FROM THE START"]
var _mode := 1
static func _mode_name(id: String) -> String:
	for q in MODES: if q[0] == id: return q[1]
	return ""
## The tutorial first, for whoever has never played.
func _new_game() -> void:
	_mode = 0 if _worlds.is_empty() and MapPackage.find(TOWN) else 1
	_go("modes")
func _new_world() -> void:
	if _mode == 0: _mode = 1
	if _era: _era = Era.TODAY; refresh_maps()
	_name.text = ""; _seed.text = ""
	_go("create"); _sel = 3
func _create() -> void:
	var m := _map()
	var home := []
	var asked := _addr.text.strip_edges()
	if asked:
		if maker.busy: return
		_wait("SEARCHING")
		# "Hauptstraße 3" alone could be anywhere.
		var p := await maker.search(asked if MapMaker.parse_lat_lon(asked) or m.title.to_lower() in asked.to_lower() else asked + ", " + m.title)
		_root("create"); _trail = [["main", 0]]; _sel = 3
		if p.is_empty(): _say(maker.error); return
		var at := MapPackage.local(m, p.lat, p.lon)
		if maxf(absf(at.x), absf(at.y)) > m.half - 20.0: _say("THAT IS NOT IN THIS PART OF THE CITY"); return
		home = [at.x, at.y]
	var id := SaveGame.create(_name.text if _name.text.strip_edges() else m.title, m, _seed.text, home, MODES[_mode][0])
	if id == "": _say("THIS WORLD CANNOT BE SAVED HERE"); return
	play_world.emit(id)
## The town made for learning: the world there goes on if there is one.
func _learn() -> void:
	for w in _worlds: if w.map == TOWN and w.get("mode", "learn") == "learn": play_world.emit(w.id); return
	if _era: _era = Era.TODAY; refresh_maps()
	for m in _maps:
		if m.id != TOWN: continue
		var id := SaveGame.create(m.title, m, "", [], "learn")
		if id: play_world.emit(id)
		else: play.emit(m.path)
func _look(w: Dictionary) -> void:
	_world = w; _name.text = w.name; _name.placeholder_text = ""
	_picture = _look_of(w)
	_go("world")
func _name_done() -> void:
	if _page != "world" or _name.text.strip_edges() in ["", _world.name]: return
	_world.name = _name.text.strip_edges()
	SaveGame.rename(_world.id, _world.name)
	_worlds = SaveGame.list()
func _to_worlds(text: String, color := GOLD) -> void:
	_worlds = SaveGame.list()
	_root("worlds" if _worlds else "main")
	if _worlds: _trail = [["main", 0]]
	_say(text, color)
func _copied(id: String) -> void:
	if id: _to_worlds("COPIED")
	else: _say("THE COPY CANNOT BE SAVED")
func _copy_running() -> void:
	var id := SaveGame.copy(Game.save.head.id) if Game.save.write() else ""
	if id: _say(tr("SAVED AS") + " " + SaveGame.read(id)[0].name, GOLD)
	else: _say("THE COPY CANNOT BE SAVED")

func _can(i: int) -> bool: return i >= 0 and i < _rows.size() and _rows[i].k in ["item", "value", "field", "cards"] and not _rows[i].get("off", false)
func _step(by: int) -> void:
	if _reading(): _scroll = clampf(_scroll + by * _rh() * 2.0, 0.0, _over()); return
	for i in _rows.size():
		_sel = posmod(_sel + by, _rows.size())
		if _can(_sel): break
	_follow()
## What a value is changed with, always in the same place: a button back, the value (or its gauge), a
## button on. part: -1, 0, 1. The row is as tall as the finger needs; `y` is its top.
func _knob(part: int, y: float, tall: float) -> Rect2:
	var b := 28.0 if Settings.touch or Game.touch else 16.0
	var mid := 72.0 if _upright() else 96.0
	var x := _view.end.x - 4.0 - 2.0 * b - mid
	return Rect2(x + (0.0 if part < 0 else b if part == 0 else b + mid), y + 1.0, mid if part == 0 else b, tall - 2.0)
## Which of them is at a point of row i; 9: none.
func _part_at(i: int, q: Vector2) -> int:
	if i < 0 or not _rows[i].has("step"): return 9
	for part: int in [-1, 0, 1]:
		var r := _knob(part, _tops[i] - _scroll, _tall(_rows[i])).grow_individual(0, 1, 0, 1)
		if r.has_point(q): return part
	return 9
func _slide_to(x: float) -> void:
	var r := _knob(0, 0.0, 10.0)
	var was: String = _rows[_sel].value
	_rows[_sel].set.call(clampf((x - r.position.x) / r.size.x, 0.0, 1.0)); _note = ""; _build()
	if _rows[_sel].value != was: _beep("menu_move")
func _shift(by: int) -> void:
	if _can(_sel) and _rows[_sel].has("pick"): _pick(_rows[_sel].at + by); return
	if not _can(_sel) or not _rows[_sel].has("step"): return
	_rows[_sel].step.call(by)
	_note = ""
	_beep("menu_move"); _build()
func _pick(i: int) -> void:
	_rows[_sel].pick.call(i); _note = ""
	_beep("menu_move"); _build()
## Where card n of row i is.
func _card(i: int, n: int) -> Rect2:
	var r := Rect2(_view.position.x + 4.0, _tops[i] - _scroll + 1.0, _view.size.x - 8.0, _tall(_rows[i]) - 6.0)
	var many: int = _rows[i].cards.size()
	if _rows[i].key == "theme":
		var cols := 2 if _upright() else 3
		var cell := Vector2((r.size.x - 6.0 * (cols - 1)) / cols, (r.size.y - 6.0 * (ceili(float(many) / cols) - 1)) / ceili(float(many) / cols))
		return Rect2(r.position + Vector2(n % cols, n / cols) * (cell + Vector2(6, 6)), cell)
	if _upright(): var h := (r.size.y - 6.0 * (many - 1)) / many; return Rect2(r.position.x, r.position.y + n * (h + 6.0), r.size.x, h)
	var w := (r.size.x - 8.0 * (many - 1)) / many
	return Rect2(r.position.x + n * (w + 8.0), r.position.y, w, r.size.y)
func _enter() -> void:
	if not _can(_sel): return
	if _rows[_sel].has("pick"): _step(1); _beep("menu_move"); return
	if _rows[_sel].has("step"): _shift(1)
	else: _rows[_sel].act.call()
## Ahead of the game's own keys, as this node is deeper in the tree.
func _unhandled_input(e: InputEvent) -> void:
	if not visible or picker.visible: return
	if _answer(e) if not e is InputEventMouse and not e is InputEventJoypadMotion else false: get_viewport().set_input_as_handled(); return
	if e is InputEventKey and e.alt_pressed: return
	if e is InputEventJoypadMotion:
		if e.axis == JOY_AXIS_LEFT_Y or e.axis == JOY_AXIS_LEFT_X:
			if absf(e.axis_value) > 0.6 and not _stick:
				_stick = true
				if e.axis == JOY_AXIS_LEFT_X: _shift(int(signf(e.axis_value)))
				else: _step(int(signf(e.axis_value))); _beep("menu_move")
			elif absf(e.axis_value) < 0.3: _stick = false
	elif e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A, JOY_BUTTON_B]:
		if not e.pressed: return
		var typing := _edits.filter(func(q: LineEdit) -> bool: return q.has_focus())
		if e.button_index == Keys.yes():
			if typing: typing[0].text_submitted.emit(typing[0].text)
			else: _enter()
		elif typing: _leave_edit()
		else: _go_back()
	elif e is InputEventKey or e is InputEventJoypadButton:
		if not e.is_pressed(): return
		if e.is_action_pressed("ui_cancel") or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START and Game.running:
			if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START: _resume()
			else: _go_back()
		elif e.is_action_pressed("ui_up", true) or e.is_action_pressed("up", true): _step(-1); _beep("menu_move")
		elif e.is_action_pressed("ui_down", true) or e.is_action_pressed("down", true): _step(1); _beep("menu_move")
		elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("left", true): _shift(-1)
		elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("right", true): _shift(1)
		elif e.is_action_pressed("ui_accept"): _enter()
	else: return
	get_viewport().set_input_as_handled()
func _row_at(q: Vector2) -> int:
	if not _view.has_point(q): return -1
	for i in _rows.size():
		var y := _tops[i] - _scroll
		if q.y >= y and q.y < y + _tall(_rows[i]): return i if _can(i) else -1
	return -1
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouse): return
	if e is InputEventMouseButton and _asked != null: _answer(e); accept_event(); return
	var q: Vector2 = e.position / _u
	_over_at = q
	if e is InputEventMouseMotion:
		if _sliding: _slide_to(q.x); return
		if _press != Vector2.INF and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var far := maxf(5.0, 14.0 / _u) if Game.touch else 5.0
			if absf(q.y - _press.y) > far: _dragged = true; _hold = 0
			elif not _dragged and absf(q.x - _press.x) > 2.0 and _can(_sel) and _rows[_sel].has("gauge") and _part_at(_sel, _press) == 0: _sliding = true; _slide_to(q.x); return
			if _dragged: _scroll = clampf(_scroll - e.relative.y / _u, 0.0, _over())
			return
		var i := _row_at(q)
		if i >= 0 and i != _sel: _sel = i; _beep("menu_move")
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: _scroll = maxf(0.0, _scroll - _rh())
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: _scroll = minf(_over(), _scroll + _rh())
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = q; _dragged = false
				if _row_at(q) >= 0: _sel = _row_at(q)
				var part := _part_at(_row_at(q), q)
				_hold = part if absi(part) == 1 else 0; _held = 0.45; _again = false
				return
			var stray := _press == Vector2.INF     # the finger that opened the menu lets go
			var from := _press
			var done := _sliding or _again
			_press = Vector2.INF; _sliding = false; _hold = 0; _again = false
			if _dragged or stray or done: return
			_leave_edit()
			if _title() and not _page in ["ask", "first"] and q.y < _view.position.y - 6.0 and q.y > _view.position.y - 30.0 and q.x > _view.end.x - 60.0: _go_back(); return
			var i := _row_at(q)
			if i < 0: return
			_sel = i
			if _rows[i].has("pick"):
				for n: int in _rows[i].cards.size(): if _card(i, n).has_point(q): _pick(n); break
				return
			var part := _part_at(i, q)
			if absi(part) == 1:
				if _part_at(i, from) == part: _shift(part)
			elif _rows[i].has("gauge"):
				if part == 0: _slide_to(q.x)
			elif _rows[i].has("step"): _shift(1)
			else: _enter()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: _go_back()
	accept_event()

# ---------- making and loading maps ----------
func _wait(text: String) -> void:
	_busy_text = tr(text); _stage = text.capitalize() if text == text.to_upper() else text; _share = 0.0
	if _page != "load" or _scene == null:
		if _scene == null: _scene = load("res://assets/loading/%s.webp" % SCENES[randi() % SCENES.size()])
		_tip = TIPS[randi() % TIPS.size()]; _tip_at = _t
	_page = "load"; _sel = 0; _scroll = 0.0; _note = ""
	_build()
func wait_for(text: String) -> void: _wait(text)
## The world that is about to load: its own picture, if it has one.
func show_world(w: Dictionary) -> void: _scene = _look_of(w); _where = str(w.name)
func _get_place() -> void:
	if maker.busy: return
	_wait.call_deferred("SEARCHING")
	maker.era = _era
	var p := await maker.search(_place.text)
	_wait("ASKING OPENSTREETMAP" if p else "")
	_made(await maker.make_online(p, _half, _hills) if p else "")
static func _sizes() -> Array[int]:
	var l: Array[int] = []
	l.assign([150, 200, 300, 500, 1000, 1500, 2000].filter(func(h: int) -> bool: return h <= MapMaker.max_half()))
	return l
func _point() -> void:
	picker.sizes = _sizes(); picker.half = _half; picker.built = _maps
	picker.open({}, _place.text.strip_edges())
func _picked(p: Dictionary) -> void:
	picker.close()
	if not p.has("half"): _addr.text = "%.6f, %.6f" % [p.lat, p.lon]; _build(); return
	_half = p.half; _place.text = p.title
	if maker.busy: return
	_wait("ASKING OPENSTREETMAP")
	maker.era = _era
	_made(await maker.make_online(p, _half, _hills))
func _get_city(c: Dictionary) -> void:
	if maker.busy: return
	_wait.call_deferred("BUILDING")
	maker.era = _era
	_made(await maker.make_city(c))
## From the command line or the page's address.
func get_place(text: String) -> void: _place.text = text; _at_once = true; _get_place()
func _open_file(f: String) -> void:
	if maker.busy: return
	if f.get_extension().to_lower() == "json" and missions.take(FileAccess.get_file_as_string(f) if FileAccess.get_size(f) < Custom.BIGGEST else "", false): return
	_wait.call_deferred("READING THE FILE")
	maker.era = _era
	_made(await maker.make_file(f))
func _made(path: String) -> void:
	var once := _at_once
	_at_once = false
	if path == "": _root("new"); _trail = [["main", 0], ["create", 1], ["city", 0]]; _say(maker.error); return
	_choose(path.get_file().get_basename())
	refresh_maps()
	if once: play.emit(path); return
	_root("create"); _trail = [["main", 0]]; _sel = 7 if Settings.get_value("dev") else 6
	_say("THE CITY IS BUILT", GOLD)
func _pick_file() -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE; d.access = FileDialog.ACCESS_FILESYSTEM; d.use_native_dialog = true
	d.filters = PackedStringArray(["*.osm,*.xml,*.json,*.gz,*.fmap;Map data"])
	d.file_selected.connect(_open_file)
	d.visibility_changed.connect(func() -> void: if not d.visible: d.queue_free())
	add_child(d)
	d.popup_centered_ratio(0.7)
func refresh_maps() -> void:
	_maps = MapPackage.list().filter(func(m: Dictionary) -> bool: return m.id != Sandbox.MAP and m.era == _era)
	_build()
func progress(text: String, share: float) -> void:
	if _where == "" and share > 0.0: _where = str(Game.world.package.manifest.title) if Game.world and Game.world.package else ""
	if _page != "load": _wait(text)
	_busy_text = tr(text); _stage = text; _share = share
	_sheet.queue_redraw()
func failed(text: String) -> void: _scene = null; _where = ""; refresh_worlds(); _root(); _say(text)
## Back at the title: no city is running.
func title() -> void: _scene = null; _where = ""; refresh_worlds(); _root(); visible = true

# ---------- drawing ----------
## Height of a row: for a finger about 40 interface units (7 mm on a phone), on the first page
## as much of that as fits without scrolling.
func _rh() -> float:
	if not (Settings.touch or Game.touch): return 14.0
	var want := clampf(floorf(40.0 / _u), 20.0, 40.0)
	return clampf((_h - 92.0) / maxi(1, _rows.size()) - 2.0, 14.0, want) if _page == "main" else want
func _tall(q: Dictionary) -> float:
	if q.has("world"): return maxf(36.0, _rh())
	match q.k:
		"field": return maxf(28.0, _rh() + 10.0)
		"head": return 22.0
		"text": return 12.0
		"fact", "bar": return 13.0
		"dark": return 34.0
		"cards":
			if q.key == "theme":        # as large as the room allows, but never wider than the pictures are
				var cols := 2 if _upright() else 3
				var most := ((minf(_w - 24.0, 380.0) - 20.0 - 6.0 * (cols - 1)) / cols * 0.625 + 27.0) * ceili(float(q.cards.size()) / cols)
				return clampf(_h - 78.0 - _rows.reduce(func(s: float, o: Dictionary) -> float: return s + (_tall(o) if o.k != "cards" else 0.0), 0.0), 150.0, most)
			if _upright(): return 98.0 * q.cards.size()
			var rest := 0.0
			for o in _rows: if o.k != "cards": rest += _tall(o)
			return maxf(100.0, _h - 78.0 - rest)
		"sample": return _sample_px() / _u * 1.5 + 6.0
	if _page == "main": return clampf((_h - _head_h() - 40.0) / maxi(1, _rows.size()), 12.6 if _rh() < 15.0 else _rh(), maxf(_rh(), 21.0))
	return _rh() + (2.0 if _page == "ask" else 0.0)
func _over() -> float: return maxf(0.0, ceilf(_tops[-1] + _tall(_rows[-1]) - _view.end.y - 0.1) if _rows else 0.0)
func _follow() -> void:
	if _sel >= _tops.size(): return
	# The heading above comes into view with the first row of its group.
	var a := _tops[_sel] - (22.0 if _sel > 0 and _rows[_sel - 1].k == "head" else 0.0)
	_scroll = clampf(_scroll, _tops[_sel] + _tall(_rows[_sel]) - _view.end.y, a - _view.position.y)
	_scroll = clampf(_scroll, 0.0, _over())
func _layout() -> void:
	_u = minf(size.x / (304.0 if size.y > size.x else 440.0), size.y / 270.0)
	_w = size.x / _u; _h = size.y / _u
	for m: Control in [_back, _tube]: (m.material as ShaderMaterial).set_shader_parameter("size", size)
	for e in _edits: _dress_edit(e)
	_place_rows(); _follow()
func _upright() -> bool: return _h > _w
func _margin() -> float: return 20.0 if _upright() else 30.0 if Look.kind in ["street", "meridian"] else 20.0
func _logo_scale() -> float: return clampf(_h / 7.0, 34.0, 62.0) if not _upright() else 60.0
func _head_h() -> float: return 16.0 + _logo_scale() * (0.82 if not Game.running else 0.7) + 10.0
func _place_rows() -> void:
	_tops.clear()
	var tall := 0.0
	for q in _rows: _tops.append(tall); tall += _tall(q)
	if _page == "main":
		var top := _head_h()
		_view = Rect2(_margin(), top, minf(_w - 2.0 * _margin(), 230.0 if Look.kind in ["street", "meridian"] or _upright() else 150.0), minf(tall, _h - 36.0 - top))
	elif _page == "look":          # low, so that the game shows above it
		var w := minf(_w - 24.0, 320.0)
		_view = Rect2((_w - w) / 2 + 6.0, maxf(36.0, _h - 40.0 - tall), w - 12.0, minf(tall, _h - 76.0))
	elif _page in ["inks", "tusche"] or _page == "paint" and Game.running:          # at the edge, so that the page shows beside it
		var w := minf(_w - 24.0, 216.0)
		_view = Rect2(_w - w - 6.0, maxf(36.0, _h * 0.55), w - 12.0, _h * 0.45 - 40.0) if _upright() else Rect2(_w - w - 6.0, 36.0, w - 12.0, minf(tall, _h - 76.0))
	elif _page == "load": _view = Rect2(_w - _margin() - 110.0, _h - 26.0 - tall, 110.0, tall)
	elif _page == "ask": _view = Rect2(_w / 2 - 110, _h / 2 + 12.0, 220, tall)
	else:
		var w := minf(_w - 24.0, 380.0)
		_view = Rect2((_w - w) / 2 + 6.0, 36.0, w - 12.0, _h - 76.0)
	for i in _tops.size(): _tops[i] += _view.position.y
	_place_edits()
func _place_edits() -> void:
	for e in _edits:
		var i := _rows.find_custom(func(q: Dictionary) -> bool: return q.get("edit") == e)
		var y := _tops[i] - _scroll if i >= 0 else 0.0
		e.visible = i >= 0 and y > _view.position.y - 0.5 and y + _tall(_rows[i]) < _view.end.y + 0.5
		if not e.visible: continue
		e.position = Vector2(_view.position.x + 10.0, y + _tall(_rows[i]) - 17.0) * _u
		e.size = Vector2(_view.size.x - (124.0 if _rows[i].get("narrow", false) else 20.0), 14.0) * _u

func _process(dt: float) -> void:
	# Music on the title screen only; the game has its own.
	var on: bool = visible and not Game.running and Settings.get_value("music")
	if on and not _music.playing:
		var songs := Radio._files(SONG).filter(func(f: String) -> bool: return not f.get_file().begins_with("talk"))
		if songs: _music.stream = load(songs[randi() % songs.size()]); _music.play()
	elif not on and _music.playing: _music.stop()
	if not visible: return
	_t += minf(dt, 0.1)
	# Who is there changes by itself.
	_look_again -= dt
	if _page == "party" and _look_again <= 0.0 and not _hold and Wire.trouble == "": _look_again = 2.0; _build()
	if _hold:
		# Held down, it goes on, but only while the finger stays on it.
		_held -= dt
		if _held <= 0.0 and _part_at(_sel, _over_at) == _hold: _held = 0.14; _again = true; _shift(_hold)
	_place_edits()
	if _ink.visible:
		_wiped += dt / WIPE; _ink.visible = _wiped < 1.0
		_ink.material.set_shader_parameter("k", _wiped); _ink.material.set_shader_parameter("shape", size)
	_show_leaf()
	_back.visible = not (_page in ["look", "tusche", "paint"] and Game.running or _page == "inks"); _tube.visible = _back.visible and Look.kind == "street"
	var m: ShaderMaterial = _back.material
	m.set_shader_parameter("t", _t); m.set_shader_parameter("paused", Game.running); m.set_shader_parameter("deep", 0.0 if _page == "main" else 1.0)
	var deep := _page != "main"
	m.set_shader_parameter("grey", 1.0 if Look.kind == "sheet" else 0.0)
	m.set_shader_parameter("ink", Vector3(0.82, 0.1, 0.07) if Look.id == "noir" else Vector3.ONE)
	m.set_shader_parameter("veil", Color(Look.BODY, { "meridian": 0.45, "sector": 0.6, "telemetry": 0.12, "sheet": 0.0 }.get(Look.kind, 0.0) if not deep else { "meridian": 0.72, "sector": 0.75, "telemetry": 0.85, "sheet": 0.94 }.get(Look.kind, 0.0)))
	_logo.use_parent_material = false; _logo.material = _paint if Look.kind == "street" else null
	(_tube.material as ShaderMaterial).set_shader_parameter("t", _t)
	_sheet.queue_redraw(); _logo.queue_redraw()

func _tx(at: Vector2, s: String, color: Color, k := 1.0, align := 0.0, font: Font = null) -> void:
	s = Look.loud(s)
	if font == null: font = Look.text()
	var px := PX * k * Look.k(font == Look.head())
	var p := Vector2(at.x - align * Look.wide(font, s, px), at.y + 4.0 + px * (0.42 if Look.kind != "sheet" and Look.kind != "telemetry" else 0.36)) * _u
	_sheet.draw_set_transform(Vector2.ZERO)
	if Look.kind != "sheet": _sheet.draw_string(font, p + Vector2.ONE * maxf(1.0, _u * 0.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), Color(0, 0, 0, 0.75 * color.a))
	_sheet.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), color)
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
## Smaller letters where it would not fit.
func _fit(at: Vector2, s: String, color: Color, w: float, align: float) -> void:
	_tx(at, s, color, clampf(w / maxf(1.0, _len(s)), 0.6, 1.0), align)
static func _len(s: String) -> float: return Look.wide(Look.text(), Look.loud(s), PX * Look.k())
static func _title_len(s: String, k: float) -> float: return Look.wide(Look.head(), Look.loud(s), PX * k * Look.k(true))
static func _cut(s: String, w: float) -> String:
	s = Look.loud(s)
	if _len(s) <= w: return s
	while s and _len(s + "…") > w: s = s.left(-1)
	return s + "…"
func _box(x: float, y: float, w: float, h: float, c: Color) -> void: _sheet.draw_rect(Rect2(x, y, w, h), c)
## Shapes whose lines are as thin on every screen: in pixels.
func _frame(r: Rect2, a := 0.84, edge := FIRE) -> void:
	_sheet.draw_set_transform(Vector2.ZERO)
	Look.frame(_sheet.get_canvas_item(), Rect2(r.position * _u, r.size * _u), a, edge, maxf(1.0, _u * 0.4))
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
func _hair(x: float, y: float, w: float, a := 0.16) -> void: _box(x, roundf(y * _u) / _u, w, maxf(1.0, roundf(_u * 0.35)) / _u, Color(INK, a))
## Under something that lies deeper.
static func _pit(a: float) -> Color: return Color(0, 0, 0, a) if Look.kind in ["street", "meridian"] else Color(Look.BODY.lerp(Look.EDGE, 0.35), a + 0.2) if Look.kind != "sheet" else Color("e2dfd6") if Look.id == "sheet" else Look.THEIRS
## A window with a line for its name; what a style without windows makes of it is up to frame().
func _window(r: Rect2, name_: String, right := "", hot := false) -> void:
	var c := RED if hot else GOLD
	_frame(r, 0.9)
	_tx(r.position + Vector2(7, 2.5), _cut(tr(name_), r.size.x - 16.0 - (_len(right) if right else 0.0)), c if Look.kind != "sheet" else DIM, 0.85)
	if right: _tx(Vector2(r.end.x - 7, r.position.y + 2.5), right, DIM, 0.8, 1.0)
	if Look.kind == "telemetry": _hair(r.position.x, r.position.y + 13.0, r.size.x, 0.25)
## A dark sheet, the light catching its upper edge.
func _panel(r: Rect2, a := 0.84) -> void:
	if Look.kind != "street": _frame(r, a); return
	_sheet.draw_rect(r, Color(Look.SOOT, a))
	_box(r.position.x, r.position.y, r.size.x, 0.6, Color(1, 1, 1, 0.14))
	_box(r.position.x, r.position.y, 2.0, r.size.y, FIRE)
func _field_box(r: Rect2) -> void:
	_sheet.draw_rect(r, _pit(0.6)); _box(r.position.x, r.end.y - 0.8, r.size.x, 0.8, DIM)

func _draw_sheet() -> void:
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
	if _page == "main": _draw_front()
	elif _page == "ask":
		_panel(Rect2(_w / 2 - 128, _h / 2 - 36, 256, 60.0 + _view.size.y), 0.92)
		_tx(Vector2(_w / 2, _h / 2 - 16), _question.text, INK, minf(1.5, 1.5 * 240.0 / _title_len(_question.text, 1.5)), 0.5, Look.head())
	elif _page == "load": _draw_load()
	else: _draw_panel()
	for i in _rows.size():
		var y := _tops[i] - _scroll
		if y < _view.position.y - 0.5 or y + _tall(_rows[i]) > _view.end.y + 0.5: continue
		_draw_row(_rows[i], y, i == _sel and not (_reading() and _rows[i].k != "value"))
	if _page == "world" and _scroll < 1.0:
		var at := Rect2(_view.end.x - 102, _view.position.y + 2, 100, 64)
		_sheet.draw_rect(at, Color("d9d2c2"))
		if _picture: _sheet.draw_texture_rect(_picture, at.grow(-3), false)
		else: _sheet.draw_rect(at.grow(-3), Color("141214")); _tx(at.get_center() - Vector2(0, 4), tr("DAY %d") % _world.day, DIM, 1.0, 0.5)
	if _over() > 0.0:
		var x := _view.end.x + 1.0
		var share := _view.size.y / (_view.size.y + _over())
		_box(x + 1.0, _view.position.y, 1, _view.size.y, Color(INK, 0.12))
		_box(x + 0.5, _view.position.y + _scroll * share, 2, _view.size.y * share, DIM)
	# What the row does, or what went wrong.
	var tip: String = _note if _note else (_rows[_sel].get("tip", "") if _can(_sel) else "")
	var front := _page == "main"
	var lines := _wrap(tip, ((_view.size.x if Look.kind in ["telemetry", "sheet"] else _w - 2.0 * _margin()) if front else _w - 24.0) / 0.9)
	if lines and not front and Look.kind != "meridian": _box(0, _h - 34, _w + 1, 35, Color(0, 0, 0, 0.6) if Look.kind == "street" else Color(Look.SOOT, 0.92))
	for i in mini(2, lines.size()): _tx(Vector2(_margin() if front else _w / 2, _h - (31 if not front or Look.kind == "street" else 34) + i * 11 + (5 if lines.size() == 1 else 0)), lines[i], _note_color if _note else Color(INK, 0.85), 0.9, 0.0 if front else 0.5)
	if front and not Game.running and Look.kind == "street": _tx(Vector2(_w - 8, _h - 11 if not _upright() else _h - 10), "© OPENSTREETMAP CONTRIBUTORS", Color(DIM, 0.8), 0.62, 1.0)
## While it loads: a picture that drifts, where it goes, something worth knowing, and how far it is.
func _draw_load() -> void:
	var m := _margin()
	if _scene:
		var s := _scene.get_size()
		var k := maxf(_w / s.x, _h / s.y) * 1.08
		var room := s * k - Vector2(_w, _h)
		_sheet.draw_texture_rect(_scene, Rect2(-room * Vector2(0.5 + 0.5 * sin(_t * 0.09), 0.5), s * k), false, Color(0.92, 0.9, 0.88))
	else: _box(0, 0, _w + 1, _h + 1, Look.SOOT)
	var top := _h - 118.0
	if Look.kind != "street": _box(0, top - 2.0, _w + 1, 121, Color(Look.SOOT, 0.93)); _box(0, top - 2.0, _w + 1, 0.5, Look.EDGE)
	else: _sheet.draw_polygon([Vector2(0, top - 40.0), Vector2(_w + 1, top - 40.0), Vector2(_w + 1, _h + 1), Vector2(0, _h + 1)], [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.92), Color(0, 0, 0, 0.92)])
	if _where:
		var long := _title_len(_where, 4.0)
		_tx(Vector2(m, top + 12.0), _where, INK, 4.0 * minf(1.0, (_w - 2.0 * m) / long), 0.0, Look.head())
		if Look.kind == "street": Grit.stroke(_sheet, Rect2(m, top + 35.0, minf(130.0, long), 2.4), FIRE, 5)
	if _t - _tip_at > 9.0: _tip_at = _t; _tip = TIPS[(TIPS.find(_tip) + 1 + randi() % (TIPS.size() - 1)) % TIPS.size()]
	var lines := _wrap(tr(_tip), minf(_w - 2.0 * m, 330.0))
	for i in mini(3, lines.size()): _tx(Vector2(m, top + 46.0 + i * 11.0), lines[i], Color(INK, 0.9 * clampf((_t - _tip_at) * 3.0, 0.0, 1.0)), 0.95)
	_fit(Vector2(m, _h - 40.0), tr(Waiting.line(_stage, _t)), GOLD, _w - 2.0 * m - (120.0 if _rows and not _upright() else 0.0), 0.0)
	_tx(Vector2(m, _h - 29.0), _cut(_busy_text, _w - 2.0 * m - (120.0 if _rows else 0.0)), DIM, 0.8)
	var bar := Rect2(m, _h - 18.0, _w - 2.0 * m, 3.0)
	_sheet.draw_rect(bar, Color(INK, 0.14))
	# It fills up, or runs to and fro while nobody knows how long it takes.
	if _share > 0.0: _box(bar.position.x, bar.position.y, bar.size.x * _share, 3.0, GOLD)
	else: _box(bar.position.x + (bar.size.x - 50.0) * (0.5 + 0.5 * sin(_t * 2.5)), bar.position.y, 50.0, 3.0, GOLD)
## The front page: a shadow for the letters to stand on, the title, and to the right of it a
## photograph of the last world or, in a stopped game, how things stand.
func _draw_front() -> void:
	if Look.kind != "street": _draw_front_new(); return
	var m := _margin()
	var wide := _view.end.x + 70.0
	_sheet.draw_polygon([Vector2.ZERO, Vector2(wide, 0), Vector2(wide, _h + 1), Vector2(0, _h + 1)], [Color(0, 0, 0, 0.72), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.72)])
	Grit.stroke(_sheet, Rect2(m, _head_h() - 9.0, minf(150.0, _view.size.x), 2.6), FIRE, 5)
	if _upright() or _w - _view.end.x < 150.0: return
	if Game.running:
		var k := Game.classic
		var facts: Array[Array] = [["CITY", Game.world.package.manifest.title], ["DAY", "%d · %s" % [Game.world.day, Daylight.clock_text(Game.world.hour)]], ["MONEY", Game.money_text(Game.money)]]
		if k.on: facts.append(["MISSIONS DONE", str(Game.story.count)])
		facts.append(["ODD JOBS", str(Game.story.odd_jobs())])
		if Game.jobs.state == "active": facts.append(["NOW", tr(Game.jobs.job.title)])
		var r := Rect2(_w - m - 150.0, 20.0, 150.0, 14.0 + facts.size() * 23.0)
		_panel(r, 0.6)
		for i in facts.size():
			_tx(r.position + Vector2(10, 6 + i * 23), tr(facts[i][0]), DIM, 0.7)
			_tx(r.position + Vector2(10, 15 + i * 23), _cut(str(facts[i][1]), 132.0), INK, 1.0)
	elif _last:
		_sheet.draw_set_transform(Vector2(_w - m - 66.0, _h - 78.0) * _u, 0.06, Vector2.ONE * _u)
		_sheet.draw_rect(Rect2(-58, -42, 120, 92), Color(0, 0, 0, 0.35)); _sheet.draw_rect(Rect2(-60, -45, 120, 92), Color("d9d2c2"))
		_sheet.draw_texture_rect(_last, Rect2(-55, -40, 110, 69), false, Color(1, 0.96, 0.9))
		var s := _cut(str(_worlds[0].name), 108.0)
		_sheet.draw_string(Look.text(), Vector2(-_len(s) / 2.0, 41.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("2a2420"))
		_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
## The first page of the four newer styles: what one can choose on the left; to the right a picture or
## what is known of the last world, or of this one.
func _facts() -> Array[Array]:
	var r: Array[Array] = []
	if Game.running:
		r = [["CITY", str(Game.world.package.manifest.title)], ["DAY", "%d, %s" % [Game.world.day, Daylight.clock_text(Game.world.hour)]], ["MONEY", Game.money_text(Game.money)]]
		if Game.classic.on: r.append(["MISSIONS DONE", str(Game.story.count)])
		r.append(["ODD JOBS", str(Game.story.odd_jobs())])
		if Game.jobs.state == "active": r.append(["NOW", tr(Game.jobs.job.title)])
	elif _worlds:
		var w: Dictionary = _worlds[0]
		r = [["CITY", str(w.place)], ["DAY", str(w.day)], ["MONEY", Game.money_text(w.money)], ["MISSIONS DONE", str(w.missions)], ["ODD JOBS", str(w.get("odd_jobs", 0))]]
	return r
func _draw_front_new() -> void:
	var facts := _facts()
	var up := _upright()
	var left := Rect2(8, 8, _view.end.x + 4.0, _h - 16.0) if not up else Rect2(8, 8, _w - 16, _h - 16)
	var rest := Rect2(left.end.x + 6.0, 8.0, _w - left.end.x - 14.0, _h - 16.0)
	var mine := "© OPENSTREETMAP CONTRIBUTORS" if not Game.running else ""
	var city: String = facts[0][1] if facts else "MERCATOR"
	match Look.kind:
		"meridian":
			_sheet.draw_polygon([Vector2.ZERO, Vector2(_w * 0.7, 0), Vector2(_w * 0.7, _h + 1), Vector2(0, _h + 1)], [Color(Look.SOOT, 0.75), Color(Look.SOOT, 0), Color(Look.SOOT, 0), Color(Look.SOOT, 0.75)])
			Look.net(_sheet, Rect2(0, 0, _w, _h), 40.0, 0.35)
			Look.corners(_sheet, Rect2(8, 8, _w - 16, _h - 16), 10.0, Color(INK, 0.6), 0.5)
			if not up and facts:
				var y := _h - 46.0 - facts.size() * 10.0
				_tx(Vector2(_w - 30, y), _cut(city, 130.0), INK, 1.5, 1.0, Look.head())
				for i in range(1, facts.size()): _tx(Vector2(_w - 30, y + 6.0 + i * 10.0), _cut(tr(facts[i][0]) + "  " + facts[i][1], 170.0), DIM, 0.9, 1.0)
			if mine: _tx(Vector2(_w - 30 if not up else _w - 20, _h - 24), mine, Color(DIM, 0.9), 0.7, 1.0)
		"sector":
			var rail := _logo_scale() * 0.86 + 9.0
			_box(0, 0, _w + 1, rail, Color(Look.SOOT, 0.9)); _box(0, rail, _w + 1, 0.4, Look.EDGE)
			if up: return
			var p := Rect2(_view.end.x + 14.0, _head_h(), _w - _view.end.x - 34.0, _h - _head_h() - 56.0)
			var live := Game.running        # the stopped game shows through
			if live: _box(p.position.x, p.end.y - 33.0, p.size.x, 33.0, Look.CARD); _sheet.draw_rect(p, Look.EDGE, false, 0.5)
			else: _frame(p, 0.9)
			var shot := Rect2(p.position + Vector2(5, 5), p.size - Vector2(10, 38))
			var tex: Texture2D = _last if _last and not Game.running else null
			if tex: _cover(tex, shot)
			elif not live: Look.hatch(_sheet, shot, Color(GOLD, 0.12), 16.0)
			_tx(Vector2(p.position.x + 9, p.end.y - 29), _cut(city, p.size.x / 2.0), INK, 1.7, 0.0, Look.head())
			_tx(Vector2(p.position.x + 9, p.end.y - 15), mine, DIM, 0.62)
			if facts.size() > 5: facts = facts.filter(func(q: Array) -> bool: return q[0] != "ODD JOBS")
			var n := facts.size() - 1
			for i in n:
				var cell := (p.size.x + 6.0) / n
				var r := Rect2(p.position.x + i * cell, p.end.y + 6.0, cell - 6.0, 27.0)
				_frame(r, 0.9)
				_tx(r.position + Vector2(7, 3), _cut(tr(facts[i + 1][0]), (cell - 16.0) / 0.75), DIM, 0.75)
				_tx(r.position + Vector2(7, 13), _cut(facts[i + 1][1], cell - 16.0), GOLD, 1.0)
		"telemetry":
			# The street, or the stopped game, shows through one of the windows.
			if up: _box(0, 0, _w + 1, _h + 1, Color(Look.BODY, 0.7)); _frame(left, 0.92); return
			var low := 72.0
			var pic := Rect2(rest.position, Vector2(rest.size.x, rest.size.y - low - 6.0))
			for r: Rect2 in [Rect2(0, 0, pic.position.x, _h + 1), Rect2(pic.end.x, 0, 12, _h + 1), Rect2(pic.position.x, 0, pic.size.x, 21.0), Rect2(pic.position.x, pic.end.y, pic.size.x, _h)]: _sheet.draw_rect(r, Look.BODY)
			_frame(left, 0.92)
			_sheet.draw_rect(pic, Color(RED, 0.55), false, 0.4)
			_tx(pic.position + Vector2(7, 2.5), _cut((tr("NOW") if Game.running else tr("LAST SEEN")) + " // " + city, pic.size.x - 14.0), RED, 0.85)
			var half := (pic.size.x - 6.0) / 2.0
			_window(Rect2(pic.position.x, pic.end.y + 6.0, half, low), "STATUS", tr("SAVED") if not Game.running and facts else "")
			for i in range(1, mini(6, facts.size())):
				_tx(Vector2(pic.position.x + 7, pic.end.y + 11.0 + i * 11.0), _cut(tr(facts[i][0]), half * 0.6), DIM, 0.85); _tx(Vector2(pic.position.x + half - 7, pic.end.y + 11.0 + i * 11.0), _cut(facts[i][1], half * 0.4), Look.MONEY if facts[i][0] == "MONEY" else INK, 0.9, 1.0)
			_window(Rect2(pic.position.x + half + 6.0, pic.end.y + 6.0, half, low), "NOTICE")
			var words := _wrap(tr(TIPS[int(_t / 12.0) % TIPS.size()]), (half - 14.0) / 0.85)
			for i in mini(4, words.size()): _tx(Vector2(pic.position.x + half + 13.0, pic.end.y + 22.0 + i * 10.0), words[i], Look.MONEY, 0.85)
			if mine: _tx(Vector2(pic.end.x - 7, _h - 21.0), mine, DIM, 0.58, 1.0)
		"sheet":
			for r: Rect2 in [Rect2(0, 0, left.end.x, _h + 1), Rect2(0, 0, _w + 1, 8), Rect2(0, _h - 8, _w + 1, 9), Rect2(_w - 8, 0, 9, _h + 1)]: _sheet.draw_rect(r, Look.CARD)
			_box(left.position.x, 8, left.size.x, _h - 16, Look.SOOT)
			_sheet.draw_rect(Rect2(8, 8, _w - 16, _h - 16), INK, false, 0.5); _box(left.end.x, 8, 0.5, _h - 16, INK)
			if up: return
			title_block(Rect2(_w - 8 - 132, _h - 8 - 66, 132, 66), "MAIN MENU" if not Game.running else "PAUSED", city, tr("DAY %s") % facts[1][1] if facts else "")
			if mine: _box(left.end.x + 0.5, _h - 20, _len(mine) * 0.7 + 10.0, 12, Look.SOOT); _tx(Vector2(left.end.x + 5.0, _h - 18.5), mine, DIM, 0.7)
## What stands in the corner of every map worth its paper.
func title_block(r: Rect2, sheet: String, city: String, day: String) -> void:
	_sheet.draw_rect(r, Look.SOOT); _sheet.draw_rect(r, INK, false, 0.5)
	var cells: Array[Array] = [["SHEET", sheet], ["SCALE", "1 : 5 000"], ["CITY", city], ["DATE", day if day else "-"], ["SURVEYED BY", "M. Falk"], ["APPROVED", "NO"]]
	var c := Vector2(r.size.x / 2.0, r.size.y / 3.0)
	for i in 6:
		var p := r.position + Vector2(i % 2, i / 2) * c
		if i % 2: _box(p.x, p.y, 0.35, c.y, Color(INK, 0.4))
		if i > 1: _hair(p.x, p.y, c.x, 0.4)
		_tx(p + Vector2(5, 0.5), cells[i][0], DIM, 0.68)
		_tx(p + Vector2(5, 9.5), _cut(tr(cells[i][1]), (c.x - 8.0) / 0.85), INK if i < 5 else RED, 0.85)
func _cover(tex: Texture2D, r: Rect2) -> void:
	var size := Vector2(tex.get_size())
	var part := r.size / maxf(r.size.x / size.x, r.size.y / size.y)
	_sheet.draw_texture_rect_region(tex, r, Rect2((size - part) / 2.0, part))
## A choice on that page.
func _draw_choice(q: Dictionary, y: float, on: bool, c: Color, ty: float) -> void:
	var a := _view.position.x
	var w := _view.size.x
	var h := _tall(q)
	var no := _rows.find(q) + 1
	match Look.kind:
		"meridian":
			var k := clampf((h - 1.0) / PX, 1.3, 1.7)
			var room := w - 14.0
			k = minf(k, k * room / _title_len(q.label, k))
			_tx(Vector2(a, ty), str(no), GOLD if on else DIM, 0.75)
			_tx(Vector2(a + 14.0, ty), q.label, c, k, 0.0, Look.head() if on else Look.text())
			if on:
				var x := a + 14.0 + (_title_len(q.label, k)) + 7.0
				var end := maxf(x + 40.0, _view.end.x + (90.0 if not _upright() else 0.0))
				_sheet.draw_polygon([Vector2(x, ty + 3.7), Vector2(end, ty + 3.7), Vector2(end, ty + 4.3), Vector2(x, ty + 4.3)], [GOLD, Color(GOLD, 0), Color(GOLD, 0), GOLD])
		"sector":
			var r := Rect2(a, y + 1.0, w, h - 3.0)
			_sheet.draw_set_transform(Vector2.ZERO)
			Look.flat(_sheet.get_canvas_item(), Rect2(r.position * _u, r.size * _u), Look.PICK if on else Look.CARD, GOLD if on else Look.EDGE, maxi(1, roundi(_u * 0.4)), roundi(minf(7.0, r.size.y * 0.35) * _u))
			_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
			_tx(Vector2(a + 9.0, ty - 0.5), q.label, c, minf(1.3, 1.3 * (w - 18.0) / _title_len(q.label, 1.3)), 0.0, Look.head())
		"telemetry":
			_box(a, y + 1.0, w, h - 2.0, Look.PICK if on else Look.CARD); _box(a, y + 1.0, 1.0, h - 2.0, GOLD if on else Look.RUST)
			_tx(Vector2(a + 6.0, ty), "[%d]" % no, GOLD if on else Look.RUST.lightened(0.2), 1.0)
			_fit(Vector2(a + 28.0, ty), q.label, c, w - 32.0, 0.0)
		"sheet":
			var x := 8.0
			var long := (_view.end.x + 4.0 if not _upright() else _w - 16.0)
			if on: _box(x, y, long, h, Look.PICK)
			_hair(x, y + h - 0.3, long, 0.35)
			_fit(Vector2(a, ty), q.label, c, w - 4.0, 0.0)
func _draw_gauge(r: Rect2, share: float, on: bool) -> void:
	match Look.kind:
		"meridian":
			var y := r.end.y - 1.6
			_box(r.position.x + 3, y, r.size.x - 6, 0.4, Color(INK, 0.3)); _box(r.position.x + 3, y, (r.size.x - 6) * share, 0.5, Color(INK, 1.0 if on else 0.6)); _box(r.position.x + 2.6 + (r.size.x - 6) * share, y - 1.6, 0.8, 3.4, GOLD)
		"sector": _box(r.position.x + 1, r.position.y + 1, (r.size.x - 2) * share, r.size.y - 2, Color(GOLD, 0.75) if on else Color("2f7385"))
		"telemetry":
			for i in 20: _box(r.position.x + 1 + i * (r.size.x - 2) / 20.0, r.position.y + 1, ((r.size.x - 2) / 20.0 - 0.5) * clampf(share * 20.0 - i, 0.0, 1.0), r.size.y - 2, Color(GOLD, 0.55 if on else 0.3))
		"sheet":        # like the scale of a map
			var c := Look.ON if on else INK
			var y := r.end.y - 3.4
			var w := r.size.x - 6.0
			_sheet.draw_rect(Rect2(r.position.x + 3, y, w, 2.2), c, false, 0.3)
			for i in range(0, 10, 2): _box(r.position.x + 3 + i * w / 10.0, y, w / 10.0 * clampf(share * 10.0 - i, 0.0, 1.0), 2.2, c)
func _draw_logo() -> void:
	if _page != "main": return
	var s := tr("PAUSED") if Game.running else "FELONY ATLAS"
	if Look.kind == "sheet": s = Look.say(s)
	var px := minf(_logo_scale() * (0.85 if Game.running else 1.0) * (Look.k(true) if Look.kind != "street" else 1.0), (_w - 2.0 * _margin()) / Look.wide(Look.head(), s, 1.0))
	if Look.kind in ["sheet", "telemetry"] and not _upright(): px = minf(px, (_view.size.x - 4.0) / Look.wide(Look.head(), s, 1.0))
	var at := Vector2(_margin(), 14.0 + _logo_scale() * 0.72) * _u
	if Look.kind != "street": _logo.draw_string(Look.head(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), INK if Look.kind == "sheet" else Look.ON); return
	_logo.draw_string(Look.head(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), Color.WHITE)
	var m: ShaderMaterial = _logo.material
	m.set_shader_parameter("flicker", 1.0 if Settings.get_value("flashes") else 0.0); m.set_shader_parameter("h", px * _u); m.set_shader_parameter("t", _t)
func _draw_panel() -> void:
	var top := _view.position.y - 30.0
	if Look.kind == "meridian" and _back.visible: _box(0, 0, _w + 1, _h + 1, Color(Look.SOOT, 0.35)); Look.net(_sheet, Rect2(0, 0, _w, _h), 40.0, 0.35); Look.corners(_sheet, Rect2(8, 8, _w - 16, _h - 16), 10.0, Color(INK, 0.5), 0.5)
	if Look.kind != "meridian" or not _back.visible: _panel(Rect2(_view.position.x - 11, top, _view.size.x + 22, _view.end.y + 6.0 - top))
	_tx(Vector2(_view.position.x + 4, top + 9), _title(), INK if Look.kind != "telemetry" and Look.kind != "sector" else GOLD, 2.5, 0.0, Look.head())
	_box(_view.position.x + 4, _view.position.y - 3.0, _view.size.x - 8, 0.6, Color(FIRE, 0.8) if Look.kind != "sheet" else INK)
	if _page != "first": _tx(Vector2(_view.end.x - 4, top + 11), tr("BACK"), GOLD if fmod(_t, 1.6) < 1.2 else DIM, 1.0, 1.0)
func _draw_row(q: Dictionary, y: float, on: bool) -> void:
	var a := _view.position.x
	var b := _view.end.x
	var c: Color = OFF if q.get("off", false) else ((Color("fff6e4") if Look.kind == "street" else Look.over(INK, true) if Look.kind == "sheet" else Look.ON) if on else q.get("color", INK))
	var ty := y + floorf((_tall(q) - 8.0) / 2.0)
	match q.k:
		"item":
			if _page in ["main", "ask", "load"]:
				var front := _page == "main"
				var k := clampf((_tall(q) - 1.0) / PX, 1.4, 2.0) if front else 1.5
				var w := _title_len(q.label, k)
				if front and w > _view.size.x: k *= _view.size.x / w; w = _view.size.x
				var x := a if front else b - w - 8.0 if _page == "load" else _w / 2 - w / 2
				if Look.kind != "street":
					if front: _draw_choice(q, y, on, c, ty)
					else: _box(x - 8.0, y, w + 16.0, _tall(q) - 1.0, Look.PICK if on else Look.CARD); if on: _mark(x - 8.0, y, w + 16.0, _tall(q) - 1.0)
					if not front: _tx(Vector2(x, ty), q.label, c, k, 0.0, Look.head())
					return
				if on: Grit.stroke(_sheet, Rect2(x - 7.0, y + 1.0, w + 16.0, _tall(q) - 2.0), FIRE, _sel * 7)
				_tx(Vector2(x + (3.0 if on and front else 0.0), ty), q.label, c, k, 0.0, Look.head())
			else:
				if on: _mark(a, y, b - a, _tall(q))
				if q.has("world"):
					var tall := _tall(q)
					var shot := Rect2(a + 6, y + 2.0, (tall - 4.0) * 1.6, tall - 4.0)
					var tex := _look_of(q.world)
					_sheet.draw_rect(shot, Color(0, 0, 0, 0.6))
					if tex: _sheet.draw_texture_rect(tex, shot, false, Color.WHITE if on else Color(0.8, 0.8, 0.8))
					_tx(Vector2(shot.end.x + 10, y + tall / 2.0 - 11.0), _cut(q.label, b - shot.end.x - 20), c, 1.15)
					_tx(Vector2(shot.end.x + 10, y + tall / 2.0 + 3.0), _cut(((tr(_mode_name(q.world.mode)) + " · " if q.world.has("mode") else "") + tr("%s, DAY %d, %s") % [q.world.place, q.world.day, Game.money_text(q.world.money)]), (b - shot.end.x - 20) / 0.8), c if on else DIM, 0.8)
					return
				if Look.kind in ["meridian", "sheet", "sector"] and not on: _hair(a, y + _tall(q) - 0.4, b - a)
				_tx(Vector2(a + 10, ty), _cut(q.label, b - a - 40), c)
				if q.get("mark", false): _tx(Vector2(b - 4, ty), "✓", GOLD, 1.0, 1.0)
		"value":
			if on: _mark(a, y, b - a, _tall(q))
			var ink := (GOLD if Look.kind != "sheet" else Look.ON) if on else Color("cdbb94") if Look.kind == "street" else DIM
			if not q.has("step"): _tx(Vector2(a + 10, ty), q.label, c); _tx(Vector2(b - 4, ty), q.value, ink, 1.0, 1.0); return
			var mid := _knob(0, y, _tall(q))
			var left := _knob(-1, y, _tall(q))
			_fit(Vector2(a + 10, ty), q.label, c, left.position.x - a - 16.0, 0.0)
			if Look.kind == "street" or Look.kind in ["sector", "telemetry"] and q.has("gauge"): _box(mid.position.x, mid.position.y, mid.size.x, mid.size.y, Color(0, 0, 0, 0.34))
			if q.has("gauge") and Look.kind != "street": _draw_gauge(mid, q.gauge, on); if on and Look.kind != "sheet": ink = Look.ON
			elif q.has("gauge"):
				_box(mid.position.x, mid.position.y, mid.size.x * q.gauge, mid.size.y, Color(FIRE, 0.85 if on else 0.5))
				# A mark above and below, clear of the letters.
				for end: float in [mid.position.y, mid.end.y - mid.size.y * 0.18]: _box(mid.position.x + (mid.size.x - 1.5) * q.gauge, end, 1.5, mid.size.y * 0.18, INK)
				if on: ink = INK
			_fit(Vector2(mid.get_center().x, ty), q.value, ink, mid.size.x - 6.0, 0.5)
			for part: int in [-1, 1]:
				var r := _knob(part, y, _tall(q))
				var end: bool = q.has("gauge") and (q.gauge <= 0.0 if part < 0 else q.gauge >= 1.0)
				var lit: bool = on and not end and (_hold == part or not Game.touch and _press == Vector2.INF and r.has_point(_over_at))
				_box(r.position.x, r.position.y, r.size.x, r.size.y, GOLD if lit else Color(INK if Look.kind != "sheet" or not on else Look.ON, (0.2 if on else 0.1) if Look.kind != "meridian" else 0.06))
				var m := r.get_center()
				var s := minf(r.size.y * 0.27, 5.0)
				_sheet.draw_colored_polygon(PackedVector2Array([m + Vector2(s * 0.8 * part, 0), m + Vector2(-s * 0.7 * part, -s), m + Vector2(-s * 0.7 * part, s)]), Color("1a1410") if lit else (OFF if end else ink))
			if Look.kind in ["meridian", "sheet", "sector"] and not on: _hair(a, y + _tall(q) - 0.4, b - a)
		"field":
			_tx(Vector2(a + 10, y + _tall(q) - 26.0), q.label, c)
			_field_box(Rect2(a + 8, y + _tall(q) - 16.0, b - a - (116.0 if q.get("narrow", false) else 12.0), 14))
			if on: _box(a, y + 2, 2.0, _tall(q) - 4.0, GOLD)
		"head":
			_tx(Vector2(a + 4, y + 9), q.label, FIRE.lightened(0.15) if Look.kind in ["street", "meridian"] else GOLD if Look.kind != "sheet" else INK, 1.35, 0.0, Look.head())
			_box(a + 4, y + 20, b - a - 8, 0.5, Color(FIRE, 0.45))
		"fact":
			var left: bool = _page == "keys"
			_tx(Vector2(a + 4, ty), q.label, q.color if left else DIM)
			if left: _tx(Vector2(a + 84, ty), _cut(q.value, b - a - 88), INK)
			else: _tx(Vector2(b - 4, ty), _cut(q.value, b - a - 12 - _len(q.label)), q.color, 1.0, 1.0)
		"bar":
			_tx(Vector2(a + 4, ty), _cut(q.label, b - a - 116), INK)
			for i in 21:
				var n := i - 10
				var lit: bool = n == 0 or n > 0 and n <= q.value or n < 0 and n >= q.value
				_box(b - 108 + i * 5, ty, 4, 7, (INK if n == 0 else (q.color if n > 0 else RED)) if lit else Color(INK, 0.12))
		"cards": _draw_cards(q, on)
		"dark": _draw_dark(Rect2(a + 10, y + 2.0, b - a - 14, 30.0))
		"sample":
			_sheet.draw_rect(Rect2(a + 10, y + 1.0, b - a - 14, _tall(q) - 4.0), _pit(0.6))
			_sheet.draw_set_transform(Vector2.ZERO)
			_sheet.draw_string(Look.text(), Vector2(a + 18, y + _tall(q) / 2.0 - 1.0) * _u + Vector2(0, _sample_px() * 0.36), tr("Falk. Can you read this?"), HORIZONTAL_ALIGNMENT_LEFT, (b - a - 28) * _u, _sample_px(), INK)
			_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
		"text": _tx(Vector2(_w / 2, ty), _cut(q.label, b - a), q.color, 1.0, 0.5)
var _shown := {}                   # the pictures of the cards: what is drawn has to stay loaded
func _draw_cards(q: Dictionary, on: bool) -> void:
	var row := _rows.find(q)
	var side: bool = _upright() and q.key != "theme"
	var room := _card(row, 0).size.x
	var texts: Array = q.cards.map(func(o: Array) -> Array: return _wrap(o[2], ((room * 0.5 - 12.0) if side else room - 10.0) / 0.85))
	var most: int = texts.reduce(func(k: int, l: Array) -> int: return maxi(k, l.size()), 0)
	for n: int in q.cards.size():
		var o: Array = q.cards[n]
		var r := _card(row, n)
		var mine: bool = n == q.at
		var hot: bool = on and not Game.touch and r.has_point(_over_at)
		var words: Array = texts[n]
		var p := Rect2(r.position, Vector2(r.size.x * 0.5, r.size.y) if side else Vector2(r.size.x, r.size.y - 21.0 - 10.0 * most)).grow(-2.0)
		_sheet.draw_rect(r, Color(0, 0, 0, 0.5) if Look.kind == "street" else Look.CARD); if mine: _sheet.draw_rect(r, Color(FIRE, 0.3 if Look.kind != "sheet" else 0.12))
		if not _shown.has(o[3]): _shown[o[3]] = load("res://assets/guide/%s.webp" % o[3])
		var tex: Texture2D = _shown[o[3]]
		var size := Vector2(tex.get_size())
		var part := p.size / maxf(p.size.x / size.x, p.size.y / size.y)          # as much of it as fills the frame
		_sheet.draw_texture_rect_region(tex, p, Rect2((size - part) / 2.0, part), Color.WHITE if mine or hot else Color(0.62, 0.62, 0.62))
		if q.key == "camera": _draw_heading(p, o[0])
		elif q.key == "controls": _draw_steps(p, o[0] == "standard")
		var at := Vector2(p.end.x + 8.0, r.position.y + 6.0) if side else Vector2(r.position.x + 6.0, p.end.y + 4.0)
		_tx(at, o[1], GOLD if mine else INK, 1.35, 0.0, Look.head())
		if mine: _tx(Vector2(r.end.x - 5.0, at.y), "✓", GOLD, 1.0, 1.0)
		for i in words.size(): _tx(at + Vector2(0, 14.0 + 10.0 * i), words[i], INK if mine else DIM, 0.85)
		if mine or hot: _sheet.draw_rect(r, Color(GOLD, 1.0 if on and mine else 0.45), false, 1.2)
func _arrow(line: PackedVector2Array, c: Color) -> void:
	var tip := line[-1]
	var u := (tip - line[-2]).normalized()
	var head := func(s: float) -> PackedVector2Array: return PackedVector2Array([tip + u * s * 1.3, tip + u.orthogonal() * s - u * s * 0.4, tip - u.orthogonal() * s - u * s * 0.4])
	_sheet.draw_polyline(line, Color(0, 0, 0, 0.75), 3.4); _sheet.draw_colored_polygon(head.call(4.6), Color(0, 0, 0, 0.75))
	_sheet.draw_polyline(line, c, 1.8); _sheet.draw_colored_polygon(head.call(3.4), c)
## Where the car goes, and where north is.
func _draw_heading(p: Rect2, mode: String) -> void:
	var u := Vector2.UP if mode == "follow" else Vector2.RIGHT
	var m := p.get_center() + u * p.size.y * 0.14
	_arrow([m, m + u * p.size.y * 0.16], Grit.AMBER)
	var c := Vector2(p.end.x - 11.0, p.position.y + 11.0)
	var north := Vector2.LEFT if mode == "follow" else Vector2.UP
	_sheet.draw_circle(c, 9.0, Color(0, 0, 0, 0.7))
	_sheet.draw_colored_polygon([c + north * 8.0, c + north.orthogonal() * 3.0 + north * 1.0, c - north.orthogonal() * 3.0 + north * 1.0], RED)
	_tx(c - north * 3.5 - Vector2(0, 5.0), "N", Grit.BONE, 0.7, 0.5)
## What the keys do to somebody who looks to the upper right.
func _draw_steps(p: Rect2, mouse: bool) -> void:
	var m := p.get_center()
	var k := p.size.y / 100.0
	var look := Vector2.from_angle(-deg_to_rad(40.0))
	var cap := func(at: Vector2, action: String) -> void: _tx(at - Vector2(0, 5.0), Signs.key(action), Grit.BONE, 1.15, 0.5)
	if mouse:
		var to := m + look * 58.0 * k
		for i in range(5, 11): _sheet.draw_line(m + look * i * 4.8 * k, m + look * (i * 4.8 + 2.6) * k, Color("ff6a5a"), 1.0)
		_sheet.draw_arc(to, 4.0, 0, TAU, 20, Color("ff6a5a"), 1.2)
		for i in 4: _sheet.draw_line(to + Vector2.from_angle(i * PI / 2) * 2.4, to + Vector2.from_angle(i * PI / 2) * 6.4, Color("ff6a5a"), 1.2)
		_tx(to + Vector2(13.0, -5.0), Signs.mouse(MOUSE_BUTTON_LEFT), Grit.BONE, 1.3, 0.5)
		for q: Array in [["up", Vector2.UP], ["down", Vector2.DOWN], ["left", Vector2.LEFT], ["right", Vector2.RIGHT]]:
			_arrow([m + q[1] * 17.0 * k, m + q[1] * 27.0 * k], Grit.BONE); cap.call(m + q[1] * 40.0 * k, q[0])
		return
	for q: Array in [["up", 1.0], ["down", -1.0]]:
		_arrow([m + look * q[1] * 19.0 * k, m + look * q[1] * 29.0 * k], Grit.BONE); cap.call(m + look * q[1] * 42.0 * k, q[0])
	for q: Array in [["left", -1.0], ["right", 1.0]]:
		var bow := PackedVector2Array()
		for i in 9: bow.append(m + look.rotated(q[1] * deg_to_rad(28.0 + i * 6.0)) * 27.0 * k)
		_arrow(bow, Grit.AMBER); cap.call(m + look.rotated(q[1] * deg_to_rad(104.0)) * 32.0 * k, q[0])
## The chosen row: a wash of rust that thins out to the right.
func _mark(x: float, y: float, w: float, h: float) -> void:
	if Look.kind != "street":
		_sheet.draw_set_transform(Vector2.ZERO); Look.mark(_sheet.get_canvas_item(), Rect2(Vector2(x, y) * _u, Vector2(w, h) * _u), _u * 0.6)
		_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
		return
	_sheet.draw_polygon([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)], [Color(FIRE, 0.75), Color(FIRE, 0.12), Color(FIRE, 0.12), Color(FIRE, 0.75)])
	_box(x, y, 2.0, h, GOLD)
static func _wrap(s: String, w: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	s = Look.loud(s)
	for word in s.split(" ", false):
		if line and _len(line + " " + word) > w: out.append(line); line = word
		else: line = word if line == "" else line + " " + word
	if line: out.append(line)
	return out
