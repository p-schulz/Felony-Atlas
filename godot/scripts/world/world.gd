class_name World
extends Node3D
## The city: meshes of the loaded map package, sun, sky light, fog, weather and street lights.
## Generator frame x east, y north, h up -> Godot (x, h, -y).

signal progress(text: String, share: float)
signal lighting_changed

const FRAME_BUDGET := 60           # ms of loading work per frame without threads
## The ground is worked out in this many strips. Each looks at all meshes, so one core is better off with few.
var _strips := 16 if OS.has_feature("threads") else 2

@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $Environment.environment

var map: OsmMap
var package: MapPackage
var mats := Materials.new()
var objects: Dictionary
var districts: Dictionary
var below := false                  # the player is under the streets
var inside := false                 # .. in rooms: a station, a building
var under := false                  # .. in a road tunnel
var city: Dictionary                # places.json, see Atlas
var minimap: Texture2D
var half := 300.0
var weather := Weather.new()
var lights := CityLights.new()
var beams := Searchlights.new()        # only where the era has some
var light: Daylight
var hour := 13.0
var day := 1                       # counts the midnights
var doy := 172
var season := ""                   # chosen for this city (SEASONS), "": by the calendar
const SEASONS := { "spring": 106, "summer": 196, "autumn": 288, "winter": 20 }      # the day in the northern half
func date_for(feast: String) -> int:
	if feast: return Seasons.LIST[feast].doy
	return posmod(SEASONS[season] + (182 if lat < 0.0 else 0), 365) if SEASONS.has(season) else Daylight.today()
## The day whose season this is in the north: what leaves, birds and snow go by. Festivals bring their own.
func season_day() -> int: return doy if lat >= 0.0 or weather.event else posmod(doy + 182, 365)
func set_season(id: String) -> void:
	season = id if SEASONS.has(id) else ""
	doy = date_for(weather.event)
	if winter() < 0.5 and weather.snow == 0.0: weather.cover = 0.0      # nobody waits for the thaw
	if weather.preset == "cycle": weather.left = 0.0
	apply_lighting()
var lat := 48.8
var rate := 1.0 / 60.0             # game hours per second: a minute per second
var real_time := false             # the clock of the computer; nothing else turns it then
var night := 0.0
var glow := true
var retro := false
var contact := true                # corners and the feet of things are darker (Forward+)
var mirrors := true                # wet ground shows lamps, signs and fronts (Forward+)
var grit := true                   # the style: gritty, or clean as before
var semantic := false
var sky: SkyDome
var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
var focus := Vector3.ZERO          # what the camera looks at
var view_height := 40.0
var clock := 0.0                   # for shaders, wraps

var _tiles := Node3D.new()
var plants: Plants
var shops: ShopSigns
var road_boards: RoadBoards        # motorway signs
var works := Works.new()            # what turns, blinks and smokes
var monuments := Monuments.new()    # statues, and the water of fountains
var fronts: Fronts
var herbs: Undergrowth
var festive := Festive.new()          # what is put up for Christmas
var _broken := {}                  # lamps that were run over
var _tween := { }
var _key := ""
var _lamps := PackedFloat32Array() # x, y, h, H per street lamp
var _lamp_pool: MultiMeshInstance3D
var _lamp_halo: MultiMeshInstance3D
var _neon_pool: MultiMeshInstance3D
var _rain: MeshInstance3D
var _snow: MeshInstance3D
var snow_tracks := SnowTracks.new()
var outskirts: Outskirts             # the land beyond the edge
var pen: MeshInstance3D              # the ink on what moves (ink_things.gdshader)
var _mirror: MeshInstance3D          # what wet streets reflect (mirror.gdshader)

static func to_godot(x: float, y: float, h: float) -> Vector3: return Vector3(x, h, -y)

func _ready() -> void:
	add_child(_tiles)
	_mirror = _instance(flat_quad(), Materials.shader("mirror"), -20)
	_mirror.visible = false
	pen = _instance(flat_quad(), Materials.shader("ink_things", { "ink": 1.0 }), -100)
	pen.visible = false
	_rain = _drops(26000 if Settings.light else 72000, true)
	add_child(snow_tracks)
	_snow = _drops(15000 if Settings.light else 42000, false)
	# Between them many more, seen in the light of lamps only.
	if not Settings.light:
		for lines: bool in [true, false]: _sparks.append(_drops(60000 if lines else 40000, lines)); (_sparks[-1].material_override as ShaderMaterial).set_shader_parameter("fine", 0.75)
	add_child(lights)
	add_child(beams)

## In parts, so that light rain does not send the drops of a storm (_pour): the others are children of the first.
const PARTS := 8
func _drops(n: int, lines: bool) -> MeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var mat := Materials.shader("rain" if lines else "snow")
	var first: MeshInstance3D
	for k in PARTS:
		var o := _instance(_drop_mesh(r, n * k / PARTS, n * (k + 1) / PARTS, n, lines), mat, 5)
		if first: o.reparent(first, false)
		else: first = o
	first.visible = false
	return first
## Only as many of them as fall now: a share, 0 to 1.
func _pour(o: MeshInstance3D, amount: float) -> void:
	for k in o.get_child_count(): (o.get_child(k) as Node3D).visible = float(k + 1) / PARTS <= amount
func _drop_mesh(r: RandomNumberGenerator, from: int, to: int, n: int, lines: bool) -> ArrayMesh:
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(from, to):
		var p := Vector3(r.randf(), r.randf(), r.randf()); var c := pos.size()
		for k in (4 if lines else 1): pos.append(p); uv.append(Vector2(k, float(i) / n))
		if lines: idx.append_array([c, c + 1, c + 2, c + 1, c + 3, c + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_TEX_UV] = uv
	if lines: a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES if lines else Mesh.PRIMITIVE_POINTS, a)
	return mesh

func _instance(mesh: Mesh, mat: Material, priority := 0) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = mat
	mat.render_priority = priority
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	add_child(o)
	return o

## A flat unit square facing up, u to the east.
static func flat_quad() -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2.ONE
	return m

## Loads a package, with the streets around `at` first: x east, y north. The work is done by all cores
## while the menu goes on; without threads in slices between the frames. The ground of the whole
## city is worked out the first time and kept; its meshes come and go with the player (_stream).
## Returns false when the package cannot be read.
func load_map(file: String, at := Vector2.ZERO) -> bool:
	progress.emit("Opening the map", 0.0)
	await get_tree().process_frame
	clear()
	visible = false                # nothing to draw behind the menu while tiles arrive
	package = MapPackage.new()
	if not package.open(file): return false
	var m := package.manifest
	half = m.half; lat = m.lat
	Era.now = Era.of(m.get("era", Era.TODAY)); mats.set_era(Era.now)
	for q: String in mats.surface: mats.surface[q].set_shader_parameter("cushion", 0.24 if m.get("roofs", 0.0) > 0.0 else 0.0)
	RenderingServer.global_shader_parameter_set("lx_neon", Era.now.data.get("people", {}).get("neon", 0.0))
	map = OsmMap.new()
	map.begin(half)
	Region.now = Region.of(m.get("country"), m.lat, m.get("lon", 0.0)) if Era.now.id == Era.TODAY else {}
	if map.has_method("set_front_habits"): map.set_front_habits(Region.now.get("fronts", {}))
	map.set_materials(mats.table, mats.groups)
	map.set_features(package.bytes("features.json"))
	if map.has_method("set_deco"): map.set_deco(not Era.now.paint().is_empty())      # an older library: walls that do not match their crowns
	var tiles: Array = m.tiles
	map.begin_tiles(tiles.size())
	for t: Dictionary in tiles: _boxes.append(Rect2(t.min[0], t.min[2], t.max[0] - t.min[0], t.max[2] - t.min[2]))
	_state.resize(tiles.size())
	var got := {}                  # what the jobs bring along, besides the map
	var has_map := package.has_picture("minimap.png")
	var kept := package.ground() if has_map else null
	# Asked here: one reader answers, and it cannot take questions from several threads at once.
	var has_districts := package.has("districts.json")
	var has_places := package.has("places.json")
	var jobs: Array[Callable] = [
		func() -> void: map.load_json(package.bytes_from_thread("traffic.json"), true),
		func() -> void: map.load_json(package.bytes_from_thread("objects.json"), false),
		func() -> void: _bring(got, "objects", JSON.parse_string(package.bytes_from_thread("objects.json").get_string_from_utf8())),
		func() -> void: _bring(got, "districts", JSON.parse_string(package.bytes_from_thread("districts.json").get_string_from_utf8()) if has_districts else null),
		func() -> void: _bring(got, "city", JSON.parse_string(package.bytes_from_thread("places.json").get_string_from_utf8()) if has_places else null)]
	if has_map: jobs.append(_picture_job.bind(got, "minimap.png", package.has("minimap.png")))
	var title := tr("Building %s") % m.title
	if kept:
		for part in GROUND:
			var bytes := func() -> void: if not map.unpack(part, kept.bytes_from_thread(part)): _bring(got, "broken", true)
			jobs.append(bytes)
		await _all(func(i: int) -> void: jobs[i].call(), jobs.size(), func() -> void: progress.emit(title, 0.3))
		kept.close()
		if got.has("broken"):
			package.forget_ground()
			return await load_map(file, at)
	else:
		if not has_map: map.collect_areas()
		await _survey(tiles, jobs, title)
	mats.set_verges(map.take_verges(), half)
	progress.emit("Streets and traffic", 0.7)
	await _all(func(_i: int) -> void:
		map.finish()
		_bring(got, "tracks", _tracks_at(_track_place(at))), 1)
	if not kept: _keep_ground()
	await _all(map.navigation.bind(_strips), _strips)
	map.navigation_lanes()
	# The first streets; the others follow while the game runs.
	progress.emit("Streets and traffic", 0.8)
	var first: Array[int] = []
	for i in tiles.size(): if _far_to(i, at) < START: first.append(i)
	await _all(func(i: int) -> void: map.load_tile(first[i], package.bytes_from_thread(tiles[first[i]].file)), first.size())
	for i in first: _show_tile(i)
	objects = got.get("objects", {})
	city = got.city if got.get("city") is Dictionary else {}
	Names.apply(city, str(m.get("country")))
	districts = got.districts if got.get("districts") is Dictionary else {}
	if plants == null: plants = Plants.new(mats); add_child(plants)
	plants.build(objects.get("trees", []), map.take_shrubs(), map.take_planters())
	plants.set_ranges(reach)
	if outskirts == null: outskirts = Outskirts.new(mats, plants); add_child(outskirts)
	outskirts.build(map, half)
	_hang_wires(map.take_overhead())
	if shops == null: shops = ShopSigns.new(mats); add_child(shops)
	if fronts == null: fronts = Fronts.new(mats); add_child(fronts)
	if herbs == null: herbs = Undergrowth.new(plants); add_child(herbs)
	shops.build(map.signs(), city.get("shops", []), map)
	if not works.is_inside_tree(): add_child(works)
	if not festive.is_inside_tree(): add_child(festive)
	works.build(mats, objects)
	if not monuments.is_inside_tree(): add_child(monuments)
	monuments.build(mats, objects)
	if road_boards == null: road_boards = RoadBoards.new(mats); add_child(road_boards)
	road_boards.places = city.get("list", [])
	road_boards.build(objects.get("boards", []), str(m.get("country")))
	progress.emit("Lights and signs", 0.9)
	await get_tree().process_frame
	_build_lamps()
	if not got.get("minimap.png"):
		var img := await MapPainter.minimap(self)
		got["minimap.png"] = img
		if img and not package.path.begins_with("res://"): _saving.append(WorkerThreadPool.add_task(package.keep_picture.bind("minimap.png", img)))
	minimap = _texture(got["minimap.png"])
	_track_at = _track_place(at)
	mats.set_tracks(_texture(got.tracks), _track_at, minf(half, TRACK))
	_key = ""
	apply_lighting()
	visible = true
	return true

const GROUND: Array[String] = ["ground", "over", "rest", "verge"]
## The first time: the ground from the meshes, in bands from north to south, so that a big city does
## not have to fit into memory as a whole.
func _survey(tiles: Array, jobs: Array[Callable], title: String) -> void:
	map.begin_survey()
	var band := 2.0 * half if half <= 1000.0 else 320.0
	var at := 0                    # the next tile to read
	var z := -half
	while z < half:
		var end := minf(z + band, half)
		var last := at - 1
		for i in range(at, tiles.size()): if end >= half or tiles[i].min[2] <= end + 8.0: last = i
		var n := jobs.size()
		var from := at
		var work := func(i: int) -> void:
			if i < n: jobs[i].call()
			else: map.survey(from + i - n, package.bytes_from_thread(tiles[from + i - n].file))
		await _all(work, n + last + 1 - at, func() -> void: progress.emit(title, 0.6 * map.tiles_done() / maxi(1, tiles.size())))
		jobs = []
		at = last + 1
		var top := z
		var strip := (end - z) / _strips
		await _all(func(k: int) -> void: map.ground(top + k * strip, half if k == _strips - 1 and end >= half else top + (k + 1) * strip), _strips)
		await _all(func(k: int) -> void: map.verges(top + k * strip, half if k == _strips - 1 and end >= half else top + (k + 1) * strip), _strips)
		await _all(func(_k: int) -> void: map.release(end - 8.0), 1)
		z = end
func _keep_ground() -> void:
	var m := map
	var p := package
	var rest := m.pack("rest")      # the others are not touched any more
	var keep := func() -> void: p.keep_ground(func(part: String) -> PackedByteArray: return rest if part == "rest" else m.pack(part), GROUND)
	if OS.has_feature("threads"): _saving.append(WorkerThreadPool.add_task(keep))
	else: keep.call_deferred()

# ---------- meshes around the player ----------
const START := 260.0               # m around the player that have to be there before the game starts
var reach: float:                                  # m around the player that are there; 0: as in the settings
	get: return _reach if _reach > 0.0 else (450.0 if Settings.light else 900.0) * Settings.get_value("view") / 100.0
	set(v): _reach = v
var _reach := 0.0
## How far one sees through the dust of the gritty look, 1: as in the game. For films.
var clear_air := 1.0:
	set(v): if v != clear_air: clear_air = v; _key = ""; apply_lighting()
enum { AWAY, COMING, HERE }
var _boxes: Array[Rect2] = []      # x and z of every tile
var _state := PackedByteArray()
var _nodes := {}                   # tile -> [MeshInstance3D]
var _loads := {}                   # tile -> task
var _next := 0.0

func _far_to(i: int, at: Vector2) -> float:
	var b := _boxes[i]
	return Vector2(maxf(maxf(b.position.x - at.x, at.x - b.end.x), 0.0), maxf(maxf(b.position.y + at.y, -at.y - b.end.y), 0.0)).length()
func _show_tile(i: int) -> void:
	Prof.tiles += 1
	var parts := map.take_tile(i)
	var t: Dictionary = package.manifest.tiles[i]
	var list: Array[MeshInstance3D] = []
	for kind: String in parts:
		var mesh: ArrayMesh = parts[kind]
		for s in mesh.get_surface_count(): mesh.surface_set_material(s, mats.surface[mesh.surface_get_name(s)])
		var o := MeshInstance3D.new()
		o.mesh = mesh
		o.name = "%s_%d_%d" % [kind, t.i, t.j]
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == "flat" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if kind == "trees" and plants: o.visible = plants.visible
		if kind == "things": o.visible = _far_to(i, Vector2(focus.x, -focus.z)) < Settings.object_reach()
		_tiles.add_child(o); list.append(o)
		if kind == "things":
			# Its shadow comes from a second one, as the ink lines around the first would be drawn for every light.
			var q: MeshInstance3D = o.duplicate()
			q.name = "shade_%d_%d" % [t.i, t.j]; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tiles.add_child(q); list.append(q)
	_nodes[i] = list; _state[i] = HERE
## Brings the tiles around the view, nearest first, and lets go of the far ones. One comes in per frame.
func _stream(dt: float) -> void:
	if map == null or package == null: return
	for i: int in _loads:
		if not WorkerThreadPool.is_task_completed(_loads[i]): continue
		WorkerThreadPool.wait_for_task_completion(_loads[i]); _loads.erase(i)
		_show_tile(i)
		break
	_next -= dt
	if _next > 0.0 and not _loads.is_empty() or _next > 0.25: return
	if _next <= 0.0: _next = 0.25
	var at := Vector2(focus.x, -focus.z)
	var threads := OS.has_feature("threads")
	var most := maxi(1, OS.get_processor_count() / 2) if threads else 1
	var best: Array[Vector2] = []  # distance, tile
	for i: int in _nodes: _line_tile(i)
	for i in _boxes.size():
		if _state[i] == COMING: continue
		var d := _far_to(i, at)
		if _state[i] == HERE:
			if d < reach + 150.0: continue
			for o: MeshInstance3D in _nodes[i]: o.queue_free()
			_nodes.erase(i); _state[i] = AWAY
			map.drop_tile(i)
		elif d < reach: best.append(Vector2(d, i))
	if best.is_empty(): return
	best.sort()
	for q in best:
		if _loads.size() >= most: break
		var i := int(q.y)
		var file: String = package.manifest.tiles[i].file
		_state[i] = COMING
		if threads: _loads[i] = WorkerThreadPool.add_task(func() -> void: map.load_tile(i, package.bytes_from_thread(file)))
		else: map.load_tile(i, package.bytes_from_thread(file)); _show_tile(i); break
	_next = 0.25 if threads else 0.05
func tiles_here() -> int: return _nodes.size()
## Is the city drawn at (x, y)? Where there is no tile at all, nothing is missing.
func drawn(x: float, y: float) -> bool:
	for i in _boxes.size(): if _boxes[i].has_point(Vector2(x, -y)) and not _nodes.has(i): return false
	return true

# ---------- wheel tracks around the player ----------
const TRACK := 512.0               # m to each side
var _track_at := Vector2.ZERO
var _track_task := -1
var _track_new: Image
func _track_place(at: Vector2) -> Vector2: return Vector2.ZERO if half <= TRACK else (at / 64.0).round() * 64.0
func _tracks_at(at: Vector2) -> Image:
	var img := map.tracks(1024 if Settings.light else 2048, at.x, at.y, minf(half, TRACK))
	img.generate_mipmaps()
	return img
func _stream_tracks() -> void:
	if map == null or half <= TRACK: return
	if _track_task >= 0:
		if not WorkerThreadPool.is_task_completed(_track_task): return
		WorkerThreadPool.wait_for_task_completion(_track_task); _track_task = -1
		mats.set_tracks(_texture(_track_new), _track_at, TRACK); _track_new = null
	var at := Vector2(focus.x, -focus.z)
	if at.distance_to(_track_at) < TRACK * 0.45: return
	_track_at = _track_place(at)
	_track_task = WorkerThreadPool.add_task(func() -> void: _track_new = _tracks_at(_track_at))

## Masts and wires of trains and trams.
var overhead := {}
func _hang_wires(o: Dictionary) -> void:
	overhead = o
	if _steel == null:
		_steel = mats.wet(Materials.shader("mast", { "class_colour": mats.class_colour("pole") }))
		_wire = Materials.shader("wire", { "class_colour": mats.class_colour("pole") })
	for kind: String in ["solid", "wire"]:
		for m: ArrayMesh in o[kind]:
			var q := MeshInstance3D.new()
			q.mesh = m
			q.material_override = _steel if kind == "solid" else _wire
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "solid" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tiles.add_child(q)
	o.erase("solid"); o.erase("wire")
var _steel: ShaderMaterial
var _wire: ShaderMaterial
## Calls work(0) to work(n - 1) on all cores and waits for them, frame by frame.
func _all(work: Callable, n: int, tell := Callable()) -> void:
	if OS.has_feature("threads"):
		var id := WorkerThreadPool.add_group_task(work, n, -1, true, "map")
		while not WorkerThreadPool.is_group_task_completed(id):
			if tell: tell.call()
			await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(id)
		return
	var t0 := Time.get_ticks_msec()
	for i in n:
		work.call(i)
		if Time.get_ticks_msec() - t0 > FRAME_BUDGET:
			if tell: tell.call()
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
var _got_lock := Mutex.new()
var _saving: Array[int] = []
func _picture_job(to: Dictionary, n: String, inside: bool) -> void: _bring(to, n, package.picture(n, inside))
func _bring(to: Dictionary, key: String, v: Variant) -> void: _got_lock.lock(); to[key] = v; _got_lock.unlock()
static func _texture(img: Image) -> Texture2D: return ImageTexture.create_from_image(img) if img else null
## Waits for what the other threads are doing.
func _settle() -> void:
	if fronts: fronts.clear()
	if herbs: herbs.clear()
	for i: int in _loads: WorkerThreadPool.wait_for_task_completion(_loads[i])
	_loads.clear()
	if _track_task >= 0: WorkerThreadPool.wait_for_task_completion(_track_task); _track_task = -1
	for id in _saving: WorkerThreadPool.wait_for_task_completion(id)
	_saving.clear()
func _exit_tree() -> void: _settle()

func clear() -> void:
	_settle()
	if outskirts: outskirts.clear()
	for c in _tiles.get_children(): c.queue_free()
	_boxes.clear(); _state.clear(); _nodes.clear(); _next = 0.0
	if package: package.close()
	_broken.clear(); lights.setup(PackedFloat32Array(), false); beams.clear()
	festive.clear()
	for o: Node in [_lamp_pool, _lamp_halo, _neon_pool]: if o: o.queue_free()
	_lamp_pool = null; _lamp_halo = null; _neon_pool = null
	map = null; objects = {}; districts = {}; city = {}

func _pool(n: int, tint: Color, priority: int, lift: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = flat_quad()
	mm.instance_count = n
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	var mat := Materials.shader("glow", { "map": Materials.texture("glow_spot"), "tint": Vector3(tint.r, tint.g, tint.b), "lift": lift })
	mat.render_priority = priority
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o

## Painted light is amber by itself: how another colour is made of it.
func _lamp_tint(i: int) -> Color:
	var own := Era.now.lamps()
	if own.is_empty(): return Color.WHITE
	var c: Color = own[i % own.size()].srgb_to_linear()
	return Color(c.r, c.g / 0.68, c.b / 0.36)
func _build_lamps() -> void:
	_lamps = PackedFloat32Array(objects.get("lamps", []))
	@warning_ignore("integer_division")
	var n := _lamps.size() / 4
	if n:
		_lamp_pool = _pool(n, Color(0.46, 0.31, 0.15), 3, 0.05)
		_lamp_halo = _pool(n, Color(1.9, 1.45, 0.9), 6, 0.0)
		var twin := Era.now.generator().has("twin_lamps")      # their lanterns hang below the arms
		for i in n:
			var p := to_godot(_lamps[i * 4], _lamps[i * 4 + 1], _lamps[i * 4 + 2])
			var tall := _lamps[i * 4 + 3]
			_lamp_pool.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(3.6 * tall, 1, 3.6 * tall)), p + Vector3(0, 0.06, 0)))
			_lamp_halo.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.7, 1, 1.7)), p + Vector3(0, tall + (-0.3 if twin else 0.1), 0)))
			_lamp_pool.multimesh.set_instance_color(i, _lamp_tint(i))
			_lamp_halo.multimesh.set_instance_color(i, _lamp_tint(i))
	var neon: Array = objects.get("neon", [])
	@warning_ignore("integer_division")
	n = neon.size() / 4
	if n:
		_neon_pool = _pool(n, Color.WHITE, 3, 0.05)
		for i in n:
			_neon_pool.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(7, 1, 7)), to_godot(neon[i * 4], neon[i * 4 + 1], neon[i * 4 + 2] + 0.25)))
			_neon_pool.multimesh.set_instance_color(i, shops.light_of(neon[i * 4], neon[i * 4 + 1], mats.neon_colors[int(neon[i * 4 + 3]) % mats.neon_colors.size()], i))
	if shops: shops.pool = _neon_pool.multimesh if n else null

# ---------- clock, weather, light ----------
func set_hour(h: float) -> void:
	_tween = {}
	hour = system_hour() if real_time else fposmod(h, 24.0)
	apply_lighting()
## From the settings: how long a day takes, and whose clock it is.
func set_clock(minutes: int, real: bool) -> void:
	rate = 24.0 / (minutes * 60.0) if minutes > 0 else 0.0
	real_time = real
	if real: set_hour(0.0)
static func system_hour() -> float:
	var t := Time.get_time_dict_from_system()
	return t.hour + t.minute / 60.0 + t.second / 3600.0
## Time that went by on a bus or in a taxi.
func pass_time(hours: float) -> void:
	if real_time or Game.session: return
	if hour + hours >= 24.0: day += 1
	set_hour(hour + hours)
func animate_to(h: float, dur := 2.5, shortest := false) -> void:
	if real_time: return
	var d := fposmod(h - hour, 24.0)
	if shortest and d > 12.0: d -= 24.0
	if absf(d) > 1.0 / 120.0: _tween = { "from": hour, "d": d, "t": 0.0, "dur": dur }
## Degrees C outside: the year and the day where the city lies, and the weather. People dress for it.
var air_fixed := NAN                 # for tests and pictures
func air() -> float:
	if not is_nan(air_fixed): return air_fixed
	var a := absf(lat)
	var year := cos((doy - (201 if lat >= 0.0 else 18)) * TAU / 365.0)
	var dull := clampf(maxf(weather.rain * 2.0, maxf(maxf(weather.fog, weather.cloud), weather.snow * 2.0)), 0.0, 1.0)
	var t := 27.5 - 0.0072 * a * a + 0.195 * a * year + (5.0 - 3.5 * dull) * cos((hour - 15.0) * TAU / 24.0) - 3.0 * weather.rain
	return minf(t, 3.0 - 5.0 * maxf(weather.snow, weather.cover)) if weather.snow > 0.05 or weather.cover > 0.2 else t
func preset_hour(name: String) -> float: return Daylight.preset_hour(name, lat, doy)
## Runs the clock forward to the next of dawn, day, dusk and night.
func next_time() -> void:
	var best := 99.0
	for n in Daylight.PRESETS:
		var d := fposmod(preset_hour(n) - hour, 24.0)
		if d > 0.2: best = minf(best, d)
	animate_to(hour + best)

func set_xmas(on: bool) -> void: set_event("xmas" if on else "")
## A festival begins, another ends. The date is the caller's business.
func set_event(id: String) -> void:
	# Libraries from before know Christmas only.
	if ClassDB.class_has_method("PedBody", "set_feast"): ClassDB.class_call_static("PedBody", "set_feast", Seasons.number(id))
	else: PedBody.set_christmas(id == "xmas")
	var was := weather.xmas
	weather.event = id
	if weather.xmas:
		weather.rain = 0.0; weather.puddles = 0.0; weather.wet = 0.0
		weather.cover = maxf(0.9, weather.cover); weather.snow = maxf(weather.snow, 0.4)
		if weather.preset == "cycle": weather.state = "snow"; weather.left = 60.0
	elif was: weather.cover = 0.0; weather.snow = 0.0
	if weather.preset == "cycle" and not weather.xmas: weather.left = 0.0
	_key = ""

func step(dt: float) -> void:
	var was := hour
	if not _tween.is_empty():
		_tween.t = minf(1.0, _tween.t + dt / _tween.dur)
		var e: float = smoothstep(0.0, 1.0, _tween.t)
		hour = fposmod(_tween.from + _tween.d * e, 24.0)
		if _tween.t >= 1.0: _tween = {}
	else: hour = fposmod(hour + rate * dt, 24.0)
	if real_time:
		# Whatever happened in between, a pause of hours as well. An hour back is only the end of summer time.
		hour = system_hour()
		if was - hour > 1.5: day += 1
	elif was - hour > 12.0: day += 1
	elif hour - was > 12.0: day = maxi(1, day - 1)       # the clock was turned back
	clock = fmod(clock + dt, 3600.0)
	weather.step(dt, season_day(), smoothstep(0.0, 20.0, Daylight.sun_position(lat, hour, doy).y))
	apply_lighting()
	var rs := RenderingServer
	rs.global_shader_parameter_set("wx_wet", weather.wet)
	rs.global_shader_parameter_set("wx_rain", weather.rain)
	rs.global_shader_parameter_set("wx_puddle", mats.puddle_level(minf(weather.puddles, Weather.FULL)))
	rs.global_shader_parameter_set("wx_soak", weather.soak())
	rs.global_shader_parameter_set("wx_snow", weather.cover)
	rs.global_shader_parameter_set("wx_fall", weather.snow)
	rs.global_shader_parameter_set("wx_time", clock)
	if deco_style(): _street = lerpf(_street, focus.y, minf(1.0, dt)); rs.global_shader_parameter_set("wx_deco", _deco + Vector4(0, 0, 0, _street))
	_update_drops(dt)
	_mirror.visible = mirrors and not below and not semantic and not compat and (grit or weather.wet > 0.05)
	if _mirror.visible: (_mirror.material_override as ShaderMaterial).set_shader_parameter("strength", 1.0 if weather.wet > 0.05 else 0.7)
	if shops: shops.night = 0.0 if semantic or below else night; shops.step(dt, focus)
	works.visible = not semantic and not below
	monuments.visible = not below
	monuments.step(dt, weather.cover > 0.25)
	if beams.count: beams.step(dt, maxf(night, gloom), maxf(weather.fog, weather.rain)); beams.visible = beams.visible and not semantic and not below
	if outskirts: outskirts.visible = not semantic and not below; outskirts.step(Vector2(focus.x, -focus.z), INF if env.fog_density < 1.0 else env.fog_depth_end + 60.0)      # thin haze hides nothing, however far
	if road_boards: road_boards.step(dt, focus)
	if light: works.step(dt, night, Vector3(light.hemi_sky.r, light.hemi_sky.g, light.hemi_sky.b) * light.hemi_intensity * 0.3 + Vector3.ONE * light.sun_intensity * 0.22 + Vector3.ONE * 0.05)
	# Balconies, sills and satellite dishes belong to other walls than the painted ones.
	if fronts and map and Era.now.paint().is_empty(): fronts.step(dt, map, _nodes, func(i: int) -> float: return _far_to(i, Vector2(focus.x, -focus.z)))
	if herbs and map: herbs.step(dt, map, _nodes, func(i: int) -> float: return _far_to(i, Vector2(focus.x, -focus.z)))
	if festive.is_inside_tree(): festive.step(dt, self)
	if _lamp_pool: (_lamp_pool.material_override as ShaderMaterial).set_shader_parameter("strength", minf(1.0, night * 0.95 * (1.0 + 0.7 * weather.wet)))
	if _neon_pool: (_neon_pool.material_override as ShaderMaterial).set_shader_parameter("strength", minf(1.0, night * (0.34 if grit else 0.6) * (1.0 + 0.7 * weather.wet)))

## Nothing of the city is drawn while the player is below it or in a building.
var _veiled := {}
func veil(yes: bool) -> void:
	if yes != _veiled.is_empty(): return
	if yes:
		for o: Node3D in [_tiles, plants, shops, fronts, herbs, works, monuments, road_boards, outskirts, festive]: if o: _veiled[o] = o.visible; o.visible = false
	else:
		for o: Node3D in _veiled: if is_instance_valid(o): o.visible = _veiled[o]
		_veiled.clear()
## How bare the trees are whatever the setting says: in winter, at Christmas, and when it snows.
func winter() -> float:
	var d := float(season_day())
	return maxf(1.0 if weather.xmas else maxf(smoothstep(0.08, 0.35, weather.snow), smoothstep(0.5, 0.9, weather.cover)), maxf(1.0 - smoothstep(55.0, 70.0, d), smoothstep(328.0, 342.0, d)))
var inked := 0.0                   # how far the city has turned to ink, see Main._inks
## How far the city has the light and the black houses of Nocturne, whatever its own time is: for films, see Main._dusks.
var dusk := 0.0
var still := false                 # a picture for the story pages is being taken (Stills): dark, and with the plain surfaces of the ink look
const DUSK := "nocturne"
## Another hand that paints the city, on trial (developer mode, Tools > Paint): 0 none, 1 a plate in black and white, 2 gouache (Nocturne only).
func deco_style() -> int:
	if not Settings.get_value("dev") or still or semantic: return 0
	var s := ["city", "plate", "gouache"].find(Settings.get_value("deco_style"))
	return s if s < 2 or Era.now.paint() else 0
func apply_lighting() -> void:
	var w := weather
	var coat := Era.now.paint()
	# A plate of any other city has the light of Nocturne on the walls and windows that city has.
	var hand := deco_style()
	var much := 1.0 if hand else dusk
	var film: Era = Era.of(DUSK) if much > 0.0 and not coat and not semantic else null
	var on := much if film else 1.0 if coat else 0.0
	if film: coat = film.paint()
	var key := Era.now.id + (str(Settings.painted()) + str(on) + str(hand) if coat else "") + season + ("still" if still else "") + ("%.2f" % inked if inked > 0.0 else "") + "%s|%s|%d|%d|%.3f|%.3f|%.3f|%.3f|%.2f|%s|%s|%d|%s|%s" % [w.event, grit, roundi(hour * 240.0), doy, w.rain, w.fog, w.cloud, w.snow, w.cover, glow, semantic, Settings.get_value("shade"), below, under]
	if key == _key: return
	_key = key
	RenderingServer.global_shader_parameter_set("wx_inked", 1.0 if still else inked if not semantic else 0.0)
	var green: float = 1.0 if weather.event in ["", "xmas"] else Seasons.LIST[weather.event].get("bare", 1.0)
	if plants: plants.set_season(season_day(), winter(), weather.event not in ["", "xmas"] or season != "", green)
	if outskirts: outskirts.set_season(season_day(), winter(), season != "")
	var high := Daylight.sun_position(lat, hour, doy)
	if still: high.y = -14.0          # on those pages it is always night
	light = Daylight.at(high, w.rain, w.fog, w.snow, w.cover, grit, Era.now, w.cloud)
	if film: light.toward(Daylight.at(high, w.rain * 0.3, w.fog * 0.5, w.snow * 0.3, w.cover, grit, film, w.cloud * 0.3), on)      # rain does not wash the rust out of the sky
	if still: for i in 3: light.sky[i] *= 1.9      # under a sky that one can see
	var l := light
	gloom = lerpf(Era.now.number("gloom", 0.0), film.number("gloom", 0.0), on) if film else Era.now.number("gloom", 0.0)
	l.dark = maxf(l.dark, gloom)      # lamps burn at noon
	night = l.dark
	# The city fades into the red of the sky, not into haze.
	if inked > 0.0: l.fog = l.fog.lerp(Color(0.30, 0.026, 0.022) * lerpf(1.15, 1.0, night), inked)
	# A painted city is no mist either: what is far takes on the sky and stays darker than it.
	var far_off: float = Settings.get_value("paint_far") / 50.0 if coat else 1.0
	if coat and inked < 1.0: l.fog = l.fog.lerp(l.sky[2] * minf((0.10 if film else 0.30) * far_off, 1.0), (1.0 - inked) * on)
	if hand:
		# Above it nothing glows: black, and some grey or slate where the city ends.
		var wash := func(c: Color, k: float) -> Color: var g := (c.r * 0.3 + c.g * 0.59 + c.b * 0.11) * k; return Color(g, g, g) if hand == 1 else Color(g * 0.75, g * 0.72, g * 1.15)
		for i in 3: l.sky[i] = wash.call(l.sky[i], [0.35, 0.45, 0.60][i])
		l.fog = wash.call(l.fog, 0.35)
	lights.crisp = hand > 0
	sun.light_color = l.sun_color.linear_to_srgb()
	# Shade: less light from the sky and a little more from the sun, by day.
	var shade := lerpf(Settings.get_value("shade") / 100.0, 1.0, night)
	sun.light_energy = 0.0 if semantic else l.sun_intensity / PI * pow(shade, 0.6)
	# Compatibility adds a shadowed light after tone mapping, where it counts for more.
	if compat and sun.shadow_enabled: sun.light_energy *= 0.32
	sun.visible = sun.light_energy > 0.001
	sun.look_at_from_position(l.dir * 100.0, Vector3.ZERO, Vector3.UP if absf(l.dir.y) < 0.999 else Vector3.FORWARD)
	var rs := RenderingServer
	var k := l.hemi_intensity / PI / shade
	rs.global_shader_parameter_set("lx_sky", Vector3(l.hemi_sky.r, l.hemi_sky.g, l.hemi_sky.b) * k)
	rs.global_shader_parameter_set("lx_ground", Vector3(l.hemi_ground.r, l.hemi_ground.g, l.hemi_ground.b) * k)
	# What falls through the air is lit from everywhere: sky, ground, and the sun from one side.
	_air = (Vector3(l.hemi_sky.r, l.hemi_sky.g, l.hemi_sky.b) * 0.65 + Vector3(l.hemi_ground.r, l.hemi_ground.g, l.hemi_ground.b) * 0.35) * k + Vector3(l.sun_color.r, l.sun_color.g, l.sun_color.b) * l.sun_intensity / PI * 0.3
	rs.global_shader_parameter_set("lx_night", night)
	rs.global_shader_parameter_set("wx_grit", 1.0 if grit and not semantic else 0.0)
	rs.global_shader_parameter_set("lx_hour", 21.0 if still else hour)
	rs.global_shader_parameter_set("lx_semantic", 1.0 if semantic else 0.0)
	for i in 3: rs.global_shader_parameter_set(["wx_sky_z", "wx_sky_m", "wx_sky_h"][i], Vector3(l.sky[i].r, l.sky[i].g, l.sky[i].b))
	rs.global_shader_parameter_set("wx_glow", Vector3(1.0, 0.55, 0.25) * 0.24 * night)
	# Fog thickens the air from the full extent down to about 45 m; rain adds a little haze.
	var amt := 0.0 if semantic else minf(1.0, maxf(w.fog, maxf(w.rain * 0.3, w.snow * 0.45)))
	var far := exp(lerpf(log(half * 7.0), log(45.0), pow(amt, 0.7)))
	env.fog_enabled = not semantic
	# Where the city goes on but is not loaded, the air is a little thicker.
	var clear_at := half * 2.5
	if half > reach: clear_at = reach * 0.55; far = minf(far, reach * 0.98)
	env.fog_depth_begin = minf(clear_at, far * (0.35 - 0.3 * amt)) if amt > 0.0 else clear_at
	env.fog_depth_end = far
	env.fog_light_color = l.fog.linear_to_srgb()
	# Dust and smoke in the air, thin near the player.
	env.fog_density = 1.0
	var thin := clear_air * (lerpf(Era.now.number("air", 1.0), film.number("air", 1.0), on) if film else Era.now.number("air", 1.0))
	if grit and amt < 0.25: env.fog_depth_begin = 45.0 * thin; env.fog_depth_end = minf(far, 520.0 * thin); env.fog_density = lerpf(0.75, 1.0, amt * 4.0)
	if coat: env.fog_density = minf(1.0, env.fog_density * lerpf(1.0, 0.35 + 0.65 * far_off, on))
	env.background_color = Color.BLACK if semantic else l.fog.linear_to_srgb()
	if sky == null: sky = SkyDome.new(); add_child(sky)
	sky.off = semantic or below or under or not Settings.get_value("sky")
	env.fog_sun_scatter = sky.light(l, w, high, doy, hour, l.fog) if not semantic and not below else 0.0
	# The original multiplies by exposure / 0.6; the ACES curve here by 1.8.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if semantic else Environment.TONE_MAPPER_ACES
	if grit: l.exposure *= 1.0 - 0.32 * w.cover * (1.0 - night)
	env.tonemap_exposure = 1.0 if semantic else l.exposure / 0.6 / 1.8 * (1.18 - 0.18 * night if glow and not retro else 1.0)
	_paint(coat, on, film != null)
	env.glow_enabled = glow and not semantic and not retro
	env.glow_strength = 0.9
	env.ssao_enabled = contact and not semantic and not compat
	env.glow_intensity = 0.3 + 0.65 * night
	# A headlight mirrored in a wet road is hundreds of times brighter than white; uncapped, its bloom fills the picture.
	env.glow_hdr_luminance_cap = 1.8
	env.glow_hdr_threshold = 1.3 - 0.35 * night
	lights.set_air(0.0 if semantic or below else (0.16 if grit else 0.0) + 0.9 * maxf(w.fog, maxf(w.rain * 0.45, w.snow * 0.35)), grit)
	var lit := night > 0.15 and not semantic
	for o: Node3D in [_lamp_pool, _lamp_halo, _neon_pool]: if o: o.visible = lit
	if _lamp_pool and lights.full: _lamp_pool.visible = false      # painted light, where there is no real one
	if _lamp_pool: (_lamp_pool.material_override as ShaderMaterial).set_shader_parameter("crisp", hand > 0)
	if _lamp_halo: (_lamp_halo.material_override as ShaderMaterial).set_shader_parameter("strength", minf(1.0, night))
	# Without shadows the sun would shine through the street.
	if under and not sun.shadow_enabled: sun.visible = false
	if below and not semantic:
		# No sky down there: lamps, all day.
		sun.visible = false; env.fog_enabled = false; env.background_color = Color.BLACK
		env.tonemap_exposure = 1.0; env.glow_intensity = 0.5
		rs.global_shader_parameter_set("lx_sky", Vector3(1.9, 1.95, 1.75) if inside else Vector3(0.62, 0.55, 0.42)); rs.global_shader_parameter_set("lx_ground", Vector3(0.5, 0.52, 0.48) if inside else Vector3(0.16, 0.14, 0.12))
	rs.global_shader_parameter_set("lx_lamp", Vector3(0.62, 0.52, 0.36) * (0.7 + 0.3 * night) / maxf(0.2, env.tonemap_exposure))
	lighting_changed.emit()

## Colours of a painted city. They are what one sees, so the exposure of the hour is taken out again.
var gloom := 0.0                    # how dark it is at noon already
var _deco := Vector4.ZERO
var _street := 0.0                  # how high the street is where one plays: painted walls are lit from there
func _paint(coat: Dictionary, on: float, as_built: bool) -> void:
	var rs := RenderingServer
	if coat.is_empty() or semantic: rs.global_shader_parameter_set("wx_paint", Vector4.ZERO); rs.global_shader_parameter_set("wx_deco", Vector4.ZERO); return
	var even := 1.0 / maxf(0.2, env.tonemap_exposure)
	var bright: float = Settings.get_value("paint_brightness") / 100.0
	var full: float = Settings.get_value("paint_saturation") / 100.0
	var way := Vector2.from_angle(deg_to_rad(coat.get("way", 0.0)))
	rs.global_shader_parameter_set("wx_paint", Vector4(bright * coat.get("strength", 1.0) * even, full, (2.0 if still else 1.0) if as_built else -1.0 if still else 0.0, on))
	rs.global_shader_parameter_set("wx_paint_way", Vector4(way.x, way.y, coat.get("roofs", 0.3), coat.get("climb", 70.0)))
	var hand := deco_style()
	_deco = Vector4(hand, even * (0.25 + 7.5 * bright), full, 0)
	rs.global_shader_parameter_set("wx_deco", _deco + Vector4(0, 0, 0, _street))
	var tone := func(key: String, k: float) -> Vector3:
		var c := Color(coat[key]).srgb_to_linear()
		var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		return Vector3(maxf(0.0, lerpf(g, c.r, full)), maxf(0.0, lerpf(g, c.g, full)), maxf(0.0, lerpf(g, c.b, full))) * k * even
	var edge: Vector3 = tone.call("line", 0.06 + 0.94 * bright)
	if hand: edge = (Vector3(1.0, 0.99, 0.96) if hand == 1 else Vector3(1.0, 0.78, 0.46)) * (edge.x * 0.3 + edge.y * 0.59 + edge.z * 0.11) * (1.6 if hand == 1 else 1.1)
	rs.global_shader_parameter_set("wx_paint_line", edge)
	rs.global_shader_parameter_set("wx_paint_dark", tone.call("dark", 0.5 + 5.0 * bright))
	var c := Color(coat.pane).srgb_to_linear()
	rs.global_shader_parameter_set("wx_paint_pane", Vector3(c.r, c.g, c.b) * coat.get("glow", 1.0) * even * Settings.get_value("paint_windows") / 100.0)

## How far rain and snow have come, summed up frame by frame: with speed times clock every change of the
## speed would move all of them at once.
var _fell := Vector2.ZERO            # rain, snow
var _air := Vector3.ZERO
var _sparks: Array[MeshInstance3D] = []      # rain, snow
var _drift := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
func _update_drops(dt: float) -> void:
	var w := weather
	_rain.visible = w.rain > 0.01 and not below and not under and not semantic
	_snow.visible = w.snow > 0.01 and not below and not under and not semantic
	lights.drops = _rain.visible or _snow.visible
	for i in _sparks.size(): _sparks[i].visible = [_rain, _snow][i].visible and night > 0.15
	if not lights.drops: return
	var level := log(clampf(view_height * 1.25, 36, 150) / 36.0) / log(1.5)
	var pace := Vector2(8.0 + w.rain * 4.0, 1.0 + w.snow * 1.6)
	var blow: Array[Vector2] = [Vector2(1.5, 0.8), Vector2(0.6 + w.snow * 3.5, 0.3 + w.snow * 1.6)]
	_fell = Vector2(fmod(_fell.x + pace.x * dt, 20000.0), fmod(_fell.y + pace.y * dt, 20000.0))
	for i in 2: _drift[i] += blow[i] * dt
	# By day in the colour of the sky, a little brighter than what is behind; at night only as bright as the light there
	# is, and what comes from lamps and vehicles on top (drops_light.gdshaderinc).
	var c := Vector3(light.hemi_sky.r, light.hemi_sky.g, light.hemi_sky.b)
	var dark := smoothstep(0.45, 0.95, night)
	if _rain.visible: for m in _skins(0):
		for p: Array in [["center", focus], ["level", level], ["fell", _fell.x], ["drift", _drift[0]], ["speed", pace.x], ["glint", 5.0 if compat else 0.9], ["len", 0.7 + w.rain * 0.9], ["amount", w.rain], ["opacity", 0.28 + w.rain * 0.32],
			["tint", (c * minf(1.2, light.hemi_intensity * 0.62) + Vector3.ONE * 0.06).lerp(_air * 1.6, dark)]]: m.set_shader_parameter(p[0], p[1])
		lights.around(m, 12 if Settings.light else 32)
	if _snow.visible: for m in _skins(1):
		for p: Array in [["center", focus], ["level", level], ["fell", _fell.y], ["drift", _drift[1]], ["clock", clock], ["wind", blow[1]], ["amount", minf(1.0, 0.15 + w.snow)], ["glint", 1.6 if compat else 0.9],
			["opacity", 0.65 + 0.3 * w.snow], ["tint", (c * minf(1.3, 0.35 + light.hemi_intensity * 0.6) + Vector3.ONE * 0.25).lerp(_air, dark)]]: m.set_shader_parameter(p[0], p[1])
		lights.around(m, 12 if Settings.light else 32)
	for i in 2:
		var o: MeshInstance3D = [_rain, _snow][i]
		if not o.visible: continue
		for q: MeshInstance3D in [o] + _sparks.slice(i, i + 1): _pour(q, [w.rain, minf(1.0, 0.15 + w.snow)][i])
		# Where no lamp is, the second layer shows nothing.
		if _sparks and _sparks[i].visible: _sparks[i].visible = int((_sparks[i].material_override as ShaderMaterial).get_shader_parameter("lamp_n")) > 0
func _skins(i: int) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = [[_rain, _snow][i].material_override]
	if _sparks and _sparks[i].visible: out.append(_sparks[i].material_override)
	return out

# ---------- what the player changes ----------
func set_shadows(on: bool) -> void:
	sun.shadow_enabled = on
	lights.shadows = on
	_key = ""
	apply_lighting()
## Ink lines around things. The tiles near the view are drawn once more for them.
func set_outline(on: bool) -> void:
	Materials.set_outline(on)
	if plants: plants.set_outline()
	for i: int in _nodes: _line_tile(i)
## The ink look for what moves only: everything else stays as it is.
func set_moving_ink(on: bool) -> void:
	if on == pen.visible: return
	pen.visible = on
	RenderingServer.global_shader_parameter_set("wx_ink_moves", 1.0 if on else 0.0)
	mats.set_marking(on)
	for i: int in _nodes: _line_tile(i)
## Their thickness: 1 is the usual one.
func set_ink(k: float) -> void: RenderingServer.global_shader_parameter_set("lx_ink", k)
func _line_tile(i: int) -> void:
	var on := Materials.outline and _far_to(i, Vector2(focus.x, -focus.z)) < 140.0
	var near := _far_to(i, Vector2(focus.x, -focus.z)) < Settings.object_reach()
	for o: MeshInstance3D in _nodes[i]:
		if o.name.begins_with("shade"): o.visible = near
		if not o.name.begins_with("things"): continue
		o.visible = near
		var m := mats.over(on) if on or near else null
		if o.material_overlay != m: o.material_overlay = m
## DRAW DISTANCE, TRAFFIC AND THINGS, LEVEL OF DETAIL in the options.
func set_ranges() -> void:
	if plants: plants.set_ranges(reach)
	if herbs: herbs.set_ranges()
	for i: int in _nodes: _line_tile(i)
## The sign of a food stand that is gone lights nothing any more.
func neon_off(x: float, y: float) -> void:
	var neon: Array = objects.get("neon", [])
	for i in range(0, neon.size(), 4):
		if Vector2(neon[i] - x, neon[i + 1] - y).length() < 3.0 and _neon_pool and package: _neon_pool.multimesh.set_instance_transform(i / 4, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -500, 0)))
func trees_visible() -> bool: return plants.visible
func set_trees_visible(on: bool) -> void:
	plants.visible = on
	for i: int in _nodes: for o: MeshInstance3D in _nodes[i]: if o.name.begins_with("trees"): o.visible = on
func set_semantic(on: bool) -> void: semantic = on; apply_lighting()
func lamp_off(i: int) -> void:
	if i < 0 or not _lamp_pool: return
	_broken[i] = true
	lights.lamp_off(i)
	for o: MultiMeshInstance3D in [_lamp_pool, _lamp_halo]: o.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -500, 0)))

## Lamps that somebody switched off for a while.
func dim(list: Array, off: bool) -> void:
	for i: int in list:
		if _broken.has(i): continue
		lights.dim(i, off)
		for o: MultiMeshInstance3D in [_lamp_pool, _lamp_halo]: if o: o.multimesh.set_instance_color(i, Color.BLACK if off else _lamp_tint(i))

## Every frame, once the camera is where it belongs.
func follow(dt: float) -> void: _stream(dt); _stream_tracks()
func update_lights() -> void:
	lights.set_night(0.0 if semantic else night)
	lights.update(clock, focus)
## "full": all lamps and headlights are lights of the engine, "near": those next to the player.
func set_lights(mode: String) -> void:
	if _lamp_pool: for i in _lamp_pool.multimesh.instance_count: _lamp_pool.multimesh.set_instance_color(i, _lamp_tint(i))
	lights.painted = _lamp_pool.multimesh if _lamp_pool else null
	lights.setup(_lamps, mode == "full" and RenderingServer.get_current_rendering_method() == "forward_plus")
	if shops: shops.real = lights.full
	for i: int in _broken: lights.lamp_off(i)
	_key = ""
	apply_lighting()

func district_at(x: float, y: float) -> int:
	if districts.is_empty(): return -1
	var n := int(districts.n)
	var i := floori((x + districts.half) / districts.cs)
	var j := floori((y + districts.half) / districts.cs)
	return int(districts.grid[j * n + i]) if i >= 0 and j >= 0 and i < n and j < n else -1
## Names from the finest district outwards.
func district_names(id: int) -> Array[String]:
	var out: Array[String] = []
	while id >= 0 and out.size() < 8:
		var r: Dictionary = districts.regions[id]
		if out.is_empty() or out[-1] != r.name: out.append(r.name)
		id = int(r.parent)
	return out
