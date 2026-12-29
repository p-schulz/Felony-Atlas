extends Node
## Pictures for the shop, staged like the trailer and taken from the running game, without HUD or words:
## godot --path . --fixed-fps 20 res://tests/art.tscn -- scene=walk secs=3 pic=<file>:<W>x<H>:<eye> pic=...
## eye: ahead,side,up, look ahead,look side,look up, angle of view; metres from the hero, side: to the
## right as seen by the camera in front of them. scene=logo: the name alone, on nothing (pic=<file>:<W>x<H>).
## tools/make-store-art.py calls it and puts the name on top.

var _eye: Array = []
var _at := Vector2.ZERO
var _yaw := 0.0
var _h := 0.0

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	var pics: Array[PackedStringArray] = []
	for s in OS.get_cmdline_user_args():
		if s.begins_with("pic="): pics.append(s.trim_prefix("pic=").split(":"))
		else: a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	if a.scene == "logo": await _logo(pics[0][0], _size(pics[0][1])); get_tree().quit(); return
	get_window().size = Vector2i(320, 180)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await Showreel.open(MapPackage.find("stuttgart"), Showreel.CHOSEN)
	Game.world.doy = 171; Game.world.set_ink(0.6)
	print("ART loaded ", Time.get_ticks_msec())
	var secs := float(a.get("secs", "3"))
	var q: Dictionary = call("_" + a.scene)
	q.merge({ "secs": 999.0, "eye": func(_k: float, _t: float) -> Array: return _look() })
	_eye = _numbers(pics[0][2])
	main.film.play([q] as Array[Dictionary])
	main.film.visible = false
	while main.film.t < secs: await get_tree().process_frame
	print("ART staged ", Time.get_ticks_msec())
	Engine.time_scale = 0.0
	# A lens so low would stand in the light of the next lamp.
	for n in get_tree().root.find_children("Shafts", "", true, false): n.visible = false
	for p in pics:
		_eye = _numbers(p[2]); get_window().size = _size(p[1])
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(p[0])
		print("ART ", p[0], " ", Time.get_ticks_msec())
	get_tree().quit()
func _size(s: String) -> Vector2i: return Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))
func _numbers(s: String) -> Array: return Array(s.split_floats(","))
func _look() -> Array:
	var u := Vector2.from_angle(_yaw)
	var r := Vector2(-u.y, u.x) * -1.0
	var f: Vector2 = _at + u * _eye[0] + r * _eye[1]
	var t: Vector2 = _at + u * _eye[3] + r * _eye[4]
	return [Vector3(f.x, f.y, _h + _eye[2]), Vector3(t.x, t.y, _h + _eye[5]), _eye[6]]
func _empty(r: float) -> void:
	for c: CarBody in Game.traffic.vehicles_near(_at.x, _at.y, r): Game.traffic.remove_vehicle(c)
	for o: PedBody in Game.traffic.peds_near(_at.x, _at.y, r): Game.traffic.remove_ped(o)

## Walks away from it. The police are not impressed.
func _walk() -> Dictionary:
	_yaw = PI / 4.0; _at = Vector2(-108, -531)
	var u := Vector2.from_angle(_yaw)
	var l := u.orthogonal() * -1.0
	var burnt: Array[CarBody] = []
	var done := [false]
	return { "near": _at, "lamp": 2.2, "lamp_at": func(_t: float) -> Vector3: var q := _at + u * 2.6 + l * 1.3; return Vector3(q.x, q.y, _h + 2.3),
		"begin": func() -> void:
			Showreel._clean(_at, _yaw); Showreel._sky(23.4, 0.6, 1.0); Rhythm.forced = 1.0
			_h = Game.player.h
			Game.weapons.give("bat", 1); Game.weapons.current = "bat"
			Showreel._cop(_at - u * 7.5 + l * 4.2, _yaw + 0.5); Showreel._cop(_at - u * 9.0 - l * 4.6, _yaw - 0.55)
			var c := Game.new_car("car", _at.x - u.x * 14.0, _at.y - u.y * 14.0, _h, _yaw + 0.9, 0x2a4fb0, -300)
			Game.parked.add(c); burnt.append(c),
		"each": func(_dt: float, t: float) -> void:
			_empty(26.0)
			var p := Game.player
			Game.classic.heat = 3.0; Game.classic.health = 100.0; Game.classic.seen = 0.0
			p.stand(_at.x, _at.y, _h, _yaw); p.ped.place(_at.x, _at.y, _h, _yaw); p.ped.state = 0; p.ped.pace = 0.0; p.ped.gait = 0.9
			if t > 2.4 and not done[0]: done[0] = true; Game.classic._wreck(burnt[0]) }
## Somebody passes by, somebody looks, somebody sees it. A shopping street, blurred before and behind.
func _glance() -> Dictionary:
	_yaw = 3.93; _at = Vector2(-276, -220)
	var u := Vector2.from_angle(_yaw)
	var r := Vector2(-u.y, u.x) * -1.0
	Story.data.characters.mira.looks.merge({ "cut": "long", "hair": "4a2a1c", "top": "shirt", "neck": "" }, true); Story.data.characters.mira.looks.erase("under")
	Story.data.characters.yasmin.looks.merge({ "cut": "long", "top": "shirt", "trousers": "34507a", "has": [], "fat": 5 }, true)
	Game.main.view.view.set_cast(Cast.looks())
	var two: Array[Classic.Unit] = []
	var spot := [_at - r * 0.57 - u * 0.33, _at + r * 0.50 + u * 1.75]
	var turn := [_yaw - 0.6, _yaw + 0.10]
	return { "near": _at, "lamp": 3.4, "lamp_at": func(_t: float) -> Vector3: var q := _at + u * 3.6 + r * 1.9; return Vector3(q.x, q.y, _h + 2.6),
		"begin": func() -> void:
			StoryTrailer._stage(_at, _yaw); StoryTrailer._day(150, 13.5); _h = Game.player.h; _empty(12.0)
			for i in 2: two.append(StoryTrailer._role(["yasmin", "mira"][i], spot[i], _h, turn[i]))
			two[0].officer.shirt_hex = 0x9cc9dc; two[1].officer.shirt_hex = 0xc8232c
			var f := CameraAttributesPractical.new()
			f.dof_blur_near_enabled = true; f.dof_blur_near_distance = 3.3; f.dof_blur_near_transition = 0.9
			f.dof_blur_far_enabled = true; f.dof_blur_far_distance = 6.0; f.dof_blur_far_transition = 9.0; f.dof_blur_amount = 0.035; f.exposure_multiplier = 1.7
			Game.main.camera.attributes = f,
		"each": func(_dt: float, _t: float) -> void:
			_empty(9.0)
			var p := Game.player
			p.stand(_at.x, _at.y, _h, _yaw + PI + 0.6); p.ped.place(_at.x, _at.y, _h, _yaw + PI + 0.6); p.ped.state = 0; p.ped.pace = 0.0; p.ped.gait = 0.7; p.ped.aim = 20
			for i in two.size():
				var o := two[i].officer
				o.place(spot[i].x, spot[i].y, _h, turn[i]); o.state = 0; o.pace = 0.0; o.gait = [3.4, 0.9][i]; o.aim = 21 + i }
func _jump() -> Dictionary:
	var q := Showreel._jump(9)
	q.each_ = q.each; q.begin_ = q.begin
	q.begin = func() -> void: q.begin_.call(); _mark()
	q.each = func(dt: float, t: float) -> void: q.each_.call(dt, t); _mark()
	q.erase("eye")
	q.lamp = 5.0; q.lamp_at = func(_t: float) -> Vector3: var v := _at + Vector2.from_angle(_yaw) * 3.5 + Vector2.from_angle(_yaw).orthogonal() * 3.0; return Vector3(v.x, v.y, _h - 0.4)
	return q
func _mark() -> void: var p := Game.player; _at = Vector2(p.x, p.y); _yaw = p.yaw; _h = p.h
## The whole town at dusk: the places are the map's own here.
func _city() -> Dictionary:
	return { "far": 900.0, "clear": 4.0, "near": Vector2.ZERO, "begin": func() -> void: Showreel._clean(Vector2(-20, 40)); Showreel._sky(20.35); Game.main.film.alone = true }

func _logo(file: String, size: Vector2i) -> void:
	get_window().size = Vector2i(320, 200)
	var v := SubViewport.new()
	v.size = size; v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var px := size.x * 0.97 / Grit.wide(Grit.head(), "FELONY ATLAS", 1000.0) * 1000.0
	var w := Grit.wide(Grit.head(), "FELONY ATLAS", px)
	var line := Control.new(); v.add_child(line)
	var c := Control.new(); v.add_child(c)
	var y := px * 0.74
	line.draw.connect(func() -> void: Grit.stroke(line, Rect2((size.x - w) / 2.0, y + px * 0.12, w * 0.97, px * 0.06), Color("c8452c"), 5))
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/menu_logo.gdshader")
	m.set_shader_parameter("h", px); m.set_shader_parameter("flicker", 0.0); m.set_shader_parameter("use", 0.0)
	c.material = m
	c.draw.connect(func() -> void: c.draw_string(Grit.head(), Vector2((size.x - w) / 2.0, y), "FELONY ATLAS", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px), Color.WHITE))
	for i in 3: await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png(file)
