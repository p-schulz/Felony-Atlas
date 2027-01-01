class_name ChoiceBox
extends PanelContainer
## A question with up to five answers: tap or click one, press its number, or step through with
## the weapon keys and confirm with E. Controller: D-pad or left stick, A takes, B leaves (Gamepad.answer).

var _col := VBoxContainer.new()
var _shown := {}
var _as := ""                      # the controller's buttons as they are named below the answers; "": none in use
static var cover := Rect2()         # where it is on the screen: buttons for the thumbs make room (Touch)

func _ready() -> void:
	Look.clothe(self, ["panel"], "RUST", 12.0, 0.93)
	Settings.changed.connect(func(k: String) -> void: if k == "theme": _shown = {})
	_col.add_theme_constant_override("separation", 6)
	add_child(_col)
	visible = false
func _process(_dt: float) -> void:
	var q: Dictionary = Game.story.asking if Game.story else {}
	visible = not q.is_empty() and not q.get("ring", false)      # those are RingBox's
	if not visible: _shown = {}; cover = Rect2(); return
	var as_now := _buttons(q)
	if not is_same(q, _shown) or as_now != _as:
		_shown = q; _as = as_now
		# A fixed width: wrapped text needs one to know its height.
		var w := minf(460.0, (get_parent() as Control).size.x - 48.0)
		for c in _col.get_children(): _col.remove_child(c); c.queue_free()
		var t := Label.new()
		t.text = tr(q.text); t.uppercase = Look.caps
		t.add_theme_color_override("font_color", Look.AMBER); t.add_theme_font_override("font", Look.head()); t.add_theme_font_size_override("font_size", Look.letters(22, true))
		_col.add_child(t)
		for i in q.options.size():
			var b := Button.new()
			b.text = ("" if _as else str(i + 1) + "   ") + tr(q.options[i])
			for k: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var s := StyleBoxFlat.new()
				s.bg_color = (Look.PICK if Look.kind == "sheet" else Color(Look.RUST, 0.85)) if "pressed" in k else Color(Look.BONE, 0.14 if k == "hover" else 0.06)
				s.set_content_margin_all(4); s.content_margin_left = 10; b.add_theme_stylebox_override(k, s)
			for k: String in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(k, Look.BONE)
			for k: String in ["font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, Look.ON)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = FOCUS_NONE; b.add_theme_font_size_override("font_size", Look.letters(16)); b.toggle_mode = true
			b.custom_minimum_size = Vector2(w, 44 if Game.touch else 32); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void: Game.story.choose(i))
			_col.add_child(b)
		if q.has("sub"):
			var l := Label.new()
			l.text = tr(q.sub); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w
			l.add_theme_color_override("font_color", Look.BONE if q.has("loud") else Look.DUST); l.add_theme_font_size_override("font_size", Look.letters(15 if q.has("loud") else 12))
			_col.add_child(l)
		if _as:
			var l := Label.new()
			l.text = _as; l.add_theme_color_override("font_color", Look.DUST); l.add_theme_font_size_override("font_size", Look.letters(14))
			_col.add_child(l)
	for i in q.options.size(): (_col.get_child(i + 1) as Button).set_pressed_no_signal(i == q.at)
	reset_size()
	position = ((get_parent() as Control).size - size) * Vector2(0.5, 0.42)
	cover = get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size)
func _buttons(q: Dictionary) -> String:
	if not Game.pad_active: return ""
	var free := Gamepad.idle(Game.player)
	var s := "%s%s %s     %s %s" % [Signs.plate(JOY_BUTTON_DPAD_UP), Signs.plate(JOY_BUTTON_DPAD_DOWN), tr("Choose"), Signs.plate(Keys.yes()) if free else Signs.pad(JOY_BUTTON_Y), tr("Take it")]
	return s + "     %s %s" % [Signs.plate(Keys.no()), tr("Leave")] if free and (q.get("leave", -1) >= 0 or q.phone) else s
