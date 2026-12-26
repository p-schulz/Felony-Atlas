class_name PerfView
extends Control
## The profiler on the screen (F3): "short" is a line of numbers and the graph, "full" also says which
## part of the game takes how long, what is drawn, and why the last frames stuttered. For developers,
## in English only.

const W := 330.0
const TALL := 54.0
const PX := 12
const SOME: Array[Color] = [Color("e2583f"), Color("ffb000"), Color("8fbf5a"), Color("5fa8c8"), Color("b48ad0"), Color("d8cdb4")]

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func _process(_dt: float) -> void:
	visible = Settings.get_value("perf") != "off" and Game.running and not Game.main.menu.visible or Prof.recording
	if visible: queue_redraw()
func _draw() -> void:
	var l := Prof.frames
	var s := Prof.stats(l)
	if s.is_empty(): return
	var full: bool = Settings.get_value("perf") == "full"
	var at := Hud.safe_margins(self) if Settings.touch else Vector4.ZERO
	var o := Vector2(at.x + 8.0, at.y + 26.0)
	var list := _lines(s) if full else PackedStringArray()
	var parts := Prof.smooth.keys()
	parts.sort_custom(func(a: String, b: String) -> bool: return Prof.smooth[a] > Prof.smooth[b])
	if not full: parts.clear()
	var h := 40.0 + TALL + 15.0 * (list.size() + parts.size()) + (6.0 if full else 0.0)
	draw_rect(Rect2(o, Vector2(W, h)), Color(0.03, 0.03, 0.04, 0.78))
	var y := o.y + 15.0
	_say(o.x + 6, y, "%.0f fps   low %.0f   %.1f ms   script %.1f   draw %.1f   gpu %s" % [s.fps, s.low, s.ms, s.script, s.draw, "%.1f" % s.gpu if s.gpu > 0.0 else "?"], Color.WHITE)
	if Prof.recording: draw_circle(Vector2(o.x + W - 10, y - 4), 4.0, SOME[0])
	# The graph: a bar per frame, scripts below; the lines are 60 and 30 pictures a second.
	y += 8.0
	var top := maxf(40.0, s.p95 * 1.3)
	var w := (W - 12.0) / Prof.KEEP
	for i in l.size():
		var x := o.x + 6.0 + i * w
		var tall := minf(1.0, l[i].ms / top) * TALL
		draw_rect(Rect2(x, y + TALL - tall, w, tall), SOME[2] if l[i].ms < 17.5 else (SOME[1] if l[i].ms < 34.0 else SOME[0]))
		var low := minf(1.0, l[i].script / top) * TALL
		draw_rect(Rect2(x, y + TALL - low, w, low), Color(0, 0, 0, 0.45))
	for ms: float in [16.67, 33.33]: if ms < top: draw_line(Vector2(o.x + 6, y + TALL * (1.0 - ms / top)), Vector2(o.x + W - 6, y + TALL * (1.0 - ms / top)), Color(1, 1, 1, 0.35))
	y += TALL + 17.0
	for i in parts.size():
		var ms: float = Prof.smooth[parts[i]]
		draw_rect(Rect2(o.x + 6, y - 10, minf(1.0, ms / maxf(0.5, s.script)) * (W - 12), 12), Color(SOME[i % SOME.size()], 0.45))
		_say(o.x + 10, y, "%-24s" % parts[i], Color.WHITE); _say(o.x + W - 62, y, "%.2f ms" % ms, Color.WHITE)
		y += 15.0
	if full: y += 6.0
	for t in list: _say(o.x + 6, y, t, Color("d8cdb4")); y += 15.0
func _say(x: float, y: float, s: String, c: Color) -> void: draw_string(ThemeDB.fallback_font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, W - 12.0, PX, c)
func _lines(_s: Dictionary) -> PackedStringArray:
	var m := func(k: int) -> float: return Performance.get_monitor(k)
	var w := Game.world
	var out := PackedStringArray([
		"%d draw calls   %.2f M triangles   %d objects" % [m.call(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), m.call(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, m.call(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)],
		"video memory %d MB (textures %d)   nodes %d" % [m.call(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, m.call(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, m.call(Performance.OBJECT_NODE_COUNT)],
		"vehicles %d   people %d   tiles %d of %d, %d on the way" % [Game.traffic.vehicle_count() if Game.traffic else 0, Game.traffic.ped_count() if Game.traffic else 0, w.tiles_here(), w._boxes.size(), w._loads.size()]])
	if Prof.hitches: out.append("stutters:")
	for q in Prof.hitches: out.append("  %.0f ms  %.1f s ago   %s" % [q.ms, maxf(0.0, Game.now - q.at), q.why])
	return out
