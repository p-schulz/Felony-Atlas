class_name NetLog
## What goes over the network, one line per event: map data, place names, pictures of the map, Steam. Into
## user://logs/network.log, to the engine's output, and into the console (F7). What people write to each other is
## never in it, nor what they are called: of Steam's numbers the last four digits. Main thread only.

const FILE := "user://logs/network.log"
const OLD := "user://logs/network-old.log"      # the run before this one
const MARK := "[net] "             # lines that begin with it stay out of the reports: they say where one plays
const BIGGEST := 4000000           # bytes; then a new file begins
const KEEP := 200                  # lines for the console

static var tail: Array[String] = []
static var count := 0              # lines so far
static var _file: FileAccess

static func note(from: String, text: String) -> void:
	var ms := int(Time.get_unix_time_from_system() * 1000.0) % 1000
	var line := "%s.%03d  %-5s  %s" % [Time.get_time_string_from_system(), ms, from, text.replace("\n", " ").replace("\r", " ").left(600)]
	tail.append(line); count += 1
	if tail.size() > KEEP: tail.pop_front()
	print(MARK + line)
	if _file == null or _file.get_position() > BIGGEST: _begin()
	if _file: _file.store_line(line); _file.flush()      # the last line before a crash is the one that matters
static func _begin() -> void:
	_file = null                   # closes it: Windows does not rename open files
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(OLD)
		DirAccess.rename_absolute(FILE, OLD)
	_file = FileAccess.open(FILE, FileAccess.WRITE)
	if _file: _file.store_line("Felony Atlas %s, %s, %s" % [ProjectSettings.get_setting("application/config/version", ""), OS.get_name(), Time.get_datetime_string_from_system(false, true)])
static func path() -> String: return ProjectSettings.globalize_path(FILE)
static func who(id: int) -> String: return "player ..%04d" % (id % 10000)
static func size(bytes: float) -> String: return "%.1f MB" % (bytes / 1e6) if bytes >= 1e6 else "%.1f KB" % (bytes / 1e3) if bytes >= 1e3 else "%d B" % int(bytes)
