class_name Undergrowth
extends Node3D
## Bushes, ferns, tall grass and wild flowers on the grass near the view (core/src/view/greens.cpp),
## drawn like the trees (Plants) but only around the player. Vehicles flatten them, fire chars them.

const BUSHES := 260.0              # m from the view: that far bushes are drawn
const HERBS := 95.0
const PLAIN := 80.0                # bushes get a simpler mesh from here on

var plants: Plants
var _tiles := {}                   # tile -> Array of blocks: [near, far or null]
var _state := {}                   # place (dm) -> 1 flat, 2 burnt; stays when the tile goes
var _wait := 0.0
var _rustle := 0.0

func _init(p: Plants) -> void: name = "Undergrowth"; plants = p
## here: the tiles whose meshes are there; far(i): m from the view to tile i.
func step(dt: float, map: OsmMap, here: Dictionary, far: Callable) -> void:
	_wait -= dt; _rustle -= dt
	if _wait > 0.0: return
	_wait = 0.1
	for i: int in _tiles.keys(): if not here.has(i) or far.call(i) > _bushes() + 60.0: _drop(i)
	var best := -1
	var least := _bushes()
	for i: int in here:
		if _tiles.has(i): continue
		var d: float = far.call(i)
		if d < least: least = d; best = i
	if best >= 0: _put(best, map.greens(best))
func _put(i: int, blocks: Array) -> void:
	var list := []
	for b: Dictionary in blocks:
		var bush: bool = b.kind <= Plants.BLOOM
		var pair := []
		for lod in 2 if bush else 1:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true; mm.use_colors = true
			mm.mesh = plants._mesh(b.kind, b.shape, lod == 1 or not bush and Settings.light)
			mm.instance_count = b.count
			mm.buffer = b.buffer
			var o := MultiMeshInstance3D.new()
			o.multimesh = mm; o.material_override = plants.material; o.position = b.at
			if not bush:
				o.set_meta("part", 0)
				o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if Settings.light: mm.visible_instance_count = ceili(b.count * 0.5)
			else: o.set_meta("part", 1 + lod)
			_range(o)
			add_child(o); pair.append(o)
		list.append(pair)
	_tiles[i] = list
	if _state.is_empty() or blocks.is_empty(): return
	var box: Rect2 = Game.world._boxes[i]
	for k: Vector2i in _state:
		var at := Vector2(k) / 10.0
		if box.grow(1.0).has_point(Vector2(at.x, -at.y)): for q in near(at.x, at.y, 0.15): if q.tile == i: _show(q, _state[k])
## DRAW DISTANCE and LEVEL OF DETAIL in the options.
func _bushes() -> float: return minf(BUSHES, Settings.object_reach())
func set_ranges() -> void: for t: Array in _tiles.values(): for pair: Array in t: for o: MultiMeshInstance3D in pair: _range(o)
func _range(o: MultiMeshInstance3D) -> void:
	var plain := minf(PLAIN * Settings.detail_scale(), _bushes() - 10.0)
	match o.get_meta("part"):
		0: o.visibility_range_end = HERBS * (0.7 if Settings.light else 1.0) * clampf(Settings.values.objects / 100.0, 0.3, 1.25)
		1: o.visibility_range_end = plain
		2: o.visibility_range_begin = plain; o.visibility_range_end = _bushes()
func _drop(i: int) -> void:
	for pair: Array in _tiles[i]: for o: Node in pair: o.queue_free()
	_tiles.erase(i)
func count() -> int:
	var n := 0
	for t: Array in _tiles.values(): for pair: Array in t: n += pair[0].multimesh.instance_count
	return n
func clear() -> void:
	for i: int in _tiles.keys(): _drop(i)
	_state.clear()
## As at the start of a game: everything stands.
func renew() -> void: clear(); _wait = 0.0

## Plants within r: { tile, block, index, kind, x, y, h, H, R, state }.
func near(x: float, y: float, r: float, bushes := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a := Game.map.plants_near(x, y, r, bushes)
	for i in range(0, a.size(), 9): out.append({ "tile": int(a[i]), "block": int(a[i + 1]), "index": int(a[i + 2]), "kind": int(a[i + 3]), "x": a[i + 4], "y": a[i + 5], "h": a[i + 6], "H": a[i + 7], "R": a[i + 8], "state": _state.get(_key(a[i + 4], a[i + 5]), 0) })
	return out
static func _key(x: float, y: float) -> Vector2i: return Vector2i(roundi(x * 10.0), roundi(y * 10.0))
func flatten(q: Dictionary) -> void: if q.state == 0: _state[_key(q.x, q.y)] = 1; _show(q, 1)
func burn(q: Dictionary) -> void: if q.state != 2: _state[_key(q.x, q.y)] = 2; _show(q, 2)
func _show(q: Dictionary, state: int) -> void:
	if not _tiles.has(q.tile): return
	for o: MultiMeshInstance3D in _tiles[q.tile][q.block]:
		var mm := o.multimesh
		var t := mm.get_instance_transform(q.index)
		var s := OsmPlants.size(q.kind)
		# (a second look at the same plant must not squash it again)
		t.basis = Basis(Vector3.UP, atan2(t.basis.x.z, t.basis.x.x) * -1.0) * Basis.from_scale(Vector3(q.R / s.x * (1.2 if state == 1 else 0.9), q.H / s.y * (0.22 if state == 1 else 0.6), q.R / s.x * (1.2 if state == 1 else 0.9)))
		mm.set_instance_transform(q.index, t)
		if state == 2: var c := mm.get_instance_custom_data(q.index); c.b = 1.0; mm.set_instance_custom_data(q.index, c)
## A vehicle on the grass: what it drives over lies down.
func drive(c: CarBody, speed: float) -> void:
	if speed < 1.5 or Game.map.lawn(c.x, c.y) <= 0.0 and Game.map.lawn(c.x + cos(c.yaw) * c.L * 0.5, c.y + sin(c.yaw) * c.L * 0.5) <= 0.0: return
	for q in near(c.x, c.y, c.L * 0.5 + 1.0):
		if q.state != 0 or absf(q.h - c.h) > 1.5 or c.distance_to_point(q.x, q.y) > 0.1: continue
		flatten(q)
		if q.kind > Plants.BLOOM: continue
		for i in Game.fx.particles.many(7.0): Game.fx.particles.add(Particles.SCRAP, Vector3(q.x, q.y, q.h + 0.6), Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(1.5, 4.0)) + Vector3(cos(c.yaw), sin(c.yaw), 0.0) * speed * 0.4, Vector2.ONE * randf_range(0.03, 0.07), randf_range(1.0, 2.5), Color(0.05, 0.12, 0.02), 1.6, 0.0, 0.6)
		if _rustle <= 0.0: _rustle = 0.12; Game.sound.play("step_snow", q.x, q.y, q.h, 2.0, 0.6)
