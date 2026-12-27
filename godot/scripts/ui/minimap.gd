class_name Minimap
extends Control
## The round map: the baked picture of the area with everything that moves on top. The top is
## the top of the screen: north, unless the camera turns with the player.

const VIEW := 260.0                # m across
var turn := 0.0                    # of the camera, counter-clockwise

func _process(_dt: float) -> void: if visible: queue_redraw()
func _pin(d: Vector2, col: Color, r: float, square: bool) -> void:
	d = d.rotated(turn)
	var c := size / 2
	var lim := size.x / 2 - 8
	if d.length() > lim: d = d.normalized() * lim
	if square:
		draw_rect(Rect2(c + d - Vector2(r, r), Vector2(2 * r, 2 * r)), col)
		draw_rect(Rect2(c + d - Vector2(r, r), Vector2(2 * r, 2 * r)), Color.BLACK, false, 1.5)
	else:
		draw_circle(c + d, r + 1.2, Color.BLACK)
		draw_circle(c + d, r, col)
func _draw() -> void:
	var p := Game.player
	if p == null or Game.world.minimap == null: return
	var R := size.x / 2
	var c := size / 2
	var s := size.x / VIEW         # pixels per metre
	var half := Game.world.half
	draw_circle(c, R, Color("1b211d"))
	# The part of the picture under the disc, cut at the edge of the map.
	var pts := PackedVector2Array()
	for i in 64: pts.append(c + Vector2.from_angle(i * TAU / 64) * R)
	var area := Rect2(c + Vector2(-half - p.x, -half + p.y) * s, Vector2(2, 2) * half * s)
	var rect := PackedVector2Array([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y)])
	for poly in Geometry2D.intersect_polygons(pts, rect):
		var uv := PackedVector2Array()
		for q in poly: uv.append((q - area.position) / area.size)
		for i in poly.size(): poly[i] = c + (poly[i] - c).rotated(turn)
		draw_colored_polygon(poly, Color.WHITE, uv, Game.world.minimap)
	if Game.below.on() or Game.tunnels.on:
		draw_circle(c, R, Color(0.03, 0.03, 0.04, 0.78 if Game.below.on() else 0.5))
		if Game.indoors.on():
			for r: Rooms.Room in Game.indoors.house.rooms:
				var e := PackedVector2Array()
				for q in r.corners(): e.append(c + (Vector2(q.x - p.x, p.y - q.y) * s).rotated(turn))
				if Array(e).all(func(q: Vector2) -> bool: return q.distance_to(c) < R - 2.0): draw_colored_polygon(e, Color("7d97b8"))
		else: for l in Game.below.lines if Game.below.on() else Game.tunnels.lines:
			for i in l.size() - 1:
				var a := (Vector2(l[i].x - p.x, p.y - l[i].y) * s).rotated(turn)
				var b := (Vector2(l[i + 1].x - p.x, p.y - l[i + 1].y) * s).rotated(turn)
				var cut := Geometry2D.segment_intersects_circle(a, b, Vector2.ZERO, R - 3.0)
				if a.length() < R - 3.0 or cut >= 0.0:
					var back := Geometry2D.segment_intersects_circle(b, a, Vector2.ZERO, R - 3.0)
					draw_line(c + (a if a.length() < R - 3.0 else a.lerp(b, cut)), c + (b if b.length() < R - 3.0 else b.lerp(a, maxf(back, 0.0))), Color("7d97b8"), 5.0)
	for d in Game.below.doors:
		var at := (Vector2(d.x - p.x, p.y - d.y) * s).rotated(turn)
		if at.length() < R - 5.0: draw_rect(Rect2(c + at - Vector2(3, 3), Vector2(6, 6)), Color("0f9a4d") if Game.below.on() else Color("2f7de0"))
	var goal := Game.route.goal()
	if goal and Game.route.path.size() > 1:
		var way := PackedVector2Array()
		for q in Game.route.path:
			way.append(c + (Vector2(q.x - p.x, p.y - q.y) * s).rotated(turn))
			if way[-1].distance_to(c) > R * 2.5: break
		var disc := PackedVector2Array()
		for i in 32: disc.append(c + Vector2.from_angle(i * TAU / 32) * (R - 3.0))
		for l in Geometry2D.intersect_polyline_with_polygon(way, disc):
			draw_polyline(l, Color(0, 0, 0, 0.6), 5.5, true)
			draw_polyline(l, goal.color, 3.0, true)
	var dot := func(x: float, y: float, col: Color, r: float) -> void:
		var d := (Vector2(x - p.x, p.y - y) * s).rotated(turn)
		if d.length() < R - 2: draw_circle(c + d, r, col)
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
		var o: RefCounted = u.car if u.car else u.officer
		dot.call(o.x, o.y, (Color("ffffff") if blink or not u.car else Color("ff4a3a")) if u.side_of == "medic" else Color("ff5ad0"), 3.0 if u.car or u.side_of != "medic" else 1.8)
	if k.on:
		for f in Game.weapons.finds: if f.gone <= 0.0: dot.call(f.x, f.y, Color("6fe08a") if Weapons.EXTRAS.has(f.id) else Color("ffb040"), 2.0)
	if k.on and k.tank and p.car != k.tank and not (k.tank_hint > 0.0 and not blink): _pin(Vector2(k.tank.x - p.x, p.y - k.tank.y) * s, Color("9bb06a"), 6.5 if k.tank_hint > 0.0 else 5.0, true)
	if Game.feast.left() > 0: for f in Game.feast.dots(): dot.call(f.x, f.y, Game.hex(Seasons.LIST[Game.feast.event].color), 3.0)
	var hunter := Game.helis.hunter
	if hunter:
		var d := Vector2(hunter.car.x - p.x, p.y - hunter.car.y) * s
		_heli((c + d.limit_length(R - 9.0).rotated(turn)), Color("8d939a") if hunter.leaving else Color("ff3b3b") if blink else Color("5b8bff"))
	for v in Game.parked.of(["speedboat", "rowboat", "heli"]):
		if Boats.is_boat(v.type) and not v.wreck:
			var d := (Vector2(v.x - p.x, p.y - v.y) * s).rotated(turn)
			if d.length() < R - 7.0:
				draw_colored_polygon([c + d + Vector2(-6, -1), c + d + Vector2(6, -1), c + d + Vector2(3.5, 4), c + d + Vector2(-3.5, 4)], Color("bfe6ff"))
				draw_colored_polygon([c + d + Vector2(-1, -2), c + d + Vector2(-1, -7), c + d + Vector2(4, -2)], Color("bfe6ff"))
		if v.type == "heli" and not v.wreck:
			var d := Vector2(v.x - p.x, p.y - v.y) * s
			if d.length() < R - 8.0: _heli(c + d.rotated(turn), Color("7fe0d0"))
	for q in Game.places.list:
		var mine := Game.places.owned.has(q.id)
		var d := Vector2(q.x - p.x, p.y - q.y) * s
		if mine or d.length() < R - 8: _pin(d, Game.hex(Places.KINDS[q.kind].color), 4.5 if mine or q.kind in ["garage", "race"] else 2.8, q.kind in ["garage", "race", "house"])
	var j := Game.jobs
	_pin(Vector2(j.booth_at.x - p.x, p.y - j.booth_at.y) * s, Color("ffd040") if j.state == "ringing" and blink else Color("2f7d6d"), 4.5, true)
	var t := j.target()
	if t and not t.booth and not t.has("hidden"): _pin(Vector2(t.x - p.x, p.y - t.y) * s, Game.hex(t.color), 6.0, false)
	if Game.route.marker != Vector2.INF: _pin(Vector2(Game.route.marker.x - p.x, p.y - Game.route.marker.y) * s, CityMap.MARK, 5.0, false)
	if Game.session: for q: Others.Peer in Game.session.others.shown(): _pin(Vector2(q.x - p.x, p.y - q.y) * s, Game.hex(Others.color(q.slot)), 4.5, false)
	var arrow := PackedVector2Array()
	for q: Vector2 in [Vector2(10, 0), Vector2(-6, 6), Vector2(-3, 0), Vector2(-6, -6)]: arrow.append(c + q.rotated(turn - p.yaw))
	draw_colored_polygon(arrow, Color("ff7a1a"))
	arrow.append(arrow[0])
	draw_polyline(arrow, Color.BLACK, 1.5, true)
	draw_arc(c, R - 1, 0, TAU, 64, Color(1, 1, 1, 0.35), 2.0, true)
	if turn != 0.0:
		var font := get_theme_default_font()
		var q := c + Vector2.UP.rotated(turn) * (R - 11.0)
		draw_circle(q, 9.0, Color(0, 0, 0, 0.75))
		draw_string(font, q + Vector2(-font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x / 2.0, 4.7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffd84a"))
## A turning rotor.
func _heli(at: Vector2, col: Color) -> void:
	draw_circle(at, 6.5, Color(0, 0, 0, 0.7))
	for i in 2:
		var u := Vector2.from_angle(Time.get_ticks_msec() * 0.004 + i * PI / 2.0) * 6.0
		draw_line(at - u, at + u, col, 2.2, true)
	draw_circle(at, 2.2, col)
