class_name Lifts
extends Node3D
## What goes up tall buildings on the outside (core/src/gen/lifts.cpp says where): service lifts to the
## roof, hoists on building sites, and platforms on ropes, from which somebody washes the windows. The
## player rides all of them, and may do the washing for money.

const SPEED := { "lift": 3.6, "hoist": 2.4, "cradle": 1.7 }      # m/s
const CALM := 0.6                  # a worker is in no hurry
const COMES := 7.0                 # m: whoever stands so close to the door need not call it
const NEAR := 1.9                  # m to the door
const PANES := 6
const PANE := 15                   # money for each, and the bonus for all of them in time
const BONUS := 60
const SOAP := 1.3                  # s for one pane
const SEEN := 420.0
const VESTS: Array[int] = [0xe8711c, 0xd8e02a, 0x2f5f9e]

class Cabin:
	var kind: String
	var at: Vector3                # map frame, z: the floor at the bottom
	var top: float
	var roof: Vector3              # where one steps out above
	var yaw: float                 # away from the wall
	var z: float
	var goal: float
	var v := 0.0
	var idle := 0.0
	var node: MeshInstance3D
	var ped: PedBody               # who works on it
	func out() -> Vector2: return Vector2.from_angle(yaw)
	func door() -> Vector2: return Vector2(at.x, at.y) + out() * 1.5
	func below() -> bool: return z < at.z + 0.05
	func above() -> bool: return z > top - 0.05

var all: Array[Cabin] = []
var cab: Cabin                     # the one the player is in
var shift := {}                    # washing: { panes: [{ z, side, node, t }], t, done }
var _want := 0.0
var _told: Cabin
var _look := 0.0
var _hum := AudioStreamPlayer3D.new()
var _lamp := OmniLight3D.new()       # in the roof of the cabin that is nearest
var _mesh := {}

func clear() -> void:
	_stop_shift()
	for c in all: c.node.queue_free()
	all.clear(); cab = null; _told = null
func setup() -> void:
	clear()
	for q: Dictionary in Game.world.objects.get("lifts", []):
		var c := Cabin.new()
		c.kind = q.kind; c.at = Vector3(q.x, q.y, q.h); c.top = q.top; c.yaw = q.yaw
		var r := Vector2(q.x, q.y) - c.out() * float(q["in"])
		var h := Game.map.height(r.x, r.y, q.roof + 0.4, 1.2)
		if is_nan(h) or absf(h - q.roof) > 1.0: continue       # no roof to stand on after all
		c.roof = Vector3(r.x, r.y, h)
		c.z = lerpf(c.at.z, c.top, _dice(c, 1)) if c.kind == "cradle" else c.at.z if _dice(c, 2) < 0.6 else c.top
		c.goal = c.z; c.idle = 3.0 + 12.0 * _dice(c, 3)
		c.node = MeshInstance3D.new()
		c.node.mesh = _body(c.kind)
		c.node.rotation.y = c.yaw; c.node.visibility_range_end = SEEN
		# As tall as people are; how wide it is the mast decides.
		c.node.scale.y = lerpf(1.0, Game.size, 0.8)
		c.node.position = World.to_godot(c.at.x, c.at.y, c.z)
		add_child(c.node)
		all.append(c)
	if _hum.get_parent() == null: add_child(_hum); add_child(_lamp)
	_lamp.omni_range = 4.5; _lamp.light_color = Color("ffe9c4"); _lamp.light_specular = 0.3; _lamp.visible = false
	_hum.stop()
	_hum.bus = "World"; _hum.unit_size = 6.0; _hum.max_distance = 60.0; _hum.stream = Game.sound._streams.get("tram")
static func _dice(c: Cabin, salt: int) -> float: return (hash([roundi(c.at.x), roundi(c.at.y), salt]) % 1000) / 1000.0

# ---------- riding ----------
func on() -> bool: return cab != null
## The lift whose door the player stands at, above or below.
func near() -> Cabin:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.swim or p.air or Game.tumble.active: return null
	for c in all: if _at_door(c, NEAR): return c
	return null
func _at_door(c: Cabin, r: float) -> bool:
	var p := Game.player
	if absf(c.at.x - p.x) > 12.0 or absf(c.at.y - p.y) > 12.0: return false
	if absf(p.h - c.at.z) < 1.2:
		var d := (Vector2(p.x, p.y) - Vector2(c.at.x, c.at.y)).rotated(-c.yaw)
		return d.x < r + 0.8 and absf(d.y) < r + (0.6 if c.kind == "cradle" else 0.0)
	return absf(p.h - c.roof.z) < 1.4 and Vector2(p.x - c.roof.x, p.y - c.roof.y).length() < r + 0.4
func use() -> bool:
	if on(): _leave_by_hand(); return true
	var c := near()
	if c == null: return false
	var up := absf(Game.player.h - c.roof.z) < absf(Game.player.h - c.at.z)
	var level := c.top if up else c.at.z
	if absf(c.z - level) > 0.3:
		c.goal = level; c.idle = 12.0; Deed.me(Deed.USE)
		Bus.note.emit("It is on its way.")
		return true
	if c.kind != "cradle" or not _hours() or up: board(c); return true
	Game.places._at = { "x": Game.player.x, "y": Game.player.y }
	Game.places._ask(Lang.t("Work platform"), [[Lang.t("Up to the roof"), func() -> void: board(c)],
		[Lang.t("Wash windows") + " · " + Game.money_text(PANES * PANE + BONUS), func() -> void: board(c); wash(c)]] as Array[Array], Lang.t("The company pays by the pane. It does not ask for papers."))
	return true
func board(c: Cabin) -> void:
	var p := Game.player
	cab = c; c.ped = null; _want = 0.0
	c.goal = c.z if c.kind == "cradle" else c.at.z if c.above() else c.top
	c.idle = 0.7                   # the door shuts first
	p.stand(c.at.x, c.at.y, c.z, c.yaw + PI if c.kind == "cradle" else c.yaw)
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -8.0, 0.8)
	Bus.note.emit("Up and down: stick. Out: above or below." if Game.touch or Game.pad_active else "Up and down: arrow keys or W and S. Out: above or below.")
func _leave_by_hand() -> void:
	if cab.below() or cab.above() or absf(cab.z - cab.top) < 0.4: step_out()
	else: Bus.note.emit("Not here. It is a long way down.")
func step_out() -> void:
	var c := cab
	var p := Game.player
	var up := c.z > (c.at.z + c.top) / 2.0
	cab = null; c.v = 0.0; c.goal = c.z; c.idle = 14.0
	_stop_shift()
	var to := c.roof
	if not up:
		to = Vector3(c.door().x, c.door().y, c.at.z)
		for side: float in [0.0, 1.2, -1.2, 2.4, -2.4]:
			var q := c.door() + c.out().orthogonal() * side
			var h := Game.map.height(q.x, q.y, c.at.z + 0.4, 1.0)
			if is_nan(h) or Game.map.blocked(q.x, q.y, h): continue
			to = Vector3(q.x, q.y, h); break
	p.stand(to.x, to.y, to.z, c.yaw + (PI if up else 0.0))
	Game.sound.play("door_open", p.x, p.y, p.h + 1.0, -8.0, 0.8)
## Where a saved game puts whoever is on the way: at the foot of it.
func foot() -> Vector3: return Vector3(cab.door().x, cab.door().y, cab.at.z)
## The player's keys, before they are taken away. On screen up is up, whichever way the camera looks.
func steer(i: Intent) -> Intent:
	_want = i.move.dot(-Vector2.from_angle(Game.main.cam_turn - PI / 2.0)) if i.move != Vector2.ZERO else float(i.up) - float(i.down)
	if absf(_want) < 0.35: _want = 0.0
	return Intent.parked()

func update(dt: float) -> void:
	if all.is_empty(): return
	var p := Game.player
	if on() and (p.mode != PlayerBody.FOOT or Game.classic.frozen() or Game.tumble.active or Vector2(p.x - cab.at.x, p.y - cab.at.y).length() > 3.0): cab.goal = cab.z; cab = null; _stop_shift()
	var hours := _hours()
	_look -= dt
	var door: Cabin = null
	if _look <= 0.0 and not on():
		_look = 0.3
		door = near()
		if door != _told: _told = door; if door: Bus.note.emit(_hint(door))
	for c in all:
		var far := maxf(absf(c.at.x - p.x), absf(c.at.y - p.y))
		if far > SEEN: continue
		if c == cab: _drive(c, dt)
		elif far < 160.0: _work(c, dt, hours)
		_move(c, dt)
	if on():
		p.vx = 0.0; p.vy = 0.0; p.x = cab.at.x; p.y = cab.at.y; p.h = cab.z + 0.08; p.air = false; p.fall_top = p.h
		if not is_nan(p.yaw): p.ped.place(p.x, p.y, p.h, p.yaw)
		if shift: _wash(dt)
	var lit: Cabin = cab
	var best := 45.0
	if lit == null: for c in all: if c.kind != "cradle":
		var d := Vector3(c.at.x - p.x, c.at.y - p.y, (c.z - p.h) * 0.5).length()
		if d < best: best = d; lit = c
	_lamp.visible = lit != null and lit.kind != "cradle"
	if _lamp.visible: _lamp.position = World.to_godot(lit.at.x, lit.at.y, lit.z + 2.05 * lit.node.scale.y); _lamp.light_energy = lerpf(0.5, 1.6, Game.world.night)
	var loud: Cabin = cab
	if loud == null: for c in all: if absf(c.v) > 0.05 and Vector2(c.at.x - p.x, c.at.y - p.y).length() < 50.0: loud = c; break
	if loud and absf(loud.v) > 0.05 and _hum.stream:
		_hum.position = World.to_godot(loud.at.x, loud.at.y, loud.z + 1.0)
		_hum.volume_db = -14.0; _hum.pitch_scale = 0.7 + 0.12 * absf(loud.v)
		if not _hum.playing: _hum.play()
	elif _hum.playing: _hum.stop()
func _hint(c: Cabin) -> String:
	var what := Lang.t("Work platform") if c.kind == "cradle" else Lang.t("Down to the street") if absf(Game.player.h - c.roof.z) < 1.4 else Lang.t("Lift to the roof")
	return what if Game.touch else "%s: %s" % [Signs.hint("use", JOY_BUTTON_Y), what]
func _drive(c: Cabin, dt: float) -> void:
	c.idle -= dt
	if c.kind == "cradle": c.goal = c.top if _want > 0.0 else c.at.z if _want < 0.0 else c.z
	elif _want != 0.0: c.goal = c.top if _want > 0.0 else c.at.z
	# Nobody presses a button to get out of a lift that has arrived.
	elif c.idle < 0.0 and absf(c.goal - c.z) < 0.02 and (c.above() or c.below()): step_out()
func _move(c: Cabin, dt: float) -> void:
	var most: float = SPEED[c.kind] * (CALM if c != cab and c.ped else 1.0)
	var way := c.goal - c.z
	var want := 0.0 if c == cab and c.kind != "cradle" and c.idle > 0.0 else clampf(way * 2.5, -most, most)
	c.v = move_toward(c.v, want, dt * 4.0)
	if absf(way) < 0.02 and absf(c.v) < 0.1: c.z = c.goal; c.v = 0.0
	c.z = clampf(c.z + c.v * dt, c.at.z, c.top)
	c.node.position = World.to_godot(c.at.x, c.at.y, c.z)
	if c.ped:
		c.ped.place(c.ped.x, c.ped.y, c.z + 0.08, c.ped.yaw)
		c.ped.aim = 7 if c.kind == "cradle" and absf(c.v) < 0.05 else 0

# ---------- at work ----------
func _hours() -> bool: return Game.world.hour > 7.0 and Game.world.hour < 18.5 and Game.world.weather.rain < 0.2 and Game.world.weather.snow < 0.2
func _work(c: Cabin, dt: float, hours: bool) -> void:
	c.idle -= dt
	# The player waits for it: it comes.
	if _at_door(c, COMES) and Game.player.mode == PlayerBody.FOOT:
		if c.idle < 8.0: c.goal = c.top if absf(Game.player.h - c.roof.z) < absf(Game.player.h - c.at.z) else c.at.z; c.idle = maxf(c.idle, 2.0)
		if c.ped and absf(c.z - c.goal) < 0.05: c.ped = null           # a break
		return
	if c.kind == "lift": return
	if not hours:
		c.ped = null
		c.goal = c.at.z
		return
	if c.ped == null: _man(c)
	if c.idle > 0.0 or absf(c.z - c.goal) > 0.05: return
	c.idle = randf_range(7.0, 20.0)
	if c.kind == "hoist": c.goal = c.at.z if c.above() else c.top
	else: c.goal = clampf(c.z + randf_range(2.0, 4.0) * (-1.0 if randf() < 0.6 else 1.0), c.at.z + 1.0, c.top - 1.0) if c.z > c.at.z + 2.5 else c.top - 1.0
func _man(c: Cabin) -> void:
	var o := PedBody.new()
	o.id = -8200 - all.find(c); o.size = Game.size; o.scale = 1.0; o.state = 1
	o.shirt_hex = VESTS[int(_dice(c, 5) * 3.0) % VESTS.size()]
	var along := c.out().orthogonal() * (lerpf(-1.0, 1.0, _dice(c, 4)) if c.kind == "cradle" else 0.3)
	o.place(c.at.x + along.x, c.at.y + along.y, c.z, c.yaw + (PI if c.kind == "cradle" else 0.0))
	c.ped = o
func people() -> Array[PedBody]:
	var a: Array[PedBody] = []
	var p := Game.player
	for c in all: if c.ped and absf(c.at.x - p.x) < 160.0 and absf(c.at.y - p.y) < 160.0: a.append(c.ped)
	return a

# ---------- washing windows ----------
func wash(c: Cabin) -> void:
	_stop_shift()
	var lo := c.at.z + 2.0
	var hi := c.top - 1.8
	var list: Array[Dictionary] = []
	for i in PANES:
		var o := MeshInstance3D.new()
		o.mesh = QuadMesh.new(); (o.mesh as QuadMesh).size = Vector2(1.15, 1.35)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.36, 0.3, 0.2, 0.72); m.albedo_texture = Materials.texture("noise"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true; m.emission = Color(1.0, 0.72, 0.2); m.emission_energy_multiplier = 0.35
		o.material_override = m
		var z := lerpf(lo, hi, (i + randf_range(0.15, 0.85)) / PANES)
		var q := Vector2(c.at.x, c.at.y) - c.out() * (0.78 - 0.09) + c.out().orthogonal() * randf_range(-1.1, 1.1)
		o.position = World.to_godot(q.x, q.y, z + 1.3); o.rotation.y = c.yaw + PI / 2.0
		add_child(o)
		list.append({ "z": z, "x": q.x, "y": q.y, "node": o, "t": 0.0 })
	shift = { "panes": list, "left": 25.0 + PANES * 5.0 + (hi - lo) * 1.6, "done": 0 }
	Bus.banner.emit(Lang.t("Wash windows"), Lang.t("Stop beside every dirty pane."), "")
func _wash(dt: float) -> void:
	shift.left -= dt
	for q: Dictionary in shift.panes:
		if q.t >= SOAP or absf(q.z - cab.z) > 0.7 or absf(cab.v) > 0.6: continue
		q.t += dt
		Game.player.ped.aim = 7; Game.player.yaw = cab.yaw + PI
		for i in Game.fx.particles.many(dt * 60.0): Game.fx.particles.add(Particles.FOAM, Vector3(q.x + cab.out().x * 0.1, q.y + cab.out().y * 0.1, q.z + randf_range(0.8, 1.9)), Effects._around(0.3), Vector2(0.05, 0.12), 0.6, Color(1, 1, 1, 0.8))
		(q.node.material_override as StandardMaterial3D).albedo_color.a = 0.72 * (1.0 - q.t / SOAP)
		if q.t < SOAP: return
		q.node.visible = false; Game.player.ped.aim = 0
		shift.done += 1; Game.money += PANE; Game.save.due = true
		Game.sound.ui("good" if shift.done == PANES else "click", -8.0)
		if shift.done < PANES: Bus.note.emit(Lang.t("%d of %d panes") % [shift.done, PANES] + "  +" + Game.money_text(PANE)); return
		var quick: bool = shift.left > 0.0
		if quick: Game.money += BONUS
		Bus.banner.emit(Lang.t("Clean"), (Lang.t("They can see their desks again.") if quick else Lang.t("Clean, but slow. No bonus.")) + "  +" + Game.money_text(PANES * PANE + (BONUS if quick else 0)), "good")
		Game.feats.note("panes")
		_stop_shift()
		return
	Game.player.ped.aim = 0
func _stop_shift() -> void:
	if shift: for q: Dictionary in shift.panes: q.node.queue_free()
	if shift and Game.player: Game.player.ped.aim = 0
	shift = {}

# ---------- meshes ----------
## x points away from the wall, z along it.
func _body(kind: String) -> ArrayMesh:
	if _mesh.has(kind): return _mesh[kind]
	# Rails and bars in a surface of their own: with ink around them they would be nothing but ink.
	var bold := SurfaceTool.new()
	var thin := SurfaceTool.new()
	for t: SurfaceTool in [bold, thin]: t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := func(x: float, y: float, z: float, a: float, b: float, d: float, c: String) -> void:       # middle, underside; size
		var m := BoxMesh.new()
		m.size = Vector3(a, b, d)
		var s := thin if a + b + d - maxf(a, maxf(b, d)) < 0.2 else bold
		var r := m.get_mesh_arrays()
		s.set_color(Color(c).srgb_to_linear())
		for i: int in r[Mesh.ARRAY_INDEX]: s.set_normal(r[Mesh.ARRAY_NORMAL][i]); s.add_vertex(r[Mesh.ARRAY_VERTEX][i] + Vector3(x, y + b / 2.0, z))
	if kind == "cradle":
		box.call(0, 0, 0, 0.66, 0.07, 3.3, "b4babd")
		for y: float in [0.5, 1.0]:
			for x: float in [-0.32, 0.32]: box.call(x, y, 0, 0.04, 0.04, 3.3, "f0b429")
			for z: float in [-1.64, 1.64]: box.call(0, y, z, 0.66, 0.04, 0.04, "f0b429")
		box.call(0.33, 0.07, 0, 0.02, 0.2, 3.3, "b8322a")
		for x: float in [-0.32, 0.32]: for i in 5: box.call(x, 0.05, -1.64 + 0.82 * i, 0.04, 0.98, 0.04, "f0b429")
		# The winches on both ropes, buckets, a rail for the squeegees.
		for z: float in [-1.35, 1.35]: box.call(0, 0.75, z, 0.24, 0.5, 0.2, "5a6268"); box.call(0, 1.25, z, 0.05, 1.0, 0.05, "8b9094")
		box.call(0.12, 0.07, 0.85, 0.26, 0.27, 0.26, "2f5f9e"); box.call(0.12, 0.33, 0.85, 0.22, 0.02, 0.22, "dfe8ea"); box.call(0.12, 0.07, -0.9, 0.24, 0.25, 0.24, "b8322a")
	else:
		var skin := "f0b429" if kind == "hoist" else "dfe5e8"
		var trim := "6d757b"
		box.call(0, 0, 0, 1.36, 0.08, 1.46, "a5acb0"); box.call(0, 2.3, 0, 1.4, 0.07, 1.5, skin); box.call(0, 2.37, 0, 0.7, 0.16, 0.8, trim)
		for x: float in [-0.66, 0.66]: for z: float in [-0.71, 0.71]: box.call(x, 0.08, z, 0.07, 2.22, 0.07, skin)
		for z: float in [-0.71, 0.71]:
			box.call(0, 0.08, z, 1.3, 1.0, 0.03, skin); box.call(0, 1.62, z, 1.3, 0.05, 0.04, skin)
			for i in 7: box.call(-0.54 + 0.18 * i, 1.08, z, 0.018, 1.2, 0.018, trim)
		# Gates on both sides, half height; the panel with the buttons, and a stripe that warns.
		for x: float in [-0.67, 0.67]:
			box.call(x, 1.02, 0, 0.04, 0.05, 1.36, "b8322a"); box.call(x, 0.2, 0, 0.04, 0.05, 1.36, "b8322a")
			for i in 8: box.call(x, 0.2, -0.6 + 0.17 * i, 0.02, 0.84, 0.02, trim)
			box.call(x, 0.0, 0, 0.05, 0.09, 1.46, "d8c02a")
		box.call(0.2, 1.1, 0.67, 0.22, 0.34, 0.06, trim); box.call(0.2, 1.3, 0.635, 0.05, 0.05, 0.02, "3ecf5a"); box.call(0.2, 1.18, 0.635, 0.05, 0.05, 0.02, "d8402a")
		box.call(0, 2.26, 0, 0.9, 0.04, 0.16, "fff3cf")
	var plain := ShaderMaterial.new()
	plain.shader = load("res://shaders/part.gdshader")
	plain.set_shader_parameter("tint", Vector3.ONE); plain.set_shader_parameter("rough", 0.55)
	thin.set_material(Game.world.mats.wet(plain)); bold.set_material(Game.world.mats.wet(Materials.shader("part", { "tint": Vector3.ONE, "rough": 0.55 })))
	_mesh[kind] = thin.commit(bold.commit())
	return _mesh[kind]
