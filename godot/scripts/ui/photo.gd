class_name PhotoMode
extends Control
## The world stands still, the camera does not. The last seconds can be run back and forth, slowly
## or not, and a picture taken anywhere in between. Pictures go to the picture folder, in a browser
## to the downloads.

signal closed
const LOOKS := [["As it is", ""], ["Newspaper", "grey"], ["Seventies", "warm"], ["Cold case", "cold"], ["Poster", "poster"]]
const LOOK_CODE := """shader_type canvas_item;
uniform sampler2D shot : hint_screen_texture, filter_linear;
uniform int look = 0;
uniform float bars = 0.0;
void fragment() {
	vec3 c = texture(shot, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	vec2 q = SCREEN_UV - 0.5;
	if (look == 1) { vec2 p = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy * 0.9; float d = (sin(p.x) * sin(p.y)) * 0.13; c = vec3(smoothstep(0.02, 0.85, g + d)) * vec3(0.98, 0.95, 0.88); }
	else if (look == 2) { c = mix(vec3(g), c, 0.75) * vec3(1.12, 0.98, 0.76) + vec3(0.045, 0.025, 0.0); c *= 1.0 - dot(q, q) * 0.7; }
	else if (look == 3) { c = mix(vec3(g), c, 0.35) * vec3(0.8, 0.97, 1.2); c = smoothstep(0.02, 0.92, c) * (1.0 - dot(q, q) * 0.9); }
	else if (look == 4) { c = floor(clamp(c * 1.25, 0.0, 1.0) * 4.0 + 0.5) / 4.0; }
	if (abs(q.y) > 0.5 - bars) c = vec3(0.0);
	COLOR = vec4(c, 1.0);
}"""

var back := 0.0                    # s before now
var run := 0.0                     # speed of the replay
var length := 0.0
var _look := 0
var _wide := false
var _turn := 0.0
var _tilt := 0.6
var _far := 18.0
var _off := Vector3.ZERO
var _fov := 0.0
var _film := ColorRect.new()
var _bar := VBoxContainer.new()
var _line := HSlider.new()
var _note := Label.new()
var _fingers := {}
var _held := {}
var _buttons := {}
var _said := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var sh := Shader.new()
	sh.code = LOOK_CODE
	var m := ShaderMaterial.new()
	m.shader = sh; _film.material = m; _film.mouse_filter = MOUSE_FILTER_IGNORE
	_film.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_film)
	_line.min_value = 0.0; _line.step = 0.02; _line.focus_mode = FOCUS_NONE; _line.custom_minimum_size.y = 30
	_line.value_changed.connect(func(v: float) -> void: back = length - v; run = 0.0)
	_bar.add_child(_line)
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	for q: Array in [["slow", "Slowly", func() -> void: _play(0.25)], ["play", "Play", func() -> void: _play(1.0)], ["look", "Film", func() -> void: _look = (_look + 1) % LOOKS.size(); _say(tr(LOOKS[_look][0]))], ["wide", "Cinema", func() -> void: _wide = not _wide], ["snap", "Take picture", snap], ["leave", "Leave", close]]:
		var b := Button.new()
		b.text = q[1]; b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(86, 42); b.pressed.connect(q[2])
		row.add_child(b); _buttons[q[0]] = b
	_bar.add_child(row)
	add_child(_bar)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _note.add_theme_font_size_override("font_size", 14)
	_note.add_theme_color_override("font_outline_color", Color.BLACK); _note.add_theme_constant_override("outline_size", 5)
	_note.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_note)
	visible = false; set_process(false); set_process_input(false)
func open() -> void:
	if visible: return
	var cam: Camera3D = Game.main.camera
	var p := Game.player
	length = Game.main.view.view.replay_length(); back = 0.0; run = 0.0
	_line.max_value = maxf(0.02, length); _line.set_value_no_signal(length); _line.editable = length > 0.5
	_turn = Game.main.cam_turn; _tilt = 0.55 if Game.main.tilt else 1.0
	_far = clampf(cam.position.distance_to(World.to_godot(p.x, p.y, p.h)) * 0.5, 7.0, 40.0)
	_off = Vector3.ZERO; _fov = cam.fov
	_fingers.clear()
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): _held[b] = true
	visible = true; set_process(true); set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.sound.hush(true); Game.sound.ui("click", -4.0)
	_say(tr("Drag to turn, wheel or two fingers for distance, arrows or right button to move") if not Game.touch else tr("One finger turns, two move and zoom"))
	_place()
func close() -> void:
	if not visible: return
	visible = false; set_process(false); set_process_input(false)
	Game.main.camera.fov = _fov
	Game.fx.booth.halo.visible = true
	Game.sound.hush(false)
	closed.emit()
func _say(t: String) -> void: _note.text = t; _said = 4.0
func _play(v: float) -> void:
	if length < 0.5: return
	if run == v: run = 0.0; return
	run = v
	if back <= 0.03: back = length

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_F2: close()
			KEY_ENTER, KEY_E: snap()
			KEY_SPACE: _play(1.0)
			KEY_R: _buttons.look.pressed.emit()
		get_viewport().set_input_as_handled()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _fingers[e.index] = e.position
		else: _fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		if _fingers.size() >= 2:
			var other := Vector2.ZERO
			for i: int in _fingers: if i != e.index: other = _fingers[i]
			_far = clampf(_far * _fingers.get(e.index, e.position).distance_to(other) / maxf(10.0, e.position.distance_to(other)), 2.0, 90.0)
			_shift(e.relative * 0.5)
		else: _rotate(e.relative)
		_fingers[e.index] = e.position
	elif e is InputEventMouseMotion and _fingers.is_empty():
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT: _rotate(e.relative)
		elif e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE): _shift(e.relative)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: _far = clampf(_far * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), 2.0, 90.0)
	accept_event()
func _rotate(d: Vector2) -> void: _turn += d.x * 0.006; _tilt = clampf(_tilt + d.y * 0.005, 0.03, 1.5)
func _shift(d: Vector2) -> void:
	var c: Camera3D = Game.main.camera
	_off += (-c.basis.x * d.x + c.basis.y * d.y) * _far * 0.0016
	_off = _off.limit_length(60.0)
func _process(dt: float) -> void:
	var d := Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	for j in Input.get_connected_joypads():
		var l := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y)); if l.length() > 0.2: d += l
		var r := Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)); if r.length() > 0.2: _rotate(r * dt * 380.0)
		_far = clampf(_far * pow(3.0, (Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT)) * dt), 2.0, 90.0)
		for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1):
			var now := Input.is_joy_button_pressed(j, b)
			if now and not _held.get(b, false):
				_held[b] = now
				match b:
					JOY_BUTTON_B, JOY_BUTTON_START: close(); return
					JOY_BUTTON_A: snap()
					JOY_BUTTON_X: _play(0.25)
					JOY_BUTTON_Y: _buttons.look.pressed.emit()
			_held[b] = now
	if d != Vector2.ZERO: _shift(-d.limit_length(1.0) * 620.0 * dt)
	if run > 0.0:
		back = maxf(0.0, back - dt * run)
		if back <= 0.0: run = 0.0
		_line.set_value_no_signal(length - back)
	_said -= dt; _note.modulate.a = clampf(_said, 0.0, 1.0)
	_place()
func _place() -> void:
	var g: Node = Game.main
	var p := Game.player
	var at := Vector3(p.x, p.y, p.h)
	if back > 0.0: at = g.view.view.replay(back)
	else: g._draw_agents()
	var mid := World.to_godot(at.x, at.y, at.z + 0.9) + _off
	var way := Vector2.from_angle(_turn - PI / 2.0) * cos(_tilt)
	var from := mid + Vector3(way.x, sin(_tilt), -way.y) * _far
	g.camera.look_at_from_position(from, mid, Vector3.UP)
	Game.world.focus = mid; Game.world.view_height = maxf(12.0, _far)
	Game.world.sun.directional_shadow_max_distance = _far * 3.0 + 40.0
	g._ring.visible = false
	Game.fx.marker.visible = false; Game.fx.booth.halo.visible = false
	(_film.material as ShaderMaterial).set_shader_parameter("look", _look)
	(_film.material as ShaderMaterial).set_shader_parameter("bars", clampf(0.5 - size.x / 2.39 / size.y / 2.0, 0.0, 0.2) if _wide else 0.0)
	_film.visible = _look > 0 or _wide
	var m := Hud.safe_margins(self)
	var w := minf(620.0, size.x - 24.0 - m.x - m.z)
	_bar.size = Vector2(w, 0); _bar.position = Vector2((size.x - w) / 2, size.y - _bar.get_combined_minimum_size().y - 12 - m.w)
	_note.size = Vector2(size.x - 24, 20); _note.position = Vector2(12, 14 + m.y)
	_buttons.play.text = "Pause" if run > 0.0 else "Play"
	_buttons.slow.disabled = length < 0.5; _buttons.play.disabled = length < 0.5
func snap() -> void:
	_bar.visible = false; _note.visible = false
	for i in 2: await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	_bar.visible = true; _note.visible = true
	Game.sound.ui("shutter", 0.0)
	Game.feats.note("photo")
	Game.sights.taken(true)
	if img == null or img.is_empty(): return
	var file := "felony-atlas-%s.jpg" % Time.get_datetime_string_from_system().replace(":", "-")
	if OS.has_feature("web"): JavaScriptBridge.download_buffer(img.save_jpg_to_buffer(0.92), file, "image/jpeg"); _say(tr("In your downloads: %s") % file); return
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) if not OS.has_feature("mobile") else ""
	if dir == "" or img.save_jpg(dir.path_join(file), 0.92) != OK:
		dir = "user://photos"; DirAccess.make_dir_recursive_absolute(dir)
		img.save_jpg(dir.path_join(file), 0.92); dir = ProjectSettings.globalize_path(dir)
	_say(tr("Saved: %s") % dir.path_join(file))
