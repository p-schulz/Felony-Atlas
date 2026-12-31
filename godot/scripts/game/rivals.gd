class_name Rivals
extends RefCounted
## Five people who got away once and did not leave it at that, one of each faction. Whoever takes enough
## of a faction's people out hears from theirs, later meets them in the street, and meets them again.
## A fixed cast (story.json) with a short memory: how often, who won, who owes whom.

const WHO := { "couriers": "kite", "garage": "anvil", "ring": "apex", "cartographers": "lot", "nightshift": "moth" }
static var AFTER: int = Balance.whole("people/rivals/after")  # of their people down, and one of them ran
const GUNS: Array[String] = ["pistol", "smg", "rifle"]
static var TWICE: int = Balance.whole("people/rivals/enough")  # caught that often they have had enough
static var FAR: float = Balance.num("people/rivals/away")  # m: got away
static var RULES: Dictionary = Balance.of("people/rivals")
const LINES := {
	"kite": ["You put six of us on the pavement. I was the seventh. I had the bicycle. I will be back with more than that.", "Delivery. Sign here.", "Wrong address. This time.", "Undeliverable. Returned to sender.", "Fine. You keep the street, I keep the other knee. Rosa says that is called an agreement."],
	"anvil": ["Six good people, and I am the one who ran. At my age. You will pay for the running.", "I brought tools.", "My back. We continue this when it stops.", "That was labour. Parts are extra.", "Enough. I have a workshop, two dogs and one lung. We are even."],
	"apex": ["Six down and you never looked in the mirror. I was in the mirror.", "Second lap.", "Tyres are gone. Not me.", "And that is the flag.", "You win. I am telling everybody it was the car."],
	"lot": ["I have measured where they fell. Six points, one line. It ends at you.", "You are standing where I expected you.", "A deviation. I will correct it.", "Within tolerance.", "The survey is closed. You may keep the ground you are standing on."],
	"moth": ["You turned six lights out. I was standing next to the switch.", "Do not look up. Too late.", "Too bright here.", "Good night.", "I am tired. Nobody in this trade gets to say that. You may keep the night."] }

var of := {}                       # faction -> { fell, state ("", "grudge", "even"), round, downs, due, took }
var fight := {}                    # { f, who, unit, officer, helpers, ran, t, off, label }
var _told := 0.0

func _init() -> void: for f: String in WHO: of[f] = { "fell": 0, "state": "", "round": 0, "downs": 0, "due": 0.0, "took": 0 }
static func _wait(what: String) -> float: return randf_range(RULES[what][0], RULES[what][1])
func on() -> bool: return not fight.is_empty()
static func name(who: String) -> String: return Lang.t(Story.data.characters[who].name)
func faction(who: String) -> String:
	for f: String in WHO: if WHO[f] == who: return f
	return ""
## Where things stand with one of them, in words; "" if there is nothing between them.
func about(who: String) -> String:
	var f := faction(who)
	if f == "" or of[f].state == "": return ""
	var o: Dictionary = of[f]
	if o.state == "even": return Lang.t("You are even.")
	var t := Lang.t("Wants to see you. You do not get to choose when.") if o.round == 0 else Lang.t("Still wears the bandage from last time.")
	if o.took: t += " " + Lang.t("Has %s of yours.") % Game.money_text(int(o.took))
	return t

## Someone of a gang went down (Classic.shot), or the rival themselves.
func fell(u: Classic.Unit) -> void:
	if on() and u.officer == fight.officer: _caught(); return
	if not of.has(u.side_of) or Game.session: return
	var o: Dictionary = of[u.side_of]
	o.fell += 1
	if o.state != "" or o.fell < AFTER: return
	o.state = "grudge"; o.due = _wait("first"); Game.save.due = true
	_say(WHO[u.side_of], 0)
func _say(who: String, i: int) -> void: Bus.say(who, LINES[who][i])
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if on(): _fight(dt); return
	if not k.on or Game.session or Game.sandbox.on or k.frozen() or Cinema.on: return
	for f: String in of: if of[f].state == "grudge": of[f].due -= dt
	_told -= dt
	if _told > 0.0: return
	_told = 2.0
	if Game.jobs.state == "active" or k.level() > 0 or p.aloft or p.swim or p.mode != PlayerBody.FOOT or p.h < Below.EDGE or Game.indoors.on() or Game.ride.on() or Game.boats.at_sea(): return
	for f: String in of: if of[f].state == "grudge" and of[f].due <= 0.0: come(f); return
func come(f: String) -> bool:
	var p := Game.player
	var near := Game.jobs._walks.filter(func(q: Dictionary) -> bool: var d := Vector2(q.x - p.x, q.y - p.y).length(); return d > 24.0 and d < 48.0 and absf(q.h - p.h) < 3.0)
	if near.is_empty(): return false
	var o: Dictionary = of[f]
	var who: String = WHO[f]
	var color := Color(str(Story.data.factions[f].color))
	var spot: Dictionary = near[randi() % near.size()]
	var u := Game.classic.add_gang(f, spot.x, spot.y, spot.h, 0, GUNS[mini(o.round, 2)])
	var c: Dictionary = Story.data.characters[who]
	u.officer.id = int(c.hurt if o.round else c.body[0]); u.officer.shirt_hex = ("0x" + str(c.body[1])).hex_to_int()
	u.hp = RULES.hits + RULES.hits_more * mini(o.round, 3); u.awake = true; u.cool = 1.5
	var helpers: Array[Classic.Unit] = []
	for i in 1 + mini(o.round, 2):
		var h := Game.classic.add_gang(f, spot.x + randf_range(-1.5, 1.5), spot.y + randf_range(-1.5, 1.5), spot.h, color.to_rgba32() >> 8)
		h.awake = true; h.cool = randf_range(1.5, 2.5); helpers.append(h)
	var label := Game.witness.tag(name(who), color.lightened(0.45))
	fight = { "f": f, "who": who, "unit": u, "officer": u.officer, "helpers": helpers, "ran": null, "t": 0.0, "off": 0.0, "label": label }
	Bus.banner.emit(name(who), Lang.t("has found you"), "bad")
	_say(who, 1)
	return true
func _fight(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	var o: PedBody = fight.officer
	var d := Vector2(o.x - p.x, o.y - p.y).length()
	fight.t += dt
	fight.label.position = World.to_godot(o.x, o.y, o.h + 2.4 * Game.size); fight.label.visible = not Game.world.semantic
	if not k.on: _end(300.0); return
	if fight.ran:
		if fight.ran not in k.others or d > FAR or fight.t > 24.0: _away()
		return
	if fight.unit not in k.others: _end(300.0); return      # the world took them, nobody else
	if fight.unit.hp <= 2:
		k.others.erase(fight.unit)
		fight.ran = Game.witness.runs(o, "go"); fight.ran.hp = 1; fight.t = 0.0
		o.aim = 0
		_say(fight.who, 2)
		return
	fight.off = fight.off + dt if d > 120.0 else 0.0
	if fight.off > 8.0: _end(_wait("lost_you")); Bus.note.emit(Lang.t("%s has lost you. For now.") % name(_last))
var _last := ""
## due: s until they come again.
func _end(due: float) -> void:
	of[fight.f].due = due; _last = fight.who
	Game.classic.others.erase(fight.unit)
	if is_instance_valid(fight.label): fight.label.queue_free()
	fight = {}; Game.save.due = true
func _away() -> void:
	of[fight.f].round += 1
	Bus.banner.emit(Lang.t("%s got away") % name(fight.who), Lang.t("They remember that."), "")
	Game.news.note("rival")
	_end(_wait("again"))
func _caught() -> void:
	var o: Dictionary = of[fight.f]
	var f: String = fight.f
	var who: String = fight.who
	var pays: int = RULES.pays * (mini(o.round, 3) + 1)
	var back := int(o.took)
	o.round += 1; o.downs += 1; o.took = 0
	Game.money += pays + back
	Game.news.note("rival")
	if o.downs >= TWICE:
		o.state = "even"; Game.story.earn(f, 2)
		_say(who, 4)
	Bus.banner.emit(Lang.t("%s is down") % name(who) + "  +" + Game.money_text(pays + back), Lang.t("It is settled.") if o.state == "even" else Lang.t("The hospital keeps nobody for long."), "good")
	_end(_wait("beaten"))
## The player went down while they were here.
func won() -> void:
	if not on(): return
	var o: Dictionary = of[fight.f]
	if fight.ran == null:
		var sum := clampi(int(Game.money * RULES.takes), 0, RULES.takes_most)
		Game.money -= sum; o.took += sum
		_say(fight.who, 3)
	for h: Classic.Unit in fight.helpers: Game.classic.others.erase(h)
	if fight.ran: Game.classic.others.erase(fight.ran)
	_end(_wait("again"))
func clear() -> void: if on(): if is_instance_valid(fight.label): fight.label.queue_free()
func capture() -> Dictionary: return of.duplicate(true)
func restore(s: Dictionary) -> void:
	for f: String in of: if s.get(f) is Dictionary: for k: String in of[f]: if s[f].has(k): of[f][k] = s[f][k] if of[f][k] is String else float(s[f][k]) if of[f][k] is float else int(s[f][k])
