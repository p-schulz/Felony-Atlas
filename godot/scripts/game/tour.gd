class_name Tour
extends RefCounted
## The city's own challenge: one fixed round past its sights, the same for everybody who plays this city,
## against the clock. Times are kept across all worlds of a city and can be copied, to be boasted with.

const FILE := "user://tours.json"
const STOPS := 6
## How: m/s for gold, silver, bronze over the shortest way; how close one has to come; m from the middle at most.
const WORDS := { "car": { "name": "By car" }, "bicycle": { "name": "By bicycle" }, "foot": { "name": "On foot" } }
static var WAYS: Dictionary = Balance.of("work/tour", WORDS)
const TASKS := { "Stuttgart": ["Once through the basin", "car"], "Karlsruhe": ["Along the fan", "bicycle"], "Tübingen": ["Cobblestones", "foot"], "Musterstadt": ["The sample", "car"] }
const MEDALS: Array[String] = ["Gold", "Silver", "Bronze"]
static var PAYS: Array = Balance.row("work/tour_medals")

var _pts: Array[Dictionary] = []   # { x, y, h, name }
var _len := 0.0
var _of := ""                      # which city the round is for
var _i := -1                       # -1: on the way to the start
var _t := 0.0
var _at := Vector2.INF
var _fair := true
var on := false
static var _best := {}

static func city() -> String: return str(Game.world.package.manifest.get("title", "")).get_slice(",", 0).strip_edges()
static func way() -> String:
	var c := city()
	return TASKS[c][1] if TASKS.has(c) else WAYS.keys()[absi(c.hash()) % WAYS.size()]
static func title() -> String: return Lang.t(TASKS[city()][0]) if TASKS.has(city()) else Lang.t("Grand tour of %s") % city()
## A round is only comparable on the same piece of the city.
static func key() -> String: return "%s/%d/%s" % [city(), roundi(Game.world.half), way()]
static func best() -> Dictionary:
	if _best.is_empty() and FileAccess.file_exists(FILE):
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if o is Dictionary: _best = o
	return _best.get(key(), {})
func time_for(medal: int) -> float: return _len / WAYS[way()].pace[medal]
func medal(t: float) -> int:
	for i in MEDALS.size(): if t <= time_for(i): return i
	return -1
## The round, worked out when somebody asks for it. False: this city has too little to show.
func plan() -> bool:
	if _of == key(): return _pts.size() >= 3
	_of = key(); _pts.clear(); _len = 0.0
	var all: Array[Dictionary] = []
	for q: Dictionary in Game.sights.list:
		# Nobody races to a memorial.
		if not ["denkmal", "memorial", "monument", "grab"].any(func(w: String) -> bool: return w in q.name.to_lower()): all.append({ "x": q.x, "y": q.y, "h": q.h, "name": q.name })
	if way() == "car": all = _by_road(all)
	all = all.filter(func(q: Dictionary) -> bool: return at(q).length() < float(WAYS[way()].far) and Game.map.nav_free(q.x, q.y))
	# Where there are too few sights, streets with a name do.
	if all.size() < STOPS * 2:
		var lanes := Game.jobs.lanes() if way() == "car" else Game.jobs._walks
		for named: bool in [true, false]:
			if not named and all.size() >= STOPS: break
			for i in range(0, lanes.size(), maxi(1, lanes.size() / 60)):
				var q := lanes[i]
				if q.h > 1.0 or at(q).length() > float(WAYS[way()].far) or not Game.map.nav_free(q.x, q.y): continue
				var lane := Game.map.near_lane(q.x, q.y, 40.0, true)
				var name: String = Game.map.lane(lane).name if lane >= 0 else ""
				if named == (name != ""): all.append({ "x": q.x, "y": q.y, "h": q.h, "name": name if name else Lang.t("Corner %d") % (all.size() + 1) })
	if all.size() < 3: return false
	var pos := func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x or a.x == b.x and a.y < b.y
	all.sort_custom(pos)
	# The one nearest the middle from which the others can be reached, then always the one furthest from
	# all others: right across the city.
	var picked: Array[Dictionary] = []
	var firsts := all.duplicate()
	firsts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at(a).length_squared() < at(b).length_squared())
	for first: Dictionary in firsts.slice(0, 5):
		var l: Array[Dictionary] = [first]
		var left := all.duplicate()
		while l.size() < STOPS:
			var best := {}
			var score := 40.0
			for q: Dictionary in left:
				if l.any(func(o: Dictionary) -> bool: return o.name == q.name): continue
				var d := INF
				for o in l: d = minf(d, at(o).distance_to(at(q)))
				if d > score: score = d; best = q
			if best.is_empty(): break
			left.erase(best)
			if not _path(first, best).is_empty(): l.append(best)
		if l.size() > picked.size(): picked = l
		if picked.size() == STOPS: break
	if picked.size() < 3: return false
	# And from each to the next one.
	_pts.append(picked.pop_front())
	while picked:
		var from := at(_pts[-1])
		picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at(a).distance_squared_to(from) < at(b).distance_squared_to(from))
		var q: Dictionary = picked.pop_front()
		var path := _path(_pts[-1], q)
		if path.is_empty(): continue
		path.append(at(q))
		for b in path: _len += from.distance_to(b); from = b
		_pts.append(q)
	return _pts.size() >= 3
static func at(q: Dictionary) -> Vector2: return Vector2(q.x, q.y)
## Along the streets, as the arrow on the map leads (Route).
static func _path(a: Dictionary, b: Dictionary) -> PackedVector2Array: return Game.map.street_route(a.x, a.y, b.x, b.y, way() != "car", a.h)
func _by_road(all: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in all:
		var near := 45.0
		var road := {}
		for l: Dictionary in Game.jobs.lanes():
			var d := at(l).distance_to(at(q))
			if d < near: near = d; road = l
		if road: out.append({ "x": road.x, "y": road.y, "h": road.h, "name": q.name })
	return out
func about() -> String: return Lang.t("%s, %d stops, %.1f km") % [Lang.t(WAYS[way()].name), _pts.size(), _len / 1000.0]
func boast() -> String: return "Felony Atlas · %s · %s · %s" % [city(), title(), Race.clock(float(best().get("t", 0.0)))]

func start() -> bool:
	var j := Game.jobs
	if on or Game.session or j.state == "active" or not plan(): return false
	on = true; _i = -1; _t = 0.0; _at = Vector2.INF; _fair = true
	j.job = { "kind": "tour", "owner": self, "title": title(), "who": "self", "steps": [], "i": 0, "time": 0.0, "limit": INF, "reward": 0 }
	j.state = "active"
	Bus.banner.emit(title(), Lang.t("The clock starts at %s.") % _pts[0].name, "")
	return true
func target() -> Dictionary:
	var q := _pts[maxi(0, _i)]
	return { "x": q.x, "y": q.y, "h": q.h, "color": Jobs.CHECK if _i < _pts.size() - 1 else Jobs.DROP, "booth": false,
		"label": (Lang.t("Start: %s") % q.name if _i < 0 else "%s · %d/%d · %s" % [q.name, _i + 1, _pts.size(), Race.clock(_t)]) }
## Whether the player is moving the way this round asks for.
func proper() -> bool:
	var p := Game.player
	if p.aloft or Game.ride.on(): return false
	if way() == "foot": return p.mode == PlayerBody.FOOT
	if p.mode != PlayerBody.CAR: return false
	return p.car.type == "bicycle" if way() == "bicycle" else p.car.type not in ["bicycle", "scooter", "tank", "heli", "speedboat", "rowboat"]
func update(dt: float) -> void:
	if not on: return
	if Game.jobs.job.get("owner") != self: lost(); return
	var p := Game.player
	var here := Vector2(p.x, p.y)
	if _i >= 0:
		_t += dt; Game.jobs.job.time = _t
		if _at != Vector2.INF and _at.distance_to(here) > 40.0: Game.jobs.fail("A taxi is not a way of winning this."); return
		if Game.feats.active: _fair = false
	_at = here
	var q := _pts[maxi(0, _i)]
	if here.distance_to(Vector2(q.x, q.y)) > WAYS[way()].near or absf(p.h - q.h) > 6.0: return
	if not proper():
		if Game.now - float(q.get("told", -9.0)) > 4.0: q.told = Game.now; Bus.note.emit(Lang.t("Counts only: %s") % Lang.t(WAYS[way()].name))
		return
	Game.sound.ui("click", -4.0)
	if _i < 0: _i = 1; Bus.banner.emit(Lang.t("Go!"), Lang.t("Next: %s") % _pts[1].name, "good"); return
	_i += 1
	if _i >= _pts.size(): _finish()
func _finish() -> void:
	on = false
	Game.jobs._end()
	if not _fair: Bus.banner.emit(Race.clock(_t), Lang.t("With a cheat on. Nobody writes that down."), "bad"); return
	var was := best()
	var m := medal(_t)
	var record := _t < float(was.get("t", INF))
	var had := int(was.get("m", -1))
	# Every medal pays once, in whichever world.
	var won := 0
	if m >= 0: for i in range(m, MEDALS.size() if had < 0 else had): won += PAYS[i]
	if record:
		_best[key()] = { "t": snappedf(_t, 0.1), "m": m }
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(_best))
	Game.money += won; Game.save.due = true
	Bus.banner.emit((Lang.t(MEDALS[m]) + " · " if m >= 0 else "") + Race.clock(_t), (Lang.t("best time") if record else Lang.t("Best time %s") % Race.clock(float(was.t))) + ("  +" + Game.money_text(won) if won else ""), "good" if m >= 0 else "")
func lost() -> void: on = false
