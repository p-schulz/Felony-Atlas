class_name Peek
extends RefCounted
## Whatever solid stands between the camera and the player opens in a round window, as the crowns of trees do:
## houses, roofs, bridges, canopies (peek_away() in shaders/cut.gdshaderinc). Tunnels have their own, bigger one.

const HOLD := 0.45                 # s it stays open after the last roof: a row of houses does not make it flicker
var wide := 0.0                    # how far it is open, 0 to 1
var radius := 0.0                  # m, when open
var _deep := 0.0
var _again := 0.0
var _late := 0.0
var _warm := 0.0                   # s: the shaders that can be cut are used at the start already, so that the first house does not stutter

func warm() -> void: close(); _warm = 0.5
func close() -> void: wide = 0.0; _late = 0.0; _show(Vector3.ZERO)
## Once the camera stands. dt 0: at once, without opening slowly.
func update(eye: Vector3, dt: float, tall: float) -> void:
	_warm = maxf(0.0, _warm - dt)
	RenderingServer.global_shader_parameter_set("lx_eye", eye)
	_late = HOLD if _wanted() and hidden(eye) else maxf(0.0, _late - dt) if dt > 0.0 and _wanted() else 0.0
	var to := 1.0 if _late > 0.0 else 0.0
	wide = to if dt <= 0.0 else move_toward(wide, to, dt * (5.0 if to > wide else 2.5))
	var p := Game.player
	# At the edge it is just as wide as the player, and it grows the further they go behind it.
	var full := clampf(tall * 0.16, 3.4, 9.0) * size()
	if wide > 0.0:
		var least := minf(full, 3.0 if p.mode == PlayerBody.CAR else 1.3 * maxf(Game.size, 0.7))
		_again -= dt
		if dt <= 0.0 or radius == 0.0 or _again <= 0.0: _again = 0.08; _deep = depth(eye, full)          # half a millisecond: not every frame
		var r := minf(full, least + _deep)
		radius = r if dt <= 0.0 or radius == 0.0 else radius + (r - radius) * (1.0 - exp(-dt * 7.0))
	else: radius = 0.0
	_show(World.to_godot(p.x, p.y, p.h + 0.8), radius)
## Who has the camera move gets the window where moving is no help: below a roof, and with the view from above.
func _wanted() -> bool:
	if not possible(): return false
	var p := Game.player
	return Settings.get_value("peek") == "open" or not Game.main.tilt or Game.map.height(p.x, p.y, 1e4) > p.h + 2.5
func possible() -> bool:
	return Game.map != null and not Game.player.aloft and not Game.indoors.on() and not Game.below.on() and not Game.tunnels.on
## Of the player's choice, 1 as made.
static func size() -> float: return Settings.get_value("peek_size") / 100.0
## Does the camera get out of the way itself? Indoors, in tunnels and in the underground always: nothing opens there.
func shifts() -> bool: return Settings.get_value("peek") == "shift" or not possible()
func _show(at: Vector3, r := 0.0) -> void:
	if Game.world == null: return
	Game.world.mats.set_open(wide > 0.0 or _warm > 0.0, Materials.BY_PEEK)
	RenderingServer.global_shader_parameter_set("lx_peek", Vector4(at.x, at.y, at.z, r * smoothstep(0.0, 1.0, wide)))
## Is a house, a bridge or a hill between them? To open, the middle has to be hidden; to stay open, a shoulder is enough.
func hidden(eye: Vector3) -> bool:
	_aim(eye)
	if _shut_off(Vector2.ZERO): return true
	var p := Game.player
	var arm := 1.0 if p.mode == PlayerBody.CAR else 0.5 * Game.size
	return (wide > 0.0 or p.mode == PlayerBody.CAR) and (_shut_off(_go.orthogonal() * arm) or _shut_off(_go.orthogonal() * -arm))
## How far behind the edge the player is: the shortest way, m, on which they would be seen again; `most` at most.
func depth(eye: Vector3, most: float) -> float:
	_aim(eye)
	for i in 8:
		var way := Vector2.from_angle(i * PI / 4.0)
		if _shut_off(way * most): continue
		var near := 0.0
		for n in 5:
			var mid := (near + most) / 2.0
			if _shut_off(way * mid): near = mid
			else: most = mid
	return most
var _go := Vector2.DOWN            # from the player to the camera, and how far and how steep that is
var _far := 0.0
var _rise := 0.0
func _aim(eye: Vector3) -> void:
	var p := Game.player
	var over := Vector2(eye.x, -eye.z) - Vector2(p.x, p.y)
	_far = over.length()
	_go = over / _far if _far > 0.5 else Vector2.DOWN
	_rise = (eye.y - p.h - 1.2 * Game.size) / maxf(_far, 0.1)
## Would the player be hidden that much further on, with the camera moving along?
func _shut_off(by: Vector2) -> bool:
	var p := Game.player
	var q := Vector2(p.x, p.y) + by
	if Game.map.height(q.x, q.y, 1e4) > p.h + 2.2 * maxf(Game.size, 0.7): return true
	var from := p.h + 1.2 * Game.size
	var d := 0.4
	while d < _far:
		if Game.map.height(q.x + _go.x * d, q.y + _go.y * d, 1e4) > from + _rise * d + 0.2: return true
		d += 0.7
	return false
