class_name Sights
extends Node3D
## The sights of the real city: statues, fountains, museums. Whoever stands in front of one can
## photograph it. Memorials to the dead are left alone.

const REACH := 16.0
static var PAYS: int = Balance.whole("money/sights/each")
const QUIET := ["gedenk", "opfer", "stolperstein", "victim", "holocaust", "deport", "erinnerungs", "mahnmal", "synagog", "friedhof", "cemetery", "war memorial", "memorial to"]
const MOST := 60

var list: Array[Dictionary] = []   # { id, name, x, y, h }
var seen := {}
var _look := 0.0
var _near := {}
var _told := ""
var _flash: OmniLight3D
var _marks := {}
var _mesh: ArrayMesh

func clear() -> void:
	for k: String in _marks: _marks[k].queue_free()
	_marks.clear(); list.clear(); seen.clear(); _near = {}; _told = ""
func setup() -> void:
	for q: Dictionary in Game.atlas.of("sight"):
		var name: String = q.get("name", "")
		if name.length() < 3 or list.size() >= MOST or QUIET.any(func(w: String) -> bool: return w in name.to_lower()): continue
		if list.any(func(o: Dictionary) -> bool: return Vector2(o.x - q.x, o.y - q.y).length() < 24.0): continue
		var at := Game.atlas.door(q.x, q.y)
		if at.is_empty() or Vector2(at.x - q.x, at.y - q.y).length() > 60.0: continue
		# From where it can be seen: the pavement in front of it, if it stands inside something.
		var h := Game.map.height(q.x, q.y, at.h, 2.0)
		var free: bool = not is_nan(h) and absf(h - at.h) < 2.0 and Game.map.nav_free(q.x, q.y)
		list.append({ "id": "%s:%d" % [name, roundi(q.x)], "name": name, "x": q.x if free else at.x, "y": q.y if free else at.y, "h": h if free else at.h })
	# No data: whatever is highest, by way of the packages' eye for places.
	if list.size() < 3 and Game.finds: for i in mini(5, Game.finds.packages.size()):
		var q := Game.finds.packages[i]
		if q.z < 2.0: list.append({ "id": "view:%d" % i, "name": Lang.t("View %d") % (list.size() + 1), "x": q.x, "y": q.y, "h": q.z })
func here() -> Dictionary: return _near
func update(dt: float) -> void:
	if _flash and _flash.visible: _flash.light_energy -= dt * 60.0; _flash.visible = _flash.light_energy > 0.0
	_look -= dt
	if _look > 0.0: return
	_look = 0.25
	var p := Game.player
	_near = {}
	var d := REACH
	if p.h < Below.EDGE: return
	for q in list:
		var e := Vector2(q.x - p.x, q.y - p.y).length()
		if e < 90.0 and not seen.has(q.id) and not _marks.has(q.id): _marks[q.id] = _mark(q)
		elif (e > 100.0 or seen.has(q.id)) and _marks.has(q.id): _marks[q.id].queue_free(); _marks.erase(q.id)
		if e < d and not seen.has(q.id) and absf(q.h - p.h) < 8.0: d = e; _near = q
	visible = not Game.world.semantic
	if p.mode != PlayerBody.FOOT: _near = {}
	if _near.is_empty(): _told = ""
	elif _told != _near.id: _told = _near.id; Bus.note.emit("%s · %s" % [_near.name, Lang.t("Enter: photograph") if Game.touch else Lang.t("%s: photograph") % Signs.hint("use", JOY_BUTTON_Y)])
## use() with nothing else at hand.
func use() -> bool:
	if _near.is_empty() or Game.player.mode != PlayerBody.FOOT: return false
	var p := Game.player
	p.yaw = Vector2(_near.x - p.x, _near.y - p.y).angle() if Vector2(_near.x - p.x, _near.y - p.y).length() > 0.5 else p.yaw
	if _flash == null: _flash = OmniLight3D.new(); _flash.omni_range = 12.0; add_child(_flash)
	_flash.position = World.to_godot(p.x, p.y, p.h + 1.7); _flash.light_energy = 11.0 if Settings.get_value("flashes") else 0.0; _flash.visible = true
	Game.sound.ui("shutter", -2.0)
	return taken()
## A picture was taken. With the camera of the photo mode it also counts from further off.
func taken(_far := false) -> bool:
	if _near.is_empty(): return false
	seen[_near.id] = true
	Game.money += PAYS; Game.save.due = true
	Game.feats.note("sight")
	Bus.banner.emit(_near.name, Lang.t("%d of %d sights") % [seen.size(), list.size()] + "  +" + Game.money_text(PAYS), "good")
	if seen.size() == list.size(): Game.money += Balance.whole("money/sights/all"); Bus.say("self", "That was all of them. The tourist office owes me a thousand and pays it.")
	_near = {}
	return true
func _mark(q: Dictionary) -> Node3D:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: Array in [[Vector3.ZERO, Vector3(0.52, 0.32, 0.18), "20242a"], [Vector3(-0.12, 0.2, 0), Vector3(0.18, 0.09, 0.14), "20242a"], [Vector3(0, 0, 0.13), Vector3(0.24, 0.24, 0.12), "ffd84a"], [Vector3(0.18, 0.1, 0.095), Vector3(0.08, 0.06, 0.02), "f4f4f0"]]:
			var m := BoxMesh.new()
			m.size = b[1]
			var a := m.get_mesh_arrays()
			for i: int in a[Mesh.ARRAY_INDEX]: st.set_color(Color(str(b[2])).srgb_to_linear()); st.set_normal(a[Mesh.ARRAY_NORMAL][i]); st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + b[0])
		st.set_material(Materials.shader("mast"))
		_mesh = st.commit()
	var o := MeshInstance3D.new()
	o.mesh = _mesh; o.position = World.to_godot(q.x, q.y, q.h + 2.7)
	add_child(o)
	var t := o.create_tween().set_loops()
	t.tween_property(o, "rotation:y", TAU, 4.0).from(0.0)
	return o
func capture() -> Array: return seen.keys()
func restore(s: Array) -> void: for k: String in s: seen[k] = true
