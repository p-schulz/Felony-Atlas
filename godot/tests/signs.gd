extends Control
## All pictures of Signs on one sheet: godot --path . res://tests/signs.tscn -- out=/tmp/signs.png
func _ready() -> void:
	theme = Grit.theme()
	var f: Font = Signs.font()
	var a := Signs._of("xbox:0")
	Signs.fit(3.0); print(Signs._px, " ", f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)); Signs.fit(1.5); print(Signs._px, " ", f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 20))
	var out := ""
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("out="): out = arg.substr(4)
	var col := VBoxContainer.new(); add_child(col)
	var back := ColorRect.new(); back.color = Color("1c1a1a"); back.set_anchors_preset(PRESET_FULL_RECT); add_child(back); move_child(back, 0)
	for px: int in [14, 20, 32]:
		for kind: String in ["xbox", "sony", "nintendo"]:
			var l := Label.new(); l.add_theme_font_size_override("font_size", px)
			l.text = "Press " + " ".join(range(0, 4).map(func(b: int) -> String: return Signs._of("%s:%d" % [kind, b]))) + " or " + " ".join([7, 8, 9, 10, 11, 12, 13, 14, 100, 101, 102, 103].map(func(b: int) -> String: return Signs._of("%s:%d" % [kind, b]))) + " now."
			col.add_child(l)
		var k := Label.new(); k.add_theme_font_size_override("font_size", px)
		k.text = "Press " + " ".join(["E", "Space", "Caps Lock", "Ü", ","].map(func(b: String) -> String: return Signs._of("key:" + b))) + " or " + " ".join(range(1, 6).map(func(b: int) -> String: return Signs.mouse(b))) + " now."
		col.add_child(k)
	await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw
	if out: get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
