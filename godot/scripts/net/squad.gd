class_name Squad
extends RefCounted
## Up to four who belong together: they see how the others are, ride in one vehicle, share the police
## instead of each bringing their own, and help each other up. The host keeps the lists; what follows
## from it everybody works out for themselves.

const MOST := 4
const SEAT := 1 << 40              # PlayerBody.rides of whoever sits in a friend's vehicle; trains have small numbers
const SEATS := { "car": 4, "van": 4, "bus": 8, "truck": 3, "motorcycle": 2, "heli": 4, "speedboat": 4, "rowboat": 3, "tank": 2 }
const NEAR := 180.0                # m within which the police are after all of them
const DOWN := 20.0                 # s in which somebody can help
const HAND := 1.6                  # s of kneeling next to them
const ASKS := 30.0                 # s an invitation lasts
## Sentences for whoever has no keyboard: they arrive in the language of the reader.
const LINES: Array[String] = ["Over here.", "Need a car.", "Police.", "Wait.", "Go.", "Sorry."]
enum { INVITE, ACCEPT, LEAVE, REMOVE, LEAD, HELP }

var s: Session
var of := {}                       # slot -> squad; 0 or missing: none
var leads := {}                    # squad -> slot
var asked_by := -1                 # who wants us
var riding := -1                   # in whose vehicle
var _asked := 0.0
var _asks := {}                    # host: slot -> [who invited them, until]
var _next := 1
var _hand := 0.0
var _hand_to := -1
var _heat := 0.0                   # what the others know
var _mark := Vector2.INF
var _left := 0.0

func _init(session: Session) -> void: s = session
func mine() -> int: return of.get(s.slot, 0)
func with(slot: int) -> bool: return slot != s.slot and mine() > 0 and of.get(slot, 0) == mine()
func leader() -> bool: return mine() > 0 and leads.get(mine(), -1) == s.slot
func mates() -> Array[Others.Peer]:
	var out: Array[Others.Peer] = []
	for q: Others.Peer in s.others.peers.values(): if with(q.slot) and not q.states.is_empty(): out.append(q)
	return out
func post(what: int, to := 0) -> void:
	var d := { "to": to, "do": what }
	if s.host: decide(s.slot, d)
	else: s.shared.post(Packets.SQUAD, d)

# ---------- who with whom ----------
## Host: someone wants something. Whoever it concerns is told; the lists go out with the roster.
func decide(from: int, d: Dictionary) -> void:
	var here := func(slot: int) -> bool: return slot == 0 or s.others.peers.has(slot) and s.others.peers[slot].here
	match d.do:
		INVITE:
			if d.to == from or not here.call(d.to) or of.get(d.to, 0) > 0 or size(of.get(from, 0)) >= MOST: return
			if of.get(from, 0) > 0 and leads.get(of[from], -1) != from: return
			_asks[d.to] = [from, s._time + ASKS]
			_pass(from, d.to, INVITE)
		ACCEPT:
			var q: Array = _asks.get(from, [-1, 0.0])
			_asks.erase(from)
			if q[1] < s._time or of.get(from, 0) > 0 or not here.call(q[0]): return
			if of.get(q[0], 0) == 0: of[q[0]] = _next; leads[_next] = q[0]; _next = _next % 250 + 1
			if size(of[q[0]]) >= MOST: return
			of[from] = of[q[0]]
			s.announce("%s is with %s now", [from, q[0]])
		LEAVE: out(from)
		REMOVE: if leads.get(of.get(from, 0), -1) == from and of.get(d.to, 0) == of[from]: out(d.to)
		LEAD: if leads.get(of.get(from, 0), -1) == from and of.get(d.to, 0) == of[from]: leads[of[from]] = d.to
		HELP: if of.get(from, 0) > 0 and of.get(d.to, 0) == of[from]: _pass(from, d.to, HELP)
	s._roster()
func _pass(from: int, to: int, what: int) -> void:
	var d := { "kind": Packets.SQUAD, "slot": from, "to": to, "do": what }
	if to == s.slot: hear(d)
	else: s.to_slot(to, Packets.write(Packets.SQUAD, d))
func size(squad: int) -> int: return of.values().count(squad) if squad > 0 else 1
func out(slot: int) -> void:
	var n: int = of.get(slot, 0)
	if n == 0: return
	of.erase(slot)
	var rest: Array = of.keys().filter(func(q: int) -> bool: return of[q] == n)
	if rest.size() < 2:
		for q: int in rest: of.erase(q)
		leads.erase(n)
	elif leads.get(n, -1) == slot: leads[n] = rest[0]
	s.announce("%s goes alone again", [slot])
## Guest: the lists as the host has them.
func learn(l: Array) -> void:
	of.clear(); leads.clear()
	for q: Dictionary in l:
		if q.squad: of[q.slot] = q.squad
		if q.squad and q.leads: leads[q.squad] = q.slot
func hear(d: Dictionary) -> void:
	if d.do == INVITE:
		asked_by = d.slot; _asked = ASKS
		s.said.emit(-1, Lang.t("%s wants you in their squad. /accept or the multiplayer menu.") % s.name_of(d.slot), Session.ALL)
		Game.sound.ui("click", -4.0)
	elif d.do == HELP and with(d.slot): get_up(d.slot)
func accept() -> void:
	if asked_by < 0: s._tell_me("Nobody has asked."); return
	asked_by = -1; post(ACCEPT)

# ---------- every frame ----------
func update(dt: float) -> void:
	_asked -= dt
	if _asked <= 0.0: asked_by = -1
	if riding >= 0: _ride()
	_lend_a_hand(dt)
	_mark_way()
	var k := Game.classic
	if k.down == "help":
		_left -= dt
		if _left <= 0.0 or not mates().any(func(q: Others.Peer) -> bool: return q.health > 0.0): give_up()
	# What one of them did, the police want all of them for who stand next to it.
	if not k.on or k.frozen(): _heat = k.heat; return
	if k.heat > _heat + 0.05:
		for q in mates(): if Vector2(q.x - Game.player.x, q.y - Game.player.y).length() < NEAR: s.shared.post(Packets.HEAT, { "to": q.slot, "heat": k.heat, "x": Game.player.x, "y": Game.player.y })
	_heat = k.heat
func wanted(d: Dictionary) -> void:
	var k := Game.classic
	if not with(d.slot) or not k.on or k.frozen() or Vector2(d.x - Game.player.x, d.y - Game.player.y).length() > NEAR * 1.5 or Game.feats.on("police"): return
	if d.heat <= k.heat: return
	k.heat = clampf(d.heat, 0.0, 5.99); k.seen = minf(k.seen, 6.0); _heat = k.heat
	if k.known == Vector2.INF: k.known = Vector2(d.x, d.y)
## How many of the police cars are for us, of those that the heat calls for: they are shared out among the ones who
## are near each other, and whoever rides along brings none.
func share(n: int) -> int:
	if n == 0 or mine() == 0: return n
	if riding >= 0: return 0
	var before := 0
	var all := 1
	for q in mates():
		if q.aboard >= 0 or q.heat == 0 or q.health <= 0.0 or Vector2(q.x - Game.player.x, q.y - Game.player.y).length() > NEAR: continue
		all += 1
		if q.slot < s.slot: before += 1
	return n / all + (1 if before < n % all else 0)

# ---------- in one vehicle ----------
## Whose vehicle one could get into from here.
func seat_near() -> int:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.swim: return -1
	for q in mates():
		if q.car == null or q.car.wreck or q.v.length() > 3.0 or absf(q.h - p.h) > 2.5 or q.car.distance_to_point(p.x, p.y) > 2.2: continue
		if 1 + s.others.peers.values().filter(func(o: Others.Peer) -> bool: return o.aboard == q.slot).size() < SEATS.get(q.car.type, 1): return q.slot
	return -1
func get_in(slot: int) -> void:
	var q := s.others.peer(slot)
	if q.car == null: return
	var c := q.car
	if not Game.boarding.enter_train(c, false, _sit.bind(slot)): _sit(slot)
func _sit(slot: int) -> void:
	var q := s.others.peer(slot)
	var p := Game.player
	if q.car == null or not with(slot) or q.car.distance_to_point(p.x, p.y) > 5.0: Bus.note.emit("It left without you."); return
	riding = slot
	p.enter(q.car); p.rides = SEAT + slot
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -5.0)
func _ride() -> void:
	var p := Game.player
	var q: Others.Peer = s.others.peers.get(riding)
	if p.rides < SEAT: riding = -1; return
	if q == null or q.car == null or not q.shown:
		var boom := p.car != null and p.car.burn > 0.0
		alight(true)
		if boom: Game.classic.hurt_player(60.0)
		return
	p.car = q.car
	p.x = q.car.x; p.y = q.car.y; p.h = q.car.h; p.yaw = q.car.yaw; p.vx = q.v.x; p.vy = q.v.y; p.spin = 0.0; p.soak = 0.0
	p.aloft = q.car.type == "heli" and p.h > Helis.top_below(p.x, p.y, p.h) + 0.5
	if q.car.wreck: alight(true); Game.classic.hurt_player(60.0)
func alight(force := false) -> void:
	if riding < 0: return
	var p := Game.player
	if not force and p.speed() > 6.0: Bus.note.emit("Too fast to jump off."); return
	if not force and p.aloft: Bus.note.emit("Land first."); return
	var c := p.car
	riding = -1
	var at := Jobs.clear_spot(Vector3(p.x, p.y, Game.map.height(p.x, p.y, p.h, 2.0) if not p.aloft else Helis.top_below(p.x, p.y, p.h)))
	if is_nan(at.z): at.z = p.h
	p.stand(at.x, at.y, at.z, p.yaw)
	if c: Game.sound.play("door_open", p.x, p.y, p.h + 1.0, -5.0)

# ---------- down, and up again ----------
## Knocked out, but there is somebody who could help. False: then it is the hospital.
func falls() -> bool:
	if riding >= 0 or Game.player.rides or Game.player.swim or Game.player.soak > 0.0: return false
	if not mates().any(func(q: Others.Peer) -> bool: return q.health > 0.0 and Vector2(q.x - Game.player.x, q.y - Game.player.y).length() < NEAR): return false
	_left = DOWN
	return true
func left() -> int: return ceili(_left)
func give_up() -> void:
	var k := Game.classic
	k.down = ""
	k.bust("knockout", true)
func get_up(by: int) -> void:
	var k := Game.classic
	if k.down != "help": return
	k.downed = k.downed.filter(func(d: Dictionary) -> bool: return not d.player)
	k.down = ""; k.health = 35.0; k.hurt = 0.0
	var p := Game.player
	p.stand(p.x, p.y, p.surface(p.x, p.y, p.h, 1.0), p.yaw)
	Bus.note.emit(Lang.t("%s helped you up.") % s.name_of(by))
## Standing next to one of ours who lies there is enough.
func _lend_a_hand(dt: float) -> void:
	var p := Game.player
	var to := -1
	if p.mode == PlayerBody.FOOT and not Game.classic.frozen() and p.speed() < 0.5:
		for q in mates(): if q.health <= 0.0 and q.flags & Others.DOWN and Vector2(q.x - p.x, q.y - p.y).length() < 2.4 and absf(q.h - p.h) < 2.0: to = q.slot
	if to != _hand_to: _hand_to = to; _hand = 0.0
	if to < 0: return
	if _hand == 0.0: Bus.note.emit(Lang.t("Stay with %s for a moment.") % s.name_of(to))
	_hand += dt
	if _hand > HAND: _hand = -3.0; post(HELP, to)
## Where to wake up: next to one of ours, unless they are being chased.
func home() -> Vector3:
	for q in mates(): if q.heat == 0 and q.health > 0.0 and not q.flags & (Others.HIDDEN | Others.AIR) and q.h > Below.EDGE: return Jobs.clear_spot(Vector3(q.x, q.y, q.h))
	return Vector3.INF

# ---------- marker, money ----------
## The leader's marker is a way for all.
func _mark_way() -> void:
	var m: Vector2 = Game.route.marker
	if leader() and m != _mark: for q in mates(): s.shared.post(Packets.MARK, { "to": q.slot, "on": m != Vector2.INF, "x": m.x if m != Vector2.INF else 0.0, "y": m.y if m != Vector2.INF else 0.0 })
	_mark = m
func marked(d: Dictionary) -> void:
	if leads.get(mine(), -1) != d.slot or not with(d.slot): return
	if d.on: Game.route.set_marker(Vector2(d.x, d.y)); Bus.note.emit(Lang.t("%s set a marker.") % s.name_of(d.slot))
	else: Game.route.forget()
func give(to: int, n: int) -> void:
	var q: Others.Peer = s.others.peers.get(to)
	if q == null or n <= 0: return
	if Vector2(q.x - Game.player.x, q.y - Game.player.y).length() > 12.0: s._tell_me("Go there and hand it over."); return
	n = mini(n, Game.money)
	if n <= 0: s._tell_me("You have nothing to give."); return
	Game.money -= n
	s.shared.post(Packets.GIVE, { "to": to, "n": n })
	s._tell_me(Lang.t("%s for %s.") % [Game.money_text(n), q.name])
func given(d: Dictionary) -> void:
	Game.money += mini(d.n, 100000000)
	s._tell_me(Lang.t("%s from %s.") % [Game.money_text(d.n), s.name_of(d.slot)])
