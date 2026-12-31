class_name Endless
extends RefCounted
## There is always work. Missions put together from the parts the story uses: who asks, who minds,
## what for and what goes wrong. They pay more and hurt more with every one that is done.

const WHO := { "couriers": "dispatch", "garage": "garage", "ring": "runner", "nightshift": "ilse", "cartographers": "tipster" }
const ASK := {
	"collect": [["Somebody left a bag {at}. It is mine now. It will be, once you have been there.", "They know it is missing. Do not walk slowly."], ["A drawer, an envelope, your hands: {at}.", "If anyone asks, you are the post. You nearly are."]],
	"repo": [["A {car} {at}. The owner stopped paying. I stopped asking.", "There is somebody next to it. There always is."], ["I sold a {car}. I do not have it yet. It is {at}.", "Bring it with all four wheels. I promised four."]],
	"debt": [["A {car} {at}. I want its owner to read about it in the paper.", "Do not stay to watch. Everybody stays to watch."], ["The {car} {at} is insured. I need it to need that.", "They have put people there. That tells you what it is worth."]],
	"tail": [["They are leaving right now, with my money on the back seat. {at}.", "Stop the car. Any speed, any angle."], ["Someone is driving round with a list. You are on it, by the way. {at}.", "I want that car to stop. The list burns by itself."]],
	"clear": [["A few people are standing {at} who should be standing somewhere else.", "Explain it to them. Use short words. Bring something loud."], ["My people cannot go to work because of those people {at}.", "I counted them twice. Take enough with you."]],
	"stand": [["Meet someone {at}. It is a trap. I would like to know whose.", "Stay alive until they run out of people. That is the whole plan."], ["Go {at} and look valuable.", "They will come. Then they will stop coming. Then you go home."]],
	"relay": [["Three stops, no questions, one clock. First one {at}.", "The clock is real. The other parts are flexible."], ["Everything today is late, so you are not. Start {at}.", "Three signatures. I do not care whose."]],
	"inside": [["There is a case behind a door {at}. It is on the wrong side of it.", "They leave the lights on for it. And three men."], ["Somebody {at} keeps my papers in a warm room. Fetch them.", "Knocking is optional. The people inside are not."]],
	"contract": [["{who}, in a {look}, {at}. I would like the name to stop coming up.", "If nobody calls the police, there is a bonus. If they do, there is a chase."], ["There is a photo in the booth. {who}, {look}. Usually {at}.", "Do not wave a gun about from across the street. People have eyes, and that one has legs."], ["{who} signed something that was mine to sign. {at}, {look}.", "Quietly pays better. Loudly pays too, which is the problem with this town."]],
	"visit": [["{who} has a desk and thinks that is protection. {at}, in a {look}.", "Go in, finish the conversation, come out. In that order."], ["{who} no longer goes outside. So you go inside: {at}.", "A {look}, in the last room. It is always the last room."]],
	"manners": [["{who} owes me and laughs about it. {at}, {look}.", "Fists or a bat. I want the laughing to stop, not the breathing."], ["Somebody has to explain interest rates to {who}. {at}.", "A {look}. No guns: dead people pay late. For hands only there is something on top."]],
	"smash": [["There are things standing {at} that somebody means to sell. I sell the same things.", "Now I would like to be the only one. Bring a bat, or a car you do not love."], ["A delivery came in {at}. It should have been mine, so it should be nobody's.", "Break all of it. Half of it is a discount."]],
	"raid": [["Someone runs a little business behind a door {at}. Without me.", "Go in and break the business. The door can stay."], ["What makes their money stands {at}, indoors, plugged in.", "Unplug it. With a bat."]],
	"errand": [["A folder {at}, behind the door. Somebody at a counter elsewhere is waiting for it.", "Pick it up, carry it over, put it on the counter. Read nothing."], ["They have my papers {at}. I have a buyer with a counter.", "In, out, across town, in again. You will see a lot of wallpaper."]],
	"parcels": [["Parcels, all for people who never open the door. So go in. First one {at}.", "Put them on the counter. The clock counts, I only watch it."], ["The regular driver has a cold. The parcels do not. Start {at}.", "To the counter, not to the doorstep. They complain about the doorstep."]] }
static var RULES: Dictionary = Balance.of("work/endless")
const DONE: Array[String] = ["Good. I would say thank you, but I pay instead.", "That was quicker than the last one. The last one is still there.", "Clean enough. Take the money and the short way home.", "Nobody called me. That is the best review you get."]
const GRIPE: Array[String] = ["Then somebody else does it. They always say that, and then I call you again.", "I have already forgotten it. I am writing down that I have forgotten it.", "It happens. It does not happen for money."]
const TITLES := { "collect": "Lost Property", "repo": "Repossession", "debt": "Final Reminder", "tail": "Moving Target", "clear": "Eviction Notice", "stand": "Sitting Duck", "relay": "Three Signatures", "inside": "House Call", "contract": "Cancelled Appointment", "visit": "Office Hours", "manners": "Payment Plan", "smash": "Fragile", "raid": "Closing Down Sale", "errand": "Paper Trail", "parcels": "Signed For" }
## What the phone offers: one of each.
const TRADES := {
	"contracts": { "name": "Contract", "kinds": ["contract", "visit", "manners"] },
	"wrecking": { "name": "Wrecking", "kinds": ["smash", "raid", "debt"] },
	"carrying": { "name": "Carrying", "kinds": ["errand", "parcels", "inside", "collect", "relay"] },
	"muscle": { "name": "Muscle", "kinds": ["clear", "stand", "tail", "repo"] } }
## What stands in the street to be broken. Not the showcases: those are the jewellers' own.
const GOODS: Array[String] = ["crates", "machines", "presses", "barrels"]
## Where goods stand behind a door.
const LAIRS := { "machines": "firm", "crates": "depot", "presses": "office" }

var level := 0
var _last := ""
var _had: Array[String] = []       # done lately

## One kind of a trade, not the one of last time.
func pick(trade: String) -> String:
	var l: Array = TRADES[trade].kinds.filter(func(k: String) -> bool: return k not in _had)
	if l.is_empty(): l = TRADES[trade].kinds
	return l[randi() % l.size()]
func make(kind := "", r: RandomNumberGenerator = null) -> Dictionary:
	if r == null: r = RandomNumberGenerator.new(); r.randomize()
	var fs := WHO.keys()
	var f: String = fs[r.randi() % fs.size()]
	# Those who like the player ask more often.
	for i in 2: var g: String = fs[r.randi() % fs.size()]; if Game.story.rep.get(g, 0) > Game.story.rep.get(f, 0): f = g
	var foe: String = fs[r.randi() % fs.size()]
	while foe == f: foe = fs[r.randi() % fs.size()]
	while kind == "": kind = ASK.keys()[r.randi() % ASK.size()]; if kind == _last: kind = ""
	_last = kind
	var n: int = RULES.people + mini(RULES.people_more, level / RULES.levels_per_person) + r.randi() % 2
	var guns: Array = ["pistol", "bat", "pistol"] if level < 4 else ["pistol", "smg", "pistol"] if level < 10 else ["smg", "shotgun", "rifle", "pistol"]
	var far := [120, RULES.far + mini(level * RULES.far_per_level, RULES.far_more)]
	var heat := minf(RULES.heat + level * RULES.heat_per_level, RULES.heat_most)
	var steps := []
	match kind:
		"collect": steps = [_go("Fetch the bag", far), _go("Bring the bag", far, { "color": "drop", "heat": heat, "pace": 5.0, "extra": 70 })]
		"repo": steps = [{ "type": "steal", "label": "Take the {car}", "guards": n - 1, "faction": foe, "guns": guns, "car": [["car"], ["van", "car"], ["truck", "van"]][r.randi() % 3] }, { "type": "deliver", "label": "Bring it back", "near": far, "heat": heat - 0.4 }]
		"debt": steps = [{ "type": "wreck", "label": "Destroy the {car}", "guards": n - 1, "faction": foe, "guns": guns }, { "type": "lose_heat", "min": heat, "label": "Lose the police" }]
		"tail": steps = [{ "type": "chase", "label": "Stop the car", "near": [70, 180], "hp": 80 + mini(level * 8, 140), "color_car": Game.story.data.factions[foe].color }]
		"clear": steps = [{ "type": "take_out", "n": n + 1, "faction": foe, "guns": guns, "label": "Clear the corner", "near": far }]
		"inside": steps = [{ "type": "fetch", "label": "Get the case from inside", "guards": n, "faction": foe, "guns": guns, "near": far }, _go("Bring it in", far, { "color": "drop", "heat": heat - 0.3 })]
		"contract":
			var alone := level < 4 or r.randf() < 0.5
			steps = [{ "type": "hit", "label": "Get rid of {who}", "near": far, "guards": 0 if alone else mini(4, n - 2), "faction": foe, "guns": guns, "way": "quiet", "bonus": 120 + level * 15 }, _go("Get away from there", [180, 380], { "r": 8.0 })]
		"visit": steps = [{ "type": "hit", "inside": true, "place": ["office", "firm", "office", "depot"][r.randi() % 4], "label": "Get rid of {who}", "near": far, "guards": n - 1, "faction": foe, "guns": guns }, { "type": "lose_heat", "min": heat, "label": "Lose the police" }]
		"manners": steps = [{ "type": "hit", "label": "Knock {who} down", "near": far, "guards": 0 if level < 3 else mini(3, n - 2), "faction": foe, "guns": ["bat"], "way": "melee", "bonus": 100 + level * 10 }]
		"smash": steps = [{ "type": "smash", "what": GOODS[r.randi() % GOODS.size()], "n": 3 + mini(4, level / 3), "label": "Break everything", "near": far, "guards": n - 2, "faction": foe, "guns": guns }, { "type": "lose_heat", "min": heat, "label": "Lose the police" }]
		"raid":
			var what: String = LAIRS.keys()[r.randi() % LAIRS.size()]
			steps = [{ "type": "smash", "inside": true, "what": what, "place": LAIRS[what], "n": 3 + mini(3, level / 4), "label": "Break everything", "near": far, "guards": n - 1, "faction": foe, "guns": guns }]
		"errand": steps = [{ "type": "fetch", "label": "Get the papers from inside", "near": far, "guards": mini(5, level / 3), "faction": foe, "guns": guns }, { "type": "hand_in", "label": "Put them on the counter", "near": far, "heat": heat - 0.6 if level >= 3 else 0.0 }]
		"parcels": for i in 3 + mini(2, level / 5): steps.append({ "type": "hand_in", "label": "Parcel %d: to the counter" % (i + 1), "near": [100, 320], "pace": 4.5 + minf(level * 0.12, 2.5), "extra": 45 })
		"stand": steps = [_go("Go to the meeting", far), { "type": "survive", "n": n + 3, "secs": 50 + mini(level * 3, 50), "faction": foe, "guns": guns, "label": "Stay alive" }]
		"relay": for i in 3: steps.append(_go("Stop %d of 3" % (i + 1), [130, 300], { "road": true, "r": 5.0, "pace": 9.0 + minf(level * 0.25, 4.0), "extra": 26 }))
	# Now and then it does not end there.
	if level >= 3 and kind in ["clear", "tail", "stand"] and r.randf() < 0.5: steps.append(_go("Take what they had", [0, 25])); steps.append(_go("Bring it in", far, { "color": "drop", "heat": heat }))
	var trade := ""
	for t: String in TRADES: if kind in TRADES[t].kinds: trade = t
	var more := 0
	for s: Dictionary in steps: if s.type in ["hit", "smash"]: more = RULES.special
	var lines: Array = ASK[kind][r.randi() % ASK[kind].size()]
	var who: String = WHO[f]
	return { "id": "endless", "gen": true, "trade": trade, "title": TITLES[kind], "giver": who, "intro": [[who, lines[0]], [who, lines[1]]], "steps": steps, "reward": roundi((RULES.base + RULES.per_step * steps.size() + more + level * RULES.per_level) / 10.0) * 10,
		"rep": { f: 1, foe: -1 }, "outro": [[who, DONE[r.randi() % DONE.size()]]], "gripe": [[who, GRIPE[r.randi() % GRIPE.size()]]], "then": _done.bind(kind) }
static func _go(label: String, near: Array, more := {}) -> Dictionary:
	var s := { "type": "go", "label": label, "near": near }
	s.merge(more)
	return s
func _done(kind := "") -> void:
	_had.append(kind)
	while _had.size() > 4: _had.pop_front()
	level += 1; Game.feats.note("endless"); Game.save.due = true
