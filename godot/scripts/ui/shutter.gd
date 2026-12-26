class_name Shutter
extends CanvasLayer
## The cut between outside and inside: the picture closes to a circle round the player, like in old
## films, and opens again on the other side. What takes long happens while it is dark.

const SHUT := 0.26                 # s
const OPEN := 0.42

var live := false                  # tests go through doors at once
var _act: Callable
var _t := 0.0
var _opening := false
var _wait := 0
var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()

func _ready() -> void:
	layer = 0
	var s := Shader.new()
	s.code = """shader_type canvas_item;
uniform vec2 middle = vec2(0.5);
uniform vec2 shape = vec2(1.6, 1.0);
uniform float hole = 2.0;
void fragment() {
	float d = length((SCREEN_UV - middle) * shape);
	float ring = smoothstep(hole - 0.002, hole + 0.002, d) * (1.0 - smoothstep(hole + 0.012, hole + 0.016, d)) * step(0.01, hole);
	COLOR = vec4(mix(vec3(0.008, 0.008, 0.012), vec3(0.75, 0.27, 0.16), ring), smoothstep(hole, hole + 0.004, d));
}"""
	_mat.shader = s; _rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT); _rect.mouse_filter = Control.MOUSE_FILTER_IGNORE; _rect.visible = false
	add_child(_rect); set_process(false)
## Until the other side is there nobody walks.
func busy() -> bool: return _act.is_valid()
func through(act: Callable) -> void:
	if busy(): return
	if not live or Cinema.on: act.call(); return
	_act = act; _t = 0.0; _opening = false; _wait = 0
	_rect.visible = true; set_process(true); _show(0.0)
	var p := Game.player
	Game.sound.play("door_open", p.x, p.y, p.h + 1.0, -8.0, 0.9)
func clear() -> void: _act = Callable(); _rect.visible = false; set_process(false)
func _process(dt: float) -> void:
	_t += minf(dt, 0.05)          # a long frame in the dark is not part of it
	if not _opening:
		_show(minf(1.0, _t / SHUT))
		if _t < SHUT: return
		if _wait == 0: _wait = 1; return          # one picture that is really dark
		var act := _act
		_act = Callable(); _opening = true; _t = 0.0
		if not Game.running: clear(); return
		if not Game.classic.frozen() and not Game.tumble.active: act.call()
		Game.below.lift()
		_wait = 2
		return
	if _wait > 0: _wait -= 1; _t = 0.0; return
	_show(1.0 - minf(1.0, _t / OPEN))
	if _t >= OPEN: clear()
func _show(k: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	var p := Game.player
	var at := World.to_godot(p.x, p.y, p.h + 1.0 * Game.size)
	var q := cam.unproject_position(at) / size if cam and not cam.is_position_behind(at) else Vector2(0.5, 0.5)
	q = q.clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))
	var shape := Vector2(size.x / size.y, 1.0)
	_mat.set_shader_parameter("middle", q); _mat.set_shader_parameter("shape", shape)
	_mat.set_shader_parameter("hole", (1.0 - k) * (1.0 - k) * shape.length() if k < 1.0 else -1.0)
