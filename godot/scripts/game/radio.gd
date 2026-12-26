class_name Radio
extends Node
## The car radio and the police band. Stations are folders in assets/radio (songs and
## announcements in turn, tools/bake-radio.mjs) plus user://radio for one's own music. They are
## on the air whether anyone listens or not. The police band strings short transmissions
## together: what happened, where the suspect is heading, who answers.

const DIR := "res://assets/radio/"
const OWN := "user://radio"
const BAND := "res://assets/dispatch/"
const POLICE := "police"
const NAMES := { "nightdrive": "Night Drive FM", "techno": "Warehouse Radio", "hiphop": "Block 90", "jazz": "Café Atlas", "rock": "Rust 101", "own": "Your own music", POLICE: "Police band" }

var stations: Array[String] = []
var _shows := {}                   # station -> { list: Array[String], i, pos, at }
var _music := AudioStreamPlayer.new()
var _band := AudioStreamPlayer.new()
var _hiss := AudioStreamPlayer.new()      # what is left of it in a tunnel
var _weak := 0.0                   # how little of a station comes through
var _dip := 0.0
var _tuned := ""                   # what the music player plays
var _queue: Array[String] = []
var _gap := 0.0
var _duck := 0.0
var _talked := 0.0                 # seconds since the last transmission
var _next_talk := 15.0
var _level := 0
var _visual := false
var _down := ""
var _last := {}

func _ready() -> void:
	if AudioServer.get_bus_index("Radio") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Radio")
	_hiss.stream = _static()
	for p: AudioStreamPlayer in [_music, _band, _hiss]: p.bus = "Radio"; add_child(p)
	_music.finished.connect(func() -> void: if _tuned: _go_on(_tuned, true))
	for id: String in NAMES:
		if id == POLICE: stations.append(id); continue
		var list := _files(OWN if id == "own" else DIR + id)
		if list.is_empty(): continue
		stations.append(id)
		_shows[id] = { "list": list, "i": randi() % list.size(), "pos": -1.0, "at": 0 }
## Songs and announcements in turn.
static func _files(dir: String) -> Array[String]:
	var songs: Array[String] = []
	var talk: Array[String] = []
	var names := ResourceLoader.list_directory(dir) if dir.begins_with("res:") else DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
	for f in names:
		if f.get_extension().to_lower() in ["ogg", "mp3"]: (talk if f.begins_with("talk") else songs).append(dir.path_join(f))
	var out: Array[String] = []
	for i in songs.size():
		out.append(songs[i])
		if talk: out.append(talk[i % talk.size()])
	return out
static func _open(file: String) -> AudioStream:
	if file.begins_with("res:"): return load(file)
	return AudioStreamMP3.load_from_file(file) if file.get_extension().to_lower() == "mp3" else AudioStreamOggVorbis.load_from_file(file)

## Two seconds of noise with a few cracks in it.
static func _static() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	var b := PackedByteArray()
	b.resize(22050 * 2)
	var rng := RandomNumberGenerator.new()
	var last := 0.0
	var crack := 0.0
	for i in b.size():
		if rng.randf() < 0.0009: crack = 1.0
		crack *= 0.985
		last = lerpf(last, rng.randf_range(-1.0, 1.0), 0.55)
		b[i] = roundi(clampf(last * (0.32 + 0.68 * crack), -1.0, 1.0) * 127.0) & 0xff
	w.format = AudioStreamWAV.FORMAT_8_BITS; w.mix_rate = 22050; w.data = b
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = b.size()
	return w

# ---------- stations ----------
## The station a vehicle is tuned to: police cars to the police, others by chance until changed.
func station_of(c: CarBody) -> String:
	if c == null or c.wreck or not Settings.get_value("radio"): return ""
	if not c.has_meta("station"): c.set_meta("station", POLICE if c.police else stations[randi() % maxi(1, stations.size() - 1)])
	return c.get_meta("station")
## The next station; after the last one the radio is off.
func switch() -> void:
	var c := Game.player.car
	if Game.player.mode != PlayerBody.CAR or c == null or c.wreck or c.is_two_wheeled(): return
	var i := stations.find(station_of(c)) + 1
	Settings.put("radio", i < stations.size())
	if i < stations.size(): c.set_meta("station", stations[i])
	Bus.note.emit("Radio: " + tr(NAMES[stations[i]] if i < stations.size() else "off"))
func _tune(id: String) -> void:
	if id == _tuned: return
	if _tuned and _shows.has(_tuned):
		_shows[_tuned].pos = _music.get_playback_position(); _shows[_tuned].at = Time.get_ticks_msec()
	_tuned = id if _shows.has(id) else ""
	_music.stop()
	if _tuned: _go_on(_tuned, false)
## Goes on with a station's programme: where it is by now, or with the next item.
func _go_on(id: String, next: bool) -> void:
	var s: Dictionary = _shows[id]
	var list: Array = s.list
	if next: s.i = (s.i + 1) % list.size(); s.pos = 0.0; s.at = Time.get_ticks_msec()
	var stream := _open(list[s.i])
	if stream == null: _tuned = ""; return
	var pos: float = randf() * stream.get_length() if s.pos < 0.0 else s.pos + (Time.get_ticks_msec() - s.at) / 1000.0
	for k in 50:
		if pos < stream.get_length() - 0.2: break
		pos -= stream.get_length()
		s.i = (s.i + 1) % list.size()
		stream = _open(list[s.i])
		if stream == null: _tuned = ""; return
	_music.stream = stream
	_music.play(clampf(pos, 0.0, maxf(0.0, stream.get_length() - 0.2)))

# ---------- police band ----------
## A free choice of the numbered versions of a line, not the same twice in a row.
func _one_of(line: String, n: int) -> String:
	var i := 1 + randi() % n
	if n > 1 and i == _last.get(line): i = i % n + 1
	_last[line] = i
	return "%s_%d" % [line, i]
func _suspect() -> Array[String]:
	var p := Game.player
	if p.mode == PlayerBody.FOOT: return ["on_foot"]
	var out: Array[String] = ["in_police" if p.car.police else "in_" + p.car.type]
	if p.speed() > 3.0: out.append("dir_%d" % posmod(roundi(atan2(p.vy, p.vx) / (PI / 4.0)), 8))
	return out
func say(lines: Array[String], now := false) -> void:
	if now: _queue.clear(); _band.stop(); _gap = 0.0
	elif not _queue.is_empty() or _band.playing: return      # old news by the time it is read out
	_queue = lines
	_talked = 0.0
	_next_talk = randf_range(1.0, 1.8) * lerpf(16.0, 6.0, Game.classic.heat / 6.0)
## A crime (Classic.crime); `up`: the heat went up a level.
func crime(kind: String, up: bool, saw: bool) -> void:
	var c := Game.classic
	var lines: Array[String] = []
	if up: lines.append("level_%d" % c.level())
	elif not saw or _talked < 9.0: return
	lines.append("crime_" + kind)
	lines.append_array(_suspect())
	if up: lines.append(_one_of("copy", 4))
	say(lines, up)
	_visual = _visual or saw
	_level = c.level()
func _chatter(dt: float, listening: bool) -> void:
	var c := Game.classic
	_talked += dt
	if c.down != _down:
		_down = c.down
		if _down: say([_one_of("arrest", 2) if _down == "arrest" else "out_1"] as Array[String], true)
	elif c.on and _down == "":
		var level := c.level()
		if level == 0 and _level > 0:
			if c.heat < 0.4: _level = 0; _visual = false; say([_one_of("clear", 1)] as Array[String], true)      # not at every dip below level 1
		elif level > 0 and c.police:
			if not _visual and c.seen < 0.3 and _talked > 4.0: _visual = true; say([_one_of("seen", 4)] as Array[String])
			elif _visual and c.seen > 6.0: _visual = false; say([_one_of("lost", 3)] as Array[String])
			elif _talked > _next_talk:
				var lines: Array[String] = [_one_of("seen", 4) if _visual else _one_of("lost", 3)]
				if _visual: lines.append_array(_suspect())
				say(lines)
		_level = maxi(level, mini(_level, 1))
	if listening and _level == 0 and _talked > _next_talk: say([_one_of("idle", 8)] as Array[String]); _next_talk = randf_range(9.0, 20.0)
	if _band.playing: return
	_gap -= dt
	if _queue and _gap <= 0.0:
		var file: String = BAND + _queue.pop_front() + ".ogg"
		_gap = randf_range(0.1, 0.45)
		if ResourceLoader.exists(file): _band.stream = load(file); _band.play()

func stop() -> void:
	_tune(""); _band.stop(); _queue.clear(); _hiss.stop()
	_level = 0; _visual = false; _down = ""
func _process(_dt: float) -> void:
	if not Game.running and (_tuned or _band.playing): stop()
func off() -> void: _tune(""); _queue.clear(); _band.stop(); _hiss.stop()
func update(dt: float, menu: bool) -> void:
	var p := Game.player
	var driving := p.mode == PlayerBody.CAR and not p.car.is_two_wheeled()
	var id := station_of(p.car) if driving else ""
	_tune(id)
	_chatter(dt, id == POLICE)
	# The music makes room for the police.
	_duck = move_toward(_duck, 1.0 if _band.playing or _queue else 0.0, dt * 4.0)
	# In a tunnel the station comes and goes, and mostly goes.
	_weak = move_toward(_weak, 1.0 if Game.tunnels.on else 0.0, dt * 0.7)
	if randf() < dt * 7.0: _dip = randf()
	var loss := _weak * lerpf(8.0, 34.0, _dip) + 40.0 * Game.sound.space.deep
	var heard := _tuned != "" or _band.playing
	if heard and _weak > 0.0 and not _hiss.playing: _hiss.play()
	elif _hiss.playing and (_weak <= 0.0 or not heard): _hiss.stop()
	_hiss.volume_db = -44.0 + 22.0 * _weak + 6.0 * _dip * _weak
	_music.volume_db = -11.0 - 9.0 * _duck - loss
	_band.volume_db = (-5.0 if id == POLICE else (-8.0 if driving else -11.0)) - loss
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Radio"), -14.0 if menu else 0.0)
