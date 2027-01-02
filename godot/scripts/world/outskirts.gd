class_name Outskirts
extends Node3D
## The land beyond the edge of the map: made up, but it takes up what arrives at the border. The
## ground goes on at its height and rises into hills, streets and rivers run on, a town thins out into
## suburbs, open country into fields and woods. Nobody can go there (PlayerBody.keep_in); it is there to
## be seen. The border is measured at once, the rest is made by a thread while the game starts.

const FAR := 1900.0                # m beyond the border
const DISTS: Array[float] = [0.0, 8.0, 20.0, 38.0, 62.0, 95.0, 140.0, 200.0, 280.0, 380.0, 510.0, 680.0, 900.0, 1200.0, 1550.0, FAR]
const ROAD := 760.0                # m a street runs on
const BLOCK := 60.0                # m from one side street to the next (as in the shader)
const STREET := 5.5                # m wide
const HILLS := 95.0                # m
const REAL := 150.0                # m to which trees are the ones of the town
const PART := 480.0                # m: houses and trees are drawn by squares this wide
const PLAIN := 560.0               # m from the camera to the middle of a square: simpler from here on

var half := 0.0
var _mats: Materials
var _plants: Plants
var _ground: ShaderMaterial
var _things: ShaderMaterial
var _meshes := {}                  # "house", "tree", "fir"
# Border samples per side (0 east, 1 north, 2 west, 3 south): m along it, height, evened out, m to water, how built-up, a street.
var _s: Array[PackedFloat32Array] = []
var _raw: Array[PackedFloat32Array] = []
var _even: Array[PackedFloat32Array] = []
var _dry: Array[PackedFloat32Array] = []
var _town: Array[PackedFloat32Array] = []
var _road: Array[PackedByteArray] = []
var _level := 0.0
var _rise := 1.0                   # how hilly: a city that goes on lies lower
var _noise := FastNoiseLite.new()
var _woods := FastNoiseLite.new()
var _job := -1
var _made := {}

func _init(mats: Materials, plants: Plants) -> void:
	name = "Outskirts"
	_mats = mats; _plants = plants
	_ground = mats.wet(Materials.shader("outskirts"))
	_things = mats.wet(Materials.shader("outskirts_things"))
	_noise.seed = 11; _noise.frequency = 1.0 / 620.0; _noise.fractal_octaves = 3
	_woods.seed = 23; _woods.frequency = 1.0 / 260.0; _woods.fractal_octaves = 2

func clear() -> void:
	_exit_tree()
	_made = {}
	for c in get_children(): c.queue_free()

func build(map: OsmMap, extent: float) -> void:
	clear()
	half = extent
	_measure(map)
	_rise = float(Era.now.data.get("skyline", {}).get("hills", 1.0))
	_things.set_shader_parameter("red_roofs", Region.now.get("red_roofs", 0.62))
	for m: ShaderMaterial in [_ground, _things]: m.shader = _shader("outskirts" if m == _ground else "outskirts_things", Era.now.data.has("skyline"))
	if Era.now.data.has("skyline"): var far := Skyline.new(); add_child(far); far.raise(self, half)
	if OS.has_feature("threads"): _job = WorkerThreadPool.add_task(_make, false, "outskirts")
	else: _make()

## at: x east, y north. sees: m to the end of the haze.
func step(at: Vector2, sees: float) -> void:
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job): WorkerThreadPool.wait_for_task_completion(_job); _job = -1
	if _job < 0 and not _made.is_empty(): _show()
	var near := half - maxf(absf(at.x), absf(at.y)) < sees
	for c: Node3D in get_children(): c.visible = near or c is Skyline      # no haze before those
func is_ready() -> bool: return _job < 0 and _made.is_empty() and get_child_count() > 0
## A shader that writes FOG gets none of the usual one: where the land sinks into the dark it has to be another shader.
static var _dusk := {}
static func _shader(file: String, dusk: bool) -> Shader:
	var s: Shader = load("res://shaders/%s.gdshader" % file)
	if not dusk: return s
	if not _dusk.has(file): var d := Shader.new(); d.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define DUSK").replace("#include \"", "#include \"res://shaders/"); _dusk[file] = d
	return _dusk[file]
func set_season(doy: int, winter := 0.0, always := false) -> void:
	var d := float(doy)
	var on: bool = always or Settings.get_value("leaves") == "season"
	var s := Vector2(smoothstep(258.0, 312.0, d), maxf(1.0 - smoothstep(82.0, 118.0, d), smoothstep(292.0, 332.0, d))) if on else Vector2.ZERO
	_things.set_shader_parameter("season", Vector2(s.x, maxf(s.y, winter)))

# ---------- the border ----------
## Along the border and out from it: x east, y north.
func _at(side: int, s: float, d: float) -> Vector2:
	match side:
		0: return Vector2(half + d, s)
		1: return Vector2(s, half + d)
		2: return Vector2(-half - d, s)
	return Vector2(s, -half - d)

func _measure(map: OsmMap) -> void:
	for a: Array in [_s, _raw, _even, _dry, _town, _road]: a.clear()
	_level = map.water_level()
	var cross := _crossings(map)
	var gap := clampf(half / 40.0, 8.0, 16.0)
	var n := ceili(2.0 * half / gap)
	for side in 4:
		var s := PackedFloat32Array(); var road := PackedByteArray()
		for i in n + 1: s.append(-half + 2.0 * half * i / n); road.append(0)
		for r: Vector2 in cross[side]:
			# Both sides of the street twice: a hard edge.
			var ks := PackedFloat32Array(); var kr := PackedByteArray()
			for i in s.size(): if s[i] < r.x - 0.5: ks.append(s[i]); kr.append(road[i])
			ks.append_array([r.x, r.x, r.y, r.y]); kr.append_array([0, 1, 1, 0])
			for i in s.size(): if s[i] > r.y + 0.5: ks.append(s[i]); kr.append(road[i])
			s = ks; road = kr
		var raw := PackedFloat32Array(); var wet := PackedByteArray(); var full := PackedFloat32Array()
		for v in s:
			var p := _at(side, v, -0.8).clampf(-half + 0.8, half - 0.8)
			var h := map.height(p.x, p.y, 0.0, 60.0)
			var w := map.wet(p.x, p.y) == 1
			if w: h = _level
			raw.append(raw[-1] if is_nan(h) and raw.size() > 0 else 0.0 if is_nan(h) else h); wet.append(int(w))
			var got := 0.0
			for d: float in [8.0, 16.0, 26.0, 38.0, 52.0, 68.0]:
				var q := _at(side, clampf(v, -half + 2.0, half - 2.0), -d)
				if map.blocked(q.x, q.y, raw[-1], 1.9, 1.5): got += 1.0 / 6.0
			full.append(got)
		# A house on the border would lift the land outside: what juts out between its neighbours goes.
		for i in range(1, raw.size() - 1): if wet[i] == 0: raw[i] = minf(raw[i], maxf(raw[maxi(0, i - 3)], raw[mini(raw.size() - 1, i + 3)]) + 2.5)
		var even := PackedFloat32Array(); var dry := PackedFloat32Array(); var town := PackedFloat32Array()
		for i in s.size():
			var sum := 0.0; var weight := 0.0; var near := 1e4; var built := 0.0; var of := 0.0
			for j in s.size():
				var d := absf(s[j] - s[i])
				if wet[j]: near = minf(near, d)
				if d < 170.0: sum += raw[j] * (170.0 - d); weight += 170.0 - d
				if d < 90.0: built += full[j]; of += 1.0
			even.append(sum / weight); dry.append(near); town.append(smoothstep(0.04, 0.24, built / of))
		_s.append(s); _raw.append(raw); _even.append(even); _dry.append(dry); _town.append(town); _road.append(road)
	# Where two sides meet they agree.
	for c in 4:
		var a := [[0, true], [2, true], [2, false], [0, false]][c] as Array
		var b := [[1, true], [1, false], [3, false], [3, true]][c] as Array
		var ia := _s[a[0]].size() - 1 if a[1] else 0
		var ib := _s[b[0]].size() - 1 if b[1] else 0
		var h := (_even[a[0]][ia] + _even[b[0]][ib]) / 2.0; var d := minf(_dry[a[0]][ia], _dry[b[0]][ib]); var t := (_town[a[0]][ia] + _town[b[0]][ib]) / 2.0
		for q: Array in [[a[0], ia], [b[0], ib]]:
			var e := _even[q[0]]; var y := _dry[q[0]]; var w := _town[q[0]]; var s := _s[q[0]]
			for i in s.size():
				var k := 1.0 - smoothstep(0.0, 200.0, absf(s[i] - s[q[1]]))
				e[i] = lerpf(e[i], h, k); w[i] = lerpf(w[i], t, k)
				y[i] = minf(y[i], d + absf(s[i] - s[q[1]]))
			_even[q[0]] = e; _dry[q[0]] = y; _town[q[0]] = w
			var r := _raw[q[0]]; r[q[1]] = _raw[a[0]][ia]; _raw[q[0]] = r

## Where streets leave the map: from and to, m along each side.
func _crossings(map: OsmMap) -> Array:
	var out: Array = [[], [], [], []]
	var lim := half - 3.0
	var hits: Array = [[], [], [], []]
	for l: PackedVector2Array in map.lines(0):
		for i in l.size() - 1:
			var a := Vector2(l[i].x, -l[i].y); var b := Vector2(l[i + 1].x, -l[i + 1].y)
			for side in 4:
				var ax := a.x if side % 2 == 0 else a.y; var bx := b.x if side % 2 == 0 else b.y
				var e := lim if side < 2 else -lim
				if (ax - e) * (bx - e) > 0.0 or ax == bx: continue
				var s := lerpf(a.y if side % 2 == 0 else a.x, b.y if side % 2 == 0 else b.x, (e - ax) / (bx - ax))
				if absf(s) < half - 12.0: hits[side].append(s)
	for side in 4:
		hits[side].sort()
		for s: float in hits[side]:
			if out[side].is_empty() or s - 1.9 > out[side][-1].y + 2.5: out[side].append(Vector2(s - 1.9, s + 1.9))
			else: out[side][-1].y = s + 1.9
	return out

# ---------- the land ----------
## Height, how built-up and how wooded it is; at the border as measured there. Water: INF as the last.
func _land(side: int, i: int, d: float, p: Vector2) -> Vector4:
	return _shape(_raw[side][i], _even[side][i], _dry[side][i], _town[side][i], d, p)
func _shape(raw: float, even: float, dry: float, town: float, d: float, p: Vector2) -> Vector4:
	var here := town * (1.0 - smoothstep(180.0, 620.0, d))
	if dry <= 0.0: return Vector4(_level if d > 0.0 else raw, 0.0, 0.0, 1.0)
	var bank := smoothstep(0.0, 90.0, dry)
	var h := lerpf(raw, even, smoothstep(0.0, 120.0, d) * bank)
	var up := clampf(0.5 + _noise.get_noise_2d(p.x, p.y) * 1.1, 0.0, 1.0)
	h += (smoothstep(50.0, 1100.0, d) * HILLS * _rise * (0.15 + 0.85 * up) * lerpf(1.0, 0.6, here) + smoothstep(10.0, 90.0, d) * (up - 0.4) * 7.0) * bank
	var wood := smoothstep(0.08, 0.2, _woods.get_noise_2d(p.x, p.y) + 0.22 * smoothstep(300.0, 1300.0, d)) * smoothstep(20.0, 50.0, d) * (1.0 - smoothstep(0.1, 0.4, here)) * smoothstep(10.0, 40.0, dry)
	return Vector4(h, here, wood, 0.0)
## Anywhere outside.
func land_at(p: Vector2) -> Vector4:
	var q := p.clampf(-half, half)
	var o := (p - q).length()
	var side := (0 if p.x > 0.0 else 2) if absf(p.x) - half >= absf(p.y) - half else (1 if p.y > 0.0 else 3)
	var v := q.y if side % 2 == 0 else q.x
	var s := _s[side]
	var i := clampi(s.bsearch(v), 1, s.size() - 1)
	var k := clampf((v - s[i - 1]) / maxf(0.01, s[i] - s[i - 1]), 0.0, 1.0)
	var mix := func(a: PackedFloat32Array) -> float: return lerpf(a[i - 1], a[i], k)
	return _shape(mix.call(_raw[side]), mix.call(_even[side]), mix.call(_dry[side]), mix.call(_town[side]), o, p)
## m to the next street that runs on from the map.
func _off_road(p: Vector2) -> float:
	var side := (0 if p.x > 0.0 else 2) if absf(p.x) >= absf(p.y) else (1 if p.y > 0.0 else 3)
	var v := p.y if side % 2 == 0 else p.x
	var best := 1e4
	for i in _s[side].size(): if _road[side][i]: best = minf(best, absf(_s[side][i] - v))
	return best

func _make() -> void:
	var grounds: Array = []
	for side in 4: grounds.append(_strip(side))
	for c in 4: grounds.append(_corner(c))
	_made = { "ground": grounds, "things": _scatter() }

func _surface(pos: PackedVector3Array, col: PackedColorArray, wide: int, deep: int, flip: bool) -> Array:
	var nor := PackedVector3Array(); nor.resize(pos.size())
	var idx := PackedInt32Array()
	for i in wide - 1:
		for j in deep - 1:
			var a := i * deep + j; var b := a + deep
			var tris: Array[int] = [a, a + 1, b, b, a + 1, b + 1]
			for t in [0, 3]:
				var u := tris[t]; var v := tris[t + 1 if flip else t + 2]; var w := tris[t + 2 if flip else t + 1]
				var n := (pos[w] - pos[u]).cross(pos[v] - pos[u])
				if n.length_squared() < 1e-6: continue
				nor[u] += n; nor[v] += n; nor[w] += n
				idx.append_array([u, v, w])
	for i in nor.size(): nor[i] = nor[i].normalized() if nor[i].length_squared() > 1e-9 else Vector3.UP
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = idx
	return a
func _strip(side: int) -> Array:
	var pos := PackedVector3Array(); var col := PackedColorArray()
	for i in _s[side].size():
		for j in DISTS.size() + 1:
			# The first row reaches under the map: no crack at the border.
			var d := 0.0 if j == 0 else DISTS[j - 1]
			var p := _at(side, _s[side][i], -1.5 if j == 0 else d)
			var l := _land(side, i, d, p)
			pos.append(World.to_godot(p.x, p.y, l.x - (0.6 if j == 0 else 0.02 if j == 1 else 0.0)))
			col.append(Color(float(_road[side][i]) * float(d <= ROAD), l.y, l.w, l.z))
	return _surface(pos, col, _s[side].size(), DISTS.size() + 1, side == 1 or side == 2)
func _corner(c: int) -> Array:
	var sx := 1.0 if c in [0, 3] else -1.0
	var sy := 1.0 if c in [0, 1] else -1.0
	var side := 0 if sx > 0.0 else 2
	var i := _s[side].size() - 1 if sy > 0.0 else 0
	var pos := PackedVector3Array(); var col := PackedColorArray()
	for u in DISTS:
		for v in DISTS:
			var p := Vector2(sx * (half + u), sy * (half + v))
			var l := _land(side, i, Vector2(u, v).length(), p)
			pos.append(World.to_godot(p.x, p.y, l.x)); col.append(Color(0.0, l.y, l.w, l.z))
	return _surface(pos, col, DISTS.size(), DISTS.size(), sx * sy > 0.0)

# ---------- houses and trees ----------
## [kind, square] -> [Transform3D, Color, ...]
func _scatter() -> Dictionary:
	var out := {}
	var put := func(kind: Variant, p: Vector2, t: Transform3D, c: Color) -> void:
		var key := [kind, floori(p.x / PART), floori(p.y / PART)]
		if not out.has(key): out[key] = []
		out[key].append(t); out[key].append(c)
	var r := RandomNumberGenerator.new(); r.seed = 77
	var most := 1.0 if not Settings.light else 0.4
	var reach := ceili((half + 560.0) / BLOCK)
	for bx in range(-reach, reach):
		for by in range(-reach, reach):
			var mid := Vector2(bx + 0.5, by + 0.5) * BLOCK
			if maxf(absf(mid.x), absf(mid.y)) < half - 10.0: continue
			var near := land_at(mid)
			if near.y < 0.06: continue
			for k in 6:
				var p := Vector2(bx * BLOCK + (18.5 if k % 2 == 0 else 46.0), by * BLOCK + 14.0 + 17.5 * (k / 2))
				var d := maxf(absf(p.x), absf(p.y)) - half
				if d < 32.0 or r.randf() > near.y * 1.25: continue
				if _off_road(p) < 11.0: continue
				var l := land_at(p)
				if l.w > 0.0: continue
				var block := r.randf() < near.y * 0.35 and d < 260.0
				var size := Vector3(r.randf_range(9.0, 12.0), r.randf_range(10.0, 17.0) if block else r.randf_range(5.0, 7.5), r.randf_range(11.0, 14.5))
				put.call("house", p, Transform3D(Basis(Vector3.UP, r.randf_range(-0.06, 0.06)).scaled_local(size), World.to_godot(p.x, p.y, l.x - 0.8)), Color(r.randf(), r.randf(), size.y / 20.0, size.x / 20.0))
	var tries := int((2.0 * half + 1000.0) * 9.0 * most)
	for i in tries:
		# Most of them where they are seen best.
		var d := 14.0 + 1100.0 * pow(r.randf(), 1.7)
		var side := r.randi() % 4
		var p := _at(side, r.randf_range(-half - d, half + d), d)
		var l := land_at(p)
		if l.w > 0.0 or r.randf() > 0.05 + 0.95 * l.z + 0.16 * l.y: continue
		if _off_road(p) < 7.0: continue
		var tall := r.randf_range(9.0, 17.0)
		var fir := _woods.get_noise_2d(p.y * 1.7, p.x * 1.7) > 0.02 and l.z > 0.5
		var n := r.randf()
		if d < REAL:
			# The trees of the town, in their simple shape.
			var kind := Plants.SPRUCE if fir else [Plants.LINDEN, Plants.OAK, Plants.BIRCH, Plants.PLANE][int(n * 4.0) % 4] as int
			var s := OsmPlants.size(kind); var wide := tall * r.randf_range(0.26, 0.34)
			put.call(kind, p, Transform3D(Basis(Vector3.UP, n * 31.0).scaled_local(Vector3(wide / s.x, tall / s.y, wide / s.x)), World.to_godot(p.x, p.y, l.x - 0.1)), Color(n, kind / 16.0, 0.0, 0.0))
		else:
			var k := 1.0 + 0.5 * smoothstep(300.0, 900.0, d)       # fewer and wider from afar
			put.call("fir" if fir else "tree", p, Transform3D(Basis(Vector3.UP, n * 31.0).scaled_local(Vector3(tall * (0.5 if fir else 0.8) * k, tall, tall * (0.5 if fir else 0.8) * k)), World.to_godot(p.x, p.y, l.x - 0.3)), Color(n, r.randf(), 0.0, 0.0))
	return out

func _show() -> void:
	for a: Array in _made.ground:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_add(m, _ground)
	for key: Array in _made.things:
		var list: Array = _made.things[key]
		if key[0] is String and key[0] == "house": _put(_many(_mesh("house"), list, _things)); continue
		if key[0] is String:
			_put(_many(_mesh(key[0]), list, _things)).visibility_range_end = PLAIN
			_put(_many(_mesh(key[0] + "@1"), list, _things)).visibility_range_begin = PLAIN
			continue
		# The trees of the town become plain ones of the same size.
		var s := OsmPlants.size(key[0])
		var fir: bool = key[0] == Plants.SPRUCE
		var plain := []
		for i in range(0, list.size(), 2):
			var t: Transform3D = list[i]
			plain.append(Transform3D(t.basis.scaled_local(Vector3(s.x * 2.2, s.y, s.x * 2.2)), t.origin)); plain.append(Color(list[i + 1].r, fposmod(list[i + 1].r * 7.3, 1.0), 0.0, 0.0))
		_put(_many(OsmPlants.mesh(key[0], 0, true), list, _plants.material)).visibility_range_end = PLAIN
		_put(_many(_mesh("fir@1" if fir else "tree@1"), plain, _things)).visibility_range_begin = PLAIN
	_made = {}
func _put(o: MultiMeshInstance3D) -> MultiMeshInstance3D: add_child(o); return o
## list: Transform3D, Color of each.
func _many(mesh: Mesh, list: Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true; mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size() / 2
	for i in mm.instance_count: mm.set_instance_transform(i, list[i * 2]); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, list[i * 2 + 1])
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm; o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o
func _add(m: Mesh, mat: Material) -> void:
	var o := MeshInstance3D.new()
	o.mesh = m; o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
## Unit shapes, their foot at 0. COLOR.r: 1 a roof, 0.5 leaves, 0 a wall.
func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind): return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(v: Array, c: float) -> void:
		st.set_color(Color(c, 0, 0)); st.set_normal((v[2] - v[0]).cross(v[1] - v[0]).normalized())
		for i in range(1, v.size() - 1): st.add_vertex(v[0]); st.add_vertex(v[i]); st.add_vertex(v[i + 1])
	if kind == "house":
		var a := Vector3(-0.5, 0, 0.5); var b := Vector3(0.5, 0, 0.5); var c := Vector3(0.5, 0, -0.5); var d := Vector3(-0.5, 0, -0.5)
		var up := Vector3.UP; var f := Vector3(0, 1.45, 0.5); var g := Vector3(0, 1.45, -0.5)
		face.call([b, b + up, c + up, c], 0.0); face.call([d, d + up, a + up, a], 0.0)
		face.call([a, a + up, f, b + up, b], 0.0); face.call([c, c + up, g, d + up, d], 0.0)
		var over := Vector3(0.05, -0.045, 0.0); var out := Vector3(0, 0, 0.03)
		face.call([b + up + over + out, f + out, g - out, c + up + over - out], 1.0)
		face.call([d + up + Vector3(-over.x, over.y, 0) - out, g - out, f + out, a + up + Vector3(-over.x, over.y, 0) + out], 1.0)
	else:
		# Rings of a crown, each turned against the last. From afar five corners and one ring less.
		var far := kind.ends_with("@1")
		var n := 5 if far else 6
		var rings := [[0.12, 0.42], [1.0, 0.0]] if kind == "fir@1" else [[0.13, 0.3], [0.42, 0.49], [0.84, 0.33], [1.0, 0.0]] if far else [[0.12, 0.42], [0.4, 0.3], [0.7, 0.15], [1.0, 0.0]] if kind == "fir" else [[0.14, 0.2], [0.34, 0.44], [0.62, 0.48], [0.86, 0.3], [1.0, 0.0]]
		for i in rings.size() - 1:
			for j in n:
				var p := func(q: int, k: int) -> Vector3:
					var w := (k + q * 0.5) * TAU / n
					var wob := 1.0 + 0.16 * sin(k % n * 2.4 + q * 1.9)
					return Vector3(cos(w) * rings[q][1] * wob, rings[q][0], sin(w) * rings[q][1] * wob)
				for t: Array in [[p.call(i, j), p.call(i + 1, j), p.call(i, j + 1)], [p.call(i, j + 1), p.call(i + 1, j), p.call(i + 1, j + 1)]]:
					st.set_color(Color(0.5, 0, 0))
					for v: Vector3 in t: st.set_normal(Vector3(v.x, (v.y - 0.45) * 0.8, v.z).normalized()); st.add_vertex(v)
	_meshes[kind] = st.commit()
	return _meshes[kind]
## Nobody quits while the hills are still being made.
func _exit_tree() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
