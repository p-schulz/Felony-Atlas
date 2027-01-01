class_name Places
extends Node3D
## Doors that open: garages, gun shops, food, pharmacies, clothes, safe houses, and the starting
## points of street races. They stand where the city has the matching shop sign (OsmMap.signs());
## what a city lacks gets a place of its own, always the same one. Garages and races are entered
## by stopping in the ring, everything else on foot with E.

## drive: with a vehicle; n: at least and at most so many; gap: m between two of a kind.
const KINDS := {
	"garage": { "name": "Garage", "color": 0x4aa3ff, "drive": true, "n": [2, 6], "gap": 150.0, "signs": ["GARAGE", "CARS", "GAS"] },
	"guns": { "name": "Gun shop", "color": 0xff5a4a, "n": [2, 5], "gap": 150.0, "signs": ["PAWN", "ELECTRO", "LIQUOR"] },
	"food": { "name": "Food", "color": 0xffc23a, "n": [1, 60], "gap": 25.0, "signs": ["FOOD", "PIZZA", "BURGER", "KEBAB", "NOODLES", "CHICKEN", "SUSHI", "CAFE", "BAKERY", "MEAT", "ICE", "MARKET", "24/7", "KIOSK"] },
	"medic": { "name": "Pharmacy", "color": 0x3aff8a, "n": [1, 12], "gap": 60.0, "signs": ["+"] },
	"clothes": { "name": "Clothes", "color": 0xd07aff, "n": [1, 12], "gap": 80.0, "signs": ["FASHION", "SHOES"] },
	"jewel": { "name": "Jeweller", "color": 0x8fe8ff, "n": [1, 6], "gap": 18.0, "signs": ["GOLD"], "wall": true },
	"house": { "name": "Safe house", "color": 0x8ef0a0, "n": [3, 6], "gap": 120.0, "signs": ["ROOMS", "HOSTEL", "MOTEL", "HOTEL"] },
	"firm": { "name": "Business", "color": 0xffe08a, "n": [3, 6], "gap": 120.0, "signs": ["CLUB", "BAR", "CINEMA", "CASINO", "GYM", "PUB", "LAUNDRY", "THEATRE", "HAIR", "TATTOO"] },
	"station": { "name": "Police station", "color": 0x5a8cff, "n": [1, 3], "gap": 150.0, "signs": [], "real": ["police"] },
	"clinic": { "name": "Hospital", "color": 0xff8aa0, "n": [1, 3], "gap": 150.0, "signs": [], "real": ["hospital", "clinic"] },
	"stop": { "name": "Stop", "color": 0xffe24a, "n": [3, 18], "gap": 170.0, "signs": [], "real": ["station", "subway", "stop"] },
	"bank": { "name": "Bank", "color": 0x6fd3a0, "n": [1, 6], "gap": 160.0, "signs": ["BANK"], "real": ["bank"] },
	"trader": { "name": "Trader", "color": 0xc88aff, "n": [4, 6], "gap": 220.0, "signs": [], "real": ["market"] },
	"fuel": { "name": "Filling station", "color": 0x9be022, "drive": true, "n": [3, 12], "gap": 180.0, "signs": ["GAS"], "real": ["fuel", "charge"] },
	"office": { "name": "Office", "color": 0x9fc4ff, "n": [2, 4], "gap": 160.0, "signs": [], "real": ["office"], "wall": true },
	"depot": { "name": "Warehouse", "color": 0xe0b070, "n": [2, 4], "gap": 200.0, "signs": [], "real": ["warehouse"], "wall": true },
	"rank": { "name": "Taxi rank", "color": 0xffe24a, "n": [0, 12], "gap": 30.0, "signs": [], "things": "ranks" },
	"wash": { "name": "Car wash", "color": 0x7fd8ff, "drive": true, "n": [0, 6], "gap": 30.0, "signs": [], "things": "washes" },
	"race": { "name": "Street race", "color": 0xf2f2f2, "drive": true, "n": [4, 4], "gap": 120.0, "signs": [] },
	"buyer": { "name": "Car buyer", "color": 0x35c4b4, "drive": true, "n": [1, 1], "gap": 200.0, "signs": [] },
	# Last, so that all the others stay where they were: the bars nobody can buy.
	"bar": { "name": "Bar", "color": 0xe08a4a, "n": [0, 30], "gap": 25.0, "signs": ["PUB", "BAR", "CLUB"] },
	"barber": { "name": "Barbershop", "color": 0xff9ec4, "n": [1, 16], "gap": 40.0, "signs": ["HAIR"], "wall": true },
	# Its entrances come from Malls.settle(); the shops in there are none of this list.
	"mall": { "name": "Mall", "color": 0xffc46a, "n": [0, 0], "gap": 1.0, "signs": [] },
	"store": { "name": "Shop", "color": 0xa8c8ff, "n": [0, 0], "gap": 1.0, "signs": [] },
}
const WARES := { "BOOKS": "Crime is at the back, next to travel.", "ELECTRO": "The salesman explains a television. For eleven minutes.", "PHONES": "All of them are faster than the one you have.", "HOME": "Nothing here fits under a jacket.", "GAMES": "High score: ATL. Nobody knows who that is." }
const FIRMS: Array[String] = ["firm", "office", "depot"]           # what one can buy to earn from it
const TIMED: Array[String] = ["food", "medic", "clothes", "jewel", "bar", "barber"]   # keep hours; gun shops do not
## By sign: name, price, how many glasses it counts for. Other places that serve food have beer, shops do not.
const STRONG := { "Beer": 1, "Schnapps": 2, "Long drink": 2, "Coffee with a shot": 1 }
static var DRINKS: Dictionary = Balance.of("money/drinks")
static var CARE: Dictionary = Balance.of("money/services")
static var PRICES: Dictionary = Balance.of("money/prices")
static var HOMES: Array = Balance.row("money/homes")
const DRY: Array[String] = ["BAKERY", "MEAT", "ICE", "MARKET", "24/7", "KIOSK"]
const REACH := 1.9
const RING := 4.0                  # m around the middle of a place for vehicles
const SPACES := 4                  # vehicles kept in garages
static var GUNS: Dictionary = Balance.of("weapons/prices")
const HOUSED := 2                  # vehicles per safe house
const JACKETS: Array[int] = [0xff7a1a, 0xb02a2a, 0x2a4fb0, 0x2f8a4a, 0x202326, 0xe8e4da, 0x7a3a9a, 0xd8b21e]

var list: Array[Dictionary] = []   # { id, kind, name, x, y, h, yaw, price }
var owned := {}                    # ids of safe houses
var stored: Array[Dictionary] = [] # vehicles, as SaveGame packs them
var jacket := JACKETS[0]
var wardrobe: Array[int] = [JACKETS[0]]
var hair := {}                     # what a barber made of the player: { cut, color, beard }, empty: as always
var _cold := false                 # .. and whether a beanie hides it
var housed := {}                   # id of a safe house -> vehicles
var _nodes := {}                   # id -> Node3D
var _look_at := 0.0
var _open := {}                    # the question of a place, and which one
var _at := {}
var _been := ""                    # its menu was shown; again only after leaving

static func price(n: int) -> String: return Game.money_text(n)

func _init() -> void:
	Settings.changed.connect(func(key: String) -> void: if key == "language": _bare())

func _bare() -> void:
	for id: String in _nodes: _nodes[id].queue_free()
	_nodes.clear()

# ---------- where ----------
func setup() -> void:
	_bare(); list.clear(); owned.clear(); stored.clear(); _open = {}; _been = ""
	housed.clear(); wardrobe.assign([JACKETS[0]])
	wear(JACKETS[0]); hair = {}; groom()
	var signs := Game.map.signs()
	Fuel.stations = Settings.get_value("fuel")
	for kind: String in KINDS:
		if kind == "fuel" and not Fuel.stations: continue
		var k: Dictionary = KINDS[kind]
		var drive: bool = k.get("drive", false)
		# The better word first, then in an order that is neither the map's nor chance.
		var spots: Array[Dictionary] = []
		for s: Dictionary in signs:
			var rank: int = k.signs.find(s.word)
			if rank < 0: continue
			if drive:
				var l := Game.jobs.near_lane(s.x, s.y, 40.0)
				if l: spots.append({ "x": l.x, "y": l.y, "h": l.h, "yaw": l.yaw, "rank": rank, "word": s.word })
			else: spots.append({ "x": s.x + s.nx * 1.5, "y": s.y + s.ny * 1.5, "h": s.h, "yaw": atan2(s.ny, s.nx), "rank": rank, "word": s.word, "sx": s.x, "sy": s.y })
		# A house from the map: its door is where the pavement comes nearest.
		for real: String in k.get("real", []):
			for r: Dictionary in Game.atlas.of(real):
				if drive:
					var l := Game.jobs.near_lane(r.x, r.y, 60.0)
					if l: spots.append({ "x": l.x, "y": l.y, "h": l.h, "yaw": l.yaw, "rank": k.real.find(real), "word": "", "name": r.get("name", "") })
					continue
				var best := Game.atlas.door(r.x, r.y)
				if best: spots.append({ "x": best.x, "y": best.y, "h": best.h, "yaw": Vector2(best.x - r.x, best.y - r.y).angle(), "rank": k.real.find(real), "word": "", "name": r.get("name", "") })
		for t: Dictionary in Game.world.objects.get(k.get("things", ""), []): spots.append({ "x": t.x, "y": t.y, "h": t.h, "yaw": t.yaw, "rank": 0, "word": "" })
		if kind != "food":
			for q in spots: q.dice = _dice(q, kind)
			spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank or a.rank == b.rank and a.dice < b.dice)
		_take(kind, spots, k.n[1], k.gap)
		if _count(kind) >= k.n[0]: continue
		if k.has("wall"): _take(kind, _walls(kind), k.n[0], k.gap); if _count(kind) >= k.n[0]: continue
		var rest: Array[Dictionary] = []
		for q: Dictionary in shuffled(Game.jobs.lanes() if drive else Game.jobs._every, kind): rest.append({ "x": q.x, "y": q.y, "h": q.h, "yaw": q.get("yaw", 0.0), "word": "" })
		for gap: float in [k.gap, k.gap / 3.0, 12.0]: _take(kind, rest, k.n[0], gap)
	Malls.settle(self)
## Points (anything with x and y) in an order that is neither the map's nor chance: the dice of each are thrown once.
static func shuffled(from: Array, salt: Variant) -> Array:
	var dice := PackedInt64Array()
	dice.resize(from.size())
	for i in from.size(): dice[i] = hash([roundi(from[i].x), roundi(from[i].y), salt]) << 24 | i
	dice.sort()
	var out := []
	out.resize(from.size())
	for i in from.size(): out[i] = from[dice[i] & 0xffffff]
	return out
## Pavement with the wall of a building beside it, deep enough for rooms behind.
func _walls(kind: String) -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	var m := Game.map
	for q: Dictionary in shuffled(Game.jobs._every, kind).slice(0, 700):
		if o.size() >= 60: break
		for i in 8:
			var u := Vector2.from_angle(i * PI / 4.0)
			var d := 0.0
			for l: float in [1.0, 1.5, 2.0, 2.5, 3.0, 3.5]: if m.blocked(q.x + u.x * l, q.y + u.y * l, q.h): d = l; break
			if d < 1.4 or not [1.5, 4.0, 7.0, 10.0].all(func(l: float) -> bool: return m.blocked(q.x + u.x * (d + l), q.y + u.y * (d + l), q.h + 2.0)): continue
			o.append({ "x": q.x + u.x * (d - 0.9), "y": q.y + u.y * (d - 0.9), "h": q.h, "yaw": u.angle() + PI, "word": "" })
			break
	return o
static func _dice(q: Dictionary, kind: String) -> int: return hash([roundi(q.x), roundi(q.y), kind])
func _count(kind: String) -> int: return list.filter(func(q: Dictionary) -> bool: return q.kind == kind).size()
func _take(kind: String, spots: Array[Dictionary], most: int, gap: float) -> void:
	var m := Game.map
	var lim := Game.world.half - 12.0
	var n := _count(kind)
	for s in spots:
		if n >= most: return
		if absf(s.x) > lim or absf(s.y) > lim: continue
		var near := false
		for q in list: if Vector2(q.x - s.x, q.y - s.y).length() < (gap if q.kind == kind else 5.0): near = true; break
		if near: continue
		var h := m.height(s.x, s.y, s.h + 0.3, 1.0)
		if is_nan(h) or absf(h - s.h) > 1.2 or m.blocked(s.x, s.y, h): continue
		if Vector2(s.x, s.y).distance_to(Game.jobs.booth_at) < 5.0: continue
		if KINDS[kind].get("drive", false) and kind != "wash" and not m.nav_free(s.x, s.y): continue
		if not m.on_foot_to_street(s.x, s.y, h): continue          # a courtyard, all closed
		n += 1
		list.append({ "id": "%s:%d:%d" % [kind, roundi(s.x), roundi(s.y)], "kind": kind, "x": s.x, "y": s.y, "h": h, "yaw": s.yaw, "word": s.word, "price": HOMES[hash([kind, roundi(s.x), roundi(s.y)]) % 3] if kind == "house" else 0 })
		var it := list[-1]
		if s.get("name", ""): it.name = s.name
		if kind == "barber" and not s.has("sx") and Settings.get_value("names") != "real": it.name = Names.invented("HAIR", str(m.get("country")), s.x, s.y)
		if kind in TIMED:
			var shop: Dictionary = Game.atlas.shop(s.get("sx", INF), s.get("sy", INF))
			it.hours = shop.hours if shop.get("hours") else Atlas.usual(s.word)
			if shop.get("name", ""): it.name = shop.name
## Without an address: the building closest to where the story begins.
func move_in_near(at: Vector3) -> void: move_in(Vector2(at.x, at.y), _front_near(at))
## In front of the nearest wall with a house behind it that one can walk up to from there; {}: no house within 160 m.
func _front_near(at: Vector3) -> Dictionary:
	var m := Game.map
	var solid := func(q: Vector2) -> bool:
		var top := m.height(q.x, q.y, 1e4)
		return not is_nan(top) and top > at.z + 2.8 and m.blocked(q.x, q.y, at.z + 0.5)
	var wall := Vector2.INF
	for r in range(2, 160):
		var n := maxi(12, roundi(TAU * r))
		for i in n:
			var u := Vector2.from_angle(TAU * i / n)
			var c := Vector2(at.x, at.y)
			# Kiosks and walls are not deep enough.
			if not [0.0, 2.0, 4.0].all(func(d: float) -> bool: return solid.call(c + u * (r + d))): continue
			if wall == Vector2.INF: wall = c + u * r
			var h := at.z
			var last := {}
			for k in ceili(r / 0.4):
				var q := c + u * 0.4 * k
				var g := m.height(q.x, q.y, h, 1.0)
				if is_nan(g) or absf(g - h) > 0.8 or m.blocked(q.x, q.y, g, 1.9 * Game.size): break
				h = g; last = { "x": q.x, "y": q.y, "h": g, "yaw": u.angle() + PI }
			if last.is_empty(): continue
			var w := Vector2(last.x, last.y)
			if w.distance_to(c + u * r) > 2.5 or w.distance_to(Game.jobs.booth_at) < 5.0: continue
			if list.any(func(q: Dictionary) -> bool: return Vector2(q.x, q.y).distance_to(w) < 5.0): continue
			return last
	# Behind fences or up a slope: the pavement next to it.
	return Game.atlas.door(wall.x, wall.y) if wall != Vector2.INF else {}
## The player's own address: theirs from the start. w: the door, if it is known.
func move_in(at: Vector2, w := {}) -> void:
	if w.is_empty(): w = Game.atlas.door(at.x, at.y)
	if w.is_empty(): w = { "x": at.x, "y": at.y, "h": Game.player.h }
	for q in list.duplicate(): if q.kind != "stop" and Vector2(q.x - w.x, q.y - w.y).length() < 5.0: list.erase(q)
	list.append({ "id": "house:home", "kind": "house", "x": w.x, "y": w.y, "h": w.h, "yaw": w.get("yaw", 0.0), "word": "", "price": 0, "name": Lang.t("Home") })
	owned["house:home"] = true
## What was bought and is gone, since nobody gets into that courtyard or the map is a newer one: another
## of its kind, the nearest that is not taken. "": none left.
func instead(id: String, taken: Array) -> String:
	if find(id): return id
	var at := id.split(":")
	var best := ""
	var d := INF
	for q in list:
		var e := Vector2(q.x, q.y).distance_to(Vector2(float(at[1]), float(at[2]))) if at.size() > 2 else 0.0
		if q.kind == at[0] and not q.id in taken and e < d: d = e; best = q.id
	return best
func find(id: String) -> Dictionary:
	for q in list: if q.id == id: return q
	return {}
func nearest_to(kind: String, at: Vector2) -> Dictionary:
	var best := {}
	var d := INF
	for q in list: if q.kind == kind and at.distance_squared_to(Vector2(q.x, q.y)) < d: d = at.distance_squared_to(Vector2(q.x, q.y)); best = q
	return best
## At least one pharmacy is open at any hour, by turns.
func is_open(q: Dictionary) -> bool:
	if not q.has("hours"): return true
	if q.kind == "medic":
		var all := list.filter(func(o: Dictionary) -> bool: return o.kind == "medic")
		if is_same(all[Game.world.day % all.size()], q): return true
	return Atlas.open_at(q.hours, Atlas.weekday(), Game.world.hour * 60.0)
func nearest(kind: String, only_owned := false) -> Dictionary:
	var best := {}
	var d := INF
	for q in list:
		if q.kind != kind or only_owned and not owned.has(q.id): continue
		var e := Vector2(q.x - Game.player.x, q.y - Game.player.y).length()
		if e < d: d = e; best = q
	return best
## The one the player can use from here on foot.
func here() -> Dictionary:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.h < Below.EDGE: return {}
	for q in list:
		if absf(q.x - p.x) < RING and absf(q.y - p.y) < RING and absf(q.h - p.h) < 1.5 and Vector2(q.x - p.x, q.y - p.y).length() < (RING if q.kind in ["garage", "buyer"] else REACH) and q.kind != "race": return q
	return {}

# ---------- frame ----------
func update() -> void:
	var p := Game.player
	if Game.now - _look_at > 0.4 or Game.now < _look_at:
		_look_at = Game.now
		for q in list:
			var near := Vector2(q.x - p.x, q.y - p.y).length() < 130.0
			if near and not _nodes.has(q.id): _nodes[q.id] = _sign(q)
			elif near and q.has("hours"): _lit(q)
			elif not near and _nodes.has(q.id): _nodes[q.id].queue_free(); _nodes.erase(q.id)
		visible = not Game.world.semantic and not Game.race.on
		if hair and _freezing() != _cold: groom()
	if _open and not is_same(_open, Game.story.asking): _open = {}
	if _open and (Vector2(_at.x - p.x, _at.y - p.y).length() > RING + 4.0 or Game.classic.frozen()): Game.story.asking = {}; _open = {}
	var on: Dictionary = {}
	for q in list:
		if absf(q.x - p.x) < 9.0 and absf(q.y - p.y) < 9.0 and absf(q.h - p.h) < 2.0:
			var d := Vector2(q.x - p.x, q.y - p.y).length()
			if KINDS[q.kind].get("drive", false) and p.mode == PlayerBody.CAR:
				if d < 8.0 and q.id + "+" == _been: on = q
				elif d < (2.0 if q.kind == "wash" else RING): on = q
			elif d < (RING if q.kind in ["garage", "buyer"] else REACH + 0.6): on = q
	if on.is_empty(): _been = ""; return
	var now: String = on.id + ("+" if p.mode == PlayerBody.CAR else "")
	if now == _been or Game.classic.frozen() or Game.tumble.active: return
	if KINDS[on.kind].get("drive", false) and p.mode == PlayerBody.CAR:
		if p.speed() > 1.0 or Game.story.asking or on.kind == "race" and Game.jobs.state == "active" or Game.jobs.job.get("kind", "") == "car": return
		_been = now
		_enter(on)
	else:
		_been = now
		if on.kind == "race": Bus.note.emit(tr("Come back on wheels."))
		else: Bus.note.emit("%s · %s" % [title(on), tr("Enter") if Game.touch else tr("press %s") % Signs.hint("use", JOY_BUTTON_Y)])
func title(q: Dictionary) -> String:
	var t: String = tr(KINDS[q.kind].name)
	if q.kind in ["firm", "bar"] and q.word: t = tr(q.word.capitalize())
	if q.get("name", ""): t += " · " + q.name
	if not is_open(q): t += " · " + tr("closed")
	if q.kind in FIRMS: t += " · " + (tr("yours") if Game.trade.firms.has(q.id) else price(Trade.cost(q)))
	if q.kind == "house": t += " · " + (tr("yours") if owned.has(q.id) else price(q.price))
	return t
func _sign(q: Dictionary) -> Node3D:
	var k: Dictionary = KINDS[q.kind]
	var o := Node3D.new()
	var c := Game.hex(k.color)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	var r := 1.6 if q.kind == "wash" else RING - 0.5 if k.get("drive", false) else 0.8
	t.inner_radius = r - 0.12; t.outer_radius = r; t.rings = 40; t.ring_segments = 4
	ring.mesh = t; ring.scale.y = 0.3; ring.position.y = 0.05
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.9); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.disable_fog = true
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := MeshInstance3D.new()
	glow.mesh = World.flat_quad(); glow.scale = Vector3(r * 3.0, 1, r * 3.0); glow.position.y = 0.04
	glow.material_override = Materials.shader("glow", { "map": Materials.texture("glow_spot"), "tint": Vector3(c.r, c.g, c.b), "strength": 0.45 })
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := Label3D.new()
	l.text = tr(k.name) if q.kind != "mall" else ""; l.modulate = c.lightened(0.35); l.outline_modulate = Color(0, 0, 0, 0.85)
	l.font = Comic.face(); l.font_size = 64; l.outline_size = 22; l.pixel_size = 0.018
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.render_priority = 6; l.outline_render_priority = 5
	l.position = Vector3(0, 2.6, 0)
	for n: Node3D in [ring, glow, l]: o.add_child(n)
	o.position = World.to_godot(q.x, q.y, q.h)
	add_child(o)
	o.set_meta("parts", [glow, l, c])
	o.add_to_group("tags")
	return o
## The sign of a closed shop is dark.
func _lit(q: Dictionary) -> void:
	var o: Node3D = _nodes[q.id]
	var open := is_open(q)
	if o.get_meta("open", true) == open: return
	o.set_meta("open", open)
	var a: Array = o.get_meta("parts")
	a[0].visible = open
	a[1].modulate = a[2].lightened(0.35) if open else Color("6d7276")

# ---------- counters ----------
## E on foot. True: there was a door.
func use() -> bool:
	var q := here()
	if q.is_empty(): return false
	_enter(q)
	return true
func _ask(text: String, options: Array[Array], sub := "") -> void:
	options.append([tr("Leave"), Callable()])
	Game.story.ask(text, options.map(func(o: Array) -> String: return o[0]), func(i: int) -> void: if options[i][1].is_valid(): options[i][1].call())
	if sub: Game.story.asking.sub = sub
	Game.story.asking.leave = options.size() - 1
	_open = Game.story.asking
func _enter(q: Dictionary) -> void:
	_at = q
	if Game.holdup.on(): return
	if Game.indoors.wants(q) and Game.indoors.go_in(q): return
	if Game.holdup.closed(q): Bus.note.emit(tr("Closed. They remember you.")); return
	Game.sound.ui("click", -8.0); Deed.me(Deed.USE)
	if not is_open(q): _shut(q); return
	if q.kind == "station" and Game.classic.heat > 0.0: _station(q); return
	if Game.indoors.go_in(q): return
	counter(q)
## What is offered inside, or at the door where there are no rooms.
func counter(q: Dictionary) -> void:
	_at = q
	match q.kind:
		"garage": _garage(q)
		"guns": _guns(q)
		"food": _ask(title(q), ([[tr("Snack") + " · " + price(CARE.snack.price), func() -> void: _eat(CARE.snack.price, CARE.snack.heals)], [tr("Meal") + " · " + price(CARE.meal.price), func() -> void: _eat(CARE.meal.price, CARE.meal.heals)]] as Array[Array]) + drinks(q) + _paper() + _robbery(q), tr("Health") + " %d %%" % roundi(Game.classic.health))
		"bar": _ask(title(q), drinks(q) + _paper() + _robbery(q), Game.tipsy.state())
		"medic": _ask(title(q), ([[tr("Patch me up") + " · " + price(CARE.pharmacy.price), func() -> void: _eat(CARE.pharmacy.price, CARE.pharmacy.heals)]] as Array[Array]) + _robbery(q), tr("Health") + " %d %%" % roundi(Game.classic.health))
		"clothes": _clothes(q)
		"barber": _barber(q)
		"jewel": _ask(title(q), _robbery(q), tr("The clerk looks at your shoes, then at your hands, then at the button under the counter."))
		"house": _house(q)
		"race": Game.race.offer(q)
		"firm", "office", "depot": Game.trade.firm(q)
		"clinic": _ask(title(q), [[tr("Patch me up") + " · " + price(CARE.hospital.price), func() -> void: _eat(CARE.hospital.price, CARE.hospital.heals)]] as Array[Array], tr("Health") + " %d %%" % roundi(Game.classic.health))
		"station": _station(q)
		"stop": Game.ride.timetable(q)
		"bank": Game.heist.counter(q)
		"trader": Game.goods.trader(q)
		"fuel": Game.fuel.fill(q)
		"rank": Game.town.rank(q)
		"wash": Game.town.counter(q)
		"buyer": Game.trade.buyer(q)
		"store": _ask(title(q), (_paper() if q.word == "BOOKS" else []) + _robbery(q), tr(WARES.get(q.word, "Everything must go. Not like that.")))
		"mall": Bus.note.emit(tr("Closed."))
## One more answer for those with a gun in the hand.
func _robbery(q: Dictionary) -> Array[Array]:
	var o: Array[Array] = []
	if Holdup.able() and (Game.jobs.state != "active" or Game.story.wants("rob")): o.append([tr("Hands up. The till."), func() -> void: Game.holdup.start(q)])
	return o
func _paper() -> Array[Array]:
	if not Game.news.fresh: return []
	return [[tr("Newspaper") + " · " + price(PRICES.newspaper), func() -> void: if pay(PRICES.newspaper): Game.main.read_paper()]]
func _shut(q: Dictionary) -> void:
	var o: Array[Array] = []
	if q.kind in ["jewel", "mall"]:
		if Game.classic.on: o.append([tr("Break in"), func() -> void: Game.indoors.go_in(q, func() -> void: Game.sound.play("glass", Game.player.x, Game.player.y, Game.player.h + 1.0, 0.0); Game.indoors.broke_in())])
	elif Game.classic.on and (Game.jobs.state != "active" or Game.story.wants("rob")): o.append([tr("Break in"), func() -> void: Game.holdup.start(q, true)])
	var when := Atlas.opens(q.hours)
	_ask(title(q), o, tr("Opens %s.") % when if when else tr("It does not look as if this will open again."))
func _station(q: Dictionary) -> void:
	if Game.classic.heat > 0.0: Bus.note.emit(tr("Not the best moment to go in there.")); return
	var o: Array[Array] = []
	var n := Game.cameras.owed
	if n > 0: o.append([tr("Pay the bills") + " · " + price(n), func() -> void: if pay(n): Game.cameras.owed = 0; Bus.note.emit(tr("Paid. They almost smiled."))])
	Game.beat.counter(q, o)
	if Game.beat.sworn and n == 0: _ask(title(q), o, Game.beat.note()); return
	_ask(title(q), o, tr("Nothing against you. Today.") if n == 0 else tr("Photos of you, driving. From %s on they stop being polite.") % price(Cameras.DEBT))
func pay(n: int) -> bool:
	if Game.money < n: Bus.note.emit(tr("You need %s.") % price(n)); Game.sound.ui("click", -14.0); return false
	Game.money -= n
	Game.sound.ui("title", -12.0)
	Game.save.due = true
	return true
func _eat(n: int, gain: float) -> void:
	var k := Game.classic
	if k.health >= 100.0: Bus.note.emit(tr("You are fine.")); return
	if pay(n): k.health = minf(100.0, k.health + gain); Deed.me(Deed.EAT); Bus.note.emit(tr("Better."))
func drinks(q: Dictionary) -> Array[Array]:
	var o: Array[Array] = []
	if q.word in DRY or q.kind == "firm" and not DRINKS.has(q.word): return o
	var sells: Dictionary = DRINKS.get(q.word, { "Beer": DRINKS.BAR.Beer })
	for d: String in sells: o.append([tr(d) + " · " + price(sells[d]), func() -> void: if Game.tipsy.takes() and pay(sells[d]): Game.tipsy.drink(STRONG[d])])
	return o
func _guns(q: Dictionary) -> void:
	if not Game.classic.on: Bus.note.emit(tr("Closed. Classic mode is off.")); return
	# Every shop has four of them, and vests.
	var goods: Array = GUNS.keys()
	goods.sort_custom(func(a: String, b: String) -> bool: return hash([a, q.id]) < hash([b, q.id]))
	goods = goods.slice(0, 4)
	goods.sort_custom(func(a: String, b: String) -> bool: return GUNS[a] < GUNS[b])
	var o: Array[Array] = []
	for id: String in goods:
		var w: Dictionary = Weapons.LIST[id]
		o.append(["%s%s · %s" % [tr(w.name), " (%d)" % w.load if w.load > 0 else "", price(GUNS[id])], func() -> void:
			if w.kind == "melee" and Game.weapons.ammo.has(id): Bus.note.emit(tr("You have one."))
			elif pay(GUNS[id]): Game.weapons.give(id, w.load); Game.weapons.select(id)
			_guns(q)])
	o.append([tr("Body armour") + " · " + price(PRICES.vest), func() -> void:
		if Game.classic.armour >= 100.0: Bus.note.emit(tr("You have one."))
		elif pay(PRICES.vest): Game.classic.armour = 100.0
		_guns(q)])
	var mine: String = Game.weapons.current
	if Game.weapons.fits(mine): o.append([tr("Parts for the %s") % tr(Weapons.LIST[mine].name).to_lower() if not Lang.german() else tr("Parts for the %s") % tr(Weapons.LIST[mine].name), func() -> void: _parts(q, mine)])
	_ask(title(q), o + _robbery(q))
func _parts(q: Dictionary, id: String) -> void:
	var o: Array[Array] = []
	for part: String in Game.weapons.fits(id):
		var g: Dictionary = Weapons.PARTS[part]
		o.append([tr(g.name) + " · " + price(g.cost), func() -> void:
			if pay(g.cost): Game.weapons.fit(part, id); Game.sound.ui("pickup", -8.0); Bus.note.emit(tr(g.what))
			_parts(q, id)])
	_ask(tr(Weapons.LIST[id].name), o, tr("It stays on for good.") if o else tr("Nothing more fits on this one."))
## New clothes, and nobody knows who the police are looking for.
func _clothes(q: Dictionary) -> void:
	var o: Array[Array] = []
	var first := hash(q.id) % JACKETS.size()
	for i in 6:
		var c := JACKETS[(first + i) % JACKETS.size()]
		if c in wardrobe or o.size() == 4: continue
		o.append(["%s · %s" % [tr("Jacket, %s") % tr(Jobs.color_name(c)), price(PRICES.jacket)], func() -> void: if pay(PRICES.jacket): wear(c); _hide(2, tr("Nobody recognises you."))])
	_ask(title(q), o + _robbery(q), "" if o else tr("You have all of these."))
func wear(c: int) -> void:
	jacket = c
	if c not in wardrobe: wardrobe.append(c)
	if Game.player: Game.player.ped.shirt_hex = c
	Game.view.set_jacket(c)
## Cuts in the words of Cast.CUTS, colours, beards in those of Cast.HAS.
const HAIRCUTS: Array[Array] = [["swept", "Swept back"], ["crop", "Short"], ["parted", "Side parting"], ["slick", "Slicked back"], ["curls", "Curls"], ["long", "Long"], ["bob", "Bob"], ["tail", "Pony tail"], ["bun", "Bun"], ["bangs", "Fringe"], ["afro", "Afro"], ["rim", "The monk"]]
const DYES: Array[Array] = [[0x33211a, "Brown"], [0x15100e, "Black"], [0xb98f55, "Blond"], [0x8a3a1c, "Red"], [0x9d9a94, "Grey"], [0x2e4f86, "Blue"], [0xb03a72, "Pink"], [0x2f7a5a, "Green"]]
const BEARDS: Array[Array] = [["", "Clean shave"], ["moustache", "Moustache"], ["beard", "Full beard"], ["long beard", "Long beard"]]
const TALK: Array[String] = ["The same as always? You have never been here.", "Going anywhere nice this year? Prison does not count.", "Who cut this last time? A lawnmower?", "Just the tips. Of the hair as well."]
func _barber(q: Dictionary) -> void:
	_ask(title(q), ([[tr("Haircut") + " · " + price(PRICES.haircut), func() -> void: _groom(q, "cut", HAIRCUTS, PRICES.haircut)], [tr("Colour") + " · " + price(PRICES.dye), func() -> void: _groom(q, "color", DYES, PRICES.dye)],
		[tr("Beard") + " · " + price(PRICES.beard), func() -> void: _groom(q, "beard", BEARDS, PRICES.beard)]] as Array[Array]) + _robbery(q), tr(TALK[absi(hash([q.id, Game.world.day])) % TALK.size()]))
func _groom(q: Dictionary, what: String, of: Array[Array], cost: int, from := 0) -> void:
	var o: Array[Array] = []
	var now: Variant = hair.get(what, of[0][0])
	var rest := of.filter(func(c: Array) -> bool: return c[0] != now)
	for c: Array in rest.slice(from, from + 4): o.append([tr(c[1]), func() -> void:
		if not pay(cost): return
		hair[what] = c[0]; groom()
		Game.sound.ui("click", -10.0)
		# Once in a chase; the second haircut fools nobody.
		if what != "beard" and not Game.classic._changed & 2: _hide(2, tr("Nobody recognises you."))
		_barber(q)])
	if rest.size() > 4: o.append([tr("More"), func() -> void: _groom(q, what, of, cost, from + 4 if from + 4 < rest.size() else 0)])
	_ask(title(q), o, price(cost))
func _freezing() -> bool: return Game.world.air() < (3.0 if _cold else 1.0) and not Game.indoors.on()
## Tells the picture what the player has on the head.
func groom() -> void:
	_cold = not hair.is_empty() and _freezing()
	if Game.view.has_method("set_cast"): Game.view.set_cast(Cast.looks(hair, _cold))
## The police lose the player, unless they are watching.
func _hide(what: int, text: String) -> void:
	var k := Game.classic
	if k.heat <= 0.0: return
	if k.seen < 2.0 or k._witnessed(Game.player.x, Game.player.y): Bus.note.emit(tr("They saw that.")); return
	k.changed(what)
	Bus.note.emit(text + (" " + (tr("New clothes would end it.") if what == 1 else tr("Another car would end it.")) if k.heat >= 1.0 else ""))

# ---------- garage ----------
func _garage(q: Dictionary) -> void:
	var p := Game.player
	var o: Array[Array] = []
	var sub := tr("%d of %d spaces taken") % [stored.size(), SPACES]
	if p.mode == PlayerBody.FOOT:
		for s in stored: o.append([Lang.vehicle(tr("Take the {car}"), s.color, s.type), func() -> void: _fetch(q, s)])
		if o.is_empty(): sub = tr("Come with a vehicle: repairs, paint, and room for %d.") % SPACES
		_ask(title(q), o, sub)
		return
	var c := p.car
	if c.police or c.type in ["tank", "heli", "speedboat", "rowboat", "trailer", "caravan"] or c.burn > 0.0 or c.wreck: Bus.note.emit(tr("Not that one. Not here.")); return
	var most := Classic.max_hp(c)
	var lack := 1.0 - Classic.hp_of(c) / most
	if c.flat: lack = maxf(lack, 0.1)
	lack = maxf(lack, 0.03 + Damage.worst(c) * 0.5 if not Damage.sound(c) else 0.0)
	if lack > 0.02:
		var cost := maxi(10, roundi(lack * most * 1.5 / 10.0) * 10)
		o.append([tr("Repair") + " · " + price(cost), func() -> void: if pay(cost): c.hp = most; c.flat = false; Damage.mend(c); Game.classic.smoking.erase(c); c.smoke = 0.0; _garage(q)])
	o.append([tr("New paint") + " · " + price(PRICES.paint), func() -> void:
		if not pay(PRICES.paint): return
		var was := c.color
		while c.color == was: c.color = Game.CAR_COLORS[Game.rng.randi() % Game.CAR_COLORS.size()]
		c.blood_m = 0.0; c.curb = false
		_hide(1, tr("Nobody recognises the car."))])
	if Tuning.can(c): o.append([tr("Upgrade"), func() -> void: _tune(q, c)])
	if stored.size() < SPACES: o.append([tr("Leave it here"), func() -> void: _store(c)])
	_ask(title(q), o, sub)
func _tune(q: Dictionary, c: CarBody) -> void:
	var o: Array[Array] = []
	for id: String in Tuning.PARTS:
		var n := Tuning.stage(c, id)
		if n >= Tuning.MOST: continue
		var cost := Tuning.cost(c, id)
		o.append(["%s %d · %s" % [tr(Tuning.PARTS[id].name), n + 1, price(cost)], func() -> void:
			if pay(cost): Tuning.fit(c, id); Game.sound.ui("pickup", -8.0); Bus.note.emit(tr(Tuning.PARTS[id].what)); Game.save.due = true
			_tune(q, c)])
	_ask(Lang.vehicle(tr("Upgrades for the {car}"), c.color, c.type), o, tr("It stays with the vehicle. Lose it, and you lose this.") if o else tr("There is nothing left to improve. Except the driver."))
func _store(c: CarBody) -> void:
	var p := Game.player
	if c.job: Bus.note.emit(tr("Somebody is waiting for this one.")); return
	if p.car != c: return
	stored.append(SaveGame._pack(c))
	if p.exit(Game.left_hand) == null: p.stand(p.x, p.y, p.h, p.yaw)
	Game.parked.erase(c)
	c.lights_off = true; c.out = 0.01
	Game.fading.append(c)
	Game.save.due = true
	Bus.note.emit(tr("It is safe here."))
func _fetch(q: Dictionary, s: Dictionary) -> void:
	if not _roll_out(q, SaveGame.unpack(s, -45000 - (Time.get_ticks_msec() % 4000))): return
	stored.erase(s)
	_been = q.id + "+"
## Out onto the street, with the player in it. False: something stands there.
func _roll_out(q: Dictionary, c: CarBody) -> bool:
	c.place(q.x, q.y, q.h, q.yaw)
	c.burn = 0.0; c.loose = true; c.curb = false; c.used = true; c.lights_off = false
	for o in Game.boxes_near(q.x, q.y, 14.0, Game.player.body()):
		if o.solid_only or CarBody.push_apart(q.x, q.y, q.yaw, c.L, c.W, o).is_empty(): continue
		if o.is_simulated(): Game.traffic.remove_vehicle(o)
		else: Bus.note.emit(tr("Something is in the way.")); return false
	Game.player.enter(c)
	Game.sound.play("starter" if not c.type in ["bicycle", "scooter"] else "tram_bell", c.x, c.y, c.h + 1.0, -7.0)
	Game.save.due = true
	return true

# ---------- safe houses ----------
func _house(q: Dictionary) -> void:
	if not owned.has(q.id):
		_ask(title(q), [[tr("Buy it") + " · " + price(q.price), func() -> void:
			if not pay(q.price): return
			owned[q.id] = true; Game.feats.note("house")
			Bus.banner.emit(tr("Yours"), tr("Sleep here, and wake up here after bad days"), "good")]] as Array[Array], tr("A bed, a door that locks. You wake up here instead of at the booth."))
		return
	var o: Array[Array] = []
	if Game.save.by_hand(): o.append([tr("Save the game"), _keep])
	o.append_array(beds(true))
	if wardrobe.size() > 1: o.append([tr("Wardrobe"), func() -> void: _wardrobe(q)])
	var kept: Array = housed.get(q.id, [])
	if Game.classic.on and Game.crew.list.size() < Crew.MOST: o.append([tr("Hire someone") + " · " + price(Crew.HIRE), func() -> void: Game.crew.hire()])
	o.append([tr("Vehicles (%d of %d)") % [kept.size(), HOUSED], func() -> void: _yard(q)])
	var why := SaveGame.hindered() if Game.save.by_hand() else ""
	_ask(title(q), o, tr("The game cannot be saved now.") + " " + tr(why) if why else tr("The world is saved here."))
## A story is saved here and nowhere else.
func _keep() -> void:
	var why := SaveGame.hindered()
	if why: Bus.note.emit(tr(why)); Game.sound.ui("click", -14.0); return
	if Game.save.write(true): Game.feats.store_later(); Game.sound.ui("good", -6.0); Bus.note.emit(tr("The game is saved."))
func _wardrobe(q: Dictionary, from := 0) -> void:
	var o: Array[Array] = []
	var rest := wardrobe.filter(func(c: int) -> bool: return c != jacket)
	for c: int in rest.slice(from, from + 4): o.append([tr("Jacket, %s") % tr(Jobs.color_name(c)), func() -> void: wear(c); _hide(2, tr("Nobody recognises you."))])
	if rest.size() > 4: o.append([tr("More"), func() -> void: _wardrobe(q, from + 4 if from + 4 < rest.size() else 0)])
	_ask(tr("Wardrobe"), o)
## Vehicles of the house: the one left at the door goes in, others come out onto the street. The last one stands in the garage.
func _yard(q: Dictionary) -> void:
	var kept: Array = housed.get(q.id, [])
	var o: Array[Array] = []
	for s: Dictionary in kept: o.append([Lang.vehicle(tr("Take the {car}"), s.color, s.type), func() -> void:
		var l := Game.jobs.near_lane(q.x, q.y, 60.0)
		if l.is_empty(): Bus.note.emit(tr("Something is in the way.")); return
		var c := SaveGame.unpack(s, -46000 - (Time.get_ticks_msec() % 4000))
		if _roll_out(l, c): kept.erase(s)])
	var best: CarBody = null
	var d := 30.0
	for c: CarBody in Game.parked.near(q.x, q.y, 30.0):
		var e := Vector2(c.x - q.x, c.y - q.y).length()
		if c.used and e < d and not c.wreck and c.burn <= 0.0 and not c.job and not c.police and not c.type in ["tank", "heli", "speedboat", "rowboat", "trailer", "caravan"]: d = e; best = c
	if best and kept.size() < HOUSED: o.append([Lang.vehicle(tr("Put the {car} away"), best.color, best.type), func() -> void:
		if not Game.parked.has(best): return
		kept.append(SaveGame._pack(best)); housed[q.id] = kept
		Game.parked.erase(best); best.lights_off = true; best.out = 0.01; Game.fading.append(best)
		Game.save.due = true
		Bus.note.emit(tr("It is safe here."))])
	_ask(tr("Vehicles (%d of %d)") % [kept.size(), HOUSED], o, "" if o else tr("Drive one into the garage, or leave it within 30 m of the door."))
## By the clock of the computer nobody can say until when. It is the next day after it all the same.
## own: in a safe house, where a night saves the story too.
func beds(own := false) -> Array[Array]:
	var o: Array[Array] = []
	for w: Array in [["Sleep", 0.0]] if Game.world.real_time else [["Sleep until morning", 8.0], ["Sleep until evening", 20.0]]: o.append([tr(w[0]), func() -> void: _sleep(w[1], own)])
	return o
func _sleep(hour: float, own := false) -> void:
	var k := Game.classic
	if k.heat >= 1.0: Bus.note.emit(tr("Not with the police outside.")); return
	var w := Game.world
	if hour <= w.hour or w.real_time: w.day += 1
	w.set_hour(hour)
	k.heat = 0.0; k.health = 100.0; Game.tipsy.clear()
	Game.save.due = true
	Bus.banner.emit(tr("Day %d") % w.day, tr("Slept well"), "good")
	if own and Game.save.by_hand(): _keep()
	# It lies on the doormat.
	Game.news.update(0.0)
	if Game.news.fresh and Game.main: Game.main.read_paper()

# ---------- kept ----------
func capture() -> Dictionary: return { "owned": owned.keys(), "stored": stored.duplicate(true), "jacket": jacket, "wardrobe": wardrobe.duplicate(), "housed": Game.garages.kept(), "hair": hair.duplicate() }
func restore(s: Dictionary) -> void:
	housed = s.get("housed", {})
	for id: String in s.get("owned", []):
		var now := instead(id, s.owned + owned.keys())
		if now == "": continue
		if now != id and housed.has(id): housed[now] = housed[id]; housed.erase(id)
		owned[now] = true
	stored.assign(s.get("stored", []))
	wardrobe.assign(s.get("wardrobe", [JACKETS[0]]))
	wear(s.get("jacket", JACKETS[0]))
	hair = s.get("hair", {}).duplicate(); groom()
