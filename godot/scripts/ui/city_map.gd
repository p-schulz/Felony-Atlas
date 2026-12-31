class_name CityMap
extends Control
## The whole city on the screen: places, vehicles worth having, who holds which district, and the way
## to a marker. The game waits meanwhile. Mouse, fingers, keys and controller all move and mark.

static var INK: Color:
	get: return Color("f4f1ea") if Look.kind == "street" else Look.BONE
static var PAPER: Color:
	get: return Color(0.063, 0.071, 0.082, 0.9) if Look.kind == "street" else Color(Look.SOOT, 0.93)
const MARK := Color("ff4fd8")
const LETTER := { "garage": "G", "guns": "W", "food": "F", "medic": "+", "clothes": "C", "jewel": "J", "house": "H", "race": "R", "firm": "$", "office": "$", "depot": "$", "buyer": "B", "station": "P", "clinic": "+", "stop": "U", "trader": "%", "bank": "$", "fuel": "L", "rank": "T", "wash": "S", "bar": "D", "barber": "Y" }
const SMALL: Array[String] = ["food", "medic", "clothes", "bar", "barber"]      # shown from closer up only

signal closed

var at := Vector2.ZERO             # map frame, what the middle shows
var k := 1.0                       # interface pixels per metre
var _fingers := {}
var _moved := 0.0
var _drag := false
var _mouse := Vector2.INF
var _held := {}
var _knobs := {}                   # name -> Rect2
var _sheet := Control.new()         # the map itself, in the colours of the menus
var deeds := false                 # the player's crimes, where they happened
var _pick := Callable()            # someone asks for a place: called with it, or with INF

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	_sheet.show_behind_parent = true; _sheet.mouse_filter = MOUSE_FILTER_IGNORE; _sheet.draw.connect(_draw_map); add_child(_sheet)
	set_process(false); set_process_input(false)
func open(pick := Callable()) -> void:
	_pick = pick
	var p := Game.player
	at = Vector2(p.x, p.y)
	k = clampf(minf(size.x, size.y) / 620.0, _least(), 6.0)
	_fingers.clear(); _drag = false; _mouse = Vector2.INF; _held.clear()
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): _held[b] = true
	visible = true; set_process(true); set_process_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.sound.hush(true)
	queue_redraw()
func close() -> void:
	if not visible: return
	visible = false; set_process(false); set_process_input(false)
	Game.sound.hush(false)
	closed.emit()
	_answer(Vector2.INF)
func _answer(q: Vector2) -> void:
	var f := _pick
	_pick = Callable()
	if f.is_valid(): f.call(q)

# ---------- moving about ----------
func _least() -> float: return minf(size.x, size.y) / (Game.world.half * 2.3)
func to_screen(q: Vector2) -> Vector2: return size / 2 + Vector2(q.x - at.x, at.y - q.y) * k
func to_map(q: Vector2) -> Vector2: return at + Vector2(q.x - size.x / 2, size.y / 2 - q.y) / k
func _pan(d: Vector2) -> void:
	var h := Game.world.half
	at = Vector2(clampf(at.x - d.x / k, -h, h), clampf(at.y + d.y / k, -h, h)); queue_redraw()
func _zoom(f: float, around := Vector2.INF) -> void:
	if around == Vector2.INF: around = size / 2
	var before := to_map(around)
	k = clampf(k * f, _least(), 8.0)
	var h := Game.world.half
	at += before - to_map(around)
	at = at.clamp(Vector2(-h, -h), Vector2(h, h)); queue_redraw()
func _mark(q: Vector2) -> void:
	var r := Game.route
	var to := to_map(q)
	if _pick.is_valid():
		var pin := _pin_at(q)
		if pin: to = pin.at
		var edge := Game.world.half - 15.0
		var f := _pick
		_pick = Callable()
		Game.sound.ui("click", -6.0)
		close(); f.call(to.clamp(Vector2(-edge, -edge), Vector2(edge, edge)))
		return
	if r.marker != Vector2.INF and to_screen(r.marker).distance_to(q) < 18.0: r.forget(); r.update()
	else:
		var near := _pin_at(q)
		if near: to = near.at
		var h := Game.world.half - 4.0
		r.set_marker(to.clamp(Vector2(-h, -h), Vector2(h, h)))
	Game.sound.ui("click", -6.0)
	queue_redraw()
func _press(q: Vector2) -> bool:
	for n: String in _knobs:
		if not _knobs[n].has_point(q): continue
		match n:
			"close": close()
			"in": _zoom(1.4)
			"out": _zoom(1.0 / 1.4)
			"clear": Game.route.forget(); Game.route.update(); queue_redraw()
			"deeds": deeds = not deeds; queue_redraw()
			"me": at = Vector2(Game.player.x, Game.player.y); queue_redraw()
		Game.sound.ui("click", -8.0)
		return true
	return false
func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventScreenTouch:
		if e.pressed: _fingers[e.index] = e.position; _moved = 0.0 if _fingers.size() == 1 else 99.0
		else:
			if _fingers.size() == 1 and _moved < 12.0 and not _press(e.position): _mark(e.position)
			_fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		if not _fingers.has(e.index): return
		if _fingers.size() == 1:
			_moved += e.relative.length()
			if _moved >= 12.0: _pan(e.relative)
		elif _fingers.size() == 2:
			var o: Vector2 = _fingers[_fingers.keys().filter(func(i: int) -> bool: return i != e.index)[0]]
			_zoom(clampf(o.distance_to(e.position) / maxf(20.0, o.distance_to(_fingers[e.index])), 0.7, 1.4), (o + e.position) / 2)
			_pan(e.relative / 2)
		_fingers[e.index] = e.position
	elif e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		_mouse = e.position
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: if e.pressed: _zoom(1.2, e.position)
			MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: _zoom(1.0 / 1.2, e.position)
			MOUSE_BUTTON_RIGHT: if e.pressed: Game.route.forget(); Game.route.update(); queue_redraw()
			MOUSE_BUTTON_LEFT:
				if e.pressed: _drag = true; _moved = 0.0
				elif _drag:
					_drag = false
					if _moved < 6.0 and not _press(e.position): _mark(e.position)
	elif e is InputEventMouseMotion:
		_mouse = e.position
		if _drag: _moved += e.relative.length(); if _moved >= 6.0: _pan(e.relative)
		queue_redraw()
	elif e is InputEventMagnifyGesture: _zoom(e.factor, e.position)
	elif e is InputEventPanGesture: _pan(-e.delta * 12.0)
	elif e is InputEventKey:
		if e.pressed and not e.echo:
			if e.is_action("map") or e.is_action("ui_cancel"): close()
			elif e.is_action("use") or e.physical_keycode in [KEY_ENTER, KEY_SPACE]: _mark(_mouse if _mouse != Vector2.INF else size / 2)
			elif e.physical_keycode == KEY_C: deeds = not deeds; queue_redraw()
			elif e.physical_keycode in [KEY_X, KEY_DELETE, KEY_BACKSPACE]: Game.route.forget(); Game.route.update(); queue_redraw()
	elif not e is InputEventJoypadButton: return
	if is_inside_tree(): get_viewport().set_input_as_handled()
func _process(dt: float) -> void:
	var d := Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	var z := float(Input.is_action_pressed("zoom_in")) - float(Input.is_action_pressed("zoom_out"))
	for j in Input.get_connected_joypads():
		var l := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		if l.length() > 0.2: d += l; _mouse = Vector2.INF
		z += Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT)
		for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1):
			var now := Input.is_joy_button_pressed(j, b)
			if now and not _held.get(b, false):
				if b in [Keys.no(), JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_START]: close(); return
				if b == Keys.yes(): _mouse = Vector2.INF; _mark(size / 2)
				if b == JOY_BUTTON_Y: deeds = not deeds
				if b == JOY_BUTTON_X: Game.route.forget(); Game.route.update()
			_held[b] = now
	if d != Vector2.ZERO: _pan(-d.limit_length(1.0) * 620.0 * dt)
	if absf(z) > 0.1: _zoom(pow(3.0, z * dt))
	queue_redraw()

# ---------- what there is ----------
## Everything with a name: { at, color, letter, text, square }.
func pins() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q in Game.places.list:
		if q.kind in SMALL and k < 0.9 * minf(1.0, size.x / 700.0) or q.kind in ["food", "bar"] and k < 1.3: continue
		out.append({ "at": Vector2(q.x, q.y), "color": Game.hex(Places.KINDS[q.kind].color), "letter": LETTER.get(q.kind, "?"), "text": Game.places.title(q), "small": q.kind in SMALL })
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if c.wreck: continue
		var letter := "S" if Boats.is_boat(c.type) else "A" if c.type == "heli" else ("T" if c.service == 1 else "N" if c.service == 2 else "") if c.service else ""
		if letter: out.append({ "at": Vector2(c.x, c.y), "color": Color("7fe0d0") if c.type == "heli" else Color("bfe6ff") if letter == "S" else Color("ffd84a") if letter == "T" else Color("ff6a4a"), "letter": letter, "text": tr(Game.car_name(c)).capitalize() if not Lang.german() else tr(Game.car_name(c)), "small": letter == "S" })
	if k > 0.55: for q in Game.sights.list: out.append({ "at": Vector2(q.x, q.y), "color": Color("ffd84a") if Game.sights.seen.has(q.id) else Color("8d8f94"), "letter": "*", "text": q.name + ("" if Game.sights.seen.has(q.id) else " · " + tr("not photographed yet")), "small": true })
	if k > 0.4: for d in Game.below.doors: out.append({ "at": Vector2(d.x, d.y), "color": Color("6fb0ff"), "letter": "U", "text": d.name if d.name else tr("Sewer" if Game.below.sewer else "Underground"), "small": true })
	if Game.events.kind: out.append({ "at": Vector2(Game.events.at.x, Game.events.at.y), "color": Game.hex(Events.KINDS[Game.events.kind].color), "letter": "!", "text": tr(Events.KINDS[Game.events.kind].name) + ". " + tr(Events.KINDS[Game.events.kind].text), "small": false })
	if Game.vans.van: out.append({ "at": Vector2(Game.vans.van.car.x, Game.vans.van.car.y), "color": Color("6fd3a0"), "letter": "€", "text": tr("Armoured van"), "small": false })
	var t := Game.classic.tank
	if Game.classic.on and t and Game.player.car != t and not t.wreck: out.append({ "at": Vector2(t.x, t.y), "color": Color("9bb06a"), "letter": "!", "text": tr("Tank"), "small": false })
	var j := Game.jobs
	if j.state == "ringing": out.append({ "at": j.booth_at, "color": Color("ffb000"), "letter": "P", "text": tr("Telephone"), "small": false })
	var g := j.target() if j.state == "active" else {}
	if g and not g.has("hidden"): out.append({ "at": Vector2(g.x, g.y), "color": Game.hex(g.color), "letter": "J", "text": g.label, "small": false })
	return out
func _pin_at(q: Vector2) -> Dictionary:
	var best := {}
	var d := 16.0
	for o in pins():
		var e := to_screen(o.at).distance_to(q)
		if e < d: d = e; best = o
	return best

func _text(f: Font, q: Vector2, s: String, px: int, col := INK, middle := false) -> void:
	if f != Look.head(): px = Look.px(px)
	if middle: q.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
	draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Look.halo())
	draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
func _draw_map() -> void:
	if Game.player == null: return
	_sheet.material = Look.map_paint() if Look.kind != "street" else null
	_sheet.draw_rect(Rect2(Vector2.ZERO, size), Color("14181a"))
	var h := Game.world.half
	if Game.world.minimap: _sheet.draw_texture_rect(Game.world.minimap, Rect2(to_screen(Vector2(-h, h)), Vector2(2, 2) * h * k), false)
## A box for words and buttons.
func _box(r: Rect2, edge: Color) -> void:
	if Look.kind == "street": draw_rect(r, PAPER); draw_rect(r, edge, false, 1.0 if edge.a == 1.0 else 2.0)
	else: Look.frame(get_canvas_item(), r, 0.95)
func _draw() -> void:
	if Game.player == null: return
	_sheet.size = size; _sheet.queue_redraw()
	var f := Look.plain()
	var w := Game.world
	var s := size
	var m := Hud.safe_margins(self)
	var area := Rect2(to_screen(Vector2(-w.half, w.half)), Vector2(2, 2) * w.half * k)
	if Game.turf and not deeds: Game.turf.paint(self)
	draw_rect(area, Color(INK, 0.3), false, 2.0)
	var frame := Rect2(Vector2(-60, -60), s + Vector2(120, 120))
	# Where nothing moves, and what is closed.
	if Game.traffic: for q: Dictionary in Game.traffic.jams(0.35):
		var l := PackedVector2Array()
		for a: Vector2 in q.line: l.append(to_screen(a))
		draw_polyline(l, Color("ff3b2a") if q.level > 0.65 else Color("ff9a2a"), maxf(2.5, 3.0 * k), true)
	if Game.events.line.size() > 1:
		var l := PackedVector2Array()
		for a in Game.events.line: l.append(to_screen(a))
		draw_polyline(l, Color.WHITE, maxf(4.0, 7.0 * k), true); draw_polyline(l, Color("d8261c"), maxf(2.0, 4.0 * k), true)
	# What the cameras see, and where the speed cameras stand.
	for e in Game.cameras.eyes:
		var c := to_screen(Vector2(e.x, e.y))
		if e.broken or not frame.has_point(c): continue
		if not e.radar: draw_circle(c, Cameras.SEES * k, Color(1.0, 0.25, 0.2, 0.13)); draw_circle(c, 2.5, Color("ff5a4a"))
		else: draw_circle(c, 8.5, Color("c8281e")); draw_circle(c, 6.2, Color("f4f4f0")); _letter(f, c, str(roundi(e.limit)), 9)
	if deeds: _deeds(frame)
	# The way.
	var r := Game.route
	var g := r.goal()
	if g and r.path.size() > 1:
		var l := PackedVector2Array()
		for q in r.path: l.append(to_screen(q))
		draw_polyline(l, Color(0, 0, 0, 0.7), 8.0, true)
		draw_polyline(l, g.color, 4.5, true)
	if not deeds: for q in pins():
		var c := to_screen(q.at)
		if not frame.has_point(c): continue
		var rad := 7.0 if q.small else 10.0
		draw_circle(c, rad + 1.8, Color(0, 0, 0, 0.8))
		draw_circle(c, rad, q.color)
		_letter(f, c, q.letter, 11 if q.small else 14)
	if r.marker != Vector2.INF:
		var c := to_screen(r.marker)
		draw_line(c, c + Vector2(0, -26), Color.BLACK, 5.0); draw_line(c, c + Vector2(0, -26), INK, 2.0)
		draw_colored_polygon([c + Vector2(1, -27), c + Vector2(20, -20), c + Vector2(1, -13)], MARK)
		draw_circle(c, 3.5, MARK)
	if Game.session:
		for q: Others.Peer in Game.session.others.shown():
			var c := to_screen(Vector2(q.x, q.y))
			draw_circle(c, 8.5, Color.BLACK); draw_circle(c, 7.0, Game.hex(Others.color(q.slot)))
			_text(f, c + Vector2(12, 5), q.name, 13)
	# The player.
	var p := Game.player
	var me := to_screen(Vector2(p.x, p.y))
	var arrow := PackedVector2Array()
	for q: Vector2 in [Vector2(14, 0), Vector2(-9, 9), Vector2(-4, 0), Vector2(-9, -9)]: arrow.append(me + q.rotated(-p.yaw))
	draw_colored_polygon(arrow, Color("ff7a1a"))
	arrow.append(arrow[0]); draw_polyline(arrow, Color.BLACK, 2.0, true)
	# What is under the pointer, or in the middle.
	var free := _mouse == Vector2.INF
	var look := s / 2 if free else _mouse
	if free and not Game.touch: for q: Vector2 in [Vector2(12, 0), Vector2(0, 12)]: draw_line(look - q, look + q, Color(0, 0, 0, 0.6), 4.0); draw_line(look - q, look + q, INK, 1.5)
	var on := _pin_at(look)
	var lines: Array[String] = []
	if on: lines.append(on.text)
	var spot: Vector2 = on.at if on else to_map(look)
	if maxf(absf(spot.x), absf(spot.y)) < w.half:
		var where := Game.jobs.place_name(spot.x, spot.y)
		if not on or where not in on.text: lines.append(where)
		if Game.turf: lines.append(Game.turf.about(spot))
	if g: lines.append(tr("%s along the streets") % (("%d m" % (roundi(r.length / 10.0) * 10)) if r.length < 1000.0 else ("%.1f km" % (r.length / 1000.0)).replace(".", "," if Lang.german() else ".")))
	lines = lines.filter(func(t: String) -> bool: return t != "")
	var wide := 0.0
	for t in lines: wide = maxf(wide, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.px(15)).x)
	wide = minf(wide, s.x - 40.0)
	if lines:
		var box := Rect2(s.x / 2 - wide / 2 - 14, s.y - 24 - lines.size() * 20 - m.w, wide + 28, lines.size() * 20 + 12)
		_box(box, Color("303741"))
		for i in lines.size(): draw_string(f, box.position + Vector2(14, 21 + i * 20), lines[i], HORIZONTAL_ALIGNMENT_LEFT, wide, Look.px(15), INK if i == 0 else Color("cfc6b5") if Look.kind == "street" else Look.DUST)
	var head := tr("Where?" if _pick.is_valid() else "City map")
	if Look.caps: head = head.to_upper()
	var big := Look.plain() if Look.kind == "street" else Look.head()
	var tall := 22 if Look.kind == "street" else Look.px(24, true)
	var past := 34.0 + m.x + big.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	if Look.boxed: _box(Rect2(8.0 + m.x, 8.0 + m.y, maxf(past + 100.0, 300.0) - m.x, 54.0), Look.EDGE)
	_text(big, Vector2(16 + m.x, 34 + m.y), head, tall, Look.AMBER if Look.kind != "sheet" else INK)
	draw_rect(Rect2(past - 2.0, 17.0 + m.y, 20, 20), Color(0, 0, 0, 0.55) if not Look.boxed else Color.TRANSPARENT); Handset.mark(self, Vector2(past + 8.0, 27.0 + m.y), 8.0, INK); _text(f, Vector2(past + 24.0, 33.0 + m.y), Handset.MADE, 14)
	if not Game.touch: _text(f, Vector2(16 + m.x, 54 + m.y), (tr("%s picks the place. %s cancels.") % [Signs.plate(Keys.yes()), Signs.plate(Keys.no())] if Game.pad_active else tr("Click the place. %s cancels.") % Signs.key("map")) if _pick.is_valid() else tr("%s sets a marker. %s shows your crimes. %s closes.") % [Signs.plate(Keys.yes()), Signs.plate(JOY_BUTTON_Y), Signs.plate(Keys.no())] if Game.pad_active else tr("Click sets a marker. C shows your crimes. %s closes.") % Signs.key("map"), 13, Hud.MUTED)
	if not deeds: _legend(f, m)
	else: _deed_legend(f, m)
	_buttons(f, s, m)
## Every crime a spot, glowing where there are many.
func _deeds(frame: Rect2) -> void:
	var l := Game.classic.record.places
	for q: Array in l:
		var c := to_screen(Vector2(q[0], q[1]))
		if frame.has_point(c): draw_circle(c, clampf(16.0 * k, 9.0, 34.0), Color(Record.COLORS[q[2]], 0.13))
	for q: Array in l:
		var c := to_screen(Vector2(q[0], q[1]))
		if frame.has_point(c): draw_circle(c, 5.0, Color(0, 0, 0, 0.7)); draw_circle(c, 3.6, Record.COLORS[q[2]])
func _deed_legend(f: Font, m: Vector4) -> void:
	var of: Dictionary = Game.classic.record.of.crimes
	var ids := Record.NAMES.keys().filter(func(id: String) -> bool: return of.has(id))
	if Look.boxed: _box(Rect2(8.0 + m.x, 64.0 + m.y, 230.0, ids.size() * 21.0 + 34.0), Look.EDGE)
	var y := 80.0 + m.y
	_text(f, Vector2(18 + m.x, y + 5), tr("What you did here: %d") % Game.classic.record.crimes(), 14)
	for id: String in ids:
		y += 21.0
		draw_circle(Vector2(26 + m.x, y), 5.0, Record.COLORS[id]); _text(f, Vector2(42 + m.x, y + 5), "%s: %d" % [tr(Record.NAMES[id]), of[id]], 13)
func _letter(f: Font, c: Vector2, t: String, px: int) -> void:
	draw_string(f, c + Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, px * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("101214"))
func _legend(f: Font, m: Vector4) -> void:
	if size.x < 700.0 or size.y < 420.0: return
	var deep := (Places.KINDS.size() + 4 + (Game.turf.legend().size() if Game.turf else 0)) * 21.0
	if Look.boxed: _box(Rect2(8.0 + m.x, 68.0 + m.y - 8.0 + 4.0, 172.0, deep + 4.0), Look.EDGE)
	var rows: Array[Array] = []
	for id: String in Places.KINDS: rows.append([LETTER.get(id, "?"), Game.hex(Places.KINDS[id].color), tr(Places.KINDS[id].name)])
	rows.append(["A", Color("7fe0d0"), tr("Helicopter")]); rows.append(["S", Color("bfe6ff"), tr("Boat")]); rows.append(["T", Color("ffd84a"), tr("Taxi")])
	rows.append(["", Color("ff5a4a"), tr("Camera in view")])
	if Game.turf: for q: Array in Game.turf.legend(): rows.append(["", q[0], q[1]])
	var y := 74.0 + m.y
	for q in rows:
		if q[0]: draw_circle(Vector2(26 + m.x, y), 8.0, q[1]); _letter(f, Vector2(26 + m.x, y), q[0], 12)
		else: draw_rect(Rect2(18 + m.x, y - 7, 16, 14), Color(q[1], 0.75))
		_text(f, Vector2(42 + m.x, y + 5), q[2], 13)
		y += 21.0
func _buttons(f: Font, s: Vector2, m: Vector4) -> void:
	_knobs = { "close": Rect2(s.x - 60 - m.z, 12 + m.y, 48, 44) }
	var y := 66.0 + m.y
	var names: Array[String] = ["in", "out", "me", "deeds"]
	if Game.route.marker != Vector2.INF: names.append("clear")
	for n in names: _knobs[n] = Rect2(s.x - 60 - m.z, y, 48, 44); y += 52.0
	for n: String in _knobs:
		var b: Rect2 = _knobs[n]
		_box(b, Color(1, 1, 1, 0.35))
		var c := b.get_center()
		match n:
			"close": draw_line(c - Vector2(8, 8), c + Vector2(8, 8), INK, 3.0); draw_line(c + Vector2(-8, 8), c + Vector2(8, -8), INK, 3.0)
			"in": draw_line(c - Vector2(9, 0), c + Vector2(9, 0), INK, 3.0); draw_line(c - Vector2(0, 9), c + Vector2(0, 9), INK, 3.0)
			"out": draw_line(c - Vector2(9, 0), c + Vector2(9, 0), INK, 3.0)
			"me": draw_arc(c, 8.0, 0, TAU, 32, Color("ff7a1a"), 3.0, true); draw_circle(c, 3.0, Color("ff7a1a"))
			"deeds": for q: Vector2 in [Vector2(-7, 4), Vector2(6, 7), Vector2(3, -7)]: draw_circle(c + q, 4.0, Color("ff3b6a") if deeds else INK)
			"clear": draw_line(c + Vector2(-5, 10), c + Vector2(-5, -10), INK, 2.0); draw_colored_polygon([c + Vector2(-4, -11), c + Vector2(10, -6), c + Vector2(-4, -1)], MARK); draw_line(c + Vector2(-12, 10), c + Vector2(12, -10), Color("ff5a4a"), 3.0)
