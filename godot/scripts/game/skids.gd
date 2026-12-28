class_name Skids
extends MultiMeshInstance3D
## On grass see Ruts. Black marks where tyres let go: the player's when the car slides or the handbrake is on, those of the police when
## they stand on theirs. A strip is written once and fades in the shader; the oldest makes room for the newest.

const LIFE := 75.0                 # s, as in skid.gdshader
const STEP := 0.35                 # m per strip
const NEAR := 70.0                 # m: how far others leave marks

var _mm := MultiMesh.new()
var _mat: ShaderMaterial
var _next := 0
var _clock := 0.0
var _wheels := {}                  # who -> { at: Vector3 (x, y, h), k, way, t }
var _pace := {}                    # police car -> its speed a frame ago
var laid := 0

func _ready() -> void:
	_mat = Materials.shader("skid", { "noise": load("res://assets/textures/noise.png"), "life": LIFE })
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.use_custom_data = true
	_mm.mesh = World.flat_quad(); _mm.instance_count = 700 if Settings.light else 2400
	multimesh = _mm; material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	clear()
func clear() -> void:
	_wheels.clear(); _pace.clear(); _next = 0; laid = 0
	_mm.visible_instance_count = 0; visible = false

## One wheel at (x, y), pressed on the road with k (0: it rolls).
func wheel(who: Variant, x: float, y: float, h: float, wide: float, k: float) -> void:
	var w: Dictionary = _wheels.get(who, {})
	if k < 0.05:
		if w: _wheels.erase(who)
		return
	var g := Game.map.height(x, y, h, 1.0)
	if is_nan(g) or Game.map.wet(x, y) == 1 or Game.map.lawn(x, y) > 0.3: _wheels.erase(who); return
	var at := Vector3(x, y, g)
	# A mark swells from nothing. After a leap it begins anew.
	if w.is_empty() or w.at.distance_to(at) > 5.0: _wheels[who] = { "at": at, "k": 0.0, "way": randf() * 40.0, "t": Game.now }; return
	w.t = Game.now
	var l: float = w.at.distance_to(at)
	if l < STEP: return
	var a := World.to_godot(w.at.x, w.at.y, w.at.z + 0.015)
	var b := World.to_godot(x, y, g + 0.015)
	var u := (b - a) / l
	var side := u.cross(Vector3.UP).normalized() * wide
	if side.length() > 0.01:
		_mm.set_instance_transform(_next, Transform3D(Basis((b - a) * 1.03, side.cross(u).normalized(), side), (a + b) / 2.0))
		_mm.set_instance_color(_next, Color(w.k, k, 0.0, 1.0))
		_mm.set_instance_custom_data(_next, Color(_clock, l, w.way, 0.0))
		_next = (_next + 1) % _mm.instance_count; laid += 1
		_mm.visible_instance_count = mini(laid, _mm.instance_count); visible = true
	w.at = at; w.k = k; w.way = fmod(w.way + l, 64.0)

## front, back: how much the wheels of the axles slip.
func car(c: CarBody, front: float, back: float) -> void:
	var u := Vector2.from_angle(c.yaw)
	var side := u.orthogonal()
	var at := Vector2(c.x, c.y)
	if c.is_two_wheeled(): wheel([c, 0], at.x - u.x * 0.3 * c.L, at.y - u.y * 0.3 * c.L, c.h, 0.11 * Game.size, back); return
	var wide := (0.36 if c.type in ["bus", "truck"] else 0.25) * Game.size
	for i in 4:
		var q := at + u * (0.3 if i < 2 else -0.3) * c.L + side * (c.W / 2.0 - 0.17 * Game.size) * (1.0 if i % 2 else -1.0)
		wheel([c, i], q.x, q.y, c.h, wide, front if i < 2 else back)

## The player's: sideways from 1.5 m/s on, all four on the brake at speed, the rear when pulling away.
func player(p: PlayerBody, keys: Intent, spin: float) -> void:
	var c := p.car
	if c == null or c.wreck or c.type in ["bicycle", "scooter", "tank", "heli"] or Boats.is_boat(c.type): return
	var hold := _hold(p.wet)
	if p.aloft or p.speed() < 0.4: hold = 0.0
	var v := p.speed()
	var lat := absf(-p.vx * sin(p.yaw) + p.vy * cos(p.yaw))
	var brake := smoothstep(15.0, 26.0, v) * 0.6 if keys.down and p.forward_speed() > 3.0 else 0.0
	var back := maxf(clampf((lat - 1.5) / 3.0, 0.0, 1.0), maxf(brake, spin))
	if keys.brake: back = maxf(back, smoothstep(3.0, 9.0, v))
	Game.fx.ruts.tear(c, back)
	car(c, maxf(brake, clampf((lat - 3.5) / 4.0, 0.0, 0.7)) * hold, back * hold)
static func _hold(wet: float) -> float: return (1.0 - 0.75 * wet) * (1.0 - smoothstep(0.03, 0.15, Game.world.weather.cover)) * 0.85

func update(dt: float) -> void:
	_clock += dt
	if visible: _mat.set_shader_parameter("now", _clock)
	if dt <= 0.0: return
	var p := Game.player
	for u in Game.classic.police:
		var c: CarBody = u.car
		if c == null or c.wreck or c.type == "heli" or c == p.car or absf(c.x - p.x) + absf(c.y - p.y) > NEAR: continue
		var a: float = (_pace.get(c, c.v) - c.v) / dt
		_pace[c] = c.v
		Game.fx.ruts.tear(c, smoothstep(6.0, 11.0, a))
		car(c, smoothstep(6.0, 11.0, a) * _hold(p.wet) * 0.8, smoothstep(6.0, 11.0, a) * _hold(p.wet) * 0.8)
	for who: Variant in _wheels.keys(): if Game.now - _wheels[who].t > 1.5 or Game.now < _wheels[who].t: _wheels.erase(who)
	if _pace.size() > 40: _pace.clear()
