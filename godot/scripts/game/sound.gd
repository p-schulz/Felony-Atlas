class_name Sound
extends Node3D
## Everything one hears. Sounds have a place on the map; the ear is at the player, facing up the
## screen, so left on the screen is left in the headphones. Files: assets/sounds/<name>.ogg or
## .wav (tools/bake-sounds.mjs makes the .wav), and <name>_2.ogg, <name>_3.ogg ... for more of the
## same, played at random. Echo, walls and water: Acoustics.

const DIR := "res://assets/sounds/"
const EAR := 6.0                   # m above the player: what is next to you is not all on one side
const FAR := 110.0                 # m
const TOPS_CAR: Array[float] = [5.0, 11.0, 18.0, 26.0, 40.0]        # m/s at the end of each gear
const TOPS_BIG: Array[float] = [3.5, 8.0, 14.0, 20.0, 34.0]
const LOUD := { "shot": 2.0, "cannon": 5.0, "explosion": 4.0, "crash_3": 2.0, "horn_big": 2.0 }     # carries that much further

class Voice:                       # a loop that follows something
	var name := ""
	var car: CarBody
	var db := -80.0
	var node := AudioStreamPlayer3D.new()

var _streams := {}
var _pools := {}                   # name -> all its versions, if there are several
var _last := {}                    # name -> the version played last
var _shots: Array[AudioStreamPlayer3D] = []
var _next := 0
var _ui: Array[AudioStreamPlayer] = []
var _beds := {}                    # name -> AudioStreamPlayer: rain, birds ...
var _voices: Array[Voice] = []     # vehicles and trains around
var _own_nodes := {}
var _phone := AudioStreamPlayer3D.new()
var _jet := AudioStreamPlayer3D.new()      # the nearest broken hydrant
var _blaze := AudioStreamPlayer3D.new()    # the nearest fire that spreads
var _scan := 0.0
var _rev := 0.3                    # of the player's engine, 0 .. 1
var _speed := 0.0
var slip := 0.0                    # of the player's tyres, 0..1
var _load := 0.0
var _steps := 0
var _hit_at := {}
var _thunder := 10.0
var _wait := {}                    # CarBody id -> seconds it stands behind the player
var _honk_at := -9.0
var _bell_at := {}
var _master := 0.0
var space := Acoustics.new()
var chase := ChaseMusic.new()
var _hushed := false
var _around: Array[CarBody] = []

static func loops() -> Array[String]: return ["engine_car", "engine_diesel", "engine_tank", "rotor", "water", "roll", "skid", "siren_hilo", "siren_wail", "rail", "tram", "fire", "rain", "wind", "city", "birds", "crickets", "phone", "sleigh"]
static func names() -> Array[String]:
	return loops() + (["step_1", "step_2", "step_3", "step_snow", "land", "door_open", "door_shut", "starter", "shot", "smg", "rifle", "shotgun", "launch", "flame", "swing", "punch", "glass", "pickup", "cannon", "explosion", "crash_1", "crash_2", "crash_3", "pole",
		"hit_metal", "splash", "oar", "body", "horn_car", "horn_big", "tram_bell", "sleigh_bells", "bark", "scream", "flutter", "shutter", "paper", "thunder", "menu_move", "menu_ok", "menu_back", "type", "click", "good", "bad", "title"] as Array[String])

func _ready() -> void:
	Acoustics.bus("Interface")
	add_child(space); add_child(chase)
	for n: String in names() + ["step"]:
		var all: Array = files(n, func(f: String) -> bool: return ResourceLoader.exists(DIR + f)).map(func(f: String) -> AudioStream: return load(DIR + f))
		if all.is_empty(): continue
		_streams[n] = looped(all[0]) if n in loops() else all[0]
		if all.size() > 1: _pools[n] = all
	for i in 10 if Settings.light else 16: _shots.append(_place(AudioStreamPlayer3D.new()))
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = "Interface"; add_child(p); _ui.append(p)
	for i in 5 if Settings.light else 10:
		var v := Voice.new()
		_place(v.node); v.node.bus = "Outside"; _voices.append(v)
	for n: String in ["rain", "wind", "city", "birds", "crickets"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Outside"; p.stream = _streams.get(n); add_child(p); _beds[n] = p
	for n: String in ["engine", "roll", "skid", "siren", "fire"]:
		var p := AudioStreamPlayer.new()
		p.bus = "World"; add_child(p); _own_nodes[n] = p
	_place(_jet); _place(_blaze); _place(_phone); _phone.stream = _streams.get("phone")
	for q: AudioStreamPlayer3D in [_jet, _blaze, _phone]: q.bus = "Outside"
	Bus.banner.connect(func(_t: String, _s: String, kind: String) -> void: ui({ "good": "good", "bad": "bad", "wasted": "bad", "busted": "bad" }.get(kind, "title"), -6.0))
	Settings.changed.connect(func(key: String) -> void: if key in ["sound", "volume", "effects"]: _volume(); if Settings.get_value("sound"): ui("click", -8.0))
	_volume()
## The files of a sound: <name>, then <name>_1, _2, _3 ... up to the first gap. As soon as one of
## them is a recording (.ogg), the synthetic ones (.wav) are silent.
static func files(n: String, there: Callable) -> Array[String]:
	var out: Array[String] = []
	for k in 100:
		var stem := n if k == 0 else "%s_%d" % [n, k]
		var f := stem + ".ogg" if there.call(stem + ".ogg") else stem + ".wav" if there.call(stem + ".wav") else ""
		if f != "": out.append(f)
		elif k > 1: break
	var real := out.filter(func(f: String) -> bool: return f.ends_with(".ogg"))
	return out if real.is_empty() else real
## A loop loops, whether or not somebody ticked the box in the import settings.
static func looped(a: AudioStream) -> AudioStream:
	if a is AudioStreamOggVorbis: a.loop = true
	elif a is AudioStreamWAV and a.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		a.loop_begin = 0; a.loop_end = roundi(a.get_length() * a.mix_rate); a.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return a
## One version of a sound, never the same twice in a row.
func _pick(n: String) -> AudioStream:
	if not _pools.has(n): return _streams[n]
	var all: Array = _pools[n]
	var i := randi() % all.size()
	if i == _last.get(n, -1): i = (i + 1 + randi() % (all.size() - 1)) % all.size()
	_last[n] = i
	return all[i]
func _place(p: AudioStreamPlayer3D) -> AudioStreamPlayer3D:
	p.bus = "World"
	p.unit_size = 9.0; p.max_distance = FAR; p.panning_strength = 0.8; p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p)
	return p
func _volume() -> void:
	var v: int = Settings.get_value("volume")
	AudioServer.set_bus_mute(0, not Settings.get_value("sound") or v == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.01, v / 100.0)))
	hush(_hushed)

## The city goes quiet: the menu is open.
func hush(on: bool) -> void:
	_hushed = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("World"), on or not Settings.get_value("effects"))

## One sound at a place in the map frame.
func play(n: String, x: float, y: float, h: float, db := 0.0, pitch := 1.0) -> void:
	if not Game.running or not _streams.has(n): return
	var carry: float = LOUD.get(n, 1.0)
	var p := Game.player
	if p and Vector2(x - p.x, y - p.y).length() > FAR * carry: return
	Bus.heard.emit(n, x, y, h)
	# A free player, else the one that has been at it the longest.
	var o := _shots[_next]
	for i in _shots.size():
		var q := _shots[(_next + i) % _shots.size()]
		if not q.playing: o = q; _next = (_next + i) % _shots.size(); break
	_next = (_next + 1) % _shots.size()
	o.stream = _pick(n); o.unit_size = 9.0 * carry; o.max_distance = FAR * carry
	o.volume_db = db; o.pitch_scale = pitch * randf_range(0.94, 1.06)
	# From inside a house the street is behind a wall.
	var out: bool = Game.indoors.on() and p and absf(h - p.h) > 8.0
	o.bus = "Outside" if out else "World"
	o.position = World.to_godot(x, y, h + (Acoustics.lift() if out else 0.0))
	o.play()
func ui(n: String, db := 0.0) -> void:
	if not _streams.has(n): return
	var o := _ui[0]
	for p in _ui: if not p.playing: o = p
	o.stream = _pick(n); o.volume_db = db; o.play()

## Collisions of a vehicle (PlayerBody.impacts). Scraping along a wall is one sound, not fifty.
func impacts(who: PlayerBody) -> void:
	for im: Dictionary in who.impacts:
		if im.pole or im.foot:
			if im.foot: _hit("body", who, im.speed, -4.0)
			continue
		_hit("crash_1" if im.speed < 7.0 else ("crash_2" if im.speed < 15.0 else "crash_3"), who, im.speed, clampf(im.speed - 12.0, -9.0, 2.0))
func _hit(n: String, who: PlayerBody, speed: float, db: float) -> void:
	var last: Array = _hit_at.get(who, [-9.0, 0.0])
	if Game.now - last[0] < (0.5 if speed < last[1] * 1.5 else 0.08): return
	_hit_at[who] = [Game.now, speed]
	if _hit_at.size() > 40: _hit_at.clear()
	play(n, who.x, who.y, who.h, db)
func horn(c: CarBody) -> void:
	if Game.habits: Game.habits.honked(Vector2(c.x, c.y), c.h, c.yaw, c.W)
	if c.type in ["bicycle", "scooter"]: play("tram_bell", c.x, c.y, c.h + 1.0, -8.0, 2.3); return
	play("tram_bell" if c.type == "tram" else ("horn_big" if c.type in ["bus", "truck", "tank", "loco", "coach", "wagon"] else "horn_car"), c.x, c.y, c.h + 1.0, -5.0)

## Silence, for the time between two games.
func stop() -> void:
	for v in _voices: v.node.stop(); v.car = null; v.name = ""
	for p in _shots: p.stop()
	for p: AudioStreamPlayer in _beds.values() + _own_nodes.values(): p.stop()
	_phone.stop(); _jet.stop(); _blaze.stop(); space.stop(); chase.stop()
	_wait.clear(); _hit_at.clear(); _bell_at.clear()
	_speed = 0.0; _honk_at = -9.0; _scan = 0.0
func _process(_dt: float) -> void:
	if not Game.running and _master != 0.0: stop(); _master = 0.0

static func engine_of(type: String) -> String: return "" if type in ["bicycle", "rowboat"] else "rotor" if type == "heli" else "tram" if type == "scooter" else "engine_tank" if type == "tank" else ("engine_car" if type in ["car", "motorcycle", "speedboat"] else "engine_diesel")
## Engine speed 0 .. 1 over the gears.
static func revs(type: String, v: float) -> float:
	if type == "tank": return 0.15 + minf(0.85, v / 11.0)
	var tops := TOPS_CAR if type in ["car", "motorcycle"] else TOPS_BIG
	var from := 0.0
	for top in tops:
		if v <= top: return clampf((0.12 if from == 0.0 else 0.38) + (v - from) / (top - from) * (0.75 if from == 0.0 else 0.5), 0.0, 1.0)
		from = top
	return 1.0
func flow(at: Vector3, force: float) -> void:
	if force > 0.0: _jet.position = World.to_godot(at.x, at.y, at.z + 1.0 + Acoustics.lift())
	_loop(_jet, _streams.get("water"), -80.0 if force <= 0.0 else -4.0 + _db(force), 1.35)
func crackle(at: Vector3, force: float) -> void:
	if force > 0.0: _blaze.position = World.to_godot(at.x, at.y, at.z + 0.5 + Acoustics.lift())
	_loop(_blaze, _streams.get("fire"), -80.0 if force <= 0.0 else -2.0 + _db(force), 0.95)
static func _loop(p: Node, stream: AudioStream, db: float, pitch := 1.0) -> void:
	if db < -55.0 or stream == null:
		if p.playing: p.stop()
		return
	if p.stream != stream: p.stop(); p.stream = stream
	p.volume_db = db; p.pitch_scale = maxf(0.05, pitch)
	if not p.playing: p.play(randf() * stream.get_length())
static func _db(k: float) -> float: return linear_to_db(maxf(k, 0.0001))

## One frame, after the game has moved.
func update(dt: float, keys: Intent, menu: bool) -> void:
	_master = 1.0
	var p := Game.player
	position = Vector3.ZERO
	_ear(p)
	space.update(dt); chase.update(dt, menu)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("World"), -12.0 if menu else 0.0)
	_player(dt, p, keys)
	_scan -= dt
	if _scan <= 0.0: _scan = 0.15; _assign(p); _impatient(p, 0.15)
	_vehicles(p)
	space.pass_by(_around, _streams.get("roll"))
	_ambience(dt, p)
	var j := Game.jobs
	if j.state == "ringing": _phone.position = World.to_godot(j.booth_at.x, j.booth_at.y, j.booth_h + 1.5 + Acoustics.lift())
	_loop(_phone, _streams.get("phone"), -7.0 if j.state == "ringing" else -80.0)
var _listener: AudioListener3D
func _ear(p: PlayerBody) -> void:
	if _listener == null: _listener = AudioListener3D.new(); add_child(_listener); _listener.make_current()
	_listener.position = Game.main.camera.position if Cinema.on else World.to_godot(p.x, p.y, p.h + EAR)

func _player(dt: float, p: PlayerBody, keys: Intent) -> void:
	var driving := p.mode == PlayerBody.CAR and not Game.classic.frozen()
	var v := p.speed()
	if not driving:
		for n: String in _own_nodes: _loop(_own_nodes[n], null, -80.0)
		# A step for every swing of the legs.
		var s := floori(p.ped.gait / PI)
		if s != _steps and not p.air and not Game.tumble.active and not Game.classic.frozen():
			var w := Game.world.weather
			play("step_snow" if w.cover > 0.3 else "step", p.x, p.y, p.h, -9.0 if v > 3.0 else -15.0, 1.12 if w.wet > 0.4 else 1.0)
		_steps = s
		if p.landed > 0.3: play("land", p.x, p.y, p.h, clampf(p.landed * 2.0 - 12.0, -12.0, 2.0))
		_load = 0.0; _rev = 0.12
		return
	var c := p.car
	var gas := (keys.gas if keys.up else 0.0) if p.forward_speed() > -0.5 else (keys.gas_down if keys.down else 0.0)
	_load += (gas - _load) * minf(1.0, dt * 8.0)
	if c.type == "heli":
		_loop(_own_nodes.engine, _streams.get("sleigh" if Magic.is_sleigh(c) else "rotor"), -80.0 if p.spool < 0.05 else -30.0 + 20.0 * p.spool + 2.0 * absf(keys.lift), 0.35 + 0.65 * p.spool + 0.05 * keys.lift)
		_loop(_own_nodes.roll, _streams.get("wind"), _db(minf(0.4, v / 60.0)))
		_loop(_own_nodes.skid, null, -80.0); _loop(_own_nodes.siren, null, -80.0)
		_loop(_own_nodes.fire, _streams.get("fire"), -6.0 if c.burn > 0.0 else -80.0)
		slip = 0.0
		return
	if Boats.is_boat(c.type):
		var rows := c.type == "rowboat"
		_rev += (clampf(0.12 + 0.55 * _load + v * 0.017, 0.0, 1.0) - _rev) * minf(1.0, dt * 5.0)
		_loop(_own_nodes.engine, _streams.get("engine_car"), -80.0 if rows or c.wreck else -14.0 + 6.0 * _load + 3.0 * _rev, 0.5 + 1.15 * _rev)
		_loop(_own_nodes.roll, _streams.get("water"), _db(clampf(0.04 + v / (9.0 if rows else 22.0) * 0.45, 0.0, 0.55)), 0.75 + v / 40.0)
		_loop(_own_nodes.skid, null, -80.0); _loop(_own_nodes.siren, null, -80.0)
		_loop(_own_nodes.fire, _streams.get("fire"), -6.0 if c.burn > 0.0 else -80.0)
		slip = 0.0
		return
	_rev += (maxf(revs(c.type, v), 0.12 + 0.3 * _load) - _rev) * minf(1.0, dt * 7.0)
	var dead := c.wreck
	_loop(_own_nodes.engine, _streams.get(engine_of(c.type)), -80.0 if dead else (-27.0 + 7.0 * minf(1.0, v / 4.0) if c.type == "scooter" else -15.0 + 6.0 * _load + 3.0 * _rev), 0.9 + v * 0.14 if c.type == "scooter" else (0.42 + 1.25 * _rev) * (1.5 if c.type == "motorcycle" else 1.0))
	_loop(_own_nodes.roll, _streams.get("roll"), _db(minf(0.5, v / 60.0) * (1.0 + 0.5 * p.wet)), 0.7 + v / 45.0)
	var lat := absf(-p.vx * sin(p.yaw) + p.vy * cos(p.yaw))
	slip = clampf((lat - 1.2) / 4.0, 0.0, 1.0)
	if keys.brake or (keys.down and p.forward_speed() > 3.0): slip = maxf(slip, clampf((v - 7.0) / 14.0, 0.0, 0.7))
	# Pulling away with the foot down: a moment of wheelspin.
	if keys.up and keys.gas > 0.9 and _load < 0.75 and v < 5.0 and p.forward_speed() > -0.5: slip = maxf(slip, 0.4)
	Game.fx.drive(p, slip, _load, dt)
	Game.fx.skids.player(p, keys, 0.4 if keys.up and keys.gas > 0.9 and _load < 0.75 and v < 5.0 and p.forward_speed() > 0.3 else 0.0)
	_loop(_own_nodes.skid, _streams.get("skid"), -80.0 if c.type in ["tank", "bicycle", "scooter"] else _db(slip * 0.35 * (1.0 - 0.7 * p.wet) * (1.0 - Game.world.weather.cover)), 0.85 + v / 90.0)
	_loop(_own_nodes.siren, _streams.get(_siren()), -14.0 if c.siren else -80.0)
	_loop(_own_nodes.fire, _streams.get("fire"), -6.0 if c.burn > 0.0 else -80.0)
func _siren() -> String: return "siren_wail" if str(Game.world.package.manifest.get("country")) in ["us", "ca", "au", "nz", "gb", "ie"] else "siren_hilo"

## Which vehicles are heard: burning and wailing ones first, then the nearest.
func _assign(p: PlayerBody) -> void:
	var want: Array[Array] = []    # [score, name, car]
	for c in Game.classic.police:
		if c.car.siren: want.append([_dist(p, c.car) - 200.0, _siren(), c.car])
		want.append([_dist(p, c.car) - 10.0, "engine_car", c.car])
	if Game.helis.hunter: want.append([_dist(p, Game.helis.hunter.car) - 260.0, "engine_tank" if Helis.is_ship(Game.helis.hunter.car) else "rotor", Game.helis.hunter.car])
	for m in Game.medics.teams + Game.brigade.teams: if m.van.car.siren and m.phase == "drive": want.append([_dist(p, m.van.car) - 150.0, _siren(), m.van.car])
	for c in Game.classic.burning + Game.classic.smoking: if c != p.car: want.append([_dist(p, c) - 40.0, "fire", c])
	_around.clear()
	if Game.traffic:
		_around.assign(Game.traffic.vehicles_near(p.x, p.y, 40.0))
		for c in Game.classic.police: _around.append(c.car)
		for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 60.0): if c.type != "bicycle": want.append([_dist(p, c), engine_of(c.type), c])
		for c: CarBody in Game.traffic.rail_near(p.x, p.y, 90.0):
			var d := _dist(p, c)
			if c.v > 0.4 or d < 25.0: want.append([d - 15.0, "tram" if c.type == "tram" else "rail", c])
			# A tram rings when it comes up behind someone on the track.
			if c.v > 2.0 and d < 24.0 and p.speed() < 8.0 and Game.now - _bell_at.get(c.id, -99.0) > 8.0 and _in_front(c, Vector2(p.x, p.y), 22.0, 1.8): _bell_at[c.id] = Game.now; horn(c)
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	want.resize(mini(want.size(), _voices.size()))
	var free: Array[Voice] = []
	for v in _voices:
		var at := -1
		for i in want.size(): if v.car == want[i][2] and v.name == want[i][1]: at = i; break
		if at >= 0: want.remove_at(at)
		else: free.append(v)
	for v in free:
		if want.is_empty(): v.car = null; v.name = ""; continue
		var w: Array = want.pop_front()
		v.name = w[1]; v.car = w[2]; v.db = -40.0
static func _dist(p: PlayerBody, c: CarBody) -> float: return Vector2(c.x - p.x, c.y - p.y).length()
## Is a point within `l` metres of the bumper and `w` to each side?
static func _in_front(c: CarBody, at: Vector2, l: float, w: float) -> bool:
	var q := (at - Vector2(c.x, c.y)).rotated(-c.yaw)
	return q.x > c.L / 2.0 - 0.5 and q.x < c.L / 2.0 + l and absf(q.y) < w
func _vehicles(p: PlayerBody) -> void:
	for v in _voices:
		var c := v.car
		if c == null or c == p.car or c.out > 0.8: v.node.stop(); continue
		var db := -4.0
		var pitch := 1.0
		match v.name:
			"engine_car", "engine_diesel": var r := revs(c.type, c.v); db = -9.0 + 5.0 * r; pitch = (0.42 + 1.0 * r) * (1.5 if c.type == "motorcycle" else 1.0)
			"rail": db = _db(minf(1.0, c.v / 12.0)) - 1.0; pitch = 0.6 + c.v / 25.0
			"tram": db = _db(0.12 + minf(0.6, c.v / 14.0)); pitch = 0.5 + c.v / 12.0
			"fire": db = -3.0
			"rotor": db = 3.0
			"engine_tank": if Helis.is_ship(c): db = -2.0; pitch = 0.55 + c.v * 0.012
			_: db = 1.0                # sirens
		# Coming closer sounds higher, leaving lower.
		var d := Vector2(p.x - c.x, p.y - c.y)
		if d.length() > 2.0:
			var near := (Vector2.from_angle(c.yaw) * c.v - Vector2(p.vx, p.vy)).dot(d.normalized())
			pitch *= Acoustics.shift(near)
		v.db += clampf(db - v.db, -2.5, 2.5)       # no clicks when a voice changes hands
		v.node.position = World.to_godot(c.x, c.y, c.h + 0.8 + Acoustics.lift())
		v.node.unit_size = 22.0 if v.name.begins_with("siren") or v.name == "rotor" or Helis.is_ship(v.car) else 9.0
		_loop(v.node, _streams.get(v.name), v.db, pitch)
## Drivers held up by the player lose patience.
func _impatient(p: PlayerBody, dt: float) -> void:
	if Game.traffic == null or Game.paused: return
	var now := {}
	var at := Vector2(p.x, p.y)
	for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 16.0):
		if c.v > 0.4 or absf(c.h - p.h) > 2.0 or p.speed() > 1.5 or not _in_front(c, at, 6.0, 1.6): continue
		var t: float = _wait.get(c.id, 0.0) + dt
		if t > 3.0 and Game.now - _honk_at > 1.2: _honk_at = Game.now; t = randf_range(-3.0, 0.0); horn(c)
		now[c.id] = t
	_wait = now

func _ambience(dt: float, p: PlayerBody) -> void:
	var w := Game.world.weather
	var night := Game.world.night
	var doy := Game.world.season_day()
	var inside := 0.6 if p.mode == PlayerBody.CAR else 1.0
	if Game.indoors.on(): inside = 0.8
	elif Game.below.on() or Game.tunnels.on:
		for n: String in ["rain", "city", "birds", "crickets"]: _loop(_beds[n], _streams.get(n), -60.0)
		_loop(_beds.wind, _streams.get("wind"), _db(0.1), 0.55); return
	var calm := (1.0 - minf(1.0, w.rain * 2.5)) * (1.0 - minf(1.0, w.snow * 1.5)) * (1.0 - minf(1.0, w.cover * 2.0)) * inside
	var warm := smoothstep(110.0, 150.0, doy) * (1.0 - smoothstep(255.0, 285.0, doy))
	_loop(_beds.rain, _streams.get("rain"), _db(sqrt(w.rain) * 0.34 * inside), 1.0 - 0.12 * w.rain)
	_loop(_beds.wind, _streams.get("wind"), _db((0.05 + 0.5 * w.snow + 0.2 * w.rain) * inside), 0.9 + 0.3 * w.snow)
	_loop(_beds.city, _streams.get("city"), _db((0.2 - 0.1 * night) * (1.0 - 0.5 * w.cover)))
	_loop(_beds.birds, _streams.get("birds"), _db(0.12 * calm * (1.0 - minf(1.0, night * 1.6)) * (0.3 + 0.7 * smoothstep(50.0, 90.0, doy) * (1.0 - smoothstep(250.0, 310.0, doy)))))
	_loop(_beds.crickets, _streams.get("crickets"), _db(0.06 * calm * warm * smoothstep(0.5, 1.0, night)))
	if w.rain > 0.8:
		_thunder -= dt
		if _thunder <= 0.0:
			_thunder = randf_range(14.0, 45.0)
			if Settings.get_value("effects"): ui("thunder", randf_range(-14.0, -5.0) - 8.0 * space.walls)
