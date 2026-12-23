class_name Paper
extends Control
## The front page, full screen. Any key, button or finger puts it away.

signal closed
const INK := Color("1b1a18")
var _pic: ImageTexture
var _age := 0.0
var _held := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false; set_process(false); set_process_input(false)
func open() -> void:
	var p: Dictionary = Game.news.paper
	if p.is_empty(): return
	Game.news.fresh = false; _age = 0.0; _pic = null
	if p.pic:
		var img := Image.new()
		if img.load_jpg_from_buffer(p.pic) == OK: _pic = ImageTexture.create_from_image(img)
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): _held[b] = true
	visible = true; set_process(true); set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.sound.hush(true); Game.sound.ui("paper", -2.0)
	queue_redraw()
func close() -> void:
	if not visible: return
	visible = false; set_process(false); set_process_input(false)
	Game.sound.hush(false)
	closed.emit()
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventJoypadMotion or e is InputEventJoypadButton: return
	if _age > 0.35 and e.is_pressed() and not e.is_echo(): close()
	if is_inside_tree(): get_viewport().set_input_as_handled()
func _process(dt: float) -> void:
	_age += dt
	for j in Input.get_connected_joypads(): for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1):
		var now := Input.is_joy_button_pressed(j, b)
		if now and not _held.get(b, false): close(); return
		_held[b] = now
	if _age < 0.5: queue_redraw()
## Lines of text in a column; returns where the next one goes.
func _text(f: Font, at: Vector2, t: String, wide: float, px: int, gap := 1.25, middle := false, most := 9) -> float:
	var p := TextParagraph.new()
	p.width = wide; p.add_string(t, f, px); p.max_lines_visible = most
	p.alignment = HORIZONTAL_ALIGNMENT_CENTER if middle else HORIZONTAL_ALIGNMENT_LEFT
	p.line_spacing = px * (gap - 1.2)
	p.draw(get_canvas_item(), at, INK)
	return at.y + p.get_size().y
func _draw() -> void:
	var p: Dictionary = Game.news.paper
	if p.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.72))
	var f := get_theme_default_font()
	var big := Comic.face()
	var wide := minf(size.x - 24.0, minf(620.0, (size.y - 24.0) * 0.86))
	var tall := minf(size.y - 24.0, wide * 1.32)
	var u := wide / 560.0
	var k := minf(1.0, _age / 0.3); k = 1.0 - pow(1.0 - k, 3.0)
	draw_set_transform(size / 2, (1.0 - k) * 5.0 - 0.012, Vector2.ONE * (0.2 + 0.8 * k))
	var o := Vector2(-wide / 2, -tall / 2)
	draw_rect(Rect2(o + Vector2(7, 9), Vector2(wide, tall)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(o, Vector2(wide, tall)), Color("e9e2cf"))
	var m := 20.0 * u
	var l := o + Vector2(m, m * 0.6)
	var w := wide - 2 * m
	var y := _text(big, l, News.title().to_upper(), w, roundi(38 * u), 1.0, true, 1)
	draw_line(Vector2(l.x, y), Vector2(l.x + w, y), INK, 2.0)
	_text(f, Vector2(l.x, y + 3 * u), Lang.t("Day %d") % p.day + " · " + Lang.t(Atlas.DAYS[posmod(p.day - 1, 7)]), w / 2, roundi(11 * u))
	var price := Lang.t("Price: %s") % Game.money_text(1)
	draw_string(f, Vector2(l.x, y + 14 * u), price, HORIZONTAL_ALIGNMENT_RIGHT, w, roundi(11 * u), INK)
	y += 20 * u
	draw_line(Vector2(l.x, y), Vector2(l.x + w, y), INK, 1.0)
	y = _text(big, Vector2(l.x, y + 5 * u), str(p.head).to_upper(), w, roundi(48 * u), 0.95, true, 2) + 2 * u
	y = _text(f, Vector2(l.x, y), p.sub, w, roundi(15 * u), 1.2, true, 2) + 8 * u
	if _pic:
		var h := w / 1.7 * 0.82
		draw_texture_rect_region(_pic, Rect2(l.x, y, w, h), Rect2(0, 235 * 0.09, 400, 235 * 0.82), Color("f3ead4"))
		draw_rect(Rect2(l.x, y, w, h), INK, false, 1.5)
		y += h + 8 * u
	# Two columns below.
	var half := (w - 16 * u) / 2
	var ys := [y, y]
	draw_line(Vector2(l.x + w / 2, y), Vector2(l.x + w / 2, o.y + tall - m), Color(INK, 0.4), 1.0)
	for q: Array in p.items:
		var c := 0 if ys[0] <= ys[1] else 1
		var x := l.x + c * (half + 16 * u)
		var room: float = o.y + tall - m * 0.6 - ys[c]
		if room < 44 * u: continue
		if q[0]: ys[c] = _text(big, Vector2(x, ys[c]), str(q[0]), half, roundi(19 * u), 1.0, false, 2) + 1 * u
		ys[c] = _text(f, Vector2(x, ys[c]), q[1], half, roundi(12.5 * u), 1.2, false, 4) + 9 * u
		draw_line(Vector2(x, ys[c] - 5 * u), Vector2(x + half, ys[c] - 5 * u), Color(INK, 0.35), 1.0)
	draw_set_transform(Vector2.ZERO)
