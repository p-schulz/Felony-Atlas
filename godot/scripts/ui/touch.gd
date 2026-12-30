class_name TouchControls
extends Control
## Touch controls (port of web/src/play/touch.js). A floating stick on the left points where to
## go; buttons on the right. Screen directions; view_turn is how far the camera is turned from north up.

signal action(name: String)        # use, jump, map, tilt, zoom_in, zoom_out, menu, camera

const TRAVEL := 56.0
const DEAD := 0.2
static var INK: Color:
	get: return Color("f4f1ea") if Look.kind != "sheet" else Look.BONE
static var ACCENT: Color:
	get: return Color("f2a33a") if Look.kind == "street" else Look.AMBER

class Knob:
	var name: String
	var text: String
	var rect: Rect2
	var round_shape := true
	var visible := true
	var finger := -1
	var border := Color(1, 1, 1, 0.32)

var turret := 0.0
var firing := false
var brake := false
var sinking := false               # the button that takes a helicopter down
var tilt_on := false
var view_turn := 0.0
var turned := Vector2.ZERO         # how far a finger beside the buttons was dragged since the last look: turns and tilts the camera
var _eye := -1
var _knobs: Dictionary = {}
var _finger := -1
var _base := Vector2.ZERO
var _off := Vector2.ZERO           # stick deflection in pixels, y down
var pulled := Vector2.ZERO          # what the finger on the weapon button moved since the last frame
var _prev_yaw := NAN
var _ready_hint := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [["use", "Enter"], ["jump", "Jump"], ["fire", "Fire"], ["down", "Down"], ["turret_l", "<"], ["turret_r", ">"], ["map", "Map"], ["app", "App"], ["tilt", "3D"], ["zoom_out", "–"], ["zoom_in", "+"], ["horn", "Horn"], ["radio", "Radio"], ["scan", "Scan"], ["weapon_next", "Arms"], ["duty", "Work"], ["menu", "Menu"]]:
		var k := Knob.new()
		k.name = q[0]; k.text = q[1]
		k.round_shape = q[0] not in ["map", "app", "tilt", "zoom_out", "zoom_in", "horn", "radio", "scan", "weapon_next", "menu", "duty"]
		_knobs[q[0]] = k
	_knobs.fire.border = Color(1, 0.42, 0.35, 0.7)
	resized.connect(_layout)
	_layout()
	set_active(false)
func set_active(on: bool) -> void: visible = on; set_process_input(on); if not on: release()
func portrait() -> bool: return size.y > size.x
## Upright, the bottom strip belongs to the dialog box; the buttons stand above it, and the small
## buttons in a column above those. A low screen (a tablet) has no room for that column: they go
## to the left in pairs, and the map to the right.
const STRIP := 118.0
static func low(s: Vector2, safe: Vector4) -> bool: return s.y - safe.y - safe.w < 762.0
static func column(s: Vector2, safe: Vector4) -> float: return 150.0 + safe.y if low(s, safe) else clampf(s.y / 2 - 190, 150 + safe.y, s.y - safe.w - 612)
func _layout() -> void:
	var s := size
	var safe := Hud.safe_margins(self)
	var br := s - Vector2(12 + safe.z, 14 + safe.w)
	var tall := portrait()
	var tight := tall and low(s, safe)
	var top := column(s, safe)
	if tall: br.y -= STRIP
	var k := 0.82 if tight or (s.y < 480.0 and not tall) else 1.0
	for q: Array in [["use", 0, 0, 88], ["jump", 100, 4, 70], ["fire", 8, 100, 74], ["down", 172, 12, 62], ["turret_l", 150, 88, 52], ["turret_r", 92, 112, 52]]:
		var d: float = q[3] * k
		_knobs[q[0]].rect = Rect2(br - Vector2(q[1] * k + d, q[2] * k + d), Vector2(d, d))
	var util := ["map", "tilt", "scan", "zoom_out", "zoom_in", "horn", "radio"]
	_knobs.weapon_next.rect = Rect2(br - Vector2(96 * k + 48, 104 * k + 40), Vector2(48, 40))
	_knobs.duty.rect = Rect2(br - Vector2(150 * k + 60, 92 * k + 44), Vector2(60, 44))
	for i in util.size():
		if tight: _knobs[util[i]].rect = Rect2(Vector2(10 + safe.x + (i + 1) % 2 * 56, top + (i + 1) / 2 * 48), Vector2(48, 40))
		elif tall: _knobs[util[i]].rect = Rect2(Vector2(s.x - 58 - safe.z, top + i * 48), Vector2(48, 40))
		else: _knobs[util[i]].rect = Rect2(Vector2(s.x / 2 - 164 + i * 56, 8 + safe.y), Vector2(48, 40))
	_knobs.app.rect = Rect2(Vector2(10 + safe.x, top + 192) if tight else Vector2(66 + safe.x, top) if tall else Vector2(s.x / 2 + 228, 8 + safe.y), Vector2(48, 40))
	_knobs.menu.rect = Rect2(Vector2(10 + safe.x, top) if tall else Vector2(s.x / 2 - 220, 8 + safe.y), Vector2(50, 40))
	queue_redraw()

## A finger rests on that button.
func holds(what: String) -> bool: return visible and _knobs[what].finger >= 0
func release() -> void:
	_eye = -1; turned = Vector2.ZERO; _finger = -1; _off = Vector2.ZERO; firing = false; brake = false; sinking = false; turret = 0.0
	for k: Knob in _knobs.values(): k.finger = -1
	queue_redraw()
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED: release()

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch: _touch(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag and e.index == _eye: turned += e.relative
	elif e is InputEventScreenDrag and e.index == _knobs.weapon_next.finger: pulled += e.relative
	elif e is InputEventScreenDrag and e.index == _finger:
		_off = e.position - _base
		if _off.length() > TRAVEL: _base += _off * (1.0 - TRAVEL / _off.length()); _off = e.position - _base     # the base follows the thumb
		queue_redraw()
func _touch(i: int, at: Vector2, down: bool) -> void:
	if down:
		for k: Knob in _knobs.values():
			if not k.visible or _covered(k) or k.finger >= 0 or not k.rect.grow(6).has_point(at): continue
			k.finger = i
			_press(k.name, true)
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
		if at.x >= size.x * 0.58:
			if _eye < 0: _eye = i
		elif _finger < 0: _finger = i; _base = at; _off = Vector2.ZERO
	else:
		if i == _eye: _eye = -1
		if i == _finger: _finger = -1; _off = Vector2.ZERO
		for k: Knob in _knobs.values(): if k.finger == i: k.finger = -1; _press(k.name, false)
	queue_redraw()
func _press(what: String, down: bool) -> void:
	match what:
		"jump":
			brake = down
			if down: action.emit("jump")
		"fire": firing = down
		"down": sinking = down
		"turret_l": turret = 1.0 if down else 0.0
		"turret_r": turret = -1.0 if down else 0.0
		"tilt": if down: action.emit("camera")
		_: if down: action.emit(what)

## The stick as input; null while nothing is held.
func read(p: PlayerBody, dt: float) -> Intent:
	var rate := angle_difference(_prev_yaw, p.yaw) / dt if dt > 0.0 and not is_nan(_prev_yaw) else 0.0
	_prev_yaw = p.yaw
	var mag := minf(1.0, _off.length() / TRAVEL)
	if p.car and p.car.type == "heli":
		var f := Intent.new()
		f.lift = float(brake) - float(sinking)
		if mag >= DEAD: f.move = Vector2(_off.x, -_off.y).rotated(view_turn) / _off.length() * (mag - DEAD) / (1.0 - DEAD)
		return f
	if mag < DEAD:
		if not brake: return null
		return Intent.parked()
	var k := Intent.new()
	k.brake = brake
	var face := atan2(-_off.y, _off.x) + view_turn
	if p.mode == PlayerBody.FOOT:
		k.face = face; k.up = true; k.run = mag > 0.8; k.brake = false
		return k
	var e := angle_difference(p.yaw, face)
	if absf(e) < 2.0 or p.forward_speed() > 2.5:
		# Ahead or to the side: throttle and steer toward the stick, damped by the turn rate.
		k.up = mag > 0.35
		k.steer = clampf((e - 0.3 * rate) / 0.5, -1.0, 1.0)
	else:
		# Behind a slow vehicle: reverse, swinging the tail toward the stick.
		k.down = true
		k.steer = clampf(-(angle_difference(p.yaw + PI, face) - 0.3 * rate) / 0.5, -1.0, 1.0)
	return k

func show_camera(mode: String) -> void:
	tilt_on = mode != "above"
	_knobs.tilt.text = "Turn" if mode == "follow" else "3D"
	queue_redraw()
func sync(driving: bool, use_text: String, use_ready: bool, classic: bool, tank: bool, heli := false, duty := false) -> void:
	var before := [_knobs.use.text, _knobs.jump.text, _ready_hint, _knobs.horn.visible, _knobs.fire.visible, _knobs.turret_l.visible, _knobs.duty.visible, _knobs.duty.text]
	_knobs.use.text = use_text
	_knobs.jump.text = "Up" if heli else "Brake" if driving else "Jump"
	_knobs.down.visible = heli
	_ready_hint = use_ready
	_knobs.fire.visible = classic; _knobs.weapon_next.visible = classic and not tank
	_knobs.duty.visible = duty
	_knobs.duty.text = "Presents" if driving and Magic.is_sleigh(Game.player.car) else "Sleigh" if not driving and Game.magic.on() and not Game.duty.on() and not Game.beat.on else "Work"
	_knobs.horn.visible = driving and not heli; _knobs.radio.visible = driving
	_knobs.turret_l.visible = tank; _knobs.turret_r.visible = tank
	if before != [_knobs.use.text, _knobs.jump.text, _ready_hint, _knobs.horn.visible, _knobs.fire.visible, _knobs.turret_l.visible, _knobs.duty.visible, _knobs.duty.text]: queue_redraw()

var _room := Rect2()
func _covered(k: Knob) -> bool: return _room.has_area() and (get_global_transform_with_canvas() * k.rect).intersects(_room)
func _process(_dt: float) -> void:
	if ChoiceBox.cover != _room: _room = ChoiceBox.cover; queue_redraw()
func _draw() -> void:
	var font := get_theme_default_font()
	for k: Knob in _knobs.values():
		if not k.visible or _covered(k): continue
		var hot: bool = k.finger >= 0 or (k.name == "tilt" and tilt_on)
		var fill := ACCENT if hot else Color(0.063, 0.071, 0.082, 0.55) if Look.kind == "street" else Color(Look.SOOT, 0.6 if Look.kind != "sheet" else 0.8)
		var edge := ACCENT if hot or (k.name == "use" and _ready_hint) else k.border
		var c := k.rect.get_center()
		if k.round_shape:
			draw_circle(c, k.rect.size.x / 2, fill)
			draw_arc(c, k.rect.size.x / 2 - 1, 0, TAU, 48, edge, 2.0, true)
		else:
			var b := StyleBoxFlat.new()
			b.bg_color = fill; b.border_color = edge; b.set_border_width_all(2); b.set_corner_radius_all(8)
			draw_style_box(b, k.rect)
		var fs := 18 if k.text.length() == 1 else 14
		var t := font.get_string_size(Look.loud(tr(k.text)), HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		draw_string(font, c + Vector2(-t.x / 2, fs * 0.36), Look.loud(tr(k.text)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1b1305") if hot else INK)
	if _finger >= 0:
		draw_circle(_base, 56, Color(0.063, 0.071, 0.082, 0.3))
		draw_arc(_base, 55, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
		draw_circle(_base + _off, 25, Color(1, 1, 1, 0.6))
