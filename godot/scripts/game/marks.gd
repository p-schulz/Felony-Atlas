class_name Marks
extends Node3D
## What contracts are about: someone who has to go (step "hit") and goods that have to break ("smash"),
## in the street or behind a door (Indoors asks for them there). Story starts and ends them.

const SURNAMES: Array[String] = ["Moll", "Lauterbach", "Okafor", "Brecht", "Santini", "Weiler", "Novak", "Hartwig", "Demir", "Fuchs", "Lindqvist", "Marek", "Quast", "Petrov", "Zeller", "Baumann", "Costa", "Ritter", "Sauer", "Voss", "Haddad", "Kranz", "Duval", "Ott"]
## What they wear: words for the texts, the colour for the jacket.
const LOOKS := { "red jacket": 0xa62626, "yellow jacket": 0xd8a51e, "green jacket": 0x2f7a3f, "white jacket": 0xd9d6cc, "blue jacket": 0x2c5aa0, "purple jacket": 0x6b3a8c, "orange jacket": 0xd9661f, "black jacket": 0x17181b }
## Boxes: x, y, z, their size, colour. hp: what it takes; a bat does 26.
const WARES := {
	"crates": { "hp": 60.0, "parts": [[0, 0.45, 0, 0.95, 0.9, 0.95, 0xd9a868], [0, 0.45, 0, 0.99, 0.12, 0.99, 0x9c6b38], [0, 0.85, 0, 0.99, 0.12, 0.99, 0x9c6b38], [0, 0.06, 0, 0.99, 0.12, 0.99, 0x9c6b38], [0.05, 1.2, 0.04, 0.72, 0.6, 0.7, 0xe6bb7c], [0.05, 1.2, 0.04, 0.75, 0.09, 0.73, 0x9c6b38]] },
	"machines": { "hp": 90.0, "parts": [[0, 0.85, 0, 0.62, 1.7, 0.7, 0x2b1d3a], [0.3, 1.25, 0, 0.06, 0.5, 0.54, 0x35c4b4], [0.36, 0.85, 0, 0.26, 0.08, 0.6, 0xc9a227], [0.3, 1.63, 0, 0.1, 0.16, 0.62, 0xe0452e], [0.31, 0.35, 0, 0.04, 0.3, 0.4, 0x15161a]] },
	"presses": { "hp": 130.0, "parts": [[0, 0.4, 0, 1.3, 0.8, 0.8, 0x3f5a4c], [-0.3, 1.0, 0, 0.5, 0.5, 0.76, 0x2f4439], [0.35, 0.88, 0, 0.5, 0.16, 0.7, 0xb9bcc0], [0.35, 0.99, 0, 0.42, 0.06, 0.56, 0xefe9d6], [-0.3, 1.3, 0.2, 0.12, 0.14, 0.12, 0xc23a2a]] },
	"showcase": { "hp": 20.0, "size": [0.62, 1.4, 1.1], "parts": [[0, 0.36, 0, 0.56, 0.72, 1.36, 0x33201a], [0, 0.03, 0, 0.6, 0.06, 1.4, 0xb08a3a], [0, 0.735, 0, 0.6, 0.03, 1.4, 0xb08a3a], [0, 0.765, 0, 0.5, 0.03, 1.28, 0x2a1238],
		[0, 1.0, 0, 0.56, 0.46, 1.36, 0xcfe6ee, "glass"], [0, 1.235, 0, 0.6, 0.025, 1.4, 0xb08a3a, "glass"],
		[0, 0.86, -0.42, 0.12, 0.17, 0.12, 0x14141a, "loot"], [0, 0.93, -0.42, 0.15, 0.03, 0.15, 0xf0c040, "loot"], [0, 0.86, 0, 0.12, 0.17, 0.12, 0x14141a, "loot"], [0, 0.93, 0, 0.15, 0.03, 0.15, 0xdfe6ea, "loot"], [0, 0.86, 0.42, 0.12, 0.17, 0.12, 0x14141a, "loot"], [0, 0.93, 0.42, 0.15, 0.03, 0.15, 0xf0c040, "loot"],
		[0.12, 0.8, -0.2, 0.09, 0.05, 0.09, 0xb8202e, "loot"], [0.12, 0.83, -0.2, 0.035, 0.03, 0.035, 0xffffff, "loot"], [0.12, 0.8, 0.2, 0.09, 0.05, 0.09, 0x1f4fb8, "loot"], [0.12, 0.83, 0.2, 0.035, 0.03, 0.035, 0xffe27a, "loot"], [-0.12, 0.8, 0.2, 0.2, 0.04, 0.05, 0xf0c040, "loot"], [-0.12, 0.8, -0.2, 0.2, 0.04, 0.05, 0xdfe6ea, "loot"]] },
	"cabinet": { "hp": 1e9, "size": [0.6, 1.3, 1.3], "parts": [[0, 0.66, 0, 0.42, 1.2, 1.1, 0x8b9288], [0, 0.04, 0, 0.5, 0.08, 1.2, 0x55594f], [0, 1.29, 0, 0.52, 0.06, 1.2, 0x6d7369], [0.22, 0.68, 0, 0.02, 1.02, 0.02, 0x3c4038], [0.225, 0.95, 0.28, 0.02, 0.2, 0.3, 0xe6e8e6], [0.23, 0.95, 0.28, 0.02, 0.06, 0.06, 0xb08a3a], [0.225, 0.72, -0.06, 0.03, 0.12, 0.04, 0x202326]] },
	"barrels": { "hp": 45.0, "boom": true, "parts": [[0, 0.45, 0, 0.56, 0.9, 0.56, 0xd9512c], [0, 0.62, 0, 0.6, 0.06, 0.6, 0x9c3a20], [0, 0.28, 0, 0.6, 0.06, 0.6, 0x9c3a20], [0, 0.91, 0, 0.4, 0.04, 0.4, 0x7a7d82]] } }

class Ware extends RefCounted:
	var x := 0.0
	var y := 0.0
	var h := 0.0
	var hp := 60.0
	var kind := "crates"
	var node: Node3D
	var box := CarBody.new()
	var i := 0                     # its number in the step

var man: Classic.Unit
var wares: Array[Ware] = []
var cases: Array[Ware] = []         # a jeweller's, no mission's: Indoors puts them there and takes them away
var _step := {}
var _to := Vector2.INF
var _wait := 0.0
var _runs := false
var _gone := 0.0
var _clean := true                 # as it was asked for
var _pace := 0.0                   # of the player's car, a moment ago

func on() -> bool: return man != null or not wares.is_empty()
func clear() -> void:
	if man: Game.classic.others.erase(man)
	man = null; _step = {}
	for w in wares: w.node.queue_free()
	wares.clear()

# ---------- people ----------
static func name_one(s: Dictionary, r: RandomNumberGenerator) -> void:
	if not s.has("who"): s.who = "%s. %s" % [String.chr(65 + r.randi() % 20), SURNAMES[r.randi() % SURNAMES.size()]]
	if not s.has("look"): s.look = LOOKS.keys()[r.randi() % LOOKS.size()]
func put_man(s: Dictionary, at: Vector3, yaw: float) -> Classic.Unit:
	_step = s; _to = Vector2.INF; _wait = 2.0; _runs = false; _gone = 0.0; _clean = true
	man = Game.witness.person(null, at, yaw)
	man.officer.shirt_hex = LOOKS.get(s.get("look", ""), 0xa62626)
	man.hp = 1 if at.z < Below.EDGE else 2
	return man
## Down: "good" as it was asked for, "bad" some other way; "" still about, "lost" got away.
func fate() -> String:
	if man == null or man in Game.classic.others: return "lost" if _gone > 12.0 else ""
	man = null; _way()
	return "good" if _clean else "bad"
func _way() -> void:
	var p := Game.player
	match _step.get("way", "any"):
		"melee": _clean = p.mode == PlayerBody.FOOT and Weapons.LIST[Game.weapons.current].kind == "melee"
		"quiet": _clean = Game.classic.level() == 0
func _walk(dt: float) -> void:
	var o := man.officer
	var p := Game.player
	var at := Vector2(o.x, o.y)
	var me := Vector2(p.x, p.y)
	var d := at.distance_to(me)
	if not _runs:
		var gun: bool = p.mode == PlayerBody.FOOT and Weapons.LIST[Game.weapons.current].kind != "melee"
		_runs = Game.classic.fired < 0.3 and d < 45.0 or man.hp < 2 or gun and d < 7.0 and absf(angle_difference(p.yaw, (at - me).angle())) < 0.3
		if _runs: _to = Vector2.INF; Bus.note.emit(tr("%s has seen you.") % _step.who)
	_gone = _gone + dt if d > 220.0 and _runs else 0.0
	_wait -= dt
	if _wait > 0.0 and not _runs: o.state = 1; return
	if _to == Vector2.INF or at.distance_to(_to) < 1.2:
		if not _runs and _to != Vector2.INF: _to = Vector2.INF; _wait = randf_range(2.0, 7.0); return
		var best := -INF
		for i in 12:
			var q := at + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 45.0 if _runs else 22.0)
			if not Game.map.nav_free(q.x, q.y): continue
			var s := q.distance_to(me) if _runs else randf()
			if s > best: best = s; _to = q
		if _to == Vector2.INF: _wait = 1.0; return
	Game.classic._step_officer(man, _to, dt, 4.3 if _runs else 1.35)

# ---------- goods ----------
func put_ware(kind: String, at: Vector3, yaw: float, i := 0, size := Game.size) -> Ware:
	var w := _build_ware(kind, at, yaw, i, size)
	wares.append(w)
	return w
func put_case(at: Vector3, yaw: float, size: float) -> Ware: cases.append(_build_ware("showcase", at, yaw, cases.size(), size)); return cases[-1]
func clear_cases() -> void:
	for w in cases: w.node.queue_free()
	cases.clear()
func _build_ware(kind: String, at: Vector3, yaw: float, i: int, size: float) -> Ware:
	var w := Ware.new()
	w.x = at.x; w.y = at.y; w.h = at.z; w.kind = kind; w.hp = WARES[kind].hp; w.i = i
	w.node = Node3D.new()
	for q: Array in WARES[kind].parts:
		var o := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(q[3], q[4], q[5])
		var c := Game.hex(q[6]).srgb_to_linear()
		o.mesh = b; o.position = Vector3(q[0], q[1], q[2]); o.material_override = Materials.shader("part", { "tint": Vector3(c.r, c.g, c.b), "rough": 0.7 })
		if q.size() > 7: o.set_meta("part", q[7])
		if q.size() > 7 and q[7] == "glass":
			o.material_override = _glass(); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.node.add_child(o)
	w.node.position = World.to_godot(at.x, at.y, at.z); w.node.rotation.y = yaw; w.node.scale = Vector3.ONE * size
	add_child(w.node)
	var b: Array = WARES[kind].get("size", [1.0, 0.9, 1.4])
	w.box.L = b[0] * size; w.box.W = b[1] * size; w.box.H = b[2] * size; w.box.solid_only = true
	w.box.place(at.x, at.y, at.z, yaw)
	return w
static var _pane: StandardMaterial3D
static func _glass() -> StandardMaterial3D:
	if _pane == null:
		_pane = StandardMaterial3D.new()
		_pane.albedo_color = Color(0.75, 0.9, 0.95, 0.22); _pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _pane.roughness = 0.05; _pane.metallic_specular = 0.9
	return _pane
func near(x: float, y: float, r: float) -> Array[Ware]: return (wares + cases).filter(func(w: Ware) -> bool: return absf(w.x - x) < r and absf(w.y - y) < r)
func strike(w: Ware, dmg: float) -> void:
	if w in cases: _shatter(w, dmg); return
	if w not in wares: return
	w.hp -= dmg
	Game.fx.smoke(w.x, w.y, w.h + 0.8, 0.4, 0.6, Effects.DUST, 0.35)
	Game.sound.play("body", w.x, w.y, w.h + 0.8, -5.0, 1.5)
	if w.hp > 0.0: w.node.rotation.z = randf_range(-0.06, 0.06); return
	wares.erase(w); w.node.queue_free()
	Game.sound.play("crash_1", w.x, w.y, w.h + 0.6, -3.0, 1.4)
	for i in 4: Game.fx.smoke(w.x + randf_range(-0.5, 0.5), w.y + randf_range(-0.5, 0.5), w.h + 0.5, 0.9, 1.4, Effects.DUST, 0.5)
	if w.kind in ["machines", "presses"]: Game.fx.sparks(w.x, w.y, w.h + 0.9, 14, 4.0)
	if WARES[w.kind].has("boom"): Game.fx.explosion(w.x, w.y, w.h, 0.6); Game.classic.blast(w.x, w.y, w.h + 0.5, 4.0, 160.0, null)
	Game.classic.crime("brawl", w.x, w.y)
## Glass and what lay behind it go, the cabinet stays.
func _shatter(w: Ware, dmg: float) -> void:
	if w.hp <= 0.0: return
	w.hp -= dmg
	if w.hp > 0.0: Game.sound.play("glass", w.x, w.y, w.h + 1.0, -14.0, 1.5); return
	for o in w.node.get_children(): if o.has_meta("part"): o.queue_free()
	Game.sound.play("glass", w.x, w.y, w.h + 1.0, -2.0, 1.2)
	Game.fx.sparks(w.x, w.y, w.h + 0.9 * w.box.H, 10, 2.5)
	Game.indoors.looted()
func blast(x: float, y: float, h: float, r: float) -> void:
	for w in near(x, y, r): if Vector2(w.x - x, w.y - y).length() < r and absf(w.h - h) < r: strike(w, 200.0)

# ---------- frame ----------
func update(dt: float) -> void:
	var p := Game.player
	if man and man in Game.classic.others and man.officer.h > Below.EDGE and not Game.classic.frozen(): _walk(dt)
	if p.mode == PlayerBody.CAR and not p.aloft:
		for w in near(p.x, p.y, 8.0): if _pace > 3.0 and w.box.distance_to_point(p.x, p.y) < p.car.L and p.car.distance_to_point(w.x, w.y) < 0.95 * Game.size: strike(w, _pace * 22.0)
	_pace = p.speed() if p.mode == PlayerBody.CAR else 0.0
