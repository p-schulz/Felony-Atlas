class_name SaveGame
## Worlds that last. A world is a city, a seed and everything that has happened there; it saves
## itself, but a story is saved by its player only, in a safe house (by_hand). A file in user://worlds/ holds two values: what the menu shows (the head) and the
## state. Of the city only the differences are kept: parked cars that were moved, wrecked or
## taken, posts that were run over, finds picked up. The simulated traffic is not kept; it
## starts anew around the player.

const FORMAT := 1
const OLD_STORY := "user://story.cfg"   # the progress from before there were worlds
const CAR: Array[String] = ["type", "x", "y", "h", "yaw", "pitch", "color", "L", "W", "H", "hp", "wreck", "burn", "police", "ambulance", "service", "flat", "loose", "starter", "used", "turret_yaw", "where", "dents", "glass", "torn"]
const SIZED: Array[String] = ["L", "W", "H"]

static var dir := "user://worlds/"
var head := {}                     # id, name, map, place, half, seed, ...; empty: a game that is not kept
var poles: Array[Vector2] = []     # run over
var seed_ := 0                     # of this city, kept or not
var due := false                   # save at the next chance
var _origin: Array[Array] = []     # [car, x, y, yaw] as the map has them

# ---------- files ----------
static func _read(id: String, all: bool) -> Array:
	for file: String in [dir + id + ".world", dir + id + ".bak"]:
		if not FileAccess.file_exists(file): continue
		var f := FileAccess.open_compressed(file, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f == null: continue
		var h: Variant = f.get_var()       # plain values only, never objects
		if not h is Dictionary or h.get("format") != FORMAT: continue
		h.id = id
		if not all: return [h]
		var s: Variant = f.get_var()
		if s is Dictionary: return [h, s]
	return []
static func _write(h: Dictionary, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var file: String = dir + h.id + ".world"
	var f := FileAccess.open_compressed(file + ".part", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: return false
	var fine := f.store_var(h) and f.store_var(state)
	f.close()
	if not fine: DirAccess.remove_absolute(file + ".part"); return false
	# The last good one stays until the new one is complete.
	if FileAccess.file_exists(file): DirAccess.rename_absolute(file, dir + h.id + ".bak")
	return DirAccess.rename_absolute(file + ".part", file) == OK
## The heads of all worlds, the last played first.
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(dir): return out
	var ids := {}
	for f in DirAccess.get_files_at(dir): if f.get_extension() in ["world", "bak"]: ids[f.get_basename()] = true
	for id: String in ids:
		var q := _read(id, false)
		if q: out.append(q[0])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.played > b.played)
	return out
## [head, state], or empty.
static func read(id: String) -> Array: return _read(id, true)
static func _new_id(name: String) -> String:
	var base := RegEx.create_from_string("[^a-z0-9]+").sub(name.to_lower(), "-", true).trim_prefix("-").trim_suffix("-").left(32)
	if base == "": base = "world"
	var id := base
	var n := 2
	while FileAccess.file_exists(dir + id + ".world") or FileAccess.file_exists(dir + id + ".bak"): id = "%s-%d" % [base, n]; n += 1
	return id
## seed_text: empty for a random one, a number, or any words. Returns the id, or "".
## mode: see Game.mode.
static func create(name: String, map: Dictionary, seed_text := "", home := [], mode := "") -> String:
	var s := seed_text.strip_edges()
	var seed_ := absi(int(s) if s.is_valid_int() else (hash(s) if s else randi())) % 0x7fffffff
	var h := { "format": FORMAT, "id": _new_id(name), "name": name.strip_edges(), "map": map.id, "place": map.title, "half": map.half, "seed": maxi(1, seed_), "created": Time.get_unix_time_from_system(), "played": Time.get_unix_time_from_system(),
		"secs": 0.0, "day": 1, "money": 0, "missions": 0, "picture": PackedByteArray() }
	if map.get("era", Era.TODAY): h.era = map.era
	if home: h.home = home
	if mode: h.mode = mode
	var state := {}
	# The first world takes over the story as far as it was told.
	var cfg := ConfigFile.new()
	var old := mode not in ["learn", "free"] and not Settings.volatile and list().is_empty() and cfg.load(OLD_STORY) == OK
	if old: state.story = { "done": cfg.get_value("story", "done", []), "rep": cfg.get_value("story", "rep", {}) }
	if not _write(h, state): return ""
	if old: DirAccess.rename_absolute(OLD_STORY, OLD_STORY + ".old")
	return h.id
static func rename(id: String, name: String) -> void:
	var q := read(id)
	if q and name.strip_edges(): q[0].name = name.strip_edges(); _write(q[0], q[1])
static func copy(id: String) -> String:
	var q := read(id)
	if q.is_empty(): return ""
	var base: String = RegEx.create_from_string(" \\(\\d+\\)$").sub(q[0].name, "")
	var names := list().map(func(h: Dictionary) -> String: return h.name)
	var n := 2
	while "%s (%d)" % [base, n] in names: n += 1
	q[0].name = "%s (%d)" % [base, n]; q[0].id = _new_id(q[0].name)
	return q[0].id if _write(q[0], q[1]) else ""
## The same city and seed, as on the first day.
static func reset(id: String) -> void:
	var q := read(id)
	if q.is_empty(): return
	q[0].merge({ "secs": 0.0, "day": 1, "money": 0, "missions": 0, "odd_jobs": 0, "picture": PackedByteArray() }, true)
	_write(q[0], {})
	DirAccess.remove_absolute(dir + id + ".bak")
static func remove(id: String) -> void:
	# In a browser only a file that was written makes the disk get stored.
	var f := FileAccess.open(dir + "removed", FileAccess.WRITE)
	if f: f.store_string(id); f.close()
	for e: String in [".world", ".bak"]: if FileAccess.file_exists(dir + id + e): DirAccess.remove_absolute(dir + id + e)

# ---------- the running game ----------
func track(c: CarBody) -> void: _origin.append([c, c.x, c.y, c.yaw])
static func _as_new(q: Array) -> bool:
	var c: CarBody = q[0]
	return (Game.parked.has(c) or c in Game.events.towed) and c.curb and not c.wreck and c.burn <= 0.0 and (c.hp < 0.0 or c.hp >= Classic.max_hp(c)) and absf(c.x - q[1]) < 0.01 and absf(c.y - q[2]) < 0.01 and absf(c.yaw - q[3]) < 0.01
static func _pack(c: CarBody) -> Dictionary:
	var o := {}
	for k in CAR: o[k] = c.get(k)
	for k in SIZED: o[k] /= Game.size       # kept at full size: the setting may change
	if Tuning.of(c): o.parts = Tuning.of(c)
	return o

static func unpack(o: Dictionary, id: int) -> CarBody:
	var c := Game.new_car(o.type, o.x, o.y, o.h, o.yaw, o.color, id)
	for q in CAR: if o.get(q) != null: c.set(q, o[q] * Game.size if q in SIZED else o[q])
	if o.has("parts"): Tuning.put(c, o.parts)
	c.lights_off = true
	return c

## Is this a world that does not save itself? asked: the player did, in a safe house.
func by_hand() -> bool: return head.get("mode", "") == "story"
## Why a story cannot be saved right now; "": it can.
static func hindered() -> String:
	if Game.classic.level() > 0: return "Not with the police outside."
	if Game.jobs.state == "active" or Game.rivals.on(): return "Not in the middle of a mission."
	return ""
## Minutes of play that would be lost now.
func unsaved() -> int: return maxi(0, floori((Game.now - float(head.get("secs", 0.0))) / 60.0))
func write(asked := false) -> bool:
	due = false
	if head.is_empty() or not Game.running or by_hand() and not (asked and hindered() == ""): return false
	head.merge({ "secs": Game.now, "day": Game.world.day, "money": Game.money, "missions": Game.story.count, "odd_jobs": Game.story.odd_jobs(), "played": Time.get_unix_time_from_system() }, true)
	var fine := _write(head, capture())
	if not fine: Bus.note.emit("This world cannot be saved.")
	return fine
## A picture of the city for the list of worlds and for loading it; call before the menu is drawn over it.
func take_picture(v: Viewport) -> void:
	if head.is_empty() or DisplayServer.get_name() == "headless": return
	var img := v.get_texture().get_image()
	if img == null or img.is_empty(): return
	# The middle of it: what is written stands along the edges.
	var h := mini(img.get_height() * 3 / 4, img.get_width() * 5 / 8)
	var w := h * 8 / 5
	img = img.get_region(Rect2i((img.get_width() - w) / 2, (img.get_height() - h) / 2, w, h))
	img.resize(480, 300, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	head.picture = img.save_jpg_to_buffer(0.8)
## null: it has none yet. Older worlds have a small PNG.
static func picture(of: Dictionary) -> ImageTexture:
	var raw: PackedByteArray = of.get("picture", PackedByteArray())
	if raw.size() < 4: return null
	var img := Image.new()
	if (img.load_png_from_buffer(raw) if raw[0] == 0x89 else img.load_jpg_from_buffer(raw)) != OK: return null
	return ImageTexture.create_from_image(img)

func capture() -> Dictionary:
	var p := Game.player
	var k := Game.classic
	var w := Game.world.weather
	var a := Game.weapons
	var out := k.frozen()          # saved as if already released
	var gone: Array[Vector2] = []
	var same := {}
	for q in _origin:
		if _as_new(q): same[q[0]] = true
		else: gone.append(Vector2(q[1], q[2]))
	# Cars bumped out of the traffic go back there sooner or later; they are not worth keeping.
	for q: Dictionary in Game.crash._shunted: if not q.car.wreck and not q.car.used: same[q.car] = true
	var cars: Array[Dictionary] = []
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if same.has(c) or Game.garages.holds(c): continue
		var o := _pack(c)
		if Game.towing.left.has(c): o.left = Game.towing.age(c)
		if c == Game.towing.last: o.last = true
		if c == k.tank: o.tank = true
		cars.append(o)
	if Game.trailers.on: cars.append(_pack(Game.trailers.on))
	if p.car and not p.rides:
		var o := _pack(p.car)
		if p.car == k.tank: o.tank = true
		o.last = true
		var q := Game.garages.outside(o.x, o.y, o.h, 5.0)
		o.x = q.x; o.y = q.y
		if not out: o.mine = true
		cars.append(o)
	var at := Game.jobs.start if out else Game.indoors.surface() if Game.indoors.on() else Game.below.surface() if Game.below.on() else Game.lifts.foot() if Game.lifts.on() else Game.garages.outside(p.x, p.y, p.h)
	return { "now": Game.now, "hour": Game.world.hour, "day": Game.world.day, "money": Game.money, "rng": Game.rng.state, "festival": w.event, "season": Game.world.season, "inbox": Game.inbox.capture(), "feast": Game.feast.capture(),
		"weather": { "preset": w.preset, "state": w.state, "left": w.left, "rain": w.rain, "fog": w.fog, "cloud": w.cloud, "snow": w.snow, "wet": w.wet, "puddles": w.puddles, "cover": w.cover, "rng": w.rng.state },
		"player": { "x": at.x, "y": at.y, "h": at.z, "yaw": p.yaw },
		"classic": { "on": k.on, "heat": 0.0 if out else k.heat, "health": 100.0 if out else k.health, "armour": 0.0 if out else k.armour, "stats": k.stats.duplicate(), "record": k.record.capture(), "skills": k.skills.capture() },
		"weapons": { "ammo": a.ammo.duplicate(), "current": a.current, "parts": a.parts.duplicate(true), "finds": a.finds.map(func(f: Dictionary) -> Array: return [f.id, f.n, f.x, f.y, f.h, f.once, f.gone, f.t]) },
		"jobs": { "count": Game.jobs.count, "done": Game.jobs.done, "missions": Game.story.count }, "places": Game.places.capture(), "races": Game.race.best.duplicate(), "duty": Game.duty.best.duplicate(), "trade": Game.trade.capture(), "cameras": Game.cameras.capture(), "rivals": Game.rivals.capture(), "news": Game.news.capture(), "goods": Game.goods.capture(), "sights": Game.sights.capture(), "event": Game.events.capture(), "war": Game.war.capture(), "beat": Game.beat.capture(), "crew": Game.crew.capture(), "endless": Game.endless.level, "heist": Game.heist.capture(), "below": Game.below.capture(), "magic": Game.magic.has, "packages": Game.finds.got.keys(), "rampages": Game.finds.won.keys(), "stunts": { "best": Game.stunts.best, "ramps": Game.stunts.done.keys() }, "story": { "done": Game.story.done.keys(), "noes": Game.story.noes.keys(), "tidied": Game.story.tidied, "rep": Game.story.rep.duplicate() },
		"guests": guests, "cars": cars, "gone": gone, "poles": poles.duplicate() }

var guests := {}                   # who played here through Steam, and what they had
## Something that is broken already: no noise, no pieces.
func break_at(at: Vector2) -> void: if Game.map.knock_near(at.x, at.y, 0.1, 0.0): _quietly()
func _quietly() -> void:
	var world := Game.world
	for f: Dictionary in Game.map.take_fallen():
		world.festive.fell(f.x, f.y)
		if f.kind == "prop":
			Game.map.erase_prop(f.knock)
			world.neon_off(f.x, f.y)
			if Game.traffic: Game.traffic.close_seats(f.x, f.y, f.r + 0.3)
		elif f.kind == "signal": Game.map.signal(f.lamp)
		else: Game.map.detach(f.feature, f.x, f.y, f.h, 2.0 if f.kind == "lamp" else 1.2)
		if f.kind == "lamp": world.lamp_off(f.lamp)
		poles.append(Vector2(f.x, f.y))
## Over a city that was just set up. A mission under way was not kept: its client calls again.
func restore(s: Dictionary) -> void:
	if s.has("story"):
		for q: String in s.story.done: Game.story.done[q] = true
		for q: int in s.story.get("noes", []): Game.story.noes[q] = true
		Game.story.tidied = int(s.story.get("tidied", 0))
		for f: String in s.story.rep: if Game.story.rep.has(f): Game.story.rep[f] = int(s.story.rep[f])
		Game.story.recount()
		if Story.ENDS.any(func(id: String) -> bool: return Game.story.done.has(id)): Game.feats.finished()
	if not s.has("player"): return
	var p := Game.player
	var k := Game.classic
	var world := Game.world
	Game.now = s.now; Game.money = s.money; Game.rng.state = s.rng
	world.day = s.day
	world.season = s.get("season", "")
	if world.season and world.weather.event and not s.get("festival", ""): Game.main.celebrate("")
	world.doy = world.date_for(world.weather.event)
	world.set_hour(s.hour)
	if s.get("festival", "xmas" if s.get("xmas", false) else "") == world.weather.event:
		for q: String in s.weather: if q != "rng": world.weather.set(q, s.weather[q])
		world.weather.rng.state = s.weather.rng
		if not s.weather.has("cloud"): world.weather.cloud = Weather.STATES[world.weather.state].cloud
	# The city as it was left.
	for q in _origin: if s.gone.any(func(g: Vector2) -> bool: return absf(g.x - q[1]) < 0.02 and absf(g.y - q[2]) < 0.02): Game.parked.erase(q[0])
	for i in range(Game.parked.size() - 1, -1, -1): if Game.parked.at(i).starter: Game.parked.erase(Game.parked.at(i))
	guests = s.get("guests", {})
	for at: Vector2 in s.poles: Game.map.knock_near(at.x, at.y, 0.1, 0.0)
	_quietly()
	# Nobody stands or drives where the player returns.
	if Game.traffic: for c: CarBody in Game.traffic.vehicles_near(s.player.x, s.player.y, 14.0): Game.traffic.remove_vehicle(c)
	p.stand(s.player.x, s.player.y, s.player.h, s.player.yaw)
	var id := -3000
	for o: Dictionary in s.cars:
		var c := unpack(o, id)
		id -= 1
		if o.get("tank", false): k.tank = c
		if c.burn > 0.0: k.burning.append(c)
		if o.get("mine", false): c.lights_off = false; p.enter(c)
		else: Game.parked.add(c)
		if o.has("left"): Game.towing.left[c] = Game.now - o.left
		if o.get("last", false): Game.towing.last = c
	Game.places.restore(s.get("places", {}))
	Game.race.best.merge(s.get("races", {}), true)
	Game.duty.best.merge(s.get("duty", {}), true)
	Game.trade.restore(s.get("trade", {}))
	Game.beat.restore(s.get("beat", {}))
	Game.war.restore(s.get("war", {})); Game.crew.restore(s.get("crew", [])); Game.endless.level = int(s.get("endless", 0)); Game.heist.restore(s.get("heist", {}))
	Game.magic.has = s.get("magic", false)
	Game.feast.restore(s.get("feast", {}))
	Game.below.restore(s.get("below", {}))
	Game.events.restore(s.get("event", -1))
	Game.sights.restore(s.get("sights", []))
	Game.goods.restore(s.get("goods", {}))
	Game.news.restore(s.get("news", {})); Game.rivals.restore(s.get("rivals", {}))
	Game.inbox.restore(s.get("inbox", {}))
	Game.cameras.restore(s.get("cameras", {}))
	for i: int in s.get("packages", []): Game.finds.got[i] = true
	for i: int in s.get("rampages", []): Game.finds.won[i] = true
	Game.stunts.best = s.get("stunts", {}).get("best", 0.0)
	for i: int in s.get("stunts", {}).get("ramps", []): Game.stunts.done[i] = true
	k.on = s.classic.on; k.heat = s.classic.heat; k.health = s.classic.health; k.armour = s.classic.armour
	k.stats.merge(s.classic.stats, true); k.record.restore(s.classic.get("record", {})); k.skills.restore(s.classic.get("skills", {}))
	Game.jobs.count = s.jobs.count; Game.jobs.done = s.jobs.done
	if s.jobs.has("missions"): Game.story.count = s.jobs.missions
	else: Game.story.recount()
	Game.weapons.reset()
	Game.weapons.ammo = s.weapons.ammo; Game.weapons.current = s.weapons.current; Game.weapons.parts = s.weapons.get("parts", {}).duplicate(true)
	if not Game.magic.on():      # Christmas is over
		Game.weapons.ammo.erase("gift")
		if Game.weapons.current == "gift": Game.weapons.current = "fist"
	for f: Array in s.weapons.finds:
		Game.weapons.drop(f[0], f[2], f[3], f[4], f[1], f[5])
		Game.weapons.finds[-1].gone = f[6]; Game.weapons.finds[-1].t = f[7]
	# A map made anew may have a wall here now.
	if p.mode == PlayerBody.FOOT and Game.map.blocked(p.x, p.y, p.h):
		var at := Jobs.clear_spot(Game.jobs.start)
		p.stand(at.x, at.y, at.z, p.yaw)
