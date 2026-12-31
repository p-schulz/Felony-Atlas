class_name War
extends RefCounted
## A district changes hands: whoever takes out one of its groups gets all of them, in three waves.
## A district of one's own pays rent every morning, until somebody wants it back.

static var AWAY: float = Balance.num("people/war/away")  # m: that far off it is a retreat
static var RENT: int = Balance.whole("money/districts/rent")
static var PRIZE: Dictionary = Balance.of("money/districts")
static var EVERY: Array = Balance.row("people/war/every")

var fight := {}                    # { area, f, own, waves, n, units, at, came, off }
var _due := 420.0
var _day := -1

func on() -> bool: return not fight.is_empty()
## One of their groups was taken out at a place.
func provoke(f: String, at: Vector2) -> void:
	var a := Game.turf.area(at)
	if on() or a < 0 or Game.turf.taken.has(a) or Game.jobs.state == "active" or f == "": return
	_start(a, f, false, at, 3)
func _start(a: int, f: String, own: bool, at: Vector2, waves: int) -> void:
	var p := Game.player
	fight = { "area": a, "f": f, "own": own, "waves": waves, "n": 0, "units": [] as Array[Classic.Unit], "at": at, "h": p.h, "came": not own, "off": 0.0, "wait": 4.0 }
	var j := Game.jobs
	j.state = "active"
	j.job = { "kind": "war", "owner": self, "title": "Hold your district" if own else "Turf war", "who": "phone", "steps": [], "i": 0, "time": 0.0, "limit": 90.0 + at.distance_to(Vector2(p.x, p.y)) / 5.0 if own else INF, "reward": 0 }
	Bus.banner.emit(Lang.t(j.job.title), Lang.t("%s against you") % Lang.t(Game.story.data.factions[f].name) + " · " + Game.turf.area_name(a), "bad")
	if own: Bus.say("phone", "Strangers in your streets, asking who owns them. Somebody should answer.")
func target() -> Dictionary:
	var out := { "x": fight.at.x, "y": fight.at.y, "h": fight.h, "color": 0xff5a4a, "label": Lang.t(Game.jobs.job.title) + " · " + Lang.t("wave %d of %d") % [maxi(1, fight.n), fight.waves], "booth": false }
	var best := INF
	for u: Classic.Unit in fight.units:
		var d := Vector2(u.officer.x - Game.player.x, u.officer.y - Game.player.y).length()
		if d < best: best = d; out.x = u.officer.x; out.y = u.officer.y; out.h = u.officer.h
	if best < INF: out.label += " · " + Lang.t("%d left") % fight.units.size()
	elif fight.came: out.hidden = true
	return out
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if _day < 0: _day = Game.world.day
	if Game.world.day != _day:
		_day = Game.world.day
		var n := Game.turf.taken.size() * RENT
		if n: Game.money += n; Bus.note.emit(Lang.t("Rent from %d districts: %s") % [Game.turf.taken.size(), Game.money_text(n)])
	if not on():
		if Game.turf.taken.is_empty() or not k.on or Game.jobs.state == "active" or k.level() > 0 or p.aloft: return
		_due -= dt
		if _due > 0.0: return
		_due = randf_range(EVERY[0], EVERY[1])
		if randf() < PRIZE.attack: attack()
		return
	var here := Vector2(p.x, p.y)
	if Game.jobs.job.get("kind", "") != "war": lost(); return
	if not k.on: Game.jobs.fail("The city went quiet."); return
	Game.jobs.job.time += dt
	if not fight.came:
		if Game.jobs.job.time > Game.jobs.job.limit: Game.jobs.fail("Nobody came. Now it is theirs."); return
		if here.distance_to(fight.at) > 60.0: return
		fight.came = true; Game.jobs.job.limit = INF
	fight.off = fight.off + dt if here.distance_to(fight.at) > AWAY else 0.0
	if fight.off > 12.0: Game.jobs.fail("You left. They noticed."); return
	fight.units = fight.units.filter(func(u: Classic.Unit) -> bool: return u in k.others)
	for u: Classic.Unit in fight.units: u.awake = true
	if fight.units: return
	if fight.n >= fight.waves: Game.impact.last(); _won(); return
	fight.wait -= dt
	if fight.wait > 0.0: return
	fight.n += 1; fight.wait = 5.0
	_wave(3 + fight.n)
func _wave(n: int) -> void:
	var p := Game.player
	var near := Game.jobs._walks.filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d > 26.0 and d < 60.0 and absf(q.h - p.h) < 3.0)
	var guns := [["bat", "pistol"], ["pistol", "pistol", "smg"], ["smg", "pistol", "shotgun"]]
	var c := Game.turf.color(Game.turf.names.find(fight.f)).to_rgba32() >> 8
	for i in n:
		if near.is_empty(): break
		var q: Dictionary = near[randi() % near.size()]
		var u := Game.classic.add_gang(fight.f, q.x + randf_range(-0.7, 0.7), q.y + randf_range(-0.7, 0.7), q.h, c, guns[clampi(fight.n - 1, 0, 2)][i % guns[clampi(fight.n - 1, 0, 2)].size()])
		u.awake = true; u.cool = randf_range(0.8, 2.0)
		fight.units.append(u)
	Bus.note.emit(Lang.t("Wave %d of %d") % [fight.n, fight.waves])
	if near.is_empty(): fight.n = fight.waves
func _won() -> void:
	var a: int = fight.area
	var own: bool = fight.own
	var f: String = fight.f
	fight = {}
	Game.jobs._end()
	if own: Game.money += PRIZE.held; Bus.banner.emit(Lang.t("Still yours") + "  +" + Game.money_text(PRIZE.held), Game.turf.area_name(a), "good"); Game.save.due = true; return
	Game.turf.taken[a] = true; Game.turf.tint()
	Game.money += PRIZE.won; Game.story.earn(f, -2); Game.save.due = true
	_due = maxf(_due, 300.0)
	Game.feats.note("turf")
	Bus.banner.emit(Lang.t("Yours now"), Game.turf.area_name(a) + " · " + Lang.t("%s rent a day") % Game.money_text(RENT), "good")
func attack() -> bool:
	var a: int = Game.turf.taken.keys()[randi() % Game.turf.taken.size()]
	var spots := Game.jobs._walks.filter(func(q: Dictionary) -> bool: return q.h < 2.0 and Game.turf.area(Vector2(q.x, q.y)) == a)
	if spots.is_empty(): return false
	var q: Dictionary = spots[randi() % spots.size()]
	var f := "nightshift"
	for g: String in Game.story.rep: if Game.story.rep[g] < Game.story.rep[f]: f = g
	_start(a, f, true, Vector2(q.x, q.y), 2); fight.h = q.h
	return true
## Jobs.fail: knocked out, arrested, gone or late.
func lost() -> void:
	if not on(): return
	for u: Classic.Unit in fight.units: Game.classic.others.erase(u)
	if fight.own: Game.turf.taken.erase(fight.area); Game.turf.tint()
	fight = {}
func capture() -> Dictionary: return { "taken": Game.turf.taken.keys(), "due": _due }
func restore(s: Dictionary) -> void:
	for a: Variant in s.get("taken", []): Game.turf.taken[int(a)] = true
	_due = s.get("due", 420.0); Game.turf.tint()
