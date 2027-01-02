extends Node
## The state of a running game, shared by its parts. Main (scripts/game/main.gd) runs it.

const BOOTH := 0xffb000
const VEHICLES := {                # length range, width, height (as in the traffic)
	"car": [4.3, 4.9, 1.8, 1.45], "van": [5.1, 5.6, 2.0, 2.05], "bus": [12.0, 12.0, 2.55, 3.1], "truck": [8.6, 9.4, 2.5, 3.4], "tank": [7.4, 7.4, 3.6, 2.4],
	"heli": [9.0, 9.0, 2.4, 3.1], "speedboat": [6.4, 6.4, 2.3, 1.2], "rowboat": [3.9, 3.9, 1.45, 0.7], "trailer": [4.2, 4.2, 1.76, 1.1], "caravan": [6.6, 6.6, 2.2, 2.7], "tram": [18.0, 18.0, 2.65, 3.5],
	"motorcycle": [2.15, 2.15, 0.8, 1.15], "bicycle": [1.75, 1.75, 0.6, 1.05], "scooter": [1.15, 1.15, 0.5, 1.15],
}
const CAR_COLORS: Array[int] = [0xe8e8e8, 0x1d1f22, 0x9aa0a6, 0x5b6168, 0x2c4a7a, 0x8c1c1c, 0xd8d2c4, 0x3a5a40, 0x6b4f3a, 0x1f6fb2]

var world: World
var map: OsmMap
var traffic: OsmTraffic            # null on a map without streets
var player: PlayerBody
var parked: CarSet                 # everything standing around
var jobs: Jobs
var classic: Classic
var medics := Medics.new()
var blaze := Blaze.new()
var brigade := Brigade.new()
var fx: Effects
var blood: Blood
var sound: Sound
var radio: Radio
var crash: Crash
var tumble := Tumble.new()
var boarding := Boarding.new()
var damage := Damage.new()
var shutter: Shutter
var places: Places
var garages: Garages
var malls: Malls
var towing := Towing.new()
var race := Race.new()
var route := Route.new()
var witness: Witness
var marks: Marks
var cast: Cast
var alarms := Alarms.new()       # of parked cars
var scanner: Scanner               # the survey view, and what it can switch
var blocks: Blocks
var duty: Duty
var unstuck := Unstuck.new()     # FIX ME, and the hint that there is such a thing
var tipsy := Tipsy.new()           # what the player had to drink
var habits: Habits               # what passers-by do besides walking
var impact: Impact                 # how a blow feels, a child of the Hud
var tally: Tally                    # counts what the player does during a job
var gifts: Gifts
var feast: Feast
var stunts: Stunts
var finds: Finds
var cameras: Cameras
var posters: Posters
var atlas: Atlas
var ride := Ride.new()
var lifts: Lifts                   # up tall buildings, on the outside
var town: Town                     # washes, hiding places, taxi ranks
var crossings: Crossings          # barriers, and what trains do to cars
var news := News.new()
var inbox := Inbox.new()
var animals: Animals
var main: Node
var sandbox: Sandbox
var vans: Vans
var sights: Sights
var trailers: Trailers
var below: Below
var tunnels: Tunnels
var indoors: Indoors
var magic := Magic.new()
var beat := Beat.new()
var war := War.new()
var rivals := Rivals.new()
var tour := Tour.new()
var crew := Crew.new()
var endless := Endless.new()
var heist := Heist.new()
var events: Events
var daily := Daily.new()
var goods := Goods.new()
var fuel := Fuel.new()
var holdup := Holdup.new()
var trade := Trade.new()
var turf: Turf
var pad_active := false            # a controller was used last
var feats := Feats.new()
var helis: Helis
var boats: Boats
var view: OsmAgentView
var fading: Array[CarBody] = []    # driven into a garage, going out of sight
var weapons: Weapons
var story: Story
var save: SaveGame
var session: Session                # with others; null when alone
var money := 0:
	set(v):
		if classic and v != money: classic.record.money(v - money); Measure.money(v - money)
		money = v
var mode := ""                     # of the world: learn, story, free (a city without the story); "": from before there were modes, with everything in it
var left_hand := false
var running := false
var paused := false                # the traffic stands still
var touch := false
var size := 1.0                    # of road vehicles and people; the city keeps its own
var now := 0.0                     # game seconds
var rng := RandomNumberGenerator.new()

## How hard it is, in the player's own words: 1 is as it was made. In company everybody plays the same.
func hard(what: String) -> float: return 1.0 if session else Settings.get_value("hard_" + what) / 100.0
## Seconds for a job.
func secs(n: float) -> float: return n * hard("time")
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
	c.L = (d[0] + d[1]) / 2.0 * size; c.W = d[2] * size; c.H = d[3] * size
	c.place(x, y, h, yaw)
	return c

## Storeys, doors and shop windows are as high as people need them.
func fit_houses() -> void:
	RenderingServer.global_shader_parameter_set("lx_size", size)
	if world.shops: world.shops.fit(size)
	if world.fronts: world.fronts.fit(size)

## Makes everyone smaller or larger, those who are there too. Bodies on the ground stay as they fell.
func resize(k: float) -> void:
	var f := k / size
	if f == 1.0: return
	size = k; fit_houses()
	garages.clear(); malls.clear()
	if traffic: traffic.set_size(k)
	var cars := {}
	for i in parked.size(): cars[parked.at(i)] = true
	if player.car: cars[player.car] = true
	var people: Array[PedBody] = [player.ped]
	for u in classic.police + classic.others:
		if u.car: cars[u.car] = true
		if u.officer: people.append(u.officer)
	for m in classic.torches: people.append(m.ped)
	for c: CarBody in cars: c.L *= f; c.W *= f; c.H *= f
	for q in people: if not q.is_limp(): q.size *= f

## Everything solid that moves or can be moved around a point: traffic, trams and trains,
## parked and abandoned vehicles, police, the player, the phone booth.
func boxes_near(x: float, y: float, r: float, exclude: CarBody) -> Array[CarBody]:
	var out: Array[CarBody] = []
	if traffic: out.append_array(traffic.vehicles_near(x, y, r)); out.append_array(traffic.rail_near(x, y, r))
	out.append_array(parked.near(x, y, r))
	if classic:
		for u in classic.police + classic.others: if u.car and absf(u.car.x - x) < r and absf(u.car.y - y) < r: out.append(u.car)
	if (exclude != player.car or exclude == null and player.car) and absf(player.x - x) < r and absf(player.y - y) < r: out.append(player.body())
	if trailers and trailers.on and absf(trailers.on.x - x) < r and absf(trailers.on.y - y) < r and exclude != player.car: out.append(trailers.on)
	if session: for c: CarBody in session.others.cars() + session.shared.cars: if absf(c.x - x) < r and absf(c.y - y) < r: out.append(c)
	if helis: for c in helis.aloft(): if absf(c.x - x) < r and absf(c.y - y) < r: out.append(c)
	if marks: for w in marks.near(x, y, r): out.append(w.box)
	if jobs and absf(jobs.booth_at.x - x) < r and absf(jobs.booth_at.y - y) < r: out.append(jobs.booth_box)
	return out.filter(func(c: CarBody) -> bool: return c != exclude and c.out < 1.2)

func fire_allowed() -> bool: return running and classic != null and not classic.frozen() and not tumble.active and not boarding.active and not shutter.busy()

const SCOOTER_COLORS: Array[int] = [0x9be022, 0x19c7c1, 0xff5a1f]      # as scooter_colour() in core/src/traffic/agents.h
## What a particular vehicle is called.
static func car_name(c: CarBody) -> String:
	if c.police: return "police airship" if Helis.is_ship(c) else "police helicopter" if c.type == "heli" else "police car"
	return "ambulance" if c.ambulance else "taxi" if c.service == 1 else "fire engine" if c.service == 2 else "sleigh" if c.service == Magic.SLEIGH else type_name(c.type)
static func type_name(type: String) -> String: return "e-scooter" if type == "scooter" else "helicopter" if type == "heli" else "rowing boat" if type == "rowboat" else type
## The e-scooter of someone who was knocked off it. Cleared away out of sight if nobody takes it.
func leave_scooter(q: PedBody, x: float, y: float, v: Vector2) -> void:
	var c := new_car("scooter", x, y, q.h, q.yaw, SCOOTER_COLORS[posmod(q.id, 3)], -40000 - q.id)
	c.lights_off = true; c.loose = true
	parked.add(c)
	crash.kick(c, v, randf_range(-3.0, 3.0))
	crash.topple(c)
	crash.forget_later(c)
