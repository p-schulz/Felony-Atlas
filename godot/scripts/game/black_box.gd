class_name BlackBox
extends Node
## Notices at the next start that the game did not end properly, and puts a report together: the machine, what was
## going on, the errors and the end of the log. It stays on this computer. Nothing is sent; the player may copy it, or
## open the form for a new issue with it filled in and look at every word before pressing the button there.

const MARK := "user://running.json"        # there while the game runs; whoever ends properly takes it away
const DIR := "user://reports/"
const LOGS := "user://logs/"
const KEEP := 5
const TAIL := 120                          # lines of the log
const BEAT := 15.0                         # s between two notes of what is going on

static var last := ""                      # the report of the crash before this start, "" if there was none
var _t := 0.0

static func _read(path: String) -> String: return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var was: Variant = JSON.parse_string(_read(MARK)) if FileAccess.file_exists(MARK) else null
	# Another copy of the game that is still running has not crashed.
	if FileAccess.file_exists(MARK) and not (was is Dictionary and alive(int(was.get("pid", 0)))): last = write(was if was is Dictionary else {}, previous_log())
	_note()
func _process(dt: float) -> void:
	_t += dt
	if _t >= BEAT: _t = 0.0; _note()
func _notification(what: int) -> void:
	# Phones end what is in the background without a word.
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE: DirAccess.remove_absolute(MARK)
		NOTIFICATION_APPLICATION_RESUMED: _note()
func _note() -> void:
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(state(), "", false))
static func alive(pid: int) -> bool: return pid > 0 and pid != OS.get_process_id() and OS.get_name() == "Linux" and OS.get_executable_path().get_file() in _read("/proc/%d/cmdline" % pid)

## What is going on right now.
static func state() -> Dictionary:
	var h := Hardware.facts()
	var s := { "pid": OS.get_process_id(), "version": ProjectSettings.get_setting("application/config/version", ""), "engine": Engine.get_version_info().string, "system": h.system, "processor": "%s, %d" % [h.processor, h.cores],
		"memory": "%.0f GB" % h.memory_gb, "graphics": "%s, %s, %s" % [h.graphics, h.driver, h.renderer], "graphics driver": " ".join(OS.get_video_adapter_driver_info()), "screen": h.screen, "language": TranslationServer.get_locale(),
		"running for": "%d min" % (Time.get_ticks_msec() / 60000), "ended after": Time.get_datetime_string_from_system(true), "used by the game": "%d MB" % (OS.get_static_memory_usage() / 1048576), "doing": "in the menu" }
	if Game.running and Game.player and Game.world and Game.world.package:
		var p := Game.player
		s.doing = "%s at %d, %d, height %d, in %s, %02d:%02d, %s" % ["driving a " + p.car.type if p.car else "on foot", p.x, p.y, p.h, Game.world.package.manifest.get("name", "?"), int(Game.world.hour), int(fmod(Game.world.hour, 1.0) * 60.0), "multiplayer" if Game.session else "alone"]
		s.job = str(Game.jobs.job.get("title", "-")) if Game.jobs else "-"
	return s
## The log of the run before this one. The engine renames the old one when it starts a new one.
static func previous_log() -> String:
	var best := ""
	var at := 0
	for f in DirAccess.get_files_at(LOGS):
		var t := FileAccess.get_modified_time(LOGS + f)
		if f.get_extension() == "log" and f != this_log() and f.begins_with(this_log().get_basename()) and t > at: at = t; best = f
	return _read(LOGS + best) if best else ""
static func this_log() -> String: return str(ProjectSettings.get_setting("debug/file_logging/log_path", "")).get_file()

## Nobody needs to know what the player is called.
static func scrub(text: String) -> String:
	for k: String in ["HOME", "USERPROFILE"]:
		var home := OS.get_environment(k)
		if home.length() > 3: text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	for k: String in ["USER", "USERNAME", "COMPUTERNAME", "HOSTNAME"]:
		var n := OS.get_environment(k)
		if n.length() > 2 and n not in ["root", "user"]: text = text.replace(n, "***")
	return text
static func compose(s: Dictionary, log: String, title := "Did not end properly") -> String:
	var out: Array[String] = ["FELONY ATLAS: %s" % title, ""]
	for k: String in s: if k != "pid": out.append("%s: %s" % [k, s[k]])
	# The network has its own file. Where somebody plays is no business of a report that becomes public.
	var lines := PackedStringArray(Array(log.split("\n")).filter(func(l: String) -> bool: return not l.begins_with(NetLog.MARK)))
	var bad: Array[String] = []
	for i in lines.size():
		if ("ERROR" in lines[i] or "handle_crash" in lines[i]) and lines[i] not in bad and bad.size() < 40:
			bad.append(lines[i])
			if i + 1 < lines.size() and lines[i + 1].strip_edges().begins_with("at:"): bad.append(lines[i + 1])
	if bad: out.append_array(["", "ERRORS"]); out.append_array(bad)
	out.append_array(["", "END OF THE LOG"]); out.append_array(Array(lines.slice(maxi(0, lines.size() - TAIL))))
	return scrub("\n".join(out))
static func write(s: Dictionary, log: String, title := "Did not end properly") -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var old := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.begins_with("report-"))
	old.sort()
	while old.size() >= KEEP: DirAccess.remove_absolute(DIR + old.pop_front())
	var path := DIR + "report-%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return ""
	f.store_string(compose(s, log, title))
	return path
## A report about a game that still runs.
static func now() -> String: return write(state(), _read(LOGS + this_log()), "A problem")
## The page for a new issue, filled in. Browsers take only so much: the head and the errors come first.
static func form(path: String) -> String:
	var text := _read(path)
	return "%s?title=%s&body=%s" % [ProjectSettings.get_setting("felony/report_page", ""), "What happened, in a few words".uri_encode(), ("What did you do just before?\n\n\n```\n%s\n```\n" % text.left(2600)).uri_encode()]
