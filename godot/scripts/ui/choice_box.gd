class_name ChoiceBox
extends PanelContainer
## A question with up to five answers: tap or click one, press its number, or step through with
## the weapon keys and confirm with E.

var _col := VBoxContainer.new()
var _shown := {}

func _ready() -> void:
	var box := Grit.sheet()
	box.bg_color.a = 0.93
	add_theme_stylebox_override("panel", box)
	_col.add_theme_constant_override("separation", 6)
	add_child(_col)
	visible = false
func _process(_dt: float) -> void:
	var q: Dictionary = Game.story.asking if Game.story else {}
	visible = not q.is_empty() and not q.get("ring", false)      # those are RingBox's
	if not visible: _shown = {}; return
	if not is_same(q, _shown):
		_shown = q
		# A fixed width: wrapped text needs one to know its height.
		var w := minf(460.0, (get_parent() as Control).size.x - 48.0)
		for c in _col.get_children(): _col.remove_child(c); c.queue_free()
		var t := Label.new()
		t.text = tr(q.text); t.uppercase = true
		t.add_theme_color_override("font_color", Grit.AMBER); t.add_theme_font_override("font", Grit.head()); t.add_theme_font_size_override("font_size", Settings.letters(22))
		_col.add_child(t)
		for i in q.options.size():
			var b := Button.new()
			b.text = "%d   %s" % [i + 1, tr(q.options[i])]
			for k: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var s := StyleBoxFlat.new()
				s.bg_color = Color(Grit.RUST, 0.85) if "pressed" in k else Color(1, 1, 1, 0.12 if k == "hover" else 0.05)
				s.set_content_margin_all(4); s.content_margin_left = 10; b.add_theme_stylebox_override(k, s)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = FOCUS_NONE; b.add_theme_font_size_override("font_size", Settings.letters(16)); b.toggle_mode = true
			b.custom_minimum_size = Vector2(w, 44 if Game.touch else 32); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void: Game.story.choose(i))
			_col.add_child(b)
		if q.has("sub"):
			var l := Label.new()
			l.text = tr(q.sub); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w
			l.add_theme_color_override("font_color", Hud.MUTED); l.add_theme_font_size_override("font_size", Settings.letters(12))
			_col.add_child(l)
	for i in q.options.size(): (_col.get_child(i + 1) as Button).set_pressed_no_signal(i == q.at)
	reset_size()
	position = ((get_parent() as Control).size - size) * Vector2(0.5, 0.42)
