class_name Record
extends RefCounted
## What the player has done in this world: ways, money, crimes and where they happened. The counts that
## missions and achievements need are in Classic.stats. Status > Statistics shows both, the city map the places.

const MOST := 1500                 # places kept, the oldest go first
const NEAR := 25.0                 # m and s: a second one of a kind there is the same crime
const SOON := 12.0
const NAMES := { "shot": "Shooting", "knockdown": "Assault", "carjack": "Car theft", "wreck": "Wreck", "police": "Attack on the police", "cannon": "Tank fire", "ram": "Hit and run",
	"explosive": "Explosion", "arson": "Arson", "robbery": "Robbery", "brawl": "Brawl" }
const COLORS := { "shot": Color("ffd23a"), "knockdown": Color("ff8a3a"), "carjack": Color("6fb0ff"), "wreck": Color("b48aff"), "police": Color("ff3b6a"), "cannon": Color("ff5a2a"), "ram": Color("c8a070"),
	"explosive": Color("ff5a2a"), "arson": Color("ff5a2a"), "robbery": Color("6fd3a0"), "brawl": Color("ff8a3a") }

var of := {}
var places: Array[Array] = []      # [x, y, kind], in order
var _last := {}                    # kind -> [x, y, when]
var _chase := 0.0

func _init() -> void: clear()
func clear() -> void:
	of = { "foot": 0.0, "car": 0.0, "bike": 0.0, "boat": 0.0, "air": 0.0, "rail": 0.0, "fastest": 0.0, "earned": 0, "spent": 0, "wanted": 0.0, "chase": 0.0, "stars": 0, "crimes": {} }
	places.clear(); _last.clear(); _chase = 0.0
func update(dt: float) -> void:
	if Cinema.on or Game.sandbox.on: return
	var p := Game.player
	var k := Game.classic
	var v := p.speed()
	var way := "foot"
	if Game.ride.on(): way = "rail"
	elif p.car: way = "air" if p.aloft or p.car.type == "heli" else "boat" if Boats.is_boat(p.car.type) else "bike" if p.car.is_two_wheeled() else "car"
	if v > 0.2: of[way] += v * dt
	if way in ["car", "bike"]: of.fastest = maxf(of.fastest, v * 3.6)
	if k.level() > 0 and not k.frozen(): of.wanted += dt; _chase += dt; of.chase = maxf(of.chase, _chase); of.stars = maxi(of.stars, k.level())
	else: _chase = 0.0
func money(by: int) -> void:
	if by > 0: of.earned += by
	else: of.spent -= by
func crime(kind: String, x: float, y: float) -> void:
	if Cinema.on or not NAMES.has(kind): return
	var q: Array = _last.get(kind, [INF, INF, -INF])
	_last[kind] = [x, y, Game.now]
	if Game.now - q[2] < SOON and Vector2(q[0], q[1]).distance_to(Vector2(x, y)) < NEAR: return
	of.crimes[kind] = of.crimes.get(kind, 0) + 1
	places.append([snappedf(x, 0.1), snappedf(y, 0.1), kind])
	if places.size() > MOST: places.pop_front()
func crimes() -> int:
	var n := 0
	for id: String in of.crimes: n += of.crimes[id]
	return n
func capture() -> Dictionary: return { "of": of.duplicate(true), "places": places.duplicate(true) }
func restore(s: Dictionary) -> void:
	clear()
	of.merge(s.get("of", {}), true)
	for q: Array in s.get("places", []): if q.size() == 3 and NAMES.has(q[2]): places.append(q)
