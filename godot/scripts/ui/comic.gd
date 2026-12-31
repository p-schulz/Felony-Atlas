class_name Comic
extends Control
## The printed side of the city: sounds become words on split wedges where they happen, big
## moments slam onto the page, and being wasted or busted turns the picture into ink dots.
## The child of the Hud, so it stands still with it while the menu is open.

## Two inks on black paper.
const PAPER := Color("f2ead8")
const INK := Color("07060a")
const RED := Color("d01a15")
const DARK := Color("5e0d0b")
const MOST := 6                    # words at once
## Sound -> [words, size, burst colour (clear: letters only), letters, seconds between two, chance]
const WORDS := {
	"explosion": [["KABOOM!", "BOOM!", "KA-BLAM!", "BA-DOOM!"], 74, RED, PAPER, 0.15, 1.0],
	"cannon": [["THOOM!", "BOOOM!"], 60, DARK, PAPER, 0.5, 1.0],
	"crash_3": [["KRAASH!", "SMASH!", "KRUNCH!"], 58, DARK, PAPER, 0.4, 1.0],
	"crash_2": [["CRASH!", "WHAM!", "BANG!"], 44, PAPER, RED, 0.7, 1.0],
	"crash_1": [["BONK!", "THUNK!", "BUMP!"], 28, Color.TRANSPARENT, PAPER, 1.5, 0.6],
	"body": [["OOF!", "WHUMP!", "THUD!", "UGH!"], 40, PAPER, RED, 0.4, 1.0],
	"punch": [["POW!", "BIFF!", "BAM!", "SOCK!", "WHACK!"], 46, PAPER, RED, 0.25, 1.0],
	"hit_metal": [["PING!", "TINK!", "SPANG!"], 26, Color.TRANSPARENT, PAPER, 0.8, 0.6],
	"shot": [["BANG!", "BLAM!"], 34, Color.TRANSPARENT, PAPER, 1.0, 0.7],
	"rifle": [["KRAK!", "BLAM!"], 38, Color.TRANSPARENT, PAPER, 1.0, 0.7],
	"smg": [["RATATATAT!", "BRRRAP!"], 34, Color.TRANSPARENT, PAPER, 1.4, 1.0],
	"shotgun": [["BA-BLAM!", "CHOOM!"], 46, DARK, PAPER, 0.8, 1.0],
	"launch": [["FWOOOSH!"], 40, Color.TRANSPARENT, RED, 0.8, 1.0],
	"flame": [["FWOOOM!"], 38, Color.TRANSPARENT, RED, 2.0, 1.0],
	"scream": [["AAAARGH!", "AAAIEEE!", "HOT! HOT!"], 40, Color.TRANSPARENT, RED, 0.8, 0.8],
	"bark": [["WOOF!", "WUFF!", "GRRR!"], 30, Color.TRANSPARENT, PAPER, 1.2, 0.8],
	"glass": [["KRISH!", "TINKLE!"], 32, Color.TRANSPARENT, PAPER, 0.8, 1.0],
	"pole": [["KLONK!", "CLANG!"], 38, DARK, PAPER, 0.6, 1.0],
	"swing": [["WHIFF!"], 24, Color.TRANSPARENT, PAPER, 1.5, 0.4],
	"horn_car": [["HONK!", "BEEP!"], 24, Color.TRANSPARENT, PAPER, 5.0, 0.5],
	"horn_big": [["HOOONK!"], 30, Color.TRANSPARENT, PAPER, 5.0, 0.7],
	"tram_bell": [["DING DING!"], 24, Color.TRANSPARENT, PAPER, 6.0, 0.7],
	"hey": [["HEY!", "OI!", "HALLO?!", "WATCH IT!"], 30, Color.TRANSPARENT, PAPER, 0.6, 1.0],
}

static var _type: FontFile
var shake := 0.0                   # m, read by the camera
var _words: Array[Dictionary] = []
var _next := {}                    # sound -> when it may speak again
var _big := {}                     # the message across the page
var _t := 0.0
var _down := 0.0
var _card := {}                    # the name of a district, or of an act: { text, small, act, t, life }
var _bill := 0.0                   # s the poster with the player's face is still shown
var _heat := 0
var _bangs := 0
var _bang_at := -9.0
var _rng := RandomNumberGenerator.new()   # not the game's: the page must not change the story
var _ink := ColorRect.new()
var _page := Control.new()

static func face() -> FontFile:
	if _type == null:
		_type = load("res://assets/fonts/league-gothic.woff2")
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
	_page.draw.connect(_draw_page)
	Bus.heard.connect(_heard)

func clear() -> void:
	_words.clear(); _next.clear(); _big = {}; _card = {}; _bill = 0.0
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
	if _bangs == 3: stamp("Chain reaction!", RED)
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

## Where one is, on a slab over the upper edge. act: a new part of the story, larger and with rays.
func card(text: String, small: String, act := false) -> void:
	if act or not _card.get("act", false): _card = { "text": text.to_upper(), "small": small, "act": act, "t": 0.0, "life": 4.2 if act else 3.2 }
func _draw_card(u: float) -> void:
	var c := _card
	var f := face()
	var g := Look._font(ComicPages.LETTERS)
	var act: bool = c.act
	var px := (104.0 if act else 46.0) * u
	px = minf(px, px * (size.x * 0.8) / f.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x)
	var w := f.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x
	var spx: float = (24.0 if act else 16.0) * u * Settings.get_value("text_size") / 100.0
	spx = minf(spx, spx * size.x * 0.86 / maxf(1.0, g.get_string_size(c.small, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(spx)).x))
	var sw := g.get_string_size(c.small, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(spx)).x
	# In and out in the steps of the comic: the slab opens from the middle.
	var k := clampf(minf(ComicPages.held(c.t + 0.09) / 0.25, ComicPages.held(c.life - c.t) / 0.25), 0.0, 1.0)
	if k <= 0.0: return
	var half := Vector2((w / 2.0 + px * 0.55) * k, px * 0.60)
	var mid := Vector2(size.x / 2.0, size.y * (0.36 if act else 0.22) + half.y)
	_page.draw_set_transform(Vector2.ZERO)
	if Look.id == "noir": Look.frame(_page.get_canvas_item(), Rect2(mid - half, half * 2.0), 0.96, Look.RUST, u)
	elif act: Look.rays(_page, mid + Vector2(0, half.y), maxf(half.x * 1.25, px * 2.2), -PI, 0.0, 15, Color(RED, 0.75 * k), half.y * 2.1)
	else: Look.fan(_page, mid - Vector2(0, half.y), px * 0.62 * k, -PI, 0.0, Color(PAPER, 0.8 * k), maxf(1.0, 1.2 * u))
	if Look.id != "noir": Look.deco(_page.get_canvas_item(), Rect2(mid - half, half * 2.0), Color(INK, 0.96), PAPER, u)
	if k < 1.0: return
	_page.draw_string(f, Vector2(mid.x - w / 2.0, mid.y + px * 0.36), c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), PAPER)
	if c.small == "": return
	var r := Rect2(mid.x - sw / 2.0 - spx * 0.6, mid.y + half.y - spx * 0.1, sw + spx * 1.2, spx * 1.5)
	_page.draw_rect(r.grow(2.0 * u), INK); _page.draw_rect(r, RED)
	_page.draw_string(g, r.position + Vector2(spx * 0.6, spx * 1.1), c.small, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(spx), PAPER)
## Slapped onto the page when the city begins to look for one: at the edge, out of the way of the road.
const BILL := 3.4
func _draw_bill(u: float) -> void:
	var t := BILL - _bill
	var k := _pop(t, BILL, 2.2)
	if k <= 0.01: return
	var tall := minf(230.0 * u, size.y * 0.36)
	var s := Vector2(tall * Posters.SHAPE.x / Posters.SHAPE.y, tall)
	_page.draw_set_transform(Vector2(size.x - s.x * 0.72 - 14.0 * u, size.y * 0.52), 0.07, Vector2.ONE * k)
	_page.draw_rect(Rect2(-s / 2.0 + Vector2(5, 6) * u, s), Color(INK, 0.7))
	_page.draw_texture_rect(Game.posters.picture(), Rect2(-s / 2.0, s), false)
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
	elif on and level == 0 and _heat > 0 and k.on and not k.frozen() and _down == 0.0: stamp("Lost them!", Color.TRANSPARENT)
	if on and level >= 4 and level > _heat: _bill = BILL
	_heat = level
	_bill = maxf(0.0, _bill - dt) if on and not k.frozen() else 0.0
	if _card: _card.t += dt; if _card.t > _card.life or not on: _card = {}
	var out := on and k.frozen()
	_down = move_toward(_down, 1.0 if out else 0.0, dt * (7.0 if out else 3.0))
	_ink.visible = _down > 0.0
	if _ink.visible:
		var m: ShaderMaterial = _ink.material
		if out: m.set_shader_parameter("paper", (PAPER if fmod(_t, 0.9) < 0.45 or not Settings.get_value("flashes") else RED) if k.down == "arrest" else RED)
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
		if w.burst.a > 0.0: _wedge(q, Vector2(_len(w.text, w.px) / 2 + w.px * 0.3, w.px * 0.62), k, w.turn, w.burst)
		_letters(q, w.text, w.px, k, w.turn, w.letters, w.seed, w.burst != PAPER)
	if _bill > 0.0 and not _card.get("act", false): _draw_bill(u)
	if _card and not _big: _draw_card(u)
	if _big: _draw_big(u)
	_page.draw_set_transform(Vector2.ZERO)

func _draw_big(u: float) -> void:
	var b := _big
	var bad: bool = b.kind in ["wasted", "busted"]
	var px := 170.0 if bad else 92.0
	px = maxf(8.0, minf(px, px * (size.x / u - 150.0) / (_len(b.text, px) + px * 0.9)))
	var at := Vector2(size.x / 2, size.y * (0.42 if bad else 0.27))
	var k: float = u * _pop(b.t, b.life, 3.0)
	if k <= 0.01: return
	var half := Vector2(maxf(_len(b.text, px) / 2 + px * 0.55, 330.0 if bad else 0.0), px * 0.62)
	if bad:
		at += Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 5.0 * u * maxf(0.0, 1.0 - b.t * 1.6)
		# The rays of a lobby from 1931.
		_page.draw_set_transform(at, 0.0, Vector2.ONE * k)
		for i in 17:
			var a := PI + PI * i / 16.0
			_page.draw_colored_polygon(PackedVector2Array([Vector2(cos(a) * half.x * 0.7, -half.y * 0.9), Vector2(cos(a - 0.04) * half.x * 1.5, -half.y + sin(a - 0.04) * px * 1.25), Vector2(cos(a + 0.04) * half.x * 1.5, -half.y + sin(a + 0.04) * px * 1.25)]), Color(RED, 0.85))
	_page.draw_set_transform(at, 0.0, Vector2.ONE * k)
	_page.draw_rect(Rect2(-half, half * 2.0), Color(INK, 0.95))
	for q: Array in [[0.07, 5.0, RED], [0.15, 2.0, PAPER]]: for low: float in [-1.0, 1.0]: _page.draw_rect(Rect2(-half.x, low * half.y * (1.0 - q[0]) - q[1] / 2.0, half.x * 2.0, q[1]), q[2])
	_page.draw_string(face(), Vector2(-_len(b.text, px) / 2 + px * 0.02, px * 0.36), b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), RED if b.kind == "bad" else PAPER)
	if b.caption == "" or b.t < 0.35: return
	# The narrator's box.
	var f := Look._font(ComicPages.LETTERS)
	var cpx := 25.0
	cpx = maxf(8.0, minf(cpx, cpx * (size.x / u - 50.0) / f.get_string_size(b.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(cpx)).x))
	var w := f.get_string_size(b.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(cpx)).x + 28.0
	_page.draw_set_transform(at + Vector2(0, half.y + cpx * 0.95) * u, 0.0, Vector2.ONE * u * minf(1.0, k / u))
	_page.draw_rect(Rect2(-w / 2 - 4, -cpx * 0.78 - 4, w + 8, cpx * 1.56 + 8), INK)
	_page.draw_rect(Rect2(-w / 2, -cpx * 0.78, w, cpx * 1.56), RED)
	_page.draw_string(f, Vector2(-w / 2 + 14, cpx * 0.35), b.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(cpx), PAPER)

## A split wedge behind text of this half size: its black edge, the colour, the lower half in shade.
func _wedge(at: Vector2, half: Vector2, k: float, turn: float, color: Color) -> void:
	var x := half.x
	var y := half.y
	var h := y * 1.4
	_page.draw_set_transform(at, turn, Vector2.ONE * k)
	_page.draw_colored_polygon(PackedVector2Array([Vector2(-x - h * 0.42, y * 0.92), Vector2(-x, -y * 1.12), Vector2(x + h * 0.5, -y * 0.86), Vector2(x + h * 0.04, y * 1.14)]), INK)
	_page.draw_colored_polygon(PackedVector2Array([Vector2(-x - h * 0.2, y * 0.7), Vector2(-x + h * 0.08, -y * 0.92), Vector2(x + h * 0.28, -y * 0.68), Vector2(x - h * 0.05, y * 0.92)]), color)
	_page.draw_colored_polygon(PackedVector2Array([Vector2(-x - h * 0.2, y * 0.7), Vector2(-x - h * 0.08, y * 0.0), Vector2(x + h * 0.06, y * 0.34), Vector2(x - h * 0.05, y * 0.92)]), Color(INK, 0.42 if color != PAPER else 0.2))
static func _len(s: String, px: float) -> float: return face().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x * 1.04
## Heavy letters, each a little off, thick ink around, a solid edge below.
func _letters(at: Vector2, s: String, px: float, k: float, turn: float, color: Color, seed_: int, edge := true) -> void:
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
			if step < 2 and not edge: continue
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
