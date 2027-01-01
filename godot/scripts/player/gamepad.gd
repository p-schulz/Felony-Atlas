class_name Gamepad
## A game controller for free roam (port of web/src/play/gamepad.js). It takes over as soon as a
## stick or button is used and hands back when the mouse or keyboard is.
##
## On foot: the left stick walks where it points (a full push or L3 runs), the right stick aims,
##   A jumps, X or RT fires. With a tilted camera the right stick turns and tilts that instead. LT held
##   walks sideways: they look where the camera does, and in turn mode or seen from above, where they looked already. LB or RB held opens the wheel of weapons. Driving: left stick steers, RT accelerates, LT or B brakes and
##   reverses, A is the handbrake, X fires the tank's gun, LB / RB or the right stick turn the
##   turret. Always: Y enters, leaves and answers, D-pad up / down zoom, right changes the camera, left
##   opens the city map, Select (View, Share) the scanner, Start opens the game menu (main.gd), B skips dialog on foot. In a vehicle R3 is the
##   horn and L3 changes the radio station; on foot LB and RB change the weapon.
## While a question waits for its answer (ChoiceBox, RingBox): D-pad and left stick step through, A takes, B
##   leaves; nobody walks meanwhile (answer()).
## In a helicopter the left stick flies where it points, the right one turns the nose, RT climbs, LT sinks.

const DEAD := 0.18

var active := false
var aim := Vector2.INF             # where the right stick points, on the ground
var turret := 0.0
var fire := false
var pressed: Array[String] = []    # actions since the last read: use, jump, zoom_in, ...
var view_turn := 0.0               # how far the camera is turned from north up
var orbit := false                 # it is tilted: the right stick turns it
var look := 0.0                    # ... to the right, -1 .. 1
var tip := 0.0                     # ... and up, toward the horizon
var _device := -1
var _was := {}
var _locked := NAN                 # where they look while LT is held
var _spent := {}                   # buttons that answered a question: nothing else until they are let go
var _pushed := -1                  # ms, when the right stick went down

func device() -> int: return maxi(0, _device)
func _axis(i: JoyAxis) -> float:
	var v := Input.get_joy_axis(_device, i)
	return 0.0 if absf(v) < DEAD else signf(v) * (absf(v) - DEAD) / (1.0 - DEAD)
func _down(b: JoyButton) -> bool: return not _spent.has(Keys.button(b)) and Input.is_joy_button_pressed(_device, Keys.button(b) as JoyButton)      # b: as in the list above
func down(b: JoyButton) -> bool: return _device >= 0 and _down(b)
## Where the right stick points, y down as on the screen.
func right() -> Vector2: return Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y))
func _edge(b: JoyButton, action: String) -> void:
	var now := _down(b)
	if now and not _was.get(b, false) and active: pressed.append(action)
	_was[b] = now

static func _firm(d: int) -> bool:
	for a in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]: if absf(Input.get_joy_axis(d, a)) > 0.5: return true
	return range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1).any(func(b: int) -> bool: return Input.is_joy_button_pressed(d, b))

## Whatever is pressed now was meant for something else.
func hold() -> void: for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): _was[b] = true
## This frame's input, or null while no controller is in use.
func read(p: PlayerBody) -> Intent:
	pressed.clear(); fire = false; aim = Vector2.INF; turret = 0.0; look = 0.0; tip = 0.0
	var pads := Input.get_connected_joypads()
	if pads.is_empty(): active = false; return null
	if _device not in pads: _device = pads[0]
	for b: int in _spent.keys(): if not Input.is_joy_button_pressed(_device, b): _spent.erase(b)
	# Handhelds list more than one, and not all of them are the one in your hands: whichever is used counts.
	if pads.size() > 1 and not _firm(_device): for d in pads: if d != _device and _firm(d): _device = d; _was.clear(); break
	var l := Vector2(_axis(JOY_AXIS_LEFT_X), -_axis(JOY_AXIS_LEFT_Y))
	var r := Vector2(_axis(JOY_AXIS_RIGHT_X), -_axis(JOY_AXIS_RIGHT_Y))
	var gas := Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_RIGHT)
	var brk := Input.get_joy_axis(_device, JOY_AXIS_TRIGGER_LEFT)
	var used := l != Vector2.ZERO or r != Vector2.ZERO or gas > 0.3 or brk > 0.3
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): used = used or _down(b)
	# To take over it needs a firm push: a worn stick that rests off centre must not lock out the keyboard.
	if used and (active or maxf(l.length(), r.length()) > 0.5 or gas > 0.3 or brk > 0.3 or range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1).any(func(b: int) -> bool: return _down(b))): active = true
	_edge(JOY_BUTTON_Y, "use"); _edge(JOY_BUTTON_DPAD_UP, "zoom_in"); _edge(JOY_BUTTON_DPAD_DOWN, "zoom_out"); _edge(JOY_BUTTON_DPAD_RIGHT, "camera")
	_edge(JOY_BUTTON_BACK, "app"); _edge(JOY_BUTTON_DPAD_LEFT, "map"); _edge(JOY_BUTTON_A, "jump"); _edge(JOY_BUTTON_B, "skip")
	# A push: the horn in a vehicle, held for a moment the survey view. On foot always that.
	var r3 := _down(JOY_BUTTON_RIGHT_STICK)
	var now := Time.get_ticks_msec()
	if r3 and not _was.get(JOY_BUTTON_RIGHT_STICK, false):
		_pushed = now
		if active and not (p and p.mode == PlayerBody.CAR): pressed.append("scan"); _pushed = -1
	elif r3 and _pushed > 0 and now - _pushed > 350: _pushed = -1; pressed.append("scan")
	elif not r3 and _pushed > 0: _pushed = -1; pressed.append("horn")
	_was[JOY_BUTTON_RIGHT_STICK] = r3
	if p and p.mode == PlayerBody.CAR: 
		_edge(JOY_BUTTON_LEFT_STICK, "radio")
		if p.car.type != "tank": _edge(JOY_BUTTON_RIGHT_SHOULDER, "duty")
	else: _edge(JOY_BUTTON_RIGHT_SHOULDER, "weapon_next"); _edge(JOY_BUTTON_LEFT_SHOULDER, "weapon_prev")
	if not active or p == null: return null
	var k := Intent.new()
	var mag := minf(1.0, l.length())
	if orbit: look = r.x; tip = r.y
	if p.mode == PlayerBody.FOOT:
		fire = _down(JOY_BUTTON_X) or gas > 0.5
		k.run = mag > 0.85 or _down(JOY_BUTTON_LEFT_STICK)
		walk(k, p, l, r, brk)
		return k
	if p.car.type == "heli":
		# Left stick flies where it points, right stick turns the nose, RT up, LT down.
		fire = _down(JOY_BUTTON_X)
		k.move = l.rotated(view_turn)
		k.lift = clampf(gas, 0.0, 1.0) - clampf(maxf(brk, float(_down(JOY_BUTTON_B))), 0.0, 1.0)
		if orbit:
			if absf(r.x) > 0.1: k.face = view_turn + PI / 2.0
		elif r.length() > 0.35: k.face = r.angle() + view_turn; aim = Vector2(p.x, p.y) + r.rotated(view_turn) * 30.0
		return k
	k.steer = -l.x
	if _down(JOY_BUTTON_B): brk = 1.0
	if gas > 0.05: k.up = true; k.gas = gas
	elif brk > 0.05: k.down = true; k.gas_down = brk
	k.brake = _down(JOY_BUTTON_A)
	fire = _down(JOY_BUTTON_X)
	if r.length() > 0.35: aim = Vector2(p.x, p.y) + (Vector2(0, 1) if orbit else r).rotated(view_turn) * 30.0
	else: turret = float(_down(JOY_BUTTON_LEFT_SHOULDER)) - float(_down(JOY_BUTTON_RIGHT_SHOULDER))
	return k

# ---------- questions ----------
const FIRST := 0.4                 # s until a direction that is held steps again
const NEXT := 0.14
const FRESH := 300                 # ms in which a jump or a kick does not yet count as an answer
var _q := {}                       # the question it is about
var _since := 0
var _seen := {}                    # buttons that were down the last time
var _rest := false                 # the stick was let go since it came up: until then it still walks
var _step := 0
var _wait := 0.0
## Free hands: on foot, or in something that stands still. Who drives answers with the D-pad and the button for Use only.
static func idle(p: PlayerBody) -> bool: return p.mode == PlayerBody.FOOT or p.mode == PlayerBody.CAR and not p.aloft and p.speed() < 1.0
## The same with the real controller, and the input of this frame without what went into it.
func ask(q: Dictionary, p: PlayerBody, k: Intent, dt: float) -> Intent:
	if q.is_empty(): _q = {}; return k
	if not active or _device < 0 or k == null: return k
	var held := {}
	for b in range(JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT + 1): if Input.is_joy_button_pressed(_device, b): held[b] = true
	var free := idle(p)
	var l := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	pressed = answer(q, held, l, free, pressed, dt)
	if not free or q.get("ring", false) or not _rest: return k
	if p.mode == PlayerBody.CAR: k.steer = 0.0; return k      # the pedals still drive off
	fire = false
	return Intent.new()
## What a question makes of the buttons (physical ones, as in menus) and the left stick, y down: "ask_next", "ask_prev",
## "ask_take", "ask_leave", and of `others` what it leaves alone.
func answer(q: Dictionary, held: Dictionary, stick: Vector2, free: bool, others: Array[String], dt: float) -> Array[String]:
	if not is_same(q, _q): _q = q; _since = Time.get_ticks_msec(); _seen = held.duplicate(); _rest = false; _step = 0
	var r: Array[String] = []
	var fresh := {}
	for b: int in held: if not _seen.has(b): fresh[b] = true
	var ring: bool = q.get("ring", false)
	if stick.length() < 0.3: _rest = true
	var way := int(held.has(JOY_BUTTON_DPAD_DOWN) or held.has(JOY_BUTTON_DPAD_RIGHT)) - int(held.has(JOY_BUTTON_DPAD_UP) or held.has(JOY_BUTTON_DPAD_LEFT))
	if way == 0 and free and not ring and _rest and absf(stick.y) > 0.5: way = int(signf(stick.y))
	_wait = _wait - dt if way == _step else 0.0
	if way and _wait <= 0.0:
		_wait = FIRST if way != _step else NEXT
		r.append("ask_next" if way > 0 else "ask_prev")
	_step = way
	var late := Time.get_ticks_msec() - _since > FRESH
	var leaves: bool = q.get("leave", -1) >= 0 or q.get("phone", false)
	if late and (free and fresh.has(Keys.yes()) or "use" in others): r.append("ask_take")
	elif late and free and leaves and fresh.has(Keys.no()): r.append("ask_leave")
	elif free and fresh.has(JOY_BUTTON_RIGHT_SHOULDER): r.append("ask_next")
	elif free and fresh.has(JOY_BUTTON_LEFT_SHOULDER): r.append("ask_prev")
	# The rest goes on, but for what the same buttons do otherwise.
	var gone: Array[String] = ["use", "zoom_in", "zoom_out", "camera", "map"]
	if free: gone.append_array(["jump", "weapon_next", "weapon_prev", "duty"]); if leaves: gone.append("skip")
	for a in others: if a not in gone: r.append(a)
	if free: for b: int in held: if b not in [JOY_BUTTON_X, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_BACK, JOY_BUTTON_START]: _spent[b] = true
	_seen = held.duplicate()
	return r

## Which way they go and look, by the two sticks and LT.
func walk(k: Intent, p: PlayerBody, l: Vector2, r: Vector2, brk: float) -> void:
	var side := brk > 0.3 and not p.swim
	if not side: _locked = NAN
	elif is_nan(_locked): _locked = p.yaw
	if not orbit and r.length() > 0.35:
		k.face = r.angle() + view_turn; k.snap = true; k.move = l.rotated(view_turn)
		if side: _locked = k.face
	elif side: k.face = _locked if not orbit or Settings.get_value("controls") != "standard" else view_turn + PI / 2.0; k.snap = true; k.move = l.rotated(view_turn)
	elif l != Vector2.ZERO: k.face = l.angle() + view_turn; k.up = true
