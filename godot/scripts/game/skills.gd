class_name Skills
extends RefCounted
## What the player gets better at by doing it. Five levels each, nothing to choose and nothing to buy.
## Whoever wants to know what a level does asks edge(): 1 at the start, further from 1 with every level.

## what brings a point, and what a level changes: { effect: per level }.
const WORDS := {
	"drive": { "name": "DRIVING", "how": "Drive. Slowly does not count.", "gives": "Grip +%d %%, dents -%d %%" },
	"foot": { "name": "ON FOOT", "how": "Run, swim, climb and hit people.", "gives": "Speed +%d %%, falls hurt -%d %%" },
	"shoot": { "name": "SHOOTING", "how": "Hit what you aim at.", "gives": "Spread -%d %%, pause between shots -%d %%" },
	"scan": { "name": "SCANNING", "how": "Switch things with the scanner.", "gives": "Reach +%d %%, charges %d %% faster" },
}
static var LIST: Dictionary = Balance.of("player/skills", WORDS)
static var STEPS: Array = Balance.row("player/levels")
static var PER: Dictionary = Balance.of("player/practice/m_per_point")  # m for a point
static var BRISK: float = Balance.num("player/practice/brisk")  # m/s: slower is no exercise
static var HIT: float = Balance.num("player/practice/hit")
static var BLOW: float = Balance.num("player/practice/blow")
static var CELL: float = Balance.num("player/practice/cell")

var points := { "drive": 0.0, "foot": 0.0, "shoot": 0.0, "scan": 0.0 }

func level(id: String) -> int: return STEPS.filter(func(n: int) -> bool: return points[id] >= n).size()
## 0 .. 1 on the way to the next level.
func part(id: String) -> float:
	var n := level(id)
	if n == STEPS.size(): return 1.0
	var from: int = STEPS[n - 1] if n else 0
	return (points[id] - from) / float(STEPS[n] - from)
func edge(id: String, what: String) -> float: return 1.0 + LIST[id].of[what] * level(id)
func more(id: String, n: float) -> void:
	if n <= 0.0 or Cinema.on or Game.sandbox.on: return
	var was := level(id)
	points[id] = minf(points[id] + n, STEPS[-1])
	if level(id) == was: return
	Bus.banner.emit(Lang.t(LIST[id].name), Lang.t("Level %d of %d") % [level(id), STEPS.size()], "good")
	Game.sound.ui("good", -6.0); Game.save.due = true
## What this level gives, in words. From level 0 on it tells what the first would.
func gives(id: String) -> String:
	var n := maxi(1, level(id))
	return Lang.t(LIST[id].gives) % LIST[id].of.values().slice(0, 2).map(func(v: float) -> int: return roundi(absf(v) * n * 100.0))
func update(dt: float) -> void:
	var p := Game.player
	var v := p.speed()
	if Game.ride.on() or p.aloft or Game.classic.frozen(): return
	if p.mode == PlayerBody.CAR: if v > BRISK or p.car.type in ["bicycle", "scooter"] and v > 4.0: more("drive", v * dt / PER.drive)
	elif p.swim or v > 2.5: more("foot", maxf(v, 2.0 if p.swim else 0.0) * dt / PER.foot)
	elif p.climbs > 0.0: more("foot", dt * 1.5)
func capture() -> Dictionary: return points.duplicate()
func restore(s: Dictionary) -> void: for id: String in points: points[id] = clampf(float(s.get(id, 0.0)), 0.0, STEPS[-1])
