class_name SkyDome
extends MeshInstance3D
## What is above the horizon. Drawn only while the camera is tilted far enough to see it; from
## straight above it costs nothing. See sky.gdshader.

const WIND := Vector2(0.0084, 0.0036)          # ceiling heights per second
var off := false                   # under the ground, semantic view
var _m := ShaderMaterial.new()
var _drift := Vector2.ZERO
var _keeps := 0.0                  # of the sun, by a cloud
var _edge := 0.5
var sun := Vector3.UP              # toward it
var low_sun := 0.0                 # 0 .. 1: how much the air glows

func _init() -> void:
	name = "Sky"
	var ball := SphereMesh.new()
	ball.radius = 2900.0; ball.height = 5800.0; ball.radial_segments = 24; ball.rings = 12
	mesh = ball
	_m.shader = load("res://shaders/sky.gdshader"); _m.render_priority = -100
	material_override = _m
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	visible = false
	_m.set_shader_parameter("octaves", 3 if Settings.light else 5)

## How much of the sky is covered on a day without rain: some have none, some a lot.
static func clouds(doy: int) -> float: return 0.18 + 0.42 * fposmod(sin(doy * 12.9898) * 43758.5453, 1.0)
## 0 new moon, 0.5 full. The first new moon of 2026 is on 18 January.
static func moon_phase(doy: int) -> float: return fposmod((doy - 18) / 29.53, 1.0)

## At every change of the light. Returns how much the fog glows toward the sun.
func light(l: Daylight, w: Weather, at: Vector2, doy: int, hour: float, haze: Color) -> float:
	var oc := minf(1.0, maxf(w.rain, maxf(w.snow * 0.9, maxf(w.fog, w.cloud))))
	sun = Daylight.sun_vector(at.x, at.y)
	var up := smoothstep(-3.0, 1.0, at.y)
	low_sun = up * (1.0 - smoothstep(6.0, 22.0, at.y)) * (1.0 - oc)
	var tint := l.sun_color * (up * (1.0 - 0.95 * oc) * (0.35 + 0.65 * smoothstep(-2.0, 8.0, at.y)))
	# The light of the moon comes from high up all night. The moon itself hangs lower, or nobody would ever see it.
	var late := fposmod(hour + 12.0, 24.0) - 12.0
	var moon := Daylight.sun_vector(200.0 + late * 3.0, 15.0 - 0.10 * late * late)
	var scatter := 0.22 * low_sun
	var cover := lerpf(clouds(doy), 0.95, oc)
	# A closed sky has no holes to throw shadows with; a sun near the horizon would draw them out to stripes.
	_keeps = 0.82 * (1.0 - smoothstep(0.0, 0.5, oc)) * smoothstep(5.0, 14.0, at.y) * (1.0 - l.night)
	_edge = (1.0 - cover) * 0.62 + 0.13
	RenderingServer.global_shader_parameter_set("lx_slant", Vector2(sun.x, sun.z) / maxf(sun.y, 0.2))
	for p: Array in [["haze", _v(haze)], ["sun_dir", sun], ["sun_tint", _v(tint)], ["scatter", scatter], ["moon_dir", moon], ["phase", moon_phase(doy)],
		["night", l.night], ["cover", cover], ["murk", oc * 0.9]]: _m.set_shader_parameter(p[0], p[1])
	return scatter
static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var see := false
	if cam and not off:
		var tops := maxf(cam.project_ray_normal(Vector2.ZERO).y, cam.project_ray_normal(Vector2(get_viewport().get_visible_rect().size.x / 2.0, 0.0)).y)
		see = tops > -0.01 or cam.global_basis.z.y < 0.0
	visible = see
	_drift += WIND * dt * (1.0 + 2.0 * (Game.world.weather.rain if Game.world else 0.0))
	var throws: bool = Settings.get_value("cloud_shadows") and not (Game.world and (Game.world.semantic or Game.world.below))
	RenderingServer.global_shader_parameter_set("lx_cloud", Vector4(_drift.x, _drift.y, _keeps if throws else 0.0, _edge + 0.03))
	if not see: return
	_m.set_shader_parameter("drift", _drift)
	_m.set_shader_parameter("twinkle", Time.get_ticks_msec() / 1000.0 if Settings.get_value("flashes") else 0.0)
