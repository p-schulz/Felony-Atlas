extends Node
## The state of a running game, shared by its parts. Main (scripts/game/main.gd) runs it.

const BOOTH := 0xffb000
const VEHICLES := {                # length range, width, height (as in the traffic)
	"car": [4.3, 4.9, 1.8, 1.45], "van": [5.1, 5.6, 2.0, 2.05], "bus": [12.0, 12.0, 2.55, 3.1], "truck": [8.6, 9.4, 2.5, 3.4], "tank": [7.4, 7.4, 3.6, 2.4],
}
const CAR_COLORS: Array[int] = [0xe8e8e8, 0x1d1f22, 0x9aa0a6, 0x5b6168, 0x2c4a7a, 0x8c1c1c, 0xd8d2c4, 0x3a5a40, 0x6b4f3a, 0x1f6fb2]

var world: World
var map: OsmMap
var traffic: OsmTraffic            # null on a map without streets
var player: PlayerBody
var parked: CarSet                 # everything standing around
var jobs: Jobs
var classic: Classic
var fx: Effects
var blood: Blood
var sound: Sound
var radio: Radio
var crash: Crash
var weapons: Weapons
var story: Story
var save: SaveGame
var money := 0
var left_hand := false
var running := false
var paused := false                # the traffic stands still
var touch := false
var now := 0.0                     # game seconds
var rng := RandomNumberGenerator.new()

static func hex(c: int) -> Color: return Color.hex((c << 8) | 255)
static func money_text(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0: s = s.insert(i, ","); i -= 3
	return "$" + s

func new_car(type: String, x: float, y: float, h: float, yaw: float, color: int, id: int) -> CarBody:
	var d: Array = VEHICLES[type]
	var c := CarBody.new()
	c.type = type; c.id = id; c.color = color
	c.L = (d[0] + d[1]) / 2.0; c.W = d[2]; c.H = d[3]
	c.place(x, y, h, yaw)
	return c

## Everything solid that moves or can be moved around a point: traffic, trams and trains,
## parked and abandoned vehicles, police, the player, the phone booth.
func boxes_near(x: float, y: float, r: float, exclude: CarBody) -> Array[CarBody]:
	var out: Array[CarBody] = []
	if traffic: out.append_array(traffic.vehicles_near(x, y, r)); out.append_array(traffic.rail_near(x, y, r))
	out.append_array(parked.near(x, y, r))
	if classic:
		for u in classic.police + classic.others: if u.car and absf(u.car.x - x) < r and absf(u.car.y - y) < r: out.append(u.car)
	if exclude != player.car or exclude == null and player.car: out.append(player.body())
	if jobs and absf(jobs.booth_at.x - x) < r and absf(jobs.booth_at.y - y) < r: out.append(jobs.booth_box)
	return out.filter(func(c: CarBody) -> bool: return c != exclude and c.out < 1.2)

func fire_allowed() -> bool: return running and classic != null and not classic.frozen()
