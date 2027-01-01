class_name Feats
## Achievements, and the cheat each of them unlocks. They belong to the player, not to a world:
## user://achievements.cfg. The game reports what happens with note(); cheats are asked for with
## on() where they matter.

const PATH := "user://achievements.cfg"
## name, how to get it, how often it takes, the cheat.
const LIST := {
	"crash": { "name": "Objects in the rear view mirror...", "how": "Crash a car.", "cheat": "heavy" },
	"job": { "name": "Employee of the month (of one)", "how": "Finish your first job.", "cheat": "punch" },
	"arrest": { "name": "Smile for the camera", "how": "Get arrested.", "cheat": "money" },
	"scooter": { "name": "Right of way", "how": "Get run over by an e-scooter.", "cheat": "space" },
	"roof": { "name": "I can see my house from here", "how": "Stand 15 m above the street.", "cheat": "jump" },
	"hospital": { "name": "Frequent flyer card", "how": "Wake up from the hospital 3 times.", "goal": 3, "cheat": "skin" },
	"tank": { "name": "Borrowed, not stolen", "how": "Take the tank.", "cheat": "ammo" },
	"race": { "name": "Nobody closed the road", "how": "Win a street race.", "cheat": "nitro" },
	"props": { "name": "Urban planning", "how": "Flatten 50 lamp posts, signs and benches.", "goal": 50, "cheat": "ice" },
	"wrecks": { "name": "Insurance is a state of mind", "how": "10 vehicles go up in smoke around you.", "goal": 10, "cheat": "cover" },
	"heat": { "name": "Popular with the wrong people", "how": "Reach heat 5.", "cheat": "police" },
	"people": { "name": "People person", "how": "50 people are knocked down around you.", "goal": 50, "cheat": "slow" },
	"mission": { "name": "On first-name terms", "how": "Finish 5 story missions.", "goal": 5, "cheat": "weapons" },
	"speed": { "name": "Officially a photo", "how": "Drive 120 km/h.", "cheat": "rails" },
	"road": { "name": "Sunday driver", "how": "Drive 10 km.", "goal": 10, "cheat": "tank" },
	"rich": { "name": "Retirement plan", "how": "Own $10,000 at once.", "cheat": "health" },
	"house": { "name": "Registered address", "how": "Buy a safe house.", "cheat": "clock" },
	"badge": { "name": "Company car", "how": "Drive off in a police car.", "cheat": "wanted" },
	"escape": { "name": "What heat?", "how": "Lose the police from heat 3 or more.", "cheat": "sprint" },
	"shots": { "name": "Warning shots", "how": "Fire 500 shots.", "goal": 500, "cheat": "boom" },
	"chain": { "name": "Domino theory", "how": "3 vehicles explode within 10 seconds.", "cheat": "cars" },
	"heli": { "name": "Get to the chopper", "how": "Fly a helicopter. They stand on roofs.", "cheat": "heli" },
	"drown": { "name": "Sleeping with the fishes", "how": "Drown. Nobody here can swim for long.", "cheat": "water" },
	"taxi": { "name": "Keep the change", "how": "Bring 5 fares where they want to go.", "goal": 5, "cheat": "clear" },
	"service": { "name": "Public servant", "how": "10 patients, wanted drivers and fires.", "goal": 10, "cheat": "engine" },
	"robber": { "name": "Nothing personal", "how": "Rob 3 shops.", "goal": 3, "cheat": "till" },
	"firm": { "name": "Small business owner", "how": "Buy a business.", "cheat": "interest" },
	"market": { "name": "Wish list", "how": "Bring the buyer a complete list.", "cheat": "paint" },
	"swim": { "name": "Seepferdchen", "how": "Swim 100 m.", "goal": 100, "cheat": "gills" },
	"package": { "name": "Return to sender", "how": "Find 10 hidden packages.", "goal": 10, "cheat": "moon" },
	"stunt": { "name": "Air mail", "how": "Land 5 stunt jumps.", "goal": 5, "cheat": "hop" },
	"rampage": { "name": "Anger management", "how": "Pass a rampage.", "cheat": "triple" },
	"caller": { "name": "The number is not available", "how": "Stop 3 calls to the police.", "goal": 3, "cheat": "mask" },
	"flash": { "name": "Smile", "how": "Get flashed by a speed camera.", "cheat": "plates" },
	"tram": { "name": "Off the timetable", "how": "Take the lever of a tram.", "cheat": "tram" },
	"turf": { "name": "Landlord", "how": "Take over a district.", "cheat": "army" },
	"crew": { "name": "Not alone", "how": "Hire someone.", "cheat": "steady" },
	"endless": { "name": "Reliable", "how": "Finish 10 missions that are not in the story.", "goal": 10, "cheat": "raise" },
	"heist": { "name": "Withdrawal", "how": "Rob a bank.", "cheat": "vault" },
	"santa": { "name": "Naughty list", "how": "Knock over a Santa Claus at Christmas.", "cheat": "sleigh" },
	"gifts": { "name": "Overtime at the North Pole", "how": "Deliver 12 presents at Christmas.", "goal": 12, "cheat": "yule" },
	"feast": { "name": "Any excuse", "how": "Find everything there is to find at a festival.", "cheat": "fireworks" },
	"year": { "name": "Calendar full", "how": "Do that at 5 festivals.", "goal": 5, "cheat": "fancy" },
	"below": { "name": "Mind the gap", "how": "Go down into the underground or the sewers.", "cheat": "mole" },
	"tow": { "name": "In tow", "how": "Couple a trailer, or take a vehicle on the rope.", "cheat": "camper" },
	"haul": { "name": "Long vehicle", "how": "Tow something for 5 km.", "goal": 5 , "cheat": "strong" },
	"climb": { "name": "Up the wall", "how": "Climb 60 m of walls.", "goal": 60, "cheat": "spider" },
	"jam": { "name": "Standstill", "how": "Nothing moves on five streets at once.", "cheat": "empty" },
	"sight": { "name": "Tourist", "how": "Photograph 10 sights.", "goal": 10, "cheat": "tour" },
	"van": { "name": "Cash on the road", "how": "Open an armoured van.", "cheat": "bags" },
	"goods": { "name": "Import, export", "how": "Earn $2,000 by trading goods.", "goal": 2000, "cheat": "pockets" },
	"school": { "name": "Learner's permit", "how": "Finish Rosa's lessons.", "cheat": "petrol" },
	"author": { "name": "Written and directed by", "how": "Finish a mission you wrote yourself.", "cheat": "cut" },
	"cop": { "name": "Changed sides", "how": "Reach the rank of Sergeant with the police.", "cheat": "bluelight" },
	"barrier": { "name": "It was still going down", "how": "Drive through a closed level crossing barrier.", "cheat": "ghost" },
	"train": { "name": "It had right of way", "how": "Get your car hit by a train.", "cheat": "mend" },
	"all": { "name": "Nothing left to do", "how": "Get all the other achievements.", "cheat": "quake" },
}
## once: does something at the press of a button instead of being on or off.
## armed: only with classic mode, which has the weapons, the police and the damage.
const CHEATS := {
	"heavy": { "name": "Heavy car", "what": "Your vehicle weighs as much as a tank. The others notice." },
	"punch": { "name": "Super punch", "what": "Fists and bat send people flying. Down the street." },
	"money": { "name": "Money", "what": "$1,000. Nobody asks where from.", "once": true },
	"space": { "name": "Personal space", "what": "Pedestrians keep well away from you." },
	"jump": { "name": "Super jump", "what": "Jump onto low roofs. Landing does not hurt." },
	"skin": { "name": "No damage", "what": "Nothing hurts you." },
	"ammo": { "name": "Infinite ammo", "what": "Ammunition without end." },
	"nitro": { "name": "Nitro", "what": "Twice the engine. The same brakes." },
	"ice": { "name": "Slippery roads", "what": "Your tyres have given up." },
	"cover": { "name": "Indestructible vehicle", "what": "Your vehicle takes no damage." },
	"police": { "name": "Never wanted", "what": "The police have other things to do." },
	"slow": { "name": "Slow motion", "what": "Half the speed, twice the drama." },
	"weapons": { "name": "All weapons", "what": "Every weapon there is.", "once": true, "armed": true },
	"rails": { "name": "Perfect grip", "what": "Corners like on rails." },
	"tank": { "name": "Spawn a tank", "what": "It parks next to you. If there is room.", "once": true, "armed": true },
	"health": { "name": "Health and armour", "what": "Both full.", "once": true, "armed": true },
	"clock": { "name": "No time limits", "what": "The clock of a job stands still." },
	"wanted": { "name": "More heat", "what": "One level more. You asked for it.", "once": true, "armed": true },
	"sprint": { "name": "Super sprint", "what": "Faster than the bicycles." },
	"boom": { "name": "Explosive bullets", "what": "Keep your distance." },
	"cars": { "name": "Blow up all cars", "what": "All within 60 m. Move away first.", "once": true, "armed": true },
	"heli": { "name": "Spawn a helicopter", "what": "It lands next to you. If there is room.", "once": true, "armed": true },
	"water": { "name": "Walk on water", "what": "It carries you, and your car. Do not switch it off out there." },
	"clear": { "name": "Right of way", "what": "Your horn clears the road. Physically." },
	"engine": { "name": "Spawn a fire engine", "what": "Water included. If there is room.", "once": true, "armed": true },
	"till": { "name": "Fast till", "what": "Shops hand over the money at twice the speed." },
	"interest": { "name": "Hourly rent", "what": "Your businesses pay by the hour." },
	"paint": { "name": "Rainbow paint", "what": "Your vehicle cannot decide on a colour." },
	"gills": { "name": "Gills", "what": "Swim as long as you like." },
	"moon": { "name": "Moon gravity", "what": "Everything you do takes longer to come down." },
	"hop": { "name": "Hopping car", "what": "The handbrake makes your car jump." },
	"triple": { "name": "Triple damage", "what": "Every weapon hits three times as hard." },
	"plates": { "name": "Unreadable plates", "what": "Speed cameras photograph you in vain." },
	"tram": { "name": "Sticky rails", "what": "No tram derails under you. Speed is a matter of opinion." },
	"sleigh": { "name": "Santa's sleigh", "what": "Four reindeer, one sleigh, right next to you.", "once": true },
	"yule": { "name": "Twelve months of Christmas", "what": "Costume, cannon and sleigh, whatever the date." },
	"fireworks": { "name": "Permit pending", "what": "Rockets over the roofs, day and night. The neighbours have been informed." },
	"fancy": { "name": "Fancy dress", "what": "Half the city is in costume, whatever the date." },
	"mole": { "name": "The mole", "what": "Straight down to the nearest tunnel, wherever you are.", "once": true },
	"camper": { "name": "On holiday", "what": "A caravan, right next to you.", "once": true },
	"strong": { "name": "Heavy duty", "what": "Whatever you tow weighs nothing." },
	"spider": { "name": "Suction cups", "what": "You climb three times as fast, and as high as you like." },
	"steady": { "name": "Loyal to a fault", "what": "Your crew is hard to put down." },
	"army": { "name": "Company", "what": "Two people who work for nothing. Until tomorrow.", "once": true, "armed": true },
	"raise": { "name": "Tougher clients", "what": "Missions outside the story: five steps harder and dearer.", "once": true },
	"vault": { "name": "The key to the vault", "what": "Van and tools for the next bank, at no cost.", "once": true },
	"empty": { "name": "Car-free Sunday", "what": "No other cars. Emergency services excepted." },
	"tour": { "name": "Teleport", "what": "To the marker on the city map. It does not hurt.", "once": true },
	"bags": { "name": "Money bags", "what": "Three of them, at your feet. Someone will miss them.", "once": true, "armed": true },
	"pockets": { "name": "Deep pockets", "what": "You carry as much as a van." },
	"mask": { "name": "Forgettable face", "what": "The police only know you from up close." },
	"petrol": { "name": "Rosa pays the petrol", "what": "Your tank never runs dry." },
	"cut": { "name": "Cut. Next scene", "what": "The current step of a mission counts as done.", "once": true, "armed": true },
	"bluelight": { "name": "Blue light", "what": "The horn switches a siren on. In anything with wheels." },
	"ghost": { "name": "Ghost driver", "what": "Other vehicles go right through yours. Walls do not. Neither do trains." },
	"mend": { "name": "Panel beater on board", "what": "Your vehicle repairs itself on the way." },
	"quake": { "name": "Earthquake", "what": "Everyone around you falls over.", "once": true, "armed": true },
}
const HIGH := 15.0                 # m
const FLIGHT := Vector2(26.0, 13.0)# m/s along and up: what a super punch does (a body does 30 at most)

var done := {}                     # achievement -> true
var progress := {}                 # achievement -> how often so far
var active := {}                   # cheat -> true
var _dirty := false
var _look := 0.0
var _t := 0.0
var _bangs: Array[float] = []      # when vehicles exploded
var _metres := 0.0
var _worst := 0                    # the most heat since the police lost the player

var told := false                  # the story was played to its end once, in any world
## A story is played without cheats the first time.
func allowed() -> bool: return told or Game.mode != "story"
func finished() -> void: if not told: told = true; store()
func on(cheat: String) -> bool: return active.has(cheat) and Game.session == null and allowed()       # not in company
func goal(id: String) -> int: return LIST[id].get("goal", 1)
func unlocked(cheat: String) -> bool:
	for id: String in LIST: if LIST[id].cheat == cheat: return done.has(id)
	return false
func _reach(id: String, n: int) -> void:
	if done.has(id) or n <= progress.get(id, 0): return
	progress[id] = mini(n, goal(id)); _dirty = true
	if n < goal(id): return
	done[id] = true
	store()
	Bus.achieved.emit(id)
	if done.size() == LIST.size() - 1: _reach("all", 1)
func note(id: String, n := 1) -> void:
	if Cinema.on or Game.sandbox.on: return           # acting does not count
	Game.news.note(id, n); Game.daily.note(id, n)
	if Game.story: Game.story.heard(id)
	if not LIST.has(id): return
	_reach(id, progress.get(id, 0) + n)
	if id != "wrecks": return
	_bangs.append(_t)
	while _bangs[0] < _t - 10.0: _bangs.pop_front()
	if _bangs.size() >= 3: _reach("chain", 1)
## What was already done in a world from before there were achievements.
func credit() -> void:
	_worst = 0
	var k := Game.classic.stats
	for q: Array in [["job", Game.jobs.done], ["arrest", k.arrests], ["hospital", k.knockouts], ["wrecks", k.wrecks], ["people", k.knockdowns], ["mission", Game.story.told()]]: _reach(q[0], q[1])
## Switches a cheat, or uses it. False: not now.
## anyway: from the console, earned or not.
func use(cheat: String, anyway := false) -> bool:
	if not usable(cheat) and not anyway: return false
	var p := Game.player
	var k := Game.classic
	match cheat:
		"money": Game.money += 1000
		"weapons": for id: String in Weapons.LIST: if id not in Weapons.SEASONAL: Game.weapons.give(id, 999)
		"health": k.health = 100.0; k.armour = 100.0
		"wanted": active.erase("police"); k.heat = minf(5.0, k.level() + 1.0); k.seen = 0.0
		"tank": return k.deliver_tank()
		"heli": return Game.helis.deliver()
		"engine": return Game.duty.deliver()
		"sleigh": return Game.magic.call_sleigh()
		"cut": return Game.story.cut()
		"mole": return Game.below.dive()
		"camper":
			var q := Game.jobs.near_lane(p.x, p.y, 40.0)
			if q.is_empty(): return false
			Game.parked.add(Game.new_car("caravan", q.x, q.y, q.h, q.yaw, 0xe9e6da, -8100 - randi() % 800))
		"army":
			if Game.crew.list.size() >= Crew.MOST: return false
			while Game.crew.list.size() < Crew.MOST: Game.crew.hire(true)
		"raise": Game.endless.level += 5
		"vault": Game.heist.van = true; Game.heist.tools = true
		"tour":
			var to := Game.route.marker
			if to == Vector2.INF or p.mode != PlayerBody.FOOT: return false
			var h := Game.map.height(to.x, to.y, 0.0, 60.0)
			var at := Jobs.clear_spot(Vector3(to.x, to.y, 0.0 if is_nan(h) else h))
			p.stand(at.x, at.y, at.z, p.yaw); Game.route.forget()
		"bags": for i in 3: Game.vans.drop(p.x + cos(i * 2.1) * 1.9, p.y + sin(i * 2.1) * 1.9, p.h, 200)
		"cars": for c in Game.boxes_near(p.x, p.y, 60.0, p.car): if not c.solid_only: k.damage(c, 1e5, "cheat")
		"quake":
			if Game.traffic: for q: PedBody in Game.traffic.peds_near(p.x, p.y, 40.0): k.knockdown(q, p.x, p.y, false, 0.8)
		_:
			if on(cheat): active.erase(cheat)
			else: active[cheat] = true
			if cheat == "yule": Game.magic.changed()
			store()
	return true
func usable(cheat: String) -> bool: return unlocked(cheat) and allowed() and (not CHEATS[cheat].has("once") or Game.running) and (not CHEATS[cheat].has("armed") or Game.classic.on)

## Once a frame, while the player's collisions are still known.
func update(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if p.mode == PlayerBody.CAR and not p.car.is_two_wheeled():
		for im: Dictionary in p.impacts: if not im.foot and im.speed > 4.0: note("crash")
	_t += dt
	if on("paint") and p.car: p.car.color = Color.from_hsv(fmod(_t * 0.12, 1.0), 0.75, 0.9).to_rgba32() >> 8
	if p.mode == PlayerBody.CAR and not p.aloft:
		_metres += p.speed() * dt
		if on("mend") and p.car.hp > 0.0 and p.car.burn <= 0.0: 
			p.car.hp = minf(Game.classic.max_hp(p.car), p.car.hp + 4.0 * dt)
			if p.car.hp >= Game.classic.max_hp(p.car): Damage.mend(p.car)
		if _metres >= 1000.0: _metres -= 1000.0; note("road")
		if p.speed() * 3.6 >= 120.0: note("speed")
	_look -= dt
	if _look > 0.0: return
	_look = 0.5
	if Game.money >= 10000: note("rich")
	if k.on:
		if k.level() >= 5: note("heat")
		if p.mode == PlayerBody.CAR and p.car.police and p.speed() > 3.0: note("badge")
		if k.frozen() or on("police"): _worst = 0
		elif k.level() > 0: _worst = maxi(_worst, k.level())
		elif _worst > 0:
			if _worst >= 3: note("escape")
			_worst = 0
	if p.climbed >= 1.0: note("climb", int(p.climbed)); p.climbed -= int(p.climbed)
	if p.swum >= 1.0: note("swim", int(p.swum)); p.swum -= int(p.swum)
	if on("space") and Game.traffic: Game.traffic.scare(p.x, p.y, 16.0, 3.0)
	if not done.has("roof") and p.mode == PlayerBody.FOOT and not p.air and not Game.tumble.active:
		for i in 16:
			var q := Vector2(p.x, p.y) + Vector2.from_angle(i * TAU / 8.0) * (12.0 if i < 8 else 25.0)
			var g := Game.map.height(q.x, q.y, p.h - HIGH, 0.0)
			if g <= p.h - HIGH: note("roof"); return       # (not a number: outside the map)

## Super punch: the one who was hit last leaves.
func launch(from: Vector2) -> void:
	var d: Dictionary = Game.classic.downed.back()
	var q: PedBody = d.ped
	var u := (Vector2(q.x, q.y) - from).normalized()
	if u == Vector2.ZERO: u = Vector2.from_angle(Game.player.yaw)
	q.go_limp(Vector3(u.x * FLIGHT.x, u.y * FLIGHT.x, FLIGHT.y), Vector3(u.x * 3.0, u.y * 3.0, 0.0), 1.4)

func restore() -> void:
	done.clear(); progress.clear(); active.clear(); _dirty = false; told = false
	var cfg := ConfigFile.new()
	if Settings.volatile or cfg.load(PATH) != OK: return
	told = cfg.get_value("story", "told", false) == true
	for id: String in LIST:
		var n: Variant = cfg.get_value("progress", id, 0)
		if n is int and n > 0: progress[id] = mini(n, goal(id)); if n >= goal(id): done[id] = true
	for c: String in CHEATS: if cfg.get_value("cheats", c, false) is bool and cfg.get_value("cheats", c, false) and unlocked(c) and not CHEATS[c].has("once"): active[c] = true
func store() -> void:
	_dirty = false
	if Settings.volatile: return
	var cfg := ConfigFile.new()
	for id: String in progress: cfg.set_value("progress", id, progress[id])
	for c: String in active: cfg.set_value("cheats", c, true)
	if told: cfg.set_value("story", "told", true)
	cfg.save(PATH)
## Counts are kept along with the world.
func store_later() -> void: if _dirty: store()
