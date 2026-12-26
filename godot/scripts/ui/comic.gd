class_name Comic
extends Control
## The printed side of the city: sounds become words in jagged bursts where they happen, big
## moments slam onto the page, and being wasted or busted turns the picture into ink dots.
## The child of the Hud, so it stands still with it while the menu is open.

const PAPER := Color("fff3c4")
const INK := Color("120a10")
const YELLOW := Color("ffd820")
const RED := Color("e8281c")
const ORANGE := Color("ff8a1c")
const BLUE := Color("2a6cf0")
const MOST := 6                    # words at once
## Sound -> [words, size, burst colour (clear: letters only), letters, seconds between two, chance]
const WORDS := {
	"explosion": [["KABOOM!", "BOOM!", "KA-BLAM!", "BA-DOOM!"], 74, RED, YELLOW, 0.15, 1.0],
	"cannon": [["THOOM!", "BOOOM!"], 60, ORANGE, PAPER, 0.5, 1.0],
	"crash_3": [["KRAASH!", "SMASH!", "KRUNCH!"], 58, ORANGE, PAPER, 0.4, 1.0],
	"crash_2": [["CRASH!", "WHAM!", "BANG!"], 44, YELLOW, RED, 0.7, 1.0],
	"crash_1": [["BONK!", "THUNK!", "BUMP!"], 28, Color.TRANSPARENT, PAPER, 1.5, 0.6],
	"body": [["OOF!", "WHUMP!", "THUD!", "UGH!"], 40, YELLOW, RED, 0.4, 1.0],
	"punch": [["POW!", "BIFF!", "BAM!", "SOCK!", "WHACK!"], 46, YELLOW, RED, 0.25, 1.0],
	"hit_metal": [["PING!", "TINK!", "SPANG!"], 26, Color.TRANSPARENT, PAPER, 0.8, 0.6],
	"shot": [["BANG!", "BLAM!"], 34, Color.TRANSPARENT, YELLOW, 1.0, 0.7],
	"rifle": [["KRAK!", "BLAM!"], 38, Color.TRANSPARENT, YELLOW, 1.0, 0.7],
	"smg": [["RATATATAT!", "BRRRAP!"], 34, Color.TRANSPARENT, YELLOW, 1.4, 1.0],
	"shotgun": [["BA-BLAM!", "CHOOM!"], 46, ORANGE, PAPER, 0.8, 1.0],
	"launch": [["FWOOOSH!"], 40, Color.TRANSPARENT, ORANGE, 0.8, 1.0],
	"flame": [["FWOOOM!"], 38, Color.TRANSPARENT, ORANGE, 2.0, 1.0],
	"scream": [["AAAARGH!", "AAAIEEE!", "HOT! HOT!"], 40, Color.TRANSPARENT, ORANGE, 0.8, 0.8],
	"bark": [["WOOF!", "WUFF!", "GRRR!"], 30, Color.TRANSPARENT, Color("ffe08a"), 1.2, 0.8],
	"glass": [["KRISH!", "TINKLE!"], 32, Color.TRANSPARENT, Color("a8e4ff"), 0.8, 1.0],
	"pole": [["KLONK!", "CLANG!"], 38, BLUE, PAPER, 0.6, 1.0],
	"swing": [["WHIFF!"], 24, Color.TRANSPARENT, PAPER, 1.5, 0.4],
	"horn_car": [["HONK!", "BEEP!"], 24, Color.TRANSPARENT, PAPER, 5.0, 0.5],
	"horn_big": [["HOOONK!"], 30, Color.TRANSPARENT, PAPER, 5.0, 0.7],
	"tram_bell": [["DING DING!"], 24, Color.TRANSPARENT, PAPER, 6.0, 0.7],
	"hey": [["HEY!", "OI!", "HALLO?!", "WATCH IT!"], 30, Color.TRANSPARENT, Color("ffe08a"), 0.6, 1.0],
}

static var _type: FontFile
var shake := 0.0                   # m, read by the camera
var _words: Array[Dictionary] = []
var _next := {}                    # sound -> when it may speak again
var _big := {}                     # the message across the page
var _t := 0.0
var _down := 0.0
var _heat := 0
var _bangs := 0
var _bang_at := -9.0
var _rng := RandomNumberGenerator.new()   # not the game's: the page must not change the story
var _dots: ImageTexture
var _ink := ColorRect.new()
var _page := Control.new()

static func face() -> FontFile:
	if _type == null:
		_type = load("res://assets/fonts/bangers.woff2")
		_type.fallbacks = [Signs.font(), ThemeDB.fallback_font] as Array[Font]
	return _type
static func enabled() -> bool: return Settings.get_value("comic")

func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/comic_ink.gdshader")
	_ink.material = m; _ink.visible = false
	for c: Control in [self, _ink, _page]:
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE
		if c != self: add_child(c)
	_page.texture_repeat = TEXTURE_REPEAT_ENABLED
	_page.draw.connect(_draw_page)
	# Ink dots that grow downwards.
	var img := Image.create_empty(32, 256, false, Image.FORMAT_RGBA8)
	for y in 256: for x in 32:
		var d := 99.0
		for q: Vector2 in [Vector2(0, 0), Vector2(32, 0), Vector2(16, 16), Vector2(0, 32), Vector2(32, 32)]: d = minf(d, Vector2(x, y % 32).distance_to(q))
		img.set_pixel(x, y, Color(1, 1, 1, clampf(maxf(0.0, y - 70.0) / 186.0 * 13.0 - d + 0.5, 0.0, 1.0)))
	_dots = ImageTexture.create_from_image(img)
	Bus.heard.connect(_heard)

func clear() -> void:
	_words.clear(); _next.clear(); _big = {}
	_down = 0.0; _heat = 0; _bangs = 0; shake = 0.0; _ink.visible = false

## A sound at a place in the map frame.
func _heard(n: String, x: float, y: float, h: float) -> void:
	if not enabled(): return
	var p := Game.player
	var near := 1.0 - minf(1.0, Vector2(x - p.x, y - p.y).length() / 60.0)
	if n in ["explosion", "cannon", "crash_3"]: shake = maxf(shake, near * (1.3 if n == "explosion" else 0.6))
	if not WORDS.has(n): return
	var w: Array = WORDS[n]
	if _t < _next.get(n, 0.0): return
	_next[n] = _t + w[4]
	if _rng.randf() > w[5]: return
	if not word(w[0][_rng.randi() % w[0].size()], Vector3(x, y, h), w[1], w[2], w[3]) or n != "explosion": return
	_bangs = _bangs + 1 if _t - _bang_at < 2.5 else 1
	_bang_at = _t
	if _bangs == 3: stamp("Chain reaction!", ORANGE)
## A word at a place; false if that is out of the picture.
func word(text: String, at: Vector3, px: float, burst: Color, letters: Color) -> bool:
	var s: Variant = _screen(at)
	if s == null or not Rect2(Vector2.ZERO, size).grow(30).has_point(s): return false
	if _words.size() >= MOST: _words.pop_front()
	_words.append({ "text": text, "at": at, "px": px, "burst": burst, "letters": letters, "t": 0.0, "life": 0.7 + px * 0.008, "turn": _rng.randf_range(-0.22, 0.12),
		"off": Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-1.5, -1.0)) * px, "seed": _rng.randi() })
	return true
## A slanted line at the side: news, not a disaster.
func stamp(text: String, color: Color) -> void:
	_words.append({ "text": tr(text).to_upper(), "at": null, "px": 46.0, "burst": color, "letters": PAPER, "t": 0.0, "life": 1.7, "turn": -0.12, "off": Vector2.ZERO, "seed": _rng.randi() })
## Across the page, with a caption. kind "", "good", "bad", "wasted" or "busted".
func splash(text: String, caption: String, kind: String) -> void:
	caption = tr(caption)
	_big = { "text": tr(text).to_upper(), "caption": caption, "kind": kind, "t": 0.0, "life": maxf(3.0, caption.length() * 0.06), "seed": _rng.randi() }
	if kind != "": shake = maxf(shake, 0.4)

func _screen(at: Vector3) -> Variant:
	var cam := get_viewport().get_camera_3d()
	var q := World.to_godot(at.x, at.y, at.z + 1.0)
	return cam.unproject_position(q) if cam and not cam.is_position_behind(q) else null

func _process(dt: float) -> void:
	_t += dt
	shake = maxf(0.0, shake - dt * 2.2)
	if not Game.running or Game.classic == null: return
	var on := enabled()
	if not on: _words.clear(); _big = {}
	for w in _words: w.t += dt
	_words = _words.filter(func(w: Dictionary) -> bool: return w.t < w.life)
	if _big: _big.t += dt; if _big.t > _big.life: _big = {}
	# The police take an interest, or lose it.
	var k := Game.classic
	var level: int = k.level() if k.on else 0
	if on and level > _heat: stamp("Wanted!" if _heat == 0 else ["", "", "Hotter!", "Red hot!", "Manhunt!", "Public enemy!"][level], RED)
	elif on and level == 0 and _heat > 0 and k.on and not k.frozen() and _down == 0.0: stamp("Lost them!", Color("22a04a"))
	_heat = level
	var out := on and k.frozen()
	_down = move_toward(_down, 1.0 if out else 0.0, dt * (7.0 if out else 3.0))
	_ink.visible = _down > 0.0
	if _ink.visible:
		var m: ShaderMaterial = _ink.material
		if out: m.set_shader_parameter("paper", (BLUE if fmod(_t, 0.9) < 0.45 or not Settings.get_value("flashes") else RED).lightened(0.25) if k.down == "arrest" else Color("ff5a3c"))
		m.set_shader_parameter("amount", _down); m.set_shader_parameter("beat", floorf(_t * (8.0 if Settings.get_value("flashes") else 1.0))); m.set_shader_parameter("dot_px", maxf(5.0, 7.0 * _unit() * get_window().content_scale_factor))
	_page.queue_redraw()

func _unit() -> float: return clampf(minf(size.x / 900.0, size.y / 640.0), 0.5, 2.0)
## In with a bounce, out in a blink.
static func _pop(t: float, life: float, from: float) -> float:
	if t < 0.1: return lerpf(from, 1.12, t / 0.1)
	if t < 0.2: return lerpf(1.12, 1.0, (t - 0.1) / 0.1)
	return clampf((life - t) / 0.12, 0.0, 1.0)

func _draw_page() -> void:
	_speed_lines()
	var u := _unit()
	var row := 0
	for w in _words:
		var k: float = u * 0.85 * _pop(w.t, w.life, 0.2)
		if k <= 0.01: continue
		var q := Vector2(size.x * 0.24, size.y * 0.60 + row * 90.0 * u)
		if w.at == null: row += 1; q.x -= maxf(0.0, 0.25 - w.t) * size.x * 1.6
		else:
			var s: Variant = _screen(w.at)
			if s == null: continue
			q = s + (w.off + Vector2(0, -14.0 * w.t)) * u
		var half: Vector2 = Vector2(_len(w.text, w.px) / 2 + w.px * 0.45, w.px * 0.85) * u
		if w.burst.a > 0.0: half *= Vector2(1.25, 1.15)
		q = q.clamp(half, (size - half).max(half))
		if w.burst.a > 0.0: _burst(q, Vector2(_len(w.text, w.px) / 2 + w.px * 0.45, w.px * 0.72), k, w.turn * 0.5, w.burst, w.seed)
		_letters(q, w.text, w.px, k, w.turn, w.letters, w.seed)
	if _big: _draw_big(u)
	_page.draw_set_transform(Vector2.ZERO)

func _draw_big(u: float) -> void:
	var b := _big
	var bad: bool = b.kind in ["wasted", "busted"]
	var px := 150.0 if bad else 84.0
	px = minf(px, px * (size.x / u - 110.0) / (_len(b.text, px) + px * 0.9))
	var at := Vector2(size.x / 2, size.y * (0.42 if bad else 0.30))
	var k: float = u * _pop(b.t, b.life, 3.0)
	if k <= 0.01: return
	var half := _len(b.text, px) / 2 + px * 0.4
	if bad: at += Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 5.0 * u * maxf(0.0, 1.0 - b.t * 1.6)
	if b.kind == "":
		# A title card.
		for q: Array in [[Vector2(7, 9), 5.0, INK], [Vector2.ZERO, 5.0, INK], [Vector2.ZERO, 0.0, YELLOW]]: _slab(at, Vector2(half, px * 0.62), k, q[0], q[1], q[2])
	else: _burst(at, Vector2(half, px * 0.78), k, -0.03, { "good": Color("22a04a"), "busted": BLUE, "wasted": INK }.get(b.kind, RED), b.seed, PAPER if b.kind == "wasted" else INK)
	_letters(at, b.text, px, k, -0.05, { "good": YELLOW, "busted": YELLOW, "wasted": RED, "": RED }.get(b.kind, PAPER), b.seed)
	if b.caption == "" or b.t < 0.35: return
	# The narrator's box.
	var cpx := minf(26.0, 26.0 * (size.x / u - 50.0) / _len(b.caption, 26.0))
	var w := _len(b.caption, cpx) + 26.0
	var c := at + Vector2(0, px * (1.08 if b.kind else 0.95) + 16.0) * u
	_page.draw_set_transform(c, 0.02, Vector2.ONE * u * minf(1.0, k / u))
	_page.draw_rect(Rect2(-w / 2 + 5, -cpx * 0.75 + 5, w, cpx * 1.5), INK)
	_page.draw_rect(Rect2(-w / 2 - 3, -cpx * 0.75 - 3, w + 6, cpx * 1.5 + 6), INK)
	_page.draw_rect(Rect2(-w / 2, -cpx * 0.75, w, cpx * 1.5), PAPER)
	_page.draw_string(face(), Vector2(-w / 2 + 13, cpx * 0.36), b.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(cpx), INK)

func _slab(at: Vector2, half: Vector2, k: float, off: Vector2, grow: float, c: Color) -> void:
	_page.draw_set_transform(at + off * k, -0.05, Vector2.ONE * k)
	var x := half.x + grow
	var y := half.y + grow
	_page.draw_colored_polygon(PackedVector2Array([Vector2(-x + 12, -y), Vector2(x + 12, -y), Vector2(x - 12, y), Vector2(-x - 12, y)]), c)
	if c == YELLOW: _page.draw_colored_polygon(PackedVector2Array([Vector2(-x + 12, -y), Vector2(x + 12, -y), Vector2(x - 12, y), Vector2(-x - 12, y)]), Color(ORANGE, 0.8), PackedVector2Array([Vector2(-x / 32, 0.5 - y / 128), Vector2(x / 32, 0.5 - y / 128), Vector2(x / 32, 0.5 + y / 128), Vector2(-x / 32, 0.5 + y / 128)]), _dots)
## A jagged star around text of this half size: shadow, outline, colour, dots.
func _burst(at: Vector2, half: Vector2, k: float, turn: float, color: Color, seed_: int, line := INK) -> void:
	_rng.seed = seed_
	var n := clampi(roundi((half.x + half.y) / 13.0), 11, 26)
	var dirs: Array[Vector2] = []
	var rad: Array[float] = []
	for i in n * 2:
		dirs.append(Vector2.from_angle((i + _rng.randf_range(-0.25, 0.25)) * PI / n))
		rad.append(_rng.randf_range(1.42, 1.75) if i % 2 == 0 else _rng.randf_range(1.06, 1.16))
	_rng.randomize()
	var tall := half.y * 3.5
	for pass_: Array in [[6.0, Vector2(8, 10), Color(INK, 0.75)], [5.0, Vector2.ZERO, line], [0.0, Vector2.ZERO, color]]:
		var pts := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in dirs.size():
			var q: Vector2 = dirs[i] * (half * rad[i] + Vector2.ONE * float(pass_[0]) * (1.7 if i % 2 == 0 else 1.0))
			pts.append(q); uv.append(Vector2(q.x / tall * 8.0, clampf(q.y / tall + 0.5, 0.0, 1.0)))
		_page.draw_set_transform(at + pass_[1] * k, turn, Vector2.ONE * k)
		_page.draw_colored_polygon(pts, pass_[2])
		if pass_[2] == color: _page.draw_colored_polygon(pts, Color(color.darkened(0.45) if color.get_luminance() > 0.1 else Color("5a1420"), 0.75), uv, _dots)
static func _len(s: String, px: float) -> float: return face().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x * 1.04
## Hand lettering: every letter a little off, thick ink around, a solid edge below.
func _letters(at: Vector2, s: String, px: float, k: float, turn: float, color: Color, seed_: int) -> void:
	var f := face()
	var n := roundi(px)
	var x := -_len(s, px) / 2
	var spots: Array[Array] = []
	for i in s.length():
		var w := f.get_string_size(s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x * 1.04
		var r := float(hash(seed_ + i * 7919) % 1000) / 1000.0 - 0.5
		spots.append([Vector2(x + w / 2, r * px * 0.1), r * 0.16, w / 1.04, s[i]])
		x += w
	for step: int in 3:
		for q in spots:
			_page.draw_set_transform_matrix(Transform2D(turn, Vector2.ONE * k, 0.0, at + (Vector2(px, px) * 0.05 * k if step == 0 else Vector2.ZERO)) * Transform2D(q[1], q[0]))
			var o := Vector2(-q[2] / 2, px * 0.36)
			if step < 2: _page.draw_string_outline(f, o, q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, n, maxi(6, roundi(px * 0.2)), INK)
			else: _page.draw_string(f, o, q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, n, color)

## Ink strokes from the edges at high speed.
func _speed_lines() -> void:
	var p := Game.player
	if not enabled() or p == null or p.mode != PlayerBody.CAR or Game.classic.frozen(): return
	var a := clampf((p.speed() - 24.0) / 16.0, 0.0, 1.0)
	if a <= 0.0: return
	var beat := int(_t * 14.0)
	var c := size / 2
	for i in 46:
		var r := float(hash(beat * 101 + i) % 1000) / 1000.0
		var d := Vector2.from_angle((i + r) * TAU / 46.0)
		var side := d.orthogonal() * (2.0 + 7.0 * r) * _unit()
		var far := d * size.length() * 0.52
		_page.draw_colored_polygon(PackedVector2Array([c + far + side, c + far - side, c + d * size * (0.52 - (0.05 + 0.13 * r) * a)]), Color(1, 1, 1, 0.5 * a))
