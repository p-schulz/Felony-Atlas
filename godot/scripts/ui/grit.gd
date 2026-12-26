class_name Grit
extends RefCounted
## The look of everything printed over the game: bone on soot, condensed capitals, worn edges.

const BONE := Color("e8e1d2")
const DUST := Color("978f81")
const ASH := Color("5d574e")
const AMBER := Color("eaa53c")
const RUST := Color("c4462a")
const SOOT := Color("0c0b0c")
const GREEN := Color("a3bf7c")
const PLATE := Color("16325c")     # street signs

static var _faces := {}

## text: Oswald. head: Bebas Neue. Both lie with the shop signs.
static func text() -> Font: return _font("oswald")
static func head() -> Font: return _font("bebas-neue")
static func _font(id: String) -> Font:
	if not _faces.has(id):
		var f: FontFile = load("res://assets/fonts/signs/%s.woff2" % id)
		f.fallbacks = [Signs.font(), ThemeDB.fallback_font] as Array[Font]
		_faces[id] = f
	return _faces[id]
static func wide(f: Font, s: String, px: float) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * px / 64.0

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = text()
	return t
## A dark sheet with one rusty edge.
static func sheet(edge := RUST, pad := 12.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(SOOT, 0.86); b.border_color = edge
	b.border_width_left = 3
	b.set_content_margin_all(pad); b.content_margin_left = pad + 3.0
	return b
## A stroke of a dry brush from the left: ragged at its end, a little uneven above and below.
static func stroke(on: CanvasItem, r: Rect2, c: Color, id := 0) -> void:
	if r.size.x < 1.0: return
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var x := r.position.x + r.size.x * i / n
		top.append(Vector2(x, r.position.y + r.size.y * 0.09 * _rough(id + i)))
		low.append(Vector2(x, r.end.y - r.size.y * 0.09 * _rough(id + i + 40)))
	for i in 7: top.append(Vector2(r.end.x + r.size.y * (0.75 * _rough(id + i + 80) - 0.1), lerpf(top[n].y, low[n].y, (i + 0.5) / 7.0)))
	low.reverse(); top.append_array(low)
	on.draw_colored_polygon(top, c)
	# Bristles that ran dry.
	for i in 4:
		var y := r.position.y + r.size.y * (0.2 + 0.2 * i)
		var x := r.position.x + r.size.x * (0.45 + 0.4 * _rough(id + i + 120))
		on.draw_line(Vector2(x, y), Vector2(r.end.x, y + r.size.y * 0.04), Color(0, 0, 0, 0.22), maxf(0.5, r.size.y * 0.035))
static func _rough(i: int) -> float: return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
## The side view of a weapon from its boxes, so that it always looks like the one in the hand.
static func weapon(on: CanvasItem, id: String, box: Rect2, c: Color) -> void:
	var parts: Array[Rect2] = []
	if id == "fist":
		for i in 4: parts.append(Rect2(0.1 + i * 0.055, 0.0, 0.05, 0.13))
		parts.append(Rect2(0.0, 0.05, 0.13, 0.05)); parts.append(Rect2(0.09, 0.14, 0.24, 0.1)); parts.append(Rect2(0.14, 0.24, 0.17, 0.06))
	else: for m: Array in Weapons.MODELS.get(id, []): parts.append(Rect2(-m[0] - m[3] / 2.0, -m[1] - m[4] / 2.0, m[3], m[4]))
	if parts.is_empty(): return
	var all := parts[0]
	for p in parts: all = all.merge(p)
	var k := minf(minf(box.size.x / all.size.x, box.size.y / all.size.y), 165.0)
	var at := Vector2(box.end.x - all.size.x * k, box.get_center().y - all.size.y * k / 2.0)
	for pass_ in 2: for p in parts:
		var r := Rect2(at + (p.position - all.position) * k, p.size * k)
		if pass_: on.draw_rect(r, c)
		else: on.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
