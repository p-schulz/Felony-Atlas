class_name Unstuck
## For whoever does not get on: notices that somebody tries to move and stays where they are, and says
## where the way out is; FIX ME in the menu puts them on the nearest free spot of the street.

const WAIT := 6.0                  # s of trying
const AGAIN := 45.0                # s between two hints
const MOVED := 0.8                 # m that count as getting on
const SOON := 30.0                 # s: whoever asks again so soon is put further away

var _at := Vector3.INF
var _tried := 0.0
var _rest := 0.0
var _quiet := 0.0                  # no hint before this
var _fixed := -INF
var _far := 0.0

static func trying(p: PlayerBody, k: Intent) -> bool:
	if p.mode == PlayerBody.CAR: return (k.up or k.down) and p.car != null and not p.car.wreck and not Game.fuel.empty(p.car)
	return k.up or k.down or k.move.length() > 0.3
## Somebody else decides where the player is, or standing still is part of it.
static func held() -> bool:
	return Cinema.on or Game.classic.frozen() or Game.tumble.active or Game.boarding.active or Game.shutter.busy() or Game.lifts.on() or Game.race.holding() or Game.town.holds() or Game.town.hidden() or Game.player.rides != 0 or Game.player.aloft or Game.player.climbs > 0.0

func update(dt: float, k: Intent) -> void:
	var p := Game.player
	var here := Vector3(p.x, p.y, p.h)
	if held() or here.distance_to(_at) > MOVED: _at = here; _tried = 0.0; return
	if trying(p, k): _tried += dt; _rest = 0.0
	else:
		_rest += dt
		if _rest > 1.0: _tried = 0.0
	if _tried < WAIT or Game.now < _quiet: return
	_tried = 0.0; _quiet = Game.now + AGAIN
	Bus.note.emit("Stuck? It happens to walls as well. FIX ME in the menu puts you back on the street.")

## To the nearest free spot, with the vehicle if it has wheels. What went wrong, or "".
func fix() -> String:
	var p := Game.player
	if held(): return Lang.t("Not now.")
	if Game.indoors.on(): Game.indoors.leave(); return ""
	if Game.below.on():
		var up := Game.below.surface()
		p.stand(up.x, up.y, up.z, p.yaw); Game.below.blink(); _done(); return ""
	_far = minf(_far + 20.0, 120.0) if Game.now - _fixed < SOON else 0.0
	var c := p.car if p.mode == PlayerBody.CAR else null
	if c and c.type not in ["heli", "speedboat", "rowboat"]:
		for q in _near(Game.jobs._lanes, 2.0 + _far):
			if Crash.stuck(c, q.x, q.y, q.yaw) or Game.boxes_near(q.x, q.y, 12.0, c).any(func(o: CarBody) -> bool: return Vector2(o.x - q.x, o.y - q.y).length() < (o.L + c.L) / 2.0): continue
			p.x = q.x; p.y = q.y; p.h = q.h; p.yaw = q.yaw; p.vx = 0.0; p.vy = 0.0; p.vz = 0.0; p.hang = false; p.spin = 0.0
			c.place(p.x, p.y, p.h, p.yaw); _done(); return ""
	for q in _near(Game.jobs._walks, 2.0 + _far):
		if not Jobs.roomy(Game.map, q.x, q.y, q.h) or not Game.map.on_foot_to_street(q.x, q.y, q.h): continue
		var to := Jobs.clear_spot(Vector3(q.x, q.y, q.h))
		p.stand(to.x, to.y, to.z, p.yaw); _done(); return ""
	return Lang.t("There is nowhere to go. That is rare.")
func _near(l: Array[Dictionary], least: float) -> Array[Dictionary]:
	var p := Game.player
	var o: Array[Dictionary] = []
	for reach: float in [40.0, 200.0, 1e5]:
		o = l.filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d >= least and d < maxf(reach, least * 2.0))
		if o.size() >= 8: break
	o.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x - p.x, a.y - p.y).length_squared() < Vector2(b.x - p.x, b.y - p.y).length_squared())
	return o.slice(0, 60)
func _done() -> void:
	_fixed = Game.now; _tried = 0.0; _at = Vector3.INF
	if Game.main: Game.main.snap_camera()
	Bus.note.emit(["Fixed. Nobody saw anything.", "Back on the street. The wall will recover.", "Moved. Ask again if this is no better."][Game.rng.randi() % 3])
