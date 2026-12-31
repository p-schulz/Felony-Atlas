class_name Tuning
extends RefCounted
## What a garage builds into a vehicle, three stages each. It stays with the vehicle: in the garage, in the
## saved world, and with whoever steals it. Kept as metadata, the library knows nothing about it.

const MOST := 3
const WORDS := {
	"engine": { "name": "Engine", "what": "Pulls harder, runs faster" },
	"tyres": { "name": "Tyres", "what": "Hold in corners. The third set does not go flat" },
	"armour": { "name": "Armour", "what": "Bullets and walls do less" },
}
static var PARTS: Dictionary = Balance.of("vehicles/upgrades", WORDS)
const KINDS: Array[String] = ["car", "van", "bus", "truck", "motorcycle"]

static func can(c: CarBody) -> bool: return c != null and c.type in KINDS and not c.police
static func of(c: CarBody) -> Dictionary: return c.get_meta("parts", {})
static func stage(c: CarBody, part: String) -> int: return of(c).get(part, 0)
static func cost(c: CarBody, part: String) -> int: return PARTS[part].cost << stage(c, part)
static func fit(c: CarBody, part: String) -> void:
	var d := of(c).duplicate()
	d[part] = mini(MOST, d.get(part, 0) + 1)
	put(c, d)
static func put(c: CarBody, d: Dictionary) -> void:
	var l := {}
	for k: String in PARTS: if int(d.get(k, 0)) > 0: l[k] = clampi(int(d[k]), 1, MOST)
	if l: c.set_meta("parts", l)
	elif c.has_meta("parts"): c.remove_meta("parts")

static func pull(c: CarBody) -> float: return 1.0 + PARTS.engine.pull * stage(c, "engine")
static func pace(c: CarBody) -> float: return 1.0 + PARTS.engine.pace * stage(c, "engine")
static func grip(c: CarBody) -> float: return 1.0 + PARTS.tyres.grip * stage(c, "tyres")
static func hurt(c: CarBody) -> float: return maxf(0.05, 1.0 + PARTS.armour.hurt * stage(c, "armour"))
static func solid(c: CarBody) -> bool: return stage(c, "tyres") >= MOST
