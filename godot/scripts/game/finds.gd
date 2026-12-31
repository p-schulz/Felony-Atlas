class_name Finds
extends Node3D
## What is hidden in a city: twenty packages on roofs, stairs, bridges, shores and in courtyards, and
## five skulls that start a rampage: one minute, one weapon, a number. The same ones in every world
## of a city.

const COUNT := 20
const SKULLS := 5
static var TIME: float = Balance.num("work/rampage/secs")
static var CASH: int = Balance.whole("money/finds/package")
static var FOUND: Dictionary = Balance.of("money/finds")
static var RAMPAGE: Dictionary = Balance.of("work/rampage")
const KINDS := [["smg", "gang", 12], ["rocket", "vehicle", 8], ["bat", "gang", 8], ["shotgun", "gang", 10], ["grenade", "vehicle", 6]]

var packages: Array[Vector3] = []
var skulls: Array[Vector3] = []
var got := {}                      # package -> true
var won := {}                      # skull -> true
var run := {}                      # the rampage: { i, weapon, what, n, count, t, arms, gun, base }
var _nodes := {}
var _look := 0.0
var _gang: Array[Classic.Unit] = []
var _next := 0.0
var _rest := 0.0                   # until a skull works again
var _box: BoxMesh
var _paper: StandardMaterial3D
var _tape: StandardMaterial3D
var _red: StandardMaterial3D

func clear() -> void:
	for k: int in _nodes: _nodes[k].queue_free()
	_nodes.clear(); packages.clear(); skulls.clear(); got.clear(); won.clear(); run = {}; _gang.clear()
func setup() -> void:
	clear()
	var o := Game.world.objects
	var high: Array[Vector3] = []
	var low: Array[Vector3] = []
	var shore: Array[Vector3] = []
	for s: Dictionary in o.get("stairs", []):
		var e: Array = s.path
		if e: high.append(Vector3(e[-1].x, e[-1].y, e[-1].h))
	for s: Dictionary in o.get("roof_links", []):
		var e: Array = s.path
		if e: high.append(Vector3(e[-1].x, e[-1].y, e[-1].h)); high.append(Vector3(e[e.size() / 2].x, e[e.size() / 2].y, e[e.size() / 2].h))
	for q in Game.boats._shore: shore.append(Vector3(q.x - cos(q.z) * 1.4, q.y - sin(q.z) * 1.4, 0.0))
	for q in Game.jobs._walks: if Game.map.near_lane(q.x, q.y, 22.0, false) < 0 or q.h > 3.0: low.append(Vector3(q.x, q.y, q.h))
	var all: Array[Vector3] = []
	for q in Game.jobs._walks: all.append(Vector3(q.x, q.y, q.h))
	for gap: float in [70.0, 40.0, 20.0, 8.0]:
		_fill(packages, high, 9, gap); _fill(packages, shore, 12, gap); _fill(packages, low, COUNT, gap)
	for gap: float in [30.0, 10.0]: _fill(packages, all, COUNT, gap)
	for gap: float in [130.0, 60.0, 20.0]: _fill(skulls, all, SKULLS, gap)
func _fill(to: Array[Vector3], from: Array[Vector3], most: int, gap: float) -> void:
	if to.size() >= most: return
	var lim := Game.world.half - 14.0
	var salt := 3 if is_same(to, packages) else 11
	for q: Vector3 in Places.shuffled(from, salt):
		if to.size() >= most: return
		if absf(q.x) > lim or absf(q.y) > lim or Vector2(q.x, q.y).distance_to(Game.jobs.booth_at) < 30.0: continue
		if to.any(func(r: Vector3) -> bool: return Vector2(r.x - q.x, r.y - q.y).length() < gap): continue
		var h := Game.map.height(q.x, q.y, q.z + 0.3, 1.0)
		if is_nan(h) or absf(h - q.z) > 1.2 or not Jobs.roomy(Game.map, q.x, q.y, h) or Game.map.wet(q.x, q.y) == 1: continue
		to.append(Vector3(q.x, q.y, h))

func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	visible = k.on and not Game.world.semantic
	_look -= dt; _rest -= dt
	if _look <= 0.0:
		_look = 0.4
		for i in packages.size() + skulls.size():
			var skull := i >= packages.size()
			var q := skulls[i - packages.size()] if skull else packages[i]
			var on := Vector2(q.x - p.x, q.y - p.y).length() < 90.0 and (run.is_empty() and _rest <= 0.0 if skull else not got.has(i))
			if on and not _nodes.has(i): _nodes[i] = _node(q, skull)
			elif not on and _nodes.has(i): _nodes[i].queue_free(); _nodes.erase(i)
	for i: int in _nodes:
		var n: Node3D = _nodes[i]
		n.rotation.y += dt * 1.4
		n.position.y = n.get_meta("h") + 0.55 + 0.08 * sin(Game.now * 2.6 + i)
	if run: _rampage(dt); return
	if not k.on or p.mode != PlayerBody.FOOT or k.frozen() or Game.tumble.active: return
	for i: int in _nodes.keys():
		var skull := i >= packages.size()
		var q := skulls[i - packages.size()] if skull else packages[i]
		if absf(q.z - p.h) > 1.4 or Vector2(q.x - p.x, q.y - p.y).length() > 1.2: continue
		if skull:
			if Game.jobs.state != "active" and _rest <= 0.0: start(i - packages.size())
		else: _take(i)
		return
func _take(i: int) -> void:
	got[i] = true; Deed.me(Deed.GATHER if Game.player.speed() < 0.5 else Deed.PICK_UP)
	_nodes[i].queue_free(); _nodes.erase(i)
	var n := got.size()
	var cash := CASH
	var text := tr("%d of %d") % [n, packages.size()]
	if n == packages.size(): cash = FOUND.all; text += " · " + tr("all of them. Get some sleep.")
	elif n % 5 == 0:
		var arms: String = ["shotgun", "rifle", "rocket"][mini(2, n / 5 - 1)]
		cash = FOUND.fifth; Game.weapons.give(arms, 10); text += " · " + tr(Weapons.LIST[arms].name)
	Game.money += cash
	Game.feats.note("package")
	Bus.banner.emit(tr("Hidden package") + "  +" + Game.money_text(cash), text, "good")
	Game.sound.ui("pickup", -4.0)
	Game.save.due = true

# ---------- rampage ----------
func start(i: int) -> void:
	var w := Game.weapons
	var q: Array = KINDS[i % KINDS.size()]
	run = { "i": i, "weapon": q[0], "what": q[1], "n": q[2], "count": 0, "t": Game.secs(TIME), "most": Game.secs(TIME), "arms": w.ammo.duplicate(), "gun": w.current, "wrecks": Game.classic.stats.wrecks }
	w.ammo[q[0]] = -1; w.current = q[0]
	_gang.clear(); _next = 0.0
	Game.jobs.state = "active"
	Game.jobs.job = { "kind": "rampage", "title": "Rampage", "who": "tipster", "steps": [], "i": 0, "time": 0.0, "limit": run.most, "reward": 0 }
	Bus.banner.emit(tr("Rampage"), _task(), "")
func _task() -> String: return (tr("%d gang members with the %s") if run.what == "gang" else tr("%d vehicles with the %s")) % [run.n, tr(Weapons.LIST[run.weapon].name)]
func target() -> Dictionary:
	var p := Game.player
	return { "x": p.x, "y": p.y, "h": p.h, "color": 0xff4a3a, "label": tr("Rampage") + ": %d / %d" % [run.count, run.n], "booth": false, "hidden": true }
func _rampage(dt: float) -> void:
	var k := Game.classic
	var p := Game.player
	if Game.jobs.job.get("kind", "") != "rampage": end(false); return
	run.t -= dt
	Game.jobs.job.time = run.most - run.t
	Game.weapons.ammo[run.weapon] = -1
	if p.mode == PlayerBody.FOOT: Game.weapons.current = run.weapon
	if run.what == "gang":
		for u in _gang.duplicate(): if u not in k.others: _gang.erase(u); run.count += 1
		_next -= dt
		if _next <= 0.0 and _gang.size() < 6: _next = 0.9; _more()
	else: run.count = k.stats.wrecks - run.wrecks
	if run.count >= run.n: end(true)
	elif run.t <= 0.0: end(false)
func _more() -> void:
	var p := Game.player
	var f: String = Game.story.data.factions.keys()[run.i % Game.story.data.factions.size()]
	var color: int = ("0x" + str(Game.story.data.factions[f].color)).hex_to_int()
	var q := Game.jobs._pick(Game.jobs._walks, p.x, p.y, 14.0, 34.0)
	if q.is_empty() or Vector2(q.x - p.x, q.y - p.y).length() > 60.0: return
	var u := Game.classic.add_gang(f, q.x, q.y, q.h, color, "bat" if randf() < 0.4 else "pistol")
	u.awake = true; u.cool = 0.8
	_gang.append(u)
func end(ok: bool) -> void:
	var w := Game.weapons
	w.ammo = run.arms; w.current = run.gun
	for u in _gang: Game.classic.others.erase(u); if u.officer: _fade(u)
	_gang.clear()
	var i: int = run.i
	run = {}; _rest = 20.0
	if Game.jobs.job.get("kind", "") == "rampage": Game.jobs._end()
	Game.classic.heat = 0.0
	if not ok: Bus.banner.emit(tr("Rampage over"), tr("Not enough. The skull stays where it is."), "bad"); return
	var cash: int = RAMPAGE.again if won.has(i) else RAMPAGE.first
	won[i] = true
	Game.money += cash
	Game.feats.note("rampage")
	Bus.banner.emit(tr("Rampage passed") + "  +" + Game.money_text(cash), tr("%d of %d") % [won.size(), skulls.size()], "good")
	Game.save.due = true
## They lose interest and leave.
func _fade(u: Classic.Unit) -> void:
	var q := Witness.Person.new()
	q.unit = u; u.side_of = "civil"; q.role = "go"; u.officer.aim = 0
	Game.classic.others.append(u); Game.witness.people.append(q)

func _node(q: Vector3, skull: bool) -> Node3D:
	if _box == null:
		_box = BoxMesh.new(); _box.size = Vector3(0.52, 0.34, 0.38)
		_paper = _flat(Color("a8713a"), 0.25); _tape = _flat(Color("ffd84a"), 1.6); _red = _flat(Color("ff3a2a"), 1.4)
	var n := Node3D.new()
	if skull:
		var head := SphereMesh.new()
		head.radius = 0.27; head.height = 0.5; head.radial_segments = 14; head.rings = 8
		_part(n, head, _red, Vector3(0, 0.12, 0))
		var jaw := BoxMesh.new(); jaw.size = Vector3(0.28, 0.2, 0.26); _part(n, jaw, _red, Vector3(0, -0.12, 0.04))
		var hole := SphereMesh.new(); hole.radius = 0.085; hole.height = 0.17; hole.radial_segments = 8; hole.rings = 5
		var dark := _flat(Color("140404"), 0.0)
		for s: float in [-1.0, 1.0]: _part(n, hole, dark, Vector3(0.105 * s, 0.13, 0.215))
	else:
		_part(n, _box, _paper, Vector3.ZERO)
		var a := BoxMesh.new(); a.size = Vector3(0.09, 0.355, 0.395); _part(n, a, _tape, Vector3.ZERO)
		var b := BoxMesh.new(); b.size = Vector3(0.535, 0.355, 0.08); _part(n, b, _tape, Vector3.ZERO)
	n.position = World.to_godot(q.x, q.y, q.z + 0.55); n.set_meta("h", q.z)
	add_child(n)
	return n
static func _flat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = 0.7; m.emission_enabled = glow > 0.0; m.emission = c; m.emission_energy_multiplier = glow
	return m
static func _part(to: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> void:
	var i := MeshInstance3D.new()
	i.mesh = mesh; i.material_override = mat; i.position = at
	to.add_child(i)
