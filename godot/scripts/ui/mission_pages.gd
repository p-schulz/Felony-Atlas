class_name MissionPages
extends RefCounted
## The mission editor: three pages of the menu. A list, one mission, one step of it. Every change
## is written at once. Places are a distance, the nearest shop of a kind, or a point on the city map.

static var GREEN: Color:
	get: return Look.GREEN
const WHERE: Array[Array] = [["CLOSE BY", [40, 120]], ["A FEW STREETS", [150, 400]], ["FAR", [400, 900]], ["VERY FAR", [900, 2500]]]
const PLACES: Array[String] = ["garage", "guns", "food", "medic", "clothes", "jewel", "house", "station", "clinic", "bank", "stop", "fuel", "barber"]
const LIMITS: Array[int] = [0, 30, 45, 60, 90, 120, 180, 300, 600]
const PAY: Array[int] = [0, 50, 100, 200, 300, 500, 800, 1200, 2000, 3000, 5000]
const CARS: Array[Array] = [["ANY", ["car", "van"]], ["CAR", ["car"]], ["VAN", ["van"]], ["LORRY", ["truck"]], ["BUS", ["bus"]], ["MOTORCYCLE", ["motorcycle"]], ["TAXI", ["taxi"]]]
const ARMS: Array[Array] = [["BATS", ["bat"]], ["PISTOLS", ["pistol", "bat"]], ["SUBMACHINE GUNS", ["smg", "pistol"]], ["SHOTGUNS", ["shotgun", "pistol"]], ["RIFLES", ["rifle", "smg"]]]
const DOING: Array[Array] = [["enter", "GET IN", "Get into a vehicle"], ["leave", "GET OUT", "Get out"], ["speed", "DRIVE FAST", "Drive this fast"], ["work", "PAID WORK", "Earn an honest fare"], ["rob", "ROB A SHOP", "Rob a shop"], ["gold", "BREAK SHOWCASES", "Break the showcases of a jeweller"], ["metro", "TAKE THE UNDERGROUND", "Get on an underground train"], ["boat", "TAKE A BOAT", "Get into a boat"], ["fly", "FLY", "Take off in a helicopter"], ["photo", "TAKE A PHOTO", "Take a photo"], ["sight", "PHOTOGRAPH A SIGHT", "Photograph a sight"], ["stunt", "STUNT JUMP", "Land a stunt jump"], ["package", "FIND A PACKAGE", "Find a hidden package"]]
const OUT: Array[String] = ["go", "deliver", "take_out", "hold", "hit", "smash"]      # steps that end at a point of the map
const WAYS: Array[Array] = [["any", "ANY WAY"], ["quiet", "WITHOUT POLICE"], ["melee", "FISTS OR A BAT"]]
const GOODS: Array[Array] = [["crates", "CRATES"], ["machines", "SLOT MACHINES"], ["presses", "PRINTING PRESSES"], ["barrels", "BARRELS"]]

var _menu: WeakRef
var m := {}                        # the open mission
var at := 0                        # the open step

func _init(menu: StartMenu) -> void: _menu = weakref(menu)
func menu() -> StartMenu: return _menu.get_ref()
static func t(s: String) -> String: return Lang.t(s)
func rows(page: String) -> Array[Dictionary]:
	match page:
		"mission": return _mission()
		"step": return _step()
	return _list()
func _keep() -> void: if not Custom.write(m): menu()._say("THIS CANNOT BE SAVED HERE")
func _open(q: Dictionary) -> void: m = q; menu()._go("mission")
## Its text from the clipboard or a file.
func take(s: String, say := true) -> bool:
	var q := Custom.parse(s)
	if q.is_empty():
		if say: menu()._say("THERE IS NO MISSION IN THE CLIPBOARD")
		return false
	m = q; _keep()
	menu()._root("missions"); menu()._trail = [["main", 0]]; menu()._go("mission")
	menu()._say("MISSION TAKEN IN", StartMenu.GOLD)
	return true

# ---------- pages ----------
func _list() -> Array[Dictionary]:
	var u := menu()
	var r: Array[Dictionary] = []
	for q in Custom.list():
		var no := Custom.trouble(q) if Game.running else ""
		r.append(u._item(q.title, _open.bind(q), t(no) if no else t("%d STEPS, %s") % [q.steps.size(), Game.money_text(q.reward)]))
		if no: r[-1].color = StartMenu.DIM
	r.append(u._item("NEW MISSION", func() -> void: m = Custom.fresh(); _keep(); u._go("mission"), "WHO CALLS, WHAT TO DO, WHAT IT PAYS")); r[-1].color = GREEN
	r.append(u._item("PASTE A MISSION", func() -> void: take(DisplayServer.clipboard_get()), "SOMEONE SENT YOU THE TEXT OF ONE. FILES CAN BE DROPPED HERE"))
	if not OS.has_feature("mobile"): r.append(u._item("OPEN THE FOLDER", func() -> void: DirAccess.make_dir_recursive_absolute(Custom.dir); OS.shell_open(ProjectSettings.globalize_path(Custom.dir)), "ONE FILE PER MISSION, AS IN THE STORY"))
	r.append(u._return())
	return r
static func _said(l: Array, i: int) -> String: return l[i][1] if i < l.size() else ""
func _say(key: String, i: int, s: String, of := {}) -> void:
	var o: Dictionary = of if of else m
	if not o.has(key): o[key] = []
	while o[key].size() <= i: o[key].append([m.giver, ""])
	o[key][i][1] = s
	while o[key] and o[key][-1][1] == "": o[key].pop_back()
	_keep()
func _cycle(list: Array, now: Variant, by: int) -> Variant: return list[posmod(maxi(0, list.find(now)) + by, list.size())]
func _mission() -> Array[Dictionary]:
	var u := menu()
	var no := Custom.trouble(m)
	var people: Array = Story.data.characters.keys().filter(func(k: String) -> bool: return k not in ["phone", "self"])
	var r: Array[Dictionary] = [u._item("PLAY IT NOW", _play, t(no) if no else t("THE PHONE CAN WAIT") if Game.running else t("IN A RUNNING CITY ONLY"), not Game.running or no != ""),
		u.field(0, "TITLE", m.title, func(s: String) -> void: if s.strip_edges(): m.title = s; _keep(), "", 40),
		u._own("WHO CALLS", t(Story.character(m.giver)[0]).to_upper(), "", func(by: int) -> void: _caller(_cycle(people, m.giver, by))),
		u._own("PAY", Game.money_text(m.reward), "", func(by: int) -> void: m.reward = _cycle(PAY, m.reward, by) if m.reward in PAY else 300; _keep()),
		u._own("ON THE PHONE", t("ON") if m.phone else t("OFF"), "THE BOOTH OFFERS IT IN EVERY WORLD", func(_by: int) -> void: m.phone = not m.phone; _keep()),
		u._head("WHAT TO DO")]
	r[0].color = GREEN
	for i: int in m.steps.size():
		var s: Dictionary = m.steps[i]
		r.append(u._item("%d. %s" % [i + 1, s.get("label", s.get("text", ""))], func() -> void: at = i; u._go("step"), t(Custom.TYPES[s.type].name) + (": " + _where(s) if s.type in ["go", "deliver", "take_out", "hold", "hit", "smash"] and not s.get("inside", false) else "")))
	r.append(u._item("ADD A STEP", func() -> void: m.steps.append(Custom.step("go")); at = m.steps.size() - 1; _keep(); u._go("step"), "", m.steps.size() >= Custom.STEPS)); r[-1].color = GREEN
	r.append_array([u._head("WHAT IS SAID"), u.field(1, "THE CALL", _said(m.intro, 0), func(s: String) -> void: _say("intro", 0, s), "{AT} BECOMES THE PLACE, {CAR} THE VEHICLE OF THE FIRST STEP"),
		u.field(2, "AND THEN", _said(m.intro, 1), func(s: String) -> void: _say("intro", 1, s)),
		u.field(3, "WHEN IT IS DONE", _said(m.outro, 0), func(s: String) -> void: _say("outro", 0, s)),
		u.field(4, "WHEN IT GOES WRONG", _said(m.gripe, 0), func(s: String) -> void: _say("gripe", 0, s)),
		u._head("THIS MISSION"),
		u._item("COPY AS TEXT", func() -> void: DisplayServer.clipboard_set(Custom.text(m)); u._say("COPIED. PASTE IT ANYWHERE", StartMenu.GOLD), "TO SEND IT TO SOMEONE. THEY PASTE IT IN THE LIST"),
		u._item("COPY", func() -> void: m = Custom.parse(Custom.text(m)); m.title = (m.title.left(36) + " 2"); _keep(); u._say("COPIED", StartMenu.GOLD); u._build(), "A SECOND ONE, THE SAME SO FAR"),
		u._item("DELETE", u._ask.bind("DELETE THIS MISSION?", func() -> void: Custom.remove(m); u._root("missions"); u._trail = [["main", 0]]; u._say("GONE", StartMenu.GOLD))),
		u._return()])
	return r
func _caller(who: String) -> void:
	# Whatever the old one said, the new one says.
	var was: String = m.giver
	var swap := func(l: Array) -> void: for q: Array in l: if q[0] == was: q[0] = who
	for l: Array in [m.intro, m.outro, m.gripe]: swap.call(l)
	for s: Dictionary in m.steps: swap.call(s.get("say", [])); swap.call(s.get("done", []))
	m.giver = who; _keep()
func _play() -> void:
	var j := Game.jobs
	if j.state == "active":
		if not j.job.get("mission", {}).has("own"): menu()._say("ONE JOB AT A TIME"); return
		j.fail("Cut.")
	if not Game.classic.on: Game.classic.set_enabled(true)
	if Game.story.start(Custom.parse(Custom.text(m)), true): menu()._resume()
	else: menu()._say("THIS CITY HAS NO PLACE FOR THE FIRST STEP")
func _where(s: Dictionary) -> String:
	if s.has("fixed"): return t("ON THE MAP")
	if s.has("place"): return t(Places.KINDS[s.place].name).to_upper() if s.place != "shop" else t("A SHOP")
	for q in WHERE: if s.get("near", []) == q[1] or s.has("near") and absf(s.near[1] - q[1][1]) < 1.0: return t(q[0])
	return "%d - %d M" % [s.near[0], s.near[1]] if s.has("near") else t("A FEW STREETS")
func _place(s: Dictionary, by: int) -> void:
	var o: Array = []
	for q in WHERE: o.append(q[1])
	o.append_array(PLACES)
	var now := o.find(s.place) if s.has("place") else -1
	if now < 0 and s.has("near") and not s.has("fixed"): for i in WHERE.size(): if absf(s.near[1] - WHERE[i][1][1]) < 1.0: now = i
	var v: Variant = o[posmod(now + by, o.size()) if now >= 0 else 1]
	s.erase("place"); s.erase("fixed")
	if v is String: s.place = v
	else: s.near = v.duplicate()
	_keep()
func _fix(s: Dictionary, q: Vector2) -> void:
	if q == Vector2.INF: menu()._build(); return
	var h := Game.map.height(q.x, q.y, Game.player.h, 60.0)
	s.erase("place"); s.fixed = { "x": snappedf(q.x, 0.1), "y": snappedf(q.y, 0.1), "h": 0.0 if is_nan(h) else snappedf(h, 0.1) }
	if m.map and m.map != Custom.here(): for o: Dictionary in m.steps: if not is_same(o, s): o.erase("fixed")      # those were in another city
	m.map = Custom.here(); m.map_title = Game.world.package.manifest.title
	_keep(); menu()._build(); menu()._say(t("THERE: %s") % Game.jobs.place_name(q.x, q.y), StartMenu.GOLD)
func _step() -> Array[Dictionary]:
	var u := menu()
	if m.steps.is_empty(): return [u._return()]
	at = clampi(at, 0, m.steps.size() - 1)
	var s: Dictionary = m.steps[at]
	var kinds: Array = Custom.TYPES.keys().filter(func(k: String) -> bool: return k != "choice")
	var r: Array[Dictionary] = []
	if s.type != "choice":
		r.append(u._own("KIND", t(Custom.TYPES[s.type].name), "", func(by: int) -> void: _turn_into(_cycle(kinds, s.type, by))))
		r.append(u.field(0, "ON THE SCREEN", s.get("label", ""), func(x: String) -> void: s.label = x; _keep(), "WHAT THE BAR AT THE TOP SAYS", 80))
	else: r.append(u.field(0, "QUESTION", s.text, func(x: String) -> void: s.text = x; _keep(), "ITS ANSWERS ARE WRITTEN IN THE FILE", 80))
	r.append(u.field(1, "SAID BEFORE", _said(s.get("say", []), 0), func(x: String) -> void: _say("say", 0, x, s), "NOT FOR THE FIRST STEP: THE CALL SAYS IT" if at == 0 else ""))
	r.append(u.field(2, "SAID AFTER", _said(s.get("done", []), 0), func(x: String) -> void: _say("done", 0, x, s)))
	var num := func(label: String, key: String, list: Array, show: Callable, tip := "") -> Dictionary:
		var now: int = roundi(s.get(key, list[0]))
		return u._own(label, show.call(now), tip, func(by: int) -> void: s[key] = _cycle(list, now, by) if now in list else list[1]; _keep())
	var plain := func(n: int) -> String: return str(n)
	if s.type in ["hit", "smash"]:
		r.append(u._own("BEHIND A DOOR", t("ON") if s.get("inside", false) else t("OFF"), "", func(_by: int) -> void: s.inside = not s.get("inside", false); s.erase("place"); s.erase("fixed"); _keep()))
	if s.type in ["fetch", "hand_in"] or s.get("inside", false):
		r.append(u._own("WHERE", t("ANY DOOR") if not s.has("place") else t(Places.KINDS[s.place].name).to_upper(), "", func(by: int) -> void:
			var doors: Array = [""] + Indoors.HOUSES.keys()
			var d: String = _cycle(doors, s.get("place", ""), by)
			if d: s.place = d
			else: s.erase("place")
			_keep()))
	if s.type in ["go", "deliver", "take_out", "hold"] or s.type in ["hit", "smash"] and not s.get("inside", false):
		r.append(u._own("WHERE", _where(s), "", func(by: int) -> void: _place(s, by)))
		r.append(u._item("PICK IT ON THE MAP", func() -> void: u.locate.emit(func(q: Vector2) -> void: _fix(s, q)), "" if Game.running else "IN A RUNNING CITY ONLY", not Game.running))
		r.append(u._item("WHERE I STAND", func() -> void: _fix(s, Vector2(Game.player.x, Game.player.y)), "" if Game.running else "IN A RUNNING CITY ONLY", not Game.running))
	match s.type:
		"go": r.append(u._own("BY CAR", t("ON") if s.get("drive", false) else t("OFF"), "ON: IT COUNTS ON WHEELS ONLY", func(_by: int) -> void: s.drive = not s.get("drive", false); s.road = s.drive; s.r = 6.0 if s.drive else 3.5; _keep()))
		"fetch": r.append(num.call("GUARDS", "guards", [0, 1, 2, 3, 4, 6, 8], plain))
		"hit":
			r.append(u.field(3, "NAME", s.get("who", ""), func(x: String) -> void:
				if x.strip_edges(): s.who = x
				else: s.erase("who")
				_keep(), "EMPTY: SOMEBODY NEW EVERY TIME", 40))
			var looks: Array = [""] + Marks.LOOKS.keys()
			r.append(u._own("WEARS", t(s.look).to_upper() if s.has("look") else t("ANY"), "", func(by: int) -> void:
				var x: String = _cycle(looks, s.get("look", ""), by)
				if x: s.look = x
				else: s.erase("look")
				_keep()))
			var i := maxi(0, WAYS.find_custom(func(q: Array) -> bool: return q[0] == s.get("way", "any")))
			r.append(u._own("HOW", t(WAYS[i][1]), "THE BONUS IS PAID IF IT IS DONE LIKE THIS", func(by: int) -> void: s.way = WAYS[posmod(i + by, WAYS.size())][0]; _keep()))
			if i: r.append(num.call("BONUS", "bonus", [0, 50, 100, 200, 300, 500, 1000], func(n: int) -> String: return Game.money_text(n)))
			r.append(num.call("GUARDS", "guards", [0, 1, 2, 3, 4, 6, 8], plain))
		"smash":
			var i := maxi(0, GOODS.find_custom(func(q: Array) -> bool: return q[0] == s.get("what", "crates")))
			r.append(u._own("WHAT", t(GOODS[i][1]), "", func(by: int) -> void: s.what = GOODS[posmod(i + by, GOODS.size())][0]; _keep()))
			r.append(num.call("HOW MANY", "n", [4, 5, 6, 8, 10, 1, 2, 3], plain))
			r.append(num.call("GUARDS", "guards", [0, 1, 2, 3, 4, 6, 8], plain))
		"steal", "wreck":
			var i := maxi(0, CARS.find_custom(func(q: Array) -> bool: return q[1] == s.get("car", [])))
			r.append(u._own("VEHICLE", t(CARS[i][0]), "", func(by: int) -> void: s.car = CARS[posmod(i + by, CARS.size())][1].duplicate(); _keep()))
			r.append(num.call("GUARDS", "guards", [0, 1, 2, 3, 4, 6, 8], plain))
		"take_out", "survive": r.append(num.call("OPPONENTS", "n", [4, 5, 6, 8, 10, 12, 1, 2, 3], plain))
		"chase": r.append(num.call("HOW TOUGH", "hp", [90, 130, 200, 320, 60], plain))
		"do":
			var i := maxi(0, DOING.find_custom(func(q: Array) -> bool: return q[0] == s.what))
			r.append(u._own("WHAT", t(DOING[i][1]), "", func(by: int) -> void:
				var q := DOING[posmod(i + by, DOING.size())]
				s.what = q[0]; s.label = t(q[2]); s.erase("place"); s.erase("n")
				if q[0] == "speed": s.n = 80
				if q[0] == "rob": s.place = "shop"
				_keep()))
			if s.what == "speed": r.append(num.call("HOW FAST", "n", [80, 100, 120, 150, 40, 60], func(n: int) -> String: return "%d KM/H" % n))
			elif s.what not in ["enter", "leave"]: r.append(num.call("HOW OFTEN", "n", [1, 2, 3, 5], plain))
	if s.type in ["survive", "hold"]: r.append(num.call("HOW LONG", "secs", [60, 90, 120, 180, 20, 30, 45], func(n: int) -> String: return "%d S" % n))
	if s.type in ["take_out", "survive"] or s.get("guards", 0) > 0:
		if not s.has("faction"): s.faction = "cartographers"
		r.append(u._own("WHO THEY ARE", t(Story.data.factions[s.faction].name).to_upper(), "", func(by: int) -> void: s.faction = _cycle(Story.data.factions.keys(), s.faction, by); _keep()))
		var i := maxi(0, ARMS.find_custom(func(q: Array) -> bool: return q[1] == s.get("guns", ["pistol", "bat"])))
		r.append(u._own("THEY CARRY", t(ARMS[i][0]), "", func(by: int) -> void: s.guns = ARMS[posmod(i + by, ARMS.size())][1].duplicate(); _keep()))
	if s.type == "lose_heat": r.append(u._own("POLICE", str(floori(s.min)), "HOW MANY SHIELDS", func(by: int) -> void: s.min = [1.5, 2.5, 3.5, 4.5, 5.0][posmod(floori(s.min) - 1 + by, 5)]; _keep()))
	elif s.type != "choice": r.append(u._own("POLICE", str(floori(s.get("heat", 0.0))), "THEY COME WHEN THIS STEP BEGINS", func(by: int) -> void: var h := posmod(floori(s.get("heat", 0.0)) + by, 6); s.heat = minf(5.0, h + 0.5) if h else 0.0; _keep()))
	if s.type not in ["survive", "choice"]: r.append(num.call("TIME LIMIT", "time", LIMITS, func(n: int) -> String: return "%d:%02d" % [n / 60, n % 60] if n else t("NONE")))
	r.append(u._head("THIS STEP"))
	r.append(u._item("EARLIER", _shift.bind(-1), "", at == 0)); r.append(u._item("LATER", _shift.bind(1), "", at == m.steps.size() - 1))
	r.append(u._item("ONE MORE LIKE IT", func() -> void: m.steps.insert(at + 1, s.duplicate(true)); at += 1; _keep(); u._build(); u._say(t("THIS IS STEP %d") % (at + 1), StartMenu.GOLD), "", m.steps.size() >= Custom.STEPS))
	r.append(u._item("DELETE", func() -> void: m.steps.remove_at(at); _keep(); u._go_back(), "", m.steps.size() < 2))
	r.append(u._return())
	return r
func _shift(by: int) -> void:
	var s: Dictionary = m.steps[at]
	m.steps.remove_at(at); at += by; m.steps.insert(at, s); _keep()
	menu()._build(); menu()._say(t("THIS IS STEP %d") % (at + 1), StartMenu.GOLD)
func _turn_into(type: String) -> void:
	var s: Dictionary = m.steps[at]
	var q := Custom.step(type)
	if s.get("label", "") != Lang.t(Custom.TYPES[s.type].new.get("label", "")) and s.type != "do": q.label = s.label
	for k: String in ["say", "done", "time", "heat", "fixed", "place", "near"]:
		if s.has(k) and (k not in ["fixed", "place", "near"] or type in OUT and s.type in OUT and not s.get("inside", false)): q[k] = s[k]
	m.steps[at] = q; _keep()
