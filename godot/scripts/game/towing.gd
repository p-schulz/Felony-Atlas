class_name Towing
extends RefCounted
## The last vehicle the player used, which a world keeps, and what becomes of all they left somewhere: after
## a while it is towed away for bad parking, sooner if it blocks a street. It costs nothing. It is just gone.
## At the player's own front door and in a garage it may stand for ever.

const LONG := 600.0                # s of play
const BLOCKS := 150.0              # in the way of the traffic
const FAR := 70.0                  # m: never before the player's eyes
const HOME := 30.0                 # m around an own safe house
const NOT := ["heli", "speedboat", "rowboat", "tank"]

var last: CarBody
var left := {}                     # vehicle -> since when it stands there (Game.now)
var _at := 0.0

func update() -> void:
	var p := Game.player
	if p.car and not p.rides: last = p.car; left.erase(p.car)
	if Game.now - _at < 2.0 and Game.now >= _at: return
	_at = Game.now
	var gone: Array[CarBody] = []
	var here := {}
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if not c.used or c.type in NOT or c.solid_only: continue
		here[c] = true
		if not left.has(c): left[c] = Game.now
		if Game.now - left[c] > (BLOCKS if blocks(c) else LONG) and may(c): gone.append(c)
	for c: CarBody in left.keys(): if not here.has(c): left.erase(c)
	if gone: tow(gone)
## In the lane, or on rails.
static func blocks(c: CarBody) -> bool:
	var l := Game.jobs.near_lane(c.x, c.y, 2.6)
	return not l.is_empty() and absf(l.h - c.h) < 2.0
## Not while it may still be wanted, nor while anybody looks.
func may(c: CarBody) -> bool:
	var p := Game.player
	var d := Vector2(c.x - p.x, c.y - p.y).length()
	if Game.session or c.job or d < FAR or Game.jobs.state == "active" or Game.race.on or Game.duty.kind != "" or c == Game.classic.tank or Game.garages.bay_at(c.x, c.y, c.h): return false
	if d < 250.0 and Game.main.camera and Game.main.camera.is_position_in_frustum(World.to_godot(c.x, c.y, c.h + 1.0)): return false
	if not blocks(c): for q in Game.places.list: if q.kind == "house" and Game.places.owned.has(q.id) and Vector2(q.x - c.x, q.y - c.y).length() < HOME: return false
	return true
func tow(cars: Array[CarBody]) -> void:
	for c in cars:
		Game.parked.erase(c); left.erase(c)
		Game.classic.smoking.erase(c); Game.classic.burning.erase(c)
	var c := last if last in cars else cars[0]
	if cars.size() > 1: Bus.note.emit(tr("Parking violation: %d of your vehicles were towed away. No charge.") % cars.size())
	else: Bus.note.emit(Lang.vehicle(tr("Parking violation: your {car} was towed away. No charge."), c.color, c.type))
	if last in cars: last = null
	Game.save.due = true

# ---------- kept ----------
func age(c: CarBody) -> float: return Game.now - left[c] if left.has(c) else 0.0
