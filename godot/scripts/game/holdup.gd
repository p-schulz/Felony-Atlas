class_name Holdup
## Robbing a shop: with a gun at the counter. The owner puts money on it, step by step, while the
## alarm runs. Longer means more money and more police. One in four has a gun as well.

static var STEP: float = Balance.num("money/holdup/every")  # s
static var MOST: int = Balance.whole("money/holdup/most")  # steps
static var CASH: Dictionary = Balance.of("money/tills")
static var SHUT: float = Balance.num("money/holdup/shut")  # s until it opens again
static var ROB: Dictionary = Balance.of("money/holdup")

var at := {}                       # the shop
var owner: Classic.Unit
var got := 0
var shut := {}                     # shop -> until when
var night := false                  # breaking in: nobody there, more money, louder
var luck: float = ROB.armed                   # that the owner is armed
var _t := 0.0
var _n := 0
var _armed := false
var _label: Label3D

func on() -> bool: return not at.is_empty()
static func able() -> bool: return Game.classic.on and Weapons.LIST[Game.weapons.current].kind != "melee"
func closed(q: Dictionary) -> bool: return shut.get(q.id, -1.0) > Game.now
func start(q: Dictionary, broken := false) -> void:
	var p := Game.player
	at = q; got = 0; _t = 0.0; _n = 0; night = broken
	if night:
		Deed.me(Deed.OPEN)
		_label = Game.witness.tag("", Color("8ef0a0"))
		_label.position = World.to_godot(q.x, q.y, q.h + 3.7 * Game.size)
		Game.sound.play("glass", q.x, q.y, q.h + 1.0, 0.0)
		Game.news.note("burglar")
		Bus.banner.emit(tr_("Break-in"), tr_("The alarm runs from the first second"), "")
		Game.classic.crime("robbery", q.x, q.y)
		return
	_armed = randf() < luck
	var spot := Vector2(q.x, q.y) + Vector2.from_angle(q.yaw + PI / 2) * 1.1
	if Game.map.blocked(spot.x, spot.y, q.h) or Game.map.near_lane(spot.x, spot.y, 1.5, false) >= 0: spot = Vector2(q.x, q.y)
	owner = Game.indoors.give_clerk() if Game.indoors.on() else null
	if owner: owner.officer.state = 1
	else: owner = Game.witness.person(null, Vector3(spot.x, spot.y, q.h), (Vector2(p.x, p.y) - spot).angle())
	_label = Game.witness.tag("", Color("8ef0a0"))
	Game.classic.crime("robbery", q.x, q.y)
	if Game.traffic: Game.traffic.scare(q.x, q.y, 25.0, 8.0)
	Bus.banner.emit(tr_("Robbery"), tr_("Stay close. Leave when it is enough"), "")
static func tr_(s: String) -> String: return Lang.t(s)
func update(dt: float) -> void:
	if not on(): return
	var p := Game.player
	var k := Game.classic
	if night: _plunder(dt); return
	if k.frozen() or owner not in k.others: _end(owner not in k.others); return
	var o := owner.officer
	var me := Vector2(p.x, p.y)
	var d := me.distance_to(Vector2(o.x, o.y))
	if owner.side_of != "civil": _fight(d); return
	o.state = 1; o.pace = 0.0; o.aim = 6
	o.place(o.x, o.y, o.h, (me - Vector2(o.x, o.y)).angle())
	_label.position = World.to_godot(o.x, o.y, o.h + 3.7 * Game.size)
	_label.text = Game.money_text(got)
	if d > 7.0 or p.mode == PlayerBody.CAR: _end(); return
	k.seen = minf(k.seen, 5.0)        # the alarm tells them where
	_t += dt * (2.0 if Game.feats.on("till") else 1.0)
	if _t < (_n + 1) * STEP: return
	_n += 1
	if _armed and _n == 3:
		# Enough of this.
		owner.side_of = "shop"; owner.gun = "shotgun" if at.kind == "guns" else "pistol"; owner.hp = 2; owner.awake = true; owner.cool = 0.7
		o.aim = 0
		_label.text = tr_("Not today!"); _label.modulate = Color("ff6a5a")
		return
	var n := roundi(CASH[at.kind] * randf_range(ROB.varies[0], ROB.varies[1]))
	got += n; Game.money += n
	Game.sound.play("pickup", o.x, o.y, o.h + 1.0, -8.0)
	if _n in [6, 11]: k.crime("robbery", at.x, at.y)
	if _n >= MOST: _end()
## Three seconds for the door, then the till, quicker than any owner.
func _plunder(dt: float) -> void:
	var p := Game.player
	var k := Game.classic
	if k.frozen() or p.mode == PlayerBody.CAR or Vector2(p.x - at.x, p.y - at.y).length() > 4.0: _end(); return
	k.seen = minf(k.seen, 5.0)
	_t += dt * (2.0 if Game.feats.on("till") else 1.0)
	_label.text = tr_("The door ...") if _t < 3.0 else Game.money_text(got)
	if _t < 3.0 + (_n + 1) * 0.7: return
	_n += 1
	var n := roundi(CASH[at.kind] * ROB.night * randf_range(ROB.varies[0], ROB.varies[1]))
	got += n; Game.money += n
	Game.sound.play("pickup", p.x, p.y, p.h + 1.0, -8.0)
	if _n in [4, 8]: k.crime("robbery", at.x, at.y)
	if _n >= 10: _end()
func _fight(d: float) -> void:
	_label.visible = false
	if d > 45.0: _end()
func _end(dead := false) -> void:
	if owner and owner in Game.classic.others and Game.indoors.on(): owner.side_of = "civil"; Game.indoors.take(owner)
	elif owner and owner in Game.classic.others:
		var q := Witness.Person.new()
		owner.side_of = "civil"; owner.officer.aim = 0
		q.unit = owner
		Game.witness.people.append(q); Game.witness._give_up(q)
	if dead and _armed and owner and owner.side_of == "shop": var n: int = CASH[at.kind] * ROB.beaten; got += n; Game.money += n
	shut[at.id] = Game.now + SHUT
	if got > 0:
		Game.feats.note("robber")
		Bus.banner.emit("+" + Game.money_text(got), tr_("Out of the till"), "good")
		Game.save.due = true
	clear()
func clear() -> void: at = {}; night = false; owner = null; if _label: _label.queue_free(); _label = null
