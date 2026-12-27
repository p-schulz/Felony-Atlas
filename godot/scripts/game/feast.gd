class_name Feast
extends Node3D
## What there is to do at a festival (Seasons): something lies around the city, runs away or burns, and
## whoever finds all of it is paid and dressed for the occasion. Rockets on New Year's Eve, confetti at
## Carnival. Christmas has its own: Magic and Gifts.

## mesh: of FestiveMeshes, and how large. many: how many there are. heal: they are good for you.
## costume: what completing the set gets one (Costume in core/src/traffic/agents.h).
const KINDS := {
	"newyear": { "mesh": "bottle", "size": 0.32, "many": 12, "what": "Bottles", "costume": 11, "hint": "Twelve bottles stand around the city. Each comes with rockets." },
	"carnival": { "mesh": "sweet", "size": 0.26, "many": 15, "what": "Sweets", "heal": 8.0, "costume": 8, "hint": "Fifteen sweets lie in the street. Nobody else wants them." },
	"easter": { "mesh": "egg", "size": 0.26, "many": 15, "what": "Easter eggs", "costume": 10, "hint": "Fifteen eggs are hidden. Badly, but still." },
	"midsummer": { "mesh": "logs", "size": 1.0, "many": 6, "what": "Fires", "costume": 12, "hint": "Six fires. Jump over all of them. Not into them." },
	"fair": { "mesh": "heart", "size": 0.34, "many": 12, "what": "Gingerbread hearts", "heal": 12.0, "costume": 13, "hint": "Twelve gingerbread hearts. They are older than they look." },
	"halloween": { "mesh": "jack", "size": 0.36, "many": 15, "what": "Pumpkins", "costume": 5, "hint": "Fifteen pumpkins. Kick them or drive over them. Some hold a grudge." },
	"thanks": { "mesh": "turkey", "size": 1.15, "many": 10, "what": "Turkeys", "costume": 14, "hint": "Ten turkeys are loose. Catch them. They have heard about dinner." },
}
const CASH := 25
const ALL := 1000
const FAR := 380.0                 # m from the booth
const TURKEY := 4.6                # m/s, a little slower than whoever runs
const STARS: Array[Color] = [Color(3.2, 0.35, 0.25), Color(3.0, 1.9, 0.5), Color(0.4, 2.6, 0.7), Color(0.5, 0.9, 3.4), Color(2.6, 0.6, 2.9), Color(2.6, 2.6, 2.4)]

var event := ""
var spots: Array[Vector3] = []     # x, y, h
var got := {}                      # event -> { index: true }
var won := {}                      # event -> the day the set was complete; the next day there is a new one
var _run: Array[Vector4] = []      # turkeys: heading, speed, gait, s until they think again
var _mm := MultiMesh.new()
var _shine := MultiMesh.new()
var _things: MultiMeshInstance3D
var _discs: MultiMeshInstance3D
var _lamp := OmniLight3D.new()
var _bright := 0.0
var _rockets: Array[Dictionary] = []
var _wait := 0.0
var _toss := 0.0
var _hour := 12.0
var _crowd := 0
var _glow: ShaderMaterial

func _ready() -> void:
	_glow = Materials.shader("festive_glow", { "map": Materials.texture("glow_spot") }); _glow.render_priority = 6
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for mm: MultiMesh in [_mm, _shine]:
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm; o.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
		add_child(o)
		if mm == _mm: _things = o; o.material_override = Materials.shader("festive")
		else: _discs = o; mm.mesh = quad; o.material_override = _glow; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.visible = false; _lamp.shadow_enabled = false; _lamp.omni_range = 60.0
	add_child(_lamp)
func clear() -> void:
	event = ""; spots.clear(); got.clear(); won.clear(); _run.clear(); _rockets.clear()
	_things.visible = false; _discs.visible = false; _lamp.visible = false; _crowd = 0
func capture() -> Dictionary:
	var out := {}
	for e: String in got: out[e] = got[e].keys()
	return { "got": out, "won": won.duplicate() }
func restore(s: Dictionary) -> void:
	for e: String in s.get("got", {}):
		got[e] = {}
		for i: int in s.got[e]: got[e][i] = true
	won = s.get("won", {}).duplicate()
	_lay()
## The city celebrates this from now on; "": nothing.
func begin(id: String) -> void:
	event = id; _rockets.clear(); _hour = Game.world.hour; _crowd = 0
	_lay()
	if KINDS.has(id): Bus.note.emit(tr(KINDS[id].hint))
func _lay() -> void:
	spots.clear(); _run.clear()
	var on := KINDS.has(event) and Game.jobs != null and not Game.sandbox.on
	_things.visible = on; _discs.visible = on
	if not on: return
	var k: Dictionary = KINDS[event]
	if not got.has(event): got[event] = {}
	var from: Array[Vector3] = []
	var grass: Array[Vector3] = []
	var booth := Game.jobs.booth_at
	for q in Game.jobs._walks:
		var v := Vector3(q.x, q.y, q.h)
		if Vector2(q.x, q.y).distance_to(booth) > FAR: continue
		from.append(v)
		if event != "carnival" and Game.map.near_lane(q.x, q.y, 14.0, false) < 0: grass.append(v)
	var salt := 40 + Seasons.number(event) + 10 * int(won.get(event, 0))
	var room := 2.2 if event == "midsummer" else 0.8
	for gap: float in [60.0, 35.0, 18.0, 8.0]:
		_fill(grass, k.many, gap, salt, room); _fill(from, k.many, gap, salt, room)
	# Somebody puts out new ones overnight, somewhere else.
	if left() <= 0 and won.get(event, Game.world.day) < Game.world.day: got[event] = {}
	for i in spots.size(): _run.append(Vector4((hash([i, salt]) % 628) * 0.01, 0.0, 0.0, 0.0))
	_mm.instance_count = 0; _shine.instance_count = 0
	_mm.mesh = FestiveMeshes.one(k.mesh)
	_mm.instance_count = spots.size(); _shine.instance_count = spots.size()
	for i in spots.size():
		_mm.set_instance_color(i, (FestiveMeshes.PASTEL[i % 6] if event in ["easter", "carnival"] else Color.WHITE)); _mm.set_instance_custom_data(i, Color(fmod(i * 0.37, 1.0), 0, 0, 0))
		var c := Game.hex(Seasons.LIST[event].color)
		_shine.set_instance_color(i, Color.WHITE); _shine.set_instance_custom_data(i, Color(c.r, c.g, c.b, fmod(i * 0.61, 1.0)))
func _fill(from: Array[Vector3], most: int, gap: float, salt: int, room: float) -> void:
	var lim := Game.world.half - 12.0
	for q: Vector3 in Places.shuffled(from, salt):
		if spots.size() >= most: return
		# Beside the way, not on it: people walk there.
		var at := Vector2(q.x, q.y) + Vector2.from_angle(hash([roundi(q.x), roundi(q.y), salt]) % 7) * (1.4 + room)
		if absf(at.x) > lim or absf(at.y) > lim or spots.any(func(r: Vector3) -> bool: return Vector2(r.x, r.y).distance_to(at) < gap): continue
		var h := Game.map.height(at.x, at.y, q.z + 0.3, 1.0)
		if is_nan(h) or absf(h - q.z) > 0.8 or Game.map.wet(at.x, at.y) == 1 or Game.map.near_lane(at.x, at.y, 1.5 + room, false) >= 0 or not Jobs.roomy(Game.map, at.x, at.y, h): continue
		if room > 1.0 and range(8).any(func(i: int) -> bool: var d := Vector2.from_angle(i * PI / 4.0) * room; return Game.map.blocked(at.x + d.x, at.y + d.y, h)): continue
		spots.append(Vector3(at.x, at.y, h))
func left() -> int: return spots.size() - got.get(event, {}).size() if KINDS.has(event) else 0
## For the map: the ones that are still there.
func dots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in spots.size(): if not got[event].has(i): out.append(spots[i])
	return out
## What the player wears for it, 0: their own clothes.
func outfit() -> int: return KINDS[event].costume if KINDS.has(event) and won.has(event) else 0

# ---------- frame ----------
func update(dt: float) -> void:
	var w := Game.world
	visible = not w.semantic
	_sky(dt); _paper(dt)
	# Everyone in costume without a reason: the cheat.
	var crowd := Seasons.number(event) if event else 2 if Game.feats.on("fancy") else 0
	if crowd != _crowd:
		_crowd = crowd
		if ClassDB.class_has_method("PedBody", "set_feast"): ClassDB.class_call_static("PedBody", "set_feast", crowd)
	if spots.is_empty(): return
	if left() <= 0 and won.get(event, w.day) < w.day: _lay()
	var inside: bool = Game.indoors.on() or Game.below.on()
	_things.visible = not inside; _discs.visible = not inside
	if inside: return
	var p := Game.player
	var me := Vector2(p.x, p.y)
	var k: Dictionary = KINDS[event]
	var mine: Dictionary = got[event]
	_glow.set_shader_parameter("strength", 0.35 + 0.35 * w.night)
	var t := Game.now
	for i in spots.size():
		var q := spots[i]
		var away := me.distance_to(Vector2(q.x, q.y))
		if mine.has(i) and event != "midsummer" or away > 150.0:
			_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0))); _shine.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
			continue
		var b := Basis(Vector3.UP, t * 1.2 + i)
		var up := 0.55 + 0.06 * sin(t * 2.4 + i)
		match event:
			"halloween": b = Basis(Vector3.UP, i * 1.7); up = 0.28
			"thanks":
				_bird(i, me, dt); q = spots[i]
				b = Basis(Vector3.UP, _run[i].x) * Basis(Vector3.RIGHT, 0.12 * sin(_run[i].z * 9.0)); up = 0.03 * absf(sin(_run[i].z * 9.0))
			"midsummer":
				b = Basis(Vector3.UP, i * 1.1); up = 0.0
				if away < 75.0: Game.fx.fire(q.x, q.y, q.z + 0.25, 0.5, 0.75, dt, Effects.ASH, 0.25)
		_mm.set_instance_transform(i, Transform3D(b * float(k.size), World.to_godot(q.x, q.y, q.z + up)))
		_shine.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.001 if event == "midsummer" else 0.75)), World.to_godot(q.x, q.y, q.z + maxf(up, 0.35))))
		if away > 6.0 or absf(p.h - q.z) > 2.6 or p.aloft or Game.classic.frozen(): continue
		if event == "midsummer": _leap(i, away, dt)
		elif (p.car.distance_to_point(q.x, q.y) < 0.35) if p.car else away < (1.25 if event == "thanks" else 0.95) and not Game.tumble.active: _take(i)
func _leap(i: int, away: float, dt: float) -> void:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or away > 0.8 or Game.tumble.active: return
	if p.air:
		if not got[event].has(i): _take(i)
	elif Game.classic.on: Game.classic.hurt_player(16.0 * dt)
## A turkey: pecks about, and runs when somebody comes near. It does not leave its part of town.
func _bird(i: int, me: Vector2, dt: float) -> void:
	var q := spots[i]
	var r := _run[i]
	var at := Vector2(q.x, q.y)
	var gap := at.distance_to(me)
	r.w -= dt
	if r.w <= 0.0:
		r.w = randf_range(0.35, 0.7) if gap < 11.0 else randf_range(1.2, 3.5)
		if gap < 11.0: r.x = (at - me).angle() + randf_range(-0.7, 0.7)
		else: r.x += randf_range(-1.4, 1.4)
	r.y = move_toward(r.y, TURKEY if gap < 11.0 else 0.7 if fposmod(r.w, 2.0) > 0.9 else 0.0, dt * 14.0)
	var to := at + Vector2.from_angle(r.x) * r.y * dt
	var ahead := at + Vector2.from_angle(r.x) * 0.5
	var h := Game.map.height(ahead.x, ahead.y, q.z + 0.3, 0.8)
	var lim := Game.world.half - 6.0
	if is_nan(h) or absf(h - q.z) > 0.6 or Game.map.blocked(ahead.x, ahead.y, q.z) or Game.map.wet(ahead.x, ahead.y) == 1 or maxf(absf(ahead.x), absf(ahead.y)) > lim: r.x += 1.9 if i % 2 else -1.9; r.y *= 0.4
	else: spots[i] = Vector3(to.x, to.y, lerpf(q.z, h, minf(1.0, dt * 10.0)))
	r.z = fmod(r.z + r.y * dt * 0.5, 1000.0)
	_run[i] = r
func _take(i: int) -> void:
	var q := spots[i]
	var k: Dictionary = KINDS[event]
	got[event][i] = true
	Game.money += CASH; Game.save.due = true
	if k.has("heal"): Game.classic.health = minf(100.0, Game.classic.health + float(k.heal))
	match event:
		"newyear":
			Game.weapons.give("firework", 5); launch(Vector3(q.x, q.y, q.z + 13.0), q.z)
		"halloween":
			for j in 40: Game.fx.particles.add(Particles.SCRAP, Vector3(q.x, q.y, q.z + 0.3), Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(1.5, 6.5)), Vector2(0.11, 0.11) * randf_range(0.5, 1.3), randf_range(1.5, 3.5), Color(0.75, 0.2, 0.015) if j % 4 else Color(0.8, 0.5, 0.1), 0.8, 0.0, 0.3)
			Game.sound.play("crash_1", q.x, q.y, q.z, -8.0, 1.3)
			# One in five was waiting for this.
			if hash([i, spots.size(), Game.world.day]) % 5 == 0:
				Game.fx.explosion(q.x, q.y, q.z, 0.5); Game.classic.blast(q.x, q.y, q.z, 3.0, 18.0, null)
				Bus.say("self", tr("That pumpkin had a fuse."))
		"thanks": for j in 26: Game.fx.particles.add(Particles.SCRAP, Vector3(q.x, q.y, q.z + 0.5), Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(1, 4)), Vector2(0.09, 0.09), randf_range(1.5, 3.0), FestiveMeshes.AUTUMN[j % 5], 0.8, 0.0, 0.5)
		_: confetti(q.x, q.y, q.z + 0.6, 26)
	Game.sound.ui("pickup", -6.0)
	var n: int = got[event].size()
	if n < spots.size(): Bus.note.emit(tr(k.what) + ": " + tr("%d of %d") % [n, spots.size()] + " · +" + Game.money_text(CASH)); return
	Game.money += ALL
	Game.feats.note("feast")
	if not won.has(event): Game.feats.note("year")
	won[event] = Game.world.day
	Bus.banner.emit(tr(k.what) + "  +" + Game.money_text(ALL), tr("All of them. You are dressed for the occasion now."), "good")
	for j in 3: launch(Vector3(q.x + randf_range(-4, 4), q.y + randf_range(-4, 4), q.z + 0.4), 0.3 * j)

# ---------- paper and rockets ----------
func confetti(x: float, y: float, h: float, n: int) -> void:
	for i in Game.fx.particles.many(n):
		var a := randf() * TAU
		Game.fx.particles.add(Particles.SCRAP, Vector3(x, y, h), Vector3(cos(a), sin(a), 0) * randf_range(0.4, 2.8) + Vector3(0, 0, randf_range(2.0, 5.5)), Vector2(0.055, 0.055), randf_range(2.0, 5.0), FestiveMeshes.PASTEL[i % 6], 0.8, 0.0, h - Game.player.h + 0.1)
## People throw it about at Carnival, and after midnight on New Year's Eve.
func _paper(dt: float) -> void:
	_toss -= dt
	if _toss > 0.0 or Game.traffic == null: return
	_toss = randf_range(0.7, 2.0)
	if event != "carnival" and not (event == "newyear" and Game.world.hour < 0.6): return
	var p := Game.player
	var l: Array = Game.traffic.peds_near(p.x, p.y, 32.0)
	if l: var q: PedBody = l[randi() % l.size()]; confetti(q.x, q.y, q.h + 1.7, 22)
## The sky over the city. Rockets go up all evening, and all at once at midnight.
func _sky(dt: float) -> void:
	var w := Game.world
	_fly(dt)
	_bright *= exp(-5.0 * dt)
	_lamp.visible = _bright > 0.03
	_lamp.light_energy = _bright * (7.0 if Settings.get_value("flashes") else 1.8)
	if event == "newyear" and _hour > 23.0 and w.hour < 1.0: Bus.banner.emit(tr("Happy New Year"), tr("Same city, new number."), "good")
	_hour = w.hour
	var on: bool = event == "newyear" and w.night > 0.4 or Game.feats.on("fireworks")
	if not on or w.semantic or Game.indoors.on() or Game.below.on(): return
	_wait -= dt
	if _wait > 0.0: return
	var rush: bool = event == "newyear" and (w.hour > 23.92 or w.hour < 0.4)
	_wait = randf_range(0.12, 0.45) if rush else randf_range(1.6, 5.0)
	# Where the camera looks: half way up to it when it looks down, far over the roofs when it looks along the street.
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := Game.player
	var size := get_viewport().get_visible_rect().size
	var spot := Vector2(randf_range(0.08, 0.92), randf_range(0.06, 0.6)) * size
	var from := cam.project_ray_origin(spot)
	var way := cam.project_ray_normal(spot)
	var high := maxf(7.0, (from.y - p.h) * randf_range(0.4, 0.6))
	var far := (from.y - p.h - high) / -way.y if way.y < -0.02 else 1e3
	if far > 110.0 or far < 0.0: far = randf_range(70.0, 110.0)
	# Not behind a house.
	for i in range(2, ceili(far / 5.0)):
		var q := from + way * (i * 5.0)
		if Game.map.blocked(q.x, -q.z, q.y): far = i * 5.0 - 6.0; break
	var to := from + way * far
	launch(Vector3(to.x, -to.z, to.y), p.h, clampf(far / 60.0, 0.3, 1.0))
## One goes up from the ground at h and bursts at this place in the plan.
func launch(to: Vector3, h: float, k := 0.6, later := 0.0) -> void:
	if _rockets.size() > 14: return
	var from := Vector3(to.x + randf_range(-2, 2), to.y + randf_range(-2, 2), minf(h + 1.0, to.z - 4.0))
	_rockets.append({ "at": from, "v": (to - from) / 1.05, "t": -later, "k": k })
func _fly(dt: float) -> void:
	for r: Dictionary in _rockets.duplicate():
		if r.t <= 0.0 and r.t + dt > 0.0: Game.sound.play("launch", r.at.x, r.at.y, r.at.z, -16.0, 1.5)
		r.t += dt
		if r.t < 0.0: continue
		r.at += r.v * dt
		for i in Game.fx.particles.many(dt * 70.0): Game.fx.particles.add(Particles.STAR, r.at - r.v * randf() * dt, Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), -1.5), Vector2(0.13, 0.03), randf_range(0.25, 0.6), Color(2.6, 1.5, 0.5, 0.8), 1.0, -1.0, 100.0)
		if r.t > 1.05: _rockets.erase(r); burst(r.at, r.k)
## Stars in a ball, a ring or a willow.
func burst(at: Vector3, k := 1.0) -> void:
	var P := Game.fx.particles
	var kind := randi() % 4
	var a := STARS[randi() % 6]
	var b := STARS[randi() % 6]
	var blink := 1.0 if Settings.get_value("flashes") else 0.0
	var tip := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0))
	var n := P.many(95.0)
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var d := Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), sin(i * 2.39996) * sqrt(1.0 - y * y), y)
		if kind == 1 and i % 3: d = tip * Vector3(cos(i * TAU / n * 1.5), sin(i * TAU / n * 1.5), 0) * 1.25
		var c := Color(2.8, 1.5, 0.35) if kind == 2 else a if i % 2 or kind == 0 else b
		P.add(Particles.STAR, at, d * randf_range(19.0, 22.0) * k, Vector2(0.42, 0.1) * k, randf_range(2.0, 3.0) if kind == 2 else randf_range(1.2, 1.9), Color(c, 1.0), 2.2, -3.4 if kind == 2 else -1.6, 100.0, blink)
	if blink: P.add(Particles.FLASH, at, Vector3.ZERO, Vector2(3.0, 5.0) * k, 0.12, Color(a.r * 0.5, a.g * 0.5, a.b * 0.5, 0.6))
	_bright = 1.0; _lamp.position = World.to_godot(at.x, at.y, at.z); _lamp.light_color = Color(a.r, a.g, a.b) / maxf(a.r, maxf(a.g, a.b)); _lamp.omni_range = 70.0 * k
	Game.sound.play("explosion", at.x, at.y, at.z, -13.0, randf_range(1.5, 1.9))
