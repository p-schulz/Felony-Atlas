class_name Posters
extends Node3D
## Bills with the player's face. When the police want one badly enough (LEVEL), they are pasted to the walls the
## player is about to pass; when the chase is over they come off again, where nobody looks.

const SHAPE := Vector2(256, 368)
const TALL := 0.95                 # m
const LEVEL := 3
const MOST := 24
const NEAR := 14.0                 # m from the player, at least and at most
const FAR := 48.0
var _sheet := SubViewport.new()
var _paint := Control.new()
var _mat: ShaderMaterial
var _mesh := QuadMesh.new()
var _list: Array[MeshInstance3D] = []
var _wait := 0.0
var _face: Texture2D               # kept: what is drawn has to live until the frame is
var _said := ""                    # what is painted just now

func _init(mats: Materials) -> void:
	_sheet.size = Vector2i(SHAPE * (1.0 if Settings.light else 2.0)); _sheet.size_2d_override = Vector2i(SHAPE); _sheet.size_2d_override_stretch = true
	_sheet.disable_3d = true; _sheet.gui_disable_input = true; _sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_paint.size = SHAPE; _paint.draw.connect(_draw_bill)
	_sheet.add_child(_paint); add_child(_sheet)
	_mat = mats.wet(Materials.shader("poster", { "sheet": _sheet.get_texture() }))
	_mesh.size = Vector2(TALL * SHAPE.x / SHAPE.y, TALL)
func clear() -> void:
	for o in _list: o.queue_free()
	_list.clear(); _wait = 0.0
func count() -> int: return _list.size()
## Painted when somebody wants to see it, and when the price has changed.
func picture() -> Texture2D:
	var now := "%d %s" % [reward(), TranslationServer.get_locale()]
	if now != _said: _said = now; _paint.queue_redraw(); _sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _sheet.get_texture()
static func reward() -> int: return [0, 0, 0, 5000, 20000, 100000][Game.classic.level()]

func update(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.35
	var p := Game.player
	var level := Game.classic.level() if Game.classic.on else 0
	var cam := get_viewport().get_camera_3d()
	var seen := func(at: Vector3) -> bool: return cam != null and cam.is_position_in_frustum(at)
	for i in range(_list.size() - 1, -1, -1):
		var d := _list[i].position.distance_to(World.to_godot(p.x, p.y, p.h))
		if (level == 0 or d > 120.0) and not seen.call(_list[i].position): _list[i].queue_free(); _list.remove_at(i)
	if level < LEVEL or _list.size() >= MOST or p.aloft or Game.world.below or Game.world.inside: return
	picture()
	# Ahead of whoever flees, on a wall beside the way.
	var ahead := Vector2(p.vx, p.vy).angle() if p.speed() > 2.0 else p.yaw
	for tries in 5:
		var at := Vector2(p.x, p.y) + Vector2.from_angle(ahead + randf_range(-0.9, 0.9)) * randf_range(NEAR, FAR)
		var q := wall(at, p.h)
		if q.is_empty() or _list.any(func(o: MeshInstance3D) -> bool: return o.position.distance_to(q.at) < 7.0) or Game.places.list.any(func(s: Dictionary) -> bool: return absf(s.x - q.x) < 3.5 and absf(s.y - q.y) < 3.5): continue
		var o := MeshInstance3D.new()
		o.mesh = _mesh; o.material_override = _mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n: Vector2 = q.n
		o.basis = Basis(Vector3.UP, n.angle() + PI / 2.0) * Basis(Vector3.BACK, randf_range(-0.05, 0.05))
		o.position = q.at
		add_child(o); _list.append(o); return
## A piece of house wall near a point on the ground: { x, y, at, n }, or nothing. It has to be flat for as wide as a bill is.
static func wall(from: Vector2, h: float) -> Dictionary:
	var m := Game.map
	var g := m.height(from.x, from.y, h, 1.5)
	if is_nan(g) or m.height(from.x, from.y, 1e4) > g + 1.0: return {}
	var house := func(q: Vector2) -> bool: var t := m.height(q.x, q.y, 1e4); return not is_nan(t) and t > g + 3.5
	var meet := func(a: Vector2, u: Vector2) -> float:
		for i in range(1, 33):
			if not house.call(a + u * i * 0.4): continue
			var lo := (i - 1) * 0.4
			var hi := i * 0.4
			for k in 6: var c := (lo + hi) / 2.0; if house.call(a + u * c): hi = c
			else: lo = c
			return (lo + hi) / 2.0
		return -1.0
	var a0 := randf() * TAU
	for i in 6:
		var u := Vector2.from_angle(a0 + i * TAU / 6.0)
		var s := u.orthogonal() * 0.45
		var d: Array = [meet.call(from - s, u), meet.call(from, u), meet.call(from + s, u)]
		if d.min() < 0.0 or absf(d[0] + d[2] - 2.0 * d[1]) > 0.05 or absf(d[0] - d[2]) > 0.7: continue
		var way: Vector2 = ((from + s + u * d[2]) - (from - s + u * d[0])).normalized()
		var n := way.orthogonal()
		if n.dot(u) > 0.0: n = -n
		var w: Vector2 = from + u * d[1] + n * 0.05
		var foot := m.height(w.x + n.x * 0.5, w.y + n.y * 0.5, g + 1.0, 1.0)
		if is_nan(foot) or absf(foot - g) > 2.0: continue
		return { "x": w.x, "y": w.y, "n": n, "at": World.to_godot(w.x, w.y, foot + randf_range(1.45, 1.75)) }
	return {}

func _draw_bill() -> void:
	var c := _paint
	if Game.classic == null: return
	Story.character("self")               # reads the script, if nobody has
	var ink := Comic.INK
	var f := Comic.face()
	var g := Look._font(ComicPages.LETTERS)
	c.draw_rect(Rect2(Vector2.ZERO, SHAPE), Color("e6dcc4"))
	for q: Array in [[7.0, 3.0], [12.0, 1.0]]: c.draw_rect(Rect2(Vector2.ONE * q[0], SHAPE - Vector2.ONE * q[0] * 2.0), ink, false, q[1])
	var line := func(text: String, font: Font, px: float, y: float, col: Color) -> void:
		var n := px * minf(1.0, 222.0 / font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x)
		c.draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, SHAPE.x, roundi(n), col)
	line.call(tr("Wanted").to_upper(), f, 76.0, 74.0, ink)
	var pic := Rect2(24, 86, 208, 178)
	c.draw_rect(pic, Color("a01612"))
	Look.rays(c, pic.get_center() + Vector2(0, 88), 200.0, -PI, 0.0, 9, Color(ink, 0.35))
	if _face == null: _face = load("res://assets/comic/f-self-hard.webp")
	var face := _face
	# Head and shoulders of a figure of 1000 x 1200.
	var part := Rect2(Vector2(180, 95), Vector2(640, 640.0 * pic.size.y / pic.size.x))
	c.draw_texture_rect_region(face, pic, Rect2(part.position * face.get_width() / 1000.0, part.size * face.get_width() / 1000.0))
	c.draw_rect(pic, ink, false, 2.0)
	line.call(str(Story.data.characters.self.full).to_upper(), f, 40.0, 300.0, ink)
	line.call(tr("For driving, mostly"), g, 17.0, 318.0, ink)
	c.draw_rect(Rect2(24, 325, 208, 28), Color("a01612"))
	line.call(tr("Reward: %s") % Game.money_text(reward()), g, 23.0, 347.0, Color("e6dcc4"))
