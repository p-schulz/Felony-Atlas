class_name Magic
extends RefCounted
## Christmas magic. At Christmas two pedestrians in a hundred are dressed up as Santa Claus
## (osmcore::santa). Knock one over and it is yours for as long as the season lasts: the present
## cannon, the sleigh on call, and nothing hurts you or the sleigh.

const SLEIGH := 9                  # CarBody.service of a "heli" that is a sleigh: it flies the same way
const V := 32.0                    # m/s of a present
const R := 4.5
const DMG := 300.0

var has := false
var sleigh: CarBody

static func is_sleigh(c: CarBody) -> bool: return c != null and c.service == SLEIGH
func clear() -> void: has = false; sleigh = null
## Whether it works now: at Christmas, or all year with the cheat.
func on() -> bool: return has and Game.world.weather.xmas or Game.feats.on("yule")
## The present cannon, if it got lost.
func kit() -> void:
	if not Game.weapons.ammo.has("gift"): Game.weapons.give("gift", 1)
	Game.weapons.current = "gift"
## The coat belongs to it, except on duty with the police. A library from before has none.
var _worn := 0
func update() -> void:
	var now := 0 if Game.beat.on else 1 if on() else Game.feast.outfit()
	if now == _worn: return
	_worn = now
	if Game.view.has_method("set_outfit"): Game.view.set_outfit(now)
	elif Game.view.has_method("set_costume"): Game.view.set_costume(now == 1)
## Nothing hurts the player.
func shield() -> bool: return on() or is_sleigh(Game.player.car)
func safe(c: CarBody) -> bool: return is_sleigh(c) or Game.player != null and c == Game.player.car and shield()
func give(x: float, y: float, h: float) -> void:
	sparkle(x, y, h + 1.0, 60)
	Game.sound.play("sleigh_bells", x, y, h + 1.5, 2.0)
	Game.weapons.give("gift", 1); Game.weapons.current = "gift"
	Game.feats.note("santa")
	if has: return
	has = true; Game.save.due = true
	Bus.banner.emit(Lang.t("Christmas magic"), Lang.t("Santa is down. You are Santa now"), "")
	Bus.note.emit("Present cannon in hand. Work button or Caps Lock on foot: the sleigh. Again in the sleigh: deliveries.")

## The sleigh, next to the player if there is room, else right under them in the air.
func call_sleigh() -> bool:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or Game.classic.frozen() or Game.tumble.active or p.swim or p.soak > 0.0: return false
	if Game.below.on() or not Helis.open_sky(): Bus.note.emit("The reindeer need open sky."); return false
	if sleigh and Game.parked.has(sleigh): sparkle(sleigh.x, sleigh.y, sleigh.h + 1.0, 30); Game.parked.erase(sleigh)
	sleigh = Game.helis.deliver(true)
	if sleigh == null:
		sleigh = Game.helis.spawn(p.x, p.y, p.h + 7.0, p.yaw, 0xb01414)
		dress(sleigh); Game.parked.erase(sleigh)
		p.h += 7.0; p.enter(sleigh); p.aloft = true; p.spool = 1.0; p.air = false; p.vz = 0.0
		sleigh.lights_off = false; sleigh.used = true
	sleigh.curb = false
	if not Game.gifts.on: Bus.note.emit("Work button in the sleigh: deliver presents.")
	sparkle(sleigh.x, sleigh.y, sleigh.h + 1.0, 80)
	Game.sound.play("sleigh_bells", sleigh.x, sleigh.y, sleigh.h + 1.5, 0.0)
	return true
static func dress(c: CarBody) -> void: c.service = SLEIGH; c.color = 0xb01414; c.H = 2.2 * Game.size
## Left in the air it flies home.
func home(c: CarBody) -> void:
	sparkle(c.x, c.y, c.h + 1.0, 60)
	Game.sound.play("sleigh_bells", c.x, c.y, c.h, -2.0)
	if sleigh == c: sleigh = null
static func sparkle(x: float, y: float, h: float, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		var v := randf_range(1.0, 6.5)
		var tint: Color = [Color(1.0, 0.75, 0.2), Color(0.9, 0.06, 0.05), Color(0.1, 0.6, 0.15), Color(1, 1, 1)][randi() % 4]
		Game.fx.particles.add(Particles.SCRAP, Vector3(x, y, h), Vector3(cos(a) * v, sin(a) * v, randf_range(2.0, 7.5)), Vector2(0.09, 0.09), randf_range(1.2, 2.6), tint, 0.8, -9.0, 0.05)

## The cheat went on or off.
func changed() -> void:
	if on(): kit(); return
	Game.weapons.ammo.erase("gift")
	if Game.weapons.current == "gift": Game.weapons.current = "fist"

# ---------- the cannon ----------
## A present on its way: { vx, vy, vz } so that it comes down at `to` (h: its height).
static func lob(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector2(to.x - from.x, to.y - from.y)
	var t := maxf(0.25, d.length() / V)
	return Vector3(d.x / t, d.y / t, (to.z - from.z + 4.9 * t * t) / t)
func burst(x: float, y: float, h: float) -> void:
	if Game.gifts.takes(x, y, h): return
	Game.fx.explosion(x, y, h, 0.55)
	sparkle(x, y, h + 0.5, 50)
	Game.classic.blast(x, y, h + 0.4, R, DMG, Game.player.car, Shared.PRESENT)
	Game.classic.crime("explosive", x, y)
