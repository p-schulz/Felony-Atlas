class_name Fountains
extends Node3D
## Water from hydrants that were run over: a column, mist, a puddle that grows, and a hiss. It puts out
## vehicles that burn beside it, and nobody walks through it. After a while someone turns it off.

const LIFE := 40.0
const FADE := 5.0                  # the last seconds, as the pressure goes
const TALL := 7.5                  # m
const MOST := 6
const SEEN := 110.0

class Jet:
	var at: Vector3                # x, y, h
	var t := 0.0
	var puddle: MeshInstance3D
	var mat: ShaderMaterial

var list: Array[Jet] = []
var _mist := 0.0
var _hush := 0.0
var _murmur := [Vector3.ZERO, 0.0]

func burst(x: float, y: float, h: float) -> void:
	if list.size() >= MOST: _end(list[0])
	var j := Jet.new()
	j.at = Vector3(x, y, h)
	j.mat = Materials.shader("puddle", { "wx_noise": Materials.texture("noise") })
	var q := PlaneMesh.new()
	q.size = Vector2(13, 13)
	j.puddle = MeshInstance3D.new()
	j.puddle.mesh = q; j.puddle.material_override = j.mat; j.puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	j.puddle.position = World.to_godot(x, y, h + 0.02)
	add_child(j.puddle)
	list.append(j)
	Game.sound.play("splash", x, y, h + 1.0, 2.0, 0.9)
	if Game.traffic: Game.traffic.scare(x, y, 9.0, 4.0)

func update(dt: float) -> void:
	var P: Particles = Game.fx.particles
	var me := Vector2(Game.player.x, Game.player.y)
	var near: Jet = null
	for j: Jet in list.duplicate():
		j.t += dt
		if j.t > LIFE + 30.0: _end(j); continue
		var force := clampf(minf(j.t / 0.25, (LIFE - j.t) / FADE), 0.0, 1.0)
		j.mat.set_shader_parameter("grown", clampf(sqrt(j.t / 22.0), 0.0, 1.0) * clampf((LIFE + 30.0 - j.t) / 26.0, 0.0, 1.0))
		if force <= 0.0: continue
		Game.blaze.wet(j.at.x, j.at.y, 2.8, dt)
		var d := Vector2(j.at.x, j.at.y).distance_to(me)
		if d > SEEN: continue
		if near == null or d < Vector2(near.at.x, near.at.y).distance_to(me): near = j
		var up := sqrt(2.0 * 9.8 * TALL * force)
		for i in P.many(dt * 210.0 * force):
			var a := randf() * TAU
			var out := randf() * randf_range(0.3, 1.5)
			P.add(Particles.DROP, j.at + Vector3(0, 0, 0.35), Vector3(cos(a) * out, sin(a) * out, up * randf_range(0.72, 1.0)), Vector2.ONE * randf_range(0.03, 0.075), 3.2, Effects._with(Effects.WATER, 0.85), 0.0, 0.0, 0.35)
		# The column itself: puffs that rise fast and widen, and mist that drifts off its top.
		for i in P.many(dt * 46.0 * force): P.add(Particles.SMOKE, j.at + Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), 0.4), Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), up * 1.05), Vector2(0.12, randf_range(0.5, 0.9)), randf_range(0.55, 0.85), Effects._with(Effects.WATER, 0.5), 1.1, -2.5, 100.0)
		for i in P.many(dt * 9.0 * force): P.add(Particles.SMOKE, j.at + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), TALL * force * randf_range(0.4, 0.95)), Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), -1.2), Vector2(0.5, randf_range(1.4, 2.4)), randf_range(0.9, 1.7), Effects._with(Effects.WATER, 0.2), 0.8, -1.6, 100.0)
		for i in P.many(dt * 7.0 * force):
			var a := randf() * TAU
			var r := randf_range(0.4, 3.2)
			P.add(Particles.FOAM, j.at + Vector3(cos(a) * r, sin(a) * r, 0.05), Vector3.ZERO, Vector2(0.05, randf_range(0.2, 0.45)), randf_range(0.35, 0.7), Effects._with(Effects.WATER, 0.55), 1.0, 0.0, 0.05)
	_mist -= dt
	if _mist <= 0.0 and Game.traffic:      # people walk around it
		_mist = 1.5
		for j in list: if j.t < LIFE: Game.traffic.scare(j.at.x, j.at.y, 3.0, 2.0)
	if near: Game.sound.flow(near.at, clampf((LIFE - near.t) / FADE, 0.0, 1.0)); return
	# Those that are meant to run.
	_hush -= dt
	if _hush <= 0.0: _hush = 0.25; _murmur = Game.world.monuments.murmur(me.x, me.y, Game.player.h)
	Game.sound.flow(_murmur[0], _murmur[1])

func _end(j: Jet) -> void: j.puddle.queue_free(); list.erase(j)
func clear() -> void:
	for j: Jet in list.duplicate(): _end(j)
	Game.sound.flow(Vector3.ZERO, 0.0)
