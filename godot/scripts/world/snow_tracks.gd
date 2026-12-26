class_name SnowTracks
extends Node
## Footprints and tyre tracks in the snow, by whoever really was there. Screen space forgets what leaves the picture,
## so they are kept on a map seen from above: SPAN metres round the player, wrapped at its edges, so that nothing has
## to be moved when the player does. Only what is new is drawn; weather.gdshaderinc presses it into the snow.

const TILE := 4.0                  # m: the map is cleared in squares as they come into reach
const NEAR := 34.0                 # m: how far others leave tracks
enum { CLEAR, SHOE, TYRE, BODY, CRATER }

var span := 48.0 if Settings.light else 64.0
var texels := 1024 if Settings.light else 2048
var view := SubViewport.new()
var _stamps := Node2D.new()
var _fill := Node2D.new()
var _list: Array[Dictionary] = []  # { at (Godot's x, z), size, turn, kind, k, uv }
var _seen := {}                    # who -> { at, side, t, wheels, way }
var _mid := Vector2i(1 << 20, 0)
var _snowed := 0.0
var _others := 0.0
var _filling := false
var _white: ImageTexture
var on := false

func _ready() -> void:
	view.size = Vector2i(texels, texels)
	view.transparent_bg = true; view.disable_3d = true; view.gui_disable_input = true
	view.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var i := Image.create(1, 1, false, Image.FORMAT_RGBA8); i.fill(Color.WHITE); _white = ImageTexture.create_from_image(i)
	var sub := CanvasItemMaterial.new(); sub.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
	_fill.material = sub
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/snow_stamp.gdshader")
	_stamps.material = m
	view.add_child(_fill); view.add_child(_stamps)
	_fill.draw.connect(func() -> void: if _filling: _fill.draw_rect(Rect2(0, 0, texels, texels), Color(1.0 / 255.0, 1.0 / 255.0, 1.0 / 255.0, 1.0)))
	_stamps.draw.connect(_draw_stamps)

func clear() -> void: _mid = Vector2i(1 << 20, 0); _seen.clear(); _list.clear()
func _draw_stamps() -> void:
	var k := texels / span
	for s in _list:
		var at := Vector2(fposmod(s.at.x, span), fposmod(s.at.y, span))
		var r: float = s.size.length() / 2.0
		for ix in 3:
			for iy in 3:
				# Across an edge it comes in on the other side.
				var q := at + Vector2(ix - 1, iy - 1) * span
				if q.x + r < 0.0 or q.y + r < 0.0 or q.x - r > span or q.y - r > span: continue
				_stamps.draw_set_transform(q * k, s.turn, Vector2.ONE)
				_stamps.draw_texture_rect_region(_white, Rect2(-s.size * k / 2.0, s.size * k), s.uv, Color(s.kind / 8.0, s.k, fposmod(s.at.x * 0.37 + s.at.y * 0.71, 1.0), 1.0), false, false)
	_list.clear()

## x, y on the map; turn: the way it points there.
func stamp(x: float, y: float, size: Vector2, turn: float, kind: int, k := 1.0, uv := Rect2(0, 0, 1, 1)) -> void:
	_list.append({ "at": Vector2(x, -y), "size": size, "turn": -turn - PI / 2.0, "kind": kind, "k": k, "uv": uv })
func blast(x: float, y: float, r: float) -> void: if on: stamp(x, y, Vector2(r, r) * 2.0, 0.0, CRATER)

func update(dt: float, mats: Materials) -> void:
	var w := Game.world.weather
	var p := Game.player
	var yes := w.cover > 0.12 and p != null and not Game.world.semantic
	if not yes:
		if on: on = false; clear(); RenderingServer.global_shader_parameter_set("wx_trail_box", Vector4.ZERO)
		return
	if not on: on = true; mats.set_trails(view.get_texture())
	_scroll(Vector2(p.x, -p.y))
	RenderingServer.global_shader_parameter_set("wx_trail_box", Vector4((_mid.x + 0.5) * TILE, (_mid.y + 0.5) * TILE, 1.0 / span, span / 2.0 - TILE))
	# They fade in four minutes; a storm fills them in a minute and a half.
	_snowed += dt * (1.1 + 2.0 * w.snow)
	_filling = _snowed >= 1.0
	if _filling: _snowed = minf(_snowed - 1.0, 1.0)
	if not Game.world.below and p.h > -2.0: _leave(dt, p)
	if _list.is_empty() and not _filling: return
	_fill.queue_redraw(); _stamps.queue_redraw()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
func _scroll(at: Vector2) -> void:
	var m := Vector2i((at / TILE).floor())
	if m == _mid: return
	var half := int(span / TILE / 2.0)
	var fresh: Array[Dictionary] = []
	if maxi(absi(m.x - _mid.x), absi(m.y - _mid.y)) >= half:
		fresh.append({ "at": Vector2(span, span) / 2.0, "size": Vector2(span, span), "turn": 0.0, "kind": CLEAR, "k": 1.0, "uv": Rect2(0, 0, 1, 1) })
	else:
		for x in range(m.x - half, m.x + half):
			for y in range(m.y - half, m.y + half):
				if x >= _mid.x - half and x < _mid.x + half and y >= _mid.y - half and y < _mid.y + half: continue
				fresh.append({ "at": (Vector2(x, y) + Vector2(0.5, 0.5)) * TILE, "size": Vector2(TILE, TILE), "turn": 0.0, "kind": CLEAR, "k": 1.0, "uv": Rect2(0, 0, 1, 1) })
	fresh.append_array(_list); _list = fresh
	_mid = m

func _leave(dt: float, p: PlayerBody) -> void:
	if p.mode == PlayerBody.CAR:
		if not p.aloft: _rolls(p.car, p.car)
	elif Game.tumble.active: _lies(Game.tumble.ped)
	elif not p.air and not p.swim: _walks(p, Vector2(p.x, p.y), p.speed(), 1.0)
	_others += dt
	if _others < 0.08: return
	_others = 0.0
	var k := Game.classic
	if Game.traffic:
		for q: PedBody in Game.traffic.peds_near(p.x, p.y, NEAR):
			if absf(q.h - p.h) > 4.0: continue
			if q.ride: _wheel(["r", q.id], Vector2(q.x + q.ox, q.y + q.oy), 0.09, 0.8)
			else: _walks(["p", q.id], Vector2(q.x + q.ox, q.y + q.oy), 1.4, 0.95)
	for u in k.police + k.others: if u.officer and absf(u.officer.h - p.h) < 4.0 and Vector2(u.officer.x - p.x, u.officer.y - p.y).length() < NEAR: _walks(u.officer, Vector2(u.officer.x, u.officer.y), 2.0, 1.0)
	for d in k.downed: _lies(d.ped)
	for c: CarBody in Game.boxes_near(p.x, p.y, NEAR, p.car):
		if c.rail or c.solid_only or absf(c.h - p.h) > 4.0 or c.type in ["heli", "speedboat", "rowboat"]: continue
		_rolls(["c", c.id] if c.is_simulated() else c, c)
	if _seen.size() > 160:
		for q: Variant in _seen.keys(): if Game.now - _seen[q].t > 3.0 or Game.now < _seen[q].t: _seen.erase(q)

func _of(who: Variant, at: Vector2) -> Dictionary:
	var s: Dictionary = _seen.get(who, {})
	if s.is_empty() or s.at.distance_to(at) > 7.0: s = { "at": at, "side": 1.0, "t": Game.now, "way": 0.0, "wheels": [] }; _seen[who] = s
	s.t = Game.now
	return s
func _walks(who: Variant, at: Vector2, v: float, k: float) -> void:
	var s := _of(who, at)
	var step := (0.95 if v > 3.0 else 0.62) * Game.size
	var way: Vector2 = at - s.at
	while way.length() >= step:
		var u := way.normalized()
		s.at += u * step; s.side = -s.side; way = at - s.at
		var q: Vector2 = s.at + u.orthogonal() * s.side * 0.11 * Game.size
		stamp(q.x, q.y, Vector2(0.24, 0.4) * Game.size, u.angle() + s.side * 0.12, SHOE, k)
func _lies(q: PedBody) -> void:
	if not q.is_limp() or absf(q.h - Game.player.h) > 4.0: return
	var at := Vector2(q.x + q.ox, q.y + q.oy)
	var s := _of(q, at)
	if s.way > 0.0 and s.at.distance_to(at) < 0.25: return
	s.at = at; s.way = 1.0
	stamp(at.x, at.y, Vector2.ONE * 1.3 * Game.size, 0.0, BODY, 0.75)
func _wheel(who: Variant, at: Vector2, wide: float, k: float) -> void:
	var s := _of(who, at)
	var way: Vector2 = at - s.at
	var l := way.length()
	if l < 0.3: return
	var m: Vector2 = (at + s.at) / 2.0
	stamp(m.x, m.y, Vector2(wide / 0.68, l + 0.04), way.angle(), TYRE, k, Rect2(0.0, s.way, 1.0, l))
	s.way = fmod(s.way + l, 64.0); s.at = at
func _rolls(who: Variant, c: CarBody) -> void:
	var u := Vector2.from_angle(c.yaw)
	var side := u.orthogonal()
	if c.is_two_wheeled(): _wheel([who, 0], Vector2(c.x, c.y), 0.12, 0.9); return
	var tank := c.type == "tank"
	for i in 4:
		var a := (0.3 if i < 2 else -0.3) * c.L
		_wheel([who, i], Vector2(c.x, c.y) + u * a + side * (c.W / 2.0 - (0.4 if tank else 0.17) * Game.size) * (1.0 if i % 2 else -1.0), 0.7 if tank else (0.34 if c.type in ["bus", "truck"] else 0.22) * Game.size, 1.0)
