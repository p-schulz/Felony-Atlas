class_name Classic
## Classic mode (port of web/src/play/classic.js): heat 0-5, police cars that chase on the
## streets and officers who arrest on foot, a pistol, vehicle damage with burning wrecks,
## people who are knocked down and fade, health, and a tank parked somewhere on the map.

static var HP: Dictionary = Balance.of("vehicles/health")
static var POLICE_HP: float = Balance.num("vehicles/damage/police")
## Collisions: slower than this (m/s) they are free, above it each m/s costs this much of the HP above.
static var SOFT: float = Balance.num("vehicles/damage/soft")
static var DENT: float = Balance.num("vehicles/damage/dent")
static var WITNESS: float = Balance.num("police/sight/witness")  # police within this distance see a crime
const TANK_HINT := 45.0            # seconds the arrow points to the tank
const SCANNER: Array[String] = ["", "All units: suspect wanted for questioning in the area.", "All units: suspect is armed. Approach with care.",
	"All units: pursuit in progress. Requesting backup.", "All units: shots fired. Roadblocks authorised.", "All units: use every means available."]
static var CRIMES: Dictionary = Balance.of("police/crimes")
static var HEAT: Dictionary = Balance.of("police/heat")
static var SHOOTS: Dictionary = Balance.of("police/shooting")
static var UNITS: Dictionary = Balance.of("police/cars")
static var BODY: Dictionary = Balance.of("player/health")
const LOUD: Array[String] = ["cannon", "explosive", "arson", "wreck", "police", "robbery"]     # heard by the whole city
const CIVIL: Array[String] = ["medic", "civil", "turf", "crew", "suspect"]      # nobody's soldiers
static var FAR: float = Balance.num("police/sight/known")  # m from which police recognise what they know,
static var CLOSE: float = Balance.num("police/sight/unknown")  # and a face
const BODY_LIFE := 24.0            # seconds someone lies there
const BODY_MAX := 28
const REELING := 16                # at a time
## By hand: how much it wears someone out (they take about five, see stamina), m/s, and at which height.
static var BLOWS: Dictionary = Balance.of("weapons/blows")
static var RECOVERS: float = Balance.num("weapons/fists/recovers")  # s without a blow, and they are as good as new
static var FISTS: Dictionary = Balance.of("weapons/fists")
static var WRECK_BURNS: float = Balance.num("vehicles/damage/burns")  # seconds; the last 8 it only smokes

class Unit:
	var car: CarBody
	var driver: PlayerBody
	var officer: PedBody
	var path := PackedVector2Array()
	var path_at := -9.0
	var goal := Vector2.ZERO
	var foot_path := PackedVector2Array()
	var foot_path_at := -9.0
	var stuck := 0.0
	var stuck_at := -99.0          # when it last had to back up
	var rev := 0.0
	var side := 0.0
	var side_aim := Vector2.ZERO
	var leaving := false
	var grab := 0.0
	var cool := 1.0                # until the next shot
	# Not the police (others): who they belong to, where they drive, whether they have noticed.
	var side_of := ""
	var to := Vector2.INF
	var awake := false
	var hp := 1
	var gun := ""
	var hunt := Vector2.INF        # where it looks for the player
	var hunt_at := -99.0
	var post := false              # stands at a roadblock
	var halt := false              # was pulled over
	var pace := 15.0               # m/s they go at most when driving somewhere

signal respawned

var on := false
var heat := 0.0
var seen := 99.0                   # seconds since the police last saw the player
var health := 100.0
var hurt := 99.0
var police: Array[Unit] = []
var others: Array[Unit] = []       # gang members (officer) and drivers of the story (car)
var armour := 0.0
var fired := 99.0                  # seconds since the last shot
var downed: Array[Dictionary] = [] # { ped, t }
var reeling: Array[Dictionary] = [] # { ped, unit, from }: off balance, still on their feet
var worn := {}                     # id -> [how much they have taken, when last]
var shells: Array[Dictionary] = []
var burning: Array[CarBody] = []
var torches: Array[Dictionary] = []  # people on fire who still run: { ped, t, yaw, turn, cry }
const TORCH := 5.0                   # seconds until they fall
const TORCHES := 12
var smoking: Array[CarBody] = []
var ailing: Array[CarBody] = []    # damaged, with smoke from the engine
var cool := 0.0
var down := ""                     # "arrest" or "knockout" until the respawn
var tank: CarBody
var tank_hint := 0.0
var turret := 0.0                  # -1 .. 1
var aim := Vector2.INF             # the crosshair on the ground, with mouse aim
var record := Record.new()
var skills := Skills.new()
var stats := { "shots": 0, "shells": 0, "knockdowns": 0, "wrecks": 0, "arrests": 0, "knockouts": 0, "units": 0 }
# What the police know: where the player was last, which car, which jacket. INF, null, -1: nothing.
var known := Vector2.INF
var known_car: CarBody
var known_jacket := -1
var _changed := 0                  # what was changed during this chase: 1 the car, 2 the clothes
var _spawn_at := 0.0
var _down_t := 0.0
var _t := 0.0
var _next := 1

static func max_hp(c: CarBody) -> float: return POLICE_HP if c.police and c.type != "heli" else float(HP.get(c.type, 260.0))
static func hp_of(c: CarBody) -> float:
	if c.hp < 0.0 and not c.wreck and c.burn <= 0.0: c.hp = max_hp(c)
	return c.hp
func level() -> int: return clampi(floori(heat), 0, 5)
## Of the police that go with it, how many are ours to bring: a squad shares them.
func quota() -> int: return Game.session.squad.share(level()) if Game.session else level()
func frozen() -> bool: return down != ""
## The clock slows down at the moment of a wasted or busted.
func pace() -> float: return Game.sandbox.v.slow / 100.0 if Game.sandbox.on else 0.4 if Game.stunts.slow and not frozen() else minf(1.0, 0.3 + 0.7 * _down_t) if frozen() and Comic.enabled() else (0.45 if Game.feats.on("slow") else 1.0)

func set_enabled(value: bool) -> bool:
	var p := Game.player
	if not value and p.mode == PlayerBody.CAR and (p.car.police or p.car.type == "tank"): Bus.note.emit("Leave this vehicle first."); return false
	on = value
	if on:
		if not tank: _place_tank()
		if tank:
			tank_hint = TANK_HINT
			var d := Vector2(tank.x - p.x, tank.y - p.y)
			var area: String = { "military": ", on the army grounds", "industrial": ", on industrial land", "lot": ", in a car park", "open": ", in the open" }.get(tank.where, "")
			var names := Game.world.district_names(Game.world.district_at(tank.x, tank.y))
			var where := tr("%d m %s%s%s") % [roundi(d.length() / 10.0) * 10, Jobs.compass(d.x, d.y), tr(area) if area else "", tr(" in %s") % names[0] if names else ""]
			Bus.said.emit([{ "who": "tipster", "text": tr("Word is an army tank stands unguarded, %s.") % where },
				{ "who": "tipster", "text": "Nobody's watching it. Follow the green arrow. You didn't hear it from me." }], false)
	else:
		tank_hint = 0.0; heat = 0.0; health = 100.0; armour = 0.0
		police.clear(); Game.helis.call_off()
		if tank and p.car != tank: Game.parked.erase(tank); tank = null
	return true

# ---------- crimes and heat ----------
func _witnessed(x: float, y: float) -> bool:
	if Game.helis.hunter and Game.helis.hunter.saw and Vector2(x - Game.helis.hunter.car.x, y - Game.helis.hunter.car.y).length() < Helis.SEEN: return true
	for u in police:
		if u.leaving: continue
		if Vector2(u.car.x - x, u.car.y - y).length() < WITNESS or (u.officer and Vector2(u.officer.x - x, u.officer.y - y).length() < WITNESS): return true
	return false
func crime(kind: String, x: float, y: float) -> void:
	if not on or Game.feats.on("police") or Game.sandbox.on: return
	var base: float = CRIMES.get(kind, 0.3)
	if Game.finds.run: return
	record.crime(kind, x, y)
	if Game.beat.crime(kind, x, y): return
	if Game.duty.kind == "police" and kind in ["shot", "ram", "wreck"]: return       # in the line of duty
	var saw := _witnessed(x, y)
	var before := level()
	if saw or kind == "police": spotted()
	elif before == 0 and kind not in LOUD:
		# Nobody comes for what nobody reports.
		heat = maxf(heat, minf(HEAT.unseen, heat + base * Game.hard("police")))
		if not Game.cameras.recorded(kind, base, x, y): Game.witness.happened(kind, base, x, y)
		return
	elif known == Vector2.INF: known = Vector2(x, y)
	heat = minf(5.99, heat + (base if kind == "police" or not saw else maxf(base * HEAT.seen, HEAT.least_carjack if kind == "carjack" else HEAT.least)) * Game.hard("police"))
	if saw or kind == "police": seen = 0.0
	else: seen = minf(seen, 8.0)
	Game.radio.crime(kind, level() > before, saw or kind == "police")
	if level() > before: Bus.say("scanner", SCANNER[level()])

## They see the player: from now on they know the car and the clothes.
func spotted() -> void:
	var p := Game.player
	known = Vector2(p.x, p.y); seen = 0.0; _changed = 0
	describe(p.car, Game.places.jacket)
func describe(car: CarBody, jacket: int) -> void:
	if car: known_car = car
	known_jacket = jacket
## A call from a witness.
func reported(q: Dictionary) -> void:
	if not on or Game.feats.on("police"): return
	var before := level()
	describe(q.car, q.jacket)
	if known == Vector2.INF or seen > 5.0: known = q.at
	heat = minf(5.99, maxf(heat, HEAT.least) + maxf(HEAT.call, q.base) * Game.hard("police"))
	seen = minf(seen, 8.0)
	Game.radio.crime(q.kind, true, false)
	if level() > before: Bus.say("scanner", SCANNER[level()])
## From how far an officer knows who this is.
func reach() -> float:
	var p := Game.player
	if Game.town.hidden(): return 0.0
	if p.aloft or Game.boats.at_sea(): return FAR
	if Game.feats.on("mask") or Game.scanner.unseen(): return CLOSE
	if p.car: return FAR if p.car == known_car or p.car.police or p.car.type == "tank" else CLOSE
	return FAR if Game.places.jacket == known_jacket and not Game.events.hidden() else CLOSE
## The player changed the car (1) or the clothes (2) unseen: half the heat, after both none.
func changed(what: int) -> void:
	_changed |= what
	if what == 1: known_car = null
	else: known_jacket = -1
	heat = 0.0 if _changed == 3 else heat * 0.5
## Where the police go: to the player while they see them, then around the last place.
func _lead(u: Unit) -> Vector2:
	var p := Game.player
	if Game.indoors.mall: return Game.indoors.front()
	if known == Vector2.INF: known = Vector2(p.x, p.y)
	if seen < 1.5: u.hunt = Vector2.INF; return Vector2(p.x, p.y) + (Vector2(p.vx, p.vy) * 0.4 if p.car else Vector2.ZERO)
	var here := Vector2(u.officer.x, u.officer.y) if u.officer else Vector2(u.car.x, u.car.y)
	if u.hunt == Vector2.INF: u.hunt = known; u.hunt_at = _t
	elif here.distance_to(u.hunt) < 14.0 or _t - u.hunt_at > 14.0:
		var l := Game.jobs.lanes()
		for i in 60:
			var q := l[randi() % l.size()] if l else {}
			if q and Vector2(q.x, q.y).distance_to(known) < 30.0 + minf(140.0, seen * 4.0) and Game.map.nav_free(q.x, q.y): u.hunt = Vector2(q.x, q.y); break
		u.hunt_at = _t
	return u.hunt
# ---------- police ----------
func _spawn_unit() -> void:
	var p := Game.player
	var far: Array[Dictionary] = []
	var joins := Game.map.has_method("car_joined")          # not from a street that is cut off from here
	for q in Game.jobs.lanes():
		var d := Vector2(q.x - p.x, q.y - p.y).length()
		if d > 90.0 and d < 170.0 and Game.map.nav_free(q.x, q.y) and (not joins or Game.map.car_joined(q.x, q.y, p.x, p.y)): far.append(q)
	if far.is_empty(): return
	var q := far[Game.rng.randi() % far.size()]
	# The first ones come from the side of their station.
	var home := Game.places.nearest_to("station", Vector2(p.x, p.y))
	if home and police.size() < 2:
		far.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x - home.x, a.y - home.y).length_squared() < Vector2(b.x - home.x, b.y - home.y).length_squared())
		q = far[Game.rng.randi() % mini(5, far.size())]
	# On its way already, not with its back to the player.
	var way := _way(Vector2(q.x, q.y), Vector2(p.x, p.y))
	var turned := not way.is_empty() and absf(angle_difference(q.yaw, (way[0] - Vector2(q.x, q.y)).angle())) > PI / 2
	police_car(q.x, q.y, q.h, q.yaw + PI if turned else q.yaw)
func police_car(x: float, y: float, h: float, yaw: float) -> Unit:
	var u := Unit.new()
	u.car = Game.new_car("car", x, y, h, yaw, 0xeef0f2, -5000 - _next)
	_next += 1
	u.car.L = 4.8 * Game.size; u.car.W = 1.9 * Game.size; u.car.H = 1.5 * Game.size; u.car.police = true; u.car.siren = true; u.car.hp = POLICE_HP
	u.driver = PlayerBody.new(Game.map, x, y, yaw)
	u.driver.enter(u.car)
	u.driver.crash = Game.crash
	police.append(u)
	stats.units += 1
	return u
func _get_out(u: Unit) -> void:
	var c := u.car
	var d := c.W / 2.0 + 0.6
	var o := PedBody.new()
	o.id = -7000 - _next; _next += 1
	o.size = 1.02 * Game.size; o.shirt_hex = 0x22345e; o.scale = 1.0
	o.place(c.x - sin(c.yaw) * d, c.y + cos(c.yaw) * d, c.h, c.yaw)
	u.officer = o
	u.foot_path_at = -9.0
## A way for a car, with room on both sides. (Libraries from before 0.18 only know the way for people.)
func _way(a: Vector2, b: Vector2) -> PackedVector2Array: return Game.map.car_path(a.x, a.y, b.x, b.y) if Game.map.has_method("car_path") else Game.map.nav_path(a.x, a.y, b.x, b.y)
func _room(a: Vector2, b: Vector2) -> bool: return Game.map.car_clear(a.x, a.y, b.x, b.y) if Game.map.has_method("car_clear") else Game.map.nav_clear(a.x, a.y, b.x, b.y)
## Steers a police car toward the player over the streets.
func _drive(u: Unit, dt: float) -> Intent:
	var p := Game.player
	var c := u.car
	var here := Vector2(c.x, c.y)
	var k := Intent.new()
	var goal := Vector2(p.x, p.y)
	var cop := u.side_of == ""
	if u.to != Vector2.INF: goal = u.to
	elif u.leaving: goal = here * 2.0 - goal
	elif Game.boats.landing != Vector2.INF: goal = Game.boats.landing
	elif cop: goal = Game.scanner.around(here, _lead(u))
	elif p.mode == PlayerBody.CAR: goal += Vector2(p.vx, p.vy) * 0.4
	var d := here.distance_to(goal)
	var deep := Game.tunnels.on or Game.tunnels.covered(c.x, c.y, c.h)
	# Who changes the plan in the middle of turning round never gets away.
	if not u.leaving and (u.path.is_empty() or u.goal.distance_to(goal) > 8.0 or _t - u.path_at > (1.0 if deep or not _room(here, u.path[0]) else 4.0)):
		# Into a tunnel and through it only the lanes know the way.
		u.path = Game.map.street_route(c.x, c.y, goal.x, goal.y, false, c.h, p.h if Game.tunnels.on and goal.distance_to(Vector2(p.x, p.y)) < 20.0 else 0.0) if deep else _way(here, goal)
		if u.path.is_empty(): u.path = PackedVector2Array([goal])
		u.path_at = _t; u.goal = goal
	var to := goal
	var slow := 99.0                # what the next bend allows from here
	if u.side > 0.0: u.side -= dt; to = u.side_aim
	elif not u.leaving and not (d < 20.0 and (not Game.tunnels.apart(c.x, c.y, c.h) if deep else _room(here, goal))):
		# A corner is cut only where there is room for it.
		while u.path.size() > 1 and here.distance_to(u.path[0]) < (6.0 if deep or _room(here, u.path[1]) else 2.5): u.path.remove_at(0)
		to = u.path[0]
		if u.path.size() > 1:
			var bend := absf(angle_difference((to - here).angle(), (u.path[1] - to).angle()))
			slow = sqrt(pow(lerpf(22.0, 5.0, clampf(bend / 1.2, 0.0, 1.0)), 2.0) + 12.0 * maxf(0.0, here.distance_to(to) - 4.0))
	var e := angle_difference(u.driver.yaw, (to - here).angle())
	var fwd := u.driver.forward_speed()
	var want := 5.0 if absf(e) > 1.2 else (9.0 if absf(e) > 0.5 else 22.0)
	want = minf(want, slow)
	# Close in on a driver; pull up short of someone on foot.
	if u.to != Vector2.INF: want = minf(maxf(want, u.pace) if absf(e) < 0.35 else want, u.pace)
	elif not u.leaving and d < 15.0: want = minf(want, 8.0 + p.speed())
	if u.to == Vector2.INF and not u.leaving and (seen < 1.5 or not cop) and d < 25.0 and (p.mode == PlayerBody.FOOT or p.speed() < 2.0): want = minf(want, maxf(0.0, (d - 7.0) * 0.8))
	k.left = e > 0.06; k.right = e < -0.06
	k.up = fwd < want and absf(e) < 2.3
	k.down = fwd > want + 2.5
	k.brake = absf(e) > 1.0 and fwd > 9.0
	# Stuck: back up with the wheel the other way. If that was not enough the last time, aim to the side for a moment.
	if u.rev > 0.0:
		u.rev -= dt * (3.0 if u.rev < 0.7 and absf(fwd) < 0.4 else 1.0)          # something behind it
		if u.rev <= 0.0 and u.side < 0.0: u.side = 1.4; u.side_aim = here + Vector2.from_angle(u.driver.yaw + (0.9 if Game.rng.randf() < 0.5 else -0.9)) * 10.0
		# No room behind it to turn round: forward a little with the wheel turned, or it would back up for ever.
		elif u.rev <= 0.0 and absf(fwd) < 0.4 and absf(e) > 1.2: u.side = 1.4; u.side_aim = here + Vector2.from_angle(u.driver.yaw + signf(e) * 0.8) * 10.0
		var back := Intent.new()
		back.down = true; back.left = e < 0.0; back.right = e > 0.0
		return back
	if k.up and u.driver.speed() < 1.0:
		u.stuck += dt
		if u.stuck > 0.9:
			u.stuck = 0.0; u.rev = 1.2; u.path.clear()
			u.side = -1.0 if _t - u.stuck_at < 6.0 else 0.0
			u.stuck_at = _t
	else: u.stuck = 0.0
	if absf(e) >= 2.3 and absf(fwd) < 2.0: u.rev = 0.9
	# Turning in a narrow street: back up before the wall, not after it.
	elif absf(e) > 0.9 and absf(fwd) < 6.0 and Game.map.car_blocked(c.x + cos(c.yaw) * 1.8, c.y + sin(c.yaw) * 1.8, c.yaw, c.L, c.W, c.h, c.H): u.rev = 1.0
	return k
func _step_officer(u: Unit, to: Vector2, dt: float, speed := 5.3) -> void:
	var o := u.officer
	if o.is_limp(): return
	var m := Game.map
	var here := Vector2(o.x, o.y)
	if o.h < Below.EDGE:
		if Game.indoors.on() and not Game.indoors.house.clear(here, to, o.h, Game.player.h):
			if u.foot_path.is_empty() or _t - u.foot_path_at > 0.8: u.foot_path = Game.indoors.house.path(here, to, o.h, Game.player.h); u.foot_path_at = _t
			while u.foot_path.size() > 1 and here.distance_to(u.foot_path[0]) < 0.35: u.foot_path.remove_at(0)
			if u.foot_path: to = u.foot_path[0]
	elif not Game.tunnels.covered(o.x, o.y, o.h) and not m.nav_clear(o.x, o.y, to.x, to.y):
		if u.foot_path.is_empty() or _t - u.foot_path_at > 0.8:
			u.foot_path = m.nav_path(o.x, o.y, to.x, to.y)
			if u.foot_path.is_empty(): u.foot_path = PackedVector2Array([to])
			u.foot_path_at = _t
		while u.foot_path.size() > 1 and here.distance_to(u.foot_path[0]) < 1.5: u.foot_path.remove_at(0)
		to = u.foot_path[0]
	var d := here.distance_to(to)
	if d < 0.05: o.state = 1; return
	var yaw := (to - here).angle()
	var s := Vector2.from_angle(yaw) * minf(d, speed * dt)
	if not m.blocked(here.x + s.x, here.y + s.y, o.h): here += s
	elif not m.blocked(here.x + s.x, here.y, o.h): here.x += s.x
	elif not m.blocked(here.x, here.y + s.y, o.h): here.y += s.y
	var g := m.height(here.x, here.y, o.h, 1.0)
	o.place(here.x, here.y, o.h if is_nan(g) else g, yaw)
	o.state = 0; o.pace = clampf((speed - 1.6) / 3.0, 0.0, 1.0)
	o.gait += speed * dt * PedBody.stride(o.pace, 0) / Game.size
static func _nearest_on_box(x: float, y: float, c: CarBody) -> Vector2:
	var q := Vector2(x - c.x, y - c.y).rotated(-c.yaw)
	return Vector2(clampf(q.x, -c.L / 2 - 0.4, c.L / 2 + 0.4), clampf(q.y, -c.W / 2 - 0.4, c.W / 2 + 0.4)).rotated(c.yaw) + Vector2(c.x, c.y)
func _update_police(dt: float) -> void:
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	var active: Array[Unit] = police.filter(func(u: Unit) -> bool: return not u.leaving and not u.post)
	var most := quota()
	if Game.scanner.holes and not Game.scanner.hole_at(Vector2(p.x, p.y)).is_empty(): _spawn_at = maxf(_spawn_at, _t + 1.0)          # nobody finds the way
	if active.size() < most and _t > _spawn_at: _spawn_unit(); _spawn_at = _t + UNITS.each
	for i in range(most, active.size()): active[i].leaving = true; active[i].car.siren = false
	for u: Unit in police.duplicate():
		var c := u.car
		if c.wreck: police.erase(u); continue
		if u.post: if not Cinema.on: _run_car(u, dt, Intent.parked())
		if u.post: continue
		var d := Vector2(c.x - p.x, c.y - p.y).length()
		if u.officer:
			var o := u.officer
			if u.leaving or seen > 7.0 and not Game.boats.at_sea() or (driving and p.speed() > 4.0 and Vector2(o.x - p.x, o.y - p.y).length() > (90.0 if Game.boats.at_sea() else 8.0)):
				# Back to the car.
				_step_officer(u, Vector2(c.x, c.y), dt)
				if c.distance_to_point(o.x, o.y) < 1.0: u.officer = null
			else:
				_step_officer(u, Vector2(p.x, p.y) if o.h < Below.EDGE and Game.indoors.mall else Game.boats.landing if Game.boats.landing != Vector2.INF else known if seen > 1.5 and known != Vector2.INF else _nearest_on_box(o.x, o.y, p.car) if driving else Vector2(p.x, p.y), dt)
				if o.is_limp(): _run_car(u, dt, Intent.parked()); continue
				var got := absf(o.h - p.h) < 1.5 and (p.car.distance_to_point(o.x, o.y) < 0.9 and p.speed() < 1.5 if driving else Vector2(o.x - p.x, o.y - p.y).length() < 1.0)
				u.grab = u.grab + dt if got else 0.0
				_shoot_back(u, dt)
				if u.grab > (UNITS.arrest_car if driving else UNITS.arrest): bust("arrest"); return
			_run_car(u, dt, Intent.parked())
			continue
		if u.leaving and (d > 110.0 or c.out > 0.0):
			c.out += dt
			if c.out >= 1.2: police.erase(u)
			continue
		var keys := _drive(u, dt) if not Game.scanner.stalled(u) else Intent.parked()
		# Close, and the player on foot or stopped: an officer gets out.
		var wait := Game.boats.landing != Vector2.INF and Game.boats.landing.distance_to(Vector2(c.x, c.y)) < 16.0
		if not u.leaving and (wait or seen < 1.5 and d < 14.0 and not Game.tunnels.apart(c.x, c.y, c.h) and (not driving or p.speed() < 2.0)) and u.driver.speed() < 3.0: _get_out(u); keys = Intent.parked()
		_run_car(u, dt, keys)
## A clear view of the player, over water too.
func _sees(x: float, y: float, h: float) -> bool:
	var p := Game.player
	if Game.tunnels.apart(x, y, h): return false
	if Game.tunnels.on: return Game.map.sight(x, y, p.x, p.y, p.h + 1.3)
	if Game.indoors.on(): return h < Below.EDGE and Game.indoors.house.clear(Vector2(x, y), Vector2(p.x, p.y), h, p.h)
	if Game.below.on(): return false
	return Game.map.sight(x, y, p.x, p.y, p.h + 1.3) if Game.boats.at_sea() else Game.map.nav_clear(x, y, p.x, p.y)
## From heat 3 officers shoot, gang members always: `chance` falls with the distance.
func _shoot_back(u: Unit, dt: float) -> void:
	var o := u.officer
	var p := Game.player
	var at := Vector2(o.x, o.y)
	var d := at.distance_to(Vector2(p.x, p.y))
	u.cool -= dt
	var armed := u.side_of != "" or level() >= 3
	# Whoever came with a bat has something else for later.
	var gun: String = u.gun if Weapons.LIST.has(u.gun) and Weapons.LIST[u.gun].kind == "gun" else "pistol"
	o.aim = Weapons.LIST[gun].hands if armed and d < SHOOTS.range + 2.0 else 0
	Weapons.hand(o, gun)
	if u.side_of == "" and seen > 1.5: return
	if not armed or u.cool > 0.0 or d > SHOOTS.range or d < 1.2 or absf(o.h - p.h) > (30.0 if p.aloft else 4.0) or not _sees(o.x, o.y, o.h): return
	u.cool = randf_range(SHOOTS.pause[0], SHOOTS.pause[1])
	var dir := (Vector2(p.x, p.y) - at).normalized()
	var hit := randf() < clampf(SHOOTS.near - d * SHOOTS.per_m - p.speed() * SHOOTS.per_speed, SHOOTS.least, SHOOTS.most)
	var end := at + (dir if hit else dir.rotated(randf_range(-0.12, 0.12))) * (d if hit else d + 5.0)
	Game.fx.flash(o.x + dir.x * 0.6, o.y + dir.y * 0.6, o.h + 1.3); Weapons.act(o, 5, 0.2)
	Game.fx.tracer(Vector3(o.x + dir.x * 0.6, o.y + dir.y * 0.6, o.h + 1.3), Vector3(end.x, end.y, p.h + 1.1))
	Game.sound.play("shot", o.x, o.y, o.h + 1.3, -6.0, 1.1)
	if not hit: return
	if p.mode == PlayerBody.CAR: damage(p.car, SHOOTS.dmg_car, "self"); Game.damage.shot(p.car, at); Game.sound.play("hit_metal", p.x, p.y, p.h + 1.0, -8.0)
	elif not Game.crew.shield(): hurt_player(SHOOTS.dmg, at)
func _update_others(dt: float) -> void:
	var p := Game.player
	for u: Unit in others.duplicate():
		if u.side_of in CIVIL: continue
		if u.car:
			if u.car.wreck: others.erase(u); continue
			_run_car(u, dt, Intent.parked() if u.halt or u.side_of == "race" and Game.race.holding() else _drive(u, dt))
			continue
		var o := u.officer
		if o.is_limp(): continue
		var d := Vector2(o.x - p.x, o.y - p.y).length()
		if not u.awake:
			o.state = 1
			u.awake = d < 20.0 and _sees(o.x, o.y, o.h) or fired < 0.2 and d < 40.0
			if u.awake: u.cool = randf_range(0.4, 1.4)
			continue
		if d > 9.0 or not (Game.indoors.house.clear(Vector2(o.x, o.y), Vector2(p.x, p.y), o.h, p.h) if Game.indoors.on() else Game.map.nav_clear(o.x, o.y, p.x, p.y)): _step_officer(u, Vector2(p.x, p.y), dt)
		else: o.state = 1; o.yaw = (Vector2(p.x, p.y) - Vector2(o.x, o.y)).angle(); o.place(o.x, o.y, o.h, o.yaw)
		_shoot_back(u, dt)
## The player drives into someone who is not part of the traffic.
func _run_over() -> void:
	var p := Game.player
	if p.mode != PlayerBody.CAR or p.aloft or p.speed() < 4.0 or p.rides >= Squad.SEAT: return
	for u: Unit in police + others:
		var o := u.officer
		if o and u.side_of not in ["medic", "crew"] and absf(o.h - p.h) < 2.0 and p.car.distance_to_point(o.x, o.y) < 0.2: shot(u, o.x - p.vx, o.y - p.vy, maxf(0.7, p.speed() / 7.0))
## Someone armed at a place, on nobody's side but their own.
## faction: whose they are.
func add_gang(faction: String, x: float, y: float, h: float, color: int, gun := "pistol") -> Unit:
	var u := Unit.new()
	var o := PedBody.new()
	o.id = 9000 + _next; _next += 1
	o.size = Game.size; o.shirt_hex = color; o.scale = 1.0; o.state = 1
	o.place(x, y, h, randf() * TAU)
	u.officer = o; u.side_of = faction; u.gun = gun; u.hp = SHOOTS.hits
	others.append(u)
	return u
## An officer or gang member is hit.
func shot(u: Unit, fx: float, fy: float, power: float, burning := false) -> void:
	var o := u.officer
	if u.side_of == "crew" and Game.feats.on("steady") and randf() < 0.7: return
	if u.side_of != "":
		u.awake = true
		u.hp -= 2 if power >= 0.7 or burning else 1
		if u.hp > 0:
			Game.sound.play("punch", o.x, o.y, o.h + 1.0, -8.0)
			if u.side_of != "crew" and u.side_of not in CIVIL and not u.car: stagger(o, fx, fy, 1.3, 1.2, u)
			return
		others.erase(u)
		knockdown(o, fx, fy, true, power, 1.2, burning)
		Game.rivals.fell(u)
		if u.side_of == "crew": return
		if u.side_of in CIVIL: crime("knockdown", o.x, o.y); return
		if randf() < 0.6: Game.weapons.drop(u.gun, o.x, o.y, o.h, 0)
		return
	knockdown(o, fx, fy, true, power, 1.2, burning)
	if level() >= 3 and randf() < 0.4: Game.weapons.drop("smg", o.x, o.y, o.h, 30)
	# The car is left standing and can be taken.
	u.officer = null; u.car.siren = false
	police.erase(u)
	u.car.lights_off = true; u.car.loose = true; u.car.v = 0.0
	Game.parked.add(u.car)
	crime("police", fx, fy)
func _run_car(u: Unit, dt: float, keys: Intent) -> void:
	var near := Game.boxes_near(u.car.x, u.car.y, 25.0, u.car)
	var steps := ceili(dt / 0.02)
	for i in steps: u.driver.update(dt / steps, keys, near)
	Game.sound.impacts(u.driver)
	u.driver.impacts.clear()       # collisions count from the player's side

# ---------- damage ----------
## cause: "shot", "blast", "impact" or "self". Shooting or blowing up police is a crime.
## A collision at `speed` m/s; k: how much of it c takes. Scraping along a wall or two cars wedged into each other
## report a hit every step: within a moment only what is worse than before counts.
func bump(c: CarBody, speed: float, k := 1.0, cause := "impact") -> void:
	if c == null: return
	var amount := maxf(0.0, speed - SOFT) * DENT * k
	# Whoever has to be stopped still can be, by ramming.
	if amount > 0.0 and c != Game.player.car and _hunted(c): amount *= 2.5
	if amount <= 0.0: return
	var last: Array = _bumps.get(c, [-9.0, 0.0])
	if _t - last[0] > 0.35: last = [_t, 0.0]
	_bumps[c] = [last[0], maxf(last[1], amount)]
	damage(c, amount - last[1], cause)
	if _bumps.size() > 60: for o: CarBody in _bumps.keys(): if _t - _bumps[o][0] > 1.0: _bumps.erase(o)
var _bumps := {}                   # CarBody -> [when, how much]
func _hunted(c: CarBody) -> bool:
	if others.any(func(u: Unit) -> bool: return u.car == c and u.side_of in ["target", "guards"]): return true
	var job := Game.jobs.job
	if Game.jobs.state != "active" or job.get("i", 0) >= job.get("steps", []).size(): return false
	var s: Dictionary = job.steps[job.i]
	return s.get("type", "") == "wreck" and s.get("target") == c
func damage(c: CarBody, amount: float, cause := "shot") -> void:
	if c == null or c.wreck or c.rail or amount <= 0.0: return
	if c == Game.player.car and Game.feats.on("cover") or Game.magic.safe(c): return
	if Game.session and Game.session.shared.damaged(c, amount, cause): return      # its owner knows what it took
	hp_of(c)
	c.hp -= amount * Tuning.hurt(c) * (skills.edge("drive", "dents") if cause == "self" and c == Game.player.car else 1.0)
	if (cause == "shot" or cause == "blast") and c.police and _t - c.crime_at > 3.0: c.crime_at = _t; crime("police", c.x, c.y)
	if c.hp < max_hp(c) * 0.5 and c not in ailing and c.type not in ["bicycle", "scooter", "rowboat", "trailer", "caravan"]: ailing.append(c)
	if c.hp <= 0.0 and c.burn <= 0.0:
		if c.type in ["bicycle", "scooter", "rowboat", "trailer", "caravan"]: _scrap(c); return
		var mine := c == Game.player.car
		c.hp = 0.0
		c.burn = 4.0 if mine else 2.2
		c.siren = false
		burning.append(c)
		if mine: Bus.say("self", "It's on fire. Get out, now.", true)
## Water puts it out before it blows up.
func douse(c: CarBody) -> void:
	burning.erase(c); c.burn = 0.0; c.hp = max_hp(c) * 0.12
	for i in 6: Game.fx.smoke(c.x, c.y, c.h + 1.0, 1.2, 2.0, Effects.STEAM, 0.5, Vector3(0, 0, 1.5))
## Nothing in it burns: it is just bent.
func _scrap(c: CarBody) -> void:
	c.hp = 0.0; c.wreck = true; c.lights_off = true; c.loose = true; c.curb = false
	Game.sound.play("pole", c.x, c.y, c.h, -6.0, 1.4)
	if c == Game.player.car: Game.player.jolt = 99.0
## Someone comes off a two-wheeler of the traffic. v: how it rode, dv: the blow.
func unseat(c: CarBody, v: Vector2, dv: Vector2) -> void:
	var o := PedBody.new()
	o.id = c.id; o.shirt = c.id & 7; o.size = Game.size; o.ride = 2 if c.type == "bicycle" else 1; o.gait = c.gait
	o.place(c.x, c.y, c.h, c.yaw)
	o.go_limp(Vector3(v.x, v.y, 0.0), Vector3(dv.x * 0.5, dv.y * 0.5, 1.2 + minf(3.0, dv.length() * 0.2)), 0.9)
	downed.append({ "ped": o, "t": 0.0, "power": minf(2.0, dv.length() / 7.0), "pool": false, "fire": 0.0, "player": false })
	while downed.size() > BODY_MAX: downed.pop_front()
	Game.sound.play("body", c.x, c.y, c.h + 0.5, -4.0)
	if Game.session: Game.session.shared.fell(o, false, dv.normalized(), minf(2.0, dv.length() / 7.0), 0.9, false)
func _wreck(c: CarBody) -> void:
	if c.rider == 1: c.rider = 0; unseat(c, Vector2.from_angle(c.yaw) * c.v, Vector2.from_angle(randf() * TAU) * 6.0)
	c.wreck = true; c.lights_off = true; c.siren = false; c.brake = 0; c.v = 0.0; c.burn = 0.0; Game.damage.wreck(c)
	if c.is_simulated():
		# It leaves the simulation and stays where it is.
		Game.traffic.remove_vehicle(c)
		c.out = 0.0
		c.settle()
		Game.parked.add(c)
	else:
		for u: Unit in others.duplicate(): if u.car == c: others.erase(u); if not Game.parked.has(c): Game.parked.add(c)
		for u: Unit in police.duplicate():
			if u.car != c: continue
			police.erase(u)
			if not Game.parked.has(c): Game.parked.add(c)
			if u.officer: knockdown(u.officer, c.x, c.y, true)
	c.curb = false; c.loose = c.type != "heli"; c.smoke = WRECK_BURNS
	smoking.append(c)
	Game.brigade.blown(c)
	if Game.session: Game.session.shared.touched(c)
	stats.wrecks += 1; Game.feats.note("wrecks")
	Game.fx.explosion(c.x, c.y, c.h, 1.6 if c.type == "tank" else 1.0)
	blast(c.x, c.y, c.h, 6.0, 280.0, c)
func blast(x: float, y: float, h: float, r: float, dmg: float, source: CarBody, how := Shared.BOOM) -> void:
	if Game.session: Game.session.shared.blast(x, y, h, r, dmg, how)
	var p := Game.player
	Game.map.knock_near(x, y, r * 0.8, 10.0)
	Game.fx.loose.sim.blast(x, y, h, r, 11.0)
	Game.cameras.blast(x, y, r)
	Game.marks.blast(x, y, h, r)
	Game.blaze.burst(x, y, h, r)
	Game.sandbox.blast(x, y, h, r)
	if Game.traffic:
		Game.traffic.scare(x, y, 60.0, 14.0)
		for q: PedBody in Game.traffic.peds_near(x, y, r):
			if Vector2(q.x - x, q.y - y).length() < r: knockdown(q, x, y, false, 1.4); crime("knockdown", q.x, q.y)
		# A little further away the wave only shakes them.
		for q: PedBody in Game.traffic.peds_near(x, y, r * 1.6): stagger(q, x, y, 1.2)
	for u in police:
		if u.officer and Vector2(u.officer.x - x, u.officer.y - y).length() < r: knockdown(u.officer, x, y, true, 1.3); u.officer = null; crime("police", x, y)
	for u: Unit in others.duplicate():
		if u.officer and Vector2(u.officer.x - x, u.officer.y - y).length() < r: others.erase(u); knockdown(u.officer, x, y, true, 1.4)
	for q in downed:
		var away := Vector2(q.ped.x - x, q.ped.y - y).normalized() * 8.0
		q.ped.shove(Vector3(away.x, away.y, 6.0), x, y, h, r)
	for c in Game.boxes_near(x, y, r + 8.0, source):
		if c.wreck or c.solid_only or absf(c.h + c.H / 2 - h) > r + c.H / 2: continue
		var d := c.distance_to_point(x, y)
		if d < r and Crash.movable(c, 9.0):
			# The pressure wave moves light vehicles.
			var away := Vector2(c.x - x, c.y - y).normalized() * 9.0 * (1.0 - d / r) * minf(1.0, 1400.0 / Crash.mass(c))
			Game.crash.kick(c, away, randf_range(-1.5, 1.5) * minf(1.0, 1400.0 / Crash.mass(c)))
		if d < r: Game.damage.blast(c, Vector2(x, y), 1.0 - d / r); damage(c, dmg * (1.0 - d / r) * (0.1 if c.type == "tank" else 1.0), "blast")
	if p.mode == PlayerBody.FOOT:
		var d := Vector2(p.x - x, p.y - y).length()
		if d < r and absf(p.h - h) < r: hurt_player(Weapons.EFFECTS.blast_player * (1.0 - d / r), Vector2(x, y), 1.4)
var _blow := Vector3.ZERO          # what knocked the player over: from x, y, power
func hurt_player(n: float, from := Vector2.INF, power := 0.6) -> void:
	if not on or Game.sandbox.on or frozen() or n <= 0.0 or Game.feats.on("skin") or Game.magic.shield(): return
	n *= Game.hard("damage")
	Game.impact.hurt(n, from); Game.tally.wound(n); Measure.hurt(n)
	if n > 3.0 and Deed.of(Game.player.ped) == Deed.NONE: Deed.me(Deed.HIT_HEAD if randf() < 0.35 else Deed.HIT_CHEST)
	_blow = Vector3(from.x, from.y, power) if from != Vector2.INF else Vector3(Game.player.x - 1.0, Game.player.y, 0.3)
	var soak := minf(armour, n * BODY.vest)
	armour -= soak; n -= soak
	health -= n; hurt = 0.0
	if health <= 0.0: health = 0.0; bust("knockout")
## Someone loses their footing: a ragdoll pushed away from (fx, fy), hit `at_h` metres up; it lies
## there for a while. False: too many, or gone already.
func knockdown(q: PedBody, fx: float, fy: float, officer := false, power := 1.0, at_h := 0.5, burning := false) -> bool:
	if q == null: return false
	for m: Dictionary in torches:
		if m.ped != q: continue
		if burning: return false
		_collapse(m, Vector2(q.x - fx, q.y - fy).normalized(), power); return true
	if not officer and q.is_simulated() == false: return false
	var x := q.x + q.ox
	var y := q.y + q.oy
	var u := Vector2(x - fx, y - fy)
	u = u.normalized() if u.length() > 1e-3 else Vector2.from_angle(q.yaw)
	if Game.traffic:
		if not officer: Game.traffic.remove_ped(q)
		Game.traffic.scare(x, y, 30.0, 10.0)
	if Settings.get_value("blood") and not burning: Game.blood.hit(x, y, q.h, u.x, u.y, power, false)
	if not officer and q.is_santa(): Game.magic.give(x, y, q.h)
	var o := PedBody.new()
	if not burning: o.take(q)
	o.id = q.id; o.size = q.size; o.state = q.state if q.state != 3 else 1; o.gait = q.gait; o.pace = q.pace; o.shirt = q.shirt; o.shirt_hex = q.shirt_hex; o.scale = q.scale; o.ride = q.ride
	o.place(x, y, q.h, q.yaw)
	if q.ride == 3: Game.leave_scooter(q, x, y, u * minf(power, 2.0) * 3.0)
	if Game.session: Game.session.shared.fell(o, not officer, u, power, at_h, burning)
	if burning and power < 1.3 and torches.size() < TORCHES: _torch(o, u)
	else: _limp(o, u, power, at_h, burning)
	worn.erase(q.id)
	stats.knockdowns += 1; Game.feats.note("people")
	if o.aim == 8: return true
	if not officer: Game.medics.died(downed.back())
	Game.sound.play("body", x, y, q.h + 0.5, -4.0 + 2.0 * power)
	return true
## On fire: they scream and run, whichever way, and fall after TORCH seconds.
func _torch(o: PedBody, away: Vector2) -> void:
	o.state = 0; o.ride = 0; o.pace = 1.0; o.aim = 8
	torches.append({ "ped": o, "t": 0.0, "yaw": away.angle() + randf_range(-0.7, 0.7), "turn": 0.0, "cry": 0.0, "voice": 0.72 if o.id % 2 else 1.08 })
func _collapse(m: Dictionary, u: Vector2, power: float) -> void:
	var o: PedBody = m.ped
	torches.erase(m)
	o.aim = 0; o.burnt = maxf(o.burnt, 0.55)
	var v := Vector2.from_angle(o.yaw)
	o.go_limp(Vector3(v.x, v.y, 0.0) * 3.0, Vector3(u.x * power * 4.0, u.y * power * 4.0, 0.5), 1.1)
	downed.append({ "ped": o, "t": 0.0, "power": power, "pool": false, "fire": 5.0, "player": false, "charred": true })
	while downed.size() > BODY_MAX: downed.pop_front()
	Game.medics.died(downed.back())
	Game.sound.play("body", o.x, o.y, o.h + 0.5, -5.0)
	Game.blaze.catch_fire(o.x, o.y, o.h)
func _update_torches(dt: float) -> void:
	for m: Dictionary in torches.duplicate():
		var o: PedBody = m.ped
		m.t += dt; m.cry -= dt; m.turn -= dt
		if m.cry <= 0.0: m.cry = randf_range(1.2, 1.7); Game.sound.play("scream", o.x, o.y, o.h + 1.6, 0.0, m.voice)
		# No plan: a new direction every moment, and away from what is in the way.
		if m.turn <= 0.0: m.turn = randf_range(0.25, 0.7); m.yaw += randf_range(-0.9, 0.9)
		var speed := (5.6 if m.t < TORCH - 0.8 else 3.6) * Game.size
		var near := Game.boxes_near(o.x, o.y, 5.0, null)
		var hit: CarBody = null
		for c in near: if c.distance_to_point(o.x, o.y) < 0.2 and absf(c.v) > 3.0 and absf(c.h - o.h) < 1.5: hit = c
		if hit: _collapse(m, Vector2.from_angle(hit.yaw), minf(1.5, absf(hit.v) / 8.0)); continue
		for i in 8:
			var a: float = m.yaw + (0.0 if i == 0 else (1.0 if i % 2 else -1.0) * ceilf(i / 2.0) * 0.7)
			var s := Vector2.from_angle(a)
			var to := Vector2(o.x, o.y) + s * speed * dt
			var g := Game.map.height(to.x, to.y, o.h, 0.6)
			if is_nan(g) or g < o.h - 1.2 or Game.map.blocked(to.x + s.x * 0.3, to.y + s.y * 0.3, o.h): continue
			if near.any(func(c: CarBody) -> bool: return absf(c.h - o.h) < 1.5 and c.distance_to_point(to.x, to.y) < minf(0.3, c.distance_to_point(o.x, o.y))): continue
			m.yaw = a
			o.place(to.x, to.y, g, lerp_angle(o.yaw, a, minf(1.0, dt * 10.0)))
			o.gait += speed / Game.size * dt * PedBody.stride(1.0, 0)
			break
		o.burnt = 0.55 * m.t / TORCH
		Game.fx.fire(o.x, o.y, o.h + (0.5 + 0.7 * randf()) * o.size, 0.17 * o.size, 0.4, dt)
		if Engine.get_process_frames() % 20 == 0 and Game.traffic: Game.traffic.scare(o.x, o.y, 14.0, 5.0)
		if m.t >= TORCH: _collapse(m, Vector2.ZERO, 0.3)
func _limp(o: PedBody, u: Vector2, power: float, at_h: float, burning := false, player := false) -> void:
	var walk := Vector2.from_angle(o.yaw) * (1.3 if o.state == 0 else 0.0)
	var k := minf(power, 3.2)
	if o.is_limp(): o.hit(Vector3(u.x * k * 5.5, u.y * k * 5.5, k * 1.7), at_h)
	elif power < 0.8 and at_h > 1.0 and not player and randf() < 0.65:
		# Not thrown off their feet: a few steps, then the legs give in.
		o.go_limp(Vector3(walk.x, walk.y, 0.0), Vector3(u.x * k * 3.0, u.y * k * 3.0, 0.0), at_h, randf_range(0.5, 1.7))
	else: o.go_limp(Vector3(walk.x, walk.y, 0.0), Vector3(u.x * k * 5.5, u.y * k * 5.5, 0.6 + k * 1.7), at_h)
	downed.append({ "ped": o, "t": 0.0, "power": power, "pool": false, "fire": 4.0 if burning else 0.0, "player": player })
	while downed.size() > BODY_MAX: downed.pop_front()
## Knocked off balance, not down: they catch themselves with a few steps, or fall after all. push:
## m/s, away from (fx, fy). False: not someone on their feet.
func stagger(q: PedBody, fx: float, fy: float, push: float, at_h := 1.2, unit: Unit = null) -> bool:
	if q == null or q.ride or q.state in [3, 7] and not q.is_limp(): return false        # (sitting, kneeling)
	var u := Vector2(q.x + q.ox - fx, q.y + q.oy - fy).normalized() * push
	if q.is_limp():
		q.hit(Vector3(u.x, u.y, 0.0), at_h, INF)
		for m in reeling: if m.ped == q: m.down = 0.0
		return true
	if reeling.size() >= REELING: return false
	var v := q.going() if q.is_simulated() else Vector2.ZERO
	q.go_limp(Vector3(v.x, v.y, 0.0), Vector3(u.x, u.y, 0.0), at_h, INF)
	reeling.append({ "ped": q, "unit": unit, "from": Vector2(fx, fy), "down": 0.0 })
	return true
## A blow by hand. It wears someone out (hurt); until that is too much for them they stagger, or go
## down and get up again. unit: whose officer it is, if anyone's. True: that was the last one they
## could take, and the caller puts them down.
func blow(q: PedBody, unit: Unit, kind: String, fx: float, fy: float, times := 1.0) -> bool:
	var b: Array = BLOWS[kind]
	var hurt: float = b[0] * times
	if hurt > 0.0:
		if worn.size() > 60: worn.clear()
		worn[q.id] = [weariness(q) + hurt, _t]
		if unit: unit.awake = true; if weariness(q) > stamina(q) * 0.5: unit.hp = mini(unit.hp, 1)
	var over := hurt > 0.0 and weariness(q) >= stamina(q)
	# Who has wheels under them comes off at once; nobody dies of being pushed.
	if q.ride: return hurt > 0.0
	if over: return true
	if not _staggers(q, unit): return false
	if q.state in [3, 7]:                                  # off the bench
		var u := Vector2(q.x + q.ox - fx, q.y + q.oy - fy).normalized() * float(b[1])
		if q.is_limp(): q.hit(Vector3(u.x, u.y, 0.0), b[2])
		elif reeling.size() < REELING: q.go_limp(Vector3.ZERO, Vector3(u.x, u.y, 0.5), b[2]); reeling.append({ "ped": q, "unit": unit, "from": Vector2(fx, fy), "down": 0.0 })
	else: stagger(q, fx, fy, b[1] * randf_range(0.85, 1.15), b[2], unit)
	return false
func _staggers(q: PedBody, unit: Unit) -> bool: return unit == null or unit.side_of != "crew" and q.aim != 3
## How much someone has taken; it wears off after a while.
func weariness(q: PedBody) -> float:
	var w: Array = worn.get(q.id, [0.0, -INF])
	return w[0] if _t - w[1] < RECOVERS else 0.0
## How much they can take: some more than others.
static func stamina(q: PedBody) -> float: return FISTS.takes + FISTS.takes_more * (absi(q.id * 7919) % 100) / 100.0
## A vehicle at walking pace runs into someone.
func nudge(q: PedBody, v: Vector2) -> void:
	if v.length() < 1.2 or q.is_limp(): return
	var at := Vector2(q.x + q.ox, q.y + q.oy) - v
	if stagger(q, at.x, at.y, minf(0.9, v.length() * 0.3), 0.7): Game.sound.play("body", q.x, q.y, q.h + 0.5, -12.0)
func _update_reeling(dt: float) -> void:
	for m: Dictionary in reeling.duplicate():
		var q: PedBody = m.ped
		var u: Unit = m.unit
		if not q.is_limp() or (u.officer != q or u not in others and u not in police if u else not q.is_simulated()): reeling.erase(m); continue
		var x := q.x + q.ox
		var y := q.y + q.oy
		var state := q.step_reel(dt, Game.map, Game.boxes_near(x, y, 7.0, null))
		if state == 0 or state == 3: continue
		if state == 2:
			# Down, but not out: a moment on the ground, longer the more they have taken.
			m.down += dt
			if m.down > 0.3 + 0.35 * weariness(q): q.rise(Game.map)
			continue
		reeling.erase(m)
		if not u and Game.traffic: Game.traffic.scare(q.x, q.y, 1.5, 8.0)
func _update_downed(dt: float) -> void:
	var i := 0
	for d: Dictionary in downed.duplicate():
		var q: PedBody = d.ped
		d.t += dt; i += 1
		var lying: bool = d.pool
		# Those at rest are looked at now and then: something may drive over them.
		if not lying or (Engine.get_process_frames() + i) % 3 == 0:
			var moving := q.step_limp(dt if not lying else dt * 3.0, Game.map, Game.boxes_near(q.x, q.y, 9.0, null))
			if not moving and not d.pool:
				d.pool = true
				if Settings.get_value("blood") and not d.player and not d.has("charred"): Game.blood.puddle(q.x, q.y, q.h, d.power)
		if d.has("charred") and q.burnt < 1.0: q.burnt = minf(1.0, q.burnt + dt * 0.25)
		if d.fire > 0.0:
			d.fire -= dt
			Game.fx.fire(q.x, q.y, q.h + 0.1, 0.45, minf(0.6, d.fire * 0.3), dt)
		if d.t > BODY_LIFE: q.scale = maxf(0.0, BODY_LIFE + 1.0 - d.t)
		if d.t > BODY_LIFE + 1.0: downed.erase(d)

# ---------- weapons ----------
func fire() -> void:
	if not on or frozen() or cool > 0.0 or Game.main and Game.main.hud.wheel.open or Game.player.swim or Game.boarding.active or Game.shutter.busy(): return
	var p := Game.player
	if Game.sandbox.on and Game.sandbox.fire(): return
	if p.mode == PlayerBody.CAR and p.car.type == "tank": _cannon(); return
	if p.mode == PlayerBody.CAR and p.car.service == 2: Game.duty.hose(); return
	Game.weapons.fire()
func _cannon() -> void:
	cool = Weapons.BLASTS.cannon.cool
	stats.shells += 1
	var p := Game.player
	var a := p.yaw + p.car.turret_yaw
	var x := p.x + (cos(a) * 5.3 - cos(p.yaw) * 0.4) * Game.size
	var y := p.y + (sin(a) * 5.3 - sin(p.yaw) * 0.4) * Game.size
	Game.fx.flash(x, y, p.h + 1.86, 0.9)
	Game.sound.play("cannon", x, y, p.h + 1.86, 1.0)
	Game.fx.smoke(x, y, p.h + 1.86, 0.8, 1.2)
	shells.append({ "x": x, "y": y, "h": p.h + 1.86, "a": a, "d": 0.0, "mesh": Game.fx.shell(), "v": Weapons.BLASTS.cannon.v, "r": Weapons.BLASTS.cannon.r, "dmg": Weapons.BLASTS.cannon.dmg, "trail": false })
	crime("cannon", p.x, p.y)
func _update_shells(dt: float) -> void:
	for s: Dictionary in shells.duplicate():
		var near := Game.boxes_near(s.x, s.y, 16.0, Game.player.car)
		var hit := false
		# A rocket fired at a helicopter follows it.
		var mark: CarBody = s.get("mark") as CarBody
		if mark and mark.type == "heli" and mark.h > s.h - 6.0:
			var to := Vector2(mark.x - s.x, mark.y - s.y)
			s.a += clampf(angle_difference(s.a, to.angle()), -3.0 * dt, 3.0 * dt)
			s.vz = clampf((mark.h + 1.2 - s.h) / maxf(0.1, to.length() / s.v), -s.v, s.v)
		for k in 8:
			s.h += s.get("vz", 0.0) / 8.0 * dt
			s.x += cos(s.a) * s.v / 8.0 * dt; s.y += sin(s.a) * s.v / 8.0 * dt; s.d += s.v / 8.0 * dt
			hit = s.d > s.get("far", 90.0) or Game.map.shot_blocked(s.x, s.y, s.h - 0.5)
			for c in near: hit = hit or c.distance_to_point(s.x, s.y) < 0.2 and s.h > c.h - 0.6 and s.h < c.h + c.H + 0.8
			for u in others: hit = hit or u.officer and s.h < u.officer.h + 2.6 and Vector2(u.officer.x - s.x, u.officer.y - s.y).length() < 0.6
			if not hit and Game.traffic: hit = Game.traffic.peds_near(s.x, s.y, 0.7).any(func(q: PedBody) -> bool: return s.h < q.h + 2.6)
			if hit: break
		if s.trail:
			Game.fx.flame(s.x, s.y, s.h, 0.1, Vector3.ZERO, 0.12)
			for i in Game.fx.particles.many(dt * 60.0): Game.fx.smoke(s.x - cos(s.a) * randf() * 0.7, s.y - sin(s.a) * randf() * 0.7, s.h, 0.45, 1.3, Effects.STEAM, 0.4)
		s.mesh.position = World.to_godot(s.x, s.y, s.h)
		if hit:
			if s.has("star"): Game.feast.burst(Vector3(s.x, s.y, s.h), 0.45)
			else: Game.fx.explosion(s.x, s.y, s.h - 1.5, 1.3)
			blast(s.x, s.y, s.h - 1.5, s.r, s.dmg, Game.player.car, Shared.STAR if s.has("star") else Shared.BOOM)
			s.mesh.queue_free()
			shells.erase(s)

# ---------- tank ----------
func _tank_fits(x: float, y: float, yaw: float) -> float:
	var m := Game.map
	var h0 := m.height(x, y, 0.0, 50.0)
	if is_nan(h0): return NAN
	for i in 9:
		for j in 5:
			var q := Vector2(-4.2 + i, -2.2 + j * 1.1).rotated(yaw) + Vector2(x, y)
			var h := m.height(q.x, q.y, h0, 1.0)
			if is_nan(h) or absf(h - h0) > 0.7 or m.blocked(q.x, q.y, h0): return NAN
	for c: CarBody in Game.parked.near(x, y, 7.0): if Vector2(c.x - x, c.y - y).length() < 7.0: return NAN
	return NAN if m.near_lane(x, y, 4.0, false) >= 0 else h0
func _place_tank() -> void:
	var spots: Dictionary = Game.world.objects.get("spots", {})
	var lim := Game.world.half - 20.0
	for kind: String in ["military", "industrial", "lot", "open"]:
		var raw: Array = spots.get(kind, [])
		var list: Array[Vector2] = []
		for i in range(0, raw.size(), 2):
			var q := Vector2(raw[i], raw[i + 1])
			if absf(q.x) < lim and absf(q.y) < lim and q.distance_to(Game.jobs.booth_at) > 60.0: list.append(q)
		# Spread the search over the area, not just its first corner.
		for i in range(0, list.size(), maxi(1, floori(list.size() / 600.0))):
			var q := list[(i * 7919) % list.size()]
			for yaw: float in [0.0, PI / 2, PI / 4, -PI / 4]:
				var h := _tank_fits(q.x, q.y, yaw)
				if is_nan(h): continue
				tank = Game.new_car("tank", q.x, q.y, h, yaw, 0x66744a, -9000)
				tank.lights_off = true; tank.where = kind; tank.hp = HP.tank
				Game.parked.add(tank)
				return
## A cheat: the tank stands next to the player. False: there is no room.
func deliver_tank() -> bool:
	var p := Game.player
	if tank and p.car == tank: return false
	for r: float in [6.0, 9.0, 13.0, 18.0]: for a in 12:
		var q := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw + a * TAU / 12.0) * r
		for yaw: float in [p.yaw, p.yaw + PI / 2]:
			var h := _tank_fits(q.x, q.y, yaw)
			if is_nan(h) or absf(h - p.h) > 1.5 or not Game.boxes_near(q.x, q.y, 6.0, null).is_empty(): continue
			if tank: Game.parked.erase(tank)
			tank = Game.new_car("tank", q.x, q.y, h, yaw, 0x66744a, -9000)
			tank.lights_off = true; tank.where = "cheat"; tank.hp = HP.tank
			Game.parked.add(tank)
			return true
	return false
## The player took a vehicle.
func entered(c: CarBody, from_traffic: bool) -> void:
	c.siren = false
	if not on: return
	if c == tank: Game.feats.note("tank"); heat = maxf(heat, 3.0); seen = 0.0; Bus.say("tipster", "That's army property. They'll send everything they have.", true)
	elif from_traffic: crime("carjack", c.x, c.y)
	elif c.police: crime("police", c.x, c.y)
	elif c.ambulance: crime("carjack", c.x, c.y)

# ---------- arrest and knock-out ----------
func bust(kind: String, finally := false) -> void:
	if frozen(): return
	Measure.end(kind)
	# In company somebody may still help.
	var hope := Game.session != null and kind == "knockout" and not finally and Game.session.squad.falls()
	var arrest := kind == "arrest"
	var drowned := kind == "drowned"
	if not arrest and not drowned and not finally:
		var p := Game.player
		if p.mode == PlayerBody.CAR and p.car.is_two_wheeled(): Game.tumble.start(p.before, Vector3(0, 0, 1.0), 1.0, 9.0)
		if Game.tumble.active:
			downed.append({ "ped": Game.tumble.give(), "t": 0.0, "power": 1.0, "pool": false, "fire": 0.0, "player": true })
		elif p.mode == PlayerBody.FOOT:
			var o := PedBody.new()
			o.id = p.ped.id; o.size = p.ped.size; o.state = p.ped.state; o.gait = p.ped.gait; o.pace = p.ped.pace; o.shirt_hex = p.ped.shirt_hex; o.scale = 1.0
			o.place(p.x, p.y, p.h, p.yaw)
			_limp(o, (Vector2(p.x, p.y) - Vector2(_blow.x, _blow.y)).normalized(), _blow.z, 0.9, false, true)
	if hope:
		down = "help"; _down_t = 0.0
		Bus.banner.emit("Down", Lang.t("Somebody can still help you up"), "wasted")
		return
	if Game.session: Game.session.shared.down(kind)
	var fine := 0 if not on else mini(Game.money, maxi(100, roundi(Game.money * 0.1)) if arrest else 150 + roundi(Game.money * 0.05))
	Game.money -= fine
	if arrest: Game.goods.seized()
	if arrest: Game.cameras.settle(); Game.cameras.owed = 0      # they take what is there
	down = kind; _down_t = 0.0
	stats["arrests" if arrest else "knockouts"] += 1
	Game.feats.note("arrest" if arrest else "hospital")
	if kind == "knockout": Game.rivals.won()
	if drowned: Game.feats.note("drown")
	if not Game.jobs.job.get("owner") is Together: Game.jobs.fail("You were arrested." if arrest else "You drowned." if drowned else "You were knocked out.")
	Bus.banner.emit("Busted" if arrest else "Drowned" if drowned else "Wasted", ("%s %s" % [tr("Fine" if arrest else "Hospital bill"), Game.money_text(fine)]) if fine else "", "busted" if arrest else "wasted")
## Whatever the player is in or on stays where it is.
func set_down() -> void:
	var p := Game.player
	Game.tumble.give()
	if p.rides < 0: Game.below.alight()
	elif p.rides >= Squad.SEAT: Game.session.squad.alight(true)
	elif p.rides: Game.ride.leave(true)
	if p.mode == PlayerBody.CAR and p.soak > 0.0: Game.parked.erase(p.car)      # it stays down there
	elif p.mode == PlayerBody.CAR:
		var c := p.car
		var up := p.aloft
		c.lights_off = true; c.loose = c.type != "heli"; c.curb = false; c.v = 0.0
		if not c.wreck and c.burn > 0.0: c.burn = 0.01
		if up: Game.helis.drop(c, Vector2(p.vx, p.vy), p.vz)
		elif not Game.parked.has(c): Game.parked.add(c)
## Rested, and nobody is looking for the player.
func fresh() -> void:
	heat = 0.0; health = maxf(health, 100.0); down = ""
	police.clear(); Game.witness.clear()
	known = Vector2.INF; known_car = null; known_jacket = -1; _changed = 0
func _respawn() -> void:
	var p := Game.player
	set_down()
	var mates := Game.session.squad.home() if Game.session and down != "arrest" else Vector3.INF
	var home := Game.places.nearest("house", true) if mates == Vector3.INF else { "x": mates.x, "y": mates.y, "h": mates.z, "yaw": p.yaw }
	if home.is_empty(): home = Game.places.nearest("station" if down == "arrest" else "clinic")
	var at := Jobs.clear_spot(Vector3(home.x, home.y, home.h) if home else Game.jobs.start)
	p.stand(at.x, at.y, at.z, home.yaw if home else PI / 2)
	fresh(); health = 100.0; armour = 0.0
	downed = downed.filter(func(d: Dictionary) -> bool: return not d.player)
	respawned.emit()

# ---------- frame ----------
func update(dt: float) -> void:
	_t += dt
	cool = maxf(0.0, cool - dt)
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR
	if tank_hint > 0.0:
		tank_hint -= dt
		if not on or not tank or p.car == tank or Vector2(tank.x - p.x, tank.y - p.y).length() < 20.0: tank_hint = 0.0
	fired += dt
	_update_torches(dt)
	_update_reeling(dt)
	_update_downed(dt)
	Game.weapons.update(dt)
	# Burning vehicles explode; wrecks smoke for a while.
	for c: CarBody in burning.duplicate():
		c.burn -= dt
		var hood := Effects.hood(c)
		Game.fx.fire(hood.x, hood.y, hood.z - 0.1, minf(0.9, c.W * 0.4), 1.2, dt)
		if c.burn > 0.0: continue
		burning.erase(c)
		var inside := driving and p.car == c
		_wreck(c)
		if inside and p.car == c and not Game.feats.on("skin") and not Game.magic.shield(): bust("knockout")
	for c: CarBody in smoking.duplicate():
		c.smoke -= dt
		# It burns out: less and less fire, then only smoke.
		var left := clampf((c.smoke - 8.0) / (WRECK_BURNS - 8.0), 0.0, 1.0)
		if left > 0.0: Game.fx.fire(c.x, c.y, c.h + 0.6, minf(1.6, c.W * 0.6), 0.4 + 0.8 * left, dt)
		elif randf() < dt * 5.0: Game.fx.smoke(c.x, c.y, c.h + 0.9, 1.1, 3.5, Effects.SOOT, 0.1 + 0.06 * c.smoke)
		if c.smoke <= 0.0: smoking.erase(c)
	for c: CarBody in ailing.duplicate():
		var worse := 1.0 - c.hp / (max_hp(c) * 0.5)
		if c.wreck or c.burn > 0.0 or worse <= 0.0 or not (c.is_simulated() or c == p.car or Game.parked.has(c) or c in Game.helis.aloft() or (police + others).any(func(u: Unit) -> bool: return u.car == c)): ailing.erase(c)
		elif Vector2(c.x - p.x, c.y - p.y).length() < 90.0: Game.fx.ailing(c, worse, dt)
	_update_shells(dt)
	# Water does not care for modes or cheats. Only for magic: up again, without the vehicle.
	if p.soak > 0.6 and Game.magic.shield(): p.stand(p.x, p.y, Game.map.water_level(), p.yaw); p.swim = true
	if p.soak > (4.5 if driving else 0.6) and not frozen(): bust("drowned")
	if down == "help": return          # Squad counts
	if frozen():
		_down_t += dt
		if _down_t > 2.6: _respawn()
		return
	if not on:
		if Game.race.on: _update_others(dt)
		return
	# Collisions the player caused or suffered.
	for im in p.impacts:
		var ref: CarBody = im.ref
		if im.foot:
			if ref and _t - ref.hit_at > 0.6: ref.hit_at = _t; hurt_player((im.speed - 3.0) * 9.0, Vector2(ref.x, ref.y), im.speed / 7.0)
			continue
		# The player's own vehicle takes a bit less.
		if Game.duty.on(): Game.duty.bumped(im.speed)
		var in_tank := p.car != null and p.car.type == "tank"
		if p.car: bump(p.car, im.speed, 0.03 if in_tank else 0.3 if Boats.is_boat(p.car.type) else 0.8, "self")
		if ref and not ref.rail:
			if in_tank: damage(ref, maxf(60.0, (im.speed - 4.0) * 28.0), "impact")
			else: bump(ref, im.speed)
			if im.speed > 6.0 and p.speed() > 5.0: crime("ram", ref.x, ref.y)
	if p.aloft and p.car.type == "heli" and not Magic.is_sleigh(p.car) and Game.feats: Game.feats.note("heli")
	if p.landed > BODY.fall and not Game.feats.on("jump"): hurt_player((p.landed - BODY.fall) * BODY.fall_per_m * skills.edge("foot", "falls"))
	hurt += dt
	if hurt > BODY.rest: health = minf(100.0, health + dt * BODY.heals)
	if p.car and p.car.type == "tank": p.car.turret_yaw = wrapf(p.car.turret_yaw + turret * 1.6 * dt, -PI, PI)
	if Game.feats.on("police") or level() == 1 and Game.beat.sworn and Game.beat.rank() >= 3: heat = 0.0
	_update_police(dt)
	_update_others(dt)
	# Heat cools down when nobody has seen the player for a while.
	var saw := false
	for u in police:
		if u.leaving: continue
		for at: Vector3 in [Vector3(u.car.x, u.car.y, u.car.h), Vector3(u.officer.x, u.officer.y, u.officer.h) if u.officer else Vector3.INF]:
			if Vector2(at.x, at.y).distance_to(Vector2(p.x, p.y)) < reach() and _sees(at.x, at.y, at.z): saw = true
	if Game.helis.hunter and Game.helis.hunter.saw: saw = true
	if saw: spotted()
	else: seen += dt
	# Out of the area they search it goes faster, unrecognised faster still.
	var out: bool = Game.below.on() and not Game.indoors.on() or known != Vector2.INF and known.distance_to(Vector2(p.x, p.y)) > HEAT.far
	var hard := Game.hard("police")
	if heat > 0.0 and (heat < 1.0 or seen > (HEAT.lost_far if out or reach() <= CLOSE else HEAT.lost) * hard): heat = maxf(0.0, heat - dt * (HEAT.fade_last if heat < 1.0 else HEAT.fade) * (HEAT.unknown if reach() <= CLOSE else 1.0) / hard)
	if heat <= 0.0: known = Vector2.INF; known_car = null; known_jacket = -1; _changed = 0
	Game.witness.update(dt)
	Game.blocks.update(dt)
	Game.holdup.update(dt)
	Game.trade.update(dt)
	Game.turf.update(dt)
	Game.war.update(dt)
	Game.rivals.update(dt)
	Game.tour.update(dt)
	Game.crew.update(dt)
	Game.beat.update(dt)
	_run_over()
