extends Node
## Furniture in rows for a look at it: godot --path . res://tests/pieces.tscn -- out=/tmp/a.png of=sofa,desk_pc [raw] [cols=6] [turn=35]
## raw: the names are those of furniture.res and not of rooms.json.
func _ready() -> void:
	Settings.volatile = true
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Rooms.open()
	var mat := Rooms.material()
	var lib: MeshLibrary = load("res://assets/models/furniture.res")
	var names: PackedStringArray = str(a.of).split(",") if a.has("of") else PackedStringArray(Array(lib.get_item_list()).map(func(i: int) -> String: return lib.get_item_name(i)))
	var cols := int(a.get("cols", "6")); var gap := float(a.get("gap", "2.4"))
	for i in names.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = Rooms._with_pieces(ArrayMesh.new(), [[names[i], 0, 0, 0]]) if a.has("raw") or not a.has("of") else Rooms.mesh_of(names[i])
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(float(a.get("turn", "35")) - 90.0)), Vector3(i % cols * gap, 0, i / cols * gap)))
		mm.set_instance_color(0, Color.WHITE)
		var t := Color(Rooms.Plan.TINTS[i % 10]).srgb_to_linear(); mm.set_instance_custom_data(0, Color(1, t.r, t.g, t.b))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; add_child(o)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-50, -30, 0); l.light_energy = 0.5; add_child(l)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.32, 0.33, 0.35); add_child(e)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rows := ceili(float(names.size()) / cols)
	cam.size = maxf(cols * gap * 0.5625, rows * gap * 0.72 + 1.4); add_child(cam)
	cam.look_at_from_position(Vector3((cols - 1) * gap / 2, 14, (rows - 1) * gap / 2 + 18), Vector3((cols - 1) * gap / 2, 0.4, (rows - 1) * gap / 2))
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(a.out)
	get_tree().quit()
