class_name Acoustics
extends Node
## Where one is, for the ears: echo in tunnels, stations and halls, the street behind closed doors, water over the
## head, vehicles that rush past, and music when the police are after someone. Each has its switch in
## the options. Only bus effects and the recordings that are there; Sound asks and does the rest.
## Buses: Outside (the street) -> World -> Space (echo, water) -> Master, and Chase -> Master.

## size, damping, share of echo, s until it starts
const ROOMS := {
	"": [0.2, 0.8, 0.0, 0.01],
	"tunnel": [0.86, 0.35, 0.34, 0.045],
	"station": [0.9, 0.22, 0.38, 0.06],
	"sewer": [0.82, 0.12, 0.42, 0.03],
	"room": [0.22, 0.7, 0.1, 0.008],
	"hall": [0.62, 0.45, 0.22, 0.025],
}
const HALLS := ["market", "bank", "depot", "works", "mall"]      # kinds of House with a high ceiling
const OPEN := 20500.0              # Hz: a filter that lets everything through
const WALL := 650.0
const WATER := 420.0

var place := ""                    # a key of ROOMS
var deep := 0.0                    # 0 .. 1: under water
var walls := 0.0                   # 0 .. 1: between the ear and the street
var _echo := AudioEffectReverb.new()
var _water := AudioEffectLowPassFilter.new()
var _wall := AudioEffectLowPassFilter.new()
var _wake := AudioStreamPlayer3D.new()     # the air around whoever rushes past
var _wet := 0.0

static func bus(n: String, into := "Master") -> int:
	var i := AudioServer.get_bus_index(n)
	if i < 0:
		AudioServer.add_bus(); i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n)
	AudioServer.set_bus_send(i, into)
	return i
static func _on(n: String, e: int, yes: bool) -> void:
	var b := AudioServer.get_bus_index(n)
	if AudioServer.is_bus_effect_enabled(b, e) != yes: AudioServer.set_bus_effect_enabled(b, e, yes)
## The buses of Sound. A bus can only send to one before it.
func _init() -> void:
	var s := bus("Space"); bus("World", "Space"); var o := bus("Outside", "World")
	for q: Array in [[s, _echo], [s, _water], [o, _wall]]: AudioServer.add_bus_effect(q[0], q[1])
	_echo.dry = 1.0; _echo.wet = 0.0; _echo.hipass = 0.12; _echo.predelay_feedback = 0.25
	for f: AudioEffectLowPassFilter in [_water, _wall]: f.cutoff_hz = OPEN; f.resonance = 0.4; f.db = AudioEffectFilter.FILTER_12DB
	_apply()
func _exit_tree() -> void:
	for q: Array in [["Space", _echo], ["Space", _water], ["Outside", _wall]]:
		var b := AudioServer.get_bus_index(q[0])
		for i in range(AudioServer.get_bus_effect_count(b) - 1, -1, -1): if AudioServer.get_bus_effect(b, i) == q[1]: AudioServer.remove_bus_effect(b, i)
func _ready() -> void:
	_wake.bus = "Outside"; _wake.unit_size = 5.0; _wake.max_distance = 40.0; _wake.panning_strength = 1.0
	add_child(_wake)

static func where() -> String:
	if Game.indoors.on(): return "hall" if Game.indoors.house.kind in HALLS else "room"
	if Game.below.on(): return "sewer" if Game.below.sewer else "station"
	return "tunnel" if Game.tunnels.on else ""
static func depth(p: PlayerBody) -> float: return 0.0 if p.soak <= 0.0 else clampf(p.soak / (2.5 if p.mode == PlayerBody.CAR else 0.4), 0.0, 1.0)
## How much higher the street seems to be than it is: rooms lie under the map (House.DEPTH).
static func lift() -> float: return Game.player.h - float(Game.indoors.door.h) if Game.indoors.on() else 0.0

func stop() -> void: place = ""; _wet = 0.0; deep = 0.0; walls = 0.0; _wake.stop(); _apply()
func update(dt: float) -> void:
	var here := where()
	if here and here != place: _shape(here)
	place = here
	# The last echo of a tunnel dies away in the open.
	_wet = move_toward(_wet, ROOMS[here][2] if Settings.get_value("echo") else 0.0, dt * 0.8)
	var dull: bool = Settings.get_value("muffle")
	deep = move_toward(deep, depth(Game.player) if dull else 0.0, dt * 4.0)
	walls = move_toward(walls, 1.0 if dull and Game.indoors.on() else 0.0, dt * 6.0)
	_apply()
func _shape(n: String) -> void:
	var r: Array = ROOMS[n]
	_echo.room_size = r[0]; _echo.damping = r[1]; _echo.predelay_msec = r[3] * 1000.0; _echo.spread = 0.4 if n == "room" else 1.0
## An effect that does nothing costs nothing.
func _apply() -> void:
	_echo.wet = _wet; _on("Space", 0, _wet > 0.001)
	_water.cutoff_hz = OPEN * pow(WATER / OPEN, deep); _on("Space", 1, deep > 0.01)
	_wall.cutoff_hz = OPEN * pow(WALL / OPEN, walls); _on("Outside", 0, walls > 0.01)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Outside"), -5.0 * walls)

## Pitch of something that comes closer at `near` m/s. Twice what physics says: traffic here is
## slower than what one remembers from the side of a road.
static func shift(near: float) -> float:
	return 343.0 / (343.0 - 2.0 * clampf(near, -60.0, 60.0)) if Settings.get_value("passing") else 1.0
## How loud the air of a vehicle is, 0 .. 1: `fast` m/s against the ear, `far` m away.
static func rush(fast: float, far: float) -> float: return clampf((fast - 9.0) / 24.0, 0.0, 1.0) * clampf(1.0 - far / 16.0, 0.0, 1.0)
func pass_by(cars: Array[CarBody], stream: AudioStream) -> void:
	var p := Game.player
	var best := 0.0
	var who: CarBody
	if Settings.get_value("passing") and not (Game.below.on() or Game.shutter.busy()):
		for c in cars:
			if c == p.car or c.out > 0.8 or absf(c.h - p.h) > 4.0: continue
			var k := rush((Vector2.from_angle(c.yaw) * c.v - Vector2(p.vx, p.vy)).length(), Vector2(c.x - p.x, c.y - p.y).length()) * clampf(c.L / 5.0, 0.6, 1.6)
			if k > best: best = k; who = c
	if who:
		_wake.position = World.to_godot(who.x, who.y, who.h + 0.8)
		var d := Vector2(p.x - who.x, p.y - who.y)
		if d.length() > 1.0: Sound._loop(_wake, stream, -2.0 + Sound._db(best), 1.25 * shift((Vector2.from_angle(who.yaw) * who.v - Vector2(p.vx, p.vy)).dot(d.normalized())))
	else: Sound._loop(_wake, null, -80.0)
