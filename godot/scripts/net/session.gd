class_name Session
extends Node
## A city with several players in it. Whoever opened it is the host: clock, weather and traffic are theirs,
## and every message goes through them. Everybody moves only themselves. Game.session; null when alone.
## docs/multiplayer-plan.md says how it goes on from here.

const MOST := 8
const RATE := 0.05                 # s between two updates of where one is
const SILENT := 12.0               # s without a word: gone
const LOADING := 180.0             # s a guest may take to load the city
const LOUD := 160.0                # messages a second from one guest; more are dropped
const TALK := [5, 10.0]            # lines of chat, in so many seconds
const ALL := 255
const SQUAD := 254                 # who a line of chat is for
const NOES: Array[String] = ["", "THEIR GAME IS ANOTHER VERSION THAN YOURS", "THE SESSION IS FULL OR OVER", "THE HOST SENT YOU AWAY"]
enum { OLD = 1, FULL = 2, AWAY = 3 }

signal said(slot: int, text: String, to: int)       # chat; slot -1: the game itself
signal over(why: String)           # empty: one's own wish
signal invited(w: Dictionary)      # a guest knows now where they are going

class Guest:
	var who := 0
	var slot := 0
	var here := false
	var heard := 0.0               # s since the last word
	var ping := 0
	var budget := LOUD
	var spoke: Array[float] = []

var wire: Wire
var host := false
var slot := 0
var others := Others.new()
var guests := {}                   # host: Steam's number -> Guest
var banned := {}
var muted := {}                    # slot -> true
var changes := {}                  # what is no longer where the city had it: number of the vehicle -> message
var welcome := {}                  # guest: what the host said
var ready_ := false                # in the city
var shared := Shared.new(self)
var squad := Squad.new(self)
var together := Together.new(self)
var _cars := {}                    # number -> CarBody
var _numbers := {}                 # CarBody -> number
var _next := 0
var _mine: CarBody                 # the vehicle one was in at the last look
var _left := {}                    # number -> s until it is looked at once more
var _tick := 0.0
var _slow := 0.0
var _heard := 0.0
var _time := 0.0
var _hits := {}                    # slot -> when we last ran into each other
var _done := false

func _init(w: Wire) -> void:
	wire = w
	wire.got.connect(_got); wire.parted.connect(_parted); wire.failed.connect(end)
	wire.opened.connect(_opened); wire.entered.connect(_hail)
static func _log(text: String) -> void: NetLog.note("game", text)
func _hail() -> void: _log("says hello to the host, protocol %d, version %s" % [Packets.PROTOCOL, version()]); _tell(Packets.HELLO, { "protocol": Packets.PROTOCOL, "version": version() })
## With the balance values: who tuned theirs plays another game.
static func version() -> String: return "%s+%04x" % [str(ProjectSettings.get_setting("application/config/version", "")).left(11), Balance.stamp()]
func _exit_tree() -> void: if not _done: _done = true; wire.leave()

# ---------- opening, joining, leaving ----------
## Lets others into the running city.
func open(most: int, only_invited: bool) -> void:
	host = true; ready_ = true
	shared.rule = Settings.get_value("party_rule")
	_number()
	_take_stock()
	shared.begin()
	_log("hosts %s, protocol %d, version %s" % [Game.world.package.manifest.title, Packets.PROTOCOL, version()])
	wire.open(clampi(most, 2, MOST), only_invited, { "city": str(Game.world.package.manifest.title), "protocol": str(Packets.PROTOCOL) })
func _opened() -> void: said.emit(-1, Lang.t("The session is open. Your friends can join."), ALL)
func join(lobby: int) -> void: wire.enter(lobby)
## The end, for whatever reason. The city goes on for the host, for a guest it does not.
func end(why := "") -> void:
	if _done: return
	_done = true
	_log("over" + (": " + why.to_lower() if why else ""))
	if Game.running: squad.alight(true); together.stop_all(); shared.finish()
	wire.leave()
	over.emit(why)
## The guest has loaded the city.
func arrive() -> void:
	_log("city loaded")
	ready_ = true; _heard = 0.0
	_number()
	shared.rule = "open" if welcome.rule else "friendly"
	shared.begin()
	if welcome.kept: shared.restore(welcome.kept[0])
	_tell(Packets.READY)

## The vehicles that stand around get numbers by their place, the same ones everywhere: the city is the same.
## Counting would not do: a slow computer may find fewer boats a berth.
const PLACED := 1000000
func _number() -> void:
	_cars.clear(); _numbers.clear()
	for q: Array in Game.save._origin:
		var n := PLACED + (hash(Vector2i(roundi(q[1] * 5.0), roundi(q[2] * 5.0))) & 0x3fffffff)
		while _cars.has(n): n += 1
		_known(n, q[0])
	_next = 100000 + slot * 100000
func _known(n: int, c: CarBody) -> void: _cars[n] = c; _numbers[c] = n
## The host's world may be an old one: what is different from its first day.
func _take_stock() -> void:
	for q: Array in Game.save._origin: if not SaveGame._as_new(q): _note_car(q[0])
	for i in Game.parked.size(): if not _numbers.has(Game.parked.at(i)) and Game.parked.at(i).used: _note_car(Game.parked.at(i))
func _note_car(c: CarBody) -> void:
	if not _numbers.has(c): _known(_next, c); _next += 1
	var n: int = _numbers[c]
	changes[n] = Packets.write(Packets.LEFT, _where(n, c)) if Game.parked.has(c) else Packets.write(Packets.TOOK, { "id": n })
static func _where(n: int, c: CarBody) -> Dictionary: return { "id": n, "x": c.x, "y": c.y, "h": c.h, "yaw": c.yaw, "wreck": c.wreck, "car": [Others.vehicle(c)] }

# ---------- every frame ----------
func _process(dt: float) -> void:
	_time += dt
	if _done or not host and wire.boss == 0: return
	_slow -= dt
	if host:
		for g: Guest in guests.values():
			g.heard += dt; g.budget = minf(LOUD, g.budget + LOUD * dt)
			if g.heard > (SILENT if g.here else LOADING): _log("slot %d was silent for %d s" % [g.slot, int(g.heard)]); _parted(g.who)
	else:
		_heard += dt
		if _heard > (SILENT if ready_ or welcome.is_empty() else LOADING): end("THE CONNECTION TO THE HOST IS LOST"); return
	if _slow <= 0.0:
		_slow = 1.0
		if host: _all(Packets.CLOCK, _clock()); _roster()
		elif welcome.is_empty(): _hail()      # the first one may arrive before the host knows that we came in
		_all(Packets.PING, { "t": Time.get_ticks_msec() })
	if not ready_ or not Game.running: return
	_watch(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = maxf(_tick + RATE, 0.0)
	var me := Others.myself(slot, get_parent().away())
	if not host: _tell(Packets.STATE, { "list": [me] }, false); return
	for g: Guest in guests.values():
		if not g.here: continue
		var l: Array[Dictionary] = [me]
		for o: Guest in guests.values():
			var q := others.peer(o.slot)
			if o != g and o.here and q.states: l.append(q.states[-1])
		wire.send(g.who, Packets.write(Packets.STATE, { "list": l }), false)
## Called by the game once a frame, before anything moves.
func update(dt: float) -> void:
	others.update(dt)
	if not ready_: return
	shared.update(dt); squad.update(dt); together.update(dt)

## To the host.
func _tell(kind: int, d := {}, sure := true) -> void: if wire.boss: wire.send(wire.boss, Packets.write(kind, d), sure)
## Host: to every guest who is in the city; guest: to the host.
func _all(kind: int, d := {}, sure := true, but := -1) -> void: _spread(Packets.write(kind, d), sure, but)
func _spread(b: PackedByteArray, sure := true, but := -1) -> void:
	if not host: if wire.boss: wire.send(wire.boss, b, sure); return
	for g: Guest in guests.values(): if g.slot != but and (g.here or b[0] == Packets.PING): wire.send(g.who, b, sure)
func _roster() -> void:
	var l: Array[Dictionary] = [{ "slot": 0, "name": Wire.name_of(Wire.me()), "here": 1, "ping": 0, "squad": squad.of.get(0, 0), "leads": squad.leads.values().has(0) }]
	for g: Guest in guests.values(): l.append({ "slot": g.slot, "name": others.peer(g.slot).name, "here": g.here, "ping": g.ping, "squad": squad.of.get(g.slot, 0), "leads": squad.leads.values().has(g.slot) })
	_all(Packets.ROSTER, { "list": l })

# ---------- what arrives ----------
func _got(who: int, bytes: PackedByteArray) -> void:
	if _done: return
	var g: Guest = guests.get(who)
	if host:
		if banned.has(who): return
		if g:
			g.budget -= 1.0
			if g.budget < 0.0: _odd(who, "sends too much"); return
	var d := Packets.read(bytes)
	if d.is_empty(): _odd(who, "sent something that is no message, %d bytes, kind %d" % [bytes.size(), bytes[0] if bytes else 0]); return
	if not host: _heard = 0.0; _from_host(d); return
	if g == null:
		if d.kind == Packets.HELLO: _hello(who, d)
		return
	g.heard = 0.0
	_from_guest(g, d)

## What should not happen, once a second at most: whoever floods us should not flood the disk.
var _odds := -9.0
func _odd(who: int, what: String) -> void: if _time - _odds > 1.0: _odds = _time; _log("%s %s" % [NetLog.who(who), what])
func _hello(who: int, d: Dictionary) -> void:
	_log("hello from %s, protocol %d, version %s" % [NetLog.who(who), d.protocol, d.version])
	if d.protocol != Packets.PROTOCOL or d.version != version(): _log("sent away: we are protocol %d, version %s" % [Packets.PROTOCOL, version()]); wire.send(who, Packets.write(Packets.NO, { "why": OLD })); return
	var free := range(1, MOST).filter(func(i: int) -> bool: return not guests.values().any(func(o: Guest) -> bool: return o.slot == i))
	if free.is_empty(): _log("sent away: full"); wire.send(who, Packets.write(Packets.NO, { "why": FULL })); return
	var g := Guest.new()
	g.who = who; g.slot = free[0]
	guests[who] = g
	_log("%s gets slot %d" % [NetLog.who(who), g.slot])
	others.drop(g.slot)
	var q := others.peer(g.slot)
	q.name = Packets.clean(Wire.name_of(who)).left(32)
	var p := Game.player
	var at := Jobs.clear_spot(Vector3(p.x, p.y, p.h)) if not Game.below.on() and not p.aloft else Game.jobs.start
	var had: Dictionary = shared.kept.get(str(who), {})
	if had and had.has("at") and Time.get_unix_time_from_system() - had.get("when", 0.0) < Shared.LASTS: at = Jobs.clear_spot(had.at)      # cut off a moment ago
	var w := Game.world
	wire.send(who, Packets.write(Packets.WELCOME, { "slot": g.slot, "map": w.package.path.get_file().get_basename(), "title": w.package.manifest.title, "mark": w.package.mark(), "half": w.half, "seed": Game.save.seed_, "size": roundi(Game.size * 100.0),
		"classic": Game.classic.on, "fuel": Settings.get_value("fuel"), "rule": shared.rule == "open", "kept": [had] if had else [], "x": at.x, "y": at.y, "h": at.z }))
	said.emit(-1, Lang.t("%s is on the way") % q.name, ALL)
func _from_guest(g: Guest, d: Dictionary) -> void:
	match d.kind:
		Packets.READY:
			if g.here: return
			_log("slot %d has loaded the city, %d changes sent" % [g.slot, changes.size()])
			g.here = true; others.peer(g.slot).here = true
			for n: int in changes: wire.send(g.who, changes[n])
			wire.send(g.who, Packets.write(Packets.CLOCK, _clock()))
			shared.catch_up(g.slot)
			_roster()
			said.emit(-1, Lang.t("%s is here") % others.peer(g.slot).name, ALL)
		Packets.STATE:
			if d.list.size() != 1 or not g.here: return
			d.list[0].slot = g.slot      # nobody speaks for anyone else
			others.take(d.list[0])
		Packets.CHAT:
			g.spoke = g.spoke.filter(func(t: float) -> bool: return _time - t < TALK[1])
			if g.spoke.size() >= TALK[0] or d.text == "": return
			g.spoke.append(_time)
			_deliver(g.slot, d.to, d.text)
		Packets.TOOK, Packets.LEFT:
			if not g.here: return
			# A vehicle of their own, or one everybody knows.
			if not _cars.has(d.id) and (d.kind == Packets.TOOK or d.id < 100000 + g.slot * 100000 or d.id >= 200000 + g.slot * 100000 or changes.size() > 3000): return
			if d.kind == Packets.LEFT: shared.frees(d.id)
			elif not shared.takes(d.id, g.slot): wire.send(g.who, Packets.write(Packets.DENY, { "id": d.id, "what": 1 })); return
			_moved(d); var b := _again(d); changes[d.id] = b; _spread(b, true, g.slot)
		Packets.BUMP:
			if not g.here: return
			d.from = g.slot
			if d.to == 0: _bumped(d)
			else: for o: Guest in guests.values(): if o.slot == d.to: wire.send(o.who, Packets.write(Packets.BUMP, d))
		Packets.PING: wire.send(g.who, Packets.write(Packets.PONG, d), false)
		Packets.PONG: g.ping = clampi(Time.get_ticks_msec() - d.t, 0, 9999); others.peer(g.slot).ping = g.ping
		Packets.HELLO, Packets.CITY, Packets.DENY: pass
		_: if g.here: _pass_on(g, d)
## Host: what a guest did goes to everybody else, or to the one it is meant for.
func _pass_on(g: Guest, d: Dictionary) -> void:
	d.slot = g.slot
	match d.kind:
		Packets.KEEP:
			var was: Dictionary = shared.kept.get(str(g.who), {})
			d.erase("kind"); d.erase("slot")
			if was.has("at"): d.at = was.at; d.when = was.when
			shared.kept[str(g.who)] = d
			return
		Packets.SQUAD: squad.decide(g.slot, d); return
		Packets.SCARE, Packets.LEVER: shared.got(d); return
		Packets.GONE:
			if not Game.traffic.drop_agent(d.id, d.man > 0):
				if not d.man: wire.send(g.who, Packets.write(Packets.DENY, { "id": d.id, "what": 0 }))
				return
			_spread(_again(d), true, g.slot)
			return
	if d.get("to") is int:
		if d.to == 0: _route(d)
		else: to_slot(d.to, _again(d))
		return
	_spread(_again(d), d.kind not in [Packets.WITH, Packets.SHOT], g.slot)
	_route(d)
func _route(d: Dictionary) -> void:
	if not ready_ or not Game.running: return
	match d.kind:
		Packets.SQUAD: squad.hear(d)
		Packets.HEAT: squad.wanted(d)
		Packets.GIVE: squad.given(d)
		Packets.MARK: squad.marked(d)
		Packets.JOB, Packets.DID: together.hear(d)
		_: shared.got(d)
func to_slot(n: int, b: PackedByteArray, sure := true) -> void: for g: Guest in guests.values(): if g.slot == n and g.here: wire.send(g.who, b, sure)
## Host: something everybody should know. names: slots, for the %s in it.
func announce(text: String, names: Array) -> void:
	_all(Packets.CHAT, { "from": 253, "to": ALL, "text": "%s|%s" % [text, "|".join(names)] })
	_told(text, names)
func _told(text: String, names: Array) -> void: said.emit(-1, Lang.t(text) % names.map(func(n: Variant) -> String: return name_of(int(n))), ALL)
func _from_host(d: Dictionary) -> void:
	match d.kind:
		Packets.NO: end(NOES[d.why] if d.why < NOES.size() else NOES[FULL])
		Packets.BYE: end(NOES[AWAY])
		Packets.WELCOME:
			if welcome or d.slot < 1 or d.slot >= MOST: return
			welcome = d; slot = d.slot
			_log("welcome: slot %d, city %s, half %d m" % [d.slot, d.map, roundi(d.half)])
			invited.emit(d)
		Packets.ROSTER:
			var now := {}
			for q: Dictionary in d.list:
				if q.slot == slot or q.slot >= MOST: continue
				now[q.slot] = true
				var o := others.peer(q.slot)
				var came: bool = q.here and not o.here
				o.name = q.name; o.here = q.here; o.ping = q.ping
				if came and ready_: said.emit(-1, Lang.t("%s is here") % o.name, ALL)
			for s: int in others.peers.keys(): if not now.has(s): _gone(s)
			squad.learn(d.list)
		Packets.STATE: for q: Dictionary in d.list: if q.slot != slot and others.peers.has(q.slot): others.take(q)
		Packets.CLOCK: if ready_: _set_clock(d)
		Packets.CHAT when d.from == 253:
			var part: PackedStringArray = d.text.split("|")
			if part[0] in ["%s is with %s now", "%s goes alone again"] and part.size() == part[0].count("%s") + 1: _told(part[0], Array(part.slice(1)))
		Packets.CHAT: if d.text and (d.from == slot or others.peers.has(d.from)): _hear(d.from, d.text, d.to)
		Packets.TOOK, Packets.LEFT: if ready_: _moved(d)
		Packets.BUMP: _bumped(d)
		Packets.PING: _tell(Packets.PONG, d, false)
		Packets.HELLO, Packets.READY, Packets.PONG, Packets.KEEP: pass
		_: _route(d)
func _again(d: Dictionary) -> PackedByteArray: return Packets.write(d.kind, d)
func _parted(who: int) -> void:
	if not host:
		if who == wire.boss: end("THE HOST HAS LEFT")
		return
	if not guests.has(who): return
	var g: Guest = guests[who]
	guests.erase(who)
	_log("slot %d is gone" % g.slot)
	# What they drove stays where it was.
	var q := others.peer(g.slot)
	if shared.kept.has(str(who)) and q.states: shared.kept[str(who)].merge({ "at": Vector3(q.x, q.y, q.h), "when": Time.get_unix_time_from_system() }, true)
	if q.car and q.shown and _next < 200000:
		var c := Others.build(Others.vehicle(q.car), -300000 - _next)
		c.place(q.x, q.y, q.h, q.car.yaw); c.lights_off = true; c.loose = true; c.used = true
		Game.parked.add(c); _note_car(c); _spread(changes[_numbers[c]])
	_gone(g.slot); _roster()
func _gone(s: int) -> void:
	if others.peers.has(s): said.emit(-1, Lang.t("%s has left") % others.peers[s].name, ALL)
	others.drop(s); muted.erase(s); shared.leave(s)
	if host: squad.out(s)

# ---------- clock and weather ----------
func _clock() -> Dictionary:
	var w := Game.world
	var e := w.weather
	return { "day": w.day, "hour": w.hour, "minutes": 1440 if w.real_time else Settings.get_value("day_minutes"), "festival": Seasons.ORDER.find(e.event) + 1, "state": Weather.STATES.keys().find(e.state),
		"rain": e.rain, "fog": e.fog, "snow": e.snow, "wet": e.wet, "puddles": e.puddles, "cover": e.cover }
func _set_clock(d: Dictionary) -> void:
	var w := Game.world
	var e := w.weather
	var id: String = Seasons.ORDER[d.festival - 1] if d.festival > 0 and d.festival <= Seasons.ORDER.size() else ""
	if id != e.event: get_parent().celebrate(id)
	w.set_clock(d.minutes, false)
	w.day = d.day
	var off := absf(fposmod(d.hour - w.hour + 12.0, 24.0) - 12.0)
	if off > 0.2: w.set_hour(d.hour)
	elif off > 0.01: w.hour = fposmod(d.hour, 24.0)
	# Not "cycle": that would go its own way.
	if d.state < Weather.STATES.size(): e.preset = Weather.STATES.keys()[d.state]; e.state = e.preset; e.cloud = Weather.STATES[e.state].cloud
	for k: String in ["rain", "fog", "snow", "wet", "puddles", "cover"]: e.set(k, d[k])

# ---------- vehicles that change places ----------
## Getting in and out is told once, and once more when what was left has come to rest.
func _watch(dt: float) -> void:
	var c: CarBody = Game.player.car if not Game.player.rides else null
	if c != _mine:
		if _mine and Game.parked.has(_mine):
			if not _numbers.has(_mine): _known(_next, _mine); _next += 1
			_left[_numbers[_mine]] = 1.5
			_report(_mine)
		if c and _numbers.has(c):
			_left.erase(_numbers[c]); _publish(Packets.write(Packets.TOOK, { "id": _numbers[c] }), _numbers[c])
		_mine = c
	for n: int in _left.keys():
		_left[n] -= dt
		if _left[n] > 0.0: continue
		var o: CarBody = _cars[n]
		if absf(o.v) > 0.2 and _left[n] > -8.0: continue
		_left.erase(n)
		if Game.parked.has(o): _report(o)
func _report(c: CarBody) -> void: _publish(Packets.write(Packets.LEFT, _where(_numbers[c], c)), _numbers[c])
func _publish(b: PackedByteArray, n: int) -> void:
	if host: changes[n] = b
	_spread(b)
func _moved(d: Dictionary) -> void:
	var c: CarBody = _cars.get(d.id)
	if c and c == Game.player.car: return
	if d.kind == Packets.TOOK:
		if c: Game.parked.erase(c)
		return
	if d.car.is_empty(): return
	if c == null:
		c = Others.build(d.car[0], -300000 - d.id)
		if c == null: return
		_known(d.id, c)
	Others.dress(c, d.car[0])
	c.place(d.x, d.y, d.h, d.yaw, d.car[0].pitch)
	c.curb = false; c.loose = true; c.used = true; c.rider = 0; c.v = 0.0; c.wreck = d.wreck > 0
	if c.type == "tank" and Game.classic.on and Game.classic.tank == null: Game.classic.tank = c
	if not Game.parked.has(c): Game.parked.add(c)

# ---------- running into each other ----------
## Our vehicle, or one that slides, struck theirs: they get their share of it.
func strike(c: CarBody, dv: Vector2, spin: float) -> void:
	var q := others.owner(c)
	var to := q.slot if q else shared.owner(c)
	var key: Variant = to if q else c
	if to < 0 or dv.length() < 0.3 or _time - _hits.get(key, -9.0) < 0.1: return
	if _hits.size() > 60: _hits.clear()
	_hits[key] = _time
	dv = dv.limit_length(25.0)
	var b := { "to": to, "from": slot, "id": 0 if q else c.id, "x": dv.x, "y": dv.y, "spin": clampf(spin, -5.0, 5.0) }
	if not host: _tell(Packets.BUMP, b); return
	for g: Guest in guests.values(): if g.slot == to: wire.send(g.who, Packets.write(Packets.BUMP, b))
## They felt it on their side. If we did too, we have had our share.
func _bumped(d: Dictionary) -> void:
	if d.id and Game.running:
		for u: Classic.Unit in Game.classic.police + Game.classic.others: if u.car and u.car.id == d.id: Game.crash.kick(u.car, Vector2(d.x, d.y).limit_length(25.0), clampf(d.spin, -5.0, 5.0)); return
		return
	if not Game.running or _time - _hits.get(d.from, -9.0) < 0.5: return
	_hits[d.from] = _time
	var p := Game.player
	if p.car == null or p.rides: return
	var v := Vector2(d.x, d.y).limit_length(25.0)
	p.vx += v.x; p.vy += v.y; p.spin = clampf(p.spin + d.spin, -5.0, 5.0); p.bump = 0.0; p.jolt = maxf(p.jolt, v.length())

# ---------- talking ----------
func name_of(s: int) -> String: return Wire.name_of(Wire.me()) if s == slot else others.peers[s].name if others.peers.has(s) else "?"
func color_of(s: int) -> Color: return Game.hex(Others.color(s))
## By name or the beginning of one; -1: nobody.
func who(text: String) -> int:
	var t := text.strip_edges().to_lower()
	if t == "": return -1
	for q: Others.Peer in others.peers.values(): if q.name.to_lower() == t: return q.slot
	for q: Others.Peer in others.peers.values(): if q.name.to_lower().begins_with(t): return q.slot
	return -1
## A line from the player: words, or an order that begins with a slash.
func say(text: String, to_squad := false) -> void:
	text = Packets.clean(text)
	if text == "": return
	if not text.begins_with("/"): _speak(SQUAD if to_squad and squad.mine() else ALL, text); return
	var order := text.get_slice(" ", 0).to_lower()
	var rest := text.substr(order.length() + 1).strip_edges()
	match order:
		"/w":
			# Names may have spaces in them: the longest that fits.
			var to := -1
			var cut := 0
			for q: Others.Peer in others.peers.values(): if rest.to_lower().begins_with(q.name.to_lower() + " ") and q.name.length() > cut: to = q.slot; cut = q.name.length()
			if to < 0: to = who(rest.get_slice(" ", 0)); cut = rest.get_slice(" ", 0).length()
			if to < 0: _tell_me("Nobody here has that name.")
			elif rest.substr(cut).strip_edges(): _speak(to, rest.substr(cut).strip_edges())
		"/mute":
			var s := who(rest)
			if s < 0: _tell_me("Nobody here has that name."); return
			if muted.has(s): muted.erase(s); said.emit(-1, Lang.t("%s can be heard again") % name_of(s), ALL)
			else: muted[s] = true; said.emit(-1, Lang.t("%s is not heard any more") % name_of(s), ALL)
		"/kick":
			if not host: _tell_me("Only the host can do that.")
			elif who(rest) < 0: _tell_me("Nobody here has that name.")
			else: kick(who(rest))
		"/invite":
			if rest == "": wire.invite()
			elif who(rest) < 0: _tell_me("Nobody here has that name.")
			else: squad.post(Squad.INVITE, who(rest))
		"/s":
			if squad.mine() == 0: _tell_me("You are in no squad.")
			elif rest: _speak(SQUAD, rest)
		"/accept": squad.accept()
		"/leave": squad.post(Squad.LEAVE)
		"/lead": if squad.leader() and who(rest) >= 0: squad.post(Squad.LEAD, who(rest))
		"/give":
			var n := rest.get_slice(" ", rest.get_slice_count(" ") - 1)
			var to := who(rest.trim_suffix(n))
			if to < 0 or not n.is_valid_int(): _tell_me("Nobody here has that name.")
			else: squad.give(to, int(n))
		_: _tell_me("/w name text: to one player. /s text: to the squad. /invite name, /accept, /leave, /lead name: the squad. /give name amount. /mute name. /invite: Steam's list. /kick name: the host only.")
func _tell_me(text: String) -> void: said.emit(-1, Lang.t(text), ALL)
func _speak(to: int, text: String) -> void:
	if host: _deliver(0, to, text)
	else: _tell(Packets.CHAT, { "from": slot, "to": to, "text": text })
## Host: a line goes to everybody, or to one and back to who wrote it.
func _deliver(from: int, to: int, text: String) -> void:
	var b := Packets.write(Packets.CHAT, { "from": from, "to": to, "text": text })
	for g: Guest in guests.values(): if g.here and _for(g.slot, from, to): wire.send(g.who, b)
	if _for(0, from, to): _hear(from, text, to)
func _for(n: int, from: int, to: int) -> bool: return to == ALL or n in [from, to] or to == SQUAD and squad.of.get(from, 0) > 0 and squad.of.get(n, 0) == squad.of[from]
func _hear(from: int, text: String, to: int) -> void:
	if muted.has(from): return
	if from != slot:
		var known := wire.boss
		for g: Guest in guests.values(): if g.slot == from: known = g.who
		text = Wire.filter(known, text)
	# "#3": one of the ready sentences, in the language of the reader.
	if text.length() == 2 and text[0] == "#" and text[1].is_valid_int() and int(text[1]) in range(1, Squad.LINES.size() + 1): text = Lang.t(Squad.LINES[int(text[1]) - 1])
	said.emit(from, text, to)
func kick(s: int) -> void:
	for g: Guest in guests.values():
		if g.slot != s: continue
		banned[g.who] = true
		wire.send(g.who, Packets.write(Packets.BYE, { "why": AWAY }))
		guests.erase(g.who); _gone(s); _roster(); return
