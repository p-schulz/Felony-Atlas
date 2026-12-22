class_name StartMenu
extends PanelContainer
## The start screen: which map, and how to play it. The choices are kept (Settings).

signal play(path: String)

var _status := Label.new()
var _bar := ProgressBar.new()
var _start := Button.new()
var _maps: Array[Dictionary] = []
var _pick := OptionButton.new()
var _xmas: CheckBox
var _weather: OptionButton

func _choice(parent: Node, label: String, key: String, options: Array, tip := "") -> OptionButton:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.add_theme_color_override("font_color", Hud.MUTED); l.add_theme_font_size_override("font_size", 13)
	var o := OptionButton.new()
	for q: Array in options: o.add_item(q[1]); o.set_item_metadata(-1, q[0])
	for i in o.item_count: if o.get_item_metadata(i) == Settings.get_value(key): o.select(i)
	o.item_selected.connect(func(i: int) -> void: Settings.put(key, o.get_item_metadata(i)))
	o.tooltip_text = tip
	box.add_child(l); box.add_child(o); parent.add_child(box)
	return o
func _check(parent: Node, label: String, key: String, tip := "") -> CheckBox:
	var c := CheckBox.new()
	c.text = label; c.tooltip_text = tip
	c.add_theme_color_override("checkbox_unchecked_color", Color(4, 4, 4))
	c.button_pressed = Settings.get_value(key)
	c.toggled.connect(func(on: bool) -> void: Settings.put(key, on))
	parent.add_child(c)
	return c

func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.078, 0.09, 0.11, 0.92); sb.border_color = Color("303741"); sb.set_border_width_all(1); sb.set_corner_radius_all(10); sb.set_content_margin_all(20)
	add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	scroll.add_child(col)
	var title := Label.new()
	title.text = "Felony Atlas"
	title.add_theme_font_size_override("font_size", 28)
	col.add_child(title)
	_text(col, "Walk around a real city, take over a vehicle from the traffic and drive it, seen from above. A phone booth at the start hands out jobs.", 14)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 12)
	col.add_child(top)
	_start.text = "  Play  "
	_start.custom_minimum_size = Vector2(120, 42)
	for q: Array in [["normal", Color("f2a33a")], ["hover", Color("ffb75a")], ["pressed", Color("d88d28")], ["focus", Color("f2a33a")]]:
		var b := StyleBoxFlat.new()
		b.bg_color = q[1]; b.set_corner_radius_all(6)
		if q[0] == "focus": b.draw_center = false; b.border_color = Color.WHITE; b.set_border_width_all(2)
		_start.add_theme_stylebox_override(q[0], b)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: _start.add_theme_color_override(c, Color("1b1305"))
	_start.pressed.connect(func() -> void: play.emit(_maps[_pick.selected].path))
	top.add_child(_start); top.add_child(_pick)
	refresh_maps()
	_pick.item_selected.connect(func(i: int) -> void: Settings.put("map", _maps[i].id))
	var rows := HFlowContainer.new()
	rows.add_theme_constant_override("h_separation", 14); rows.add_theme_constant_override("v_separation", 8)
	col.add_child(rows)
	_choice(rows, "Traffic around you", "traffic_radius", [[150, "150 m"], [250, "250 m"], [400, "400 m"], [600, "600 m"], [0, "Whole map"]], "Vehicles and people are simulated only this far around you (Y in the game)")
	_choice(rows, "Time of day", "time", [["dawn", "Dawn"], ["day", "Day"], ["dusk", "Dusk"], ["night", "Night"]])
	_weather = _choice(rows, "Weather", "weather", [["cycle", "Changing"], ["clear", "Clear"], ["fog", "Fog"], ["rain", "Rain"], ["storm", "Heavy rain"], ["snow", "Snow"], ["blizzard", "Blizzard"]])
	if not Settings.touch: _choice(rows, "Controls", "controls", [["standard", "Mouse aim"], ["turn", "Turn and walk"]], "Mouse aim: you face the crosshair, W A S D move on screen. Turn and walk: A / D turn, W / S walk (L in the game)")
	var checks := HFlowContainer.new()
	checks.add_theme_constant_override("h_separation", 14)
	col.add_child(checks)
	_check(checks, "Classic mode", "classic", "Heat, police, a pistol and a parked tank (K in the game)")
	_check(checks, "Shadows", "shadows", "Sun shadows from buildings, trees and vehicles (O in the game)")
	_check(checks, "Glow and colour grade", "glow", "Bloom around lights, strongest at night (B in the game)")
	_check(checks, "Retro pixel style", "retro", "R in the game")
	_check(checks, "Blood and splatter", "blood", "Stains when people are run over, shot or caught in a blast (U in the game)")
	_xmas = _check(checks, "Christmas mode", "xmas", "24 December, snow that stays and lights in the street trees at night")
	_xmas.toggled.connect(func(on: bool) -> void: _weather.disabled = on)
	_weather.disabled = _xmas.button_pressed
	_status.add_theme_color_override("font_color", Hud.MUTED)
	_status.text = "WASD or arrows move, E enters a vehicle or answers the phone, Shift runs, Space jumps." if not Settings.touch else "Stick on the left, buttons on the right."
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	_bar.max_value = 1.0; _bar.show_percentage = false; _bar.custom_minimum_size.y = 6; _bar.visible = false
	col.add_child(_bar)
	_text(col, "Map data © OpenStreetMap contributors, ODbL (openstreetmap.org/copyright). Elevation from Terrain Tiles.", 12)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()
	_start.grab_focus.call_deferred()
func _text(parent: Node, s: String, fs: int) -> void:
	var l := Label.new()
	l.text = s; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Hud.MUTED); l.add_theme_font_size_override("font_size", fs)
	parent.add_child(l)
func _layout() -> void:
	var s := get_viewport_rect().size
	size = Vector2(minf(600, s.x - 24), minf(460 if s.x > 560 else 640, s.y - 24))
	position = (s - size) / 2
func refresh_maps() -> void:
	_maps = MapPackage.list()
	_pick.clear()
	for m in _maps:
		var km: float = 2.0 * m.half / 1000.0
		_pick.add_item("%s, %s" % [m.title, "%.1f × %.1f km" % [km, km] if km >= 1.0 else "%d × %d m" % [2 * m.half, 2 * m.half]])
		if m.id == Settings.get_value("map"): _pick.select(_pick.item_count - 1)
	_start.disabled = _maps.is_empty()
func progress(text: String, share: float) -> void:
	_status.text = text + " ..."
	_bar.visible = true; _bar.value = share
	_start.disabled = true
func failed(text: String) -> void:
	_status.text = text
	_bar.visible = false
	_start.disabled = _maps.is_empty()
