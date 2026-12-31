class_name Town
extends Node3D
## What the things of core/src/gen/town.cpp are good for: a car wash takes the blood and a star off,
## sheds and tents hide who is inside, and at a taxi rank one is driven for once.

const SOAP := 6.0                  # s in the wash
static var PRICE: int = Balance.whole("money/prices/wash")
const DRY := 90.0                  # s until it helps with the police again
const NEAR := 1.7                  # m to the door of a shed
const LOOK := 3.2                  # m: closer than this an officer looks inside

var huts: Array = []
var hut := {}                      # the one the player sits in
var bath := {}                     # { q, car, t }
var _dry := -1e9
var _looked := {}                  # officers who had their look

func setup() -> void:
	clear()
	huts = Game.world.objects.get("huts", [])
func clear() -> void:
	huts = []; hut = {}; bath = {}; _dry = -1e9; _looked.clear()
func hidden() -> bool: return not hut.is_empty()
func washing() -> bool: return not bath.is_empty()
## Keys do nothing while the brushes turn or somebody holds their breath.
func holds() -> bool: return washing() or hidden()

# ---------- hiding ----------
func near() -> Dictionary:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.swim or Game.tumble.active: return {}
	for q: Dictionary in huts:
		if absf(q.x - p.x) < NEAR and absf(q.y - p.y) < NEAR and absf(q.h - p.h) < 1.2: return q
	return {}
func use() -> bool:
	if washing(): return true
	if hidden(): leave(); return true
	var q := near()
	if q.is_empty(): return false
	var p := Game.player
	hut = q; _looked.clear()
	p.vx = 0.0; p.vy = 0.0
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -9.0, 1.2)
	Bus.note.emit("In a tent. Do not breathe so loudly." if q.get("kind", "") == "tent" else "Among rakes and flowerpots. Nobody looks here first.")
	return true
func leave() -> void:
	if not hidden(): return
	var q := hut
	hut = {}
	Game.player.stand(q.x, q.y, q.h, q.yaw)
	Game.sound.play("door_open", q.x, q.y, q.h + 1.0, -9.0, 1.2)
func _sit() -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or Game.classic.frozen() or Game.tumble.active: hut = {}; return
	p.vx = 0.0; p.vy = 0.0
	if Game.classic.heat <= 0.0: return
	for u in Game.classic.police:
		if u.officer == null or u.leaving or _looked.has(u): continue
		if Vector2(u.officer.x - p.x, u.officer.y - p.y).length() > LOOK: continue
		_looked[u] = true
		# One of three opens the door. Who saw the player go in does so every time.
		if Game.classic.seen < 4.0 or Game.rng.randf() < 0.33: leave(); Game.classic.spotted(); Bus.note.emit("They looked inside."); return

# ---------- washing ----------
func counter(q: Dictionary) -> void:
	var c := Game.player.car
	if c == null: return
	if c.is_two_wheeled() or c.type not in ["car", "van"]: Bus.note.emit("Cars only. The brushes have opinions about the rest."); return
	var sub := Lang.t("Wax costs nothing. There is no wax.")
	if Game.classic.heat > 0.0: sub = Lang.t("They look for a car. After this it is a cleaner one.")
	Game.places._ask(Game.places.title(q), [[Lang.t("Once with everything") + " · " + Game.money_text(PRICE), func() -> void: if Game.places.pay(PRICE): bath = { "q": q, "car": c, "t": 0.0 }]] as Array[Array], sub)
func _scrub(dt: float) -> void:
	var c: CarBody = bath.car
	var q: Dictionary = bath.q
	if Game.player.car != c or c.wreck or c.burn > 0.0: bath = {}; Game.sound.flow(Vector3.ZERO, 0.0); return
	bath.t += dt
	var u := Vector2.from_angle(q.yaw)
	var s: float = clampf(bath.t / SOAP, 0.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(q.x, q.y) + u * lerpf(-3.4, 3.4, s) + u.orthogonal() * side * 1.75
		var v := -u.orthogonal() * side * 3.0
		for i in 3: Game.fx.spray(at.x, at.y, q.h + 0.5 + i * 0.8, Vector3(v.x, v.y, 0.4), dt * 90.0)
		# Foam in the first half.
		for i in Game.fx.particles.many(dt * 70.0 if s < 0.5 else 0.0): Game.fx.particles.add(Particles.SMOKE, Vector3(at.x + v.x * 0.2, at.y + v.y * 0.2, q.h + randf_range(0.5, 1.7)), Vector3(v.x * 0.3, v.y * 0.3, 0.1), Vector2(0.15, 0.4), 1.6, Color(0.95, 0.97, 1.0, 0.8), 2.0, -0.2, 0.05)
	Game.sound.flow(Vector3(q.x, q.y, q.h), 0.8)
	if bath.t < SOAP: return
	bath = {}
	Game.sound.flow(Vector3.ZERO, 0.0)
	c.blood_m = 0.0
	Bus.note.emit(_rinse())
func _rinse() -> String:
	var k := Game.classic
	var p := Game.player
	if k.heat <= 0.0: return Lang.t("Clean. For now.")
	if k.seen < 2.0 or k._witnessed(p.x, p.y): return Lang.t("They saw that.")
	if Game.now - _dry < DRY: return Lang.t("It cannot get cleaner than clean.")
	_dry = Game.now
	k.heat = 0.0 if k.heat < 2.0 else k.heat - 1.0
	return Lang.t("The blood is off. So is the description.") if k.heat <= 0.0 else Lang.t("One star down the drain.")

# ---------- taxi ranks ----------
static func fare(d: float) -> int: return 5 + 2 * ceili(d / 100.0)
func rank(q: Dictionary) -> void:
	if Game.classic.level() >= 2: Bus.note.emit("The driver locks the doors from inside."); return
	var stands := Game.parked.near(q.x, q.y, 26.0).any(func(c: CarBody) -> bool: return c.service == 1 and not c.wreck)
	if not stands: Bus.note.emit("No taxi here. Somebody must have taken them all."); return
	_where_to(q, Game.places.title(q), 0)
## From anywhere, by scanner: it costs a little more and comes to where the player stands.
const CALLED := 10
func call_taxi() -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.swim or Game.below.on() or Game.indoors.on() or Game.classic.frozen(): Bus.note.emit("No taxi comes here."); return
	if Game.classic.level() >= 2: Bus.note.emit("No taxi comes for a face from the news."); return
	Game.places._at = { "x": p.x, "y": p.y }
	_where_to({ "x": p.x, "y": p.y }, tr("Taxi"), CALLED)
func _where_to(q: Dictionary, head: String, extra: int) -> void:
	var here := Vector2(q.x, q.y)
	var goals: Array[Array] = []       # text, x, y
	var mark: Vector2 = Game.route.marker
	if mark != Vector2.INF: goals.append([Lang.t("To the marker"), mark.x, mark.y])
	var job := Game.jobs.target() if Game.jobs.has_method("target") else {}
	if job and not job.get("booth", false): goals.append([Lang.t("To the job"), job.x, job.y])
	var home := Game.places.nearest("house", true)
	if home: goals.append([Lang.t("Home"), home.x, home.y])
	var shop := Game.places.nearest("garage")
	if shop: goals.append([Lang.t("Garage"), shop.x, shop.y])
	var o: Array[Array] = []
	for g in goals:
		var at := Vector2(g[1], g[2])
		var d := here.distance_to(at)
		if d < 60.0 or o.size() >= 4: continue
		var cost := fare(d) + extra
		o.append(["%s · %s" % [g[0], Game.money_text(cost)], func() -> void: go(q, at, cost)])
	Game.places._ask(head, o, Lang.t("The meter runs already.") if o else Lang.t("Where to? Put a marker on the map first."))
func go(q: Dictionary, to: Vector2, price: int) -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT: return
	var spot := Game.atlas.door(to.x, to.y)
	if spot.is_empty(): Bus.note.emit("No road leads there. Not for this money."); return
	if not Game.places.pay(price): return
	Game.world.pass_time((2 + ceili(Vector2(q.x, q.y).distance_to(to) / 400.0)) / 60.0)
	var at := Jobs.clear_spot(Vector3(spot.x, spot.y, spot.h))
	p.stand(at.x, at.y, at.z, spot.get("yaw", p.yaw))
	if Game.traffic: Game.traffic.set_focus(p.x, p.y, float(Settings.get_value("traffic_radius")), 0.0); Game.traffic.reseed()
	Game.main.snap_camera()
	Game.sound.play("door_shut", p.x, p.y, p.h + 1.0, -4.0)
	Bus.banner.emit(Game.jobs.place_name(p.x, p.y), Daylight.clock_text(Game.world.hour), "")
	Game.save.due = true

func update(dt: float) -> void:
	if hidden(): _sit()
	if washing(): _scrub(dt)
