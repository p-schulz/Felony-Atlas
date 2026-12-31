class_name Others
extends RefCounted
## The other players as this machine shows them: a little in the past, between two places they really
## were at. Nothing here thinks for itself; what they do is decided on their own machine.

const DELAY := 120.0               # ms behind; two updates fit into it
const AHEAD := 250.0               # ms it goes on straight when nothing arrives
const FAR := 25.0                  # m between two updates: that was no walk
const COLORS: Array[int] = [0xff7a1a, 0x35a7ff, 0x7bd23a, 0xff4fa0, 0xffd23a, 0xa06bff, 0x2fd3c0, 0xe8e4da]      # one for each place
enum { AIR = 1, HIDDEN = 2, BUSY = 4, DOWN = 8 }
enum { SIREN = 1, POLICE = 2, AMBULANCE = 4, WRECK = 8, FLAT = 16, DARK = 32 }

class Peer:
	var slot := 0
	var name := ""
	var deed := 0                  # what they do after a clip (Deed)
	var here := false              # in the city, no longer loading
	var ping := 0                  # ms to the host
	var states: Array[Dictionary] = []
	var ahead := NAN               # their clock minus ours, ms
	var x := 0.0
	var y := 0.0
	var h := 0.0
	var v := Vector2.ZERO
	var flags := 0
	var shown := false
	var ped := PedBody.new()
	var limp: PedBody              # they fell: how they lie is worked out here
	var car: CarBody               # null on foot
	var kept: CarBody              # the last one, used again
	var health := 1.0
	var heat := 0
	var gun := "fist"
	var aboard := -1               # whose vehicle they ride along in
	var arm: Node3D                # what they hold, and which it is
	var arm_id := ""

var peers := {}                    # slot -> Peer
var _of := {}                      # CarBody -> Peer

static func color(slot: int) -> int: return COLORS[slot % COLORS.size()]
func peer(slot: int) -> Peer:
	if not peers.has(slot): var q := Peer.new(); q.slot = slot; peers[slot] = q
	return peers[slot]
func drop(slot: int) -> void:
	if peers.has(slot) and peers[slot].arm: peers[slot].arm.queue_free()
	peers.erase(slot); _of = _of.duplicate(); for c: CarBody in _of.keys(): if _of[c].slot == slot: _of.erase(c)
func shown() -> Array: return peers.values().filter(func(q: Peer) -> bool: return q.shown)

# ---------- what we tell ----------
## The player here, as the others need them.
static func myself(slot: int, busy: bool) -> Dictionary:
	var p := Game.player
	var q := p.ped
	var out := Game.classic.frozen()
	var d := { "slot": slot, "t": Time.get_ticks_msec(), "x": p.x, "y": p.y, "h": p.h, "yaw": p.yaw, "vx": p.vx if p.car else p.v * cos(p.yaw + q.course), "vy": p.vy if p.car else p.v * sin(p.yaw + q.course),
		"shirt": color(slot) if q.shirt_hex == 0xff7a1a else q.shirt_hex, "pace": q.pace, "course": q.course, "gait": q.gait, "aim": q.aim, "move": q.move, "strike": q.strike, "act": q.act if q.act else 100 + Deed.of(q) if Deed.of(q) else 0, "into": q.into, "ride": q.ride, "car": [],
		"health": Game.classic.health / 100.0, "heat": Game.classic.level(), "gun": Weapons.LIST.keys().find(Game.weapons.current), "aboard": Game.session.squad.riding + 1 if Game.session else 0 }
	d.flags = (AIR if q.air else 0) | (HIDDEN if p.rides or Game.town.hidden() or Game.indoors.on() or Game.below.on() else 0) | (BUSY if busy else 0) | (DOWN if out or Game.tumble.active else 0)
	if Game.tumble.active: d.x = Game.tumble.ped.x; d.y = Game.tumble.ped.y; d.h = Game.tumble.ped.h
	if p.car and not p.rides: d.car = [vehicle(p.car)]
	return d
static func vehicle(c: CarBody) -> Dictionary:
	return { "type": Game.VEHICLES.keys().find(c.type), "color": c.color, "L": c.L, "W": c.W, "H": c.H, "pitch": c.pitch, "roll": c.roll, "turret_yaw": c.turret_yaw, "gait": fmod(c.gait, 6000.0), "dents": c.dents, "glass": c.glass, "torn": c.torn,
		"service": c.service, "brake": c.brake, "door": c.door, "whole": Classic.hp_of(c) / Classic.max_hp(c),
		"is": (SIREN if c.siren else 0) | (POLICE if c.police else 0) | (AMBULANCE if c.ambulance else 0) | (WRECK if c.wreck else 0) | (FLAT if c.flat else 0) | (DARK if c.lights_off else 0) }
## A vehicle from such a description; null if there is no such kind.
static func build(d: Dictionary, id: int) -> CarBody:
	var kinds := Game.VEHICLES.keys()
	if d.type >= kinds.size(): return null
	var c := Game.new_car(kinds[d.type], 0, 0, 0, 0, d.color & 0xffffff, id)
	dress(c, d)
	return c
static func dress(c: CarBody, d: Dictionary) -> void:
	for k: String in ["pitch", "roll", "turret_yaw", "gait", "dents", "glass", "torn", "service", "brake", "door"]: c.set(k, d[k])
	var usual: Array = Game.VEHICLES[c.type]
	c.color = d.color & 0xffffff
	# Kinds differ in length only a little.
	c.L = clampf(d.L, usual[0] * 0.4, usual[1] * 1.5); c.W = clampf(d.W, usual[2] * 0.4, usual[2] * 1.5); c.H = clampf(d.H, usual[3] * 0.4, usual[3] * 1.5)
	c.siren = d.is & SIREN; c.police = d.is & POLICE; c.ambulance = d.is & AMBULANCE; c.wreck = d.is & WRECK; c.flat = d.is & FLAT; c.lights_off = d.is & DARK

# ---------- what they tell ----------
func take(d: Dictionary) -> void:
	var q := peer(d.slot)
	if q.states and d.t <= q.states[-1].t and q.states[-1].t - d.t < 60000: return      # late or known
	if q.states and d.t < q.states[-1].t: q.states.clear(); q.ahead = NAN      # started anew
	var gap := float(d.t) - Time.get_ticks_msec()
	# The quickest message says best how far the clocks are apart.
	q.ahead = gap if is_nan(q.ahead) or gap > q.ahead or gap < q.ahead - 2000.0 else lerpf(q.ahead, gap, 0.01)
	q.states.append(d)
	if q.states.size() > 12: q.states.pop_front()
func update(dt: float) -> void:
	_of = {}
	for q: Peer in peers.values():
		q.shown = q.here and not q.states.is_empty()
		if not q.shown: q.car = null; q.limp = null; continue
		_place(q, Time.get_ticks_msec() + q.ahead - DELAY)
		if q.car: _of[q.car] = q
		if not q.shown or q.car or not q.flags & DOWN: q.limp = null
		elif q.limp == null:
			q.limp = PedBody.new()
			for n: String in ["id", "size", "scale", "state", "shirt_hex", "gait", "pace"]: q.limp.set(n, q.ped.get(n))
			q.limp.place(q.x, q.y, q.h, q.ped.yaw)
			q.limp.go_limp(Vector3(q.v.x, q.v.y, 0.0), Vector3(q.v.x, q.v.y, 1.0).limit_length(4.0), 1.0)
		else: q.limp.step_limp(dt, Game.map, [])
func _place(q: Peer, t: float) -> void:
	while q.states.size() > 2 and q.states[1].t <= t: q.states.pop_front()
	var a: Dictionary = q.states[0]
	var b: Dictionary = q.states[1] if q.states.size() > 1 else a
	var k := clampf((t - a.t) / maxf(1.0, b.t - a.t), 0.0, 1.0)
	if Vector2(a.x - b.x, a.y - b.y).length() > FAR or a.car.is_empty() != b.car.is_empty(): k = 1.0 if k > 0.5 else 0.0
	var near := b if k > 0.5 else a
	var x := lerpf(a.x, b.x, k)
	var y := lerpf(a.y, b.y, k)
	if t > b.t and not near.flags & DOWN: var more := minf(t - b.t, AHEAD) / 1000.0; x += b.vx * more; y += b.vy * more
	q.health = near.health; q.heat = near.heat; q.aboard = near.aboard - 1; q.gun = Weapons.LIST.keys()[near.gun] if near.gun < Weapons.LIST.size() else "fist"
	q.x = x; q.y = y; q.h = lerpf(a.h, b.h, k); q.v = Vector2(near.vx, near.vy) if t < b.t + AHEAD else Vector2.ZERO; q.flags = near.flags
	var yaw := lerp_angle(a.yaw, b.yaw, k)
	if q.flags & HIDDEN: q.shown = false; q.car = null; return
	if near.car.is_empty():
		q.car = null
		var o := q.ped
		o.id = -6100 - q.slot; o.size = 1.02 * Game.size; o.scale = 1.0; o.state = 1; o.shirt_hex = near.shirt & 0xffffff
		o.place(x, y, q.h, yaw)
		for n: String in ["pace", "course", "strike", "into"]: o.set(n, lerpf(a[n], b[n], k) if n != "course" else lerp_angle(a.course, b.course, k))
		o.gait = lerpf(a.gait, b.gait, k) if absf(a.gait - b.gait) < 6.0 else near.gait
		o.aim = near.aim; o.move = near.move; o.act = int(near.act) if near.act < 100.0 else 0; o.ride = near.ride; o.air = near.flags & AIR
		# Beyond 100: something after a clip. It starts anew when it changes.
		var deed := maxi(0, int(near.act) - 100)
		if deed != q.deed: q.deed = deed; Deed.play(o, deed)
		return
	var d: Dictionary = near.car[0]
	if q.kept == null or Game.VEHICLES.keys().find(q.kept.type) != d.type: q.kept = build(d, -700000 - q.slot)
	if q.kept == null: q.car = null; return
	q.car = q.kept
	dress(q.car, d)
	q.car.rider = 1
	q.car.v = q.v.dot(Vector2.from_angle(yaw))
	if not a.car.is_empty() and not b.car.is_empty():
		q.car.roll = lerp_angle(a.car[0].roll, b.car[0].roll, k); q.car.gait = lerpf(a.car[0].gait, b.car[0].gait, k) if absf(a.car[0].gait - b.car[0].gait) < 60.0 else d.gait
	q.car.place(x, y, q.h, yaw, d.pitch)

# ---------- for the rest of the game ----------
## What they hold, near enough to where their hands are.
func arms() -> void:
	for q: Peer in peers.values():
		if "arm" in q.ped: Weapons.hand(q.ped, q.gun if Weapons.LIST[q.gun].hands > 0 else ""); continue
		var id := q.gun if q.shown and not q.car and not q.limp and Weapons.LIST[q.gun].hands > 0 and (q.ped.aim > 0 or q.gun == "bat") else ""
		if id != q.arm_id:
			if q.arm: q.arm.queue_free(); q.arm = null
			q.arm_id = id
			if id: q.arm = Game.weapons.model(id); Game.weapons.add_child(q.arm)
		if q.arm == null: continue
		var u := Vector2.from_angle(q.ped.yaw)
		var at := Vector2(q.x, q.y) + (u * 0.42 - u.orthogonal() * 0.16) * Game.size
		q.arm.transform = Transform3D(Basis(Vector3.UP, q.ped.yaw) * Game.size, World.to_godot(at.x, at.y, q.h + 1.32 * Game.size))
func owner(c: CarBody) -> Peer: return _of.get(c)
func cars() -> Array[CarBody]:
	var out: Array[CarBody] = []
	for q: Peer in shown(): if q.car: out.append(q.car)
	return out
func walkers() -> Array[PedBody]:
	var out: Array[PedBody] = []
	for q: Peer in shown(): if not q.car: out.append(q.limp if q.limp else q.ped)
	return out
## What the traffic has to stop for.
func bodies() -> Array[CarBody]:
	var out := cars()
	for o in walkers():
		var b := CarBody.new()
		b.L = 0.6 * Game.size; b.W = b.L; b.H = 1.8 * Game.size; b.solid_only = true
		b.place(o.x, o.y, o.h, o.yaw)
		out.append(b)
	return out
## Names in the air, for those near enough.
func tags() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p := Game.player
	for q: Peer in shown():
		var far := Vector2(q.x - p.x, q.y - p.y).length()
		if far > 160.0: continue
		var l: Array[String] = [q.name]
		if q.flags & DOWN and Game.session.squad.with(q.slot) and q.health <= 0.0: l.append(Lang.t("needs a hand"))
		elif q.flags & BUSY: l.append(Lang.t("in the menu"))
		elif far > 40.0: l.append("%d m" % roundi(far))
		out.append({ "pos": Vector3(q.x, q.y, q.h + (q.car.H if q.car else 1.9 * Game.size) + 0.3), "lines": l, "color": Game.hex(color(q.slot)), "health": q.health if Game.session.squad.with(q.slot) else -1.0 })
	return out
