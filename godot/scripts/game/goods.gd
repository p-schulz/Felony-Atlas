class_name Goods
extends RefCounted
## Buy where it is cheap, sell where it is not. Every trader has their own prices, new ones every
## day; one of them is always short of something. What is not carried by a vehicle fits in pockets.

const LIST := {                    # usual price, how far prices go up and down
	"pretzels": { "name": "Pretzels", "price": 8, "swing": 0.5 }, "smokes": { "name": "Cigarettes", "price": 40, "swing": 0.45 },
	"phones": { "name": "Phones", "price": 160, "swing": 0.4 }, "watches": { "name": "Watches", "price": 420, "swing": 0.5 },
	"gold": { "name": "Jewellery", "price": 320, "swing": 0.4, "loot": true } }            # not for sale, only wanted
const HOLDS := { "": 8, "bicycle": 12, "scooter": 10, "motorcycle": 14, "car": 40, "van": 110, "truck": 180, "bus": 160, "trailer": 90, "caravan": 60 }
const HOT: Array[String] = ["phones", "watches", "gold"]
const TRAP := 0.07                 # chance that a sale of the hot half is watched
var have := {}                     # good -> { n, paid }
var made := 0

static func rate(q: Dictionary, good: String, day := -1) -> int:
	if day < 0: day = Game.world.day
	var g: Dictionary = LIST[good]
	var r := hash([q.id, good, day, 3]) % 1000 / 1000.0
	var k: float = 1.0 + (r * 2.0 - 1.0) * g.swing
	# Wanted today: one good at one trader fetches a lot more.
	if hash([q.id, day, 9]) % LIST.size() == LIST.keys().find(good): k += 0.35 if hash([q.id, day, 4]) % 2 else -0.3
	return maxi(1, roundi(g.price * maxf(0.3, k)))
func count() -> int:
	var n := 0
	for g: String in have: n += have[g].n
	return n
## A vehicle of one's own close by carries more.
func room() -> int:
	var p := Game.player
	var extra := 0
	var most: int = HOLDS["van" if Game.feats.on("pockets") else ""]
	for c: CarBody in Game.parked.near(p.x, p.y, 16.0): if c.used and not c.wreck: most = maxi(most, HOLDS.get(c.type, 8)); extra = maxi(extra, HOLDS[c.type] if Trailers.is_trailer(c.type) else 0)
	# A warehouse of one's own nearby is the largest pocket of all.
	for q in Game.places.list: if q.kind == "depot" and Game.trade.firms.has(q.id) and Vector2(q.x - p.x, q.y - p.y).length() < 400.0: most = maxi(most, HOLDS.truck); break
	return maxi(0, most + (extra if most > extra else 0) - count())
func trader(q: Dictionary) -> void:
	var o: Array[Array] = []
	for g: String in LIST:
		var mine: int = have[g].n if have.has(g) else 0
		if LIST[g].has("loot") and not mine: continue
		o.append(["%s · %s%s" % [Lang.t(LIST[g].name), Game.money_text(rate(q, g)), " · " + Lang.t("you have %d") % mine if mine else ""], func() -> void: deal(q, g)])
	Game.places._ask(Game.places.title(q), o, _tip(q))
## Where something one could buy here is worth most.
func _tip(q: Dictionary) -> String:
	var best := 0.0
	var text := ""
	for o in Game.places.list:
		if o.kind != "trader" or o == q: continue
		for g: String in LIST:
			if LIST[g].has("loot"): continue
			var gain := float(rate(o, g)) / rate(q, g)
			if gain > best: best = gain; text = Lang.t("They say %s fetch %s at %s.") % [Lang.t(LIST[g].name), Game.money_text(rate(o, g)), Ride.label(o)]
	return text + " " + Lang.t("Room for %d more.") % room()
func deal(q: Dictionary, g: String) -> void:
	var price := rate(q, g)
	var most := mini(room(), Game.money / price)
	var mine: int = have[g].n if have.has(g) else 0
	var o: Array[Array] = []
	if LIST[g].has("loot"): most = 0
	if most >= 1: o.append([Lang.t("Buy %d") % 1 + " · " + Game.money_text(price), func() -> void: buy(q, g, 1); deal(q, g)])
	if most >= 2: o.append([Lang.t("Buy %d") % most + " · " + Game.money_text(price * most), func() -> void: buy(q, g, most); deal(q, g)])
	if mine: o.append([Lang.t("Sell %d") % mine + " · " + Game.money_text(price * mine), func() -> void: sell(q, g)])
	o.append([Lang.t("Something else"), func() -> void: trader(q)])
	Game.places._ask(Lang.t(LIST[g].name) + " · " + Game.money_text(price), o, (Lang.t("You paid %s each.") % Game.money_text(roundi(have[g].paid)) + " " if mine else "") + Lang.t("Usually about %s.") % Game.money_text(LIST[g].price))
func buy(q: Dictionary, g: String, n: int) -> void:
	var price := rate(q, g)
	n = mini(n, mini(room(), Game.money / price))
	if n < 1: return
	Game.money -= n * price
	if not have.has(g): have[g] = { "n": 0, "paid": 0.0 }
	have[g].paid = (have[g].paid * have[g].n + float(price) * n) / (have[g].n + n); have[g].n += n
	Game.sound.ui("click", -4.0); Game.save.due = true
## Stolen: as much as there is room for. How many it were.
func grab(g: String, n: int) -> int:
	n = mini(n, room())
	if n < 1: return 0
	if not have.has(g): have[g] = { "n": 0, "paid": 0.0 }
	have[g].paid *= float(have[g].n) / (have[g].n + n); have[g].n += n
	Game.save.due = true
	return n
func sell(q: Dictionary, g: String) -> void:
	var n: int = have[g].n
	var sum := rate(q, g) * n
	var gain := sum - roundi(have[g].paid * n)
	have.erase(g)
	Game.money += sum; made += maxi(0, gain); Game.save.due = true
	Bus.banner.emit("+" + Game.money_text(sum), (Lang.t("%s more than you paid") % Game.money_text(gain)) if gain >= 0 else Lang.t("%s less than you paid. A learning experience") % Game.money_text(-gain), "good" if gain >= 0 else "bad")
	if gain > 0: Game.feats.note("goods", gain)
	if g == "gold": Game.feats.note("fence")
	if g in HOT and Game.classic.on and randf() < TRAP: Bus.note.emit("The customer behind you was from the police."); Game.classic.crime("carjack", q.x, q.y); Game.classic.heat = maxf(Game.classic.heat, 2.0); Game.classic.seen = 0.0
## An arrest: they keep it all.
func seized() -> void:
	if have.is_empty(): return
	have.clear(); Bus.note.emit("They kept what you were carrying.")
func capture() -> Dictionary: return { "have": have.duplicate(true), "made": made }
func restore(s: Dictionary) -> void: have = s.get("have", {}); made = s.get("made", 0)
