class_name Together
extends RefCounted
## Jobs for a squad. The leader's machine runs them and decides; the others get the step, the places
## and the clock, and say what they did. For the rest of the game it is a job like any other: this is
## its `owner` (Jobs). The jobs are data; what the fields mean stands at JOBS.

## who: how many it is for. pay: for each of them. steps, one after the other:
##   gather  everybody at one place (car: in a vehicle, van: each in a van of their own)
##   split   several tasks at once, for different people: van (bring one there), gang (take it from them), look (be there)
##   switch  one place for each, "use" on all of them within `sync` seconds
##   vault   hold a place; pays by the second. Nobody at the door: the police hear of it sooner
##   chase   an armoured van that does not stop by itself
##   away    lose the police, all of them
## near: how far away the place is; from: "bank" or "" (somewhere). secs: a limit. heat: what they are wanted for.
const JOBS := {
	"bank": { "name": "The bank", "who": [2, 4], "pay": 2500, "what": "A van, a tool, two switches, one vault. Somebody has to watch the door.",
		"steps": [
			{ "type": "split", "text": "Get ready", "tasks": [{ "do": "van", "text": "Fetch a van and bring it here" }, { "do": "gang", "n": 3, "faction": "nightshift", "text": "Take the thermal lance off the Night Shift" }, { "do": "look", "text": "Look at the bank's cameras", "from": "bank", "extra": true }], "near": [90, 260] },
			{ "type": "gather", "text": "Everybody to the bank", "from": "bank", "r": 14.0 },
			{ "type": "switch", "text": "Both switches at once", "n": 2, "sync": 3.0, "from": "bank", "near": [5, 13] },
			{ "type": "vault", "text": "Fill the bags", "from": "bank", "secs": 55.0, "heat": 3.6 },
			{ "type": "gather", "text": "Out. All into vehicles", "from": "bank", "car": true, "r": 60.0 },
			{ "type": "away", "text": "Lose the police, all of you" },
			{ "type": "gather", "text": "Divide it up", "near": [150, 340], "r": 10.0 }] },
	"corners": { "name": "Four corners", "who": [2, 4], "pay": 900, "what": "One switch each, in different parts of the city, within ten seconds.",
		"steps": [{ "type": "switch", "text": "Everybody to a switch, then all at once", "n": 0, "sync": 10.0, "near": [160, 420], "secs": 420.0 }, { "type": "gather", "text": "Come together", "near": [60, 200], "r": 10.0 }] },
	"moving": { "name": "Moving house", "who": [2, 4], "pay": 1400, "what": "A van each, through streets where vans are not welcome.",
		"steps": [{ "type": "gather", "text": "Everybody here, each in a van", "near": [80, 220], "r": 18.0, "van": true, "road": true },
			{ "type": "gather", "text": "To the new flat. All of the vans", "near": [350, 800], "r": 18.0, "van": true, "road": true, "secs": 260.0, "gang": 3, "faction": "ring", "heat": 2.2 }, { "type": "away", "text": "Lose the police, all of you" }] },
	"armoured": { "name": "The armoured one", "who": [2, 4], "pay": 1800, "what": "It drives a round. It does not stop. Somebody should suggest it.",
		"steps": [{ "type": "gather", "text": "Meet here, with something fast", "near": [80, 220], "r": 14.0, "car": true, "road": true }, { "type": "chase", "text": "Stop the armoured van", "hp": 700.0, "secs": 300.0 }, { "type": "away", "text": "Lose the police, all of you", "heat": 3.2 }, { "type": "gather", "text": "Divide it up", "near": [120, 300], "r": 10.0 }] },
}
const PER_S := 90                  # at the vault, for each pair of hands
const EACH := 8.0                  # m round the vault
const DOOR := 22.0
enum { OFFER, RUN, WON, LOST, OFF }                  # JOB.state
enum { YES, NO, USED, OUT }                          # DID.what

var s: Session
var id := ""                       # the leader's: which job, else empty
var crew: Array[int] = []          # who takes part, the leader first
var view := {}                     # what the leader said last: { slot, state, title, text, i, n, left, reward, spots }
var _by := -1                      # whose job we are in
var _yes := {}
var _wait := 0.0
var _step := {}
var _i := 0
var _t := 0.0
var _limit := INF
var _sum := 0.0
var _outs := {}
var _used := {}                    # place -> when
var _seen_cams := false
var _units: Array[Classic.Unit] = []
var _told := 0.0
var _at := Vector2.ZERO            # the bank

func _init(session: Session) -> void: s = session
func on() -> bool: return _by >= 0

# ---------- the offer ----------
func bank() -> Dictionary: return Game.places.nearest("bank")
## The leader asks the others.
func offer(which: String) -> void:
	var q: Dictionary = JOBS[which]
	var n := s.squad.mates().size() + 1
	if not s.squad.leader(): Bus.note.emit("The one who leads the squad decides that."); return
	if n < q.who[0]: Bus.note.emit("Not enough people."); return
	if not Game.classic.on or id or on(): return
	if Game.jobs.state == "active": Bus.note.emit("One thing at a time."); return
	if which == "bank" and bank().is_empty(): Bus.note.emit("There is no bank in this city."); return
	id = which; _yes = {}; _wait = 30.0
	crew.assign([s.slot])
	_send(OFFER)
	Bus.note.emit("The others have been asked.")
func _answer(d: Dictionary) -> void:
	if id == "" or on() or not s.squad.with(d.slot): return
	if d.what == YES: crew.append(d.slot)
	_yes[d.slot] = d.what
	if _yes.size() >= s.squad.mates().size(): _wait = minf(_wait, 0.5)
func _begin() -> void:
	if crew.size() < JOBS[id].who[0]: Bus.note.emit("Nobody wants to."); _send(OFF); id = ""; return
	_i = -1; _sum = 0.0; _outs.clear(); _seen_cams = false
	_by = s.slot
	_next()

# ---------- what the leader's machine does ----------
func _next() -> void:
	_clear_units()
	_i += 1
	var q: Dictionary = JOBS[id]
	if _i >= q.steps.size(): _won(); return
	_step = q.steps[_i].duplicate(true)
	_t = 0.0; _used.clear(); _limit = _step.get("secs", INF) if _step.type != "vault" else INF
	_step.spots = [] as Array[Dictionary]
	match _step.type:
		"split":
			for t: Dictionary in _step.tasks:
				var at := _place(t if t.has("from") else _step)
				_step.spots.append({ "x": at.x, "y": at.y, "h": at.z, "text": t.text, "done": 0, "task": t })
				if t.do == "gang": _gang(t.n + crew.size() - 2, t.faction, at)
		"switch":
			for i in (_step.n if _step.n else crew.size()): var at := _place(_step); _step.spots.append({ "x": at.x, "y": at.y, "h": at.z, "text": "Switch", "done": 0 })
		"chase":
			var at := _place({ "near": [90, 200], "road": true })
			var u := Classic.Unit.new()
			u.car = Game.new_car("van", at.x, at.y, at.z, Game.jobs.near_lane(at.x, at.y, 20.0).get("yaw", 0.0), 0x3c4a3a, -6900)
			u.car.hp = _step.hp * (0.6 + 0.2 * crew.size()); u.car.used = true
			u.driver = PlayerBody.new(Game.map, at.x, at.y, u.car.yaw); u.driver.enter(u.car); u.driver.crash = Game.crash
			u.side_of = "target"; u.to = Game.story._flee(u.car); u.pace = 13.0
			Game.classic.others.append(u); _units.append(u)
			_step.spots.append({ "x": at.x, "y": at.y, "h": at.z, "text": "The armoured van", "done": 0 })
		_:
			var at := _place(_step)
			_step.spots.append({ "x": at.x, "y": at.y, "h": at.z, "text": "", "done": 0 })
			if _step.has("gang"): _gang(_step.gang + crew.size(), _step.faction, at)
	if _step.has("heat"):
		var heat: float = _step.heat
		if id == "bank" and _seen_cams: heat -= 0.8
		Game.classic.heat = maxf(Game.classic.heat, heat); Game.classic.seen = 0.0
	_send(RUN)
func _place(t: Dictionary) -> Vector3:
	var p := Game.player
	var c := Vector2(p.x, p.y)
	if t.get("from", "") == "bank":
		var b := bank()
		c = Vector2(b.x, b.y)
		if not t.has("near"): return Vector3(b.x, b.y, b.h)
	var near: Array = t.get("near", [80, 200])
	var used: Array = _step.spots
	for i in 12:
		var q := Game.jobs._pick(Game.jobs._lanes if t.get("road", false) or t.get("do", "") == "van" else Game.jobs._walks, c.x, c.y, near[0], near[1])
		if q.is_empty(): break
		if i < 11 and used.any(func(o: Dictionary) -> bool: return Vector2(o.x - q.x, o.y - q.y).length() < near[0] * 0.5): continue
		return Vector3(q.x, q.y, q.h)
	return Jobs.clear_spot(Vector3(c.x + 3.0, c.y, p.h))
func _gang(n: int, faction: String, at: Vector3) -> void:
	for i in mini(n, 8):
		var q := Vector2(at.x, at.y) + Vector2.from_angle(i * 2.4) * (2.5 + i * 0.7)
		var h := Game.map.height(q.x, q.y, at.z, 1.5)
		if is_nan(h) or Game.map.blocked(q.x, q.y, h): q = Vector2(at.x, at.y); h = at.z
		_units.append(Game.classic.add_gang(faction, q.x, q.y, h, ("0x" + str(Story.data.factions[faction].color)).hex_to_int(), ["pistol", "smg", "pistol"][i % 3]))
func _clear_units() -> void:
	for u in _units: Game.classic.others.erase(u)
	_units.clear()
## Everybody who takes part and is not out: { slot, x, y, h, car, down, heat }.
func _people() -> Array[Dictionary]:
	var p := Game.player
	var out: Array[Dictionary] = []
	for n in crew:
		if _outs.has(n): continue
		if n == s.slot: out.append({ "slot": n, "at": Vector2(p.x, p.y), "h": p.h, "car": p.car.type if p.car and (not p.rides or s.squad.riding >= 0) else "", "wheel": p.car != null and not p.rides, "down": Game.classic.frozen(), "heat": Game.classic.level() }); continue
		var q: Others.Peer = s.others.peers.get(n)
		if q == null or q.states.is_empty(): continue
		var c := q.car.type if q.car else ""
		if q.aboard >= 0: c = "car"
		out.append({ "slot": n, "at": Vector2(q.x, q.y), "h": q.h, "car": c, "wheel": q.car != null, "down": q.health <= 0.0, "heat": q.heat })
	return out
func _lead(dt: float) -> void:
	_t += dt
	var all := _people()
	if all.is_empty(): _lose("Everybody is down."); return
	if _t > _limit: _lose("Out of time."); return
	var spots: Array[Dictionary] = _step.spots
	var near := func(q: Dictionary, o: Dictionary, r: float) -> bool: return not q.down and absf(q.h - o.h) < 6.0 and q.at.distance_to(Vector2(o.x, o.y)) < r
	var done := false
	match _step.type:
		"gather":
			var there := all.filter(func(q: Dictionary) -> bool: return near.call(q, spots[0], _step.r) and (not _step.get("car", false) or q.car != "") and (not _step.get("van", false) or q.car in ["van", "truck"] and q.wheel))
			_step.count = [there.size(), all.size()]
			done = there.size() == all.size()
		"split":
			done = true
			for o in spots:
				if not o.done:
					match o.task.do:
						"van": o.done = int(all.any(func(q: Dictionary) -> bool: return q.car == "van" and near.call(q, o, 8.0)))
						"gang": o.done = int(not _units.any(func(u: Classic.Unit) -> bool: return u in Game.classic.others) and all.any(func(q: Dictionary) -> bool: return near.call(q, o, 5.0)))
						"look": o.done = int(all.any(func(q: Dictionary) -> bool: return near.call(q, o, 14.0))); _seen_cams = _seen_cams or o.done > 0
					if o.done: _send(RUN)
				done = done and (o.done > 0 or o.task.get("extra", false))
		"switch":
			for i in spots.size(): spots[i].done = int(_t - _used.get(i, -99.0) < _step.sync)
			done = spots.all(func(o: Dictionary) -> bool: return o.done > 0)
		"vault":
			var hands := all.filter(func(q: Dictionary) -> bool: return near.call(q, spots[0], EACH)).size()
			var door := all.filter(func(q: Dictionary) -> bool: return near.call(q, spots[0], DOOR)).size() - hands
			if hands: _step.got = _step.get("got", 0.0) + dt; _sum += PER_S * dt * mini(hands, 3)
			_step.count = [hands, door]
			if not door: Game.classic.heat = minf(5.99, Game.classic.heat + dt * 0.03)
			done = _step.get("got", 0.0) >= _step.secs
		"chase":
			var u := _units[0]
			spots[0].x = u.car.x; spots[0].y = u.car.y; spots[0].h = u.car.h
			if u.to.distance_to(Vector2(u.car.x, u.car.y)) < 25.0: u.to = Game.story._flee(u.car)
			done = u.car.wreck or u not in Game.classic.others
		"away": spots[0].text = ""; done = _t > 2.0 and all.all(func(q: Dictionary) -> bool: return q.heat == 0)
	if done: _next(); return
	_told -= dt
	if _told <= 0.0: _told = 0.4; _send(RUN)
## What is shown for a step: the text, and how far they are.
func _text() -> String:
	var t: String = Lang.t(_step.get("text", ""))
	if _step.type == "vault": return "%s · %s · %s" % [t, Game.money_text(roundi(_sum)), Lang.t("vault %d, door %d") % _step.get("count", [0, 0])]
	if _step.has("count"): t += " · %d/%d" % _step.count
	return t
func _send(state: int, reward := 0) -> void:
	var q: Dictionary = JOBS.get(id, {})
	var l: Array[Dictionary] = []
	for o: Dictionary in _step.get("spots", []) if state == RUN and _step.get("type", "") != "away" else []: l.append({ "x": o.x, "y": o.y, "h": o.h, "done": o.done, "text": o.text })
	var d := { "state": state, "title": q.get("name", ""), "text": q.get("what", "") if state == OFFER else _step.get("text", ""), "i": maxi(0, _i), "n": q.get("steps", []).size(), "left": 65535 if _limit == INF else maxi(0, roundi(_limit - _t)), "reward": reward, "spots": l }
	if _step.has("count") and state == RUN: d.text += "|%d|%d|%d" % [_step.count[0], _step.count[1], roundi(_sum) if _step.type == "vault" else -1]
	for m in s.squad.mates(): if state in [OFFER, OFF] or m.slot in crew and not _outs.has(m.slot): var o := d.duplicate(); o.to = m.slot; s.shared.post(Packets.JOB, o)
	if state == RUN and not _outs.has(s.slot): d.slot = s.slot; _show(d)
func _won() -> void:
	var there := crew.filter(func(n: int) -> bool: return not _outs.has(n))
	var each: int = JOBS[id].pay + roundi(_sum / maxi(1, there.size()))
	var out := _outs.duplicate()
	for n: int in crew:
		if n == s.slot: continue
		if not out.has(n): s.shared.post(Packets.JOB, { "to": n, "state": WON, "title": JOBS[id].name, "text": "", "reward": each, "spots": [] })
	_finish(WON if not out.has(s.slot) else LOST, "They divided it up without you.", each)
func _lose(why: String) -> void:
	for n: int in crew: if n != s.slot: s.shared.post(Packets.JOB, { "to": n, "state": LOST, "title": JOBS[id].name, "text": why, "spots": [] })
	_finish(LOST, why, 0)

# ---------- on every machine ----------
func hear(d: Dictionary) -> void:
	if d.kind == Packets.DID:
		if d.what in [YES, NO]: _answer(d)
		elif d.what == USED and _by == s.slot and d.slot in crew: _press(d.n)
		elif d.what == OUT and _by == s.slot and d.slot in crew: _is_out(d.slot)
		return
	if not s.squad.with(d.slot): return
	match d.state:
		OFFER:
			if Game.jobs.state == "active" or on() or not Game.classic.on or Game.story.asking: _did(d.slot, NO); return
			Game.story.ask(Lang.t("%s has work: %s") % [s.name_of(d.slot), Lang.t(d.title)], ["Count me in", "Not today"], func(i: int) -> void: _did(d.slot, YES if i == 0 else NO))
			Game.story.asking.sub = Lang.t(d.text); Game.story.asking.leave = 1
			_asking = Game.story.asking
		OFF: _stop_asking()
		RUN: if _by == d.slot or _by < 0: _show(d)
		WON, LOST: if _by == d.slot: _finish(d.state, d.text, mini(d.reward, 100000))
var _asking := {}
func _stop_asking() -> void:
	if _asking and is_same(Game.story.asking, _asking): Game.story.asking = {}
	_asking = {}
func _did(to: int, what: int, n := 0) -> void: s.shared.post(Packets.DID, { "to": to, "what": what, "n": n })
func _show(d: Dictionary) -> void:
	var j := Game.jobs
	if _by < 0 and j.state == "active": return
	_stop_asking()
	_by = d.slot
	var old: int = view.get("i", -1)
	view = d
	if j.job.get("owner") != self:
		var steps := []
		for i: int in d.n: steps.append({})
		j.job = { "kind": "together", "owner": self, "title": d.title, "who": "self", "steps": steps, "i": 0, "time": 0.0, "limit": INF, "reward": 0 }
		j.state = "active"
		Bus.banner.emit(d.title, Lang.t("All together"), "")
	j.job.i = clampi(d.i, 0, maxi(0, j.job.steps.size() - 1))
	j.job.limit = j.job.time + d.left if d.left < 65535 else INF
	if old >= 0 and old != d.i: Game.sound.ui("click", -4.0); Bus.note.emit(d.text.get_slice("|", 0))
func _finish(state: int, why: String, money: int) -> void:
	_clear_units()
	id = ""; crew.clear(); _by = -1; view = {}; _step = {}
	if state == WON:
		Game.money += money; Game.feats.note("mission")
		Bus.banner.emit("Job done", "+" + Game.money_text(money), "good")
	else: Bus.banner.emit("Mission failed", Lang.t(why), "bad")
	if Game.jobs.job.get("owner") == self: Game.jobs._end()
	Game.save.due = true
func update(dt: float) -> void:
	if id and not on():
		_wait -= dt
		if _wait <= 0.0: _begin()
		return
	if _by < 0: return
	if _by == s.slot and s.squad.mates().is_empty(): _finish(LOST, "The squad has broken up.", 0); return
	if _by == s.slot: _lead(dt); return
	# Who called it is gone, or we are no longer with them.
	if not s.squad.with(_by): _finish(LOST, "The squad has broken up.", 0)
## Jobs asks where to go: the nearest place that is still open.
func target() -> Dictionary:
	var p := Game.player
	var best := {}
	var d := INF
	for o: Dictionary in view.get("spots", []):
		var e := Vector2(o.x - p.x, o.y - p.y).length() + (1e5 if o.done else 0.0)
		if e < d: d = e; best = o
	var text: String = view.get("text", "")
	var label := Lang.t(text.get_slice("|", 0))
	if "|" in text:
		var a := text.get_slice("|", 1); var b := text.get_slice("|", 2); var sum := int(text.get_slice("|", 3))
		label += " · %s/%s" % [a, b] if sum < 0 else " · %s · %s" % [Game.money_text(sum), Lang.t("vault %d, door %d") % [int(a), int(b)]]
	if best.is_empty(): return { "x": p.x, "y": p.y, "h": p.h, "label": label, "color": Jobs.DROP, "booth": false, "hidden": true }
	if best.text: label += " · " + Lang.t(best.text)
	return { "x": best.x, "y": best.y, "h": best.h, "label": label, "color": Jobs.CHECK if best.done else Jobs.DROP, "booth": false }
## Jobs says it is over for us. The others go on.
func lost() -> void: pass
## "Use" at a switch. False: there is none here.
func use() -> bool:
	if _by < 0 or Game.player.mode != PlayerBody.FOOT: return false
	var spots: Array = view.get("spots", [])
	for i in spots.size():
		if spots[i].text != "Switch" or Vector2(spots[i].x - Game.player.x, spots[i].y - Game.player.y).length() > 3.0: continue
		Game.sound.play("click", Game.player.x, Game.player.y, Game.player.h + 1.0, 0.0)
		if _by == s.slot: _press(i)
		else: _did(_by, USED, i)
		return true
	return false
func _press(i: int) -> void:
	if _step.get("type", "") == "switch" and i < _step.spots.size(): _used[i] = _t; _send(RUN)
## The session is over: nobody is told.
func stop_all() -> void:
	_stop_asking(); _clear_units()
	if Game.jobs.job.get("owner") == self: Game.jobs._end()
	id = ""; _by = -1
## Someone was put down or arrested: the share is gone, the others go on.
func news(slot: int) -> void: if _by == s.slot and slot in crew: _is_out(slot)
func _is_out(slot: int) -> void:
	# While they still prepare nobody is out: they come back from the hospital.
	if _step.get("type", "") in ["split", "gather"] and _i == 0: return
	if _outs.has(slot): return
	_outs[slot] = true
	if slot != s.slot: s.shared.post(Packets.JOB, { "to": slot, "state": LOST, "title": JOBS[id].name, "text": "The others go on without you.", "spots": [] })
	else:
		Bus.note.emit("The others go on without you.")
		if Game.jobs.job.get("owner") == self: Game.jobs._end()
	if crew.all(func(n: int) -> bool: return _outs.has(n)): _lose("Everybody is down.")
func stop() -> void:
	if _by == s.slot: _lose("Called off.")
	elif _by >= 0: _did(_by, OUT); _finish(LOST, "Called off.", 0)
