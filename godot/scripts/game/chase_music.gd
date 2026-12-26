class_name ChaseMusic
extends Node
## Music while the police are after the player, from two stars on. More heat: louder and less dull. Out of
## their sight it holds its breath. Whoever listens to the radio in a car keeps the radio.
## Songs: assets/radio/chase, or as long as nobody has written any, those of Warehouse Radio.

const DIR := "res://assets/radio/chase"
const FROM := 2                    # stars
var force := 0.0                   # 0 silent .. 1 all of it, eased
var _songs: Array[String] = []
var _i := 0
var _out := AudioStreamPlayer.new()
var _dull := AudioEffectLowPassFilter.new()
var _live := false

func _init() -> void:
	AudioServer.add_bus_effect(Acoustics.bus("Chase"), _dull)
	_dull.resonance = 0.5; _dull.db = AudioEffectFilter.FILTER_12DB
func _exit_tree() -> void: AudioServer.remove_bus_effect(AudioServer.get_bus_index("Chase"), 0)
func _ready() -> void:
	_out.bus = "Chase"; add_child(_out)
	for d: String in [DIR, StartMenu.SONG]:
		if _songs.is_empty(): _songs.assign(Radio._files(d).filter(func(f: String) -> bool: return not f.get_file().begins_with("talk")))
	_out.finished.connect(func() -> void: if _live: _next())
func _next() -> void:
	_i = (_i + 1) % _songs.size()
	_out.stream = load(_songs[_i]); _out.play()
## What the music aims at. seen: s since the police last had the player in sight.
static func aim(level: int, seen: float, live: bool) -> float:
	if level < (1 if live else FROM): return 0.0
	return clampf(0.25 + 0.25 * (level - FROM), 0.15, 1.0) * (1.0 if seen < 6.0 else 0.45)
func stop() -> void: _live = false; force = 0.0; _out.stop()
func update(dt: float, menu: bool) -> void:
	var c := Game.classic
	var able: bool = Settings.get_value("chase") and c.on and not c.frozen() and not Cinema.on and Game.radio._tuned == "" and not _songs.is_empty()
	var want := aim(c.level(), c.seen, _live) if able else 0.0
	force = move_toward(force, want, dt * (0.5 if want > force else 0.22))
	if force > 0.0 and not _live: _live = true; _i = randi(); _next()
	elif force <= 0.0 and _live: stop()
	if not _live: return
	_dull.cutoff_hz = 420.0 * pow(48.0, force)
	_out.volume_db = -27.0 + 14.0 * force - 7.0 * Game.radio._duck - (12.0 if menu else 0.0) - 24.0 * Game.sound.space.deep
