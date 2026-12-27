class_name Benchmark
extends RefCounted
## Measures the game with itself: five views of the Stuttgart that comes with it, always the same ones,
## played like a film. Three things come of it:
##   run    how fast it is with the settings as they are, kept in user://benchmarks/
##   tune   the best settings for this machine: a guess from the hardware (Hardware), then measured
##   costs  what every single setting costs here, for developers
## From the menu, or `-- benchmark[=tune|costs] [preset=high] [out=file.json]`.

const DIR := "user://benchmarks/"
const CHOSEN := { "event": "none", "day_minutes": 24, "real_time": false, "time": "day", "weather": "clear", "classic": true, "blood": false, "size": 100, "radio": false, "fuel": false, "camera": "above", "interiors": true }
const SECS := 8.0                  # of a view in a run
const SCENES: Array[String] = ["FROM ABOVE", "DOWN THE STREET", "NIGHT AND RAIN", "OVER THE ROOFS", "EXPLOSIONS"]
const SHORT := 3.0                 # ... in a search
const HARD: Array[int] = [1, 2]    # what settings are judged by
## What a setting is set to when it should cost less, dearest looks last. In this order they are tried
## one by one when a whole preset is too much.
const LESS := { "shadows": false, "contact": false, "mirrors": false, "cloud_shadows": false, "lighting": "near", "msaa": 0, "view": 50, "objects": 50, "detail": "low", "shadow_size": 2048, "traffic_shadows": false, "glow": false, "scale3d": 75, "textures": "plain", "outline": false, "traffic_radius": 150 }
const NAMES := { "shadows": "SHADOWS", "traffic_shadows": "SHADOWS OF TRAFFIC", "mirrors": "REFLECTIONS", "contact": "SOFT CORNERS", "cloud_shadows": "CLOUD SHADOWS", "glow": "GLOW", "textures": "TEXTURES", "lighting": "LAMPS", "msaa": "ANTIALIASING", "scale3d": "RESOLUTION",
	"view": "DRAW DISTANCE", "objects": "TRAFFIC AND THINGS", "detail": "LEVEL OF DETAIL", "shadow_size": "SHADOW DETAIL", "outline": "OUTLINES", "traffic_radius": "TRAFFIC", "fps": "FRAME LIMIT" }
## Below the lowest preset.
const LAST: Array[Dictionary] = [{ "scale3d": 60, "view": 35 }, { "scale3d": 50, "view": 25, "objects": 30, "traffic_radius": 150 }]

static var on := false
static var last := {}              # the result the menu shows
static var _scene := 0
static var _t := 0.0               # where in the turn, 0 to SECS
static var _pace := 1.0            # how fast: every measurement sees the whole circle
static var _warm := false          # not measured yet
static var _wrecks: Array[CarBody] = []

static func map() -> String:
	var big := "" if Settings.light else MapPackage.find("stuttgart")
	return big if big else MapPackage.find("stuttgart-small")
static func possible() -> bool: return map() != ""

## mode: run, tune or costs. The result is also in `last`; empty when someone stopped it. Afterwards
## the title screen is there again and the settings are what they were.
static func start(mode: String) -> Dictionary:
	last = {}
	var g: Node = Game.main
	var state: Dictionary = await Showreel.open(map(), CHOSEN)
	on = true
	Prof.refresh()
	var out := {}
	if state.ok:
		var shot := { "secs": 1e6, "words": [], "eye": func(_k: float, _t2: float) -> Array: return _eye(), "each": func(dt: float, _t2: float) -> void: _t += dt * _pace; _act(), "far": 260.0 }
		var film: Cinema = g.film
		film.title = true
		var list: Array[Dictionary] = [shot]
		film.play(list)
		# Free of the screen's rhythm, as far as the system lets go of it.
		Settings.put("vsync", false); Settings.put("fps", 0); Settings.put("perf", state.was.perf)
		match mode:
			"tune": out = await _tuning(shot, state.was)
			"costs": out = await _costs(shot)
			_: out = await _running(shot)
		if not Cinema.on: out = {}
		film.stop(); film.title = false
	on = false
	_clear()
	Showreel.close(state)
	Prof.refresh()
	if out:
		out.mode = mode
		if mode == "run": _compare(out); _keep(out)
	last = out
	return out

# ---------- the views ----------
static func _go(i: int, shot: Dictionary, text: String) -> void:
	_clear()
	_scene = i; _t = 0.0
	seed(7 + i)
	var at := _place()
	Showreel._clean(at)
	Game.main.film.alone = i != 4
	Showreel._sky([12.0, 19.0, 23.0, 10.0, 17.0][i], 0.7 if i == 2 else 0.0, 1.0 if i == 2 else 0.0)
	shot.far = [90.0, 260.0, 260.0, 420.0, 170.0][i]
	shot.words = [[-1.0, 1e9, "print", text + "   ·   " + (Lang.t("The back button stops it") if Settings.touch else Lang.t("Escape stops it"))]]
static func _place() -> Vector2:
	var l := Game.map.lane(Game.map.near_lane(-150.0, 60.0, 60.0, true))
	return Vector2(l.x, l.y) if l else Vector2.ZERO
static func _clear() -> void:
	for c in _wrecks: Game.parked.erase(c)
	_wrecks.clear()
	if Game.fx: Game.fx.clear()
## Round once, so that every direction counts.
static func _eye() -> Array:
	var p := Game.player
	var a := _t / SECS * TAU
	var mid := Vector3(p.x, p.y, p.h + 1.5)
	var out := Vector3(cos(a), sin(a), 0.0)
	match _scene:
		0: return [mid + Vector3(cos(a) * 20.0, sin(a) * 20.0 - 3.0, 38.0), mid + Vector3(cos(a) * 20.0, sin(a) * 20.0, 0.0), 42.0]
		1: return [_free(mid, mid - out * 13.0 + Vector3(0, 0, 8.0)), mid + out * 12.0, 48.0]
		2: return [_free(mid, mid - out * 7.0 + Vector3(0, 0, 1.2)), mid + out * 10.0, 48.0]
		3: return [mid + Vector3(0, 0, 62.0) - out * 20.0, mid + Vector3(0, 0, 30.0) + out * 90.0, 50.0]
	return [_free(mid, mid - out * 12.0 + Vector3(0, 0, 4.0)), mid, 48.0]
## Not inside a house.
static func _free(mid: Vector3, to: Vector3) -> Vector3: return mid.lerp(to, clampf(Cinema.open_part(mid, to) - 0.08, 0.2, 1.0))
## The last view: cars that blow up one after the other, and people who fall.
static func _act() -> void:
	var k := Game.classic
	k.heat = 0.0; k.police.clear(); k.health = 100.0
	if _scene != 4: return
	var p := Game.player
	if _wrecks.size() < (1 if _warm else 8) and _t > _wrecks.size() * 1.0:
		var i := _wrecks.size()
		var q := Vector2(p.x, p.y) + Vector2.from_angle(i * 2.4) * (4.0 + i * 0.4)
		var c := Game.new_car("car", q.x, q.y, p.surface(q.x, q.y, p.h, 3.0), i * 0.8, Game.CAR_COLORS[i % Game.CAR_COLORS.size()], -700 - i)
		Game.parked.add(c); _wrecks.append(c)
		for j in 2:
			var u := k.add_gang("civil", q.x + 2.2 * cos(j * PI), q.y + 2.2, c.h, 0x35506b, "")
			k.others.erase(u); k.knockdown(u.officer, q.x, q.y, true, 1.4)
		k._wreck(c)

# ---------- measuring ----------
static func _frame() -> void: await Game.main.get_tree().process_frame
## Until every street around is there, every shader is made and the last change has gone through, while
## the camera turns once. No longer than 20 s.
static func _settle(secs: float) -> void:
	_warm = true; _pace = SECS / secs
	var w := Game.world
	var end := Time.get_ticks_msec() + 20000
	var calm := 0
	var made := -1
	while Cinema.on and calm < 12 and Time.get_ticks_msec() < end:
		var had := w.tiles_here()
		await _frame()
		var now := Prof.pipelines()
		calm = calm + 1 if w._loads.is_empty() and w.tiles_here() == had and made == now else 0
		made = now
	var till := Time.get_ticks_msec() + int(secs * 1000.0)
	while Cinema.on and Time.get_ticks_msec() < till: await _frame()
	_warm = false; _pace = 1.0
static func _measure(secs: float) -> Dictionary:
	_pace = SECS / secs
	var l: Array[Dictionary] = []
	var began := Time.get_ticks_usec()
	var was := began
	var draws := 0.0
	var tris := 0.0
	while Cinema.on and (was - began) / 1e6 < secs or l.size() < 5 and Cinema.on:
		await _frame()
		var now := Time.get_ticks_usec()
		l.append({ "ms": (now - was) / 1000.0, "script": Prof.script_ms, "draw": Prof.draw_ms(), "gpu": Prof.gpu_ms() })
		was = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	if l.is_empty(): return {}
	var out := Prof.stats(l)
	out.calls = draws / l.size(); out.triangles = tris / l.size()
	return out
## What a frame would take if the screen did not hold it back. refresh: pictures a second it shows.
static func load_of(m: Dictionary, refresh: float) -> float:
	if not held(m, refresh): return m.p95
	return maxf(m.gpu, m.script + m.draw) * 1.15 if m.gpu > 0.0 else m.ms
## The system insists on the screen's rhythm: frames as long as a picture stays, though the work is done sooner.
static func held(m: Dictionary, refresh: float) -> bool:
	var beat := 1000.0 / refresh
	return absf(m.mid - beat) < beat * 0.06 and maxf(m.gpu, m.script + m.draw) < beat * 0.85
static func refresh_rate() -> float:
	var r := DisplayServer.screen_get_refresh_rate()
	return r if r > 20.0 and r < 1000.0 else 60.0
## What holds the machine back.
static func brake(m: Dictionary, refresh: float) -> String:
	if held(m, refresh): return "THE SCREEN"
	if m.gpu <= 0.0: return "PROCESSOR" if m.script + m.draw > m.ms * 0.7 else "NOT KNOWN"
	return "GRAPHICS CARD" if m.gpu > m.script + m.draw else "PROCESSOR"

static func _running(shot: Dictionary) -> Dictionary:
	var out := { "points": 0, "scenes": [] }
	for i in SCENES.size():
		_go(i, shot, "%d / %d   %s" % [i + 1, SCENES.size(), Lang.t(SCENES[i])])
		await _settle(1.5)
		_t = 0.0
		var m: Dictionary = await _measure(SECS)
		if not Cinema.on: return {}
		m.name = SCENES[i]; m.brake = brake(m, refresh_rate())
		out.scenes.append(m)
	out.points = points(out.scenes)
	return out
## The geometric mean of the frame rates, times ten: twice the points, twice as fast.
static func points(scenes: Array) -> int:
	if scenes.is_empty(): return 0
	return roundi(10.0 * exp(scenes.reduce(func(s: float, m: Dictionary) -> float: return s + log(maxf(0.1, m.fps)), 0.0) / scenes.size()))

# ---------- the best settings ----------
static func _tuning(shot: Dictionary, was: Dictionary) -> Dictionary:
	var n := [0]
	var refresh := refresh_rate()
	var ask := func(v: Dictionary) -> float:
		for k: String in v: Settings.put(k, v[k])
		n[0] += 1
		var worst := 0.0
		for i in HARD:
			_go(i, shot, Lang.t("Looking for the best settings") + "   %d" % n[0])
			await _settle(0.8)
			_t = 0.0
			var m: Dictionary = await _measure(SHORT)
			if not Cinema.on: return INF
			worst = maxf(worst, load_of(m, refresh))
		return worst
	var start_ := {}
	for k: String in Graphics.PRESETS.high: start_[k] = was[k]
	var out: Dictionary = await search(ask, Hardware.guess(), minf(60.0, refresh))
	out.before = start_
	for k: String in out.values: out.before[k] = was[k]
	return out
## The best values for so many pictures a second. ask(values) says how long a frame takes with them, ms.
## Tries the preset one would expect, then its neighbours, then adds what still fits of the next one.
static func search(ask: Callable, from: String, goal: float) -> Dictionary:
	var names := Graphics.PRESETS.keys()
	var took := {}
	var fits := func(ms: float) -> bool: return ms <= 1000.0 / goal * 0.92
	var i := names.find(from)
	took[i] = await ask.call(Graphics.PRESETS[names[i]])
	while fits.call(took[i]) and i < names.size() - 1: i += 1; took[i] = await ask.call(Graphics.PRESETS[names[i]])
	while not fits.call(took[i]) and i > 0:
		i -= 1
		if not took.has(i): took[i] = await ask.call(Graphics.PRESETS[names[i]])
	if not fits.call(took[i]) and goal > 30.0:
		# Sixty are out of reach here; steady thirty look better than something in between.
		var half: float = 1000.0 / 30.0 * 0.92
		if took[0] <= half:
			goal = 30.0
			while took.has(i + 1) and took[i + 1] <= half: i += 1
			while i < names.size() - 1 and not took.has(i + 1):
				took[i + 1] = await ask.call(Graphics.PRESETS[names[i + 1]])
				if took[i + 1] > half: break
				i += 1
	var v: Dictionary = Graphics.PRESETS[names[i]].duplicate()
	var ms: float = took[i]
	if not fits.call(ms):
		goal = 30.0
		for less in LAST:
			v.merge(less, true)
			ms = await ask.call(v)
			if fits.call(ms): break
	elif i < names.size() - 1:
		# In between: one thing after the other from the next preset, kept while there is time.
		var more: Dictionary = Graphics.PRESETS[names[i + 1]]
		for k: String in LESS:
			if not more.has(k) or v[k] == more[k] or fits.call(took.get(i + 1, INF)): continue
			var tried := v.duplicate()
			tried[k] = more[k]
			var now: float = await ask.call(tried)
			if fits.call(now): v = tried; ms = now
	if goal <= 30.0: v.fps = 30        # a limit of the player's own is left alone otherwise
	return { "preset": names[i], "values": v, "goal": goal, "ms": ms }

# ---------- what costs what ----------
static func _costs(shot: Dictionary) -> Dictionary:
	var list := []
	var refresh := refresh_rate()
	var n := 0
	var ask := func(text: String) -> float:
		var sum := 0.0
		for i in HARD:
			_go(i, shot, text)
			await _settle(0.8)
			_t = 0.0
			var m: Dictionary = await _measure(SHORT)
			if not Cinema.on: return 0.0
			sum += (maxf(m.gpu, m.script + m.draw) if held(m, refresh) else float(m.mid)) / HARD.size()
		return sum
	var base: float = await ask.call(Lang.t("As it is"))
	for k: String in LESS:
		n += 1
		var now: Variant = Settings.get_value(k)
		if now == LESS[k] or not Cinema.on or (now is int and LESS[k] is int and now < LESS[k] and not (k == "traffic_radius" and now == 0)): continue
		if k in ["mirrors", "contact", "lighting"] and RenderingServer.get_current_rendering_method() != "forward_plus": continue
		Settings.put(k, LESS[k])
		var ms: float = await ask.call("%d / %d   %s" % [n, LESS.size(), Lang.t(NAMES[k])])
		Settings.put(k, now)
		list.append({ "key": k, "ms": ms })
	# The machine may have grown warm meanwhile: measured from the middle of before and after.
	var after: float = await ask.call(Lang.t("As it is"))
	if not Cinema.on: return {}
	var mid := (base + after) / 2.0
	for q: Dictionary in list: q.saves = mid - q.ms
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saves > b.saves)
	return { "ms": mid, "drift": absf(after - base), "costs": list }

# ---------- kept ----------
static func _keep(out: Dictionary) -> void:
	out.date = Prof.stamp()
	out.system = Hardware.facts()
	out.preset = Graphics.preset()
	out.map = map().get_file()
	out.settings = {}
	for k: String in Graphics.PRESETS.high.keys() + ["outline", "traffic_radius"]: out.settings[k] = Settings.get_value(k)
	var s: Vector2 = Vector2(Game.main.get_window().size) * out.settings.scale3d / 100.0
	out.pixels = [roundi(s.x), roundi(s.y)]
	DirAccess.make_dir_recursive_absolute(DIR)
	out.file = DIR + "benchmark-%s.json" % out.date
	var f := FileAccess.open(out.file, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(out, "\t"))
## The points of the last time with it.
static func _compare(out: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(DIR): return
	var l := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.begins_with("benchmark-") and n.ends_with(".json"))
	if l.is_empty(): return
	l.sort()
	var was: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + l[-1]))
	if was is Dictionary and was.has("points") and was.points > 0: out.before = int(was.points); out.before_preset = str(was.get("preset", ""))
