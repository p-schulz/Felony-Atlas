class_name Rehearsal
extends RefCounted
## For whoever writes the story (tools/balance.mjs): in a game run from the project, new lines, pages and translations
## are there within a second, and the page of the editor can ask for a scene or a mission. Never in a released game.

static var ask := ProjectSettings.globalize_path("res://").path_join("../tools/balance/measured/show.txt").simplify_path()
static var _seen := {}             # file -> when it was written
static var _asked := ""

## True: something was new.
static func look() -> bool:
	var new := false
	for f: String in [Story.FILE, ComicPages.FILE, Lang.PATH]:
		var at := FileAccess.get_modified_time(f)
		if not _seen.has(f): _seen[f] = at; continue
		if at == _seen[f]: continue
		# Times are whole seconds: once more after that second, for whatever else was written in it.
		_seen[f] = at if at < int(Time.get_unix_time_from_system()) else -1
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		if not d is Dictionary: _seen[f] = -1; continue          # half a file
		match f:
			Story.FILE: Story.data = d
			ComicPages.FILE: ComicPages.data = d
			Lang.PATH: Lang.take(d)
		new = true
	return new
## { at, do: "pages" or "play", mission, part, n }. What was asked before the game began is over.
static func asked() -> Dictionary:
	var t := FileAccess.get_file_as_string(ask) if FileAccess.file_exists(ask) else ""
	if t == _asked: return {}
	var first := _asked == ""
	_asked = t if t else " "
	var d: Variant = JSON.parse_string(t) if t else null
	return d if d is Dictionary and not (first and Time.get_unix_time_from_system() - d.get("at", 0.0) > 20.0) else {}
static func give(q: Dictionary) -> void:
	if q.get("do", "") == "prologue": Game.main.show_pages([], { "part": "prologue" }, Callable()); return
	var l: Array = Story.data.missions.filter(func(m: Dictionary) -> bool: return m.id == q.get("mission", ""))
	if l.is_empty() or not Game.running or Game.session: return
	if q.do == "play": play(l[0])
	else: pages(l[0], q.get("part", "in"), int(q.get("n", 0)))
static func pages(m: Dictionary, part: String, n := 0) -> void:
	var how := { "part": part, "mission": m, "rehearsal": true }
	var s := { "x": Game.player.x, "y": Game.player.y }
	var lines: Array = m.intro if part == "in" else m.get("outro", [])
	if part == "at":
		var meets: Array = m.steps.filter(func(q: Dictionary) -> bool: return q.type == "meet")
		if n >= meets.size(): return
		lines = meets[n].scene; how.merge({ "n": n, "cast": [meets[n].with] + meets[n].get("also", []) })
	elif part == "in" and m.has("act") and Story.data.missions.filter(func(q: Dictionary) -> bool: return q.get("act", 0) == m.act and ComicPages.table().missions.has(q.id))[0].id == m.id: how.act = int(m.act)
	elif part == "out": how.end = m.id in Story.ENDS
	how.raw = Story.raw(lines, Game.story); how.nth = Story.nth(lines, Game.story)
	if lines.is_empty(): return
	if Game.main.pages.visible: Game.main.pages.stop(false)
	if Game.main.menu.visible: Game.main.menu._resume()
	Game.main.show_pages(Game.story._lines(lines, s), how, Callable())
## Begins a mission here and now. What it needs counts as done in this world from then on.
static func play(m: Dictionary) -> void:
	var by := {}
	for q: Dictionary in Story.data.missions: by[q.id] = q
	var todo: Array = m.needs.duplicate()
	while todo:
		var id: String = todo.pop_back()
		if Game.story.done.has(id): continue
		Game.story.done[id] = true
		if by.has(id): todo.append_array(by[id].needs); for f: String in by[id].get("sets", []): Game.story.done[f] = true
	Game.story.done.erase(m.id)
	if Game.jobs.state == "active": Game.cast.dismiss(); Game.story.clear(false); Game.jobs._end()
	if Game.main.pages.visible: Game.main.pages.stop(false)
	if Game.main.menu.visible: Game.main.menu._resume()
	Game.jobs.state = "idle"
	Game.story.start(m, true)
