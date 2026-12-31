class_name Cameras
extends Node3D
## Eyes of the city, where the real ones hang. Surveillance cameras are witnesses that cannot be
## scared, only broken. Speed cameras know the limit of their street and send bills. Whoever owes
## too much is wanted. A broken one is replaced after two days.

static var SEES: float = Balance.num("police/cameras/sees")  # m, of a surveillance camera
const MOST := 90
static var FLASH: float = Balance.num("police/cameras/flash")  # m, of a speed camera
static var EASY: float = Balance.num("police/cameras/easy")  # km/h above the limit that nobody minds
static var DEBT: int = Balance.whole("police/cameras/debt")  # from here on the next flash is a matter for the police
static var REPAIR: int = Balance.whole("police/cameras/repair")  # days
static var BILLS: Array = Balance.row("police/bills")  # up to so many km/h too fast

class Eye:
	var id := 0
	var x := 0.0
	var y := 0.0
	var h := 0.0
	var yaw := 0.0
	var radar := false
	var limit := 0.0
	var broken := 0                # the day it was
	var rest := 0.0
	var blind := 0.0               # until then somebody else has it (Scanner)

var eyes: Array[Eye] = []
var owed := 0
var limit := 0.0                   # km/h where the player drives, 0: none
var _reports: Array[Dictionary] = []
var _draw: Array[MultiMeshInstance3D] = []
var _look := 0.0
var _light: OmniLight3D

func clear() -> void:
	eyes.clear(); _reports.clear(); owed = 0; limit = 0.0
	for m in _draw: m.queue_free()
	_draw.clear()
	if _light: _light.queue_free(); _light = null

# ---------- where ----------
func setup() -> void:
	clear()
	for q: Dictionary in Game.atlas.of("camera"):
		if eyes.size() >= MOST: break
		_hang(q.x, q.y, deg_to_rad(90.0 - q.dir) if q.has("dir") else NAN)
	# No data: a few near doors where money lies.
	if eyes.size() < 4:
		var doors := Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind in ["firm", "medic", "guns", "clothes"])
		for q: Dictionary in doors.slice(0, 12): _hang(q.x + cos(q.yaw) * 2.5, q.y + sin(q.yaw) * 2.5, q.yaw)
	for q: Dictionary in Game.atlas.of("radar"): _mast(Game.jobs.near_lane(q.x, q.y, 40.0), q.get("limit", 0.0))
	var want := 2 + roundi(Game.world.half / 250.0)
	if _radars() < want:
		var l := Game.jobs.lanes().duplicate()
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return hash([roundi(a.x), roundi(a.y), 31]) < hash([roundi(b.x), roundi(b.y), 31]))
		for q: Dictionary in l.slice(0, 150):
			if _radars() >= want: break
			if Game.map.speed_limit(q.x, q.y) >= 28.0: _mast(q, 0.0)
	_build()
func _radars() -> int: return eyes.filter(func(e: Eye) -> bool: return e.radar).size()
func _add(x: float, y: float, h: float, yaw: float) -> Eye:
	var e := Eye.new()
	e.id = hash([roundi(x), roundi(y)]) & 0xffffff
	e.x = x; e.y = y; e.h = h; e.yaw = yaw
	eyes.append(e)
	return e
## On the pavement next to where it is on the map; most of them hang on a house there.
func _hang(x: float, y: float, yaw: float) -> void:
	var m := Game.map
	for e in eyes: if absf(e.x - x) < 14.0 and absf(e.y - y) < 14.0: return
	# Street level: what the next lane has. Not the roof above.
	var lane := m.near_lane(x, y, 90.0, false)
	if lane < 0: return
	var base: float = m.lane(lane).h
	for i in 8:
		for k in (8 if i else 1):
			var a := k * TAU / 8.0
			var q := Vector2(x, y) + Vector2.from_angle(a) * i * 1.2
			var h := m.height(q.x, q.y, base + 0.4, 2.5)
			if is_nan(h) or absf(h - base) > 2.5 or not m.nav_free(q.x, q.y) or m.blocked(q.x, q.y, h) or m.near_lane(q.x, q.y, 1.6, false) >= 0 or m.wet(q.x, q.y) == 1: continue
			_add(q.x, q.y, h, yaw if not is_nan(yaw) else a if i else 0.0)
			return
## Beside its lane, facing the traffic.
func _mast(l: Dictionary, given: float) -> void:
	if l.is_empty(): return
	var m := Game.map
	for e in eyes: if e.radar and absf(e.x - l.x) < 120.0 and absf(e.y - l.y) < 120.0: return
	for off: float in [2.6, 3.4, 4.2, 5.2, 6.4]:
		for side: float in ([1.0, -1.0] if Game.left_hand else [-1.0, 1.0]):
			var q := Vector2(l.x, l.y) + Vector2.from_angle(l.yaw + PI / 2) * off * side
			var h := m.height(q.x, q.y, l.h + 0.2, 1.0)
			if is_nan(h) or m.blocked(q.x, q.y, h) or m.near_lane(q.x, q.y, 1.9, false) >= 0: continue
			var e := _add(q.x, q.y, h, l.yaw + PI)
			e.radar = true
			e.limit = given if given > 0.0 else maxf(20.0, m.speed_limit(l.x, l.y))
			return

# ---------- looks ----------
func _build() -> void:
	for radar: bool in [false, true]:
		var some := eyes.filter(func(e: Eye) -> bool: return e.radar == radar)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shape(radar); mm.instance_count = some.size()
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		add_child(o); _draw.append(o)
	_place()
	_light = OmniLight3D.new()
	_light.omni_range = 16.0; _light.light_energy = 0.0; _light.light_color = Color("fff2e0"); _light.visible = false
	add_child(_light)
const SEEN := 300.0                # m to which they are drawn
var _drawn_at := Vector2(1e9, 0)
func _place() -> void:
	var n := [0, 0]
	_drawn_at = Vector2(Game.world.focus.x, -Game.world.focus.z)
	for e in eyes:
		if Vector2(e.x, e.y).distance_to(_drawn_at) > SEEN + 40.0: continue
		var k := 1 if e.radar else 0
		var b := Basis(Vector3.UP, e.yaw).scaled(Vector3.ONE * (Game.size if e.radar else 1.0))
		# A broken one hangs its head.
		if e.broken: b = b * Basis(Vector3.FORWARD, 1.25 if e.radar else 0.35)
		_draw[k].multimesh.set_instance_transform(n[k], Transform3D(b, World.to_godot(e.x, e.y, e.h)))
		n[k] += 1
	for k in _draw.size(): _draw[k].multimesh.visible_instance_count = n[k]; _draw[k].visible = n[k] > 0
static func _shape(radar: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boxes: Array = [[Vector3(0, 0.75, 0), Vector3(0.3, 1.5, 0.3), "5d6468"], [Vector3(0, 1.85, 0), Vector3(0.42, 0.75, 0.5), "8d9499"], [Vector3(0.22, 2.0, 0), Vector3(0.03, 0.24, 0.3), "15181a"], [Vector3(0.22, 1.68, 0), Vector3(0.03, 0.16, 0.3), "e8ecee"]] if radar \
		else [[Vector3(0, 1.75, 0), Vector3(0.09, 3.5, 0.09), "4d5357"], [Vector3(0.2, 3.5, 0), Vector3(0.5, 0.06, 0.06), "4d5357"], [Vector3(0.5, 3.4, 0), Vector3(0.44, 0.18, 0.2), "e6e8e6"], [Vector3(0.73, 3.38, 0), Vector3(0.03, 0.13, 0.14), "101214"], [Vector3(0.52, 3.51, 0), Vector3(0.12, 0.04, 0.1), "d02a20"]]
	for b: Array in boxes:
		var m := BoxMesh.new()
		m.size = b[1]
		var a := m.get_mesh_arrays()
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(str(b[2])).srgb_to_linear()); st.set_normal(nor[i]); st.add_vertex(pos[i] + b[0])
	st.set_material(Game.world.mats.wet(Materials.shader("mast", { "class_colour": Game.world.mats.class_colour("pole") })))
	return st.commit()

# ---------- surveillance ----------
## A camera that has this spot in view, or null.
func watching(x: float, y: float, h: float) -> Eye:
	for e in eyes:
		if e.radar or e.broken or e.blind > Game.now or absf(e.x - x) > SEES or absf(e.y - y) > SEES or absf(e.h - h) > 5.0: continue
		if Vector2(e.x - x, e.y - y).length() < SEES and Game.map.sight(e.x, e.y, x, y, h + 1.3): return e
	return null
## A crime no officer has seen. True: a camera has, and someone will look at the picture.
func recorded(kind: String, base: float, x: float, y: float) -> bool:
	var p := Game.player
	var e := watching(p.x, p.y, p.h)
	if e == null or Game.feats.on("mask") or Game.scanner.nobody(): return false
	if _reports.is_empty():
		_reports.append({ "eye": e, "t": 2.5, "q": { "kind": kind, "base": base, "at": Vector2(x, y), "car": p.car, "jacket": Game.places.jacket } })
		Bus.note.emit("A camera saw that.")
	return true
func near(x: float, y: float, r: float) -> Array: return eyes.filter(func(e: Eye) -> bool: return not e.broken and absf(e.x - x) < r and absf(e.y - y) < r)
func smash(e: Eye) -> void:
	if e.broken: return
	e.broken = Game.world.day
	Game.fx.flash(e.x, e.y, e.h + (1.9 if e.radar else 3.4), 0.5)
	Game.sound.play("hit_metal", e.x, e.y, e.h + 2.0, -3.0)
	Game.save.due = true
	_place()
func blast(x: float, y: float, r: float) -> void:
	for e: Eye in near(x, y, r): if Vector2(e.x - x, e.y - y).length() < r: smash(e)

# ---------- frame ----------
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if _light and _light.visible: _light.light_energy = maxf(0.0, _light.light_energy - dt * 60.0); _light.visible = _light.light_energy > 0.0
	for q: Dictionary in _reports.duplicate():
		q.t -= dt
		# Too late for the camera itself: the picture is already gone somewhere else.
		if q.t <= 0.0: _reports.erase(q); k.reported(q.q)
	var driving := p.mode == PlayerBody.CAR and not p.aloft and not p.rides and not Boats.is_boat(p.car.type)
	_look -= dt
	if _look <= 0.0:
		_look = 0.35
		if _drawn_at.distance_to(Vector2(Game.world.focus.x, -Game.world.focus.z)) > 40.0: _place()
		limit = Game.map.speed_limit(p.x, p.y, p.h) if driving else 0.0
		for e in eyes: if e.broken and Game.world.day - e.broken >= REPAIR: e.broken = 0; _place()
		# On the run: every camera gives the place away.
		if k.on and k.level() >= 3 and k.seen > 3.0 and not Game.feats.on("mask") and not Game.scanner.nobody() and watching(p.x, p.y, p.h): k.known = Vector2(p.x, p.y); k.seen = 3.0
	if not driving: return
	var v := p.speed() * 3.6
	for e in eyes:
		if not e.radar or e.broken or e.blind > Game.now or Game.scanner.nobody(): continue
		e.rest -= dt
		var d := Vector2(e.x - p.x, e.y - p.y).length()
		if d > FLASH or absf(e.h - p.h) > 3.0: continue
		if d < p.car.W / 2 + 0.5 and p.speed() > 3.0: smash(e); k.crime("ram", e.x, e.y); continue
		if e.rest > 0.0 or v < e.limit + EASY or p.car.police or p.car.ambulance or p.car.service == 2: continue
		e.rest = 8.0
		_flash(e, v)
func _flash(e: Eye, v: float) -> void:
	_light.position = World.to_godot(e.x, e.y, e.h + 2.0); _light.light_energy = 14.0; _light.visible = true
	Game.sound.ui("shutter", -2.0)
	var over := v - e.limit
	var bill := 0
	for b: Array in BILLS: if over <= b[0]: bill = b[1]; break
	if Game.feats.on("plates"): Bus.note.emit("Flashed. The picture shows a very fast tree."); return
	owed += bill; Game.feats.note("flash")
	Game.save.due = true
	var text := Lang.t("%d in a %d zone") % [roundi(v), roundi(e.limit)]
	Bus.banner.emit(Lang.t("Flashed") + "  " + Game.money_text(bill), text + " · " + Lang.t("open bills: %s") % Game.money_text(owed), "bad")
	if owed < DEBT or not Game.classic.on: return
	Bus.note.emit("They know the number plate by now.")
	Game.classic.reported({ "kind": "ram", "base": 0.6, "at": Vector2(e.x, e.y), "car": Game.player.car, "jacket": Game.places.jacket })
## What is left to pay after paying what is there.
func settle() -> int:
	var n := mini(owed, Game.money)
	Game.money -= n; owed -= n
	if n: Game.save.due = true
	return owed

# ---------- kept ----------
func capture() -> Dictionary:
	var out := {}
	for e in eyes: if e.broken: out[e.id] = e.broken
	return { "owed": owed, "broken": out }
func restore(s: Dictionary) -> void:
	owed = s.get("owed", 0)
	var b: Dictionary = s.get("broken", {})
	for e in eyes: e.broken = b.get(e.id, 0)
	if b: _place()
