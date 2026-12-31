class_name Beat
extends RefCounted
## The other side: a badge from the police station, a patrol car, and calls over the radio. Drivers
## to stop and to judge at their window, thieves on foot, wanted cars, armed robberies. Good calls
## earn merit, merit earns ranks. Complaints cost it, and three in one shift cost the badge.

const UNIFORM := 0x22345e
const COLOR := 0x5a9bff
## What comes with it. The merit it takes: MERITS.
const RANKS: Array[Array] = [["Cadet", ""], ["Officer", "Armed calls. The station lends you a shotgun."], ["Sergeant", "A partner rides along on every shift."], ["Inspector", "Off duty, colleagues overlook a level of heat."], ["Commissioner", "The station makes your heat disappear. Once a day."]]
static var PULL: float = Balance.num("work/patrol/pull")  # m behind someone, siren on, before they notice
static var LOST: float = Balance.num("work/patrol/lost")
static var STRIKES: int = Balance.whole("work/patrol/strikes")
static var MERITS: Array = Balance.row("work/ranks")
static var CASES: Dictionary = Balance.of("work/cases")
static var RULES: Dictionary = Balance.of("work/patrol")
const ROBBED: Array[String] = ["food", "medic", "clothes", "guns", "firm", "jewel", "barber"]
## What a stopped driver says, what the officer sees, what would be right: fine, let, search or keys.
const TALES: Array[Array] = [
	["I was only going with the traffic.", "There is no traffic.", "fine"],
	["Do you know who my father is?", "The registration says: also a bad driver.", "fine"],
	["I thought the sign was a suggestion.", "The licence is genuine. So is the confusion.", "fine"],
	["I am late for a course on road safety.", "The invitation is on the seat. It was yesterday.", "fine"],
	["The baby is coming. Now. Now!", "It is. Very much so.", "let"],
	["I am a surgeon, they are waiting for me.", "Scrubs, hospital pass, a phone that does not stop.", "let"],
	["My speedometer is in miles. I am sorry.", "It is a rental, picked up an hour ago. The hands are shaking.", "let"],
	["That is not my bag.", "The bag is on the driver's lap.", "search"],
	["Please don't open the boot. It is a surprise.", "Something in the boot sneezes.", "search"],
	["I just bought it like this.", "Four number plates on the back seat. All different.", "search"],
	["I only had two beers.", "The window lets out about eleven.", "keys"],
	["The brakes are gone. That is why I hurry home.", "There is a puddle under the car.", "keys"],
	["I am not driving. We are parked.", "The driver is eating soup. With both hands.", "keys"]]
const OPTIONS := { "fine": "Write a ticket", "let": "Let them go", "search": "Search the car", "keys": "Take the keys" }
const RIGHT := { "fine": "Paid on the spot. They called you by your number. Good sign.", "let": "They will name something after you. Possibly the baby.", "search": "There it is. Hands where I can see them.", "keys": "The car stays, the driver walks. Several people live longer now." }
const WRONG := { "fine": "A ticket. The newspaper will love that one.", "let": "Off they go. You will read about them.", "search": "Sandwiches. You searched sandwiches.", "keys": "Now a perfectly good driver is on foot and writing a letter." }

var sworn := false
var merit := 0
var cases := 0
var on := false
var kind := ""                     # the case: stop, wanted, thief, armed
var phase := ""
var one: Classic.Unit              # driver or thief
var strikes := 0
var _foes: Array[Classic.Unit] = []
var _at := {}                      # where something happens
var _tale := 0
var _over := 0
var _wait := 0.0
var _t := 0.0
var _tail := 0.0
var _late := 0.0
var _civvies := -1
var _run: Witness.Person
var _asked := {}
var _off: Array[Classic.Unit] = [] # drive on after a stop
var _sum := 0
var _count := 0
var _favour := -1                  # the day the station helped last
var _partner := ""
var _last := ""

static func t(s: String) -> String: return Lang.t(s)
func rank() -> int:
	var r := 0
	for i in RANKS.size(): if merit >= MERITS[i]: r = i
	return r
func title() -> String: return t(RANKS[rank()][0])

# ---------- the station ----------
func counter(q: Dictionary, o: Array[Array]) -> void:
	if not Game.classic.on: return
	if not sworn:
		o.append([t("Join the police"), func() -> void: join(); start(q)])
		return
	if on: o.append([t("End of shift"), end]); return
	o.append([t("Start a shift"), func() -> void: start(q)])
	if rank() >= 4 and _favour != Game.world.day: o.append([t("Lose a file"), func() -> void: _favour = Game.world.day; Game.classic.heat = 0.0; Game.cameras.owed = 0; Bus.note.emit(t("What file?"))])
	o.append([t("Hand in the badge"), func() -> void: sworn = false; merit = 0; Bus.note.emit(t("They keep the badge. You keep the stories."))])
func note() -> String: return "%s · %s" % [title(), t("%d merits") % merit] + (" · " + t("next rank at %d") % MERITS[rank() + 1] if rank() < RANKS.size() - 1 else "")
func join() -> void:
	sworn = true; merit = 0; Game.save.due = true
	Bus.banner.emit(t("Sworn in"), t("Raise your right hand. The other right"), "good")
	Bus.said.emit([{ "who": "scanner", "text": "Welcome to the force. The uniform is one size, the car is outside, the coffee is over." },
		{ "who": "scanner", "text": "People who drive too fast: get behind them with the siren on, the horn switches it. Then get out and talk to them at the window." }], true)

# ---------- the shift ----------
func start(q := {}) -> bool:
	if on: return false
	if Game.jobs.state == "active": Bus.note.emit("One job at a time."); return false
	if Game.classic.level() > 0: Bus.note.emit("Not with the police behind you."); return false
	on = true; strikes = 0; _sum = 0; _count = 0; kind = ""; _wait = 7.0
	_civvies = Game.places.jacket
	_dress(UNIFORM)
	if q and (Game.player.car == null or not Game.player.car.police): _car_at(q)
	if rank() >= 1 and Game.weapons.ammo.get("shotgun", 0) < 16: Game.weapons.give("shotgun", 16)
	if rank() >= 2 and Game.crew.list.size() < Crew.MOST: _partner = Game.crew.partner(UNIFORM)
	Game.jobs.state = "active"
	Game.jobs.job = { "kind": "beat", "owner": self, "title": "On patrol", "who": "scanner", "steps": [], "i": 0, "time": 0.0, "limit": INF, "reward": 0 }
	Bus.banner.emit(t("On patrol"), note(), "")
	return true
func end() -> void:
	if not on: return
	_stop()
	if Game.jobs.job.get("kind", "") == "beat": Game.jobs._end()
	Bus.banner.emit(t("End of shift"), t("%d cases, %s") % [_count, Game.money_text(_sum)], "good" if _count else "")
	Game.save.due = true
## Jobs.fail: the shift ended without being asked.
func lost() -> void: _stop()
func _stop() -> void:
	on = false
	_drop()
	for u in _off: Game.classic.others.erase(u)
	_off.clear()
	_dress(_civvies if _civvies >= 0 else Places.JACKETS[0]); _civvies = -1
	if Game.player.car: Game.player.car.siren = false
	if _partner: Game.crew.dismiss(_partner); _partner = ""
func clear() -> void: on = false; kind = ""; one = null; _foes.clear(); _off.clear(); _run = null; _asked = {}
func _drop() -> void:
	if one: Game.classic.others.erase(one); one = null
	for u in _foes: Game.classic.others.erase(u)
	_foes.clear(); _run = null; _at = {}; kind = ""; phase = ""
	if _asked and is_same(_asked, Game.story.asking): Game.story.asking = {}
	_asked = {}
func _dress(c: int) -> void:
	Game.places.jacket = c
	Game.player.ped.shirt_hex = c
	Game.view.set_jacket(c)
func _car_at(q: Dictionary) -> void:
	var c := Game.new_car("car", q.x, q.y, q.h, 0.0, 0xeef0f2, -8700 - randi() % 90)
	c.police = true; c.hp = Classic.POLICE_HP; c.lights_off = true; c.loose = true
	var l := Game.jobs.near_lane(q.x, q.y, 60.0)
	var yaw: float = l.yaw if l else 0.0
	for r: float in [3.0, 4.5, 6.0, 8.0, 11.0, 15.0]:
		for a in 12:
			var at := Vector2(q.x, q.y) + Vector2.from_angle(a * TAU / 12.0) * r
			var h := Game.map.height(at.x, at.y, q.h, 1.2)
			if is_nan(h) or Game.map.car_blocked(at.x, at.y, yaw, c.L + 0.6, c.W + 0.6, h, 1e6) or not Game.map.nav_free(at.x, at.y) or not Game.boxes_near(at.x, at.y, 4.5, null).is_empty(): continue
			c.place(at.x, at.y, h, yaw); Game.parked.add(c); return
	if l: c.place(l.x, l.y, l.h, yaw); Game.parked.add(c)

# ---------- right and wrong ----------
## What would be a crime for anyone else (Classic.crime). True: it stays without heat.
func crime(what: String, x: float, y: float) -> bool:
	if not on: return false
	match what:
		"shot", "ram", "wreck", "brawl", "carjack": return true
		"knockdown":
			if (one and one.side_of == "suspect" and one not in Game.classic.others) or Game.now - _down_at < 0.1: return true      # the suspect: judged in _thief
			_strike("Someone was hurt who had nothing to do with it."); return true
		"police":
			end(); sworn = false; merit = 0
			Bus.banner.emit(t("Fired"), t("Colleagues. You shot at colleagues"), "bad")
			return false
	_strike("That is not in the handbook. We looked."); return true
var _down_at := -9.0
func _strike(text: String) -> void:
	if Game.now - _late < 3.0: return
	_late = Game.now
	strikes += 1; merit = maxi(0, merit - RULES.complaint)
	Bus.say("scanner", t(text) + " " + t("Complaint %d of %d.") % [strikes, STRIKES], true)
	Game.sound.ui("bad", -8.0)
	if strikes < STRIKES: return
	end(); sworn = false; merit = merit / 2
	Bus.banner.emit(t("Suspended"), t("Badge on the table. The station may take you back"), "bad")
func _done(n: int, pay: int, text: String, banner := "Case closed") -> void:
	var before := rank()
	merit = maxi(0, merit + n); cases += 1; _count += 1
	var sum := roundi(pay * (1.0 + RULES.row * before) / 10.0) * 10
	Game.money += sum; _sum += sum
	Bus.banner.emit(t(banner) + "  +" + Game.money_text(sum), text + " · " + (t("%+d merits") % n), "good" if n > 0 else "")
	Game.sound.ui("good" if n > 0 else "click", -6.0)
	Game.feats.note("service"); Game.save.due = true
	_drop(); _wait = randf_range(9.0, 18.0)
	if rank() > before:
		Game.story.earn("nightshift", 1)
		Bus.say("scanner", t("You are %s now.") % title() + " " + t(RANKS[rank()][1]))
		if rank() >= 2: Game.feats.note("cop")
func _lose(text: String) -> void:
	Bus.note.emit(t(text)); _drop(); _wait = randf_range(8.0, 14.0)

# ---------- calls ----------
func next(want := "") -> bool:
	_drop()
	var kinds: Array[String] = ["stop", "stop", "stop", "thief", "wanted"]
	if rank() >= 1: kinds.append_array(["armed", "wanted"] as Array[String])
	if want == "": want = kinds[randi() % kinds.size()]
	if want == _last and want != "stop": want = "stop"
	_last = want; _t = 0.0; _tail = 0.0
	var ok := false
	match want:
		"stop": ok = _speeder()
		"wanted": ok = _wanted()
		"thief": ok = _theft()
		"armed": ok = _robbery()
	if ok: kind = want; Game.sound.ui("title", -12.0)
	else: _drop()
	return ok
func _speeder() -> bool:
	var p := Game.player
	if Game.traffic == null: return false
	var some: Array[CarBody] = []
	for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 170.0):
		if c.type in ["car", "van"] and not c.rail and not c.police and not c.ambulance and c.service == 0 and Vector2(c.x - p.x, c.y - p.y).length() > 25.0 and Game.map.nav_free(c.x, c.y): some.append(c)
	if some.is_empty(): return false
	var c := some[randi() % some.size()]
	Game.traffic.remove_vehicle(c)
	_driver(c, 13.5)
	_tale = randi() % TALES.size(); phase = "follow"
	var limit := maxf(30.0, Game.map.speed_limit(c.x, c.y))
	_over = roundi(limit) + randi_range(18, 55)
	Bus.say("scanner", Lang.vehicle(t("A {car} at %d in a %d zone, {at}. Pull it over.") % [_over, roundi(limit)], c.color, c.type).replace("{at}", Game.jobs.on(c.x, c.y)), true)
	return true
func _driver(c: CarBody, pace: float) -> void:
	c.hp = Classic.max_hp(c); c.used = true
	one = Classic.Unit.new()
	one.car = c; one.side_of = "target"; one.pace = pace
	one.driver = PlayerBody.new(Game.map, c.x, c.y, c.yaw)
	one.driver.enter(c); one.driver.crash = Game.crash
	one.to = Game.story._flee(c)
	Game.classic.others.append(one)
func _wanted() -> bool:
	var p := Game.player
	for i in 30:
		var q := Game.jobs._pick(Game.jobs.lanes(), p.x, p.y, 90.0, 220.0)
		if q.is_empty() or not Game.map.nav_free(q.x, q.y) or not Game.boxes_near(q.x, q.y, 5.0, null).is_empty(): continue
		_driver(Game.new_car("car", q.x, q.y, q.h, q.yaw, Game.CAR_COLORS[randi() % Game.CAR_COLORS.size()], -8800 - randi() % 90), 0.0)
		_flight(); phase = "chase"
		Bus.say("scanner", Lang.vehicle(t("Wanted driver in a {car}. Push it off the road or shoot it to pieces."), one.car.color, one.car.type), true)
		return true
	return false
func _flight() -> void: one.pace = minf(19.0, 14.5 + rank() * 0.9); one.halt = false; one.to = Game.story._flee(one.car)
## A shop, or any corner of a city without shops.
func _shop(d0: float, d1: float) -> Dictionary:
	var p := Game.player
	var some := Game.places.list.filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return q.kind in ROBBED and d > d0 and d < d1 and not Game.holdup.closed(q))
	return some[randi() % some.size()] if some else Game.jobs._pick(Game.jobs._walks, p.x, p.y, d0, d1)
func _theft() -> bool:
	var q := _shop(35.0, 170.0)
	if q.is_empty(): return false
	_suspect(q.x, q.y, q.h); phase = "run"
	Bus.say("scanner", t("Shoplifter on foot, {at}, with more than fits under a coat. Catch them. In one piece.").replace("{at}", Game.jobs.on(q.x, q.y)), true)
	return true
func _suspect(x: float, y: float, h: float) -> void:
	one = Game.witness.person(null, Vector3(x, y, h), randf() * TAU)
	one.side_of = "suspect"; one.hp = 2
	_run = Witness.Person.new(); _run.unit = one
func _robbery() -> bool:
	var q := _shop(50.0, 260.0)
	if q.is_empty(): return false
	_at = q; phase = "armed"
	var guns: Array = ["pistol", "bat", "pistol"] if rank() < 3 else ["smg", "pistol", "shotgun"]
	for i in 2 + mini(3, rank()):
		var at := Vector2(q.x, q.y) + Vector2.from_angle(randf() * TAU) * randf_range(0.6, 3.0)
		if Game.map.blocked(at.x, at.y, q.h) or Game.map.near_lane(at.x, at.y, 1.2, false) >= 0: at = Vector2(q.x, q.y)
		_foes.append(Game.classic.add_gang("robbers", at.x, at.y, q.h, 0x2a2c30, guns[i % guns.size()]))
	Bus.say("scanner", t("Robbery {at}, %d of them, armed. They will not come quietly.").replace("{at}", Game.jobs.on(q.x, q.y)) % _foes.size(), true)
	return true

# ---------- frame ----------
func siren() -> bool:
	var c := Game.player.car
	if not on or c == null or not c.police: return false
	c.siren = not c.siren
	return true
func update(dt: float) -> void:
	for u in _off.duplicate():
		if u not in Game.classic.others: _off.erase(u); continue
		if Vector2(u.car.x - Game.player.x, u.car.y - Game.player.y).length() > 110.0: Game.classic.others.erase(u); _off.erase(u)
		elif Vector2(u.car.x, u.car.y).distance_to(u.to) < 14.0: u.to = Game.story._flee(u.car)
	if not on: return
	if Game.jobs.job.get("kind", "") != "beat": _stop(); return
	var p := Game.player
	if kind == "":
		_wait -= dt
		if _wait <= 0.0 and not p.aloft and not Game.below.on() and not next(): _wait = 5.0
		return
	_t += dt
	match phase:
		"follow", "pull": _follow(dt)
		"window": _window()
		"chase": _chase(dt)
		"run": _thief(dt)
		"armed":
			_foes = _foes.filter(func(u: Classic.Unit) -> bool: return u in Game.classic.others)
			if _foes.is_empty(): _done(CASES.robbery.merit, CASES.robbery.pay, t("The robbers"), "Robbery stopped")
			elif Vector2(_at.x - p.x, _at.y - p.y).length() > 420.0 or _t > 240.0: _lose("They got away.")
func _gone(c: CarBody, dt: float) -> bool:
	_tail = _tail + dt if Vector2(c.x - Game.player.x, c.y - Game.player.y).length() > LOST else 0.0
	if _tail < 14.0: return false
	_lose("They got away."); return true
func _follow(dt: float) -> void:
	var p := Game.player
	var c := one.car
	if one not in Game.classic.others or c.wreck: one = null; _strike("You were asked to stop it. Not like that."); _drop(); _wait = 10.0; return
	if _gone(c, dt): return
	var here := Vector2(c.x, c.y)
	if phase == "follow":
		if here.distance_to(one.to) < 14.0: one.to = Game.story._flee(c)
		var close := p.car != null and p.car.police and p.car.siren and here.distance_to(Vector2(p.x, p.y)) < PULL
		_late_on = _late_on + dt if close else 0.0
		if _late_on < 1.6: return
		_late_on = 0.0
		# Whoever has something to hide sometimes prefers to leave.
		if randf() < (0.5 if TALES[_tale][2] in ["search", "keys"] else 0.1): _bolt(); return
		phase = "pull"; _t = 0.0
		var side := -1.0 if not Game.left_hand else 1.0
		one.pace = 6.0; one.to = here + Vector2.from_angle(c.yaw) * 16.0 + Vector2.from_angle(c.yaw + PI / 2) * side * 1.8
		return
	if here.distance_to(one.to) < 6.5 or _t > 4.0: one.halt = true
	if one.halt and absf(c.v) < 0.5 and one.driver.speed() < 0.6: phase = "window"; Bus.note.emit(t("They stopped. Get out and go to the window."))
var _late_on := 0.0
func _bolt() -> void:
	kind = "wanted"; phase = "chase"; _t = 0.0; _flight()
	_shout = randi() % SHOUTS.size()
	Bus.say("scanner", "It does not stop. Now it is a chase. Everybody likes those.", true)
func _window() -> void:
	var p := Game.player
	var c := one.car
	if one not in Game.classic.others or c.wreck: one = null; _strike("You were asked to stop it. Not like that."); _drop(); _wait = 10.0; return
	var d := c.distance_to_point(p.x, p.y)
	if d > 60.0: _tail += 1.0; if _tail > 300.0: _send_on(); _lose("They waited. Then they left.")
	var near := p.mode == PlayerBody.FOOT and d < 1.7
	if _asked and not is_same(_asked, Game.story.asking): _asked = {}; _hush = Game.now
	if not near:
		if _asked: Game.story.asking = {}; _asked = {}
		return
	if _asked or Game.story.asking or Game.now - _hush < 0.4: return
	var q := TALES[_tale]
	var o := OPTIONS.keys()
	Game.story.ask(t("%d too fast. What now?") % (_over - roundi(maxf(30.0, Game.map.speed_limit(c.x, c.y)))), o.map(func(k: String) -> String: return OPTIONS[k]), func(i: int) -> void: _judge(o[i]))
	Game.story.asking.sub = "\"%s\"\n%s" % [t(q[0]), t(q[1])]
	Game.story.asking.ring = true
	_asked = Game.story.asking
var _hush := -9.0
func _judge(what: String) -> void:
	_asked = {}
	if one == null or phase != "window": return
	var right: String = TALES[_tale][2]
	var c := one.car
	if what == right:
		if right == "search" and randf() < 0.55:
			# What they find makes the driver run.
			_walk_out(); kind = "thief"; phase = "run"; _t = 0.0
			Bus.say("scanner", "Found something. And there goes the driver. After them.", true)
			return
		if right in ["keys", "search"]: _leave_car()
		else: _send_on()
		var text := t(RIGHT[right])
		_done(CASES.stop.merit if right != "let" else CASES.let_go.merit, CASES.stop.pay if right != "let" else CASES.let_go.pay, t("Traffic stop")); Bus.say("self", text)
		return
	if what == "keys": _leave_car()
	else: _send_on()
	_done(CASES.wrong.merit, CASES.wrong.pay, t("Traffic stop")); Bus.say("self", t(WRONG[what]))
	if c and what == "let" and right in ["search", "keys"]: Game.news.note("ram")
func _send_on() -> void:
	if one == null: return
	one.halt = false; one.pace = 9.0; one.to = Game.story._flee(one.car)
	_off.append(one); one = null
## The car stays where it is, the driver gets out.
func _leave_car() -> void:
	var u := one
	_walk_out()
	if one: Game.witness.people.append(_run); Game.witness._give_up(_run); one.side_of = "civil"
	one = null; _run = null
	u.car.loose = true
func _walk_out() -> void:
	var c := one.car
	Game.classic.others.erase(one); one = null
	c.loose = true; c.lights_off = true; c.v = 0.0; c.siren = false
	if not c.wreck: Game.parked.add(c)
	var at := Vector3(c.x, c.y, c.h)
	for s: float in [1.0, -1.0]:
		var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw + PI / 2 * s) * (c.W / 2 + 0.7)
		if not Game.map.blocked(q.x, q.y, c.h): at = Vector3(q.x, q.y, c.h); break
	_suspect(at.x, at.y, at.z)
	Game.sound.play("door_open", c.x, c.y, c.h + 1.0, -5.0)
func _chase(dt: float) -> void:
	var p := Game.player
	var c := one.car
	if one not in Game.classic.others or c.wreck: one = null; _done(CASES.wreck.merit, CASES.wreck.pay, t("There is a lot of paperwork in a wreck"), "Wanted driver stopped"); return
	if _gone(c, dt): return
	if Vector2(c.x, c.y).distance_to(one.to) < 14.0: one.to = Game.story._flee(c)
	var close := p.mode == PlayerBody.CAR and Vector2(c.x - p.x, c.y - p.y).length() < 9.0
	_boxed = _boxed + dt if close and one.driver.speed() < 1.5 else 0.0
	if Classic.hp_of(c) > Classic.max_hp(c) * 0.4 and _boxed < 2.5: return
	_boxed = 0.0
	# Out of the car. Some have had enough, some have legs.
	_walk_out()
	if randf() < 0.5: kind = "thief"; phase = "run"; _t = 0.0; Bus.note.emit(t("Now on foot."))
	else: _cuff(CASES.chase.merit, CASES.chase.pay)
var _boxed := 0.0
func _thief(dt: float) -> void:
	var p := Game.player
	var me := Vector2(p.x, p.y)
	if one not in Game.classic.others:
		# Down. Fists and the bat are how it is done here, the rest is not.
		one = null; _down_at = Game.now
		if p.mode == PlayerBody.FOOT and Weapons.LIST[Game.weapons.current].kind == "melee": _done(CASES.rough.merit, CASES.rough.pay, t("A bit rough"), "Arrested")
		else: _strike("They were unarmed. You were not."); _drop(); _wait = 10.0
		return
	var o := one.officer
	var d := Vector2(o.x, o.y).distance_to(me)
	if d < 1.5 and p.mode == PlayerBody.FOOT and absf(o.h - p.h) < 1.6: _cuff(CASES.foot.merit, CASES.foot.pay); return
	if d > 180.0 or _t > 150.0: _lose("They got away."); return
	# They run out of breath.
	Game.witness._flee(_run, me, dt, 5.6 if _t < 9.0 else 4.2)
	if d > 70.0: o.state = 1; o.pace = 0.0
func _cuff(n: int, pay: int) -> void:
	var q := _run
	one.side_of = "civil"
	one = null; _run = null
	q.role = "caught"; q.t = 0.0
	Game.witness.people.append(q)
	Game.sound.play("hit_metal", q.unit.officer.x, q.unit.officer.y, q.unit.officer.h + 1.0, -10.0, 1.6)
	_done(n, pay, t("Alive, and with all their teeth"), "Arrested")
## Whether partners may shoot at this car: not at someone who only drove too fast.
func hot(u: Classic.Unit) -> bool: return not on or u in _foes or u == one and phase == "chase"
func target() -> Dictionary:
	var out := { "x": Game.player.x, "y": Game.player.y, "h": Game.player.h, "color": COLOR, "label": t("On patrol") + " · " + note(), "booth": false }
	match phase:
		"follow", "pull", "chase", "window":
			if one == null: out.hidden = true; return out
			out.x = one.car.x; out.y = one.car.y; out.h = one.car.h
			var c := Game.player.car
			out.label = t("Stop the wanted driver") if phase == "chase" else t("Go to the driver's window") if phase == "window" else Lang.vehicle(t("Get behind the {car}, siren on") if c and c.police and c.siren else t("Get behind the {car}. The horn switches the siren"), one.car.color, one.car.type)
		"run":
			if one == null or one.officer == null: out.hidden = true; return out
			out.x = one.officer.x; out.y = one.officer.y; out.h = one.officer.h; out.label = t("Catch them on foot")
		"armed":
			out.x = _at.x; out.y = _at.y; out.h = _at.h; out.label = t("Stop the robbery") + " · " + t("%d left") % _foes.size()
			var best := INF
			for u in _foes:
				var d := Vector2(u.officer.x - Game.player.x, u.officer.y - Game.player.y).length()
				if d < best: best = d; out.x = u.officer.x; out.y = u.officer.y; out.h = u.officer.h
		_: out.hidden = true
	return out

## What people shout who would rather not be caught.
const SHOUTS: Array[String] = ["It wasn't me!", "I have a very good lawyer!", "You never saw me!", "My mother is a judge!", "This is a misunderstanding!", "I was holding it for a friend!", "I am jogging!", "Not again!"]
var _shout := 0
## Signs over whoever the officer deals with: the car, its speed and the limit; what a thief calls out.
func tags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not on or one == null or _asked: return out
	if phase in ["follow", "pull", "chase", "window"] and one.car:
		var c := one.car
		var lines: Array[String] = [Lang.vehicle("{Car}" if Lang.german() else "{car}", c.color, c.type).to_upper()]
		var limit := roundi(maxf(30.0, Game.map.speed_limit(c.x, c.y)))
		if phase == "chase": lines.append(t("Wanted")); lines.append("%d km/h" % roundi(one.driver.speed() * 3.6))
		elif phase == "window": lines.append(t("Stopped"))
		else: lines.append(t("Measured %d, allowed %d") % [_over, limit]); lines.append("%d km/h" % roundi(one.driver.speed() * 3.6))
		out.append({ "pos": Vector3(c.x, c.y, c.h + c.H + 0.4), "lines": lines, "color": Color("ff6a4a") if phase == "chase" else Grit.AMBER })
	elif phase == "run" and one.officer:
		var o := one.officer
		out.append({ "pos": Vector3(o.x, o.y, o.h + 2.0), "lines": [t(SHOUTS[(_shout + int(_t / 6.0)) % SHOUTS.size()])], "color": Grit.AMBER, "shout": fposmod(_t, 6.0) < 2.6 })
		if not out[0].shout: out[0].lines = [t("Suspect"), "%d m" % roundi(Vector2(o.x - Game.player.x, o.y - Game.player.y).length())]
	return out

func capture() -> Dictionary: return { "sworn": sworn, "merit": merit, "cases": cases, "favour": _favour, "civvies": _civvies }
func restore(s: Dictionary) -> void:
	sworn = s.get("sworn", false); merit = int(s.get("merit", 0)); cases = int(s.get("cases", 0)); _favour = int(s.get("favour", -1))
	# Saved in the middle of a shift: that one is over.
	if int(s.get("civvies", -1)) >= 0: _dress(int(s.civvies))
