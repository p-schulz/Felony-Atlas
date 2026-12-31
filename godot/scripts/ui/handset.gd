class_name Handset
extends Control
## The courier's scanner as a thing one takes out and reads: map, missions, messages, contacts, news, quick
## settings, cheats, and the skills. The game waits meanwhile. Mouse, fingers, keys and
## controller. A page is a list of items (_build) that are laid out below each other or in columns (_lay).

signal closed
## Something that has a screen of its own: "map" (at: where to look, or INF), "news", "survey".
signal go(what: String, at: Vector2)

const APPS: Array[Array] = [["map", "CITY MAP"], ["missions", "MISSIONS"], ["messages", "MESSAGES"], ["contacts", "CONTACTS"], ["news", "NEWSPAPER"], ["survey", "SURVEY VIEW"], ["quick", "QUICK SETTINGS"], ["cheats", "CHEATS"], ["skills", "SKILLS"]]
const MADE := "MercatorOS"            # what runs on it, by Datum. Gerardus Mercator was the first to call a book of maps an atlas, in 1595
const TITLES := { "home": MADE, "tour": "CITY CHALLENGE", "missions": "MISSIONS", "brief": "BRIEFING", "messages": "MESSAGES", "thread": "MESSAGES", "contacts": "CONTACTS", "contact": "CONTACT", "quick": "QUICK SETTINGS", "cheats": "CHEATS", "skills": "SKILLS" }
## What the scanner learned to do (Scanner.FROM), in words.
const ABLE := { "view": "Survey view", "signals": "Traffic lights", "eyes": "Cameras", "cars": "Parked cars", "gates": "Barriers", "lamps": "Street lamps", "eraser": "The eraser" }
const NAMELESS: Array[String] = ["fare", "phone", "self"]          # nobody one could call a contact

var _low := false                  # held sideways
var _page := "home"
var _arg := ""
var _trail: Array[Array] = []      # pages before this one: [page, arg, sel, scroll]
var _items: Array[Dictionary] = []
var _sel := -1
var _keys := false                 # moved with keys or a controller: the choice is shown
var _scroll := 0.0
var _tall := 0.0
var _age := 0.0
var _dev := Rect2()
var _view := Rect2()               # where the page is seen
var _knobs := {}
var _said := ""
var _said_for := 0.0
var _held := {}
var _again := 0.0
var _finger := -1
var _down := Vector2.INF
var _moved := 0.0
var _sheet := Control.new()
var _over := Control.new()         # what lies on the map

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sheet.clip_contents = true; _sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_page)
	add_child(_sheet)
	_map.mouse_filter = MOUSE_FILTER_IGNORE; _map.visible = false; _map.frame = false; _sheet.add_child(_map)
	_over.mouse_filter = MOUSE_FILTER_IGNORE; _over.draw.connect(_draw_over); _sheet.add_child(_over)
	resized.connect(func() -> void: if visible: _lay())
	visible = false; set_process(false); set_process_input(false)
func open(page := "home", arg := "") -> void:
	_trail.clear()
	if page != "home": _trail.append(["home", "", 0, 0.0])
	_page = page; _arg = arg; _sel = 0; _scroll = 0.0; _age = 0.0; _said_for = 0.0
	_finger = -1; _down = Vector2.INF; _keys = Game.pad_active
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): _held[b] = true
	visible = true; set_process(true); set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.sound.hush(true); Game.sound.ui("click", -6.0)
	_build()
func close() -> void:
	if not visible: return
	_put_away(); closed.emit()
func _put_away() -> void:
	visible = false; set_process(false); set_process_input(false)
	Game.sound.hush(false)
## A page back; from the first one into the pocket.
func back() -> void:
	if _trail.is_empty(): close(); return
	var q: Array = _trail.pop_back()
	_page = q[0]; _arg = q[1]; _sel = q[2]
	Game.sound.ui("menu_back", -8.0)
	_build(); _scroll = q[3]; _bound()
func _to(page: String, arg := "") -> void:
	_trail.append([_page, _arg, _sel, _scroll])
	_page = page; _arg = arg; _sel = 0; _scroll = 0.0
	_build()
	if page == "thread": _scroll = INF; _bound()
func _elsewhere(what: String, at := Vector2.INF) -> void: _put_away(); go.emit(what, at)
func _tell(t: String) -> void: _said = t; _said_for = 2.6

# ---------- the pages ----------
func _head(t: String) -> void: _items.append({ "k": "head", "t": t })
func _text(t: String, c := Look.DUST, px := 14) -> void: _items.append({ "k": "text", "t": t, "c": c, "px": px })
func _row(t: String, sub: String, act: Callable, o := {}) -> void:
	var q := { "k": "row", "t": t, "sub": sub, "act": act }
	q.merge(o); _items.append(q)
func _bar(t: String, v: int, c: Color) -> void: _items.append({ "k": "bar", "t": t, "v": v, "c": c })
func _chips(l: Array, now: String, act: Callable, off := false) -> void:
	for q: Array in l: _items.append({ "k": "chip", "t": tr(q[1]), "on": q[0] == now, "off": off, "act": act.bind(q[0]), "cols": mini(l.size(), 4) if l.size() != 5 and l.size() != 6 else 3 })
func _build() -> void:
	_items.clear()
	match _page:
		"home": _home()
		"missions": _missions()
		"brief": _brief()
		"messages": _messages()
		"thread": _thread()
		"contacts": _contacts()
		"contact": _contact()
		"quick": _quick()
		"cheats": _cheats()
		"skills": _skills()
		"tour": _tour()
	_lay()
	var l := _able()
	if _sel not in l: _sel = l[0] if l else -1
func _clock(day: int, hour: float) -> String: return tr("Day %d") % day + " · " + Daylight.clock_text(hour)
static func _mission(id: String) -> Dictionary:
	for m: Dictionary in Story.data.missions: if m.id == id: return m
	return {}
static func _who(id: String) -> Dictionary: return Story.data.characters.get(id, {})

func _home() -> void:
	for q: Array in APPS:
		var n := Game.inbox.unread() if q[0] == "messages" else (Game.story.available().size() if Game.classic.on and Game.jobs.state != "active" else 0) if q[0] == "missions" else 1 if q[0] == "news" and Game.news.fresh else 0
		_items.append({ "k": "app", "id": q[0], "t": tr(q[1]), "sub": _brief_of(q[0]), "n": n, "cols": 3, "act": _start.bind(q[0]), "dim": q[0] == "news" and Game.news.paper.is_empty() or q[0] == "survey" and not Game.scanner.has("view") })
	_now()
	_text(Game.money_text(Game.money) + "  ·  " + tr("Task of the day: %s") % _daily())
## What is behind an app, in a few words.
func _brief_of(id: String) -> String:
	match id:
		"map": return str(Game.world.package.manifest.title)
		"missions":
			if Game.jobs.state == "active": return tr(Game.jobs.job.get("title", ""))
			var n := Game.story.available().size() if Game.classic.on else 0
			return tr("%d calls waiting") % n if n != 1 else tr("1 call waiting")
		"messages": return tr("%d new") % Game.inbox.unread()
		"contacts": return tr("%d people") % met().size()
		"news": return tr("Comes out at midnight") if Game.news.paper.is_empty() else tr("The latest edition")
		"survey": return tr("%d cells") % Game.scanner.cells if Game.scanner.has("view") else tr("not yet")
		"quick": return Daylight.clock_text(Game.world.hour) + ", " + tr(Weather.STATES[Game.world.weather.state].label)
		"cheats": return tr("%d of %d") % [Game.feats.done.size(), Feats.LIST.size()]
	return tr("Level %d of %d") % [Skills.LIST.keys().map(func(k: String) -> int: return Game.classic.skills.level(k)).reduce(func(a: int, b: int) -> int: return a + b), Skills.LIST.size() * Skills.STEPS.size()]
func _daily() -> String: return Game.daily.text() + (" · %d/%d" % [Game.daily.n, Game.daily.goal()] if not Game.daily.done else " ✓")
func _start(id: String) -> void:
	match id:
		"map": _elsewhere("map")
		"news" when Game.news.paper.is_empty(): _tell(tr("The first edition comes out at midnight."))
		"news": _elsewhere("news")
		"survey": _elsewhere("survey")
		_: _to(id)
## The job that runs, or the telephone that rings.
func _now() -> void:
	var j := Game.jobs
	if j.state == "active":
		var t := j.target()
		_row(tr(j.job.get("title", "")), str(t.get("label", "")), _to.bind("brief", "now"), { "who": j.job.get("who", ""), "right": _left(), "edge": Look.AMBER })
	elif j.state == "ringing": _row(tr("Somebody is calling"), tr("The phone booth, %d m from here") % roundi(j.booth_at.distance_to(Vector2(Game.player.x, Game.player.y))), _booth, { "who": "phone", "edge": Look.AMBER })
func _left() -> String:
	var t := Game.jobs.time_left()
	return "" if t == INF else "%d:%02d" % [int(t) / 60, int(t) % 60]
func _booth() -> void:
	Game.route.set_marker(Game.jobs.booth_at); Game.route.update()
	_tell(tr("The way to the phone booth is marked."))
func _missions() -> void:
	var s := Game.story
	if not Game.classic.on: _text(tr("Classic mode is off. Nobody has any work for you, and nobody shoots.")); return
	if Game.mode == "free": _text(tr("This is a sandbox. Nobody has a story to tell, only work."))
	_head(tr("NOW"))
	if Game.jobs.state in ["active", "ringing"]: _now()
	else: _text(tr("Nothing on. The phone booth rings when somebody needs you."))
	if Game.tour.plan() and not Game.session:
		var b := Tour.best()
		_head(tr("CITY CHALLENGE"))
		_row(Tour.title(), Game.tour.about(), _to.bind("tour"), { "right": Race.clock(float(b.t)) if b else "" })
	var due: Array = Story.data.missions.filter(func(m: Dictionary) -> bool: return s._due(m) and not (Game.jobs.state == "active" and Game.jobs.job.get("mission") == m))
	if due: _head(tr("CALLS WAITING"))
	for m: Dictionary in due:
		var lack := not s.lacks(m).is_empty()
		_row(tr(m.title), tr("Not on good enough terms") if lack else tr(m.brief), _to.bind("brief", m.id), { "who": m.giver, "right": Game.money_text(int(m.reward)) if m.reward else "", "dim": lack })
	var over: Array = Story.data.missions.filter(func(m: Dictionary) -> bool: return s.done.has(m.id))
	over.reverse()
	_head(tr("DONE: %d") % over.size())
	for m: Dictionary in over: _row(tr(m.title), "", _to.bind("brief", m.id), { "tick": true, "dim": true })
	if over.is_empty(): _text(tr("Everybody starts somewhere."))
func _brief() -> void:
	var s := Game.story
	var j := Game.jobs
	var running := j.state == "active"
	if _arg == "now" and not running: _text(tr("Nothing on. The phone booth rings when somebody needs you.")); return
	var m: Dictionary = j.job.get("mission", {}) if _arg == "now" else _mission(_arg)
	var who: String = m.get("giver", j.job.get("who", ""))
	_items.append({ "k": "card", "who": who, "t": tr(m.get("title", j.job.get("title", ""))), "sub": tr(Story.character(who)[0]) + (" · " + tr("Act %d: %s") % [m.act, tr(Story.data.acts[int(m.act) - 1])] if m.has("act") else "") })
	if m.has("brief"): _text(tr(m.brief), Look.BONE, 16)
	if _arg == "now":
		var steps: Array = j.job.get("steps", [])
		if steps: _head(tr("SO FAR"))
		for i in mini(j.job.get("i", 0), steps.size()):
			var q: Dictionary = steps[i]
			var l: String = q.get("label", q.get("text", ""))
			if l: _items.append({ "k": "step", "t": s._fill(l, q) if q.has("x") or "{at}" not in l else tr(l), "tick": true })
		var t := j.target()
		if t.get("label", ""): _items.append({ "k": "step", "t": t.label, "tick": false })
		if j.time_left() < INF: _text(tr("Time left: %s") % _left(), Look.AMBER)
		if t.has("x") and not t.has("hidden"): _button(tr("SHOW ON THE MAP"), _elsewhere.bind("map", Vector2(t.x, t.y)))
	elif s.done.has(m.id): _text(tr("Done. Nobody asked for a receipt."), Look.GREEN)
	else:
		_text(tr("Pay: %s") % Game.money_text(int(m.reward)) + ("  ·  " + tr("Optional") if m.get("optional", false) else ""), Look.GREEN)
		var lack := s.lacks(m)
		for f in lack:
			_bar(tr(Story.data.factions[f].name), s.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
			if m.get("min", {}).has(f): _text(tr("Needed: %+d. Odd jobs from the phone booth help.") % int(m.min[f]))
			else: _text(tr("They would have to like you less: %+d.") % int(m.max[f]))
		if lack.is_empty(): _button(tr("WAY TO THE PHONE BOOTH"), _booth, running)
		if running: _text(tr("One thing at a time: finish the job first."))
func _tour() -> void:
	var g := Game.tour
	if not g.plan(): _text(tr("This city has too little to show.")); return
	var b := Tour.best()
	_text(Tour.title(), Look.BONE, 18)
	_text(g.about())
	_text(tr("The same round for everybody who plays this city. The clock starts at the first stop. With a cheat on it does not count, and a taxi ends it."))
	_head(tr("MEDALS"))
	for i in Tour.MEDALS.size():
		var got: bool = b and int(b.m) >= 0 and int(b.m) <= i
		_items.append({ "k": "step", "t": "%s  ·  %s  ·  %s" % [tr(Tour.MEDALS[i]), Race.clock(g.time_for(i)), Game.money_text(Tour.PAYS[i])], "tick": got, "dim": not got })
	if b: _text(tr("Best time %s") % Race.clock(float(b.t)), Look.GREEN, 16)
	_head(tr("THE ROUND"))
	for q in g._pts: _text(q.name)
	_button(tr("START"), func() -> void: _put_away(); Game.tour.start(), Game.jobs.state == "active")
	if b: _button(tr("COPY MY TIME"), func() -> void: DisplayServer.clipboard_set(Game.tour.boast()); _tell(tr("Copied. Now somebody has to be impressed.")))
func _button(t: String, act: Callable, off := false) -> void: _items.append({ "k": "chip", "t": t, "on": false, "off": off, "act": act, "cols": 1, "wide": true })
func _messages() -> void:
	var b := Game.inbox
	if b.order.is_empty(): _text(tr("No messages. Enjoy it while it lasts.")); return
	for w in b.order:
		var t: Dictionary = b.threads[w]
		var l: Array = t.lines[-1]
		_row(tr(Story.character(w)[0]), (tr("You: %s") % l[1] if l[0] else l[1]), _to.bind("thread", w), { "who": w, "right": _clock(l[2], l[3]) if l[2] != Game.world.day else Daylight.clock_text(l[3]), "n": t.unread, "lines": 1 })
func _thread() -> void:
	var t: Dictionary = Game.inbox.threads.get(_arg, {})
	_items.append({ "k": "card", "who": _arg, "t": tr(Story.character(_arg)[0]), "sub": tr(_who(_arg).get("card", "")) })
	var last := ""
	for l: Array in t.get("lines", []):
		var at := _clock(l[2], l[3])
		if at != last: _items.append({ "k": "text", "t": at, "c": Look.ASH, "px": 12, "mid": true }); last = at
		_items.append({ "k": "say", "t": l[1], "mine": l[0] })
	Game.inbox.read(_arg)
## Whoever has called or been heard. Rosa was there before.
func met() -> Array[String]:
	var l: Array[String] = ["dispatch"]
	for w in Game.inbox.order: if w not in l: l.append(w)
	for m: Dictionary in Story.data.missions: if Game.story.done.has(m.id) and m.giver not in l: l.append(m.giver)
	for w: String in Rivals.LINES: if w not in l and Game.rivals.about(w): l.append(w)
	# The voice on the line has a name later on.
	if "mira" in l: l.erase("tipster")
	return l.filter(func(w: String) -> bool: return w not in NAMELESS and _who(w).has("card"))
func _contacts() -> void:
	_row(tr("Call a taxi"), tr("Comes to you and drives anywhere at once: marker, job, home"), func() -> void: close(); Game.town.call_taxi(), { "who": "dispatch" })
	for w in met(): _row(tr(_who(w).name), tr(_who(w).card), _to.bind("contact", w), { "who": w, "lines": 1 })
	_head(tr("WHO LIKES YOU"))
	for f: String in Game.story.rep: _bar(tr(Story.data.factions[f].name), Game.story.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
func _contact() -> void:
	var c := _who(_arg)
	_items.append({ "k": "card", "who": _arg, "t": tr(c.name), "sub": tr(c.card), "big": true })
	var f: Variant = c.get("faction")
	if f: _bar(tr(Story.data.factions[f].name), Game.story.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
	if Game.rivals.about(_arg): _text(Game.rivals.about(_arg), Look.AMBER, 15)
	if Game.inbox.threads.has(_arg): _row(tr("MESSAGES"), "", _to.bind("thread", _arg), { "n": Game.inbox.threads[_arg].unread })
	var l: Array = Game.story.available().filter(func(m: Dictionary) -> bool: return m.giver == _arg) if Game.classic.on else []
	if l: _head(tr("CALLS WAITING"))
	for m: Dictionary in l: _row(tr(m.title), tr(m.brief), _to.bind("brief", m.id), { "right": Game.money_text(int(m.reward)) if m.reward else "" })
func _quick() -> void:
	var w := Game.world
	var guest: bool = Game.session != null and not Game.session.host
	if guest: _text(tr("The host decides that."), Look.AMBER)
	_head(tr("TIME OF DAY") + "  " + Daylight.clock_text(w.hour))
	var near := ""
	for n: String in Daylight.PRESETS: if absf(fposmod(w.hour - w.preset_hour(n) + 12.0, 24.0) - 12.0) < 0.3: near = n
	var set_clock := func(id: String) -> void: w.set_hour(w.preset_hour(id)); _build()
	_chips([["dawn", "DAWN"], ["day", "DAY"], ["dusk", "DUSK"], ["night", "NIGHT"]], near, set_clock, guest or w.real_time)
	var hour := func(id: String) -> void: w.set_hour(w.hour + float(id)); _build()
	_chips([["-1", "AN HOUR BACK"], ["1", "AN HOUR ON"]], "", hour, guest or w.real_time)
	if w.real_time: _text(tr("The clock is your computer's"))
	_head(tr("SEASON"))
	var fest: String = w.weather.event
	var season := func(id: String) -> void:
		w.set_season(id)
		# A festival has its own time of the year; whoever asks for another one ends it here.
		Game.main.celebrate(Seasons.chosen(str(w.package.manifest.get("country"))) if id == "" else "")
		_build()
	_chips([["", "BY THE CALENDAR"], ["spring", "SPRING"], ["summer", "SUMMER"], ["autumn", "AUTUMN"], ["winter", "WINTER"]], w.season if fest == "" else "-", season, Game.session != null)
	if fest: _text(tr("%s has its own season. Choosing one ends it in this city.") % tr(Seasons.LIST[fest].name))
	elif Game.session: _text(tr("Not while others are here."))
	_head(tr("WEATHER") + "  " + tr(Weather.STATES[w.weather.state].label))
	var sky := func(id: String) -> void: w.weather.set_preset(id); w.apply_lighting(); _build()
	_chips([["cycle", "CHANGING"], ["clear", "CLEAR"], ["fog", "FOG"], ["rain", "RAIN"], ["storm", "STORM"], ["snow", "SNOW"], ["blizzard", "BLIZZARD"]], w.weather.preset, sky, guest)
	_text(tr("For this city, from now on. What new ones start with is in the options."))
func _cheats() -> void:
	var f := Game.feats
	var open_: Array[String] = []
	for id: String in Feats.LIST: if f.done.has(id): open_.append(id)
	_text(tr("%d of %d earned. Each achievement brings one.") % [open_.size(), Feats.LIST.size()] + (" " + tr("Not while others are here.") if Game.session else " " + tr("They work in a story once you have seen its end.") if not f.allowed() else ""))
	for id: String in open_:
		var c: String = Feats.LIST[id].cheat
		var q: Dictionary = Feats.CHEATS[c]
		var o := { "off": not f.usable(c) or Game.session != null }
		if not q.has("once"): o.lamp = f.on(c)
		_row(tr(q.name), tr(q.what), _cheat.bind(c), o)
	_head(tr("LOCKED"))
	for id: String in Feats.LIST:
		if f.done.has(id): continue
		var n := f.goal(id)
		_row(tr(Feats.CHEATS[Feats.LIST[id].cheat].name), tr(Feats.LIST[id].how), Callable(), { "dim": true, "right": "%d/%d" % [f.progress.get(id, 0), n] if n > 1 else "" })
func _cheat(c: String) -> void:
	if Game.feats.use(c): _tell(Look.word(tr("DONE"))); Game.sound.ui("good", -6.0)
	else: _tell(Look.word(tr("NOT HERE")))
	_build()
func _skills() -> void:
	_text(tr("You get better at what you do. Nothing to choose, nothing to pay."), Look.BONE, 15)
	var k := Game.classic.skills
	for id: String in Skills.LIST:
		var n := k.level(id)
		_items.append({ "k": "skill", "t": tr(Skills.LIST[id].name), "sub": tr(Skills.LIST[id].how) + "\n" + (k.gives(id) if n else tr("First level: %s") % k.gives(id)), "n": n, "part": k.part(id), "cols": 2 })
	_head(tr("THE SCANNER"))
	for a: String in ABLE:
		var got: bool = Game.scanner.has(a)
		_items.append({ "k": "step", "t": tr(ABLE[a]) + ("" if got else ": " + tr("not yet")), "tick": got, "dim": not got })
	_text(tr("Missions done: %d  ·  Achievements: %d of %d") % [Game.story.count, Game.feats.done.size(), Feats.LIST.size()])

# ---------- layout ----------
## A large window has room for the first page as a whole, map included; each style in its own way.
func _spread() -> void:
	var v := _view.size
	var by := {}
	for q in _items: if q.k == "app": by[q.id] = q
	var gap := 10.0
	var now: Array = _items.filter(func(q: Dictionary) -> bool: return q.k == "row")
	var last: Dictionary = _items[-1]
	var put := func(q: Dictionary, r: Rect2) -> void: _height(q, r.size.x); q.r = r
	match Look.kind:
		"meridian":
			var d := minf(v.y - 94.0, v.x * 0.4)
			_map_at = Rect2((v.x - d) / 2.0, 0.0, d, d)
			by.map.r = _map_at
			var side := (v.x - d) / 2.0 - 34.0
			var tall := d / 4.0
			for i in 4:
				put.call(by[["missions", "messages", "contacts", "survey"][i]], Rect2(0, i * tall, side, tall - 8.0))
				put.call(by[["news", "quick", "cheats", "skills"][i]], Rect2(v.x - side, i * tall, side, tall - 8.0))
			for q: Dictionary in now: put.call(q, Rect2((v.x - 420.0) / 2.0, d + 8.0, 420.0, 60.0))
			put.call(last, Rect2(0, v.y - 22.0, v.x, 22.0)); last.p.alignment = HORIZONTAL_ALIGNMENT_CENTER
		"sector":
			var left := v.x * 0.24
			_side = Rect2(0, 0, left, v.y)
			var cell := Vector2((v.x - left - gap * 4.0) / 4.0, (v.y - gap * 2.0) / 3.0)
			var at := func(x: int, y: int, w := 1, h := 1) -> Rect2: return Rect2(Vector2(left + gap, 0) + Vector2(x, y) * (cell + Vector2(gap, gap)), cell * Vector2(w, h) + Vector2(gap * (w - 1), gap * (h - 1)))
			by.map.r = at.call(0, 0, 2, 2); _map_at = by.map.r.grow_individual(-1, -1, -1, -32)
			for q: Array in [["missions", 2, 0], ["messages", 3, 0], ["contacts", 2, 1], ["survey", 3, 1], ["news", 0, 2], ["quick", 1, 2], ["cheats", 2, 2], ["skills", 3, 2]]: put.call(by[q[0]], at.call(q[1], q[2]))
			for q: Dictionary in now: put.call(q, Rect2(10, 40, left - 20.0, _height(q, left - 20.0)))
			put.call(last, Rect2(16, 160 if now else 44, left - 32.0, 120))
		"telemetry":
			var left := v.x * 0.27
			var low := 128.0
			_side = Rect2(0, 0, left, v.y - low - gap)
			var cell := Vector2((left - 26.0) / 2.0, (_side.size.y - 34.0 - 3.0 * 8.0 - 8.0) / 4.0)
			for i in 8: put.call(by[["missions", "messages", "contacts", "survey", "news", "quick", "cheats", "skills"][i]], Rect2(Vector2(9.0 + (i % 2) * (cell.x + 8.0), 34.0 + (i / 2) * (cell.y + 8.0)), cell))
			by.map.r = Rect2(left + gap, 0, v.x - left - gap, v.y - low - gap); _map_at = by.map.r.grow_individual(-1, -27, -1, -1)
			_low_at = Rect2(0, v.y - low, v.x, low)
			for q: Dictionary in now: put.call(q, Rect2(left + gap + 10.0, v.y - low + 36.0, v.x - left - gap - 20.0, 62.0))
			put.call(last, Rect2(12, v.y - low + 36.0, left - 24.0, low - 40.0))
		_:
			var left := v.x * 0.34
			_side = Rect2(0, 0, left, v.y)
			var tall := minf(56.0, (v.y - 40.0) / 9.0)
			for i in 9: put.call(by[APPS[i][0]], Rect2(0, i * tall, left, tall))
			_map_at = Rect2(left, 0, v.x - left, v.y)
			for q: Dictionary in now: put.call(q, Rect2(left + 24.0, 20.0, minf(360.0, v.x - left - 48.0), 60.0))
			put.call(last, Rect2(16, v.y - 34.0, left - 30.0, 30.0))
	_tall = 0.0
var _wide := false                 # the first page as a whole
var _map_at := Rect2()
var _side := Rect2()
var _low_at := Rect2()
var _map := Minimap.new()
func _para(t: String, px: int, wide: float, f: Font = Look.text(), most := -1) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = maxf(20.0, wide); p.max_lines_visible = most
	if most > 0: p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_string(t, f, maxi(6, px))
	return p
func _lay() -> void:
	var safe := Hud.safe_margins(self)
	var room := Rect2(safe.x + 8.0, safe.y + 8.0, size.x - safe.x - safe.z - 16.0, size.y - safe.y - safe.w - 16.0)
	# Held upright; on a low screen sideways.
	var low := room.size.y < 520.0 and room.size.x > room.size.y
	_wide = _page == "home" and Look.kind != "street" and room.size.x > 850.0 and room.size.y > 500.0
	var s := Vector2(minf(room.size.x, 780.0 if low else 470.0), minf(room.size.y, 800.0))
	if _wide: s = Vector2(minf(room.size.x - 16.0, 1240.0), minf(room.size.y - 16.0, 720.0))
	_dev = Rect2(room.get_center() - s / 2.0, s)
	var rim := 12.0
	var bar := 26.0
	var foot := 46.0
	_view = Rect2(_dev.position + Vector2(rim, rim + bar), Vector2(s.x - 2 * rim, s.y - 2 * rim - bar - foot))
	_low = low
	if _page != "home" or not low: _view = _view.grow_side(SIDE_TOP, -36.0)
	if _wide: _view = _view.grow_individual(-12, -12, -12, 0)
	for q in _items:
		for n: String in ["t", "sub", "right"]: if q.get(n) is String: q[n] = Look.say(q[n]) if q.k == "head" else Look.word(q[n])
	_map.visible = _wide
	_sheet.position = _view.position; _sheet.size = _view.size
	var y := _dev.end.y - rim - foot
	var third := (s.x - 2 * rim) / 3.0
	for i in 3: _knobs[["back", "home", "close"][i]] = Rect2(_dev.position.x + rim + i * third, y, third, foot)
	if _wide: _spread(); _map.position = _map_at.position; _map.size = _map_at.size; _map.span = 620.0; _over.position = Vector2.ZERO; _over.size = _view.size; _bound(); queue_redraw(); return
	# The items, below each other; those with "cols" beside each other as long as there is room.
	var pad := 12.0
	var w := _view.size.x - 2 * pad
	var at := Vector2(pad, 10.0)
	var col := 0
	var line := 0.0
	var before := 0
	for q in _items:
		var cols: int = q.get("cols", 0)
		if low and q.k == "app": cols = 5
		if col > 0 and (cols != before or col >= cols): at.y += line + 8.0; col = 0; line = 0.0
		before = cols
		var wide := w if cols == 0 else (w - (cols - 1) * 8.0) / cols
		q.r = Rect2(pad + col * (wide + 8.0), at.y, wide, _height(q, wide))
		if cols: col += 1; line = maxf(line, q.r.size.y)
		else: at.y += q.r.size.y + 6.0
	_tall = at.y + (line + 8.0 if col else 0.0) + 6.0
	_bound()
	queue_redraw(); _sheet.queue_redraw()
func _height(q: Dictionary, w: float) -> float:
	match q.k:
		"head": return Look.letters(18, true) + 16.0
		"text": q.p = _para(q.t, Look.letters(q.px), w); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER if q.get("mid", false) else HORIZONTAL_ALIGNMENT_LEFT; return q.p.get_size().y + 4.0
		"app":
			var px := Look.letters(13)
			for word: String in str(q.t).replace("-", "- ").split(" "): px = mini(px, floori((w - 10.0) / maxf(0.1, Look.wide(Look.text(), word, 1.0))))
			q.p = _para(q.t, px, w - 6.0, Look.text(), 2); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER; q.tall = maxf(62.0 + Look.letters(13) * 2.6, minf(w * 0.96, (_view.size.y - 150.0) / 3.0)); return q.tall
		"chip":
			var px := Look.letters(16, true)
			for word: String in str(q.t).split(" "): px = mini(px, floori((w - 10.0) / maxf(0.1, Look.wide(Look.head(), word, 1.0))))
			q.p = _para(q.t, px, w - 8.0, Look.head(), 2); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER; return maxf(44.0, q.p.get_size().y + 14.0)
		"bar": return Look.letters(14) * 1.5 + 12.0
		"step", "skill":
			q.p = _para(q.t, Look.letters(18 if q.k == "skill" else 15, q.k == "skill"), w - (20.0 if q.k == "skill" else 28.0), Look.head() if q.k == "skill" else Look.text())
			if q.k == "step": return q.p.get_size().y + 6.0
			q.p2 = _para(q.sub, Look.letters(12), w - 20.0)
			return q.p.get_size().y + q.p2.get_size().y + 34.0
		"say": q.p = _para(q.t, Look.letters(15), w * 0.84 - 24.0); return q.p.get_size().y + 16.0
		"card":
			var pic := 104.0 if q.get("big", false) else 60.0
			q.pic = pic
			q.p = _para(q.t, Look.letters(24, true), w - pic - 14.0, Look.head())
			q.p2 = _para(q.sub, Look.letters(14), w - pic - 14.0)
			return maxf(pic, q.p.get_size().y + q.p2.get_size().y + 2.0) + 8.0
	# A row.
	var x := 12.0 + (56.0 if q.has("who") else 0.0) + (26.0 if q.has("tick") else 0.0)
	var right := (Look.wide(Look.text(), q.right, Look.letters(13)) + 10.0 if q.get("right", "") else 0.0) + (30.0 if q.get("n", 0) or q.has("lamp") else 0.0)
	q.x = x; q.side = right
	q.p = _para(q.t, Look.letters(18, true), w - x - right - 10.0, Look.head(), 2)
	q.p2 = _para(q.sub, Look.letters(13), w - x - (right if q.has("lamp") else 0.0) - 10.0, Look.text(), q.get("lines", 4)) if q.sub else null
	return maxf(60.0 if q.has("who") else 40.0, q.p.get_size().y + (q.p2.get_size().y if q.p2 else 0.0) + 14.0)
func _bound() -> void: _scroll = clampf(_scroll, 0.0, maxf(0.0, _tall - _view.size.y)); _sheet.queue_redraw()
## What can be chosen.
func _able() -> Array: return range(_items.size()).filter(func(i: int) -> bool: return _items[i].get("act", Callable()).is_valid() and not _items[i].get("off", false))
func _item_at(q: Vector2) -> int:
	if not _view.has_point(q): return -1
	var p := q - _view.position + Vector2(0, _scroll)
	for i: int in _able(): if _items[i].r.has_point(p): return i
	return -1

# ---------- hands ----------
func _press(i: int) -> void:
	if i < 0 or i >= _items.size(): return
	_sel = i
	Game.sound.ui("menu_ok", -8.0)
	_items[i].act.call()
	queue_redraw(); _sheet.queue_redraw()
func _tap(q: Vector2) -> void:
	for n: String in _knobs: if _knobs[n].has_point(q): _knob(n); return
	if not _dev.has_point(q): close(); return
	_press(_item_at(q))
func _knob(n: String) -> void:
	match n:
		"back": back()
		"close": close()
		"home": if _page != "home": _trail.clear(); _page = "home"; _arg = ""; _sel = 0; _scroll = 0.0; _build(); Game.sound.ui("menu_back", -8.0)
## To the next item that way; where there is none, the page moves.
func _move(d: Vector2) -> void:
	if not _keys: _keys = true; if _sel >= 0: _show(); return
	var best := -1
	var least := INF
	if _sel >= 0 and _sel < _items.size():
		var o: Vector2 = _items[_sel].r.get_center()
		for i: int in _able():
			var v: Vector2 = _items[i].r.get_center() - o
			var on := v.dot(d)
			if i == _sel or on < 4.0: continue
			var off := absf(v.dot(d.orthogonal()))
			if d.y == 0.0 and off > _items[_sel].r.size.y * 0.6: continue
			if on + off * 2.0 * absf(d.x) + off * 0.3 < least: least = on + off * 2.0 * absf(d.x) + off * 0.3; best = i
	# Something to read lies between here and there: past it first.
	var far: bool = best >= 0 and d.y != 0.0 and (_items[best].r.position.y - _scroll > _view.size.y * 1.5 or _items[best].r.end.y - _scroll < -_view.size.y * 0.5)
	if best < 0 or far:
		if d.y != 0.0: _scroll += d.y * 90.0; _bound()
		return
	_sel = best; Game.sound.ui("menu_move", -12.0); _show()
func _show() -> void:
	var r: Rect2 = _items[_sel].r
	var first: bool = _able().front() == _sel
	_scroll = clampf(_scroll, r.end.y + 10.0 - _view.size.y, 0.0 if first and r.end.y < _view.size.y else r.position.y - 10.0); _bound()
func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventScreenTouch:
		_keys = false
		if e.pressed: if _finger < 0: _finger = e.index; _down = e.position; _moved = 0.0
		elif e.index == _finger:
			_finger = -1; _down = Vector2.INF
			if _moved < 12.0: _tap(e.position)
	elif e is InputEventScreenDrag:
		if e.index == _finger: _drag(e.relative, 12.0)
	elif e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: if e.pressed: _scroll -= 60.0; _bound()
			MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: _scroll += 60.0; _bound()
			MOUSE_BUTTON_RIGHT: if e.pressed: back()
			MOUSE_BUTTON_LEFT:
				if e.pressed: _down = e.position; _moved = 0.0
				elif _down != Vector2.INF:
					_down = Vector2.INF
					if _moved < 6.0: _tap(e.position)
	elif e is InputEventMouseMotion:
		if e.relative == Vector2.ZERO: return
		if _down != Vector2.INF: _drag(e.relative, 6.0)
		else:
			var i := _item_at(e.position)
			_keys = i >= 0
			if i >= 0: _sel = i
			_sheet.queue_redraw()
	elif e is InputEventPanGesture: _scroll += e.delta.y * 14.0; _bound()
	elif e is InputEventKey:
		if e.pressed:
			if not e.echo and (e.is_action("app") or e.physical_keycode == KEY_F1): close()
			elif not e.echo and (e.is_action("ui_cancel")): back()
			elif not e.echo and (e.is_action("use") or e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]): if _sel >= 0 and _keys: _press(_sel)
			elif not e.echo and e.is_action("map"): _elsewhere("map")
			elif e.physical_keycode == KEY_PAGEDOWN: _scroll += _view.size.y * 0.9; _bound()
			elif e.physical_keycode == KEY_PAGEUP: _scroll -= _view.size.y * 0.9; _bound()
			else: for q: Array in [["up", Vector2.UP], ["down", Vector2.DOWN], ["left", Vector2.LEFT], ["right", Vector2.RIGHT]]: if e.is_action(q[0]): _move(q[1]); break
	elif not e is InputEventJoypadButton: return
	if is_inside_tree(): get_viewport().set_input_as_handled()
func _drag(by: Vector2, slack: float) -> void:
	_moved += by.length()
	if _moved >= slack: _scroll -= by.y; _bound()
func _process(dt: float) -> void:
	_age += dt; _said_for = maxf(0.0, _said_for - dt); _again -= dt
	var d := Vector2.ZERO
	for j in Input.get_connected_joypads():
		var l := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		if l.length() > 0.55: d = Vector2(signf(l.x), 0) if absf(l.x) > absf(l.y) else Vector2(0, signf(l.y))
		var r := Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)
		if absf(r) > 0.2: _scroll += r * 700.0 * dt; _bound()
		for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1):
			var now := Input.is_joy_button_pressed(j, b)
			var fresh: bool = now and not _held.get(b, false)
			_held[b] = now
			if now and b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]: d = { JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT }[b]
			if not fresh: continue
			if b == Keys.no(): back(); return
			if b in [JOY_BUTTON_START, JOY_BUTTON_BACK]: close(); return
			if b == Keys.yes(): _keys = true; _press(_sel); return
	if d == Vector2.ZERO: _again = minf(_again, 0.0); _first = true
	elif _again <= 0.0: _again = 0.34 if _first else 0.12; _first = false; _move(d)
	queue_redraw()
	if Game.session: _sheet.queue_redraw()
var _first := true

# ---------- drawing ----------
static func _slab(on: CanvasItem, r: Rect2, c: Color, round := 8, edge := Color.TRANSPARENT, thick := 0) -> void:
	Look.card(on.get_canvas_item(), r, c, round, edge, thick)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45 * minf(1.0, _age / 0.12)))
	# Drawn in one movement from the pocket.
	var k := 1.0 - pow(1.0 - minf(1.0, _age / 0.2), 3.0)
	position.y = (1.0 - k) * size.y * 0.5
	if Look.kind == "street": _draw_body()
	else: _draw_ground()
	_draw_status()
func _draw_body() -> void:
	_slab(self, _dev.grow(3), Color(0, 0, 0, 0.5), 28)
	_slab(self, _dev, Look.BODY, 24, Color("3d3934"), 2)
	for q: Vector2 in [Vector2(0, 0.18), Vector2(1, 0.18), Vector2(0, 0.82), Vector2(1, 0.82)]: _slab(self, Rect2(_dev.position + Vector2(q.x * (_dev.size.x + 2.0) - 4.0, q.y * _dev.size.y - 22.0), Vector2(6, 44)), Look.RUST, 3)
	_slab(self, _dev.grow(-9), Look.GLASS, 16)
## The newer styles have no housing, only a sheet.
func _draw_ground() -> void:
	var id := get_canvas_item()
	if not _wide: Look.frame(id, _dev, 0.97, Look.RUST, 1.5); return
	draw_rect(Rect2(Vector2(0, -size.y), size * Vector2(1, 3)), Color(Look.BODY, 0.8 if Look.kind != "sheet" else 0.55))
	if Look.kind == "meridian": Look.net(self, Rect2(Vector2.ZERO, size), 110.0); Look.corners(self, _dev, 22.0, Color(Look.BONE, 0.6))
	elif Look.kind == "sheet": Look.frame(id, _dev, 1.0)
	elif Look.kind == "sector": draw_rect(Rect2(0, _dev.position.y - 2.0, size.x, 66.0), Color(Look.SOOT, 0.95)); draw_line(Vector2(0, _dev.position.y + 64.0), Vector2(size.x, _dev.position.y + 64.0), Look.EDGE)
	var pit := Rect2(_side.position + _view.position, _side.size)
	if Look.kind == "sector": Look.frame(id, pit)
	elif Look.kind == "telemetry":
		var low := Rect2(_low_at.position + _view.position, _low_at.size)
		_window(pit, MADE, edition().get_slice(" ·", 0))
		_window(Rect2(low.position, Vector2(_side.size.x, low.size.y)), Look.say(tr("NOW")), tr("Day %d") % Game.world.day)
		_window(Rect2(low.position + Vector2(_side.size.x + 10.0, 0), low.size - Vector2(_side.size.x + 10.0, 0)), Look.say(tr("BRIEFING")), "")
func _window(r: Rect2, t: String, right: String) -> void:
	Look.frame(get_canvas_item(), r, 0.95)
	draw_string(Look.head(), r.position + Vector2(10, 18), t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, 13, Look.AMBER)
	if right: draw_string(Look.text(), r.position + Vector2(10, 18), right, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 20.0, 12, Look.DUST)
	draw_line(r.position + Vector2(0, 26), r.position + Vector2(r.size.x, 26), Look.EDGE)
func _draw_status() -> void:
	var x := _dev.position.x + 24.0
	var w := _dev.size.x - 48.0
	var y := _dev.position.y + 12.0 + 18.0
	var f := Look.text()
	draw_string(f, Vector2(x, y), tr("Day %d") % Game.world.day + "  " + Daylight.clock_text(Game.world.hour), HORIZONTAL_ALIGNMENT_LEFT, w * 0.5, Look.px(13), Look.DUST)
	var right := Look.word(tr("NO SUCH USER")) if Game.scanner.nobody() and not Game.story.done.has("ending_law") else tr(Weather.STATES[Game.world.weather.state].label)
	draw_string(f, Vector2(x, y), right, HORIZONTAL_ALIGNMENT_RIGHT, w - 52.0, Look.px(13), Look.DUST)
	for i in 4: draw_rect(Rect2(x + w - 40.0 + i * 11.0, y - 11.0, 8.0, 12.0), Look.GREEN if Game.scanner.cells >= i + 1 else Color(Look.ASH, 0.5))
	if _page == "home":
		if _low: mark(self, Vector2(x + w * 0.5 - 44.0, y - 5.0), 7.0, Look.AMBER); draw_string(f, Vector2(x + w * 0.5 - 32.0, y), MADE, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(13), Look.BONE)
		else:
			mark(self, Vector2(x + 13.0, y + 27.0), 12.0, Look.AMBER)
			var b := MADE.trim_suffix("OS")
			draw_string(Look.head(), Vector2(x + 34.0, y + 36.0), b, HORIZONTAL_ALIGNMENT_LEFT, w, Look.px(26, true), Look.BONE)
			draw_string(Look.head(), Vector2(x + 34.5 + Look.head().get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(26, true)).x, y + 36.0), "OS", HORIZONTAL_ALIGNMENT_LEFT, w, Look.px(26, true), Look.AMBER)
			draw_string(f, Vector2(x + 140.0, y + 35.0), edition(), HORIZONTAL_ALIGNMENT_RIGHT, w - 140.0, Look.px(13), Look.DUST)
			draw_line(Vector2(x, y + 42.0), Vector2(x + w, y + 42.0), Color(Look.RUST, 0.8), 2.0)
	else:
		draw_string(Look.head(), Vector2(x, y + 36.0), Look.say(tr(TITLES[_page])), HORIZONTAL_ALIGNMENT_LEFT, w, Look.px(26, true), Look.BONE)
		draw_line(Vector2(x, y + 42.0), Vector2(x + w, y + 42.0), Color(Look.RUST, 0.8), 2.0)
	for n: String in _knobs:
		var c: Vector2 = _knobs[n].get_center()
		var ink := Color(Look.ASH, 0.5) if n == "home" and _page == "home" else Look.DUST
		match n:
			"back": draw_polyline([c + Vector2(4, -9), c + Vector2(-5, 0), c + Vector2(4, 9)], ink, 2.5, true)
			"home": draw_polyline([c + Vector2(-9, 1), c + Vector2(0, -8), c + Vector2(9, 1)], ink, 2.5, true); draw_polyline([c + Vector2(-6, 0), c + Vector2(-6, 9), c + Vector2(6, 9), c + Vector2(6, 0)], ink, 2.5, true)
			"close": draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), ink, 2.5, true); draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), ink, 2.5, true)
		if Game.pad_active and n != "home": draw_string(f, c + Vector2(16, 6), Signs.plate(Keys.no() if n == "back" else JOY_BUTTON_BACK), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	if _said_for > 0.0:
		var p := _para(_said, Look.letters(15), w - 32.0)
		var h := p.get_size().y + 16.0
		var r := Rect2(x, _view.end.y - h - 8.0, w, h)
		_note = [p, r, minf(1.0, _said_for * 3.0)]
	elif _note: _note = []; _sheet.queue_redraw()
	if _note: _sheet.queue_redraw()
var _note := []
## Whose copy it is: the firm's, until Mira builds one that it does not know of.
static func edition() -> String: return Lang.t("own build, not on the Atlas") if Game.story.done.has("campaign_trail") else "15.95 · Datum"
## The sign of MercatorOS: his map. One course, held for ever, is a straight line on it.
static func mark(on: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	on.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), ink, false, 1.6, true)
	on.draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(ink, 0.45), 1.0, true); on.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(ink, 0.45), 1.0, true)
	on.draw_line(c + Vector2(-r, r) * 0.62, c + Vector2(r, -r) * 0.5, ink, maxf(1.6, r * 0.17), true)
	on.draw_circle(c + Vector2(r, -r) * 0.5, r * 0.27, ink, true, -1.0, true)
## On the map, or around it.
func _draw_over() -> void:
	if not _wide: return
	var c := _over
	var id := c.get_canvas_item()
	var on: bool = _keys and _sel >= 0 and _items[_sel].get("id") == "map"
	match Look.kind:
		"meridian":
			# The scale of a compass, and lines from the map to what it leads to.
			var m := _map_at.get_center()
			var r := _map_at.size.x / 2.0
			for i in 120: var v := Vector2.from_angle(i * TAU / 120.0); c.draw_line(m + v * (r + 3.0), m + v * (r + (11.0 if i % 10 == 0 else 7.0)), Look.AMBER if on or i % 10 == 0 else Color(Look.AMBER, 0.6), 2.0 if on else 1.4, true)
			for q in _items:
				if q.k != "app" or q.id == "map": continue
				var left: bool = q.r.position.x < 1.0
				var y: float = q.r.position.y + 0.5
				var x: float = q.r.end.x if left else q.r.position.x
				var to := m + (Vector2(x + (14.0 if left else -14.0), y + 26.0) - m).normalized() * (r + 13.0)
				c.draw_polyline([Vector2(q.r.position.x if left else q.r.end.x, y), Vector2(x, y), to], Look.AMBER if _keys and _sel >= 0 and _items[_sel] == q else Color(Look.BONE, 0.3), 1.2, true)
			var name_: String = _items[0].t
			var px := Look.px(16, true)
			for a: int in [1, 0]: if a: c.draw_string_outline(Look.head(), Vector2(m.x - r, m.y + r * 0.72), name_, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, 6, Color(0, 0, 0, 0.7))
			else: c.draw_string(Look.head(), Vector2(m.x - r, m.y + r * 0.72), name_, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, px, Look.ON)
		"sheet":
			if _now_row(): _draw_item(c, _now_row(), _now_row().r, _keys and _items[_sel] == _now_row())
			var r := Rect2(_view.size.x - 240.0, _view.size.y - 108.0, 240.0, 108.0)
			Look.flat(id, r, Look.SOOT, Look.EDGE, 1)
			var cells: Array[Array] = [["SHEET", tr("CITY MAP")], ["SCALE", "1 : 5 000"], ["CITY", str(Game.world.package.manifest.title)], ["DATE", tr("Day %d") % Game.world.day], ["SURVEYED BY", "M. Falk"], ["APPROVED", tr("NO")]]
			for i in 6:
				var p := r.position + Vector2(i % 2 * 120.0, i / 2 * 36.0)
				if i % 2: c.draw_line(p, p + Vector2(0, 36), Color(Look.BONE, 0.4))
				if i > 1: c.draw_line(p, p + Vector2(120, 0), Color(Look.BONE, 0.4))
				c.draw_string(Look.text(), p + Vector2(8, 13), Look.say(tr(cells[i][0])), HORIZONTAL_ALIGNMENT_LEFT, 108, 10, Look.DUST)
				c.draw_string(Look.head(), p + Vector2(8, 28), Look.word(cells[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 108, 12, Look.BONE if i < 5 else Look.RED)
	if _note: var o: Rect2 = Rect2(_note[1].position - _view.position, _note[1].size); _slab(c, o, Color(Look.AMBER, _note[2]), 8); _note[0].draw(id, o.position + Vector2(12, 8), Color(Look.SOOT, _note[2]))
func _now_row() -> Dictionary:
	for q in _items: if q.k == "row": return q
	return {}
## An app on the large first page.
func _draw_app(c: Control, q: Dictionary, r: Rect2, sel: bool) -> void:
	var id := c.get_canvas_item()
	var dim: bool = q.dim
	var ink := Look.ASH if dim else Look.BONE
	var sub := Look.DUST if not dim else Look.ASH
	var px := Look.px(17, true)
	var small := Look.px(13)
	match Look.kind:
		"meridian":
			if q.id == "map": return
			if sel: c.draw_rect(r.grow_individual(0, -1, 0, 0), Color(1, 1, 1, 0.05))
			_icon(c, q.id, r.position + Vector2(22, 34), 11.0, Look.AMBER if sel or q.n else Look.DUST)
			c.draw_string(Look.head(), r.position + Vector2(48, 32), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 50.0, px, ink)
			c.draw_string(Look.text(), r.position + Vector2(48, 51), q.sub, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 50.0, small, sub)
		"sector":
			Look.flat(id, r, Look.PICK if sel else Look.CARD, Look.AMBER if sel else Look.EDGE, 1, 12)
			if q.id == "map": c.draw_string(Look.head(), Vector2(r.position.x + 12, r.end.y - 10), q.t + "   " + Look.loud(q.sub), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, px, Look.BONE); return
			if q.id == "skills": Look.hatch(c, Rect2(r.position + Vector2(1, 13), r.size - Vector2(2, 48)), Color(Look.AMBER, 0.22))
			else: _icon(c, q.id, Vector2(r.get_center().x, r.position.y + (r.size.y - 34.0) * 0.5), minf(20.0, r.size.y * 0.16), Look.ASH if dim else Look.AMBER)
			c.draw_rect(Rect2(r.position.x + 1, r.end.y - 34.0, r.size.x - 14.0, 33.0), Color(0, 0, 0, 0.25))
			c.draw_string(Look.head(), Vector2(r.position.x, r.end.y - 11.0), q.t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, ink)
		"telemetry":
			if q.id == "map":
				Look.flat(id, r, Look.SOOT, Look.AMBER if sel else Look.EDGE, 1)
				c.draw_string(Look.head(), r.position + Vector2(10, 18), q.t + " // " + q.sub, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, 13, Look.AMBER); return
			Look.flat(id, r, Look.PICK if sel else Look.CARD, Look.AMBER if sel else Look.EDGE, 1)
			_icon(c, q.id, Vector2(r.get_center().x, r.position.y + r.size.y * 0.36), minf(13.0, r.size.y * 0.18), Look.ASH if dim else Look.AMBER)
			c.draw_string(Look.text(), Vector2(r.position.x + 3, r.end.y - 11.0), q.t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6.0, mini(13, floori((r.size.x - 8.0) / maxf(0.1, Look.wide(Look.text(), q.t, 1.0)))), ink)
		_:
			if sel: c.draw_rect(r, Look.PICK); ink = Look.ON; sub = Look.ON
			c.draw_line(Vector2(r.position.x, r.end.y), r.end, Color(Look.BONE, 0.25))
			_icon(c, q.id, Vector2(r.position.x + 24, r.get_center().y), 9.0, ink)
			c.draw_string(Look.head(), Vector2(r.position.x + 48, r.get_center().y + 6.0), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60.0, px, ink)
			var from := 60.0 + Look.wide(Look.head(), q.t, px)
			if not q.n: c.draw_string(Look.text(), Vector2(r.position.x + from, r.get_center().y + 5.0), q.sub, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - from - 14.0, small, sub)
	if q.n: _count(c, Vector2(r.end.x - 18.0, r.position.y + (18.0 if Look.kind != "sheet" else r.size.y / 2.0) + (12.0 if Look.kind == "meridian" else 0.0)), q.n)
func _draw_page() -> void:
	var c := _sheet
	_over.queue_redraw()
	if _wide and Look.kind == "sheet": c.draw_line(Vector2(_side.end.x, 0), _side.end, Look.EDGE, 1.0); c.draw_line(Vector2.ZERO, Vector2(_view.size.x, 0), Look.EDGE, 1.0)
	if _wide and Look.kind == "sector": c.draw_string(Look.head(), Vector2(16, 28), tr("NOW"), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(18, true), Look.AMBER)
	for i in _items.size():
		var q := _items[i]
		var r := Rect2(q.r.position - Vector2(0, _scroll), q.r.size)
		if r.end.y < 0.0 or r.position.y > _view.size.y: continue
		if _wide and q.k == "app": _draw_app(c, q, r, _keys and i == _sel); continue
		if _wide and q.k == "row" and Look.kind == "sheet": continue
		_draw_item(c, q, r, _keys and i == _sel)
	# How far down one is.
	if _tall > _view.size.y + 1.0:
		var h := _view.size.y
		c.draw_rect(Rect2(_view.size.x - 4.0, h * _scroll / _tall, 3.0, h * h / _tall), Color(Look.DUST, 0.6))
	if _note and not _wide:
		var o: Rect2 = Rect2(_note[1].position - _view.position, _note[1].size)
		_slab(c, o, Color(Look.AMBER, _note[2]), 8)
		_note[0].draw(c.get_canvas_item(), o.position + Vector2(12, 8), Color(Look.SOOT, _note[2]))
func _face(c: Control, who: String, r: Rect2) -> void:
	c.draw_rect(r, Color(Story.character(who)[1]))
	var file := "res://assets/faces/%s.png" % who
	if ResourceLoader.exists(file): _pics[who] = load(file); c.draw_texture_rect(_pics[who], r, false)
	elif who == "phone": _icon(c, "phone", r.get_center(), r.size.x * 0.36, Look.SOOT)
	else: c.draw_string(Look.head(), r.position + Vector2(0, r.size.y * 0.72), tr(Story.character(who)[0]).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, roundi(r.size.y * 0.6), Color(0, 0, 0, 0.6))
	c.draw_rect(r, Color(0, 0, 0, 0.8), false, 2.0)
var _pics := {}                    # a drawing does not keep its pictures
func _tick(c: Control, at: Vector2, on: bool, ink: Color) -> void:
	if on: c.draw_polyline([at + Vector2(-5, 0), at + Vector2(-1, 5), at + Vector2(7, -6)], ink, 2.5, true)
	else: c.draw_polyline([at + Vector2(-3, -5), at + Vector2(3, 0), at + Vector2(-3, 5)], ink, 2.5, true)
func _draw_item(c: Control, q: Dictionary, r: Rect2, sel: bool) -> void:
	var id := c.get_canvas_item()
	var dim: bool = q.get("dim", false) or q.get("off", false)
	match q.k:
		"head":
			c.draw_string(Look.head(), Vector2(r.position.x, r.end.y - 5.0), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, Look.letters(18, true), Look.AMBER)
			c.draw_line(Vector2(r.position.x, r.end.y), r.end, Color(Look.ASH, 0.5), 1.0)
		"text": q.p.draw(id, r.position + Vector2(0, 2), q.c)
		"app":
			_slab(c, r, Look.PICK if sel else Look.CARD, 10, Look.AMBER if sel else Look.EDGE, 2)
			_icon(c, q.id, Vector2(r.get_center().x, r.position.y + 32.0 + (q.tall - 96.0) * 0.4), 17.0 + maxf(0.0, q.tall - 100.0) * 0.12, Look.ASH if dim else Look.AMBER)
			q.p.draw(id, Vector2(r.position.x + 3.0, r.position.y + minf(58.0 + (q.tall - 96.0) * 0.6, q.tall - q.p.get_size().y - 5.0)), Look.ASH if dim else Look.over(Look.BONE, sel))
			if q.n: _count(c, Vector2(r.end.x - 15.0, r.position.y + 15.0), q.n)
		"chip":
			var back_ := Look.AMBER if q.on else Look.PICK if sel else Look.CARD
			_slab(c, r, Color(back_, 0.5) if q.off else back_, 8, Look.AMBER if sel or q.on or q.has("wide") and not q.off else Look.EDGE, 2)
			q.p.draw(id, Vector2(r.position.x + 4.0, r.get_center().y - q.p.get_size().y / 2.0), Look.SOOT if q.on else Look.ASH if q.off else Look.over(Look.BONE, sel))
		"bar":
			var px := Look.letters(14)
			c.draw_string(Look.text(), r.position + Vector2(0, px * 1.1), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40.0, px, Look.BONE)
			c.draw_string(Look.text(), r.position + Vector2(0, px * 1.1), "%+d" % q.v if q.v else "0", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, px, q.c)
			var b := Rect2(r.position.x, r.end.y - 9.0, r.size.x, 5.0)
			c.draw_rect(b, Color(Look.ASH, 0.35))
			var mid := b.get_center().x
			var to := mid + b.size.x / 2.0 * clampf(q.v / 10.0, -1.0, 1.0)
			c.draw_rect(Rect2(minf(mid, to), b.position.y, absf(to - mid), b.size.y), q.c)
			c.draw_line(Vector2(mid, b.position.y - 2.0), Vector2(mid, b.end.y + 2.0), Look.DUST, 1.0)
		"step":
			_tick(c, r.position + Vector2(9, Look.letters(15) * 0.8), q.tick, Look.ASH if dim else Look.GREEN if q.tick else Look.AMBER)
			q.p.draw(id, r.position + Vector2(26, 0), Look.ASH if dim else Look.DUST if q.tick else Look.BONE)
		"skill":
			_slab(c, r, Look.CARD, 8, Look.EDGE, 1)
			q.p.draw(id, r.position + Vector2(10, 8), Look.BONE)
			q.p2.draw(id, r.position + Vector2(10, 10.0 + q.p.get_size().y), Look.DUST)
			var w := (r.size.x - 20.0) / Skills.STEPS.size()
			for n in Skills.STEPS.size():
				var b := Rect2(r.position.x + 10.0 + n * w, r.end.y - 15.0, w - 4.0, 6.0)
				c.draw_rect(b, Color(Look.ASH, 0.35))
				if n <= q.n: c.draw_rect(Rect2(b.position, Vector2(b.size.x * (1.0 if n < q.n else float(q.part)), b.size.y)), Look.AMBER)
		"say":
			var w: float = minf(r.size.x * 0.84, q.p.get_size().x + 24.0)
			var b := Rect2(r.end.x - w if q.mine else r.position.x, r.position.y, w, r.size.y)
			_slab(c, b, Look.MINE if q.mine else Look.THEIRS, 10)
			q.p.draw(id, b.position + Vector2(12, 7), Look.BONE)
		"card":
			_face(c, q.who, Rect2(r.position, Vector2(q.pic, q.pic)))
			q.p.draw(id, r.position + Vector2(q.pic + 14.0, 0), Look.BONE)
			q.p2.draw(id, r.position + Vector2(q.pic + 14.0, q.p.get_size().y + 2.0), Look.DUST)
		"row":
			_slab(c, r, Look.PICK if sel else Look.CARD, 8, Look.AMBER if sel else q.get("edge", Color.TRANSPARENT), 2 if sel or q.has("edge") else 0)
			if q.has("who"): _face(c, q.who, Rect2(r.position + Vector2(8, 8), Vector2(44, 44)))
			if q.has("tick"): _tick(c, r.position + Vector2(18, r.size.y / 2.0), true, Color(Look.GREEN, 0.7))
			var at := r.position + Vector2(q.x, 6.0)
			if not q.p2: at.y = r.get_center().y - q.p.get_size().y / 2.0
			q.p.draw(id, at, Look.ASH if q.get("off", false) else Look.over(Look.DUST if dim else Look.BONE, sel))
			if q.p2: q.p2.draw(id, at + Vector2(0, q.p.get_size().y), Look.ASH if dim else Look.over(Look.DUST, sel))
			if q.get("n", 0): _count(c, Vector2(r.end.x - 17.0, r.get_center().y), q.n)
			if q.has("lamp"):
				_slab(c, Rect2(r.end.x - 40.0, r.get_center().y - 9.0, 32.0, 18.0), Look.AMBER if q.lamp else Color(Look.ASH, 0.5), 9)
				c.draw_circle(Vector2(r.end.x - (17.0 if q.lamp else 31.0), r.get_center().y), 6.5, Look.SOOT, true, -1.0, true)
			if q.get("right", ""): c.draw_string(Look.text(), Vector2(r.position.x, r.position.y + 8.0 + Look.letters(13)), q.right, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - (38.0 if q.get("n", 0) else 10.0), Look.letters(13), Look.over(Look.DUST, sel))
func _count(c: Control, at: Vector2, n: int) -> void:
	c.draw_circle(at, 10.5, Look.RUST, true, -1.0, true)
	c.draw_string(Look.text(), at + Vector2(-10, 5), str(n), HORIZONTAL_ALIGNMENT_CENTER, 20, Look.px(13), Look.ON)
## Drawn with a few strokes around c, s: half its size.
func _icon(on: Control, id: String, c: Vector2, s: float, ink: Color) -> void:
	var l := func(p: Array, close_ := false) -> void:
		var q := PackedVector2Array(p.map(func(v: Array) -> Vector2: return c + Vector2(v[0], v[1]) * s))
		if close_: q.append(q[0])
		on.draw_polyline(q, ink, 2.4, true)
	var ring := func(x: float, y: float, r: float, from := 0.0, to := TAU) -> void: on.draw_arc(c + Vector2(x, y) * s, r * s, from, to, 28, ink, 2.4, true)
	match id:
		"map": l.call([[-1, -0.7], [-0.33, -0.95], [0.33, -0.7], [1, -0.95], [1, 0.7], [0.33, 0.95], [-0.33, 0.7], [-1, 0.95]], true); l.call([[-0.33, -0.95], [-0.33, 0.7]]); l.call([[0.33, -0.7], [0.33, 0.95]])
		"missions": l.call([[-0.7, -0.8], [0.7, -0.8], [0.7, 1], [-0.7, 1]], true); l.call([[-0.3, -1], [0.3, -1]]); l.call([[-0.4, 0.1], [-0.1, 0.45], [0.42, -0.25]])
		"messages": l.call([[-1, -0.7], [1, -0.7], [1, 0.7], [-1, 0.7]], true); l.call([[-1, -0.7], [0, 0.15], [1, -0.7]])
		"contacts": ring.call(0.0, -0.4, 0.45); ring.call(0.0, 0.95, 0.85, PI, TAU)
		"news": l.call([[-1, -0.85], [0.7, -0.85], [0.7, 0.85], [-1, 0.85]], true); l.call([[0.7, -0.3], [1, -0.3], [1, 0.85], [0.7, 0.85]]); l.call([[-0.7, -0.5], [0.4, -0.5]]); l.call([[-0.7, 0.0], [-0.2, 0.0]]); l.call([[-0.7, 0.45], [0.4, 0.45]])
		"survey": ring.call(0.0, 0.0, 0.36); ring.call(0.0, 0.95, 1.35, PI * 1.24, PI * 1.76); ring.call(0.0, -0.95, 1.35, PI * 0.24, PI * 0.76)
		"quick": for q: Array in [[-0.6, 0.35], [0.0, -0.4], [0.6, 0.1]]: l.call([[-1, q[0]], [1, q[0]]]); on.draw_circle(c + Vector2(q[1], q[0]) * s, 0.2 * s, ink, true, -1.0, true)
		"cheats": l.call(range(10).map(func(i: int) -> Array: var v := Vector2.from_angle(-PI / 2 + i * TAU / 10) * (1.0 if i % 2 == 0 else 0.45); return [v.x, v.y + 0.08]), true)
		"skills":
			l.call([[0, 0.55], [0, 0.1], [-0.65, -0.25], [-0.65, -0.45]]); l.call([[0, 0.1], [0.65, -0.25], [0.65, -0.45]])
			for q: Array in [[0, 0.78], [-0.65, -0.7], [0.65, -0.7]]: ring.call(q[0], q[1], 0.24)
		"phone": l.call([[-0.9, -0.2], [-0.9, -0.55], [0.9, -0.55], [0.9, -0.2], [0.45, -0.2], [0.45, -0.3], [-0.45, -0.3], [-0.45, -0.2]], true); l.call([[-0.4, 0], [0.4, 0], [0.7, 0.7], [-0.7, 0.7]], true)
