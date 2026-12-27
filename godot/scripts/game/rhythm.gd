class_name Rhythm
## How full the streets are: rush hour, quiet nights, late weekends. Shares of the usual.

const CARS := [[0, 0.45], [2, 0.28], [4.5, 0.25], [6, 0.7], [7.5, 1.35], [9, 1.05], [10, 1.0], [15.5, 1.0], [17, 1.4], [18.5, 1.15], [20, 0.8], [22, 0.6], [24, 0.45]]
const PEOPLE := [[0, 0.3], [2, 0.2], [5, 0.2], [7, 0.8], [9, 0.9], [10, 1.0], [15.5, 1.0], [17.5, 1.25], [19, 1.0], [21, 0.7], [24, 0.3]]

static var forced := -1.0           # a film orders its own crowd

static func _at(l: Array, h: float) -> float:
	for i in range(1, l.size()): if h <= l[i][0]: return lerpf(l[i - 1][1], l[i][1], (h - l[i - 1][0]) / float(l[i][0] - l[i - 1][0]))
	return l[-1][1]
## In a session the host has the traffic; a guest does not see it yet.
static func _elsewhere() -> bool: return Game.session != null and not Game.session.host
static func cars() -> float:
	if Game.sandbox and Game.sandbox.on: return 0.0
	if forced >= 0.0: return forced
	if _elsewhere() or Game.feats and Game.feats.on("empty"): return 0.0
	var h: float = Game.world.hour
	var c := _at(CARS, h)
	return c if Atlas.weekday() < 5 else minf(c, 0.85) if h > 6.0 else maxf(c, 0.4)
static func people() -> float:
	if _elsewhere(): return 0.0
	if Game.sandbox and Game.sandbox.on: return 0.0
	if forced >= 0.0: return forced
	var h: float = Game.world.hour
	var c := _at(PEOPLE, h)
	var day := Atlas.weekday()
	# Friday and Saturday go on for longer; Sunday sleeps in.
	if day in [4, 5] and h > 19.0 or day in [5, 6] and h < 3.0: c = maxf(c, 0.85 if h > 19.0 else 0.7 - 0.15 * h)
	if day == 6 and h > 3.0 and h < 10.0: c *= 0.5
	return c * (0.6 if Game.world.weather.rain > 0.3 else 1.0)
