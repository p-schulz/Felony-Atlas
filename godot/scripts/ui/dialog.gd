class_name DialogBox
extends PanelContainer
## The dialog box: a portrait frame, the speaker's name and the line, typed out letter by letter
## (port of web/src/play/dialog.js). Lines queue up and move on once read; a click, tap, Tab or
## the controller's B skips ahead. Portraits: assets/faces/<key>.png,
## drawn by tools/make-faces.mjs.

const CPS := 42.0                  # characters per second

var _queue: Array = []
var _cur := {}
var _shown := 0.0
var _hold := 0.0
var _last := 0
var _face := Face.new()
var _name := Label.new()
var _text := Label.new()

class Face extends Control:
	var who := ""
	var _pic: Texture2D            # held: a drawing does not keep its picture
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var c: Array = Story.character(who)
		draw_rect(r, Color(c[1]))
		var file := "res://assets/faces/%s.png" % who
		if ResourceLoader.exists(file): _pic = load(file); draw_texture_rect(_pic, r, false)
		else:
			# Placeholder: head and shoulders, the initial in the corner.
			var k := size.x / 64.0
			var ink := Color(0, 0, 0, 0.55)
			draw_circle(Vector2(32, 25) * k, 12 * k, ink)
			var pts := PackedVector2Array()
			for i in 17: pts.append(Vector2(32 - cos(i * PI / 16) * 22, 64 - sin(i * PI / 16) * 20) * k)
			draw_colored_polygon(pts, ink)
			draw_string(get_theme_default_font(), Vector2(size.x - 16, size.y - 6), str(c[0]).substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		for y in range(2, int(size.y), 3): draw_rect(Rect2(0, y, size.x, 1), Color(0, 0, 0, 0.1))
		draw_rect(r.grow(-1), Color.BLACK, false, 2.0)
		draw_rect(r.grow(-3), Color(1, 1, 1, 0.22), false, 2.0)

func _ready() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.1, 0.115, 0.94); box.border_color = Color("8a8f98")
	box.set_border_width_all(2); box.set_corner_radius_all(3); box.set_content_margin_all(10)
	add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_face.custom_minimum_size = Vector2(72, 72)
	_face.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(_face)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	_name.uppercase = true
	_name.add_theme_font_size_override("font_size", 13)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 16)
	_text.add_theme_color_override("font_color", Color("f3efe4"))
	_text.custom_minimum_size = Vector2(0, 46)
	col.add_child(_name); col.add_child(_text)
	for c: Control in [row, col, _face, _name, _text]: c.mouse_filter = MOUSE_FILTER_IGNORE
	Bus.said.connect(say)
	visible = false

## On the bottom edge of the parent, `up` above it; longer lines make the box grow upward.
func place(x: float, width: float, up: float, small := false) -> void:
	_face.custom_minimum_size = Vector2.ONE * (56 if small else 72)
	_text.add_theme_font_size_override("font_size", 14 if small else 16)
	_text.add_theme_constant_override("line_spacing", 0 if small else 3)
	_text.custom_minimum_size.y = 40 if small else 46
	grow_vertical = GROW_DIRECTION_BEGIN
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	offset_left = x; offset_right = x + width; offset_top = -up; offset_bottom = -up

func say(lines: Array, replace := false) -> void:
	if replace: _queue.clear(); _cur = {}
	_queue.append_array(lines.map(func(l: Dictionary) -> Dictionary: return { "who": l.who, "text": tr(l.text) }))
	if _cur.is_empty(): _next()
func clear() -> void: _queue.clear(); _cur = {}; visible = false
func skip() -> void:
	if _cur.is_empty(): return
	if _shown < _cur.text.length(): _shown = _cur.text.length(); _hold = 0.0
	else: _next()
func current() -> String: return _cur.get("text", "")
func _next() -> void:
	_cur = _queue.pop_front() if _queue else {}
	visible = not _cur.is_empty()
	if not visible: return
	_shown = 0.0; _hold = 0.0
	var c: Array = Story.character(_cur.who)
	_face.who = _cur.who; _face.queue_redraw()
	_name.text = tr(c[0])
	_name.add_theme_color_override("font_color", Color(c[1]).lightened(0.25))
	_text.text = _cur.text
	_text.visible_characters = 0
func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: skip(); accept_event()
## On the wall clock: slow frames stretch game time, not reading time.
func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec()
	var dt := minf(0.5, (t - _last) / 1000.0)
	_last = t
	if _cur.is_empty(): return
	var n: int = _cur.text.length()
	if _shown < n:
		var before := int(_shown / 3.0)
		_shown = minf(n, _shown + dt * CPS)
		if int(_shown / 3.0) != before: Game.sound.ui("type", -22.0)
		_text.visible_characters = int(_shown)
		return
	_text.visible_characters = -1
	_hold += dt
	if _hold > maxf(2.2, _cur.text.split(" ").size() * 0.3): _next()
