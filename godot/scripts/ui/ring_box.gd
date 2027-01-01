class_name RingBox
extends Control
## The question of someone who stands in front of you: up to six answers in a ring round it.
## Click or tap one, press its number, or turn with the weapon keys, the right stick or
## the D-pad and confirm with E, or A on a controller. The same questions as ChoiceBox shows, those with `ring` set.

const OUT := 178.0
const IN := 92.0
var _k := 1.0
var _open := 0.0
var _of := {}

func _ready() -> void: visible = false; mouse_filter = MOUSE_FILTER_STOP
func _process(dt: float) -> void:
	var q: Dictionary = Game.story.asking if Game.story else {}
	visible = q.get("ring", false)
	if not visible: _of = {}; return
	if not is_same(q, _of): _of = q; _open = 0.0
	_open = minf(1.0, _open + dt * 6.0)
	var all := (get_parent() as Control).size
	_k = minf(1.0, minf(all.x - (104.0 if Game.touch and all.y > all.x else 24.0), all.y - 24.0) / (2.0 * OUT))
	size = Vector2.ONE * 2.0 * OUT * _k
	position = (all - size) * Vector2(0.5, 0.46)
	var stick: Vector2 = Game.main.pad.right() if Game.pad_active else Vector2.ZERO
	if stick.length() > 0.6: q.at = _part(stick)
	queue_redraw()
func _part(d: Vector2) -> int:
	var n: int = _of.options.size()
	return posmod(roundi((d.angle() + PI / 2.0) / TAU * n), n)
func _has_point(p: Vector2) -> bool: return p.distance_to(size / 2.0) < OUT * _k
func _gui_input(e: InputEvent) -> void:
	if _of.is_empty() or not (e is InputEventMouse or e is InputEventScreenTouch): return
	var d: Vector2 = e.position - size / 2.0
	accept_event()
	if d.length() < IN * _k: return
	_of.at = _part(d)
	if e.is_pressed() and (e is InputEventScreenTouch or e.button_index == MOUSE_BUTTON_LEFT): Game.story.choose(_of.at)
func _draw() -> void:
	if _of.is_empty(): return
	var c := size / 2.0
	var n: int = _of.options.size()
	var f := Look.text()
	var grown := ease(_open, 0.4)
	draw_set_transform(c, 0.0, Vector2.ONE * _k * lerpf(0.8, 1.0, grown))
	draw_circle(Vector2.ZERO, IN - 3.0, Color(Look.SOOT, 0.9 * grown), true, -1.0, true)
	for i in n:
		var mid := i * TAU / n - PI / 2.0
		var half := PI / n - 0.02
		var on: bool = i == _of.at
		var pts := PackedVector2Array()
		for s in 17: pts.append(Vector2.from_angle(mid - half + s * half / 8.0) * (OUT if on else OUT - 6.0))
		for s in 17: pts.append(Vector2.from_angle(mid + half - s * half / 8.0) * IN)
		draw_colored_polygon(pts, Color(Look.RUST, 0.93) if on else Color(Look.SOOT, 0.8 * grown))
		var at := Vector2.from_angle(mid) * (IN + OUT) / 2.0
		_text(Look.head(), at + Vector2(0, -10), (Signs.plate(Keys.yes()) if on else "") if Game.pad_active else str(i + 1), Look.px(24, true), 60.0, 1, Look.ON if on else Look.AMBER)
		_text(f, at + Vector2(0, 8), tr(_of.options[i]), Look.px(13), 78.0, 2, Look.ON if on else Look.BONE)
	draw_arc(Vector2.ZERO, IN - 3.0, 0, TAU, 64, Look.RUST, 2.0, true)
	var lines := tr(_of.text) + "\n" + tr(_of.get("sub", ""))
	var h := f.get_multiline_string_size(lines, HORIZONTAL_ALIGNMENT_CENTER, 142.0, Look.px(12)).y
	draw_multiline_string(f, Vector2(-71.0, -h / 2.0 + 12.0), lines, HORIZONTAL_ALIGNMENT_CENTER, 142.0, Look.px(12), 8, Look.BONE)
	draw_set_transform(Vector2.ZERO)
func _text(f: Font, at: Vector2, s: String, px: int, w: float, lines: int, c: Color) -> void:
	draw_multiline_string(f, at + Vector2(-w / 2.0, px * 0.4), s, HORIZONTAL_ALIGNMENT_CENTER, w, px, lines, c)
