class_name Escalator
extends Node3D
## A pair of escalators where metro.gd planned a flight of stairs: the steps move, and who stands on
## them moves too. Local x runs down the slope's plan, one lane goes down, the other up. Walking
## against it works. It looks the way it always looks.

const SPEED := 0.75                # m/s along the plan
const RUN := 0.4                   # one step

var len := 0.0
var rise := 0.0
var wide := 0.0
var _at: Vector3
var _u: Vector2
var _t := 0.0
var _steps: MultiMesh

func _init(e: Array, mat: ShaderMaterial) -> void:
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	_at = a
	len = Vector2(b.x - a.x, b.y - a.y).length(); rise = a.z - b.z; wide = e[2]
	_u = Vector2(b.x - a.x, b.y - a.y) / len
	position = World.to_godot(a.x, a.y, a.z); rotation.y = _u.angle()
	set_meta("low", b.z)
	var slope := atan2(rise, len)
	var long := Vector2(len, rise).length()
	var bar := func(z: float, y: float, w: float, h: float, look: String) -> void:
		var o := MeshInstance3D.new()
		o.mesh = Rooms.mesh_from([[0, 0, 0.02, long, w, h, look]]); o.material_override = mat; o.rotation.z = -slope
		o.position = Vector3(len / 2.0, -rise / 2.0 + y - h / 2.0, z)
		add_child(o)
	for z: float in [-wide / 2.0 + 0.07, 0.0, wide / 2.0 - 0.07]:
		bar.call(z, 0.27, 0.14, 0.62, "steel"); bar.call(z, 0.63, 0.17, 0.09, "dark")
	bar.call(0.0, -0.42, wide, 0.3, "steel_dark")
	_steps = MultiMesh.new()
	_steps.transform_format = MultiMesh.TRANSFORM_3D; _steps.use_colors = true; _steps.use_custom_data = true
	_steps.mesh = _tread()
	_steps.instance_count = 2 * ceili(len / RUN)
	for i in _steps.instance_count: _steps.set_instance_color(i, Color.WHITE); _steps.set_instance_custom_data(i, Color(1, 1, 1, 1))
	var q := MultiMeshInstance3D.new()
	q.multimesh = _steps; q.material_override = mat
	add_child(q)
	_roll()
func _tread() -> Mesh:
	var w := wide / 2.0 - 0.2
	var q: Array = [[0, 0, -0.32, RUN - 0.01, w, 0.32, "steel"], [RUN / 2.0 - 0.03, 0, 0.001, 0.04, w, 0.008, "yellow"]]
	for i in 9: q.append([-0.025, (i - 4) * w / 9.5, 0.001, RUN - 0.05, 0.025, 0.004, "dark"])
	return Rooms.mesh_from(q)
## Where the steps are now. At both ends they lie level.
func _roll() -> void:
	@warning_ignore("integer_division")
	var n := _steps.instance_count / 2
	for lane in 2:
		for i in n:
			var x := fposmod(i * RUN + _t * (1.0 if lane == _down() else -1.0), n * RUN) - (n * RUN - len) / 2.0
			_steps.set_instance_transform(lane * n + i, Transform3D(Basis(), Vector3(x, -rise * clampf(x / len, 0.0, 1.0) + 0.03, (lane - 0.5) * wide / 2.0)))
## The lane that goes down: on the right of who comes from above, or on the left where one drives there.
func _down() -> int: return 0 if Game.left_hand else 1

func step(dt: float) -> void:
	_t = fmod(_t + dt * SPEED, 1000.0 * RUN)
	_roll()
	var p := Game.player
	if p.mode != PlayerBody.FOOT or Game.tumble.active: return
	var d := Vector2(p.x - _at.x, p.y - _at.y)
	var x := d.dot(_u)
	var z := d.dot(_u.orthogonal())              # to the right, as in the node
	if x < 0.0 or x > len or absf(z) > wide / 2.0 or absf(_at.z - rise * x / len - p.h) > 0.7: return
	var v := SPEED * dt * (1.0 if (1 if z > 0.0 else 0) == _down() else -1.0)
	p.x += _u.x * v; p.y += _u.y * v
