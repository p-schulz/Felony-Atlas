class_name Effects
extends Node3D
## Short-lived effects (explosions, smoke, fire, sparks: see Particles; tracers, shells), the target marker, the
## phone booth and poles that were knocked over. Port of web/src/play/fx.js and the pole code
## of web/src/play/main.js.

const FALLEN_LIFE := 120.0
const FALLEN_MAX := 80

var marker := Marker.new()
var booth := Booth.new()
var loose := Loose.new()
var fountains := Fountains.new()
var skids := Skids.new()
var ruts := Ruts.new()
var _items: Array[Dictionary] = [] # { node, mat, life, t, fn }
var _fallen: Array[Dictionary] = []
var _ball: SphereMesh
var particles := Particles.new()
var _later: Array[Dictionary] = [] # { t, x, y, h, size }: second bangs of an explosion
var _trails: Array[Dictionary] = []        # scraps that draw smoke behind them: { p, v, t }
var _fires: Array[Vector4] = []    # what burns in this frame: x, y, h, power
var _fire_lights: Array[OmniLight3D] = []
var _blast := OmniLight3D.new()
var _blast_light := 0.0
var _crash_at := 0.0
var _blast_at := Vector3.ZERO

static func additive(tint: Color, strength := 1.0) -> ShaderMaterial:
	var c := tint.srgb_to_linear()
	return Materials.shader("glow", { "tint": Vector3(c.r, c.g, c.b), "strength": strength })
static func _tint(m: ShaderMaterial, tint: Color) -> void:
	var c := tint.srgb_to_linear()
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))

func _ready() -> void:
	_ball = SphereMesh.new()
	_ball.radius = 1.0; _ball.height = 2.0; _ball.radial_segments = 14; _ball.rings = 8
	add_child(marker); add_child(booth); add_child(loose); add_child(particles); add_child(fountains); add_child(skids); add_child(ruts)
	_blast.light_color = Color("ffa040"); _blast.omni_attenuation = 1.6; _blast.visible = false
	add_child(_blast)
	Game.world.lights.extra.append(_blast)
	for i in 4:
		var l := OmniLight3D.new()
		l.light_color = Color("ff8a30"); l.omni_attenuation = 1.4; l.visible = false
		add_child(l); _fire_lights.append(l)

func _add(mesh: Mesh, mat: ShaderMaterial, at: Vector3, life: float, fn: Callable) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh; o.material_override = mat; o.position = at
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	if life > 0.0: _items.append({ "node": o, "mat": mat, "life": life, "t": 0.0, "fn": fn })
	return o
const SOOT := Color(0.02, 0.019, 0.018)
const ASH := Color(0.13, 0.115, 0.1)
const WISP := -1.0  # as heat of smoke: thin, so the ink look, where all smoke is solid, draws it small
const STEAM := Color(0.55, 0.55, 0.56)
const DUST := Color(0.3, 0.26, 0.2)
static func _with(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, a)
static func _around(r := 1.0) -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a), sin(a), 0.0) * r * sqrt(randf())
## A fireball that turns to smoke, sparks, scraps with trails of smoke, a ring of dust, a burn on the ground.
func explosion(x: float, y: float, h: float, size := 1.0) -> void:
	Game.sound.play("explosion", x, y, h, 0.0, 1.1 - 0.15 * size)
	var at := Vector3(x, y, h + 0.9 * size)
	var P := particles
	Game.world.snow_tracks.blast(x, y, 2.6 * size)
	# A short white point, the wave in the air and the one along the ground.
	if Settings.get_value("flashes"): P.add(Particles.FLASH, at, Vector3.ZERO, Vector2(2.2, 4.2) * size, 0.09, Color(2.4, 1.7, 0.95, 0.9))
	P.add(Particles.SHOCK, at, Vector3.ZERO, Vector2(1.0, 7.5) * size, 0.22, Color(1.0, 0.86, 0.66, 0.24))
	P.add(Particles.RING, Vector3(x, y, h + 0.15), Vector3.ZERO, Vector2(1.0, 11.0) * size, 0.55, _with(DUST, 0.5), 1.0, 0.0, 0.15, 1.0)
	P.add(Particles.BURN, Vector3(x, y, h + 0.04), Vector3.ZERO, Vector2(3.4, 3.6) * size, 75.0, Color(0.012, 0.011, 0.01, 0.85), 1.0, 0.0, 0.04, 1.0)
	# The smoke first: it lies behind the fire. A cap that rolls upward, a stem under it, dust along the ground.
	for i in P.many(22.0 * size):
		var d := _around() * 5.5 * size
		P.add(Particles.SMOKE, at + d * 0.12, d + Vector3(0, 0, randf_range(2.0, 6.5) * size), Vector2(0.8, randf_range(2.0, 3.6)) * size, randf_range(2.8, 6.5), _with(SOOT.lerp(ASH, randf() * randf()), randf_range(0.6, 0.9)), 1.7, randf_range(0.4, 1.0), 1.0, 1.0)
	for i in P.many(10.0 * size):
		P.add(Particles.SMOKE, at + _around(0.8 * size), Vector3(0, 0, randf_range(1.0, 5.0) * size), Vector2(0.7, randf_range(1.3, 2.1)) * size, randf_range(2.0, 4.0), _with(SOOT.lerp(ASH, randf_range(0.2, 0.6)), 0.75), 1.5, randf_range(0.4, 0.9), 1.0, 0.8)
	var ground := Color(0.62, 0.66, 0.74) if Game.world.weather.cover > 0.4 else DUST
	for i in P.many(18.0 * size):
		var a := randf() * TAU
		P.add(Particles.SMOKE, Vector3(x, y, h + 0.3), Vector3(cos(a), sin(a), 0.05) * randf_range(8.0, 17.0) * size, Vector2(0.5, 2.0) * size, randf_range(0.9, 2.4), _with(ground, 0.4), 3.0, 0.25, 0.3)
	# Clods thrown up in a fan.
	for i in P.many(16.0 * size):
		var d := _around(5.0) + Vector3(0, 0, randf_range(6.0, 13.0))
		P.add(Particles.SMOKE, Vector3(x, y, h + 0.3), d * sqrt(size), Vector2(0.18, 0.7) * size, randf_range(0.7, 1.3), _with(ground.darkened(0.3), 0.7), 2.4, -3.5, 0.3)
	for i in P.many(30.0 * size):
		var d := _around() * 8.0 * size
		P.add(Particles.FIRE, at + d * 0.06, d + Vector3(0, 0, randf_range(0.0, 11.0) * size), Vector2(0.6, randf_range(1.2, 2.5)) * size, randf_range(0.35, 1.05), Color.WHITE, 3.4, 2.2, 1.0)
	sparks(x, y, h + 0.8, 60.0 * size, 15.0 * sqrt(size))
	# Glowing bits that stay in the air.
	for i in P.many(34.0 * size): P.add(Particles.EMBER, at + _around(1.5 * size), _around(4.0 * size) + Vector3(0, 0, randf_range(2.0, 8.0) * size), Vector2(0.05, 0.03), randf_range(1.5, 4.5), Color.WHITE, 1.6, randf_range(0.3, 1.2), 1.0)
	for i in P.many(20.0 * size):
		var d := _around() * 10.0 + Vector3(0, 0, randf_range(4.0, 11.0))
		P.add(Particles.SCRAP, at, d, Vector2.ONE * randf_range(0.05, 0.16) * size, randf_range(3.0, 9.0), Color(0.03, 0.03, 0.032), 0.0, 0.0, 0.9 * size, 0.6)
		if i % 4 == 0: _trails.append({ "p": at, "v": d, "t": randf_range(0.5, 0.9) })
	_blast_light = maxf(_blast_light, size); _blast_at = World.to_godot(x, y, h + 3.0)
	# Something in it goes off a little later.
	for i in 2: _later.append({ "t": randf_range(0.18, 0.75), "x": x + randf_range(-1.6, 1.6) * size, "y": y + randf_range(-1.6, 1.6) * size, "h": h, "size": size * randf_range(0.35, 0.6) })
func _pop(x: float, y: float, h: float, size: float) -> void:
	var at := Vector3(x, y, h + 0.8)
	particles.add(Particles.FLASH, at, Vector3.ZERO, Vector2(1.8, 3.2) * size, 0.08, Color(1.9, 1.3, 0.7, 0.8))
	for i in particles.many(12.0): particles.add(Particles.FIRE, at, _around(5.0 * size) + Vector3(0, 0, randf_range(1.0, 7.0) * size), Vector2(0.8, 2.2) * size, randf_range(0.35, 0.8), Color.WHITE, 3.0, 1.8, 0.8)
	for i in particles.many(4.0): particles.add(Particles.SMOKE, at, _around(2.0) + Vector3(0, 0, 3.0), Vector2(0.8, 2.6) * size, randf_range(1.5, 3.0), _with(SOOT, 0.7), 2.0, 1.4, 0.8, 0.8)
	sparks(x, y, h + 0.8, 10.0, 8.0)
	_blast_light = maxf(_blast_light, size * 0.6); _blast_at = World.to_godot(x, y, h + 2.0)
## A puff. tint: linear, see SOOT, STEAM, DUST.
func smoke(x: float, y: float, h: float, size := 1.0, life := 2.5, tint := SOOT, opacity := 0.6, v := Vector3.ZERO) -> void:
	for i in maxi(1, particles.many(1.4)):
		particles.add(Particles.SMOKE, Vector3(x, y, h) + _around(0.25 * size), v + _around(0.5) + Vector3(0, 0, 0.5), Vector2(0.5, randf_range(1.5, 2.2)) * size, life * randf_range(0.8, 1.2), _with(tint, opacity * randf_range(0.8, 1.1)), 1.2, randf_range(0.8, 1.5), 1.0)
## What someone breathes out in the cold, or smokes.
func breath(x: float, y: float, h: float, v: Vector3, much: float, size: float) -> void:
	for i in 2: particles.add(Particles.SMOKE, Vector3(x, y, h), v * (0.7 + 0.5 * i), Vector2(0.13, 0.62) * size, randf_range(1.7, 2.4), Color(0.95, 0.97, 1.0, 0.95 * minf(1.0, much)), 1.8, 0.16, 1.5)
## A tongue of fire that rises or flies along v (x, y, h per second).
func flame(x: float, y: float, h: float, size: float, v: Vector3, life: float) -> void:
	for i in maxi(1, particles.many(2.0)):
		particles.add(Particles.FIRE, Vector3(x, y, h) + _around(size), v * randf_range(0.85, 1.1) + _around(0.6), Vector2(1.5, randf_range(2.6, 4.2)) * size, life * randf_range(0.7, 1.2), Color(1, 1, 1, 0.9), 0.6, 0.8, h + 100.0)
## Flying sparks: n of them, v m/s at most.
func sparks(x: float, y: float, h: float, n: float, v: float, dir := Vector2.ZERO) -> void:
	for i in particles.many(n):
		var d := _around(v) + Vector3(dir.x, dir.y, 0.0) * v * randf_range(0.2, 0.9)
		particles.add(Particles.SPARK, Vector3(x, y, h), d + Vector3(0, 0, randf_range(0.1, 0.8) * v), Vector2(0.035, 0.02), randf_range(0.3, 1.1), Color.WHITE, 0.0, 0.0, 0.7)
## Window glass.
func splinters(at: Vector3, n: float, v: Vector3) -> void:
	for i in particles.many(n):
		particles.add(Particles.SMOKE, at + _around(0.3), v * 0.6 + _around(2.2) + Vector3(0, 0, randf_range(0.2, 1.6)), Vector2(0.05, 0.03), randf_range(0.5, 1.0), Color(0.78, 0.9, 0.9, 0.9), 0.0, 0.0, 1.0)
# ---------- water ----------
const WATER := Color(0.62, 0.74, 0.8)
## Something falls or drives into the water. power: 0.1 a bullet, 1 a person, 3 a car.
func splash(x: float, y: float, power := 1.0, v := Vector2.ZERO) -> void:
	var h := Game.map.water_level()
	var P := particles
	var r := sqrt(power)
	Game.sound.play("splash", x, y, h, clampf(-14.0 + 10.0 * r, -16.0, 5.0), clampf(1.25 - 0.18 * r, 0.7, 1.5))
	for i in (3 if power > 0.5 else 1): P.add(Particles.FOAM, Vector3(x, y, h + 0.03 + 0.005 * i), Vector3.ZERO, Vector2(0.2, (1.6 + 0.9 * i) * r), 0.9 + 0.7 * i, _with(WATER, 0.9 - 0.2 * i), 1.0, 0.0, 0.03)
	for i in P.many(46.0 * power):
		var d := _around(2.6 * r)
		P.add(Particles.DROP, Vector3(x, y, h) + d * 0.15, d + Vector3(v.x, v.y, 0.0) * randf_range(0.0, 0.5) + Vector3(0, 0, randf_range(1.5, 5.2) * r), Vector2.ONE * randf_range(0.025, 0.07) * (0.7 + 0.4 * r), 3.0, _with(WATER, 0.85), 0.0, 0.0, 0.05)
	for i in P.many(9.0 * power): P.add(Particles.SMOKE, Vector3(x, y, h + 0.2) + _around(0.4 * r), _around(1.4 * r) + Vector3(0, 0, randf_range(0.8, 3.2) * r), Vector2(0.25, randf_range(0.8, 1.4)) * r, randf_range(0.5, 1.1), _with(WATER, 0.4), 2.2, -0.8, 0.3)
## Drops and mist thrown up by a hull, called every frame. n: how many.
func spray(x: float, y: float, h: float, v: Vector3, n: float) -> void:
	for i in particles.many(n): particles.add(Particles.DROP, Vector3(x, y, h) + _around(0.3), v * randf_range(0.6, 1.2) + _around(0.8), Vector2.ONE * randf_range(0.025, 0.06), 2.5, _with(WATER, 0.8), 0.0, 0.0, 0.08)
	for i in particles.many(n * 0.3): particles.add(Particles.SMOKE, Vector3(x, y, h + 0.1) + _around(0.3), v * 0.7, Vector2(0.18, randf_range(0.6, 1.1)), randf_range(0.35, 0.8), _with(WATER, 0.32), 2.0, -0.4, 0.2)
func bubbles(x: float, y: float, r: float) -> void:
	var at := _around(r)
	particles.add(Particles.FOAM, Vector3(x + at.x, y + at.y, Game.map.water_level() + 0.03), Vector3.ZERO, Vector2(0.08, randf_range(0.4, 0.9)), randf_range(0.6, 1.2), _with(WATER, 0.7), 1.0, 0.0, 0.03)

## Something burns at a place, called every frame: flames within r, a column of smoke, embers, light.
func fire(x: float, y: float, h: float, r: float, power: float, dt: float, soot := SOOT, thick := 0.7) -> void:
	for i in particles.many(dt * 38.0 * power):
		var o := _around(r)
		particles.add(Particles.FIRE, Vector3(x, y, h) + o, -o * 0.5 + Vector3(0, 0, randf_range(0.6, 2.0)), Vector2(0.45, randf_range(0.6, 1.0)) * (0.5 + 0.35 * r), randf_range(0.4, 0.95), Color(1, 1, 1, 0.9), 0.8, 1.6)
	for i in particles.many(dt * 8.0 * power):
		particles.add(Particles.SMOKE, Vector3(x, y, h + 1.0) + _around(r * 0.6), Vector3(0, 0, 1.4), Vector2(0.6, randf_range(1.8, 3.0)) * (0.7 + 0.4 * r), randf_range(2.5, 5.0), _with(soot, thick), 0.6, randf_range(1.6, 2.6), 1.0, 0.35)
	if randf() < dt * 9.0 * power: particles.add(Particles.SPARK, Vector3(x, y, h + 0.5) + _around(r), _around(1.2) + Vector3(0, 0, randf_range(2.0, 5.5)), Vector2(0.03, 0.02), randf_range(0.6, 1.3), Color.WHITE, 0.0, 0.0, 1.0)
	_fires.append(Vector4(x, y, h + 1.2, power))
## The front of a vehicle, where its engine is.
static func hood(c: CarBody) -> Vector3:
	var u := Vector2.from_angle(c.yaw) * maxf(0.0, c.L / 2.0 - 0.8) * (-1.0 if Boats.is_boat(c.type) else 1.0)      # boats have it astern
	return Vector3(c.x + u.x, c.y + u.y, c.h + minf(1.0, c.H * 0.65))
## Smoke from under the bonnet; worse: 0 a little steam .. 1 about to burn.
func ailing(c: CarBody, worse: float, dt: float) -> void:
	for i in particles.many(dt * lerpf(12.0, 26.0, worse)):
		var at := hood(c)
		particles.add(Particles.SMOKE, at + _around(0.3), Vector3(cos(c.yaw), sin(c.yaw), 0.0) * c.v * 0.6 + Vector3(0, 0, 0.8), Vector2(0.35, lerpf(1.5, 2.6, worse)), randf_range(1.2, 2.4), _with(STEAM.lerp(SOOT, clampf(worse * 1.5, 0.0, 1.0)), lerpf(0.45, 0.85, worse)), 1.0, 1.5, 1.0)
	if worse > 0.7 and randf() < dt * 5.0: var at := hood(c); flame(at.x, at.y, at.z, 0.14, Vector3(0, 0, 1.0), 0.4)
## Rubber on asphalt and the exhaust of the player's vehicle. slip, load: 0..1.
func drive(p: PlayerBody, slip: float, load_: float, dt: float) -> void:
	if p.car.type == "heli" or Boats.is_boat(p.car.type): return
	var c := p.car
	if c.wreck or c.type in ["bicycle", "scooter"]: return
	var wet := maxf(p.wet, Game.world.weather.cover)
	var back := Vector2(-(c.L / 2.0 - 0.75), c.W / 2.0 - 0.2)
	if slip > 0.2 and c.type != "tank":
		for s: float in ([0.0] if c.is_two_wheeled() else [-1.0, 1.0]):
			var q := Vector2(back.x, back.y * s).rotated(p.yaw) + Vector2(p.x, p.y)
			for i in particles.many(dt * 44.0 * slip * (1.0 - 0.6 * wet)):
				# A long slide leaves a wall of it.
				var much := slip * slip * (1.0 - wet)
				particles.add(Particles.SMOKE, Vector3(q.x, q.y, p.h + 0.2), Vector3(p.vx, p.vy, 0.0) * 0.3 + _around(0.7), Vector2(0.3, randf_range(1.3, 2.3) + 1.3 * much), randf_range(0.8, 2.0) + 1.3 * much, _with(STEAM, 0.36 * slip + 0.1), 2.0, 0.6, 0.2)
	if load_ > 0.35 and p.speed() < 16.0:
		var q := Vector2(-c.L / 2.0 - 0.1, c.W * 0.3).rotated(p.yaw) + Vector2(p.x, p.y)
		var heavy := c.type in ["truck", "bus", "tank"]
		for i in particles.many(dt * 13.0 * load_):
			particles.add(Particles.SMOKE, Vector3(q.x, q.y, p.h + 0.35), Vector3(p.vx, p.vy, 0.0) * 0.4 - Vector3(cos(p.yaw), sin(p.yaw), 0.0) * 1.2, Vector2(0.12, 1.1 if heavy else 0.6), randf_range(0.5, 1.1), _with(SOOT if heavy else STEAM, 0.35 if heavy else 0.16), 1.6, 0.5, 0.3)
## Where the player's vehicle hits something: sparks, and dust from a wall.
func crash(im: Dictionary, p: PlayerBody) -> void:
	if im.foot or im.speed < 4.0 or p.car == null or absf(Game.now - _crash_at) < 0.12: return
	_crash_at = Game.now
	var v := p.before if p.before.length() > 1.0 else Vector2(cos(p.yaw), sin(p.yaw))
	var at := Vector2(p.x, p.y) + v.normalized() * (p.car.L * 0.5)
	if im.ref: var o: CarBody = im.ref; at = (Vector2(p.x, p.y) + Vector2(o.x, o.y)) / 2.0
	sparks(at.x, at.y, p.h + 0.6, clampf(im.speed * 1.6, 4.0, 34.0), clampf(im.speed * 0.5, 3.0, 9.0), v.normalized() * 0.5)
	for i in particles.many(clampf(im.speed * 0.4, 1.0, 7.0)):
		particles.add(Particles.SMOKE, Vector3(at.x, at.y, p.h + 0.4), _around(2.0), Vector2(0.4, 1.7), randf_range(0.7, 1.5), _with(STEAM if im.ref else DUST, 0.3), 2.0, 0.4, 0.4)
## From and to as (x, y, h).
func tracer(from: Vector3, to: Vector3) -> void:
	var a := World.to_godot(from.x, from.y, from.z)
	var b := World.to_godot(to.x, to.y, to.z)
	if a.distance_to(b) < 0.1: return
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, a.distance_to(b))
	var o := _add(box, additive(Color("fff2b0"), 0.9), (a + b) / 2.0, 0.08, func(_o: Node3D, m: ShaderMaterial, k: float, _dt: float) -> void: m.set_shader_parameter("strength", 0.9 * (1.0 - k)))
	o.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
func flash(x: float, y: float, h: float, size := 0.35) -> void:
	if Settings.get_value("flashes"): particles.add(Particles.FLASH, Vector3(x, y, h), Vector3.ZERO, Vector2(1.3, 1.9) * size, 0.05, Color(1.15, 0.8, 0.4, 0.75))
	particles.add(Particles.SMOKE, Vector3(x, y, h), Vector3(0, 0, 0.3), Vector2(0.6, 2.4) * size, 0.7, _with(STEAM, 0.2), 1.5, 0.4, 100.0, WISP)
## A glowing slug the caller moves and frees.
func shell() -> MeshInstance3D:
	var o := _add(_ball, additive(Color("ffd080")), Vector3.ZERO, 0.0, Callable())
	o.scale = Vector3.ONE * 0.22
	return o

## A lamp or sign post or a traffic light that was run over (an entry of OsmMap.take_fallen()): its
## triangles leave the city's meshes and topple as one piece, slide a little and lie there for two
## minutes. Props come loose instead.
func topple(k: Dictionary) -> void:
	Game.world.festive.fell(k.x, k.y)
	if k.kind == "prop":
		Game.save.poles.append(Vector2(k.x, k.y))
		loose.take(k)
		if str(k.get("what", "")).ends_with("fire_hydrant"): fountains.burst(k.x, k.y, k.h)
		return
	var lamp: bool = k.kind == "lamp"
	var light: bool = k.kind == "signal"
	var mesh: ArrayMesh = _signal(Game.map.signal(k.lamp), k.H) if light else Game.map.detach(k.feature, k.x, k.y, k.h, 2.0 if lamp else 1.2)
	if lamp: Game.world.lamp_off(k.lamp)
	Game.save.poles.append(Vector2(k.x, k.y))
	Game.sound.play("pole", k.x, k.y, k.h + 1.0, -2.0 if lamp else -7.0, 1.0 if lamp else 1.6)
	smoke(k.x, k.y, k.h + 0.4, 0.6, 1.2, DUST, 0.4)
	sparks(k.x, k.y, k.h + 0.3, 12.0 if lamp or light else 5.0, 5.0)
	if light or lamp and Game.world.night > 0.1: flash(k.x, k.y, k.h + k.H, 0.6)
	if mesh == null: return
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = _dark if light else Game.world.mats.surface.solid
	o.position = World.to_godot(k.x, k.y, k.h)
	add_child(o)
	var sp := maxf(k.speed, 2.0)
	var d := Vector2(k.vx, k.vy)
	d = d.normalized() if d.length() > 0.01 else Vector2.RIGHT
	_fallen.append({ "node": o, "x": k.x, "y": k.y, "h": k.h, "H": maxf(1.5, k.H), "d": d, "axis": Vector3(-d.y, 0, -d.x),
		"th": 0.0, "om": minf(3.2, sp / k.H * 0.9), "slide": 0.0, "sv": minf(6.0, sp * 0.3), "t": 0.0, "rest": false })
	while _fallen.size() > FALLEN_MAX: _fallen.pop_front().node.queue_free()
var _dark := Materials.shader("part", { "tint": Vector3(0.05, 0.055, 0.06), "rough": 0.6 })
## A traffic light as it lies in the street: the pole and its housing.
func _signal(q: Dictionary, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06; pole.bottom_radius = 0.07; pole.height = tall; pole.radial_segments = 10; pole.rings = 0
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.62, 0.32) if q.ped else Vector3(0.28, 0.9, 0.34)
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, tall / 2.0, 0)))
	st.append_from(box, 0, Transform3D(Basis(Vector3.UP, q.yaw), Vector3(0, 2.45 if q.ped else 3.1, 0)))
	return st.commit()
func _update_fallen(dt: float) -> void:
	const LIE := PI / 2 - 0.04
	for f: Dictionary in _fallen.duplicate():
		f.t += dt
		if f.t > FALLEN_LIFE: f.node.queue_free(); _fallen.erase(f); continue
		if f.rest: continue
		# A toppling rod: faster the further it leans; it bounces once on the ground.
		f.om += 14.7 / f.H * sin(maxf(f.th, 0.05)) * dt
		f.th += f.om * dt
		if f.th >= LIE:
			f.th = LIE; f.om *= -0.25
			if absf(f.om) < 0.35: f.om = 0.0
		f.slide += f.sv * dt
		f.sv *= exp(-5.0 * dt)
		f.rest = f.sv < 0.05 and f.th >= LIE - 1e-3 and f.om == 0.0
		var x: float = f.x + f.d.x * f.slide
		var y: float = f.y + f.d.y * f.slide
		var g := Game.map.height(x, y, f.h, 0.6)
		f.node.transform = Transform3D(Basis(f.axis, f.th), World.to_godot(x, y, (f.h if is_nan(g) else g) + 0.09 * sin(f.th)))
func fallen_count() -> int: return _fallen.size()

func update(dt: float) -> void:
	for it: Dictionary in _items.duplicate():
		it.t += dt
		var k := minf(1.0, it.t / it.life)
		it.fn.call(it.node, it.mat, k, dt)
		if k >= 1.0: it.node.queue_free(); _items.erase(it)
	_update_fallen(dt)
	loose.update(dt)
	fountains.update(dt)
	skids.update(dt)
	ruts.update(dt)
	for q: Dictionary in _later.duplicate():
		q.t -= dt
		if q.t <= 0.0: _later.erase(q); _pop(q.x, q.y, q.h, q.size)
	for q: Dictionary in _trails.duplicate():
		q.t -= dt; q.p += q.v * dt; q.v.z -= 9.8 * dt
		if q.t <= 0.0: _trails.erase(q)
		else: for i in particles.many(dt * 80.0): particles.add(Particles.SMOKE, q.p, Vector3.ZERO, Vector2(0.2, 0.75), randf_range(0.8, 1.6), _with(SOOT, 0.5), 1.0, 0.4, 100.0, 0.35)
	_lights(dt)
	particles.update(dt)
## The nearest fires and the last blast light up what is around them.
func _lights(dt: float) -> void:
	_blast.visible = _blast_light > 0.02
	if _blast.visible:
		_blast.position = _blast_at; _blast.omni_range = 16.0 + 18.0 * _blast_light; _blast.light_energy = (26.0 if Settings.get_value("flashes") else 5.0) * _blast_light
		_blast_light *= exp(-6.0 * dt)
	var p := Game.player
	_fires.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - p.x, a.y - p.y).length_squared() < Vector2(b.x - p.x, b.y - p.y).length_squared())
	for i in _fire_lights.size():
		var l := _fire_lights[i]
		l.visible = i < _fires.size()
		if not l.visible: continue
		var f := _fires[i]
		var t := Game.now * 9.0 + i * 5.0
		l.position = World.to_godot(f.x + 0.12 * sin(t * 1.3), f.y + 0.12 * cos(t * 1.7), f.z)
		l.omni_range = 11.0; l.light_energy = 4.0 * f.w * (0.75 + 0.15 * sin(t) + 0.12 * sin(t * 2.7 + 1.0))
	_fires.clear()
func clear() -> void:
	for it in _items: it.node.queue_free()
	for f in _fallen: f.node.queue_free()
	_items.clear(); _fallen.clear(); _later.clear(); _trails.clear(); _fires.clear(); _blast_light = 0.0
	particles.clear()
	loose.clear(); fountains.clear(); skids.clear(); ruts.clear()
	if Game.blaze: Game.blaze.clear()

## A column of light over a pulsing ring on the ground.
class Marker extends Node3D:
	var _beam := Effects.additive(Color.WHITE, 0.55)
	var _ring := Effects.additive(Color.WHITE, 0.9)
	var _ring_node := MeshInstance3D.new()
	var _t := 0.0
	func _ready() -> void:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.65, 1.0]); g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.9)])
		var t := GradientTexture2D.new()
		t.gradient = g; t.width = 4; t.height = 64; t.fill_from = Vector2(0, 0); t.fill_to = Vector2(0, 1)
		_beam.set_shader_parameter("map", t)
		# An open cylinder, v 0 at the top.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 21:
			var d := Vector3(cos(i * TAU / 20) * 1.1, 0, sin(i * TAU / 20) * 1.1)
			st.set_uv(Vector2(0.5, 0)); st.add_vertex(d + Vector3(0, 60, 0))
			st.set_uv(Vector2(0.5, 1)); st.add_vertex(d)
			if i < 20: for k: int in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
		var beam := MeshInstance3D.new()
		beam.mesh = st.commit(); beam.material_override = _beam
		var ring := TorusMesh.new()
		ring.inner_radius = 2.2; ring.outer_radius = 2.7; ring.rings = 48; ring.ring_segments = 4
		_ring_node.mesh = ring; _ring_node.material_override = _ring; _ring_node.position.y = 0.06
		_shaft = beam
		_beam.render_priority = 6; _ring.render_priority = 6
		for o: MeshInstance3D in [beam, _ring_node]: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
		visible = false
	var _shaft: MeshInstance3D
	## slim: a ring at the feet, so that one still sees who or what it is.
	func show_at(target: Dictionary, dt: float) -> void:
		visible = not target.is_empty()
		if not visible: return
		_t += dt
		position = World.to_godot(target.x, target.y, target.h)
		var c := Game.hex(target.color)
		Effects._tint(_beam, c); Effects._tint(_ring, c)
		var k := 1.0 + 0.15 * sin(_t * 5.0)
		if target.get("slim", false): k *= 0.42 * Game.size
		_shaft.visible = not target.get("slim", false)
		_ring_node.scale = Vector3(k, 0.2, k)
		_beam.set_shader_parameter("strength", 0.45 + 0.15 * sin(_t * 3.0))

## A slim box with glass panels, a lit sign on top and a lamp that flashes while it rings.
class Booth extends Node3D:
	var _lamp: MeshInstance3D
	var _lamp_mat := Materials.shader("lamp")
	var _glow := Effects.additive(Color("ffb000"), 0.0)
	var halo := MeshInstance3D.new()
	func _box(m: Material, at: Vector3, size: Vector3, cast := true) -> MeshInstance3D:
		var b := BoxMesh.new()
		b.size = size
		var o := MeshInstance3D.new()
		o.mesh = b; o.material_override = m; o.position = at
		if not cast: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(o)
		return o
	func _part(c: String, rough: float) -> ShaderMaterial:
		var l := Color(c).srgb_to_linear()
		return Materials.shader("part", { "tint": Vector3(l.r, l.g, l.b), "rough": rough })
	func _ready() -> void:
		var frame := _part("2f7d6d", 0.5)
		for sx: float in [-0.48, 0.48]: for sz: float in [-0.48, 0.48]: _box(frame, Vector3(sx, 1.15, sz), Vector3(0.07, 2.3, 0.07))
		_box(frame, Vector3(0, 2.36, 0), Vector3(1.06, 0.14, 1.06))
		_box(frame, Vector3(0, 0.04, 0), Vector3(1, 0.08, 1))
		var glass := Materials.shader("smoke", { "tint": Vector3(0.35, 0.55, 0.67), "opacity": 0.35 })
		for q: Array in [[Vector3(0, 1.25, -0.48), Vector3(0.9, 1.9, 0.02)], [Vector3(-0.48, 1.25, 0), Vector3(0.02, 1.9, 0.9)], [Vector3(0.48, 1.25, 0), Vector3(0.02, 1.9, 0.9)]]: _box(glass, q[0], q[1], false)
		_box(_part("1b1d20", 0.6), Vector3(0, 1.35, -0.42), Vector3(0.34, 0.5, 0.1))
		_box(Materials.shader("lamp", { "tint": Vector3(0.88, 0.88, 0.8) }), Vector3(0, 2.52, 0), Vector3(0.9, 0.18, 0.9))
		_lamp = _box(_lamp_mat, Vector3(0, 2.7, 0), Vector3(0.22, 0.18, 0.22), false)
		var ball := SphereMesh.new()
		ball.radius = 1.4; ball.height = 2.8; ball.radial_segments = 16; ball.rings = 10
		halo.mesh = ball; halo.material_override = _glow; halo.position.y = 2.7
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)
		visible = false
	## Open side toward `front` (map frame).
	func place(at: Vector2, h: float, front: Vector2) -> void:
		position = World.to_godot(at.x, at.y, h)
		rotation.y = atan2(front.x, -front.y)
		visible = true
	func ring(on: bool, t: float) -> void:
		var blink := on and Settings.blink(2.0)
		Effects._tint(_lamp_mat, Color("ffd040") if blink else (Color("8a5a00") if on else Color("3a3020")))
		_glow.set_shader_parameter("strength", 0.35 if blink else 0.0)
		_lamp.scale = Vector3.ONE * (1.0 + 0.25 * sin(t * 25.0) if on and Settings.get_value("flashes") else 1.0)
