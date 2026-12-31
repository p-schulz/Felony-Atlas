class_name Props
extends Object
## Weapons and other things for hands, shelves and the ground: assets/models/props.res, one sheet of
## textures for all of them (tools/build-props.py). x is where the muzzle points, y up, the origin
## where the fist is.

const ICONS := Vector2(192, 64)
static var _all := {}
static var _look: ShaderMaterial
static var _icons: Texture2D

static func open() -> void:
	if _all or not ResourceLoader.exists("res://assets/models/props.res"): return
	var lib: MeshLibrary = load("res://assets/models/props.res")
	for i in lib.get_item_list(): _all[lib.get_item_name(i)] = lib.get_item_mesh(i)
static func has(id: String) -> bool: open(); return _all.has(id)
static func mesh(id: String) -> Mesh: open(); return _all.get(id)
static func names() -> Array: open(); return _all.keys()
static func look() -> ShaderMaterial:
	if _look == null: _look = Materials.shader("prop", { "map": load(Materials.DIR + "props.webp"), "relief": load(Materials.DIR + "props_relief.webp") })
	return _look
static func node(id: String) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh(id); o.material_override = look()
	return o
## The side view for the menus, the muzzle to the left, fitted into `box` at its right end.
static func icon(on: CanvasItem, id: String, box: Rect2, c: Color) -> void:
	var i: int = mesh(id).get_meta("icon")
	var from := Rect2(Vector2(i % 4, i / 4) * ICONS, ICONS)
	var k := minf(box.size.x / ICONS.x, box.size.y / ICONS.y)
	var to := Rect2(box.get_center() - ICONS * k / 2.0, ICONS * k)
	if _icons == null: _icons = load(Materials.DIR + "props_icons.png")      # kept: what is drawn does not hold on to it
	for q: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]: on.draw_texture_rect_region(_icons, Rect2(to.position + q, to.size), from, Color(0, 0, 0, 0.4 * c.a))
	on.draw_texture_rect_region(_icons, to, from, c)
