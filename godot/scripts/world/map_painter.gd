class_name MapPainter
## Paints the minimap and the wheel track mask of a map that was generated in the game, as
## tools/lib/draw-map.js does for the baked ones.

const AREA := { "lu_urban": "#42423f", "lu_residential": "#4a4944", "lu_military": "#46473e", "lu_education": "#4b4a45", "lu_civic": "#4d4b46", "lu_industrial": "#4d4a46",
	"lu_railway": "#4b4540", "lu_commercial": "#55504a", "lu_retail": "#58504b", "grass": "#35532c", "forest_floor": "#24401f", "farmland": "#4a4330",
	"sand": "#6f6648", "pitch": "#2f5f2a", "playground": "#5d5240", "road": "#4a4d52", "water": "#2c5f86", "sea": "#1f4f78" }

## Renders what paint(canvas item) draws to a square texture; null without a renderer.
static func _shot(host: Node, side: int, layers: Array[Callable], add := false) -> Texture2D:
	if DisplayServer.get_name() == "headless": return null
	var vp := SubViewport.new()
	vp.size = Vector2i(side, side); vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for l in layers:
		var n := Node2D.new()
		if add and l != layers[0] and l != layers[-1]:
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			n.material = m
		n.draw.connect(l.bind(n))
		vp.add_child(n)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null: return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _strokes(n: Node2D, lines: Array, col: Color, w: float) -> void:
	for l: PackedVector2Array in lines: n.draw_polyline(l, col, w, true)

static func minimap(w: World) -> Texture2D:
	var side := mini(2048, ceili(w.half * 3.2))
	var k := side / (2 * w.half)
	var place := Transform2D(0, Vector2(k, k), 0, Vector2(side, side) / 2)
	var cells := int(sqrt(float(w.map.block_mask().size())))
	var mask := w.map.block_mask()
	var la := PackedByteArray()
	la.resize(mask.size() * 2)
	for i in mask.size(): la[i * 2] = 255; la[i * 2 + 1] = mask[i]
	var blocks := ImageTexture.create_from_image(Image.create_from_data(cells, cells, false, Image.FORMAT_LA8, la))
	var areas := w.map.take_areas()
	return await _shot(w, side, [func(n: Node2D) -> void:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		n.draw_rect(Rect2(0, 0, side, side), Color("26302a"))
		n.draw_set_transform_matrix(place)
		for m: String in AREA:
			if not areas.has(m): continue
			var tri: PackedVector2Array = areas[m]
			for at in range(0, tri.size(), 30000):
				RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), PackedInt32Array(range(mini(30000, tri.size() - at))), tri.slice(at, at + 30000), PackedColorArray([Color(AREA[m])]))
		n.draw_set_transform_matrix(Transform2D())
		n.draw_texture_rect(blocks, Rect2(0, 0, side, side), false, Color("5c5c62"))
		n.draw_set_transform_matrix(place)
		_strokes(n, w.map.lines(2) + w.map.lines(3), Color("7d858d"), maxf(1.0 / k, 1.4))
		_strokes(n, w.map.lines(0) + w.map.lines(1), Color("cfd3d6"), maxf(2.0 / k, 3.6))
		var stairs := []
		for s: Dictionary in w.objects.get("stairs", []) + w.objects.get("roof_links", []):
			var l := PackedVector2Array()
			for q: Dictionary in s.path: l.append(Vector2(q.x, -q.y))
			if l.size() > 1: stairs.append(l)
		_strokes(n, stairs, Color("d2b04c"), maxf(2.0 / k, 1.6))
		for l: Dictionary in w.districts.get("lines", []):
			var p := PackedVector2Array()
			for i in range(0, l.pts.size(), 3): p.append(Vector2(l.pts[i], -l.pts[i + 1]))
			var coarse: bool = w.districts.regions[l.id].level < 9
			if p.size() > 1: _strokes(n, [p], Color(1, 0.82, 0.23, 0.5) if coarse else Color(1, 0.31, 0.85, 0.45), (3.0 if coarse else 2.0) / k)
		n.draw_set_transform_matrix(Transform2D())
		var fs := roundi(18 * maxf(1.0, k))
		for r: Dictionary in w.districts.get("regions", []):
			if not r.cells: continue
			var t: String = r.name.to_upper()
			var at := place * Vector2(r.label.x, -r.label.y) - Vector2(ThemeDB.fallback_font.get_string_size(t, 0, -1, fs).x / 2, 0)
			n.draw_string_outline(ThemeDB.fallback_font, at, t, 0, -1, fs, 4, Color(0, 0, 0, 0.7))
			n.draw_string(ThemeDB.fallback_font, at, t, 0, -1, fs, Color("f0e6f0"))])

static func tracks(w: World) -> Texture2D:
	var side := 1024 if Settings.light else 2048
	var k := side / (2 * w.half)
	var place := Transform2D(0, Vector2(k, k), 0, Vector2(side, side) / 2)
	var lanes := w.map.lines(0)
	return await _shot(w, side, [
		func(n: Node2D) -> void: n.draw_rect(Rect2(0, 0, side, side), Color.BLACK),
		func(n: Node2D) -> void:
			n.draw_set_transform_matrix(place)
			_strokes(n, lanes, Color(1, 0, 0, 0.95), maxf(1.5 / k, 2.5)),
		func(n: Node2D) -> void:
			n.draw_set_transform_matrix(place)
			_strokes(n, w.map.lines(2), Color(0, 1, 0, 0.8), maxf(1.2 / k, 1.3)),
		func(n: Node2D) -> void:
			n.draw_set_transform_matrix(place)
			if k > 1.5: _strokes(n, lanes, Color(0, 0, 0, 0.4), 0.6)], true)
