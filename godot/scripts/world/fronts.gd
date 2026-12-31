class_name Fronts
extends Node3D
## Balconies, sills, awnings and the like on the houses near the view. OsmMap makes them from the walls
## of a tile (core/src/view/fronts.cpp), for people of the size that is set.

const NEAR := 150.0                # m: tiles closer than this have them
const FAR := 210.0                 # from here on they are let go
const SMALL := 75.0                # sills, pipes, flower boxes and the like end here
const CAST := 25.0                 # ... and throw shadows up to here
const ROOFS := 420.0               # aerials and masts are seen from further away

var material: ShaderMaterial
var _tiles := {}                   # tile -> MeshInstance3D, null: has none
var _roofs := {}                   # tile -> MeshInstance3D or null: what stands on the roofs
var _task := -1
var _made: ArrayMesh
var _what := Vector2.ZERO          # tile and size of the task
var _size := 1.0
var _wait := 0.0
var _later := 0.0

func _init(mats: Materials) -> void:
	material = mats.wet(Materials.shader("front", { "class_colour": mats.class_colour("building") }))
func fit(size: float) -> void: _size = size; _wait = 0.0
## inside: how far in front of the camera nothing is drawn.
func show_player(at: Vector3, on: bool, inside := 0.0) -> void:
	material.set_shader_parameter("inside", inside)
	material.set_shader_parameter("you", Vector4(at.x, at.y, at.z, 2.6 * Peek.size() if on else 0.0))

## Aerials and masts, a tile at a time.
func _aerials(map: OsmMap, here: Dictionary, far: Callable) -> void:
	if not map.has_method("aerials"): return      # an older library
	var reach := ROOFS * (0.6 if Settings.light else 1.0)
	for i: int in _roofs.keys():
		if here.has(i) and far.call(i) < reach + 60.0: continue
		if _roofs[i]: _roofs[i].queue_free()
		_roofs.erase(i)
	var best := -1
	var least := reach
	for i: int in here:
		var d: float = least if _roofs.has(i) else far.call(i)
		if d < least: least = d; best = i
	if best < 0: return
	var keep := PackedVector2Array()
	if Game.helis: for q: Dictionary in Game.helis.pads: keep.append(Vector2(q.x, q.y))
	var m := map.aerials(best, keep)
	_roofs[best] = null
	if m == null: return
	var o := MeshInstance3D.new()
	o.mesh = m; o.material_override = material
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Settings.light else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(o); _roofs[best] = o
## here: the tiles whose meshes are there; far(i): m from the view to tile i.
func step(dt: float, map: OsmMap, here: Dictionary, far: Callable) -> void:
	_later -= dt
	if _later <= 0.0: _later = 0.1; _aerials(map, here, far); _thin(far)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		_put(int(_what.x)); _wait = 0.0
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.3
	var near := 0.7 if Settings.light else 1.0
	for i: int in _tiles.keys(): if not here.has(i) or far.call(i) > FAR * near: _drop(i)
	var best := -1
	var least := NEAR * near
	for i: int in here:
		if _tiles.has(i) and (_tiles[i] == null or _tiles[i].get_meta("size") == _size): continue
		var d: float = far.call(i)
		if d < least: least = d; best = i
	if best < 0: return
	var ticket := map.fronts(best)
	if ticket < 0: _tiles[best] = null; _wait = 0.0; return
	_what = Vector2(best, _size)
	var size := _size
	if OS.has_feature("threads"): _task = WorkerThreadPool.add_task(func() -> void: _made = map.build_fronts(ticket, size))
	else: _made = map.build_fronts(ticket, size); _put(best)
## What is too small to be seen from there.
func _thin(far: Callable) -> void:
	var k := Settings.detail_scale()
	for i: int in _tiles:
		var o: MeshInstance3D = _tiles[i].get_meta("small") if _tiles[i] and _tiles[i].has_meta("small") else null
		if not o: continue
		var d: float = far.call(i)
		o.visible = d < SMALL * k
		var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < CAST * k and not Settings.light else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if o.cast_shadow != cast: o.cast_shadow = cast
func _put(i: int) -> void:
	_drop(i)
	if _made == null: _tiles[i] = null; return
	var o := MeshInstance3D.new()
	o.mesh = _made; o.material_override = material; o.set_meta("size", _what.y)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Settings.light else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _made.has_meta("small"):    # not from older libraries
		var bits := MeshInstance3D.new()
		bits.mesh = _made.get_meta("small"); bits.material_override = material; bits.visible = false
		o.add_child(bits); o.set_meta("small", bits)
	add_child(o)
	_tiles[i] = o; _made = null; _later = 0.0
func _drop(i: int) -> void:
	if _tiles.get(i): _tiles[i].queue_free()
	_tiles.erase(i)
func count() -> int: return _tiles.values().filter(func(o: Variant) -> bool: return o != null).size()
func clear() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_made = null
	for i: int in _tiles.keys(): _drop(i)
	for o: Variant in _roofs.values(): if o: o.queue_free()
	_roofs.clear()
func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
