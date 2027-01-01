class_name Cinema
extends Control
## Films shot in the running game: a list of shots, black bars, a few words. The city lives on
## meanwhile; only the camera, the clock and whoever has a part are moved from here.
##
## A shot: { secs, eye: func(k, t) -> [from, to, (fov), (roll)], begin: func(), each: func(dt, t), pace, near,
## far, lamp: light from beside the camera, or from lamp_at: func(t), words: [[from, secs, how, text, (small text)]], fade: [in, out], shake, home }. Places are in
## the map's frame (x, y, height); k runs from 0 to 1, t in seconds. home: back to the player's camera.
## song: seconds, to go on elsewhere in the song; [file, seconds] for another one; "" for silence. survey: true, the city as the
## scanner sees it, with signs: func(t) -> [{ pos, lines, color }] above it (large: how much). black: nothing but the words.
## front: something black before the lens, in the ink look only: "blinds" (they open), "rail", "window"; slats: light through blinds.
## page: { panels as in the prologue of comic.json, cuts: [s], torn }: drawn instead of filmed.

signal over

static var on := false             # a film is running

const WIDE := 2.39
var pace := 1.0                    # speed of the game: slow motion
var keys := Intent.new()           # what the player's vehicle is told
var alone := false                 # the player is not in the picture
var t := 0.0                       # s in this shot
var time := 0.0                    # s since the beginning
var title := false                 # no way out but the end: a recording
var drawn := false                 # that recording in ink, as far as the settings say so
var dark := false                  # a trailer in the light of the other films
var _shots: Array[Dictionary] = []
var _i := -1
var _from := Transform3D.IDENTITY
var _fov := 42.0
var _now_fov := 42.0
var _bars := 0.0
var _sheet: ComicPages            # drawn scenes
var _paint := Control.new()
var _veil := ColorRect.new()
var _song := AudioStreamPlayer.new()
var _lamp := OmniLight3D.new()      # what a film crew brings along
var _loud := 0.0                   # dB
var _said := Rect2()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/menu_logo.gdshader")
	_paint.material = m; _paint.mouse_filter = MOUSE_FILTER_IGNORE; _paint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_paint.draw.connect(_draw_paint); add_child(_paint)
	_veil.color = Color.BLACK; _veil.mouse_filter = MOUSE_FILTER_IGNORE; _veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_veil)
	add_child(_song)
	_lamp.omni_range = 9.0; _lamp.light_color = Color("ffd9b0"); _lamp.visible = false; add_child(_lamp)
	visible = false; set_process_input(false)

## song: a file, played from its beginning; db: how loud.
func play(shots: Array[Dictionary], song := "", db := -8.0) -> void:
	if shots.is_empty(): return
	var g: Node = Game.main
	for s in shots:
		if not s.has("page"): continue
		if _sheet == null: _sheet = ComicPages.new(); add_child(_sheet); move_child(_sheet, 0)
		_sheet.fetch(s.page.panels)
	_shots = shots; _i = -1; t = 0.0; time = 0.0; _bars = 0.0
	on = true; visible = true; set_process_input(true)
	_fov = g.camera.fov; _now_fov = _fov
	g.hud.visible = false; g.hud.process_mode = PROCESS_MODE_DISABLED
	g.touch.set_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if song: _song.stream = load(song); _loud = db; _song.volume_db = db; _song.play()
	_next()
## Back to the player already?
func homeward() -> bool: return on and _i >= 0 and _shots[_i].get("home", false)
## Out of the dark, just now.
func rising() -> bool: return on and _i == 0 and _shots[0].get("fade", [0.0, 0.0])[0] > 0.0
## A line of a talk gives way to the next one; anything else is over.
func skip() -> void:
	if not on or title: return
	if not _shots[_i].get("skip", false): stop()
	elif t > 0.25: t = _shots[_i].secs
func stop() -> void:
	if not on: return
	on = false; visible = false; set_process_input(false)
	Game.world.clear_air = 1.0; Game.scanner.shown = false
	if _sheet: _sheet.put_down()
	get_viewport().disable_3d = false
	_shots = []; _lamp.visible = false; _song.stop(); pace = 1.0; alone = false; keys = Intent.new()
	var g: Node = Game.main
	g.camera.fov = _fov; g.camera.h_offset = 0.0
	get_tree().set_group("tags", "visible", true)
	Game.fx.booth.halo.visible = true
	g.hud.visible = true; g.hud.process_mode = PROCESS_MODE_INHERIT
	g.touch.set_active(Game.touch); g.pad.hold()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	over.emit()
func _next() -> void:
	_i += 1
	if _i >= _shots.size(): stop(); return
	var s := _shots[_i]
	_from = Game.main.camera.transform
	pace = s.get("pace", 1.0)
	Game.world.clear_air = s.get("clear", 1.0)
	if s.has("song"):
		if s.song is Array: _song.stream = load(s.song[0]); _song.play(s.song[1])
		elif s.song is String: _song.stop()
		elif _song.playing: _song.seek(s.song)
	if s.has("page"):
		_sheet.put_up(s.page.panels, s.page.get("torn", false))
	elif _sheet: _sheet.put_down()
	get_viewport().disable_3d = s.has("page")
	Game.scanner.shown = s.get("survey", false); Game.scanner.amount = 1.0 if Game.scanner.shown else 0.0
	if s.has("begin"): s.begin.call()

## Before the game moves.
func tick(dt: float) -> void:
	t += dt; time += dt
	while on and t >= float(_shots[_i].secs): t -= _shots[_i].secs; _next()
	if not on: return
	var s := _shots[_i]
	var last := _i == _shots.size() - 1
	if s.has("page"): _sheet.at(t, s.page.cuts, time)
	_bars = move_toward(_bars, 0.0 if s.get("home", false) else 1.0, dt * (1.0 / 0.8))
	if title: _bars = 1.0
	var f: Array = s.get("fade", [0.0, 0.0])
	var dark := maxf(1.0 - t / f[0] if f[0] > 0.0 else 0.0, 1.0 - (float(s.secs) - t) / f[1] if f[1] > 0.0 else 0.0)
	_veil.color.a = clampf(dark, 0.0, 1.0); _veil.visible = dark > 0.0
	if last and _song.playing: _song.volume_db = lerpf(-50.0, _loud, minf(1.0, (float(s.secs) - t) / 1.6))
	queue_redraw(); _paint.queue_redraw()

## After it has moved: everyone to their marks, then the camera.
func frame(dt: float) -> void:
	if not on: return
	var g: Node = Game.main
	var cam: Camera3D = g.camera
	var s := _shots[_i]
	var k := clampf(t / float(s.secs), 0.0, 1.0)
	if s.has("each"): s.each.call(dt, t)
	Game.fx.marker.visible = false; Game.fx.booth.halo.visible = false
	_lamp.visible = s.has("lamp")
	get_tree().set_group("tags", "visible", false)
	if s.get("home", false):
		g.follow_player(dt)
		var e := smoothstep(0.0, 1.0, k)
		cam.transform = _from.interpolate_with(cam.transform, e); cam.fov = lerpf(_now_fov, _fov, e)
		Game.fx.booth.halo.visible = k > 0.6
		return
	var q: Array = s.eye.call(k, t)
	var from := godot(q[0])
	var to := godot(q[1])
	var shake: float = s.get("shake", 0.0)
	if shake: from += Vector3(sin(t * 37.0) + sin(t * 23.0), sin(t * 41.0), cos(t * 31.0)) * shake * 0.02
	cam.look_at_from_position(from, to, Vector3.UP)
	if q.size() > 3: cam.rotate_object_local(Vector3.BACK, q[3])      # banking
	cam.fov = q[2] if q.size() > 2 else 42.0
	_now_fov = cam.fov
	if _lamp.visible: _lamp.light_energy = s.lamp; _lamp.position = godot(s.lamp_at.call(t)) if s.has("lamp_at") else from + cam.basis.y * 1.6 - cam.basis.x * 1.2
	var w := Game.world
	var way := (to - from).normalized()
	var dist := from.distance_to(to)
	w.focus = from + way * minf(dist, 26.0) if dist < 60.0 else to
	w.view_height = clampf(dist, 14.0, 90.0)
	# What stands between the camera and the one it looks at steps aside.
	if w.plants: w.plants.show_player(to, dist < 60.0)
	if w.fronts: w.fronts.show_player(to, dist < 30.0)
	var far: float = s.get("far", 170.0)
	var ahead := Vector2(way.x, -way.z).normalized() * far * 0.7
	var mid := Vector2(from.x, -from.z) + ahead
	Game.view.set_cull(mid.x, mid.y, far)
	var radius: int = Settings.get_value("traffic_radius")
	var near: Vector2 = s.get("near", Vector2(Game.player.x, Game.player.y))
	if Game.traffic and radius > 0: Game.traffic.set_focus(near.x, near.y, radius, minf(far, radius - 40.0))
	w.sun.directional_shadow_max_distance = clampf(dist * 2.2 + 60.0, 90.0, 320.0)
	w.follow(dt); w.update_lights()
	# Nobody walks into the lens: who would come close is sent another way before the camera sees them.
	if Game.traffic and from.y < w_low(q[0]) + 3.0:
		for o: PedBody in Game.traffic.peds_near(q[0].x, q[0].y, 7.0):
			var d := Vector2(o.x - q[0].x, o.y - q[0].y).length()
			if t < 0.05 or d < 1.6 or not cam.is_position_in_frustum(World.to_godot(o.x, o.y, o.h + 1.0)): Game.traffic.remove_ped(o)
		# Nor does anybody drive through it.
		for c: CarBody in Game.traffic.vehicles_near(q[0].x, q[0].y, 9.0):
			var d := (Vector2(q[0].x, q[0].y) - Vector2(c.x, c.y)).rotated(-c.yaw).abs() - Vector2(c.L, c.W) / 2.0
			if maxf(d.x, d.y) < 0.35 and absf(q[0].z - c.h - 1.0) < 1.8: Game.traffic.remove_vehicle(c)
static func w_low(q: Vector3) -> float: var g := Game.map.height(q.x, q.y, q.z, 0.3); return q.z if is_nan(g) else g

# ---------- skipping ----------
func _input(e: InputEvent) -> void:
	if Benchmark.on:
		if e.is_action("perf") or e.is_action("profile"): return
		if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_START, Keys.no()]: get_viewport().set_input_as_handled(); stop(); return
	if title:
		if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); stop()
		return
	var key: bool = e is InputEventKey and e.pressed and not e.echo and not e.alt_pressed and e.physical_keycode not in [KEY_ALT, KEY_META, KEY_CTRL, KEY_SHIFT, KEY_PRINT]
	if not (key or e is InputEventMouseButton and e.pressed or e is InputEventScreenTouch and e.pressed or e is InputEventJoypadButton and e.pressed): return
	get_viewport().set_input_as_handled()
	if e is InputEventKey and e.physical_keycode == KEY_ESCAPE or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START: stop(); return
	if time > 0.5: skip()

# ---------- words ----------
func _bar() -> float: return maxf(0.0, (size.y - size.x / WIDE) / 2.0 if size.x > size.y * 1.35 else size.y * 0.09) * smoothstep(0.0, 1.0, _bars)
## Black above and below, the brush under a line, street signs and small print.
func _draw() -> void:
	var b := _bar()
	if on and _shots[_i].get("black", false): draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	elif on and _shots[_i].has("signs"): _signs(_shots[_i].signs.call(t))
	if on and Game.world.inked >= 1.0: _draw_front(_shots[_i])
	draw_rect(Rect2(0, 0, size.x, b), Color.BLACK); draw_rect(Rect2(0, size.y - b, size.x, b), Color.BLACK)
	if not on: return
	var u := _unit()
	if _shots[_i].has("said"): _subtitle(_shots[_i].said, u)
	for q: Array in _shots[_i].get("words", []):
		var a := _alpha(q)
		if a <= 0.0: continue
		var age: float = t - q[0]
		match q[2]:
			"line":
				var r := _line_box(q)
				var l := _lines(q)
				for i in l.size(): draw_string_outline(Grit.head(), r.position + Vector2(0.0, _px(q) * (0.78 + 0.86 * i)), l[i], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(_px(q)), roundi(_px(q) * 0.22), Color(0.02, 0.015, 0.02, a * 0.5))
				Grit.stroke(self, Rect2(r.position.x, r.end.y + 1.2 * u, r.size.x * smoothstep(0.0, 1.0, age / 0.35), 1.1 * u), Color(Grit.RUST, a), 3)
			"title", "logo":
				var small: String = q[4] if q.size() > 4 else ""
				var px := 4.6 * u
				var w := Grit.wide(Grit.text(), small, px)
				if w > size.x * 0.9: px *= size.x * 0.9 / w; w = size.x * 0.9
				var y := _mid(q) + _px(q) * 0.34
				draw_string_outline(Grit.head(), Vector2(size.x / 2 - _width(q) / 2, y), q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(_px(q)), roundi(_px(q) * 0.16), Color(0.02, 0.015, 0.02, a * 0.55))
				Grit.stroke(self, Rect2(size.x / 2 - _width(q) / 2, y + 2.4 * u, _width(q) * smoothstep(0.0, 1.0, age / 0.5), 1.5 * u), Color(Grit.RUST, a), 5)
				_print(Vector2(size.x / 2 - w / 2, y + 7.5 * u + px * 0.8), small, px, Color(Grit.BONE, a * smoothstep(0.4, 0.9, age)))
			"sign":
				# As it hangs at the corner.
				var px := 5.6 * u
				var w := minf(Grit.wide(Grit.text(), q[3], px), size.x * 0.8)
				var r := Rect2(_margin(), size.y - b - 7.0 * u - px * 1.7, w + px * 1.3, px * 1.7)
				draw_rect(r, Color(Grit.PLATE, a)); draw_rect(r.grow(-px * 0.12), Color(Grit.BONE, a), false, maxf(1.0, px * 0.05))
				_print(Vector2(r.position.x + px * 0.65, r.position.y + px * 1.22), q[3], px, Color(1, 1, 1, a), w + px * 0.5)
			"print": _print(Vector2(size.x / 2 - Grit.wide(Grit.text(), q[3], 3.0 * u) / 2, size.y - b * 0.4 if b > 6.0 * u else size.y - b - 3.0 * u), q[3], 3.0 * u, Color(Grit.DUST, a))
	if not title and time > 0.8 and time < 5.0:
		var s := tr("Tap to skip") if Game.touch else tr("Any key skips")
		_print(Vector2(size.x - _margin() - Grit.wide(Grit.text(), s, 3.4 * u), size.y - maxf(3.0 * u, b * 0.5 - 1.2 * u)), s, 3.4 * u, Color(Grit.DUST, minf(1.0, 5.0 - time)))
## What stands between the lens and the city: silhouettes, as black as the ink. They move a little against the picture, in the
## steps of the comic.
func _draw_front(s: Dictionary) -> void:
	var ink := ComicPages.INK
	var clock := ComicPages.held(t)
	var k := clock / float(s.secs)
	# Between the black bars.
	var h := size.y - 2.0 * _bar()
	draw_set_transform(Vector2(0, _bar()))
	if s.get("slats", false):
		# Bands of shade across the picture, wide where the window is far.
		var lean := size.x * 0.16
		for i in 13:
			var y := h * (-0.25 + 0.115 * i + 0.02 * k)
			var wide := h * (0.034 + 0.0022 * i)
			draw_colored_polygon(PackedVector2Array([Vector2(0, y + lean), Vector2(size.x, y - lean * 0.4), Vector2(size.x, y - lean * 0.4 + wide), Vector2(0, y + lean + wide)]), Color(ink, 0.80))
	match s.get("front", ""):
		"blinds":
			# Shut to begin with; then somebody turns the rod.
			var open := smoothstep(0.12, 0.42, k)
			var n := 15
			var step := h / n
			if open < 1.0 or k < 0.75:
				var up := -h * 1.15 * smoothstep(0.45, 0.75, k)          # and pulls them up
				for i in n + 1:
					var y := step * i + up * (1.0 - 0.35 * float(i) / n)
					var thick := step * lerpf(1.06, 0.15, open)
					var bow := step * 0.10 * sin(i * 2.4)
					draw_colored_polygon(PackedVector2Array([Vector2(0, y - thick / 2 + bow), Vector2(size.x, y - thick / 2 - bow), Vector2(size.x, y + thick / 2 - bow), Vector2(0, y + thick / 2 + bow)]), ink)
				for x: float in [0.22, 0.76]: draw_line(Vector2(size.x * x, 0), Vector2(size.x * x, h + up), ink, h * 0.004)
		"rail":
			# A railing one looks past: the hand rail, its bars, nothing to see of the rest.
			var x0 := -size.x * 0.03 * k
			var top := func(x: float) -> float: return h * (0.74 + 0.10 * x / size.x)
			draw_colored_polygon(PackedVector2Array([Vector2(0, top.call(0.0)), Vector2(size.x, top.call(size.x)), Vector2(size.x, top.call(size.x) + h * 0.035), Vector2(0, top.call(0.0) + h * 0.028)]), ink)
			for i in 12:
				var x := x0 + size.x * (0.02 + 0.092 * i)
				draw_rect(Rect2(x, top.call(x), h * 0.017, h), ink)
		"window":
			# From inside: the frame, a cross bar, somebody's plant on the sill.
			var x := size.x * (0.075 + 0.012 * k)
			draw_rect(Rect2(0, 0, x, h), ink); draw_rect(Rect2(size.x * (0.80 + 0.012 * k), 0, h * 0.045, h), ink)
			draw_rect(Rect2(size.x * 0.97, 0, size.x * 0.03, h), ink); draw_rect(Rect2(0, h * 0.86, size.x, h * 0.14), ink)
			var foot := Vector2(x + h * 0.13, h * 0.87)
			draw_colored_polygon(PackedVector2Array([foot + Vector2(-0.06, -0.11) * h, foot + Vector2(0.06, -0.11) * h, foot + Vector2(0.045, 0.0) * h, foot + Vector2(-0.045, 0.0) * h]), ink)
			for i in 7:
				var a := -PI / 2 + (i - 3) * 0.33
				var tip := foot + Vector2(0, -0.11 * h) + Vector2.from_angle(a) * h * (0.17 + 0.05 * float(i * 5 % 3))
				var side := Vector2.from_angle(a + PI / 2) * h * 0.013
				var mid := (foot + Vector2(0, -0.11 * h)).lerp(tip, 0.45)
				draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -0.10 * h), mid + side, tip, mid - side]), ink)
	draw_set_transform(Vector2.ZERO)
func _signs(list: Array) -> void:
	var cam: Camera3D = Game.main.camera
	for q: Dictionary in list:
		var top := godot(q.pos)
		if cam.is_position_behind(top): continue
		Hud.tag(self, Grit.text(), q.merged({ "at": cam.unproject_position(top) }), size, 2.7 * _unit() * _shots[_i].get("large", 1.0), Vector2(0, _bar()))
## Who speaks, and what: [who, text]. At the lower edge, over the black where there is any.
func _subtitle(q: Array, u: float) -> void:
	var c: Array = Story.character(q[0])
	var px := 3.7 * u * Settings.letters(100) / 100.0
	var most := minf(size.x - 2.0 * _margin(), px * 40.0)
	var rows := PackedStringArray([""])
	for word: String in q[1].split(" "):
		var more := word if rows[-1] == "" else rows[-1] + " " + word
		if rows[-1] and Grit.wide(Grit.text(), more, px) > most: rows.append(word)
		else: rows[-1] = more
	var y := size.y - 2.6 * u - Hud.safe_margins(self).y - px * 1.25 * (rows.size() - 1)
	var name_ := tr(c[0]).to_upper()
	_print(Vector2(size.x / 2 - Grit.wide(Grit.text(), name_, px * 0.72) / 2, y - px * 1.25), name_, px * 0.72, Color(c[1]).lightened(0.35))
	for i in rows.size(): _print(Vector2(size.x / 2 - Grit.wide(Grit.text(), rows[i], px) / 2, y + px * 1.25 * i), rows[i], px, Grit.BONE)
func _draw_paint() -> void:
	if not on: return
	var h := 0.0
	var use := 1.0
	for q: Array in _shots[_i].get("words", []):
		var a := _alpha(q)
		if a <= 0.0 or q[2] not in ["line", "title", "logo"]: continue
		var px := _px(q)
		h = maxf(h, px)
		var lines := _lines(q)
		if q[2] == "line":
			var r := _line_box(q)
			use = 0.22           # small letters have to be read
			for i in lines.size(): _paint.draw_string(Grit.head(), r.position + Vector2(0, px * (0.78 + 0.86 * i)), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), Color(1, 1, 1, a))
		else:
			use = 0.45
			_paint.draw_string(Grit.head(), Vector2(size.x / 2 - _width(q) / 2, _mid(q) + px * 0.34), q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), Color(1, 1, 1, a))
	var m: ShaderMaterial = _paint.material
	m.set_shader_parameter("h", maxf(1.0, h)); m.set_shader_parameter("t", time); m.set_shader_parameter("use", use)
func _unit() -> float: return minf(size.y, size.x * 0.75) / 100.0
func _margin() -> float: return maxf(size.x * 0.055, 16.0) + Hud.safe_margins(self).x
func _alpha(q: Array) -> float: return clampf(minf((t - float(q[0])) / 0.18, (float(q[0]) + float(q[1]) - t) / 0.25), 0.0, 1.0)
## A town's name stands over its people, not in front of them.
func _mid(q: Array) -> float: return size.y * (0.5 if q[2] == "logo" else 0.33)
func _px(q: Array) -> float:
	if q[2] == "line": return 11.0 * _unit()
	return minf((30.0 if q[2] == "logo" else 24.0) * _unit(), size.x * 0.86 / maxf(0.1, Grit.wide(Grit.head(), q[3], 1.0)))
func _width(q: Array) -> float: return Grit.wide(Grit.head(), q[3], _px(q))
## A line that does not fit is broken once or twice.
func _lines(q: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for part: String in q[3].split("\n"):
		var now := ""
		for word in part.split(" "):
			var more := word if now == "" else now + " " + word
			if now and Grit.wide(Grit.head(), more, _px(q)) > size.x - 2.0 * _margin(): out.append(now); now = word
			else: now = more
		out.append(now)
	return out
func _line_box(q: Array) -> Rect2:
	var l := _lines(q)
	var w := 0.0
	for s in l: w = maxf(w, Grit.wide(Grit.head(), s, _px(q)))
	var h := _px(q) * (0.86 * l.size())
	return Rect2(_margin(), size.y - _bar() - 8.0 * _unit() - h, w, h)
func _print(at: Vector2, s: String, px: float, c: Color, w := -1.0) -> void:
	draw_string_outline(Grit.text(), at, s, HORIZONTAL_ALIGNMENT_LEFT, w, roundi(px), roundi(px * 0.18), Color(0, 0, 0, c.a * 0.6))
	draw_string(Grit.text(), at, s, HORIZONTAL_ALIGNMENT_LEFT, w, roundi(px), c)

# ---------- places ----------
static func godot(q: Vector3) -> Vector3: return World.to_godot(q.x, q.y, q.z)
## The highest thing at a place.
static func roof(x: float, y: float) -> float:
	var g := Game.map.height(x, y, 1e4)
	return 0.0 if is_nan(g) else g
## Nothing of the city between two points.
static func clear(a: Vector3, b: Vector3) -> bool: return open_part(a, b) >= 1.0
## How much of the way from a to b is free, 0 to 1.
static func open_part(a: Vector3, b: Vector3) -> float:
	var n := maxi(3, ceili(a.distance_to(b) / 1.2))
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		if roof(q.x, q.y) > q.z - 0.15: return float(i) / n
	return 1.0

## A smooth way over the streets, for whoever drives in a film: no surprises, no driving test.
class Rail:
	const STEP := 2.0
	var pts := PackedVector2Array()
	var length := 0.0
	func _init(way: PackedVector2Array) -> void:
		var left := 0.0
		for i in range(1, way.size()):
			var d := way[i - 1].distance_to(way[i])
			while left < d: pts.append(way[i - 1].lerp(way[i], left / d)); left += STEP
			left -= d
		for n in 6:
			var was := pts.duplicate()
			for i in range(1, pts.size() - 1): pts[i] = was[i] * 0.4 + (was[i - 1] + was[i + 1]) * 0.3
		length = maxf(0.0, (pts.size() - 1) * STEP)
	func at(s: float, side := 0.0) -> Vector2:
		var f := clampf(s / STEP, 0.0, maxf(0.0, pts.size() - 1.001))
		var i := int(f)
		return pts[i].lerp(pts[i + 1], f - i) + Vector2.from_angle(yaw(s) + PI / 2.0) * side
	func yaw(s: float) -> float: return (_raw(s + 2.5) - _raw(s - 2.5)).angle()
	func _raw(s: float) -> Vector2:
		var f := clampf(s / STEP, 0.0, maxf(0.0, pts.size() - 1.001))
		return pts[int(f)].lerp(pts[int(f) + 1], f - int(f))
	## Puts a vehicle there; side: m to the left of the way.
	func put(c: CarBody, s: float, v: float, side := 0.0, slide := 0.0) -> void:
		var q := at(s, side)
		var a := yaw(s) + slide
		# The ground under the next 5 m each way, near ones count more: a kerb is a slope then, not a kick.
		var foot := floorf(s * 2.0)
		var f := s * 2.0 - foot
		var h := 0.0
		var rise := 0.0
		var all := 0.0
		for i in range(-9, 11):
			var g := _ground(at((foot + i) * 0.5, side), c.h)
			var d := i - f
			var w := 1.0 + cos(PI * d / 10.0)
			all += w; h += g * w; rise += g * sin(PI * d / 10.0) * PI / 10.0
		h /= all; rise /= all
		c.place(q.x, q.y, h, a, atan(rise * 2.0) if c.type != "heli" else 0.0)
		c.roll = clampf(angle_difference(yaw(s - 3.0), yaw(s + 3.0)) / 6.0 * v * v * (-0.1 if c.is_two_wheeled() else 0.012), -0.6, 0.6)
		c.v = v; c.out = 0.0
		var p := Game.player
		if p.car == c: p.x = q.x; p.y = q.y; p.h = h; p.yaw = a; p.vx = cos(a) * v; p.vy = sin(a) * v; p.spin = 0.0; p.vz = 0.0
	static func _ground(q: Vector2, ref: float) -> float:
		var g := Game.map.height(q.x, q.y, ref, 1.5)
		return ref if is_nan(g) else g
	## Sends the traffic between two points of the way home.
	func sweep(from: float, to: float, wide := 3.0) -> void:
		if Game.traffic == null: return
		for s in range(int(from), int(to), 4):
			var q := at(s)
			for c: CarBody in Game.traffic.vehicles_near(q.x, q.y, 12.0): if c.distance_to_point(q.x, q.y) < wide: Game.traffic.remove_vehicle(c)
