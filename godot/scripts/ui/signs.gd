class_name Signs
## Pictures of buttons and keys that can stand in any text: a font whose letters are drawn when
## they are first asked for, in the look of the controller in use. Grit's fonts fall back on it.

const ROOM := 0xF0000              # private use, nobody's letters
const BODY := Color("2a2826")
const BONE := Color("f4efe4")
## Colours of A, B, X, Y (south, east, west, north) on the controllers that have some.
const INKS := { "xbox": [Color("5fbf3f"), Color("e0503c"), Color("3f8fe0"), Color("f0b428")], "sony": [Color("8fb4f0"), Color("f0786e"), Color("e49ad0"), Color("5fd0b4")], "nintendo": [BONE, BONE, BONE, BONE] }
const FACES := { "xbox": ["A", "B", "X", "Y"], "sony": ["cross", "circle", "square", "triangle"], "nintendo": ["B", "A", "Y", "X"] }
const SHOULDERS := { "xbox": ["LB", "RB", "LT", "RT"], "sony": ["L1", "R1", "L2", "R2"], "nintendo": ["L", "R", "ZL", "ZR"] }
## Beside the buttons that Gamepad knows.
const LT := 100
const RT := 101
const LEFT := 102                  # the left stick, and pushed all the way
const PUSH := 103

static var _font: FontFile
static var _codes := {}            # what it shows -> its letter
static var _px := 36               # height of a picture

static func font() -> FontFile:
	if _font: return _font
	_font = FontFile.new()
	_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	_measure()
	return _font
static func _measure() -> void:
	var f := roundi(_px / 1.3)
	_font.fixed_size = f
	_font.set_cache_ascent(0, f, f * 0.9); _font.set_cache_descent(0, f, f * 0.2)
	_font.set_cache_scale(0, f, 1.0)
## Drawn anew when the window needs much finer or coarser ones.
static func fit(scale: float) -> void:
	var want := clampi(roundi(24.0 * scale), 28, 84)
	font()
	if absf(want - _px) < _px * 0.3: return
	_px = want
	# Not clear_cache(): the font would go on asking for the one that it has just thrown away.
	_font.clear_size_cache(0); _measure()     # with the sizes that outlined text has added
	for id: String in _codes: _put(_codes[id], _paint(id))
	_font.emit_changed()

# ---------- what others ask for ----------
## A button of the controller, as the player has them arranged.
static func pad(role: int) -> String: return _of("%s:%d" % [family(), Keys.button(role) if role < LT else role])
## Exactly this button, whatever was put on it: for menus.
static func plate(b: int) -> String: return _of("%s:%d" % [family(), b])
static func key(action: String) -> String: return code(Keys.code(action))
static func code(c: int) -> String: return _of("mouse:%d" % -c) if c < 0 else _of("key:" + Keys.title(c))
## The left mouse button has no place in Keys: it always fires.
static func mouse(b: int) -> String: return _of("mouse:%d" % b)
## Whatever is in use.
static func hint(action: String, role: int) -> String: return pad(role) if Game.pad_active else key(action)
static func family() -> String:
	var d: int = Game.main.pad.device() if Game.main and Game.main.get("pad") else 0
	return kin(Input.get_joy_name(d))
static func kin(name: String) -> String:
	var n := name.to_lower()
	for w: String in ["ps3", "ps4", "ps5", "sony", "dualsense", "dualshock", "playstation"]: if w in n: return "sony"
	for w: String in ["nintendo", "switch", "joy-con", "joycon"]: if w in n: return "nintendo"
	return "xbox"
## In words: for logs and tests.
static func plain(s: String) -> String:
	for id: String in _codes: s = s.replace(char(_codes[id]), id.get_slice(":", 1))
	return s
static func _of(id: String) -> String:
	font()
	if not _codes.has(id):
		_codes[id] = ROOM + _codes.size()
		_put(_codes[id], _paint(id))
	return char(_codes[id])
static func _put(c: int, img: Image) -> void:
	var size := Vector2i(_font.fixed_size, 0)
	var page := c - ROOM
	_font.set_texture_image(0, size, page, img)
	_font.set_glyph_advance(0, size.x, c, Vector2(img.get_width() + _px * 0.06, 0))
	_font.set_glyph_offset(0, size, c, Vector2(_px * 0.03, -_px * 0.79))
	_font.set_glyph_size(0, size, c, img.get_size())
	_font.set_glyph_uv_rect(0, size, c, Rect2(Vector2.ZERO, img.get_size()))
	_font.set_glyph_texture_idx(0, size, c, page)

# ---------- drawing ----------
static func _sheet(wide := 1.0) -> Image:
	var img := Image.create_empty(ceili(_px * wide), _px, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	return img
static func _paint(id: String) -> Image:
	var kind := id.get_slice(":", 0)
	var what := id.substr(kind.length() + 1)
	if kind == "key": return _cap(what)
	if kind == "mouse": return _mouse(int(what))
	var b := int(what)
	if b <= JOY_BUTTON_Y: return _face(kind, b)
	match b:
		JOY_BUTTON_LEFT_SHOULDER: return _shoulder(SHOULDERS[kind][0], false)
		JOY_BUTTON_RIGHT_SHOULDER: return _shoulder(SHOULDERS[kind][1], false)
		LT: return _shoulder(SHOULDERS[kind][2], true)
		RT: return _shoulder(SHOULDERS[kind][3], true)
		JOY_BUTTON_LEFT_STICK: return _stick("L3", 0)
		JOY_BUTTON_RIGHT_STICK: return _stick("R3", 0)
		LEFT: return _stick("L", 1)
		PUSH: return _stick("L", 2)
		JOY_BUTTON_DPAD_UP: return _cross(Vector2.UP)
		JOY_BUTTON_DPAD_DOWN: return _cross(Vector2.DOWN)
		JOY_BUTTON_DPAD_LEFT: return _cross(Vector2.LEFT)
		JOY_BUTTON_DPAD_RIGHT: return _cross(Vector2.RIGHT)
	return _cap(Lang.t(Keys.PAD_NAMES.get(b, "?")))
static func _face(kind: String, b: int) -> Image:
	var img := _sheet()
	var c := Vector2.ONE * _px / 2.0
	var ink: Color = INKS[kind][b]
	_disc(img, c, _px * 0.47, ink); _disc(img, c, _px * 0.40, BODY)
	var s := _px * 0.17
	match FACES[kind][b]:
		"cross": _line(img, c - Vector2(s, s), c + Vector2(s, s), _px * 0.045, ink); _line(img, c + Vector2(-s, s), c + Vector2(s, -s), _px * 0.045, ink)
		"circle": _disc(img, c, s * 1.35, ink); _disc(img, c, s * 0.85, BODY)
		"square": for i in 4: _line(img, c + Vector2(s, s).rotated(i * PI / 2.0), c + Vector2(s, s).rotated((i + 1) * PI / 2.0), _px * 0.045, ink)
		"triangle":
			var m := c + Vector2(0, _px * 0.03)
			for i in 3: _line(img, m + Vector2(0, -s * 1.35).rotated(i * TAU / 3.0), m + Vector2(0, -s * 1.35).rotated((i + 1) * TAU / 3.0), _px * 0.045, ink)
		var letter: _print(img, letter, c, _px * 0.6, ink)
	return img
static func _shoulder(text: String, trigger: bool) -> Image:
	var img := _sheet(1.3)
	var r := Rect2(_px * 0.05, _px * (0.06 if trigger else 0.2), _px * 1.2, _px * (0.88 if trigger else 0.62))
	_slab(img, r, _px * (0.3 if trigger else 0.2), BONE); _slab(img, r.grow(-_px * 0.07), _px * (0.24 if trigger else 0.14), BODY)
	_print(img, text, r.get_center(), _px * 0.5, BONE)
	return img
## way: 0 pressed in, 1 moved, 2 pushed all the way.
static func _stick(text: String, way: int) -> Image:
	var img := _sheet()
	var c := Vector2.ONE * _px / 2.0
	_disc(img, c, _px * 0.47, BONE); _disc(img, c, _px * 0.41, BODY)
	var at := c + (Vector2(0, -_px * 0.12) if way == 2 else Vector2.ZERO)
	_disc(img, at, _px * 0.27, BONE); _print(img, text, at, _px * 0.42, BODY)
	if way == 1: for i in 4:
		var u := Vector2.from_angle(i * PI / 2.0)
		_line(img, c + u * _px * 0.34, c + u * _px * 0.36, _px * 0.035, BONE)
	return img
static func _cross(u: Vector2) -> Image:
	var img := _sheet()
	var c := Vector2.ONE * _px / 2.0
	for grow: float in [0.0, -0.06]:
		for d: Vector2 in [Vector2(0.92, 0.36), Vector2(0.36, 0.92)]:
			_slab(img, Rect2(c - d * _px / 2.0, d * _px).grow(grow * _px), _px * 0.08, BONE if grow == 0.0 else BODY)
	_disc(img, c + u * _px * 0.29, _px * 0.12, Color("f0b428"))
	return img
static func _cap(text: String) -> Image:
	var s := text.to_upper() if text.length() == 1 else text
	var w := _wide(s, _px * 0.52)
	var img := _sheet(maxf(1.0, w / _px + 0.42))
	var r := Rect2(_px * 0.04, _px * 0.05, img.get_width() - _px * 0.08, _px * 0.9)
	_slab(img, r, _px * 0.16, Color("9a9488")); _slab(img, Rect2(r.position, r.size - Vector2(0, _px * 0.11)), _px * 0.16, BONE)
	_print(img, s, r.get_center() - Vector2(0, _px * 0.055), _px * 0.52, BODY)
	return img
static func _mouse(b: int) -> Image:
	var img := _sheet(0.8)
	var r := Rect2(_px * 0.08, _px * 0.03, _px * 0.64, _px * 0.94)
	var c := r.get_center()
	_slab(img, r, _px * 0.31, BONE); _slab(img, r.grow(-_px * 0.06), _px * 0.25, BODY)
	var hot := Color("f0b428")
	if b in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var part := _sheet(0.8)
		_slab(part, r.grow(-_px * 0.09), _px * 0.22, hot)
		var half := Rect2i(0 if b == MOUSE_BUTTON_LEFT else int(c.x), 0, int(c.x), int(_px * 0.45))
		img.blend_rect(part, half, half.position)
	_line(img, Vector2(r.position.x + _px * 0.06, _px * 0.46), Vector2(r.end.x - _px * 0.06, _px * 0.46), _px * 0.022, BONE)
	_line(img, Vector2(c.x, _px * 0.08), Vector2(c.x, _px * 0.46), _px * 0.022, BONE)
	if b == MOUSE_BUTTON_MIDDLE: _line(img, Vector2(c.x, _px * 0.2), Vector2(c.x, _px * 0.36), _px * 0.085, hot)
	elif b > MOUSE_BUTTON_RIGHT: _print(img, str(b - 4), Vector2(c.x, _px * 0.68), _px * 0.36, hot)
	return img

static func _over(img: Image, x: int, y: int, c: Color, a: float) -> void:
	if a > 0.0: img.set_pixel(x, y, img.get_pixel(x, y).blend(Color(c, minf(1.0, a))) if a < 1.0 or c.a < 1.0 else c)
static func _disc(img: Image, m: Vector2, r: float, c: Color) -> void: _line(img, m, m, r, c)
static func _line(img: Image, a: Vector2, b: Vector2, r: float, c: Color) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(r + 1.0).intersection(Rect2(Vector2.ZERO, img.get_size()))
	var d := b - a
	for y in range(floori(box.position.y), ceili(box.end.y)): for x in range(floori(box.position.x), ceili(box.end.x)):
		var p := Vector2(x + 0.5, y + 0.5) - a
		var t := clampf(p.dot(d) / d.length_squared(), 0.0, 1.0) if d != Vector2.ZERO else 0.0
		_over(img, x, y, c, r - p.distance_to(d * t) + 0.5)
static func _slab(img: Image, r: Rect2, round: float, c: Color) -> void:
	var m := r.get_center()
	var h := r.size / 2.0 - Vector2.ONE * round
	for y in range(maxi(0, floori(r.position.y)), mini(img.get_height(), ceili(r.end.y))): for x in range(maxi(0, floori(r.position.x)), mini(img.get_width(), ceili(r.end.x))):
		var q := (Vector2(x + 0.5, y + 0.5) - m).abs() - h
		_over(img, x, y, c, round - q.max(Vector2.ZERO).length() - minf(maxf(q.x, q.y), 0.0) + 0.5)
static func _wide(s: String, px: float) -> float: return Grit.wide(Grit.text(), s, px)
## Letters out of the game's own font, centred.
static func _print(img: Image, s: String, m: Vector2, px: float, c: Color) -> void:
	var f := Grit.text() as FontFile
	var size := Vector2i(roundi(px), 0)
	var x := m.x - _wide(s, size.x) / 2.0
	for i in s.length():
		var g := f.get_glyph_index(size.x, s.unicode_at(i), 0)
		if g == 0: x += size.x * 0.4; continue
		f.render_glyph(0, size, g)
		var uv := Rect2i(f.get_glyph_uv_rect(0, size, g))
		var at := Vector2i((Vector2(x, m.y + px * 0.4) + f.get_glyph_offset(0, size, g)).round())
		var page := f.get_glyph_texture_idx(0, size, g)
		if uv.has_area() and page >= 0:
			var from := f.get_texture_image(0, size, page)
			for v in uv.size.y: for u in uv.size.x:
				var to := at + Vector2i(u, v)
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(to): _over(img, to.x, to.y, c, from.get_pixel(uv.position.x + u, uv.position.y + v).a)
		x += f.get_glyph_advance(0, size.x, g).x
