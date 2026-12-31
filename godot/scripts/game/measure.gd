class_name Measure
extends RefCounted
## What playing really looks like, for the balance editor to lay over what it works out: what earned and cost money,
## how long jobs and stars last, what hits. One file per sitting in tools/balance/measured, on this computer only.
## Only in developer mode and only run from the project; anywhere else nothing of this happens.

static var dir := ""                # of a test; there it runs without developer mode too
static var _s := {}
static var _due := 0.0
static var _job := {}

static func on() -> bool: return Balance.live() and (dir != "" or Settings.get_value("dev") and DisplayServer.get_name() != "headless") and not Game.sandbox.on and Game.session == null
static func begin() -> void:
	write()
	_s = { "at": int(Time.get_unix_time_from_system()), "city": str(Game.world.package.manifest.get("title", "")), "mode": Game.mode, "secs": 0.0, "hard": [Game.hard("damage"), Game.hard("police"), Game.hard("time")],
		"earned": {}, "spent": {}, "jobs": {}, "stars": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "ends": {}, "guns": {}, "hurt": 0.0, "skills": {}, "from": Game.classic.skills.points.duplicate(), "values": Balance.stamp() }
	_due = 20.0; _job = {}
static func update(dt: float) -> void:
	if not on(): return
	if _s.is_empty(): begin()
	_s.secs += dt; _s.stars[Game.classic.level()] += dt
	if Game.jobs.state == "active":
		if not is_same(_job.get("job"), Game.jobs.job): _job = { "job": Game.jobs.job, "secs": 0.0 }
		_job.secs += dt
	_due -= dt
	if _due <= 0.0: _due = 20.0; write()
static func _add(what: Dictionary, k: String, n: float) -> void: what[k] = snappedf(what.get(k, 0.0) + n, 0.01)
## Whose money it was: the script that paid it.
static func money(by: int) -> void:
	if _s.is_empty() or not on(): return
	var who := "other"
	for t in Engine.capture_script_backtraces():
		for i in t.get_frame_count():
			var f := t.get_frame_file(i).get_file().get_basename()
			if f not in ["measure", "game", ""]: who = f; break
	if who in ["places", "handset"] and by < 0: who = "shops"
	_add(_s.earned if by > 0 else _s.spent, who, absf(by))
static func job(q: Dictionary, reward: int, ok: bool) -> void:
	if _s.is_empty() or not on(): return
	var id := str(q.get("id", q.get("kind", "job"))) if q.get("id", "") else str(q.get("kind", "job"))
	var o: Dictionary = _s.jobs.get_or_add(id, { "done": 0, "failed": 0, "secs": 0.0, "money": 0.0 })
	_add(o, "done" if ok else "failed", 1.0); _add(o, "money", reward)
	if is_same(_job.get("job"), q): _add(o, "secs", _job.secs)
	_job = {}
static func gun(id: String, what: String) -> void:
	if _s.is_empty() or not on(): return
	_add(_s.guns.get_or_add(id, { "shots": 0, "hits": 0 }), what, 1.0)
static func hurt(n: float) -> void: if not _s.is_empty(): _add(_s, "hurt", n)
static func end(kind: String) -> void: if not _s.is_empty(): _add(_s.ends, kind, 1.0)
static func write() -> void:
	if _s.is_empty() or _s.secs < 10.0: return
	for k: String in _s.from: _s.skills[k] = snappedf(Game.classic.skills.points[k] - _s.from[k], 0.1)
	var d := dir if dir else ProjectSettings.globalize_path("res://").path_join("../tools/balance/measured").simplify_path()
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open(d + "/%d.json" % _s.at, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(_s, "\t"))
static func leave() -> void: write(); _s = {}
