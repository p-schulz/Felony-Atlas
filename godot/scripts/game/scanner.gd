class_name Scanner
extends Node3D
## Mika's delivery scanner, which Datum forgot to lock: the survey view. While it is on, the city is seen as the
## Atlas sees it: everybody has a name, a job, a detail and a number, and what hangs on the net can be switched.
## Lights, barriers, lamps, cameras, engines, alarms; and with the map key the street under one's feet is deleted
## from the map of the police. The story hands it out piece by piece, takes it away and gives it back.

static var REACH: float = Balance.num("player/scanner/reach")  # m
static var PEOPLE: float = Balance.num("player/scanner/people")
static var CELLS: float = Balance.num("player/scanner/cells")
static var REFILL: float = Balance.num("player/scanner/refill")  # s for one
static var HOLES: float = Balance.num("player/scanner/hole_time")  # s until somebody notices that a street is missing
static var HOLE: float = Balance.num("player/scanner/hole_size")  # m
const ASKS := 3.0                  # s the eraser waits for its answer; none is a no
## What it can do, and the mission that brings it.
const FROM := { "view": "return_to_sender", "signals": "three_lights", "eyes": "legend", "cars": "legend", "gates": "house_call", "lamps": "house_call", "eraser": "safe_house" }
const COLORS := { "signals": 0x8ef0a0, "gate": 0xffc23a, "lamp": 0xffe0a0, "eye": 0x7fd8ff, "radar": 0x7fd8ff, "police": 0xff5a4a, "alarm": 0xd07aff, "person": 0xe9e2d0, "box": 0xff7a1a }
const COST := { "eye": 0, "person": 0, "box": 0 }
## Women and men by turns: `profile` counts on it.
const FIRST: Array[String] = ["Anna", "Jonas", "Leyla", "Pavel", "Greta", "Omar", "Ines", "Tom", "Mina", "Karl", "Rosalie", "Hakan", "Lotte", "Igor", "Nora", "Felix", "Aylin", "Bruno", "Clara", "Emre", "Frieda", "Gustav", "Hanna", "Ivo", "Jule", "Kofi", "Luise", "Milan", "Olga", "Rafael"]
const JOBS: Array[String] = ["Accountant", "Baker", "Teacher", "Tax inspector", "Nurse", "Plumber", "Dentist", "Student", "Retired", "Tram driver", "Estate agent", "Beekeeper", "Locksmith", "Lawyer", "Dog groomer", "Unemployed", "Influencer", "Gravedigger", "Piano tuner", "Insurance clerk", "Cook", "Consultant", "Parking warden", "Vet"]
const DETAILS: Array[String] = ["Reads the terms and conditions", "Has three umbrellas, none of them their own", "Votes by coin", "Returns bottles that are not theirs", "Writes reviews of benches", "Has never been late. Is late", "Orders for two, eats alone", "Pretends to have read it",
	"Calls their mother on Sundays, briefly", "Knows what you did. Thinks it was someone else", "Practises signing their name", "Owns a drone. Fears drones", "Sings when nobody is on the stairs", "Has been lost since the exit", "Searched for: is it normal", "Sleeps with the light on",
	"Two jobs, one pair of shoes", "Claims to be allergic to Mondays", "Waters the neighbour's plants. Has no neighbour", "Third attempt at the driving test", "Saves screenshots, never looks at them", "Applauds when the plane lands", "Laminates things", "Is on the way to say sorry",
	"Has read your profile", "Refuses to be measured", "Paid for the gym. Twice", "Left the iron on in 2019", "Collects delivery slips", "Was somebody's emergency contact", "Keeps an old phone, just in case", "Still says goodbye to the bus driver"]

var on := false
var target := {}                   # what a press would switch: { kind, at: Vector3, it }
var cells := CELLS
var holes: Array[Dictionary] = []  # { at, until }
var eye: Cameras.Eye               # the camera one looks through
var amount := 0.0                  # of the view, for the picture
var shown := false                 # a film asks for that picture
var _look: Camera3D
var _since := 0.0
var _sure := -9.0
var _think := 0.0
var _people: Array[Dictionary] = []
var _seen := {}                    # who was read: id -> s
var _robbed := {}
var _dark: Array[Dictionary] = []  # { lamps, until }
var _stalled: Array[Dictionary] = []
var _junctions := PackedFloat32Array()
var _red := {}                     # junction -> it was red last
var _wave := 0.0

func reach() -> float: return REACH * Game.classic.skills.edge("scan", "reach") if Game.classic else REACH
func clear() -> void:
	set_on(false); holes.clear(); _dark.clear(); _stalled.clear(); _robbed.clear(); _red.clear(); _people.clear(); _seen.clear()
	_junctions = PackedFloat32Array(); cells = CELLS; target = {}; amount = 0.0
func setup() -> void:
	clear()
	if Game.traffic and Game.traffic.has_method("junctions"): _junctions = Game.traffic.junctions()       # not in libraries from before 1.0

# ---------- what there is of it ----------
## Has the story handed this out? A step may lend it earlier.
func has(what: String) -> bool:
	if (Game.sandbox.on or Game.mode == "free"): return true
	var d: Dictionary = Game.story.done
	if d.has("ending_law") or d.has("deleted") and not d.has("campaign_trail"): return false
	return d.has(FROM[what]) or what in _step().get("kit", [])
## The Atlas does not know Mika any more: cameras look through them.
func nobody() -> bool: return Game.story.done.has("deleted")
func tells() -> bool: return Game.mode not in ["learn", "free"]
func _step() -> Dictionary:
	var job: Dictionary = Game.jobs.job
	return job.steps[job.i] if Game.jobs.state == "active" and job.get("kind", "") == "story" else {}
func _all() -> bool: return (Game.sandbox.on or Game.mode == "free") or Game.story.done.has("ending_chair") or Game.jobs.state == "active" and Game.jobs.job.get("kind", "") == "story" and Game.jobs.job.mission.id == "zero"

# ---------- on and off ----------
func press() -> void:
	if on: set_on(false); return
	if Game.session: Bus.note.emit("Not while others are here."); return
	if Game.classic.frozen() or Game.below.on() or Game.indoors.on() or Game.player.aloft: return
	if not has("view"):
		Bus.note.emit("The scanner is dark. You have been deleted." if nobody() and not Game.story.done.has("ending_law") else "The Atlas is off. You will have to look yourself." if Game.story.done.has("ending_law") else "A delivery scanner. It beeps. More it does not do yet.")
		return
	set_on(true)
## Held for longer than a moment, letting go switches it off again.
func release() -> void: if on and eye == null and Time.get_ticks_msec() / 1000.0 - _since > 0.45: set_on(false)
func set_on(yes: bool) -> void:
	if yes == on: return
	on = yes; _since = Time.get_ticks_msec() / 1000.0; _think = 0.0
	if not on: leave(); target = {}; _people.clear()
	if is_inside_tree(): Game.sound.ui("click", -10.0)
## Back from the camera to one's own eyes.
func leave() -> void:
	if eye == null: return
	eye = null
	if _look: _look.queue_free(); _look = null
	Game.main.camera.current = true; Game.main.snap_camera()
func from() -> Vector3: return Vector3(eye.x, eye.y, eye.h) if eye else Vector3(Game.player.x, Game.player.y, Game.player.h)
func _heading() -> float: return eye.yaw + _turn if eye else Game.player.yaw
var _turn := 0.0

# ---------- what is about ----------
func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o := from()
	var near := func(x: float, y: float, r: float) -> bool: return Vector2(x - o.x, y - o.y).length() < r
	for w in Game.marks.wares: if w.kind == "cabinet" and near.call(w.x, w.y, 22.0): out.append({ "kind": "box", "at": Vector3(w.x, w.y, w.h + 1.4), "it": w, "key": w })
	if has("signals"):
		for i in range(0, _junctions.size(), 3):
			if near.call(_junctions[i], _junctions[i + 1], reach() + 20.0): out.append({ "kind": "signals", "at": Vector3(_junctions[i], _junctions[i + 1], _junctions[i + 2] + 3.0), "it": i, "key": i })
	if has("gates"):
		for g: Dictionary in Game.crossings._gates: if near.call(g.at.x, g.at.y, reach() + 20.0) and g.broken <= 0.0: out.append({ "kind": "gate", "at": Vector3(g.at.x, g.at.y, g.h + 1.6), "it": g, "key": g.arm })
	if has("eyes"):
		for e: Cameras.Eye in Game.cameras.near(o.x, o.y, reach()): if e != eye and e.blind < Game.now: out.append({ "kind": "radar" if e.radar else "eye", "at": Vector3(e.x, e.y, e.h + 3.4), "it": e, "key": e })
	if has("lamps") and Game.world.night > 0.3 and _dark.is_empty():
		var l := Game.world.lights._all
		var best := reach() * reach()
		var k := -1
		for i in range(0, l.size(), 4):
			var d := Vector2(l[i] - o.x, l[i + 1] - o.y).length_squared()
			if d < best and d > 16.0: best = d; k = i
		if k >= 0: out.append({ "kind": "lamp", "at": Vector3(l[k], l[k + 1], l[k + 2] + l[k + 3]), "it": k, "key": "lamp" })
	if has("cars"):
		for u: Classic.Unit in Game.classic.police: if u.car and not u.leaving and not u.car.wreck and near.call(u.car.x, u.car.y, reach()): out.append({ "kind": "police", "at": Vector3(u.car.x, u.car.y, u.car.h + 1.8), "it": u, "key": u })
		for c: CarBody in Game.parked.near(o.x, o.y, 30.0):
			if c.curb and not c.wreck and c != Game.player.car and c.type in ["car", "van"] and not Game.alarms.rings(c): out.append({ "kind": "alarm", "at": Vector3(c.x, c.y, c.h + 1.7), "it": c, "key": c })
	return out
func _choose() -> void:
	var o := from()
	var best := INF
	var was: Variant = target.get("key")
	target = {}
	for q in _things() + _people.map(func(p: Dictionary) -> Dictionary: return { "kind": "person", "at": p.at, "it": p, "key": p.id }):
		var d := Vector2(q.at.x - o.x, q.at.y - o.y)
		var off := absf(angle_difference(_heading(), d.angle()))
		if off > 1.25 and d.length() > 5.0: continue
		var s: float = (d.length() + 4.0) * (1.0 + 3.5 * off) * { "box": 0.3, "alarm": 2.2, "person": 1.8, "police": 0.7, "lamp": 1.4 }.get(q.kind, 1.0)
		if was != null and typeof(was) == typeof(q.key) and was == q.key: s *= 0.7
		if s < best: best = s; target = q

# ---------- people ----------
## Is the body with this number a woman's? As `woman` in core/src/traffic/agents.h has it.
static func woman(id: int) -> bool: return id >= 0 and (((id + 7) * 2654435761) & 0xffffffff) >> 16 & 1 == 1
## The same one has the same life every time, and a name that goes with what one sees.
func profile(id: int) -> Dictionary:
	var n := absi(hash([id, "atlas"]))
	var own: Dictionary = _step().get("profiles", {})
	if own.has(id): return own[id]
	return { "name": "%s %s" % [FIRST[n % (FIRST.size() / 2) * 2 + (0 if woman(id) else 1)], Marks.SURNAMES[n / 31 % Marks.SURNAMES.size()]], "job": JOBS[n / 977 % JOBS.size()], "detail": DETAILS[n / 7919 % DETAILS.size()], "score": 3 + n / 104729 % 95 }
func _read() -> void:
	_people.clear()
	var o := from()
	var list: Array = []
	if Game.traffic: list.append_array(Game.traffic.peds_near(o.x, o.y, PEOPLE))
	for u: Classic.Unit in Game.classic.others: if u.officer and u.side_of == "civil" and Vector2(u.officer.x - o.x, u.officer.y - o.y).length() < PEOPLE: list.append(u.officer)
	list.sort_custom(func(a: PedBody, b: PedBody) -> bool: return Vector2(a.x - o.x, a.y - o.y).length_squared() < Vector2(b.x - o.x, b.y - o.y).length_squared())
	for q: PedBody in list.slice(0, 7): _people.append({ "id": q.id, "at": Vector3(q.x, q.y, q.h + 2.0 * Game.size), "who": profile(q.id) })
## Has this one been in view for long enough? (Story, step "scan")
func read(id: int) -> bool: return _seen.get(id, 0.0) > 0.9

# ---------- switching ----------
func words(q: Dictionary) -> String:
	match q.kind:
		"signals": return "All green" if _red.get(q.it, true) else "All red"
		"gate": return "Raise the barrier" if q.it.get("forced", 0.0) > Game.now else "Drop the barrier"
		"lamp": return "Lights out"
		"eye": return "Look through"
		"radar": return "Blind it"
		"police": return "Kill the engine"
		"alarm": return "Set off the alarm"
		"box": return "Get in"
		"person": return "Empty the wallet" if not _robbed.has(q.it.id) else ""
	return ""
func _pay(n: float) -> bool:
	if _all(): return true
	if cells >= n: cells -= n; Game.classic.skills.more("scan", Skills.CELL * n); return true
	Bus.note.emit("The battery is empty. It charges by itself."); Game.sound.ui("click", -14.0)
	return false
## The use key while the view is on. False: there is nothing to switch, the key means what it always means.
func act() -> bool:
	if not on or target.is_empty() or words(target) == "": return false
	var q := target
	if not _pay(COST.get(q.kind, 1)): return true
	var at: Vector3 = q.at
	Game.sound.ui("shutter", -12.0)
	Game.fx.sparks(at.x, at.y, at.z, 6, 2.0)
	match q.kind:
		"signals":
			var red: bool = not _red.get(q.it, true)
			_red[q.it] = red
			Game.traffic.force_signals(at.x, at.y, 40.0, 0 if red else 2, 14.0)
		"gate": _drop_gate(q.it)
		"lamp": _lights_out(at)
		"radar": q.it.blind = Game.now + 60.0
		"eye": _through(q.it)
		"police": stall(q.it, 6.5)
		"alarm":
			Game.alarms.start(q.it)
			var k := Game.classic
			if k.level() > 0 and k.seen > 1.5: k.known = Vector2(at.x, at.y); for u in k.police: u.hunt = Vector2.INF
		"box":
			var w: Marks.Ware = q.it
			Game.marks.wares.erase(w); w.node.queue_free()
			Game.sound.play("hit_metal", w.x, w.y, w.h + 1.0, -8.0, 1.6)
		"person":
			var n := 4 + absi(hash([q.it.id, "purse"])) % 57
			_robbed[q.it.id] = true; Game.money += n
			Bus.note.emit(tr("+%s. The Atlas suspects %s of having spent it.") % [Game.money_text(n), q.it.who.name])
	_think = 0.0
	return true
## For what a car needs its electronics for.
func stall(u: Classic.Unit, secs: float) -> void:
	_stalled.append({ "u": u, "until": Game.now + secs })
	Game.fx.smoke(u.car.x, u.car.y, u.car.h + 1.0, 0.8, 1.2, Effects.SOOT, 0.4)
func stalled(u: Classic.Unit) -> bool: return _stalled.any(func(q: Dictionary) -> bool: return q.u == u)
func _drop_gate(g: Dictionary) -> void:
	var shut: bool = g.get("forced", 0.0) <= Game.now
	# Both sides of the track, or it would be easy to drive round.
	for o: Dictionary in Game.crossings._gates: if o.at.distance_to(g.at) < 22.0: o.forced = Game.now + 14.0 if shut else 0.0
func _lights_out(at: Vector3) -> void:
	var l := Game.world.lights._all
	var list: Array[int] = []
	for i in range(0, l.size(), 4): if Vector2(l[i] - at.x, l[i + 1] - at.y).length() < 70.0 and not Game.world.lights._dead.has(i / 4): list.append(i / 4)
	Game.world.dim(list, true)
	_dark.append({ "lamps": list, "at": Vector2(at.x, at.y), "until": Game.now + 40.0 })
func _through(e: Cameras.Eye) -> void:
	eye = e; _turn = 0.0
	e.blind = Game.now + 45.0          # nobody else looks through it meanwhile
	if _look == null: _look = Camera3D.new(); _look.fov = 72.0; _look.far = Game.main.camera.far; add_child(_look)
	_look.position = World.to_godot(e.x, e.y, e.h + 3.6)
	_look.current = true; Game.main.peek.close()

# ---------- the eraser ----------
## The map key while the view is on: the street one stands in is gone from the map of the police.
func erase_street() -> void:
	if not has("eraser"): Bus.note.emit("The map is read-only."); return
	var p := Game.player
	if _sure < 0.0 or Game.now < _sure: _sure = Game.now; Bus.note.emit(tr("Delete %s? Are you sure? Once more for yes.") % Game.jobs.place_name(p.x, p.y)); return
	_sure = -9.0
	if not _pay(3.0): return
	if tells(): Game.story.tidied += 1
	holes.append({ "at": Vector2(p.x, p.y), "until": Game.now + HOLES })
	for u in Game.classic.police: u.path.clear(); u.hunt = Vector2.INF
	Game.sound.ui("title", -10.0)
	Bus.banner.emit(Game.jobs.place_name(p.x, p.y), tr("does not exist for %d seconds") % roundi(HOLES), "good")
func hole_at(at: Vector2) -> Dictionary:
	for q in holes: if q.at.distance_to(at) < HOLE: return q
	return {}
## Where a patrol goes that has no street for its goal: to the edge of what it knows.
func around(here: Vector2, goal: Vector2) -> Vector2:
	var q := hole_at(goal)
	if q.is_empty(): return goal
	var u: Vector2 = (here - q.at).normalized() if here.distance_to(q.at) > 1.0 else Vector2.RIGHT
	return q.at + u * (HOLE + 18.0)
## How little the police see of the player here: in a deleted street, or in the dark.
func unseen() -> bool:
	var p := Game.player
	var at := Vector2(p.x, p.y)
	return not hole_at(at).is_empty() or _dark.any(func(q: Dictionary) -> bool: return q.at.distance_to(at) < 65.0)

# ---------- frame ----------
func update(dt: float) -> void:
	var p := Game.player
	cells = minf(CELLS, cells + dt / REFILL * Game.classic.skills.edge("scan", "charge"))
	if _sure >= 0.0 and Game.now - _sure > ASKS: _sure = -9.0; Game.story.hesitate()
	if on and (Game.classic.frozen() or Game.below.on() or Game.indoors.on() or p.aloft or Cinema.on or Game.tumble.active or not has("view")): set_on(false)
	amount = move_toward(amount, 1.0 if on or shown else 0.0, dt * 5.0)
	holes = holes.filter(func(q: Dictionary) -> bool: return q.until > Game.now)
	for q in _dark.duplicate(): if q.until <= Game.now: Game.world.dim(q.lamps, false); _dark.erase(q)
	_stalled = _stalled.filter(func(q: Dictionary) -> bool: return q.until > Game.now)
	# Barriers that somebody dropped stop who follows.
	for g: Dictionary in Game.crossings._gates:
		if g.get("forced", 0.0) <= Game.now: continue
		for u in Game.classic.police: if u.car and not stalled(u) and g.at.distance_to(Vector2(u.car.x, u.car.y)) < 11.0: stall(u, 5.0)
	# Somebody on the line turns the lights green ahead (story step "wave").
	_wave -= dt
	if _wave <= 0.0 and p.mode == PlayerBody.CAR and _step().get("wave", false) and _junctions:
		_wave = 0.5
		Game.traffic.force_signals(p.x + cos(p.yaw) * 45.0, p.y + sin(p.yaw) * 45.0, 45.0, 2, 5.0)
	if not on: return
	if amount >= 1.0 and tells() and Game.story.done.has("receipt") and not Game.story.done.has("proud") and Game.main.hud.dialog.current() == "":
		Game.story.done.proud = true
		Bus.said.emit([{ "who": "self", "text": tr("Plus-minus one. I have never been so proud.") }], false)
	if eye:
		if p.speed() > 1.0 or Game.classic.level() > 0 and Game.classic.seen < 0.5: leave(); return
		_turn = clampf(_turn + (Input.get_axis("tip_down", "tip_up") + Game.main.pad.look) * dt, -1.2, 1.2) if not Game.main.aim_on() else clampf((0.5 - get_viewport().get_mouse_position().x / maxf(1.0, get_viewport().get_visible_rect().size.x)) * 2.4, -1.2, 1.2)
		var d := Vector2.from_angle(_heading())
		_look.look_at(_look.position + Vector3(d.x, -0.42, -d.y))
	_think -= dt
	if _think <= 0.0:
		_think = 0.12
		_read(); _choose()
		for q in _people: _seen[q.id] = _seen.get(q.id, 0.0) + 0.12
## How sure it is of a number. It hid that until Emil turned up; everything Mika does that it has not learned makes it worse.
func margin() -> int: return clampi(4 + roundi(Game.story.friction() * 2.4), 4, 40) if Game.story.done.has("below_zero") else 0
func _score(w: Dictionary, id: int) -> int:
	if margin() < 40: return w.score
	return clampi(w.score + int(hash([id, int(Game.now * 2.5)]) % 81) - 40, 0, 100)
static func _number(n: int, more: int) -> String: return Lang.t("Felony %d %%") % n + ("  ± %d" % more if more else "")
## What it says about Mika.
func own() -> String:
	var d: Dictionary = Game.story.done
	if d.has("ending_chair") and Game.story.friction() > 5: return _number(71, 0)
	return _number(0, int(d.has("receipt")))
## The little signs above it all (Main._arrow).
func tags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not on: return out
	var knows: bool = Game.story.done.has("true_north") or (Game.sandbox.on or Game.mode == "free")
	var key: String = tr("Enter") if Game.touch else Signs.hint("use", JOY_BUTTON_Y)
	var p := Game.player
	if knows and tells() and not Game.session and eye == null: out.append({ "pos": Vector3(p.x, p.y, p.h + (p.car.H + 0.6 if p.car else 2.05 * Game.size)), "lines": ["Mika Falk", own()], "color": Color("e9e2d0") })
	for q in _people:
		var w: Dictionary = q.who
		var felony := _score(w, q.id)
		var mine: bool = target.get("kind", "") == "person" and target.key == q.id
		var lines: Array = [w.name, tr(w.job)]
		if mine or w.has("known"): lines.append(tr(w.detail))
		lines.append(_number(felony, margin()) if knows else tr("Layer 7: no access"))
		if mine and words(target): lines.append(key + ": " + tr(words(target)))
		out.append({ "pos": q.at, "lines": lines, "color": Color("ff5a4a") if knows and felony >= 80 else Color("7fd8ff") if not w.has("known") else Color("ff7a1a") })
	for q in _things():
		var mine: bool = target and target.kind == q.kind and typeof(target.key) == typeof(q.key) and target.key == q.key
		if not mine and q.kind in ["alarm", "lamp"]: continue
		out.append({ "pos": q.at, "lines": [key + ": " + tr(words(q))] if mine else [tr({ "signals": "Lights", "gate": "Barrier", "eye": "Camera", "radar": "Speed camera", "police": "Patrol", "box": "Control box" }.get(q.kind, ""))], "color": Game.hex(COLORS[q.kind]) })
	for u in Game.story._foes: if u in Game.classic.others and u.officer and Vector2(u.officer.x - from().x, u.officer.y - from().y).length() < reach(): out.append({ "pos": Vector3(u.officer.x, u.officer.y, u.officer.h + 2.0 * Game.size), "lines": [tr("Armed")], "color": Color("ff5a4a") })
	return out
