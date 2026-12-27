class_name Atlas
extends RefCounted
## What the map knows about the real city (places.json, see core/src/gen/pois.cpp): stations,
## cameras, banks, sights, stops, and when shops are open. Towns without such data, and worlds made
## before there was any, have empty lists; whoever asks makes something up then.

const DAYS: Array[String] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
## Usual hours by sign: weekdays, Saturday, Sunday; from, to. Shops keep the German Sunday.
const USUAL := {
	"FOOD": [[660, 1380], [660, 1440], [660, 1320]], "PIZZA": [[660, 1380], [660, 1440], [660, 1380]], "BURGER": [[660, 1440], [660, 1560], [660, 1380]],
	"KEBAB": [[600, 1560], [600, 1740], [660, 1440]], "CAFE": [[480, 1140], [480, 1200], [540, 1080]], "BAKERY": [[390, 1110], [390, 900], [480, 660]],
	"BAR": [[1020, 1500], [1020, 1620], [1020, 1440]], "PUB": [[960, 1440], [840, 1500], [840, 1380]], "CLUB": [[1320, 1680], [1320, 1800], [1320, 1620]],
	"ICE": [[660, 1320], [660, 1320], [660, 1320]], "24/7": [[0, 1440], [0, 1440], [0, 1440]], "KIOSK": [[360, 1320], [420, 1320], [480, 1260]],
	"MARKET": [[420, 1320], [420, 1320], []], "+": [[510, 1110], [540, 840], []], "GOLD": [[570, 1140], [570, 1080], []], "": [[540, 1200], [540, 1200], []] }

var list := {}                     # kind -> [{ x, y, name, dir, limit }]
var _walks := {}                   # cell of 40 m -> [walking point]
var _shops := {}                   # cell -> [shop]

func _init() -> void:
	var d: Dictionary = Game.world.city
	for q: Dictionary in d.get("list", []):
		if not list.has(q.kind): list[q.kind] = []
		list[q.kind].append(q)
	for s: Dictionary in d.get("shops", []):
		var c := Vector2i(roundi(s.x), roundi(s.y))
		if not _shops.has(c): _shops[c] = []
		_shops[c].append(s)
func of(kind: String) -> Array: return list.get(kind, [])
## Of any of these kinds, the nearest: { x, y, ... } or empty.
func nearest(kinds: Array, at: Vector2) -> Dictionary:
	var best := {}
	var d := INF
	for k: String in kinds:
		for q: Dictionary in of(k):
			var e := at.distance_squared_to(Vector2(q.x, q.y))
			if e < d: d = e; best = q
	return best
## The shop behind a sign: { name, hours } or empty.
func shop(x: float, y: float) -> Dictionary:
	for i in range(-1, 2): for j in range(-1, 2):
		for s: Dictionary in _shops.get(Vector2i(roundi(x) + i, roundi(y) + j), []):
			if absf(s.x - x) < 0.6 and absf(s.y - y) < 0.6: return s
	return {}

## The nearest point on the pavement within 80 m.
func door(x: float, y: float) -> Dictionary:
	if _walks.is_empty(): for q: Dictionary in Game.jobs._walks:
		if q.h >= 3.0: continue
		var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
		if not _walks.has(c): _walks[c] = []
		_walks[c].append(q)
	var best := {}
	var d := 80.0
	var at := Vector2i(floori(x / 40.0), floori(y / 40.0))
	for i in range(-2, 3): for j in range(-2, 3):
		for q: Dictionary in _walks.get(at + Vector2i(i, j), []):
			var e := Vector2(q.x - x, q.y - y).length()
			if e < d: d = e; best = q
	return best

# ---------- hours ----------
## Seven days of from, to, from, to ... in minutes.
static func usual(word: String) -> Array:
	var u: Array = USUAL.get(word, USUAL["FOOD"] if word in ["NOODLES", "CHICKEN", "SUSHI"] else USUAL[""])
	return [u[0], u[0], u[0], u[0], u[0], u[1], u[2]]
## 0 is Monday, and so is the first day of a world. By the clock of the computer it is its weekday.
static func weekday() -> int: return posmod(int(Time.get_date_dict_from_system().weekday) - 1, 7) if Game.world.real_time else posmod(Game.world.day - 1, 7)
static func open_at(hours: Array, day: int, minute: float) -> bool:
	for back in 2:
		# Yesterday's hours may reach past midnight.
		var h: Array = hours[posmod(day - back, 7)]
		var m := minute + back * 1440.0
		for i in range(0, h.size() - 1, 2): if m >= h[i] and m < h[i + 1]: return true
	return false
## "Mon 10:00", or nothing if it never opens.
static func opens(hours: Array) -> String:
	var day := weekday()
	var now: float = Game.world.hour * 60.0
	for d in 8:
		var best := INF
		var h: Array = hours[(day + d) % 7]
		for i in range(0, h.size() - 1, 2): if d > 0 or h[i] > now: best = minf(best, h[i])
		if best < INF: return "%s%s" % [Lang.t(DAYS[(day + d) % 7]) + " " if d else "", Daylight.clock_text(best / 60.0)]
	return ""
