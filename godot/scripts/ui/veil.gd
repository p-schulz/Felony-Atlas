class_name Veil
extends Control
## Everything below goes dark, and comes back. Comic sequences begin and end in it.
var off := false                   # at once, for tests
var k := 0.0                       # 1: black
var _to := 0.0
var _secs := 1.0
var _hold := 0.0                   # s of black before it lifts
var _jerky := false                # in the steps of the comic
var _copy := BackBufferCopy.new()
var _rect := ColorRect.new()
func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE; visible = false
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_rect.material = ShaderMaterial.new(); _rect.material.shader = load("res://shaders/veil.gdshader")
	add_child(_copy); add_child(_rect)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); _rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func sink(secs: float, jerky := false) -> void: _go(1.0, secs, 0.0, jerky)
func rise(secs: float, hold := 0.0, jerky := false) -> void: _go(0.0, secs, hold, jerky)
func clear() -> void: k = 0.0; _to = 0.0; visible = false
func still() -> bool: return k == _to
func _go(to: float, secs: float, hold: float, jerky: bool) -> void:
	_to = to; _secs = secs; _hold = hold; _jerky = jerky
	if off: k = to
	_put()
func _process(dt: float) -> void:
	if not visible: return
	dt = minf(dt, 0.1)
	if _hold > 0.0: _hold -= dt
	else: k = move_toward(k, _to, dt / _secs)
	_put()
func _put() -> void:
	visible = k > 0.0 or _to > 0.0
	_rect.material.set_shader_parameter("dark", 1.0 - ComicPages.held((1.0 - k) * _secs) / _secs if _jerky and k > 0.0 and k < 1.0 else k)
