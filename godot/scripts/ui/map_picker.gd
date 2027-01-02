class_name MapPicker
extends Control
## The map one chooses a place on: it moves below a frame as large as the city will be, or below a pin
## in a city there is already. Mouse, fingers, keys and controller. The pictures come from MapMaker.picture(),
## only those on the screen, and stay in a folder of the cache.

signal picked(place: Dictionary)   # { lat, lon, title, country, half }, or with a pin { lat, lon }
signal left

const TILE := 256.0
const NEAR := 17.0
const FAR := 3.0
const LOADERS := 6
const START := [49.0069, 8.4037]   # where nobody has been yet
static var _last := []             # middle and zoom of the last time

var finder := MapMaker.new()
var half := 500                    # m, half the side of the frame
var sizes: Array[int] = []
var home := {}                     # the city a pin is put into: { lat, lon, half, title }; empty: a new city
var built: Array[Dictionary] = []  # cities there are: shown as squares
var _x := 0.5                      # the middle, in parts of the world
var _y := 0.5
var _zoom := 13.0
var _to := []                      # glides there
var _tiles := {}                   # Vector3i(column, row, zoom) -> texture, or the time it failed
var _loading := {}
var _seen := 0                     # pictures that came
var _failed := 0
var _found := {}                   # the last thing that was searched for
var _note := ""
var _busy := false
var _drag := false
var _moved := 0.0
var _fingers := {}
var _buttons := {}                 # name -> Rect2, in units
var _hot := ""
var _u := 3.0
var _w := 440.0
var _h := 270.0
var _sheet := Control.new()
var _paper := Control.new()
var _line := LineEdit.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false; clip_contents = true
	add_child(finder)
	for c: Control in [_paper, _sheet]: add_child(c); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.material = ShaderMaterial.new(); _paper.material.shader = load("res://shaders/map_paper.gdshader")
	_paper.draw.connect(_draw_tiles); _sheet.draw.connect(_draw_sheet)
	add_child(_line)
	for n: String in ["normal", "focus", "read_only"]: _line.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	_line.max_length = 80; _line.caret_blink = true
	_line.text_submitted.connect(func(_s: String) -> void: _line.release_focus(); _search())
	resized.connect(_layout)

## city: put a pin into that one; empty: frame a new one. text: what to look for first.
func open(city := {}, text := "") -> void:
	home = city; _note = ""; _tiles.clear(); _seen = 0; _failed = 0; _busy = false; _found = {}; _to = []; _fingers.clear(); _drag = false
	visible = true
	var ground := Look.SOOT
	var m: ShaderMaterial = _paper.material
	m.set_shader_parameter("ground", ground); m.set_shader_parameter("ink", Look.BONE); m.set_shader_parameter("dark", 1.0 if ground.get_luminance() < 0.4 else 0.0)
	_line.text = text; _line.visible = home.is_empty()
	_line.placeholder_text = "TOWN, ADDRESS OR LAT, LON"
	_layout()
	if home: _go(home.lat, home.lon); _fit_zoom(home.half)
	elif _last: _x = _last[0]; _y = _last[1]; _zoom = _last[2]
	else: _go(built[0].lat if built else START[0], built[0].lon if built else START[1]); _fit_zoom(half)
	if text and home.is_empty(): _search()
func close() -> void:
	if home.is_empty(): _last = [_x, _y, _zoom]
	visible = false; finder.cancel(); _line.release_focus(); _tiles.clear()
	MapMaker.tidy_pictures()

# ---------- where ----------
static func _column(lon: float) -> float: return (lon + 180.0) / 360.0
static func _row(lat: float) -> float: return 0.5 - asinh(tan(deg_to_rad(lat))) / TAU
func lat() -> float: return rad_to_deg(atan(sinh((0.5 - _y) * TAU)))
func lon() -> float: return _x * 360.0 - 180.0
func _go(a: float, o: float) -> void: _x = _column(o); _y = _row(a); _keep()
func _keep() -> void: _x = clampf(_x, 0.0, 1.0); _y = clampf(_y, 0.0285, 0.9715); _zoom = clampf(_zoom, FAR, NEAR)
## A picture of the map is drawn this much larger than it is: legible on a dense screen.
func _dense() -> float: return clampf(_u / 2.6, 1.0, 3.0)
func _world() -> float: return TILE * _dense() * pow(2.0, _zoom)
## Pixels per metre, here.
func _scale_at(a: float) -> float: return _world() / (TAU * 6378137.0 * cos(deg_to_rad(a)))
func _middle() -> Vector2: return Vector2(size.x / 2.0, (_bar_top() + 30.0) * _u / 2.0)
func _bar_top() -> float: return _h - 44.0
func _on_screen(a: float, o: float) -> Vector2: return _middle() + Vector2((_column(o) - _x) * _world(), (_row(a) - _y) * _world())
## As near as the frame allows.
func _fit_zoom(m: float) -> void:
	var room := minf(_w - 30.0, _bar_top() - 30.0 - 24.0) * _u * 0.92
	_zoom += log(room / (2.0 * m * _scale_at(lat()))) / log(2.0); _keep()
func _zoom_by(by: float, at := Vector2.INF) -> void:
	if at == Vector2.INF: at = _middle()
	var q := (at - _middle()) / _world()
	_zoom += by; _keep(); _to = []
	var r := (at - _middle()) / _world()
	_x += q.x - r.x; _y += q.y - r.y; _keep()
func _size_by(by: int) -> void:
	if home: return
	half = sizes[clampi(sizes.find(half) + by, 0, sizes.size() - 1)]
	# The frame stays on the screen, and does not become a dot.
	var px := 2.0 * half * _scale_at(lat()) / _u
	if px > minf(_w, _bar_top() - 30.0) * 0.95 or px < 40.0: _fit_zoom(half)
func _inside() -> bool:
	if home.is_empty(): return true
	var q := MapPackage.local(home, lat(), lon())
	return maxf(absf(q.x), absf(q.y)) < home.half - 20.0

func _search() -> void:
	var t := _line.text.strip_edges()
	if t == "" or _busy: return
	_busy = true; _note = "SEARCHING"
	var p := await finder.search(t)
	_busy = false
	if not visible: return
	if p.is_empty(): _note = finder.error; return
	_note = ""; _found = p; _go(p.lat, p.lon); _fit_zoom(half)
func _pick() -> void:
	if _busy: return
	if not _inside(): _note = "THAT IS NOT IN THIS PART OF THE CITY"; return
	if home: picked.emit({ "lat": lat(), "lon": lon() }); return
	var p := { "lat": lat(), "lon": lon() }
	# What was searched for gives the name as long as it lies in the frame.
	if _found and MapPackage.local(p, _found.lat, _found.lon).length() < half: p.merge({ "title": _found.title, "country": _found.country })
	else:
		_busy = true; _note = "WHAT IS THIS PLACE CALLED?"
		p = await finder.name_at(p.lat, p.lon)
		_busy = false
		if not visible: return
	p.half = half
	picked.emit(p)
func _leave() -> void: left.emit()

# ---------- pictures ----------
func _level() -> int: return clampi(roundi(_zoom), int(FAR), int(NEAR))
## Columns and rows on the screen at this level, the middle ones first.
func _wanted() -> Array[Vector3i]:
	var z := _level()
	var n := 1 << z
	var side := _world() / n
	var m := _middle()
	var out: Array[Vector3i] = []
	for i in range(floori(_x * n - m.x / side), ceili(_x * n + (size.x - m.x) / side)):
		for j in range(maxi(0, floori(_y * n - m.y / side)), mini(n, ceili(_y * n + (size.y - m.y) / side))): if i >= 0 and i < n: out.append(Vector3i(i, j, z))
	var c := Vector2(_x * n - 0.5, _y * n - 0.5)
	out.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return c.distance_squared_to(Vector2(a.x, a.y)) < c.distance_squared_to(Vector2(b.x, b.y)))
	return out
func _load(t: Vector3i) -> void:
	_loading[t] = true
	var img := await finder.picture(t.z, t.x, t.y)
	_loading.erase(t)
	if not visible: return
	if img: _tiles[t] = ImageTexture.create_from_image(img); _seen += 1
	else: _tiles[t] = Time.get_ticks_msec(); _failed += 1
func _fill() -> void:
	# While it glides or zooms, nobody reads what flies by.
	if _to or _loading.size() >= LOADERS: return
	for t in _wanted():
		var have: Variant = _tiles.get(t)
		if have is Texture2D or _loading.has(t) or have is int and Time.get_ticks_msec() - have < 20000: continue
		_load(t)
		if _loading.size() >= LOADERS: break
	if _tiles.size() > 500:
		for t: Vector3i in _tiles.keys(): if t.z != _level() and t.z != _level() - 2: _tiles.erase(t)
func _draw_tiles() -> void:
	_paper.draw_rect(Rect2(Vector2.ZERO, size), Color(0.87, 0.87, 0.87))
	for t in _wanted():
		var n := 1 << t.z
		var side := _world() / n
		var a := (_middle() + Vector2((t.x - _x * n) * side, (t.y - _y * n) * side)).round()
		var b := (_middle() + Vector2((t.x + 1 - _x * n) * side, (t.y + 1 - _y * n) * side)).round()
		var r := Rect2(a, b - a)
		if _tiles.get(t) is Texture2D: _paper.draw_texture_rect(_tiles[t], r, false); continue
		# Until it is there: a piece of a coarser one.
		for up in range(1, 6):
			var o := Vector3i(t.x >> up, t.y >> up, t.z - up)
			if not _tiles.get(o) is Texture2D: continue
			var s := TILE / (1 << up)
			_paper.draw_texture_rect_region(_tiles[o], r, Rect2((t.x - (o.x << up)) * s, (t.y - (o.y << up)) * s, s, s)); break

# ---------- input ----------
func _process(dt: float) -> void:
	if not visible: return
	if not _line.has_focus():
		var go := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down", 0.2)
		if go: _to = []; _x += go.x * 260.0 * _u * dt / _world(); _y += go.y * 260.0 * _u * dt / _world(); _keep()
		var z := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
		if Input.is_key_pressed(KEY_PAGEUP) or Input.is_key_pressed(KEY_PLUS) or Input.is_key_pressed(KEY_KP_ADD): z = 1.0
		if Input.is_key_pressed(KEY_PAGEDOWN) or Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT): z = -1.0
		if absf(z) > 0.15: _zoom_by(z * 2.2 * dt)
	if _to:
		var k := 1.0 - exp(-dt * 10.0)
		_x = lerpf(_x, _to[0], k); _y = lerpf(_y, _to[1], k)
		if Vector2(_x - _to[0], _y - _to[1]).length() * _world() < 1.0: _to = []
	_fill()
	_paper.queue_redraw(); _sheet.queue_redraw()
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		if e.pressed: _fingers[e.index] = e.position
		else: _fingers.erase(e.index)
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		if _fingers.size() == 2:
			var other: Vector2 = _fingers[_fingers.keys().filter(func(i: int) -> bool: return i != e.index)[0]]
			var was: float = maxf(20.0, other.distance_to(_fingers[e.index]))
			_zoom_by(log(maxf(20.0, other.distance_to(e.position)) / was) / log(2.0), (other + e.position) / 2.0)
			_moved = 99.0
		_fingers[e.index] = e.position
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag: return
	var typing := _line.has_focus()
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER: _size_by(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _size_by(1)
			_:
				if e.button_index == Keys.yes(): _pick()
				elif e.button_index == Keys.no(): _leave()
	elif e is InputEventKey:
		if typing:
			if e.pressed and e.keycode == KEY_ESCAPE: _line.release_focus(); get_viewport().set_input_as_handled()
			return
		if e.pressed and not e.echo: match e.keycode:
			KEY_ESCAPE, KEY_BACK: _leave()
			KEY_ENTER, KEY_KP_ENTER: _pick()
			KEY_Q: _size_by(-1)
			KEY_E: _size_by(1)
			KEY_TAB, KEY_F: if _line.visible: _line.grab_focus()
	elif not e is InputEventJoypadMotion: return
	get_viewport().set_input_as_handled()
func _gui_input(e: InputEvent) -> void:
	accept_event()
	if e is InputEventMagnifyGesture: _zoom_by(log(maxf(0.1, e.factor)) / log(2.0), e.position)
	elif e is InputEventPanGesture: _x += e.delta.x * 12.0 / _world(); _y += e.delta.y * 12.0 / _world(); _keep()
	elif e is InputEventMouseMotion:
		if _drag and _fingers.size() < 2:
			_moved += e.relative.length(); _to = []
			if _moved > 6.0: _x -= e.relative.x / _world(); _y -= e.relative.y / _world(); _keep()
		_hot = _at(e.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hot else CURSOR_DRAG if _drag else CURSOR_ARROW
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: _zoom_by(0.35 * maxf(0.3, e.factor), e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: _zoom_by(-0.35 * maxf(0.3, e.factor), e.position)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: _leave()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_line.release_focus()
				var b := _at(e.position)
				if b: _press(b)
				else: _drag = true; _moved = 0.0
			elif _drag:
				_drag = false
				# A tap brings that point into the middle.
				if _moved <= 6.0: var q: Vector2 = (e.position - _middle()) / _world(); _to = [clampf(_x + q.x, 0.0, 1.0), clampf(_y + q.y, 0.03, 0.97)]
func _at(p: Vector2) -> String:
	for n: String in _buttons: if _buttons[n].grow(2.0).has_point(p / _u): return n
	return ""
func _press(n: String) -> void:
	match n:
		"out": _zoom_by(-0.7)
		"in": _zoom_by(0.7)
		"less": _size_by(-1)
		"more": _size_by(1)
		"pick": _pick()
		"back": _leave()
		"find": _search()

# ---------- drawing ----------
func _layout() -> void:
	_u = minf(size.x / (304.0 if size.y > size.x else 440.0), size.y / 270.0)
	_w = size.x / _u; _h = size.y / _u
	_buttons.clear()
	var y := _bar_top() + 8.0
	_buttons.back = Rect2(8, 7, 50, 20)
	if home.is_empty(): _buttons.find = Rect2(_w - 58, 7, 50, 20)
	var pick_w := 86.0
	_buttons.pick = Rect2(_w - 8 - pick_w, y, pick_w, 28)
	_buttons.out = Rect2(8, y, 26, 28); _buttons.in = Rect2(38, y, 26, 28)
	if home.is_empty():
		_buttons.less = Rect2(72, y, 20, 28); _buttons.more = Rect2(minf(_w - 8 - pick_w - 28, 196), y, 20, 28)
	_line.position = Vector2(70, 7) * _u; _line.size = Vector2(_w - 136, 20) * _u
	_line.add_theme_font_override("font", Look.text()); _line.add_theme_font_size_override("font_size", roundi(9.0 * _u * Look.k()))
	_line.add_theme_color_override("font_color", Look.AMBER); _line.add_theme_color_override("font_placeholder_color", Look.DUST); _line.add_theme_color_override("caret_color", Look.AMBER)
func _tx(p: Vector2, s: String, c: Color, align := 0.0, k := 1.0, room := INF) -> void:
	s = Look.loud(tr(s))
	var px := 9.0 * k * Look.k()
	px *= clampf(room / maxf(1.0, Look.wide(Look.text(), s, px)), 0.55, 1.0)
	var at := Vector2(p.x - align * Look.wide(Look.text(), s, px), p.y + px * 0.38) * _u
	_sheet.draw_string(Look.text(), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), c)
func _plate(r: Rect2, c: Color) -> void: _sheet.draw_rect(Rect2(r.position * _u, r.size * _u), c)
func _edge(r: Rect2, c: Color) -> void: _sheet.draw_rect(Rect2(r.position * _u, r.size * _u).abs(), c, false, maxf(1.0, _u * 0.5))
func _button(n: String, s: String, main := false) -> void:
	var r: Rect2 = _buttons[n]
	var on := _hot == n
	_plate(r, Look.PICK if on else Look.RUST if main else Look.CARD); _edge(r, Look.AMBER if main or on else Look.EDGE)
	_tx(r.get_center(), s, Look.ON if on or main else Look.BONE, 0.5, 1.0, r.size.x - 6.0)
func _square(c: Vector2, half_px: float, color: Color, thick: float) -> void: _sheet.draw_rect(Rect2(c - Vector2.ONE * half_px, Vector2.ONE * 2.0 * half_px), color, false, thick)
func _draw_sheet() -> void:
	var m := _middle()
	if home.is_empty(): for b in built:
		if b.get("lat", 0.0) == 0.0 and b.get("lon", 0.0) == 0.0: continue
		var r: float = b.half * _scale_at(b.lat)
		var at := _on_screen(b.lat, b.lon)
		if r < 3.0 or not Rect2(Vector2.ZERO, size).grow(r).has_point(at): continue
		_square(at, r, Color(Look.DUST, 0.7), _u * 0.6)
		if r > 14.0 * _u: _tx((at + Vector2(-r, -r)) / _u + Vector2(3, 6), b.title, Look.DUST, 0.0, 0.75, 2.0 * r / _u - 6.0)
	var side: float = (home.half if home else half) * _scale_at(lat())
	var c := m
	if home: c = _on_screen(home.lat, home.lon); side = home.half * _scale_at(home.lat)
	# What lies outside is darker.
	var f := Rect2(c - Vector2.ONE * side, Vector2.ONE * 2.0 * side)
	var veil := Color(0, 0, 0, 0.4)
	var a := f.position.clamp(Vector2.ZERO, size); var e := f.end.clamp(Vector2.ZERO, size)
	for r: Rect2 in [Rect2(0, 0, size.x, a.y), Rect2(0, e.y, size.x, size.y - e.y), Rect2(0, a.y, a.x, e.y - a.y), Rect2(e.x, a.y, size.x - e.x, e.y - a.y)]: if r.has_area(): _sheet.draw_rect(r, veil)
	_square(c, side, Look.AMBER, _u * 1.2)
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := c + k * side
		var l := minf(side * 0.5, 10.0 * _u)
		_sheet.draw_line(q, q - Vector2(k.x * l, 0), Look.AMBER, _u * 2.6); _sheet.draw_line(q, q - Vector2(0, k.y * l), Look.AMBER, _u * 2.6)
	if home.is_empty() and side > 16.0 * _u:
		var t := StartMenu._km(half)
		var wide := Look.wide(Look.text(), Look.loud(t), 9.0 * Look.k()) + 8.0
		_plate(Rect2(c.x / _u - wide / 2.0, (c.y - side) / _u - 6.0, wide, 12.0), Look.AMBER); _tx(Vector2(c.x, c.y - side) / _u, t, Look.SOOT, 0.5)
	# The pin: there one begins, or near by.
	var pin := Look.RED if _inside() else Look.ASH
	_sheet.draw_line(m, m - Vector2(0, 11.0 * _u), pin, _u * 1.2); _sheet.draw_circle(m - Vector2(0, 11.0 * _u), 3.6 * _u, pin); _sheet.draw_circle(m - Vector2(0, 11.0 * _u), 1.3 * _u, Look.SOOT); _sheet.draw_circle(m, 1.0 * _u, pin)
	# Above and below it.
	_plate(Rect2(0, 0, _w + 1, 34), Color(Look.SOOT, 0.92)); _plate(Rect2(0, _bar_top(), _w + 1, 45), Color(Look.SOOT, 0.92))
	_button("back", "BACK")
	if home: _tx(Vector2(_w / 2.0, 17), tr("WHERE IN %s DO YOU START?") % home.title, Look.BONE, 0.5, 1.0, _w - 130.0)
	else: _edge(Rect2(66, 7, _w - 130, 20), Look.AMBER if _line.has_focus() else Look.EDGE); _button("find", "SEARCH")
	_button("out", "-"); _button("in", "+")
	if home.is_empty():
		_button("less", "<"); _button("more", ">")
		var l: float = _buttons.less.end.x
		var mid: float = (l + _buttons.more.position.x) / 2.0
		_tx(Vector2(mid, _bar_top() + 17), StartMenu._km(half), Look.AMBER, 0.5, 1.0, _buttons.more.position.x - l - 4.0)
		_tx(Vector2(mid, _bar_top() + 29), "MINUTES, ONCE" if half >= 1000 else "A MOMENT", Look.DUST, 0.5, 0.75, _buttons.more.position.x - l - 4.0)
	_button("pick", "START HERE" if home else "BUILD HERE", true)
	var note := _note
	if note == "" and _failed > 3 and _seen == 0: note = "NO MAP PICTURES. THE FRAME AND THE SEARCH STILL WORK"
	if note: var wide := Look.wide(Look.text(), Look.loud(tr(note)), 9.0 * Look.k()) + 12.0; _plate(Rect2(_w / 2.0 - wide / 2.0, 40, wide, 15), Color(Look.SOOT, 0.92)); _tx(Vector2(_w / 2.0, 47.5), note, Look.AMBER, 0.5, 1.0, _w - 20.0)
	# Who made the map, always in sight.
	var by := "© OpenStreetMap contributors"
	var px := 6.5
	var long := Look.wide(Look.text(), by, px) + 10.0
	_plate(Rect2(_w - long, _bar_top() - 10.0, long, 10.0), Color(Look.SOOT, 0.8))
	_sheet.draw_string(Look.text(), Vector2(_w - long + 3.0, _bar_top() - 2.6) * _u, by, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), Look.DUST)
	var how := "DRAG: MOVE     TWO FINGERS: ZOOM" if Settings.touch or Game.touch else "STICK: MOVE     LT RT: ZOOM     LB RB: SIZE" if Input.get_connected_joypads() else "DRAG: MOVE     WHEEL: ZOOM     Q E: SIZE"
	how = tr(how)
	if home: how = how.get_slice("     ", 0) + "     " + how.get_slice("     ", 1)
	var wide_how := Look.wide(Look.text(), Look.loud(how), 9.0 * 0.72 * Look.k()) + 8.0
	_plate(Rect2(0, _bar_top() - 10.0, minf(wide_how, _w - long - 4.0), 10.0), Color(Look.SOOT, 0.8)); _tx(Vector2(4, _bar_top() - 5.0), how, Look.DUST, 0.0, 0.72, _w - long - 10.0)
