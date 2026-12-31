class_name Balance
extends RefCounted
## The numbers that decide how the game plays, from balance/*.json. tools/balance.mjs edits them; run from the
## project, the game takes over what changes there without a restart. What each of them means: balance/schema.json.
## A script asks once, when it is loaded:
##   static var HP: Dictionary = Balance.of("vehicles/health")
##   static var RUN: float = Balance.num("player/moves/run")
## "38.0" in a file is a float, "38" is not. That is why str_to_var reads them and not the JSON class.

static var dir := "res://balance/"
const FILES: Array[String] = ["difficulty", "money", "people", "player", "police", "vehicles", "weapons", "work"]
static var _files := {}            # name -> what is in it
static var _given: Array[Array] = []       # [path, words, result]: what has to follow a change
static var _seen := {}             # name -> the file as it was read
static var _bound: Array[Array] = []       # [script, name, path] of the single numbers
static var changes := 0            # how often something came in while running

static func _file(name: String) -> Dictionary:
	if not _files.has(name):
		var d: Variant = _read(name)
		_files[name] = d if d is Dictionary else {}
		if not d is Dictionary: push_error("balance/%s.json cannot be read" % name)
	return _files[name]
static func _read(name: String) -> Variant: _seen[name] = FileAccess.get_file_as_string(dir + name + ".json"); return str_to_var(_seen[name])
static func _at(path: String) -> Variant:
	var v: Variant = _file(path.get_slice("/", 0))
	for k in path.split("/").slice(1):
		if not v is Dictionary or not v.has(k): push_error("No balance value " + path); return null
		v = v[k]
	return v
## A table. words: what the script itself knows about every row, such as its name; the numbers go in between.
static func of(path: String, words := {}) -> Dictionary:
	var v: Variant = _at(path)
	if not v is Dictionary: return words.duplicate(true)
	if words.is_empty(): return v
	var out := words.duplicate(true)
	_mix(out, v); _given.append([path, out])
	return out
static func row(path: String) -> Array: var v: Variant = _at(path); return v if v is Array else []
static func num(path: String) -> float: var v: Variant = _at(path); return float(v) if v is float or v is int else 0.0
static func whole(path: String) -> int: return roundi(num(path))
## Into what is there already: whoever holds it, sees it.
static func _mix(into: Dictionary, from: Dictionary) -> void:
	for k: Variant in from:
		if into.has(k) and into[k] is Dictionary and from[k] is Dictionary: _mix(into[k], from[k])
		elif into.has(k) and into[k] is Array and from[k] is Array: into[k].assign(from[k].duplicate(true))
		else: into[k] = from[k].duplicate(true) if from[k] is Dictionary or from[k] is Array else from[k]

# ---------- while it runs ----------
## Only from the project: a released game has nothing that could change.
static func live() -> bool: return OS.has_feature("editor")
## Looks whether one of the files is another now. Half a file is left for the next look. True: something changed.
static func look() -> bool:
	var new := false
	for n: String in _files.keys():
		if FileAccess.get_file_as_string(dir + n + ".json") == _seen[n]: continue
		var d: Variant = _read(n)
		if d is Dictionary and d != _files[n]: _mix(_files[n], d); new = true
	if new: _follow(); changes += 1
	return new
static func _follow() -> void:
	for q in _given: _mix(q[1], _at(q[0]))
	if _bound.is_empty(): _bind("res://scripts")
	for q in _bound: q[0].set(q[1], num(q[2]) if q[3] == "num" else whole(q[2]))
## Single numbers are copies. The scripts say themselves which ones they have.
static func _bind(dir: String) -> void:
	var r := RegEx.create_from_string("(?m)^static var (\\w+): \\w+ = Balance\\.(num|whole)\\(\"([^\"]+)\"\\)")
	for d in DirAccess.get_directories_at(dir): _bind(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"): continue
		for m in r.search_all(FileAccess.get_file_as_string(dir + "/" + f)): _bound.append([load(dir + "/" + f), m.get_string(1), m.get_string(3), m.get_string(2)])
## Who plays together has to have the same ones.
static func stamp() -> int:
	var all := ""
	for n: String in FILES: all += var_to_str(_file(n))
	return all.hash() & 0xffff
