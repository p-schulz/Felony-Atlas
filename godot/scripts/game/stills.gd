class_name Stills
extends Node
## Pictures of this city for the story pages (ComicPages), in place of the drawn places: where (spot), how the camera stands
## there (_stand) and the moment itself (take). Nobody is on them, no marker, and no car but the one
## that the place is about (lights). docs/deco-plan.md, stage 7.
##
## The camera stands so that the ground is where it is in the drawn picture: whoever is drawn into it stands on the street.

const SIZE := Vector2i(1600, 1000)
## fov: degrees up and down; eye: m above the ground.
const PLACES := { "street": { "fov": 50.0, "eye": 1.6 }, "dawn": { "fov": 50.0, "eye": 1.6 }, "booth": { "fov": 44.0, "eye": 1.45 }, "tower": { "fov": 56.0, "eye": 1.6 },
	"alley": { "fov": 58.0, "eye": 1.6 }, "bridge": { "fov": 50.0, "eye": 1.6 }, "houses": { "fov": 52.0, "eye": 1.6 }, "roof": { "fov": 50.0, "eye": 1.6 }, "lights": { "fov": 50.0, "eye": 1.5 }, "tunnel": { "fov": 56.0, "eye": 1.6 } }
const MAN := Vector2i(770, 1100)   # px, one of the people: 1.1 times as high as they are, their feet 0.033 above the edge
const TALL := 1.8                  # m, somebody in them
const HIGH := 28.0                 # m: less than that is no tower, and the drawn one is
const FAR := 150.0                 # m from the player: further away nothing is sure to be loaded

var kept := {}                     # place -> ImageTexture
var _none := {}                    # place -> where the player was when nothing like it was near
const AGAIN := 70.0                # m from there, and it is looked for again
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
	if l != _of: kept.clear(); _none.clear(); _of = l
	var out := []
	for p: String in places: if PLACES.has(p) and not kept.has(p) and p not in out and _me().distance_to(_none.get(p, Vector2(INF, INF))) > AGAIN: out.append(p)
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
		if s.is_empty(): _none[p] = _me()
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
		_dress(p, s)
		_lens.render_target_update_mode = SubViewport.UPDATE_ONCE; _table.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := _table.get_texture().get_image()
		if img: kept[p] = ImageTexture.create_from_image(img)
		_undress()
	await _people(people)
	for n: Node3D in away: if is_instance_valid(n): n.visible = true
	w.sky.set_process(true)
	w.focus = was[0]; w.view_height = was[1]; w.dusk = was[2]; w.inked = was[3]; w.pen.visible = was[4]
	w.still = false; w.apply_lighting(); w.follow(0.0); w.update_lights()
	root.disable_3d = was_3d
	g.set_process(ran[0]); g.set_physics_process(ran[1])
	_hold.queue_free(); _hold = null; busy = false
## What a place gets for its picture and the city does not have: the phone booth shines, a car stands in the way.
var _props: Array[Node3D] = []
func _dress(place: String, s: Dictionary) -> void:
	var u: Vector3 = -s.at.basis.z
	match place:
		"booth":
			var o := Game.fx.booth
			var glow := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.84, 2.12, 0.84); glow.mesh = b; glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m := StandardMaterial3D.new()          # its far walls: the telephone hangs before them
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.disable_fog = true; m.albedo_color = Color("d9a75c"); m.cull_mode = BaseMaterial3D.CULL_FRONT
			glow.material_override = m
			o.add_child(glow); glow.position.y = 1.18; _props.append(glow)
			_lamp(o.global_position + Vector3(0, 1.5, 0), "ffc070", 2.2, 9.0)
			_lamp(o.global_position - Vector3(u.x, 0, u.z) * 1.5 + Vector3(0, 1.2, 0), "ffc070", 1.2, 6.0)
		"alley": _lamp(s.at.origin + Vector3(u.x, 0, u.z) * 9.0 + Vector3(0, 3.2, 0), "ffd08a", 4.0, 15.0)
		"tunnel":
			# Nearly every lamp is out. The lighting of the world puts that right when the last picture is taken.
			RenderingServer.global_shader_parameter_set("lx_lamp", Vector3(0.34, 0.2, 0.13) / maxf(0.2, Game.world.env.tonemap_exposure))
			for d: float in [11.0, 34.0]: _lamp(s.at.origin + Vector3(u.x, 0, u.z) * d + Vector3(0, 2.0, 0), "ff9a48", 1.0, 13.0)
		"lights":
			var all: Array[CarBody] = [Game.new_car("car", s.car.x, s.car.y, s.car.z, s.yaw, 0x17161c, 77001)]
			var none: Array[PedBody] = []
			var view: TrafficView = Game.main.view
			view.visible = true
			view.set_eye(s.at.origin, 0.0); view.set_frustum(_cam, Vector3.ZERO); view.view.set_look(1.0, 0.0, false); view.set_night(1.0)
			view.view.set_cull(0.0, 0.0, 0.0); view.view.update(null, 1.0, CarSet.new(), all, none); view.hide_empty()
			# Full beam: two lamps, what one sees of them, and the road before them.
			var c := all[0]
			var front := World.to_godot(s.car.x, s.car.y, s.car.z) - Vector3(u.x, 0, u.z).normalized() * (c.L / 2.0 + 0.12) + Vector3(0, 0.72 * Game.size, 0)
			for side: float in [-1.0, 1.0]:
				var at: Vector3 = front + s.at.basis.x * side * c.W * 0.37
				var l := SpotLight3D.new()
				l.light_color = Color("fff0c8"); l.light_energy = 9.0; l.spot_range = 18.0; l.spot_angle = 34.0
				add_child(l); l.look_at_from_position(at + Vector3(0, 0.25, 0), at - Vector3(u.x, 0.2, u.z) * 6.0 + s.at.basis.x * side * 1.2); _props.append(l)
				for q: Array in [[2.4, 0.5], [0.6, 1.0]]:
					var o := MeshInstance3D.new()
					var quad := QuadMesh.new()
					quad.size = Vector2.ONE * q[0]; o.mesh = quad; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var m := StandardMaterial3D.new()
					m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.disable_fog = true
					m.no_depth_test = true; m.albedo_texture = _halo(); m.albedo_color = Color(1.0, 0.9, 0.66) * q[1]
					o.material_override = m; add_child(o); o.global_transform = Transform3D(s.at.basis, at); _props.append(o)
static var _round: GradientTexture2D
static func _halo() -> Texture2D:
	if not _round:
		_round = GradientTexture2D.new(); _round.fill = GradientTexture2D.FILL_RADIAL; _round.fill_from = Vector2(0.5, 0.5); _round.fill_to = Vector2(1.0, 0.5)
		_round.gradient = Gradient.new(); _round.gradient.offsets = [0.0, 0.25, 1.0]; _round.gradient.colors = [Color.WHITE, Color(0.4, 0.4, 0.4), Color.BLACK]
	return _round
func _undress() -> void:
	for o in _props: o.queue_free()
	_props.clear(); Game.main.view.visible = false; Game.main.view.set_night(Game.world.night)
func _lamp(at: Vector3, tint: String, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(tint); l.light_energy = energy; l.omni_range = reach; l.omni_attenuation = 1.3
	add_child(l); l.global_position = at; _props.append(l)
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
		view.view.set_cull(0.0, 0.0, 0.0); view.view.update(null, 1.0, CarSet.new(), none, one); view.hide_empty()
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
		"alley": return _alley()
		"bridge": return _bridge()
		"houses": return _houses()
		"roof": return _roof()
		"lights": return _lights()
		"tunnel": return _tunnel()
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
## Is the city there, all that the camera sees of it from near?
static func _drawn(s: Dictionary) -> bool:
	var u := Vector2(-s.at.basis.z.x, s.at.basis.z.z).normalized()
	for q: Array in [[0.0, 0.0], [25.0, 0.0], [60.0, 0.45], [60.0, 0.0], [60.0, -0.45], [110.0, 0.0]]:
		var w: Vector2 = Vector2(s.eye.x, s.eye.y) + u.rotated(q[1]) * q[0]
		if not Game.world.drawn(w.x, w.y): return false
	return true
## Is the camera in the open, and nothing between it and them?
static func _free(s: Dictionary, who: Vector3, room := 1.6) -> bool:
	var e: Vector3 = s.eye
	if not _drawn(s): return false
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
## Houses on both sides of a street, 0 to 1.3 each.
static func _rows(q: Vector3, u: Vector2) -> Vector2:
	var out := Vector2.ZERO
	var v := Vector2(-u.y, u.x)
	for d: float in [8.0, 20.0, 34.0, 50.0]: for w in 2:
		var tall := 0.0
		for o: float in [9.0, 14.0, 19.0]: var at := Vector2(q.x, q.y) + u * d + v * o * (1 - 2 * w); tall = maxf(tall, Cinema.roof(at.x, at.y) - q.z)
		out[w] += clampf(tall / 15.0, 0.0, 1.3) / 4.0
	return out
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
			var rows := _rows(who, u)
			var k := minf(rows.x, rows.y) * 2.0 + Cinema.open_part(s.eye, s.eye + Vector3(u.x, u.y, 0.03) * 120.0) - _trees(s.eye, u, 15.0)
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
		# Square on, or one of its posts is in front of whoever stands in it.
		k -= absf(wrapf(a - want, -PI / 4.0, PI / 4.0)) * 4.0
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
static func _me() -> Vector2: return Vector2(Game.player.x, Game.player.y)
## Lanes near by, no more than `most`.
static func _near(most: int) -> Array:
	var me := _me()
	var l := Game.jobs.lanes().filter(func(q: Dictionary) -> bool: return Vector2(q.x, q.y).distance_to(me) < FAR and not Game.map.covered(q.x, q.y, q.h))
	return range(0, l.size(), maxi(1, l.size() / most)).map(func(i: int) -> Dictionary: return l[i])
static func near_wall(c: Vector2, h: float) -> bool:
	for a in 8: if Cinema.roof(c.x + cos(a * TAU / 8) * 5.0, c.y + sin(a * TAU / 8) * 5.0) > h + 7.0: return true
	return false
## Narrow, high, and one can see through to the other end.
static func _alley() -> Dictionary:
	var m := Game.map
	var me := _me()
	var best := {}
	var score := 2.2
	for i in range(-22, 23): for j in range(-22, 23):
		var c := me + Vector2(i, j) * 5.0
		var h := m.height(c.x, c.y, Game.player.h, 4.0)
		if is_nan(h) or Cinema.roof(c.x, c.y) > h + 2.0: continue
		if not near_wall(c, h): continue
		var lane := Game.jobs.near_lane(c.x, c.y, 60.0)          # on the ground, not on a roof between others
		if lane.is_empty() or absf(lane.h - h) > 3.0: continue
		for a in 8:
			var u := Vector2.from_angle(a * PI / 8.0)
			var v := Vector2(-u.y, u.x)
			var gap := [9.0, 9.0]
			for side in 2: for d: float in [2.0, 3.0, 4.0, 5.5, 7.0]:
				var w := c + v * d * (1 - 2 * side)
				if Cinema.roof(w.x, w.y) > h + 7.0: gap[side] = d; break
			if gap[0] + gap[1] > 11.0: continue
			# In the middle of it, and both walls for a while.
			var mid: Vector2 = c + v * (gap[0] - gap[1]) / 2.0
			var walls := 0.0
			for d: float in [5.0, 10.0, 16.0, 22.0]: for side in 2:
				var w: Vector2 = mid + u * d + v * ((gap[0] + gap[1]) / 2.0 + 1.5) * (1 - 2 * side)
				if Cinema.roof(w.x, w.y) > h + 7.0: walls += 0.25
			if walls < 1.25: continue
			for way: float in [1.0, -1.0]:
				var q := mid if way > 0.0 else mid + u * 22.0
				var g := m.height(q.x, q.y, h, 1.5)
				if is_nan(g): continue
				var s := _stand("alley", Vector3(q.x, q.y, g), u * way)
				if not _free(s, Vector3(q.x, q.y, g), 0.9): continue
				var k: float = walls + Cinema.open_part(s.eye, s.eye + Vector3(u.x * way, u.y * way, 0.02) * 60.0) * 1.2 - (gap[0] + gap[1]) * 0.06 - _trees(s.eye, u * way, 15.0)
				if k > score: score = k; best = s
	return best
## A bridge from the side, from the bank or from the street it crosses.
static func _bridge() -> Dictionary:
	var m := Game.map
	var best := {}
	var score := 0.55
	for q: Dictionary in _near(500):
		# In the air there, and a little further on both sides: not the ramp.
		var along := Vector2.from_angle(q.yaw)
		var air := true
		for d: float in [0.0, -6.0, 6.0]:
			var w := Vector2(q.x, q.y) + along * d
			var under := m.height(w.x, w.y, q.h - 3.0, 0.3)
			if not m.wet(w.x, w.y) and (is_nan(under) or q.h - under < 3.5): air = false
			# A dam slopes down beside the road, under a bridge nothing does.
			for o: float in [-9.0, 9.0]:
				var beside := w + along.orthogonal() * o
				var g := m.height(beside.x, beside.y, q.h - 0.8, 0.3)
				if not m.wet(beside.x, beside.y) and (is_nan(g) or q.h - g < 3.0): air = false
		if not air: continue
		# It crosses something: water, tracks or another road.
		if not m.wet(q.x, q.y) and not m.near_rail(q.x, q.y, 6.0) and not Game.jobs.lanes().any(func(o: Dictionary) -> bool: return o.h < q.h - 3.0 and Vector2(o.x, o.y).distance_to(Vector2(q.x, q.y)) < 12.0): continue
		for side: float in [PI / 2.0, -PI / 2.0]: for skew: float in [0.0, 0.5, -0.5]:
			var u := Vector2.from_angle(q.yaw + side + skew)
			for d: float in [18.0, 26.0, 36.0]:
				var at := Vector2(q.x, q.y) - u * d
				var g := m.height(at.x, at.y, q.h - 1.0, 0.5)
				if is_nan(g) or m.wet(at.x, at.y): continue
				var s := _stand("bridge", Vector3(at.x, at.y, g), u)
				if not _free(s, Vector3(at.x, at.y, g)): continue
				var up: float = q.h - s.eye.z
				if up < 3.2 * Game.size or up > 11.0 or Cinema.open_part(s.eye, Vector3(q.x - u.x * 9.0, q.y - u.y * 9.0, q.h + 0.3)) < 1.0: continue
				# One can look through below it, and see it from end to end.
				if not m.sight(s.eye.x, s.eye.y, q.x + u.x * 14.0, q.y + u.y * 14.0, g + 0.3): continue
				if [-11.0, 11.0].any(func(o: float) -> bool: return Cinema.open_part(s.eye, Vector3(q.x - u.x * 9.0 + along.x * o, q.y - u.y * 9.0 + along.y * o, q.h + 0.3)) < 1.0): continue
				var k: float = Cinema.open_part(s.eye, Vector3(q.x - u.x * 9.0, q.y - u.y * 9.0, q.h - 1.2)) * 1.2 - absf(up / d - 0.16) * 2.0 - _trees(s.eye, u, d)
				for e: float in [0.3, 0.5, 0.7]: var w := at + u * d * e; k += 0.25 if m.wet(w.x, w.y) else 0.0
				if k > score: score = k; best = s
	return best
## A row of ordinary houses, seen from across the street.
static func _houses() -> Dictionary:
	var best := {}
	var score := 1.2
	# Nobody lives on industrial land.
	var works := []
	var raw: Array = Game.world.objects.get("spots", {}).get("industrial", [])
	for i in range(0, raw.size() - 1, 2): if Vector2(raw[i], raw[i + 1]).distance_to(_me()) < FAR + 60.0: works.append(Vector2(raw[i], raw[i + 1]))
	var signs := []          # .. and a shop has a front
	raw = Game.world.objects.get("neon", [])
	for i in range(0, raw.size() - 3, 4): if Vector2(raw[i], raw[i + 1]).distance_to(_me()) < FAR + 60.0: signs.append(Vector2(raw[i], raw[i + 1]))
	for q: Dictionary in _near(160): for side: float in [PI / 2.0, -PI / 2.0]:
		var u := Vector2.from_angle(q.yaw + side)
		var v := Vector2(-u.y, u.x)
		for back: float in [2.0, 7.0, 13.0]:
			var at := Vector2(q.x, q.y) - u * back
			var g := Game.map.height(at.x, at.y, q.h, 1.5)
			if is_nan(g): continue
			var s := _stand("houses", Vector3(at.x, at.y, g), u)
			if not _free(s, Vector3(at.x, at.y, g)): continue
			var e := Vector2(s.eye.x, s.eye.y)
			var k := 0.5 * minf(2.0, signs.filter(func(w: Vector2) -> bool: return w.distance_to(e + u * 22.0) < 15.0).size())
			if k == 0.0: k = -0.7
			if works.any(func(w: Vector2) -> bool: return w.distance_to(e + u * 20.0) < 80.0): continue
			for o: float in [-16.0, -9.0, 0.0, 9.0, 16.0]:
				# The first wall on this line: not too near, and no higher than the picture.
				for d: float in [10.0, 14.0, 18.0, 22.0, 27.0, 32.0]:
					var w := e + u * d + v * o * d / 24.0
					var tall: float = Cinema.roof(w.x, w.y) - g
					if tall < 4.0: continue
					k += (0.5 if d >= 14.0 else 0.1) * (1.0 if tall < d * 0.62 + 1.6 else 0.35) * (1.0 if tall > 9.5 else 0.5)          # sheds are no homes
					break
			k += 0.35 * _lit(u) - _trees(s.eye, u, 20.0)
			if k > score: score = k; best = s
	return best
## On a flat roof, the city below.
static func _roof() -> Dictionary:
	var me := _me()
	var best := {}
	var score := 0.8
	for i in 36: for r: float in [20.0, 35.0, 50.0, 70.0, 90.0, 115.0]:
		var q := me + Vector2.from_angle(i * TAU / 36.0 + r) * r
		var h := Cinema.roof(q.x, q.y)
		if h < Game.player.h + 9.0: continue
		var flat := true
		for a in 6: if absf(Cinema.roof(q.x + cos(a * TAU / 6) * 1.6, q.y + sin(a * TAU / 6) * 1.6) - h) > 0.15: flat = false
		if not flat: continue
		for a in 12:
			var u := Vector2.from_angle(a * TAU / 12.0)
			var s := _stand("roof", Vector3(q.x, q.y, h), u)
			var level := true
			for d: float in [0.0, 2.0, 4.0]: if absf(Cinema.roof(s.eye.x + u.x * d, s.eye.y + u.y * d) - h) > 0.15: level = false
			if not level or not _drawn(s): continue
			var k: float = Cinema.open_part(s.eye, s.eye + Vector3(u.x, u.y, 0.0) * 110.0) * 1.2 + minf(h - Game.player.h, 40.0) / 50.0
			# The edge not far behind them, and roofs beyond it.
			if Cinema.roof(q.x + u.x * 9.0, q.y + u.y * 9.0) < h - 2.0: k += 0.4
			var others := 0
			for d: float in [30.0, 45.0, 65.0, 85.0]: for o: float in [-0.35, 0.0, 0.35]:
				var w := q + u.rotated(o) * d
				if Cinema.roof(w.x, w.y) > h - 9.0: others += 1
			if others < 3: continue
			k += minf(others, 7.0) * 0.12
			if k > score: score = k; best = s
	return best
## A street with somebody's headlights on it. car: where that one stands; yaw: toward us.
static func _lights() -> Dictionary:
	var m := Game.map
	var best := {}
	var score := 0.5
	for q: Dictionary in _near(160): for turn: float in [0.0, PI]:
		var u := Vector2.from_angle(q.yaw + turn)
		var who := Vector3(q.x, q.y, q.h)
		var s := _stand("lights", who, u)
		if not _free(s, who): continue
		var car := Vector2(s.eye.x, s.eye.y) + u * 7.5
		var g := m.height(car.x, car.y, q.h, 1.0)
		if is_nan(g) or m.car_blocked(car.x, car.y, q.yaw, 4.8, 1.9, g, 1.5, 0.0, false): continue
		var lane := Game.jobs.near_lane(car.x, car.y, 2.5)
		if lane.is_empty(): continue
		s.car = Vector3(car.x, car.y, g); s.yaw = (-u).angle()
		var rows := _rows(who, u)
		var k: float = Cinema.open_part(s.eye, s.eye + Vector3(u.x, u.y, 0.03) * 110.0) + (rows.x + rows.y) * 0.5 + minf(rows.x, rows.y) + 0.3 * absf(Vector2.from_angle(lane.yaw).dot(u)) - _trees(s.eye, u, 15.0)
		if k > score: score = k; best = s
	return best
## In a road tunnel, along it.
static func _tunnel() -> Dictionary:
	var m := Game.map
	var best := {}
	var score := 0.3
	var all := []
	for l: PackedVector2Array in m.tunnels(): for i in l.size() - 1:
		var a := Vector2(l[i].x, -l[i].y)
		var b := Vector2(l[i + 1].x, -l[i + 1].y)
		var c := a.lerp(b, 0.5)
		if c.distance_to(_me()) < FAR: all.append({ "x": c.x, "y": c.y, "h": m.height(c.x, c.y, -5.5), "yaw": (b - a).angle() })
	all = all.filter(func(q: Dictionary) -> bool: return not is_nan(q.h) and m.covered(q.x, q.y, q.h))
	for q: Dictionary in range(0, all.size(), maxi(1, all.size() / 200)).map(func(i: int) -> Dictionary: return all[i]): for turn: float in [0.0, PI]:
		var u := Vector2.from_angle(q.yaw + turn)
		var s := _stand("tunnel", Vector3(q.x, q.y, q.h), u)
		var g := m.height(s.eye.x, s.eye.y, q.h, 1.0)
		if is_nan(g) or absf(g - q.h) > 0.8 or not m.covered(s.eye.x, s.eye.y, g) or m.blocked(s.eye.x, s.eye.y, g) or not _drawn(s): continue
		var far := 0.0
		for d in range(5, 90, 5):
			var h := m.height(q.x + u.x * d, q.y + u.y * d, q.h, 2.5)
			if is_nan(h) or m.blocked(q.x + u.x * d, q.y + u.y * d, h): break
			far = d
		if far / 90.0 > score: score = far / 90.0; best = s
	return best
