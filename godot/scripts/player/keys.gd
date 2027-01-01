class_name Keys
## Which key, mouse button or button of a controller does what. Defaults are those of project.godot and
## Gamepad; what the player changed is in the settings "keys" (action -> code: a physical key, or minus
## the number of a mouse button) and "pad" (button in Gamepad -> the button that stands in for it).

const LIST: Array[Array] = [["up", "FORWARD"], ["down", "BACK, BRAKE"], ["left", "LEFT"], ["right", "RIGHT"], ["use", "ENTER, LEAVE, ANSWER"], ["fire", "FIRE"], ["run", "RUN, FLY DOWN"], ["strafe", "HELD: WALK SIDEWAYS (TURN)"], ["brake", "JUMP, HANDBRAKE, FLY UP"],
	["weapon_next", "NEXT WEAPON"], ["skip", "SKIP DIALOG"], ["duty", "TAXI, AMBULANCE ... : WORK"], ["horn", "HORN, TOW ROPE"], ["radio", "RADIO STATION"], ["scan", "SURVEY VIEW"], ["map", "CITY MAP"], ["app", "SCANNER"], ["photo", "PHOTO AND REPLAY"], ["zoom_in", "ZOOM IN"], ["zoom_out", "ZOOM OUT"],
	["tilt", "TILT THE CAMERA"], ["follow", "CAMERA TURNS WITH YOU"], ["tip_up", "CAMERA FLATTER"], ["tip_down", "CAMERA STEEPER"], ["turret_left", "TANK TURRET LEFT"], ["turret_right", "TANK TURRET RIGHT"], ["controls", "MOUSE AIM OR TURN"], ["sound", "SOUND"],
	["next_time", "TIME OF DAY"], ["hour_back", "AN HOUR BACK"], ["hour_forward", "AN HOUR ON"], ["weather", "WEATHER"], ["pause", "STOP THE TRAFFIC"], ["classic", "CLASSIC MODE"], ["radius", "TRAFFIC RANGE"], ["perf", "PROFILER"], ["profile", "RECORD A PROFILE"], ["chat", "WRITE TO THE OTHERS"], ["console", "CONSOLE (DEVELOPER MODE)"], ["shadows", "SHADOWS"], ["glow", "GLOW"], ["retro", "PIXELS"], ["blood", "BLOOD"], ["trees", "TREES"], ["semantic", "SEMANTIC VIEW"]]
const MORE := { "strafe": KEY_CTRL, "scan": KEY_C, "app": KEY_BACKSPACE, "photo": KEY_F2, "tip_up": KEY_PAGEUP, "tip_down": KEY_PAGEDOWN, "perf": KEY_F3, "profile": KEY_F4, "chat": KEY_ENTER, "console": KEY_F7 }      # not in project.godot
## The other way round: buttons as Gamepad knows them, and what they do there.
const PAD: Array[Array] = [[JOY_BUTTON_Y, "ENTER, LEAVE, ANSWER"], [JOY_BUTTON_A, "JUMP, CLIMB, HANDBRAKE"], [JOY_BUTTON_X, "FIRE"], [JOY_BUTTON_B, "BRAKE, SKIP DIALOG"], [JOY_BUTTON_LEFT_SHOULDER, "WEAPON BEFORE, TURRET"], [JOY_BUTTON_RIGHT_SHOULDER, "NEXT WEAPON, TURRET, WORK"],
	[JOY_BUTTON_LEFT_STICK, "RUN, RADIO"], [JOY_BUTTON_RIGHT_STICK, "HORN, SURVEY VIEW"], [JOY_BUTTON_DPAD_UP, "ZOOM IN"], [JOY_BUTTON_DPAD_DOWN, "ZOOM OUT"], [JOY_BUTTON_DPAD_LEFT, "CITY MAP"], [JOY_BUTTON_DPAD_RIGHT, "CAMERA"], [JOY_BUTTON_BACK, "SCANNER"]]
const PAD_NAMES := { JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right", JOY_BUTTON_BACK: "Select" }
const MOUSE := { MOUSE_BUTTON_RIGHT: "Right mouse button", MOUSE_BUTTON_MIDDLE: "Middle mouse button", MOUSE_BUTTON_XBUTTON1: "Mouse button 4", MOUSE_BUTTON_XBUTTON2: "Mouse button 5" }

static var _born := {}             # action -> its events before anyone changed them

## Puts the player's choice into the InputMap.
static func apply() -> void:
	if _born.is_empty():
		for a: String in MORE:
			if InputMap.has_action(a): continue
			InputMap.add_action(a); InputMap.action_add_event(a, _event(MORE[a]))
		InputMap.action_add_event("weapon_next", _event(-MOUSE_BUTTON_MIDDLE))
		InputMap.action_add_event("app", _event(KEY_F1))
		for q in LIST: _born[q[0]] = InputMap.action_get_events(q[0])
	var own: Dictionary = Settings.get_value("keys")
	for q in LIST:
		var a: String = q[0]
		InputMap.action_erase_events(a)
		if own.has(a): InputMap.action_add_event(a, _event(own[a]))
		for i in _born[a].size():
			var e: InputEvent = _born[a][i]
			# The second keys of an action stay, unless someone else has them now.
			if i == 0 and own.has(a) or own.values().has(_code(e)): continue
			InputMap.action_add_event(a, e)
static func _event(code: int) -> InputEvent:
	if code < 0:
		var b := InputEventMouseButton.new()
		b.button_index = -code as MouseButton; b.device = -1
		return b
	var k := InputEventKey.new()
	k.physical_keycode = code as Key; k.device = -1
	return k
static func _code(e: InputEvent) -> int: return -e.button_index if e is InputEventMouseButton else (e as InputEventKey).physical_keycode
static func own(action: String) -> bool: return Settings.get_value("keys").has(action)
static func code(action: String) -> int:
	if own(action): return Settings.get_value("keys")[action]
	return _code(_born[action][0]) if _born.has(action) and _born[action] else 0
## Whether an input may become a key: 0 if not. The digits choose weapons and answers.
static func taken_from(e: InputEvent) -> int:
	if e is InputEventMouseButton: return -e.button_index if MOUSE.has(e.button_index) else 0
	if not e is InputEventKey: return 0
	var k: int = e.physical_keycode
	return 0 if k in [KEY_NONE, KEY_ESCAPE, KEY_META, KEY_ALT] or k >= KEY_0 and k <= KEY_9 else k
## Whoever had the key gets the old one of this action.
static func bind(action: String, to: int) -> void:
	var d: Dictionary = Settings.get_value("keys").duplicate()
	var before := code(action)
	if before == to: return
	for q in LIST: if q[0] != action and code(q[0]) == to: d[q[0]] = before
	d[action] = to
	Settings.put("keys", d)
static func bind_pad(role: int, to: int) -> void:
	if not PAD_NAMES.has(to): return
	var d: Dictionary = Settings.get_value("pad").duplicate()
	var before := button(role)
	for q in PAD: if button(q[0]) == to: d[q[0]] = before
	d[role] = to
	Settings.put("pad", d)
static func button(role: int) -> int: return Settings.get_value("pad").get(role, role)
static func reset() -> void: Settings.put("keys", {}); Settings.put("pad", {}); Settings.put("swap_ab", false)

# ---------- menus ----------
## Godot has no button of a controller for "accept" and "cancel". These two stay where they are,
## whatever the game uses them for.
static func yes() -> JoyButton: return JOY_BUTTON_B if Settings.get_value("swap_ab") else JOY_BUTTON_A
static func no() -> JoyButton: return JOY_BUTTON_A if Settings.get_value("swap_ab") else JOY_BUTTON_B

# ---------- their names ----------
static func label(action: String) -> String: return title(code(action))
static func pad(role: int) -> String: return Lang.t(PAD_NAMES[button(role)])
## As it is printed on this keyboard: Z and Y change places on a German one.
static func title(c: int) -> String:
	if c < 0: return Lang.t(MOUSE.get(-c, "Mouse"))
	var k := c as Key
	if DisplayServer.get_name() != "headless" and c < KEY_SPECIAL:
		var here := DisplayServer.keyboard_get_label_from_physical(k)
		if here != KEY_NONE: k = here
	var s := OS.get_keycode_string(k)
	return Lang.t({ "Period": ".", "Comma": ",", "Minus": "-", "Equal": "=", "QuoteLeft": "`", "AsciiCircum": "^", "CapsLock": "Caps Lock", "PageUp": "Page up", "PageDown": "Page down" }.get(s, s))
