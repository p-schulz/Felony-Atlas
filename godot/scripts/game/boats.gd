class_name Boats
extends Node3D
## Boats at the shores of larger waters, their wake, and everything that sinks. PlayerBody._drive moves
## the player's.

const SPEED_COLORS: Array[int] = [0xb3202a, 0x1f4f8c, 0xe0a21a, 0x1d1f22, 0x2f8f8a, 0xd8662a]
const ROW_COLORS: Array[int] = [0x2f6b45, 0x8c2f22, 0xd8d2c4, 0x2c5a86, 0xc8982e]
const LEAST := { "rowboat": Vector2(400, 4), "speedboat": Vector2(2500, 8) }      # m² of water, m from the middle to the shore
const PER := 1600.0                # m² of water for each boat
const MOST := 12
const GAP := 16.0                  # m between two
const WAKE := 3.6                  # s until it is gone

var landing := Vector2.INF         # the shore nearest to the player's boat: the police wait there
var _shore: PackedVector3Array = []
var _views := {}                   # CarBody -> BoatModel
var _trail: Array[Dictionary] = [] # { at, side, t, s, w }, newest last
var _mesh := ImmediateMesh.new()
var _wake := MeshInstance3D.new()
var _lamp := SpotLight3D.new()
var _look := 0.0
var _id := 1

static func is_boat(type: String) -> bool: return type in ["speedboat", "rowboat"]
func _ready() -> void:
	_wake.mesh = _mesh; _wake.material_override = Materials.shader("wake", { "noise": load("res://assets/textures/noise.png") })
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wake)
	_lamp.visible = false; _lamp.spot_angle = 30.0; _lamp.spot_range = 40.0; _lamp.spot_attenuation = 0.5; _lamp.light_color = Color("fff2d8")
	add_child(_lamp)
func clear() -> void:
	for c: CarBody in _views: _views[c].queue_free()
	_views.clear(); _trail.clear(); _mesh.clear_surfaces(); _shore.clear(); landing = Vector2.INF
	_lamp.visible = false

# ---------- moorings ----------
## The same boats at the same places every time.
func setup() -> void:
	clear()
	var stop := Time.get_ticks_msec() + 600
	var all: Array[Vector2] = []
	for lake: Dictionary in Game.map.lakes(LEAST.rowboat.x):
		if lake.wide < LEAST.rowboat.y: continue
		_shore.append_array(lake.shore)
		var fast: bool = lake.area >= LEAST.speedboat.x and lake.wide >= LEAST.speedboat.y
		var want := clampi(ceili(lake.area / PER), 1, 6)
		var spots: Array = Array(lake.shore)
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return hash([roundi(a.x), roundi(a.y)]) < hash([roundi(b.x), roundi(b.y)]))
		var n := 0
		var tries := 0
		for q: Vector3 in spots:
			if n >= want or all.size() >= MOST or Time.get_ticks_msec() > stop: break
			var at := Vector2(q.x, q.y)
			if all.any(func(o: Vector2) -> bool: return o.distance_to(at) < GAP): continue
			var type := "speedboat" if fast and n % 2 == 0 else "rowboat"
			var place := _berth(q, type)
			if place == Vector3.INF or not Game.map.nav_free(q.x, q.y): continue
			tries += 1
			if tries > 12: break
			if not _by_street(q): continue      # an island, a fenced pond
			var c := spawn(type, place)
			Game.save.track(c)
			all.append(at); n += 1
static func _by_street(q: Vector3) -> bool:
	for r: float in [30.0, 70.0, 140.0]:
		var i := Game.map.near_lane(q.x, q.y, r, false)
		if i < 0: continue
		var l := Game.map.lane(i)
		return not Game.map.nav_path(q.x, q.y, l.x, l.y).is_empty()
	return true          # a remote beach
## Alongside the bank, close enough to step in: x, y, yaw, or INF.
static func _berth(q: Vector3, type: String) -> Vector3:
	var d: Array = Game.VEHICLES[type]
	var l: float = d[1] * Game.size
	var w: float = d[2] * Game.size
	var out := Vector2.from_angle(q.z)
	var yaw := wrapf(q.z + (PI / 2 if hash(roundi(q.x)) % 2 else -PI / 2), -PI, PI)
	for gap: float in [0.5, 0.8, 1.1, 1.4]:
		var at := Vector2(q.x, q.y) + out * (w / 2.0 + gap)
		if Game.map.afloat(at.x, at.y, yaw, l + 0.3, w + 0.2, 2.0): return Vector3(at.x, at.y, yaw)
	return Vector3.INF
func spawn(type: String, at: Vector3) -> CarBody:
	var colors := SPEED_COLORS if type == "speedboat" else ROW_COLORS
	var c := Game.new_car(type, at.x, at.y, Game.map.water_level(), at.z, colors[hash([roundi(at.x), roundi(at.y)]) % colors.size()], -7700 - _id); _id += 1
	c.lights_off = true; c.curb = true
	Game.parked.add(c)
	return c
## Dry land next to a boat to step out to, nearest first; INF: none.
static func ashore(c: CarBody) -> Vector3:
	var u := Vector2.from_angle(c.yaw)
	for d: float in [0.5, 0.9, 1.3, 1.7, 2.1, 2.5]:
		for i in 24:
			var a := i * TAU / 24.0
			var q := Vector2(clampf(cos(a) * 9.0, -c.L / 2, c.L / 2), clampf(sin(a) * 9.0, -c.W / 2, c.W / 2)) + Vector2(cos(a), sin(a)) * d
			var at := Vector2(c.x, c.y) + u * q.x + u.orthogonal() * -q.y
			if Game.map.wet(at.x, at.y): continue
			var h := Game.map.height(at.x, at.y, c.h, 1.0)
			if is_nan(h) or absf(h - c.h) > 1.0 or Game.map.blocked(at.x, at.y, h): continue
			return Vector3(at.x, at.y, h)
	return Vector3.INF

# ---------- frame ----------
func aboard() -> bool: return Game.player.car != null and is_boat(Game.player.car.type)
func at_sea() -> bool: return aboard() or Game.player.swim
func update(dt: float) -> void:
	var p := Game.player
	_look -= dt
	if not at_sea(): landing = Vector2.INF
	elif _look <= 0.0:
		_look = 0.5
		var best := INF
		for q in _shore:
			var d := (q.x - p.x) * (q.x - p.x) + (q.y - p.y) * (q.y - p.y)
			if d < best: best = d; landing = Vector2(q.x, q.y)
	# Wrecks on the water go under once they have burnt for a while.
	for i in range(Game.parked.size() - 1, -1, -1):
		var c := Game.parked.at(i)
		if not c.wreck or c.h > 0.6 or c.smoke > Classic.WRECK_BURNS - 6.0 or not Game.map.wet(c.x, c.y): continue
		c.place(c.x, c.y, c.h - dt * 0.22, c.yaw, lerpf(c.pitch, 0.35 if is_boat(c.type) else -0.2, dt * 0.4))
		if randf() < dt * 6.0: Game.fx.bubbles(c.x, c.y, c.L * 0.4)
		if c.h < -c.H - 0.4: Game.parked.erase(c); Game.classic.smoking.erase(c)
func draw(dt: float) -> void:
	var p := Game.player
	var now := {}
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if is_boat(c.type): now[c] = true
	if aboard(): now[p.car] = true
	for c: CarBody in _views.keys(): if not now.has(c): _views[c].queue_free(); _views.erase(c)
	for c: CarBody in now:
		if not _views.has(c): _views[c] = BoatModel.new(c.type); add_child(_views[c])
		_views[c].show_at(c, c == p.car, p.steer if c == p.car else 0.0)
	_lamp.visible = aboard() and Game.world.night > 0.15 and not Game.world.semantic and not p.car.wreck
	if _lamp.visible:
		var at := World.to_godot(p.x + cos(p.yaw) * p.car.L * 0.45, p.y + sin(p.yaw) * p.car.L * 0.45, p.h + 1.1)
		_lamp.look_at_from_position(at, at + Vector3(cos(p.yaw), -0.14, -sin(p.yaw)))
		_lamp.light_energy = 14.0 * Game.world.night / PI
	_trace(dt)
## The wake: where the stern was, widening with age. Spray at the bow, drops from the oars.
func _trace(dt: float) -> void:
	var p := Game.player
	for q in _trail: q.t += dt
	while _trail and _trail[0].t > WAKE: _trail.pop_front()
	if aboard() and not p.car.wreck:
		var c := p.car
		var u := Vector2.from_angle(p.yaw)
		var v := p.speed()
		var stern := Vector2(p.x, p.y) - u * c.L * 0.42
		var rows := c.type == "rowboat"
		if v > 0.6 and (_trail.is_empty() or stern.distance_to(_trail[-1].at) > 0.45):
			var gone: bool = _trail.size() > 0 and stern.distance_to(_trail[-1].at) > 6.0
			if gone: _trail.clear()
			_trail.append({ "at": stern, "side": u.orthogonal(), "t": 0.0, "s": clampf(v / 9.0, 0.0, 1.0) if not rows else 0.22, "w": c.W * 0.4 })
		if not rows and v > 4.0:
			var bow := Vector2(p.x, p.y) + u * c.L * (0.32 - 0.012 * v)
			var hard := clampf((v - 4.0) / 14.0, 0.0, 1.0) * (1.0 + absf(p.steer))
			for s: float in [-1.0, 1.0]:
				var at := bow + u.orthogonal() * s * c.W * 0.45
				Game.fx.spray(at.x, at.y, p.h + 0.05, Vector3(p.vx * 0.55 + u.orthogonal().x * s * v * 0.28, p.vy * 0.55 + u.orthogonal().y * s * v * 0.28, 1.0 + v * 0.1), dt * 70.0 * hard)
			Game.fx.spray(stern.x, stern.y, p.h, Vector3(p.vx * 0.25, p.vy * 0.25, 1.6), dt * 45.0 * hard)
		if rows and sin(c.gait) > 0.0 and v > 0.2 and randf() < dt * 9.0:
			for s: float in [-1.0, 1.0]:
				var at := Vector2(p.x, p.y) + u.orthogonal() * s * 2.4 * Game.size - u * 0.3
				Game.fx.spray(at.x, at.y, p.h, Vector3(-u.x, -u.y, 0.8) * 0.7, 2.0); Game.fx.bubbles(at.x, at.y, 0.2)
	_mesh.clear_surfaces()
	if _trail.size() < 2: return
	var y := Game.map.water_level() + 0.035
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _trail.size() - 1:
		var a := _trail[i]
		var b := _trail[i + 1]
		var pts: Array[Array] = []
		for q in [a, b]:
			var w: float = q.w + q.t * lerpf(0.5, 1.5, q.s)
			for s: float in [-1.0, 1.0]: pts.append([q.at + q.side * s * w, Vector2(s, q.t / WAKE), q.s])
		for k: int in [0, 1, 2, 1, 3, 2]:
			_mesh.surface_set_color(Color(1, 1, 1, pts[k][2])); _mesh.surface_set_uv(pts[k][1]); _mesh.surface_add_vertex(World.to_godot(pts[k][0].x, pts[k][0].y, y))
	_mesh.surface_end()
