class_name ComicPages
extends Control
## The story as comic pages: calls, talks and endings of its missions, while the city stands still.
## Painted figures and places (assets/comic, tools/make-comic.mjs) are put together to panels here; rain, smoke,
## lightning and neon move in front of them. Who stands where, and what Mika thinks about it: story/comic.json.
##
## open(lines, how, then): lines [{ who, text }]; how { mission, part: "in" (a call), "at" (a talk), "say" (an
## answer), "out" (how it ended), "prologue" (as written there, no lines), n: which talk, cast: [who], act: number of an act that begins, end: the last page }.

const FILE := "res://story/comic.json"
const RED := Color("c81814")
const BONE := Color("f2ead8")
const INK := Color("07060a")
const LETTERS := "ui/barlow-condensed-600"
const HEAD := 330.0                # of 1200 units a figure is high: chin to hair, and where the middle of the face is
const FACE := Vector2(500, 340)
static var WET: Array = stage("wet")     # it rains there
## Where people stand in a place, and how tall they are there (of 1600 x 1000).
static var GROUND: Dictionary = stage("ground")
static var NEON: Dictionary = stage("neon")
static var SMOKERS: Array = stage("smokers")
const TIP := Vector2(386, 500)     # of their cigarette
static var FAR: Dictionary = stage("far")
static var MOODS: Dictionary = stage("moods")
## Corners of the panels, on a page of 1600 x 900: quiet ones, and torn ones for the moments when things go wrong.
static var CALM: Dictionary = stage("calm")
static var TWO_ROWS: Array = stage("two_rows")
static var TORN: Dictionary = stage("torn")

static var data := {}
static var _stagehand := {}
static func stage(k: String) -> Variant:
	if _stagehand.is_empty(): _stagehand = JSON.parse_string(FileAccess.get_file_as_string("res://story/stage.json"))
	return _stagehand[k]
var _pages: Array[Dictionary] = []
var _at := 0
var _t := 0.0                      # s this page is open
var _shown := 0                    # panels one can see
var _wait := 0.0                   # s until the next one
var _frames: Array[Frame] = []
var _copy := BackBufferCopy.new()
var _grade := ColorRect.new()      # over the pictures, below the words
var _letters := 1.0                # how much larger than on a page one reads
var _sample := false               # only shown behind the menu, to see what its settings do
var _over := Control.new()         # boxes and buttons
var _then := Callable()
var _loading := {}                 # path -> true
var _skip := Rect2()
var _shape := false                # upright?
var _city := false                 # comes out of the picture of the city and goes back into it; else out of the dark
var _full := 0.0                   # how much of the screen the panel with the city fills: 1 all of it
var _focus := Vector2(0.5, 0.5)    # where the player is in that picture
var _under: Frame                  # the city behind the first page of an act
var _back: Frame                   # and over the last page, on its way back
var _behind := BackBufferCopy.new()

## One panel: the picture, the air in front of it, its edge.
class Frame extends Control:
	var spec := {}
	var poly := PackedVector2Array()
	var box := Rect2()             # what the panel spans
	var inner := Rect2()           # what is surely inside it
	var age := -1.0                # s since it appeared
	var page: ComicPages
	var quad := PackedVector2Array()   # its four corners when it is in its place
	var live: Control              # the city, just as it looks now
	var air := Control.new()
	var edge := Control.new()
	static var _breath: ShaderMaterial
	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		if not _breath: _breath = ShaderMaterial.new(); _breath.shader = load("res://shaders/comic_air.gdshader")
		air.material = _breath; air.draw.connect(_draw_air); edge.draw.connect(_draw_edge)
		for c: Control in [air, edge]: c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
	func move(t: float) -> void:
		visible = age >= 0.0
		if not visible: return
		if spec.has("city"): _move_city(); return
		var k := 1.0 - pow(1.0 - clampf((ComicPages.held(age) + 0.12) / (0.3 if spec.torn else 0.5), 0.0, 1.0), 3.0)
		modulate.a = k
		position = Vector2((1.0 - k) * (90.0 if spec.torn else 36.0) * (1.0 if spec.i % 2 else -1.0), 0)
		if spec.torn and Settings.get_value("shake"): position += Vector2(sin(t * 61.0), cos(t * 53.0)) * 9.0 * maxf(0.0, 1.0 - age * 3.0)
		queue_redraw(); air.queue_redraw()
	## From the whole screen to its place on the page, or the other way round.
	func _move_city() -> void:
		if not live:
			live = Control.new(); live.mouse_filter = MOUSE_FILTER_IGNORE
			live.material = ShaderMaterial.new(); live.material.shader = load("res://shaders/comic_city.gdshader")
			live.draw.connect(_draw_city); add_child(live); move_child(live, 0)
			air.visible = false
		var k := smoothstep(0.0, 1.0, page.full())
		var s := page.size
		var q := PackedVector2Array()
		for i in 4: q.append(quad[i].lerp([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)][i], k))
		poly = page._tear(q, spec.i) if spec.torn and k < 0.5 else q
		box = Rect2(q[0], Vector2.ZERO)
		for v in q: box = box.expand(v)
		queue_redraw(); live.queue_redraw(); edge.queue_redraw()
	func _draw_city() -> void:
		var k := smoothstep(0.0, 1.0, page.full())
		var s := page.size
		var near := 1.0 + 0.12 * (1.0 - k) * (1.0 + 0.4 * sin(ComicPages.held(age, 5.0) * 0.32))
		var scale_ := minf(1.0, minf(s.x / box.size.x, s.y / box.size.y)) / near
		var half := box.size * scale_ / s / 2.0
		var mid := Vector2(0.5, 0.5).lerp(page._focus, 1.0 - k).clamp(half, (Vector2.ONE - half).max(half))
		var uv := PackedVector2Array()
		for v in poly: uv.append(mid + (v - box.get_center()) * scale_ / s)
		live.draw_polygon(poly, PackedColorArray([Color.WHITE]), uv)
	## Lightning, twice in a while; how bright it is just now.
	func flash() -> float:
		if not spec.flash or not Settings.get_value("flashes"): return 0.0
		var q := fposmod(age + spec.i * 1.7, 7.5)
		return maxf(exp(-absf(q - 1.0) * 14.0), 0.8 * exp(-maxf(0.0, q - 1.22) * 5.0) if q > 1.22 else 0.0)
	## Puts a picture into the panel. at: where its corners go, in units of the picture.
	func put(on: Control, tex: Texture2D, at: Transform2D, tint := Color.WHITE) -> void:
		if tex == null: queue_redraw.call_deferred(); return
		var r := PackedVector2Array([at * Vector2(0, 0), at * Vector2(1, 0), at * Vector2(1, 1), at * Vector2(0, 1)])
		var back := at.affine_inverse()
		for q: PackedVector2Array in Geometry2D.intersect_polygons(poly, r):
			if q.size() < 3 or Geometry2D.triangulate_polygon(q).is_empty(): continue
			var uv := PackedVector2Array()
			for v in q: uv.append(back * v)
			on.draw_polygon(q, PackedColorArray([tint]), uv, tex)
	## From a place's 1600 x 1000 to the page.
	func ground() -> Transform2D:
		var a := box.size.x / box.size.y
		var wide: float = spec.wide * (1.0 - 0.025 * sin(ComicPages.held(age, 5.0) * 0.32))
		var tilt: float = spec.tilt
		if tilt: wide *= 0.86
		wide = minf(wide, minf(1600.0, 1000.0 * a) * (0.86 if tilt else 1.0))
		var half := Vector2(wide, wide / a) / 2.0 * (1.16 if tilt else 1.0)
		var mid: Vector2 = (spec.mid as Vector2).clamp(half, (Vector2(1600, 1000) - half).max(half))
		return Transform2D(tilt, Vector2.ONE * box.size.x / wide, 0.0, box.get_center()) * Transform2D(0.0, -mid)
	func figure(f: Dictionary) -> Transform2D:
		var side: bool = (f.pic as String).ends_with("-side") and spec.figs.size() > 1
		var head := minf(f.k * (0.88 if side else 1.0) * box.size.y, f.k * (0.72 if side else 1.15) * box.size.x)
		var x: float = f.x
		if side: x = 0.5 + (x - 0.5) * clampf(1.9 - 0.6 * box.size.x / box.size.y, 1.0, 1.4)
		var u := head / HEAD
		var y := maxf(f.y * box.size.y, box.size.y - (1200.0 - FACE.y) * u)
		var at := box.position + Vector2(x * box.size.x + sin(ComicPages.held(age, 5.0) * 0.6 + f.x * 5.0) * box.size.x * 0.012, y + absf(sin(ComicPages.held(age, 5.0) * 0.9 + f.x * 3.0)) * u * 5.0)
		return Transform2D(spec.tilt * 1.4, at) * Transform2D(0.0, Vector2(-u if f.get("flip", false) else u, u), 0.0, Vector2.ZERO) * Transform2D(0.0, -FACE)
	static func span(r: Rect2) -> Transform2D: return Transform2D(Vector2(r.size.x, 0), Vector2(0, r.size.y), r.position)
	func _draw() -> void:
		if spec.over:
			var c := box.get_center()
			var out := PackedVector2Array()
			for v in poly: out.append(v + (v - c).normalized() * 18.0 * page.unit())
			draw_colored_polygon(out, INK)
		if spec.has("city"): return
		var g := ground()
		var bolt := flash()
		var still: Texture2D = Game.main.stills.of(spec.place) if spec.get("still", false) else null
		put(self, still if still else page.pic(spec.pic), g * span(Rect2(0, 0, 1600, 1000)), Color(0.34, 0.3, 0.36) if spec.has("dark") else Color.WHITE)
		if not still and ComicPages.NEON.has(spec.place) and not spec.has("dark") and not spec.has("title"):
			var lamp: Array = ComicPages.NEON[spec.place]
			var on := 1.0
			if Settings.get_value("flashes"): var s: float = ComicPages.held(age); on = 0.25 if sin(s * 2.1) + sin(s * 5.3 + 1.0) > 1.45 or fmod(s, 6.0) < 0.12 else 0.92 + 0.08 * sin(s * 31.0)
			put(self, page.pic("n-bar"), g * span(Rect2(lamp[0], lamp[1], lamp[2], lamp[3])), Color(1, 1, 1, on))
		if bolt > 0.02 and not spec.figs.is_empty(): _red(bolt * 0.45)
		for f: Dictionary in spec.stand:
			put(self, ComicPages.dusk(), g * span(Rect2(f.x - f.h * 0.34, f.y - f.h * 0.06, f.h * 0.68, f.h * 0.12)))
			var man: Texture2D = Game.main.stills.person(f.who, f.turn)
			put(self, man if man else page.pic(f.pic), g * span(Rect2(f.x - f.h * 0.385, f.y - f.h * 1.067, f.h * 0.77, f.h * 1.1)))
		for f: Dictionary in spec.figs:
			var m := figure(f) * span(Rect2(0, 0, 1000, 1200))
			put(self, page.pic(f.pic), m)
			if bolt > 0.02 and f.has("rim"): put(self, page.pic(f.rim), m, Color(1, 1, 1, minf(1.0, bolt)))
		if bolt > 0.02 and spec.figs.is_empty(): _red(bolt * 0.35)
	func _red(a: float) -> void: draw_colored_polygon(poly, Color(0.95, 0.12, 0.08, a))
	func _draw_air() -> void:
		var h := page.size.y
		var uv := PackedVector2Array()
		for v in poly: uv.append(v / h)
		air.draw_polygon(poly, PackedColorArray([Color(1.0 if spec.wet else 0.0, 0, 1, 1)]), uv)
		var g := ground()
		if spec.place == "alley": put(air, null, g * span(Rect2(480, 420, 330, 560)), Color(0, 1, 0, 0.55))
		for f: Dictionary in spec.figs:
			if not f.get("smoke", false): continue
			var m := figure(f)
			var tip := m * TIP
			var u := absf(m.get_scale().y) * HEAD
			put(air, null, span(Rect2(tip.x - u * 0.32, tip.y - u * 1.5, u * 0.64, u * 1.5)), Color(0, 1, 0, 1))
	func _draw_edge() -> void:
		var line := poly.duplicate()
		line.append(line[0]); line.append(line[1])
		var wide := (5.0 if spec.torn else 4.0) * page.unit() * (1.0 - page.full() if spec.has("city") else 1.0)
		if wide > 0.2: edge.draw_polyline(line, BONE, wide, true)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_STOP; clip_contents = true
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	_grade.material = ShaderMaterial.new(); _grade.material.shader = load("res://shaders/comic_grade.gdshader")
	_grade.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _grade.mouse_filter = MOUSE_FILTER_IGNORE
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	# The city as it is before this page is drawn over it.
	_behind.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT; _behind.show_behind_parent = true; _behind.visible = false; add_child(_behind)
	for c: CanvasItem in [_copy, _grade, _over]: add_child(c)
	resized.connect(func() -> void: if visible: _cut())
	visible = false; set_process(false); set_process_input(false)
static func table() -> Dictionary:
	if data.is_empty(): data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return data
## Is this told on pages just now? With the police about, or with others in the city, nothing stands still.
static func fits(mission: Dictionary) -> bool:
	return Settings.get_value("scenes") == "comic" and Game.session == null and Game.classic.level() == 0 and not Game.classic.frozen() and not Cinema.on and not Benchmark.on and Game.main.pages != null and not Game.main.pages.visible \
		and not mission.has("own") and not mission.has("gen") and table().missions.has(mission.get("id", ""))
func unit() -> float: return clampf(minf(size.x, size.y * 1.6) / 1600.0, 0.4, 2.4) if not _shape else clampf(size.x / 900.0, 0.4, 2.4)

## Out of the city, back into the city: its picture turns to ink (Main._inks) and shrinks to the first panel, in which it stays
## alive; at the end it grows over the page and the ink runs off again (TURN, LAND, BACK). Whoever switched the ink look off,
## and what does not begin in the city, comes out of the dark and goes back into it (SINK, RISE, END). Never both.
enum { READ, SINK, RISE, END, TURN, LAND, BACK }
const FLY := 0.55                  # s, from the whole screen to its place
const REST := 0.35                 # s before that
func full() -> float: return clampf(_full, 0.0, 1.0)
static func from_city(how: Dictionary) -> bool: return Game.running and how.part != "prologue" and Settings.get_value("inked") != "off" and not Game.world.semantic and not Game.main.get_viewport().disable_3d
var _stage := READ
func open(lines: Array, how: Dictionary, then := Callable(), dark := true) -> void:
	_city = dark and from_city(how)
	_pages = _write(lines, how)
	if _pages.is_empty(): if then.is_valid(): then.call(); return
	_shoot(how.part == "prologue")
	_then = then; mouse_filter = MOUSE_FILTER_STOP
	visible = true; set_process(true); set_process_input(true)
	_stage = READ; modulate.a = 1.0
	_behind.visible = _city; _dim = _city and how.get("end", false)
	if _city:
		_stage = TURN; modulate.a = 0.0; _full = 1.0 + REST / FLY; Game.main.paged = true
		var cam: Camera3D = Game.main.camera
		var who := World.to_godot(Game.player.x, Game.player.y, Game.player.h + 1.1 * Game.size)
		_focus = Vector2(0.5, 0.5) if cam.is_position_behind(who) else (cam.unproject_position(who) / size).clamp(Vector2(0.2, 0.2), Vector2(0.8, 0.8))
	elif dark: _stage = SINK; modulate.a = 0.0; Game.main.veil.sink(1.3)
	_loading.clear()
	for p in _pages: for q: Dictionary in p.panels:
		if q.has("city"): continue
		var need: Array = [q.pic] + (["n-bar"] if NEON.has(q.place) else [])
		for f: Dictionary in q.figs + q.stand: need.append(f.pic); if f.has("rim"): need.append(f.rim)
		for n: String in need:
			var file := _file(n)
			if not _loading.has(file): _loading[file] = null; ResourceLoader.load_threaded_request(file)
	_turn(0)
## Pictures of this city and of its people (Stills): a few frames, in which nothing here moves. The prologue is told before
## there is a city; its people are baked.
func _shoot(prologue := false) -> void:
	var places := []
	var people := []
	for q in _pages: for p: Dictionary in q.panels:
		p.still = p.still and not prologue and Stills.wanted()
		if p.still: places.append(p.place)
		for f: Dictionary in p.stand: if not [f.who, f.turn] in people: people.append([f.who, f.turn])
	if not prologue and Stills.able(): Game.main.stills.take(places, people)
## The shadow somebody stands in.
static var _dusk: GradientTexture2D
static func dusk() -> Texture2D:
	if not _dusk:
		_dusk = GradientTexture2D.new(); _dusk.fill = GradientTexture2D.FILL_RADIAL; _dusk.fill_from = Vector2(0.5, 0.5); _dusk.fill_to = Vector2(1.0, 0.5)
		_dusk.gradient = Gradient.new(); _dusk.gradient.offsets = [0.0, 0.5, 1.0]; _dusk.gradient.colors = [Color(0.02, 0.015, 0.04, 0.75), Color(0.02, 0.015, 0.04, 0.45), Color(0.02, 0.015, 0.04, 0.0)]
	return _dusk
static func _file(n: String) -> String: return "res://assets/comic/%s.webp" % n
## Waiting for a picture lets Godot draw what is due, and that asks for pictures itself: those come with the next frame (null),
## because the loader does not survive being asked while it is asked.
var _asking := false
func pic(n: String) -> Texture2D:
	var file := _file(n)
	if _loading.get(file) != null: return _loading[file]
	if _asking: return null
	_asking = true
	_loading[file] = ResourceLoader.load_threaded_get(file) if ResourceLoader.load_threaded_get_status(file) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(file)
	_asking = false
	return _loading[file]
## What the settings make of the pictures. While they change nothing, nothing is drawn for them.
func _tint(clock := Time.get_ticks_msec() / 1000.0) -> void:
	var m := Frame._breath
	var t := held(clock)
	m.set_shader_parameter("now", fmod(t, 3600.0)); m.set_shader_parameter("beat", fmod(t * Settings.get_value("comic_steps"), 61.0))
	m.set_shader_parameter("fall", Settings.get_value("comic_rain") / 100.0); m.set_shader_parameter("grain", Settings.get_value("comic_grain") / 100.0)
	var on := false
	for k: String in ["brightness", "contrast", "saturation", "warmth", "vignette"]:
		var v := lerpf(Settings.get_value("comic_" + k), Settings.COMIC["comic_" + k], full())       # the city has its own
		_grade.material.set_shader_parameter(k, v / 100.0); on = on or v != Settings.COMIC["comic_" + k]
	_grade.visible = on; _copy.visible = on
## Page n of the prologue behind the menu; -1: away with it. Pages that are being read stay as they are.
func sample(n: int) -> void:
	if visible and not _sample: return
	if n < 0:
		if _sample: _sample = false; stop(false)
		return
	if not visible: open([], { "part": "prologue" }, Callable(), false)
	_sample = true; set_process_input(false); mouse_filter = MOUSE_FILTER_IGNORE
	_turn(posmod(n, _pages.size()))
	_shown = _frames.size()
	for f in _frames: f.age = 9.0
	for b: Dictionary in _pages[_at].boxes: b.t = 99.0
## One page within a film (Cinema): panels as in the prologue, cuts: when each of them appears, in seconds.
func put_up(panels: Array, torn: bool) -> void:
	var list: Array[Dictionary] = []
	for l: Dictionary in panels: list.append(_drawn(l, list.size()))
	_pages = [_page(list, torn, 0)] as Array[Dictionary]
	fetch(panels); for f: String in _loading: pic(f.get_file().get_basename())
	_sample = true; _letters = 1.6; mouse_filter = MOUSE_FILTER_IGNORE; visible = true
	_turn(0)
## Asks for its pictures early, so that a cut in the film stays a cut.
func fetch(panels: Array) -> void:
	for l: Dictionary in panels:
		var p := _drawn(l, 0)
		for n: String in [p.pic] + (["n-bar"] if NEON.has(p.place) else []) + p.figs.map(func(f: Dictionary) -> String: return f.pic) + p.stand.map(func(f: Dictionary) -> String: return f.pic) + p.figs.filter(func(f: Dictionary) -> bool: return f.has("rim")).map(func(f: Dictionary) -> String: return f.rim):
			if not _loading.has(_file(n)): _loading[_file(n)] = null; ResourceLoader.load_threaded_request(_file(n))
func at(t: float, cuts: Array, clock: float) -> void:
	_t = t; _shown = 0
	for i in _frames.size():
		_frames[i].age = t - cuts[i]
		if t >= cuts[i]: _shown += 1
		_frames[i].move(t)
	for b: Dictionary in _pages[0].boxes: b.t = t - cuts[b.panel]
	_tint(clock); _over.queue_redraw()
func put_down() -> void:
	if not visible: return
	visible = false
	for f in _frames: f.queue_free()
	_frames.clear(); _pages.clear()
## Everything is there without waiting for it.
func _here() -> bool:
	for f: String in _loading: if _loading[f] == null and ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
	return true
## Away with it, whatever is left to read. then: go on with the game; false: there is none any more.
## dark: whoever calls sees to the veil.
func stop(go_on := true, dark := false) -> void:
	if not visible: return
	_stage = READ; modulate.a = 1.0
	if not dark: Game.main.veil.clear(); Game.main.turned = 0.0
	if Game.main.paged: Game.fx.booth.halo.visible = true
	Game.main.paged = false; _behind.visible = false; _full = 0.0
	visible = false; set_process(false); set_process_input(false); _pace(false)
	for f in _frames: f.queue_free()
	for f: Frame in [_under, _back]: if f: f.queue_free()
	_under = null; _back = null
	_frames.clear(); _pages.clear()
	for f: String in _loading: if _loading[f] == null: ResourceLoader.load_threaded_get(f)
	_loading.clear()
	var f := _then
	_then = Callable()
	if go_on: Game.main.pages_closed(); if f.is_valid(): f.call()
## The same, slowly. Asked for again meanwhile: at once.
func leave() -> void:
	if not visible: return
	if _city and not _dim:
		if _stage in [READ, LAND]:
			_grow()
			if not Game.main.veil.off: return
		stop(true, true); return       # the ink runs off by itself, or stays for what comes next
	if _stage in [READ, RISE, TURN, LAND]:
		_stage = END; Game.main.veil.sink(2.0, true)
		if not Game.main.veil.still(): return
	stop(true, true)
	if not visible and _dim: Game.main.turned = 0.0
	if not visible: Game.main.veil.rise(1.6, 0.4)          # else the next sequence has begun, still in the dark
var _dim := false                  # begins in the city, but ends in the dark: the last page of all
## The city comes back: it grows out of the last panel over everything.
func _grow() -> void:
	if _stage == LAND: _stage = BACK; return
	_stage = BACK; _full = 0.0
	_back = _city_frame(_frames[maxi(0, _shown - 1)].quad if _frames else PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
	add_child(_back); move_child(_back, _copy.get_index()); _back.move(_t)
	Game.sound.ui("title", -20.0)
func _city_frame(quad: PackedVector2Array) -> Frame:
	var f := Frame.new()
	f.page = self; f.quad = quad; f.age = 0.0
	f.spec = _panel("city", { "city": true })
	return f
## Where between city and page it is; false: nothing to read yet, or no more.
func _dawn(dt: float) -> bool:
	var veil: Veil = Game.main.veil
	if _city: Game.main._inks(dt)
	if _stage == TURN and (Game.main.turned >= 1.0 or Settings.get_value("inked") == "always") and _here():
		modulate.a = 1.0
		if _pages[_at].has("title"): _stage = READ
		else: _stage = LAND; _frames[0].age = 0.0
	if _stage == LAND:
		_full -= dt / FLY
		if _full <= 0.0 or veil.off: _full = 0.0; _stage = READ; _show()
		return false
	if _stage == BACK:
		_full += dt / FLY
		for b: Dictionary in _pages[_at].boxes: b.t = minf(b.t, 0.37 - _full)
		if _full >= 1.15: stop(true, true)
		elif _back: _back.move(_t)
		return false
	if _stage == SINK and veil.still() and _here():
		_stage = RISE; modulate.a = 1.0; veil.rise(2.4, 0.4, true)
		if _shown == 0: _show(); _frames[0].age = 1.0          # the first picture is there already
	if _stage == END and veil.still(): leave(); return false
	if _stage == RISE and veil.still(): _stage = READ
	return _stage == READ or _stage == RISE and veil.k < 0.5
## Like film: the whole game runs at 24 frames a second (comic_fps) while pages are read, but not the menu on top of them, and never faster than the setting.
func _pace(film: bool) -> void:
	var own: int = Settings.get_value("fps")
	var slow: int = Settings.get_value("comic_fps")
	Engine.max_fps = (slow if own <= 0 else mini(slow, own)) if film else own
## Nothing glides here: everything keeps its pose for a moment and then jumps to the next, so many times a second (comic_steps).
## slower: poses that change only every few of those.
static func held(t: float, slower := 1.0) -> float:
	var n: float = Settings.get_value("comic_steps") / slower
	return floorf(t * n) / n
func next() -> void:
	if not _here() or _stage in [SINK, END, TURN, BACK]: return
	if _stage == LAND: _full = 0.0; return
	if _shown < _frames.size(): _show(); return
	if _t < 0.25: return
	if _at + 1 < _pages.size(): _turn(_at + 1)
	else: leave()
func _turn(i: int) -> void:
	_at = i; _t = 0.0; _shown = 0; _wait = 0.0
	_cut()
func _show() -> void:
	var f := _frames[_shown]
	f.age = 0.0; _shown += 1
	var n := 0
	for b: Dictionary in _pages[_at].boxes: if b.panel == _shown - 1: b.t = 0.0; n += (b.text as String).length()
	_wait = 1.1 + n / 17.0
	Game.sound.ui("title" if f.spec.torn and _shown == 1 else "click", -16.0)
func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), INK)
func _process(dt: float) -> void:
	if Game.main.stills.busy: return
	var menu: StartMenu = Game.main.menu
	_pace(not menu.visible or menu._page == "inks")
	_tint()
	if not _dawn(minf(dt, 0.1)) and _stage != END or not visible or not _here():
		for f in _frames: f.move(_t)
		_over.queue_redraw(); return
	dt = minf(dt, 0.1); _t += dt
	if not menu.visible: _wait -= dt          # nothing new appears while somebody turns the knobs
	if _shown < _frames.size() and _wait <= 0.0: _show()
	for f in _frames:
		if f.age >= 0.0: f.age += dt
		f.move(_t)
	for b: Dictionary in _pages[_at].boxes: if b.t >= 0.0: b.t += dt
	_over.queue_redraw()
func _input(e: InputEvent) -> void:
	if Game.main.stills.busy: return
	var menu: StartMenu = Game.main.menu
	if e is InputEventKey and e.keycode == KEY_F6 and Settings.get_value("dev"):
		if e.pressed and not e.echo and not _stage in [SINK, END, TURN, LAND, BACK]:
			_stage = READ; Game.main.veil.clear()
			if menu.visible: menu.leave_page()
			else: menu.over_page()
		get_viewport().set_input_as_handled(); return
	if menu.visible: return
	if e is InputEventKey and (e.is_action("ui_cancel") or e.alt_pressed): return          # the main scene's business
	if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_START: return
	if e is InputEventKey or e is InputEventJoypadButton:
		if e.pressed and not (e is InputEventKey and (e.echo or e.keycode in [KEY_SHIFT, KEY_CTRL, KEY_META, KEY_ALT])):
			if e is InputEventJoypadButton and e.button_index == Keys.no(): leave()
			else: next()
		get_viewport().set_input_as_handled()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _skip.has_point(e.position): leave()
		else: next()
	accept_event()

# ---------- what is on the pages ----------
func _write(lines: Array, how: Dictionary) -> Array[Dictionary]:
	var d := table()
	var m: Dictionary = d.missions.get(how.get("mission", {}).get("id", ""), {})
	var part: String = how.part
	var torn: bool = part in m.get("beat", [])
	var out: Array[Dictionary] = []
	if part == "prologue": return _prologue()
	var laid := by_hand(m, how)
	if how.has("act"):
		var a: Dictionary = d.acts[how.act - 1]
		var words := (tr("Act %d · %s") % [how.act, tr(Story.data.acts[how.act - 1])]).split(" · ")
		out.append(_title(a.place, words, a.lines))
	if laid:
		_lay(laid, lines, how.get("nth", range(lines.size())), out)
		if how.get("end", false): out.append(_title(m.get("out", "dawn"), [tr("The end"), "Felony Atlas"], []))
		return out
	var panels: Array[Dictionary] = []
	var cast: Array = how.get("cast", [])
	if part == "in":
		var place: String = m.get("in", "booth")
		if place in ["hospital", "cellar", "tower"]: place = "booth"         # where the one who calls is
		var p := _panel(place, { "nar": [tr(m.open)] if m.has("open") else [] })
		_crowd(p, ["self"]); panels.append(p)
	elif part == "at":
		var place: String = _pick(m.get("at", []), how.get("n", 0), d.home.get(cast[0] if cast else "self", "street"))
		var thought: Array = m.get("meet", [])
		var p := _panel(place, { "nar": [tr(thought[how.n])] if how.get("n", 0) < thought.size() else [] })
		_crowd(p, ["self"] + cast); panels.append(p)
	elif part == "out" and lines:
		var p := _panel(m.get("out", d.home.get(lines[0].who, "street")), {})
		_crowd(p, ["self"]); panels.append(p)
	var last := ""
	var turn := 0
	for i in lines.size():
		var who: String = lines[i].who
		var text: String = lines[i].text
		var plain: bool = who == "phone" or _thought(how, i)
		var place: String = d.home.get(who, "street")
		if part == "in" and m.has("in"): place = m["in"]
		elif part == "at" and (who == "self" or who in cast): place = panels[0].place      # others are on the line, where they always are
		elif part == "say": place = _pick(m.get("at", []), 99, d.home.get(cast[0] if cast else who, place))
		elif part == "out" and m.has("out"): place = m.out
		var p := {}
		if who in ["phone", "scanner", "tape"]: p = _panel({ "phone": "t-phone", "scanner": "t-radio", "tape": "t-tape" }[who], {})
		elif part == "in" and m.has("thing") and i == lines.size() - 1 and i > 0: p = _panel("t-" + m.thing, {})
		elif part == "in" and who != "self" and who == last and not turn % 2:
			p = _panel("booth", {}); p.figs = [{ "pic": "f-self-ear", "x": 0.34, "y": 0.44, "k": 0.56 }]; turn += 1
		elif plain:
			p = _panel(d.get("still", {}).get(how.raw[i] if i < how.get("raw", []).size() else "", place), {})
			if p.pic != "p-" + place: pass
			elif i % 2 and part != "say": _crowd(p, ["self"])
			else: p.figs = [{ "pic": "f-self-side", "x": 0.36, "y": 0.44, "k": 0.56 }]
		else:
			p = _panel(place, {})
			var mood: String = m.get("mood", {}).get(who, "hard" if "!" in text else MOODS.get(who, "calm"))
			var here: Array = ([] if part in ["in", "out"] or part == "at" and who != "self" and who not in cast else (["self"] + cast).filter(func(q: String) -> bool: return q != who))
			if who == "tipster": mood = "rim"         # nobody knows that face yet
			var it := { "pic": "f-%s-%s" % [who, mood], "rim": "f-%s-rim" % who, "smoke": who in SMOKERS }
			var to: String = "" if here.is_empty() else here[0] if who != "self" else (last if last in here else here[0])
			if who == last: it.merge({ "x": 0.5, "y": 0.44, "k": 0.92 })
			elif to == "" or turn % 3 == 0: it.merge({ "x": 0.42 if i % 2 else 0.58, "y": 0.41, "k": 0.52 })
			elif turn % 3 == 1: it.merge({ "x": 0.64, "y": 0.40, "k": 0.46 }); p.figs = [{ "pic": "f-%s-back" % to, "x": 0.17, "y": 0.62, "k": 0.74, "front": true }]
			else:
				p.figs = [{ "pic": "f-%s-side" % to, "x": 0.77, "y": 0.44, "k": 0.48, "flip": true }]
				it = { "pic": "f-%s-side" % who, "x": 0.26, "y": 0.42, "k": 0.52 }
			if p.figs and p.figs[0].has("front"): p.figs.push_front(it)
			else: p.figs.append(it)
			if who != last: turn += 1
		p.nar = [text] if plain else []
		if not plain: p.say = [[who, text]]
		p.mid = Vector2([560.0, 1040.0, 800.0][i % 3], 480.0) if p.figs else p.mid
		panels.append(p); last = who
	# The last picture of the city is the first of the page.
	if _city and panels:
		if panels[0].figs or panels[0].pic.begins_with("t-") or panels[0].say: panels.push_front(_panel("city", { "city": true }))
		else: panels[0].merge({ "city": true, "place": "city", "stand": [], "wet": false, "flash": false }, true)
	# A page holds three to five of them, an upright one no more than three.
	var many := ceili(panels.size() / (4.5 if size.x >= size.y else 3.0))
	var from := 0
	for i in many:
		var n := (panels.size() - from + many - i - 1) / (many - i)
		out.append(_page(panels.slice(from, from + n), torn and i == (0 if part == "in" else many - 1), i))
		from += n
	if how.get("end", false): out.append(_title(m.get("out", "dawn"), [tr("The end"), "Felony Atlas"], []))
	return out
## Pages that are laid out by hand in comic.json: panels { in: place, far: [who stands there], face: figure, mid: [x, y, width]
## of what one sees of the place, dark: its lamps are out, nar, say }.
func _prologue() -> Array[Dictionary]:
	var out: Array[Dictionary] = [_title("street", [tr("Prologue"), "Felony Atlas"], [])]
	for q: Dictionary in table().prologue:
		var panels: Array[Dictionary] = []
		for l: Dictionary in q.panels: panels.append(_drawn(l, panels.size()))
		var most := 5 if size.x >= size.y else 3
		for i in range(0, panels.size(), most): out.append(_page(panels.slice(i, i + most), q.get("torn", false), out.size()))
	return out
## Which pages somebody laid out by hand (comic.json: missions > id > laid; tools/balance.mjs). Not when a line is missing
## on them: then the story would lose it, and the automatic ones do.
static func by_hand(m: Dictionary, how: Dictionary) -> Array:
	var all: Array = m.get("laid", {}).get(how.part + (str(how.get("n", 0)) if how.part == "at" else ""), [])
	var on := {}
	for q: Dictionary in all: for l: Dictionary in q.panels: if l.has("line"): on[int(l.line)] = true
	return all if (how.get("nth", range(how.get("raw", []).size())) as Array).all(func(i: int) -> bool: return on.has(i)) else []
## The same as the prologue's, and: line: which one of the talk is said or thought here (a condition that does not hold takes the
## panel away), figs: [{ who: name-mood, x, y, k: how tall the head is, flip }] in shares of the panel, as they stand there.
func _lay(laid: Array, lines: Array, nth: Array, out: Array[Dictionary]) -> void:
	for q: Dictionary in laid:
		var panels: Array[Dictionary] = []
		for l: Dictionary in q.panels:
			if l.has("line") and int(l.line) not in nth: continue
			var p := _drawn(l, panels.size())
			if l.has("line"):
				var says: Dictionary = lines[nth.find(int(l.line))]
				if l.get("thought", false) or says.who == "phone": p.nar.append(says.text)
				else: p.say = [[says.who, says.text]]
			panels.append(p)
		var most := 5 if size.x >= size.y else 3
		for i in range(0, panels.size(), most): out.append(_page(panels.slice(i, i + most), q.get("torn", false), out.size()))
	if _city and out and not out[0].has("title"):
		var first: Dictionary = out[0].panels[0]
		if first.figs.is_empty() and first.say.is_empty() and not first.pic.begins_with("t-"): first.merge({ "city": true, "place": "city", "stand": [], "wet": false, "flash": false }, true)
		else: out.push_front(_page([_panel("city", { "city": true })], false, 0))
func _drawn(l: Dictionary, nth: int) -> Dictionary:
	var p := _panel(l["in"], {})
	_crowd(p, l.get("far", []))
	if l.has("face"):
		var who: String = (l.face as String).get_slice("-", 0)
		p.figs = [{ "pic": "f-" + l.face, "x": 0.66 if nth % 2 == 0 else 0.4, "y": 0.46, "k": 0.52, "smoke": who in SMOKERS and not (l.face as String).ends_with("-side") }]
		if who != "self": p.figs[0].rim = "f-%s-rim" % who
	if l.has("figs"):
		p.own = true
		for f: Dictionary in l.figs:
			var who: String = (f.who as String).get_slice("-", 0)
			var g := { "pic": "f-" + f.who, "x": f.x, "y": f.y, "k": f.k, "flip": f.get("flip", false), "smoke": who in SMOKERS and (f.who as String).get_slice("-", 1) not in ["side", "back"] }
			if ResourceLoader.exists(_file("f-%s-rim" % who)): g.rim = "f-%s-rim" % who
			p.figs.append(g)
	if l.has("mid"): p.mid = Vector2(l.mid[0], l.mid[1]); p.wide = float(l.mid[2]); p.fixed = true
	if l.has("dark"): p.dark = true
	if l.has("nar"): p.nar = [tr(l.nar)]
	if l.has("say"): p.say = [[l.say[0], tr(l.say[1])]]
	return p
static func _pick(l: Array, i: int, other: String) -> String: return l[mini(i, l.size() - 1)] if l else other
## Mika's own lines that nobody hears.
func _thought(how: Dictionary, i: int) -> bool:
	var raw: Array = how.get("raw", [])
	return i < raw.size() and table().aside.any(func(a: String) -> bool: return (raw[i] as String).begins_with(a))
func _panel(place: String, more: Dictionary) -> Dictionary:
	var thing := place.begins_with("t-")
	var p := { "place": place, "pic": place if thing else "p-" + place, "figs": [], "stand": [], "nar": [], "say": [], "wet": place in WET, "flash": place in WET, "mid": Vector2(800, 500), "wide": 1180.0, "tilt": 0.0, "over": false, "torn": false, "i": 0 }
	p.still = not thing and Settings.get_value("backdrops") == "city"
	p.merge(more, true)
	return p
## Small and dark, somewhere in the place.
func _crowd(p: Dictionary, who: Array) -> void:
	if not GROUND.has(p.place): return
	var g: Array = GROUND[p.place]
	for i in who.size():
		var x: float = g[0] + (i - (who.size() - 1) / 2.0) * g[2] * 0.62
		# Two talk to each other, one alone looks past us.
		var turn := 0.35 if who.size() == 1 else signf((who.size() - 1) / 2.0 - i) * 0.6
		p.stand.append({ "who": str(who[i]), "turn": turn, "pic": "s-" + FAR.get(who[i], "man"), "x": x, "y": g[1] + (i % 2) * 8.0, "h": g[2] * (0.93 if FAR.get(who[i], "") == "slim" else 1.0) })
	p.tall = float(g[2]); p.mid = Vector2(g[0], g[1] - g[2] * 0.72)
func _page(panels: Array, torn: bool, nth: int) -> Dictionary:
	var out := { "panels": panels, "boxes": [], "torn": torn, "nth": nth }
	for i in panels.size():
		var p: Dictionary = panels[i]
		p.i = i; p.torn = torn; p.over = torn or i == 3 and panels.size() == 4 and nth == 0
		p.tilt = [-0.07, 0.06, 0.05, -0.05, 0.06][i] if torn else 0.0
		p.flash = p.flash and (torn or i == panels.size() - 1)
		# The face looks out where the box is not.
		var left := i % 2 == 0
		if p.has("own"): pass
		elif p.figs.size() == 1 and p.say: p.figs[0].x = 0.63 if left else 0.37
		elif p.figs.size() == 2 and p.figs[1].has("front"): p.figs[0].x = 0.64 if left else 0.36; p.figs[1].x = 0.17 if left else 0.83
		if not p.has("own"): for f: Dictionary in p.figs: if not (f.pic as String).ends_with("-side") and not f.has("front"): f.flip = f.x < 0.5
		for t: String in p.nar: out.boxes.append({ "panel": i, "who": "", "text": t, "t": -1.0 })
		for l: Array in p.say: out.boxes.append({ "panel": i, "who": l[0], "text": l[1], "t": -1.0 })
	return out
func _title(place: String, words: Array, lines: Array) -> Dictionary:
	var p := _panel(place, { "wide": 1600.0, "title": true })
	var out := _page([p], false, 0)
	out.title = words
	for i in lines.size(): out.boxes.append({ "panel": 0, "who": "", "text": tr(lines[i]), "t": -1.0, "step": i })
	return out

# ---------- where it is on the screen ----------
func _cut() -> void:
	for f in _frames: remove_child(f); f.queue_free()
	_frames.clear()
	if _under: remove_child(_under); _under.queue_free(); _under = null
	if _pages.is_empty(): return
	_shape = size.y > size.x
	var page := _pages[_at]
	var n: int = page.panels.size()
	var full := Vector2(1600, 900)
	var quads: Array
	if _shape: full = Vector2(900, 1600); quads = _rows(n, page.torn)
	elif page.has("title"): quads = [[[-30, -30], [1630, -30], [1630, 930], [-30, 930]]]
	elif page.torn and TORN.has(str(n)): quads = TORN[str(n)]
	else: quads = TWO_ROWS if n == 4 and page.nth % 2 else CALM[str(n)]
	if _shape and page.has("title"): quads = [[[-30, -30], [930, -30], [930, 1630], [-30, 1630]]]
	for i in n:
		var f := Frame.new()
		f.page = self; f.spec = page.panels[i]
		var q := PackedVector2Array()
		for c: Array in quads[i]: q.append(Vector2(c[0], c[1]) / full * size)
		var a := Vector2(maxf(q[0].x, q[3].x), maxf(q[0].y, q[1].y)).max(Vector2.ZERO)
		var b := Vector2(minf(q[1].x, q[2].x), minf(q[2].y, q[3].y)).min(size)
		f.inner = Rect2(a, b - a)
		f.quad = q.duplicate()
		if page.torn: q = _tear(q, i)
		f.poly = q; f.box = Rect2(q[0], Vector2.ZERO)
		for v in q: f.box = f.box.expand(v)
		if f.spec.stand and not f.spec.has("fixed"): f.spec.wide = clampf(f.spec.tall / 0.42 * f.box.size.x / f.box.size.y, 500.0, 1600.0)
		f.age = 9.0 if i < _shown else -1.0
		add_child(f); _frames.append(f); f.move(_t)
	# An act's name is written over the city it begins in.
	if _city and _at == 0 and page.has("title"):
		_under = _city_frame(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
		add_child(_under); move_child(_under, _behind.get_index() + 1); _under.move(_t)
	elif _stage == READ: _full = 0.0
	if _back: move_child(_back, -1)
	for c: CanvasItem in [_copy, _grade, _over]: move_child(c, -1)
	for i in page.boxes.size(): _place(page, page.boxes[i])
	_over.queue_redraw()
func _rows(n: int, torn: bool) -> Array:
	var out := []
	var lean := 46.0 if torn else 16.0
	var edge := -30.0 if torn else 20.0
	var gap := 0.0 if torn else 14.0
	var line := func(i: int) -> float: return edge + (1600.0 - 2.0 * edge) * i / n
	for i in n:
		var up: float = 0.0 if i == 0 else lean * (1.0 if i % 2 else -1.0)
		var low: float = 0.0 if i == n - 1 else lean * (-1.0 if i % 2 else 1.0)
		out.append([[edge, line.call(i) - up + (gap / 2 if i else 0.0)], [900.0 - edge, line.call(i) + up + (gap / 2 if i else 0.0)], [900.0 - edge, line.call(i + 1) + low - (gap / 2 if i < n - 1 else 0.0)], [edge, line.call(i + 1) - low - (gap / 2 if i < n - 1 else 0.0)]])
	return out
## An edge as if torn from a page.
func _tear(q: PackedVector2Array, seed_: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 97 + 13
	var out := PackedVector2Array()
	var u := unit()
	for i in 4:
		var a := q[i]
		var b := q[(i + 1) % 4]
		var n := maxi(2, roundi(a.distance_to(b) / (74.0 * u)))
		out.append(a)
		for k in range(1, n):
			var side := (b - a).orthogonal().normalized() * (4.0 + rng.randf() * 13.0) * u * (1.0 if k % 2 else -1.0)
			out.append(a.lerp(b, (k + rng.randf_range(-0.25, 0.25)) / n) + side)
	return out
## Size and place of a box: thoughts at the top, what is said at the bottom. Letters shrink before a box fills its panel.
func _place(page: Dictionary, b: Dictionary) -> void:
	var f := _frames[b.panel]
	var u := unit()
	var room := f.inner.grow(-16.0 * u)
	var m := Hud.safe_margins(self)
	var safe := Rect2(Vector2(m.x, m.y) + Vector2.ONE * 14.0 * u, size - Vector2(m.x + m.z, m.y + m.w) - Vector2.ONE * 28.0 * u)
	room = room.intersection(safe)
	var px: float = maxf(15.0, 27.0 * u) * _letters * Settings.get_value("text_size") / 100.0
	var pad := Vector2(16, 10) * u
	var p := TextParagraph.new()
	for i in 12:
		p.clear(); p.width = minf(room.size.x, px * 19.0) - 2.0 * pad.x
		p.line_spacing = -px * 0.08
		p.add_string((b.text as String).replace("‚", "'").replace("‘", "'"), Look._font(LETTERS), roundi(px))
		if p.get_size().y + px < room.size.y * (0.24 if page.has("title") else 0.5 if Settings.get_value("text_size") <= 125 else 0.66): break
		px *= 0.93
	b.px = px; b.par = p; b.pad = pad
	var wide := 0.0
	for i in p.get_line_count(): wide = maxf(wide, p.get_line_size(i).x)
	var s := Vector2(ceilf(wide) + 2.0 * pad.x, p.get_size().y + 2.0 * pad.y)
	if b.who:
		b.name = tr(Story.character(b.who)[0]).to_upper()
		s.y += px * 0.95; s.x = maxf(s.x, Look._font(LETTERS).get_string_size(b.name, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * 0.72)).x + 2.0 * pad.x)
	var at := room.position
	if b.who: at = Vector2(room.position.x if b.panel % 2 == 0 else room.end.x - s.x, room.end.y - s.y)
	elif b.has("step"): at = Vector2(room.position.x + (room.size.x - s.x) * (0.04 + 0.3 * b.step if not _shape else 0.5 * b.step), room.position.y + room.size.y * (0.56 + 0.135 * b.step))
	b.rect = Rect2(at.clamp(safe.position, (safe.end - s).max(safe.position)), s)
	# Two buttons live in the corners on the right.
	var button: float = maxf(15.0, 22.0 * u) * Settings.get_value("text_size") / 100.0 * 1.7 + 8.0 * u
	if b.rect.end.x > size.x - button * 5.0:
		if b.rect.end.y > safe.end.y - button: b.rect.position.y = safe.end.y - button - s.y
		if b.rect.position.y < safe.position.y + button: b.rect.position.y = safe.position.y + button
func _draw_over() -> void:
	if _pages.is_empty() or not _here(): return
	var u := unit()
	var page := _pages[_at]
	if page.has("title") and _stage != BACK: _draw_title(page.title, u)
	for b: Dictionary in page.boxes:
		var step: float = b.get("step", 0) * 1.7 + (0.9 if page.has("title") else 0.0)
		var a := clampf((held(b.t) - 0.12 - step) / 0.25, 0.0, 1.0)
		if a <= 0.0: continue
		var r: Rect2 = b.rect
		r.position.y += (1.0 - a) * 12.0 * u
		_over.draw_rect(r.grow(4.0 * u), Color(INK, a))
		_over.draw_rect(r, Color(RED if b.who == "" else BONE, a))
		var at := r.position + (b.pad as Vector2)
		if b.who: _over.draw_string(Look._font(LETTERS), at + Vector2(0, b.px * 0.66), b.name, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(b.px * 0.72), Color(RED, a)); at.y += b.px * 0.95
		(b.par as TextParagraph).draw(_over.get_canvas_item(), at, Color(BONE if b.who == "" else INK, a))
	# How to go on, and how to get out.
	var f := Look._font(LETTERS)
	var px := roundi(maxf(15.0, 22.0 * u) * Settings.get_value("text_size") / 100.0)
	var m := Hud.safe_margins(self)
	var button := func(text: String, low: bool, a: float) -> Rect2:
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 1.2
		var r := Rect2(size.x - m.z - w - 12.0 * u, size.y - m.w - px * 1.7 - 12.0 * u if low else m.y + 12.0 * u, w, px * 1.7)
		_over.draw_rect(r, Color(INK, 0.86 * a)); _over.draw_rect(r, Color(BONE, 0.5 * a), false, 1.5 * u)
		_over.draw_string(f, r.position + Vector2(px * 0.6, px * 1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(BONE, a))
		return r
	if _sample or _stage in [LAND, BACK]: return
	var pad: bool = Game.main.pad.active
	_skip = button.call(("" if Game.touch else (Signs.pad(Keys.no()) if pad else Signs.code(KEY_ESCAPE)) + " ") + tr("Skip"), false, 0.75)
	_skip = _skip.grow(10.0 * u)
	if _shown >= _frames.size() and _t > 1.0: button.call(("" if Game.touch else (Signs.pad(Keys.yes()) if pad else Signs.key("use")) + " ") + tr("Next page"), true, 0.8 + 0.2 * sin(held(_t) * 3.0))
func _draw_title(words: Array, u: float) -> void:
	var f := Comic.face()
	var a := clampf((held(_t) - 0.25) / 0.5, 0.0, 1.0)
	var px := roundi((190.0 if not _shape else 150.0) * u)
	while f.get_string_size(tr(words[-1]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x * 0.86: px = roundi(px * 0.94)
	var y := size.y * (0.20 if not _shape else 0.18)
	var h := px * 1.22
	_over.draw_rect(Rect2(0, y, size.x * a, h), Color(INK, 0.92))
	for q: Array in [[0.05, 5.0, RED], [0.10, 2.0, BONE]]: for low in 2: _over.draw_rect(Rect2(0, y + (h * q[0] if low == 0 else h * (1.0 - q[0])), size.x * a, q[1] * u), q[2])
	_over.draw_string(f, Vector2(size.x * 0.07, y + h * 0.5 + px * 0.36), words[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(BONE, a))
	if words.size() < 2: return
	var small := roundi(px * 0.34)
	var w := f.get_string_size(words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	_over.draw_rect(Rect2(size.x * 0.07 - 12 * u, y - small * 1.1, w + 24 * u, small * 1.3), Color(RED, a))
	_over.draw_string(f, Vector2(size.x * 0.07, y - small * 0.1), words[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(BONE, a))
