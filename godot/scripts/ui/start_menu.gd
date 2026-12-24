class_name StartMenu
extends Control
## The main menu and the game menu, drawn as on a DOS machine of the 1990s: fat pixels, an 8 x 8
## font, bevelled steel. Everything is drawn on a sheet of at least 304 x 240 fat pixels, whole
## screen pixels each. Pages are lists of rows, made anew whenever something changes. Keyboard,
## mouse, touch and controller all move the same selection. Choices are kept (Settings).

signal play(path: String)            # a city that is not kept
signal play_world(id: String)

const INK := Color("c8ccd8")
const DIM := Color("7c839a")
const OFF := Color("4c5166")
const GOLD := Color("ffd84a")
const FIRE := Color("ff8a20")
const RED := Color("ff5040")
const STEEL := Color("565d74")
const SONG := "res://assets/radio/techno"
const KEYS := {
	"KEYBOARD": [["W A S D", "WALK, DRIVE"], ["MOUSE", "AIM, FIRE"], ["E", "ENTER, LEAVE, ANSWER"], ["SHIFT", "RUN, FLY DOWN"], ["SPACE", "JUMP, CLIMB, HANDBRAKE, FLY UP"], ["Q", "FIRE"], ["1 - 0", "CHOOSE WEAPON"], ["WHEEL BTN", "NEXT WEAPON"], ["WHEEL", "ZOOM"], ["PG UP DN", "CAMERA ANGLE, ALSO ALT + WHEEL"], ["TAB", "SKIP DIALOG"],
		["CAPS LOCK", "TAXI, AMBULANCE ... : WORK"], ["H", "HORN, TOW ROPE"], ["I", "RADIO STATION"], ["J", "SOUND"], ["Z X", "TANK TURRET"], ["T", "TILT THE CAMERA"], ["F", "CAMERA TURNS WITH YOU"], ["M", "CITY MAP"], ["F2", "PHOTO AND REPLAY"], ["P", "STOP THE TRAFFIC"], ["N , .", "TIME OF DAY"], ["G", "WEATHER"], ["K", "CLASSIC MODE"], ["L", "MOUSE AIM OR TURN"],
		["Y", "TRAFFIC RANGE"], ["R", "PIXELS"], ["B", "GLOW"], ["O", "SHADOWS"], ["U", "BLOOD"], ["V", "TREES"], ["C", "SEMANTIC VIEW"], ["ALT ENTER", "FULL SCREEN"], ["ESC", "THIS MENU"]],
	"GAMEPAD": [["L STICK", "WALK, STEER"], ["R STICK", "TURN AND TILT THE CAMERA"], ["R STICK", "AIM, SEEN FROM ABOVE"], ["RT", "FIRE, THROTTLE"], ["LT", "AIM AHEAD, BRAKE"], ["B", "BRAKE, REVERSE"], ["A", "JUMP, CLIMB, HANDBRAKE"], ["X", "FIRE"], ["Y", "ENTER, LEAVE, ANSWER"], ["LB RB", "WEAPON, TURRET"], ["RB", "TAXI, AMBULANCE ... : WORK"], ["L3", "RUN, RADIO"], ["R3", "HORN"], ["D-PAD", "ZOOM, CAMERA, MAP"], ["B", "SKIP DIALOG"], ["START", "THIS MENU"]],
	"TOUCH": [["LEFT", "STICK: WALK, STEER"], ["RIGHT", "DRAG: TURN AND TILT THE CAMERA"], ["ENTER", "ENTER, LEAVE, ANSWER"], ["FIRE", "FIRE"], ["ARMS", "NEXT WEAPON"], ["WORK", "TAXI, AMBULANCE ... : WORK"], ["JUMP", "JUMP, CLIMB A WALL"], ["3D", "TILTED, TURNING CAMERA"], ["MAP", "CITY MAP"], ["+ -", "ZOOM"], ["MENU", "THIS MENU"]],
}
## Seen from above, driving right: the cursor.
const CAR: Array[String] = [".kkk..kkk..", "rrrrrrrrrr.", "rrwwrrrwrry", "orwwrrrwrrr", "orwwrrrwrrr", "rrwwrrrwrry", "rrrrrrrrrr.", ".kkk..kkk.."]
const PAINT := { "k": Color("101014"), "r": Color("d02a20"), "w": Color("9cc8e8"), "y": Color("fff0a0"), "o": Color("ff5030") }

static var _face: FontFile
var maker := MapMaker.new()
var _maps: Array[Dictionary] = []
var _page := "main"
var _rows: Array[Dictionary] = []
var _sel := 0
var _trail: Array = []             # the pages before this one: [page, selection]
var _scroll := 0.0
var _note := ""
var _note_color := RED
var _share := 0.0
var _busy_text := ""
var _question := {}                # { text, yes }
var _half := 300
var _hills := false
var _device := "KEYBOARD"
var _t := 0.0
var _u := 3.0                      # interface units per fat pixel
var _w := 304.0
var _h := 240.0
var _tops: Array[float] = []       # of the rows, on the sheet without scrolling
var _view := Rect2()               # where the rows are
var _press := Vector2.INF
var _dragged := false
var _stick := false
var _place := LineEdit.new()
var _addr := LineEdit.new()          # where a new world begins
var _name := LineEdit.new()        # of a world
var _seed := LineEdit.new()
var _pool: Array[LineEdit] = [LineEdit.new(), LineEdit.new(), LineEdit.new(), LineEdit.new(), LineEdit.new()]     # for pages with fields of their own
var _puts: Array[Callable] = []    # what happens to their text
var _edits: Array[LineEdit] = [_place, _name, _seed, _addr]
var missions := MissionPages.new(self)
var _worlds: Array[Dictionary] = []
var _world := {}                   # the one looked at
var _picture: ImageTexture
var _at_once := false              # play a city as soon as it is built, without a world
var _back := ColorRect.new()
var _sheet := Control.new()
var _logo := Control.new()
var _tube := ColorRect.new()
var _music := AudioStreamPlayer.new()

## The font in its own size only: glyphs of 8 x 8 pixels without smoothing.
static func face() -> FontFile:
	if _face: return _face
	for f: String in ["press-start-2p-ext", "press-start-2p"]:
		var q: FontFile = load("res://assets/fonts/%s.woff2" % f)
		q.antialiasing = TextServer.FONT_ANTIALIASING_NONE; q.hinting = TextServer.HINTING_NONE; q.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		q.fixed_size = 8; q.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
		q.fallbacks = [_face if _face else ThemeDB.fallback_font] as Array[Font]
		_face = q
	return _face

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	add_child(maker)
	maker.progress.connect(func(t: String) -> void: _busy_text = t)
	_edits.append_array(_pool)
	var parts: Array[Control] = [_back, _sheet, _logo]
	parts.append_array(_edits); parts.append(_tube)
	for c in parts:
		add_child(c)
		if c is LineEdit: continue
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [[_back, "menu_back"], [_logo, "menu_logo"], [_tube, "menu_tube"]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % q[1])
		q[0].material = m
	_sheet.draw.connect(_draw_sheet); _logo.draw.connect(_draw_logo)
	_edit(_place, "TOWN, ADDRESS OR LAT, LON", 80, _get_place)
	_edit(_name, "", 28, _name_done); _edit(_seed, "RANDOM", 24, func() -> void: pass); _edit(_addr, "ANYWHERE", 80, func() -> void: pass)
	_puts.resize(_pool.size())
	for i in _pool.size():
		_edit(_pool[i], "", 200, func() -> void: pass)
		_pool[i].text_changed.connect(func(t: String) -> void: if _puts[i].is_valid(): _puts[i].call(t))
	_name.focus_exited.connect(_name_done)
	_music.bus = "Master"; _music.volume_db = -14.0
	add_child(_music)
	refresh_maps(); refresh_worlds()
	get_window().files_dropped.connect(func(f: PackedStringArray) -> void: if is_visible_in_tree() and not f.is_empty(): _open_file(f[0]))
	visibility_changed.connect(func() -> void: if not visible: _leave_edit())
	resized.connect(_layout)
	_layout.call_deferred()
	_go("main")

func _edit(e: LineEdit, hint: String, most: int, done: Callable) -> void:
	e.placeholder_text = hint; e.max_length = most
	e.add_theme_font_override("font", face())
	e.add_theme_color_override("font_color", GOLD); e.add_theme_color_override("font_placeholder_color", OFF); e.add_theme_color_override("caret_color", GOLD)
	for n: String in ["normal", "focus", "read_only"]: e.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	e.caret_blink = true; e.visible = false
	e.text_submitted.connect(func(_s: String) -> void: e.release_focus(); done.call())
	e.focus_entered.connect(func() -> void: for i in _rows.size(): if _rows[i].get("edit") == e: _sel = i)
func _leave_edit() -> void: for e in _edits: if e.has_focus(): e.release_focus()

# ---------- pages ----------
func _field(label: String, e: LineEdit, tip := "") -> Dictionary: return { "k": "field", "label": label, "edit": e, "act": func() -> void: e.grab_focus(); e.edit(), "tip": tip, "off": false }
## One of the spare fields, showing a text that belongs elsewhere.
func field(i: int, label: String, now: String, put: Callable, tip := "", most := 200) -> Dictionary:
	var e := _pool[i]
	e.max_length = most
	if e.text != now: e.text = now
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
	var by_ := 5 if key == "pitch" else 10
	return { "k": "value", "label": label, "value": ("%d°" if key == "pitch" else "%d %%") % at, "tip": tip, "off": false, "gauge": float(at - span[0]) / (span[1] - span[0]),
		"step": func(by: int) -> void: to.call(at + by * by_), "set": func(t: float) -> void: to.call(roundi(lerpf(span[0], span[1], t) / float(by_)) * by_) }
func _reset_look() -> void:
	for k: String in Settings.LOOK: Settings.put(k, Settings.LOOK[k])
	_build()
func _switch(label: String, key: String, tip := "") -> Dictionary: return _choice(label, key, [[false, "OFF"], [true, "ON"]], tip)
func _own(label: String, value: String, tip: String, step: Callable) -> Dictionary: return { "k": "value", "label": label, "value": value, "tip": tip, "off": false, "step": step }
func _fact(label: String, value: String, color := INK) -> Dictionary: return { "k": "fact", "label": label, "value": value, "color": color }
func _head(label: String) -> Dictionary: return { "k": "head", "label": label }
func _return() -> Dictionary: return _item("BACK", _go_back)

func _build() -> void:
	_rows.clear()
	var r: Array[Dictionary] = []
	match _page:
		"main":
			if Game.running:
				var kept: bool = not Game.save.head.is_empty()
				r = [_item("RESUME", _resume, "" if kept else "THIS CITY IS NOT KEPT"), _item("STATUS", _go.bind("status"), "MONEY, CALLS, WHO LIKES YOU"), _achievements(), _item("OPTIONS", _go.bind("options")), _item("CONTROLS", _go.bind("keys"))]
				r.insert(1, _item("PHOTO AND REPLAY", func() -> void: photo.emit(), "THE LAST 12 SECONDS, FROM ANY SIDE"))
				if Game.news.paper: r.insert(1, _item("NEWSPAPER", func() -> void: read.emit(), "WHAT YOU DID, ACCORDING TO OTHERS"))
				r.insert(-2, _item("MISSIONS", _go.bind("missions"), "WRITE YOUR OWN AND PLAY THEM"))
				if kept: r.insert(2, _item("SAVE A COPY", _copy_running, "THE WORLD SAVES ITSELF. A COPY IS A WAY BACK"))
				r.append(_item("SAVE AND QUIT", func() -> void: leave.emit()) if kept else _item("QUIT TO TITLE", _ask.bind("LEAVE THIS CITY?", func() -> void: leave.emit())))
			else:
				if _worlds:
					r = [_item("CONTINUE", func() -> void: play_world.emit(_worlds[0].id), tr("%s: DAY %d IN %s") % [_worlds[0].name, _worlds[0].day, _worlds[0].place]), _item("WORLDS", _go.bind("worlds"), tr("%d SAVED") % _worlds.size())]
				r.append_array([_item("NEW WORLD", _new_world, "A CITY, A SEED, AND ALL YOU DO THERE", _maps.is_empty()), _item("MISSIONS", _go.bind("missions"), "WRITE YOUR OWN AND PLAY THEM"), _achievements(), _item("OPTIONS", _go.bind("options")), _item("CONTROLS", _go.bind("keys")), _item("CREDITS", _go.bind("credits"))])
				if not OS.has_feature("web"): r.append(_item("QUIT", func() -> void: get_tree().quit()))
		"worlds":
			for w in _worlds: r.append(_item(w.name, _look.bind(w), tr("%s, DAY %d, %s") % [w.place, w.day, Game.money_text(w.money)]))
			r.append(_item("NEW WORLD", _new_world)); r[-1].color = Color("8ef0a0")
			r.append(_return())
		"world":
			var secs := int(_world.secs)
			r = [_item("PLAY", func() -> void: play_world.emit(_world.id)), _field("NAME", _name, "TYPE TO RENAME"),
				_item("COPY", func() -> void: _copied(SaveGame.copy(_world.id)), "A SECOND WORLD, THE SAME SO FAR"),
				_item("START OVER", _ask.bind("BACK TO DAY ONE?", func() -> void: SaveGame.reset(_world.id); _to_worlds(tr("%s STARTS ANEW") % _world.name)), "THE SAME CITY AND SEED, NOTHING DONE YET"),
				_item("DELETE", _ask.bind("DELETE THIS WORLD?", func() -> void: SaveGame.remove(_world.id); _to_worlds(tr("%s IS GONE") % _world.name)), "FOR GOOD. THE CITY'S MAP STAYS"),
				_return(), _head("SO FAR"), _fact("CITY", _world.place), _fact("SIZE", _km(_world.half)), _fact("SEED", str(_world.seed)), _fact("DAY", str(_world.day)), _fact("PLAYED", "%d:%02d H" % [secs / 3600, secs / 60 % 60]),
				_fact("MONEY", Game.money_text(_world.money), Color("8ef0a0")), _fact("MISSIONS", str(_world.missions)), _fact("LAST VISIT", Time.get_datetime_string_from_unix_time(int(_world.played) + Time.get_time_zone_from_system().bias * 60, true).left(16))]
			r[1].narrow = true
		"create":
			var m := _map()
			_name.placeholder_text = str(m.get("title", "")).to_upper()
			r = [_field("NAME", _name), _item(tr("CITY: %s") % m.get("title", tr("NONE")), _go.bind("city"), tr("%s. CHOOSE ANOTHER OR BUILD ONE") % _km(m.get("half", 0.0))), _field("SEED", _seed, "THE SAME SEED, THE SAME START. WORDS WORK TOO"),
				_field("YOUR ADDRESS", _addr, "OPTIONAL: YOU LIVE AND START THERE. LOOKED UP ON OPENSTREETMAP"),
				_item("CREATE", _create, "TIME, WEATHER AND CLASSIC MODE START AS IN OPTIONS", m.is_empty()), _return()]
			r[4].color = Color("8ef0a0")
		"city":
			for m in _maps:
				var q := _item(m.title, func() -> void: Settings.put("map", m.id); _go_back(), _km(m.half))
				q.mark = m.id == Settings.get_value("map")
				r.append(q)
			r.append(_item("BUILD A NEW CITY", _go.bind("new"), "ANY PLACE ON OPENSTREETMAP")); r[-1].color = Color("8ef0a0")
			r.append(_return())
		"new":
			var sizes: Array[int] = []
			for h: int in [150, 200, 300, 500, 1000, 1500, 2000]: if h <= MapMaker.max_half(): sizes.append(h)
			r = [_field("PLACE", _place, "TYPE A NAME, THEN BUILD IT"),
				_own("SIZE", _km(_half), "LARGE AREAS TAKE MINUTES, ONCE", func(by: int) -> void: _half = sizes[posmod(sizes.find(_half) + by, sizes.size())]),
				_own("HILLS", "ON" if _hills else "OFF", "REAL ELEVATION", func(_by: int) -> void: _hills = not _hills),
				_item("BUILD IT", _get_place)]
			if not OS.has_feature("web"): r.append(_item("OPEN A FILE", _pick_file, ".OSM, OVERPASS JSON OR .FMAP. DROPPING IT HERE WORKS TOO"))
			r.append(_return())
		"options":
			r = [_head("GAME"),
				_choice("LANGUAGE", "language", [["auto", "AUTOMATIC"], ["en", "ENGLISH"], ["de", "DEUTSCH"]], "AUTOMATIC: AS THE SYSTEM"),
				_switch("CLASSIC MODE", "classic", "STORY, POLICE, WEAPONS AND A TANK"),
				_choice("TIME OF DAY", "time", [["dawn", "DAWN"], ["day", "DAY"], ["dusk", "DUSK"], ["night", "NIGHT"]]),
				_choice("WEATHER", "weather", [["cycle", "CHANGING"], ["clear", "CLEAR"], ["fog", "FOG"], ["rain", "RAIN"], ["storm", "STORM"], ["snow", "SNOW"], ["blizzard", "BLIZZARD"]]),
				_choice("TRAFFIC", "traffic_radius", [[150, "150 M"], [250, "250 M"], [400, "400 M"], [600, "600 M"], [0, "ALL"]], "HOW FAR AROUND YOU THE CITY LIVES"),
				_choice("CAMERA", "camera", [["above", "FROM ABOVE"], ["tilt", "TILTED"], ["follow", "TURNING"]], "TURNING: TILTED, WITH YOUR VIEW AHEAD ALWAYS UP"),
				_slide("CAMERA ANGLE", "pitch", "OF THE TILTED CAMERA. LOWER: MORE HORIZON"),
				_choice("CARS AND PEOPLE", "size", [[100, "100 %"], [90, "90 %"], [80, "80 %"], [70, "70 %"], [60, "60 %"], [50, "50 %"]], "SMALLER: WIDER ROADS, MORE ROOM TO DRIVE"),
				_switch("FUEL", "fuel", tr("VEHICLES RUN DRY. FILLING STATIONS EARN SOMETHING") + (tr(". FROM THE NEXT START") if Game.running else "")),
				_switch("MINIMAP", "minimap"),
				_switch("BLOOD", "blood"),
				_switch("CHRISTMAS", "xmas", tr("24 DECEMBER, SNOW AND LIGHTS") + (tr(". FROM THE NEXT START") if Game.running else ""))]
			if not Settings.touch: r.insert(7, _choice("CONTROLS", "controls", [["standard", "MOUSE"], ["turn", "TURN"]], "MOUSE: FACE THE CROSSHAIR. TURN: A AND D TURN, W AND S WALK"))
			r.append_array([_head("PICTURE"), _choice("STYLE", "style", [["gritty", "GRITTY"], ["clean", "CLEAN"]], "GRITTY: DUST BY DAY, VIOLET NIGHTS. CLEAN: AS IT WAS"), _switch("SHADOWS", "shadows"), _switch("REFLECTIONS", "mirrors", "LAMPS AND SIGNS IN WET STREETS. DESKTOP ONLY"), _switch("SOFT CORNERS", "contact", "DARKER WHERE THINGS MEET. DESKTOP ONLY"), _choice("TEXTURES", "textures", [["fine", "FINE"], ["plain", "PLAIN"]], "FINE: RELIEF AND FULL SIZE, TAKES MORE GRAPHICS MEMORY"), _choice("LEAVES", "leaves", [["green", "EVERGREEN"], ["season", "BY SEASON"]], "BY SEASON: BLOSSOM, AUTUMN, BARE IN WINTER"), _item("CONTRAST AND COLOUR", _go.bind("look"), "SUN AND SHADE, CONTRAST, SATURATION"), _switch("GLOW", "glow", "BLOOM AND COLOUR GRADE")] + ([_choice("LAMPS", "lighting", [["full", "ALL REAL"], ["near", "NEAREST"]], "NEAREST: FASTER, LIGHT FURTHER AWAY IS PAINTED")] if RenderingServer.get_current_rendering_method() == "forward_plus" else []) + [ _switch("PIXELS", "retro", "THE WHOLE GAME LIKE THIS MENU"), _switch("COMIC EFFECTS", "comic", "POW! INK, BIG WORDS AND A SHAKY CAMERA"), _switch("OUTLINES", "outline", "INK LINES AROUND CARS, PEOPLE AND THINGS. LOOKS LIKE A COMIC"),
				_head("SOUND"), _choice("VOLUME", "volume", [[0, "0"], [25, "25"], [50, "50"], [80, "80"], [100, "100"]]), _switch("SOUND", "sound"), _switch("CAR RADIO", "radio"), _switch("MENU MUSIC", "music"),
				_return()])
			if Game.running:
				r.insert(-1, _head("STORY")); r.insert(-1, _item("FORGET MISSIONS", _ask.bind("START THE STORY OVER?", func() -> void: Game.story.forget(); _go_back(); _say("THE STORY BEGINS ANEW", GOLD)), "THE STORY STARTS FROM THE FIRST CALL"))
			else: for q in r: if q.label in ["CLASSIC MODE", "TIME OF DAY", "WEATHER"]: q.tip = "FOR NEW WORLDS. SAVED ONES KEEP THEIR OWN"
		"look": r = [_slide("SUN AND SHADE", "shade", "HOW MUCH DARKER SHADE IS THAN SUNLIGHT, BY DAY"), _slide("CONTRAST", "contrast", "OF THE WHOLE PICTURE"), _slide("SATURATION", "saturation", "0 %: BLACK AND WHITE"),
			_item("AS IT WAS", func() -> void: _reset_look(), "BACK TO THE DEFAULTS"), _return()]
		"status": r = _status_rows()
		"feats": r = _feat_rows()
		"cheats": r = _cheat_rows()
		"keys":
			r.append(_own("DEVICE", _device, "", func(by: int) -> void: _device = KEYS.keys()[posmod(KEYS.keys().find(_device) + by, KEYS.size())]))
			for q: Array in KEYS[_device]: r.append(_fact(q[0], q[1], GOLD))
		"credits":
			for s: String in ["FELONY ATLAS", "", "MAP DATA", "(C) OPENSTREETMAP CONTRIBUTORS", "OPEN DATABASE LICENSE", "OPENSTREETMAP.ORG/COPYRIGHT", "", "ELEVATION", "TERRAIN TILES, AWS OPEN DATA", "", "ENGINE", "GODOT", "", "LETTERS", "PRESS START 2P, CODEMAN38", "BANGERS, VERNON ADAMS", "SIL OPEN FONT LICENSE", "", "SOUND, MUSIC AND VOICES", "SYNTHESISED", "", "NO CARTOGRAPHERS WERE HARMED"]:
				r.append({ "k": "text", "label": s, "color": GOLD if s in ["FELONY ATLAS", "MAP DATA", "ELEVATION", "ENGINE", "LETTERS", "SOUND, MUSIC AND VOICES"] else INK })
		"ask": r = [_item("NO", _go_back), _item("YES", _question.yes)]
		"load": if maker.busy: r = [_item("CANCEL", maker.cancel)]
		"missions", "mission", "step": r = missions.rows(_page)
	for q in r:
		for k: String in ["label", "value", "tip"]: if q.get(k) is String and q[k]: q[k] = tr(q[k])
	_rows = r
	_sel = clampi(_sel, 0, maxi(0, _rows.size() - 1))
	if _rows and not _can(_sel): _step(1)
	_place_rows()
func _achievements() -> Dictionary: return _item("ACHIEVEMENTS", _go.bind("feats"), tr("%d OF %d. EACH UNLOCKS A CHEAT") % [Game.feats.done.size(), Feats.LIST.size()])
func _feat_rows() -> Array[Dictionary]:
	var f := Game.feats
	var r: Array[Dictionary] = [_item("CHEATS", _go.bind("cheats"), "AS MANY AS YOU EARNED", f.done.is_empty())]
	r[0].color = Color("8ef0a0")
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
func _cheat_rows() -> Array[Dictionary]:
	var f := Game.feats
	var r: Array[Dictionary] = []
	for id: String in Feats.LIST:
		var c: String = Feats.LIST[id].cheat
		var q: Dictionary = Feats.CHEATS[c]
		if not f.done.has(id): r.append(_item(tr(q.name).to_upper(), func() -> void: pass, tr("LOCKED: %s") % tr(Feats.LIST[id].how))); r[-1].color = DIM; continue
		if q.has("once"): r.append(_item(tr(q.name).to_upper(), _use_cheat.bind(c), q.what if f.usable(c) else "IN A RUNNING GAME WITH CLASSIC MODE" if q.has("armed") else "IN A RUNNING GAME ONLY", not f.usable(c)))
		else: r.append(_own(tr(q.name).to_upper(), "ON" if f.on(c) else "OFF", q.what, func(_by: int) -> void: f.use(c)))
		r[-1].cheat = c
	r.append(_return())
	return r
func _status_rows() -> Array[Dictionary]:
	var k := Game.classic
	var j := Game.jobs
	var s := Game.story
	var secs := int(Game.now)
	var r: Array[Dictionary] = [_fact("CITY", Game.world.package.manifest.title), _fact("MONEY", Game.money_text(Game.money), Color("8ef0a0")), _fact("DAY", str(Game.world.day)), _fact("TIME PLAYED", "%d:%02d" % [secs / 60, secs % 60]), _fact("ODD JOBS", str(j.done))]
	if Game.save.head: r.push_front(_fact("WORLD", Game.save.head.name))
	r.append(_fact("TASK OF THE DAY", Game.daily.text() + (" ✓" if Game.daily.done else " · %d/%d" % [Game.daily.n, Game.daily.goal()]), GOLD))
	if not k.on: return r
	r.append(_head("STORY"))
	r.append(_fact("MISSIONS DONE", str(s.told())))
	if j.state == "active": r.append(_fact("NOW", j.job.title, GOLD))
	else: for m in s.available(): r.append(_fact("CALL WAITING", m.title, GOLD))
	r.append(_head("WHO LIKES YOU"))
	for f: String in s.rep: r.append({ "k": "bar", "label": Story.data.factions[f].name, "value": s.rep[f], "color": Color(Story.data.factions[f].color).lightened(0.25) })
	r.append(_head("RECORD"))
	for q: Array in [["SHOTS", "shots"], ["KNOCKED DOWN", "knockdowns"], ["WRECKS", "wrecks"], ["ARRESTED", "arrests"], ["HOSPITAL", "knockouts"]]: r.append(_fact(q[0], str(k.stats[q[1]])))
	return r
static func _km(half: float) -> String: return "%.1f X %.1f KM" % [half / 500.0, half / 500.0] if half >= 500.0 else "%d X %d M" % [2 * half, 2 * half]
func _map() -> Dictionary:
	for m in _maps: if m.id == Settings.get_value("map"): return m
	return _maps[0] if _maps else {}
## Pages to read: up and down scroll.
func _reading() -> bool: return _page in ["status", "keys", "credits"]
func _title() -> String: return tr({ "worlds": "WORLDS", "world": "WORLD", "create": "NEW WORLD", "city": "SELECT CITY", "new": "NEW CITY", "options": "OPTIONS", "look": "LOOK", "status": "STATUS", "feats": "ACHIEVEMENTS", "cheats": "CHEATS", "keys": "CONTROLS", "credits": "CREDITS", "ask": "SURE?", "load": "PLEASE WAIT", "missions": "MISSIONS", "mission": "MISSION", "step": "STEP" }.get(_page, ""))

# ---------- moving around ----------
signal leave
signal photo
signal read                        # the newspaper
signal locate(done: Callable)      # a place on the city map
func _go(page: String) -> void:
	if page != _page: _trail.append([_page, _sel]); _beep("menu_ok")
	_page = page; _sel = 0; _scroll = 0.0; _note = ""
	_build()
func _go_back() -> void:
	if _page == "load" and maker.busy: maker.cancel(); return
	_beep("menu_back")
	_leave_edit()
	if _trail.is_empty():
		if Game.running: _resume()
		elif OS.has_feature("mobile"): get_tree().quit()
		return
	var q: Array = _trail.pop_back()
	_page = q[0]; _sel = q[1]; _scroll = 0.0; _note = ""
	_build(); _follow()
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
func back() -> void: _go_back()
func _resume() -> void: visible = false

# ---------- worlds ----------
func refresh_worlds() -> void: _worlds = SaveGame.list(); _build()
func _new_world() -> void:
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
	var id := SaveGame.create(_name.text if _name.text.strip_edges() else m.title, m, _seed.text, home)
	if id == "": _say("THIS WORLD CANNOT BE SAVED HERE"); return
	play_world.emit(id)
func _look(w: Dictionary) -> void:
	_world = w; _name.text = w.name; _name.placeholder_text = ""
	_picture = null
	var img := Image.new()
	if w.picture and img.load_png_from_buffer(w.picture) == OK: _picture = ImageTexture.create_from_image(img)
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

func _can(i: int) -> bool: return i >= 0 and i < _rows.size() and _rows[i].k in ["item", "value", "field"] and not _rows[i].get("off", false)
func _step(by: int) -> void:
	if _reading(): _scroll = clampf(_scroll + by * _rh() * 2.0, 0.0, _over()); return
	for i in _rows.size():
		_sel = posmod(_sel + by, _rows.size())
		if _can(_sel): break
	_follow()
const GAUGE := 60.0
func _gauge_x() -> float: return _view.end.x - 4.0 - 8.0 * 8.0 - GAUGE
func _shift(by: int) -> void:
	if not _can(_sel) or _rows[_sel].k != "value": return
	_rows[_sel].step.call(by)
	_note = ""
	_beep("menu_move"); _build()
func _enter() -> void:
	if not _can(_sel): return
	if _rows[_sel].k == "value": _shift(1)
	else: _rows[_sel].act.call()
## Ahead of the game's own keys, as this node is deeper in the tree.
func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventKey and e.alt_pressed: return
	if e is InputEventJoypadMotion:
		if e.axis == JOY_AXIS_LEFT_Y or e.axis == JOY_AXIS_LEFT_X:
			if absf(e.axis_value) > 0.6 and not _stick:
				_stick = true
				if e.axis == JOY_AXIS_LEFT_X: _shift(int(signf(e.axis_value)))
				else: _step(int(signf(e.axis_value))); _beep("menu_move")
			elif absf(e.axis_value) < 0.3: _stick = false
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
	var q: Vector2 = e.position / _u
	if e is InputEventMouseMotion:
		if _press != Vector2.INF and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if absf(q.y - _press.y) > (maxf(5.0, 14.0 / _u) if Game.touch else 5.0): _dragged = true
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
				return
			var stray := _press == Vector2.INF     # the finger that opened the menu lets go
			_press = Vector2.INF
			if _dragged or stray: return
			_leave_edit()
			if _title() and _page != "ask" and q.y < _view.position.y - 6.0 and q.y > _view.position.y - 30.0 and q.x > _view.end.x - 60.0: _go_back(); return
			var i := _row_at(q)
			if i < 0: return
			_sel = i
			if _rows[i].has("gauge") and absf(q.x - _gauge_x() - GAUGE / 2.0) < GAUGE / 2.0 + 4.0:
				_rows[i].set.call(clampf((q.x - _gauge_x()) / GAUGE, 0.0, 1.0)); _note = ""
				_beep("menu_move"); _build()
			elif _rows[i].k == "value": _shift(-1 if q.x < _view.end.x - _rows[i].value.length() * 8.0 - 8.0 and q.x > _view.get_center().x else 1)
			else: _enter()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: _go_back()
	accept_event()

# ---------- making and loading maps ----------
func _wait(text: String) -> void:
	_busy_text = tr(text); _share = 0.0
	_page = "load"; _sel = 0; _scroll = 0.0; _note = ""
	_build()
func _get_place() -> void:
	if maker.busy: return
	_wait.call_deferred("SEARCHING")
	var p := await maker.search(_place.text)
	_wait("ASKING OPENSTREETMAP" if p else "")
	_made(await maker.make_online(p, _half, _hills) if p else "")
## From the command line or the page's address.
func get_place(text: String) -> void: _place.text = text; _at_once = true; _get_place()
func _open_file(f: String) -> void:
	if maker.busy: return
	if f.get_extension().to_lower() == "json" and missions.take(FileAccess.get_file_as_string(f) if FileAccess.get_size(f) < Custom.BIGGEST else "", false): return
	_wait.call_deferred("READING THE FILE")
	_made(await maker.make_file(f))
func _made(path: String) -> void:
	var once := _at_once
	_at_once = false
	if path == "": _root("new"); _trail = [["main", 0], ["create", 1], ["city", 0]]; _say(maker.error); return
	Settings.put("map", path.get_file().get_basename())
	refresh_maps()
	if once: play.emit(path); return
	_root("create"); _trail = [["main", 0]]; _sel = 4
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
	_maps = MapPackage.list()
	_build()
func progress(text: String, share: float) -> void:
	if _page != "load": _wait(text)
	_busy_text = tr(text); _share = share
	_sheet.queue_redraw()
func failed(text: String) -> void: refresh_worlds(); _root(); _say(text)
## Back at the title: no city is running.
func title() -> void: refresh_worlds(); _root(); visible = true

# ---------- drawing ----------
## Height of a row: for a finger about 40 interface units (7 mm on a phone), on the first page
## as much of that as fits without scrolling.
func _rh() -> float:
	if not (Settings.touch or Game.touch): return 14.0
	var want := clampf(floorf(40.0 / _u), 20.0, 40.0)
	return clampf(floorf((_h - 82.0) / maxi(1, _rows.size())) - 2.0, 14.0, want) if _page == "main" else want
func _tall(q: Dictionary) -> float:
	match q.k:
		"field": return maxf(28.0, _rh() + 10.0)
		"head": return 22.0
		"text": return 12.0
		"fact", "bar": return 13.0
	return _rh() + (2.0 if _page in ["main", "ask"] else 0.0)
func _over() -> float: return maxf(0.0, ceilf(_tops[-1] + _tall(_rows[-1]) - _view.end.y - 0.1) if _rows else 0.0)
func _follow() -> void:
	if _sel >= _tops.size(): return
	# The heading above comes into view with the first row of its group.
	var a := _tops[_sel] - (22.0 if _sel > 0 and _rows[_sel - 1].k == "head" else 0.0)
	_scroll = clampf(_scroll, _tops[_sel] + _tall(_rows[_sel]) - _view.end.y, a - _view.position.y)
	_scroll = clampf(_scroll, 0.0, _over())
func _layout() -> void:
	var c := get_window().content_scale_factor
	var s := size * c
	_u = maxf(1.0, floorf(minf(s.x / 304.0, s.y / 240.0))) / c
	_w = floorf(size.x / _u); _h = floorf(size.y / _u)
	for m: Control in [_back, _tube]: (m.material as ShaderMaterial).set_shader_parameter("size", size / _u)
	for e in _edits: e.add_theme_font_size_override("font_size", roundi(8 * _u))
	_place_rows(); _follow()
func _logo_scale() -> float: return floorf(minf(5.0, minf((_w - 24.0) / 48.0, (_h - 50.0 - _rows.size() * (_rh() + 2.0)) / 17.0)))
func _place_rows() -> void:
	_tops.clear()
	var tall := 0.0
	for q in _rows: _tops.append(tall); tall += _tall(q)
	if _page == "main":
		var top := 12.0 + _logo_scale() * 17.0 + 8.0
		_view = Rect2(_w / 2 - 110, top + maxf(0.0, (_h - 28.0 - top - tall) * 0.4), 220, minf(tall, _h - 28.0 - top))
	elif _page == "look":          # low, so that the game shows above it
		var w := minf(_w - 24.0, 320.0)
		_view = Rect2((_w - w) / 2 + 6.0, maxf(36.0, _h - 40.0 - tall), w - 12.0, minf(tall, _h - 76.0))
	elif _page in ["ask", "load"]: _view = Rect2(_w / 2 - 110, _h / 2 + 12.0, 220, tall)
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
		e.position = Vector2(_view.position.x + 14.0, y + _tall(_rows[i]) - 17.0) * _u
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
	_place_edits()
	_back.visible = not (_page == "look" and Game.running); _tube.visible = _back.visible
	var m: ShaderMaterial = _back.material
	m.set_shader_parameter("t", _t); m.set_shader_parameter("paused", Game.running)
	_sheet.queue_redraw(); _logo.queue_redraw()

func _tx(at: Vector2, s: String, color: Color, k := 1.0, align := 0.0) -> void:
	s = s.to_upper()
	var x := at.x - align * _len(s) * k
	for q: Array in [[k, Color(0, 0, 0, 0.85 * color.a)], [0.0, color]]:
		_sheet.draw_set_transform(Vector2(roundf(x) + q[0], roundf(at.y) + q[0]) * _u, 0.0, Vector2.ONE * _u * k)
		_sheet.draw_string(face(), Vector2(0, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, q[1])
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
static func _len(s: String) -> float: return face().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
static func _cut(s: String, w: float) -> String:
	if _len(s) <= w: return s
	while s and _len(s + "..") > w: s = s.left(-1)
	return s + ".."
func _box(x: float, y: float, w: float, h: float, c: Color) -> void: _sheet.draw_rect(Rect2(x, y, w, h), c)
## Bevelled: light from the top left, or pressed in.
func _bevel(r: Rect2, fill: Color, up := true, d := 2.0) -> void:
	var lit := fill.lightened(0.35)
	var dark := fill.darkened(0.6)
	_box(r.position.x, r.position.y, r.size.x, r.size.y, dark if up else lit)
	_box(r.position.x, r.position.y, r.size.x - d, r.size.y - d, lit if up else dark)
	_box(r.position.x + d, r.position.y + d, r.size.x - 2 * d, r.size.y - 2 * d, fill)
func _car(x: float, y: float) -> void:
	for j in CAR.size(): for i in CAR[j].length(): if PAINT.has(CAR[j][i]): _box(x + i, y + j, 1, 1, PAINT[CAR[j][i]])

func _draw_sheet() -> void:
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
	var hot := GOLD if fmod(_t, 0.4) < 0.2 else FIRE
	if _page == "main": _draw_shade()
	elif _page in ["ask", "load"]:
		_bevel(Rect2(_w / 2 - 128, _h / 2 - 36, 256, 60.0 + _view.size.y), STEEL)
		_bevel(Rect2(_w / 2 - 122, _h / 2 - 30, 244, 48.0 + _view.size.y), Color("14161f"), false, 1.0)
		if _page == "ask": _tx(Vector2(_w / 2, _h / 2 - 14), _question.text, GOLD, 1.0, 0.5)
		else:
			_tx(Vector2(_w / 2, _h / 2 - 22), _cut(_busy_text.to_upper(), 232), GOLD, 1.0, 0.5)
			_bevel(Rect2(_w / 2 - 105, _h / 2 - 8, 210, 14), Color("0a0b10"), false, 1.0)
			for i in 25:
				# Blocks fill up, or run to and fro while nobody knows how long it takes.
				var lit := i < _share * 25.0 if _share > 0.0 else absf(i - 12.5 - 11.0 * sin(_t * 2.5)) < 2.0
				if lit: _box(_w / 2 - 102 + i * 8.2, _h / 2 - 5, 7, 8, Color("d02a20").lerp(GOLD, i / 25.0))
	else: _draw_panel()
	for i in _rows.size():
		var y := _tops[i] - _scroll
		if y < _view.position.y - 0.5 or y + _tall(_rows[i]) > _view.end.y + 0.5: continue
		_draw_row(_rows[i], y, i == _sel and not (_reading() and _rows[i].k != "value"), hot)
	if _page == "world" and _scroll < 1.0:
		var at := Rect2(_view.end.x - 102, _view.position.y + 2, 100, 64)
		_bevel(at, STEEL)
		if _picture: _sheet.draw_texture_rect(_picture, at.grow(-2), false)
		else: _box(at.position.x + 2, at.position.y + 2, 96, 60, Color("0a0b10")); _tx(at.get_center() - Vector2(0, 4), tr("DAY %d") % _world.day, DIM, 1.0, 0.5)
	if _over() > 0.0:
		var x := _view.end.x + 1.0
		var share := _view.size.y / (_view.size.y + _over())
		_box(x, _view.position.y, 3, _view.size.y, Color("08090d"))
		_box(x, _view.position.y + _scroll * share, 3, _view.size.y * share, STEEL.lightened(0.3))
	# What the row does, or what went wrong.
	var tip: String = _note if _note else (_rows[_sel].get("tip", "") if _can(_sel) else "")
	var lines := _wrap(tip.to_upper(), _w - 24.0)
	if lines or _page == "main" and not Game.running: _box(0, _h - 34, _w + 1, 35, Color(0.01, 0.01, 0.03, 0.72))
	for i in mini(2, lines.size()): _tx(Vector2(_w / 2, _h - 31 + i * 10 + (5 if lines.size() == 1 else 0)), lines[i], _note_color if _note else INK, 1.0, 0.5)
	if _page == "main" and not Game.running: _tx(Vector2(_w / 2, _h - 9), _cut("(C) OPENSTREETMAP CONTRIBUTORS", _w - 8), DIM, 1.0, 0.5)
func _draw_shade() -> void:
	for i in 4: _box(_view.position.x - 20 + i * 3, _view.position.y - 8 + i * 2, _view.size.x + 40 - i * 6, _view.size.y + 14 - i * 4, Color(0, 0, 0.03, 0.2))
	# The extrusion of the letters; their face is drawn by the logo's own shader.
	for q: Array in _letters():
		var k: float = q[3]
		for d in range(int(k) + 2, -1, -1):
			var c := Color("05050a") if d > k else Color("5a0c10").lerp(Color("a01c14"), 1.0 - d / k)
			_sheet.draw_set_transform(Vector2(q[1] + d, q[2] + d) * _u, 0.0, Vector2.ONE * _u * k)
			_sheet.draw_string(face(), Vector2(0, 8), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
		for o: Vector2 in [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]:
			_sheet.draw_set_transform((Vector2(q[1], q[2]) + o) * _u, 0.0, Vector2.ONE * _u * k)
			_sheet.draw_string(face(), Vector2(0, 8), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("14060a"))
	_sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _u)
## [text, x, y, scale]
func _letters() -> Array:
	var k := _logo_scale()
	if Game.running: return [[tr("PAUSED"), roundf(_w / 2 - 4 * tr("PAUSED").length() * k + k / 2), 12.0 + roundf(k * 4.5), k]]
	return [["FELONY", roundf(_w / 2 - 24 * k + k / 2), 12.0, k], ["ATLAS", roundf(_w / 2 - 20 * k + k / 2), 12.0 + 9 * k, k]]
func _draw_logo() -> void:
	if _page != "main": return
	var m: ShaderMaterial = _logo.material
	for q: Array in _letters():
		_logo.draw_set_transform(Vector2(q[1], q[2]) * _u, 0.0, Vector2.ONE * _u * q[3])
		_logo.draw_string(face(), Vector2(0, 8), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	m.set_shader_parameter("y0", 0.0); m.set_shader_parameter("h", 8.0)
	m.set_shader_parameter("glint", fmod(_t, 5.0) * 60.0 - 10.0)
func _draw_panel() -> void:
	var r := _view.grow_individual(6, 0, 6, 0)
	var top := _view.position.y - 30.0
	var all := Rect2(r.position.x - 5, top, r.size.x + 10, _view.end.y + 4.0 - top)
	_bevel(all, STEEL)
	_bevel(Rect2(r.position.x - 1, top + 25, r.size.x + 2, _view.end.y - top - 25.0), Color(0.055, 0.06, 0.09), false, 1.0)
	for x: float in [all.position.x + 5, all.end.x - 8]: for y: float in [top + 5.0, all.end.y - 6]: _box(x, y, 2, 2, STEEL.darkened(0.6)); _box(x, y, 1, 1, STEEL.lightened(0.5))
	_tx(Vector2(r.position.x + 8, top + 5), _title(), GOLD, 2.0 if _w > 330 else 1.0)
	_tx(Vector2(r.end.x - 8, top + 9), tr("BACK"), INK if fmod(_t, 1.2) < 0.9 else FIRE, 1.0, 1.0)
func _draw_row(q: Dictionary, y: float, on: bool, hot: Color) -> void:
	var a := _view.position.x
	var b := _view.end.x
	var c: Color = OFF if q.get("off", false) else (hot if on else q.get("color", INK))
	var ty := y + floorf((_tall(q) - 8.0) / 2.0)
	match q.k:
		"item":
			if _page in ["main", "ask", "load"]:
				var s := _cut(q.label.to_upper(), _view.size.x)
				_tx(Vector2(_w / 2, ty), s, c, 1.0, 0.5)
				if on: _car(_w / 2 - _len(s) / 2 - 20 + roundf(sin(_t * 9.0) * 0.8), ty)
			else:
				if on: _box(a, y, b - a, _tall(q), Color(0.35, 0.08, 0.06)); _car(a + 2, ty)
				_tx(Vector2(a + 18, ty), _cut(q.label.to_upper(), b - a - 40), c)
				if q.get("mark", false): _tx(Vector2(b - 4, ty), "*", GOLD, 1.0, 1.0)
		"value":
			if on: _box(a, y, b - a, _tall(q), Color(0.35, 0.08, 0.06)); _car(a + 2, ty)
			_tx(Vector2(a + 18, ty), q.label, c)
			if q.has("gauge"):
				_box(_gauge_x(), ty + 3, GAUGE, 2, Color("1f2230"))
				_box(_gauge_x(), ty + 3, GAUGE * q.gauge, 2, c if on else Color("8fd0ff"))
				_box(_gauge_x() + roundf((GAUGE - 3) * q.gauge), ty, 3, 8, INK)
			_tx(Vector2(b - 4, ty), "<%s>" % q.value if on else q.value + " ", c if on else Color("8fd0ff"), 1.0, 1.0)
		"field":
			_tx(Vector2(a + 18, y + _tall(q) - 25.0), q.label, c)
			_bevel(Rect2(a + 12, y + _tall(q) - 17.0, b - a - (120.0 if q.get("narrow", false) else 16.0), 14), Color("0a0b10"), false, 1.0)
			if on: _car(a + 2, y + _tall(q) - 25.0)
		"head":
			_tx(Vector2(a + 4, y + 9), q.label, FIRE)
			_box(a + 8 + _len(q.label), y + 12, b - a - 12 - _len(q.label), 1, FIRE.darkened(0.5))
		"fact":
			var left: bool = _page == "keys"
			_tx(Vector2(a + 4, ty), q.label, q.color if left else DIM)
			if left: _tx(Vector2(a + 84, ty), _cut(q.value, b - a - 88), INK)
			else: _tx(Vector2(b - 4, ty), _cut(q.value.to_upper(), b - a - 12 - _len(q.label)), q.color, 1.0, 1.0)
		"bar":
			_tx(Vector2(a + 4, ty), _cut(q.label.to_upper(), b - a - 116), INK)
			for i in 21:
				var n := i - 10
				var lit: bool = n == 0 or n > 0 and n <= q.value or n < 0 and n >= q.value
				_box(b - 108 + i * 5, ty, 4, 7, (INK if n == 0 else (q.color if n > 0 else RED)) if lit else Color("1f2230"))
		"text": _tx(Vector2(_w / 2, ty), _cut(q.label, b - a), q.color, 1.0, 0.5)
static func _wrap(s: String, w: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for word in s.split(" ", false):
		if line and _len(line + " " + word) > w: out.append(line); line = word
		else: line = word if line == "" else line + " " + word
	if line: out.append(line)
	return out
