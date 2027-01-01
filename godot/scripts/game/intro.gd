class_name Intro
extends RefCounted
## The first minute of a new world, or a third of it: the town from above, one of its streets, a phone
## that rings, and you. Made from whatever the town has, so every town gets its own.

const SONG := "res://assets/radio/nightdrive/song_1.ogg"

static func shots() -> Array[Dictionary]:
	var s := _between() if Era.now.data.has("skyline") else {}
	var out: Array[Dictionary] = [s if s else _roofs()]
	s = _street()
	if s: out.append(s)
	s = _tower()
	if s: out.append(s)
	if Game.jobs.state == "ringing": out.append(_phone())
	out.append(_you())
	out.append({ "secs": 2.6, "home": true })
	return out

## Where there are towers: between them, banking, towards the place where it all starts. The airship passes ahead.
static func _between() -> Dictionary:
	var at := _here()
	var way := flight(Vector2(at.x, at.y), at.z)
	if way.is_empty(): return {}
	var from: Vector3 = way.from
	var to: Vector3 = way.to
	var u := (to - from).normalized()
	var side := Vector3(-u.y, u.x, 0.0) * float(way.side)
	return { "secs": 9.0, "far": 330.0, "fade": [2.8, 0.0], "near": Vector2(at.x, at.y),
		"begin": func() -> void:
			if not Helis.by_ship() or Game.helis.hunter: return
			var q := to + u * 95.0 - side * 46.0
			var high := to.z + 16.0
			for i in range(-3, 11): for w: float in [-8.0, 0.0, 8.0]: high = maxf(high, Helis.top(q.x + side.x * i * 9.0 + u.x * w, q.y + side.y * i * 9.0 + u.y * w) + 8.0)
			Game.helis.launch(Vector2(q.x, q.y), high, Vector2(side.x, side.y).angle()),
		"eye": func(k: float, _t: float) -> Array:
			var e := lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
			var q := from.lerp(to, e) + side * 2.5 * sin(e * PI)
			return [q, q + u * 60.0 + side * lerpf(-9.0, 7.0, e) + Vector3(0, 0, lerpf(5.0, -5.0, e)), 62.0, way.side * lerpf(0.30, -0.12, smoothstep(0.05, 0.95, k))],
		"words": [[2.4, 2.8, "line", _t("The streets are real.")], [5.9, 2.8, "line", _t("The year is missing.")]] }
const LONG := 210.0                # m, such a flight
const STEP := 7.0
## The way past most towers on both sides with room for the camera: { from, to, side } or nothing.
static func flight(at: Vector2, street: float) -> Dictionary:
	var n := int(LONG / STEP) + 1
	var best := {}
	var score := 5.0
	var lim: float = Game.world.half - 15.0
	for i in 16:
		var u := Vector2.from_angle(i * TAU / 16.0)
		var v := Vector2(-u.y, u.x)
		for off: float in [-70.0, -42.0, -20.0, 0.0, 20.0, 42.0, 70.0]:
			# Ends a little before the start.
			var a := at + v * off - u * (LONG + 15.0)
			if absf(a.x) > lim or absf(a.y) > lim: continue
			var mid := PackedFloat32Array()
			var flank := PackedFloat32Array()
			for j in n:
				var q := a + u * j * STEP
				mid.append(maxf(Helis.top(q.x, q.y), maxf(Helis.top(q.x + v.x * 6.0, q.y + v.y * 6.0), Helis.top(q.x - v.x * 6.0, q.y - v.y * 6.0))))
				for w: float in [-26.0, -14.0, 14.0, 26.0]: flank.append(Helis.top(q.x + v.x * w, q.y + v.y * w))
			for up: float in [34.0, 48.0, 64.0, 82.0]:
				var z := street + up
				var free := true
				for h in mid: if h > z - 5.0: free = false; break
				if not free: continue
				var l := 0; var r := 0
				for j in flank.size():
					if flank[j] < z + 6.0: continue
					if j % 4 < 2: r += 1
					else: l += 1
				var s := minf(l, r) * 1.5 + maxf(l, r) * 0.6 - up * 0.02
				if s <= score: continue
				var b := a + u * LONG
				var from := Vector3(a.x, a.y, z); var to := Vector3(b.x, b.y, z)
				if not Cinema.clear(from, to) or not [-5.0, 5.0].all(func(w: float) -> bool: var o := Vector3(v.x, v.y, 0.0) * w; return Cinema.clear(from + o, to + o)): continue
				score = s; best = { "from": from, "to": to, "side": 1.0 if l >= r else -1.0, "score": s }
	return best
static func _here() -> Vector3: return Vector3(Game.player.x, Game.player.y, Game.player.h)
## Down over the roofs towards the place where it all starts.
static func _roofs() -> Dictionary:
	var at := _here()
	var a0 := Game.player.yaw + 2.2
	# Not through a tower.
	var lift := 0.0
	for i in 12: var q := _over(at, a0, i / 11.0); lift = maxf(lift, Cinema.roof(q.x, q.y) + 12.0 - q.z)
	return { "secs": 6.8, "far": 330.0, "fade": [1.6, 0.0], "front": "blinds", "eye": func(k: float, _t: float) -> Array:
		var q := _over(at, a0, k)
		return [q + Vector3(0, 0, lift), at + Vector3(0, 0, 6.0), 40.0],
		"words": [[1.3, 2.5, "line", _t("Every street in this town is real.")], [4.0, 2.6, "line", _t("So is every dead end.")]] }
static func _over(at: Vector3, a0: float, k: float) -> Vector3:
	var e := smoothstep(-0.25, 1.15, k)
	var d := Vector2.from_angle(a0 + e * 0.75) * lerpf(215.0, 95.0, e)
	return at + Vector3(d.x, d.y, lerpf(105.0, 52.0, e))
## At the kerb of the street with the longest view, the traffic coming up.
static func _street() -> Dictionary:
	var m := Game.map
	var at := _here()
	var best := {}
	var score := 0.0
	var l := Game.jobs.lanes().filter(func(q: Dictionary) -> bool: return q.name != "" and Vector2(q.x - at.x, q.y - at.y).length() < 190.0 and not m.covered(q.x, q.y, q.h))
	for i in range(0, l.size(), maxi(1, l.size() / 260)):
		var q: Dictionary = l[i]
		var u := Vector2.from_angle(q.yaw)
		var side := Vector2(u.y, -u.x) * (-1.0 if Game.left_hand else 1.0)
		var eye := Vector2(q.x, q.y) + side * 2.9
		var h := m.height(eye.x, eye.y, q.h, 1.0)
		if is_nan(h) or absf(h - q.h) > 0.6 or m.near_lane(eye.x, eye.y, 1.9, false) >= 0: continue
		var from := Vector3(eye.x, eye.y, h + 0.55)          # as low as a dog
		var seen := Cinema.open_part(from, from - Vector3(u.x, u.y, 0.0) * 110.0)
		var s := seen + (0.25 if m.speed_limit(q.x, q.y, q.h) > 11.0 else 0.0)
		# Cars to see, and no post in front of the lens.
		if Game.traffic: s += minf(0.5, 0.08 * Game.traffic.vehicles_near(eye.x - u.x * 35.0, eye.y - u.y * 35.0, 35.0).size())
		for d in range(1, 9): if m.blocked(eye.x - u.x * d * 1.6, eye.y - u.y * d * 1.6, h): s -= 0.5; break
		if s <= score or not Game.boxes_near(eye.x, eye.y, 9.0, null).filter(func(c: CarBody) -> bool: return not c.is_simulated() and c.distance_to_point(eye.x, eye.y) < 3.2).is_empty(): continue
		score = s; best = { "from": from, "u": Vector3(u.x, u.y, 0.0), "side": Vector3(side.x, side.y, 0.0), "name": q.name }
	if score < 0.3: return {}
	return { "secs": 4.6, "eye": func(k: float, _t: float) -> Array:
		var from: Vector3 = best.from + best.u * 4.0 * (k - 1.0)
		return [from, from - best.u * 26.0 - best.side * (2.0 + 1.5 * k) + Vector3(0, 0, 2.6), 36.0],
		"words": [[0.5, 3.6, "sign", best.name]] }
## The tallest house around, seen from its foot: whoever sits up there looks down on everybody.
static func _tower() -> Dictionary:
	var at := _here()
	var top := Vector3.ZERO
	for i in 40: for r: float in [35.0, 60.0, 90.0, 125.0, 160.0]:
		var q := at + Vector3(cos(i * TAU / 40), sin(i * TAU / 40), 0) * r
		var h := Cinema.roof(q.x, q.y)
		if h - r * 0.02 > top.z - Vector2(top.x - at.x, top.y - at.y).length() * 0.02: top = Vector3(q.x, q.y, h)
	if top.z < at.z + 9.0: return {}
	var best := {}
	var score := 0.0
	var high := top.z - at.z
	for i in 32: for f: float in [0.55, 0.8, 1.15]:
		var u := Vector2.from_angle(i * TAU / 32)
		var q := Vector2(top.x, top.y) + u * (high * f + 8.0)
		var g := Game.map.height(q.x, q.y, at.z, 1.0)
		if is_nan(g) or Cinema.roof(q.x, q.y) > g + 0.5 or Game.map.blocked(q.x, q.y, g) or not Game.boxes_near(q.x, q.y, 3.0, null).is_empty(): continue
		var eye := Vector3(q.x, q.y, g + 0.45)
		var s := Cinema.open_part(eye, top + Vector3(0, 0, 0.5)) - absf(f - 0.8) * 0.3
		if s > score: score = s; best = { "eye": eye, "u": Vector3(u.x, u.y, 0.0) }
	if score < 0.6: return {}
	return { "secs": 4.2, "eye": func(k: float, _t: float) -> Array:
		return [best.eye - best.u * 1.8 * k, Vector3(top.x, top.y, lerpf(best.eye.z + high * 0.45, best.eye.z + high * 0.72, smoothstep(0.0, 1.0, k))), 58.0],
		"words": [[0.6, 3.2, "line", _t("Somebody up there keeps the map.")]] }
static func _phone() -> Dictionary:
	var j := Game.jobs
	var at := Vector3(j.booth_at.x, j.booth_at.y, j.booth_h + 1.35)
	var a := _side(at, 6.0, 0.5, (j.booth_front - j.booth_at).angle())
	return { "secs": 4.4, "front": "rail", "eye": func(k: float, _t: float) -> Array:
		var d := Vector2.from_angle(a + 0.32 * (k - 0.5)) * lerpf(6.0, 3.6, smoothstep(0.0, 1.0, k))
		return [at + Vector3(d.x, d.y, lerpf(-0.75, -0.55, k)), at + Vector3(0, 0, 0.35), 42.0],
		"words": [[0.7, 3.4, "line", _t("The phone rings. It is for you.")]] }
## Over the shoulder, with the town in front.
static func _you() -> Dictionary:
	var p := Game.player
	var at := _here() + Vector3(0, 0, 1.45 * Game.size)
	var a := _side(at, 4.6, 0.6, p.yaw + PI, 45.0)
	p.yaw = a + PI; p.ped.place(p.x, p.y, p.h, p.yaw)
	var w := Game.world
	var name: String = Game.save.head.get("name", "")
	var town: String = w.package.manifest.title
	var facts: Array[String] = []
	if name and name != town: facts.append(town)
	facts.append_array([_t("Day %d") % w.day, Daylight.clock_text(w.hour)])
	if w.weather.label(): facts.append(_t(w.weather.label()))
	return { "secs": 4.4, "eye": func(k: float, _t: float) -> Array:
		var d := Vector2.from_angle(a + 0.16) * lerpf(4.6, 3.7, k)
		return [at + Vector3(d.x, d.y, lerpf(0.75, 0.45, k)), at + Vector3(-d.x, -d.y, 0.0) * 0.5, 44.0],
		"words": [[0.6, 3.7, "title", (name if name else town).to_upper(), "  ·  ".join(facts)]] }
## The direction to look from at a place: free, close to the wanted one, with a view behind the place.
static func _side(at: Vector3, d: float, up: float, want: float, behind := 14.0) -> float:
	var best := want
	var score := -INF
	var things := Game.boxes_near(at.x, at.y, d + 4.0, null).filter(func(c: CarBody) -> bool: return c.distance_to_point(at.x, at.y) > 0.3)
	for i in 24:
		var a := want + i * TAU / 24.0
		var u := Vector3(cos(a), sin(a), 0.0)
		var s := Cinema.open_part(at, at + u * d + Vector3(0, 0, up)) * 3.0 + Cinema.open_part(at + Vector3(0, 0, 0.6), at - u * behind + Vector3(0, 0, 0.6)) - absf(angle_difference(a, want)) * 0.25
		# Nor a car or a phone booth in between.
		for k in range(1, 7):
			var q := at + u * d * k / 5.0
			if things.any(func(c: CarBody) -> bool: return c.distance_to_point(q.x, q.y) < 0.7): s -= 1.5; break
		if s > score: score = s; best = a
	return best
static func _t(s: String) -> String: return Game.tr(s)
