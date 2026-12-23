class_name Particles
extends MultiMeshInstance3D
## All smoke, fire and sparks in one draw call. A particle is written once, when it starts; the shader
## (particles.gdshader) moves it from there. The oldest makes room for the newest.

enum { SMOKE, FIRE, SPARK, SCRAP, RING, BURN, FLASH, DROP, FOAM }
const MANY := 3072
const FEW := 1024                  # phones and browsers

var share := 1.0                   # of what the effects ask for
var _mm := MultiMesh.new()
var _mat: ShaderMaterial
var _next := 0
var _clock := 0.0
var _until := 0.0                  # everything is gone by then

func _ready() -> void:
	var small := OS.has_feature("web") or OS.has_feature("mobile")
	share = 0.45 if small else 1.0
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mat = Materials.shader("particles", { "noise": load("res://assets/textures/noise.png") })
	_mat.render_priority = 5
	_mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.use_custom_data = true
	_mm.mesh = q; _mm.instance_count = FEW if small else MANY
	multimesh = _mm; material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	clear()
## at, v: x, y, h in the map's frame. size: at first and at last (m); tint: linear; above: m over the
## ground; heat: how much it still glows.
func add(kind: int, at: Vector3, v: Vector3, size: Vector2, life: float, tint: Color, drag := 1.0, rise := 0.0, above := 100.0, heat := 0.0) -> void:
	_mm.set_instance_transform(_next, Transform3D(Vector3(v.x, v.z, -v.y), Vector3(size.x, size.y, _clock), Vector3(drag, rise, life), World.to_godot(at.x, at.y, at.z)))
	_mm.set_instance_color(_next, tint)
	_mm.set_instance_custom_data(_next, Color(kind, randf(), above, heat))
	_next = (_next + 1) % _mm.instance_count
	_until = maxf(_until, _clock + life)
	_mm.visible_instance_count = -1
## How many of n (may be a fraction, such as a rate times the time step).
func many(n: float) -> int: return floori(n * share + randf())
func update(dt: float) -> void:
	_clock += dt
	_mat.set_shader_parameter("clock", _clock)
	if _clock > _until and _mm.visible_instance_count != 1: _mm.visible_instance_count = 1        # one, so that the shader is ready
func clear() -> void:
	for i in _mm.instance_count: _mm.set_instance_transform(i, Transform3D(Vector3.ZERO, Vector3(0, 0, -100), Vector3(1, 0, 0.001), Vector3.ZERO))
	_until = _clock
