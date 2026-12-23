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
	"ICE": [[660, 1320], [660, 1320], [660, 1320]], "24/7": [[0, 1440], [0, 1440], [0, 1440]], "KIOSK": [[360, 1320], [420, 1320], [480, 1260]],
	"MARKET": [[420, 1320], [420, 1320], []], "+": [[510, 1110], [540, 840], []], "": [[540, 1200], [540, 1200], []] }

var list := {}                     # kind -> [{ x, y, name, dir, limit }]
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

# ---------- hours ----------
## Seven days of from, to, from, to ... in minutes.
static func usual(word: String) -> Array:
	var u: Array = USUAL.get(word, USUAL["FOOD"] if word in ["NOODLES", "CHICKEN", "SUSHI"] else USUAL[""])
	return [u[0], u[0], u[0], u[0], u[0], u[1], u[2]]
## 0 is Monday, and so is the first day of a world.
static func weekday() -> int: return posmod(Game.world.day - 1, 7)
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
