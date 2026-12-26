class_name Prof
## Where the time of a frame goes. main.gd puts marks between the parts of a frame; everything here
## stands still until somebody looks (Prof.on). F3 shows it, F4 writes it into a file.

const KEEP := 240                  # frames in the graph
const LONGEST := 120.0             # s of a recording
const DIR := "user://profiles/"

static var on := false
static var parts := {}             # name -> µs in this frame
static var smooth := {}            # name -> ms, over the last second or so
static var frames: Array[Dictionary] = []      # the last ones: { ms, script, draw, gpu }
static var hitches: Array[Dictionary] = []     # { at, ms, why }
static var script_ms := 0.0
static var tiles := 0              # tiles shown in this frame
static var recording := false
static var _rows := PackedStringArray()
static var _t := 0
static var _from := 0
static var _last := 0
static var _began := 0
static var _pipes := 0
static var _names: Array = []

## Is anybody interested?
static func refresh() -> void:
	var want: bool = Settings.get_value("perf") != "off" or recording or Benchmark.on
	if want == on: return
	on = want
	frames.clear(); smooth.clear(); parts.clear(); hitches.clear(); _last = 0
	RenderingServer.viewport_set_measure_render_time(Game.main.get_viewport().get_viewport_rid(), on)
static func start() -> void:
	if not on: return
	parts.clear(); tiles = 0
	_from = Time.get_ticks_usec(); _t = _from
## Everything since the last mark was this.
static func mark(name: String) -> void:
	if not on: return
	var t := Time.get_ticks_usec()
	parts[name] = parts.get(name, 0) + t - _t
	_t = t
static func finish() -> void:
	if not on: return
	var t := Time.get_ticks_usec()
	script_ms = (t - _from) / 1000.0
	for k: String in parts: smooth[k] = lerpf(smooth.get(k, parts[k] / 1000.0), parts[k] / 1000.0, 0.04)
	var gap := (t - _last) / 1000.0
	var first := _last == 0 or gap > 2000.0          # the menu was open
	_last = t
	var pipes := pipelines()
	var made := pipes - _pipes
	_pipes = pipes
	if first: return
	var q := { "ms": gap, "script": script_ms, "draw": draw_ms(), "gpu": gpu_ms() }
	var usual := typical()
	frames.append(q)
	if frames.size() > KEEP: frames.pop_front()
	var why := ""
	if frames.size() > 30 and gap > maxf(usual * 2.2, 25.0):
		why = _why(q, made)
		hitches.append({ "at": Game.now, "ms": gap, "why": why })
		if hitches.size() > 6: hitches.pop_front()
	if recording: _write(q, why)
## Shaders put together so far.
static func pipelines() -> int: return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))
static func _why(q: Dictionary, made: int) -> String:
	if made > 0: return "%d shaders made" % made
	if tiles > 0: return "%d tiles shown" % tiles
	if q.script > q.ms * 0.4:
		var worst := ""
		for k: String in parts: if worst == "" or parts[k] > parts[worst]: worst = k
		return "%s %.0f ms" % [worst, parts[worst] / 1000.0] if worst else "scripts"
	if q.gpu > q.ms * 0.5: return "graphics card"
	return "outside the game's scripts"
static func _view() -> RID: return Game.main.get_viewport().get_viewport_rid()
## Of the thread that draws, ms.
static func draw_ms() -> float: return RenderingServer.viewport_get_measured_render_time_cpu(_view()) + RenderingServer.get_frame_setup_time_cpu()
## 0 where the driver does not tell.
static func gpu_ms() -> float: return RenderingServer.viewport_get_measured_render_time_gpu(_view())
static func typical() -> float: return stats(frames).get("mid", 16.0)
## Of a list of frames: number, mean, the middle one, 95th percentile, the mean of the slowest hundredth.
static func stats(l: Array) -> Dictionary:
	if l.is_empty(): return {}
	var ms := l.map(func(q: Dictionary) -> float: return q.ms)
	ms.sort()
	var n := ms.size()
	var worst := ms.slice(n - maxi(1, roundi(n / 100.0)))
	var mean := func(k: String) -> float: return l.reduce(func(s: float, q: Dictionary) -> float: return s + q[k], 0.0) / n
	var avg: float = mean.call("ms")
	return { "n": n, "ms": avg, "fps": 1000.0 / maxf(0.001, avg), "mid": ms[n / 2], "p95": ms[mini(n - 1, int(n * 0.95))], "low": 1000.0 / maxf(0.001, worst.reduce(func(s: float, v: float) -> float: return s + v, 0.0) / worst.size()),
		"script": mean.call("script"), "draw": mean.call("draw"), "gpu": mean.call("gpu") }

# ---------- into a file ----------
## Begins or ends a recording; the path of the file at its end.
static func record() -> String:
	if not recording:
		recording = true; _rows.clear(); _began = Time.get_ticks_msec(); _names = []
		refresh()
		return ""
	recording = false
	var path := save()
	refresh()
	return path
static func _write(q: Dictionary, why: String) -> void:
	if _names.is_empty(): _names = parts.keys()
	var s := PackedStringArray(["%.3f" % ((Time.get_ticks_msec() - _began) / 1000.0), "%.2f" % q.ms, "%.2f" % q.script, "%.2f" % q.draw, "%.2f" % q.gpu])
	for k: String in _names: s.append("%.3f" % (parts.get(k, 0) / 1000.0))
	s.append_array([str(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))), str(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))), str(Game.traffic.vehicle_count() if Game.traffic else 0), str(tiles), "\"%s\"" % why])
	_rows.append(",".join(s))
	if Time.get_ticks_msec() - _began > LONGEST * 1000.0: Bus.note.emit(tr_("Profile kept: %s") % record().get_file())
static func tr_(s: String) -> String: return Lang.t(s)
static func save() -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR + "profile-%s.csv" % stamp()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return ""
	f.store_line("seconds,frame ms,scripts ms,drawing ms,gpu ms,%s,draw calls,triangles,vehicles,tiles shown,hitch" % ",".join(PackedStringArray(_names.map(func(n: String) -> String: return n.replace(",", " +")))))
	for r in _rows: f.store_line(r)
	_rows.clear()
	return path
static func stamp() -> String: return Time.get_datetime_string_from_system().replace(":", "-").replace("T", "-")
