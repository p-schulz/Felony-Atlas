class_name Ruts
extends MultiMeshInstance3D
## Tyre tracks on grass: pressed flat when it is dry, mud when it is wet or the wheels spin. What sticks to the
## wheels comes off on the road, for a few metres. In snow SnowTracks does it. A strip is written once and fades in
## the shader; the oldest makes room for the newest.

const STEP := 0.6                  # m per strip
const NEAR := 60.0                 # m: how far others leave tracks
const TURF := 300.0                # s: grass gets up again
const PRINT := 110.0               # s: mud on the road

var _mm := MultiMesh.new()
var _mat: ShaderMaterial
var _next := 0
var _clock := 0.0
var _seen := {}                    # [car, wheel] -> { at: Vector3 (x, y, h), k, mud, load, way, t }
var _tear := {}                    # car -> how much its wheels slip, see Skids
var _others := 0.0
var laid := 0
var prints := 0                    # of these, on the road

func _ready() -> void:
	_mat = Materials.shader("rut", { "noise": load("res://assets/textures/noise.png") })
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.use_custom_data = true
	_mm.mesh = World.flat_quad(); _mm.instance_count = 1600 if Settings.light else 5000
	multimesh = _mm; material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	clear()
func clear() -> void:
	_seen.clear(); _tear.clear(); _next = 0; laid = 0; prints = 0
	_mm.visible_instance_count = 0; visible = false

func tear(c: CarBody, k: float) -> void: _tear[c] = k
static func soaked() -> float: return clampf(maxf(Game.world.weather.wet, Game.world.weather.rain * 0.7), 0.0, 1.0)
## Grass at this height, and not a bridge above it or a tunnel below.
static func turf(x: float, y: float, g: float) -> bool:
	if Game.map.lawn(x, y) <= 0.05: return false
	var under := Game.map.height(x, y, g - 2.0, 0.0)
	if not is_nan(under) and under < g - 2.0: return false
	var over := Game.map.height(x, y, g + 7.0, 0.0)
	return is_nan(over) or over < g + 2.0

func wheel(who: Variant, x: float, y: float, h: float, wide: float, slip: float, heavy: float) -> void:
	var w: Dictionary = _seen.get(who, {})
	if w and Vector2(x - w.at.x, y - w.at.y).length_squared() < STEP * STEP: w.t = Game.now; return
	var grass: bool = Game.map.lawn(x, y) > 0.05
	if not grass and (w.is_empty() or w.load <= 0.02): _seen.erase(who); return
	var g := Game.map.height(x, y, h, 1.0)
	if is_nan(g) or absf(g - h) > 0.8 or Game.map.wet(x, y) == 1: _seen.erase(who); return
	grass = grass and turf(x, y, g)
	var at := Vector3(x, y, g)
	if w.is_empty() or w.at.distance_to(at) > 6.0:
		if grass: _seen[who] = { "at": at, "k": 0.0, "mud": 0.0, "load": 0.0, "way": randf() * 40.0, "t": Game.now }
		else: _seen.erase(who)
		return
	var l: float = w.at.distance_to(at)
	var soak := soaked()
	var k := 0.0
	var mud := 1.0
	if grass:
		mud = clampf(soak * 0.85 + slip * 0.9 + heavy, 0.0, 1.0)
		k = 0.65 + mud * 0.35
		w.load = minf(w.load + l * 0.12, 0.25 + 0.75 * mud)
	else:
		w.load = maxf(0.0, w.load - l * lerpf(0.075, 0.045, soak))
		k = w.load
	_strip(w, at, l, wide, k, mud, not grass, lerpf(TURF, TURF * 1.6, mud) if grass else PRINT * (1.0 - 0.5 * minf(1.0, Game.world.weather.rain)))
	w.at = at; w.k = k; w.mud = mud; w.way = fmod(w.way + l, 64.0); w.t = Game.now

func _strip(w: Dictionary, at: Vector3, l: float, wide: float, k: float, mud: float, road: bool, life: float) -> void:
	var a := World.to_godot(w.at.x, w.at.y, w.at.z + 0.012)
	var b := World.to_godot(at.x, at.y, at.z + 0.012)
	var u := (b - a) / l
	var side := u.cross(Vector3.UP).normalized() * wide
	if side.length() < 0.01: return
	_mm.set_instance_transform(_next, Transform3D(Basis(b - a, side.cross(u).normalized(), side), (a + b) / 2.0))
	_mm.set_instance_color(_next, Color(w.k, k, mud, 1.0 if road else 0.0))
	_mm.set_instance_custom_data(_next, Color(_clock, l, w.way, life))
	_next = (_next + 1) % _mm.instance_count; laid += 1
	if road: prints += 1
	_mm.visible_instance_count = mini(laid, _mm.instance_count); visible = true

## The rear wheels run in the tracks of the front ones: two strips are enough.
func car(c: CarBody) -> void:
	if c.type in ["heli", "speedboat", "rowboat"] or c.rail or c.solid_only: return
	var u := Vector2.from_angle(c.yaw)
	var at := Vector2(c.x, c.y) - u * 0.3 * c.L
	var slip: float = _tear.get(c, 0.0)
	if c.is_two_wheeled(): wheel([c, 0], at.x, at.y, c.h, (0.14 if c.type == "motorcycle" else 0.09) * Game.size, slip, 0.0); return
	var tank := c.type == "tank"
	var big := c.type in ["bus", "truck"]
	var off := u.orthogonal() * (c.W / 2.0 - (0.4 if tank else 0.17) * Game.size)
	for i in 2:
		var q := at + off * (1.0 if i else -1.0)
		wheel([c, i], q.x, q.y, c.h, (0.62 if tank else 0.4 if big else 0.27) * Game.size, slip, 0.75 if tank else 0.25 if big else 0.0)

func update(dt: float) -> void:
	_clock += dt
	if visible: _mat.set_shader_parameter("now", _clock)
	if dt <= 0.0: return
	var p := Game.player
	if Game.world.weather.cover > 0.12 or Game.world.below or p == null: _seen.clear(); return
	if p.mode == PlayerBody.CAR and p.car and not p.car.wreck and not p.aloft: car(p.car)
	_others += dt
	if _others < 0.05: return
	_others = 0.0
	for c: CarBody in Game.boxes_near(p.x, p.y, NEAR, p.car):
		if absf(c.h - p.h) < 8.0: car(c)
	_tear.clear()
	for who: Array in _seen.keys(): if Game.now - _seen[who].t > 1.5 or Game.now < _seen[who].t: _seen.erase(who)
