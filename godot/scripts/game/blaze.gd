class_name Blaze
## Fire that spreads. Whatever burns (a Molotov, a flamethrower, a wreck) can set light to what is
## near and burns well: grass, bushes, trees, benches and bins, vehicles, and house fronts, which it climbs.
## Paving stops it, rain and snow make it hard, hydrants, fire engines and Brigade put it out.

const MOST := 44                   # places on fire at a time
const LIGHT := 22
const TOTAL := 150                 # per outbreak: no city burns down
const CELL := 1.5                  # m: what has burnt there does not burn again
const HAZE := Color(0.36, 0.34, 0.31)   # smoke of what is green
const RATE := 0.5                  # tries per second and place
const SEEN := 120.0
const WOODEN: Array[String] = ["prop:bench", "prop:picnic_table", "prop:bin", "prop:wheelie_bins", "prop:pallets", "prop:crates", "prop:food_stand", "prop:food_cart", "prop:dumpster", "prop:planter"]

class Spot:
	var x: float
	var y: float
	var h: float
	var t := 0.0
	var life := 15.0
	var left := 1.0                # 0: put out
	var size := 0.8
	var wall := Vector2.ZERO       # where the wall is, for a fire on a front
	var tree := {}

var spots: Array[Spot] = []
var since := 0.0                   # seconds that something has been burning
var _done := {}                    # Vector2i -> burnt
var _walls := {}                   # Vector3i -> burnt
var _count := 0
var _tick := 0.0
var _turn := 0
var _scare := 0.0
var _props := {}                   # Vector2i(2 m) -> h
var _props_at := -99.0

static func _cell(x: float, y: float) -> Vector2i: return Vector2i(floori(x / CELL), floori(y / CELL))
## 0 soaked .. 1 dry.
static func dry() -> float:
	var w := Game.world.weather
	return clampf(1.0 - 0.9 * w.rain - 0.45 * w.wet - 0.7 * w.cover - 0.4 * w.snow, 0.0, 1.0)
## How well a place burns.
func fuel(x: float, y: float) -> float:
	if Game.map.wet(x, y) == 1: return 0.0
	var f := 0.55 if Game.map.lawn(x, y) > 0.15 else 0.0
	if f > 0.0 and Game.world.herbs and not Game.world.herbs.near(x, y, 1.3, true).is_empty(): f = 0.95
	if _wood(x, y): f = maxf(f, 0.8)
	return f
func _wood(x: float, y: float) -> bool:
	if Game.now - _props_at > 25.0:
		_props_at = Game.now; _props.clear()
		for q: Dictionary in Game.map.props(): if q.kind in WOODEN: _props[Vector2i(floori(q.x / 2.0), floori(q.y / 2.0))] = true
	return _props.has(Vector2i(floori(x / 2.0), floori(y / 2.0)))

## Sets light to a place, if it burns at all. sure: something hot enough landed there.
func catch_fire(x: float, y: float, h: float, sure := false) -> bool:
	if spots.size() >= (LIGHT if Settings.light else MOST) or _count >= TOTAL: return false
	var c := _cell(x, y)
	if _done.has(c): return false
	var f := fuel(x, y) * dry()
	if f <= 0.0 or not sure and randf() > f: return false
	var g := Game.map.height(x, y, h, 1.2)
	if is_nan(g) or absf(g - h) > 2.0 or Game.map.shot_blocked(x, y, g): return false
	_done[c] = true
	var s := Spot.new()
	s.x = x; s.y = y; s.h = g
	s.life = randf_range(11.0, 18.0) + (14.0 if f > 0.6 else 0.0)
	s.size = 0.65 + 0.7 * f
	_start(s)
	return true
func _start(s: Spot) -> void:
	spots.append(s); _count += 1
	if s.wall != Vector2.ZERO: return
	Game.fx.particles.add(Particles.BURN, Vector3(s.x, s.y, s.h + 0.04), Vector3.ZERO, Vector2(0.5, 1.5), 90.0, Color(0.012, 0.011, 0.01, 0.8), 1.0, 0.0, 0.04, 0.3)
	# A tree above it goes up as a whole.
	if s.tree.is_empty() and Game.world.plants:
		var q := Game.world.plants.tree_at(s.x, s.y, 1.6)
		if q and not Game.world.plants.is_burnt(q): s.tree = q; s.life = maxf(s.life, 26.0)
## From something hot at a place: one try to set light to its surroundings.
func spread(x: float, y: float, h: float, r: float, from: Spot = null) -> void:
	var clock := Game.world.clock
	var wind := Vector2.from_angle(sin(clock * 0.011) * 2.5 + clock * 0.004)
	var dir := Vector2.from_angle(randf() * TAU)
	if randf() < 0.35: dir = (dir + wind).normalized()
	var at := Vector2(x, y) + dir * randf_range(r + 0.6, r + 1.9)
	if from and from.wall != Vector2.ZERO: _climb(from); return
	if Game.map.shot_blocked(at.x, at.y, h): _front(x, y, h, dir, r + 2.2)
	else: catch_fire(at.x, at.y, h)
## Is there a house in this direction? Then its front may catch fire.
func _front(x: float, y: float, h: float, dir: Vector2, reach: float) -> void:
	if randf() > 0.3 * dry(): return
	for i in range(1, ceili(reach / 0.3) + 1):
		var q := Vector2(x, y) + dir * i * 0.3
		if not Game.map.shot_blocked(q.x, q.y, h): continue
		if Game.map.shot_blocked(q.x + dir.x * 0.4, q.y + dir.y * 0.4, h + 3.0): _wall_fire(q - dir * 0.45, h + 1.2, dir)
		return
func _wall_fire(at: Vector2, h: float, dir: Vector2) -> bool:
	if spots.size() >= (LIGHT if Settings.light else MOST) or _count >= TOTAL: return false
	var k := Vector3i(floori(at.x / 2.0), floori(at.y / 2.0), floori(h / 2.4))
	if _walls.has(k): return false
	_walls[k] = true
	var s := Spot.new()
	s.x = at.x; s.y = at.y; s.h = h; s.wall = dir; s.life = randf_range(22.0, 36.0); s.size = 0.9
	_start(s)
	return true
func _climb(s: Spot) -> void:
	if randf() > 0.55 * dry(): return
	var up := randf() < 0.6
	var at := Vector2(s.x, s.y) + (Vector2.ZERO if up else s.wall.orthogonal() * (2.4 if randf() < 0.5 else -2.4))
	var h := s.h + (2.9 if up else 0.0)
	var q := at + s.wall * 0.9
	if Game.map.shot_blocked(q.x, q.y, h) and not Game.map.shot_blocked(at.x, at.y, h): _wall_fire(at, h, s.wall)
## An explosion throws fire about.
func burst(x: float, y: float, h: float, r: float) -> void:
	for i in 7:
		var q := Vector2(x, y) + Vector2.from_angle(randf() * TAU) * randf_range(0.5, r)
		catch_fire(q.x, q.y, h)

func update(dt: float) -> void:
	var k := Game.classic
	var p := Game.player
	since = since + dt if burning_now() else 0.0
	_tick -= dt; _scare -= dt
	var tick := _tick <= 0.0
	if tick:
		_tick = 0.25; _turn += 1
		for f: Dictionary in Game.weapons.fires: if randf() < 0.5: spread(f.x, f.y, f.h, f.r * 0.6)
		for c: CarBody in k.burning + k.smoking:
			if c.smoke > 9.0 or c.burn > 0.0: if randf() < 0.22: spread(c.x, c.y, c.h, c.W * 0.7)
	if spots.is_empty():
		if _count and since <= 0.0: _count = 0
		Game.sound.crackle(Vector3.ZERO, 0.0)
		return
	var me := Vector2(p.x, p.y)
	var seen: Array[Spot] = []
	var near: Spot = null
	var least := INF
	for s: Spot in spots.duplicate():
		s.t += dt
		s.left = minf(1.0, s.left + dt * 0.03)
		if s.t > s.life: _out(s, true); continue
		var d := me.distance_to(Vector2(s.x, s.y))
		if d < SEEN: seen.append(s)
		if d < least: least = d; near = s
	# The particles are shared out: many places burn with fewer flames each.
	var share := minf(1.0, 9.0 / maxf(1.0, seen.size()))
	for s in seen:
		var full := clampf(minf(s.t / 1.5, (s.life - s.t) / 4.0), 0.1, 1.0) * (0.3 + 0.7 * s.left)
		var z := s.h + (0.1 if s.wall == Vector2.ZERO else 0.0)
		var house := s.wall != Vector2.ZERO
		Game.fx.fire(s.x, s.y, z, s.size * (0.7 + 0.3 * full), full * (1.0 if share >= 1.0 else 1.15), dt * share, Effects.SOOT if house else HAZE, 0.5 if house else 0.22)
		if s.tree: Game.fx.fire(s.tree.x, s.tree.y, s.tree.h + s.tree.H * randf_range(0.4, 0.85), s.tree.R * 0.75, 1.6 * full, dt * maxf(share, 0.5), HAZE, 0.3)
	Game.sound.crackle(Vector3(near.x, near.y, near.h) if near else Vector3.ZERO, clampf(0.35 + seen.size() * 0.06, 0.0, 1.0) if near else 0.0)
	if p.mode == PlayerBody.FOOT: for s in seen: if absf(s.h - p.h) < 1.6 and me.distance_to(Vector2(s.x, s.y)) < 0.6 + s.size * 0.6: k.hurt_player(11.0 * dt); break
	if tick:
		for i in spots.size():
			if i >= spots.size(): break
			var s := spots[i]
			if s.t > 2.0 and randf() < RATE * 0.25 * s.left: spread(s.x, s.y, s.h, 0.0, s)
			if s.t > 1.5 and s.wall == Vector2.ZERO and not s.has_meta("charred"):
				s.set_meta("charred", true)
				if Game.world.herbs: for q in Game.world.herbs.near(s.x, s.y, CELL * 0.95): Game.world.herbs.burn(q)
			if (i + _turn) % 4 == 0: _harm(s)
	if _scare <= 0.0 and Game.traffic:
		_scare = 1.2
		for i in range(_turn % 3, seen.size(), 3): Game.traffic.scare(seen[i].x, seen[i].y, 8.0, 3.0)
## Once a second: vehicles beside it get hot, people in it catch fire.
func _harm(s: Spot) -> void:
	if s.wall != Vector2.ZERO: return
	for c in Game.boxes_near(s.x, s.y, 6.0, null):
		if c.wreck or c.solid_only or absf(c.h - s.h) > 2.0 or c.distance_to_point(s.x, s.y) > 0.7: continue
		Game.classic.damage(c, 11.0, "self" if c == Game.player.car else "fire")
	if Game.traffic == null: return
	for q: PedBody in Game.traffic.peds_near(s.x, s.y, 1.0):
		if absf(q.h - s.h) < 1.5 and Vector2(q.x - s.x, q.y - s.y).length() < 0.9: Game.classic.knockdown(q, s.x, s.y, false, 0.3, 1.0, true); return
func _out(s: Spot, burnt: bool) -> void:
	spots.erase(s)
	if s.tree and (burnt or s.t > 9.0): Game.world.plants.char_tree(s.tree)
	if burnt: Game.fx.smoke(s.x, s.y, s.h + 0.3, 0.9, 4.0, HAZE, 0.3)

## Something burns that a fire brigade would come for.
func burning_now() -> bool: return spots.size() >= 3 or not Game.classic.burning.is_empty() or Game.classic.smoking.any(func(c: CarBody) -> bool: return c.smoke > 10.0)
## What there is to put out: Vector3 x, y, h.
func targets() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in spots: out.append(Vector3(s.x, s.y, s.h))
	for f: Dictionary in Game.weapons.fires: out.append(Vector3(f.x, f.y, f.h))
	for c: CarBody in Game.classic.burning + Game.classic.smoking: if not c.wreck or c.smoke > 8.0: out.append(Vector3(c.x, c.y, c.h + 0.5))
	return out
## Water within r of a place (on a front as high as the jet is wide: they aim up). force 1: a fire hose.
func wet(x: float, y: float, r: float, dt: float, force := 1.0) -> void:
	var at := Vector2(x, y)
	for s: Spot in spots.duplicate():
		if at.distance_to(Vector2(s.x, s.y)) > r + s.size * 0.5: continue
		s.left -= dt * 0.6 * force
		if randf() < dt * 9.0: Game.fx.smoke(s.x, s.y, s.h + 0.4, 0.8, 1.6, Effects.STEAM, 0.25)
		if s.left <= 0.0: _done[_cell(s.x, s.y)] = true; _out(s, false)
	for f: Dictionary in Game.weapons.fires: if at.distance_to(Vector2(f.x, f.y)) < r + 1.0: f.t -= dt * 5.0 * force
	for c: CarBody in Game.classic.burning.duplicate(): if not c.wreck and at.distance_to(Vector2(c.x, c.y)) < r + 2.0: Game.classic.douse(c)
	for c: CarBody in Game.classic.smoking: if c.smoke > 6.0 and at.distance_to(Vector2(c.x, c.y)) < r + 2.0: c.smoke = maxf(6.0, c.smoke - dt * 9.0 * force)
func clear() -> void:
	spots.clear(); _done.clear(); _walls.clear(); _count = 0; since = 0.0
	Game.sound.crackle(Vector3.ZERO, 0.0)
