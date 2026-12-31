class_name Indoors
extends Node3D
## Behind the doors: the ground floors of shops, offices, stations and halls (scripts/world/house.gd).
## Rooms are made when somebody goes in and are gone when they leave; meanwhile nothing of the city is
## drawn. They lie under their own door, 46 m deep, so map, height and routes stay what they were.

## Which house belongs to a door; for some it depends on the sign.
const HOUSES := { "food": "cafe", "medic": "pharmacy", "clothes": "boutique", "barber": "barber", "jewel": "jeweller", "guns": "gunshop", "house": "flat", "firm": "bar", "bar": "bar", "bank": "bank", "station": "precinct", "clinic": "clinic", "office": "office", "depot": "depot" }
const WORDS := { "MARKET": "market", "24/7": "market", "KIOSK": "market", "FRUIT": "market", "LIQUOR": "market", "LAUNDRY": "works", "GYM": "works", "HAIR": "barber" }
const REACH := 1.5

var door := {}                     # the place whose rooms these are, {}: outside
var house: House
var goal := {}                     # what a mission wants from here: { id, kind, guards, faction, guns, taken, foes }; kind: fetch, hit, smash, hand_in
var _root := Node3D.new()
var _lights := Rooms.Lights.new()
var _mat: ShaderMaterial
var _posts: Array[Dictionary] = []
var _desk := {}                    # where one is served
var _clerk: Classic.Unit
var _folk: Array[Dictionary] = []  # { unit, room, path, wait, v, seat }
var _loot: Node3D
var _loot_at := Vector2.ZERO
var _told := false
var _rang := false                 # a jeweller's alarm
var _grim := false                 # the one behind the counter has had enough

func _ready() -> void: add_child(_root); add_child(_lights)
func on() -> bool: return house != null
static func kind_of(q: Dictionary) -> String: return WORDS.get(q.get("word", ""), HOUSES.get(q.kind, ""))
func wants(q: Dictionary) -> bool: return goal.get("id", "") == q.id and not goal.get("taken", false)

# ---------- in and out ----------
func can(q: Dictionary) -> bool: return not on() and kind_of(q) != "" and Game.player.mode == PlayerBody.FOOT and (Settings.get_value("interiors") or wants(q))
## With the cut. False: as enter().
func go_in(q: Dictionary, then := Callable()) -> bool:
	if not can(q): return false
	Game.shutter.through(func() -> void: if enter(q) and then.is_valid(): then.call())
	return true
func go_out() -> void: Game.shutter.through(leave)
## False: this door leads nowhere, or interiors are off.
func enter(q: Dictionary) -> bool:
	var name := kind_of(q)
	var p := Game.player
	if not can(q): return false
	door = q
	house = House.make(name, Vector2(q.x, q.y), float(q.yaw) + PI, hash([q.id, 31]))
	house.plan.rooms.give(Game.map, 2)
	if _mat == null: _mat = Rooms.material(); _mat.set_shader_parameter("dim", Vector3(0.075, 0.075, 0.085))
	_mat.set_shader_parameter("lamp", _light(0.66))
	house.plan.stand(_root, _mat)
	_posts = house.posts()
	_rang = false; _grim = false
	if q.kind == "jewel": _cases()
	_people(); _goal()
	var at := house.point(1.0, 0.0)
	p.stand(at.x, at.y, House.DEPTH, house.inward)
	_told = false
	_city(true)
	Game.below.blink()
	Game.main.snap_camera()
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -6.0, 0.9)
	Game.feats.note("inside")
	return true
func leave() -> void:
	if not on(): return
	var p := Game.player
	if p.h < Below.EDGE: p.stand(door.x, door.y, door.h, float(door.yaw)); Game.below.blink(); Game.main.snap_camera(); Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -6.0, 0.8)
	_close()
func _close() -> void:
	if _rang: Game.holdup.shut[door.id] = Game.now + Holdup.SHUT; Game.feats.note("robber")
	_rang = false; Game.marks.clear_cases()
	if Game.holdup.on(): Game.holdup._end()
	for g in _folk: Game.classic.others.erase(g.unit)
	for u: Classic.Unit in goal.get("foes", []): Game.classic.others.erase(u)
	if _clerk: Game.classic.others.erase(_clerk)
	if goal.get("kind", "fetch") in ["hit", "smash"] and not goal.get("taken", false): Game.marks.clear()
	_folk.clear(); _clerk = null; _desk = {}; _posts.clear(); _loot = null
	for c in _root.get_children(): c.queue_free()
	_lights.off()
	if Game.map: OsmRooms.new().give(Game.map, 2)
	house = null; door = {}
	_city(false)
func clear() -> void: goal = {}; if on(): _close()
func _city(hidden: bool) -> void:
	var w := Game.world
	if w: w.below = hidden; w.inside = hidden; w.veil(hidden); w.apply_lighting()
func _light(by: float) -> Vector3: var c := Color(str(house.data.light)).srgb_to_linear(); return Vector3(c.r, c.g, c.b) * 1.05 * by
## Where the player counts as being for the save.
func surface() -> Vector3: return Vector3(door.x, door.y, door.h)

# ---------- a jeweller ----------
## Glass cases along the walls and in the middle. Whoever breaks one has what lay in it.
func _cases() -> void:
	var r := house.rooms[0]
	var k := house.k
	var end := r.long / 2.0 - 3.0 * k
	for side: float in [-1.0, 1.0, 0.0]:
		if side == 0.0 and r.wide < 5.6 * k: continue
		var u := -r.long / 2.0 + (2.0 if side else 2.6) * k
		while u < end:
			var at := r.point(u, side * (r.wide / 2.0 - 0.4 * k))
			var yaw := r.yaw - side * PI / 2.0 if side else r.yaw + PI
			Game.marks.put_case(Vector3(at.x, at.y, House.DEPTH), yaw, k)
			var way := house.way
			for i in way.region.size.x: for j in way.region.size.y:
				var o := (way.get_point_position(Vector2i(i, j)) - at).rotated(-yaw)
				if absf(o.x) < 0.55 * k and absf(o.y) < 0.95 * k: way.set_point_solid(Vector2i(i, j))
			u += (1.9 if side else 2.2) * k
## A case is empty now. The first one also wakes the police.
func looted() -> void:
	if not on(): return
	alarm()
	var c := Game.classic
	c.heat = minf(maxf(c.heat, 2.2) + 0.2, 4.4)
	var n := Game.goods.grab("gold", 1 + randi() % 2)
	Bus.note.emit(Lang.t("Jewellery: %d. A trader takes it.") % Game.goods.have.gold.n if n else Lang.t("Your pockets are full. A vehicle nearby holds more."))
	Game.sound.play("pickup", Game.player.x, Game.player.y, Game.player.h + 1.0, -6.0)
	Game.feats.note("gold")
	if _clerk and not _grim and Game.marks.cases.filter(func(w: Marks.Ware) -> bool: return w.hp <= 0.0).size() == 3:
		_grim = true
		if randf() < Game.holdup.luck: _clerk.side_of = "shop"; _clerk.gun = "pistol"; _clerk.hp = 2; _clerk.awake = true; _clerk.cool = 0.9; Bus.note.emit(Lang.t("Not today!"))
func alarm() -> void:
	if _rang or not on(): return
	_rang = true
	Game.classic.crime("robbery", door.x, door.y)
	Bus.banner.emit(Lang.t("Robbery"), Lang.t("The alarm runs. Take what fits and leave"), "")

# ---------- people ----------
func _goal() -> void:
	if not wants(door): return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([door.id, 7])
	# As far from the door as there is a room.
	var best := 0
	for i in house.rooms.size(): if house.rooms[i].at.distance_to(house.at) > house.rooms[best].at.distance_to(house.at): best = i
	_loot_at = house.spot(best, rng)
	if _loot_at == Vector2.INF: _loot_at = house.spot(0, rng)
	match goal.get("kind", "fetch"):
		"hit":
			var u := Game.marks.put_man(goal.step, Vector3(_loot_at.x, _loot_at.y, House.DEPTH), randf() * TAU)
			_folk.append({ "unit": u, "room": best, "path": PackedVector2Array(), "wait": 5.0, "v": 1.1, "seat": false })
		"smash":
			Game.marks.clear()
			for i in int(goal.step.n):
				if i in goal.broken: continue
				var at := _loot_at
				for tries in 14:
					var o := house.spot(best if tries < 8 else rng.randi() % house.rooms.size(), rng)
					if o != Vector2.INF and o.distance_to(house.at) > 2.5 * house.k and Game.marks.wares.all(func(w: Marks.Ware) -> bool: return o.distance_to(Vector2(w.x, w.y)) > 1.5 * house.k): at = o; break
				Game.marks.put_ware(goal.step.what, Vector3(at.x, at.y, House.DEPTH), rng.randf() * TAU, i, house.k)
		"hand_in":
			if _desk: _loot_at = _desk.serve
			_root.add_child(_ring(_loot_at, Game.hex(Jobs.DROP)))
		_:
			_loot = MeshInstance3D.new()
			_loot.mesh = Rooms.mesh_of("loot"); _loot.material_override = _mat; _loot.scale = Vector3.ONE * house.k
			_loot.position = World.to_godot(_loot_at.x, _loot_at.y, House.DEPTH); _root.add_child(_loot)
			_root.add_child(_ring(_loot_at, Color("ffd040")))
	goal.foes = [] as Array[Classic.Unit]
	var color: int = ("0x" + str(Game.story.data.factions[goal.get("faction", "nightshift")].color)).hex_to_int()
	for i in int(goal.get("guards", 0)):
		var at := house.spot(best if i % 2 == 0 else randi() % house.rooms.size())
		# Not at the door. In a small place as far from it as it goes.
		for tries in 12:
			var other := house.spot(best if tries % 2 == 0 else randi() % house.rooms.size())
			if at != Vector2.INF and at.distance_to(house.at) > 5.0 * house.k: break
			if other != Vector2.INF and (at == Vector2.INF or other.distance_to(house.at) > at.distance_to(house.at)): at = other
		if at == Vector2.INF: continue
		var guns: Array = goal.get("guns", ["pistol"])
		goal.foes.append(Game.classic.add_gang(goal.get("faction", "nightshift"), at.x, at.y, House.DEPTH, color, guns[i % guns.size()]))
func _ring(at: Vector2, c: Color) -> Node3D:
	var o := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.58; t.outer_radius = 0.68; t.rings = 32; t.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.9); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.disable_fog = true
	o.mesh = t; o.material_override = m; o.scale = Vector3(house.k, 0.3 * house.k, house.k); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position = World.to_godot(at.x, at.y, House.DEPTH + 0.05)
	return o
func _people() -> void:
	_desk = house.desk()
	if _desk:
		_root.add_child(_ring(_desk.serve, Game.hex(Places.KINDS[door.kind].color)))
		if _desk.staff != Vector2.INF and door.kind != "house":
			_clerk = _person(_desk.staff, float(_desk.yaw))
			if _desk.desk: _clerk.officer.state = 3
	if door.kind == "jewel" and not Game.places.is_open(door): Game.classic.others.erase(_clerk); _clerk = null; return
	var jail: bool = goal.get("guards", 0) > 0 and wants(door)       # those who work here have gone home
	if jail: return
	for q in _posts:
		if q.at == _desk.get("at", Vector2.INF) or not q.desk or randf() < 0.45: continue
		_folk.append({ "unit": _person(q.staff, float(q.yaw), true), "room": q.room, "path": PackedVector2Array(), "wait": 0.0, "v": 1.2, "seat": true })
	# Someone in the chair, someone behind it with scissors.
	for c: Array in house.plan.props.get("barber_chair", []):
		if randf() < 0.45: continue
		var here := Vector2(c[0].x, c[0].y)
		var r := house.rooms.find_custom(func(m: Rooms.Room) -> bool: return Geometry2D.is_point_in_polygon(here, m.corners()))
		for who: Array in [[0.2, true], [0.98, false]]:
			var u := _person(here + Vector2.from_angle(c[1]) * float(who[0]) * house.k, float(c[1]) + PI, not who[1])
			if not who[1]: u.officer.aim = Cast.TALK
			_folk.append({ "unit": u, "room": r, "path": PackedVector2Array(), "wait": 0.0, "v": 1.2, "seat": who[1], "busy": not who[1] })
	for i in int(house.data.guests):
		var r := 0 if randf() < 0.6 else randi() % house.rooms.size()
		var at := house.spot(r)
		if at == Vector2.INF: continue
		_folk.append({ "unit": _person(at, randf() * TAU, r != 0), "room": r, "path": PackedVector2Array(), "wait": randf_range(0.0, 8.0), "v": randf_range(0.9, 1.3), "seat": false })
	# At a bar: some lean on it between the stools, facing whoever pours.
	for c: Array in house.plan.props.get("bar", []) + house.plan.props.get("bar_pub", []) if door.kind in ["bar", "firm"] else []:
		for side: float in [-1.2, 1.2, -0.4]:
			var spot := Vector2(c[0].x, c[0].y) + Vector2(LEAN, side).rotated(c[1]) * house.k
			if randf() < 0.4 or _desk and spot.distance_to(_desk.serve) < 0.75 * house.k: continue
			var u := _person(spot, float(c[1]) + PI)
			Deed.play(u.officer, Deed.RAIL)
			_folk.append({ "unit": u, "room": 0, "path": PackedVector2Array(), "wait": 0.0, "v": 1.0, "seat": false, "busy": true })
	for g in _folk: if g.seat: g.unit.officer.state = 3
const LEAN := 0.80                 # m from the middle of a bar to where they stand
func _person(at: Vector2, yaw: float, staff := false) -> Classic.Unit:
	var u := Game.witness.person(null, Vector3(at.x, at.y, House.DEPTH), yaw)
	if house.data.get("uniform", false) and (staff or at == _desk.get("staff", Vector2.INF)): u.officer.shirt_hex = 0x22345e
	return u
## The one behind the counter, for a robbery; from then on they are its business.
func give_clerk() -> Classic.Unit: var u := _clerk; _clerk = null; return u
## And back again, with nerves.
func take(u: Classic.Unit) -> void: u.officer.aim = 0; _folk.append({ "unit": u, "room": 0, "path": PackedVector2Array(), "wait": 2.0, "v": 4.2, "seat": false })
func _walk(dt: float) -> void:
	var p := Game.player
	var me := Vector2(p.x, p.y)
	var fled: bool = Game.classic.fired < 0.4 or _rang
	var dances: bool = door.kind in ["bar", "firm"]
	for g in _folk.duplicate():
		var u: Classic.Unit = g.unit
		if u not in Game.classic.others: _folk.erase(g); continue
		var o := u.officer
		var at := Vector2(o.x, o.y)
		if fled and g.v < 4.0:
			g.v = 4.4; g.seat = false; g.erase("busy"); o.aim = 0; Deed.play(o, Deed.NONE); g.wait = 0.0; g.path = PackedVector2Array()
		if g.seat or g.get("busy", false): continue
		if g.path.is_empty():
			o.state = 1; g.wait -= dt
			# Music, a drink and nobody who knows them.
			if g.wait > 0.0:
				if dances and g.wait > 2.0 and Deed.of(o) == Deed.NONE and hash(o.id) % 2 == 0: Deed.play(o, Deed.DANCE)
				continue
			if Deed.of(o) == Deed.DANCE: Deed.play(o, Deed.NONE)
			g.wait = randf_range(3.0, 14.0) if g.v < 4.0 else randf_range(0.5, 2.0)
			var to := Vector2.INF
			for i in 6 if g.v > 4.0 else 1:
				var q := house.spot(g.room if randf() < 0.75 and g.v < 4.0 else randi() % house.rooms.size())
				if q != Vector2.INF and (to == Vector2.INF or q.distance_to(me) > to.distance_to(me)): to = q
			if to != Vector2.INF: g.path = house.path(at, to)
			continue
		var next: Vector2 = g.path[0]
		var d := at.distance_to(next)
		if d < 0.12: g.path.remove_at(0); continue
		var dir := (next - at).angle()
		var m: float = minf(d, g.v * house.k * dt)
		if g.v < 4.0 and (at + Vector2.from_angle(dir) * 0.5).distance_to(me) < 0.6 * house.k: o.state = 1; continue
		o.state = 0; o.pace = clampf((g.v - 2.0) / 2.5, 0.0, 1.0); o.gait += m * PedBody.stride(o.pace, 0) / house.k
		o.place(o.x + cos(dir) * m, o.y + sin(dir) * m, House.DEPTH, lerp_angle(o.yaw, dir, minf(1.0, dt * 9.0)))
	if _clerk:
		if _clerk not in Game.classic.others: _clerk = null
		elif _clerk.side_of != "civil": pass
		elif not _desk.desk: var o := _clerk.officer; o.state = 1; o.place(o.x, o.y, o.h, lerp_angle(o.yaw, (me - Vector2(o.x, o.y)).angle() if me.distance_to(Vector2(o.x, o.y)) < 5.0 else float(_desk.yaw), minf(1.0, dt * 5.0)))

# ---------- frame ----------
## What the button does here: "desk", "door" or "".
func near() -> String:
	if not on(): return ""
	var me := Vector2(Game.player.x, Game.player.y)
	if _desk and me.distance_to(_desk.serve) < REACH * maxf(0.7, house.k): return "desk"
	return "door" if me.distance_to(house.at) < REACH * maxf(0.7, house.k) else ""
func use() -> bool:
	match near():
		"desk": serve()
		"door": go_out()
		_: Bus.note.emit(Lang.t("Nothing here. The way out has a green sign."))
	return true
func serve() -> void:
	if Game.holdup.on(): return
	var q := door.duplicate()
	q.x = _desk.serve.x; q.y = _desk.serve.y; q.h = House.DEPTH; q.yaw = _desk.yaw
	if Game.holdup.closed(q): Bus.note.emit(Lang.t("Closed. They remember you.")); return
	if _clerk == null and door.kind in Holdup.CASH and not Game.trade.firms.has(door.id):
		Game.places._at = q
		Game.places._ask(Game.places.title(door), [[Lang.t("Empty the till"), func() -> void: Game.holdup.start(q, true)]] as Array[Array], Lang.t("Nobody at the counter."))
		return
	Game.places.counter(q)
func update(dt: float) -> void:
	if not on(): return
	var p := Game.player
	if p.h > Below.EDGE or p.mode != PlayerBody.FOOT: _close(); return
	# Out is through the door, as in.
	var o := (Vector2(p.x, p.y) - house.at).rotated(-house.inward)
	if o.x < -0.08 and not Game.tumble.active and not Game.classic.frozen(): go_out(); return
	_lights.step(dt, house.plan.lamps, Color(str(house.data.light)), 0.95 if Game.world.lights.full else 1.35)
	_walk(dt)
	if _rang: Game.classic.seen = minf(Game.classic.seen, 5.0)
	if _loot and Vector2(p.x, p.y).distance_to(_loot_at) < 1.1 * maxf(0.7, house.k):
		goal.taken = true; _loot.queue_free(); _loot = null; Deed.me(Deed.OPEN)
		Game.sound.play("pickup", p.x, p.y, p.h + 1.0, -4.0)
	elif wants(door):
		match goal.get("kind", "fetch"):
			"hand_in": if Vector2(p.x, p.y).distance_to(_loot_at) < 1.2 * maxf(0.7, house.k): goal.taken = true; Game.sound.play("pickup", p.x, p.y, p.h + 1.0, -4.0, 0.8)
			"smash":
				for i in int(goal.step.n): if i not in goal.broken and not Game.marks.wares.any(func(w: Marks.Ware) -> bool: return w.i == i): goal.broken.append(i)
				goal.taken = goal.broken.size() >= int(goal.step.n)
			"hit": goal.fate = Game.marks.fate(); goal.taken = goal.fate in ["good", "bad"]
	if not _told and near() == "desk":
		_told = true
		Bus.note.emit("%s · %s" % [Game.places.title(door), Lang.t("press %s") % Signs.hint("use", JOY_BUTTON_Y) if not Game.touch else Lang.t("Enter")])
