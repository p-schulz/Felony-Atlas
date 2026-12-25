class_name Custom
## Missions the player wrote (scripts/ui/mission_pages.gd) or got from someone else: one JSON file
## each in user://missions/, in the shape of those in story.json. They run like the story's, but
## leave its progress and everyone's opinion alone. Whatever comes from a file is checked first.

static var dir := "user://missions/"
const MARK := "felony_atlas_mission"
const BIGGEST := 200000            # bytes
const STEPS := 30
const RICH := 5000                 # the most one may pay
## Types of steps, what the editor calls them, and what one starts as.
const TYPES := {
	"go": { "name": "GO THERE", "new": { "label": "Go there", "near": [150, 400] } },
	"steal": { "name": "TAKE A VEHICLE", "new": { "label": "Take the {car}", "car": ["car", "van"] } },
	"deliver": { "name": "BRING IT", "new": { "label": "Bring it there", "near": [150, 400] } },
	"wreck": { "name": "DESTROY A VEHICLE", "new": { "label": "Destroy the {car}", "car": ["car", "van"] } },
	"chase": { "name": "STOP A DRIVER", "new": { "label": "Stop the car", "near": [60, 180], "hp": 90 } },
	"take_out": { "name": "FIGHT", "new": { "label": "Clear the corner", "near": [40, 120], "n": 4, "faction": "cartographers", "guns": ["pistol", "bat"] } },
	"survive": { "name": "HOLD OUT", "new": { "label": "Stay alive", "n": 5, "secs": 60, "faction": "cartographers", "guns": ["pistol", "bat"] } },
	"hold": { "name": "BREAK IN", "new": { "label": "Open the safe", "near": [40, 120], "secs": 25, "r": 5.0, "least": 8.0, "alarm": 0.3, "peak": 3.4, "pay": 40.0 } },
	"fetch": { "name": "GET IT FROM INSIDE", "new": { "label": "Get the case from inside", "near": [80, 300], "guards": 3, "faction": "nightshift", "guns": ["pistol", "bat"] } },
	"hit": { "name": "A CONTRACT", "new": { "label": "Get rid of {who}", "near": [80, 300], "inside": false, "way": "any", "bonus": 0, "guards": 0, "faction": "nightshift", "guns": ["pistol", "bat"] } },
	"smash": { "name": "BREAK THINGS", "new": { "label": "Break everything", "near": [80, 300], "inside": false, "what": "crates", "n": 4, "guards": 0, "faction": "nightshift", "guns": ["pistol", "bat"] } },
	"hand_in": { "name": "BRING IT INSIDE", "new": { "label": "Put it on the counter", "near": [80, 300] } },
	"lose_heat": { "name": "LOSE THE POLICE", "new": { "label": "Lose the police", "min": 2.5 } },
	"do": { "name": "DO SOMETHING", "new": { "label": "Get into a vehicle", "what": "enter" } },
	"choice": { "name": "DECIDE", "new": { "text": "And now?", "options": [] } },
}
const NUM := { "r": [1.5, 30.0], "pace": [1.0, 40.0], "extra": [0.0, 600.0], "time": [0.0, 3600.0], "heat": [0.0, 5.0], "min": [1.0, 5.0], "n": [1.0, 200.0], "secs": [5.0, 600.0], "guards": [0.0, 10.0], "hp": [20.0, 2000.0], "least": [1.0, 300.0], "alarm": [0.0, 1.0], "peak": [0.0, 5.0], "pay": [0.0, 200.0], "bonus": [0.0, 2000.0] }
const GUNS: Array[String] = ["bat", "pistol", "smg", "shotgun", "rifle"]
const CARS: Array[String] = ["car", "van", "truck", "bus", "motorcycle", "bicycle", "scooter", "taxi"]

static func any() -> bool: return DirAccess.dir_exists_absolute(dir) and not list().is_empty()
static var _list: Array[Dictionary] = []
static var _read := false
## All of them, by title.
static func list() -> Array[Dictionary]:
	if _read: return _list
	_read = true; _list = []
	if not DirAccess.dir_exists_absolute(dir): return _list
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() != "json" or FileAccess.get_size(dir + f) > BIGGEST: continue
		var m := parse(FileAccess.get_file_as_string(dir + f))
		if m: m.id = f.get_basename(); _list.append(m)
	_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	return _list
## Those the phone offers here.
static func offered() -> Array[Dictionary]: return list().filter(func(m: Dictionary) -> bool: return m.phone and trouble(m) == "")
static func here() -> String: return Game.world.package.path.get_file().get_basename() if Game.running or Game.jobs else ""
## Why it cannot be played in this city, "" if it can.
static func trouble(m: Dictionary) -> String:
	if m.steps.is_empty(): return "IT HAS NO STEPS YET"
	var got := false
	for s: Dictionary in m.steps:
		if s.type == "steal": got = true
		if s.type == "deliver" and not got: return "BRING IT: BRING WHAT? IT TAKES A STEP 'TAKE A VEHICLE' BEFORE"
	if m.map and m.map != here(): return Lang.t("ITS PLACES ARE IN %s") % m.map_title
	return ""
static func fresh() -> Dictionary:
	return clean({ "title": Lang.t("New mission"), "giver": "dispatch", "reward": 300, "phone": true, "intro": [["dispatch", ""]], "outro": [["dispatch", ""]], "gripe": [["dispatch", ""]], "steps": [step("go")] })
static func step(type: String) -> Dictionary:
	var s: Dictionary = TYPES[type].new.duplicate(true)
	s.type = type; s.label = Lang.t(s.get("label", ""))
	return s
static func write(m: Dictionary) -> bool:
	if not m.steps.any(_fixed): m.map = ""; m.map_title = ""
	if m.get("id", "") == "":
		var base := ""
		for c: String in m.title.to_lower().replace("ä", "ae").replace("ö", "oe").replace("ü", "ue").replace("ß", "ss"): base += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "-"
		base = base.left(40).trim_prefix("-").trim_suffix("-")
		if base == "": base = "mission"
		m.id = base
		var n := 2
		while FileAccess.file_exists(dir + m.id + ".json"): m.id = "%s-%d" % [base, n]; n += 1
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + m.id + ".json", FileAccess.WRITE)
	if f == null: return false
	f.store_string(text(m)); f.close()
	_read = false
	return true
static func remove(m: Dictionary) -> void:
	if m.get("id", ""): DirAccess.remove_absolute(dir + m.id + ".json")
	_read = false
## For a file, or for the clipboard and someone else.
static func text(m: Dictionary) -> String:
	var o := { MARK: 1 }
	for k: String in ["title", "giver", "reward", "phone", "map", "map_title", "intro", "steps", "outro", "gripe"]: o[k] = m[k]
	return JSON.stringify(o, "\t", false)
## {} if it is no mission.
static func parse(t: String) -> Dictionary:
	if t.length() > BIGGEST or not MARK in t: return {}
	var j := JSON.new()
	if j.parse(t) != OK or not j.data is Dictionary or not j.data.has(MARK): return {}
	return clean(j.data)
static func _fixed(s: Dictionary) -> bool: return s.has("fixed")

# ---------- checking ----------
static func _word(v: Variant, most := 200) -> String:
	if not v is String: return ""
	var s: String = v.left(most).replace("\n", " ").strip_edges(true, false)
	for k: String in ["{AT}", "{CAR}", "{DER}", "{DEN}", "{DEM}", "{EIN}", "{EINEN}", "{WHO}", "{LOOK}"]: s = s.replace(k, k.to_lower())     # as the menu shows them
	return s
static func _num(v: Variant, a: float, b: float, other: float) -> float: return clampf(v, a, b) if (v is float or v is int) and is_finite(v) else other
static func _lines(v: Variant, giver: String) -> Array:
	var o := []
	if v is Array: for l: Variant in v:
		if o.size() < 8 and l is Array and l.size() == 2: o.append([l[0] if l[0] is String and Story.data.characters.has(l[0]) else giver, _word(l[1])])
	return o
static func clean(d: Dictionary) -> Dictionary:
	Story.character("")            # reads the story, whose people and factions these are
	var giver: String = d.giver if d.get("giver") is String and Story.data.characters.has(d.giver) else "dispatch"
	var m := { "own": true, "gen": true, "rep": {}, "id": "", "title": _word(d.get("title"), 40), "giver": giver, "reward": int(_num(d.get("reward"), 0, RICH, 300)), "phone": d.get("phone") is bool and d.phone,
		"map": _word(d.get("map"), 80), "map_title": _word(d.get("map_title"), 80), "intro": _lines(d.get("intro"), giver), "outro": _lines(d.get("outro"), giver), "gripe": _lines(d.get("gripe"), giver), "steps": _steps(d.get("steps"), giver, 0) }
	if m.title == "": m.title = Lang.t("New mission")
	return m
static func _steps(v: Variant, giver: String, deep: int) -> Array:
	var o := []
	if v is Array: for s: Variant in v:
		if o.size() < STEPS and s is Dictionary and s.get("type") is String and TYPES.has(s.type) and (s.type != "choice" or deep < 2):
			var q := _step(s, giver, deep)
			if q: o.append(q)
	return o
static func _step(d: Dictionary, giver: String, deep: int) -> Dictionary:
	var type: String = d.type
	var base: Dictionary = TYPES[type].new
	var s := { "type": type }
	for k: String in ["label", "text"]: if d.has(k): s[k] = _word(d[k], 80)
	for k: String in NUM: if d.has(k): s[k] = _num(d[k], NUM[k][0], NUM[k][1], base.get(k, NUM[k][0]))
	for k: String in ["road", "drive", "clean", "here", "inside"]: if d.get(k) is bool: s[k] = d[k]
	for k: String in ["say", "done"]: if d.has(k): s[k] = _lines(d[k], giver)
	if d.get("near") is Array and d.near.size() == 2: var a := _num(d.near[0], 0, 5000, 100); s.near = [a, maxf(a, _num(d.near[1], 0, 5000, 300))]
	if d.get("fixed") is Dictionary: s.fixed = { "x": _num(d.fixed.get("x"), -2e4, 2e4, 0), "y": _num(d.fixed.get("y"), -2e4, 2e4, 0), "h": _num(d.fixed.get("h"), -500, 5000, 0) }
	if d.get("place") is String and (Places.KINDS.has(d.place) or d.place == "shop"): s.place = d.place
	if d.get("faction") is String and Story.data.factions.has(d.faction): s.faction = d.faction
	for q: Array in [["guns", GUNS], ["car", CARS]]:
		if d.get(q[0]) is Array: var l: Array = d[q[0]].filter(func(g: Variant) -> bool: return g is String and g in q[1]).slice(0, 8); if l: s[q[0]] = l
	if type == "do": s.what = d.what if d.get("what") is String and Story.DO.has(d.what) else "enter"
	if d.get("color") is String and Story.COLORS.has(d.color): s.color = d.color
	if type == "hit":
		s.way = d.way if d.get("way") is String and d.way in ["any", "quiet", "melee"] else "any"
		if _word(d.get("who"), 40): s.who = _word(d.who, 40)
		if d.get("look") is String and Marks.LOOKS.has(d.look): s.look = d.look
	if type == "smash": s.what = d.what if d.get("what") is String and Marks.WARES.has(d.what) else "crates"
	if type in ["take_out", "survive", "smash"]: s.n = minf(s.get("n", 4), 12.0)
	if s.get("guards", 0) > 0 and not s.has("faction"): s.faction = "cartographers"
	if type == "choice":
		s.options = []
		if d.get("options") is Array: for q: Variant in d.options:
			if q is Dictionary and s.options.size() < 4:
				var o := { "text": _word(q.get("text"), 80), "steps": _steps(q.get("steps"), giver, deep + 1), "say": _lines(q.get("say"), giver), "bonus": int(_num(q.get("bonus"), 0, RICH, 0)) }
				if q.has("outro"): o.outro = _lines(q.outro, giver)
				if o.steps: s.options.append(o)
		if s.options.is_empty(): return {}
	for k: String in base: if not s.has(k) and k not in ["car", "near", "options"]: s[k] = base[k]
	return s
