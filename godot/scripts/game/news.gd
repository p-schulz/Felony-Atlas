class_name News
extends RefCounted
## The city has a newspaper. What the player did during the day is on the front page the next
## morning, with a picture of the worst of it.

## What it is worth, headline, line below. {n}: how often, {where}: a place, {a}: the paper's guess.
const STORIES := {
	"wrecks": [9, "{n} vehicles in flames", "Insurers speak of a trend. Witnesses near {where} speak of one person."],
	"people": [8, "{n} people injured", "The pavement at {where} is considered part of the road by at least one driver."],
	"heat": [40, "Whole police force busy", "Calls about stolen bicycles will be answered next year."],
	"robber": [25, "Till raid at {where}", "The owner describes the suspect as polite, but in a hurry."],
	"burglar": [22, "Break-in at {where}", "The alarm did its job. Nobody else did."],
	"jam": [20, "Nothing moves", "Standing traffic from {where} on. Several drivers have moved in."],
	"tram": [30, "Tram on its own line", "Passengers report an unplanned but punctual journey."],
	"derail": [38, "Tram derailed at {where}", "A replacement bus is promised. It is stuck behind the tram."],
	"flash": [7, "Driver photographed {n} times", "The pictures are said to be good. The speed was not."],
	"tank": [45, "Army is missing a tank", "It was last seen in traffic near {where}, going with the flow."],
	"heli": [20, "Helicopter over the roofs", "Residents complain about the noise. The pilot could not be reached."],
	"race": [14, "Street race: police too slow", "The winner did not wait for the prize ceremony."],
	"mission": [12, "Phone booth still in use", "The operator is puzzled by bills nobody pays."],
	"props": [2, "{n} lamp posts and signs down", "The city orders in bulk from now on."],
	"escape": [16, "Wanted driver escapes", "Police: we know who it is not."],
	"arrest": [15, "Arrest at {where}", "Free again within minutes. The judge was having lunch."],
	"hospital": [10, "Mysterious patient at the hospital", "Walks in, pays, walks out. Nobody asks any more."],
	"rampage": [28, "One minute of chaos", "It was over before the first patrol arrived."],
	"stunt": [9, "Flying car near {where}", "The aviation authority is not responsible."],
	"drown": [11, "Swimmer overestimates themselves", "The water is not deep. It is deep enough."],
	"turf": [18, "New owners in {where}", "Rents are expected to be collected in person."],
	"rival": [20, "Old scores at {where}", "Both say the other one started it. Both have a list."],
	"heist": [60, "BANK ROBBED", "{where}: vault empty, coffee machine untouched."],
	"van": [32, "Armoured van opened", "The company calls it armoured in the wider sense."],
	"service": [10, "Unknown helper on duty", "Took patients, fares and fires. Left no name."],
	"gifts": [14, "{n} presents delivered", "Nobody ordered them. Several chimneys are blocked."],
	"package": [4, "{n} parcels found in odd places", "The courier says they were delivered."] }
const QUIET := [["Nothing happened", "The editors cannot explain it either."], ["Pigeon count finished", "There are many."], ["Construction site turns ten", "The mayor cut the ribbon again."], ["Bus on time", "Passengers were not prepared."], ["Survey: people like parks", "Dogs agree."], ["Phone booth to stay", "Someone keeps calling it."]]
const FILL := ["Lost: grey cat. Answers to nothing.", "The city will plant trees where the lamp posts were.", "Parking fees rise. Parking does not.", "Reader's letter: in my day the trams derailed properly.", "Chess club looks for someone who can lose.", "The fire brigade asks to keep hydrants free. And upright.", "Weather: some.", "For sale: getaway car, one owner, several drivers.", "Pigeons on the square: experts advise against bread.", "Speed cameras earn more than the opera."]

var tally := {}                    # what -> { n, where }
var paper := {}                    # { day, head, sub, items, pic }
var fresh := false
var _day := -1
var _best := 0.0
var _snap := {}                    # a picture to be taken: { t, worth }
var _pic := PackedByteArray()

func note(id: String, n := 1) -> void:
	if not STORIES.has(id) or Game.player == null or Game.jobs == null: return
	if not tally.has(id): tally[id] = { "n": 0, "where": "" }
	tally[id].n += n
	if tally[id].where == "" or randf() < 0.3: tally[id].where = _street(Game.player.x, Game.player.y)
	var w := worth(id)
	if w > _best * 1.25 + 4.0 and _snap.is_empty(): _best = w; _snap = { "t": 0.35 }
## Newspapers say streets, not metres from a phone booth.
static func _street(x: float, y: float) -> String:
	var l := Game.map.lane(Game.map.near_lane(x, y, 90.0, true))
	return l.name if l.get("name", "") else Game.world.package.manifest.get("title", "").get_slice(",", 0)
func worth(id: String) -> float: return STORIES[id][0] * (1.0 + (log(maxf(1.0, tally[id].n)) * 0.9 if "{n}" in STORIES[id][1] else 0.0))
func update(dt: float) -> void:
	var w := Game.world
	if _day < 0: _day = w.day
	if _snap:
		_snap.t -= dt
		if _snap.t <= 0.0: _snap = {}; _photo()
	if w.day != _day: _day = w.day; _print()
## The screen as it is, without the interface: small and grey, as newspapers are.
func _photo() -> void:
	if DisplayServer.get_name() == "headless" or Game.world.semantic: return
	var hud: CanvasItem = Game.main.hud
	var seen := hud.visible
	hud.visible = false
	await RenderingServer.frame_post_draw
	hud.visible = seen
	if Game.world.map == null: return
	var img: Image = Game.world.get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	var s := img.get_size()
	# The middle, clear of what is written at the edges.
	var cut := Vector2i(int(minf(s.x * 0.62, s.y * 0.62 * 1.7)), 0); cut.y = int(cut.x / 1.7)
	img = img.get_region(Rect2i((s - cut) / 2, cut))
	img.resize(400, 235, Image.INTERPOLATE_BILINEAR); img.convert(Image.FORMAT_L8)
	_pic = img.save_jpg_to_buffer(0.7)
static func _fill(t: String, q: Dictionary) -> String: return Lang.t(t).replace("{n}", str(q.n)).replace("{where}", q.where if q.where else Lang.t("the station"))
func _print() -> void:
	var ids := tally.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return worth(a) > worth(b))
	var r := RandomNumberGenerator.new()
	r.seed = hash([Game.world.day, Game.world.package.manifest.get("title", "")])
	paper = { "day": Game.world.day, "items": [], "pic": _pic }
	if ids and worth(ids[0]) >= 6.0:
		paper.head = _fill(STORIES[ids[0]][1], tally[ids[0]]); paper.sub = _fill(STORIES[ids[0]][2], tally[ids[0]])
		for id: String in ids.slice(1, 4): paper.items.append([_fill(STORIES[id][1], tally[id]), _fill(STORIES[id][2], tally[id])])
	else:
		var q: Array = QUIET[r.randi() % QUIET.size()]
		paper.head = Lang.t(q[0]); paper.sub = Lang.t(q[1]); paper.pic = PackedByteArray()
	var few := FILL.duplicate()
	if Game.story and Game.story.adrift(): paper.items.push_front(["", Lang.t(Story.ODDITIES[r.randi() % Story.ODDITIES.size()])])
	while paper.items.size() < 5: paper.items.append(["", Lang.t(few.pop_at(r.randi() % few.size()))])
	tally.clear(); _best = 0.0; _pic = PackedByteArray(); fresh = true
	Game.save.due = true
	Bus.note.emit("The newspaper is out. Kiosks have it, and so has the menu.")
static func title() -> String:
	var city := str(Game.world.package.manifest.get("title", "City")).get_slice(",", 0).get_slice(" (", 0)
	return Lang.t("%s Courier") % city

func capture() -> Dictionary: return { "tally": tally.duplicate(true), "paper": paper.duplicate(true), "fresh": fresh, "pic": _pic, "best": _best, "day": _day }
func restore(s: Dictionary) -> void:
	tally = s.get("tally", {}); paper = s.get("paper", {}); fresh = s.get("fresh", false); _pic = s.get("pic", PackedByteArray()); _best = s.get("best", 0.0); _day = s.get("day", -1)
