class_name Shared
extends RefCounted
## What happens in a city with several players, beyond where they are: the traffic of the host as the
## guests see it, what everyone brings along (police, gangs, medics), shots, blasts, falls, things that
## break. Each has one owner; everybody else is told. docs/multiplayer-plan.md, sections 2 and 3.

const RADIUS := 250.0              # m of traffic round each guest
const FEED := 0.1                  # s between two packets about traffic
const REACH := 220.0               # m from which a shot or a blow is believed
const LASTS := 120.0               # s for which a place is kept for whoever was cut off
enum { PLAYER, OFFICER, VEHICLE, HOLD }                       # HARM.what; HOLD: arrested along with the driver
enum { BOOM, STAR, PRESENT }                                  # BLAST.how

const HORNS: Array[String] = ["car", "bicycle", "tram", "truck"]

var s: Session
var ghosts: Object                 # OsmGhosts: what the others bring along
var cars: Array[CarBody] = []      # of it, this frame
var peds: Array[PedBody] = []
var rule := "friendly"             # or "open": players can hurt each other
var kept := {}                     # host: Steam's number -> what a guest had here; part of the saved world
var _feeds := {}                   # slot -> OsmFeed
var _mine: Object                  # OsmFeed
var _tick := 0.0
var _keep := 4.0
var _sweep := 0.5
var _echo := false                 # what happens now was told by someone else
var _ours := {}                    # numbers of the vehicles we put somewhere
var _holds := {}                   # host: number of a vehicle -> slot of who drives it
var _levers := {}                  # host: slot -> train
var _lever_at := 0.0
var _late := {}                    # vehicle -> when its last damage was told

## The libraries of an older copy do not know how to share a city.
static func able() -> bool: return ClassDB.class_exists("OsmFeed")

func _init(session: Session) -> void:
	s = session
	ghosts = ClassDB.instantiate("OsmGhosts"); _mine = ClassDB.instantiate("OsmFeed")
## The city is there: the host begins to write down what its scripts take out of the traffic, the guest shows the host's.
func begin() -> void:
	if Game.traffic == null: return
	if s.host: kept = Game.save.guests
	else: Game.traffic.set_mirror(true)
	Game.traffic.set_note(true)
func finish() -> void:
	ghosts.drop(-1); cars.clear(); peds.clear()
	if Game.traffic and Game.running:
		Game.traffic.set_note(false)
		if s.host: Game.traffic.set_others(PackedFloat64Array())
func leave(slot: int) -> void:
	ghosts.drop(slot); _feeds.erase(slot)
	if _levers.has(slot): Game.traffic.drive_train(_levers[slot], false, 0.0, 0, false); _levers.erase(slot)
	for n: int in _holds.keys(): if _holds[n] == slot: _holds.erase(n)

# ---------- telling ----------
## to < 0: everybody.
func post(kind: int, d: Dictionary, sure := true) -> void:
	d.slot = s.slot
	if not s.host: s._tell(kind, d, sure)
	elif d.has("to") and not d.to is Array: s.to_slot(d.to, Packets.write(kind, d), sure)
	else: s._spread(Packets.write(kind, d), sure)

func update(dt: float) -> void:
	ghosts.step(dt)
	cars.assign(ghosts.cars()); peds.assign(ghosts.peds())
	s.others.arms()
	if Game.traffic: for o: Dictionary in Game.traffic.orders(): _order(o)
	_tick -= dt
	if _tick <= 0.0:
		_tick = maxf(_tick + FEED, 0.0)
		_entourage()
		if s.host: _city()
	_sweep -= dt
	if _sweep <= 0.0: _sweep = 0.7; _look_round(); _derailed()
	_keep -= dt
	if _keep <= 0.0 and not s.host: _keep = 5.0; s._tell(Packets.KEEP, mine())
func _city() -> void:
	if Game.traffic == null: return
	var round_ := PackedFloat64Array()
	for g: Session.Guest in s.guests.values():
		if not g.here: continue
		var q := s.others.peer(g.slot)
		if q.states.is_empty(): continue
		round_.append_array([q.x, q.y, RADIUS, 95.0])
		if not _feeds.has(g.slot): _feeds[g.slot] = ClassDB.instantiate("OsmFeed")
		for b: PackedByteArray in _feeds[g.slot].traffic(Game.traffic, q.x, q.y, q.h, RADIUS + 15.0): s.wire.send(g.who, Packets.write(Packets.CITY, { "raw": b }), false)
	Game.traffic.set_others(round_)
## Whoever is after us, or with us.
func _entourage() -> void:
	var k := Game.classic
	var c: Array[CarBody] = []
	var o: Array[PedBody] = []
	for u in k.police + k.others:
		if u.car: c.append(u.car)
		if u.officer and not u.officer.is_limp(): o.append(u.officer)
	for m in k.torches: o.append(m.ped)
	if Game.helis.hunter: c.append(Game.helis.hunter.car)
	if Game.trailers.on: c.append(Game.trailers.on)
	if c.is_empty() and o.is_empty(): return
	for b: PackedByteArray in _mine.bodies(c, o, Game.player.x, Game.player.y, Game.player.h): post(Packets.WITH, { "raw": b }, false)

# ---------- the traffic: who takes what out of it ----------
func _order(o: Dictionary) -> void:
	match o.do:
		"vehicle":
			post(Packets.GONE, { "id": o.id, "man": 0 })
			# It stands or slides here now, and is a vehicle like any other.
			for i in range(Game.parked.size() - 1, -1, -1):
				var c := Game.parked.at(i)
				if c.id == o.id and not s._numbers.has(c): _show(c); break
		"ped": post(Packets.GONE, { "id": o.id, "man": 1 })
		"scare": if o.r >= 5.0: post(Packets.SCARE, { "x": o.x, "y": o.y, "r": o.r, "secs": o.secs }, false)
		"turn": post(Packets.LEVER, { "id": o.id, "do": 1 })
		"retire": post(Packets.LEVER, { "id": o.id, "do": 2 })
		"lever":
			if o.hand and s._time - _lever_at < 0.08: return
			_lever_at = s._time
			post(Packets.LEVER, { "id": o.id, "do": 0 if o.hand else 3, "lever": o.lever, "turn": o.turn }, not o.hand)
func honk(c: CarBody) -> void: post(Packets.HORN, { "x": c.x, "y": c.y, "h": c.h, "yaw": c.yaw, "type": 1 if c.type in ["bicycle", "scooter"] else 2 if c.type == "tram" else 3 if c.type in ["bus", "truck", "tank"] else 0 }, false)
func _show(c: CarBody) -> void: s._known(s._next, c); s._next += 1; _ours[s._numbers[c]] = c; s._report(c)
## Vehicles that came to stand somewhere without a driver, or are no longer there.
func _look_round() -> void:
	var n := 0
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if s._numbers.has(c) or c in Game.crash._of: continue
		_show(c); n += 1
		if n > 8: break
	for k: int in _ours.keys():
		var c: CarBody = _ours[k]
		if Game.parked.has(c) or c == Game.player.car or Game.boarding.active and Game.boarding._car == c: continue
		_ours.erase(k)
		if s.changes.has(k) or not s.host: s._publish(Packets.write(Packets.TOOK, { "id": k }), k)
## A parked vehicle was pushed or shot at: the others get to see it once it rests.
func touched(c: CarBody) -> void:
	if s._numbers.has(c) and Game.parked.has(c): s._left[s._numbers[c]] = 0.4
## Host: may they have it? False when somebody else sits in it.
func takes(n: int, slot: int) -> bool:
	var c: CarBody = s._cars.get(n)
	if c and c == Game.player.car or _holds.get(n, slot) != slot: return false
	_holds[n] = slot
	return true
func frees(n: int) -> void: _holds.erase(n)
## The host says that somebody was quicker.
func _denied(d: Dictionary) -> void:
	var p := Game.player
	var c: CarBody = s._cars.get(d.id) if d.what else null
	if not d.what:
		if p.car and p.car.id == d.id: c = p.car
		if Game.boarding.active and Game.boarding._car.id == d.id: c = Game.boarding._car
		for i in Game.parked.size(): if Game.parked.at(i).id == d.id: c = Game.parked.at(i)
	if c == null: return
	if Game.boarding.active and Game.boarding._car == c: Game.boarding.clear()
	if p.car == c and not p.rides: if p.exit(Game.left_hand) == null: p.stand(p.x, p.y, p.h, p.yaw)
	Game.parked.erase(c)
	Bus.note.emit("Somebody was quicker.")

# ---------- shots, blows, falls ----------
## Can we hurt this player at all?
func hurts(slot: int) -> bool: return rule == "open" and not s.squad.with(slot)
## Someone else's helper or hunter: whose. -1: not one of those.
func owner(o: RefCounted) -> int: return ghosts.owner(o) if o else -1
func harm(slot: int, what: int, id: int, dmg: float, power := 0.5, burns := false) -> void:
	var p := Game.player
	post(Packets.HARM, { "to": slot, "what": what, "id": id, "dmg": roundi(dmg), "power": power, "x": p.x, "y": p.y, "burns": burns })
## A vehicle that is not ours was shot at. True: its owner is told.
func damaged(c: CarBody, amount: float, cause: String) -> bool:
	var q := s.others.owner(c)
	var g := owner(c)
	if q == null and g < 0: return false
	if cause != "shot": return true          # blasts and blows they feel themselves
	if _late.size() > 40: _late.clear()
	var had: Array = _late.get(c, [-9.0, 0.0])
	had[1] += amount
	if s._time - had[0] > 0.12:
		if q and hurts(q.slot): harm(q.slot, PLAYER, 0, had[1])
		elif q == null: harm(g, VEHICLE, c.id, had[1])
		had = [s._time, 0.0]
	_late[c] = had
	return true
func shot(gun: int, from: Vector3, to: Array[Vector3]) -> void:
	var l: Array[Dictionary] = []
	for q in to: l.append({ "x": q.x, "y": q.y, "h": q.z })
	post(Packets.SHOT, { "gun": gun, "x": from.x, "y": from.y, "h": from.z, "to": l }, false)
func blast(x: float, y: float, h: float, r: float, dmg: float, how := BOOM) -> void: if not _echo: post(Packets.BLAST, { "x": x, "y": y, "h": h, "r": r, "dmg": roundi(dmg), "how": how })
func fire(x: float, y: float, h: float, r: float, secs: float) -> void: if not _echo: post(Packets.FIRE, { "x": x, "y": y, "h": h, "r": r, "secs": roundi(secs) })
## Someone was thrown off their feet here; everybody works out the fall for themselves.
func fell(o: PedBody, man: bool, u: Vector2, power: float, at_h: float, burns: bool) -> void:
	if _echo: return
	post(Packets.FELL, { "id": o.id, "man": man, "x": o.x, "y": o.y, "h": o.h, "yaw": o.yaw, "ux": u.x, "uy": u.y, "power": power, "at": at_h, "state": o.state, "ride": o.ride, "gait": fmod(o.gait, 6000.0), "shirt": o.shirt, "hex": o.shirt_hex, "size": o.size, "burns": burns })
## Lamps, signs, benches. list: entries of OsmMap.take_fallen().
func broke(list: Array[Dictionary]) -> void:
	var l: Array[Dictionary] = []
	for f in list:
		if f.has("told"): continue
		l.append({ "x": f.x, "y": f.y, "vx": f.get("vx", 0.0), "vy": f.get("vy", 0.0), "speed": f.get("speed", 4.0) })
	if l.is_empty(): return
	for i in range(0, l.size(), 100): post(Packets.BROKE, { "quiet": 0, "list": l.slice(i, i + 100) })
var _told: Array[Vector2] = []      # broken here because others said so
func is_told(f: Dictionary) -> bool:
	for q in _told: if absf(q.x - f.x) < 0.06 and absf(q.y - f.y) < 0.06: _told.erase(q); return true
	return false
## For someone new: all that is broken.
func catch_up(slot: int) -> void:
	var l: Array[Dictionary] = []
	for at: Vector2 in Game.save.poles: l.append({ "x": at.x, "y": at.y })
	for i in range(0, l.size(), 100): s.to_slot(slot, Packets.write(Packets.BROKE, { "slot": 0, "quiet": 1, "list": l.slice(i, i + 100) }))

# ---------- hearing ----------
## d comes from the player d.slot. The host has already passed it on.
func got(d: Dictionary) -> void:
	if not Game.running or not s.ready_: return
	_echo = true
	_hear(d)
	_echo = false
func _hear(d: Dictionary) -> void:
	var p := Game.player
	var k := Game.classic
	match d.kind:
		Packets.CITY: Game.traffic.take(d.raw)
		Packets.WITH: ghosts.take(d.slot, d.raw)
		Packets.GONE: Game.traffic.drop_agent(d.id, d.man > 0)
		Packets.DENY: _denied(d)
		Packets.SCARE: if s.host: Game.traffic.scare(d.x, d.y, minf(d.r, 80.0), minf(d.secs, 20.0))
		Packets.LEVER: if s.host: _lever(d)
		Packets.HORN:
			var c := CarBody.new()
			c.type = Shared.HORNS[mini(d.type, HORNS.size() - 1)]; c.place(d.x, d.y, d.h, d.yaw)
			Game.sound.horn(c)
		Packets.FELL: _fell(d)
		Packets.SHOT:
			var from := Vector3(d.x, d.y, d.h)
			for q: Dictionary in d.to: Game.fx.tracer(from, Vector3(q.x, q.y, q.h))
			Game.fx.flash(d.x, d.y, d.h)
			var gun: Dictionary = Weapons.LIST.values()[mini(d.gun, Weapons.LIST.size() - 1)]
			Game.sound.play(gun.sound, d.x, d.y, d.h, -4.0)
		Packets.BLAST: _blast(d)
		Packets.FIRE:
			Game.weapons.ignite(d.x, d.y, d.h, clampf(d.r, 0.5, 5.0), minf(d.secs, 20.0))
			Game.weapons.fires[-1].theirs = true
		Packets.BROKE: _broke(d)
		Packets.HARM: _harmed(d)
		Packets.NEWS:
			var by := s.name_of(d.by) if d.by != Session.ALL else ""
			s.said.emit(-1, (Lang.t("%s was put down by %s") % [s.name_of(d.slot), by]) if by else Lang.t(["%s was knocked out", "%s was arrested", "%s drowned"][mini(d.what, 2)]) % s.name_of(d.slot), Session.ALL)
			s.together.news(d.slot)
func _lever(d: Dictionary) -> void:
	var t := Game.traffic
	if d.do == 0 or d.do == 3:
		if d.do == 0 and _levers.values().any(func(id: int) -> bool: return id == d.id) and _levers.get(d.slot, 0) != d.id: return
		if d.do == 0: _levers[d.slot] = d.id
		else: _levers.erase(d.slot)
		t.drive_train(d.id, d.do == 0, clampf(d.lever, -1.0, 1.0), clampi(roundi(d.turn), -1, 1), false)
	elif _levers.get(d.slot, 0) != d.id: return
	elif d.do == 1: t.turn_train(d.id)
	else: t.retire_train(d.id); _levers.erase(d.slot)
## A guest at the lever took it off the rails.
func _derailed() -> void:
	for slot: int in _levers.keys():
		var t := Game.traffic.train(_levers[slot])
		if not t.is_empty() and not t.derailed: continue
		if not t.is_empty(): Game.traffic.retire_train(_levers[slot])
		_levers.erase(slot)
func _fell(d: Dictionary) -> void:
	var k := Game.classic
	if d.man: Game.traffic.drop_agent(d.id, true)
	else: ghosts.lose(d.slot, d.id, true)
	if d.size < 0.2 or d.size > 3.0 or Vector2(d.x - Game.player.x, d.y - Game.player.y).length() > 250.0: return
	var o := PedBody.new()
	o.id = d.id; o.size = d.size; o.scale = 1.0; o.state = d.state & 7 if d.state != 3 else 1; o.ride = mini(d.ride, 6); o.gait = d.gait; o.shirt = d.shirt & 7; o.shirt_hex = d.hex
	o.place(d.x, d.y, d.h, d.yaw)
	var u := Vector2(d.ux, d.uy).limit_length(1.0)
	if Settings.get_value("blood") and not d.burns: Game.blood.hit(d.x, d.y, d.h, u.x, u.y, clampf(d.power, 0.0, 3.2), false)
	k._limp(o, u, clampf(d.power, 0.0, 3.2), clampf(d.at, 0.0, 2.0), d.burns > 0)
	Game.sound.play("body", d.x, d.y, d.h + 0.5, -4.0)
## Their bomb: the picture, the noise, and what it does to us and whoever is with us.
func _blast(d: Dictionary) -> void:
	var p := Game.player
	var k := Game.classic
	var r := clampf(d.r, 1.0, 10.0)
	var at := Vector2(d.x, d.y)
	if d.how == STAR: Game.feast.burst(Vector3(d.x, d.y, d.h), 0.45)
	else: Game.fx.explosion(d.x, d.y, d.h, r / 6.0)
	Game.fx.loose.sim.blast(d.x, d.y, d.h, r, 11.0)
	for q in k.downed:
		var away := Vector2(q.ped.x - d.x, q.ped.y - d.y).normalized() * 8.0
		q.ped.shove(Vector3(away.x, away.y, 6.0), d.x, d.y, d.h, r)
	for u: Classic.Unit in (k.police + k.others).duplicate():
		if u.officer and Vector2(u.officer.x, u.officer.y).distance_to(at) < r: u.hp = 1; k.shot(u, d.x, d.y, 1.3)
		elif u.car and u.car.distance_to_point(d.x, d.y) < r: k.damage(u.car, minf(d.dmg, 600.0) * (1.0 - u.car.distance_to_point(d.x, d.y) / r), "impact")
	if k.frozen() or absf(p.h - d.h) > r: return
	var far := p.car.distance_to_point(d.x, d.y) if p.car else Vector2(p.x, p.y).distance_to(at)
	if far >= r: return
	# In a friendly session it shakes, and that is all.
	if p.car and not p.rides:
		var push := (Vector2(p.x, p.y) - at).normalized() * 9.0 * (1.0 - far / r) * minf(1.0, 1400.0 / Crash.mass(p.car))
		p.vx += push.x; p.vy += push.y; p.jolt = maxf(p.jolt, push.length())
		if rule == "open": k.damage(p.car, minf(d.dmg, 600.0) * (1.0 - far / r) * (0.1 if p.car.type == "tank" else 1.0), "self")
	elif rule == "open": _by = d.slot; k.hurt_player(75.0 * (1.0 - far / r), at, 1.4); _by = Session.ALL
	elif p.mode == PlayerBody.FOOT and not Game.tumble.active: Game.tumble.start((Vector2(p.x, p.y) - at).normalized() * 3.0, Vector3(0, 0, 1.5), 0.9, 1.2)
func _broke(d: Dictionary) -> void:
	for f: Dictionary in d.list:
		if Vector2(f.x, f.y).length() > Game.world.half * 1.5: continue
		if d.quiet: Game.save.break_at(Vector2(f.x, f.y))
		elif Game.map.knock_near(f.x, f.y, 0.1, clampf(f.speed, 0.0, 30.0)): _told.append(Vector2(f.x, f.y))
	while _told.size() > 200: _told.pop_front()
var _by := Session.ALL             # who is hurting us right now
func _harmed(d: Dictionary) -> void:
	var p := Game.player
	var k := Game.classic
	var from := Vector2(d.x, d.y)
	var dmg := minf(d.dmg, 400.0)
	if d.what == HOLD:
		if s.squad.riding == d.slot: s.squad.alight(true)
		return
	if d.what == PLAYER:
		if not hurts(d.slot) or k.frozen() or from.distance_to(Vector2(p.x, p.y)) > REACH: return
		_by = d.slot
		if p.car and not p.rides: k.damage(p.car, dmg, "self"); Game.damage.shot(p.car, from)
		else: k.hurt_player(dmg * (0.4 if d.burns else 1.0), from, clampf(d.power, 0.0, 2.0))
		_by = Session.ALL
		return
	for u: Classic.Unit in k.police + k.others:
		if d.what == OFFICER and u.officer and u.officer.id == d.id: k.shot(u, d.x, d.y, clampf(d.power, 0.0, 2.0), d.burns > 0); return
		if d.what == VEHICLE and u.car and u.car.id == d.id: k.damage(u.car, dmg, "impact"); Game.damage.shot(u.car, from); return
	if d.what == VEHICLE and Game.helis.hunter and Game.helis.hunter.car.id == d.id: k.damage(Game.helis.hunter.car, dmg, "impact")
## We were put down or arrested; that is everybody's business.
func down(kind: String) -> void: post(Packets.NEWS, { "what": ["knockout", "arrest", "drowned"].find(kind), "by": _by }); s.together.news(s.slot)

# ---------- what a guest owns here ----------
func mine() -> Dictionary:
	var l: Array[Dictionary] = []
	var ids := Weapons.LIST.keys()
	for id: String in Game.weapons.ammo: l.append({ "gun": ids.find(id), "n": Game.weapons.ammo[id] })
	return { "money": Game.money, "jacket": Game.places.jacket, "health": Game.classic.health / 100.0, "armour": Game.classic.armour / 100.0, "gun": ids.find(Game.weapons.current), "ammo": l }
## The guest gets back what they had when they were here last.
func restore(d: Dictionary) -> void:
	var ids := Weapons.LIST.keys()
	Game.money = clampi(d.money, 0, 100000000)
	Game.classic.armour = d.armour * 100.0
	Game.classic.health = maxf(25.0, d.health * 100.0)
	for q: Dictionary in d.ammo: if q.gun < ids.size() and ids[q.gun] not in Weapons.SEASONAL: Game.weapons.ammo[ids[q.gun]] = clampi(q.n, -1, 999) if Weapons.LIST[ids[q.gun]].load > 0 else -1
	if d.gun < ids.size() and Game.weapons.ammo.has(ids[d.gun]): Game.weapons.current = ids[d.gun]
	if Places.JACKETS.has(int(d.jacket)): Game.places.wear(int(d.jacket))
