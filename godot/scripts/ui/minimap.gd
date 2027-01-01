class_name Minimap
extends Control
## The round map: the baked picture of the area with everything that moves on top. The top is
## the top of the screen: north, unless the camera turns with the player.

const VIEW := 260.0                # m across
var span := VIEW
var frame := true                  # with a line around it
var _paper := Control.new()        # the picture, in the colours of the menus
var _all := PackedVector2Array()   # its outline
var _box := false                  # with corners
var _half := Vector2.ZERO

func _init() -> void: MapIcons.ready(self); _paper.show_behind_parent = true; _paper.mouse_filter = MOUSE_FILTER_IGNORE; _paper.draw.connect(_draw_paper); add_child(_paper)
func _in(d: Vector2, rim := 0.0) -> bool: return absf(d.x) < _half.x - rim and absf(d.y) < _half.y - rim if _box else d.length() < _half.x - rim
func _hold(d: Vector2, rim: float) -> Vector2: return d.clamp(-_half + Vector2(rim, rim), _half - Vector2(rim, rim)) if _box else d.limit_length(_half.x - rim)
func _edge(rim: float) -> PackedVector2Array:
	var c := size / 2.0
	var h := _half - Vector2(rim, rim)
	if _box: return PackedVector2Array([c - h, c + Vector2(h.x, -h.y), c + h, c + Vector2(-h.x, h.y)])
	var l := PackedVector2Array()
	for i in 64: l.append(c + Vector2.from_angle(i * TAU / 64) * h.x)
	return l
func _draw_paper() -> void:
	var p := Game.player
	if p == null or Game.world.minimap == null: return
	var c := size / 2.0
	var s := maxf(size.x, size.y) / span
	var half := Game.world.half
	_paper.material = Look.map_paint() if Look.kind != "street" else null
	_paper.draw_colored_polygon(_all, Color("1b211d"))
	# The part of the picture under it, cut at the edge of the map.
	var area := Rect2(c + Vector2(-half - p.x, -half + p.y) * s, Vector2(2, 2) * half * s)
	var rect := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
	var under := PackedVector2Array()
	for q in _all: under.append(c + (q - c).rotated(-turn))
	for poly in Geometry2D.intersect_polygons(under, rect):
		var uv := PackedVector2Array()
		for q in poly: uv.append((q - area.position) / area.size)
		for i in poly.size(): poly[i] = c + (poly[i] - c).rotated(turn)
		_paper.draw_colored_polygon(poly, Color.WHITE, uv, Game.world.minimap)
var _first := {}
var _places: Array[Dictionary] = [] # the important ones first
var turn := 0.0                    # of the camera, counter-clockwise

func _process(_dt: float) -> void: if visible: queue_redraw()
func _pin(d: Vector2, col: Color, r: float) -> void:
	d = size / 2.0 + _hold(d.rotated(turn), 8.0)
	draw_circle(d, r + 1.2, Color.BLACK)
	draw_circle(d, r, col)
## As long as nothing more important is drawn there already; at the edge those that are always shown.
var _busy: Array[Vector2] = []
func _icon(d: Vector2, icon: String, px: float, tint := Color.WHITE, always := false) -> void:
	d = _hold(d.rotated(turn), px * 0.5)
	if not always and _busy.any(func(q: Vector2) -> bool: return q.distance_squared_to(d) < px * px * 0.55): return
	_busy.append(d)
	MapIcons.draw(self, icon, size / 2.0 + d, px, tint)
func _draw() -> void:
	var p := Game.player
	if p == null or Game.world.minimap == null: return
	_half = size / 2.0; _box = Look.square or size.x != size.y; _all = _edge(0.0)
	_paper.size = size; _paper.queue_redraw()
	var c := size / 2
	var s := maxf(size.x, size.y) / span         # pixels per metre
	if Game.below.on() or Game.tunnels.on:
		draw_colored_polygon(_all, Color(0.03, 0.03, 0.04, 0.78 if Game.below.on() else 0.5))
		if Game.indoors.on():
			for r: Rooms.Room in Game.indoors.house.rooms:
				var e := PackedVector2Array()
				for q in r.corners(): e.append(c + (Vector2(q.x - p.x, p.y - q.y) * s).rotated(turn))
				if Game.indoors.mall and absf(r.z - p.h) > 2.3: continue
				for part in Geometry2D.intersect_polygons(e, _edge(2.0)): draw_colored_polygon(part, Color("7d97b8") if r.kind != "mall_hall" else Color("a9bfd8"))
		else: for l in Game.below.lines if Game.below.on() else Game.tunnels.lines:
			var tube := PackedVector2Array()
			for q in l: tube.append(c + (Vector2(q.x - p.x, p.y - q.y) * s).rotated(turn))
			for part in Geometry2D.intersect_polyline_with_polygon(tube, _edge(3.0)): draw_polyline(part, Color("7d97b8"), 5.0)
	for d in Game.below.doors:
		var at := (Vector2(d.x - p.x, p.y - d.y) * s).rotated(turn)
		if _in(at, 7.0): MapIcons.draw(self, "metro", c + at, 13.0)
	var goal := Game.route.goal()
	if goal and Game.route.path.size() > 1:
		var way := PackedVector2Array()
		for q in Game.route.path:
			way.append(c + (Vector2(q.x - p.x, p.y - q.y) * s).rotated(turn))
			if way[-1].distance_to(c) > maxf(size.x, size.y) * 1.25: break
		for l in Geometry2D.intersect_polyline_with_polygon(way, _edge(3.0)):
			draw_polyline(l, Color(0, 0, 0, 0.6), 5.5, true)
			draw_polyline(l, goal.color, 3.0, true)
	var dot := func(x: float, y: float, col: Color, r: float) -> void:
		var d := (Vector2(x - p.x, p.y - y) * s).rotated(turn)
		if _in(d, 2.0): draw_circle(c + d, r, col)
	var blink := Settings.blink(2.0)
	if Game.traffic:
		for q in Game.traffic.dots(p.x, p.y, 140.0, false): dot.call(q.x, q.y, Color("5aa0ff"), 2.2)
		for q in Game.traffic.dots(p.x, p.y, 140.0, true): dot.call(q.x, q.y, Color("3ad1c0"), 2.6)
	for v: CarBody in Game.parked.near(p.x, p.y, 140.0): if v.type != "heli" and not Boats.is_boat(v.type): dot.call(v.x, v.y, Color("4a4440") if v.wreck else (Color("8d939a") if v.curb else Color("ffd166")), 1.6 if v.curb else 2.6)
	var k := Game.classic
	for u in k.police:
		dot.call(u.car.x, u.car.y, Color("8d939a") if u.leaving else (Color("ff3b3b") if blink else Color("3b6bff")), 3.4)
		if u.officer: dot.call(u.officer.x, u.officer.y, Color("9fb3ff"), 2.0)
	for u in k.others:
		if Game.indoors.mall and u.side_of == "civil": continue      # half a hundred customers
		var o: RefCounted = u.car if u.car else u.officer
		dot.call(o.x, o.y, (Color("ffffff") if blink or not u.car else Color("ff4a3a")) if u.side_of == "medic" else Color("ff5ad0"), 3.0 if u.car or u.side_of != "medic" else 1.8)
	if k.on:
		for f in Game.weapons.finds: if f.gone <= 0.0: dot.call(f.x, f.y, Color("6fe08a") if Weapons.EXTRAS.has(f.id) else Color("ffb040"), 2.0)
	if k.on and k.tank and p.car != k.tank and not (k.tank_hint > 0.0 and not blink): _icon(Vector2(k.tank.x - p.x, p.y - k.tank.y) * s, "tank", 21.0 if k.tank_hint > 0.0 else 17.0, Color.WHITE, true)
	if Game.feast.left() > 0: for f in Game.feast.dots(): dot.call(f.x, f.y, Game.hex(Seasons.LIST[Game.feast.event].color), 3.0)
	var hunter := Game.helis.hunter
	if hunter:
		var d := Vector2(hunter.car.x - p.x, p.y - hunter.car.y) * s
		_heli((c + _hold(d.rotated(turn), 9.0)), Color("8d939a") if hunter.leaving else Color("ff3b3b") if blink else Color("5b8bff"))
	for v in Game.parked.of(["speedboat", "rowboat", "heli"]):
		if Boats.is_boat(v.type) and not v.wreck:
			var d := (Vector2(v.x - p.x, p.y - v.y) * s).rotated(turn)
			if _in(d, 8.0): MapIcons.draw(self, "boat", c + d, 16.0)
		if v.type == "heli" and not v.wreck:
			var d := Vector2(v.x - p.x, p.y - v.y) * s
			if _in(d.rotated(turn), 8.0): MapIcons.draw(self, "heli", c + d.rotated(turn), 18.0)
	if _places.size() != Game.places.list.size() or _places and not is_same(_first, Game.places.list[0]):
		_first = Game.places.list[0] if Game.places.list else {}
		_places = Game.places.list.duplicate()
		_places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return MapIcons.RANK.find(a.kind) < MapIcons.RANK.find(b.kind))
	_busy.clear()
	for q in _places:
		var mine: bool = Game.places.owned.has(q.id)
		var d := Vector2(q.x - p.x, p.y - q.y) * s
		if mine or _in(d.rotated(turn), 8.0): _icon(d, MapIcons.of(q), 21.0 if mine else 16.0 if q.kind in CityMap.SMALL else 19.0, Color.WHITE, mine)
	var j := Game.jobs
	_icon(Vector2(j.booth_at.x - p.x, p.y - j.booth_at.y) * s, "phone", 20.0 if j.state == "ringing" and blink else 15.0, Color.WHITE if j.state == "ringing" else Color(0.62, 0.72, 0.7), true)
	var t := j.target()
	if t and not t.booth and not t.has("hidden"): _icon(Vector2(t.x - p.x, p.y - t.y) * s, "goal", 22.0, Game.hex(t.color), true)
	if Game.route.marker != Vector2.INF: _pin(Vector2(Game.route.marker.x - p.x, p.y - Game.route.marker.y) * s, CityMap.MARK, 5.0)
	if Game.session: for q: Others.Peer in Game.session.others.shown(): _pin(Vector2(q.x - p.x, p.y - q.y) * s, Game.hex(Others.color(q.slot)), 4.5)
	var arrow := PackedVector2Array()
	for q: Vector2 in [Vector2(10, 0), Vector2(-6, 6), Vector2(-3, 0), Vector2(-6, -6)]: arrow.append(c + q.rotated(turn - p.yaw))
	draw_colored_polygon(arrow, Color("ff7a1a"))
	arrow.append(arrow[0])
	draw_polyline(arrow, Color.BLACK, 1.5, true)
	if not frame: pass
	elif Look.kind == "meridian":
		for i in 60: var v := Vector2.from_angle(i * TAU / 60.0); draw_line(c + v * (_half.x + 1.0), c + v * (_half.x + (6.0 if i % 5 == 0 else 3.5)), Color(Look.AMBER, 0.9 if i % 5 == 0 else 0.55), 1.4, true)
	elif _box: draw_rect(Rect2(Vector2.ZERO, size), Look.EDGE, false, 2.0)
	else: draw_arc(c, _half.x - 1, 0, TAU, 64, Color(1, 1, 1, 0.35), 2.0, true)
	if turn != 0.0:
		var font := get_theme_default_font()
		var q := c + Vector2.UP.rotated(turn) * (_half.x - 11.0)
		draw_circle(q, 9.0, Color(0, 0, 0, 0.75))
		draw_string(font, q + Vector2(-font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2.0, 4.7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffd84a"))
## A turning rotor.
func _heli(at: Vector2, col: Color) -> void:
	draw_circle(at, 6.5, Color(0, 0, 0, 0.7))
	for i in 2:
		var u := Vector2.from_angle(Time.get_ticks_msec() * 0.004 + i * PI / 2.0) * 6.0
		draw_line(at - u, at + u, col, 2.2, true)
	draw_circle(at, 2.2, col)
