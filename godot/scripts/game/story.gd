class_name Story
## Plays story/story.json: characters call at the booth, their missions run as jobs with steps of
## the types go, steal, deliver, wreck, chase, take_out, survive, hold, lose_heat, do, choice, hit (someone who has
## to go), smash (goods), hand_in (behind a door; the last three: Marks), meet (someone in person), ride (they
## come along; both: Cast) and tail (follow a car unseen). "chain": the mission that follows at once. Places are
## picked in whatever city is loaded. What a mission needs: `needs` and `unless` (missions, flags),
## `min` and `max` (standing with factions, -10 to 10; odd jobs raise it). Progress is kept with the world.
## A line is [who, text] or [who, text, when]: see holds().

const FILE := "res://story/story.json"
const COLORS := { "pickup": Jobs.PICKUP, "drop": Jobs.DROP, "check": Jobs.CHECK, "car": Jobs.CAR, "foe": 0xff5ad0 }

const ODD := { "parcel": "couriers", "car": "garage", "run": "ring" }   # whom an odd job pleases

## What a step of the type "do" waits for: the events (Feats.note) that count. The empty ones are looked at directly.
const DO := { "enter": [], "leave": [], "speed": [], "marker": [], "arrive": [], "work": ["taxi", "service"], "rob": ["robber"], "below": ["below"], "metro": ["metro"], "gold": ["gold"], "fence": ["fence"], "boat": [], "fly": [], "height": [], "photo": ["photo"], "stunt": ["stunt"], "package": ["package"], "sight": ["sight"] }
## Keys in texts, as they are called on the touch screen. Elsewhere there are pictures (Signs).
const KEYS := { "{use}": "Enter", "{fire}": "Fire", "{map}": "Map", "{work}": "Work", "{arms}": "Arms", "{walk}": "the left half of the screen", "{run}": "the stick pushed all the way", "{jump}": "Jump", "{scan}": "Scan" }
const PADS := { "{use}": JOY_BUTTON_Y, "{map}": JOY_BUTTON_DPAD_LEFT, "{work}": JOY_BUTTON_RIGHT_SHOULDER, "{arms}": JOY_BUTTON_LEFT_SHOULDER, "{jump}": JOY_BUTTON_A, "{fire}": Signs.RT, "{walk}": Signs.LEFT, "{run}": Signs.PUSH, "{scan}": JOY_BUTTON_RIGHT_STICK }
const ACTIONS := { "{use}": ["use"], "{map}": ["map"], "{work}": ["duty"], "{arms}": ["weapon_next"], "{walk}": ["up", "left", "down", "right"], "{run}": ["run"], "{jump}": ["brake"], "{scan}": ["scan"] }

static var data := {}
var done := {}                     # missions and flags
var noes := {}                     # when the eraser was left at its question: once per mission told
var tidied := 0                    # streets erased
var rep := {}
var asking := {}                   # { text, options: [String], pick: Callable, phone, at, leave: which answer changes nothing }
var _foes: Array[Classic.Unit] = []
var _drop := Vector3.ZERO          # where something was left to pick up
var _tail := 0.0
var _held := {}                    # the job that waits while the player works a shift for it
var _next_lesson := 0.0            # s until the next one is offered
var _chain := ""                   # the mission that follows on the last one
var _points: Array[Dictionary] = []        # where the mission began, and the last place it can go on from: { job, at, yaw, drop, ammo }
var _again := {}                   # what went wrong, and what to offer: { why, points, t }

func _init() -> void:
	if data.is_empty(): data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for f: String in data.factions: rep[f] = 0
## Progress is part of the world (SaveGame).
func _save() -> void: Game.save.due = true
func forget() -> void:
	done.clear(); noes.clear(); tidied = 0; _odd = 60.0
	for f: String in rep: rep[f] = 0
	_save()
const ENDS: Array[String] = ["moving_day", "first_day"]
static func _in_mode(m: Dictionary) -> bool:
	match Game.mode:
		"learn": return m.has("lesson")
		"free": return false
		"story": return not m.has("lesson") or not Game.feats.done.has("school")
	return true
var count := 0                     # whatever ended with "Mission complete": story, lessons, contracts, one's own
## For worlds from before there was a counter: what can still be told.
func recount() -> void: count = data.missions.filter(func(m: Dictionary) -> bool: return done.has(m.id)).size() + Game.endless.level
## All that was paid but no mission.
func odd_jobs() -> int: return maxi(0, Game.jobs.done - count)
## Missions of the main story told so far.
func told() -> int: return data.missions.filter(func(m: Dictionary) -> bool: return done.has(m.id) and not m.has("lesson")).size()
## How little Mika is still a zero: what was hesitated over and refused, what was delivered on paper, less the erased
## streets. Nobody is told while playing. All but the eraser follows from the missions, so older worlds have it too.
func friction() -> int:
	var n := mini(4, noes.size()) - tidied / 3
	for f: String in ["clean", "brandt_out", "read_212", "fixed_points", "receipt", "posters", "the_line"]: n += int(done.has(f))
	if done.has("receipt") and not done.has("overtime"): n += 1
	return maxi(0, n + 3 * int(done.has("night_mail")) + 2 * int(done.has("furniture")))
## A condition: "n>5", "n<6" (friction), "flag", "!flag", several with commas.
func holds(when: String) -> bool:
	for q in when.split(",", false):
		var ok: bool
		if q.begins_with("n>"): ok = friction() > int(q.substr(2))
		elif q.begins_with("n<"): ok = friction() < int(q.substr(2))
		else: ok = done.has(q.trim_prefix("!")) != q.begins_with("!")
		if not ok: return false
	return true
## The lines that are said in this run.
func live(lines: Array) -> Array: return lines.filter(func(l: Array) -> bool: return l.size() < 3 or holds(l[2]))
## The eraser was left at its question.
func hesitate() -> void:
	if Game.mode not in ["learn", "free"] and not noes.has(told()): noes[told()] = true; _save()
## Without its zero the Atlas corrects what was right.
const ODDITIES: Array[String] = [
	"The number 4 tram has been re-routed through the number 4 tram. Passengers are asked to be patient with it.",
	"Fourteen parcels were delivered to the same letterbox today. The letterbox has been given a credit limit.",
	"The fire brigade reached a fire in nine minutes. There was no fire. It has been asked to wait.",
	"The town hall has been vacant for fourteen days, according to the town hall.",
	"Everybody on the left side of the street has been congratulated on their birthday. It is a one-way birthday.",
	"Two ambulances met at one patient. Both had right of way."]
func adrift() -> bool: return done.has("deleted") and not done.has("receipt")
var _odd := 60.0                   # s until the next is heard
var _nth := 0
func _oddity(dt: float) -> void:
	_odd -= dt
	if _odd > 0.0 or Game.classic.level() > 0 or Game.classic.frozen() or Game.session or asking or Game.main.hud.dialog.current() != "": return
	_odd = randf_range(200.0, 400.0)
	Bus.say("yasmin" if Game.player.mode == PlayerBody.CAR else "dispatch", ODDITIES[_nth % ODDITIES.size()]); _nth += 1
static func character(who: String) -> Array:
	if data.is_empty(): data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var c: Dictionary = data.characters.get(who, {})
	return [c.get("name", who), c.get("color", "666666")]

func available() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in data.missions:
		if _due(m) and lacks(m).is_empty(): out.append(m)
	return out
func _due(m: Dictionary) -> bool:
	return not done.has(m.id) and _here(m) and m.needs.all(func(n: String) -> bool: return done.has(n)) and not m.get("unless", []).any(func(n: String) -> bool: return done.has(n))
## Some missions belong to one map (tools/make-tutorial-map.mjs).
## The tutorial has nothing but lessons and the sandbox no story at all. Who finished the lessons is spared them in later stories.
func _here(m: Dictionary) -> bool: return _in_mode(m) and (not m.has("map") or Game.world and Game.world.package and Game.world.package.manifest.get("name", "") == m.map)
## Rosa's lessons come one after the other and stop when the story is well under way.
func lesson() -> Dictionary:
	for m in available(): if m.get("lesson", false): return m
	return {}
## The factions whose opinion of the player stands in the way of a mission.
func lacks(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for f: String in m.get("min", {}): if rep[f] < m.min[f]: out.append(f)
	for f: String in m.get("max", {}): if rep[f] > m.max[f]: out.append(f)
	return out
## The odd job that brings a waiting mission closer, those of the main story first: { kind, m, f }.
func favour() -> Dictionary:
	var best := {}
	for m: Dictionary in data.missions:
		if not _due(m): continue
		for f in lacks(m):
			var kind: Variant = ODD.find_key(f)
			if kind and m.get("min", {}).has(f) and (best.is_empty() or best.m.get("optional", false) and not m.get("optional", false)): best = { "kind": kind, "m": m, "f": f }
	return best
func earn(f: String, n: int) -> void: rep[f] = clampi(rep[f] + n, -10, 10)
## An odd job is over: its client thinks better or worse of the player.
func odd_job(kind: String, well: bool) -> void:
	var f: String = ODD[kind]
	var before := available()
	earn(f, 1 if well else -1)
	_save()
	var text := "%s %+d" % [tr(data.factions[f].name), 1 if well else -1]
	for m in available(): if m not in before and Game.classic.on: text += " · " + tr("new call: %s") % tr(m.title)
	Bus.note.emit(text)
func standing() -> String:
	return " · ".join(data.factions.keys().map(func(f: String) -> String: return "%s %+d" % [tr(data.factions[f].name), rep[f]]))

# ---------- the phone ----------
## Someone picks up: who wants something, or an odd job.
func pick_up() -> void:
	var list := available() if Game.classic.on else [] as Array[Dictionary]
	var wish := favour() if Game.classic.on else {}
	var more := Game.classic.on and (Game.jobs.done >= 1 or Game.mode == "free")
	if list.is_empty() and wish.is_empty() and not more and not Custom.any(): Game.jobs.answer(); return
	var own := Custom.offered() if Game.classic.on else [] as Array[Dictionary]
	# The lesson, then the main story, so that side missions cannot crowd it out.
	var main := list.filter(func(m: Dictionary) -> bool: return not m.get("optional", false))
	list = (list.filter(func(m: Dictionary) -> bool: return m.get("lesson", false)) + main + list.filter(func(m: Dictionary) -> bool: return m.get("optional", false) and not m.get("lesson", false))).slice(0, 2 if own else 3)
	var names: Array = []
	var acts: Array[Callable] = []
	for m in list: names.append("%s: %s" % [tr(character(m.giver)[0]), tr(m.title)] + (" · " + tr("first steps") if m.get("lesson", false) else "")); acts.append(start.bind(m))
	if wish: names.append(tr("Odd job for %s · standing %d of %d for \"%s\"") % [tr(data.factions[wish.f].name), rep[wish.f], int(wish.m.min[wish.f]), tr(wish.m.title)]); acts.append(func() -> void: Game.jobs.answer(wish.kind))
	if more: names.append(tr("Contracts and other work") + " · " + Game.money_text(300 + Game.endless.level * 45) + "+"); acts.append(_work)
	if own: names.append(tr("Your missions (%d)") % own.size() if own.size() > 1 else tr("Yours: %s") % own[0].title); acts.append(_own.bind(own))
	names.append("Odd jobs"); acts.append(func() -> void: Game.jobs.answer())
	ask("Who is calling?", names, func(i: int) -> void: acts[i].call(), true)
	asking.sub = standing()
## One offer of every trade.
func _work() -> void:
	var list: Array[Dictionary] = []
	for t: String in Endless.TRADES: list.append(Game.endless.make(Game.endless.pick(t)))
	ask("What kind of work?", list.map(func(m: Dictionary) -> String: return "%s: %s · %s" % [tr(Endless.TRADES[m.trade].name), tr(m.title), Game.money_text(m.reward)]), func(i: int) -> void: start(list[i]), true)
func _own(list: Array[Dictionary]) -> void:
	if list.size() == 1: start(list[0]); return
	list = list.slice(0, 6)
	ask("Which one?", list.map(func(m: Dictionary) -> String: return m.title), func(i: int) -> void: start(list[i]), true)
func ask(text: String, options: Array, pick: Callable, phone := false) -> void:
	asking = { "text": text, "options": options, "pick": pick, "phone": phone, "at": 0 }
func choose(i: int) -> void:
	if asking.is_empty() or i < 0 or i >= asking.options.size(): return
	var f: Callable = asking.pick
	asking = {}
	Game.sound.ui("click", -8.0)
	f.call(i)
## The answer that changes nothing (`leave`), or at the phone: hang up. Not every question has one.
func leave() -> void:
	if asking.get("leave", -1) >= 0: choose(asking.leave)
	elif asking.get("phone", false): asking = {}; Game.sound.ui("click", -8.0)
func move(by: int) -> void: asking.at = posmod(asking.at + by, asking.options.size())

# ---------- missions ----------
## now: without the phone.
func start(m: Dictionary, now := false) -> bool:
	var j := Game.jobs
	if j.state != "ringing" and not (now and j.state == "idle"): return false
	j.job = { "kind": "story", "mission": m, "title": m.title, "who": m.giver, "steps": m.steps.duplicate(true), "i": 0, "time": 0.0, "limit": INF, "reward": int(m.reward), "outro": m.get("outro", []), "sets": m.get("sets", []).duplicate(), "rep": m.rep.duplicate() }
	_drop = Vector3.ZERO
	_points.clear(); _again = {}; _point()
	var first: Dictionary = j.job.steps[0]
	if not _begin(first): j.job = {}; Bus.note.emit("The line went dead. Try again."); return false
	j.count += 1; j.state = "active"
	var title := func() -> void: Bus.banner.emit(m.title, tr(character(m.giver)[0]) if m.has("gen") else tr("First steps") if m.has("lesson") else tr("Act %d · %s") % [m.act, tr(data.acts[int(m.act) - 1])], "")
	var how := { "part": "in", "mission": m }
	if m.has("act") and not data.missions.any(func(q: Dictionary) -> bool: return q.get("act", 0) == m.act and done.has(q.id) and ComicPages.table().missions.has(q.id)): how.act = int(m.act)
	if not _pages(m.intro, first, how, title):
		# Not on pages: a card says which act begins.
		if how.has("act") and Comic.enabled() and Game.main: Game.main.hud.comic.card(tr(data.acts[how.act - 1]), tr("Act %d · %s") % [how.act, tr(m.title)], true)
		else: title.call()
		_say(m.intro, first, true)
	return true

# ---------- another try ----------
## Remembers the job as it is before a step begins. Not in the air, on a train or under the ground, and not where the
## rest still needs what was won before.
func _point() -> void:
	var p := Game.player
	var job := Game.jobs.job
	if job.i > 0:
		if p.aloft or p.rides or p.h < Below.EDGE or Game.boats.aboard() or Game.map.wet(p.x, p.y) == 1 or Game.classic.frozen(): return
		for i in range(job.i, job.steps.size()):
			var s: Dictionary = job.steps[i]
			if s.type == "deliver" or s.type == "do" and s.what == "fence": return
			if s.type in ["steal", "wreck"]: break
	var kept := job.duplicate()
	for k: String in ["steps", "sets", "rep"]: kept[k] = job[k].duplicate(true)
	kept.erase("car")
	var q := { "job": kept, "at": Vector3(p.x, p.y, p.h), "yaw": p.yaw, "drop": _drop, "ammo": Game.weapons.ammo.duplicate() }
	if _points.size() < 2: _points.append(q)
	else: _points[1] = q
## A mission failed. Once the player stands again, one press is enough to go on.
func lost(why: String) -> void:
	if _points and why != "Cut." and Game.classic.on: _again = { "why": why, "points": _points.duplicate(), "t": 1.5 }
	_points.clear()
func _offer_again(dt: float) -> void:
	if Game.jobs.state == "active": _again = {}; return
	if Game.classic.frozen() or Game.tumble.active or Game.boarding.active or Game.shutter.busy() or Cinema.on or asking: return
	_again.t -= dt
	if _again.t > 0.0: return
	var list: Array = _again.points
	var first: Dictionary = list[0]
	var names: Array = ["From the last checkpoint", "From the beginning", "Leave it"] if list.size() > 1 else ["Try again", "Leave it"]
	ask(tr("Again? %s") % tr(first.job.title), names, func(i: int) -> void:
		if i < list.size(): Game.shutter.through(retry.bind(list.slice(0, list.size() - i))))
	asking.sub = _again.why; asking.leave = names.size() - 1
	_offered = Game.now; _offer_of = asking; _again = {}
## list: the points up to the one to go on from.
func retry(list: Array) -> void:
	var q: Dictionary = list[-1]
	var j := Game.jobs
	var p := Game.player
	var k := Game.classic
	if j.state == "active" or not k.on: return
	k.fresh()
	if Vector2(p.x - q.at.x, p.y - q.at.y).length() > 30.0 or absf(p.h - q.at.z) > 5.0 or p.rides or p.aloft:
		k.set_down()
		var at := Jobs.clear_spot(q.at)
		p.stand(at.x, at.y, at.z, q.yaw)
		Game.main.spawn_car_near(); Game.main.snap_camera()
	for id: String in q.ammo: if q.ammo[id] < 0 or q.ammo[id] > Game.weapons.ammo.get(id, 0) and Game.weapons.ammo.get(id, 0) >= 0: Game.weapons.ammo[id] = q.ammo[id]
	j.job = q.job.duplicate()
	for key: String in ["steps", "sets", "rep"]: j.job[key] = q.job[key].duplicate(true)
	_drop = q.drop; _points.assign(list)
	var s: Dictionary = j.job.steps[j.job.i]
	if not _begin(s): j.job = {}; _points.clear(); Bus.note.emit("The line went dead. Try again."); return
	j.state = "active"
	Bus.banner.emit(j.job.title, tr("Checkpoint") if j.job.i > 0 else "", "")
	_say(s.get("say", []), s, true)

func _fill(t: String, s: Dictionary) -> String:
	var out := tr(t)
	if "{at}" in out:
		var at: String = Game.jobs.on(s.x, s.y)
		var big := at.left(1).to_upper() + at.substr(1)
		if out.begins_with("{at}"): out = big + out.substr(4)
		out = out.replace(". {at}", ". " + big).replace("{at}", at)
	if "{" in out: for k: String in KEYS: out = out.replace(k, _key(k))
	for k: String in ["who", "look"]: if s.has(k): out = out.replace("{%s}" % k, tr(s[k]))
	if s.get("target"): out = Lang.vehicle(out, s.target.color, s.target.type)
	return out
## What a key is called here, and after the player changed it.
static func _key(k: String) -> String:
	if Game.touch: return Lang.t(KEYS[k])
	if Game.main and Game.main.pad.active: return Signs.pad(PADS[k])
	if k == "{fire}": return Signs.mouse(MOUSE_BUTTON_LEFT)
	if k == "{arms}" and not Keys.own("weapon_next"): return Signs.mouse(MOUSE_BUTTON_MIDDLE)
	return " ".join(ACTIONS[k].map(Signs.key))
func _lines(lines: Array, s: Dictionary) -> Array: return live(lines).map(func(l: Array) -> Dictionary: return { "who": l[0], "text": _fill(l[1], s) })
## Of the lines said in this run: as they are written, and the how manieth they are.
static func raw(lines: Array, s: Story) -> Array: return s.live(lines).map(func(l: Array) -> String: return l[1])
static func nth(lines: Array, s: Story) -> Array: return range(lines.size()).filter(func(i: int) -> bool: return lines[i].size() < 3 or s.holds(lines[i][2]))
## Tells it on comic pages (ComicPages.open). False: not now, the dialog box has to do.
func _pages(lines: Array, s: Dictionary, how: Dictionary, then := Callable()) -> bool:
	how.nth = nth(lines, self)
	lines = live(lines)
	if lines.is_empty() or not ComicPages.fits(how.mission): return false
	how.raw = raw(lines, self)
	Game.main.show_pages(_lines(lines, s), how, then)
	return true
var _after := {}                   # how it ended, told a moment later: { raw, lines, how, t }
func _tell_end(dt: float) -> void:
	_after.t -= dt
	if _after.t > 0.0 and Game.jobs.state != "active": return
	var q := _after
	_after = {}
	if Game.jobs.state != "active" and not Game.tumble.active and not Game.boarding.active and ComicPages.fits(q.how.mission): Game.main.show_pages(q.lines, q.how, Callable())
	else: Bus.said.emit(q.lines, false)
func _say(lines: Array, s: Dictionary, replace := false) -> void:
	var now := _lines(lines, s)
	if now: Bus.said.emit(now, replace)

## Works out where a step takes place. False: this city has no such place.
func _begin(s: Dictionary) -> bool:
	var p := Game.player
	var j := Game.jobs
	s.x = p.x; s.y = p.y; s.h = p.h; s.t = 0.0
	var near: Array = s.get("near", [120, 280])
	# "spot": a point of the one map a mission is made for.
	if s.has("spot"): var h := Game.map.height(s.spot[0], s.spot[1], 1e4); s.fixed = { "x": float(s.spot[0]), "y": float(s.spot[1]), "h": 0.0 if is_nan(h) else h }
	match s.type:
		"meet" when s.get("here", false) and Game.cast.here(s.with): pass
		"go", "deliver", "meet", "ride":
			var road: bool = s.type in ["deliver", "ride"] or s.get("road", false)
			if s.type == "deliver" and not j.job.has("car"): return false
			if s.has("fixed"): s.x = s.fixed.x; s.y = s.fixed.y; s.h = s.fixed.h
			elif s.has("place"):
				if not _at_place(s, road): return false
			# Whoever was followed or stopped is met where it ended.
			elif _drop != Vector3.ZERO and (near[0] == 0 or s.type == "meet" and near[0] < 12 and j.job.i > 0 and j.job.steps[j.job.i - 1].type in ["chase", "tail", "take_out"]): s.x = _drop.x; s.y = _drop.y; s.h = _drop.z
			else:
				var q := j._pick(j._lanes if road else j._walks, p.x, p.y, near[0], near[1])
				if q.is_empty(): return false
				s.x = q.x; s.y = q.y; s.h = q.h
			if s.has("pace"): s.time = roundi(Vector2(s.x - p.x, s.y - p.y).length() / s.pace + s.get("extra", 60))
			if s.type == "deliver": s.target = j.job.car
			if s.type == "meet": Game.cast.wait_at(s)
			if s.type == "ride": s.to_x = s.x; s.to_y = s.y; Game.cast.ride(s)
		"steal", "wreck":
			var c := _find_car(s.get("car", ["car", "van"]))
			if c == null: return false
			c.job = true
			if j.job.has("car"): j.job.car.job = false
			j.job.car = c; s.target = c; s.x = c.x; s.y = c.y; s.h = c.h
			if s.has("guards"): _gang(s, int(s.guards), c.x, c.y, c.h, 9.0)
		"take_out":
			if s.has("fixed"): s.x = s.fixed.x; s.y = s.fixed.y; s.h = s.fixed.h
			elif s.has("place"):
				if not _at_place(s): return false
			elif not s.get("here", false):
				var q := j._pick(j._walks, p.x, p.y, near[0], near[1])
				if q.is_empty(): return false
				s.x = q.x; s.y = q.y; s.h = q.h
			_gang(s, int(s.n), s.x, s.y, s.h, 14.0)
		"do":
			s.count = 0
			if s.has("place") and not _at_place(s): return false
		"fetch", "hand_in":
			if not _behind(s, near): return false
		"scan":
			if not _outside(s, near): return false
		"hit", "smash", "hack":
			if s.type == "hack": s.what = "cabinet"; s.kit = ["view"] + s.get("kit", [])
			if s.type == "hit": Marks.name_one(s, Game.rng)
			if not (_behind(s, near) if s.get("inside", false) else _outside(s, near)): return false
		"hold":
			if s.has("fixed"): s.x = s.fixed.x; s.y = s.fixed.y; s.h = s.fixed.h
			elif s.has("place"):
				if not _at_place(s): return false
			else:
				var q := j._pick(j._walks, p.x, p.y, near[0], near[1])
				if q.is_empty(): return false
				s.x = q.x; s.y = q.y; s.h = q.h
			s.in = 0.0; s.off = 0.0; s.got = 0.0
		"survive": s.time = 0.0; s.left = int(s.n)
		"chase", "tail":
			var q := j._pick(j._lanes, p.x, p.y, near[0], near[1])
			if q.is_empty(): return false
			var u := Classic.Unit.new()
			u.car = Game.new_car("car", q.x, q.y, q.h, q.yaw, ("0x" + str(s.get("color_car", "303030"))).hex_to_int(), -6000 - j.count)
			u.car.hp = s.get("hp", 120); u.car.used = true
			u.driver = PlayerBody.new(Game.map, q.x, q.y, q.yaw)
			u.driver.enter(u.car); u.driver.crash = Game.crash
			u.side_of = "target"; u.to = _flee(u.car)
			Game.classic.others.append(u)
			s.target = u.car; s.x = q.x; s.y = q.y; s.h = q.h; s.unit = u
			if s.type == "tail": u.pace = s.get("pace_mps", 9.5); s.on = 0.0; s.close = 0.0; s.had = u.car.hp
			_tail = 0.0
	if s.has("heat"): Game.classic.heat = maxf(Game.classic.heat, s.heat); Game.classic.seen = 0.0
	if s.type == "lose_heat": Game.classic.heat = maxf(Game.classic.heat, s.min); Game.classic.seen = 0.0
	s.time = s.get("time", 0.0)
	j.job.time = 0.0
	j.job.limit = Game.secs(s.time) if s.time > 0.0 else INF
	return true
## A door that leads into rooms, as far away as asked for if there is one.
func _behind(s: Dictionary, near: Array) -> bool:
	var p := Game.player
	var q := {}
	var least := INF
	for o in Places.shuffled(Game.places.list, Game.rng.randi()):
		if Indoors.kind_of(o) == "" or o.id == "house:home" or o.id == Game.indoors.goal.get("id", "") or s.has("place") and o.kind != s.place: continue
		if s.type == "hand_in" and o.kind == "house": continue
		var d := Vector2(o.x - p.x, o.y - p.y).length()
		var off := maxf(0.0, maxf(near[0] - d, d - near[1]))
		if off < least: least = off; q = o
		if off == 0.0: break
	if q.is_empty():
		# A town without a clinic has something else behind a door.
		if s.has("place"): s.erase("place"); return _behind(s, near)
		return false
	s.x = q.x; s.y = q.y; s.h = q.h
	if s.has("pace"): s.time = roundi(Vector2(s.x - p.x, s.y - p.y).length() / s.pace + s.get("extra", 60))
	Game.indoors.goal = { "id": q.id, "kind": s.type, "step": s, "broken": [], "guards": int(s.get("guards", 0)), "faction": s.get("faction", "nightshift"), "guns": s.get("guns", ["pistol"]), "taken": false }
	return true
## Someone on a pavement, or goods stacked up there.
func _outside(s: Dictionary, near: Array) -> bool:
	var p := Game.player
	if s.has("fixed"): s.x = s.fixed.x; s.y = s.fixed.y; s.h = s.fixed.h
	elif s.has("place"):
		if not _at_place(s): return false
	else:
		var q := Game.jobs._pick(Game.jobs._walks, p.x, p.y, near[0], near[1])
		if q.is_empty(): return false
		s.x = q.x; s.y = q.y; s.h = q.h
	Game.marks.clear()
	var at := Jobs.clear_spot(Vector3(s.x, s.y, s.h))
	if s.type == "hit": Game.marks.put_man(s, at, Game.rng.randf() * TAU)
	elif s.type == "scan": Game.cast.crowd(s, at)
	else:
		for i in int(s.n):
			var spot := at
			for tries in 16:
				var q := Vector2(at.x, at.y) + Vector2.from_angle(Game.rng.randf() * TAU) * Game.rng.randf_range(1.2, 3.0 + s.n)
				if not Jobs.roomy(Game.map, q.x, q.y, at.z) or Game.marks.wares.any(func(w: Marks.Ware) -> bool: return Vector2(w.x, w.y).distance_to(q) < 1.5): continue
				spot = Vector3(q.x, q.y, Game.map.height(q.x, q.y, at.z, 1.0)); break
			Game.marks.put_ware(s.what, spot, Game.rng.randf() * TAU, i)
	if s.get("guards", 0) > 0: _gang(s, int(s.guards), at.x, at.y, at.z, 7.0)
	return true
## The nearest place of a kind; "shop" is any that can be robbed right now.
func _at_place(s: Dictionary, road := false) -> bool:
	var p := Game.player
	var q := {}
	if s.place == "shop":
		var d := INF
		for o in Game.places.list:
			if o.kind not in Places.TIMED or Game.holdup.closed(o): continue
			var e := Vector2(o.x - p.x, o.y - p.y).length() + (0.0 if Game.places.is_open(o) else 1e4)
			if e < d: d = e; q = o
	else: q = Game.places.nearest(s.place)
	if q and road and not Places.KINDS[q.kind].get("drive", false): q = Game.jobs.near_lane(q.x, q.y, 60.0)
	if q.is_empty(): return false
	s.x = q.x; s.y = q.y; s.h = q.h
	return true
## A taxi from the kerb. Where none is near, someone in the trade parks another.
func _taxi() -> CarBody:
	var p := Game.player
	var best: CarBody
	var spare: CarBody
	for c: CarBody in Game.parked.near(p.x, p.y, 320.0):
		if c.wreck or c.police or c.starter or c.type != "car" or c.is_two_wheeled(): continue
		var d := Vector2(c.x - p.x, c.y - p.y).length()
		if c.service == 1 and (best == null or d < Vector2(best.x - p.x, best.y - p.y).length()): best = c
		if c.service == 0 and c.curb and d > 40.0 and (spare == null or d < Vector2(spare.x - p.x, spare.y - p.y).length()): spare = c
	if best == null and spare: best = spare; best.service = 1; best.color = Region.taxi()
	return best
func _find_car(types: Array) -> CarBody:
	var p := Game.player
	if "taxi" in types: return _taxi()
	for list: Array in [types, ["car", "van", "truck", "bus"]]:
		for r: float in [260.0, 500.0, 1500.0]:
			var ok: Array[CarBody] = []
			for c: CarBody in Game.parked.near(p.x, p.y, r):
				if c.curb and not c.wreck and c.type in list and Vector2(c.x - p.x, c.y - p.y).length() > 45.0: ok.append(c)
			if ok: return ok[Game.rng.randi() % ok.size()]
	return null
func _gang(s: Dictionary, n: int, x: float, y: float, h: float, r: float) -> void:
	var guns: Array = s.get("guns", ["pistol"])
	var color: int = ("0x" + str(data.factions[s.faction].color)).hex_to_int()
	var spots: Array[Dictionary] = []
	for q in Game.jobs._walks:
		var d := Vector2(q.x - x, q.y - y).length()
		if d < r * 2.0 and Vector2(q.x - Game.player.x, q.y - Game.player.y).length() > 6.0: spots.append(q)
	for i in n:
		var q := spots[Game.rng.randi() % spots.size()] if spots else { "x": x, "y": y, "h": h }
		var at := Vector2(q.x, q.y) + Vector2.from_angle(Game.rng.randf() * TAU) * 0.8
		if Game.map.blocked(at.x, at.y, q.h): at = Vector2(q.x, q.y)
		_foes.append(Game.classic.add_gang(s.faction, at.x, at.y, q.h, color, guns[i % guns.size()]))
## The next place a fleeing driver heads for: far from the player.
func _flee(c: CarBody) -> Vector2:
	var p := Game.player
	var best := Vector2(c.x, c.y)
	var score := -INF
	var l := Game.jobs._lanes
	for i in 14:
		var q := l[Game.rng.randi() % l.size()]
		var d := Vector2(q.x - c.x, q.y - c.y).length()
		if d < 60.0 or d > 420.0 or not Game.map.nav_free(q.x, q.y): continue
		var s := Vector2(q.x - p.x, q.y - p.y).length() - d * 0.3
		if s > score: score = s; best = Vector2(q.x, q.y)
	return best

func target() -> Dictionary:
	var s: Dictionary = Game.jobs.job.steps[Game.jobs.job.i]
	var label: String = _fill(s.get("label", s.get("text", "")), s)
	var out := { "x": s.x, "y": s.y, "h": s.h, "color": COLORS.get(s.get("color", ""), Jobs.PICKUP), "label": label, "booth": false }
	match s.type:
		"meet": if not p_foot(): out.label += " · " + tr("on foot")
		"ride":
			if not s.get("aboard", false):
				out.label = tr("Pick up %s") % tr(character(s.with)[0])
				if Game.cast.here(s.with): var o: PedBody = Game.cast.units[s.with].officer; out.x = o.x; out.y = o.y; out.h = o.h; out.slim = true
		"steal", "wreck", "chase", "tail": out.x = s.target.x; out.y = s.target.y; out.h = s.target.h; out.color = COLORS.car if s.type == "steal" else COLORS.foe
		"deliver": out.color = COLORS.drop
		"hit" when not s.get("inside", false):
			out.color = COLORS.foe
			# From afar only the corner is known.
			var man := Game.marks.man
			if man and Vector2(man.officer.x - Game.player.x, man.officer.y - Game.player.y).length() < 40.0 or Game.marks._runs: if man: out.slim = true; out.x = man.officer.x; out.y = man.officer.y; out.h = man.officer.h
		"smash", "hack" when not s.get("inside", false):
			out.color = COLORS.foe
			out.label += " · " + tr("%d left") % Game.marks.wares.size()
			var best := INF
			for w in Game.marks.wares:
				var d := Vector2(w.x - Game.player.x, w.y - Game.player.y).length()
				if d < best: best = d; out.x = w.x; out.y = w.y; out.h = w.h; out.slim = d < 15.0
		"fetch", "hit", "smash", "hand_in":
			if s.type != "fetch": out.color = COLORS.drop if s.type == "hand_in" else COLORS.foe
			if Game.indoors.goal.get("taken", false): out.label = tr("Get out")
			elif Game.indoors.on() and Game.indoors.wants(Game.indoors.door):
				out.slim = true
				out.x = Game.indoors._loot_at.x; out.y = Game.indoors._loot_at.y; out.h = House.DEPTH
				if s.type == "hit" and Game.marks.man: out.x = Game.marks.man.officer.x; out.y = Game.marks.man.officer.y
				if s.type == "smash" and Game.marks.wares: out.x = Game.marks.wares[0].x; out.y = Game.marks.wares[0].y; out.label += " · " + tr("%d left") % Game.marks.wares.size()
		"take_out", "survive":
			out.color = COLORS.foe
			var n := _alive()
			if n: out.label += " · " + tr("%d left") % n
			var best := INF
			for u in _foes:
				var d := Vector2(u.officer.x - Game.player.x, u.officer.y - Game.player.y).length() if u.officer else INF
				if d < best: best = d; out.x = u.officer.x; out.y = u.officer.y; out.h = u.officer.h
			if s.type == "survive": out.label = "%s · %d s" % [label, maxi(0, ceili(s.secs - s.t))]; if best == INF: out.x = Game.player.x; out.y = Game.player.y; out.h = Game.player.h
		"hold": out.label = "%s · %d %% · %s" % [label, roundi(minf(1.0, s.in / s.secs) * 100.0), Game.money_text(roundi(s.got / 10.0) * 10)]
		"do":
			if s.has("place") and Game.classic.level() == 0: out.color = COLORS.check
			else: out.x = Game.player.x; out.y = Game.player.y; out.h = Game.player.h; out.hidden = true
			if s.what == "height": out.label += " · %d m" % maxi(0, roundi(Game.player.h - s.h))
			elif s.what == "speed": out.label += " · %d km/h" % roundi(Game.player.speed() * 3.6)
			elif s.get("n", 1) > 1: out.label += " · %d/%d" % [s.count, s.n]
		"lose_heat", "choice": out.x = Game.player.x; out.y = Game.player.y; out.h = Game.player.h; out.hidden = true
	if s.type == "tail": out.label += " · %d %%" % roundi(100.0 * minf(1.0, s.on / s.get("secs", 45)))
	# Without the Atlas there is no arrow: only what somebody on a street corner would say.
	if s.get("blind", false) and Vector2(out.x - Game.player.x, out.y - Game.player.y).length() > 28.0: out.hidden = true; out.label += " · " + _way_there(out)
	if s.type in ["go", "meet", "ride", "deliver", "steal", "fetch", "hack", "scan", "hit", "smash", "hand_in"] or s.type == "do" and not out.has("hidden"): out.label += " · " + Game.jobs.place_name(out.x, out.y)
	return out
## Which way, and how far, as people say it.
func _way_there(o: Dictionary) -> String:
	var d := Vector2(o.x - Game.player.x, o.y - Game.player.y)
	var words: Array[String] = [tr("to the east"), tr("to the north-east"), tr("to the north"), tr("to the north-west"), tr("to the west"), tr("to the south-west"), tr("to the south"), tr("to the south-east")]
	return tr("about %d m %s") % [snappedi(roundi(d.length()), 50) if d.length() > 75.0 else 50, words[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]
func p_foot() -> bool: return Game.player.mode == PlayerBody.FOOT
func _alive() -> int:
	_foes = _foes.filter(func(u: Classic.Unit) -> bool: return u in Game.classic.others)
	return _foes.size()

func update(dt: float) -> void:
	if _offer_of and is_same(asking, _offer_of) and Game.now - _offered > 25.0: asking = {}
	if asking and asking.phone and (not Game.jobs.near_booth(3.5) or Game.jobs.state != "ringing"): asking = {}
	var j := Game.jobs
	if _after: _tell_end(dt)
	if _held: _hold_on()
	if _again: _offer_again(dt)
	if _next_lesson > 0.0 and j.state != "active":
		_next_lesson -= dt
		if _next_lesson <= 0.0: _offer()
	if j.state != "active" or j.job.kind != "story":
		if adrift(): _oddity(dt)
		return
	var p := Game.player
	var k := Game.classic
	var s: Dictionary = j.job.steps[j.job.i]
	if not k.on: j.fail("The city went quiet. So did your client."); return
	s.t += dt; if not Game.feats.on("clock"): j.job.time += dt
	if j.job.time > j.job.limit: j.fail("Out of time."); return
	var here := Vector2(p.x, p.y).distance_to(Vector2(s.x, s.y))
	var ok := false
	match s.type:
		"go": ok = here < s.get("r", 3.5) and (p.h > Below.EDGE or s.h < Below.EDGE) and not p.aloft and (p.mode == PlayerBody.CAR or not s.get("drive", false))
		"meet":
			var m := Game.cast.met(s)
			if m == "dead": j.fail("That was your contact."); return
			ok = m == "there"
		"ride":
			if not Game.cast.boards(s, dt):
				if not Game.cast.here(s.with): j.fail("That was your passenger."); return
			else:
				Game.cast.chat(s, dt)
				ok = Vector2(p.x - s.to_x, p.y - s.to_y).length() < s.get("r", 6.0) and p.mode == PlayerBody.CAR and p.speed() < 2.5
				# What matters is told to its end, if need be with the engine off.
				if ok and s.get("whole", false) and not Game.cast.through(s): ok = false
				if ok: Game.cast.arrives(s)
		"tail":
			var c: CarBody = s.target
			if Vector2(c.x, c.y).distance_to(s.unit.to) < 14.0: s.unit.to = _flee(c)
			var d := Vector2(c.x - p.x, c.y - p.y).length()
			if c.wreck or c.hp < s.had - 1.0: j.fail("They noticed you."); return
			_tail = _tail + dt if d > 160.0 else 0.0
			if _tail > 10.0: j.fail("They got away."); return
			s.close = maxf(0.0, s.close + (dt if d < 13.0 and p.mode == PlayerBody.CAR else -dt))
			if s.close > 1.2 and not s.has("told"): s.told = true; Bus.note.emit("Too close. They are looking in the mirror.")
			if s.close > 4.5: j.fail("They noticed you."); return
			if d < 120.0 and s.close <= 1.2: s.on += dt
			ok = s.on >= s.get("secs", 45)
			# It parks there, and whoever drove it is gone when the player looks.
			if ok: k.others.erase(s.unit); c.rider = 0; c.v = 0.0; c.lights_off = true; Game.parked.add(c)
		"do": ok = _did(s)
		"steal":
			if s.target.wreck: j.fail("The car is scrap."); return
			ok = p.mode == PlayerBody.CAR and p.car == s.target
			if ok and s.get("clean", false): k.heat = 0.0
		"deliver":
			if s.target.wreck: j.fail("The car is scrap."); return
			ok = here < s.get("r", 6.0) and p.mode == PlayerBody.CAR and p.car == s.target and p.speed() < 2.5
			if ok: j.car_delivered.emit(s.target)
		"wreck": ok = s.target.wreck
		"take_out":
			ok = _alive() == 0
			if ok: Game.impact.last()
		"hack": ok = Game.marks.wares.is_empty()
		"scan":
			var r := Game.cast.found(s)
			if r == "dead": j.fail("That was your contact."); return
			ok = r == "found"
		"fetch": ok = Game.indoors.goal.get("taken", false) and not Game.indoors.on()
		"hand_in": ok = Game.indoors.goal.get("taken", false)
		"smash": ok = Game.indoors.goal.get("taken", false) and not Game.indoors.on() if s.get("inside", false) else Game.marks.wares.is_empty()
		"hit":
			var f: String
			if s.get("inside", false): f = Game.indoors.goal.get("fate", "") if Game.indoors.goal.get("taken", false) else ""
			else: f = Game.marks.fate()
			if f == "lost": j.fail("They got away."); return
			if f and not s.has("fate"):
				s.fate = f
				if s.get("bonus", 0) > 0 and s.get("way", "any") != "any":
					if f == "good": j.job.reward += int(s.bonus); Bus.note.emit(tr("As ordered: %s more.") % Game.money_text(int(s.bonus)))
					else: Bus.note.emit("Not as ordered. No bonus.")
			ok = f != "" and not Game.indoors.on()
		"survive":
			if s.left > 0 and _alive() < 3 and s.t > 1.5 + (int(s.n) - s.left) * 5.0:
				var q := j._pick(j._walks, p.x, p.y, 18.0, 42.0)
				if q:
					_gang(s, 1, q.x, q.y, q.h, 3.0)
					_foes[-1].awake = true
				s.left -= 1
			ok = s.t > s.secs or s.left == 0 and _alive() == 0
		"chase":
			var u: Classic.Unit = s.unit
			var c: CarBody = s.target
			if Vector2(c.x, c.y).distance_to(u.to) < 14.0: u.to = _flee(c)
			_tail = _tail + dt if Vector2(c.x - p.x, c.y - p.y).length() > 300.0 else 0.0
			if _tail > 15.0: j.fail("They got away."); return
			if c.wreck: ok = true
		"hold":
			var inside: bool = here < s.r and p.mode == PlayerBody.FOOT
			var before: float = s.in
			if inside: s.in += dt; s.got += s.pay * dt; s.off = 0.0
			else: s.off += dt
			if int(before) != int(s.in): Game.fx.sparks(s.x, s.y, s.h + 0.9, 8, 3.0); if int(s.in) % 3 == 0: Game.sound.play("hit_metal", s.x, s.y, s.h + 1.0, -9.0, 0.7)
			if s.in / s.secs >= s.alarm and not s.has("rang"): s.rang = true; k.crime("robbery", s.x, s.y); k.heat = maxf(k.heat, 2.4); k.seen = 0.0; Bus.note.emit("The alarm.")
			if s.has("rang") and inside: k.heat = maxf(k.heat, lerpf(2.4, s.peak, clampf(s.in / s.secs, 0.0, 1.0))); k.known = Vector2(p.x, p.y); k.seen = minf(k.seen, 2.0)
			if s.off > 6.0 and s.in < s.least: j.fail("You left without anything."); return
			ok = s.in >= s.secs or s.in >= s.least and s.off > 1.5
			if ok: j.job.reward += roundi(s.got / 10.0) * 10
		"lose_heat": ok = k.heat < 1.0
		"choice":
			if asking.is_empty():
				ask(s.text, s.options.map(func(o: Dictionary) -> String: return o.text), func(i: int) -> void: _chosen(s.options[i]))
				if s.has("sub"): asking.sub = " ".join(live(s.sub).map(func(l: Array) -> String: return tr(l[1]).replace("{n}", str(friction())))); asking.loud = true
			return
	if ok: _next(s)
func _did(s: Dictionary) -> bool:
	var p := Game.player
	match s.what:
		"enter": return p.mode == PlayerBody.CAR
		"leave": return p.mode == PlayerBody.FOOT
		"boat": return Game.boats.aboard()
		"fly": return p.aloft
		"fence": if s.count < 1 and not Game.goods.have.has("gold"): Game.jobs.fail("Nothing left to sell."); return false
		"height": return p.aloft and p.h - s.h >= s.get("n", 40)
		"speed": return p.mode == PlayerBody.CAR and p.speed() * 3.6 >= s.get("n", 50)
		"marker": return Game.route.marker != Vector2.INF
		"arrive":
			if Game.route.marker != Vector2.INF: s.way = true
			elif s.get("way", false) and Game.now - Game.route.there > 1.0: s.way = false; Bus.note.emit(tr("Set a marker first."))
			return Game.route.there > 0.0 and Game.now - Game.route.there < 0.5
	return s.count >= s.get("n", 1)
## Something happened that a step may wait for (Feats.note).
func heard(id: String) -> void:
	var job: Dictionary = _held if _held else Game.jobs.job
	if job.get("kind", "") != "story": return
	var s: Dictionary = job.steps[job.i]
	if s.type == "do" and id in DO[s.what]: s.count = s.get("count", 0) + 1
func wants(what: String) -> bool:
	var job := Game.jobs.job
	return job.get("kind", "") == "story" and job.steps[job.i].type == "do" and job.steps[job.i].what == what
## A shift may begin although a job runs, because the job asks for it. That one waits.
func lend() -> bool:
	if not wants("work"): return false
	_held = Game.jobs.job; Game.jobs.job = {}; Game.jobs.state = "idle"
	return true
func _hold_on() -> void:
	var j := Game.jobs
	var s: Dictionary = _held.steps[_held.i]
	if Game.duty.on():
		if s.count < s.get("n", 1): return
		Game.duty.clear(); j._end()
	elif j.state == "active": _held = {}; return
	if s.count < s.get("n", 1): Bus.note.emit(tr("Again, please. It has to be paid work."))
	j.job = _held; j.state = "active"; _held = {}
func _offer() -> void:
	var m := lesson()
	if _chain:
		m = {}
		for q in available(): if q.id == _chain: m = q
		_chain = ""
	if m.is_empty() or asking or Game.classic.level() > 0 or not Game.classic.on: return
	ask(tr("Next: %s") % tr(m.title) if m.has("lesson") else tr(character(m.giver)[0]) + ": " + tr(m.title), ["Go on", "Later. The phone knows where I am."], func(i: int) -> void:
		if i == 0: start(m, true))
	asking.leave = 1
	_offered = Game.now; _offer_of = asking
var _offered := 0.0
var _offer_of := {}
## A cheat: the current step counts as done.
func cut() -> bool:
	var j := Game.jobs
	if j.state != "active" or j.job.get("kind", "") != "story": return false
	var s: Dictionary = j.job.steps[j.job.i]
	if s.type == "choice": return false
	_next(s)
	return true
func _chosen(o: Dictionary) -> void:
	var job := Game.jobs.job
	job.sets.append_array(o.get("sets", []))
	for f: String in o.get("rep", {}): job.rep[f] = job.rep.get(f, 0) + o.rep[f]
	job.reward += int(o.get("bonus", 0))
	if o.has("outro"): job.outro = o.outro
	if o.steps.is_empty() and job.i + 1 >= job.steps.size(): _say(o.get("say", []), job.steps[job.i]); _next(job.steps[job.i]); return
	for i in o.steps.size(): job.steps.insert(job.i + 1 + i, o.steps[i].duplicate(true))
	# The answer comes with the first thing to do.
	job.steps[job.i + 1].answer = o.get("say", [])
	_next(job.steps[job.i])
func _next(s: Dictionary) -> void:
	var j := Game.jobs
	if s.type in ["take_out", "chase", "tail", "wreck", "hit", "smash", "hack"]: _drop = Vector3(s.x, s.y, s.h) if s.type not in ["chase", "tail"] else Vector3(s.target.x + 4.0, s.target.y, s.target.h)
	if _drop != Vector3.ZERO and Game.map.blocked(_drop.x, _drop.y, _drop.z): _drop = Vector3.ZERO
	_say(s.get("done", []), s)
	if j.job.i >= j.job.steps.size() - 1: _complete(); return
	j.job.i += 1
	var n: Dictionary = j.job.steps[j.job.i]
	_point()
	if not Game.cast.here(n.get("with", "")): Game.cast.dismiss()
	if not _begin(n): j.fail("The trail ends here."); return
	Game.sound.ui("title", -12.0)
	if n.has("answer"):
		if not _pages(n.answer, n, { "part": "say", "mission": j.job.mission }): _say(n.answer, n)
		n.erase("answer")
	_say(n.get("say", []), n)
func _complete() -> void:
	var j := Game.jobs
	var job := j.job
	var m: Dictionary = job.mission
	if not m.has("gen"): done[m.id] = true
	if m.id in ENDS and Game.feats.done and not Game.feats.told and Game.mode == "story": Bus.note.emit("The story is told. From now on your cheats work in story worlds too.")
	if m.id in ENDS: Game.feats.finished()
	for f: String in job.sets: done[f] = true
	var words: Array[String] = []
	for f: String in job.rep:
		var n := int(job.rep[f])
		if n: earn(f, n); words.append("%s %+d" % [tr(data.factions[f].name), n])
	for id: String in m.get("give", {}):
		if id == "vest": Game.classic.armour = 100.0
		elif id == "medkit": Game.classic.health = 100.0
		else: Game.weapons.give(id, int(m.give[id])); words.append(tr(Weapons.LIST[id].name))
	Game.money += job.reward; j.done += 1; count += 1
	if m.has("own"): Game.feats.note("author")
	else: Game.feats.note("job"); if not m.has("lesson"): Game.feats.note("mission")
	Game.tally.close(job, 0 if m.has("lesson") else job.reward)
	Bus.banner.emit("Mission complete", "+%s   %s" % [Game.money_text(job.reward), " · ".join(words)], "good")
	if job.outro and ComicPages.fits(m): _after = { "lines": _lines(job.outro, job.steps[job.i]), "how": { "part": "out", "mission": m, "raw": raw(job.outro, self), "nth": nth(job.outro, self), "end": m.id in ENDS }, "t": 2.0 }
	else: _say(job.outro, job.steps[job.i], true)
	if m.has("then"): (m.then as Callable).call()
	_save()
	Game.cast.dismiss(); clear(false); j._end()
	if m.has("chain"): _chain = m.chain; _next_lesson = 9.0
	if m.has("lesson"):
		if lesson(): _next_lesson = 5.0
		else:
			Game.feats.note("school")
			if Game.mode == "learn": Bus.note.emit("That was all of it. The story and the sandbox are under NEW GAME.")
## Called when a mission fails; what it brought into the city leaves again.
## people: those of the story too; after a good end they walk away by themselves.
func clear(people := true) -> void:
	if people: Game.cast.clear()
	for u in _foes: Game.classic.others.erase(u)
	_foes.clear(); asking = {}; _held = {}
	Game.marks.clear()
	var job := Game.jobs.job
	for s: Dictionary in job.get("steps", []): if s.get("unit"): Game.classic.others.erase(s.unit)
