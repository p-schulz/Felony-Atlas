class_name Wheel
extends Control
## All weapons in a ring, while the button for the next one is held; a short press still takes the
## next. The mouse, the right stick or the finger points, letting go takes it. The city crawls meanwhile.

const HOLD := 0.22                 # s until a press is a long one
const PACE := 0.12
const FIRM := 26.0                 # how far the mouse has to go to mean something

var open := false
var at := ""                       # what is pointed at
var _by := 0                       # which way a short press goes; 0: nothing is held
var _t := 0.0
var _grown := 0.0
var _pull := Vector2.ZERO
var _slots: Array[String] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; visible = false
func pace() -> float: return PACE if open else 1.0
func clear() -> void: open = false; visible = false; _by = 0
static func _may() -> bool: return Game.running and Game.classic.on and not Game.classic.frozen() and not Game.sandbox.on and Game.story.asking.is_empty() and not Cinema.on
func press(by: int, held: bool) -> void:
	if not held: Game.weapons.next(by); return
	_by = by; _t = 0.0; _pull = Vector2.ZERO
## Every frame, on the clock of the wall. stick: where the right one points, y down.
func tick(dt: float, held: bool, stick := Vector2.ZERO) -> void:
	if _by == 0: return
	if not _may(): clear(); return
	_t += dt
	if held:
		if not open and _t > HOLD: _show()
		if open:
			_grown = minf(1.0, _grown + dt * 7.0)
			if stick.length() > 0.5: _point(stick)
			queue_redraw()
		return
	if open: Game.weapons.select(at)
	else: Game.weapons.next(_by)
	clear()
func _show() -> void:
	open = true; visible = true; _grown = 0.0; at = Game.weapons.current; _pull = Vector2.ZERO
	_slots.clear()
	# Everything has its place, also what one does not have; what a festival brings only once one has it.
	for id: String in Weapons.LIST: if id not in Weapons.SEASONAL or Game.weapons.ammo.has(id): _slots.append(id)
	Game.sound.ui("click", -14.0)
func pull(by: Vector2) -> void:
	if not open: return
	_pull = (_pull + by).limit_length(FIRM * 2.2)
	if _pull.length() > FIRM: _point(_pull)
func _point(d: Vector2) -> void:
	var id := _slots[posmod(roundi((d.angle() + PI / 2.0) / TAU * _slots.size()), _slots.size())]
	if id == at or not Game.weapons.ammo.has(id): return
	at = id; Game.sound.ui("click", -18.0)
func _input(e: InputEvent) -> void:
	if open and e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION: pull(e.relative)

func _draw() -> void:
	if not open: return
	var out := minf(minf(size.x, size.y) * 0.42, 215.0)
	var inner := out * 0.45
	var n := _slots.size()
	var k := lerpf(0.86, 1.0, ease(_grown, 0.4))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35 * _grown))
	draw_set_transform(size / 2.0, 0.0, Vector2.ONE * k)
	draw_circle(Vector2.ZERO, inner - 4.0, Color(Look.SOOT, 0.9 * _grown), true, -1.0, true)
	for i in n:
		var id := _slots[i]
		var mine: bool = Game.weapons.ammo.has(id)
		var on := id == at
		var mid := i * TAU / n - PI / 2.0
		var half := PI / n - 0.018
		var pts := PackedVector2Array()
		for s in 13: pts.append(Vector2.from_angle(mid - half + s * half / 6.0) * (out if on else out * 0.96))
		for s in 13: pts.append(Vector2.from_angle(mid + half - s * half / 6.0) * inner)
		draw_colored_polygon(pts, Color(Look.RUST, 0.93) if on else Color(Look.SOOT, (0.82 if mine else 0.5) * _grown))
		var c := Vector2.from_angle(mid) * (inner + out) * 0.5
		var w := out * 0.36
		Grit.weapon(self, id, Rect2(c - Vector2(w / 2.0, out * 0.09), Vector2(w, out * 0.13)), (Look.ON if on else Look.BONE) if mine else Color(Look.BONE, 0.13))
		var left: int = Game.weapons.ammo.get(id, -1)
		if mine and left >= 0: _line(Look.head(), c + Vector2(0, out * 0.12), str(left), Look.px(17, true), Look.ON if on else Look.AMBER)
	draw_arc(Vector2.ZERO, inner - 4.0, 0, TAU, 64, Look.RUST, 2.0, true)
	_line(Look.head(), Vector2(0, -2), tr(Weapons.LIST[at].name).to_upper() if Look.caps else tr(Weapons.LIST[at].name), Look.px(21, true), Look.BONE, inner * 1.75)
	var rounds: int = Game.weapons.ammo.get(at, -1)
	_line(Look.text(), Vector2(0, 20), tr("%d rounds") % rounds if rounds >= 0 else tr("never empty"), Look.px(12), Look.DUST)
	draw_set_transform(Vector2.ZERO)
func _line(f: Font, m: Vector2, s: String, px: int, c: Color, most := 200.0) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if w > most: px = int(px * most / w); w = most
	draw_string(f, m + Vector2(-w / 2.0, px * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
