class_name Chat
extends Control
## What the players of a session say to each other, over the speed at the lower left. Enter opens the
## line, Enter sends it, Escape closes it. Always shown as plain text. Nothing of it is kept.

const KEEP := 40                   # lines, until the session ends
const SHOWN := 6
const OPEN := 12                   # while one writes
const SECS := 9.0
const WIDE := 400.0

var writing := false
var _lines: Array[Dictionary] = [] # { who, text, color, at, whisper }
var _edit := LineEdit.new()
var _t := 0.0
var _squad := false                # only for them

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_edit.max_length = 160; _edit.visible = false; _edit.context_menu_enabled = false; _edit.caret_blink = true
	var box := Grit.sheet()
	box.bg_color.a = 0.93; box.set_content_margin_all(6); box.content_margin_left = 10
	for n: String in ["normal", "focus"]: _edit.add_theme_stylebox_override(n, box)
	add_child(_edit)
	_edit.text_submitted.connect(func(s: String) -> void:
		close()
		if Game.session: Game.session.say(s, _squad))
	_edit.focus_exited.connect(close)
	_edit.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_cancel"): close(); _edit.accept_event()
		elif e is InputEventKey and e.pressed and e.keycode == KEY_TAB:
			if Game.session.squad.mine(): _squad = not _squad; _hint()
			_edit.accept_event())
func clear() -> void: _lines.clear(); close(); queue_redraw()
func open() -> void:
	if writing or Game.session == null: return
	writing = true
	_squad = _squad and Game.session.squad.mine() > 0
	_edit.text = ""; _hint(); _edit.add_theme_font_size_override("font_size", Settings.letters(15))
	_edit.visible = true; _edit.grab_focus(); _edit.edit()
func _hint() -> void: _edit.placeholder_text = tr("To the squad. Tab: to everybody") if _squad else tr("To everybody. Tab: to the squad") if Game.session.squad.mine() else tr("To everybody. /help for more")
func close() -> void:
	if not writing: return
	writing = false
	_edit.visible = false; _edit.release_focus()
	queue_redraw()
## slot -1: the game itself.
func add(slot: int, text: String, to: int) -> void:
	var s := Game.session
	if s == null: return
	var who := ""
	if slot >= 0: who = s.name_of(slot) + (" > " + (tr("squad") if to == Session.SQUAD else s.name_of(to)) if to != Session.ALL else "") + ": "
	_lines.append({ "who": who, "text": text, "color": Grit.DUST if slot < 0 else s.color_of(slot), "at": _t })
	if _lines.size() > KEEP: _lines.pop_front()
	queue_redraw()
func _process(dt: float) -> void:
	_t += dt
	if writing or _lines and _t - _lines[-1].at < SECS + 0.2: queue_redraw()
## Where the lowest line may end.
func _foot() -> float:
	var left: Control = get_parent().get_node("Left")
	return left.position.y - 10.0
func _draw() -> void:
	var f := get_theme_default_font()
	var px := Settings.letters(14)
	var y := _foot()
	var w := minf(WIDE, size.x - 40.0)
	if writing:
		_edit.size = Vector2(w, 0); _edit.position = Vector2(16, y - _edit.size.y)
		y -= _edit.size.y + 8.0
	var n := 0
	for i in range(_lines.size() - 1, -1, -1):
		var q := _lines[i]
		var a := 1.0 if writing else clampf(SECS - (_t - q.at), 0.0, 1.0)
		if a <= 0.0 or n >= (OPEN if writing else SHOWN): break
		n += 1
		var p := TextParagraph.new()
		p.width = w
		p.add_string(q.who + q.text, f, px)
		var tall := p.get_size().y
		y -= tall
		if y < 60.0: break
		p.draw_outline(get_canvas_item(), Vector2(16, y), 5, Color(0, 0, 0, 0.75 * a))
		p.draw(get_canvas_item(), Vector2(16, y), Color(q.color if q.who == "" else Grit.BONE, a))
		# The name once more, in its colour.
		if q.who: draw_string(f, Vector2(16, y + p.get_line_ascent(0)), q.who, HORIZONTAL_ALIGNMENT_LEFT, w, px, Color(q.color, a))
		y -= 3.0
