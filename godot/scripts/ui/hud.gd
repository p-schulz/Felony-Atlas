class_name Hud
extends Control
## Everything shown over the game: mode and speed, money, heat and health, the objective with its
## clock, banners, the arrow to a target off screen, the crosshair, clock and map.

static var ACCENT: Color:
	get: return Look.AMBER
static var MUTED: Color:
	get: return Look.role("AIR2")

@onready var minimap: Minimap = $Minimap
@onready var dialog: DialogBox = $Dialog
var comic := Comic.new()
var impact := Impact.new()
var tally := Tally.new()
var wheel := Wheel.new()
var chat := Chat.new()
var arrow := { }                   # { at, angle, color, text } or empty
var tags: Array[Dictionary] = []   # signs that hang in the air: { at, lines, color, shout }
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
var _obj_head: Label
var _obj_place: Label
var _obj_steps: Control
var _where := ""                   # where the target is, looked up twice a second
var _where_at := 0.0
var _street := ""                  # the name on the plate
var _street_left := 0.0
var _street_look := 0.0
var _clock: Label
var _frames := Label.new()
var toast := Toast.new()
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _place: VBoxContainer
var _place_name: Label
var _place_sub: Label
var _note: Label
var _overlay := Control.new()
var _under := Control.new()         # the boxes that some styles put under figures
var _reach := 0.0                  # and how far left they go
var _foot := 0.0                   # where the figures at the upper right end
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
	theme = Look.theme()
	_under.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _under.mouse_filter = MOUSE_FILTER_IGNORE; _under.draw.connect(_draw_under)
	add_child(_under); move_child(_under, 0)
	var left := _column(PRESET_TOP_LEFT, false)
	left.name = "Left"
	left.add_theme_constant_override("separation", 0)
	_mode = _label(left, 15); Look.ink(_mode, "AIR3", false, true, true)
	_speed = _label(left, 38); Look.ink(_speed, "AIR", false, false, true)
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
	_district = _label(left, 13); Look.ink(_district, "AIR2", false, false, true)
	_money = _label(self, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT); Look.ink(_money, "MONEY", false, false, true)
	_clock = _label(self, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT); Look.ink(_clock, "AIR", false, false, true)
	_credit = _label(self, 10, Color(1, 1, 1, 0.55))
	_credit.text = tr("© OpenStreetMap contributors")
	_objective = PanelContainer.new()
	Look.clothe(_objective, ["panel"])
	_objective.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_objective)
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 1)
	_objective.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	_obj_head = _label(row, 24); Look.ink(_obj_head, "BONE", true, true, true); _obj_head.size_flags_horizontal = SIZE_EXPAND_FILL; _obj_head.clip_text = true
	_obj_time = _label(row, 24); Look.ink(_obj_time, "AMBER", true, false, true)
	_obj_label = _label(card, 15); Look.ink(_obj_label, "BONE", false, false, true); _obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_place = _label(card, 12); Look.ink(_obj_place, "DUST", false, true, true); _obj_place.clip_text = true
	_obj_steps = Control.new(); _obj_steps.custom_minimum_size.y = 9; _obj_steps.mouse_filter = MOUSE_FILTER_IGNORE
	_obj_steps.draw.connect(func() -> void:
		var j: Dictionary = Game.jobs.job
		var n: int = j.steps.size() if Game.jobs.state == "active" else 0
		var w := minf(26.0, (_obj_steps.size.x + 4.0) / maxi(1, n) - 4.0)
		for i in n: _obj_steps.draw_rect(Rect2(i * (w + 4.0), 5, w, 3), Look.AMBER if i < j.i else Look.BONE if i == j.i else Color(Look.BONE, 0.16)))
	card.add_child(_obj_steps)
	_place = _column(PRESET_CENTER_TOP)
	_place_name = _label(_place, 34, Color("f4f1ea"), HORIZONTAL_ALIGNMENT_CENTER); _place_name.uppercase = true
	_place_sub = _label(_place, 14, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner = _column(PRESET_CENTER)
	_banner_title = _label(_banner, 40, Color("f4f1ea"), HORIZONTAL_ALIGNMENT_CENTER); _banner_title.uppercase = true
	_banner_sub = _label(_banner, 17, Color("f2d7a0"), HORIZONTAL_ALIGNMENT_CENTER)
	_note = _label(self, 14, Color("eef0f2"), HORIZONTAL_ALIGNMENT_CENTER)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_frames.position = Vector2(6, 2); _frames.add_theme_font_size_override("font_size", 14); _frames.add_theme_color_override("font_outline_color", Color.BLACK); _frames.add_theme_constant_override("outline_size", 4); add_child(_frames)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	add_child(impact); Game.impact = impact
	add_child(comic)
	add_child(toast)
	add_child(ChoiceBox.new())
	add_child(RingBox.new())
	add_child(tally); Game.tally = tally
	add_child(wheel)
	add_child(chat)
	_place.modulate.a = 0.0; _banner.visible = false; _objective.visible = false; _note.visible = false
	Bus.banner.connect(func(title: String, sub: String, kind: String) -> void:
		if Comic.enabled(): comic.splash(title, sub, kind); _banner_left = 0.0; return
		_banner_title.text = tr(title); _banner_sub.text = tr(sub); _banner_sub.visible = sub != ""
		_banner_title.add_theme_color_override("font_color", { "good": Color("8ef0a0"), "bad": Color("ff6a5a"), "wasted": Color("ff6a5a"), "busted": Color("ff6a5a") }.get(kind, Color("f4f1ea")))
		_banner.visible = true
		_banner_left = maxf(2.6, sub.length() * 0.06))
	Bus.district.connect(func(n: String, parents: String) -> void:
		_district.text = ", ".join([n, parents]) if parents else n
		if Comic.enabled(): comic.card(n, parents); return
		_place_name.text = n; _place_sub.text = parents
		_place_left = 3.4)
	Bus.note.connect(func(t: String) -> void: _note.text = tr(t); _note.visible = true; _note_left = 2.0)
	resized.connect(_layout)
	_layout.call_deferred()

func _layout() -> void:
	for q: Array in [[_obj_label, 15], [_obj_place, 12], [_note, 14], [_banner_sub, 17], [_place_sub, 14]]: (q[0] as Label).add_theme_font_size_override("font_size", Look.letters(q[1]))
	for q: Array in [[_mode, 15], [_district, 13], [_clock, 15], [_place_name, 34], [_banner_title, 40]]: (q[0] as Label).add_theme_font_size_override("font_size", Look.px(q[1]))
	for l: Label in [_obj_head, _obj_time]: l.add_theme_font_size_override("font_size", Look.px(24, true))
	var s := size
	var m := safe_margins(self)
	var touch := Game.touch
	var portrait := s.y > s.x
	# With a mouse the mission card has the upper left corner and the speed stands below it.
	$Left.position = Vector2(12 if touch else 16, 10 if touch else roundi(s.y - 110)) + Vector2(m.x, m.y)
	_money.add_theme_font_size_override("font_size", Look.px(24 if touch else 30))
	_speed.add_theme_font_size_override("font_size", Look.px(28 if touch else 38))
	# On an upright phone the figures on the right need their half.
	_district.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if touch and portrait else TextServer.OVERRUN_NO_TRIMMING
	_district.custom_minimum_size.x = maxf(90.0, s.x - 250.0 - m.x - m.z) if touch and portrait else 0.0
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
	_objective.position = Vector2(at.x + d + 10 if touch and portrait else (s.x - w) / 2, (152.0 if portrait else 56.0) + m.y)
	if touch and not portrait: _objective.size.x = minf(w, 330.0); _objective.position.x = (s.x - _objective.size.x) / 2
	elif not touch: _objective.size.x = 330.0; _objective.position = Vector2(16, 16)
	tally.position = _objective.position; tally.custom_minimum_size.x = minf(w, 240.0)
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
		_obj_head.text = tr(Game.jobs.job.title)
		_obj_steps.visible = Game.jobs.job.steps.size() > 1; _obj_steps.queue_redraw()
		if Game.now - _where_at > 0.5 or Game.now < _where_at:
			_where_at = Game.now
			_where = "" if t.has("hidden") else "%s · %d m" % [Game.jobs.place_name(t.x, t.y), roundi(Vector2(t.x - p.x, t.y - p.y).length())]
		_obj_place.text = _where; _obj_place.visible = _where != "" and not Game.touch
		if _objective.size.y > _objective.get_combined_minimum_size().y + 1.0: _objective.size.y = 0.0
		_obj_time.text = "" if left == INF else "%d:%02d" % [int(maxf(0, left)) / 60, int(maxf(0, left)) % 60]
		_obj_time.add_theme_color_override("font_color", Color("ff5a4a") if left < 15.0 else ACCENT)
	if k.on: _overlay.queue_redraw()
	# A new street puts up its sign, for as long as one needs to read it.
	if absf(Game.now - _street_look) > 0.35:
		_street_look = Game.now
		var i := -1 if p.aloft or p.swim or Game.below.on() else Game.map.near_lane(p.x, p.y, 9.0, true)
		var n: String = Game.map.lane(i).name if i >= 0 else ""
		if n and n != _street: _street = n; _street_left = 4.0

func _process(dt: float) -> void:
	_banner_left -= dt; _place_left -= dt; _note_left -= dt; _street_left -= minf(dt, 0.1)
	if _banner_left <= 0.0: _banner.visible = false
	if _note_left <= 0.0: _note.visible = false
	_place.modulate.a = clampf(_place_left / 0.8, 0.0, 1.0)
	if not Game.touch: $Left.position.y = size.y - 24.0 - $Left.get_combined_minimum_size().y - (dialog.size.y + 6.0 if dialog.visible else 0.0)
	_overlay.queue_redraw(); if Look.boxed or _boxed: _under.queue_redraw()
	_frames.visible = Settings.get_value("show_fps")
	if _frames.visible: _frames.text = "%d" % Engine.get_frames_per_second()

## Some styles do not let figures stand on the street.
var _boxed := false
func _draw_under() -> void:
	_boxed = Look.boxed
	if not _boxed: return
	var id := _under.get_canvas_item()
	if _money.visible:
		var r := _money.position.x + _money.size.x
		var w := maxf(maxf(196.0, r - _reach) if _foot > 0.0 else 0.0, _money.get_theme_default_font().get_string_size(_money.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _money.get_theme_font_size("font_size")).x + 16.0)
		Look.frame(id, Rect2(r - w - 2.0, _money.position.y - 2.0, w + 10.0, maxf(_foot, _money.position.y + _money.size.y) - _money.position.y + 8.0))
	var left: Rect2 = Rect2($Left.position, $Left.get_combined_minimum_size())
	if left.size.x > 8.0: Look.frame(id, left.grow_individual(10, 6, 12, 6))
	if _clock.visible and _clock.text:
		var w := _clock.get_theme_default_font().get_string_size(_clock.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _clock.get_theme_font_size("font_size")).x
		Look.frame(id, Rect2(_clock.position.x + _clock.size.x - w - 10.0, _clock.position.y - 3.0, w + 20.0, _clock.size.y + 6.0))
## The enamel sign at the corner.
func _plate(f: Font) -> void:
	if _street_left <= 0.0 or _street == "": return
	var px := 17
	var w := f.get_string_size(_street, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 30.0
	var a := clampf(minf(_street_left / 0.5, (4.0 - _street_left) / 0.2), 0.0, 1.0)
	# On a phone below the buttons and the mission card.
	var y := 12.0
	if Game.touch: y = maxf(60.0 if size.x > size.y else 152.0, _objective.get_rect().end.y + 8.0 if _objective.visible else 0.0)
	y -= 14.0 * (1.0 - a)
	var r := Rect2(roundf((size.x - w) / 2.0), y, roundf(w), 30)
	_overlay.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.5 * a))
	_overlay.draw_rect(r, Color(Grit.PLATE, a)); _overlay.draw_rect(r.grow(-3.0), Color(0.93, 0.94, 0.92, a), false, 1.5)
	for q: Vector2 in [Vector2(8, 15), Vector2(w - 8, 15)]: _overlay.draw_circle(r.position + q, 1.8, Color(0.75, 0.75, 0.72, a), true, -1.0, true)
	_overlay.draw_string(f, r.position + Vector2(15, 21.5), _street, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.96, 0.96, 0.93, a))
func _tags(f: Font) -> void:
	for t in tags: tag(_overlay, f, t, size, Settings.letters(13), Vector2(8, 60))
## One sign, painted on whatever is there: the HUD or a film. room: what stays free at the upper left.
static func tag(o: CanvasItem, f: Font, t: Dictionary, size_: Vector2, px: float, room: Vector2) -> void:
	var u := px / 13.0
	var line := px + 4.0 * u
	var w := 0.0
	for l: String in t.lines: w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x)
	var r := Rect2(t.at + Vector2(-w / 2 - 9 * u, -26.0 * u - t.lines.size() * line), Vector2(w + 18 * u, t.lines.size() * line + 8 * u))
	r.position = r.position.clamp(room, (size_ - r.size - Vector2(8, maxf(8.0, room.y if room.x == 0.0 else 8.0))).max(room))
	var shout: bool = t.get("shout", false)
	# Films look the same whatever the menus wear.
	var film := f == Grit.text()
	var old: bool = film or Look.kind == "street"
	var ground := Grit.SOOT if old else Look.SOOT
	var paper := (Color(Grit.BONE, 0.96) if old else Look.AMBER) if shout else Color(ground, 0.82 if old or Look.kind != "sheet" else 0.95)
	if r.end.y < t.at.y: o.draw_colored_polygon([Vector2(t.at.x - 6 * u, r.end.y - 0.5), Vector2(t.at.x + 6 * u, r.end.y - 0.5), t.at + Vector2(0, -8 * u)], paper)
	o.draw_rect(r, paper)
	if not shout: o.draw_rect(Rect2(r.position, Vector2(r.size.x, 2 * u)), t.color)
	var well: float = t.get("health", -1.0)      # of someone in our squad
	if well >= 0.0: o.draw_rect(Rect2(r.position.x, r.end.y - 3 * u, r.size.x * well, 3 * u), Color("ff5a4a") if well < 0.3 else Color("6fd36f"))
	for i in t.lines.size():
		var c: Color = ground if shout else ((Grit.BONE if old else Look.BONE) if i == 0 else t.color if i == t.lines.size() - 1 else Grit.DUST if old else Look.DUST)
		o.draw_string(f, r.position + Vector2(9 * u, px + 5 * u + i * line), t.lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), c)
func _word(f: Font, at: Vector2, text: String, c: Color, free := false) -> void:
	if free or not Look.boxed: _overlay.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(12), 4, Color(0, 0, 0, 0.55))
	_overlay.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(12), c)
func _long(f: Font, text: String) -> float: return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(12)).x
func _bar(y: float, name: String, share: float, col: Color) -> void:
	var r := _money.position.x + _money.size.x
	var f := get_theme_default_font()
	name = Look.say(name)
	share = clampf(share, 0.0, 1.0)
	_word(f, Vector2(r - 128 - 8 - _long(f, name), y + 9), name, MUTED)
	match Look.kind:
		"meridian":        # a hairline and where it stands
			_overlay.draw_rect(Rect2(r - 120, y + 4, 120, 2), Color(1, 1, 1, 0.3)); _overlay.draw_rect(Rect2(r - 120, y + 4, 120 * share, 2), Color.WHITE if share > 0.3 else col)
			_overlay.draw_rect(Rect2(r - 121 + 120 * share, y, 2, 10), Look.AMBER)
		"telemetry":       # ten blocks
			for i in 10: _overlay.draw_rect(Rect2(r - 120 + i * 12, y, 10, 9), Look.EDGE); _overlay.draw_rect(Rect2(r - 120 + i * 12, y, 10 * clampf(share * 10.0 - i, 0.0, 1.0), 9), col)
		"sheet": _overlay.draw_rect(Rect2(r - 120, y + 1, 120, 8), Look.EDGE, false, 1.0); _overlay.draw_rect(Rect2(r - 120, y + 1, 120 * share, 8), Look.BONE if share > 0.3 else col)
		_: _overlay.draw_rect(Rect2(r - 120, y, 120, 9), Color(0, 0, 0, 0.35)); _overlay.draw_rect(Rect2(r - 120, y, 120 * share, 9), col)
## The battery of the scanner, and the frame of its picture.
func _cells() -> void:
	var s := Game.scanner
	var at := Vector2(size.x / 2.0 - 58.0, 118.0 if Game.touch else 58.0)
	for i in int(Scanner.CELLS):
		var r := Rect2(at + Vector2(i * 30, 0), Vector2(26, 8))
		_overlay.draw_rect(r, Color(0, 0, 0, 0.5)); _overlay.draw_rect(Rect2(r.position, Vector2(26.0 * clampf(s.cells - i, 0.0, 1.0), 8)), Color("7fe0d8") if s.cells >= i + 1 else Color("4a7f80"))
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		var c := Vector2(18, 18) + q * (size - Vector2(36, 36))
		var u := Vector2.ONE - q * 2.0
		_overlay.draw_line(c, c + Vector2(u.x * 34, 0), Color("7fe0d8", 0.8), 2.0); _overlay.draw_line(c, c + Vector2(0, u.y * 34), Color("7fe0d8", 0.8), 2.0)
func _draw_overlay() -> void:
	var f := get_theme_default_font()
	var k := Game.classic
	if Game.scanner and Game.scanner.on: _cells()
	_foot = 0.0; _reach = size.x
	if k and k.on and Game.player:
		var y := _money.position.y + (_money.get_theme_font_size("font_size") + 16)
		var r := _money.position.x + _money.size.x
		var hot := k.level() > 0 and k.seen < 1.0
		for i in 5:
			var x := r - (5 - i) * 19
			var col := Color(Look.BONE, 0.14 if Look.kind == "street" else 0.22)
			if i < k.level(): col = Color("3a6bff") if hot and Settings.blink(2.0) else Color("ff4a3a")
			var pts := PackedVector2Array()
			for q: Vector2 in [Vector2(0.5, 0), Vector2(1, 0.18), Vector2(0.92, 0.7), Vector2(0.5, 1), Vector2(0.08, 0.7), Vector2(0, 0.18)]: pts.append(Vector2(x, y) + q * Vector2(15, 17))
			match Look.kind:
				"meridian": _overlay.draw_rect(Rect2(x, y + 7, 15, 4), col)
				"sheet", "telemetry": _overlay.draw_rect(Rect2(x + 1, y + 3, 13, 12), col, i < k.level() or Look.kind == "telemetry", -1.0 if i < k.level() or Look.kind == "telemetry" else 1.0)
				_: _overlay.draw_colored_polygon(pts, col)
		if k.level() > 0 and k.seen > 2.0: _word(f, Vector2(r - 103 - _long(f, Look.say(tr("HEAT") + "  " + tr("SEARCHING"))) - 6, y + 13), Look.say(tr("SEARCHING")), ACCENT)
		_word(f, Vector2(r - 103 - _long(f, Look.say(tr("HEAT"))), y + 13), Look.say(tr("HEAT")), MUTED)
		_bar(y + 25, tr("HEALTH"), k.health / 100.0, Color("ff5a4a") if k.health < 30.0 else Color("6fd36f"))
		var c := Game.player.car
		y += 41
		if k.armour > 0.0: _bar(y, tr("ARMOUR"), k.armour / 100.0, Color("7fb2e8")); y += 16
		if c: _bar(y, tr("VEHICLE"), Classic.hp_of(c) / Classic.max_hp(c), Color("e2b04a")); y += 16
		if c and Fuel.on() and Fuel.needs(c): _bar(y, tr("TANK"), Game.fuel.left(c), Color("9be022") if Game.fuel.left(c) > 0.12 or Settings.blink(1.5) else Color("ff5a4a")); y += 16
		if Game.player.swim or Game.player.breath < 0.99: _bar(y, tr("BREATH"), Game.player.breath, Color("5ad0ff") if Game.player.breath > 0.3 or Settings.blink(2.0) else Color("ff5a4a")); y += 16
		if c == null or c.type != "tank":
			var id := Game.weapons.current
			var bare: bool = Game.sandbox.on and Game.sandbox.tool != "weapon"
			var n: int = Game.weapons.ammo.get(id, -1)
			var big := Look.head()
			var left := r
			if n >= 0 and not bare:
				var few: bool = n <= maxi(1, Weapons.LIST[id].load / 5)
				var tall := Look.px(34, true)
				left -= big.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
				if not Look.boxed: _overlay.draw_string_outline(big, Vector2(left, y + 32), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 5, Color(0, 0, 0, 0.6))
				_overlay.draw_string(big, Vector2(left, y + 32), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color("ff5a4a") if few else Look.BONE)
				left -= 10.0
			if not bare: Grit.weapon(_overlay, id, Rect2(left - 92, y + 4, 92, 32), Look.BONE)
			var arms := Game.sandbox.label() if bare else tr(Weapons.LIST[id].name)
			_word(f, Vector2(r - _long(f, arms), y + 52), arms, ACCENT)
			y += 56
		_foot = y
		_reach = r - 103 - _long(f, Look.say(tr("HEAT") + ("  " + tr("SEARCHING") if k.level() > 0 and k.seen > 2.0 else ""))) - 12.0
	_tags(f)
	_plate(f)
	if k and k.down == "help" and Game.session:
		var t := tr("SOMEBODY CAN HELP YOU UP: %d") % Game.session.squad.left()
		_word(f, Vector2((size.x - _long(f, t)) / 2, size.y * 0.42), t, ACCENT, true)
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
