class_name Heist
extends RefCounted
## A bank in stages: look round, get a van, get the tools, decide how, and then go in. The longer
## one stays at the vault, the more there is to carry and the more police to explain it to.

static var PER_S: int = Balance.whole("money/heist/per_s")  # money for each second at the vault
static var SHARE: float = Balance.num("money/heist/share")  # each of the crew's
static var REST: int = Balance.whole("money/heist/rest")  # days until there is something in it again
static var JOB: Dictionary = Balance.of("money/heist")

var bank := ""                     # the one it is about
var van := false
var tools := false
var quiet := false
var robbed := {}                   # id -> day

func counter(q: Dictionary) -> void:
	var pl := Game.places
	var o: Array[Array] = []
	if robbed.has(q.id) and Game.world.day - robbed[q.id] < REST: Bus.note.emit("They are still counting what is left."); return
	if not Game.classic.on: Bus.note.emit("A bank. It has your money and an opinion of you."); return
	if Game.jobs.state == "active": Bus.note.emit("One thing at a time."); return
	if bank != q.id:
		o.append([Lang.t("Look round, slowly"), func() -> void:
			bank = q.id; Game.save.due = true
			Bus.said.emit([{ "who": "self", "text": "Two cameras, one guard, a vault door behind the counter. The guard does crosswords." }, { "who": "self", "text": "It needs a van nobody misses, and something for the door. Then I come back." }], false)])
		pl._ask(pl.title(q), o, Lang.t("A lot of money lives here."))
		return
	if not van: o.append([Lang.t("First: a van"), func() -> void: _prep("van")])
	if not tools: o.append([Lang.t("First: the tools"), func() -> void: _prep("tools")])
	if van and tools:
		o.append([Lang.t("Go in by day, loudly"), func() -> void: go(q, false)])
		if Game.world.hour >= 22.0 or Game.world.hour < 5.0: o.append([Lang.t("Go in now, quietly"), func() -> void: go(q, true)])
	pl._ask(pl.title(q), o, Lang.t("Everything is ready. At night it takes longer and starts quieter. People to hold the door help.") if van and tools else Lang.t("Van: %s. Tools: %s.") % [Lang.t("ready") if van else Lang.t("missing"), Lang.t("ready") if tools else Lang.t("missing")])
func _prep(what: String) -> bool:
	var m := { "id": "heist_" + what, "gen": true, "giver": "garage", "reward": 0, "rep": {}, "gripe": [["garage", "Then the bank stays closed. For you. For others it opens at nine."]] }
	if what == "van":
		m.merge({ "title": "A Van Nobody Misses", "intro": [["garage", "For what you are planning, and I do not know what you are planning: the {car} {at}."], ["garage", "Bring it to me. It gets new plates and a boring colour."]],
			"steps": [{ "type": "steal", "label": "Take the {car}", "car": ["van"] }, { "type": "deliver", "label": "Bring the van to the garage", "near": [140, 320], "heat": 0.8 }],
			"outro": [["garage", "It says 'Pest control' now. Nobody looks twice at that."]], "then": func() -> void: van = true; Game.save.due = true })
	else:
		m.merge({ "title": "Something for the Door", "intro": [["garage", "The Night Shift keeps a thermal lance as evidence. In a bag. {at}."], ["garage", "They stand round it because it is warm. Ask nicely or do not ask."]],
			"steps": [{ "type": "take_out", "n": 4, "faction": "nightshift", "guns": ["pistol", "pistol", "smg"], "label": "Take the tools off the Night Shift", "near": [120, 300] }, { "type": "go", "label": "Pick up the bag", "near": [0, 25] }],
			"outro": [["garage", "Four thousand degrees. Point it away from the money."]], "then": func() -> void: tools = true; Game.save.due = true })
	return Game.story.start(m, true)
func go(q: Dictionary, silent: bool) -> bool:
	quiet = silent
	var n := Game.crew.list.size()
	var secs: float = (JOB.quiet if silent else JOB.loud) * (1.0 - JOB.crew_faster * n)
	var fixed := { "x": q.x, "y": q.y, "h": q.h }
	var m := { "id": "heist", "gen": true, "title": "Withdrawal", "giver": "self", "reward": 0, "rep": {}, "gripe": [["self", "The van is gone, the tools are gone, and the guard finished the crossword."]],
		"intro": [["self", "In through the front. It is the only door with a mat."] if not silent else ["self", "The alarm goes to the station when the door gives. Until then it is just warm in here."]],
		"steps": [{ "type": "go", "label": "To the vault", "fixed": fixed, "r": 3.0 },
			{ "type": "hold", "label": "At the vault", "fixed": fixed, "r": 6.0, "secs": secs, "least": 15.0, "pay": PER_S * (1.0 + JOB.crew_more * n), "alarm": 0.72 if silent else 0.0, "peak": 3.2 if silent else 4.2, "done": [["self", "That is as much as fits. Out."]] },
			{ "type": "lose_heat", "min": 3.0 if silent else 3.6, "label": "Lose the police", "say": [["scanner", "All units: bank robbery. Suspects are leaving in a hurry and in a van that says 'Pest control'."]] },
			{ "type": "go", "label": "Divide it up", "near": [120, 320], "color": "drop", "say": [["self", "Quiet again. Somewhere to count: {at}."]] }],
		"outro": [["self", "It is less than it looks like in films, and more than I have ever carried."]], "then": func() -> void: _split(q) }
	if not Game.story.start(m, true): return false
	van = false; tools = false; robbed[q.id] = Game.world.day; bank = ""; Game.save.due = true
	return true
func _split(q: Dictionary) -> void:
	var sum: int = Game.jobs.job.reward
	var share := roundi(sum * SHARE) * Game.crew.list.size()
	if share: Game.money -= share; Bus.note.emit(Lang.t("Your crew's share: %s") % Game.money_text(share))
	Game.feats.note("heist", maxi(1, sum / 1000))
	robbed[q.id] = Game.world.day
func capture() -> Dictionary: return { "bank": bank, "van": van, "tools": tools, "robbed": robbed.duplicate() }
func restore(s: Dictionary) -> void: bank = s.get("bank", ""); van = s.get("van", false); tools = s.get("tools", false); robbed = s.get("robbed", {})
