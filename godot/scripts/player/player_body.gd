class_name PlayerBody
## Someone who walks and drives: the player, but also every police driver and a car rolling on
## without a driver. Port of web/src/play/player.js; same numbers, same order. World frame:
## x east, y north, h up, yaw from east, counter-clockwise.

enum { FOOT, CAR }

static var WALK: float = Balance.num("player/moves/walk")
static var RUN: float = Balance.num("player/moves/run")
static var BACK: float = Balance.num("player/moves/back")
const TURN := 3.4
const RADIUS := 0.32
const CLIMB := 1.0
static var JUMP: float = Balance.num("player/moves/jump")  # up to 2.4 m high, 1.1 s in the air
static var BREATH: Dictionary = Balance.of("player/breath")
const GRAVITY := 16.0
# The player's cars, see _corner. Everybody else drives like the prototype, whose speeds they know.
static var HOLD: float = Balance.num("vehicles/feel/hold")  # m/s2 across per unit of grip that the tyres take in a curve
static var SWING: float = Balance.num("vehicles/feel/swing")  # rad/s that a rear without grip adds
const BUILD := {
	"car": { "wheelbase": 2.7, "skid": 0.0, "heavy": false },
	"van": { "wheelbase": 3.2, "skid": 0.0, "heavy": false },
	"bus": { "wheelbase": 6.5, "skid": 0.0, "heavy": false },
	"truck": { "wheelbase": 5.0, "rear": 3.0, "skid": 0.0, "heavy": false },
	# Two wheels. lean: into the curve; hold: m/s of a knock that throws the rider; push: how much
	# of the speed counts against posts and props.
	"motorcycle": { "wheelbase": 1.44, "skid": 0.0, "heavy": false, "lean": 1.0, "push": 0.2 },
	"bicycle": { "wheelbase": 1.04, "skid": 0.0, "heavy": false, "lean": 1.0, "push": 0.1 },
	"scooter": { "wheelbase": 0.9, "skid": 0.0, "heavy": false, "lean": 0.7, "push": 0.1 },
	# Tracked: turns on the spot (rad/s), shoves loose vehicles aside.
	"tank": { "wheelbase": 4.2, "skid": 0.95, "heavy": true },
	# On the water. The bow turns, the hull slides on for a while. row: pulled along by strokes.
	"speedboat": { "wheelbase": 3.0, "skid": 0.0, "heavy": false, "boat": 1.25 },
	"rowboat": { "wheelbase": 2.0, "skid": 0.0, "heavy": false, "boat": 0.85, "row": true },
	# See _fly. climb: m/s up and down.
	"heli": { "wheelbase": 3.0, "heavy": false },
}
static var SPECS: Dictionary = Balance.of("vehicles/driving", BUILD)

var map: OsmMap
var mode := FOOT
var x: float
var y: float
var h: float
var yaw: float
var v := 0.0                       # forward speed on foot
var car: CarBody
var rides := 0                     # the train the player is in, see Ride
var vx := 0.0                      # velocity while driving
var vy := 0.0
var steer := 0.0
var swing := 0.0                   # -1..1, how far the rear has let go, and to which side the nose turns
var spin := 0.0                    # rad/s from a blow, on top of the steering
var crash: Crash                   # shares collisions between both; null: only this one moves
var jolt := 0.0                    # hardest knock by another vehicle since the last look
var before := Vector2.ZERO         # velocity at the start of the frame
var _dive := 0.0
var bump := 0.0                    # seconds since the last collision
var wet := 0.0                     # road wetness: less grip, longer braking
var impacts: Array[Dictionary] = []# collisions since the last read: { ref, speed, foot }
var vz := 0.0
var air := false
var fall_top := 0.0
var landed := 0.0                  # height of the last landing
var aloft := false                 # in a helicopter, off the ground
var spool := 0.0                   # its rotor: 0 stands .. 1 turns fast enough
var rolls := true                   # turns round its rear axle; the web edition turned round the middle
var wades := false                 # goes into the water instead of stopping at it: the player
var soak := 0.0                    # seconds in the water
var swim := false                  # at the surface, by themselves
var breath := 1.0                  # how long they still can
var swum := 0.0                    # m
var hang := false                  # a vehicle with no wheel on the ground
var climbs := 0.0                  # m: the edge above a wall the player is climbing; 0: none
var climbed := 0.0                 # m, since the last look
var _top := Vector2.ZERO           # where one stands up there
var _climb_v := 0.0                # m/s up, smoothed over kerbs
var ped := PedBody.new()           # how the walker is drawn
var _walk_dir := NAN

func _init(m: OsmMap, at_x: float, at_y: float, heading := 0.0) -> void:
	map = m; x = at_x; y = at_y; yaw = heading
	h = surface(x, y, 0.0, 50.0)
	ped.id = -1; ped.size = 1.02 * Game.size; ped.state = 1; ped.shirt_hex = 0xff7a1a; ped.scale = 1.0
	ped.place(x, y, h, yaw)

func surface(px: float, py: float, ref: float, climb := 1.2) -> float:
	var g := map.height(px, py, ref, climb)
	if wades and Game.stunts: g = Game.stunts.top(px, py, ref if is_nan(g) else g, ref)
	return ref if is_nan(g) else g
func speed() -> float: return sqrt(vx * vx + vy * vy) if mode == CAR else absf(v)
func forward_speed() -> float: return vx * cos(yaw) + vy * sin(yaw) if mode == CAR else v
## The shape traffic and police see.
## How far behind the middle the axle is that does not steer: what a vehicle turns round. 0: the middle itself.
func pivot() -> float:
	if mode != CAR or not rolls: return 0.0
	var s: Dictionary = SPECS.get(car.type, SPECS.car)
	return 0.0 if s.get("skid", 1.0) > 0.0 or s.has("boat") else float(s.get("rear", s.wheelbase / 2.0)) * Game.size
func body() -> CarBody:
	if mode == CAR: return car
	var b := CarBody.new()
	b.L = 0.6 * Game.size; b.W = b.L; b.H = 1.8 * Game.size; b.v = speed(); b.solid_only = true
	b.place(x, y, h, yaw)
	return b

## Straight into the water: it closes over whoever is not in a boat.
func _plunge(power: float) -> void:
	if mode == FOOT: swim = true; vz = 0.0; air = false; h = map.water_level(); ped.gait = 0.0
	else: soak = 1e-3
	var nose := Vector2(vx, vy).normalized() * car.L * 0.5 if mode == CAR else Vector2.ZERO
	Game.fx.splash(x + nose.x, y + nose.y, power, Vector2(vx, vy) if mode == CAR else Vector2.from_angle(yaw) * v)
	v = 0.0
func _sea(px: float, py: float) -> bool: return wades and map.wet(px, py) == 1 and not map.covered(px, py, h) and not _cheats("water")
## A vehicle goes under, the heavy end first.
func _sink(dt: float) -> void:
	soak += dt
	var k := exp(-1.6 * dt)
	vx *= k; vy *= k
	if not map.car_blocked(x + vx * dt, y + vy * dt, yaw, car.L, car.W, 0.0, car.H, -1.0, true): x += vx * dt; y += vy * dt
	h -= dt * minf(1.1, 0.25 + soak * 0.4)
	car.place(x, y, h, yaw, lerpf(car.pitch, 0.3 if SPECS[car.type].has("boat") else -0.28, minf(1.0, dt * 0.9)))
	car.roll = lerpf(car.roll, 0.12, minf(1.0, dt * 0.6)); car.v = speed(); car.brake = 0
	if h > -car.H and randf() < dt * 14.0: Game.fx.bubbles(x, y, car.L * 0.4)
func sunk() -> bool: return soak > 0.0 and h < -(car.H if car else 2.0) - 0.4
func _cheats(id: String) -> bool: return self == Game.player and Game.feats.on(id)
func jump() -> bool:
	if mode == CAR and not hang and _cheats("hop") and not SPECS[car.type].has("boat") and car.type != "heli": hang = true; vz = 6.5; return true
	if climbs > 0.0: climbs = 0.0; _over = -1.0; air = true; vz = 0.0; fall_top = h; ped.aim = 0; Deed.play(ped, Deed.NONE); return true
	if mode != FOOT or air or swim: return false
	if self == Game.player and _wall(): return true
	air = true; vz = JUMP * sqrt(Game.size) * (2.2 if _cheats("jump") else 1.0); fall_top = h
	return true

## A wall right ahead with a roof, a ledge or a container on top: up it goes, by pipes and sills.
const REACH_UP := 3.05             # m: a fence, a wall, a shed, the roof of a van
const FACADE := 21.0               # for developers: whole fronts of houses
func _reach() -> float: return 200.0 if _cheats("spider") else FACADE if self == Game.player and Settings.get_value("dev") and Settings.get_value("climb_all") else REACH_UP
func _wall() -> bool:
	var dir := Vector2.from_angle(yaw if is_nan(_walk_dir) else _walk_dir)
	if _over_fence(dir) or _onto_vehicle(dir): return true
	var reach := _reach()
	var hit := false
	for d: float in [0.45, 0.7, 0.95, 1.25, 1.6, 2.0]:
		var q := Vector2(x, y) + dir * d
		if not hit:
			if d > 1.0: return false
			hit = map.blocked(q.x, q.y, h, 1.9 * Game.size, 0.8, 0.1)
			if not hit: continue
		var g := map.height(q.x, q.y, h + maxf(FACADE, reach), FACADE)
		if is_nan(g) or g < h + 1.0 or g > h + reach: continue
		if map.blocked(q.x, q.y, g, 1.9 * Game.size, 0.8, 0.2) or map.blocked(x, y, h + 0.5, g - h, 0.8, 0.05): continue
		climbs = g; _top = q; v = 0.0; yaw = dir.angle(); _over = -1.0
		return true
	return false
## A fence or a garden wall: up, and down on the other side.
func _over_fence(dir: Vector2) -> bool:
	if not map.has_method("fence_top"): return false
	for d: float in [0.35, 0.6, 0.85]:
		var top := map.fence_top(x + dir.x * d, y + dir.y * d, h, 0.1)
		if is_nan(top): continue
		if top > h + REACH_UP or top < h + 0.5: return false
		for over: float in [0.5, 0.8, 1.1, 1.5, 2.0]:
			var q := Vector2(x, y) + dir * (d + over)
			var g := map.height(q.x, q.y, top, 0.6)
			if is_nan(g) or map.blocked(q.x, q.y, top, 1.9 * Game.size, 0.1, 0.25) or map.blocked(q.x, q.y, g, 1.9 * Game.size, 0.8, 0.25): continue
			climbs = top; _top = q; v = 0.0; yaw = dir.angle(); _over = -1.0
			return true
		return false
	return false
## Onto the bonnet, the roof, the lorry. Who comes running jumps, as long as that is high enough.
func _onto_vehicle(dir: Vector2) -> bool:
	var near := Game.boxes_near(x, y, 9.0, null)
	for d: float in [0.5, 0.8, 1.1]:
		var q := Vector2(x, y) + dir * d
		for o in near:
			var top := deck(o, q.x, q.y)
			if is_nan(top) or top < h + 0.4 or top > h + REACH_UP or absf(o.v) > 1.0: continue
			if absf(v) > 2.6 and top - h < 1.6 * Game.size: return false
			q += dir * 0.35
			var on := deck(o, q.x, q.y)
			if is_nan(on) or map.blocked(q.x, q.y, on, 1.9 * Game.size, 0.8, 0.2): return false
			climbs = maxf(top, on); _top = q; v = 0.0; yaw = dir.angle(); _over = -1.0
			return true
	return false
## How high one stands on a vehicle at that point; NAN: beside it, or nothing to stand on.
const FLAT := ["bus", "truck", "caravan", "trailer"]
static func deck(o: CarBody, px: float, py: float) -> float:
	if o.solid_only or o.W < 1.2 * Game.size or o.type in ["heli", "speedboat", "rowboat"]: return NAN
	var e := Vector2(px - o.x, py - o.y).rotated(-o.yaw)
	if absf(e.x) > o.L / 2.0 or absf(e.y) > o.W / 2.0: return NAN
	var a := e.x / o.L
	if o.type in FLAT: return o.h + o.H
	# The bonnet, and the boot of a car.
	if o.type == "van": return o.h + o.H * (0.6 if a > 0.34 else 1.0)
	if o.type == "car": return o.h + o.H * (0.66 if a > 0.2 else 0.72 if a < -0.38 else 1.0)
	return o.h + o.H
## The last metre: over the edge, a hand and one foot first, after a clip that moves ahead and up evenly.
var _over := -1.0                  # how far that is, 0 .. 1; below 0: not there yet
var _under := Vector3.ZERO
func _climb_on(dt: float) -> void:
	if _over < 0.0 and climbs - h <= 1.05 and Settings.get_value("clips") and ped.has_method("play"):
		_over = 0.0; _under = Vector3(x, y, h); Deed.play(ped, Deed.CLIMB)
	if _over >= 0.0:
		_over = minf(1.0, _over + dt / Deed.SECS[Deed.CLIMB]); climbed += (climbs - _under.z) * dt / Deed.SECS[Deed.CLIMB]
		x = lerpf(_under.x, _top.x, _over); y = lerpf(_under.y, _top.y, _over); h = lerpf(_under.z, climbs, _over)
		ped.aim = 0; ped.state = 1; ped.air = false; ped.course = 0.0
		if _over >= 1.0: h = climbs; climbs = 0.0; _over = -1.0
		ped.place(x, y, h, yaw)
		return
	var up := minf(climbs - h, (2.3 if climbs - h > 2.6 else 3.4) * (3.0 if _cheats("spider") else 1.0) * dt)
	h += up; climbed += up
	if climbs - h < 0.02: x = _top.x; y = _top.y; h = climbs; climbs = 0.0; ped.aim = 0
	else: ped.aim = 6
	ped.gait += dt * 6.0; ped.state = 1; ped.air = climbs > 0.0; ped.course = 0.0
	ped.place(x, y, h, yaw)

func update(dt: float, keys: Intent, others: Array[CarBody]) -> void:
	bump += dt; held = maxf(0.0, held - dt)
	if rides: return
	if mode == FOOT: _walk(dt, keys, others)
	elif car.type == "heli": _fly(dt, keys, others)
	else: _drive(dt, keys, others)
	keep_in()

## The land goes on beyond the map, the player does not: whatever they walk, drive, fly or are thrown
## with ends here. True when it held them back.
const BORDER := 4.0                # m before the end of the map
func keep_in() -> bool:
	if not Game.world or not Game.world.map: return false
	var lim := Game.world.half - BORDER
	if h < Below.EDGE or absf(x) <= lim and absf(y) <= lim: return false
	var out := Vector2(signf(x) if absf(x) > lim else 0.0, signf(y) if absf(y) > lim else 0.0)
	x = clampf(x, -lim, lim); y = clampf(y, -lim, lim)
	if mode == CAR:
		if out.x * vx > 0.0: vx = 0.0
		if out.y * vy > 0.0: vy = 0.0
		if car: car.place(x, y, h, yaw, car.pitch)
	else: ped.place(x, y, h, yaw)
	held = 0.5
	return true
var held := 0.0                    # s since the border held them, counted down

func _can_stand(px: float, py: float) -> bool:
	# Steps up to 1 m are climbed; any drop is allowed; in the air only walls stop you.
	if map.blocked(px, py, h, 1.9 * Game.size, 0.1 if air else 0.8, 0.25, wades): return false
	return air or surface(px, py, h, CLIMB) <= h + CLIMB

func _walk(dt: float, keys: Intent, others: Array[CarBody]) -> void:
	if soak > 0.0:
		soak += dt; h -= dt * minf(1.3, 0.4 + soak)
		ped.place(x, y, h, yaw); ped.air = true
		if h > -2.0 and randf() < dt * 12.0: Game.fx.bubbles(x, y, 0.4)
		return
	if swim: _swim(dt, keys, others); return
	if climbs > 0.0: _climb_on(dt); return
	breath = minf(1.0, breath + dt * BREATH.back)
	if not is_nan(keys.face):
		var e := angle_difference(yaw, keys.face)
		yaw += e if keys.snap else signf(e) * minf(absf(e), 10.0 * dt)
	else: yaw += (float(keys.left) - float(keys.right)) * TURN * dt
	var moving := keys.move != Vector2.ZERO
	var target := (RUN * _edge("foot", "speed") if keys.run else WALK) * (2.2 if _cheats("sprint") else 1.0) if moving or keys.up else (-BACK if keys.down else 0.0)
	v = move_toward(v, target, (3.0 if air else 12.0) * dt)
	if moving: _walk_dir = keys.move.angle()
	elif keys.up or keys.down or absf(v) < 0.05: _walk_dir = NAN
	var dir := yaw if is_nan(_walk_dir) else _walk_dir
	var dx := cos(dir) * v * dt
	var dy := sin(dir) * v * dt
	# Slide along walls: the full step, then each axis.
	if _can_stand(x + dx, y + dy): x += dx; y += dy
	elif _can_stand(x + dx, y): x += dx
	elif _can_stand(x, y + dy): y += dy
	else: v = 0.0
	# Vehicles push the walker out of the way, or carry them.
	var floor_ := -INF
	for o in others:
		if absf(o.x - x) > 12.0 or absf(o.y - y) > 12.0 or o.h > h + 2.0 or o.h + o.H < h - 2.0: continue
		if h > o.h + o.H - 0.05 or h > o.h + 0.4:
			var top := deck(o, x, y)
			if not is_nan(top) and h > top - (0.35 if air else 0.6):
				floor_ = maxf(floor_, top)
				# Along with it, if it is not too fast to keep one's feet.
				if not air and absf(o.v) < 9.0:
					var to := Vector2(x, y) + Vector2.from_angle(o.yaw) * o.v * dt
					if not map.blocked(to.x, to.y, h, 1.9 * Game.size, 0.8, 0.2): x = to.x; y = to.y
				continue
			if h > o.h + o.H - 0.05: continue       # jumping over it
		var p := CarBody.push_apart(x, y, yaw, RADIUS * 2 * Game.size, RADIUS * 2 * Game.size, o)
		if p.is_empty(): continue
		if o.v > 3.0: impacts.append({ "ref": null if o.solid_only else o, "speed": o.v, "foot": true, "pole": false })
		if not map.blocked(x + p[0], y + p[1], h): x += p[0]; y += p[1]
	# Ground under the feet; stepping off more than 0.7 m starts a fall.
	var open := wades and h > Below.EDGE and map.wet(x, y) == 1 and not map.covered(x, y, h)
	if not air and open:
		if h > map.water_level() + 0.7: air = true; vz = 0.0; fall_top = h
		elif _cheats("water"): h = map.water_level()
		else: _plunge(1.0); return
	elif not air:
		var g := maxf(floor_, surface(x, y, h, CLIMB))
		if g < h - 0.7: air = true; vz = 0.0; fall_top = h
		else: h = g
	if air:
		var h0 := h
		var pull := GRAVITY * (0.35 if _cheats("moon") else 1.0)
		vz -= pull * dt
		h += vz * dt
		fall_top = maxf(fall_top, h)
		# Look down from where this step started: a fast fall crosses a roof within one step.
		var g := map.height(x, y, maxf(h0, h), 0.6)
		if open: g = map.water_level()
		if floor_ > -INF and (is_nan(g) or floor_ > g): g = floor_
		# No ground at all: by the border they stay where they were, elsewhere it is a long way down.
		if is_nan(g): g = h0 if maxf(absf(x), absf(y)) > Game.world.half - BORDER - 4.0 else fall_top - 60.0
		if vz <= 0.0 and h <= g: 
			h = g; air = false; vz = 0.0
			if open and not _cheats("water"): _plunge(1.0 + clampf((fall_top - g) * 0.12, 0.0, 1.5)); return
			landed = maxf(0.0, fall_top - g)
			# Down on the foot in front, and on from there.
			if ped.vault != 0.0: ped.gait = PI / 2 if ped.vault > 0.0 else PI * 1.5
			# From higher up they roll it off and run on.
			if landed > 2.2 and absf(v) > 2.6 and cos(ped.course) > 0.5: ped.gait = PI / 2; Deed.play(ped, Deed.ROLL)
		_vault(dt, pull, h - g)
	else: ped.vault = 0.0
	if not air: ped.vault = 0.0; _aloft = 0.0
	ped.place(x, y, h, yaw)
	ped.pace = clampf((absf(v) - 2.0) / 2.5, 0.0, 1.0)
	ped.state = 1 if air or absf(v) <= 0.05 else 0
	ped.air = air
	# Which way the legs go, seen from where the eyes look.
	ped.course = lerp_angle(ped.course, wrapf(dir - yaw, -PI, PI), minf(1.0, dt * 14.0)) if absf(v) > 0.05 else 0.0
	if not air: ped.gait += absf(v) * dt * PedBody.stride(ped.pace, ped.motion) / Game.size

## Who jumps or steps off something at a run leaps: off one foot, down on the other. `up`: m above the ground.
var _aloft := 0.0                  # s
func _vault(dt: float, pull: float, up: float) -> void:
	_aloft += dt
	var left := (vz + sqrt(maxf(0.0, vz * vz + 2.0 * pull * maxf(0.0, up)))) / pull
	if absf(v) < 2.6 or cos(ped.course) < 0.5 or _aloft + left > 1.7: ped.vault = 0.0; return
	# The leg that was coming forward leads.
	var lead := signf(ped.vault) if ped.vault != 0.0 else (-1.0 if fposmod(ped.gait - PI / 2, TAU) < PI else 1.0)
	ped.vault = lead * clampf(_aloft / maxf(0.01, _aloft + left), 0.01, 1.0)

## At the surface. It takes breath, the fast stroke most; ashore it comes back. Whoever has none
## left goes under as before.
static var SWIM: float = Balance.num("player/moves/swim")  # m/s
static var CRAWL: float = Balance.num("player/moves/crawl")
func _swim(dt: float, keys: Intent, others: Array[CarBody]) -> void:
	if not is_nan(keys.face) and keys.move == Vector2.ZERO: yaw += clampf(angle_difference(yaw, keys.face), -4.0 * dt, 4.0 * dt)
	elif is_nan(keys.face): yaw += (float(keys.left) - float(keys.right)) * TURN * 0.7 * dt
	var moving := keys.move != Vector2.ZERO
	if moving: yaw += clampf(angle_difference(yaw, keys.move.angle()), -5.0 * dt, 5.0 * dt)      # the body lies along the way
	v = move_toward(v, (CRAWL if keys.run else SWIM) * (1.8 if _cheats("sprint") else 1.0) if moving or keys.up else 0.0, 3.0 * dt)
	if not _cheats("gills") and not (self == Game.player and Game.magic.on()): breath -= dt * _edge("foot", "breath") * (BREATH.floats if v < 0.2 else BREATH.swims if v < SWIM + 0.1 else BREATH.crawls)
	if breath <= 0.0: swim = false; soak = 1e-3; return
	h = map.water_level()
	var s := Vector2.from_angle(yaw) * v * dt
	for q: Vector2 in [s, Vector2(s.x, 0.0), Vector2(0.0, s.y)]:
		if q == Vector2.ZERO: continue
		var nx := x + q.x
		var ny := y + q.y
		if map.wet(nx, ny) == 1:
			if map.blocked(nx, ny, h, 1.0, 0.9, 0.25, true): continue
			x = nx; y = ny; swum += q.length()
			break
		# The shore, or the edge of a quay: up and out, a little way in from the edge.
		var on := Vector2(nx, ny) + q.normalized() * 0.35
		var g := map.height(on.x, on.y, h, 2.4)
		if is_nan(g) or g > h + 2.2 or map.wet(on.x, on.y) == 1 or map.blocked(on.x, on.y, g): continue
		swim = false; x = on.x; y = on.y; h = g; v = 0.0
		Game.fx.spray(x, y, h, Vector3(0, 0, 1.6), 14)
		break
	for o in others:
		if o.solid_only or absf(o.x - x) > 12.0 or absf(o.y - y) > 12.0 or absf(o.h - h) > 2.0: continue
		var a := CarBody.push_apart(x, y, yaw, 0.7, 0.7, o)
		if a and map.wet(x + a[0], y + a[1]) == 1: x += a[0]; y += a[1]
	var go := clampf(v / SWIM, 0.0, 1.0)
	ped.pace = go; ped.state = 1; ped.air = false; ped.course = 0.0
	ped.gait += dt * (2.2 + v * 2.2)
	ped.place(x, y, h, yaw)
	ped.ride = 6 if swim else 0
	if swim and v > 0.8 and randf() < dt * 5.0: Game.fx.bubbles(x - cos(yaw) * 0.8, y - sin(yaw) * 0.8, 0.3)

## What practice makes of it (Skills); of the player only.
func _edge(skill: String, what: String) -> float: return Game.classic.skills.edge(skill, what) if self == Game.player and Game.classic else 1.0
func _hit(px: float, py: float, a: float, force: float) -> bool:
	if SPECS.get(car.type, SPECS.car).has("boat"): return not map.afloat(px, py, a, car.L, car.W, maxf(car.H, 1.7 * Game.size))
	return map.car_blocked(px, py, a, car.L, car.W, h, car.H, force, wades and h < 1.0)

## Curves cost grip: the faster, the wider, however far the wheel is turned. Braking in one takes the
## load off the rear, which then comes round; steering against it or letting go of the brake catches it.
## rate: rad/s the wheels ask for. Returns what the car makes of it.
func _corner(rate: float, fwd: float, s: Dictionary, keys: Intent, dt: float) -> float:
	var road := (1.0 - 0.3 * wet) * (1.0 - 0.35 * Game.world.weather.cover) * (0.35 if _cheats("ice") else 3.0 if _cheats("rails") else 1.0) * (0.6 if car.flat else 1.0)
	var most: float = s.grip * HOLD * road * Tuning.grip(car) * _edge("drive", "grip")
	var asked := rate * fwd / most                  # 1: as much as the tyres have
	rate /= sqrt(1.0 + asked * asked)
	var foot := keys.gas_down if keys.down and not keys.up and fwd > 0.5 else 0.0
	var pull := maxf(foot, 1.0 if keys.brake else 0.0) * smoothstep(6.0, 17.0, fwd) * clampf(asked * 1.3, -1.0, 1.0)
	if _cheats("rails"): pull = 0.0
	if s.has("lean"): pull *= 0.35                   # a rider would be on the ground
	# It goes slowly and comes back by itself; against it, at once.
	swing = move_toward(swing, pull, (6.0 if swing * asked < 0.0 else 3.2 if absf(pull) > absf(swing) else 1.5) * dt)
	if fwd < 3.0: swing = move_toward(swing, 0.0, 4.0 * dt)
	# Once it stands across the road it turns no further.
	var across := absf(-vx * sin(yaw) + vy * cos(yaw)) / maxf(fwd, 1.0)
	return rate * (1.35 if keys.brake else 1.0) + swing * SWING * (1.0 - smoothstep(0.5, 1.1, across))
func _drive(dt: float, keys: Intent, others: Array[CarBody]) -> void:
	var c := car
	var s: Dictionary = SPECS.get(c.type, SPECS.car)
	var boat: bool = s.has("boat")
	var row: bool = s.has("row")
	var own: bool = self == Game.player and not boat and s.skid == 0.0
	if soak > 0.0 or boat and c.wreck: _sink(dt); return
	if spin != 0.0:
		if not _hit(x, y, yaw + spin * dt, 1e6): yaw += spin * dt
		else: spin *= -0.3
		spin = move_toward(spin * exp(-2.0 * dt), 0.0, 1.5 * dt)
	var hx := cos(yaw)
	var hy := sin(yaw)
	var fwd := vx * hx + vy * hy
	var lat := -vx * hy + vy * hx
	var fwd0 := fwd
	var brake: float = s.brake
	# Throttle, brake and reverse.
	var nitro := _cheats("nitro")
	var power: float = s.acc * (2.2 if nitro else 1.0) * Tuning.pull(c)
	var vmax: float = s.vmax * (1.5 if nitro else 1.0) * Tuning.pace(c)
	var grip: float = s.grip * (0.12 if _cheats("ice") else 3.0 if _cheats("rails") else 1.0) * Tuning.grip(c)
	if c.flat: grip *= 0.5; vmax *= 0.45; power *= 0.7
	var acc := 0.0
	if row:
		if keys.up or keys.down or keys.left or keys.right or not is_nan(keys.steer) and absf(keys.steer) > 0.1:
			var was := sin(c.gait)
			c.gait += dt * 3.3 * (-1.0 if keys.down and not keys.up else 1.0)
			if was <= 0.0 and sin(c.gait) > 0.0: Game.sound.play("oar", x, y, h, -8.0, randf_range(0.9, 1.1))
		power *= maxf(0.0, sin(c.gait)) * 2.2
	if hang: pass
	elif keys.up: acc = (brake * (1.0 - 0.3 * wet) if fwd < -0.5 else power * (1.0 - maxf(0.0, fwd) / vmax)) * keys.gas
	elif keys.down: acc = (-brake * (1.0 - 0.3 * wet) if fwd > 0.5 else -s.acc * 0.6 * (1.0 + fwd / s.rev)) * keys.gas_down
	fwd += acc * dt
	if not hang: fwd -= fwd * (0.02 + (0.0 if keys.up or keys.down else 0.35)) * dt      # drag and engine braking
	if keys.brake and not hang: fwd = move_toward(fwd, 0.0, brake * 0.55 * dt)
	if not keys.up and not keys.down and absf(fwd) < 0.15: fwd = 0.0
	# Steering eases off with speed; the handbrake loosens the rear (drift).
	var steer_in := float(keys.left) - float(keys.right) if is_nan(keys.steer) else keys.steer
	if c.flat: steer_in += 0.14 * minf(1.0, absf(fwd) / 6.0) * (1.0 if c.id & 1 else -1.0)
	steer = move_toward(steer, steer_in * s.steer / (1.0 + absf(fwd) / 14.0), 3.2 * dt)
	var yaw0 := yaw
	var yaw_rate: float
	if s.skid > 0.0: yaw_rate = steer_in * s.skid * (-1.0 if fwd < -0.5 or (keys.down and not keys.up and fwd < 0.5) else 1.0)
	else:
		# A smaller car turns in less room, but is not more nervous at speed.
		var base: float = s.wheelbase * lerpf(Game.size, 1.0, minf(1.0, absf(fwd) / 15.0))
		yaw_rate = fwd * tan(steer) / base
		if own: yaw_rate = _corner(yaw_rate, fwd, s, keys, dt)
		elif keys.brake: yaw_rate *= 1.5
	if boat:
		# A propeller steers when it pushes or the hull moves; oars do so on the spot.
		steer = move_toward(steer, steer_in, 3.5 * dt)
		var way := 1.0 if row else clampf(absf(fwd) / 5.0 + (0.3 if keys.up or keys.down else 0.0), 0.0, 1.0) * (-1.0 if fwd < -0.5 else 1.0)
		yaw_rate = steer * float(s.boat) * way
	if hang: yaw_rate = steer_in * 0.25      # a touch, for the show
	yaw += yaw_rate * dt
	if not hang: lat *= exp(-(1.2 if keys.brake else grip * (1.0 - 0.45 * wet) * (1.0 - 0.82 * absf(swing))) * dt)
	lat += -yaw_rate * fwd * dt * (1.0 if hang else 0.0) if hang else -yaw_rate * fwd * dt * (0.6 if boat else maxf(0.35 if keys.brake else 0.05 + 0.07 * wet, 0.62 * absf(swing)))   # a little slide out of the curve
	if own: fwd = move_toward(fwd, 0.0, absf(lat) * 0.55 * dt)      # tyres that slide brake
	hx = cos(yaw); hy = sin(yaw)
	vx = fwd * hx - lat * hy
	vy = fwd * hy + lat * hx
	# The speed is that of the rear axle: it rolls where it points, and the nose swings round it.
	var arm := 0.0 if hang else pivot()
	var swung := Vector2(hx - cos(yaw0), hy - sin(yaw0)) * arm
	# Buildings, water and stairs along the outline; posts, trunks and barriers against the body.
	# What gives way at this speed does not count: light things always, posts from 3 m/s on.
	var force: float = 1e6 if s.heavy else sqrt(vx * vx + vy * vy) * float(s.get("push", 1.0))
	var stuck := _hit(x, y, yaw0, force)            # already wedged: let it drive out
	if not stuck and arm > 0.0 and _hit(x + swung.x, y + swung.y, yaw, force): swung = Vector2.ZERO      # no room for the nose: on the spot, if that goes
	x += swung.x; y += swung.y
	var nx := x + vx * dt
	var ny := y + vy * dt
	if not stuck and yaw != yaw0 and swung == Vector2.ZERO and _hit(x, y, yaw, force):
		# Turning into something: keep the old heading.
		yaw = yaw0
		hx = cos(yaw0); hy = sin(yaw0)
		fwd = vx * hx + vy * hy; lat = -vx * hy + vy * hx
		vx = fwd * hx - lat * hy; vy = fwd * hy + lat * hx
		nx = x + vx * dt; ny = y + vy * dt
	if not stuck and _hit(nx, ny, yaw, force):
		# Glance off at a shallow angle: the same move shifted a little sideways, turning
		# slightly away; head-on, slide along an axis or stop.
		var m := sqrt((nx - x) * (nx - x) + (ny - y) * (ny - y))
		var sx := -sin(yaw)
		var sy := cos(yaw)
		var glance := NAN
		for k: float in [0.18, -0.18, 0.35, -0.35, 0.7, -0.7]:
			var d := signf(k) * maxf(0.03, absf(k) * m)
			if not _hit(nx + sx * d, ny + sy * d, yaw, force): glance = d; break
		if not is_nan(glance):
			var ang := atan2(absf(glance), maxf(m, 1e-3))
			var into := sqrt(vx * vx + vy * vy) * sin(ang)
			if into > 3.0: impacts.append({ "ref": null, "speed": into, "foot": false, "pole": false })
			# The corner on the side it turns away from.
			Game.damage.hit(c, Vector2(x, y) + Vector2(c.L * 0.4 * signf(fwd), -signf(glance) * c.W / 2.0).rotated(yaw), into)
			nx += sx * glance; ny += sy * glance
			var k := 1.0 - 0.7 * sin(ang)
			vx *= k; vy *= k
			var turn := signf(glance) * minf(ang * 0.25, 0.04)
			if not _hit(nx, ny, yaw + turn, force):
				yaw += turn
				var cs := cos(turn)
				var sn := sin(turn)
				var ox := vx
				vx = ox * cs - vy * sn; vy = ox * sn + vy * cs
		else:
			if absf(fwd) > 3.0: impacts.append({ "ref": null, "speed": absf(fwd), "foot": false, "pole": false })
			Game.damage.hit(c, Vector2(x, y) + Crash.edge(c, Vector2(vx, vy)), sqrt(vx * vx + vy * vy))
			if not _hit(nx, y, yaw, force): ny = y; vy *= -0.2
			elif not _hit(x, ny, yaw, force): nx = x; vx *= -0.2
			else: nx = x; ny = y; vx *= -0.25; vy *= -0.25
		bump = 0.0
	# Vehicles: separate and bounce.
	for o in others:
		if o == c or absf(o.x - nx) > 20.0 or absf(o.y - ny) > 20.0 or absf(o.h - h) > 2.5 or hang and h > o.h + o.H * 0.8 or o.solid_only and h > o.h + 0.25: continue
		var p := CarBody.push_apart(nx, ny, yaw, c.L, c.W, o)
		if p.is_empty(): continue
		var ov := o.v
		var rel := (vx - ov * cos(o.yaw)) * p[2] + (vy - ov * sin(o.yaw)) * p[3]
		if rel < -3.0: impacts.append({ "ref": null if o.solid_only else o, "speed": -rel, "foot": false, "pole": false })
		if crash:
			var got := crash.strike(c, Vector3(vx, vy, spin), o, p)
			vx += got.x; vy += got.y; spin = clampf(spin + got.z, -4.0, 4.0)
			var free := 1.0 - got.w
			if not _hit(nx + p[0] * free, ny + p[1] * free, yaw, force): nx += p[0] * free; ny += p[1] * free
			if got.x != 0.0 or got.y != 0.0: bump = 0.0
			# Rammed: the player's vehicle takes its share.
			if crash.drivers.get(o) == Game.player and rel < -3.0: Game.classic.bump(o, -rel, 0.8, "self")
			continue
		# A heavy vehicle shoves loose ones (parked, wrecks) out of its way.
		if s.heavy and o.loose and not map.blocked(o.x - p[0], o.y - p[1], h):
			o.place(o.x - p[0], o.y - p[1], o.h, o.yaw, o.pitch)
			vx *= 0.97; vy *= 0.97; bump = 0.0
			continue
		if not _hit(nx + p[0], ny + p[1], yaw, force): nx += p[0]; ny += p[1]
		var vn := vx * p[2] + vy * p[3]
		if vn < 0.0:
			vx = (vx - 1.3 * vn * p[2]) * 0.7
			vy = (vy - 1.3 * vn * p[3]) * 0.7
		bump = 0.0
	# Poles the body now touches go down: a lamp post costs about a fifth of the speed. Props come
	# loose and take theirs while they are pushed (Loose).
	_hit(nx, ny, yaw, force)
	for shape in map.smashed():
		var sp := sqrt(vx * vx + vy * vy)
		var k := map.drag(shape)
		if not map.knock_down(shape, vx, vy, sp) or k == 1.0: continue
		if not s.heavy: impacts.append({ "ref": null, "speed": sp * (0.6 if k < 0.8 else 0.35), "foot": false, "pole": true }); Game.damage.hit(c, Vector2(x, y) + Crash.edge(c, Vector2(vx, vy)), sp * (0.6 if k < 0.8 else 0.35))
		else: k = 0.98
		vx *= k; vy *= k
		bump = 0.0
	x = nx; y = ny
	# Height and pitch from the axles.
	var ax: float = cos(yaw) * s.wheelbase / 2.0 * Game.size
	var ay: float = sin(yaw) * s.wheelbase / 2.0 * Game.size
	var ref := h
	var hf := surface(x + ax, y + ay, ref, 1.5)
	var hr := surface(x - ax, y - ay, ref, 1.5)
	if h < (0.3 if hang else 1.0) and _sea(x, y) and not boat: _plunge(minf(4.0, c.L * 0.7) * (0.6 + minf(1.0, speed() / 14.0))); return
	if h < 1.0 and not hang and _sea(x + ax, y + ay) and not boat: hf -= 0.5
	if boat:
		var plane := smoothstep(4.0, 13.0, absf(vx * cos(yaw) + vy * sin(yaw)))
		var w := BoatModel.bob(c, plane)
		h = map.water_level() + w.x + 0.1 * plane
		var push := (vx * cos(yaw) + vy * sin(yaw) - fwd0) / maxf(dt, 1e-3)
		_dive = lerpf(_dive, clampf(push * 0.016, -0.08, 0.13) + 0.045 * plane, minf(1.0, dt * 2.5))
		c.roll = lerpf(c.roll, clampf(-yaw_rate * absf(fwd) * 0.02, -0.38, 0.38) + w.y, minf(1.0, dt * 4.0))
		c.place(x, y, h, yaw, _dive + w.z)
		c.v = speed(); c.brake = 0; c.out = 0.0
		return
	var ground := (hf + hr) / 2.0
	if wades and not s.heavy and _airborne(dt, ground, atan2(hf - hr, s.wheelbase * Game.size)):
		c.place(x, y, h, yaw, _tip)
		c.roll = lerpf(c.roll, 0.0, minf(1.0, dt)); c.v = speed(); c.brake = 0; c.out = 0.0
		return
	h = ground
	c.place(x, y, h, yaw, atan2(hf - hr, s.wheelbase * Game.size))
	if crash:
		# The body leans out of the curve and dips when braking.
		var soft := 1.5 if c.type in ["van", "bus", "truck"] else (0.3 if s.heavy else 1.0)
		var f1 := vx * cos(yaw) + vy * sin(yaw)
		_dive = lerpf(_dive, clampf((f1 - fwd0) / maxf(dt, 1e-3) * 0.0045 * soft, -0.045, 0.035), minf(1.0, dt * 7.0))
		c.roll = lerpf(c.roll, clampf(yaw_rate * f1 * 0.0075 * soft, -0.08, 0.08), minf(1.0, dt * 6.0))
		c.pitch += _dive
	if s.has("lean"):
		var f1 := vx * cos(yaw) + vy * sin(yaw)
		c.roll = lerpf(c.roll, clampf(-atan(yaw_rate * f1 / 9.81) * s.lean, -0.8, 0.8), minf(1.0, dt * 7.0))
		c.gait += f1 * dt * (3.0 if keys.up or absf(f1) < 0.5 else 0.0)      # pedals rest while it rolls
	c.v = speed()
	c.brake = 1 if keys.brake or (keys.down and fwd > 0.5) or (not keys.up and absf(fwd) < 0.2) else 0
	c.out = 0.0

var _tip := 0.0                    # pitch in the air
## Where the ground falls away faster than the vehicle does, it flies. True: it is in the air.
func _airborne(dt: float, ground: float, slope: float) -> bool:
	var g := GRAVITY * 0.8 * (0.4 if _cheats("moon") else 1.0)
	if not hang:
		_climb_v = lerpf(_climb_v, clampf((ground - h) / maxf(dt, 1e-3), -12.0, 12.0) if ground > h - 0.2 else _climb_v, minf(1.0, dt * 9.0))
		if speed() < 4.0 or h + _climb_v * dt - g * dt * dt / 2.0 < ground + 0.12: return false
		hang = true; vz = clampf(_climb_v, -2.0, 11.0); _tip = clampf(car.pitch, -0.4, 0.5)
	vz -= g * dt
	h += vz * dt
	_tip = clampf(_tip - dt * 0.22, -0.35, 0.6)
	if h > ground or vz > 0.0 and h > ground - 0.6: return true
	# Down again: hard landings cost bodywork.
	hang = false
	_climb_v = 0.0
	Game.sound.play("land", x, y, ground, clampf(-14.0 - vz, -12.0, 2.0))
	if vz < -5.0: Game.fx.sparks(x, y, ground + 0.1, 10, 4.0, Vector2(vx, vy).normalized())
	if vz < -11.5 and not _cheats("moon"): impacts.append({ "ref": null, "speed": minf(12.0, (-vz - 11.5) * 1.3 + 4.0), "foot": false, "pole": false })
	if absf(slope) < 0.2: vx *= 0.96; vy *= 0.96
	vz = 0.0
	return false

const CEILING := 75.0              # m above what is underneath
## A helicopter. keys.move flies in a direction whatever the heading (screen directions), keys.face
## turns the nose; without them up and down fly along the nose, left and right turn. keys.lift: -1 .. 1.
func _fly(dt: float, keys: Intent, others: Array[CarBody]) -> void:
	var c := car
	var s: Dictionary = SPECS.heli
	var runs := c.burn <= 0.0 and not c.wreck
	spool = move_toward(spool, 1.0 if runs else 0.45, dt / (2.2 if runs else 3.0))
	# The ground: the highest thing under the skids, a car's roof included.
	var ground := Helis.top_below(x, y, h)
	for q: Vector2 in [Vector2(1.6, 1.1), Vector2(1.6, -1.1), Vector2(-1.4, 1.1), Vector2(-1.4, -1.1)]:
		var e := q.rotated(yaw) * Game.size
		ground = maxf(ground, Helis.top_below(x + e.x, y + e.y, h))
	for o in others: if o != c and not o.solid_only and h > o.h + o.H - 0.7 and h < o.h + o.H + 12.0 and not CarBody.push_apart(x, y, yaw, 4.0 * Game.size, c.W, o).is_empty(): ground = maxf(ground, o.h + o.H)
	# Up and down. The last metres are taken gently; without an engine it sinks.
	var climb: float = keys.lift * s.climb
	if spool < 0.9 and not aloft: climb = minf(climb, 0.0)
	if h > ground + CEILING: climb = minf(climb, 0.0)
	if climb < 0.0: climb = maxf(climb, -1.2 - (h - ground) * 0.9)
	if not runs: climb = -9.0
	elif aloft and h < 2.4 and map.wet(x, y) == 1: climb = maxf(climb, 3.0)      # it does not land on water
	vz = move_toward(vz, climb, (14.0 if runs else 7.0) * dt)
	h += vz * dt
	if h <= ground:
		if aloft and vz < -4.0: impacts.append({ "ref": null, "speed": -vz * 1.2, "foot": false, "pole": false })
		h = ground; vz = maxf(vz, 0.0); aloft = false
	elif h > ground + 0.15: aloft = true
	# Along the ground.
	var want := Vector2.ZERO
	var turn := 0.0
	if aloft and runs:
		if keys.move != Vector2.ZERO: want = keys.move.limit_length(1.0)
		else: want = Vector2.from_angle(yaw) * (keys.gas * float(keys.up) - 0.5 * keys.gas_down * float(keys.down))
		var to := keys.face
		if is_nan(to) and keys.move != Vector2.ZERO: to = keys.move.angle()
		if not is_nan(to): turn = clampf(angle_difference(yaw, to) * 3.5, -2.4, 2.4)
		else: turn = 1.7 * (float(keys.left) - float(keys.right) if is_nan(keys.steer) else keys.steer)
	var v2 := Vector2(vx, vy).move_toward(want * float(s.vmax) * (1.5 if _cheats("nitro") else 1.0), (float(s.acc) if runs else 3.0) * dt * (1.0 if aloft else 2.0))
	steer = move_toward(steer, turn, 6.0 * dt)
	var yaw1 := yaw + steer * dt
	var nx := x + v2.x * dt
	var ny := y + v2.y * dt
	# Walls: the hull and most of the rotor stay outside.
	var wide := c.W + 2.2 * Game.size if aloft else c.W
	var at := func(px: float, py: float, a: float) -> bool: return map.car_blocked(px, py, a, c.L, wide, h + 0.3, c.H, -1.0, true)
	var stuck: bool = at.call(x, y, yaw)
	if not stuck and at.call(x, y, yaw1): yaw1 = yaw; steer = 0.0
	if not stuck and at.call(nx, ny, yaw1):
		if v2.length() > 3.0: impacts.append({ "ref": null, "speed": v2.length(), "foot": false, "pole": false })
		if not at.call(nx, y, yaw1): ny = y; v2.y *= -0.3
		elif not at.call(x, ny, yaw1): nx = x; v2.x *= -0.3
		else: nx = x; ny = y; v2 *= -0.3
		bump = 0.0
	for o in others:
		if o == c or o.h > h + c.H or h > o.h + o.H - 0.6: continue
		var p := CarBody.push_apart(nx, ny, yaw1, c.L, c.W, o)
		if p.is_empty(): continue
		if v2.length() > 3.0: impacts.append({ "ref": null if o.solid_only else o, "speed": v2.length(), "foot": false, "pole": false })
		nx += p[0]; ny += p[1]; v2 *= -0.2; bump = 0.0
	var edge := Game.world.half - 6.0
	x = clampf(nx, -edge, edge); y = clampf(ny, -edge, edge); yaw = yaw1
	vx = v2.x; vy = v2.y
	c.place(x, y, h, yaw, c.pitch if aloft else lerpf(c.pitch, 0.0, minf(1.0, dt * 6.0)))
	if aloft: Helis.lean(c, v2, dt)
	else: c.roll = lerpf(c.roll, 0.0, minf(1.0, dt * 6.0))
	c.v = speed(); c.brake = 0; c.out = 0.0

func enter(c: CarBody) -> void:
	mode = CAR; car = c; rides = 0
	swim = false; hang = false; ped.ride = 0; _climb_v = 0.0
	x = c.x; y = c.y; h = c.h; yaw = c.yaw
	vx = cos(yaw) * c.v; vy = sin(yaw) * c.v
	steer = 0.0; spin = 0.0; swing = 0.0; _dive = 0.0; vz = 0.0; soak = 0.0
	aloft = c.type == "heli" and h > Helis.top_below(x, y, h) + 0.5
	spool = 1.0 if aloft else 0.0

## Steps out on the driver's side or the other one; null when there is no room.
func exit(left_hand: bool, jumps := false) -> CarBody:
	var c := car
	if Boats.is_boat(c.type):
		var at := Boats.ashore(c)
		if at == Vector3.INF:
			# No shore: over the side.
			if not wades or _cheats("water"): return null
			for s: float in [1.0, -1.0]:
				var q := Vector2(x, y) + Vector2.from_angle(yaw + PI / 2 * s) * (c.W / 2 + 0.7)
				if map.wet(q.x, q.y) != 1 or map.blocked(q.x, q.y, 0.0, 1.0, 0.9, 0.25, true): continue
				c.v = 0.0; c.brake = 0; c.roll = 0.0
				stand(q.x, q.y, map.water_level(), yaw); _plunge(0.8)
				return c
			return null
		c.v = 0.0; c.brake = 0; c.roll = 0.0
		stand(at.x, at.y, at.z, yaw)
		return c
	var side := -1.0 if left_hand else 1.0
	for s: float in [side, -side]:
		var d := (c.W / 2.0 + 0.7) * s
		var ox := x - sin(yaw) * d
		var oy := y + cos(yaw) * d
		if map.blocked(ox, oy, maxf(h, 0.0) if soak > 0.0 else h, 1.9, 0.8, 0.25, soak > 0.0): continue
		c.v = 0.0; c.brake = 0; c.roll = 0.0
		if soak > 0.0 and map.wet(ox, oy) == 1: stand(ox, oy, map.water_level(), yaw); _plunge(0.4); return c
		stand(ox, oy, h if jumps else surface(ox, oy, h, 1.0), yaw)
		return c
	return null
## On foot at a place.
func stand(px: float, py: float, ph: float, heading: float) -> void:
	if car: car.rider = 0
	mode = FOOT; car = null; rides = 0
	x = px; y = py; h = ph; yaw = heading
	swim = false; hang = false; ped.ride = 0
	if climbs > 0.0: climbs = 0.0; _over = -1.0; ped.aim = 0
	v = 0.0; vx = 0.0; vy = 0.0; vz = 0.0; air = false; aloft = false; soak = 0.0; ped.air = false
	ped.place(x, y, h, yaw)
	ped.state = 1
