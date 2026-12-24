class_name Route
## The way along the streets to the marker the player set on the city map, or else to the job.

const THERE := 14.0                # m: the marker is reached

var marker := Vector2.INF
var path := PackedVector2Array()   # from the player on
var length := 0.0
var there := -1.0                 # when the marker was reached last
var _to := Vector2.INF
var _at := -9.0
var _look := -9.0

## Where it leads: { at, color } or empty.
func goal() -> Dictionary:
	if marker != Vector2.INF: return { "at": marker, "color": Color("ff4fd8") }
	var t := Game.jobs.target() if Game.jobs.state == "active" else {}
	return {} if t.is_empty() or t.has("hidden") else { "at": Vector2(t.x, t.y), "color": Game.hex(t.color) }
func set_marker(at: Vector2) -> void: marker = at; _at = -9.0; update()
func forget() -> void: marker = Vector2.INF; path.clear(); _to = Vector2.INF; _at = -9.0; _look = -9.0
func update() -> void:
	var p := Game.player
	var here := Vector2(p.x, p.y)
	if marker != Vector2.INF and here.distance_to(marker) < THERE and Game.running:
		marker = Vector2.INF; _at = -9.0; there = Game.now
		Bus.note.emit("You are there.")
		Game.sound.ui("click", -6.0)
	if Game.now - _look < 0.2 and Game.now >= _look and _at >= 0.0: return
	_look = Game.now
	var g := goal()
	if g.is_empty(): path.clear(); return
	var off := _cut(here)
	if _at < 0.0 or Game.now < _at or _to.distance_to(g.at) > 4.0 or off > 12.0 and Game.now - _at > 1.0 or Game.now - _at > 6.0:
		_to = g.at; _at = Game.now
		path = Game.map.street_route(here.x, here.y, _to.x, _to.y, p.mode == PlayerBody.FOOT and not Game.tunnels.on, p.h)
		if here.distance_to(_to) < 30.0: path.clear()
		if path.is_empty(): path = PackedVector2Array([here, _to])
		else: path.append(_to); path.insert(0, here)
	length = 0.0
	for i in path.size() - 1: length += path[i].distance_to(path[i + 1])
## Drops what already lies behind; returns how far the player is from the way.
func _cut(here: Vector2) -> float:
	var best := INF
	var k := 0
	var at := here
	for i in mini(path.size() - 1, 60):
		var q := Geometry2D.get_closest_point_to_segment(here, path[i], path[i + 1])
		if q.distance_to(here) < best: best = q.distance_to(here); k = i; at = q
	if path.size() > 1:
		path = path.slice(k)
		path[0] = at
	return best
