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
	"inside": [["There is a case behind a door {at}. It is on the wrong side of it.", "They leave the lights on for it. And three men."], ["Somebody {at} keeps my papers in a warm room. Fetch them.", "Knocking is optional. The people inside are not."]] }
const DONE: Array[String] = ["Good. I would say thank you, but I pay instead.", "That was quicker than the last one. The last one is still there.", "Clean enough. Take the money and the short way home.", "Nobody called me. That is the best review you get."]
const GRIPE: Array[String] = ["Then somebody else does it. They always say that, and then I call you again.", "I have already forgotten it. I am writing down that I have forgotten it.", "It happens. It does not happen for money."]
const TITLES := { "collect": "Lost Property", "repo": "Repossession", "debt": "Final Reminder", "tail": "Moving Target", "clear": "Eviction Notice", "stand": "Sitting Duck", "relay": "Three Signatures", "inside": "House Call" }

var level := 0
var _last := ""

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
	var n := 2 + mini(5, level / 3) + r.randi() % 2
	var guns: Array = ["pistol", "bat", "pistol"] if level < 4 else ["pistol", "smg", "pistol"] if level < 10 else ["smg", "shotgun", "rifle", "pistol"]
	var far := [120, 280 + mini(level * 15, 250)]
	var heat := minf(1.2 + level * 0.12, 3.6)
	var steps := []
	match kind:
		"collect": steps = [_go("Fetch the bag", far), _go("Bring the bag", far, { "color": "drop", "heat": heat, "pace": 5.0, "extra": 70 })]
		"repo": steps = [{ "type": "steal", "label": "Take the {car}", "guards": n - 1, "faction": foe, "guns": guns, "car": [["car"], ["van", "car"], ["truck", "van"]][r.randi() % 3] }, { "type": "deliver", "label": "Bring it back", "near": far, "heat": heat - 0.4 }]
		"debt": steps = [{ "type": "wreck", "label": "Destroy the {car}", "guards": n - 1, "faction": foe, "guns": guns }, { "type": "lose_heat", "min": heat, "label": "Lose the police" }]
		"tail": steps = [{ "type": "chase", "label": "Stop the car", "near": [70, 180], "hp": 80 + mini(level * 8, 140), "color_car": Game.story.data.factions[foe].color }]
		"clear": steps = [{ "type": "take_out", "n": n + 1, "faction": foe, "guns": guns, "label": "Clear the corner", "near": far }]
		"inside": steps = [{ "type": "fetch", "label": "Get the case from inside", "guards": n, "faction": foe, "guns": guns, "near": far }, _go("Bring it in", far, { "color": "drop", "heat": heat - 0.3 })]
		"stand": steps = [_go("Go to the meeting", far), { "type": "survive", "n": n + 3, "secs": 50 + mini(level * 3, 50), "faction": foe, "guns": guns, "label": "Stay alive" }]
		"relay": for i in 3: steps.append(_go("Stop %d of 3" % (i + 1), [130, 300], { "road": true, "r": 5.0, "pace": 9.0 + minf(level * 0.25, 4.0), "extra": 26 }))
	# Now and then it does not end there.
	if level >= 3 and kind in ["clear", "tail", "stand"] and r.randf() < 0.5: steps.append(_go("Take what they had", [0, 25])); steps.append(_go("Bring it in", far, { "color": "drop", "heat": heat }))
	var lines: Array = ASK[kind][r.randi() % ASK[kind].size()]
	var who: String = WHO[f]
	return { "id": "endless", "gen": true, "title": TITLES[kind], "giver": who, "intro": [[who, lines[0]], [who, lines[1]]], "steps": steps, "reward": roundi((260 + 70 * steps.size() + level * 45) / 10.0) * 10,
		"rep": { f: 1, foe: -1 }, "outro": [[who, DONE[r.randi() % DONE.size()]]], "gripe": [[who, GRIPE[r.randi() % GRIPE.size()]]], "then": _done }
static func _go(label: String, near: Array, more := {}) -> Dictionary:
	var s := { "type": "go", "label": label, "near": near }
	s.merge(more)
	return s
func _done() -> void:
	level += 1; Game.feats.note("endless"); Game.save.due = true
