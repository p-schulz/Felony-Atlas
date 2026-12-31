class_name Tipsy
## What a drink does: two minutes in which the street moves. One walks in curves, the wheel turns by
## itself, the picture is there twice, and running ends on the ground now and then. Every glass counts
## from the start again and makes it worse.

const LASTS := 120.0               # s after the last glass
const FADES := 12.0                # s of it in which it wears off
const MOST := 4
const WORDS: Array[String] = ["Cheers.", "The street moved. Slightly.", "Who put two streets there?", "The ground looks comfortable."]

var left := 0.0
var glasses := 0
var amount := 0.0                  # 0 .. 1, eased
var _t := 0.0
var _turns := 0.0                  # rad/s, for who walks where they look

func clear() -> void: left = 0.0; glasses = 0; amount = 0.0
func takes() -> bool:
	if glasses < MOST: return true
	Bus.note.emit("They think you have had enough. They are right.")
	return false
func drink(n: int) -> void:
	glasses = mini(MOST, glasses + n); left = LASTS; Deed.me(Deed.EAT); Game.weapons.sips = Deed.SECS[Deed.EAT]
	Game.sound.ui("click", -10.0)
	Bus.note.emit(WORDS[glasses - 1])
func state() -> String: return Lang.t("What will it be?") if glasses == 0 else Lang.t("Glasses: %d") % glasses
## -1 .. 1, never twice the same way.
func lean() -> float: return sin(_t * 0.9) * 0.6 + sin(_t * 0.53 + 1.0) * 0.4

func update(dt: float) -> void:
	if left <= 0.0 and amount <= 0.0: return
	if Game.classic.frozen(): clear(); return            # a night in a cell or a ward sobers up
	_t += dt
	left = maxf(0.0, left - dt)
	if left == 0.0 and glasses > 0: glasses = 0; amount = 0.0; Bus.note.emit("Sober again. The bill stays.")
	var want := (0.35 + 0.65 * (glasses - 1) / float(MOST - 1)) * minf(1.0, left / FADES) if glasses else 0.0
	amount = move_toward(amount, 0.0 if Cinema.on else want, dt * 0.3)
	var p := Game.player
	p.yaw += _turns * dt; _turns = 0.0
	if amount > 0.6 and p.mode == PlayerBody.FOOT and p.speed() > 3.0 and p.h > Below.EDGE and not p.air and not p.swim and not Game.tumble.active and randf() < dt * 0.1:
		var u := Vector2.from_angle(p.yaw)
		Game.tumble.start(u * p.speed(), Vector3(u.x, u.y, 0.4), 0.5, 1.2)

## The same intentions, less precisely.
func sway(i: Intent) -> Intent:
	if amount <= 0.0: return i
	var p := Game.player
	var o := Intent.new()
	for k: String in ["up", "down", "left", "right", "run", "brake", "face", "snap", "move", "steer", "lift", "gas", "gas_down"]: o.set(k, i.get(k))
	var by := lean() * amount
	if p.mode == PlayerBody.FOOT:
		o.move = i.move.rotated(by * 0.75); o.face = i.face + by * 0.2          # NAN stays NAN
		_turns = by * 0.9 if i.up and is_nan(i.face) else 0.0
	elif p.speed() > 2.0:
		var hand := float(i.left) - float(i.right) if is_nan(i.steer) else i.steer
		o.steer = clampf(hand + by * 0.4 * minf(1.0, p.speed() / 8.0), -1.0, 1.0)
	return o
