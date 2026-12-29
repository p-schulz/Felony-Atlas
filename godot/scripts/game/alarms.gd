class_name Alarms
extends RefCounted
## Every second car at the curb minds being hit by another vehicle or being broken into: ten seconds of horn and
## all lamps. The same cars every time. The scanner sets off any of them (scanner.gd).

const LASTS := 10.0
const BEAT := 0.7                  # s from one beep to the next; the lamps are lit for the first half
const KNOCK := 1.0                 # m/s: a slower touch wakes nobody
const MOST := 8                    # at once

static var able := ClassDB.class_has_method("CarBody", "set_hazard")      # not with older libraries: then they only beep
var _on: Array[Dictionary] = []    # car, for: s so far, beat: s to the next beep, waits: until the door opens

func clear() -> void:
	for a in _on: _dark(a.car)
	_on.clear()
func rings(c: CarBody) -> bool: return _on.any(func(a: Dictionary) -> bool: return a.car == c)
## The generator's parked cars have the ids from -1000 down (Main.start). Whoever got in once has the key.
static func armed(c: CarBody) -> bool:
	return c.id <= -1000 and c.type in ["car", "van"] and not c.used and not c.wreck and not c.starter and not c.job and (absi(c.id) * 2654435761 >> 13) % 2 == 0
func knock(c: CarBody) -> void: if armed(c) and Game.parked.has(c): start(c)
func break_in(c: CarBody) -> void: if armed(c): start(c, true)
func start(c: CarBody, waits := false) -> void:
	if c.wreck or rings(c) or _on.size() >= MOST: return
	_on.append({ "car": c, "for": 0.0, "beat": 0.0, "waits": waits })

func update(dt: float) -> void:
	for a in _on.duplicate():
		var c: CarBody = a.car
		if a.waits:
			if Game.boarding.active and Game.boarding._car == c and c.door == 0.0: continue
			if c.door == 0.0 and Game.player.car != c: _on.erase(a); continue       # changed their mind on the way
			a.waits = false
		a.for += dt
		if a.for >= LASTS or c.wreck or c != Game.player.car and not Game.parked.has(c): _dark(c); _on.erase(a); continue
		a.beat -= dt
		if a.beat <= 0.0:
			a.beat += BEAT
			# People look once, not at every beep.
			if a.for <= dt: Game.sound.horn(c)
			else: Game.sound.play("horn_car", c.x, c.y, c.h + 1.0, -5.0, 1.0 + 0.05 * (absi(c.id) % 6))
			if Game.session: Game.session.shared.honk(c)
		# For whoever wants nothing to flash the lamps just stay on.
		if able: c.hazard = a.beat > BEAT / 2.0 or not Settings.get_value("flashes")
func _dark(c: CarBody) -> void: if able: c.hazard = false
