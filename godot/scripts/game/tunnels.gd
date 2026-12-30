class_name Tunnels
extends Node3D
## The tunnels of roads and tracks: while the player is in one the city above is cut open in a round window
## (shaders/cut.gdshaderinc). Rain, helicopters and the radio stay outside.

var on := false
var lines: Array[PackedVector2Array] = []       # for the map
var _warm := 0.0                   # s: the other shaders are used at the start already, so that the first tunnel does not stutter
var _wide := 0.0                   # how far the window is open, 0 to 1
var _dark := MeshInstance3D.new()
var _hole: StandardMaterial3D
var _soil: StandardMaterial3D      # the same in the open: far off it lies in the haze like everything else

func _ready() -> void:
	# What shows where there is neither street nor tunnel: soil.
	var q := PlaneMesh.new()
	q.size = Vector2(9000, 9000)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.disable_fog = true
	m.albedo_color = Color(0.016, 0.013, 0.011)
	_soil = m.duplicate(); _soil.disable_fog = false
	_hole = m
	_dark.mesh = q; _dark.material_override = m; _dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _dark.visible = false
	add_child(_dark)
func clear() -> void: on = false; _wide = 0.0; _warm = 0.0; lines = []; _show()
func setup() -> void:
	clear()
	lines.assign(Game.map.tunnels() + Game.map.rail_tunnels())
	if not lines.is_empty(): _warm = 0.5; _show()
func covered(x: float, y: float, h: float) -> bool: return Game.map.covered(x, y, h)
## Can someone at (x, y, h) and the player be on one level at all?
func apart(x: float, y: float, h: float) -> bool:
	return not lines.is_empty() and absf(h - Game.player.h) > 3.0 and (on or covered(x, y, h))

func update(dt: float) -> void:
	var p := Game.player
	on = not lines.is_empty() and covered(p.x, p.y, p.h)
	_warm = maxf(0.0, _warm - dt)
	_wide = move_toward(_wide, 1.0 if on else 0.0, dt * 2.2)
	if Game.world.under != on: Game.world.under = on; Game.world.apply_lighting()
	_show()
func _show() -> void:
	if Game.world == null: return
	Game.world.mats.set_open(_wide > 0.0 or _warm > 0.0)
	# Always there: here and there a ramp leaves a gap beside the street.
	_dark.visible = not lines.is_empty() and Game.player.h > Below.EDGE
	# Under the city only: past its edge a camera up high would see a black land.
	_dark.material_override = _hole if _wide > 0.0 else _soil
	_dark.scale = Vector3.ONE * (Game.world.half * 2.0 / 9000.0 if _wide <= 0.0 else 1.0)
	if _wide <= 0.0: _dark.position = Vector3(0, -30, 0); RenderingServer.global_shader_parameter_set("lx_cut", Vector4.ZERO)
## Once the camera stands. half: m from the middle of the picture to its upper edge.
func view(eye: Vector3, half: float) -> void:
	if _wide <= 0.0: return
	var p := Game.player
	var at := World.to_godot(p.x, p.y, p.h)
	_dark.position = at - Vector3(0, 9.0, 0)
	RenderingServer.global_shader_parameter_set("lx_eye", eye)
	RenderingServer.global_shader_parameter_set("lx_cut", Vector4(at.x, at.y, at.z, maxf(14.0, half * 1.05) * smoothstep(0.0, 1.0, _wide)))
