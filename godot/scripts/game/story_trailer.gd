class_name StoryTrailer
extends Showreel
## The second trailer: what the story is about. First half: a courier, a map that knows everybody, and what
## happens to those it deletes, to the synthesizers of the night station. Then the one who wrote it calls, the
## guitars set in, and the city is switched against those who own it. About 88 seconds, plays with
## `-- story-trailer` or from the menu; tools/record-trailer.sh takes `story` as its last argument.
##
## Lines that somebody says are lines of the story (story/story.json), so a voice recorded for the game fits here too.

const QUIET := "res://assets/radio/nightdrive/song_1.ogg"
const LOUD_SONG := "res://assets/radio/rock/song_2.ogg"
const N := 240.0 / 104.0           # s, a bar of the first
const R := 240.0 / 168.0           # and of the second
const TALK := 11                   # PedBody.aim

static var _lag: Array[float] = []            # m behind the player, one for each patrol
static var _out: Array[bool] = []             # patrols without an engine
static var _team: Array[Classic.Unit] = []

static func shots() -> Array[Dictionary]:
	return [
		_long(_morning(), 2 * N), _long(_courier(), 2 * N),
		_long(_names(), 3 * N), _long(_gone(), 2 * N), _long(_ambulance(), 2 * N),
		_long(_surveyor(), 3 * N), _long(_mayor(), 2 * N),
		# The drums stop, and then everything else.
		_long(_zero(), N),
		_long(_caller(), 3 * R, [LOUD_SONG, 0.0]),
		_long(_lights(), 3 * R), _long(_barrier(), 3 * R), _long(_engines(), 2 * R), _long(_eraser(), 3 * R), _long(_roofs(), R),
		_long(_phone(), 4.4, ""),
		_long(_seasons(), 4 * R, [LOUD_SONG, 16 * R]),
		_long(_story_about_a_car(), 2 * R), _long(_crew(), 2 * R),
		_long({ "black": true, "eye": _nowhere, "words": [[0.15, 1.45, "title", Game.tr("Are you sure?")]] }, 1.7, ""),
		_long(_midnight(), 4 * R + 0.6, [LOUD_SONG, 24 * R]),
		_long(_rosa(), 4.2, ""),
	] as Array[Dictionary]
static func _long(q: Dictionary, secs: float, song: Variant = null) -> Dictionary:
	q.secs = secs
	if song != null: q.song = song
	return q
static func _nowhere(_k: float, _t: float) -> Array: return [Vector3(0, 0, 90), Vector3(60, 60, 0)]
static func _line(from: float, secs: float, text: String) -> Array: return [[from, secs, "line", Game.tr(text)]]

# ---------- tools ----------
static func _day(doy: int, hour: float, rain := 0.0, wet := 0.0, snow := 0.0, cover := 0.0, fog := 0.0) -> void:
	Game.world.doy = doy
	_sky(hour, rain, wet, snow, cover, fog)
static func _stage(at: Vector2, yaw := 0.0) -> void:
	for u in _team: Game.classic.others.erase(u)
	_team.clear(); _lag.clear(); _out.clear()
	if Game.world.weather.event != "": Game.world.set_event("")
	Game.scanner.holes.clear(); Game.scanner._stalled.clear()
	for q in Game.scanner._dark: Game.world.dim(q.lamps, false)
	Game.scanner._dark.clear()
	_clean(at, yaw)
static func _ground(q: Vector2, ref := 0.0) -> float: return Game.player.surface(q.x, q.y, ref, 4.0)
static func _empty(at: Vector2, r: float, people := false) -> void:
	for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, r): Game.traffic.remove_vehicle(c)
	if people: for o: PedBody in Game.traffic.peds_near(at.x, at.y, r): Game.traffic.remove_ped(o)
## Somebody from the story, exactly there.
static func _role(who: String, at: Vector2, h: float, yaw: float) -> Classic.Unit:
	var u := Game.witness.person(null, Vector3(at.x, at.y, h), yaw)
	var b: Array = Story.data.characters[who].body
	u.officer.id = int(b[0]); u.officer.shirt_hex = ("0x" + str(b[1])).hex_to_int(); u.officer.state = 1; u.hp = 40
	u.officer.place(at.x, at.y, h, yaw)
	_team.append(u)
	return u
static func _sign(at: Vector3, lines: Array, color := 0x7fd8ff) -> Dictionary: return { "pos": at, "lines": lines, "color": Color.hex(color << 8 | 0xff) }
## One step of someone walking by themselves.
static func _step(o: PedBody, v: float, dt: float) -> void:
	o.place(o.x + cos(o.yaw) * v * dt, o.y + sin(o.yaw) * v * dt, _ground(Vector2(o.x, o.y), o.h), o.yaw)
	o.state = 0; o.pace = 0.0; o.gait += v * dt * 4.6

# ---------- the city and its map ----------
static func _morning() -> Dictionary:
	return { "fade": [1.2, 0.0], "far": 700.0, "clear": 4.0, "near": Vector2.ZERO,
		"begin": func() -> void: _stage(Vector2(-20, 40)); _day(150, 7.0); Game.main.film.alone = true,
		"eye": func(k: float, _t: float) -> Array: return [Vector3(330, -300, 96).lerp(Vector3(230, -190, 78), k), Vector3(-60, 60, 0).lerp(Vector3(-110, 100, 6), k), 40.0],
		"words": _line(1.3, 3.1, "This city runs on a map.") }
## Up the street with the signs, before anybody asks anything.
static func _courier() -> Dictionary:
	var a := 3.93
	var from := Vector2(-276, -220)
	return { "near": from, "lamp": 2.2, "lamp_at": func(_t: float) -> Vector3: var p := Game.player; return _v3(Vector2(p.x, p.y) + _dir(a - 0.8) * 2.2, p.h + 2.3),
		"begin": func() -> void: _stage(from, a); _day(116, 15.2); _empty(from, 24.0),
		"each": func(dt: float, _t: float) -> void:
			var p := Game.player
			_empty(Vector2(p.x, p.y), 20.0)
			_step(p.ped, 1.7, dt); p.x = p.ped.x; p.y = p.ped.y; p.h = p.ped.h; p.yaw = a,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			var d := _dir(a - 0.35) * lerpf(5.0, 3.0, k)
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 1.0), Vector3(p.x, p.y, p.h + 1.3), 40.0],
		"words": _line(0.3, 3.9, "Eleven years. No questions.") }
## The scanner, held over people instead of parcels.
static func _names() -> Dictionary:
	var a := 3.93
	var at := Vector2(-284, -228)
	var folk: Array[PedBody] = []
	return { "near": at, "far": 120.0, "said": ["tipster", Game.tr("Hold your scanner over it. Not to beep. To look.")],
		"begin": func() -> void:
			_stage(at, a); _day(116, 11.5); _empty(at, 40.0, true)
			var left := _dir(a + PI / 2.0)
			for i in 6:
				var q: Vector2 = at + _dir(a) * [6.0, 8.0, 10.5, 12.0, 15.5, 18.0][i] + left * [-2.9, 1.9, -2.4, 0.9, -1.1, -4.6][i]
				var u := _extra(q, a + PI if i % 3 != 2 else a, [0x2f6d8c, 0x9c3b2e, 0x5b7a3a, 0xc9a13a, 0x57467a, 0xcdb78b][i], 30060 + i * 37)
				folk.append(u.officer); _team.append(u),
		"each": func(dt: float, t: float) -> void:
			_empty(at, 40.0)
			Game.scanner.shown = t > N
			for i in folk.size(): _step(folk[i], 0.9 if i % 3 != 2 else 0.8, dt),
		"eye": func(k: float, _t: float) -> Array:
			var q := at + _dir(a) * lerpf(-2.3, -1.7, k) + _dir(a - PI / 2.0) * 1.05
			return [_v3(q, Game.player.h + 1.75), _v3(at + _dir(a) * 10.0, Game.player.h + 1.35), 46.0],
		"signs": func(t: float) -> Array:
			var out := []
			for i in 4:                  # the two behind them walk where the others' signs hang
				if t < N + i * N / 4.0: continue
				var w := Game.scanner.profile(folk[i].id)
				var bad := i == 3
				out.append(_sign(Vector3(folk[i].x, folk[i].y, folk[i].h + 2.0), [w.name, Game.tr(w.job), Game.tr(w.detail), Game.tr("Felony %d %%") % (91 if bad else w.score % 60)] if i < 2 or bad else [w.name, Game.tr("Felony %d %%") % (w.score % 60)], 0xff5a4a if bad else 0x7fd8ff))
			return out }
## A street is deleted. It looks as harmless as it was meant to.
static func _gone() -> Dictionary:
	var way: Array = [null]
	var mid := [Vector2.ZERO, 0.0]
	return { "far": 260.0,
		"begin": func() -> void:
			var r := Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0))
			way[0] = r; mid[0] = r.at(330.0); mid[1] = r.yaw(330.0)
			_stage(mid[0]); _day(300, 20.5, 0.0, 0.5); Game.main.film.alone = true,
		"each": func(_dt: float, t: float) -> void:
			Game.scanner.shown = t > 0.3 * N and t < 1.4 * N
			if t > 1.25 * N and Game.scanner._dark.is_empty(): Game.scanner._lights_out(_v3(mid[0], 0.0)); Game.sound.ui("click", -4.0),
		"eye": func(k: float, _t: float) -> Array:
			var q: Vector2 = mid[0]
			return [_v3(q - _dir(mid[1]) * lerpf(46.0, 42.0, k), 34.0), _v3(q + _dir(mid[1]) * 14.0, 0.0), 46.0],
		"signs": func(t: float) -> Array:
			var name := Game.jobs.place_name(mid[0].x, mid[0].y)
			var it := _v3(mid[0] + _dir(mid[1]) * 6.0, 4.0)
			if t < 0.4 * N: return []
			if t < 0.8 * N: return [_sign(it, [name, Game.tr("31 people live here")])]
			if t < 1.25 * N: return [_sign(it, [name, Game.tr("Delete?")], 0xff7a1a)]
			return [_sign(it, [Game.tr("No data")], 0xff5a4a)] }
static func _ambulance() -> Dictionary:
	return { "shake": 1.4, "said": ["ama", Game.tr("The ambulance says that the street does not exist. Drive, Falk. DRIVE.")],
		"begin": func() -> void:
			_rail = Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0)); _s = 200.0; _v = 19.0
			_stage(_rail.at(_s), _rail.yaw(_s)); _day(300, 16.9, 0.9, 1.0, 0.0, 0.0, 0.3)
			_hero(_rail.at(_s), _rail.yaw(_s), "van", 0x8c3f2d); _rail.sweep(150.0, 330.0); Game.main.film.keys.up = true,
		"each": func(dt: float, _t: float) -> void: _s += _v * dt; _rail.put(Game.player.car, _s, _v, sin(_s * 0.05) * 1.2, cos(_s * 0.05) * 0.05); _rail.sweep(_s + 20.0, _s + 60.0),
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(_rail.at(_s + lerpf(9.5, 7.0, k), lerpf(-2.4, 1.8, k)), Game.player.h + 0.8), _v3(_rail.at(_s - 3.0), Game.player.h + 1.2), 44.0] }

# ---------- those who own it ----------
## A room with a desk, and who sits behind it.
static func _office(who: String, id: String, stands: bool) -> void:
	var at := Vector2(-20, 40)
	Game.indoors.enter({ "id": id, "kind": "office", "word": "", "x": at.x, "y": at.y, "h": Game.player.h, "yaw": 0.6, "price": 0, "name": "" })
	Game.below._dark.color.a = 0.0
	var i := Game.indoors
	var p := Game.player
	p.stand(i._desk.serve.x, i._desk.serve.y, House.DEPTH, i.house.inward)
	Game.main.film.alone = true
	var o: PedBody = i._clerk.officer
	var b: Array = Story.data.characters[who].body
	o.id = int(b[0]); o.shirt_hex = ("0x" + str(b[1])).hex_to_int()
	o.place(i._desk.staff.x, i._desk.staff.y, House.DEPTH, (i._desk.serve - i._desk.staff).angle())
	o.state = 1 if stands else 3; o.aim = TALK
	for f in i._folk: Game.classic.others.erase(f.unit)
	i._folk.clear()
static func _across(k: float, lift: float) -> Array:
	var i := Game.indoors
	if not i.on() or i._clerk == null: return [Vector3.UP, Vector3.ZERO]
	var o := i._clerk.officer
	var d := _dir(o.yaw)
	var side := Vector2(-d.y, d.x)
	return [Vector3(o.x, o.y, House.DEPTH) + _v3(d * lerpf(2.5, 2.0, k) + side * lerpf(0.9, 0.7, k), lift + 0.15), Vector3(o.x, o.y, House.DEPTH + lift), 34.0]
static func _surveyor() -> Dictionary:
	return { "far": 60.0, "said": ["viktor", Game.tr("I only corrected errors. The city was full of them. People, mostly.")],
		"begin": func() -> void: _stage(Vector2(-20, 40)); _day(300, 18.0); _office("viktor", "surveyor", true),
		"each": func(_dt: float, _t: float) -> void: if Game.indoors._clerk: Game.indoors._clerk.officer.aim = TALK; Game.indoors._clerk.officer.state = 1,
		"eye": func(k: float, _t: float) -> Array: return _across(k, 1.5) }
## Among voters.
static func _mayor() -> Dictionary:
	var at := _square(16.0)
	var a := 0.75
	var who: Array[Classic.Unit] = []
	return { "near": at, "said": ["thal", Game.tr("Somebody had to. A city that nobody corrects simply grows. Like mould.")],
		"begin": func() -> void:
			_stage(at - _dir(a) * 14.0, a); _day(200, 11.0); _empty(at, 30.0, true); Game.main.film.alone = true
			who.append(_role("thal", at, _ground(at), a))
			for i in 9:
				var q := at + _dir(a + PI + (i - 4) * 0.34) * (2.6 + 1.3 * (i % 3))
				_team.append(_extra(q, a, [0x2f6d8c, 0x9c3b2e, 0x5b7a3a, 0xc9a13a, 0x35506b][i % 5], 30200 + i * 41)),
		"each": func(_dt: float, _t: float) -> void:
			if who: who[0].officer.aim = TALK; who[0].officer.state = 1
			for u in _team: u.officer.yaw = a,
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(at + _dir(a) * lerpf(3.0, 2.3, k) + _dir(a + PI / 2.0) * 0.7, _ground(at) + 1.4), _v3(at, _ground(at) + 1.42), 36.0] }
static func _zero() -> Dictionary:
	var at := Vector2(-108, -531)
	var a := PI / 4.0
	return { "near": at, "survey": true, "fade": [0.0, 0.25], "lamp": 1.4,
		"begin": func() -> void: _stage(at, a); _day(330, 23.4, 0.8, 1.0),
		"each": func(_dt: float, _t: float) -> void: _empty(at, 24.0, true),
		"eye": func(k: float, _t: float) -> Array: return [_v3(at + _dir(a + 0.25) * lerpf(2.6, 2.2, k), Game.player.h + 1.55), _v3(at, Game.player.h + 1.78), 40.0],
		"signs": func(t: float) -> Array: return [_sign(_v3(at, Game.player.h + 1.95), ["Mika Falk", Game.tr("Courier")] + ([Game.tr("Felony %d %%") % 0] if t > 0.6 else []), 0xff7a1a)],
		"words": _line(0.75, 1.5, "Yours is zero.") }

# ---------- and the one who wrote it ----------
static func _caller() -> Dictionary:
	var at := Vector2(-285, -131)
	var a := 0.91
	var who: Array[Classic.Unit] = []
	return { "near": at, "lamp": 1.5, "said": ["mira", Game.tr("They follow the map, and you have the map. Lights, barriers, lamps. Take everything.")],
		"begin": func() -> void:
			_stage(at - _dir(a) * 6.0, a); _day(330, 23.2, 0.5, 1.0); _empty(at, 26.0, true); Game.main.film.alone = true
			who.append(_role("mira", at, _ground(at), a)),
		"each": func(_dt: float, _t: float) -> void:
			_empty(at, 26.0)
			if who: who[0].officer.aim = TALK,
		"eye": func(k: float, _t: float) -> Array: return [_v3(at + _dir(a - 0.3) * lerpf(2.6, 1.9, k), _ground(at) + 1.5), _v3(at, _ground(at) + 1.48), 36.0] }

# ---------- what the scanner can do ----------
static func _patrols(n: int) -> void:
	for i in n:
		_lag.append(13.0 + i * 9.0); _out.append(false)
		_cop(_rail.at(_s - _lag[i]), _rail.yaw(_s))
	_drive(0.0)
## The player ahead, the police behind, all of them on rails, those without an engine rolling out.
static func _drive(dt: float) -> void:
	var p := Game.player
	_s += _v * dt
	if p.car: _rail.put(p.car, _s, _v, sin(_s * 0.045) * 1.0, cos(_s * 0.045) * 0.05); p.car.hp = 9999.0
	for i in _cops.size():
		var c := _cops[i].car
		if _out[i]: _lag[i] += (_v - maxf(0.0, c.v - 9.0 * dt)) * dt
		var v: float = maxf(0.0, c.v - 9.0 * dt) if _out[i] else _v
		_rail.put(c, _s - _lag[i], v, sin((_s - _lag[i]) * 0.05 + i * 2.1) * 1.2)
		_cops[i].driver.x = c.x; _cops[i].driver.y = c.y; _cops[i].driver.h = c.h; _cops[i].driver.yaw = c.yaw
	_rail.sweep(_s - 40.0, _s + 70.0)
	Game.classic.health = 100.0; Game.classic.heat = 3.0; Game.classic.seen = 0.0
## Red, until somebody on the line finds that touching.
static func _lights() -> Dictionary:
	var at := [Vector3.ZERO, 0.0]
	return { "near": Vector2(-178, 12), "survey": true, "shake": 0.5, "said": ["runner", Game.tr("All greens. In a row. In this town. Whom do you know?")],
		"begin": func() -> void:
			_rail = Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0))
			var j := Game.scanner._junctions
			var best := INF
			for i in range(0, j.size(), 3):
				for s in range(160, int(_rail.length) - 160, 6):
					var d := _rail.at(s).distance_to(Vector2(j[i], j[i + 1]))
					if d < best: best = d; at[0] = Vector3(j[i], j[i + 1], j[i + 2]); at[1] = float(s)
			_v = 20.0; _s = at[1] - 62.0
			_stage(_rail.at(_s), _rail.yaw(_s)); _day(200, 20.4)
			_hero(_rail.at(_s), _rail.yaw(_s)); _drive(0.0)
			if Game.traffic.has_method("force_signals"): Game.traffic.force_signals(at[0].x, at[0].y, 60.0, 0, 20.0)
			Game.main.film.keys.up = true,
		"each": func(dt: float, t: float) -> void:
			_drive(dt)
			_rail.put(Game.player.car, _s, _v, 1.5)
			if t >= R and t - dt < R and Game.traffic.has_method("force_signals"): Game.traffic.force_signals(at[0].x, at[0].y, 60.0, 2, 20.0); Game.sound.ui("shutter", -6.0)
			Game.scanner.shown = t < 2.0 * R,
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(_rail.at(_s - lerpf(11.0, 8.0, k), 0.8), Game.player.h + lerpf(4.2, 2.6, k)), _v3(_rail.at(_s + 16.0), Game.player.h + 1.4), 50.0],
		"signs": func(t: float) -> Array: return [_sign(at[0] + Vector3(0, 0, 3.0), [Game.tr("All red") if t < R else Game.tr("All green")], 0xff5a4a if t < R else 0x8ef0a0)] if t < 2.0 * R else [] }
static func _barrier() -> Dictionary:
	var it := [{}, Vector2.ZERO, 0.0, false]
	return { "survey": true, "shake": 0.8,
		"begin": func() -> void:
			var l := Game.crossings._gates.filter(func(g: Dictionary) -> bool: return g.at.x > 755.0 and g.at.x < 780.0 and g.at.y < -460.0)
			if l.size() < 2: return
			var mid: Vector2 = (l[0].at + l[1].at) / 2.0
			var lane := Game.map.lane(Game.map.near_lane(mid.x, mid.y, 14.0, false))
			var u := _dir(lane.yaw)
			_rail = Cinema.Rail.new(Game.map.street_route(mid.x - u.x * 90.0, mid.y - u.y * 90.0, mid.x + u.x * 80.0, mid.y + u.y * 80.0))
			var near := INF
			for s in range(0, int(_rail.length), 2): if _rail.at(s).distance_to(mid) < near: near = _rail.at(s).distance_to(mid); it[2] = float(s)
			# The arm that comes first for whoever drives this way.
			l.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return (p.at - mid).dot(u) < (q.at - mid).dot(u))
			it[0] = l[0]; it[1] = mid
			_v = 15.0; _s = it[2] - 22.0
			_stage(_rail.at(_s), _rail.yaw(_s)); _day(290, 15.0, 0.0, 0.3, 0.0, 0.0, 0.2)
			_hero(_rail.at(_s), _rail.yaw(_s)); _patrols(2); Game.main.film.keys.up = true,
		"each": func(dt: float, _t: float) -> void:
			if it[0].is_empty(): return
			if it[3]: it[0].a = move_toward(it[0].a, 0.0, dt * 2.2)
			if not it[3] and _s > it[2] + 1.0: it[3] = true; Game.scanner._drop_gate(it[0]); Game.sound.ui("shutter", -6.0)
			# They brake in front of the arm.
			_drive(dt)
			for i in _cops.size():
				var stop: float = it[2] - 9.0 - i * 7.0
				if _s - _lag[i] > stop: _lag[i] = _s - stop; _cops[i].car.v = 0.0; _rail.put(_cops[i].car, stop, 0.0)
			Game.scanner.shown = _s < it[2] + 16.0,
		"eye": func(k: float, _t: float) -> Array:
			var from := _rail.at(it[2] + 15.0, lerpf(-5.0, -4.2, k))
			var p := Game.player
			var to := Vector2(p.x, p.y).lerp(it[0].at + it[0].u * 2.0, smoothstep(it[2] + 2.0, it[2] + 12.0, _s))
			return [_v3(from, _ground(from) + 1.3), _v3(to, _ground(to) + 1.2), lerpf(48.0, 25.0, smoothstep(it[2] + 9.0, it[2] + 26.0, _s))],
		"signs": func(_t: float) -> Array: return [_sign(_v3(it[0].at, it[0].h + 2.0), [Game.tr("Barrier")] if not it[3] else [Game.tr("Drop the barrier")], 0xffc23a)] if it[0] and Game.scanner.shown else [] }
static func _engines() -> Dictionary:
	return { "survey": true, "shake": 1.0,
		"begin": func() -> void:
			_rail = Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0)); _s = 330.0; _v = 20.0
			_stage(_rail.at(_s), _rail.yaw(_s)); _day(200, 19.6)
			_hero(_rail.at(_s), _rail.yaw(_s)); _patrols(3); Game.main.film.keys.up = true,
		"each": func(dt: float, t: float) -> void:
			for i in 3: if not _out[i] and t > (0.5 + i * 0.35) * R: _out[i] = true; Game.scanner.stall(_cops[i], 6.0); Game.fx.sparks(_cops[i].car.x, _cops[i].car.y, 1.2, 14, 3.0); Game.sound.ui("click", -4.0)
			Game.scanner.shown = t < 1.3 * R
			_drive(dt),
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(_rail.at(_s + lerpf(7.5, 9.0, k), lerpf(-3.4, -4.4, k)), Game.player.h + 6.0), _v3(_rail.at(_s - 15.0, 1.0), Game.player.h - 0.5), 48.0],
		"signs": func(_t: float) -> Array:
			var out := []
			if not Game.scanner.shown: return out
			# They drive in a line: one sign does for all three.
			if _cops: out.append(_sign(Vector3(_cops[0].car.x, _cops[0].car.y, _cops[0].car.h + 1.8), [Game.tr("Patrol"), Game.tr("No data") if _out[2] else Game.tr("Kill the engine")], 0xff5a4a))
			return out }
## Winter. The street behind the car is taken from the map, and the police stop to look for it.
static func _eraser() -> Dictionary:
	return { "shake": 0.8, "far": 240.0, "said": ["mira", Game.tr("Delete the street behind you. They believe the map more than their eyes.")],
		"begin": func() -> void:
			_rail = Cinema.Rail.new(Game.map.street_route(-91.0, 170.0, 5.0, 545.0)); _s = 60.0; _v = 17.0
			_stage(_rail.at(_s), _rail.yaw(_s)); _day(12, 15.9, 0.0, 0.0, 0.9, 1.0, 0.15)
			_hero(_rail.at(_s), _rail.yaw(_s)); _patrols(3); Game.main.film.keys.up = true,
		"each": func(dt: float, t: float) -> void:
			for i in 3: if not _out[i] and t > (1.5 + 0.2 * i) * R: _out[i] = true
			_drive(dt),
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(_rail.at(_s + lerpf(12.0, 16.0, k), 2.0), Game.player.h + lerpf(7.0, 10.0, k)), _v3(_rail.at(_s - 12.0), Game.player.h), 48.0],
		"signs": func(t: float) -> Array:
			var q := _rail.at(_s - 24.0)
			return [_sign(_v3(q, 5.0), [Game.jobs.place_name(q.x, q.y), Game.tr("does not exist for %d seconds") % 45], 0xff7a1a)] if t > 1.5 * R else [] }
static func _roofs() -> Dictionary:
	var a := 0.7
	return { "far": 500.0, "clear": 2.0,
		"begin": func() -> void:
			_stage(Vector2(-140, -100), a); _day(116, 19.3)
			var c := Game.helis.spawn(-140.0, -100.0, 34.0, a, 0xb3202a)
			Game.parked.erase(c); c.lights_off = false; Game.player.enter(c); Game.player.aloft = true; Game.player.spool = 1.0,
		"each": func(_dt: float, t: float) -> void:
			var p := Game.player
			var q := Vector2(-140, -100) + _dir(a) * t * 26.0
			p.x = q.x; p.y = q.y; p.h = 34.0; p.yaw = a; p.vx = cos(a) * 26.0; p.vy = sin(a) * 26.0
			p.car.place(p.x, p.y, p.h, a, -0.12); p.car.v = 26.0,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			var d := _dir(a + PI - 0.5 + 0.3 * k) * 13.0
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 4.0), Vector3(p.x, p.y, p.h + 0.8), 46.0] }
## The song has stopped. Somebody rings from a public telephone, in proper form.
static func _phone() -> Dictionary:
	var at := Vector2(-108, -531)
	var a := PI / 4.0
	var who: Array[Classic.Unit] = []
	return { "near": at, "lamp": 1.5, "said": ["krall", Game.tr("Good day. Krall, on a public telephone. I have to inform you that you do not exist.")],
		"begin": func() -> void:
			_stage(at - _dir(a) * 9.0, a); _day(300, 18.3, 0.0, 0.4, 0.0, 0.0, 0.6); _empty(at, 26.0, true); Game.main.film.alone = true
			who.append(_role("krall", at, _ground(at), a)); Game.sound.ui("phone", -10.0),
		"each": func(_dt: float, t: float) -> void:
			_empty(at, 26.0)
			if who: who[0].officer.aim = TALK if t > 0.8 else 0,
		"eye": func(k: float, _t: float) -> Array: return [_v3(at + _dir(a - 0.12) * lerpf(4.6, 3.6, k), _ground(at) + 1.35), _v3(at, _ground(at) + 1.4), 36.0] }

# ---------- a year of it ----------
## One street, the same picture, four times.
static func _seasons() -> Dictionary:
	var now := [-1]
	var rail: Array = [null]
	return { "far": 260.0, "clear": 1.5, "near": Vector2(-178, 12),
		"begin": func() -> void: rail[0] = Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0)),
		"each": func(_dt: float, t: float) -> void:
			var i := mini(3, int(t / R))
			if i == now[0]: return
			_stage(rail[0].at(270.0)); Game.main.film.alone = true
			match i:
				0: _day(98, 9.0, 0.35, 0.8)
				1: _day(190, 18.6)
				2: _day(296, 15.5, 0.6, 1.0, 0.0, 0.0, 0.25)
				3: _day(358, 17.4, 0.0, 0.0, 0.7, 1.0, 0.05); Game.world.set_event("xmas"); Game.world.set_hour(17.4)
			now[0] = i,
		"eye": func(k: float, _t: float) -> Array:
			var r: Cinema.Rail = rail[0]
			return [_v3(r.at(212.0 + 10.0 * k, 1.0), 4.4), _v3(r.at(262.0), 4.6), 50.0],
		"words": _line(0.2, 5.2, "Sixty missions. All weather.") }
static func _story_about_a_car() -> Dictionary:
	var row: Array[CarBody] = []
	var gone := [0]
	return { "shake": 2.0, "said": ["garage", Game.tr("That was a car. Now it is a story about a car.")],
		"begin": func() -> void:
			var l := Game.map.lane(Game.map.near_lane(-150.0, 60.0, 40.0, true))
			var u := _dir(l.yaw)
			var at := Vector2(l.x, l.y)
			_stage(at + u * 24.0, l.yaw); _day(200, 21.2)
			Game.main.film.alone = true; _empty(at, 40.0)
			for i in 3:
				var q := at - u * (i * 7.0) + Vector2(u.y, -u.x) * (0.5 if i % 2 else -0.6)
				var c := Game.new_car(["car", "van", "car"][i], q.x, q.y, _ground(q, l.h), l.yaw + 0.12 * (i - 1), Game.CAR_COLORS[i * 2], -300 - i)
				Game.parked.add(c); _props.append(c); row.append(c),
		"each": func(_dt: float, t: float) -> void:
			while gone[0] < 3 and t >= [0.0, 1.0, 1.25][gone[0]] * R: Game.classic._wreck(row[gone[0]]); gone[0] += 1
			Game.classic.heat = 0.0; Game.classic.police.clear(),
		"eye": func(k: float, _t: float) -> Array:
			if row.is_empty(): return [Vector3.UP, Vector3.ZERO]
			var c := row[0]
			var u := _dir(c.yaw)
			return [_v3(Vector2(c.x, c.y) + u * lerpf(11.0, 13.0, k) - Vector2(u.y, -u.x) * 2.4, c.h + 0.8), _v3(Vector2(c.x, c.y) - u * 5.0, c.h + 1.9), 48.0] }
## Everybody who owes a favour, in one row.
static func _crew() -> Dictionary:
	var a := PI / 4.0
	var at := Vector2(-108, -531)
	var left := _dir(a + PI / 2.0)
	return { "near": at, "lamp": 2.0, "lamp_at": func(_t: float) -> Vector3: return _v3(at + _dir(a) * 5.0 + left * 1.0, Game.player.h + 2.6),
		"begin": func() -> void:
			_stage(at - _dir(a) * 1.0, a); _day(200, 20.9); _empty(at, 30.0, true)
			var l := ["dispatch", "runner", "ama", "mira", "garage", "yasmin"]
			for i in l.size():
				var side: float = [1.0, -1.0, 1.9, -1.9, 2.8, -2.8][i]
				var q := at - _dir(a) * (1.4 + absf(side) * 0.35) + left * side
				_role(l[i], q, _ground(q), a),
		"each": func(dt: float, _t: float) -> void:
			_empty(at, 30.0, true)
			var p := Game.player
			_step(p.ped, 1.3, dt); p.x = p.ped.x; p.y = p.ped.y; p.h = p.ped.h; p.yaw = a
			for u in _team: _step(u.officer, 1.3, dt),
		"eye": func(k: float, _t: float) -> Array:
			return [_v3(at + _dir(a) * lerpf(6.4, 7.0, k) + left * 0.4, Game.player.h + 0.9), _v3(at - _dir(a) * 1.0, Game.player.h + 1.25), 44.0] }
static func _midnight() -> Dictionary:
	var next := [0.0]
	return { "fade": [0.0, 0.7], "far": 700.0, "clear": 4.0, "near": Vector2.ZERO,
		"begin": func() -> void:
			_stage(Vector2(-20, 40)); _day(365, 23.95); Game.main.film.alone = true
			Game.world.set_event("newyear"); Game.world.weather.snow = 0.0; Game.world.weather.cover = 0.0; Game.feast.event = "newyear"; Game.world.set_hour(23.95); Game.feast._wait = 0.0; next[0] = 0.0,
		"each": func(_dt: float, t: float) -> void:
			if t < next[0]: return
			next[0] = t + randf_range(0.1, 0.24)
			var q := Vector2(-330, -190) + _dir(randf_range(0.28, 1.12)) * randf_range(70.0, 170.0)
			Game.feast.launch(_v3(q, randf_range(58.0, 88.0)), 0.0, randf_range(1.2, 2.0)),
		"eye": func(k: float, _t: float) -> Array: return [Vector3(-330, -190, 62).lerp(Vector3(-300, -165, 66), k), Vector3(60, 90, 40), 42.0],
		"words": [[0.05, 6.0, "logo", "FELONY ATLAS", Game.tr("The city has been updated. You have not.")], [1.6, 4.4, "print", "MACOS  ·  WINDOWS  ·  LINUX  ·  ANDROID        MAP DATA © OPENSTREETMAP CONTRIBUTORS"]] }
## She has the last word. She always has.
static func _rosa() -> Dictionary:
	return { "far": 60.0, "fade": [0.3, 0.8], "said": ["dispatch", Game.tr("Come back alive. I am not going to look for a new one. I would have to get up.")],
		"begin": func() -> void: _stage(Vector2(-20, 40)); _day(200, 18.0); _office("dispatch", "dispatch", false),
		"each": func(_dt: float, _t: float) -> void: if Game.indoors._clerk: Game.indoors._clerk.officer.aim = TALK,
		"eye": func(k: float, _t: float) -> Array: return _across(0.3 + k * 0.6, 1.36) }
