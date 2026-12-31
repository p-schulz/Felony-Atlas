class_name Turf
extends RefCounted
## Whose streets these are. Every district belongs to one of the five factions of the story; a city
## with too few of them is divided around ten places instead. Their people stand about: they greet,
## stare or shoot, depending on what they think of the player.

const N := 48                      # cells across the map
const MINE := Color("ff7a1a")
static var FRIEND: int = Balance.whole("people/standing/friend")  # standing
static var FOE: int = Balance.whole("people/standing/foe")
const HELLO := { "couriers": "Rosa says hi. Rosa never says hi.", "garage": "Kessler asks how the gearbox is.", "ring": "You're the one with the handbrake.", "cartographers": "You are standing exactly where we drew you.", "nightshift": "We did not see you. As agreed." }
const STARE := { "couriers": "Deliver something or keep walking.", "garage": "Not your street. Not your car either.", "ring": "Faster on foot than on wheels, are you?", "cartographers": "This street is not on your map.", "nightshift": "Papers? Joking. Walk." }

var names: Array[String] = []
var _cell := PackedByteArray()     # faction per cell, 255: none
var taken := {}                    # districts that are the player's
var _areas := PackedInt32Array()   # district per cell, -1: none
var _group: Array[Classic.Unit] = []
var _of := ""
var _label: Label3D
var _next := 8.0
var _said := false
var _gift := {}                    # faction -> when it gave something
var _tex: ImageTexture
var _named := false

func _init() -> void:
	for f: String in Game.story.data.factions: names.append(f)
	var w := Game.world
	var step := w.half * 2.0 / N
	var id := func(i: int, j: int) -> int: return w.district_at(-w.half + (i + 0.5) * step, -w.half + (j + 0.5) * step)
	var size := {}
	for j in N: for i in N:
		var d: int = id.call(i, j)
		if d >= 0: size[d] = size.get(d, 0) + 1
	var real: Array = size.keys().filter(func(d: int) -> bool: return size[d] >= 12)
	var seeds: Array[Vector2] = []
	if real.size() < 5:
		var walks := Game.jobs._walks.duplicate()
		walks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return hash([roundi(a.x), roundi(a.y), 21]) < hash([roundi(b.x), roundi(b.y), 21]))
		for gap: float in [w.half * 0.5, w.half * 0.3, 20.0]:
			for q: Dictionary in walks:
				if seeds.size() >= 10: break
				var at := Vector2(q.x, q.y)
				if seeds.all(func(s: Vector2) -> bool: return s.distance_to(at) > gap): seeds.append(at)
	# The biggest go first, so that nobody is left with a corner.
	real.sort_custom(func(a: int, b: int) -> bool: return size[a] > size[b] or size[a] == size[b] and a < b)
	_cell.resize(N * N); _cell.fill(255); _areas.resize(N * N); _areas.fill(-1)
	for j in N: for i in N:
		var k := 255
		if seeds:
			var at := Vector2(-w.half + (i + 0.5) * step, -w.half + (j + 0.5) * step)
			var best := INF
			for s in seeds.size(): if at.distance_to(seeds[s]) < best: best = at.distance_to(seeds[s]); k = s % 5; _areas[j * N + i] = s
		else:
			var d: int = id.call(i, j)
			_areas[j * N + i] = d
			if d in real: k = real.find(d) % 5
			elif d >= 0: k = d % 5
		_cell[j * N + i] = k
	_named = seeds.is_empty()
	tint()
func tint() -> void:
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for j in N: for i in N:
		var c := j * N + i
		img.set_pixel(i, N - 1 - j, Color(MINE, 0.42) if taken.has(_areas[c]) else Color(color(_cell[c]), 0.3) if _cell[c] < 255 else Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(img)
func _index(q: Vector2) -> int:
	var h := Game.world.half
	var i := floori((q.x + h) / (h * 2.0) * N)
	var j := floori((q.y + h) / (h * 2.0) * N)
	return j * N + i if i >= 0 and j >= 0 and i < N and j < N else -1
func area(q: Vector2) -> int: return _areas[_index(q)] if _index(q) >= 0 else -1
func area_name(a: int) -> String:
	if _named: var l := Game.world.district_names(a); if l: return l[0]
	return Lang.t("District %d") % (a + 1)
## Friends standing right here: their faction.
func friends() -> String:
	if _group.is_empty() or _group[0].side_of != "turf" or mood(_of) != "friends" or _group[0].officer == null: return ""
	return _of if Vector2(_group[0].officer.x - Game.player.x, _group[0].officer.y - Game.player.y).length() < 3.2 else ""
func color(k: int) -> Color: return Color(str(Game.story.data.factions[names[k]].color))
func at(q: Vector2) -> String:
	var c := _index(q)
	return "" if c < 0 or _cell[c] == 255 or taken.has(_areas[c]) else names[_cell[c]]
static func mood(f: String) -> String:
	var r: int = Game.story.rep.get(f, 0)
	return "friends" if r >= FRIEND else "enemies" if r <= FOE else "neutral"
func about(q: Vector2) -> String:
	if taken.has(area(q)): return Lang.t("Your district")
	var f := at(q)
	return "%s · %s" % [Lang.t(Game.story.data.factions[f].name), Lang.t(mood(f))] if f else ""
func legend() -> Array: return ([[MINE, Lang.t("Your district")]] if taken else []) + range(5).map(func(k: int) -> Array: return [color(k), Lang.t(Game.story.data.factions[names[k]].name)])
func paint(on: CityMap) -> void:
	var h := Game.world.half
	on.draw_texture_rect(_tex, Rect2(on.to_screen(Vector2(-h, h)), Vector2.ONE * h * 2.0 * on.k), false)

# ---------- their people ----------
func clear() -> void:
	for u in _group: Game.classic.others.erase(u)
	_group.clear()
	if _label: _label.queue_free(); _label = null
func update(dt: float) -> void:
	var k := Game.classic
	var p := Game.player
	if not k.on: if _group: clear()
	if not k.on: return
	if _group.is_empty():
		_next -= dt
		if _next <= 0.0 and Game.jobs.state != "active" and k.level() < 2 and not p.aloft and not Game.boats.at_sea(): _next = 5.0; gather()
		return
	var here := Vector2(p.x, p.y)
	var first := _group[0].officer
	var gone := _group.filter(func(u: Classic.Unit) -> bool: return u not in k.others)
	if gone and _group.size() > 0:
		# Somebody attacked one of them.
		for u in gone: _group.erase(u)
		if gone[0].side_of == "turf" and here.distance_to(Vector2(gone[0].officer.x, gone[0].officer.y)) < 60.0:
			Game.story.earn(_of, -1)
			Bus.note.emit("%s -1" % Lang.t(Game.story.data.factions[_of].name))
			_anger()
		if _group.is_empty():
			var last: PedBody = gone[-1].officer
			var f := _of
			_next = 45.0; clear()
			if here.distance_to(Vector2(last.x, last.y)) < 70.0: Game.war.provoke(f, Vector2(last.x, last.y))
			return
	var d := here.distance_to(Vector2(first.x, first.y))
	if d > 110.0: clear(); _next = randf_range(15.0, 35.0); return
	if _label:
		_label.position = World.to_godot(first.x, first.y, first.h + 2.45 * Game.size)
		_label.visible = _said and d < 14.0 and not Game.world.semantic
	if _group[0].side_of != "turf": return
	var friend := mood(_of) == "friends"
	for i in _group.size():
		var o := _group[i].officer
		o.state = 1; o.pace = 0.0
		var near := d < 11.0 and p.mode == PlayerBody.FOOT
		o.aim = 7 if near and friend and i == 0 else 0
		if near: o.place(o.x, o.y, o.h, rotate_toward(o.yaw, (here - Vector2(o.x, o.y)).angle(), dt * 3.0))
	if d < 9.0 and p.mode == PlayerBody.FOOT and not _said:
		_said = true
		_label.text = Lang.t((HELLO if friend else STARE)[_of]); _label.visible = true
	if friend and d < 3.0 and p.mode == PlayerBody.FOOT and Game.now - _gift.get(_of, -999.0) > 240.0: _give()
func _give() -> void:
	_gift[_of] = Game.now
	var k := Game.classic
	var what := ""
	if Game.story.rep[_of] >= 5 and k.armour < 100.0: k.armour = 100.0; what = "Body armour"
	elif k.health < 80.0: k.health = 100.0; what = "First aid"
	else: Game.money += 100; what = "Money for a coffee. A good one."
	Bus.note.emit(Lang.t("From friends: %s") % Lang.t(what))
	Game.sound.ui("pickup", -8.0)
func _anger() -> void:
	for u in _group: u.side_of = _of; u.awake = true; u.cool = randf_range(0.3, 1.0); u.officer.aim = 0
	if _label: _label.queue_free(); _label = null
## Three of them at a corner, out of sight. False: there is none.
func gather(d0 := 38.0, d1 := 75.0) -> bool:
	var p := Game.player
	var near: Array[Dictionary] = []
	for q in Game.jobs._walks:
		var d := Vector2(q.x - p.x, q.y - p.y).length()
		if d > d0 and d < d1 and q.h < 2.0 and at(Vector2(q.x, q.y)) != "": near.append(q)
	if near.is_empty(): return false
	var q := near[randi() % near.size()]
	_of = at(Vector2(q.x, q.y)); _said = false
	var foe := mood(_of) == "enemies"
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		var at_ := Vector2(q.x, q.y) + Vector2.from_angle(a) * 0.85
		var h := Game.map.height(at_.x, at_.y, q.h, 1.0)
		if is_nan(h) or Game.map.blocked(at_.x, at_.y, h): continue
		var u := Game.classic.add_gang(_of, at_.x, at_.y, h, color(names.find(_of)).to_rgba32() >> 8)
		u.officer.place(at_.x, at_.y, h, a + PI)
		if not foe: u.side_of = "turf"
		_group.append(u)
	if _group.is_empty(): return false
	if not foe: _label = Game.witness.tag("", color(names.find(_of)).lightened(0.45)); _label.pixel_size = 0.009; _label.visible = false
	return true
