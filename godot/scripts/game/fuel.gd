class_name Fuel
extends RefCounted
## An option: vehicles need petrol, or a socket. A full one goes about 9 km.

const RANGE := { "car": 9000.0, "van": 8000.0, "truck": 9000.0, "bus": 9000.0, "motorcycle": 7000.0 }
const PRICE := 0.6                 # per percent
var _left := {}                    # CarBody -> share
var _said := 0

## Switched on in a running city it waits for the next start: that is when the stations open.
static var stations := false
static func on() -> bool: return stations and Settings.get_value("fuel")
static func needs(c: CarBody) -> bool: return c != null and RANGE.has(c.type) and not c.rail
func left(c: CarBody) -> float:
	if not _left.has(c): _left[c] = 0.35 + 0.65 * (hash(c.id) % 100) / 100.0
	return _left[c]
func empty(c: CarBody) -> bool: return on() and needs(c) and left(c) <= 0.0
func update(dt: float, keys: Intent) -> void:
	var p := Game.player
	if not on() or p.mode != PlayerBody.CAR or not needs(p.car): return
	if Game.feats.on("petrol"): return
	var before := left(p.car)
	_left[p.car] = maxf(0.0, before - (p.speed() * (1.35 if keys.up else 0.8) + 0.5) * dt / RANGE[p.car.type])
	if before > 0.12 and _left[p.car] <= 0.12: Bus.note.emit("The tank is nearly empty.")
	if before > 0.0 and _left[p.car] <= 0.0: Bus.banner.emit(Lang.t("Empty"), Lang.t("It rolls for as long as it rolls"), "bad")
	if _left.size() > 200: _left = { p.car: _left[p.car] }
func fill(q: Dictionary) -> void:
	var p := Game.player
	if p.mode != PlayerBody.CAR or not needs(p.car): Bus.note.emit("Come back with something that has a tank."); return
	var c := p.car
	var n := ceili((1.0 - left(c)) * 100.0 * PRICE)
	if n < 2: Bus.note.emit("Full already."); return
	var most := mini(n, Game.money)
	Game.places._ask(Game.places.title(q), [[Lang.t("Fill it up") + " · " + Game.money_text(n), func() -> void: if Game.places.pay(n): _left[c] = 1.0; Game.sound.ui("good", -8.0)],
		[Lang.t("For what I have") + " · " + Game.money_text(most), func() -> void: if most > 0: Game.money -= most; _left[c] = minf(1.0, left(c) + most / PRICE / 100.0)],
		[Lang.t("Fill up and drive off"), func() -> void: _left[c] = 1.0; Game.classic.crime("carjack", p.x, p.y); Bus.note.emit("They wrote down the number plate.")]] as Array[Array], Lang.t("Tank: %d %%") % roundi(left(c) * 100.0))
