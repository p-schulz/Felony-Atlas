class_name Weapons
extends Node3D
## What the player can carry: fists, bat, guns, things to throw, a rocket launcher and a flame
## thrower. Weapons lie around the city; the police and gangs drop theirs.

## kind: melee, gun, throw, rocket, flame. spread in rad, power: how hard people are thrown,
## load: rounds in a find, hands: how it is held (PedBody.aim).
const WORDS := {
	"fist": { "name": "Fists", "kind": "melee", "hands": 0, "sound": "swing" },
	"bat": { "name": "Baseball bat", "kind": "melee", "hands": 9, "sound": "swing" },
	"pistol": { "name": "Pistol", "kind": "gun", "hands": 1, "sound": "shot" },
	"smg": { "name": "Submachine gun", "kind": "gun", "hands": 1, "sound": "smg" },
	"shotgun": { "name": "Shotgun", "kind": "gun", "hands": 2, "sound": "shotgun" },
	"rifle": { "name": "Assault rifle", "kind": "gun", "hands": 2, "sound": "rifle" },
	"molotov": { "name": "Molotov cocktail", "kind": "throw", "hands": 0, "sound": "swing" },
	"grenade": { "name": "Grenade", "kind": "throw", "hands": 0, "sound": "swing" },
	"rocket": { "name": "Rocket launcher", "kind": "rocket", "hands": 2, "sound": "launch" },
	"flame": { "name": "Flamethrower", "kind": "flame", "hands": 2, "sound": "flame" },
	"gift": { "name": "Present cannon", "kind": "gift", "hands": 2, "sound": "launch" },
	"firework": { "name": "Fireworks", "kind": "firework", "hands": 2, "sound": "launch" },
	"crowbar": { "name": "Crowbar", "kind": "melee", "hands": 9, "sound": "swing" },
	"wrench": { "name": "Pipe wrench", "kind": "melee", "hands": 9, "sound": "swing" },
}
static var LIST: Dictionary = Balance.of("weapons/weapons", WORDS)
const SEASONAL: Array[String] = ["gift", "firework"]       # not to be had all year
const FROM_CAR: Array[String] = ["pistol", "smg"]
static var FINDS: Dictionary = Balance.of("weapons/finds")
const EXTRAS := { "medkit": "First aid", "vest": "Body armour", "ammo": "Ammunition" }
## Held with both hands: how far ahead of the right one and above it the left one lies, and how much
## further out the right one is than with something short. Where a stock begins is where a shoulder is.
const REST := {
	"shotgun": Vector3(0.25, 0.025, 0.07), "rifle": Vector3(0.24, 0.045, 0.07), "rocket": Vector3(0.24, -0.02, 0.04), "flame": Vector3(0.27, -0.02, 0.05),
	"gift": Vector3(0.25, -0.06, 0.05), "firework": Vector3(0.25, -0.02, 0.05), "smg": Vector3(0.13, -0.03, 0.0), "nozzle": Vector3(0.16, 0.0, 0.0),
}

## What a gun shop screws onto a gun: once, and it stays on that kind of gun.
const PART_WORDS := {
	"silencer": { "name": "Silencer", "what": "Nobody calls the police about a cough", "for": ["pistol", "smg", "rifle"] },
	"magazine": { "name": "Large magazine", "what": "Half as many rounds again in every box", "for": ["smg", "shotgun", "rifle"] },
	"sight": { "name": "Sight", "what": "Further, and closer together", "for": ["pistol", "smg", "shotgun", "rifle"] },
}
static var PARTS: Dictionary = Balance.of("weapons/parts", PART_WORDS)
static var HUSH: float = Balance.num("weapons/effects/heard_silenced")  # m a silenced shot is heard
static var EFFECTS: Dictionary = Balance.of("weapons/effects")
static var BLASTS: Dictionary = Balance.of("weapons/blasts")

var parts := {}                    # weapon -> { part: true }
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
var sips := 0.0                    # s left with a bottle in the hand

func reset() -> void:
	for f in finds: f.node.queue_free()
	for t in _thrown: t.node.queue_free()
	finds.clear(); fires.clear(); _thrown.clear()
	ammo = { "fist": -1, "pistol": -1 }; parts = {}; _held_id = ""
	current = "pistol"
	_swing = 0.0; _after = 0.0; _acts.clear()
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
	return Props.node(id) if Props.has(id) else Node3D.new()
## For PedBody.arm: what somebody else holds is drawn with them. 0: nothing, or a library from before.
static var _arms := {}
static func arm(id: String) -> int:
	if _arms.is_empty():
		for n: String in OsmAgentView.pool_names(): if n.begins_with("arm_"): _arms[n.trim_prefix("arm_")] = _arms.size() + 1
	return _arms.get(id, 0)
## Puts it into someone's hands, the left one where it belongs.
static func hand(o: PedBody, id: String) -> void:
	if "arm" not in o: return
	o.arm = arm(id)
	rest(o, id)
static func rest(o: PedBody, id: String) -> void:
	if "rest_out" not in o: return
	var r: Vector3 = REST.get(id, REST.rifle)
	o.rest_ahead = r.x; o.rest_up = r.y; o.rest_out = r.z

# ---------- parts ----------
func has(part: String, id := current) -> bool: return parts.get(id, {}).has(part)
func fits(id: String) -> Array: return PARTS.keys().filter(func(q: String) -> bool: return id in PARTS[q]["for"] and not has(q, id))
func fit(part: String, id := current) -> void:
	if not parts.has(id): parts[id] = {}
	parts[id][part] = true
	if id == _held_id: _held_id = ""
func reach(id := current) -> float: return float(LIST[id].range) * (EFFECTS.sight_range if has("sight", id) else 1.0)
## The parts to be seen: a tube in front of the muzzle, a box on top.
func _dress(m: Node3D, id: String) -> void:
	if not parts.has(id): return
	var pts := PackedVector3Array()
	var top := -INF
	for q: MeshInstance3D in ([m] if m is MeshInstance3D else []) + m.find_children("*", "MeshInstance3D", true, false):
		var f := q.mesh.get_faces()
		pts.append_array(f)
		# What lies under the sight: from above onto the middle of the gun.
		for x: float in [0.02, 0.05, 0.08]: for k in range(0, f.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 1.0, 0.0005), Vector3.DOWN, f[k], f[k + 1], f[k + 2])
			if hit != null: top = maxf(top, hit.y)
	var tip := Vector3(-INF, 0, 0)
	for v in pts: tip.x = maxf(tip.x, v.x)
	var low := INF
	var high := -INF
	for v in pts: if v.x > tip.x - 0.004: low = minf(low, v.y); high = maxf(high, v.y)
	tip.y = (low + high) / 2.0
	if tip.x == -INF: return
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("17181b"); dark.roughness = 0.45; dark.metallic = 0.6
	var add := func(mesh: PrimitiveMesh, at: Vector3) -> MeshInstance3D:
		var o := MeshInstance3D.new()
		mesh.material = dark; o.mesh = mesh; o.position = at
		m.add_child(o)
		return o
	if has("silencer", id):
		var c := CylinderMesh.new()
		c.top_radius = 0.019; c.bottom_radius = 0.019; c.height = 0.17; c.radial_segments = 12; c.rings = 1
		(add.call(c, Vector3(tip.x + 0.07, tip.y, 0)) as MeshInstance3D).rotation.z = PI / 2.0
	if has("sight", id) and top > -INF:
		var b := BoxMesh.new()
		b.size = Vector3(0.09, 0.032, 0.026)
		add.call(b, Vector3(0.05, top + 0.014, 0))

# ---------- carrying ----------
func give(id: String, n: int) -> void:
	ammo[id] = -1 if LIST[id].load < 0 else mini(999, maxi(0, ammo.get(id, 0)) + (int(n * EFFECTS.magazine) if has("magazine", id) else n))
## A box of rounds: a find's worth for everything that takes any.
func refill() -> void: for id: String in ammo: if ammo[id] >= 0 and id not in SEASONAL: give(id, LIST[id].load)
func _low() -> bool: return ammo.keys().any(func(id: String) -> bool: return ammo[id] >= 0 and ammo[id] < 999 and id not in SEASONAL)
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
	Measure.gun(current, "hits")
	if LIST[current].kind == "gun": Game.tally.hit(); Game.classic.skills.more("shoot", Skills.HIT)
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
	k.cool = w.cool * (k.skills.edge("shoot", "pause") if w.kind == "gun" else 1.0)
	var hush := has("silencer")
	if not hush: k.fired = 0.0
	if w.kind != "flame" or _flick <= 0.0: Game.sound.play(w.sound, p.x, p.y, p.h + 1.3, -17.0 if hush else -3.0, 1.5 if hush else 1.0); _flick = 0.22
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
			if best: dir = (best.at - Vector2(p.x, p.y)).normalized(); rise = (best.o.h + 0.6 - p.h) / maxf(1.0, best.at.distance_to(at)) * BLASTS.rocket.v
			k.shells.append({ "x": at.x, "y": at.y, "h": p.h + 1.4, "vz": rise, "mark": best.get("o"), "a": dir.angle(), "d": 0.0, "mesh": Game.fx.shell(), "v": BLASTS.rocket.v, "r": BLASTS.rocket.r, "dmg": BLASTS.rocket.dmg, "trail": true })
			k.crime("explosive", p.x, p.y)
			_scare(60.0)
		"flame": _spray(w)
		"gift": _lob(w)
		"firework":
			var dir := _dir()
			k.shells.append({ "x": p.x + dir.x, "y": p.y + dir.y, "h": p.h + 1.5, "vz": 2.2, "a": dir.angle(), "d": 0.0, "mesh": Game.fx.shell(), "v": BLASTS.firework.v, "r": BLASTS.firework.r, "dmg": BLASTS.firework.dmg, "trail": true, "star": true, "far": w.range })
			k.crime("explosive", p.x, p.y); _scare(40.0)
	Measure.gun(current, "shots")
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
	_whole = time; _swing = time * 0.86; _after = GRIM if kind in [1, 2, 5] else 0.0
## How long the face stays grim after a shot or a punch, s: bared teeth are worth a look.
const GRIM := 0.4
var _after := 0.0
static var _acts: Array[Dictionary] = []          # others who strike or shoot: { ped, t, time }
## The same for anyone else.
static func act(o: PedBody, kind: int, time: float) -> void:
	if "move" not in o: return
	_acts = _acts.filter(func(q: Dictionary) -> bool: return q.ped != o)
	o.move = kind; o.strike = 0.14
	_acts.append({ "ped": o, "t": time * 0.14, "time": time })
static func _act(dt: float) -> void:
	for q in _acts.duplicate():
		q.t += dt
		if q.t >= q.time + GRIM: q.ped.move = 0; q.ped.strike = 0.0; _acts.erase(q)
		else: q.ped.strike = minf(q.t / q.time, 0.985)
func _dir() -> Vector2:
	var p := Game.player
	var a := Game.classic.aim
	return (a - Vector2(p.x, p.y)).normalized() if a != Vector2.INF and a.distance_to(Vector2(p.x, p.y)) > 0.5 else Vector2.from_angle(p.yaw)
func _scare(r: float) -> void: if Game.traffic: Game.traffic.scare(Game.player.x, Game.player.y, r, 9.0)
func _shoot(w: Dictionary, driving: bool) -> void:
	var p := Game.player
	var k := Game.classic
	var me := Vector2(p.x, p.y)
	var hush := has("silencer")
	var far := reach()
	_scare(HUSH if hush else EFFECTS.heard)
	var list := targets(p.x, p.y, far + 6.0)
	var best := _aim_at(list, far)
	var dir: Vector2 = (best.at - me).normalized() if best else _dir()
	var h := p.h + (1.0 if driving else 1.4)
	var muzzle := me + dir * (maxf(0.6 * Game.size, p.car.W * 0.6) if driving else 0.85 * Game.size)
	Game.fx.flash(muzzle.x, muzzle.y, h, 0.12 if hush else 0.35)
	if not hush or k._witnessed(p.x, p.y): k.crime("shot", p.x, p.y)
	var hits := {}
	var ends: Array[Vector3] = []
	for i in w.get("pellets", 1):
		var spread: float = w.spread * k.skills.edge("shoot", "spread") * (EFFECTS.sight_spread if has("sight") else 1.0)
		var d := dir.rotated(randfn(0.0, spread * 0.5)) if spread > 0.0 else dir
		var hit := _ray(me, p.h, d, far, list, best)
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
	if best.kind in ["ped", "officer"] and not pushes: k.skills.more("foot", Skills.BLOW)
	if best.kind in ["ped", "officer", "dummy"]:
		var far: bool = Game.feats.on("punch")
		var last: Variant = k.downed.back() if far and k.downed else null
		if best.kind == "dummy":
			if far: Game.sandbox.hit(best.unit, p.x, p.y, 1.5)
			else: Game.sandbox.blow(best.unit, way, p.x, p.y)
			return
		# Santa has a word with whoever does this, at once.
		var santa: bool = best.kind == "ped" and best.o.is_santa() and not pushes
		if not far and not santa and not k.blow(best.o, best.unit, way, p.x, p.y, (3.0 if Game.feats.on("triple") else 1.0) * k.skills.edge("foot", "fists")):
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
			Game.classic.blast(q.x, q.y, g, BLASTS.grenade.r, BLASTS.grenade.dmg, null)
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
	_flick -= dt; sips -= dt; _act(dt)
	if _swing <= 0.0: _after -= dt
	_swing = maxf(0.0, _swing - dt)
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
		if f.id == "medkit" and k.health >= 100.0 or f.id == "vest" and k.armour >= 100.0 or f.id == "ammo" and not _low(): continue
		Deed.me(Deed.GATHER if p.speed() < 0.5 else Deed.PICK_UP)
		if f.id == "medkit":
			if k.health >= 100.0: continue
			k.health = 100.0
		elif f.id == "vest":
			if k.armour >= 100.0: continue
			k.armour = 100.0
		elif f.id == "ammo": refill()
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
	if "arm" in p.ped: p.ped.arm = arm("bottle") if sips > 0.0 and p.mode == PlayerBody.FOOT else 0
	rest(p.ped, current)
	# Nobody talks with a gun in their hand. Nobody one would like to talk to.
	if Cinema.on and Game.main.film.has_meta("scene"): shown = false
	else: p.ped.aim = hands
	if "move" in p.ped:
		if not shown or _swing <= 0.0 and _after <= 0.0: p.ped.move = 0
		p.ped.strike = minf(1.0 - _swing / _whole, 0.985) if p.ped.move else 0.0
	if _held_id != current:
		if _held: _held.queue_free()
		_held = model(current); _held_id = current; _dress(_held, current)
		add_child(_held)
	# What is thrown has left the hand, and nobody drinks round a barrel.
	_held.visible = shown and not Game.world.semantic and sips <= 0.0 and not (LIST[current].kind == "throw" and p.ped.move == 4 and p.ped.strike > 0.5)
	if not _held.visible: return
	_held.scale = Vector3.ONE * Game.size
	# In the right fist, as the last picture had it.
	var view: Object = TrafficView.one.view if TrafficView.one else null
	if view == null or not view.has_method("grip"): _held.visible = false; return
	var g: Array = view.grip()
	var way: Vector3 = g[1] if p.ped.aim or p.ped.move else Vector3(cos(p.yaw), 0.0, -sin(p.yaw))
	var side := way.cross(Vector3.UP).normalized()
	_held.transform = Transform3D(Basis(way, side.cross(way), side) * Game.size, World.to_godot(p.x, p.y, p.h) + g[0])
