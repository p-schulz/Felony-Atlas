class_name Crew
extends RefCounted
## Up to two people who come along: they walk with the player, ride with them and shoot at whoever
## shoots. They want paying every morning.

static var MOST: int = Balance.whole("money/crew/most")
static var HIRE: int = Balance.whole("money/crew/hire")
static var WAGE: int = Balance.whole("money/crew/wage")
const NAMES: Array[String] = ["Toni", "Kim", "Sascha", "Robin", "Luca", "Noa", "Mika", "Alex"]
const COLOR := 0x8a5a2a

class Mate:
	var name := ""
	var unit: Classic.Unit
	var aboard := false
	var stay := false
	var cool := 1.0
	var hp := Balance.whole("money/crew/hits")
	var partner := false           # from the police: not on the payroll

var list: Array[Mate] = []
var _day := -1
var _by := 0

func clear() -> void:
	if Game.classic: for m in list: Game.classic.others.erase(m.unit)
	list.clear(); _day = -1
func hire(free := false) -> bool:
	if list.size() >= MOST: Bus.note.emit("Two is a crew. Three is a queue."); return false
	if not free and not Game.places.pay(HIRE): return false
	var used := list.map(func(m: Mate) -> String: return m.name)
	var ok := NAMES.filter(func(n: String) -> bool: return n not in used)
	var m := Mate.new()
	m.name = ok[randi() % ok.size()]
	list.append(m); _place(m)
	Game.feats.note("crew")
	Bus.note.emit(Lang.t("%s comes along. %s a day.") % [m.name, Game.money_text(WAGE)])
	return true
func _place(m: Mate) -> void:
	var p := Game.player
	var at := Vector3(p.x, p.y, p.h)
	for i in 10:
		var q := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw + PI + (i % 5 - 2) * 0.7) * (1.4 + i * 0.15)
		var h := Game.map.height(q.x, q.y, p.h, 1.0)
		if not is_nan(h) and not Game.map.blocked(q.x, q.y, h) and Game.map.nav_clear(p.x, p.y, q.x, q.y): at = Vector3(q.x, q.y, h); break
	if m.unit == null:
		m.unit = Game.classic.add_gang("crew", at.x, at.y, at.z, COLOR, "smg")
		m.unit.hp = m.hp
	else:
		m.unit.officer.place(at.x, at.y, at.z, p.yaw)
		if m.unit not in Game.classic.others: Game.classic.others.append(m.unit)
	m.aboard = false
## A colleague for one shift; their name.
func partner(uniform: int) -> String:
	var used := list.map(func(m: Mate) -> String: return m.name)
	var ok := NAMES.filter(func(n: String) -> bool: return n not in used)
	var m := Mate.new()
	m.name = ok[randi() % ok.size()]; m.partner = true
	list.append(m); _place(m)
	m.unit.officer.id = -7900 - randi() % 90; m.unit.officer.shirt_hex = uniform; m.unit.gun = "pistol"
	Bus.note.emit(Lang.t("%s rides with you today.") % m.name)
	return m.name
func dismiss(who: String) -> void:
	for m: Mate in list.duplicate(): if m.partner and m.name == who: Game.classic.others.erase(m.unit); list.erase(m)
static func seats(c: CarBody) -> int: return { "car": 3, "van": 2, "truck": 1, "bus": 9, "motorcycle": 1, "speedboat": 3 }.get(c.type, 0)
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if list.is_empty(): _day = Game.world.day; return
	if Game.world.day != _day:
		_day = Game.world.day
		for m: Mate in list.duplicate():
			if m.partner: continue
			if Game.money >= WAGE: Game.money -= WAGE
			else: Bus.note.emit(Lang.t("%s does not work for free and leaves.") % m.name); k.others.erase(m.unit); list.erase(m)
	var here := Vector2(p.x, p.y)
	var driving := p.mode == PlayerBody.CAR and not p.rides
	var full := list.filter(func(m: Mate) -> bool: return m.aboard).size()
	for m: Mate in list.duplicate():
		if not m.aboard and m.unit not in k.others:
			Bus.note.emit(Lang.t("%s is down.") % m.name); list.erase(m); continue
		m.hp = m.unit.hp; m.cool -= dt
		if m.aboard:
			if driving: _shoot(m, here, p.h + 0.4, dt); continue
			_place(m); continue
		var o := m.unit.officer
		var at := Vector2(o.x, o.y)
		var d := at.distance_to(here)
		if driving and not m.stay and d < p.car.L / 2.0 + 3.0 and full < seats(p.car) and p.speed() < 5.0:
			m.aboard = true; full += 1; k.others.erase(m.unit)
			Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -8.0); continue
		if not m.stay and p.rides and d < 14.0: m.aboard = true; k.others.erase(m.unit); continue
		# Left behind, they find their way.
		if not m.stay and d > 70.0 and p.mode == PlayerBody.FOOT and not k.frozen(): _place(m); continue
		var busy := _shoot(m, at, o.h, dt)
		var i := list.find(m)
		var to := here - Vector2.from_angle(p.yaw + (0.6 if i else -0.6)) * 2.0
		if not Game.map.nav_free(to.x, to.y): to = here
		if m.stay or busy and d < 14.0 or d < 2.6 or at.distance_to(to) < 0.7: o.state = 1; o.pace = 0.0
		else: k._step_officer(m.unit, to, dt, clampf(p.speed() + 0.6, 2.0, 6.4) if d < 8.0 else 6.4)
## True while there is somebody to shoot at.
func _shoot(m: Mate, at: Vector2, h: float, _dt: float) -> bool:
	var k := Game.classic
	var o := m.unit.officer
	var foe: Classic.Unit = null
	var best := 24.0
	for u: Classic.Unit in k.others + (k.police if k.level() >= 3 or k.fired < 3.0 and k.level() > 0 else [] as Array[Classic.Unit]):
		if u.side_of in Classic.CIVIL or u.side_of == "race" or u.side_of == "guards" and not u.awake: continue
		if u.officer and u.side_of != "" and not u.awake: continue
		if u.car and u.side_of == "target" and not Game.beat.hot(u): continue
		var q := Vector2(u.officer.x, u.officer.y) if u.officer else Vector2(u.car.x, u.car.y)
		var d := q.distance_to(at)
		if d < best and Game.map.nav_clear(at.x, at.y, q.x, q.y): best = d; foe = u
	o.aim = 1 if foe else 0; Weapons.hand(o, "smg")
	if foe == null: return false
	var to := Vector2(foe.officer.x, foe.officer.y) if foe.officer else Vector2(foe.car.x, foe.car.y)
	if not m.aboard: o.place(o.x, o.y, o.h, (to - at).angle())
	if m.cool > 0.0: return true
	m.cool = randf_range(0.45, 0.9)
	var dir := (to - at).normalized()
	var hit := randf() < clampf(0.75 - best * 0.02, 0.2, 0.7)
	var end := to if hit else at + dir.rotated(randf_range(-0.1, 0.1)) * (best + 4.0)
	var from := Vector3(at.x + dir.x * 0.6, at.y + dir.y * 0.6, h + 1.3)
	Weapons.act(o, 5, 0.2); Game.fx.flash(from.x, from.y, from.z); Game.fx.tracer(from, Vector3(end.x, end.y, h + 1.1))
	Game.sound.play("smg", at.x, at.y, h + 1.3, -7.0)
	if hit:
		if foe.officer: k.shot(foe, at.x, at.y, 0.5)
		else: k.damage(foe.car, 10.0, "crew"); Game.damage.shot(foe.car, at)
	return true
## Some of what is meant for the player hits those beside them.
func shield() -> bool:
	if Game.player.mode != PlayerBody.FOOT: return false
	for m in list:
		if m.aboard or m.stay or randf() > 0.3 or Vector2(m.unit.officer.x - Game.player.x, m.unit.officer.y - Game.player.y).length() > 7.0: continue
		Game.classic.shot(m.unit, Game.player.x, Game.player.y, 0.4)
		return true
	return false
## E next to one of them, or next to friends who would come.
func use() -> bool:
	var p := Game.player
	for m in list:
		if m.aboard or Vector2(m.unit.officer.x - p.x, m.unit.officer.y - p.y).length() > 2.2: continue
		Game.places._at = { "x": p.x, "y": p.y, "kind": "crew", "id": "crew" }
		Game.places._ask(m.name, [[Lang.t("Come along") if m.stay else Lang.t("Wait here"), func() -> void: m.stay = not m.stay], [Lang.t("Go home"), func() -> void: Game.classic.others.erase(m.unit); list.erase(m)]] as Array[Array], Lang.t("%s a day.") % Game.money_text(WAGE))
		return true
	var f := Game.turf.friends()
	if f == "" or list.size() >= MOST: return false
	Game.places._at = { "x": p.x, "y": p.y, "kind": "crew", "id": "crew" }
	Game.places._ask(Lang.t(Game.story.data.factions[f].name), [[Lang.t("Hire someone") + " · " + Places.price(HIRE), func() -> void: hire()]] as Array[Array], Lang.t("They shoot, they ride along, they want %s every morning.") % Game.money_text(WAGE))
	return true
func capture() -> Array: return list.filter(func(m: Mate) -> bool: return not m.partner).map(func(m: Mate) -> Dictionary: return { "name": m.name, "hp": m.hp })
func restore(s: Array) -> void:
	for q: Dictionary in s:
		var m := Mate.new()
		m.name = q.name; m.hp = int(q.get("hp", 6)); list.append(m); _place(m)
	_day = Game.world.day
