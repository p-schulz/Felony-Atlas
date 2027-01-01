class_name Trade
## Businesses that pay every day until someone attacks them, and the buyer with a list of three
## vehicles.

static var PAYS: float = Balance.num("money/business/pays")  # of the price, every day
static var RAID: float = Balance.num("money/business/raid")  # chance a day, with at least one business
static var COSTS: Dictionary = Balance.of("money/businesses")
static var DEAL: Dictionary = Balance.of("money/business")
static var BUYER: Dictionary = Balance.of("money/buyer")
const NEAR := 85.0                 # m at which the attackers are there
static var WORTH: Dictionary = Balance.of("money/worth")

var firms := {}                    # id -> { hurt }
var wants: Array[Dictionary] = []  # { type, color (a name), hex, done }
var lists := 0                     # how many were completed
var raid := {}                     # { q, units, t }
var _day := -1
var _hour := -1

# ---------- businesses ----------
static func cost(q: Dictionary) -> int: return COSTS.get(q.kind, COSTS.firm)[hash([q.id, 5]) % 3]
static func income(q: Dictionary) -> int: return roundi(cost(q) * PAYS / 10.0) * 10
func firm(q: Dictionary) -> void:
	var pl := Game.places
	if not firms.has(q.id):
		pl._ask(pl.title(q), ([[Lang.t("Buy it") + " · " + pl.price(cost(q)), func() -> void:
			if not pl.pay(cost(q)): return
			firms[q.id] = { "hurt": false }
			Game.feats.note("firm")
			Bus.banner.emit(Lang.t("Yours"), Lang.t("%s every day at midnight") % pl.price(income(q)), "good")]] as Array[Array]) + pl.drinks(q) + pl._robbery(q), Lang.t("Pays %s a day. Somebody will not like that.") % pl.price(income(q)))
		return
	if firms[q.id].hurt:
		var n := roundi(cost(q) * DEAL.repair / 10.0) * 10
		pl._ask(pl.title(q), [[Lang.t("Repair") + " · " + pl.price(n), func() -> void: if pl.pay(n): firms[q.id].hurt = false; Bus.note.emit("Open again.")]] as Array[Array], Lang.t("Wrecked. No income until it is repaired."))
	else: pl._ask(pl.title(q), pl.drinks(q), Lang.t("Pays %s every day at midnight.") % pl.price(income(q)))
func update(dt: float) -> void:
	var w := Game.world
	var h := int(w.hour)
	if _day < 0: _day = w.day; _hour = h
	if w.day != _day:
		var n := mini(3, maxi(1, w.day - _day))
		_day = w.day
		_pay(1.0 * n)
		if firms and raid.is_empty() and randf() < RAID: attack()
	elif h != _hour and Game.feats.on("interest"): _pay(0.25)
	_hour = h
	if raid: _raid(dt)
func _pay(share: float) -> void:
	var sum := 0
	for id: String in firms:
		var q := Game.places.find(id)
		if q and not firms[id].hurt: sum += roundi(income(q) * share)
	if sum == 0: return
	Game.money += sum
	Game.save.due = true
	Bus.banner.emit("+" + Game.money_text(sum), Lang.t("From your businesses"), "good")
## One of them is attacked. False: not now.
func attack(id := "") -> bool:
	if Game.jobs.state == "active" or not Game.classic.on or Game.classic.level() > 1: return false
	var open: Array = firms.keys().filter(func(f: String) -> bool: return not firms[f].hurt and Game.places.find(f))
	if open.is_empty(): return false
	var q := Game.places.find(id if id else open[randi() % open.size()])
	raid = { "q": q, "units": [] as Array[Classic.Unit], "came": false }
	var far := Vector2(q.x - Game.player.x, q.y - Game.player.y).length()
	Game.jobs.state = "active"
	Game.jobs.job = { "kind": "defend", "title": "Defend your business", "who": "phone", "steps": [], "i": 0, "time": 0.0, "limit": 60.0 + far / 5.0, "reward": 0 }
	Bus.banner.emit(Lang.t("Defend your business"), Lang.t(Places.KINDS.firm.name) + " · " + Game.jobs.place_name(q.x, q.y), "bad")
	Bus.say("phone", "They are smashing up your place. You may want to look in.")
	return true
func target() -> Dictionary:
	var q: Dictionary = raid.q
	return { "x": q.x, "y": q.y, "h": q.h, "color": Places.KINDS.firm.color, "label": Lang.t("Defend your business") + (" · %d" % raid.units.size() if raid.came else ""), "booth": false }
func _raid(dt: float) -> void:
	var j := Game.jobs
	if j.job.get("kind", "") != "defend": lost(); return
	var q: Dictionary = raid.q
	j.job.time += dt
	if not raid.came and Vector2(q.x - Game.player.x, q.y - Game.player.y).length() < NEAR:
		raid.came = true
		var f := "nightshift"
		for g: String in Game.story.rep: if Game.story.rep[g] < Game.story.rep[f]: f = g
		var color: int = ("0x" + str(Game.story.data.factions[f].color)).hex_to_int()
		for i in 4 + mini(2, firms.size() / 2):
			for tries in 12:
				var at := Vector2(q.x, q.y) + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 7.0)
				var h := Game.map.height(at.x, at.y, q.h, 1.0)
				if is_nan(h) or Game.map.blocked(at.x, at.y, h) or not Game.map.nav_clear(at.x, at.y, q.x, q.y): continue
				raid.units.append(Game.classic.add_gang(f, at.x, at.y, h, color, "bat" if i % 3 == 0 else "pistol"))
				break
	if raid.came:
		raid.units = raid.units.filter(func(u: Classic.Unit) -> bool: return u in Game.classic.others)
		if raid.units.is_empty():
			raid = {}
			Game.money += DEAL.defended
			j._end()
			Bus.banner.emit(Lang.t("Still standing") + "  +" + Game.money_text(DEAL.defended), Lang.t("The staff collected for you"), "good")
			return
	if j.job.time > j.job.limit: j.fail("They were faster.")
func lost() -> void:
	if raid.is_empty(): return
	for u: Classic.Unit in raid.units: Game.classic.others.erase(u)
	firms[raid.q.id].hurt = true
	raid = {}

# ---------- the buyer ----------
func _match(c: CarBody, w: Dictionary) -> bool: return c.type == w.type and Jobs.color_name(c.color) == Jobs.color_name(int(w.hex))
static func fair(c: CarBody) -> bool: return not c.police and not c.ambulance and c.service == 0 and not c.wreck and c.type in WORTH
## Three that stand somewhere in this city.
func new_list() -> void:
	wants.clear()
	var ok: Array[CarBody] = []
	for i in Game.parked.size(): var c := Game.parked.at(i); if c.curb and fair(c) and c.type not in ["bicycle", "scooter"]: ok.append(c)
	for tries in 200:
		if wants.size() == 3 or ok.is_empty(): return
		var c := ok[Game.rng.randi() % ok.size()]
		if wants.any(func(w: Dictionary) -> bool: return _match(c, w)): continue
		# Not three of the same kind if there are others.
		if tries < 100 and wants.filter(func(w: Dictionary) -> bool: return w.type == c.type).size() >= 1: continue
		wants.append({ "type": c.type, "color": Jobs.color_name(c.color), "hex": c.color, "done": false })
func buyer(_q: Dictionary) -> void:
	var pl := Game.places
	var p := Game.player
	if wants.is_empty(): new_list()
	var open := wants.filter(func(w: Dictionary) -> bool: return not w.done)
	if p.mode == PlayerBody.CAR:
		var c := p.car
		for w: Dictionary in open:
			if not _match(c, w) or not fair(c): continue
			if c.job: Bus.note.emit(Lang.t("Somebody is waiting for this one.")); return
			var state := clampf(Classic.hp_of(c) / Classic.max_hp(c), 0.1, 1.0) * (0.8 if c.flat else 1.0) * (1.0 - 0.3 * Damage.worst(c))
			var n := roundi(WORTH[c.type] * state * (1.0 + BUYER.per_list * mini(lists, BUYER.per_list_most)) / 10.0) * 10
			w.done = true
			if p.exit(Game.left_hand) == null: p.stand(p.x, p.y, p.h, p.yaw)
			Game.parked.erase(c); c.lights_off = true; c.out = 0.01; Game.fading.append(c)
			Game.money += n
			Bus.banner.emit("+" + Game.money_text(n), Lang.t("Like new") if state > 0.95 else Lang.t("%d %% of it, %d %% of the price") % [roundi(state * 100), roundi(state * 100)], "good")
			Game.save.due = true
			if open.size() == 1: _complete()
			return
		Bus.said.emit([{ "who": "buyer", "text": Lang.t("Nice. Not on my list. I want: %s.") % _names(open) }], true)
		return
	var o: Array[Array] = []
	for w: Dictionary in open: o.append([Lang.vehicle(Lang.t("Where is a {car}?"), w.hex, w.type), func() -> void: _hint(w)])
	pl._ask(pl.title(_q), o, Lang.t("Wanted: %s. Bring them here, undamaged.") % _names(open))
func _names(open: Array) -> String: return ", ".join(open.map(func(w: Dictionary) -> String: return Lang.vehicle(Lang.t("a {car}"), w.hex, w.type)))
func _hint(w: Dictionary) -> void:
	var best: CarBody = null
	var d := INF
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		var e := Vector2(c.x - Game.player.x, c.y - Game.player.y).length()
		if _match(c, w) and fair(c) and e < d: d = e; best = c
	if best == null: Bus.note.emit("None parked right now. Watch the traffic."); return
	Game.route.set_marker(Vector2(best.x, best.y))
	Bus.note.emit(Lang.t("Marked on the map: %s") % Game.jobs.place_name(best.x, best.y))
func _complete() -> void:
	lists += 1
	var n: int = BUYER.list + BUYER.list_more * mini(lists - 1, BUYER.list_most)
	Game.money += n
	Game.feats.note("market")
	Bus.banner.emit(Lang.t("List complete") + "  +" + Game.money_text(n), Lang.t("There is a new one"), "good")
	Bus.say("buyer", "All three. I had bet on two. Come back, I am always looking.")
	new_list()

# ---------- kept ----------
func capture() -> Dictionary: return { "firms": firms.duplicate(true), "wants": wants.duplicate(true), "lists": lists }
func restore(s: Dictionary) -> void:
	for id: String in s.get("firms", {}):
		var now := Game.places.instead(id, s.firms.keys() + firms.keys())
		if now: firms[now] = s.firms[id]
	wants.assign(s.get("wants", [])); lists = s.get("lists", 0)
