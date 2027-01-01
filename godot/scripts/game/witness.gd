class_name Witness
extends Node3D
## Pedestrians who do not just run: they call the police, film, or hit back. What no police officer
## saw stays unknown until a call goes through. They leave the traffic for this and walk off afterwards.

static var NEAR: float = Balance.num("police/witnesses/near")
static var CALL: float = Balance.num("police/witnesses/call")  # seconds on the phone
static var FILM: float = Balance.num("police/witnesses/film")
static var MOST: int = Balance.whole("police/witnesses/most")

class Person:
	var unit: Classic.Unit
	var role := ""                 # call, film, fight, go
	var t := 0.0
	var talk := 0.0
	var about := {}                # what they saw: { kind, base, at, car, jacket }
	var label: Label3D
	var away := Vector2.INF
	var left := false              # the last punch

var people: Array[Person] = []
var luck := 1.0                    # tests: how likely someone reacts
var _next := 0
var _quiet := 0.0

func clear() -> void:
	for q in people: _drop(q)
	people.clear(); _quiet = 0.0
func _drop(q: Person) -> void:
	if q.label: q.label.queue_free(); q.label = null
	Game.classic.others.erase(q.unit)
## Someone of the traffic, or someone new at a place, as a person of the game.
func person(from: PedBody, at := Vector3.ZERO, yaw := 0.0) -> Classic.Unit:
	var o := PedBody.new()
	_next += 1
	if from:
		o.id = from.id; o.size = from.size; o.shirt = from.shirt; o.shirt_hex = from.shirt_hex; o.gait = from.gait; o.scale = 1.0; o.state = 1
		o.place(from.x + from.ox, from.y + from.oy, from.h, from.yaw)
		if from.ride == 3: Game.leave_scooter(from, o.x, o.y, Vector2.ZERO)
		Game.traffic.remove_ped(from)
	else:
		o.id = 20000 + _next * 37; o.size = Game.size; o.shirt = _next & 7; o.scale = 1.0; o.state = 1
		o.place(at.x, at.y, at.z, yaw)
	var u := Classic.Unit.new()
	u.officer = o; u.side_of = "civil"; u.hp = 1
	Game.classic.others.append(u)
	return u
## Someone the game already has, as one who runs: role "go", or "caught" with their hands up first.
func runs(o: PedBody, role: String) -> Classic.Unit:
	var u := Classic.Unit.new()
	u.officer = o; u.side_of = "civil"; u.hp = 1
	Game.classic.others.append(u)
	var q := Person.new()
	q.unit = u; q.role = role; q.t = 2.0 if role == "caught" else 0.0
	people.append(q)
	return u
func tag(text: String, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text; l.modulate = color; l.outline_modulate = Color(0, 0, 0, 0.9)
	l.font = Comic.face(); l.font_size = 56; l.outline_size = 20; l.pixel_size = 0.016
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.render_priority = 6; l.outline_render_priority = 5
	add_child(l)
	return l

## A crime no officer has seen.
func happened(kind: String, base: float, x: float, y: float) -> void:
	if not Game.traffic or _quiet > 0.0 or people.size() >= MOST: return
	var p := Game.player
	var ways: Array[PedBody] = []
	for q: PedBody in Game.traffic.peds_near(x, y, NEAR):
		var d := Vector2(q.x - p.x, q.y - p.y).length()
		if d > 2.5 and absf(q.h - p.h) < 4.0 and q.ride == 0 and q.state != 3 and Game.map.nav_clear(q.x, q.y, p.x, p.y): ways.append(q)
	# A shot in the air is no reason for a call to each of them; a car taken is.
	if ways.is_empty() or randf() > luck * ({ "shot": 0.12, "brawl": 0.5, "ram": 0.25 }.get(kind, 0.75) as float): return
	ways.sort_custom(func(a: PedBody, b: PedBody) -> bool: return Vector2(a.x - x, a.y - y).length_squared() < Vector2(b.x - x, b.y - y).length_squared())
	var one: PedBody = ways[randi() % mini(3, ways.size())]
	var close := Vector2(one.x - p.x, one.y - p.y).length() < 9.0 and p.mode == PlayerBody.FOOT
	var armed: bool = Weapons.LIST[Game.weapons.current].kind != "melee"
	var role := "fight" if close and randf() < (0.12 if armed else 0.45) else "film" if randf() < 0.3 else "call"
	start(one, role, kind, base, Vector2(x, y))
func start(one: PedBody, role: String, kind := "brawl", base := 0.3, at := Vector2.ZERO) -> Person:
	var q := Person.new()
	q.unit = person(one); q.role = role
	q.about = { "kind": kind, "base": base, "at": at, "car": Game.player.car, "jacket": Game.places.jacket }
	if role == "fight": q.unit.hp = 2
	q.label = tag("", Color("ffd84a") if role == "call" else Color("7fd0ff") if role == "film" else Color("ff6a5a"))
	people.append(q)
	_quiet = 4.0
	return q
func update(dt: float) -> void:
	_quiet -= dt
	var k := Game.classic
	var p := Game.player
	var me := Vector2(p.x, p.y)
	for q: Person in people.duplicate():
		var u := q.unit
		if u not in k.others:
			if q.role == "call": Bus.note.emit("The call never went through."); Game.feats.note("caller")
			if q.label: q.label.queue_free()
			people.erase(q); continue
		var o := u.officer
		var at := Vector2(o.x, o.y)
		var d := at.distance_to(me)
		q.t += dt
		o.aim = 0
		var armed: bool = p.mode == PlayerBody.FOOT and Weapons.LIST[Game.weapons.current].kind != "melee" and absf(angle_difference(p.yaw, (at - me).angle())) < 0.35
		match q.role:
			"call":
				# Some distance first, then the phone. A gun in the face ends the call.
				if d < 4.5 and armed: _give_up(q)
				elif q.talk <= 0.0 and q.t < 4.0 and d < 14.0: _flee(q, me, dt)
				else:
					q.talk += dt
					o.state = 1; o.aim = 4; o.pace = 0.0
					q.label.text = tr("Calling the police") + " " + ".".repeat(1 + int(q.talk * 2.0) % 3)
					if q.talk > CALL: _called(q)
			"film":
				var yaw := (me - at).angle()
				if d < 6.0 and armed: _give_up(q)
				elif d > 13.0 and d < 60.0 and q.t < 30.0 and p.speed() < 9.0: k._step_officer(u, me, dt, 3.4)
				else:
					o.state = 1; o.pace = 0.0; o.aim = 5; o.place(o.x, o.y, o.h, yaw)
					if d < 26.0 and k._sees(o.x, o.y, o.h): q.talk += dt
					q.label.text = tr("Filming") + " " + ("●" if int(q.t * 2.0) % 2 else "○")
				if q.talk > FILM:
					k.describe(q.about.car if q.about.car else p.car, Game.places.jacket)
					if k.heat > 0.0: k.heat = minf(5.99, k.heat + 0.3)
					Bus.note.emit("You are on video now. Nice jacket.")
					_give_up(q)
				elif q.t > 40.0 or d > 60.0: _give_up(q)
			"fight":
				q.label.text = tr("Hey!") if q.t < 2.0 else ""
				if p.mode == PlayerBody.CAR or d > 26.0 or q.t > 25.0 or k.frozen(): _give_up(q)
				elif d > 1.15: k._step_officer(u, me, dt, 4.4); o.aim = 0
				else:
					o.state = 1; o.pace = 0.0; o.aim = 0; o.place(o.x, o.y, o.h, (me - at).angle())
					u.cool -= dt
					if u.cool <= 0.0 and absf(o.h - p.h) < 1.5:
						u.cool = 0.85; q.left = not q.left; Weapons.act(o, 2 if q.left else 1, 0.34)
						Game.sound.play("punch", p.x, p.y, p.h + 1.2, -3.0)
						if not Game.tumble.active: k.hurt_player(6.0, at)
			"caught":
				o.state = 1; o.pace = 0.0; o.aim = 6
				if q.t > 4.0: _give_up(q)
			"go":
				if q.t > 25.0 or d > 55.0:
					o.scale -= dt * 2.0
					if o.scale <= 0.05: _drop(q); people.erase(q); continue
				_flee(q, me, dt, 1.5 if d > 20.0 else 4.6)
		if q.label: q.label.position = World.to_godot(o.x, o.y, o.h + 2.35 * Game.size); q.label.visible = not Game.world.semantic
func _give_up(q: Person) -> void:
	q.role = "go"; q.t = 0.0; q.away = Vector2.INF
	if q.label: q.label.queue_free(); q.label = null
func _called(q: Person) -> void:
	var k := Game.classic
	Game.sound.ui("click", -6.0)
	k.reported(q.about)
	_give_up(q)
func _flee(q: Person, from: Vector2, dt: float, speed := 4.6) -> void:
	var o := q.unit.officer
	var at := Vector2(o.x, o.y)
	if q.away == Vector2.INF or at.distance_to(q.away) < 1.5:
		var best := -INF
		for i in 10:
			var a := (at - from).angle() + randf_range(-1.4, 1.4)
			var to := at + Vector2.from_angle(a) * randf_range(10.0, 22.0)
			if not Game.map.nav_free(to.x, to.y): continue
			var s := to.distance_to(from) + (12.0 if Game.map.nav_clear(at.x, at.y, to.x, to.y) else 0.0)
			if s > best: best = s; q.away = to
		if q.away == Vector2.INF: return
	Game.classic._step_officer(q.unit, q.away, dt, speed)
