class_name Toast
extends Control
## The card that slides in when an achievement is unlocked, one after the other.

const SECS := 5.5
const WIDE := 372.0
const HIGH := 82.0

var _queue: Array[String] = []
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Bus.achieved.connect(func(id: String) -> void: _queue.append(id))
func clear() -> void: _queue.clear(); _t = 0.0; queue_redraw()
func _process(dt: float) -> void:
	if _queue.is_empty(): return
	if _t == 0.0 and Game.sound: Game.sound.ui("title", -8.0)
	_t += dt
	if _t > SECS: _t = 0.0; _queue.pop_front()
	queue_redraw()
func _line(at: Vector2, text: String, font: Font, px: int, most: float, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if w > most: px = maxi(8, floori(px * most / w))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
func _draw() -> void:
	if _queue.is_empty() or _t <= 0.0: return
	var q: Dictionary = Feats.LIST[_queue[0]]
	var m := Hud.safe_margins(self)
	var k := minf(1.0, (size.x - 24.0 - m.x - m.z) / WIDE)
	var slide := ease(clampf(minf(_t / 0.35, (SECS - _t) / 0.3), 0.0, 1.0), 0.3)
	draw_set_transform(Vector2(lerpf(-WIDE * k - 10.0, 12.0 + m.x, slide), (maxf(190.0, size.y * 0.2) if size.y > size.x else size.y * 0.2) + m.y), 0.0, Vector2.ONE * k)
	draw_rect(Rect2(0, 0, WIDE, HIGH), Comic.INK)
	draw_rect(Rect2(3, 3, WIDE - 6, HIGH - 6), Comic.PAPER, false, 1.5)
	draw_rect(Rect2(0, 0, 74, HIGH), Comic.RED)
	# A sun that rises.
	for i in 9:
		var a := PI + PI * i / 8.0
		var far := 0.55 + 0.45 * clampf(_t * 2.6 - i * 0.16, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(37, HIGH - 12), Vector2(37 + cos(a - 0.08) * 32.0 * far, HIGH - 12 + sin(a - 0.08) * 56.0 * far), Vector2(37 + cos(a + 0.08) * 32.0 * far, HIGH - 12 + sin(a + 0.08) * 56.0 * far)]), Comic.INK)
	var most := WIDE - 96.0
	_line(Vector2(84, 23), tr("Achievement").to_upper(), Look._font(ComicPages.LETTERS), 14, most, Comic.PAPER.darkened(0.2))
	_line(Vector2(84, 47), tr(q.name), Comic.face(), 27, most, Comic.PAPER)
	_line(Vector2(84, 69), tr("Cheat unlocked: %s") % tr(Feats.CHEATS[q.cheat].name), Look._font(ComicPages.LETTERS), 14, most, Color("b9ad98"))
