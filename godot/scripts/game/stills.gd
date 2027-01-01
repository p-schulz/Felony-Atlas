class_name Stills
extends Node
## Pictures of this city for the story pages (ComicPages), in place of the drawn places: where (spot), how the camera stands
## there (_stand) and the moment itself (take). Nobody is on them, no car and no marker. docs/deco-plan.md, stage 7.
##
## The camera stands so that the ground is where it is in the drawn picture: whoever is drawn into it stands on the street.

const SIZE := Vector2i(1600, 1000)
## fov: degrees up and down; eye: m above the ground.
const PLACES := { "street": { "fov": 50.0, "eye": 1.6 }, "dawn": { "fov": 50.0, "eye": 1.6 }, "booth": { "fov": 44.0, "eye": 1.45 }, "tower": { "fov": 56.0, "eye": 1.6 } }
const MAN := Vector2i(770, 1100)   # px, one of the people: 1.1 times as high as they are, their feet 0.033 above the edge
const TALL := 1.8                  # m, somebody in them
const HIGH := 28.0                 # m: less than that is no tower, and the drawn one is
const FAR := 150.0                 # m from the player: further away nothing is sure to be loaded

var kept := {}                     # place -> ImageTexture, or null: this city has none
var cast := {}                     # "who turn" -> ImageTexture, the 3D people who stand in the panels
var _lens := SubViewport.new()
var _cam := Camera3D.new()
var _table := SubViewport.new()
var _sheet := TextureRect.new()
var _paint := { }                  # for places, for people
var _lamps: Array[Light3D] = []
var _hold: TextureRect             # the last picture of the game, while the camera is elsewhere
var busy := false
var _of := ""                      # what the city was like for the kept ones

func _ready() -> void:
	_lens.size = SIZE; _table.size = SIZE
	_lens.gui_disable_input = true
	_table.disable_3d = true; _table.gui_disable_input = true
	for v: SubViewport in [_lens, _table]: v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cam.near = 0.1; _cam.far = 4000.0
	_sheet.size = SIZE; _sheet.texture = _lens.get_texture(); _sheet.material = ShaderMaterial.new(); _sheet.material.shader = load("res://shaders/still.gdshader")
	_paint = { "place": _sheet.material, "man": _sheet.material.duplicate() }
	_paint.man.set_shader_parameter("reach", 2.2); _paint.man.set_shader_parameter("tones", 9.0); _paint.man.set_shader_parameter("lift", 0.0)          # a face is small
	add_child(_table); _table.add_child(_lens); _table.add_child(_sheet); _lens.add_child(_cam)

static func wanted() -> bool:
	return Settings.get_value("backdrops") == "city" and Game.running and not Game.world.semantic and not Game.below.on() and DisplayServer.get_name() != "headless"
func of(place: String) -> Texture2D: return kept.get(place)
## Always at night, whatever the clock says; but snow is snow, and another city another city.
static func light_now() -> String: return "%d %s" % [int(Game.world.weather.cover > 0.3), Game.world.package.manifest.title]
func missing(places: Array) -> Array:
	var l := light_now()
	if l != _of: kept.clear(); _of = l
	var out := []
	for p: String in places: if PLACES.has(p) and not kept.has(p) and p not in out: out.append(p)
	return out

## The key of somebody in the panels: who, and which way they turn. The player looks as they look today.
static func key(who: String, turn: float) -> String:
	return "%s %.1f" % [who, turn] + (" %x %s" % [Game.player.ped.shirt_hex, Game.places.hair] if who == "self" and Game.player else "")
func person(who: String, turn: float) -> Texture2D: return cast.get(key(who, turn))
static func able() -> bool: return Game.running and not Game.world.semantic and DisplayServer.get_name() != "headless"

## One picture for each of these places, and for each of these people ([who, turn]). The screen holds its last picture
## meanwhile, a few frames.
func take(places: Array, people := []) -> void:
	if busy: return
	var list := missing(places)
	if cast.size() > 30: cast.clear()
	people = people.filter(func(q: Array) -> bool: return not cast.has(key(q[0], q[1])))
	var shots := {}
	for p: String in list:
		var s := spot(p)
		if s.is_empty(): kept[p] = null
		else: shots[p] = s
	if shots.is_empty() and people.is_empty(): return
	busy = true
	var g: Node = Game.main
	var w := Game.world
	var root := get_viewport()
	_lens.world_3d = root.find_world_3d()
	_hold = TextureRect.new(); _hold.set_anchors_preset(Control.PRESET_FULL_RECT); _hold.texture = ImageTexture.create_from_image(root.get_texture().get_image())
	_hold.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui: Node = g.get_node("Ui")
	ui.add_child(_hold); ui.move_child(_hold, g.pages.get_index())
	var was_3d := root.disable_3d
	var was := [w.focus, w.view_height, w.dusk, w.inked, w.pen.visible]
	root.disable_3d = true
	# The game waits, or it would put its markers back and the city around the player.
	var ran := [g.is_processing(), g.is_physics_processing()]
	g.set_process(false); g.set_physics_process(false)
	var away := _clear(g)
	RenderingServer.global_shader_parameter_set("lx_peek", Vector4.ZERO)
	w.sky.set_process(false); w.sky.visible = true      # it would only look whether the player sees it
	w.dusk = 1.0; w.inked = 0.0; w.pen.visible = false; w.still = true; w.apply_lighting()
	for p: String in shots:
		var s: Dictionary = shots[p]
		_cam.transform = s.at; _cam.fov = s.fov
		var at: Vector3 = s.at.origin
		w.focus = at - s.at.basis.z * 26.0; w.view_height = 26.0
		if w.plants: w.plants.show_player(at, false)
		if w.fronts: w.fronts.show_player(at, false)
		w.follow(0.0); w.update_lights(); w.lights.show_vehicles(PackedFloat32Array())
		_cam.make_current()
		_lens.render_target_update_mode = SubViewport.UPDATE_ONCE; _table.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := _table.get_texture().get_image()
		kept[p] = ImageTexture.create_from_image(img) if img else null
	await _people(people)
	for n: Node3D in away: if is_instance_valid(n): n.visible = true
	w.sky.set_process(true)
	w.focus = was[0]; w.view_height = was[1]; w.dusk = was[2]; w.inked = was[3]; w.pen.visible = was[4]
	w.still = false; w.apply_lighting(); w.follow(0.0); w.update_lights()
	root.disable_3d = was_3d
	g.set_process(ran[0]); g.set_physics_process(ran[1])
	_hold.queue_free(); _hold = null; busy = false
## The 3D people one by one, cut out, in a light of their own: high above the city, where nothing else is.
func _people(list: Array) -> void:
	if list.is_empty(): return
	var w := Game.world
	var view: TrafficView = Game.main.view
	var p := Game.player
	var at := Vector3(p.x, p.y, p.h + 500.0)
	var eye := World.to_godot(at.x, at.y - 9.0, at.z + 1.5)
	var sun := w.sun.visible
	w.sun.visible = false; w.sky.visible = false; view.visible = true
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR; air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; air.ambient_light_color = Color("7c78b4"); air.ambient_light_energy = 0.38
	_cam.environment = air; _lens.transparent_bg = true; _lens.size = MAN; _table.size = MAN; _table.transparent_bg = true; _sheet.size = MAN; _sheet.material = _paint.man
	# Warm from the left in front, red from behind.
	for q: Array in [[Vector3(-3.2, -4.2, 3.2), "ffe2b8", 1.9], [Vector3(2.6, 2.6, 2.8), "ff4a30", 3.0]]:
		var l := OmniLight3D.new()
		l.omni_range = 14.0; l.light_color = Color(q[1]); l.light_energy = q[2]; l.omni_attenuation = 0.6
		add_child(l); l.global_position = World.to_godot(at.x + q[0].x, at.y + q[0].y, at.z + q[0].z); _lamps.append(l)
	var near := 1.0
	var tall := TALL * MAN.y / 1000.0
	_cam.transform = Transform3D(Basis.looking_at(Vector3.FORWARD), eye)
	_cam.set_frustum(tall * near / 9.0, Vector2(0.0, (tall * 0.5 - TALL * 0.033 - 1.5) * near / 9.0), near, 40.0)
	_cam.make_current()
	var none: Array[CarBody] = []
	for q: Array in list:
		var o := _body(q[0])
		o.place(at.x, at.y, at.z, -PI / 2.0 + q[1])
		var one: Array[PedBody] = [o]
		view.set_eye(eye, 0.0); view.set_frustum(_cam, Vector3.ZERO); view.view.set_look(0.0, 0.0, false); view.view.set_rain(0.0)
		view.view.update(null, 1.0, CarSet.new(), none, one); view.hide_empty()
		_lens.render_target_update_mode = SubViewport.UPDATE_ONCE; _table.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := _table.get_texture().get_image()
		if img: cast[key(q[0], q[1])] = ImageTexture.create_from_image(img)
	for l in _lamps: l.queue_free()
	_lamps.clear(); view.visible = false; w.sun.visible = sun
	_cam.projection = Camera3D.PROJECTION_PERSPECTIVE; _cam.near = 0.1; _cam.far = 4000.0; _cam.environment = null
	_lens.transparent_bg = false; _table.transparent_bg = false; _lens.size = SIZE; _table.size = SIZE; _sheet.size = SIZE; _sheet.material = _paint.place
static func _body(who: String) -> PedBody:
	var o := PedBody.new()
	o.size = 1.0; o.scale = 1.0; o.state = 1
	if who == "self": o.id = -1; o.shirt_hex = Game.player.ped.shirt_hex; return o
	# The pages call them by their face, the story by what they are to the player: dex is the runner.
	var all: Dictionary = Story.data.characters
	if not all.has(who): for k: String in all: if all[k].get("looks", {}).get("face", "") == who: who = k; break
	var b := Cast.body_of(who)
	o.id = int(b[0]); o.shirt_hex = ("0x" + str(b[1])).hex_to_int()
	return o
## Everybody out of the picture: all that is not the city itself, but not the phone booth.
func _clear(g: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in g.get_children():
		if n == Game.world or n is Camera3D or not n is Node3D or not n.visible: continue
		if n == Game.fx: for c in n.get_children(): if c is Node3D and c.visible and c != Game.fx.booth: out.append(c)
		if n != Game.fx: out.append(n)
	if Game.fx.booth.halo.visible: out.append(Game.fx.booth.halo)
	for n: Node3D in get_tree().get_nodes_in_group("tags"): if n.visible: out.append(n)
	for n in out: n.visible = false
	return out

# ---------- where ----------
## { at: Transform3D, fov } or nothing.
static func spot(place: String) -> Dictionary:
	match place:
		"street", "dawn": return _street(place)
		"booth": return _booth()
		"tower": return _tower()
	return {}
## The camera for somebody at `who` (ground, in metres of the map) seen in direction u, as large and as far down as the drawn
## picture has them.
static func _stand(place: String, who: Vector3, u: Vector2, far := 0.0) -> Dictionary:
	var how: Dictionary = PLACES[place]
	var g: Array = ComicPages.GROUND[place]
	var t := tan(deg_to_rad(how.fov) / 2.0)
	var d: float = far if far > 0.0 else TALL * Game.size / (g[2] / 1000.0 * 2.0 * t)
	var horizon: float = g[1] - g[2] * how.eye / TALL
	var side: float = (g[0] - 800.0) / 1000.0 * 2.0 * t * d            # they stand right of the middle
	var v := Vector2(u.y, -u.x)
	var eye := Vector3(who.x - u.x * d - v.x * side, who.y - u.y * d - v.y * side, who.z + how.eye * Game.size)
	var up := atan((horizon - 500.0) / 500.0 * t)
	return { "at": Transform3D(Basis.looking_at(Vector3(u.x * cos(up), sin(up), -u.y * cos(up))), World.to_godot(eye.x, eye.y, eye.z)), "eye": eye, "fov": how.fov, "far": d }
## Is the camera in the open, and nothing between it and them?
static func _free(s: Dictionary, who: Vector3, room := 1.6) -> bool:
	var e: Vector3 = s.eye
	var h := Game.map.height(e.x, e.y, who.z, 1.5)
	if is_nan(h) or absf(h - who.z) > 0.8 or Cinema.roof(e.x, e.y) > h + 2.5: return false
	for i in 8: if Game.map.blocked(e.x + cos(i * TAU / 8) * room, e.y + sin(i * TAU / 8) * room, h): return false
	if not Game.boxes_near(e.x, e.y, 6.0, null).filter(func(c: CarBody) -> bool: return c.solid_only and c != Game.jobs.booth_box and c.distance_to_point(e.x, e.y) < 1.5).is_empty(): return false
	return Cinema.clear(e, who + Vector3(0, 0, 1.2))
## How much foliage is in the way, and infinitely much if a trunk is right in front of the camera.
static func _trees(eye: Vector3, u: Vector2, far: float) -> float:
	var n := 0.0
	if not Game.world.plants: return n
	for i in range(1, int(far / 3.0)):
		if not Game.world.plants.tree_at(eye.x + u.x * i * 3.0, eye.y + u.y * i * 3.0, 1.5 + i * 0.5).is_empty(): n += INF if i < 4 else 0.3
	return n
## Which way one has to look to see walls in the light (paint.gdshaderinc): 1 straight at them.
static func _lit(u: Vector2) -> float: return -u.dot(Vector2.from_angle(-deg_to_rad(Era.of(World.DUSK).paint().get("way", 0.0))))
## Along a street with houses on both sides and a long view.
static func _street(place: String) -> Dictionary:
	var m := Game.map
	var me := Vector2(Game.player.x, Game.player.y)
	var l := Game.jobs.lanes().filter(func(q: Dictionary) -> bool: return Vector2(q.x, q.y).distance_to(me) < FAR and not m.covered(q.x, q.y, q.h))
	# Signs and posts next to somebody's head.
	var posts := PackedVector2Array()
	for o: Dictionary in m.props(): var at := Vector2(o.x, o.y); if at.distance_to(me) < FAR + 20.0: posts.append(at)
	var best := {}
	var score := 0.9
	for i in range(0, l.size(), maxi(1, l.size() / 160)):
		var q: Dictionary = l[i]
		for turn: float in [0.0, PI]:
			var u := Vector2.from_angle(q.yaw + turn)
			var who := Vector3(q.x, q.y, q.h)
			var s := _stand(place, who, u)
			if not _free(s, who): continue
			var v := Vector2(-u.y, u.x)
			var rows := [0.0, 0.0]
			for d: float in [8.0, 20.0, 34.0, 50.0]: for w in 2:
				var tall := 0.0
				for o: float in [9.0, 14.0, 19.0]: var at := Vector2(q.x, q.y) + u * d + v * o * (1 - 2 * w); tall = maxf(tall, Cinema.roof(at.x, at.y) - q.h)
				rows[w] += clampf(tall / 15.0, 0.0, 1.3) / 4.0
			var k := minf(rows[0], rows[1]) * 2.0 + Cinema.open_part(s.eye, s.eye + Vector3(u.x, u.y, 0.03) * 120.0) - _trees(s.eye, u, 15.0)
			if k <= score: continue
			for o in posts:
				var d := o - Vector2(s.eye.x, s.eye.y)
				if d.dot(u) > 0.5 and d.dot(u) < 14.0 and absf(d.dot(v)) < 5.5: k -= 0.15
			if k > score: score = k; best = s
	return best
static func _booth() -> Dictionary:
	var j := Game.jobs
	if j.state == "none" or Vector2(Game.player.x, Game.player.y).distance_to(j.booth_at) > FAR: return {}
	var who := Vector3(j.booth_at.x, j.booth_at.y, j.booth_h)
	var want := (j.booth_at - j.booth_front).angle()
	var best := {}
	var score := -INF
	for i in 24:
		var a := want + i * TAU / 24.0
		var u := Vector2.from_angle(a)
		var s := _stand("booth", who + Vector3(u.x, u.y, 0.0) * 0.9, u)
		if not _free(s, who - Vector3(u.x, u.y, 0.0) * 0.8): continue
		# Houses behind it, but not right behind it.
		var k := Cinema.open_part(who + Vector3(u.x, u.y, 1.0) * 1.0 + Vector3(0, 0, 1.0), who + Vector3(u.x * 40.0, u.y * 40.0, 2.0)) - absf(angle_difference(a, want)) * 0.3
		if k > score: score = k; best = s
	return best
## The tallest house, whole, from its foot to its roof.
static func _tower() -> Dictionary:
	var me := Vector3(Game.player.x, Game.player.y, Game.player.h)
	var best := {}
	var score := 0.0
	var tops: Array[Vector3] = []
	for i in 40: for r: float in [30.0, 50.0, 75.0, 100.0, 125.0]:
		var q := Vector2(me.x, me.y) + Vector2.from_angle(i * TAU / 40.0) * r
		var h := Cinema.roof(q.x, q.y)
		if h > me.z + HIGH: tops.append(Vector3(q.x, q.y, h))
	tops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var t := tan(deg_to_rad(PLACES.tower.fov) / 2.0)
	for top: Vector3 in tops.slice(0, 14):
		var high := top.z - me.z
		for i in 24:
			var u := Vector2.from_angle(i * TAU / 24.0)
			# As far away as it takes to have the roof a little below the edge of the picture.
			for f: float in [1.35, 1.6, 1.9]:
				var eye := Vector2(top.x, top.y) - u * (high * f + 6.0)
				var g := Game.map.height(eye.x, eye.y, me.z, 3.0)
				if is_nan(g) or Vector2(me.x, me.y).distance_to(eye) > FAR: continue
				var far: float = TALL * Game.size / (0.26 * 2.0 * t)
				var who := Vector3(eye.x, eye.y, g) + Vector3(u.x, u.y, 0.0) * far + Vector3(-u.y, u.x, 0.0) * 0.26 * 2.0 * t * far
				var s := _stand("tower", who, u)
				if not _free(s, who): continue
				var k := Cinema.open_part(s.eye, top + Vector3(0, 0, 0.5)) * 2.0 + high / 40.0 - absf(f - 1.6) * 0.4 - _trees(s.eye, u, high * f) + 0.5 * _lit(u)
				if k > score: score = k; best = s
	return best if score > 1.5 else {}
