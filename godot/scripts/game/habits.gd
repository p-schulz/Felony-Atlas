class_name Habits
extends RefCounted
## What passers-by do besides walking: they stop for a chat or a shop window, film an accident, shake
## a fist at who nearly ran them over, and breathe. The simulation goes on underneath; whoever stops
## is held there for a while (PedBody.stop_for) and then walks on as before.

const FAR := 55.0                  # m round the player
const MOST := 14                   # held at once
const SCENE := 22.0                # s for which an accident is worth a look
enum { FILMS = 5, FIST = 10, TALKS = 11, POINTS = 12 }
var held: Array[Dictionary] = []   # { q, until, with }
var scenes: Array[Dictionary] = [] # { at, from, until, n }
var _cross: Array[Dictionary] = [] # { q, at }: about to shake a fist
var _horn: Array[float] = []       # when it sounded near here, the last few times
var _t := 0.0
var _think := 0.0
var _breathe := 0.0
var _can := ClassDB.class_has_method("PedBody", "stop_for")   # libraries from before 0.14 do not know it

func _init() -> void: Bus.heard.connect(_heard)
func clear() -> void: held.clear(); scenes.clear(); _cross.clear(); _horn.clear()

## Something worth a look. A body on the ground frightens first and draws people later.
func _heard(n: String, x: float, y: float, _h: float) -> void:
	if not _can or n not in ["crash_3", "explosion", "body"] or Cinema.on: return
	var at := Vector2(x, y)
	var wait: float = { "crash_3": 1.2, "explosion": 11.0, "body": 9.0 }[n]
	for s in scenes: if s.at.distance_to(at) < 12.0: s.until = _t + wait + SCENE; return
	if scenes.size() > 3: scenes.pop_front()
	scenes.append({ "at": at, "from": _t + wait, "until": _t + wait + SCENE, "n": 0 })

func update(dt: float) -> void:
	if not Game.traffic: return
	_t += dt
	_breath(dt)
	if not _can or Game.session and not Game.session.host: return        # the host's machine thinks for them
	for q: PedBody in Game.traffic.missed(): _cross.append({ "q": q, "at": _t + randf_range(0.25, 0.6) })
	for m: Dictionary in _cross.duplicate():
		if _t < m.at: continue
		_cross.erase(m)
		var q: PedBody = m.q
		if randf() > 0.7 or not q.is_simulated(): continue
		if _stop(q, 2.4, FIST, Vector2(Game.player.x, Game.player.y)): Bus.heard.emit("hey", q.x + q.ox, q.y + q.oy, q.h + 1.4)
	_think -= dt
	if _think > 0.0: return
	_think = 0.5
	held = held.filter(func(m: Dictionary) -> bool: return m.until > _t and m.q.is_simulated() and m.q.is_stopped())
	scenes = scenes.filter(func(s: Dictionary) -> bool: return s.until > _t)
	if held.size() >= MOST or Cinema.on: return
	var p := Game.player
	var free: Array[PedBody] = []
	for q: PedBody in Game.traffic.peds_near(p.x, p.y, FAR):
		if q.ride == 0 and q.state in [0, 4] and q.aim == 0 and not q.is_stopped() and not q.is_limp() and absf(q.h - p.h) < 6.0: free.append(q)
	_gather(free)
	if randf() < 0.30: _chat(free)
	if randf() < 0.35: _window(free)

## A horn. Whoever is in the way hurries out of it, others turn their heads; after the third time some
## have an opinion.
func honked(at: Vector2, h: float, yaw: float, wide: float) -> void:
	if not _can or not Game.traffic or Cinema.on or Game.session and not Game.session.host: return
	_horn = _horn.filter(func(t: float) -> bool: return _t - t < 8.0 and t <= _t)
	_horn.append(_t)
	var fed_up := _horn.size() >= 3
	var u := Vector2.from_angle(yaw)
	var said := false
	for q: PedBody in Game.traffic.peds_near(at.x, at.y, 26.0):
		if absf(q.h - h) > 3.0 or q.is_limp(): continue
		var d := Vector2(q.x + q.ox, q.y + q.oy) - at
		var ahead := d.dot(u)
		if ahead > 0.0 and ahead < 26.0 and absf(d.cross(u)) < wide / 2.0 + 1.3 and q.state in [0, 2]:
			# From where the car is, and nobody else: the fright reaches less than a metre.
			Game.traffic.scare(q.x - u.x * 0.3, q.y - u.y * 0.3, 0.7, 3.0)
		elif d.length() < 18.0 and q.ride == 0 and q.aim == 0 and not q.is_stopped() and held.size() < MOST and randf() < 0.55:
			var angry := fed_up and randf() < 0.5
			if _stop(q, randf_range(1.6, 2.6) if angry else randf_range(0.8, 1.7), FIST if angry else 0, at) and angry and not said:
				said = true; Bus.heard.emit("hey", q.x + q.ox, q.y + q.oy, q.h + 1.4)

func _stop(q: PedBody, secs: float, aim: int, at: Vector2, with: PedBody = null) -> bool:
	if not q.stop_for(secs, aim, (at - Vector2(q.x + q.ox, q.y + q.oy)).angle()): return false
	held.append({ "q": q, "until": _t + secs, "with": with })
	return true
## People stand and film, some point.
func _gather(free: Array[PedBody]) -> void:
	for s in scenes:
		if _t < s.from or s.n >= 6: continue
		for q in free:
			var d := Vector2(q.x, q.y).distance_to(s.at)
			if d < 5.0 or d > 24.0 or randf() > 0.25 or not Game.map.nav_clear(q.x, q.y, s.at.x, s.at.y): continue
			if _stop(q, randf_range(5.0, 11.0), FILMS if randf() < 0.65 else POINTS, s.at): s.n += 1
			if s.n >= 6: break
## Two who pass each other know each other.
func _chat(free: Array[PedBody]) -> void:
	for i in free.size():
		var a := free[i]
		if a.state != 0 or a.is_santa(): continue
		for j in range(i + 1, free.size()):
			var b := free[j]
			var way := Vector2(b.x + b.ox - a.x - a.ox, b.y + b.oy - a.y - a.oy)
			if b.state != 0 or way.length() > 2.4 or absf(a.h - b.h) > 0.4: continue
			var secs := randf_range(9.0, 20.0)
			var near := 1.0 * Game.size
			if way.length() < near:
				var push := (way.normalized() if way.length() > 0.05 else Vector2.from_angle(a.yaw).orthogonal()) * (near - way.length()) / 2.0
				a.ox -= push.x; a.oy -= push.y; b.ox += push.x; b.oy += push.y
			if _stop(a, secs, TALKS, Vector2(b.x + b.ox, b.y + b.oy), b): _stop(b, secs, TALKS, Vector2(a.x + a.ox, a.y + a.oy), a)
			return
## A shop has something in its window.
func _window(free: Array[PedBody]) -> void:
	if Game.world.shops == null or free.is_empty(): return
	for n in 6:
		var q: PedBody = free[randi() % free.size()]
		if q.state != 0: continue
		for it: Dictionary in Game.world.shops.list:
			if absf(it.x - q.x) > 4.0 or absf(it.y - q.y) > 4.0 or (q.x - it.x) * it.nx + (q.y - it.y) * it.ny < 0.8: continue
			_stop(q, randf_range(5.0, 12.0), 0, Vector2(it.x, it.y))
			return

## In the frost one sees who breathes. Smokers one sees all year.
func _breath(dt: float) -> void:
	_breathe -= dt
	if _breathe > 0.0 or Game.below.on() or Game.indoors.on(): return
	_breathe = 0.2
	var cold := clampf((5.0 - Game.world.air()) / 8.0, 0.0, 1.0)
	var p := Game.player
	if cold > 0.0 and p.mode == PlayerBody.FOOT and not p.swim and fmod(_t, 2.2 if p.speed() > 3.0 else 3.4) < 0.2: _puff(p.x, p.y, p.h, p.yaw, cold, 1.0)
	var n := 0
	for q: PedBody in Game.traffic.peds_near(p.x, p.y, 26.0):
		var smokes: bool = _can and q.errand() == 2
		if q.ride or n >= 5 or not (smokes and randf() < 0.035 or cold > 0.0 and fmod(_t + absi(q.id) % 34 * 0.1, 3.4) < 0.2): continue
		n += 1
		_puff(q.x + q.ox, q.y + q.oy, q.h, q.yaw, 1.2 if smokes else cold, q.size)
func _puff(x: float, y: float, h: float, yaw: float, much: float, size: float) -> void:
	var u := Vector2.from_angle(yaw)
	Game.fx.breath(x + u.x * 0.2 * size, y + u.y * 0.2 * size, h + 1.6 * size, Vector3(u.x * 0.5, u.y * 0.5, 0.12), much, size)
