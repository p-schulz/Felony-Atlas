class_name Weapons
extends Node3D
## What the player can carry: fists, bat, guns, things to throw, a rocket launcher and a flame
## thrower. Weapons lie around the city; the police and gangs drop theirs.

## kind: melee, gun, throw, rocket, flame. spread in rad, power: how hard people are thrown,
## load: rounds in a find, hands: how it is held (PedBody.aim).
const LIST := {
	"fist": { "name": "Fists", "kind": "melee", "cool": 0.42, "dmg": 5.0, "range": 1.5, "power": 0.45, "hands": 0, "load": -1, "sound": "swing" },
	"bat": { "name": "Baseball bat", "kind": "melee", "cool": 0.6, "dmg": 26.0, "range": 2.0, "power": 1.1, "hands": 9, "load": -1, "sound": "swing" },
	"pistol": { "name": "Pistol", "kind": "gun", "cool": 0.32, "dmg": 22.0, "range": 30.0, "spread": 0.0, "power": 0.5, "hands": 1, "load": -1, "sound": "shot" },
	"smg": { "name": "Submachine gun", "kind": "gun", "cool": 0.085, "dmg": 10.0, "range": 28.0, "spread": 0.055, "power": 0.4, "hands": 1, "load": 90, "sound": "smg" },
	"shotgun": { "name": "Shotgun", "kind": "gun", "cool": 0.85, "dmg": 13.0, "range": 17.0, "spread": 0.15, "pellets": 7, "power": 1.3, "hands": 2, "load": 16, "sound": "shotgun" },
	"rifle": { "name": "Assault rifle", "kind": "gun", "cool": 0.11, "dmg": 18.0, "range": 45.0, "spread": 0.028, "power": 0.7, "hands": 2, "load": 90, "sound": "rifle" },
	"molotov": { "name": "Molotov cocktail", "kind": "throw", "cool": 0.9, "range": 22.0, "hands": 0, "load": 4, "sound": "swing" },
	"grenade": { "name": "Grenade", "kind": "throw", "cool": 0.9, "range": 26.0, "hands": 0, "load": 4, "sound": "swing" },
	"rocket": { "name": "Rocket launcher", "kind": "rocket", "cool": 1.6, "range": 95.0, "hands": 2, "load": 4, "sound": "launch" },
	"flame": { "name": "Flamethrower", "kind": "flame", "cool": 0.06, "dmg": 5.0, "range": 7.5, "power": 0.3, "hands": 2, "load": 260, "sound": "flame" },
	"gift": { "name": "Present cannon", "kind": "gift", "cool": 0.45, "range": 60.0, "hands": 2, "load": -1, "sound": "launch" },
	"firework": { "name": "Fireworks", "kind": "firework", "cool": 0.5, "range": 60.0, "hands": 2, "load": 5, "sound": "launch" },
}
const SEASONAL: Array[String] = ["gift", "firework"]       # not to be had all year
const FROM_CAR: Array[String] = ["pistol", "smg"]
const FINDS := { "bat": 3, "smg": 4, "shotgun": 3, "rifle": 2, "molotov": 3, "grenade": 3, "rocket": 1, "flame": 1, "medkit": 4, "vest": 2 }
const EXTRAS := { "medkit": "First aid", "vest": "Body armour" }
## Boxes: position and size (forward, up, right), colour.
const MODELS := {
	# Turned on a lathe: the eighth number is how thick it is at the rear end.
	"bat": [[0.55, 0, 0, 0.34, 0.066, 0.066, 0xb98a4e, 0.056], [0.21, 0, 0, 0.34, 0.056, 0.056, 0xb98a4e, 0.032], [-0.07, 0, 0, 0.22, 0.034, 0.034, 0x2a1d14, 0.032], [-0.19, 0, 0, 0.025, 0.05, 0.05, 0x2a1d14, 0.05]],
	"pistol": [[0.08, 0.03, 0, 0.2, 0.045, 0.035, 0x23262b], [0, -0.04, 0, 0.05, 0.12, 0.032, 0x15171a]],
	"smg": [[0.1, 0.03, 0, 0.32, 0.07, 0.045, 0x2b2f35], [0.05, -0.1, 0, 0.04, 0.2, 0.03, 0x15171a], [0.3, 0.03, 0, 0.1, 0.03, 0.03, 0x15171a]],
	"shotgun": [[0.36, 0.03, 0, 0.62, 0.035, 0.04, 0x23262b], [0.3, -0.015, 0, 0.2, 0.05, 0.05, 0x7a4e2a], [-0.12, -0.02, 0, 0.3, 0.09, 0.04, 0x7a4e2a]],
	"rifle": [[0.3, 0.03, 0, 0.36, 0.055, 0.045, 0x2f342c], [0.56, 0.03, 0, 0.22, 0.025, 0.025, 0x15171a], [0.14, -0.08, 0, 0.06, 0.18, 0.035, 0x15171a], [-0.12, 0, 0, 0.28, 0.09, 0.04, 0x2f342c]],
	"molotov": [[0, 0, 0, 0.09, 0.2, 0.09, 0x3f6b3a], [0, 0.14, 0, 0.04, 0.1, 0.04, 0xe0d6c0]],
	"grenade": [[0, 0, 0, 0.09, 0.12, 0.09, 0x4a5a34], [0, 0.08, 0, 0.04, 0.05, 0.04, 0x8d8f90]],
	"rocket": [[0.15, 0.1, 0, 1.0, 0.11, 0.11, 0x4b5239], [0.7, 0.1, 0, 0.2, 0.15, 0.15, 0x6b2f22], [0.1, -0.02, 0, 0.05, 0.14, 0.04, 0x15171a]],
	"flame": [[0.35, 0.03, 0, 0.7, 0.05, 0.05, 0x5a5d63], [0.72, 0.03, 0, 0.08, 0.09, 0.09, 0xa8441c], [0, -0.06, 0, 0.3, 0.12, 0.12, 0xb03020]],
	"gift": [[0.0, 0.05, 0, 0.3, 0.2, 0.2, 0xb3141a], [0.24, 0.05, 0, 0.18, 0.2, 0.2, 0xf2f0ea], [0.42, 0.05, 0, 0.18, 0.21, 0.21, 0xb3141a], [0.6, 0.05, 0, 0.18, 0.22, 0.22, 0xf2f0ea], [0.72, 0.05, 0, 0.07, 0.27, 0.27, 0x1d7a34], [0.05, 0.18, 0.06, 0.12, 0.06, 0.1, 0xe0b030], [0.05, 0.18, -0.06, 0.12, 0.06, 0.1, 0xe0b030], [0, -0.1, 0, 0.05, 0.14, 0.04, 0x15171a]],
	"firework": [[0.2, 0.05, 0, 0.7, 0.12, 0.12, 0x1f3f9c], [0.58, 0.05, 0, 0.1, 0.14, 0.14, 0xe0b030], [0.72, 0.05, 0, 0.16, 0.07, 0.07, 0xc02a2a], [-0.18, 0.05, 0, 0.08, 0.14, 0.14, 0xe0b030], [0, -0.06, 0, 0.05, 0.12, 0.04, 0x15171a]],
	"present0": [[0, 0, 0, 0.3, 0.3, 0.3, 0xb3141a], [0, 0, 0, 0.31, 0.31, 0.07, 0xe0b030], [0, 0, 0, 0.07, 0.31, 0.31, 0xe0b030], [0, 0.18, 0, 0.14, 0.07, 0.07, 0xe0b030]],
	"present1": [[0, 0, 0, 0.3, 0.3, 0.3, 0x1d7a34], [0, 0, 0, 0.31, 0.31, 0.07, 0xf2f0ea], [0, 0, 0, 0.07, 0.31, 0.31, 0xf2f0ea], [0, 0.18, 0, 0.14, 0.07, 0.07, 0xf2f0ea]],
	"present2": [[0, 0, 0, 0.3, 0.3, 0.3, 0x1f4f9c], [0, 0, 0, 0.31, 0.31, 0.07, 0xd02a2a], [0, 0, 0, 0.07, 0.31, 0.31, 0xd02a2a], [0, 0.18, 0, 0.14, 0.07, 0.07, 0xd02a2a]],
	"medkit": [[0, 0, 0, 0.34, 0.24, 0.16, 0xf0f0ea], [0, 0, 0, 0.2, 0.06, 0.17, 0xd02a2a], [0, 0, 0, 0.06, 0.2, 0.17, 0xd02a2a]],
	"vest": [[0, 0, 0, 0.36, 0.4, 0.14, 0x26364f], [0, 0.1, 0, 0.3, 0.05, 0.15, 0xc9ced6]],
}

var ammo := {}                     # weapon -> rounds left, -1 for no end
var current := "pistol"
var finds: Array[Dictionary] = []  # { id, n, x, y, h, node, gone, once }
var fires: Array[Dictionary] = []  # burning ground: { x, y, h, t, r }
var _thrown: Array[Dictionary] = []
var _held: Node3D
var _held_id := ""
var _swing := 0.0                  # s left of the punch, the throw, the recoil, and how long all of it takes
var _whole := 1.0
var _left := false
var _combo := 0                    # punch, punch, kick
var _combo_at := -9.0
var _flick := 0.0
var _burn := 0.0
var _mats := {}

func reset() -> void:
	for f in finds: f.node.queue_free()
	for t in _thrown: t.node.queue_free()
	finds.clear(); fires.clear(); _thrown.clear()
	ammo = { "fist": -1, "pistol": -1 }
	current = "pistol"
	_swing = 0.0
## Lays weapons out over the sidewalks: the first few not far from the start.
func scatter() -> void:
	var w: Array[Dictionary] = Game.jobs._walks
	if w.is_empty(): return
	var bag: Array[String] = []
	for id: String in FINDS: for i in FINDS[id]: bag.append(id)
	for i in clampi(w.size() / 40, 8, 26):
		var q := Game.jobs._pick(w, Game.jobs.booth_at.x, Game.jobs.booth_at.y, 15.0, 90.0) if i < 4 else w[Game.rng.randi() % w.size()]
		if q.is_empty() or finds.any(func(f: Dictionary) -> bool: return Vector2(f.x - q.x, f.y - q.y).length() < 12.0): continue
		drop(["bat", "smg", "shotgun", "medkit"][i] if i < 4 else bag[Game.rng.randi() % bag.size()], q.x, q.y, q.h, -1, false)
func drop(id: String, x: float, y: float, h: float, n := -1, once := true) -> void:
	var node := Node3D.new()
	var m := model(id)
	m.position.y = 0.75; m.scale = Vector3.ONE * 1.9
	node.add_child(m)
	var glow := MeshInstance3D.new()
	glow.mesh = World.flat_quad(); glow.scale = Vector3(2.4, 1, 2.4); glow.position.y = 0.06
	glow.material_override = Materials.shader("glow", { "map": Materials.texture("glow_spot"), "tint": Vector3(0.2, 0.9, 0.35) if EXTRAS.has(id) else Vector3(1.0, 0.62, 0.15), "strength": 0.8 })
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glow)
	node.position = World.to_godot(x, y, h)
	add_child(node)
	finds.append({ "id": id, "n": n if n > 0 else (LIST[id].load if LIST.has(id) else 1), "x": x, "y": y, "h": h, "node": node, "gone": 0.0, "once": once, "t": 0.0 })
func model(id: String) -> Node3D:
	var o := Node3D.new()
	for q: Array in MODELS.get(id, []):
		var part := MeshInstance3D.new()
		if q.size() > 7:
			var c := CylinderMesh.new()
			c.height = q[3]; c.top_radius = q[4] / 2.0; c.bottom_radius = q[7] / 2.0; c.radial_segments = 12; c.rings = 1
			part.mesh = c; part.rotation.z = -PI / 2.0
		else:
			var b := BoxMesh.new()
			b.size = Vector3(q[3], q[4], q[5]); part.mesh = b
		part.position = Vector3(q[0], q[1], q[2])
		if not _mats.has(q[6]):
			var l := Game.hex(q[6]).srgb_to_linear()
			_mats[q[6]] = Materials.shader("part", { "tint": Vector3(l.r, l.g, l.b), "rough": 0.5 })
		part.material_override = _mats[q[6]]
		o.add_child(part)
	return o

# ---------- carrying ----------
func give(id: String, n: int) -> void:
	ammo[id] = -1 if LIST[id].load < 0 else mini(999, maxi(0, ammo.get(id, 0)) + n)
func owned() -> Array[String]:
	var out: Array[String] = []
	for id: String in LIST: if ammo.has(id): out.append(id)
	return out
func select(id: String) -> void:
	if not ammo.has(id) or id == current: return
	current = id
	Game.sound.ui("click", -10.0)
	Bus.note.emit(LIST[id].name)
func next(step := 1) -> void:
	var l := owned()
	select(l[posmod(l.find(current) + step, l.size())])
func label() -> String:
	var n: int = ammo.get(current, 0)
	return tr(LIST[current].name) + ("" if n < 0 else "  %d" % n)
func _spend() -> void:
	if ammo[current] < 0 or Game.feats.on("ammo") or Game.sandbox.on: return
	ammo[current] -= 1
	if ammo[current] > 0: return
	ammo.erase(current)
	current = "pistol" if LIST[current].kind != "melee" else "fist"
	Bus.note.emit("Empty.")

# ---------- firing ----------
## Everyone and everything that can be hit around a point: { o, unit, kind, at, r }; kind:
## ped, officer (unit: police or gang), vehicle.
func targets(x: float, y: float, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var k := Game.classic
	var own := Game.player.car
	var add := func(o: RefCounted, unit: RefCounted, kind: String, ax: float, ay: float, size: float) -> void:
		if absf(ax - x) < r and absf(ay - y) < r: out.append({ "o": o, "unit": unit, "kind": kind, "at": Vector2(ax, ay), "r": size })
	if Game.traffic:
		for q: PedBody in Game.traffic.peds_near(x, y, r): add.call(q, null, "ped", q.x + q.ox, q.y + q.oy, 0.4)
		for c: CarBody in Game.traffic.vehicles_near(x, y, r): add.call(c, null, "vehicle", c.x, c.y, c.W / 2 + 0.3)
	for d in Game.sandbox.dummies: add.call(d.ped, d, "dummy", d.ped.x, d.ped.y, 0.4)
	for b in Game.sandbox.boxes: add.call(b, null, "box", b.x, b.y, 0.5)
	for m in k.torches: add.call(m.ped, null, "ped", m.ped.x, m.ped.y, 0.4)
	for u in k.police + k.others:
		if u.officer: add.call(u.officer, u, "officer", u.officer.x, u.officer.y, 0.4)
		if u.car: add.call(u.car, u, "vehicle", u.car.x, u.car.y, 1.2)
	for c in Game.helis.aloft(): add.call(c, null, "vehicle", c.x, c.y, 2.0)
	for c: CarBody in Game.parked.near(x, y, r): if not c.wreck and c != own: add.call(c, null, "vehicle", c.x, c.y, c.W / 2 + 0.3)
	if Game.session:
		# Other players only where that was agreed on, and who is after them or with them.
		for q: Others.Peer in Game.session.others.shown():
			if not Game.session.shared.hurts(q.slot): continue
			if q.car: add.call(q.car, null, "vehicle", q.x, q.y, q.car.W / 2 + 0.3)
			elif not q.flags & Others.DOWN: add.call(q.ped, null, "player", q.x, q.y, 0.4)
		for o in Game.session.shared.peds: add.call(o, null, "theirs", o.x, o.y, 0.4)
		for c in Game.session.shared.cars: if not c.wreck: add.call(c, null, "vehicle", c.x, c.y, c.W / 2 + 0.3)
	for w in Game.marks.near(x, y, r): if w.hp > 0.0: add.call(w, null, "ware", w.x, w.y, 0.6)
	for e: Cameras.Eye in Game.cameras.near(x, y, r): add.call(e, null, "camera", e.x, e.y, 0.5)
	return out
func strike(t: Dictionary, dmg: float, power: float, burning := false) -> void:
	if Game.feats.on("triple"): dmg *= 3.0; power = maxf(power, 0.75)
	var p := Game.player
	var k := Game.classic
	if LIST[current].kind == "gun": Game.tally.hit()
	match t.kind:
		"ped":
			if not k.knockdown(t.o, p.x, p.y, false, power, 1.2, burning): return
			Game.impact.landed(Vector3(t.at.x, t.at.y, t.o.h + 1.0), true, 0.0)
			k.crime("knockdown", t.at.x, t.at.y)
		"officer":
			k.shot(t.unit, p.x, p.y, power, burning)
			Game.impact.landed(Vector3(t.at.x, t.at.y, t.o.h + 1.0), t.unit not in k.others and t.unit not in k.police, 0.0)
		"player", "theirs":
			var s := Game.session.shared
			if t.kind == "player": s.harm(-6100 - t.o.id, Shared.PLAYER, 0, dmg, power, burning)
			else:
				s.harm(s.owner(t.o), Shared.OFFICER, t.o.id, dmg, power, burning)
				k.crime("police" if t.o.shirt_hex == 0x22345e else "knockdown", t.at.x, t.at.y)
			Game.impact.landed(Vector3(t.at.x, t.at.y, t.o.h + 1.0), false, 0.0)
			if Settings.get_value("blood") and not burning: var u := (t.at as Vector2 - Vector2(p.x, p.y)).normalized(); Game.blood.hit(t.at.x, t.at.y, t.o.h, u.x, u.y, minf(power, 1.0), false)
		"dummy": Game.sandbox.hit(t.unit, p.x, p.y, power)
		"vehicle":
			var was: float = t.o.burn
			k.damage(t.o, dmg, "shot"); Game.impact.landed(Vector3(t.at.x, t.at.y, t.o.h + 1.0), was <= 0.0 and t.o.burn > 0.0, 0.0); Game.damage.shot(t.o, Vector2(p.x, p.y))
		"box": Game.sandbox.knock(t.o, _dir() * (4.0 + power * 5.0), p.h + 1.0)
		"camera": Game.cameras.smash(t.o)
		"ware": Game.marks.strike(t.o, dmg)
## How far a shot goes along `dir`, and what it hits: { d, t } (t null: a wall or nothing). Someone
## well above or below is only hit when aimed at (want).
func _ray(from: Vector2, h: float, dir: Vector2, most: float, list: Array[Dictionary], want := {}) -> Dictionary:
	var best := { "d": most, "t": null }
	for t in list:
		if absf(t.o.h - h) > 4.0 and not is_same(t, want): continue
		var q: Vector2 = t.at - from
		if t.kind == "vehicle":
			var c: CarBody = t.o
			var o := (-q).rotated(-c.yaw)
			var d := dir.rotated(-c.yaw)
			var a := 0.0
			var b: float = best.d
			for e: Array in [[o.x, d.x, c.L / 2], [o.y, d.y, c.W / 2]]:
				if absf(e[1]) < 1e-6:
					if absf(e[0]) > e[2]: b = -1.0
				else:
					var s0: float = (-e[2] - e[0]) / e[1]
					var s1: float = (e[2] - e[0]) / e[1]
					a = maxf(a, minf(s0, s1)); b = minf(b, maxf(s0, s1))
			if a > 0.0 and a <= b and a < best.d: best = { "d": a, "t": t }
		else:
			var along := q.dot(dir)
			if along > 0.0 and along < best.d and absf(q.cross(dir)) < (0.6 if t.kind == "ware" else 0.45): best = { "d": along, "t": t }
	var s := 0.5
	var slope: float = (want.o.h - h) / maxf(1.0, from.distance_to(want.at)) if want and absf(want.o.h - h) > 1.0 else 0.0
	while s < best.d:
		if Game.map.shot_blocked(from.x + dir.x * s, from.y + dir.y * s, h + 0.8 + slope * s): return { "d": s, "t": null }
		s += 0.5
	return best
## The target nearest the line of fire within 12 degrees; with the mouse, what is under the
## crosshair comes first. From a vehicle without mouse, whatever is nearest.
func _aim_at(list: Array[Dictionary], most: float) -> Dictionary:
	var p := Game.player
	var k := Game.classic
	var me := Vector2(p.x, p.y)
	var free := p.mode == PlayerBody.CAR and k.aim == Vector2.INF
	var yaw := (k.aim - me).angle() if p.mode == PlayerBody.CAR and not free else p.yaw
	var best := {}
	var score := INF
	for t in list:
		var d := me.distance_to(t.at)
		if d > most or d < 0.3: continue
		var a := absf(angle_difference(yaw, (t.at - me).angle()))
		var s := a * 30.0 + d * 0.05
		if free:
			if absf(t.o.h - p.h) > 4.0 and not (t.kind == "vehicle" and t.o.police): continue
			if t.kind in ["ped", "camera", "ware"] or t.kind == "vehicle" and not (t.o as CarBody).police: continue
			s = d
		elif a > maxf(0.21, atan2(t.r, d)): continue
		if t.kind == "camera": s += 12.0       # after everyone else
		if k.aim != Vector2.INF and t.at.distance_to(k.aim) < t.r + 1.2: s = -10.0 + t.at.distance_to(k.aim)
		if s < score: score = s; best = t
	return best
func fire() -> void:
	var p := Game.player
	var k := Game.classic
	var w: Dictionary = LIST[current]
	var driving := p.mode == PlayerBody.CAR
	if driving and current not in FROM_CAR and not (current == "gift" and Magic.is_sleigh(p.car)): Bus.note.emit("Only the pistol or the submachine gun from the wheel."); k.cool = 1.0; return
	k.cool = w.cool
	k.fired = 0.0
	if w.kind != "flame" or _flick <= 0.0: Game.sound.play(w.sound, p.x, p.y, p.h + 1.3, -3.0); _flick = 0.22
	match w.kind:
		"melee": _hit(w)
		"gun": _shoot(w, driving); _move(5, minf(0.2, w.cool))
		"throw": _throw()
		"rocket":
			var dir := _dir()
			var at := Vector2(p.x, p.y) + dir * 1.2
			Game.fx.flash(at.x, at.y, p.h + 1.4, 0.7); Game.fx.smoke(p.x - dir.x, p.y - dir.y, p.h + 1.3, 1.0, 1.6, Effects.STEAM, 0.5)
			# At something in the air, or at the ground from up there, it goes up or down.
			var best := _aim_at(targets(p.x, p.y, 70.0).filter(func(t: Dictionary) -> bool: return absf(t.o.h - p.h) > 4.0), 68.0)
			var rise := 0.0
			if best: dir = (best.at - Vector2(p.x, p.y)).normalized(); rise = (best.o.h + 0.6 - p.h) / maxf(1.0, best.at.distance_to(at)) * 42.0
			k.shells.append({ "x": at.x, "y": at.y, "h": p.h + 1.4, "vz": rise, "mark": best.get("o"), "a": dir.angle(), "d": 0.0, "mesh": Game.fx.shell(), "v": 42.0, "r": 6.0, "dmg": 430.0, "trail": true })
			k.crime("explosive", p.x, p.y)
			_scare(60.0)
		"flame": _spray(w)
		"gift": _lob(w)
		"firework":
			var dir := _dir()
			k.shells.append({ "x": p.x + dir.x, "y": p.y + dir.y, "h": p.h + 1.5, "vz": 2.2, "a": dir.angle(), "d": 0.0, "mesh": Game.fx.shell(), "v": 30.0, "r": 4.0, "dmg": 90.0, "trail": true, "star": true, "far": w.range })
			k.crime("explosive", p.x, p.y); _scare(40.0)
	if w.kind == "gun": _fired += 1; _calm = 0.0
	if w.kind == "gun": k.stats.shots += 1; Game.feats.note("shots")
	_spend()
## A magazine nobody counts: after some shots and a moment of quiet a fresh one goes in. It never keeps
## anyone from firing.
var _fired := 0
var _calm := 0.0
func _reload(dt: float) -> void:
	_calm += dt
	if _held_id != current or current not in ["pistol", "smg"]: _fired = 0; return
	if _fired < 6 or _calm < 1.1 or _calm > 6.0 or Game.player.mode != PlayerBody.FOOT: return
	_fired = 0; Deed.me(Deed.RELOAD)
## What the arms do now (Person.move in core/src/traffic/agents.h). It starts where it can already be seen.
func _move(kind: int, time: float) -> void:
	if Deed.of(Game.player.ped) not in [Deed.NONE, Deed.ROLL, Deed.CLIMB]: Deed.play(Game.player.ped, Deed.NONE)
	if "move" in Game.player.ped: Game.player.ped.move = kind
	_whole = time; _swing = time * 0.86
func _dir() -> Vector2:
	var p := Game.player
	var a := Game.classic.aim
	return (a - Vector2(p.x, p.y)).normalized() if a != Vector2.INF and a.distance_to(Vector2(p.x, p.y)) > 0.5 else Vector2.from_angle(p.yaw)
func _scare(r: float) -> void: if Game.traffic: Game.traffic.scare(Game.player.x, Game.player.y, r, 9.0)
func _shoot(w: Dictionary, driving: bool) -> void:
	var p := Game.player
	var k := Game.classic
	var me := Vector2(p.x, p.y)
	_scare(40.0)
	var list := targets(p.x, p.y, w.range + 6.0)
	var best := _aim_at(list, w.range)
	var dir: Vector2 = (best.at - me).normalized() if best else _dir()
	var h := p.h + (1.0 if driving else 1.4)
	var muzzle := me + dir * (maxf(0.6 * Game.size, p.car.W * 0.6) if driving else 0.85 * Game.size)
	Game.fx.flash(muzzle.x, muzzle.y, h)
	k.crime("shot", p.x, p.y)
	var hits := {}
	var ends: Array[Vector3] = []
	for i in w.get("pellets", 1):
		var spread: float = w.spread
		var d := dir.rotated(randfn(0.0, spread * 0.5)) if spread > 0.0 else dir
		var hit := _ray(me, p.h, d, w.range, list, best)
		var end: Vector2 = me + d * float(hit.d)
		var low: float = p.h if not best or absf(best.o.h - p.h) < 1.0 else lerpf(p.h, best.o.h, clampf(hit.d / maxf(1.0, me.distance_to(best.at)), 0.0, 1.0))
		if not best and p.aloft: low = Helis.top_below(end.x, end.y, p.h) - 1.0
		Game.fx.tracer(Vector3(muzzle.x, muzzle.y, h), Vector3(end.x, end.y, low + 1.0))
		ends.append(Vector3(end.x, end.y, low + 1.0))
		if hit.t == null:
			if Game.map.wet(end.x, end.y) == 1 and low < 1.0: Game.fx.splash(end.x, end.y, 0.12)
			continue
		if i == 0 and Game.feats.on("boom"): Game.fx.explosion(end.x, end.y, p.h, 0.4); k.blast(end.x, end.y, p.h + 0.6, 3.2, 170.0, p.car)
		if hit.t.kind == "vehicle": Game.fx.flash(end.x, end.y, low + 0.9, 0.14)
		hits[hit.t] = hits.get(hit.t, 0) + 1
	if Game.session: Game.session.shared.shot(LIST.keys().find(current), Vector3(muzzle.x, muzzle.y, h), ends)
	for t: Dictionary in hits:
		if t.kind == "vehicle": Game.sound.play("hit_metal", t.at.x, t.at.y, p.h + 1.0, -6.0)
		strike(t, w.dmg * hits[t], w.power * (0.6 + 0.4 * minf(3.0, hits[t])))
## By hand. Standing: right, left, and a kick; whoever walks or runs pushes instead.
func _hit(w: Dictionary) -> void:
	var p := Game.player
	var k := Game.classic
	var way := "bat"
	if current == "fist":
		if p.speed() > 0.6: way = "run" if p.speed() > 3.2 else "push"
		else:
			_combo = (_combo + 1) % 3 if k._t - _combo_at < 1.4 else 0
			_combo_at = k._t
			way = "kick" if _combo == 2 else "punch"
	match way:
		"bat": _move(3, 0.45)
		"kick": _move(7, 0.52); k.cool = 0.62
		"punch": _left = _combo == 1; _move(2 if _left else 1, 0.32); k.cool = 0.36
		_: _move(6, 0.42); k.cool = 0.5
	var me := Vector2(p.x, p.y)
	var reach: float = w.range + (0.25 if way == "kick" else 0.0)
	var best := {}
	var near := INF
	for t in targets(p.x, p.y, 8.0):
		var d: float = (t.o as CarBody).distance_to_point(p.x, p.y) if t.kind == "vehicle" else me.distance_to(t.at)
		if d > reach or d > near or absf(t.o.h - p.h) > 1.5: continue
		if t.kind != "vehicle" and absf(angle_difference(p.yaw, (t.at - me).angle())) > 0.9: continue
		if t.kind == "vehicle" and (t.o as CarBody).distance_to_point(p.x + cos(p.yaw) * w.range, p.y + sin(p.yaw) * w.range) > 0.3: continue
		if way in ["push", "run"] and (t.kind == "ped" and t.o.ride or t.kind not in ["ped", "officer", "dummy", "box"]): continue
		best = t; near = d
	if best.is_empty(): return
	var pushes := way in ["push", "run"]
	Game.sound.play("hit_metal" if best.kind == "vehicle" else "body" if pushes else "punch", best.at.x, best.at.y, p.h + 1.0, -8.0 if pushes else -3.0)
	if not pushes: Game.impact.landed(Vector3(best.at.x, best.at.y, best.o.h + 1.2), false, { "punch": 0.045, "kick": 0.06, "bat": 0.075 }[way])
	if best.kind == "box": Game.sandbox.knock(best.o, Vector2.from_angle(p.yaw) * { "push": 2.0, "run": 3.5, "punch": 1.5, "kick": 4.0, "bat": 5.0 }[way], p.h + 0.7); return
	if best.kind in ["ped", "officer", "dummy"]:
		var far: bool = Game.feats.on("punch")
		var last: Variant = k.downed.back() if far and k.downed else null
		if best.kind == "dummy":
			if far: Game.sandbox.hit(best.unit, p.x, p.y, 1.5)
			else: Game.sandbox.blow(best.unit, way, p.x, p.y)
			return
		# Santa has a word with whoever does this, at once.
		var santa: bool = best.kind == "ped" and best.o.is_santa() and not pushes
		if not far and not santa and not k.blow(best.o, best.unit, way, p.x, p.y, 3.0 if Game.feats.on("triple") else 1.0):
			if not pushes: k.crime("brawl", p.x, p.y)
			return
		if best.unit: best.unit.hp = 1
		strike(best, w.dmg, 1.5 if far else maxf(w.power, 0.8 if way == "kick" else 0.0))
		if far and k.downed and not is_same(k.downed.back(), last): Game.feats.launch(me)
	else: strike(best, w.dmg, w.power)
	k.crime("brawl", p.x, p.y)
func _throw() -> void:
	var p := Game.player
	var a := Game.classic.aim
	var far := clampf(Vector2(p.x, p.y).distance_to(a), 3.0, LIST[current].range) if a != Vector2.INF else 14.0
	var dir := _dir()
	var t := 0.35 + far / 18.0
	var node := model(current)
	node.scale = Vector3.ONE * 1.6
	add_child(node)
	_move(4, 0.4)
	_thrown.append({ "id": current, "x": p.x + dir.x * 0.6, "y": p.y + dir.y * 0.6, "h": p.h + 1.6, "vx": dir.x * far / t, "vy": dir.y * far / t, "vz": 4.9 * t - 1.5 / t, "t": 0.0, "node": node })
## A present in a high arc, onto what is aimed at; from the sleigh down to the street.
func _lob(w: Dictionary) -> void:
	var p := Game.player
	var me := Vector2(p.x, p.y)
	var a := Game.classic.aim
	var best := _aim_at(targets(p.x, p.y, w.range), w.range) if a == Vector2.INF else {}
	# Without a pointer the next address comes before passers-by.
	if a == Vector2.INF and Game.gifts.on:
		var home := Vector2(Game.gifts.goal.x, Game.gifts.goal.y)
		if home.distance_to(me) < w.range: a = home; best = {}
	var dir := (a - me).normalized() if a != Vector2.INF and Game.gifts.aimed(a) else (best.at - me).normalized() as Vector2 if best else _dir()
	var far := clampf(me.distance_to(best.at if best else a), 2.0, w.range) if best or a != Vector2.INF else 18.0
	var to := me + dir * far
	var g := Helis.top_below(to.x, to.y, p.h + 3.0)
	var post := Game.gifts.aimed(to)
	if post and not best: g = Game.gifts.goal.h
	var from := Vector3(p.x + dir.x, p.y + dir.y, p.h + 1.5)
	var v := Magic.lob(from, Vector3(to.x, to.y, best.o.h + 0.5 if best else g))
	var node := model("present%d" % (randi() % 3))
	node.scale = Vector3.ONE * 1.7
	add_child(node)
	Game.fx.flash(from.x, from.y, from.z, 0.4); Magic.sparkle(from.x, from.y, from.z, 6)
	_thrown.append({ "id": "gift", "x": from.x, "y": from.y, "h": from.z, "vx": v.x, "vy": v.y, "vz": v.z, "t": 0.0, "node": node })
	if post: return
	Game.classic.crime("shot", p.x, p.y)
	_scare(30.0)
func _fly(dt: float) -> void:
	for q: Dictionary in _thrown.duplicate():
		q.t += dt
		q.vz -= 9.8 * dt
		var x: float = q.x + q.vx * dt
		var y: float = q.y + q.vy * dt
		if Game.map.shot_blocked(x, y, q.h - 0.5): q.vx *= -0.35; q.vy *= -0.35
		else: q.x = x; q.y = y
		var g := Game.map.height(q.x, q.y, q.h, 0.6)
		var sea := Game.map.wet(q.x, q.y) == 1
		if sea: g = Game.map.water_level() - 0.5
		if is_nan(g): g = q.h - 1.0
		q.h += q.vz * dt
		if sea and q.h < 0.0 and not q.has("wet"):
			q.wet = true; q.vx = 0.0; q.vy = 0.0; q.node.visible = false
			Game.fx.splash(q.x, q.y, 0.35)
			if q.id == "molotov": q.node.queue_free(); _thrown.erase(q); continue      # out
		var landed: bool = q.h <= g + 0.08
		if landed: q.h = g + 0.08; q.vz = absf(q.vz) * 0.3; q.vx *= 0.5; q.vy *= 0.5
		q.node.position = World.to_godot(q.x, q.y, q.h)
		q.node.rotation = Vector3(q.t * 5.0, q.t * 3.0, 0.0) if not landed else q.node.rotation
		var done := false
		if q.id == "gift":
			# It goes off at the first thing it touches.
			done = landed or q.has("wet") or q.t > 6.0 or Game.map.shot_blocked(x, y, q.h - 0.5)
			if not done and q.t > 0.05: done = targets(q.x, q.y, 6.0).any(func(o: Dictionary) -> bool: return o.o.h - 0.3 < q.h and q.h < o.o.h + 2.3 and ((o.o as CarBody).distance_to_point(q.x, q.y) < 0.3 if o.kind == "vehicle" else o.at.distance_to(Vector2(q.x, q.y)) < 0.8))
			if done: Game.magic.burst(q.x, q.y, maxf(g, q.h - 0.3))
		if q.id == "molotov" and (landed or q.t > 4.0):
			done = true
			Game.sound.play("glass", q.x, q.y, q.h, 0.0)
			ignite(q.x, q.y, g, 2.6, 7.0)
			Game.classic.crime("arson", q.x, q.y)
		if q.id == "grenade" and q.t > 1.9:
			done = true
			if q.has("wet"): Game.fx.splash(q.x, q.y, 5.0); Game.sound.play("explosion", q.x, q.y, 0.0, -8.0, 0.7)
			else: Game.fx.explosion(q.x, q.y, g, 1.0)
			Game.classic.blast(q.x, q.y, g, 6.5, 330.0, null)
			Game.classic.crime("explosive", q.x, q.y)
		if done: q.node.queue_free(); _thrown.erase(q)
func ignite(x: float, y: float, h: float, r: float, secs: float) -> void:
	if Game.session: Game.session.shared.fire(x, y, h, r, secs)
	Game.fx.particles.add(Particles.BURN, Vector3(x, y, h + 0.04), Vector3.ZERO, Vector2(r * 0.8, r * 1.3), secs + 40.0, Color(0.012, 0.011, 0.01, 0.8), 1.0, 0.0, 0.04, 0.6)
	fires.append({ "x": x, "y": y, "h": h, "r": r, "t": secs })
	while fires.size() > 12: fires.pop_front()
	for i in 4: var q := Vector2(x, y) + Vector2.from_angle(randf() * TAU) * r * randf(); Game.blaze.catch_fire(q.x, q.y, h, true)
func _spray(w: Dictionary) -> void:
	var p := Game.player
	var dir := _dir()
	var me := Vector2(p.x, p.y)
	Game.fx.flame(p.x + dir.x * 1.1, p.y + dir.y * 1.1, p.h + 1.2, 0.2, Vector3(dir.x * 13.0, dir.y * 13.0, -0.8), 0.5)
	for t in targets(p.x, p.y, w.range + 3.0):
		var d := me.distance_to(t.at)
		if d > w.range + t.r or absf(angle_difference(dir.angle(), (t.at - me).angle())) > maxf(0.22, atan2(t.r + 0.4, maxf(d, 0.1))): continue
		if Game.map.shot_blocked(p.x + dir.x * d * 0.5, p.y + dir.y * d * 0.5, p.h + 0.8): continue
		strike(t, w.dmg, w.power, true)
	if randf() < 0.35: var far := randf_range(2.5, w.range); if not Game.map.shot_blocked(p.x + dir.x * far * 0.6, p.y + dir.y * far * 0.6, p.h + 0.8): Game.blaze.catch_fire(p.x + dir.x * far, p.y + dir.y * far, p.h, true)
	if randf() < 0.05: Game.classic.crime("arson", p.x, p.y)
func _blaze(dt: float) -> void:
	_burn -= dt
	var tick := _burn <= 0.0
	if tick: _burn = 0.25
	for f: Dictionary in fires.duplicate():
		f.t -= dt
		if f.t <= 0.0: fires.erase(f); continue
		Game.fx.fire(f.x, f.y, f.h + 0.1, f.r, minf(1.0, f.t) * f.r * 0.7, dt)
		if not tick: continue
		# Someone else's: they see to who is hurt by it, except us.
		if f.has("theirs"):
			if Game.session == null or Game.session.shared.rule != "open": continue
		else:
			for t in targets(f.x, f.y, f.r + 3.0):
				if (t.o as CarBody).distance_to_point(f.x, f.y) < f.r if t.kind == "vehicle" else t.at.distance_to(Vector2(f.x, f.y)) < f.r: strike(t, 16.0, 0.25, true)
		var p := Game.player
		if p.mode == PlayerBody.FOOT and Vector2(p.x - f.x, p.y - f.y).length() < f.r and absf(p.h - f.h) < 1.5: Game.classic.hurt_player(5.0)
		elif p.car and p.car.distance_to_point(f.x, f.y) < f.r: Game.classic.damage(p.car, 10.0, "self")

# ---------- frame ----------
func update(dt: float) -> void:
	_flick -= dt; _swing = maxf(0.0, _swing - dt)
	_fly(dt); _blaze(dt); _reload(dt)
	var p := Game.player
	var k := Game.classic
	for f: Dictionary in finds.duplicate():
		f.t += dt
		if f.gone > 0.0: f.gone -= dt
		f.node.visible = k.on and f.gone <= 0.0
		f.node.get_child(0).rotation.y = f.t * 1.8
		if not f.node.visible: continue
		if f.once and f.t > 60.0: f.node.queue_free(); finds.erase(f); continue
		if p.mode != PlayerBody.FOOT or k.frozen() or absf(p.h - f.h) > 1.5 or Vector2(p.x - f.x, p.y - f.y).length() > 1.2: continue
		if f.id == "medkit" and k.health >= 100.0 or f.id == "vest" and k.armour >= 100.0: continue
		Deed.me(Deed.GATHER if p.speed() < 0.5 else Deed.PICK_UP)
		if f.id == "medkit":
			if k.health >= 100.0: continue
			k.health = 100.0
		elif f.id == "vest":
			if k.armour >= 100.0: continue
			k.armour = 100.0
		else:
			var new := not ammo.has(f.id)
			give(f.id, f.n)
			if new and LIST[f.id].kind != "melee": current = f.id
		Game.sound.ui("pickup", -8.0)
		Bus.note.emit(EXTRAS.get(f.id, LIST[f.id].name if LIST.has(f.id) else ""))
		if f.once: f.node.queue_free(); finds.erase(f)
		else: f.gone = 75.0
	_hold()
## The weapon in the player's hand.
func _hold() -> void:
	var p := Game.player
	var k := Game.classic
	var shown := k.on and p.mode == PlayerBody.FOOT and not k.frozen() and not Game.tumble.active and (not Game.boarding.active or Game.boarding.aims)
	var hands: int = LIST[current].hands if shown else 0
	# Nobody talks with a gun in their hand. Nobody one would like to talk to.
	if Cinema.on and Game.main.film.has_meta("scene"): shown = false
	else: p.ped.aim = hands
	if "move" in p.ped:
		if not shown or _swing <= 0.0: p.ped.move = 0
		p.ped.strike = 1.0 - _swing / _whole if p.ped.move else 0.0
	if _held_id != current:
		if _held: _held.queue_free()
		_held = model(current); _held_id = current
		add_child(_held)
	_held.visible = shown and not Game.world.semantic
	if not _held.visible: return
	_held.scale = Vector3.ONE * Game.size
	# In the right fist, as the last picture had it.
	var view: Object = TrafficView.one.view if TrafficView.one else null
	if view == null or not view.has_method("grip"): _held.visible = false; return
	var g: Array = view.grip()
	var way: Vector3 = g[1] if p.ped.aim or p.ped.move else Vector3(cos(p.yaw), 0.0, -sin(p.yaw))
	var side := way.cross(Vector3.UP).normalized()
	_held.transform = Transform3D(Basis(way, side.cross(way), side) * Game.size, World.to_godot(p.x, p.y, p.h) + g[0])
