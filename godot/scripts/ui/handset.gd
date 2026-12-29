class_name Handset
extends Control
## The courier's scanner as a thing one takes out and reads: map, missions, messages, contacts, news, quick
## settings, cheats, and a page kept free for skills. The game waits meanwhile. Mouse, fingers, keys and
## controller. A page is a list of items (_build) that are laid out below each other or in columns (_lay).

signal closed
## Something that has a screen of its own: "map" (at: where to look, or INF), "news", "survey".
signal go(what: String, at: Vector2)

const BODY := Color("262421")
const GLASS := Color("100f0f")
const CARD := Color("1f1d1b")
const APPS: Array[Array] = [["map", "CITY MAP"], ["missions", "MISSIONS"], ["messages", "MESSAGES"], ["contacts", "CONTACTS"], ["news", "NEWSPAPER"], ["survey", "SURVEY VIEW"], ["quick", "QUICK SETTINGS"], ["cheats", "CHEATS"], ["skills", "SKILLS"]]
const MADE := "MercatorOS"            # what runs on it, by Datum. Gerardus Mercator was the first to call a book of maps an atlas, in 1595
const TITLES := { "home": MADE, "missions": "MISSIONS", "brief": "BRIEFING", "messages": "MESSAGES", "thread": "MESSAGES", "contacts": "CONTACTS", "contact": "CONTACT", "quick": "QUICK SETTINGS", "cheats": "CHEATS", "skills": "SKILLS" }
## What the scanner learned to do (Scanner.FROM), in words.
const ABLE := { "view": "Survey view", "signals": "Traffic lights", "eyes": "Cameras", "cars": "Parked cars", "gates": "Barriers", "lamps": "Street lamps", "eraser": "The eraser" }
## Nothing behind these yet.
const LATER: Array[Array] = [["DRIVING", "Grip, nerve, and what a gearbox forgives."], ["ON FOOT", "Breath, fists, and how high a wall is."], ["SCANNING", "More cells, more reach, fewer questions."], ["REPUTATION", "What people do because it is you who asks."]]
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

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sheet.clip_contents = true; _sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_page)
	add_child(_sheet)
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
func _text(t: String, c := Grit.DUST, px := 14) -> void: _items.append({ "k": "text", "t": t, "c": c, "px": px })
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
		_items.append({ "k": "app", "id": q[0], "t": tr(q[1]), "n": n, "cols": 3, "act": _start.bind(q[0]), "dim": q[0] == "news" and Game.news.paper.is_empty() or q[0] == "survey" and not Game.scanner.has("view") })
	_now()
	_text(Game.money_text(Game.money) + "  ·  " + tr("Task of the day: %s") % _daily())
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
		_row(tr(j.job.get("title", "")), str(t.get("label", "")), _to.bind("brief", "now"), { "who": j.job.get("who", ""), "right": _left(), "edge": Grit.AMBER })
	elif j.state == "ringing": _row(tr("Somebody is calling"), tr("The phone booth, %d m from here") % roundi(j.booth_at.distance_to(Vector2(Game.player.x, Game.player.y))), _booth, { "who": "phone", "edge": Grit.AMBER })
func _left() -> String:
	var t := Game.jobs.time_left()
	return "" if t == INF else "%d:%02d" % [int(t) / 60, int(t) % 60]
func _booth() -> void:
	Game.route.set_marker(Game.jobs.booth_at); Game.route.update()
	_tell(tr("The way to the phone booth is marked."))
func _missions() -> void:
	var s := Game.story
	if not Game.classic.on: _text(tr("Classic mode is off. Nobody has any work for you, and nobody shoots.")); return
	_head(tr("NOW"))
	if Game.jobs.state in ["active", "ringing"]: _now()
	else: _text(tr("Nothing on. The phone booth rings when somebody needs you."))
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
	if m.has("brief"): _text(tr(m.brief), Grit.BONE, 16)
	if _arg == "now":
		var steps: Array = j.job.get("steps", [])
		if steps: _head(tr("SO FAR"))
		for i in mini(j.job.get("i", 0), steps.size()):
			var q: Dictionary = steps[i]
			var l: String = q.get("label", q.get("text", ""))
			if l: _items.append({ "k": "step", "t": s._fill(l, q) if q.has("x") or "{at}" not in l else tr(l), "tick": true })
		var t := j.target()
		if t.get("label", ""): _items.append({ "k": "step", "t": t.label, "tick": false })
		if j.time_left() < INF: _text(tr("Time left: %s") % _left(), Grit.AMBER)
		if t.has("x") and not t.has("hidden"): _button(tr("SHOW ON THE MAP"), _elsewhere.bind("map", Vector2(t.x, t.y)))
	elif s.done.has(m.id): _text(tr("Done. Nobody asked for a receipt."), Grit.GREEN)
	else:
		_text(tr("Pay: %s") % Game.money_text(int(m.reward)) + ("  ·  " + tr("Optional") if m.get("optional", false) else ""), Grit.GREEN)
		var lack := s.lacks(m)
		for f in lack:
			_bar(tr(Story.data.factions[f].name), s.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
			if m.get("min", {}).has(f): _text(tr("Needed: %+d. Odd jobs from the phone booth help.") % int(m.min[f]))
			else: _text(tr("They would have to like you less: %+d.") % int(m.max[f]))
		if lack.is_empty(): _button(tr("WAY TO THE PHONE BOOTH"), _booth, running)
		if running: _text(tr("One thing at a time: finish the job first."))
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
		if at != last: _items.append({ "k": "text", "t": at, "c": Grit.ASH, "px": 12, "mid": true }); last = at
		_items.append({ "k": "say", "t": l[1], "mine": l[0] })
	Game.inbox.read(_arg)
## Whoever has called or been heard. Rosa was there before.
func met() -> Array[String]:
	var l: Array[String] = ["dispatch"]
	for w in Game.inbox.order: if w not in l: l.append(w)
	for m: Dictionary in Story.data.missions: if Game.story.done.has(m.id) and m.giver not in l: l.append(m.giver)
	# The voice on the line has a name later on.
	if "mira" in l: l.erase("tipster")
	return l.filter(func(w: String) -> bool: return w not in NAMELESS and _who(w).has("card"))
func _contacts() -> void:
	for w in met(): _row(tr(_who(w).name), tr(_who(w).card), _to.bind("contact", w), { "who": w, "lines": 1 })
	_head(tr("WHO LIKES YOU"))
	for f: String in Game.story.rep: _bar(tr(Story.data.factions[f].name), Game.story.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
func _contact() -> void:
	var c := _who(_arg)
	_items.append({ "k": "card", "who": _arg, "t": tr(c.name), "sub": tr(c.card), "big": true })
	var f: Variant = c.get("faction")
	if f: _bar(tr(Story.data.factions[f].name), Game.story.rep[f], Color(Story.data.factions[f].color).lightened(0.25))
	if Game.inbox.threads.has(_arg): _row(tr("MESSAGES"), "", _to.bind("thread", _arg), { "n": Game.inbox.threads[_arg].unread })
	var l: Array = Game.story.available().filter(func(m: Dictionary) -> bool: return m.giver == _arg) if Game.classic.on else []
	if l: _head(tr("CALLS WAITING"))
	for m: Dictionary in l: _row(tr(m.title), tr(m.brief), _to.bind("brief", m.id), { "right": Game.money_text(int(m.reward)) if m.reward else "" })
func _quick() -> void:
	var w := Game.world
	var guest: bool = Game.session != null and not Game.session.host
	if guest: _text(tr("The host decides that."), Grit.AMBER)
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
	_text(tr("%d of %d earned. Each achievement brings one.") % [open_.size(), Feats.LIST.size()] + (" " + tr("Not while others are here.") if Game.session else ""))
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
	if Game.feats.use(c): _tell(tr("DONE")); Game.sound.ui("good", -6.0)
	else: _tell(tr("NOT HERE"))
	_build()
func _skills() -> void:
	_text(tr("This page is kept free. Until it does something, here is what the scanner has learned."), Grit.BONE, 15)
	_head(tr("SO FAR"))
	for a: String in ABLE:
		var got: bool = Game.scanner.has(a)
		_items.append({ "k": "step", "t": tr(ABLE[a]) + ("" if got else ": " + tr("not yet")), "tick": got, "dim": not got })
	_text(tr("Missions done: %d  ·  Achievements: %d of %d") % [Game.story.count, Game.feats.done.size(), Feats.LIST.size()])
	_head(tr("LATER"))
	for q: Array in LATER: _items.append({ "k": "later", "t": tr(q[0]), "sub": tr(q[1]), "cols": 2 })
	_text(tr("Nothing here costs or gives anything yet."))

# ---------- layout ----------
func _para(t: String, px: int, wide: float, f: Font = Grit.text(), most := -1) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = maxf(20.0, wide); p.max_lines_visible = most
	if most > 0: p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_string(t, f, px)
	return p
func _lay() -> void:
	var safe := Hud.safe_margins(self)
	var room := Rect2(safe.x + 8.0, safe.y + 8.0, size.x - safe.x - safe.z - 16.0, size.y - safe.y - safe.w - 16.0)
	# Held upright; on a low screen sideways.
	var low := room.size.y < 520.0 and room.size.x > room.size.y
	var s := Vector2(minf(room.size.x, 780.0 if low else 470.0), minf(room.size.y, 800.0))
	_dev = Rect2(room.get_center() - s / 2.0, s)
	var rim := 12.0
	var bar := 26.0
	var foot := 46.0
	_view = Rect2(_dev.position + Vector2(rim, rim + bar), Vector2(s.x - 2 * rim, s.y - 2 * rim - bar - foot))
	_low = low
	if _page != "home" or not low: _view = _view.grow_side(SIDE_TOP, -36.0)
	_sheet.position = _view.position; _sheet.size = _view.size
	var y := _dev.end.y - rim - foot
	var third := (s.x - 2 * rim) / 3.0
	for i in 3: _knobs[["back", "home", "close"][i]] = Rect2(_dev.position.x + rim + i * third, y, third, foot)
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
		"head": return Settings.letters(18) + 16.0
		"text": q.p = _para(q.t, Settings.letters(q.px), w); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER if q.get("mid", false) else HORIZONTAL_ALIGNMENT_LEFT; return q.p.get_size().y + 4.0
		"app":
			var px := Settings.letters(13)
			for word: String in str(q.t).replace("-", "- ").split(" "): px = mini(px, floori((w - 10.0) / maxf(0.1, Grit.wide(Grit.text(), word, 1.0))))
			q.p = _para(q.t, px, w - 6.0, Grit.text(), 2); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER; q.tall = maxf(62.0 + Settings.letters(13) * 2.6, minf(w * 0.96, (_view.size.y - 150.0) / 3.0)); return q.tall
		"chip":
			var px := Settings.letters(16)
			for word: String in str(q.t).split(" "): px = mini(px, floori((w - 10.0) / maxf(0.1, Grit.wide(Grit.head(), word, 1.0))))
			q.p = _para(q.t, px, w - 8.0, Grit.head(), 2); q.p.alignment = HORIZONTAL_ALIGNMENT_CENTER; return maxf(44.0, q.p.get_size().y + 14.0)
		"bar": return Settings.letters(14) * 1.5 + 12.0
		"step", "later":
			q.p = _para(q.t, Settings.letters(18 if q.k == "later" else 15), w - (20.0 if q.k == "later" else 28.0), Grit.head() if q.k == "later" else Grit.text())
			if q.k == "step": return q.p.get_size().y + 6.0
			q.p2 = _para(q.sub, Settings.letters(12), w - 20.0)
			return q.p.get_size().y + q.p2.get_size().y + 34.0
		"say": q.p = _para(q.t, Settings.letters(15), w * 0.84 - 24.0); return q.p.get_size().y + 16.0
		"card":
			var pic := 104.0 if q.get("big", false) else 60.0
			q.pic = pic
			q.p = _para(q.t, Settings.letters(24), w - pic - 14.0, Grit.head())
			q.p2 = _para(q.sub, Settings.letters(14), w - pic - 14.0)
			return maxf(pic, q.p.get_size().y + q.p2.get_size().y + 2.0) + 8.0
	# A row.
	var x := 12.0 + (56.0 if q.has("who") else 0.0) + (26.0 if q.has("tick") else 0.0)
	var right := (Grit.wide(Grit.text(), q.right, Settings.letters(13)) + 10.0 if q.get("right", "") else 0.0) + (30.0 if q.get("n", 0) or q.has("lamp") else 0.0)
	q.x = x; q.side = right
	q.p = _para(q.t, Settings.letters(18), w - x - right - 10.0, Grit.head(), 2)
	q.p2 = _para(q.sub, Settings.letters(13), w - x - (right if q.has("lamp") else 0.0) - 10.0, Grit.text(), q.get("lines", 4)) if q.sub else null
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
	var b := StyleBoxFlat.new()
	b.bg_color = c; b.set_corner_radius_all(round); b.corner_detail = 6
	if thick: b.border_color = edge; b.set_border_width_all(thick)
	on.draw_style_box(b, r)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45 * minf(1.0, _age / 0.12)))
	# Drawn in one movement from the pocket.
	var k := 1.0 - pow(1.0 - minf(1.0, _age / 0.2), 3.0)
	position.y = (1.0 - k) * size.y * 0.5
	_slab(self, _dev.grow(3), Color(0, 0, 0, 0.5), 28)
	_slab(self, _dev, BODY, 24, Color("3d3934"), 2)
	for q: Vector2 in [Vector2(0, 0.18), Vector2(1, 0.18), Vector2(0, 0.82), Vector2(1, 0.82)]: _slab(self, Rect2(_dev.position + Vector2(q.x * (_dev.size.x + 2.0) - 4.0, q.y * _dev.size.y - 22.0), Vector2(6, 44)), Grit.RUST, 3)
	_slab(self, _dev.grow(-9), GLASS, 16)
	var x := _dev.position.x + 24.0
	var w := _dev.size.x - 48.0
	var y := _dev.position.y + 12.0 + 18.0
	var f := Grit.text()
	draw_string(f, Vector2(x, y), tr("Day %d") % Game.world.day + "  " + Daylight.clock_text(Game.world.hour), HORIZONTAL_ALIGNMENT_LEFT, w * 0.5, 13, Grit.DUST)
	var right := tr("NO SUCH USER") if Game.scanner.nobody() and not Game.story.done.has("ending_law") else tr(Weather.STATES[Game.world.weather.state].label)
	draw_string(f, Vector2(x, y), right, HORIZONTAL_ALIGNMENT_RIGHT, w - 52.0, 13, Grit.DUST)
	for i in 4: draw_rect(Rect2(x + w - 40.0 + i * 11.0, y - 11.0, 8.0, 12.0), Grit.GREEN if Game.scanner.cells >= i + 1 else Color(Grit.ASH, 0.5))
	if _page == "home":
		if _low: mark(self, Vector2(x + w * 0.5 - 44.0, y - 5.0), 7.0, Grit.AMBER); draw_string(f, Vector2(x + w * 0.5 - 32.0, y), MADE, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Grit.BONE)
		else:
			mark(self, Vector2(x + 13.0, y + 27.0), 12.0, Grit.AMBER)
			var b := MADE.trim_suffix("OS")
			draw_string(Grit.head(), Vector2(x + 34.0, y + 36.0), b, HORIZONTAL_ALIGNMENT_LEFT, w, 26, Grit.BONE)
			draw_string(Grit.head(), Vector2(x + 36.0 + Grit.head().get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, y + 36.0), "OS", HORIZONTAL_ALIGNMENT_LEFT, w, 26, Grit.AMBER)
			draw_string(f, Vector2(x + 140.0, y + 35.0), edition(), HORIZONTAL_ALIGNMENT_RIGHT, w - 140.0, 13, Grit.DUST)
			draw_line(Vector2(x, y + 42.0), Vector2(x + w, y + 42.0), Color(Grit.RUST, 0.8), 2.0)
	else:
		draw_string(Grit.head(), Vector2(x, y + 36.0), tr(TITLES[_page]), HORIZONTAL_ALIGNMENT_LEFT, w, 26, Grit.BONE)
		draw_line(Vector2(x, y + 42.0), Vector2(x + w, y + 42.0), Color(Grit.RUST, 0.8), 2.0)
	for n: String in _knobs:
		var c: Vector2 = _knobs[n].get_center()
		var ink := Color(Grit.ASH, 0.5) if n == "home" and _page == "home" else Grit.DUST
		match n:
			"back": draw_polyline([c + Vector2(4, -9), c + Vector2(-5, 0), c + Vector2(4, 9)], ink, 2.5, true)
			"home": draw_polyline([c + Vector2(-9, 1), c + Vector2(0, -8), c + Vector2(9, 1)], ink, 2.5, true); draw_polyline([c + Vector2(-6, 0), c + Vector2(-6, 9), c + Vector2(6, 9), c + Vector2(6, 0)], ink, 2.5, true)
			"close": draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), ink, 2.5, true); draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), ink, 2.5, true)
		if Game.pad_active and n != "home": draw_string(f, c + Vector2(16, 6), Signs.plate(Keys.no() if n == "back" else JOY_BUTTON_BACK), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	if _said_for > 0.0:
		var p := _para(_said, Settings.letters(15), w - 32.0)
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
func _draw_page() -> void:
	var c := _sheet
	for i in _items.size():
		var q := _items[i]
		var r := Rect2(q.r.position - Vector2(0, _scroll), q.r.size)
		if r.end.y < 0.0 or r.position.y > _view.size.y: continue
		_draw_item(c, q, r, _keys and i == _sel)
	# How far down one is.
	if _tall > _view.size.y + 1.0:
		var h := _view.size.y
		c.draw_rect(Rect2(_view.size.x - 4.0, h * _scroll / _tall, 3.0, h * h / _tall), Color(Grit.DUST, 0.6))
	if _note:
		var o: Rect2 = Rect2(_note[1].position - _view.position, _note[1].size)
		_slab(c, o, Color(Grit.AMBER, _note[2]), 8)
		_note[0].draw(c.get_canvas_item(), o.position + Vector2(12, 8), Color(Grit.SOOT, _note[2]))
func _face(c: Control, who: String, r: Rect2) -> void:
	c.draw_rect(r, Color(Story.character(who)[1]))
	var file := "res://assets/faces/%s.png" % who
	if ResourceLoader.exists(file): _pics[who] = load(file); c.draw_texture_rect(_pics[who], r, false)
	elif who == "phone": _icon(c, "phone", r.get_center(), r.size.x * 0.36, Grit.SOOT)
	else: c.draw_string(Grit.head(), r.position + Vector2(0, r.size.y * 0.72), tr(Story.character(who)[0]).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, roundi(r.size.y * 0.6), Color(0, 0, 0, 0.6))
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
			c.draw_string(Grit.head(), Vector2(r.position.x, r.end.y - 5.0), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, Settings.letters(18), Grit.AMBER)
			c.draw_line(Vector2(r.position.x, r.end.y), r.end, Color(Grit.ASH, 0.5), 1.0)
		"text": q.p.draw(id, r.position + Vector2(0, 2), q.c)
		"app":
			_slab(c, r, Color("3a2a1c") if sel else CARD, 10, Grit.AMBER if sel else Color("35312c"), 2)
			_icon(c, q.id, Vector2(r.get_center().x, r.position.y + 32.0 + (q.tall - 96.0) * 0.4), 17.0 + maxf(0.0, q.tall - 100.0) * 0.12, Grit.ASH if dim else Grit.AMBER)
			q.p.draw(id, Vector2(r.position.x + 3.0, r.position.y + minf(58.0 + (q.tall - 96.0) * 0.6, q.tall - q.p.get_size().y - 5.0)), Grit.ASH if dim else Grit.BONE)
			if q.n: _count(c, Vector2(r.end.x - 15.0, r.position.y + 15.0), q.n)
		"chip":
			var back_ := Grit.AMBER if q.on else Color("3a2a1c") if sel else CARD
			_slab(c, r, Color(back_, 0.5) if q.off else back_, 8, Grit.AMBER if sel or q.on or q.has("wide") and not q.off else Color("35312c"), 2)
			q.p.draw(id, Vector2(r.position.x + 4.0, r.get_center().y - q.p.get_size().y / 2.0), Grit.SOOT if q.on else Grit.ASH if q.off else Grit.BONE)
		"bar":
			var px := Settings.letters(14)
			c.draw_string(Grit.text(), r.position + Vector2(0, px * 1.1), q.t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40.0, px, Grit.BONE)
			c.draw_string(Grit.text(), r.position + Vector2(0, px * 1.1), "%+d" % q.v if q.v else "0", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, px, q.c)
			var b := Rect2(r.position.x, r.end.y - 9.0, r.size.x, 5.0)
			c.draw_rect(b, Color(Grit.ASH, 0.35))
			var mid := b.get_center().x
			var to := mid + b.size.x / 2.0 * clampf(q.v / 10.0, -1.0, 1.0)
			c.draw_rect(Rect2(minf(mid, to), b.position.y, absf(to - mid), b.size.y), q.c)
			c.draw_line(Vector2(mid, b.position.y - 2.0), Vector2(mid, b.end.y + 2.0), Grit.DUST, 1.0)
		"step":
			_tick(c, r.position + Vector2(9, Settings.letters(15) * 0.8), q.tick, Grit.ASH if dim else Grit.GREEN if q.tick else Grit.AMBER)
			q.p.draw(id, r.position + Vector2(26, 0), Grit.ASH if dim else Grit.DUST if q.tick else Grit.BONE)
		"later":
			_slab(c, r, Color(CARD, 0.6), 8, Color(Grit.ASH, 0.6), 1)
			q.p.draw(id, r.position + Vector2(10, 8), Grit.DUST)
			q.p2.draw(id, r.position + Vector2(10, 10.0 + q.p.get_size().y), Grit.ASH)
			for n in 5: c.draw_rect(Rect2(r.position.x + 10.0 + n * 16.0, r.end.y - 14.0, 12.0, 5.0), Color(Grit.ASH, 0.7), false, 1.0)
		"say":
			var w: float = minf(r.size.x * 0.84, q.p.get_size().x + 24.0)
			var b := Rect2(r.end.x - w if q.mine else r.position.x, r.position.y, w, r.size.y)
			_slab(c, b, Color("4a3418") if q.mine else Color("2b2825"), 10)
			q.p.draw(id, b.position + Vector2(12, 7), Grit.BONE)
		"card":
			_face(c, q.who, Rect2(r.position, Vector2(q.pic, q.pic)))
			q.p.draw(id, r.position + Vector2(q.pic + 14.0, 0), Grit.BONE)
			q.p2.draw(id, r.position + Vector2(q.pic + 14.0, q.p.get_size().y + 2.0), Grit.DUST)
		"row":
			_slab(c, r, Color("3a2a1c") if sel else CARD, 8, Grit.AMBER if sel else q.get("edge", Color.TRANSPARENT), 2 if sel or q.has("edge") else 0)
			if q.has("who"): _face(c, q.who, Rect2(r.position + Vector2(8, 8), Vector2(44, 44)))
			if q.has("tick"): _tick(c, r.position + Vector2(18, r.size.y / 2.0), true, Color(Grit.GREEN, 0.7))
			var at := r.position + Vector2(q.x, 6.0)
			if not q.p2: at.y = r.get_center().y - q.p.get_size().y / 2.0
			q.p.draw(id, at, Grit.ASH if q.get("off", false) else Grit.DUST if dim else Grit.BONE)
			if q.p2: q.p2.draw(id, at + Vector2(0, q.p.get_size().y), Grit.ASH if dim else Grit.DUST)
			if q.get("n", 0): _count(c, Vector2(r.end.x - 17.0, r.get_center().y), q.n)
			if q.has("lamp"):
				_slab(c, Rect2(r.end.x - 40.0, r.get_center().y - 9.0, 32.0, 18.0), Grit.AMBER if q.lamp else Color(Grit.ASH, 0.5), 9)
				c.draw_circle(Vector2(r.end.x - (17.0 if q.lamp else 31.0), r.get_center().y), 6.5, Grit.SOOT, true, -1.0, true)
			if q.get("right", ""): c.draw_string(Grit.text(), Vector2(r.position.x, r.position.y + 8.0 + Settings.letters(13)), q.right, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - (38.0 if q.get("n", 0) else 10.0), Settings.letters(13), Grit.DUST)
func _count(c: Control, at: Vector2, n: int) -> void:
	c.draw_circle(at, 10.5, Grit.RUST, true, -1.0, true)
	c.draw_string(Grit.text(), at + Vector2(-10, 5), str(n), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Grit.BONE)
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
