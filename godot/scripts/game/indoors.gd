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
var mall: Mall                     # the house, if it is one of these
var shop := {}                     # where one is served right now: the place itself, or a shop in a mall; {}: in its hall
var gates: Array[Dictionary] = []  # a mall: what lies outside of each of its exits
var _at := -1                      # which shop that is
var _slides: Array[GlassDoors] = []
var _guards: Array[Classic.Unit] = []
var _angry: Array[Classic.Unit] = []  # .. those who shoot
var _late := false                 # .. after hours: only security, and it does not know yet
var _robbed := ""                  # the shop where the alarm began
var _since := 0.0                  # s the alarm runs
var _grids: Array[Node3D] = []     # shutters on their way down
var _next_cop := 0.0
var _up := -1

func _ready() -> void: add_child(_root); add_child(_lights)
func on() -> bool: return house != null
static func kind_of(q: Dictionary) -> String: return WORDS.get(q.get("word", ""), HOUSES.get(q.kind, ""))
func wants(q: Dictionary) -> bool: return goal.get("id", "") == q.id and not goal.get("taken", false)

# ---------- in and out ----------
func can(q: Dictionary) -> bool: return not on() and (kind_of(q) != "" or q.kind == "mall") and Game.player.mode == PlayerBody.FOOT and (Settings.get_value("interiors") or wants(q))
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
	door = q; shop = q; _at = -1; mall = null
	if q.kind == "mall":
		gates = Malls.doors(q)
		mall = Mall.build(Vector2(gates[0].x, gates[0].y), float(gates[0].yaw) + PI, hash([q.hall, 31]), gates.size())
		house = mall
	else: house = House.make(name, Vector2(q.x, q.y), float(q.yaw) + PI, hash([q.id, 31]))
	house.plan.rooms.give(Game.map, 2)
	if _mat == null: _mat = Rooms.material(); _mat.set_shader_parameter("dim", Vector3(0.075, 0.075, 0.085))
	_late = false; paint()
	house.plan.stand(_root, _mat)
	_rang = false; _grim = false
	if mall: _open_mall()
	else:
		_posts = house.posts()
		if q.kind == "jewel": _cases(0)
		_people(); _goal()
	var at := house.point(1.0, 0.0)
	var yaw := house.inward
	if mall: var e: Dictionary = mall.exits[int(q.gate)]; yaw = e.yaw; at = e.at + Vector2.from_angle(yaw) * 1.2 * house.k
	p.stand(at.x, at.y, house.rooms[0].z if mall else House.DEPTH, yaw)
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
	if mall: Game.malls.out()
	if p.h < Below.EDGE: p.stand(door.x, door.y, door.h, float(door.yaw)); Game.below.blink(); Game.main.snap_camera(); Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -6.0, 0.8)
	_close()
func _close() -> void:
	# A whole mall has to sort itself out.
	if _rang and mall: for g in gates: Game.holdup.shut[g.id] = Game.now + Holdup.SHUT
	if _rang and shop: Game.holdup.shut[shop.id] = Game.now + Holdup.SHUT; Game.feats.note("robber")
	if mall: _shut_mall()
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
	house = null; door = {}; shop = {}; mall = null
	_city(false)
func clear() -> void: goal = {}; if on(): _close()
func _city(hidden: bool) -> void:
	var w := Game.world
	if w: w.below = hidden; w.inside = hidden; w.veil(hidden); w.apply_lighting()
## The light that is part of the walls: less where real lamps throw shadows, little in a closed mall.
func paint() -> void:
	if on(): _mat.set_shader_parameter("lamp", _light((0.3 if _late else 0.66) * Rooms.Lights.painted()))
func _light(by: float) -> Vector3: var c := Color(str(house.data.light)).srgb_to_linear(); return Vector3(c.r, c.g, c.b) * 1.05 * by
## Where the player counts as being for the save.
func surface() -> Vector3: return Vector3(door.x, door.y, door.h)

# ---------- a jeweller ----------
## Glass cases along the walls and in the middle. Whoever breaks one has what lay in it.
func _cases(room: int) -> void:
	var r := house.rooms[room]
	var k := house.k
	var end := r.long / 2.0 - 3.0 * k
	for side: float in [-1.0, 1.0, 0.0]:
		if side == 0.0 and r.wide < 5.6 * k: continue
		var u := -r.long / 2.0 + (2.0 if side else 2.6) * k
		while u < end:
			var at := r.point(u, side * (r.wide / 2.0 - 0.4 * k))
			var yaw := r.yaw - side * PI / 2.0 if side else r.yaw + PI
			Game.marks.put_case(Vector3(at.x, at.y, r.z), yaw, k)
			house.bar(at, yaw, Vector2(0.55, 0.95) * k, r.z)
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
	_rang = true; _since = 0.0; _robbed = shop.get("id", "")
	Game.classic.crime("robbery", door.x, door.y)
	Bus.banner.emit(Lang.t("Robbery"), Lang.t("The alarm runs. The shutters come down, and somebody is on the way") if mall else Lang.t("The alarm runs. Take what fits and leave"), "")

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
func _person(at: Vector2, yaw: float, staff := false, h: float = House.DEPTH) -> Classic.Unit:
	var u := Game.witness.person(null, Vector3(at.x, at.y, h), yaw)
	if house.data.get("uniform", false) and (staff or at == _desk.get("staff", Vector2.INF)): u.officer.shirt_hex = 0x22345e
	return u
## The one behind the counter, for a robbery; from then on they are its business.
func give_clerk() -> Classic.Unit: var u := _clerk; _clerk = null; return u
## And back again, with nerves.
func take(u: Classic.Unit) -> void: u.officer.aim = 0; _folk.append({ "unit": u, "room": mall.shops[_at].room if mall and _at >= 0 else 0, "path": PackedVector2Array(), "wait": 2.0, "v": 4.2, "seat": false })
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
			var into := 0
			for i in 6 if g.v > 4.0 else 1:
				var r: int = g.room if randf() < 0.75 and g.v < 4.0 else randi() % (3 if mall and randf() < 0.5 and g.v < 4.0 else house.rooms.size())
				if mall and (g.v > 4.0 and _rang or g.get("stays", false)): r = g.room
				var q := house.spot(r)
				if q != Vector2.INF and (to == Vector2.INF or q.distance_to(me) > to.distance_to(me)): to = q; into = r
			if to != Vector2.INF: g.path = house.path(at, to, o.h, house.rooms[into].z); g.room = into if mall else g.room
			continue
		var next: Vector2 = g.path[0]
		var d := at.distance_to(next)
		if d < 0.12: g.path.remove_at(0); continue
		var dir := (next - at).angle()
		var m: float = minf(d, g.v * house.k * dt)
		if g.v < 4.0 and (at + Vector2.from_angle(dir) * 0.5).distance_to(me) < 0.6 * house.k: o.state = 1; continue
		o.state = 0; o.pace = clampf((g.v - 2.0) / 2.5, 0.0, 1.0); o.gait += m * PedBody.stride(o.pace, 0) / house.k
		o.place(o.x + cos(dir) * m, o.y + sin(dir) * m, house.floor_at(Vector2(o.x, o.y), o.h), lerp_angle(o.yaw, dir, minf(1.0, dt * 9.0)))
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
	if mall: return "door" if mall.exits.any(func(e: Dictionary) -> bool: return me.distance_to(e.at) < REACH * maxf(0.7, house.k)) and mall.level(Game.player.h) == 0 else ""
	return "door" if me.distance_to(house.at) < REACH * maxf(0.7, house.k) else ""
func use() -> bool:
	match near():
		"desk": serve()
		"door": _pick_gate(); go_out()
		_: Bus.note.emit(Lang.t("Nothing here. The way out has a green sign."))
	return true
func serve() -> void:
	if Game.holdup.on(): return
	var q := shop.duplicate()
	q.x = _desk.serve.x; q.y = _desk.serve.y; q.h = Game.player.h; q.yaw = _desk.yaw
	if Game.holdup.closed(q): Bus.note.emit(Lang.t("Closed. They remember you.")); return
	if _clerk == null and shop.kind in Holdup.CASH and not Game.trade.firms.has(shop.id):
		Game.places._at = q
		Game.places._ask(Game.places.title(shop), [[Lang.t("Empty the till"), func() -> void: Game.holdup.start(q, true)]] as Array[Array], Lang.t("Nobody at the counter."))
		return
	Game.places.counter(q)
func update(dt: float) -> void:
	if not on(): return
	var p := Game.player
	if p.h > Below.EDGE or p.mode != PlayerBody.FOOT: _close(); return
	# Out is through the door, as in.
	if mall: _run_mall(dt); if not on(): return
	var o := (Vector2(p.x, p.y) - house.at).rotated(-house.inward)
	if not mall and o.x < -0.08 and not Game.tumble.active and not Game.classic.frozen(): go_out(); return
	_lights.step(dt, house.plan.lamps, Color(str(house.data.light)), 0.5 if mall and _late else 0.95 if Game.world.lights.full else 1.35)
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
		Bus.note.emit("%s · %s" % [Game.places.title(shop), Lang.t("press %s") % Signs.hint("use", JOY_BUTTON_Y) if not Game.touch else Lang.t("Enter")])

# ---------- a mall ----------
func _open_mall() -> void:
	var name_of := func(s: Dictionary, i: int) -> String: return Names.invented(s.word, str(Game.map.get("country")), door.x + i * 17, hash(door.hall) % 1000 + i)
	var used := {}
	for i in mall.shops.size():
		var s := mall.shops[i]
		s.name = name_of.call(s, i)
		for t in 6: if used.has(s.name): s.name = name_of.call(s, i + 40 * (t + 1))
		used[s.name] = true
		s.q = { "id": "%s/shop%d" % [door.hall, i], "kind": s.kind, "word": s.word, "name": s.name, "x": door.x, "y": door.y, "h": door.h, "yaw": door.yaw, "price": 0 }
		if s.kind == "jewel": _cases(s.room)
	_slides = mall.dress(_root, _mat)
	shop = {}; _desk = {}; _posts.clear(); _guards.clear(); _grids.clear(); _next_cop = 0.0; _since = 0.0
	_late = not Game.places.is_open(door)
	paint()
	for s in mall.shops:
		if s.desk.is_empty(): continue
		var ring := _ring(s.desk.serve, Game.hex(Places.KINDS[s.kind].color)); ring.position.y = s.z + 0.05; ring.set_meta("low", s.z); _root.add_child(ring)
		if _late or Game.holdup.closed(s.q): continue
		if s.desk.staff != Vector2.INF: s.clerk = _person(s.desk.staff, float(s.desk.yaw), true, s.z)
		if randf() < 0.55: _stroll(s.room, true)
		if s.kind == "barber": for c: Array in mall.plan.props.get("barber_chair", []):
			if randf() < 0.5: continue
			for who: Array in [[0.2, true], [0.98, false]]:
				var u := _person(Vector2(c[0].x, c[0].y) + Vector2.from_angle(c[1]) * float(who[0]) * house.k, float(c[1]) + PI, not who[1], s.z)
				if who[1]: u.officer.state = 3
				else: u.officer.aim = Cast.TALK
				_folk.append({ "unit": u, "room": s.room, "path": PackedVector2Array(), "wait": 0.0, "v": 1.2, "seat": who[1], "busy": not who[1] })
	if not _late: for i in int(mall.data.guests): _stroll(0 if i % 5 < 3 else 1, false)
	# Two of security below, one above; at night they are all there is.
	for i in 3:
		var at := mall.spot(0 if i < 2 else 1)
		if at == Vector2.INF: continue
		var u := _person(at, randf() * TAU, true, mall.z_of(0 if i < 2 else 1))
		u.officer.shirt_hex = 0x1d2126; u.gun = "pistol"
		_guards.append(u); _folk.append({ "unit": u, "room": 0 if i < 2 else 1, "path": PackedVector2Array(), "wait": randf_range(0.0, 5.0), "v": 1.15, "seat": false, "stays": true })
	_storey()
func _stroll(room: int, stays: bool) -> void:
	var at := mall.spot(room)
	if at != Vector2.INF: _folk.append({ "unit": _person(at, randf() * TAU, false, mall.rooms[room].z), "room": room, "path": PackedVector2Array(), "wait": randf_range(0.0, 7.0), "v": randf_range(0.95, 1.4), "seat": false, "stays": stays })
## Whether one sees who is at that height. From below nothing of the upper one is drawn.
func shows(h: float) -> bool: return mall == null or h > Below.EDGE or h < mall.low + 1.6 * house.k or Game.player.h > mall.low + 1.6 * house.k
func _storey() -> void:
	var up := 1 if Game.player.h > mall.low + 1.6 * house.k else 0
	for o: Node in _root.get_children():
		if o is Escalator or not o is Node3D: continue
		var is_up: bool = o.get_meta("storey") == 1 if o.has_meta("storey") else float(o.get_meta("low", -1e3)) > mall.low + 1.0
		o.visible = up == 1 or not is_up
	for w in Game.marks.cases: w.node.visible = up == 1 or w.h < mall.low + 1.0
	_up = up
## The exit next to the player is the one they take.
func _pick_gate() -> void:
	if mall == null: return
	var me := Vector2(Game.player.x, Game.player.y)
	var best := 0
	for i in mall.exits.size(): if mall.exits[i].at.distance_to(me) < mall.exits[best].at.distance_to(me): best = i
	door = gates[best]
## Outside, as near as one can say: where the police drive to.
func front() -> Vector2:
	if mall and not Game.shutter.busy(): _pick_gate()
	return Vector2(door.x, door.y)
func _enter_shop(i: int) -> void:
	if _at >= 0: mall.shops[_at].clerk = _clerk
	_at = i; _told = false
	var s: Dictionary = mall.shops[i] if i >= 0 else {}
	shop = s.get("q", {}); _desk = s.get("desk", {}); _clerk = s.get("clerk")
	if i >= 0 and not _desk: Bus.note.emit(Game.places.title(shop))
func _run_mall(dt: float) -> void:
	var p := Game.player
	var me := Vector2(p.x, p.y)
	var up := 1 if p.h > mall.low + 1.6 * house.k else 0
	if up != _up: _storey()
	for o: Node in _root.get_children(): if o is Escalator: o.step(dt)
	for i in _slides.size():
		var d := _slides[i]
		d.step(dt, me.distance_to(d.at) < GlassDoors.OPENS * house.k and up == 0)
		var o: Vector2 = (me - d.at).rotated(-float(mall.exits[i].yaw))
		if o.x < -0.25 * house.k and absf(o.y) < Mall.GATE * house.k and up == 0 and not Game.tumble.active and not Game.classic.frozen() and not Game.shutter.busy(): door = gates[i]; go_out(); return
	var at := mall.shop_at(me, p.h)
	if at != _at and not Game.holdup.on(): _enter_shop(at)
	for s in mall.shops: if s.get("clerk") and s.clerk != _clerk and s.clerk not in Game.classic.others: s.clerk = null
	var k := Game.classic
	if Game.holdup.on() and not _rang: alarm()
	if _late and not _rang and _guards.any(func(u: Classic.Unit) -> bool:
			var o := u.officer
			var d := me - Vector2(o.x, o.y)
			return absf(o.h - p.h) < 1.0 and (d.length() < 3.0 or d.length() < 12.0 and absf(angle_difference(o.yaw, d.angle())) < 1.0) and mall.clear(Vector2(o.x, o.y), me, o.h, p.h)):
		Bus.note.emit(Lang.t("Hey! We are closed!")); alarm()
	# A shot, or a guard down: security stops being polite.
	if (_rang or k.fired < 0.3) and not _guards.is_empty():
		for u in _guards:
			if u not in k.others: continue
			u.side_of = "shop"; u.hp = 3; u.awake = true; u.cool = randf_range(0.6, 1.6); u.officer.aim = 0
			_folk = _folk.filter(func(g: Dictionary) -> bool: return g.unit != u)
			_angry.append(u)
		_guards.clear()
	if not _rang: _police(dt); return
	var was := _since
	_since += dt
	if was < 3.0 and _since >= 3.0: _drop_grids()
	for o in _grids: o.position.y = move_toward(o.position.y, float(o.get_meta("rest")), dt * 2.2)
	_police(dt)
func _drop_grids() -> void:
	mall.shut(_at)
	mall.plan.rooms.give(Game.map, 2)
	for i in mall.shops.size():
		if i == _at: continue
		var s := mall.shops[i]
		var o := MeshInstance3D.new()
		var l: Array = []
		for n in 14: l.append([0, 0, n * 0.212, s.gap * 2.0 * house.k, 0.05, 0.19 * house.k, "sheet"])
		o.mesh = Rooms.mesh_from(l); o.material_override = _mat
		var q := mall.point(s.u, s.side * (Mall.HALF + 0.12))
		o.position = World.to_godot(q.x, q.y, s.z + 2.9 * house.k); o.rotation.y = house.inward
		o.set_meta("rest", s.z + 0.02); o.set_meta("low", s.z)
		_root.add_child(o); _grids.append(o)
	Game.sound.play("roll", Game.player.x, Game.player.y, Game.player.h + 2.0, 0.0, 0.6)
	_storey()
## Those whose car stands outside come in after the player, by the door it stands at; without a way
## for a car they come anyway, later.
func _police(dt: float) -> void:
	var k := Game.classic
	if k.heat < 1.0 or k.frozen(): return
	_next_cop -= dt
	if _rang: k.seen = minf(k.seen, 5.0)
	k.known = front()
	var n := 0
	for u in k.police:
		if u.officer and u.officer.h < Below.EDGE:
			n += 1
			if k.seen > 14.0: u.officer = null
	if _next_cop > 0.0 or n >= 4 or k.seen > 12.0: return
	for u in k.police:
		if u.leaving or u.post or u.car.wreck or u.officer and u.officer.h < Below.EDGE: continue
		var c := Vector2(u.car.x, u.car.y)
		var best := -1
		for i in gates.size(): if best < 0 or c.distance_to(Vector2(gates[i].x, gates[i].y)) < c.distance_to(Vector2(gates[best].x, gates[best].y)): best = i
		var d := c.distance_to(Vector2(gates[best].x, gates[best].y))
		if d > (30.0 if _since < 25.0 else 110.0) or u.car.v > 6.0: continue
		if u.officer == null: k._get_out(u)
		var e: Dictionary = mall.exits[best]
		var at: Vector2 = e.at + Vector2.from_angle(e.yaw) * 0.9 * house.k
		u.officer.place(at.x, at.y, mall.low, e.yaw)
		u.foot_path.clear(); u.foot_path_at = -9.0; u.grab = 0.0
		_next_cop = 2.5
		return
func _shut_mall() -> void:
	if _rang and _robbed: Game.holdup.shut[_robbed] = Game.now + Holdup.SHUT; Game.feats.note("robber")
	_late = false; _robbed = ""
	for u in Game.classic.police: if u.officer and u.officer.h < Below.EDGE: u.officer = null
	for s in mall.shops: if s.get("clerk"): Game.classic.others.erase(s.clerk)
	for u in _guards + _angry: Game.classic.others.erase(u)
	_guards.clear(); _angry.clear(); _slides.clear(); _grids.clear(); _at = -1; _up = -1
## Through the glass at night. A jeweller's alarm is on the glass; a mall has people for that.
func broke_in() -> void:
	if not mall: alarm(); return
	Game.news.note("burglar")
	Bus.banner.emit(Lang.t("Break-in"), Lang.t("Three guards and a lot of dark. Stay out of their sight"), "")
