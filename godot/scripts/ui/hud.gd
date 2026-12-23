class_name Hud
extends Control
## Everything shown over the game: mode and speed, money, heat and health, the objective with its
## clock, banners, the arrow to a target off screen, the crosshair, clock and map.

const ACCENT := Color("f2a33a")
const MUTED := Color("a4adb7")

@onready var minimap: Minimap = $Minimap
@onready var dialog: DialogBox = $Dialog
var comic := Comic.new()
var arrow := { }                   # { at, angle, color, text } or empty
var cross := Vector2.INF
var cross_color := Color.WHITE

var _mode: Label
var _speed: Label
var _limit: Control                # the round sign next to it
var _district: Label
var _money: Label
var _objective: PanelContainer
var _obj_label: Label
var _obj_time: Label
var _clock: Label
var toast := Toast.new()
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _place: VBoxContainer
var _place_name: Label
var _place_sub: Label
var _note: Label
var _overlay := Control.new()
var _banner_left := 0.0
var _place_left := 0.0
var _note_left := 0.0
var _credit: Label

## Screen edges kept free of notches: left, top, right, bottom, in interface pixels.
static func safe_margins(c: Control) -> Vector4:
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var k := c.size.x / maxf(1.0, screen.x)
	return Vector4(safe.position.x, safe.position.y, screen.x - safe.end.x, screen.y - safe.end.y) * k

func _label(parent: Node, fs: int, col := Color("eef0f2"), align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1); l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("outline_size", 4); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	l.horizontal_alignment = align
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
func _column(preset: LayoutPreset, center := true) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.set_anchors_preset(preset)
	if center: c.grow_horizontal = GROW_DIRECTION_BOTH; c.grow_vertical = GROW_DIRECTION_BOTH
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var left := _column(PRESET_TOP_LEFT, false)
	left.name = "Left"
	left.add_theme_constant_override("separation", 0)
	_mode = _label(left, 15, ACCENT); _mode.uppercase = true
	_speed = _label(left, 38)
	_limit = Control.new()
	_limit.custom_minimum_size = Vector2(34, 34); _limit.mouse_filter = MOUSE_FILTER_IGNORE
	_limit.draw.connect(func() -> void:
		var c := Vector2(17, 17)
		var n := roundi(Game.cameras.limit / 5.0) * 5 if Game.cameras.limit > 9.0 else roundi(Game.cameras.limit)
		var fast := Game.player != null and Game.player.speed() * 3.6 > Game.cameras.limit + Cameras.EASY
		_limit.draw_circle(c, 16.0, Color("c8281e"), true, -1.0, true); _limit.draw_circle(c, 11.8, Color("ffd9d0") if fast else Color("f4f4f0"), true, -1.0, true)
		var f := _limit.get_theme_default_font()
		var px := 13 if n < 100 else 10
		_limit.draw_string(f, Vector2(17 - f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, 17 + px * 0.37), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("15181a")))
	left.add_child(_limit)
	_district = _label(left, 13, MUTED)
	_money = _label(self, 30, Color("8ef0a0"), HORIZONTAL_ALIGNMENT_RIGHT)
	_clock = _label(self, 15, Color("eef0f2"), HORIZONTAL_ALIGNMENT_RIGHT)
	_credit = _label(self, 10, Color(1, 1, 1, 0.55))
	_credit.text = tr("© OpenStreetMap contributors")
	_objective = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.063, 0.071, 0.082, 0.82); sb.border_color = Color("303741"); sb.set_border_width_all(1); sb.set_corner_radius_all(6)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 5; sb.content_margin_bottom = 5
	_objective.add_theme_stylebox_override("panel", sb)
	_objective.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_objective)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_objective.add_child(row)
	_obj_label = _label(row, 14); _obj_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_time = _label(row, 18, ACCENT)
	_place = _column(PRESET_CENTER_TOP)
	_place_name = _label(_place, 34, Color("f4f1ea"), HORIZONTAL_ALIGNMENT_CENTER); _place_name.uppercase = true
	_place_sub = _label(_place, 14, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner = _column(PRESET_CENTER)
	_banner_title = _label(_banner, 40, Color("f4f1ea"), HORIZONTAL_ALIGNMENT_CENTER); _banner_title.uppercase = true
	_banner_sub = _label(_banner, 17, Color("f2d7a0"), HORIZONTAL_ALIGNMENT_CENTER)
	_note = _label(self, 14, Color("eef0f2"), HORIZONTAL_ALIGNMENT_CENTER)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	add_child(comic)
	add_child(toast)
	add_child(ChoiceBox.new())
	_place.modulate.a = 0.0; _banner.visible = false; _objective.visible = false; _note.visible = false
	Bus.banner.connect(func(title: String, sub: String, kind: String) -> void:
		if Comic.enabled(): comic.splash(title, sub, kind); _banner_left = 0.0; return
		_banner_title.text = tr(title); _banner_sub.text = tr(sub); _banner_sub.visible = sub != ""
		_banner_title.add_theme_color_override("font_color", { "good": Color("8ef0a0"), "bad": Color("ff6a5a"), "wasted": Color("ff6a5a"), "busted": Color("ff6a5a") }.get(kind, Color("f4f1ea")))
		_banner.visible = true
		_banner_left = maxf(2.6, sub.length() * 0.06))
	Bus.district.connect(func(n: String, parents: String) -> void:
		_district.text = ", ".join([n, parents]) if parents else n
		_place_name.text = n; _place_sub.text = parents
		_place_left = 3.4)
	Bus.note.connect(func(t: String) -> void: _note.text = tr(t); _note.visible = true; _note_left = 2.0)
	resized.connect(_layout)
	_layout.call_deferred()

func _layout() -> void:
	var s := size
	var m := safe_margins(self)
	var touch := Game.touch
	var portrait := s.y > s.x
	$Left.position = Vector2(12 if touch else 16, 10 if touch else 14) + Vector2(m.x, m.y)
	_money.add_theme_font_size_override("font_size", 24 if touch else 30)
	_speed.add_theme_font_size_override("font_size", 28 if touch else 38)
	_money.size = Vector2(260, 40)
	_money.position = Vector2(s.x - 276 - m.z, 8 + m.y)
	var d := 220.0
	var at := Vector2(s.x - 236, s.y - 236)
	if touch:
		d = 112.0 if portrait else 104.0
		at = Vector2(12 + m.x, 104 + m.y)
		# Upright it sits in the upper corner, under the name of the district.
		if portrait: d = 84.0 if TouchControls.low(s, m) else 116.0; at.y = 60 + m.y
	minimap.size = Vector2(d, d); minimap.position = at
	minimap.visible = Settings.get_value("minimap")
	_clock.visible = not touch
	_clock.size = Vector2(300, 22); _clock.position = Vector2(s.x - 316, s.y - 264)
	_credit.position = Vector2(8 + m.x, s.y - (152 if touch and portrait else 18) - m.w)
	var w := minf(640.0, s.x - (24.0 if touch else 520.0))
	w = maxf(w, 260.0)
	if touch and portrait: w = s.x - at.x - d - 20 - m.z
	_objective.size = Vector2(w, 0)
	_objective.position = Vector2(at.x + d + 10 if touch and portrait else (s.x - w) / 2, (116.0 if portrait else 56.0) + m.y)
	_place.position.y = s.y * 0.22
	_banner.position.y = s.y * 0.30
	_note.size = Vector2(s.x, 20); _note.position = Vector2(0, s.y * 0.62)
	# The dialog box stands on the bottom edge and grows upward. Upright, a phone has a strip for
	# it below the buttons.
	if not touch:
		var dw := minf(680, s.x - 272)
		dialog.place(maxf(16, (s.x - 240 - dw) / 2), dw, 16)
	elif portrait: dialog.place(8, s.x - 16, 8 + m.w, true)
	else: dialog.place(124 + m.x, s.x - 354, 14 + m.w)

func refresh() -> void:
	var p := Game.player
	var k := Game.classic
	if p.rides: _mode.text = tr("At the lever") if Game.ride.driving else tr("On board"); _speed.text = "%d km/h" % roundi(p.speed() * 3.6)
	elif p.mode == PlayerBody.CAR:
		_mode.text = tr("Flying" if p.car.type == "heli" else "At the oars" if p.car.type == "rowboat" else "At the helm" if p.car.type == "speedboat" else "Riding" if p.car.is_two_wheeled() else "Driving") + " · " + tr(Game.car_name(p.car))
		if p.car.type == "heli": _mode.text += " · %d m" % roundi(p.h - Helis.top_below(p.x, p.y, 0.0))
		_speed.text = "%d km/h" % roundi(p.speed() * 3.6)
	else: _mode.text = tr("Swimming") if p.swim else tr("On foot")
	_speed.visible = p.mode == PlayerBody.CAR
	_limit.visible = _speed.visible and Game.cameras.limit > 0.0
	if _limit.visible: _limit.queue_redraw()
	_money.text = Game.money_text(Game.money)
	_clock.text = ("%s %s  %s" % [tr(Atlas.DAYS[Atlas.weekday()]), Daylight.clock_text(Game.world.hour), tr(Game.world.weather.label())]).strip_edges()
	var t := Game.jobs.target()
	_objective.visible = not t.is_empty() and not t.booth       # the ringing phone says so in the dialog box
	if _objective.visible:
		var left := Game.jobs.time_left()
		_obj_label.text = t.label
		_obj_time.text = "" if left == INF else "%d:%02d" % [int(maxf(0, left)) / 60, int(maxf(0, left)) % 60]
		_obj_time.add_theme_color_override("font_color", Color("ff5a4a") if left < 15.0 else ACCENT)
	if k.on: _overlay.queue_redraw()

func _process(dt: float) -> void:
	_banner_left -= dt; _place_left -= dt; _note_left -= dt
	if _banner_left <= 0.0: _banner.visible = false
	if _note_left <= 0.0: _note.visible = false
	_place.modulate.a = clampf(_place_left / 0.8, 0.0, 1.0)
	_overlay.queue_redraw()

func _bar(y: float, name: String, share: float, col: Color) -> void:
	var r := _money.position.x + _money.size.x
	var f := get_theme_default_font()
	_overlay.draw_string(f, Vector2(r - 128 - 8 - f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y + 9), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	_overlay.draw_rect(Rect2(r - 120, y, 120, 9), Color(0, 0, 0, 0.35))
	_overlay.draw_rect(Rect2(r - 120, y, 120 * clampf(share, 0, 1), 9), col)
func _draw_overlay() -> void:
	var f := get_theme_default_font()
	var k := Game.classic
	if k and k.on and Game.player:
		var y := _money.position.y + (_money.get_theme_font_size("font_size") + 16)
		var r := _money.position.x + _money.size.x
		var hot := k.level() > 0 and k.seen < 1.0
		for i in 5:
			var x := r - (5 - i) * 19
			var col := Color(1, 1, 1, 0.14)
			if i < k.level(): col = Color("3a6bff") if hot and (Time.get_ticks_msec() / 250) % 2 == 1 else Color("ff4a3a")
			var pts := PackedVector2Array()
			for q: Vector2 in [Vector2(0.5, 0), Vector2(1, 0.18), Vector2(0.92, 0.7), Vector2(0.5, 1), Vector2(0.08, 0.7), Vector2(0, 0.18)]: pts.append(Vector2(x, y) + q * Vector2(15, 17))
			_overlay.draw_colored_polygon(pts, col)
		if k.level() > 0 and k.seen > 2.0: _overlay.draw_string(f, Vector2(r - 103 - f.get_string_size(tr("HEAT") + "  " + tr("SEARCHING"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x - 6, y + 13), tr("SEARCHING"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)
		_overlay.draw_string(f, Vector2(r - 103 - f.get_string_size(tr("HEAT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y + 13), tr("HEAT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
		_bar(y + 25, tr("HEALTH"), k.health / 100.0, Color("ff5a4a") if k.health < 30.0 else Color("6fd36f"))
		var c := Game.player.car
		y += 41
		if k.armour > 0.0: _bar(y, tr("ARMOUR"), k.armour / 100.0, Color("7fb2e8")); y += 16
		if c: _bar(y, tr("VEHICLE"), Classic.hp_of(c) / Classic.max_hp(c), Color("e2b04a")); y += 16
		if c and Fuel.on() and Fuel.needs(c): _bar(y, tr("TANK"), Game.fuel.left(c), Color("9be022") if Game.fuel.left(c) > 0.12 or int(Game.now * 3.0) % 2 else Color("ff5a4a")); y += 16
		if Game.player.swim or Game.player.breath < 0.99: _bar(y, tr("BREATH"), Game.player.breath, Color("5ad0ff") if Game.player.breath > 0.3 or int(Game.now * 4.0) % 2 else Color("ff5a4a")); y += 16
		if c == null or c.type != "tank":
			var arms := Game.weapons.label()
			var at := Vector2(r - f.get_string_size(arms, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, y + 13)
			_overlay.draw_string_outline(f, at, arms, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.6))
			_overlay.draw_string(f, at, arms, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ACCENT)
	if arrow:
		if dialog.visible and dialog.get_rect().grow(16).has_point(arrow.at): arrow.at.y = dialog.position.y - 48
		var d := Vector2.from_angle(arrow.angle)
		var n := d.orthogonal()
		var pts := PackedVector2Array([arrow.at + d * 14, arrow.at - d * 14 + n * 9, arrow.at - d * 14 - n * 9])
		_overlay.draw_colored_polygon(pts, arrow.color)
		pts.append(pts[0])
		_overlay.draw_polyline(pts, Color(0, 0, 0, 0.8), 1.5, true)
		var w := f.get_string_size(arrow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_overlay.draw_string_outline(f, arrow.at + Vector2(-w / 2, 30), arrow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7))
		_overlay.draw_string(f, arrow.at + Vector2(-w / 2, 30), arrow.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if cross != Vector2.INF:
		_overlay.draw_arc(cross, 14, 0, TAU, 40, Color(0, 0, 0, 0.5 * cross_color.a), 4.0, true)
		_overlay.draw_arc(cross, 14, 0, TAU, 40, cross_color, 2.0, true)
		for q: Vector2 in [Vector2(5, 0), Vector2(0, 5)]:
			_overlay.draw_line(cross - q, cross + q, Color(0, 0, 0, 0.5 * cross_color.a), 4.0)
			_overlay.draw_line(cross - q, cross + q, cross_color, 2.0)
