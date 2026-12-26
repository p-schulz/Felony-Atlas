class_name Impact
extends Control
## What a blow feels like: the clock holds its breath, the controller shakes, a mark shows where it
## landed and an arc where one came from. Low health drains the picture and dulls the city.
## Everything runs on the clock of the wall, not on that of the game.

const HOLD := 0.04                 # of the game's pace during a stop; not 0, the bodies keep falling
const MARK := 0.22                 # s
const ARC := 1.1                   # s
const LOW := 30.0                  # health from which it shows
## Sound -> weak motor, strong motor, seconds; at the source, less further away.
const RUMBLE := { "explosion": [0.7, 1.0, 0.45], "cannon": [0.5, 1.0, 0.3], "crash_3": [0.6, 1.0, 0.3], "crash_2": [0.4, 0.6, 0.18], "crash_1": [0.2, 0.2, 0.1], "thunder": [0.0, 0.25, 0.5] }
## The player's own weapons, by kind of shot.
const KICK := { "shot": [0.35, 0.25, 0.07], "smg": [0.35, 0.15, 0.05], "rifle": [0.4, 0.4, 0.08], "shotgun": [0.6, 0.9, 0.15], "launch": [0.5, 0.9, 0.2], "punch": [0.3, 0.4, 0.07] }

var low := 0.0                     # 0 .. 1, eased
var _stop := 0.0
var _gap := 0.0                    # no two stops right after each other
var _slow := 0.0
var _marks: Array[Dictionary] = [] # { at, t, down }
var _arcs: Array[Dictionary] = []  # { from, t, n }
var _pass: AudioEffectLowPassFilter
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	Bus.heard.connect(_heard)
	_pass = AudioEffectLowPassFilter.new(); _pass.resonance = 0.3
	var bus := AudioServer.get_bus_index("World")
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) == 0: AudioServer.add_bus_effect(bus, _pass); AudioServer.set_bus_effect_enabled(bus, 0, false)
func clear() -> void:
	_marks.clear(); _arcs.clear(); _stop = 0.0; _gap = 0.0; _slow = 0.0; low = 0.0; _dull()
static func enabled() -> bool: return Settings.get_value("impact")
static func _acting() -> bool: return Cinema.on or Game.classic == null or Game.classic.frozen()

# ---------- the clock ----------
## How fast the game runs.
func pace() -> float:
	if _stop > 0.0: return HOLD
	return 0.3 + 0.7 * smoothstep(0.35, 0.0, _slow) if _slow > 0.0 else 1.0
## Holds the picture for so many seconds.
func stop(secs: float) -> void:
	if not enabled() or _acting() or _gap > 0.0: return
	_stop = maxf(_stop, minf(secs, 0.1)); _gap = _stop + 0.3
## The last one of them falls.
func last() -> void:
	if enabled() and not _acting(): _slow = 1.1; _stop = 0.0

# ---------- the hand ----------
func rumble(weak: float, strong: float, secs: float) -> void:
	if not Settings.get_value("rumble") or Cinema.on: return
	if Game.pad_active:
		for d in Input.get_connected_joypads(): Input.start_joy_vibration(d, weak, strong, secs)
	elif Game.touch and OS.has_feature("mobile"): Input.vibrate_handheld(roundi(clampf(secs * 130.0 * maxf(weak, strong), 12.0, 90.0)))
func _heard(n: String, x: float, y: float, _h: float) -> void:
	if Game.player == null: return
	var d := Vector2(x - Game.player.x, y - Game.player.y).length()
	if KICK.has(n):
		if d < 1.5: rumble(KICK[n][0], KICK[n][1], KICK[n][2])
		return
	if not RUMBLE.has(n): return
	var k := clampf(1.2 - d / 45.0, 0.0, 1.0) if n != "thunder" else 1.0
	if k > 0.1: rumble(RUMBLE[n][0] * k, RUMBLE[n][1] * k, RUMBLE[n][2])
	if n == "explosion" and d < 25.0 or n == "crash_3" and d < 4.0: stop(0.06)

# ---------- the eye ----------
## A hit of the player's landed here. down: whoever it was does not get up again.
func landed(at: Vector3, down: bool, hold: float) -> void:
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m.at.distance_to(at) > 0.6)
	if _marks.size() > 5: _marks.pop_front()
	_marks.append({ "at": at, "t": 0.0, "down": down })
	if hold > 0.0 or down: stop(hold + (0.03 if down else 0.0))
## The player was hurt, from there.
func hurt(n: float, from: Vector2) -> void:
	if n < 1.5: return
	rumble(0.5, clampf(n / 30.0, 0.3, 1.0), 0.16)
	if n >= 6.0: stop(0.04)
	if from == Vector2.INF: return
	for a in _arcs: if a.from.distance_to(from) < 4.0: a.t = 0.0; a.from = from; return
	if _arcs.size() > 3: _arcs.pop_front()
	_arcs.append({ "from": from, "t": 0.0, "n": n })

func _process(dt: float) -> void:
	_t += dt
	if not Game.running or Game.classic == null: return
	_stop = maxf(0.0, _stop - dt); _gap = maxf(0.0, _gap - dt); _slow = maxf(0.0, _slow - dt)
	for m in _marks: m.t += dt
	for a in _arcs: a.t += dt
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m.t < MARK)
	_arcs = _arcs.filter(func(a: Dictionary) -> bool: return a.t < ARC)
	var k := Game.classic
	var want := clampf((LOW - k.health) / LOW, 0.0, 1.0) if k.on and enabled() and not _acting() and not Game.sandbox.on else 0.0
	if not is_equal_approx(low, want): low = move_toward(low, want, dt * 1.5); _dull()
	if low > 0.0 or _marks or _arcs or _drawn: queue_redraw()
var _drawn := false
func _dull() -> void:
	var bus := AudioServer.get_bus_index("World")
	if bus < 0 or AudioServer.get_bus_effect_count(bus) == 0: return
	AudioServer.set_bus_effect_enabled(bus, 0, low > 0.05)
	_pass.cutoff_hz = lerpf(9000.0, 900.0, sqrt(low))

func _draw() -> void:
	_drawn = low > 0.0 or not _marks.is_empty() or not _arcs.is_empty()
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.player == null: return
	if low > 0.0: _edges()
	var u := clampf(minf(size.x / 900.0, size.y / 640.0), 0.6, 2.0)
	for m in _marks:
		var q := World.to_godot(m.at.x, m.at.y, m.at.z)
		if cam.is_position_behind(q): continue
		var at := cam.unproject_position(q)
		var a: float = 1.0 - m.t / MARK
		var c: Color = Color("ff4636") if m.down else Color.WHITE
		var from: float = (5.0 + 5.0 * (1.0 - a)) * u
		for i in 4:
			var d := Vector2.from_angle(PI / 4 + i * PI / 2)
			draw_line(at + d * (from - 1.0), at + d * (from + 10.0 * u), Color(0, 0, 0, 0.6 * a), 5.0 * u, true)
			draw_line(at + d * from, at + d * (from + 9.0 * u), Color(c, a), 2.4 * u, true)
	var p := World.to_godot(Game.player.x, Game.player.y, Game.player.h + 1.0)
	if cam.is_position_behind(p): return
	var me := cam.unproject_position(p)
	for a in _arcs:
		var way: Vector2 = a.from - Vector2(Game.player.x, Game.player.y)
		if way.length() < 0.05: continue
		way = way.normalized() * 2.0
		var q := World.to_godot(Game.player.x + way.x, Game.player.y + way.y, Game.player.h + 1.0)
		if cam.is_position_behind(q): continue
		var ang := (cam.unproject_position(q) - me).angle()
		var fade: float = clampf((ARC - a.t) / 0.5, 0.0, 1.0)
		var wide := clampf(0.22 + a.n * 0.012, 0.25, 0.6)
		var r := 74.0 * u
		draw_arc(me, r, ang - wide, ang + wide, 18, Color(0, 0, 0, 0.45 * fade), 9.0 * u, true)
		draw_arc(me, r, ang - wide, ang + wide, 18, Color(0.95, 0.16, 0.1, 0.9 * fade), 5.0 * u, true)
## Red from the edges, with the beat of a heart; steady where nothing may flash.
func _edges() -> void:
	var beat := 0.5 + 0.5 * pow(maxf(0.0, sin(_t * (5.0 + 2.0 * low))), 3.0) if Settings.get_value("flashes") else 0.7
	var c := Color(0.45, 0.02, 0.02, low * 0.6 * beat)
	var o := Color(c, 0.0)
	var w := size.x * 0.16
	var h := size.y * 0.2
	for q: Array in [[Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x - w, h), Vector2(w, h)], [Vector2(0, size.y), Vector2(size.x, size.y), Vector2(size.x - w, size.y - h), Vector2(w, size.y - h)],
			[Vector2(0, 0), Vector2(0, size.y), Vector2(w, size.y - h), Vector2(w, h)], [Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x - w, size.y - h), Vector2(size.x - w, h)]]:
		draw_polygon(PackedVector2Array(q), PackedColorArray([c, c, o, o]))
