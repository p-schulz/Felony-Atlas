class_name Daily
extends RefCounted
## One task a day of the real calendar, the same one for everybody. What counts is what the
## achievements count, too. Days in a row pay more.

const LIST := {                    # what Feats.note counts -> text. How often: GOALS
	"stunt": "Land %d stunt jumps", "robber": "Rob %d shops", "sight": "Photograph %d sights", "flash": "Get flashed %d times", "taxi": "Bring %d taxi fares home",
	"props": "Flatten %d posts and signs", "wrecks": "%d vehicles in flames", "escape": "Lose the police from heat 3", "race": "Win a street race", "road": "Drive %d km",
	"package": "Find %d hidden packages", "goods": "Earn $%d by trading goods", "van": "Open an armoured van", "tram": "Take the lever of a tram", "swim": "Swim %d m", "photo": "Take %d pictures in photo mode" }
static var GOALS: Dictionary = Balance.of("work/daily_goals")
static var PAY: Dictionary = Balance.of("work/daily")
const ARMED: Array[String] = ["robber", "wrecks", "escape", "van", "tram"]
const FILE := "user://daily.json"

var day := ""
var what := ""
var n := 0
var done := false
var row := 0                       # days in a row
var _last := ""

static func today() -> String: return Time.get_date_string_from_system()
static func pick(date: String) -> String: return LIST.keys()[hash(date + "felony") % LIST.size()]
func _init() -> void:
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if o is Dictionary: day = str(o.get("day", "")); n = int(o.get("n", 0)); done = bool(o.get("done", false)); row = int(o.get("row", 0)); _last = str(o.get("last", ""))
	_turn()
func _turn() -> void:
	var t := today()
	if t != day:
		day = t; n = 0; done = false
		var before := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(t)) - 86400)
		if _last != before: row = 0
	what = pick(day)
func goal() -> int: return GOALS[what]
func text() -> String: return Lang.t(LIST[what]) % goal() if "%d" in LIST[what] else Lang.t(LIST[what])
func pays() -> int: return PAY.base + PAY.more * mini(row, PAY.days)
func note(id: String, by: int) -> void:
	if done or id != what or Game.player == null or by <= 0: return
	n += by
	if n < goal():
		if goal() <= 5: Bus.note.emit(Lang.t("Task of the day: %d of %d") % [n, goal()])
		_store(); return
	done = true; row += 1; _last = day
	var sum := pays() - int(PAY.more)
	Game.money += sum; Game.save.due = true
	Bus.banner.emit(Lang.t("Task of the day") + "  +" + Game.money_text(sum), (Lang.t("%d days in a row") % row) if row > 1 else text(), "good")
	_store()
func greet() -> void:
	_turn()
	if not done: Bus.note.emit(Lang.t("Task of the day") + ": " + text() + " · " + Game.money_text(pays()))
func _store() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({ "day": day, "n": n, "done": done, "row": row, "last": _last }))
