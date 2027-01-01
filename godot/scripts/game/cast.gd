class_name Cast
extends Node3D
## The people of the story in person: they wait where a mission wants them (step "meet"), talk with the
## player in a short film with cuts from one to the other, ride along (step "ride") and tell things on
## the way. Who they look like: story.json, "body" of a character: a number of their own (as passers-by have)
## and the colour of what they wear; "looks": face, hair and the rest, in the words below. Story starts and ends them.

const TALK := 11                   # PedBody.aim: talks with their hands
const FACES := ["mika", "rosa", "mira", "viktor", "kessler", "ama", "dex", "yasmin", "bo", "brandt", "harms", "pfeil", "edda", "krall", "thal", "emil"]      # from 16 on in people_faces.webp
const CUTS := ["crop", "parted", "long", "bob", "bun", "tail", "curls", "swept", "slick", "afro", "bangs", "rim"]
const EYES := ["brown", "dark", "blue", "green", "hazel", "grey"]
const TOPS := ["shirt", "collar", "open", "hood", "print", "jacket", "coat", "knit"]
const LEGS := ["jeans", "suit", "sweat", "cargo"]
const CAPS := ["", "beanie", "cap", "felt", "peaked", "helmet", "flat", "hard", "wrap"]
const HAS := ["beard", "long beard", "moustache", "glasses", "phones", "hood", "backpack"]
const NEAR := 2.6                  # m; how close one has to come
const SKULLS := ["narrow", "broad", "round", "long", "soft", "old"]      # tools/shape-heads.py; "skull": two of them, 0 .. 1 of each
const SEAT := 7.0                  # m; from here they get into the car
var units := {}                    # who -> Classic.Unit
var _leaving: Array[Classic.Unit] = []
var _told := 0                     # lines of the ride said so far
var _way := 1.0                    # m the ride takes
var _then := Callable()

## Everyone's looks as OsmAgentView.set_cast wants them (AgentView::Look).
## hair: what a barber made of the player (Places.hair).
static func looks(hair := {}, beanie := false) -> PackedInt32Array:
	var out := PackedInt32Array()
	var rgb := func(l: Dictionary, k: String, other := -1) -> int: return ("0x" + str(l[k])).hex_to_int() if l.has(k) else other
	# A library from before heads had shapes does not expect these.
	var skull := func(l: Dictionary) -> Array:
		if OsmAgentView.people_row() < 108: return []
		var two := l.keys()
		return [SKULLS.find(two[0]) if two else -1, roundi(100 * l[two[0]]) if two else 0, SKULLS.find(two[1]) if two.size() > 1 else 0, roundi(100 * l[two[1]]) if two.size() > 1 else 0]
	if not Story.data: Story.data = JSON.parse_string(FileAccess.get_file_as_string(Story.FILE))
	for c: Dictionary in Story.data.characters.values():
		if not (c.has("looks") and c.has("body")): continue
		var l: Dictionary = c.looks
		var has := 0
		for q: String in l.get("has", []): has |= 1 << HAS.find(q)
		var from := out.size()
		out.append_array([int(c.body[0]), 16 + FACES.find(l.face), CUTS.find(l.get("cut", "")), rgb.call(l, "hair"), rgb.call(l, "skin"), EYES.find(l.get("eyes", "")), TOPS.find(l.get("top", "")), LEGS.find(l.get("legs", "")), rgb.call(l, "trousers"),
			CAPS.find(l.get("cap", "")), rgb.call(l, "cap_color", 0x202020), has, rgb.call(l, "frame", 0x17181a), rgb.call(l, "under"), ["", "round", "roll"].find(l.get("neck", "")), int(l.get("fat", -1))])
		out.append_array(skull.call(l.get("skull", {})))
		# The same person after a bad day: a bandage round the head (Rivals).
		if c.has("hurt"):
			var again := out.slice(from)
			again[0] = int(c.hurt); again[9] = CAPS.find("wrap"); again[10] = 0xe9e4d8
			out.append_array(again)
	if hair:
		var beard := HAS.find(hair.get("beard", ""))
		out.append_array([-1, 16 + FACES.find("mika"), CUTS.find(hair.get("cut", "swept")), int(hair.get("color", 0x33211a)), -1, -1, -1, -1, -1, 1 if beanie else 0, 0x2a2f3a, 1 << beard if beard >= 0 else 0, 0x17181a, -1, 0, -1])
		out.append_array(skull.call({}))
	return out
func clear() -> void:
	for u: Classic.Unit in units.values() + _leaving: Game.classic.others.erase(u)
	units.clear(); _leaving.clear(); _then = Callable()
	if Cinema.on and Game.main.film.has_meta("scene"): Game.main.film.remove_meta("scene"); Game.main.film.stop()
## Number and shirt of somebody from the story, or of a stranger.
static func body_of(who: String, when := 0.0) -> Array:
	return Story.data.characters.get(who, {}).get("body", [30000 + absi(hash([who, when])) % 9000, ["6c6f76", "3c5a72", "7a5a3c", "4c6b4a", "8a4a44"][absi(who.hash()) % 5]])
func put(who: String, at: Vector3) -> Classic.Unit:
	var q := Jobs.clear_spot(at)
	var u := Game.witness.person(null, q, randf() * TAU)
	var b := body_of(who, Game.now)
	u.officer.id = int(b[0]); u.officer.shirt_hex = ("0x" + str(b[1])).hex_to_int(); u.officer.state = 1; u.hp = 40
	units[who] = u
	return u
func here(who: String) -> bool: return units.has(who) and units[who] in Game.classic.others
## They have said what there was to say and go their way.
func dismiss() -> void:
	for u: Classic.Unit in units.values(): u.officer.aim = 0; _leaving.append(u)
	units.clear()

# ---------- meeting ----------
## Where a mission wants somebody to wait. False: it did not work out.
func wait_at(s: Dictionary) -> bool:
	if s.get("here", false) and here(s.with): return true
	dismiss()
	var q := Jobs.clear_spot(Vector3(s.x, s.y, s.h))
	s.x = q.x; s.y = q.y; s.h = q.z
	var i := 0
	for who: String in [s.with] + s.get("also", []):
		put(who, q + Vector3(cos(i * 1.4), sin(i * 1.4), 0) * 1.3 * float(mini(i, 1)) * Game.size); i += 1
	return true
## "" on the way, "there": it is said, "dead".
func met(s: Dictionary) -> String:
	if s.get("met", 0) == 2: return "there"
	if not here(s.with): return "dead"
	if s.get("met", 0) == 1: return ""
	var p := Game.player
	var o: PedBody = units[s.with].officer
	s.x = o.x; s.y = o.y; s.h = o.h
	if p.mode != PlayerBody.FOOT or Vector2(o.x - p.x, o.y - p.y).length() > NEAR or absf(o.h - p.h) > 2.0 or Game.tumble.active or Game.boarding.active: return ""
	s.met = 1
	talk(s.get("scene", []), s, func() -> void: s.met = 2)
	return ""

# ---------- in a crowd ----------
## Somebody among strangers (step "scan"): only the survey view, or a good look, tells who it is.
func crowd(s: Dictionary, at: Vector3) -> void:
	dismiss()
	s.profiles = {}
	for i in int(s.get("n", 5)) + 1:
		var q := at + Vector3(cos(i * 2.1), sin(i * 2.1), 0) * randf_range(3.0, 9.0) * float(mini(i, 1))
		if not Game.map.nav_free(q.x, q.y): q = at + Vector3(cos(i * 2.1), sin(i * 2.1), 0) * 1.6
		var u := put(s.with if i == 0 else "stranger%d" % i, q)
		if i == 0: s.profiles[u.officer.id] = { "name": Lang.t(Story.character(s.with)[0]), "job": s.get("job", "Occupation unknown"), "detail": s.get("detail", ""), "score": s.get("score", 50), "known": true }
func found(s: Dictionary) -> String:
	if not here(s.with): return "dead"
	var o: PedBody = units[s.with].officer
	var d := Vector2(o.x - Game.player.x, o.y - Game.player.y).length()
	if not (Game.scanner.on and Game.scanner.read(o.id) or d < 2.2): return ""
	# The strangers were only strangers.
	for who: String in units.keys(): if who != s.with: _leaving.append(units[who]); units.erase(who)
	return "found"

# ---------- the film ----------
## On comic pages (ComicPages), or as a film if Settings "scenes" wants that: every line is a shot: the one who speaks, over the shoulder of the one who listens. With police about,
## with others in the city or without room for a camera it is said in the dialog box instead.
func talk(lines: Array, s: Dictionary, then: Callable) -> void:
	lines = Game.story.live(lines)
	_face()
	var shots: Array[Dictionary] = []
	var job: Dictionary = Game.jobs.job
	if job.has("mission"):
		var before: int = job.steps.slice(0, job.i).filter(func(q: Dictionary) -> bool: return q.type == "meet").size()
		if Game.story._pages(lines, s, { "part": "at", "mission": job.mission, "n": before, "cast": [s.with] + s.get("also", []) }, then): return
	if Settings.get_value("scenes") != "dialog" and not Game.main.pages.visible and Game.session == null and Game.classic.level() == 0 and not Cinema.on and not Benchmark.on: shots = _shots(lines, s)
	if shots.is_empty(): Game.story._say(lines, s, true); then.call(); return
	Game.inbox.hear(lines.map(func(l: Array) -> Dictionary: return { "who": l[0], "text": Game.story._fill(l[1], s) }))
	_then = then
	Game.main.hud.dialog.clear()
	Game.main.film.set_meta("scene", true)
	Game.main.film.play(shots)
## Called by the main scene when a film is over.
func done() -> void:
	Game.main.film.remove_meta("scene")
	for u: Classic.Unit in units.values(): u.officer.aim = 0
	Game.player.ped.aim = 0
	Game.main.snap_camera()
	if _then.is_valid(): var f := _then; _then = Callable(); f.call()
func _face() -> void:
	var p := Game.player
	var mid := Vector2.ZERO
	for u: Classic.Unit in units.values(): u.officer.yaw = (Vector2(p.x, p.y) - Vector2(u.officer.x, u.officer.y)).angle(); mid += Vector2(u.officer.x, u.officer.y)
	if units: p.vx = 0.0; p.vy = 0.0; p.yaw = (mid / units.size() - Vector2(p.x, p.y)).angle(); p.ped.yaw = p.yaw
func _spot(who: String) -> Vector3:
	if who != "self" and here(who): var o: PedBody = units[who].officer; return Vector3(o.x, o.y, o.h)
	return Vector3(Game.player.x, Game.player.y, Game.player.h)
func _shots(lines: Array, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if lines.is_empty(): return out
	var k := Game.size
	var first: String = s.with
	var me := _spot("self")
	var it := _spot(first)
	var gap := Vector2(it.x - me.x, it.y - me.y)
	if gap.length() < 0.3: return out
	var u := gap.normalized()
	var mid := (me + it) / 2.0
	# All cameras stay on one side of the two, the one with more room.
	var side := Vector2(-u.y, u.x)
	var room := func(v: Vector2) -> float: return Cinema.open_part(mid + Vector3(0, 0, 1.5 * k), mid + Vector3(v.x, v.y, 0) * 4.5 * k + Vector3(0, 0, 1.5 * k))
	if room.call(-side) > room.call(side): side = -side
	if room.call(side) < 0.45: return out
	var last := ""
	for i in lines.size():
		var who: String = lines[i][0]
		var text := Game.story._fill(lines[i][1], s)
		var speaker := _spot(who)
		var on_phone := who != "self" and not here(who)
		var other := it if who == "self" else me
		if on_phone: speaker = me; other = it
		var d := Vector2(speaker.x - other.x, speaker.y - other.y).normalized()
		# Wide to begin with, then over the shoulder, close when the same one goes on.
		var wide := i == 0 or on_phone
		var close := who == last and not wide
		var from: Vector3
		var to: Vector3
		if wide:
			from = mid + Vector3(side.x, side.y, 0) * (3.9 if i == 0 else 3.0) * k + Vector3(-u.x, -u.y, 0) * 1.1 * k + Vector3(0, 0, (0.5 if i == 0 else 1.75) * k); to = mid + Vector3(0, 0, (1.3 if i == 0 else 1.15) * k)          # the first one from below
		else:
			var back := 1.35 if close else 2.5
			from = speaker - Vector3(d.x, d.y, 0) * back * k + Vector3(side.x, side.y, 0) * (0.72 if close else 0.85) * k + Vector3(0, 0, (1.3 if close else 1.68) * k); to = speaker + Vector3(0, 0, (1.52 if close else 1.36) * k)
		var part := Cinema.open_part(to, from)
		if part < 1.0: from = to.lerp(from, clampf(part - 0.1, 0.3, 1.0))
		var drift := Vector3(side.x, side.y, 0) * 0.12 * k * (1.0 if i % 2 else -1.0)
		var lens := 44.0 if wide else 30.0 if close else 36.0
		var mouth := func() -> void:
			for q: String in units: units[q].officer.aim = TALK if q == who else 0
			Game.player.ped.aim = TALK if who == "self" else 0
		out.append({ "secs": maxf(2.4, 1.0 + text.length() / 17.0), "skip": true, "far": 150.0, "begin": mouth, "said": [who, text],
			"eye": func(q: float, _t: float) -> Array: return [from + drift * q, to, lens - q * 1.2] })
		if Game.world.night > 0.5: out[-1].lamp = 0.7
		if i == 0: out[-1].front = "window" if Game.world.inside else "rail"
		elif close and Game.world.inside: out[-1].slats = true
		last = who
	out[-1].fade = [0.0, 0.0]
	return out

# ---------- riding along ----------
func ride(s: Dictionary) -> void:
	_told = 0
	s.aboard = false
	if not here(s.with):
		dismiss()
		var p := Game.player
		put(s.with, Vector3(p.x, p.y, p.h) + Vector3(cos(p.yaw), sin(p.yaw), 0) * 1.5)
## True once they sit in the car.
func boards(s: Dictionary, dt: float) -> bool:
	if s.aboard: return true
	var p := Game.player
	if not here(s.with): return false
	var o: PedBody = units[s.with].officer
	if p.mode != PlayerBody.CAR or p.aloft or p.car.is_two_wheeled() or p.speed() > 2.0 or Game.boarding.active: return false
	var d := Vector2(o.x - p.x, o.y - p.y).length()
	# They come to the car. Whoever stands up a flight of stairs or behind a fence is not waited for for long.
	s.wait = s.get("wait", 0.0) + dt if d < 30.0 else 0.0
	if (d > SEAT * maxf(1.0, Game.size) or absf(o.h - p.h) > 3.0) and s.wait < 7.0: return false
	Game.classic.others.erase(units[s.with]); units.erase(s.with)
	Game.sound.play("door_shut", p.x, p.y, p.h, -6.0)
	s.aboard = true
	_way = maxf(40.0, Vector2(s.to_x - p.x, s.to_y - p.y).length())
	return true
## What is told on the way: spread over the first four fifths of it, or by the clock if someone takes the long way round.
func chat(s: Dictionary, dt: float) -> void:
	var lines: Array = Game.story.live(s.get("talk", []))
	if _told >= lines.size() or Game.main.hud.dialog.current() != "": return
	var gone := 1.0 - Vector2(s.to_x - Game.player.x, s.to_y - Game.player.y).length() / _way
	s.quiet = s.get("quiet", 0.0) + dt
	if gone < 0.8 * _told / lines.size() and s.quiet < 9.0: return
	s.quiet = 0.0
	Game.story._say([lines[_told]], s); _told += 1
func through(s: Dictionary) -> bool: return _told >= Game.story.live(s.get("talk", [])).size() and Game.main.hud.dialog.current() == ""
## Out they get, at the end of a ride.
func arrives(s: Dictionary) -> void:
	var p := Game.player
	var side: float = (p.car.W / 2.0 if p.car else 0.5) + 0.6
	put(s.with, Vector3(p.x + sin(p.yaw) * side, p.y - cos(p.yaw) * side, p.h))

# ---------- frame ----------
func update(dt: float) -> void:
	var p := Game.player
	for u: Classic.Unit in _leaving.duplicate():
		var o := u.officer
		var away := Vector2(o.x - p.x, o.y - p.y)
		if u not in Game.classic.others: _leaving.erase(u); continue
		if away.length() > 45.0: Game.classic.others.erase(u); _leaving.erase(u); continue
		if u.to == Vector2.INF or Vector2(o.x, o.y).distance_to(u.to) < 1.5:
			var best := -INF
			for i in 10:
				var q := Vector2(o.x, o.y) + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 24.0)
				if Game.map.nav_free(q.x, q.y) and q.distance_to(Vector2(p.x, p.y)) > best: best = q.distance_to(Vector2(p.x, p.y)); u.to = q
		if u.to != Vector2.INF: Game.classic._step_officer(u, u.to, dt, 1.45)
	if Cinema.on: return
	var job: Dictionary = Game.jobs.job if Game.jobs.state == "active" else {}
	var follows: bool = job.get("kind", "") == "story" and job.steps[job.i].type == "ride" and not job.steps[job.i].get("aboard", false)
	for u: Classic.Unit in units.values():
		var o := u.officer
		var gap := Vector2(o.x - p.x, o.y - p.y).length()
		if follows and gap > (2.6 if p.mode == PlayerBody.FOOT else 3.4) and gap < 60.0: Game.classic._step_officer(u, Vector2(p.x, p.y), dt, 4.6 if gap > 9.0 else 2.4); continue
		if gap < 14.0: o.yaw = rotate_toward(o.yaw, (Vector2(p.x, p.y) - Vector2(o.x, o.y)).angle(), dt * 4.0)
