class_name Ride
extends RefCounted
## Trams and trains: along with them, paid or not, or at the lever oneself. PlayerBody.rides is the
## train; its car is a stand-in for the one the player is in, so camera, map and radio know no
## difference.

const FARE := 3
const FINE := 60
const TAKE := 3.0                  # m/s: slower ones can be boarded
const CHECK := 0.3                 # chance that someone wants to see the ticket, per stop

var driving := false
var ticket := false
var _seat := 0
var _still := 0.0
var _turn := 0
var _said := 0.0
var _stood := false
var _hit := {}                     # car -> when, so that nobody is struck every frame
var _way := 0.0

func on() -> bool: return Game.player != null and Game.player.rides != 0
## A train within reach that lets people in.
func near() -> int:
	var p := Game.player
	if Game.traffic == null or p.mode != PlayerBody.FOOT or p.swim: return 0
	var id := Game.traffic.train_of(p.x, p.y, p.h, 2.2)
	return id if id and Game.traffic.train(id).v < TAKE else 0
func ask(id: int) -> void:
	var t := Game.traffic.train(id)
	var o: Array[Array] = [[Lang.t("With a ticket") + " · " + Game.money_text(FARE), func() -> void: if Game.places.pay(FARE): board(id, false, true)],
		[Lang.t("Without a ticket"), func() -> void: board(id, false, false)]]
	if t.class != "subway": o.append([Lang.t("Take the lever"), func() -> void: board(id, true, true)])
	Game.places._at = { "x": Game.player.x, "y": Game.player.y }
	Game.places._ask(Lang.t("Tram" if t.class in ["tram", "light_rail"] else "Train"), o, Lang.t("It goes where the rails go."))
func board(id: int, lever: bool, paid: bool) -> void:
	var p := Game.player
	var t := Game.traffic.train(id)
	if t.is_empty() or Game.traffic.train_of(p.x, p.y, p.h, 6.0) != id: Bus.note.emit("It left without you."); return
	driving = lever; ticket = paid; _still = 0.0; _turn = 0; _stood = true; _way = 0.0
	_seat = 0
	var d := INF
	if not lever: for i: int in t.cars.size(): if t.cars[i].distance_to_point(p.x, p.y) < d: d = t.cars[i].distance_to_point(p.x, p.y); _seat = i
	p.enter(t.cars[_seat]); p.rides = id
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -3.0)
	if not lever: return
	Game.traffic.drive_train(id, true, 0.0, 0, false)
	Game.classic.crime("carjack", p.x, p.y)
	Game.feats.note("tram")
	Bus.banner.emit(Lang.t("Off the timetable"), Lang.t("Up, down: lever. Left, right: next switch"), "")
## use(): out, if it stands; at speed only the brave ones, on foot.
func leave(force := false) -> void:
	var p := Game.player
	if not on(): return
	var v := p.speed()
	if v > 7.0 and not force: Bus.note.emit("Too fast to jump off."); return
	var c := p.car
	var dir := Vector2(p.vx, p.vy)
	if driving: Game.traffic.drive_train(p.rides, false, 0.0, 0, false)
	p.rides = 0; driving = false
	var at := Vector3(c.x, c.y, c.h)
	var best := INF
	for s: float in ([1.0, -1.0] if Game.left_hand else [-1.0, 1.0]):
		for along: float in [0.0, 3.0, -3.0]:
			var q := Vector2(c.x, c.y) + Vector2.from_angle(c.yaw + PI / 2) * s * (c.W / 2 + 0.8) + Vector2.from_angle(c.yaw) * along
			var h := Game.map.height(q.x, q.y, c.h + 0.3, 1.2)
			if is_nan(h) or Game.map.blocked(q.x, q.y, h) or absf(h - c.h) >= best: continue
			best = absf(h - c.h); at = Vector3(q.x, q.y, h)
	p.stand(at.x, at.y, at.z, c.yaw)
	Game.sound.play("door_open", p.x, p.y, p.h + 1.0, -3.0)
	if v > 2.5 and not force: Game.tumble.start(dir * 0.8, Vector3(0, 0, 1.2), 0.9, 1.0)

func update(dt: float, keys: Intent) -> void:
	if not on(): return
	var p := Game.player
	var t := Game.traffic.train(p.rides)
	if t.is_empty() or t.leaving and not driving: leave(true); return
	var c: CarBody = t.cars[mini(_seat, t.cars.size() - 1)]
	if c.out >= 1.2: leave(true); return
	c.hp = Classic.max_hp(c)
	p.car = c
	_way += Vector2(c.x - p.x, c.y - p.y).length()
	p.x = c.x; p.y = c.y; p.h = c.h; p.yaw = c.yaw; p.spin = 0.0; p.soak = 0.0
	p.vx = cos(c.yaw) * t.v; p.vy = sin(c.yaw) * t.v
	if driving: _drive(t, dt, keys)
	else: _sit(t, dt)
func _drive(t: Dictionary, dt: float, keys: Intent) -> void:
	var p := Game.player
	var side := keys.steer if not is_nan(keys.steer) else (1.0 if keys.left else 0.0) - (1.0 if keys.right else 0.0)
	if absf(side) > 0.4: _turn = 1 if side > 0.0 else -1; _said = 0.6
	elif _said > 0.0: _said -= dt
	else: _turn = 0
	var lever := keys.gas if keys.up else -keys.gas_down if keys.down else -1.0 if keys.brake else 0.0
	Game.traffic.drive_train(p.rides, true, lever, _turn, Game.feats.on("tram"))
	_still = _still + dt if keys.down and t.v < 0.05 else 0.0
	if _still > 0.7:
		_still = -1.0
		if Game.traffic.turn_train(p.rides): Bus.note.emit("At the other end."); Game.sound.play("tram_bell", p.x, p.y, p.h + 1.5, -6.0)
		else: Bus.note.emit("Not here. A little further on.")
	elif t.at_end and t.v < 0.2 and not _stood: Bus.note.emit("The track ends here. Hold down: to the other end.")
	_stood = t.at_end and t.v < 0.2
	if t.derailed:
		var at := p.car
		Game.traffic.retire_train(p.rides)
		leave(true)
		Game.fx.explosion(at.x + 2.0, at.y, at.h + 0.5, 0.6)
		Game.sound.play("crash_3", at.x, at.y, at.h + 1.0, 2.0)
		Bus.banner.emit(Lang.t("Derailed"), Lang.t("The replacement bus will be along shortly"), "bad")
		Game.news.note("derail")
		Game.classic.crime("explosive", p.x, p.y); Game.classic.hurt_player(35.0)
		return
	if t.struck > 2.0:
		var nose := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw) * p.car.L / 2
		Game.fx.flash(nose.x, nose.y, p.h + 1.2, 0.7); Game.sound.play("hit_metal", nose.x, nose.y, p.h + 1.0, 2.0)
		Game.classic.hurt_player(t.struck * 2.0); Game.classic.crime("ram", p.x, p.y)
	# What stands on the track does not stand there for long.
	if t.v < 0.8: return
	var fwd := Vector2.from_angle(p.yaw)
	var nose := Vector2(p.x, p.y) + fwd * p.car.L / 2
	for c: CarBody in Game.boxes_near(nose.x, nose.y, 9.0, p.car):
		if c.rail or c.solid_only or absf(c.h - p.h) > 2.0 or Game.now - _hit.get(c, -9.0) < 0.5: continue
		if CarBody.push_apart(p.x, p.y, p.yaw, p.car.L + 0.6, p.car.W, c).is_empty(): continue
		_hit[c] = Game.now
		var off := signf((Vector2(c.x, c.y) - Vector2(p.x, p.y)).cross(fwd)) * -1.0
		Game.crash.kick(c, fwd * float(t.v) * 1.15 + fwd.orthogonal() * -off * minf(5.0, t.v * 0.5), randf_range(-2.0, 2.0))
		if t.v > 3.0:
			Game.classic.damage(c, t.v * 9.0, "impact"); Game.classic.crime("ram", c.x, c.y)
			Game.sound.play("hit_metal", nose.x, nose.y, p.h + 1.0, -1.0); Game.fx.flash(nose.x, nose.y, p.h + 0.8, 0.25)
	if _hit.size() > 40: _hit.clear()
func _sit(t: Dictionary, _dt: float) -> void:
	var p := Game.player
	var stands: bool = t.v < 0.1 and t.dwell > 0.0
	if stands and not _stood:
		var q := Game.atlas.nearest(["stop", "station", "subway"], Vector2(p.x, p.y))
		if q and q.get("name", "") and Vector2(q.x - p.x, q.y - p.y).length() < 90.0: Bus.note.emit(q.name)
		if not ticket and _way > 80.0 and randf() < CHECK: _control()
	_stood = stands
func _control() -> void:
	var there := mini(FINE, Game.money)
	Game.money -= there
	Bus.banner.emit(Lang.t("Tickets, please"), Lang.t("%s for riding without one. Now you have one") % Game.money_text(FINE), "bad")
	ticket = true
	if there < FINE: Game.cameras.owed += FINE - there

# ---------- timetable ----------
## A stop or station: the others, nearest to the marker first, or by distance.
func timetable(q: Dictionary, from := 0) -> void:
	if Game.classic.level() >= 2: Bus.note.emit("The doors stay shut for a face like that."); return
	var here := Vector2(q.x, q.y)
	var mark: Vector2 = Game.route.marker
	var all := Game.places.list.filter(func(o: Dictionary) -> bool: return o.kind == "stop" and o != q)
	var to := mark if mark != Vector2.INF else here
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return to.distance_squared_to(Vector2(a.x, a.y)) < to.distance_squared_to(Vector2(b.x, b.y)))
	var o: Array[Array] = []
	for s: Dictionary in all.slice(from, from + 3):
		var d := here.distance_to(Vector2(s.x, s.y))
		o.append(["%s · %d min" % [label(s), minutes(d)], func() -> void: travel(q, s)])
	if all.size() > 3: o.append([Lang.t("Further stops"), func() -> void: timetable(q, from + 3 if from + 3 < all.size() else 0)])
	Game.places._ask(label(q), o, Lang.t("Every trip %s.") % Game.money_text(FARE) + (" " + Lang.t("Nearest to your marker first.") if mark != Vector2.INF else ""))
static func label(q: Dictionary) -> String: return q.name if q.get("name", "") else Game.jobs.place_name(q.x, q.y)
static func minutes(d: float) -> int: return 3 + ceili(d / 350.0)
func travel(from: Dictionary, to: Dictionary) -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or not Game.places.pay(FARE): return
	var hour: float = Game.world.hour + minutes(Vector2(from.x - to.x, from.y - to.y).length()) / 60.0
	if hour >= 24.0: Game.world.day += 1
	Game.world.set_hour(fmod(hour, 24.0))
	var at := Jobs.clear_spot(Vector3(to.x, to.y, to.h))
	p.stand(at.x, at.y, at.z, to.yaw)
	if Game.traffic: Game.traffic.set_focus(p.x, p.y, float(Settings.get_value("traffic_radius")), 0.0); Game.traffic.reseed()
	Game.places._been = to.id
	Game.sound.play("tram_bell", p.x, p.y, p.h + 1.0, -4.0)
	Bus.banner.emit(label(to), Daylight.clock_text(Game.world.hour), "")
	Game.save.due = true
