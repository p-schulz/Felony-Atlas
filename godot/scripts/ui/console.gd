class_name Console
extends Control
## A line to type commands into, for developers (F7 in developer mode). The city goes on behind it, the player
## stands still. Tab completes, up and down bring back what was typed before. A command is a method _c_<name>
## that gets the words behind it and answers with a text.

const KEEP := 200
const PX := 14
## name -> [what it takes, what it does]
const COMMANDS := {
	"help": ["[command]", "What there is, or how one of them is used"],
	"pos": ["", "Where you are, also into the clipboard"],
	"tp": ["<x> <y> | <kind of place> | home | car | mission | marker", "Takes you there, with your vehicle"],
	"unstick": ["", "FIX ME from the menu: the nearest free spot"],
	"places": ["", "Kinds of places, how many, and how far the nearest is"],
	"up": ["[m]", "Lifts you up, 30 m if you say nothing"],
	"money": ["<dollars>", "More of it, or less"],
	"heat": ["<0-5>", "How much the police want you"],
	"health": ["[0-100]", "Health, armour and breath"],
	"god": ["", "Nothing hurts you, on or off"],
	"climb": ["", "Climbing whole fronts of houses, on or off"],
	"give": ["<weapon> [rounds] | all", "Weapons"],
	"cheat": ["[name]", "Any cheat, earned or not"],
	"car": ["[type]", "A vehicle next to you"],
	"fix": ["", "Repairs your vehicle"],
	"tow": ["", "Tows away all you left somewhere"],
	"own": ["[all]", "The nearest safe house is yours"],
	"time": ["<hour>", "The clock, such as 21.5"],
	"speed": ["<percent>", "How fast everything runs"],
	"weather": ["<name>", "The weather"],
	"season": ["<name>", "The time of year"],
	"missions": ["", "All missions of the story, and which are done"],
	"mission": ["<id>", "Starts it, without the phone"],
	"skip": ["", "The current step of the mission counts as done"],
	"fail": ["", "Gives the current job up"],
	"set": ["<setting> [value]", "Any setting of the game. Without a value: what it is"],
	"perf": ["", "The profiler"],
	"net": ["[lines] | on | off", "The network log. On: new lines appear here by themselves"],
	"save": ["", "Saves the world, also far from a safe house"],
	"clear": ["", "An empty console"],
	"close": ["", "Closes it"],
}
## With others in the city only what changes nothing there.
const HARMLESS := ["help", "pos", "places", "perf", "net", "clear", "close"]

var writing := false
var _said: Array[String] = []
var _typed: Array[String] = []
var _at := 0
var _net := 0                      # lines of the network log seen so far
var _edit := LineEdit.new()
var _out := RichTextLabel.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_out.scroll_following = true; _out.bbcode_enabled = false; _out.selection_enabled = true
	_out.focus_mode = FOCUS_NONE
	_edit.max_length = 200; _edit.context_menu_enabled = false; _edit.caret_blink = true; _edit.keep_editing_on_text_submit = true
	for c: Control in [_out, _edit]: add_child(c)
	_edit.text_submitted.connect(func(s: String) -> void: _edit.clear(); enter(s))
	_edit.gui_input.connect(_key)
func _key(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed): return
	if e.is_action_pressed("ui_cancel") or e.physical_keycode == KEY_F7 or e.is_action("console"): close()
	elif e.keycode == KEY_TAB: _complete()
	elif e.keycode in [KEY_UP, KEY_DOWN] and _typed:
		_at = clampi(_at + (-1 if e.keycode == KEY_UP else 1), 0, _typed.size())
		_edit.text = _typed[_at] if _at < _typed.size() else ""
		_edit.caret_column = _edit.text.length()
	else: return
	_edit.accept_event()
func open() -> void:
	if writing: return
	writing = true; visible = true
	Look.ink(_edit, "BONE"); Look.clothe(_edit, ["normal", "focus"], "RUST", 6.0, 0.95)
	_out.add_theme_color_override("default_color", Look.BONE)
	_edit.add_theme_font_size_override("font_size", Look.letters(PX + 1)); _out.add_theme_font_size_override("normal_font_size", Look.letters(PX))
	_edit.placeholder_text = tr("Command. Tab completes, help lists them")
	if _said.is_empty(): _say(tr("Type help for the commands."))
	_lay()
	_edit.clear(); _edit.grab_focus(); _edit.edit()
func close() -> void:
	if not writing: return
	writing = false; visible = false
	_edit.release_focus()
	if Settings.touch: DisplayServer.virtual_keyboard_hide()
func _notification(what: int) -> void: if what == NOTIFICATION_RESIZED and writing: _lay()
func _lay() -> void:
	var m := Hud.safe_margins(self) if Settings.touch else Vector4.ZERO
	# On a phone the keyboard takes the lower half.
	var tall := size.y * (0.32 if Settings.touch else 0.42)
	_edit.size = Vector2(size.x - 32.0 - m.x - m.z, 0)
	_edit.position = Vector2(16.0 + m.x, tall - _edit.size.y)
	_out.position = Vector2(20.0 + m.x, 12.0 + m.y); _out.size = Vector2(_edit.size.x - 8.0, _edit.position.y - _out.position.y - 8.0)
	queue_redraw()
func _process(_dt: float) -> void: if writing and _net != NetLog.count: _listen()
## What came over the network since the last look.
func _listen() -> void:
	var n := mini(NetLog.count - _net, mini(50, NetLog.tail.size()))
	_net = NetLog.count
	if Settings.get_value("net_live") and n > 0: _say("\n".join(NetLog.tail.slice(-n)))
func _draw() -> void: draw_rect(Rect2(0, 0, size.x, _edit.position.y + _edit.size.y + 10.0), Color(Look.SOOT, 0.88))
func _say(t: String) -> void:
	_said.append(t)
	while _said.size() > KEEP: _said.pop_front()
	_out.text = "\n".join(_said)
## Runs a line and says what came of it.
func enter(line: String) -> String:
	line = line.strip_edges()
	if line == "": return ""
	_typed.erase(line); _typed.append(line); _at = _typed.size()
	_say("> " + line)
	var words := line.split(" ", false)
	var name_ := words[0].to_lower()
	var answer := ""
	if not COMMANDS.has(name_): answer = tr("There is no such command: %s") % name_
	elif Game.session and not name_ in HARMLESS: answer = tr("Not while others are here.")
	else: answer = str(call("_c_" + name_, words.slice(1)))
	if answer: _say(answer)
	return answer

# ---------- completing ----------
## What may stand behind a command.
func _words(name_: String) -> Array:
	match name_:
		"help": return COMMANDS.keys()
		"tp": return Places.KINDS.keys().filter(func(k: String) -> bool: return k != "store") + ["home", "car", "mission", "marker"]
		"give": return Weapons.LIST.keys() + ["all"]
		"cheat": return Feats.CHEATS.keys()
		"car": return Game.VEHICLES.keys()
		"weather": return Weather.STATES.keys() + ["cycle"]
		"season": return World.SEASONS.keys()
		"mission": return Story.data.missions.map(func(m: Dictionary) -> String: return m.id)
		"set": return Settings.values.keys()
		"net": return ["on", "off"]
	return []
func complete(line: String) -> String:
	var w := line.split(" ")
	var from: Array = COMMANDS.keys() if w.size() == 1 else _words(w[0].to_lower()) if w.size() == 2 else []
	var fit := from.filter(func(t: String) -> bool: return t.begins_with(w[-1]))
	if fit.is_empty(): return line
	var same: String = fit[0]
	for t: String in fit: while not t.begins_with(same): same = same.left(-1)
	w[-1] = same + (" " if fit.size() == 1 else "")
	if fit.size() > 1 and " ".join(w) == line: _say("  ".join(fit))
	return " ".join(w)
func _complete() -> void: _edit.text = complete(_edit.text); _edit.caret_column = _edit.text.length()

# ---------- commands ----------
func _usage(name_: String) -> String: return (name_ + " " + COMMANDS[name_][0]).strip_edges()
func _on(yes: bool) -> String: return tr("On") if yes else tr("Off")
func _c_help(w: PackedStringArray) -> String:
	if w and COMMANDS.has(w[0]):
		var some := _words(w[0]) if w[0] != "help" else []
		return _usage(w[0]) + "\n  " + tr(COMMANDS[w[0]][1]) + ("\n  " + ", ".join(some) if some else "")
	var t: Array[String] = []
	for k: String in COMMANDS: t.append(_usage(k) + "  -  " + tr(COMMANDS[k][1]))
	return "\n".join(t)
func _c_pos(_w: PackedStringArray) -> String:
	var p := Game.player
	var t := "%.1f %.1f" % [p.x, p.y]
	DisplayServer.clipboard_set("tp " + t)
	return t + "   h %.1f   %d°" % [p.h, posmod(roundi(rad_to_deg(p.yaw)), 360)]
func _go(at: Vector2, h := 0.0) -> String:
	var p := Game.player
	var lim := Game.world.half - 6.0
	if p.rides or p.h < Below.EDGE or Game.below.on(): return tr("Not from here.")
	at = at.clamp(Vector2(-lim, -lim), Vector2(lim, lim))
	var car := p.car if p.mode == PlayerBody.CAR else null
	if car and car.type != "heli":
		var l := Game.jobs.near_lane(at.x, at.y, 200.0)
		if l.is_empty(): return tr("No street near there.")
		p.x = l.x; p.y = l.y; p.h = l.h; p.yaw = l.yaw; p.vx = 0.0; p.vy = 0.0
		car.place(p.x, p.y, p.h, p.yaw)
		return "%.1f %.1f" % [p.x, p.y]
	if car: return tr("Not from here.")
	var g := Game.map.height(at.x, at.y, h, 60.0)
	var to := Jobs.clear_spot(Vector3(at.x, at.y, h if is_nan(g) else g))
	p.stand(to.x, to.y, to.z, p.yaw)
	return "%.1f %.1f" % [p.x, p.y]
func _c_tp(w: PackedStringArray) -> String:
	if w.size() >= 2 and w[0].is_valid_float() and w[1].is_valid_float(): return _go(Vector2(float(w[0]), float(w[1])))
	if w.is_empty(): return _usage("tp")
	match w[0]:
		"home":
			var own := Game.places.nearest("house", true)
			return _go(Vector2(own.x, own.y), own.h) if own else tr("There is none.")
		"car": return _go(Vector2(Game.towing.last.x, Game.towing.last.y), Game.towing.last.h) if Game.towing.last else tr("There is none.")
		"marker": return _go(Game.route.marker) if Game.route.marker != Vector2.INF else tr("There is none.")
		"mission":
			if Game.jobs.state != "active" or Game.jobs.job.get("kind", "") != "story": return tr("There is none.")
			var t := Game.story.target()
			return _go(Vector2(t.x, t.y), t.h) if t.has("x") else tr("There is none.")
	if not Places.KINDS.has(w[0]): return _usage("tp")
	var q := Game.places.nearest(w[0])
	return _go(Vector2(q.x, q.y), q.h) if q else tr("There is none.")
func _c_unstick(_w: PackedStringArray) -> String:
	var why := Game.unstuck.fix()
	return why if why else _c_pos([])
func _c_places(_w: PackedStringArray) -> String:
	var t: Array[String] = []
	for k: String in Places.KINDS:
		var all := Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == k)
		if all: t.append("%s  %d  %d m" % [k, all.size(), all.map(func(q: Dictionary) -> float: return Vector2(q.x - Game.player.x, q.y - Game.player.y).length()).min()])
	return "\n".join(t)
func _c_up(w: PackedStringArray) -> String:
	var p := Game.player
	if p.mode != PlayerBody.FOOT or p.rides: return tr("On foot only.")
	p.h += float(w[0]) if w else 30.0
	p.air = true; p.vz = 0.0; p.fall_top = p.h
	return "h %.1f" % p.h
func _c_money(w: PackedStringArray) -> String:
	if w: Game.money = maxi(0, Game.money + int(w[0]))
	return "$%d" % Game.money
func _c_heat(w: PackedStringArray) -> String:
	var k := Game.classic
	if w:
		if not k.on: return tr("Only in classic mode.")
		Game.feats.active.erase("police"); k.heat = clampf(float(w[0]), 0.0, 5.0); k.seen = 0.0
	return str(k.level())
func _c_health(w: PackedStringArray) -> String:
	var n := clampf(float(w[0]), 0.0, 100.0) if w else 100.0
	if n <= 0.0: Game.classic.hurt_player(1e4)
	else: Game.classic.health = n; Game.classic.armour = n; Game.player.breath = 1.0
	return "%d" % n
func _c_god(_w: PackedStringArray) -> String: return _flip("skin")
func _flip(id: String) -> String:
	var a := Game.feats.active
	if a.has(id): a.erase(id)
	else: a[id] = true
	return _on(a.has(id)) if Game.feats.allowed() else tr("Cheats work here once the story has been told.")
func _c_climb(_w: PackedStringArray) -> String:
	Settings.put("climb_all", not Settings.get_value("climb_all"))
	return _on(Settings.get_value("climb_all"))
func _c_give(w: PackedStringArray) -> String:
	if not Game.classic.on: return tr("Only in classic mode.")
	if w.is_empty() or w[0] != "all" and not Weapons.LIST.has(w[0]): return ", ".join(Weapons.LIST.keys())
	for id: String in Weapons.LIST: if id == w[0] or w[0] == "all" and id not in Weapons.SEASONAL: Game.weapons.give(id, maxi(1, int(w[1])) if w.size() > 1 else 200)
	if w[0] != "all": Game.weapons.select(w[0])
	return w[0]
func _c_cheat(w: PackedStringArray) -> String:
	if w.is_empty() or not Feats.CHEATS.has(w[0]): return ", ".join(Feats.CHEATS.keys().map(func(id: String) -> String: return id + ("*" if Game.feats.active.has(id) else "")))
	if not Feats.CHEATS[w[0]].has("once"): return _flip(w[0])
	if not Game.feats.allowed(): return tr("Cheats work here once the story has been told.")
	return tr("Done.") if Game.feats.use(w[0], true) else tr("Not from here.")
func _c_car(w: PackedStringArray) -> String:
	var type := w[0] if w else "car"
	if not Game.VEHICLES.has(type): return ", ".join(Game.VEHICLES.keys())
	if type in ["tank", "heli"]: return _c_cheat(PackedStringArray([type]))
	if type.ends_with("boat"): return tr("Not from here.")
	var p := Game.player
	var others := Game.boxes_near(p.x, p.y, 40.0, null)
	var c := Game.new_car(type, 0, 0, 0, 0, Game.CAR_COLORS[randi() % Game.CAR_COLORS.size()], -8900 - randi() % 90)
	for r: float in [3.0, 4.5, 6.0, 8.0, 11.0, 15.0, 20.0]: for i in 16:
		var at := Vector2(p.x, p.y) + Vector2.from_angle(p.yaw + i * TAU / 16.0) * r
		var l := Game.jobs.near_lane(at.x, at.y, 15.0)
		for yaw: float in ([l.yaw] if l else [p.yaw, p.yaw + PI / 2]):
			c.place(at.x, at.y, p.h, yaw)
			if c.distance_to_point(p.x, p.y) < 1.0: continue
			var h: float = Game.main._car_fits(at.x, at.y, yaw, c.L, c.W, others)
			if is_nan(h): continue
			c.place(at.x, at.y, h, yaw); c.lights_off = true; c.loose = true; c.used = true
			Game.parked.add(c)
			return type
	return tr("There is no room for it.")
func _c_fix(_w: PackedStringArray) -> String:
	if Game.player.mode != PlayerBody.CAR: return tr("There is none.")
	Garages.mend(Game.player.car)
	return tr("Done.")
func _c_tow(_w: PackedStringArray) -> String:
	var all: Array[CarBody] = []
	for i in Game.parked.size():
		var c := Game.parked.at(i)
		if c.used and not c.solid_only and not c.type in Towing.NOT and Game.garages.bay_at(c.x, c.y, c.h) == null: all.append(c)
	if all: Game.towing.tow(all)
	return str(all.size())
func _c_own(w: PackedStringArray) -> String:
	var n: Array = Game.places.list.filter(func(q: Dictionary) -> bool: return q.kind == "house") if w and w[0] == "all" else [Game.places.nearest("house")]
	for q: Dictionary in n: if q: Game.places.owned[q.id] = true
	return ", ".join(Game.places.owned.keys())
func _c_time(w: PackedStringArray) -> String:
	if w: Game.world.set_hour(float(w[0].replace(":30", ".5").replace(":00", "")))
	return "%02d:%02d" % [int(Game.world.hour), int(fposmod(Game.world.hour, 1.0) * 60.0)]
func _c_speed(w: PackedStringArray) -> String:
	if w: Engine.time_scale = clampf(float(w[0]) / 100.0, 0.05, 4.0)
	return "%d %%" % roundi(Engine.time_scale * 100.0)
func _c_weather(w: PackedStringArray) -> String:
	if w.is_empty() or not (Weather.STATES.has(w[0]) or w[0] == "cycle"): return ", ".join(_words("weather"))
	Game.world.weather.set_preset(w[0])
	return w[0]
func _c_season(w: PackedStringArray) -> String:
	if w.is_empty() or not World.SEASONS.has(w[0]): return ", ".join(World.SEASONS.keys())
	Game.world.set_season(w[0])
	return w[0]
func _c_missions(_w: PackedStringArray) -> String:
	return "\n".join(Story.data.missions.map(func(m: Dictionary) -> String: return ("x " if Game.story.done.has(m.id) else "- ") + m.id + "  " + tr(m.title)))
func _c_mission(w: PackedStringArray) -> String:
	for m: Dictionary in Story.data.missions:
		if w.is_empty() or m.id != w[0]: continue
		if not Game.classic.on: return tr("Only in classic mode.")
		if Game.jobs.state != "idle": return tr("Something is going on already. Try: fail")
		if not Game.story.start(m, true): return tr("Not from here.")
		close()
		return tr(m.title)
	return _usage("mission")
func _c_skip(_w: PackedStringArray) -> String: return tr("Done.") if Game.jobs.state == "active" and Game.story.cut() else tr("There is none.")
func _c_fail(_w: PackedStringArray) -> String:
	if Game.jobs.state != "active": return tr("There is none.")
	Game.jobs.fail("Cut.")
	return tr("Done.")
func _c_set(w: PackedStringArray) -> String:
	if w.is_empty(): return ", ".join(Settings.values.keys())
	var k := w[0]
	if not Settings.values.has(k): return tr("There is no such setting: %s") % k
	var was: Variant = Settings.get_value(k)
	if w.size() > 1:
		var now: Variant = null
		match typeof(was):
			TYPE_BOOL: now = w[1] in ["1", "on", "true", "yes"]
			TYPE_INT, TYPE_FLOAT:
				if w[1].is_valid_float():
					now = type_convert(float(w[1]), typeof(was))
					if Settings.RANGES.has(k): now = type_convert(clampf(now, Settings.RANGES[k][0], Settings.RANGES[k][1]), typeof(was))
			TYPE_STRING: now = w[1] if Settings.CHOICES.has(k) else null        # a theme that does not exist would be kept
		# Only what the menu offers, where it offers a few.
		if now == null or Settings.CHOICES.has(k) and not now in Settings.CHOICES[k]: return ", ".join(Settings.CHOICES[k].map(func(q: Variant) -> String: return str(q))) if Settings.CHOICES.has(k) else tr("It cannot be that.")
		Settings.put(k, now)
	return k + " = " + str(Settings.get_value(k))
func _c_perf(_w: PackedStringArray) -> String: Game.main._action("perf"); return Settings.get_value("perf")
func _c_net(w: PackedStringArray) -> String:
	if w and w[0] in ["on", "off"]: Settings.put("net_live", w[0] == "on"); return _on(w[0] == "on")
	var n := clampi(int(w[0]), 1, NetLog.KEEP) if w and w[0].is_valid_int() else 30
	_net = NetLog.count
	return "\n".join(NetLog.tail.slice(-n) + [NetLog.path()])
func _c_save(_w: PackedStringArray) -> String: return tr("Done.") if Game.save.write(true) else tr(SaveGame.hindered())
func _c_clear(_w: PackedStringArray) -> String: _said.clear(); _out.text = ""; return ""
func _c_close(_w: PackedStringArray) -> String: close(); return ""
