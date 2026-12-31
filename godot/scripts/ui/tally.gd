class_name Tally
extends PanelContainer
## Keeps count during a job and shows the sum after it: time, hits, damage, and what a clean, quick
## or steady hand earns on top.

const QUICK := 0.15                # of the reward
const CLEAN := 0.10
const STEADY := 0.10
const AIM := 0.6                   # share of shots that hit
const STAY := 9.0                  # s
const NOT: Array[String] = ["duty", "race", "rampage", "war", "defend"]

var secs := 0.0
var par := 0.0                     # s that count as quick
var hits := 0
var hurt := 0.0
var paid := 0                      # the last bonus
var _of := {}                      # the job
var _shots := 0                    # fired before it began
var _last := -1                    # the shot that hit last: a load of buckshot counts once
var _i := -1
var _from := Vector2.ZERO
var _left := 0.0
var _rows := GridContainer.new()

func _ready() -> void:
	Look.clothe(self, ["panel"], "GREEN"); mouse_filter = MOUSE_FILTER_IGNORE; visible = false
	_rows.columns = 3; _rows.add_theme_constant_override("h_separation", 14); _rows.add_theme_constant_override("v_separation", 2)
	add_child(_rows)
func clear() -> void: _of = {}; _left = 0.0; visible = false
func update(dt: float) -> void:
	var j := Game.jobs
	if j.state != "active" or j.job.is_empty(): return
	# A shift worked for a story keeps the story's count.
	if j.job.kind in NOT: return
	var here := Vector2(Game.player.x, Game.player.y)
	if not is_same(_of, j.job):
		_of = j.job; secs = 0.0; par = 20.0; hits = 0; hurt = 0.0; _i = 0; _from = here
		_shots = Game.classic.stats.shots; _last = -1; _left = 0.0
	secs += dt
	if j.job.i != _i: _leg(here); _i = j.job.i
## Quick is 11 m/s as the crow flies, and a moment at every stop.
func _leg(here: Vector2) -> void: par += here.distance_to(_from) / 11.0 + 18.0; _from = here
func hit() -> void:
	var n: int = Game.classic.stats.shots
	if n != _last: _last = n; hits += 1
func wound(n: float) -> void: hurt += n
## The job is done: what comes on top of the reward. It is paid and shown here.
func close(job: Dictionary, reward: int) -> int:
	Measure.job(job, reward, true)
	paid = 0
	if not is_same(_of, job) or reward <= 0 or job.kind in NOT: _of = {}; return 0
	_leg(Vector2(Game.player.x, Game.player.y))
	var shots: int = Game.classic.stats.shots - _shots
	var share := minf(1.0, float(hits) / shots) if shots > 0 else 0.0
	var extra := [_part(reward, QUICK) if secs <= par else 0, _part(reward, STEADY) if shots >= 5 and share >= AIM else 0, _part(reward, CLEAN) if hurt < 1.0 else 0]
	var sum: int = extra[0] + extra[1] + extra[2]
	Game.money += sum; paid = sum
	_of = {}
	for c in _rows.get_children(): _rows.remove_child(c); c.queue_free()
	_row(tr("Time"), "%d:%02d" % [int(secs) / 60, int(secs) % 60], extra[0])
	if shots > 0: _row(tr("Hits"), "%d / %d" % [mini(hits, shots), shots], extra[1])
	_row(tr("Damage"), str(roundi(hurt)) if hurt >= 1.0 else tr("None"), extra[2])
	_row(tr("Bonus"), "", sum, true)
	_left = STAY; reset_size()
	return sum
static func _part(reward: int, share: float) -> int: return maxi(5, roundi(reward * share / 5.0) * 5)
func _row(name: String, value: String, extra: int, sum := false) -> void:
	var texts := [name, value, "+" + Game.money_text(extra) if extra > 0 else "–"]
	for i in 3:
		var l := Label.new()
		l.text = texts[i]; l.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", Look.letters(17 if sum else 14, sum))
		if sum: l.add_theme_font_override("font", Look.head())
		l.add_theme_color_override("font_color", Look.DUST if i == 0 and not sum else Look.BONE if i < 2 else Look.GREEN if extra > 0 else Look.DUST)
		if i: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.size_flags_horizontal = SIZE_EXPAND_FILL
		_rows.add_child(l)
func _process(dt: float) -> void:
	_left -= dt
	visible = _left > 0.0 and not Cinema.on
	if visible: modulate.a = clampf(minf(_left, (STAY - _left) * 3.0), 0.0, 1.0)
