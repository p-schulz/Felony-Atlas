class_name Showreel
extends RefCounted
## The trailer: 76 seconds, cut to the bars of the game's own techno. Nothing in it is painted over or
## sped up; it is the game with a script. Plays with `-- trailer` or from the menu, and
## tools/record-trailer.sh makes a film of it.
##
## Everything happens on the large map of Stuttgart that comes with the game. Whoever wants another
## cut: the order, the lengths (in bars) and the words are in shots(), what happens in the functions
## below it.

const SONG := "res://assets/radio/techno/song_1.ogg"
const BAR := 240.0 / 128.0         # s
const BEAT := BAR / 4.0
const HERO := 0xa81f26
## What the player had chosen, put back afterwards.
const CHOSEN := { "event": "none", "day_minutes": 24, "real_time": false, "time": "dusk", "weather": "clear", "classic": true, "blood": false, "retro": false, "size": 100, "traffic_radius": 0, "radio": false, "fuel": false,
	"style": "gritty", "comic": true, "outline": true, "ink": 100, "glow": true, "contrast": 100, "saturation": 100, "shade": 170, "shadows": true, "camera": "above", "interiors": true, "leaves": "season" }

static var _rail: Cinema.Rail      # the way of the chase
static var _props: Array[CarBody] = []        # cars left standing by a shot
static var _cops: Array[Classic.Unit] = []
static var _s := 0.0
static var _v := 0.0

static func possible() -> bool: return not Settings.light and MapPackage.find("stuttgart") != ""
## Loads the city and plays; returns when it is over. The player's settings and worlds stay untouched.
static func run(story := false) -> void:
	var g: Node = Game.main
	var state := await open(MapPackage.find("stuttgart"), CHOSEN, true)
	if state.ok:
		Game.world.doy = 171
		var l: Array[Dictionary] = StoryTrailer.shots() if story else shots()
		print("TRAILER LASTS %.2f" % l.reduce(func(n: float, q: Dictionary) -> float: return n + q.secs, 0.0))
		print("TRAILER BEGINS AT %.3f" % (Engine.get_process_frames() * g.get_process_delta_time()))
		g.film.title = true
		g.film.play(l, StoryTrailer.QUIET if story else SONG, -2.0)
		await g.film.over
		g.film.title = false
		print("TRAILER ENDS")
	close(state)
## Loads a city as a stage, with settings of its own. everywhere: all its streets at once, for a film
## that jumps from one end of the town to the other.
static func open(file: String, chosen: Dictionary, everywhere := false) -> Dictionary:
	var g: Node = Game.main
	var w := Game.world
	var state := { "was": Settings.values.duplicate(), "kept": Settings.volatile, "reach": w._reach, "ok": false }
	Settings.volatile = true
	Settings.values.merge(chosen, true)
	if g.film.drawn: Settings.values.inked = "moves"
	if everywhere: w.reach = 4000.0
	seed(7)
	await g.play(file, { "seed": 7, "film": true })
	if Game.running and everywhere:
		Game.running = false
		var dark := ColorRect.new()
		dark.color = Color.BLACK; dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); g.film.add_child(dark); g.film.visible = true
		w.focus = Vector3.ZERO
		g.get_viewport().disable_3d = true
		while w.tiles_here() < w.package.manifest.tiles.size(): w.follow(0.3); await g.get_tree().process_frame
		g.get_viewport().disable_3d = false
		dark.queue_free()
		Game.running = true
	state.ok = Game.running
	return state
static func close(state: Dictionary) -> void:
	var g: Node = Game.main
	Rhythm.forced = -1.0
	Game.world.reach = state.reach
	# The city is left first: what belongs to the window is all that has to hear of it.
	g.to_title()
	for k: String in state.was: Settings.put(k, state.was[k])
	Game.world.set_event("")
	Settings.volatile = state.kept

static func shots() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		_air(4),
		_avenue(2),
		_walker(2),
		_chase_front(2), _chase_kerb(2), _chase_air(2),
		_jump(3),
		_bang(2),
		_shootout(1), _medics(2), _robbery(2), _boat(1), _bike(1),
		# From here on the song once more from its 13th bar: another breath, another drop.
		_metro(2),
		_flight(3),
		_tank(3),
		_stop(1), _sleigh(1),
		_end(4),
	]
	for q in out: q.secs = q.bars * BAR + q.get("more", 0.0)
	return out

# ---------- tools ----------
static func _sky(hour: float, rain := 0.0, wet := 0.0, snow := 0.0, cover := 0.0, fog := 0.0) -> void:
	var w := Game.world
	w.weather.set_preset("clear")
	w.weather.rain = rain; w.weather.snow = snow; w.weather.fog = fog; w.weather.cloud = clampf(maxf(rain, snow), 0.0, 1.0); w.weather.wet = wet; w.weather.cover = cover; w.weather.puddles = wet * 0.2
	w.set_hour(hour)
## The stage is cleared, the player stands somewhere, on foot.
static func _clean(at: Vector2, yaw := 0.0) -> void:
	var k := Game.classic
	var p := Game.player
	for u in _cops: k.police.erase(u)
	_cops.clear()
	Game.indoors.clear(); Game.below._dark.color.a = 0.0
	for m in Game.medics.teams: if m.van: Game.parked.erase(m.van.car)
	for c in _props: Game.parked.erase(c)
	_props.clear(); k.others.clear(); k.downed.clear(); Game.medics.teams.clear(); Game.medics._calls.clear()
	Game.brigade.quiet_until = Game.now + 60.0
	Game.witness.clear(); Game.witness._quiet = 60.0        # nobody films the filming
	Game.weapons.current = "fist"; k.aim = Vector2.INF; Game.places.wear(Places.JACKETS[0])
	k.heat = 0.0; k.seen = 0.0; k._spawn_at = INF; Game.blocks._next = INF; k.health = 100.0
	Game.helis.hunter = null
	p.stand(at.x, at.y, 0.0, yaw); p.h = p.surface(at.x, at.y, 0.0, 50.0); p.ped.place(p.x, p.y, p.h, yaw)
	Game.main.film.keys = Intent.new(); Game.main.film.alone = false
	Rhythm.forced = 1.0
static func _cop(at: Vector2, yaw: float) -> Classic.Unit:
	var u := Game.classic.police_car(at.x, at.y, Game.player.surface(at.x, at.y, 0.0, 4.0), yaw)
	u.post = true; _cops.append(u)
	return u
static func _hero(at: Vector2, yaw: float, type := "car", color := HERO) -> CarBody:
	var c := Game.new_car(type, at.x, at.y, Game.player.surface(at.x, at.y, 0.0, 4.0), yaw, color, -90)
	c.hp = 9999.0; Game.player.enter(c)
	return c
## The middle of the widest place without houses, streets or trees near the start.
static func _square(r_: float) -> Vector2:
	var best := Vector2(-20, 40)
	var most := -1
	for i in 900:
		var q := Vector2(i % 30 - 15, i / 30 - 15) * 9.0
		var h := Game.map.height(q.x, q.y, 0.0, 4.0)
		if is_nan(h) or Game.map.near_lane(q.x, q.y, 9.0, false) >= 0: continue
		var n := 0
		for j in 60:
			var e := q + _dir(j * 2.4) * r_ * sqrt((j + 1) / 60.0)
			var g := Game.map.height(e.x, e.y, h, 1.0)
			if not is_nan(g) and absf(g - h) < 0.35 and not Game.map.blocked(e.x, e.y, h): n += 1
		if n > most: most = n; best = q
	return best
## Someone who is not from here, standing there.
static func _extra(at: Vector2, yaw: float, shirt: int, id: int) -> Classic.Unit:
	var p := Game.player
	var u := Game.classic.add_gang("civil", at.x, at.y, p.surface(at.x, at.y, p.h, 3.0), shirt, "")
	u.officer.id = id; u.officer.place(at.x, at.y, u.officer.h, yaw)
	return u
static func _v3(q: Vector2, h: float) -> Vector3: return Vector3(q.x, q.y, h)
static func _dir(a: float) -> Vector2: return Vector2.from_angle(a)

# ---------- the scenes ----------
## Dusk falls over the whole town within four bars.
static func _air(bars: int) -> Dictionary:
	return { "bars": bars, "fade": [0.8, 0.0], "far": 700.0, "clear": 4.0, "near": Vector2.ZERO,
		"begin": func() -> void:
			_clean(Vector2(-20, 40)); _sky(19.2); Game.main.film.alone = true
			Game.world.animate_to(20.7, bars * BAR + 0.5),
		"eye": func(k: float, _t: float) -> Array:
			var from := Vector3(-430, -250, 118).lerp(Vector3(-150, -60, 74), smoothstep(-0.2, 1.2, k))
			return [from, Vector3(60, 90, 0).lerp(Vector3(150, 170, 4), k), 38.0],
		"words": [[1.5, 2.5, "line", Game.tr("This is a real town.")], [4.4, 3.1, "line", Game.tr("No street was invented for this game.")]] }
## At night in the rain, a hand above the asphalt, on the line between two lanes.
static func _avenue(bars: int) -> Dictionary:
	return { "bars": bars, "near": Vector2(-178, 12),
		"begin": func() -> void: _clean(Vector2(-160, -10)); _sky(23.2, 0.7, 1.0); Game.main.film.alone = true,
		"eye": func(k: float, _t: float) -> Array:
			var l := Game.map.lane(Game.map.near_lane(-178.0, 12.0, 40.0, true))
			var u := Vector2.from_angle(l.yaw)
			var from := Vector2(l.x, l.y) + Vector2(u.y, -u.x) * 1.75 + u * (4.0 * k)
			return [_v3(from, l.h + 0.55), _v3(from - u * 24.0 - Vector2(u.y, -u.x) * 1.0, l.h + 1.7), 36.0] }
## Someone comes up the street under the signs.
static func _walker(bars: int) -> Dictionary:
	var a := 3.93
	var from := Vector2(-276, -220)
	return { "bars": bars, "near": from, "lamp": 1.6,
		"begin": func() -> void: _clean(from, a); _sky(23.4, 0.55, 1.0); Rhythm.forced = 0.6,
		"each": func(dt: float, _t: float) -> void:
			var p := Game.player
			for c: CarBody in Game.traffic.vehicles_near(p.x, p.y, 24.0): Game.traffic.remove_vehicle(c)
			p.x += cos(a) * 1.7 * dt; p.y += sin(a) * 1.7 * dt; p.yaw = a
			p.h = p.surface(p.x, p.y, p.h)
			p.ped.place(p.x, p.y, p.h, a); p.ped.state = 0; p.ped.pace = 0.0; p.ped.gait += 1.7 * dt * 4.6,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			var d := _dir(a + 0.28) * lerpf(5.4, 3.4, k)
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 0.75), Vector3(p.x, p.y, p.h + 1.25), 40.0],
		"words": [[0.3, 3.2, "line", Game.tr("You are what is wrong with it.")]] }

## The whole chase is one drive over the avenue, seen from three sides.
static func _chase(dt: float) -> void:
	var p := Game.player
	_s += _v * dt
	if p.car: _rail.put(p.car, _s, _v, sin(_s * 0.045) * 1.1, cos(_s * 0.045) * 0.05)
	for i in _cops.size():
		var c := _cops[i].car
		_rail.put(c, _s - 11.0 - i * 8.5 + sin(_s * 0.03 + i) * 1.6, _v, sin(_s * 0.05 + i * 2.1) * 1.3)
		_cops[i].driver.x = c.x; _cops[i].driver.y = c.y; _cops[i].driver.h = c.h; _cops[i].driver.yaw = c.yaw
	_rail.sweep(_s + 20.0, _s + 60.0)
	var h := Game.helis.hunter
	if h:
		var q := _rail.at(_s + 2.0, 8.0 + 2.0 * sin(_s * 0.02))
		h.car.place(q.x, q.y, p.h + 15.0, _rail.yaw(_s) - 0.25, 0.0); h.v = _dir(_rail.yaw(_s)) * _v; h.car.v = _v; h.saw = true; h.last = Vector2(p.x, p.y); h.light = Vector3(p.x, p.y, p.h); h.cool = 9.0
		Helis.lean(h.car, h.v, dt)
	Game.classic.health = 100.0; Game.classic.heat = 4.0; Game.classic.seen = 0.0
static func _chase_begin() -> void:
	_rail = Cinema.Rail.new(Game.map.street_route(-420.0, -330.0, 330.0, 470.0))
	_s = 60.0; _v = 21.0
	var q := _rail.at(_s)
	_clean(q, _rail.yaw(_s)); _sky(23.4, 0.45, 1.0)
	Rhythm.forced = 0.5
	_hero(q, _rail.yaw(_s))
	for i in 3: var at := _rail.at(_s - 11.0 - i * 8.5); _cop(at, _rail.yaw(_s))
	_rail.sweep(0.0, 200.0)
	Game.main.film.keys.up = true
	Game.helis._send()
	_chase(0.0)
static func _chase_front(bars: int) -> Dictionary:
	return { "bars": bars, "begin": _chase_begin, "each": func(dt: float, _t: float) -> void: _chase(dt), "shake": 1.0,
		"eye": func(k: float, _t: float) -> Array:
			var from := _rail.at(_s + lerpf(8.5, 6.5, k), lerpf(-1.6, 1.4, k))
			return [_v3(from, Game.player.h + 0.7), _v3(_rail.at(_s - 5.0), Game.player.h + 1.0), 44.0] }
static func _chase_kerb(bars: int) -> Dictionary:
	var spot := [0.0]
	return { "bars": bars, "begin": func() -> void: spot[0] = _s + 42.0,
		"each": func(dt: float, _t: float) -> void: _chase(dt),
		"eye": func(_k: float, _t: float) -> Array:
			var from := _rail.at(spot[0], -4.4)
			var p := Game.player
			var to := Vector2(p.x, p.y).lerp(Vector2(_cops[1].car.x, _cops[1].car.y), 0.35 + 0.4 * smoothstep(spot[0] - 6.0, spot[0] + 14.0, _s))
			return [_v3(from, Game.player.surface(from.x, from.y, p.h) + 0.6), _v3(to, p.h + 0.9), lerpf(30.0, 46.0, smoothstep(spot[0] - 40.0, spot[0], _s))] }
static func _chase_air(bars: int) -> Dictionary:
	return { "bars": bars, "each": func(dt: float, _t: float) -> void: _chase(dt), "far": 220.0,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			return [_v3(_rail.at(_s - lerpf(34.0, 28.0, k), 2.0), p.h + lerpf(34.0, 29.0, k)), _v3(_rail.at(_s + 9.0, 2.0), p.h + 3.0), 46.0] }

## The song holds its breath, and so does the car.
static func _jump(bars: int) -> Dictionary:
	var ramp := [{}]
	var slow := [false]
	return { "bars": bars,
		"begin": func() -> void:
			var q: Dictionary = Game.stunts.ramps[2]
			ramp[0] = q
			var at := Vector2(q.x, q.y) - _dir(q.yaw) * 15.0
			_clean(at, q.yaw); _sky(19.7, 0.0, 0.25); _hero(at, q.yaw)
			Game.player.vx = cos(q.yaw) * 21.0; Game.player.vy = sin(q.yaw) * 21.0
			for c: CarBody in Game.traffic.vehicles_near(q.x, q.y, 60.0): Game.traffic.remove_vehicle(c)
			for i in 2: _cop(at - _dir(q.yaw) * (12.0 + i * 8.0), q.yaw)
			Game.main.film.keys.up = true,
		"each": func(dt: float, t: float) -> void:
			var q: Dictionary = ramp[0]
			var p := Game.player
			# At full speed up to the edge, then time stretches.
			slow[0] = slow[0] or t > 0.3 and p.h - p.surface(p.x, p.y, q.h - 1.0, 0.5) > 0.9 or (Vector2(p.x, p.y) - Vector2(q.x, q.y)).dot(_dir(q.yaw)) > 4.0
			Game.main.film.pace = 0.24 if slow[0] else 1.0
			for i in _cops.size():
				var c := _cops[i].car
				var d := minf(18.0, maxf(0.0, (Vector2(q.x, q.y) - Vector2(c.x, c.y)).dot(_dir(q.yaw)) - 6.0))
				c.place(c.x + cos(q.yaw) * d * dt, c.y + sin(q.yaw) * d * dt, c.h, q.yaw); c.v = d
			p.car.hp = 9999.0; Game.classic.health = 100.0,
		"eye": func(k: float, _t: float) -> Array:
			var q: Dictionary = ramp[0]
			var p := Game.player
			var u := _dir(q.yaw)
			var from := Vector2(q.x, q.y) + u * lerpf(15.0, 19.0, k) - Vector2(u.y, -u.x) * 6.5
			return [_v3(from, Game.player.surface(from.x, from.y, q.h) + 0.7), Vector3(p.x, p.y, p.h + 0.8), 46.0],
		"words": [[1.2, 3.9, "line", Game.tr("Drive carefully.")]] }
## The drop. On the first, second and third beat, and once more.
static func _bang(bars: int) -> Dictionary:
	var row: Array[CarBody] = []
	var gone := [0]
	return { "bars": bars, "shake": 2.0,
		"begin": func() -> void:
			var l := Game.map.lane(Game.map.near_lane(-150.0, 60.0, 40.0, true))
			var u := _dir(l.yaw)
			var at := Vector2(l.x, l.y)
			_clean(at + u * 24.0, l.yaw); _sky(23.0, 0.0, 0.8)
			Rhythm.forced = 0.4; Game.main.film.alone = true
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 40.0): Game.traffic.remove_vehicle(c)
			for i in 4:
				var q := at - u * (i * 6.2) + Vector2(u.y, -u.x) * (0.5 if i % 2 else -0.6)
				var c := Game.new_car(["car", "van", "car", "car"][i], q.x, q.y, Game.player.surface(q.x, q.y, l.h, 3.0), l.yaw + 0.12 * (i - 1), Game.CAR_COLORS[i * 2 + 1], -300 - i)
				Game.parked.add(c); _props.append(c); row.append(c),
		"each": func(_dt: float, t: float) -> void:
			while gone[0] < 4 and t >= [0.0, 1.0, 2.0, 4.0][gone[0]] * BEAT: Game.classic._wreck(row[3 - gone[0]]); gone[0] += 1
			Game.classic.heat = 0.0; Game.classic.police.clear(),
		"eye": func(k: float, _t: float) -> Array:
			if row.is_empty(): return [Vector3.UP, Vector3.ZERO]
			var c := row[0]
			var u := _dir(c.yaw - 0.12 * -1.0)
			var from := Vector2(c.x, c.y) + u * lerpf(10.0, 12.5, k) + Vector2(u.y, -u.x) * 2.4
			return [_v3(from, c.h + 0.8), _v3(Vector2(c.x, c.y) - u * 7.0, c.h + 1.9), 48.0],
		"words": [[0.9, 2.6, "line", Game.tr("Several were damaged.")]] }
static func _shootout(bars: int) -> Dictionary:
	var at := Vector2(-285, -131)
	var a := 0.91
	var left := _dir(a + PI / 2.0)
	# First the one who fires, then, on the third beat, those who fire back.
	return { "bars": bars, "shake": 0.6, "lamp": 1.8,
		"lamp_at": func(t: float) -> Vector3:
			var q := at + _dir(a) * (2.6 if t < 2.0 * BEAT else 5.4) + left * 1.0
			return _v3(q, Game.player.h + 2.6),
		"begin": func() -> void:
			_clean(at, a); _sky(23.4, 0.4, 1.0)
			for c: CarBody in Game.traffic.vehicles_near(at.x + 12.0, at.y + 15.0, 40.0): Game.traffic.remove_vehicle(c)
			for i in 2:
				var u := _cop(at + _dir(a) * (10.5 + i * 2.0) + left * (2.4 - i * 4.8), a + 1.2 - i * 2.4)
				Game.classic._get_out(u)
				var o := u.officer
				var q := at + _dir(a) * 8.0 + left * (1.3 - i * 2.6)
				o.place(q.x, q.y, Game.player.surface(q.x, q.y, 0.0, 3.0), a + PI)
			Game.weapons.give("smg", 200); Game.weapons.current = "smg",
		"each": func(dt: float, t: float) -> void:
			var k := Game.classic
			var p := Game.player
			k.health = 100.0; k.heat = 3.0; k.seen = 0.0; p.yaw = a
			# Between the two at first, or nobody would be left standing for the second picture.
			var o: PedBody = _cops[0 if t < 3.4 * BEAT else 1].officer if _cops and t > 2.7 * BEAT else null
			k.aim = Vector2(o.x, o.y) if o else at + _dir(a) * 14.0
			for u in _cops: if u.officer: k._shoot_back(u, dt)
			# Until then every shot goes over their heads.
			var hidden: Array[PedBody] = []
			if t <= 2.7 * BEAT: for u in _cops: hidden.append(u.officer); u.officer = null
			if k.cool <= 0.0: Game.weapons.fire()
			for i in hidden.size(): _cops[i].officer = hidden[i],
		"eye": func(k: float, t: float) -> Array:
			var p := Game.player
			if t >= 2.0 * BEAT:
				var b := Vector2(p.x, p.y) - _dir(a) * lerpf(2.6, 1.9, k) - left * 0.95
				return [_v3(b, p.h + 1.75), _v3(at + _dir(a) * 8.0, p.h + 0.95), 44.0]
			var d := _dir(a + 0.62) * lerpf(4.2, 3.5, k)
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 1.15), Vector3(p.x, p.y, p.h + 1.2) + _v3(_dir(a) * 0.5, 0.0), 42.0] }
## They carry one away. The odds are the game's own (Medics.chance).
static func _medics(bars: int) -> Dictionary:
	var team: Array[Medics.Team] = []
	var set_ := [Vector2.ZERO, 0.0]
	return { "bars": bars,
		"begin": func() -> void:
			var l := Game.map.lane(Game.map.near_lane(-78.0, 270.0, 40.0, true))
			var u := _dir(l.yaw)
			var at := Vector2(l.x, l.y)
			_clean(at - u * 30.0, l.yaw); _sky(8.2); Game.main.film.alone = true
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 40.0): Game.traffic.remove_vehicle(c)
			var m := Medics.Team.new()
			var van := Game.new_car("van", at.x + u.x * 5.0, at.y + u.y * 5.0, l.h, l.yaw, 0xf4f3ee, -6900)
			van.ambulance = true; van.siren = true
			m.van = Game.medics._drives(van)
			var body := at - u * 6.5
			Game.classic.knockdown(_extra(body, l.yaw, 0x35506b, 41).officer, body.x - u.y, body.y + u.x, true, 0.3)
			Game.classic.others.erase(Game.classic.others.back())
			m.victim = Game.classic.downed.back()
			for i in 90: m.victim.ped.step_limp(0.03, Game.map, [])
			Game.medics.teams.append(m); Game.medics._arrive(m)
			body = Vector2(m.victim.ped.x, m.victim.ped.y)
			for i in 2: var q := body + Vector2(-u.y, u.x) * (0.62 - 1.24 * i); m.crew[i].officer.place(q.x, q.y, l.h, l.yaw)
			Game.medics._to(m, "help"); m.t = Medics.HELP - BAR * 0.8
			team.append(m); set_[0] = at; set_[1] = l.yaw,
		"eye": func(k: float, t: float) -> Array:
			var u := _dir(set_[1])
			var side := Vector2(u.y, -u.x)
			var at: Vector2 = set_[0]
			var h := Game.player.h
			if t < BAR: return [_v3(at - u * lerpf(10.6, 10.0, k) + side * 1.9, h + 0.8), _v3(at - u * 5.0, h + 0.9), 40.0]
			var a := team[0].crew[0].officer if team and team[0].crew else Game.player.ped
			return [_v3(at - u * 3.4 + side * lerpf(5.4, 4.6, k), h + 1.2), _v3(Vector2(a.x, a.y) - u * 0.6, h + 1.0), 42.0],
		"words": [[0.25, 3.2, "line", Game.tr("Help is on its way. One time in four.")]] }
## Behind a shop window: first the clerk, then the glass.
static func _robbery(bars: int) -> Dictionary:
	var gone := [0]
	return { "bars": bars, "far": 60.0,
		"begin": func() -> void:
			var at := Vector2(-20, 40)
			_clean(at); _sky(16.0)
			Game.holdup.luck = 0.0
			Game.indoors.enter({ "id": "film", "kind": "jewel", "word": "", "x": at.x, "y": at.y, "h": Game.player.h, "yaw": 0.6, "price": 0, "name": "" })
			Game.below._dark.color.a = 0.0
			var i := Game.indoors
			var u := _dir(i.house.inward)
			var p := Game.player
			var clerk: Vector2 = i._desk.staff
			var q: Vector2 = i._desk.serve
			p.stand(q.x, q.y, House.DEPTH, (clerk - q).angle())
			if i._clerk: i._clerk.officer.aim = 6; i._clerk.officer.state = 1; i._clerk.officer.place(clerk.x, clerk.y, House.DEPTH, (q - clerk).angle())
			Game.weapons.give("pistol", 50); Game.weapons.current = "pistol"; Game.classic.aim = clerk,
		"each": func(_dt: float, t: float) -> void:
			var i := Game.indoors
			if not i.on(): return
			Game.classic.heat = 0.0; Game.classic.police.clear()
			if i._clerk: i._clerk.officer.aim = 6
			if t < BAR: return
			# The bat, a case with every beat.
			var p := Game.player
			var l := Game.marks.cases
			Game.weapons.current = "bat"; Game.classic.aim = Vector2.INF
			var n := mini(gone[0], 2)
			var w: Marks.Ware = l[n]
			var mid: Vector2 = i.house.rooms[0].point(0.0, 0.0)
			var stand := Vector2(w.x, w.y) + (mid - Vector2(w.x, w.y)).project(_dir(i.house.inward + PI / 2.0)).normalized() * 1.15
			p.stand(stand.x, stand.y, House.DEPTH, (Vector2(w.x, w.y) - stand).angle())
			if gone[0] < 3 and t >= BAR + (gone[0] + 0.45) * BEAT: Game.weapons._move(3, 0.4); Game.marks.strike(w, 99.0); gone[0] += 1,
		"eye": func(k: float, t: float) -> Array:
			var i := Game.indoors
			var p := Game.player
			if not i.on(): return [Vector3.UP, Vector3.ZERO]
			var u := _dir(i.house.inward)
			var side := Vector2(-u.y, u.x)
			if t < BAR:
				var a := _dir(p.yaw)
				var b := Vector2(p.x, p.y) - a * lerpf(1.7, 1.4, k) + Vector2(-a.y, a.x) * 0.75
				return [_v3(b, p.h + 1.65), _v3(i._desk.staff, p.h + 1.2), 50.0]
			var w: Marks.Ware = Game.marks.cases[1]
			return [_v3(Vector2(w.x, w.y) - u * lerpf(3.4, 3.0, k) + (i.house.rooms[0].point(0.0, 0.0) - Vector2(w.x, w.y)).project(side) * 0.9, p.h + 1.5), _v3(Vector2(w.x, w.y) + u * 0.8, p.h + 0.9), 56.0],
		"words": [[0.3, 3.1, "line", Game.tr("Support your local shops.")]] }
## A train comes in. On time: it is only a game.
static func _metro(bars: int) -> Dictionary:
	var way := [Vector3.ZERO, Vector3.ZERO, Vector2.ZERO]        # the eye, the middle of the track far off, towards the platform
	return { "bars": bars, "song": 12.0 * BAR, "far": 90.0,
		"begin": func() -> void:
			var b := Game.below
			_clean(Vector2(-20, 40)); _sky(12.0); b._build()
			var best := {}
			for s in b.metro.stations: for pad: Dictionary in s.platforms: if best.is_empty() or pad.len > best.pad.len: best = { "pad": pad, "z": s.z }
			var at: Vector2 = best.pad.at
			Game.player.stand(at.x, at.y, best.z, 0.0)
			b._show(true); b._dark.color.a = 0.0; b._start()
			var goal := INF
			for s in b._stops: if goal == INF or Vector2(b._at(s).x, b._at(s).y).distance_to(at) < Vector2(b._at(goal).x, b._at(goal).y).distance_to(at): goal = s
			b._stops = [goal]; b._s = goal - 34.0
			var nose := b._at(goal - 9.0)
			var back := b._at(goal - 40.0)
			var u := Vector2(nose.x - back.x, nose.y - back.y).normalized()
			var side := Vector2(-u.y, u.x)
			if side.dot(at - Vector2(nose.x, nose.y)) < 0.0: side = -side
			var z := Game.map.height(nose.x + side.x * 2.6, nose.y + side.y * 2.6, best.z + 1.0, 1.5)
			if is_nan(z): z = best.z
			way[0] = Vector3(nose.x + side.x * 2.5, nose.y + side.y * 2.5, z + 1.25)
			way[1] = Vector3(back.x, back.y, z + 1.5); way[2] = side
			var q := Vector2(nose.x, nose.y) - u * 5.0 + side * 3.3
			Game.player.stand(q.x, q.y, z, (-side - u * 0.5).angle()),
		"eye": func(k: float, _t: float) -> Array:
			var e: Vector3 = way[0]
			var to: Vector3 = way[1]
			return [e + _v3(way[2] * lerpf(0.0, 0.5, k), lerpf(0.0, 0.15, k)), to, 50.0],
		"words": [[0.3, 3.1, "line", Game.tr("Public transport works. It is a game.")]] }
## The song holds its breath a second time. So do six people.
static func _flight(bars: int) -> Dictionary:
	var at := _square(20.0)
	var a := 0.75
	var side := _dir(a + PI / 2.0)
	var hit := [-1.0]
	return { "bars": bars, "shake": 0.4,
		"begin": func() -> void:
			_clean(at - _dir(a) * 14.0, a); _sky(18.6)
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 30.0): Game.traffic.remove_vehicle(c)
			for i in 7:
				var q := at + _dir(i * TAU / 7.0) * (1.3 + 0.8 * (i % 2))
				_extra(q, (at - q).angle(), [0x2f6d8c, 0x9c3b2e, 0x5b7a3a, 0xc9a13a][i % 4], 60 + i * 3)
			Game.weapons.give("rocket", 2); Game.weapons.current = "rocket"; Game.classic.aim = at,
		"each": func(_dt: float, t: float) -> void:
			var k := Game.classic
			k.heat = 0.0; k.police.clear(); k.health = 100.0
			Game.player.yaw = a
			if hit[0] == -1.0 and t > BEAT: hit[0] = -2.0; Game.weapons.fire()
			if hit[0] == -2.0 and k.shells.is_empty(): hit[0] = t
			Game.main.film.pace = 1.0 if hit[0] < 0.0 else 0.2,
		"eye": func(k: float, _t: float) -> Array:
			var from := at + _dir(a) * lerpf(9.0, 10.6, k) + side * lerpf(5.0, 3.4, k)
			return [_v3(from, Game.player.h + 0.7), _v3(at - _dir(a) * 1.0, Game.player.h + lerpf(1.1, 2.9, smoothstep(0.1, 0.6, k))), lerpf(52.0, 66.0, smoothstep(0.15, 0.7, k))],
		"words": [[2.0, 3.3, "line", Game.tr("Everybody falls differently.")]] }
## The second drop.
static func _tank(bars: int) -> Dictionary:
	var row: Array[CarBody] = []
	var shots_ := [0]
	return { "bars": bars, "shake": 2.0, "lamp": 5.0,
		"lamp_at": func(_t: float) -> Vector3: return _v3(Vector2(Game.player.x, Game.player.y) + _dir(Game.player.yaw + 0.5) * 7.0, Game.player.h + 3.2),
		"begin": func() -> void:
			var l := Game.map.lane(Game.map.near_lane(-150.0, 60.0, 40.0, true))
			var u := _dir(l.yaw)
			var at := Vector2(l.x, l.y)
			_clean(at - u * 30.0, l.yaw); _sky(12.5)
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 60.0): Game.traffic.remove_vehicle(c)
			_hero(at - u * 30.0, l.yaw, "tank", 0x66744a)
			Game.player.vx = u.x * 8.0; Game.player.vy = u.y * 8.0
			for i in 5:
				var q := at + u * (i * 6.4 - 12.0 if i < 4 else 34.0) + Vector2(u.y, -u.x) * (1.1 if i % 2 else -0.9)
				var c := Game.new_car(["car", "car", "van", "car", "car"][i], q.x, q.y, Game.player.surface(q.x, q.y, l.h, 3.0), l.yaw + 0.5 * (i % 3 - 1), Game.CAR_COLORS[i * 2], -320 - i)
				Game.parked.add(c); _props.append(c); row.append(c)
			Game.main.film.keys.up = true,
		"each": func(_dt: float, t: float) -> void:
			var k := Game.classic
			k.heat = 0.0; k.police.clear(); k.health = 100.0
			for o: CarBody in Game.traffic.vehicles_near(Game.player.x, Game.player.y, 75.0): Game.traffic.remove_vehicle(o)
			var c := row[4]
			k.aim = Vector2(c.x, c.y)
			if Game.player.car: Game.player.car.hp = 9999.0
			while shots_[0] < 2 and t >= [0.0, 9.6][shots_[0]] * BEAT + 0.02:
				k.cool = 0.0
				k._cannon(); shots_[0] += 1
				# The first one is for the ears: its smoke would hide all that follows.
				if shots_[0] == 1: k.shells.back().mesh.queue_free(); k.shells.pop_back(),
		"eye": func(k: float, t: float) -> Array:
			var p := Game.player
			var u := _dir(p.yaw)
			var side := Vector2(u.y, -u.x)
			if t < BAR: return [_v3(Vector2(p.x, p.y) + u * lerpf(9.5, 8.0, k * 3.0) + side * 3.4, p.h + 0.9), _v3(Vector2(p.x, p.y) + u * 1.0, p.h + 1.7), 46.0]
			# Over its shoulder, at what stands in the way.
			return [_v3(Vector2(p.x, p.y) - u * lerpf(8.0, 9.5, k) + side * lerpf(5.6, 4.6, k), p.h + 3.9), _v3(Vector2(p.x, p.y) + u * 9.0, p.h + 0.9), 50.0],
		"words": [[1.0, 3.4, "line", Game.tr("Parking is no longer a problem.")]] }
static func _boat(bars: int) -> Dictionary:
	return { "bars": bars,
		"begin": func() -> void:
			_clean(Vector2(352, 120)); _sky(19.9)
			for i in Game.parked.size():
				var c := Game.parked.at(i)
				if c.type == "speedboat" and c.x > 300.0: Game.parked.erase(c); Game.player.enter(c); break
			var p := Game.player
			if p.car: p.x = 351.0; p.y = 112.0; p.yaw = 1.05; p.vx = cos(p.yaw) * 15.0; p.vy = sin(p.yaw) * 15.0; p.car.place(p.x, p.y, p.h, p.yaw)
			Game.main.film.keys.up = true,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			var d := _dir(p.yaw + 0.55 + 0.3 * k) * 8.0
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 1.5), Vector3(p.x, p.y, p.h + 0.7), 44.0] }
static func _bike(bars: int) -> Dictionary:
	return { "bars": bars,
		"begin": func() -> void:
			_rail = Cinema.Rail.new(Game.map.street_route(-91.0, 170.0, 5.0, 545.0))
			_s = 30.0; _v = 17.0
			_clean(_rail.at(_s), _rail.yaw(_s)); _sky(12.5, 0.0, 0.0, 0.7, 1.0, 0.1)
			_hero(_rail.at(_s), _rail.yaw(_s), "motorcycle", 0x1d1f22)
			_rail.sweep(20.0, 120.0, 2.4); Game.main.film.keys.up = true,
		"each": func(dt: float, _t: float) -> void: _s += _v * dt; _rail.put(Game.player.car, _s, _v, sin(_s * 0.12) * 0.7),
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			return [_v3(_rail.at(_s + lerpf(6.0, 4.0, k), lerpf(-1.9, -1.5, k)), p.h + 0.7), _v3(_rail.at(_s), p.h + 0.9), 46.0] }
## The other side of the law, with paperwork.
static func _stop(bars: int) -> Dictionary:
	var who: Array[CarBody] = []
	return { "bars": bars,
		"begin": func() -> void:
			var l := Game.map.lane(Game.map.near_lane(-78.0, 270.0, 40.0, true))
			var u := _dir(l.yaw)
			var at := Vector2(l.x, l.y) 
			var left := Vector2(-u.y, u.x)
			_clean(at + left * 1.9, l.yaw - PI / 2.0); _sky(9.0)
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 26.0): Game.traffic.remove_vehicle(c)
			var c := Game.new_car("car", at.x, at.y, Game.player.h, l.yaw, 0xc88a2a, 21)
			c.rider = 2; Game.parked.add(c); who.append(c)
			_cop(at - u * 9.0, l.yaw)
			Game.places.wear(0x22345e),
		"eye": func(k: float, _t: float) -> Array:
			var c := who[0] if who else CarBody.new()
			var u := _dir(c.yaw)
			var from := Vector2(c.x, c.y) + u * lerpf(6.6, 5.6, k) + Vector2(-u.y, u.x) * 3.0
			return [_v3(from, c.h + 1.35), _v3(Vector2(c.x, c.y) - u * 1.5 + Vector2(-u.y, u.x) * 1.0, c.h + 1.05), 40.0],
		"words": [[0.12, 1.7, "line", Game.tr("Or join the police.")]] }
static func _sleigh(bars: int) -> Dictionary:
	var a := 0.7
	return { "bars": bars, "far": 420.0,
		"begin": func() -> void:
			_clean(Vector2(-60, -20), a); _sky(17.6, 0.0, 0.0, 0.8, 1.0, 0.05)
			Game.world.doy = 358; Game.world.set_xmas(true); Game.world.set_hour(17.2)
			var c := Game.helis.spawn(-60.0, -20.0, 40.0, a, 0xb01414)
			Magic.dress(c); Game.parked.erase(c); c.lights_off = false; Game.player.enter(c); Game.player.aloft = true; Game.player.spool = 1.0,
		"each": func(_dt: float, t: float) -> void:
			var p := Game.player
			var q := Vector2(-60, -20) + _dir(a) * t * 19.0
			p.x = q.x; p.y = q.y; p.h = 40.0 + sin(t * 2.0) * 0.8; p.yaw = a; p.vx = cos(a) * 19.0; p.vy = sin(a) * 19.0
			p.car.place(p.x, p.y, p.h, a, 0.06); p.car.v = 19.0,
		"eye": func(k: float, _t: float) -> Array:
			var p := Game.player
			var d := _dir(a + 0.55 + 0.2 * k) * 15.0
			return [Vector3(p.x + d.x, p.y + d.y, p.h + 6.0), Vector3(p.x, p.y, p.h - 0.5), 44.0],
		"words": [[0.12, 1.7, "line", Game.tr("Christmas is covered.")]] }
## A level street with signs on both sides. Everything stands on the ground that is there, whatever it is.
static func _end(bars: int) -> Dictionary:
	var at := Vector2(-108, -531)
	var a := PI / 4.0
	var left := _dir(a + PI / 2.0)
	return { "bars": bars, "more": 1.5, "fade": [0.0, 1.4], "near": at,
		"begin": func() -> void:
			Game.world.set_xmas(false); Game.world.doy = 171
			_clean(at + _dir(a) * 1.5, a); _sky(23.5, 0.8, 1.0)
			_cop(at - _dir(a) * 4.0 + left * 2.9, a + 0.55),
		"each": func(_dt: float, _t: float) -> void:
			for c: CarBody in Game.traffic.vehicles_near(at.x, at.y, 24.0): Game.traffic.remove_vehicle(c),
		"eye": func(k: float, _t: float) -> Array:
			var e := smoothstep(-0.1, 1.1, k)
			var h := Game.player.h
			return [_v3(at + _dir(a) * lerpf(8.0, 11.0, e) + left, h + lerpf(1.3, 3.6, e)), _v3(at - _dir(a) * 10.0, h + lerpf(2.6, 3.4, e)), 42.0],
		"words": [[0.5, 6.4, "logo", "FELONY ATLAS", Game.tr("Any town on the map. Yours, for example.")], [2.2, 4.6, "print", "MACOS  ·  WINDOWS  ·  LINUX  ·  ANDROID        MAP DATA © OPENSTREETMAP CONTRIBUTORS"]] }
