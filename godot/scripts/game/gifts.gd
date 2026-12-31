class_name Gifts
extends Node3D
## The Christmas round: whoever wears the costume delivers. Presents go down chimneys, parcels to
## doors, thrown from the present cannon or brought in person. What arrives does not explode; what
## misses does. One clock for the round, every delivery adds to it, and the next round is longer.

const KIND := "gifts"
static var FIRST: int = Balance.whole("work/gifts/first")  # deliveries in the first round
static var MOST: int = Balance.whole("work/gifts/most")
const COLOR := { true: 0xff4a3a, false: 0x4ad06a }        # chimney, door
const NEAR := { true: 6.0, false: 4.0 }                   # m, for what is thrown
static var RULES: Dictionary = Balance.of("work/gifts")
const LINES: Array[String] = ["That is one. The list says there is more than one.", "They wanted a pony. It is socks. Move on.", "Good. Do not eat the biscuits, we have no time for biscuits.",
	"That one was not even good this year. I do not make the list.", "Somebody saw you. They will grow out of it.", "The reindeer say you fly like a delivery van."]

var on := false
var goal := {}                     # { x, y, h, roof, face }: where the next one goes
var i := 0
var n := 0
var rounds := 0                    # in a row
var _t := 0.0
var _limit := 0.0
var _sum := 0
var _told := false
var _left: Array[Node3D] = []      # parcels at the doors

func clear() -> void: _stop(); rounds = 0
## Jobs.fail: out of time, arrested, or Christmas is over.
func lost() -> void:
	_stop(); rounds = 0
	Bus.say("elf", "Then the rest gets it at Easter. I will tell them it was the weather.", true)
func _stop() -> void:
	on = false; goal = {}
	for q in _left: q.queue_free()
	_left.clear()

## The work button in the sleigh.
func toggle() -> void:
	if on: Game.jobs.fail(tr("You hung up the red coat.")); return
	start()
func start() -> bool:
	if not Game.magic.on(): Bus.note.emit("Only Santa delivers these."); return false
	if Game.jobs.state == "active": Bus.note.emit("One job at a time."); return false
	var p := Game.player
	n = mini(MOST, FIRST + rounds * 2); i = 0; _t = 0.0; _sum = 0; _told = false
	_stop()
	if not _next(Vector2(p.x, p.y)): Bus.note.emit("Nothing to do right now."); return false
	_limit = _time(Vector2(p.x, p.y)) + RULES.start
	on = true
	Game.magic.kit()
	Game.jobs.state = "active"
	Game.jobs.job = { "kind": KIND, "owner": self, "title": "Christmas round", "who": "elf", "steps": [], "i": 0, "time": 0.0, "limit": _limit, "reward": 0 }
	Bus.banner.emit(tr("Christmas round"), tr("%d deliveries. Chimneys and doors") % n, "")
	if rounds == 0: Bus.said.emit([{ "who": "elf", "text": "You have the coat, so you have the job. The last one is lying in the street, I heard." },
		{ "who": "elf", "text": "Presents go down the chimney, parcels to the door. Use the cannon or your hands. Aim well: what misses goes off." }], true)
	else: Bus.say("elf", "Next sack. It is heavier. So is everybody after Christmas dinner.", true)
	return true
func _time(from: Vector2) -> float: return RULES.each + from.distance_to(Vector2(goal.x, goal.y)) / RULES.pace

# ---------- where to ----------
## Chimneys and doors take turns, not strictly. False: there are no houses.
func _next(from: Vector2) -> bool:
	var roof := randf() < 0.6
	for far: Vector2 in [Vector2(70.0, 260.0), Vector2(30.0, 500.0)]:
		for k in 40:
			var q := Game.jobs._pick(Game.jobs.lanes(), from.x, from.y, far.x, far.y)
			if q.is_empty(): return false
			var g := house(q, roof if k < 25 else not roof)
			if g: goal = g; return true
	return false
## The house beside this lane: its roof or its doorstep. {}: there is none, or no way to it.
static func house(q: Dictionary, roof: bool) -> Dictionary:
	var m := Game.map
	var lane := Vector2(q.x, q.y)
	var lim := Game.world.half - 25.0
	var first := 1.0 if randf() < 0.5 else -1.0
	for s: float in [first, -first]:
		var dir := Vector2.from_angle(q.yaw + PI / 2) * s
		for a in range(6, 50):
			var at := lane + dir * a * 0.5
			if absf(at.x) > lim or absf(at.y) > lim: break
			if not m.shot_blocked(at.x, at.y, q.h + 1.5): continue
			var top := _top(at + dir * 1.5, q.h)
			if top < q.h + 3.0: break              # a fence, a lorry, a wall
			if not roof:
				var step := at - dir * 1.1
				var h := m.height(step.x, step.y, q.h + 0.3, 1.2)
				if is_nan(h) or m.near_lane(step.x, step.y, 1.8, false) >= 0 or not Jobs.roomy(m, step.x, step.y, h) or m.nav_path(lane.x, lane.y, step.x, step.y).is_empty(): break
				return { "x": step.x, "y": step.y, "h": h, "roof": false, "face": dir.angle() }
			var deep := 1.5
			while deep < 24.0 and _top(at + dir * (deep + 1.0), q.h) > q.h + 3.0: deep += 1.0
			if deep < 5.0: break
			var mid := at + dir * minf(deep * 0.5, 7.0)
			var tip := _top(mid, q.h)
			if tip < q.h + 3.0 or tip > q.h + 80.0: break        # a courtyard, or a tower
			return { "x": mid.x, "y": mid.y, "h": tip, "roof": true, "face": dir.angle() }
	return {}
## The top of what stands here, over a street at `h`.
static func _top(at: Vector2, h: float) -> float:
	var g := Game.map.height(at.x, at.y, h + 150.0, 0.8)
	if not is_nan(g) and g > h + 2.0: return g
	var up := h
	while up < h + 120.0 and Game.map.shot_blocked(at.x, at.y, up + 1.5): up += 1.5
	return up

# ---------- delivering ----------
## Whether this is where the next one goes: the cannon then neither alarms anyone nor looks for a target.
func aimed(to: Vector2) -> bool: return on and to.distance_to(Vector2(goal.x, goal.y)) < NEAR[goal.roof]
## A present comes down here. True: it is where it belongs, and stays in one piece.
func takes(x: float, y: float, h: float) -> bool:
	if not on: return false
	var there := aimed(Vector2(x, y))
	if there and (h > goal.h - 4.0 if goal.roof else h > goal.h - 3.0 and h < goal.h + 9.0): _deliver(); return true
	if not _told: _told = true; Bus.say("elf", "Through the chimney, not through the wall." if there else "That one was not on the list. Neither was the explosion.")
	return false
func _deliver() -> void:
	var at := Vector2(goal.x, goal.y)
	var pay: int = (RULES.chimney if goal.roof else RULES.door) + rounds * RULES.per_round
	Game.money += pay; _sum += pay; i += 1
	Magic.sparkle(goal.x, goal.y, goal.h + 0.6, 45)
	Game.sound.play("sleigh_bells", goal.x, goal.y, goal.h + 1.0, -2.0)
	if not goal.roof:
		var node := Game.weapons.model("present%d" % (i % 3))
		node.scale = Vector3.ONE * 2.2
		add_child(node)
		node.position = World.to_godot(goal.x, goal.y, goal.h + 0.12); node.rotation.y = goal.face
		_left.append(node)
	Game.feats.note(KIND); Game.save.due = true
	if i >= n: _round(); return
	Bus.note.emit(tr("Delivered: %d of %d") % [i, n] + " · +" + Game.money_text(pay))
	if i % 2 == 1 and randf() < 0.7: Bus.say("elf", LINES[randi() % LINES.size()])
	if not _next(at): _round(); return
	_limit += _time(at); Game.jobs.job.limit = _limit
func _round() -> void:
	rounds += 1
	var best: Dictionary = Game.duty.best
	best[KIND] = maxi(best.get(KIND, 0), rounds)
	var more: int = RULES.sack + RULES.sack_more * rounds + roundi(maxf(0.0, _limit - _t)) * RULES.per_s
	Game.money += more
	on = false; goal = {}
	Bus.banner.emit("+" + Game.money_text(_sum + more), tr("Sack empty") + " · " + tr("%d in a row") % rounds, "good")
	Bus.say("elf", "All delivered. Nobody will ever know it was you, that is the deal. Work button for the next sack.", true)
	Game.jobs._end()

func update(dt: float) -> void:
	if not on: return
	if Game.jobs.job.get("kind", "") != KIND: _stop(); return
	if not Game.magic.on(): Game.jobs.fail(tr("Christmas is over.")); return
	if not Game.feats.on("clock"): _t += dt
	Game.jobs.job.time = _t
	if _t > _limit: Game.jobs.fail("Out of time."); return
	# In person: on the doorstep, or right over the chimney.
	var p := Game.player
	var d := Vector2(p.x, p.y).distance_to(Vector2(goal.x, goal.y))
	var there: bool = d < 4.5 and p.h > goal.h - 1.5 and p.h < goal.h + 5.0 if goal.roof else d < 1.8 and p.mode == PlayerBody.FOOT and absf(p.h - goal.h) < 2.0
	if there: _deliver()
func target() -> Dictionary:
	if goal.is_empty(): return { "hidden": true, "x": 0.0, "y": 0.0, "h": 0.0, "color": 0, "label": "", "booth": false }
	return { "x": goal.x, "y": goal.y, "h": goal.h, "color": COLOR[goal.roof], "booth": false,
		"label": (tr("Present: down the chimney") if goal.roof else tr("Parcel: to the door")) + " · %d/%d" % [i + 1, n] }
