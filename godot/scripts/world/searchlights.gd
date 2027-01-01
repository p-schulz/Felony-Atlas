class_name Searchlights
extends Node3D
## Searchlights around the place where a game starts, as in front of a cinema or for the air defence: they stand on flat
## roofs and lead their beams slowly over the sky. Only for times that ask for them (eras/*.json, "searchlights").

const LONG := 620.0                # m, of a beam
const WIDE := 21.0                 # m, its radius at the far end
const LAMP := 0.85                 # m, the radius of a lamp

static var _cone: ArrayMesh
var count := 0
var strength := 0.0                # what the material has, for the tests
var _beam: ShaderMaterial
var _lens: ShaderMaterial
var _steel: ShaderMaterial
var _heads: Array[Node3D] = []
var _t := 0.0

func _ready() -> void:
	_beam = Materials.shader("skybeam"); _beam.render_priority = 6
	_lens = Materials.shader("skybeam_lens")
	_steel = Materials.shader("part", { "tint": Vector3(0.05, 0.05, 0.06), "rough": 0.5, "metal": 0.4, "bare": true })
func clear() -> void:
	for c in get_children(): c.queue_free()
	_heads.clear(); count = 0

## Around this place. Roofs first; where there are too few of them, whatever is level.
func set_up(at: Vector2, m: OsmMap, half: float) -> void:
	clear()
	var d: Dictionary = Era.now.data.get("searchlights", {})
	if not d or not m: return
	var c := Color(d.get("colour", "ffdcae")).srgb_to_linear()
	for q: ShaderMaterial in [_beam, _lens]: q.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	var street := m.height(at.x, at.y, 1e4)
	if is_nan(street): street = 0.0
	var want := int(d.get("count", 6))
	var spots: Array[Vector3] = []
	for roofs: bool in [true, false]: for i in 260:
		if spots.size() >= want: break
		# One sector each, so that they stand all round.
		var q := at + Vector2.from_angle((spots.size() + fposmod(i * 0.618, 1.0)) * TAU / want) * (28.0 + 150.0 * fposmod(i * 0.381 + spots.size() * 0.27, 1.0))
		if absf(q.x) > half - 15.0 or absf(q.y) > half - 15.0: continue
		var h := m.height(q.x, q.y, 1e4)
		if is_nan(h) or (roofs and (h < street + 7.0 or h > street + 70.0)) or not _level(m, q, h): continue
		if spots.all(func(o: Vector3) -> bool: return Vector2(o.x, o.y).distance_to(q) > 30.0): spots.append(Vector3(q.x, q.y, h))
	for s in spots:
		_lamp(s)
		if s.z < street + 4.0: m.add_post(s.x, s.y, 1.1)      # down here people and cars run into it
	count = spots.size()
	step(0.0, 0.0, 0.0)
func _lamp(s: Vector3) -> void:
	var foot := Node3D.new(); foot.position = World.to_godot(s.x, s.y, s.z); add_child(foot)
	_part(foot, _box(Vector3(2.0, 0.35, 2.0)), _steel, Vector3(0, 0.18, 0))
	for k: float in [-1.0, 1.0]: _part(foot, _box(Vector3(0.14, 1.5, 0.3)), _steel, Vector3(k * (LAMP + 0.12), 1.05, 0))
	var head := Node3D.new(); head.position.y = 1.7; foot.add_child(head); _heads.append(head)
	var drum := CylinderMesh.new(); drum.top_radius = LAMP; drum.bottom_radius = LAMP * 0.8; drum.height = 1.1; drum.radial_segments = 16; drum.rings = 0
	_part(head, drum, _steel, Vector3(0, -0.1, 0))
	var lens := CylinderMesh.new(); lens.top_radius = LAMP * 0.9; lens.bottom_radius = LAMP * 0.9; lens.height = 0.04; lens.radial_segments = 16; lens.rings = 0
	_part(head, lens, _lens, Vector3(0, 0.47, 0))
	if not _cone: _cone = _make_cone()
	_part(head, _cone, _beam, Vector3(0, 0.5, 0)).layers = CityLights.AFAR
static func _level(m: OsmMap, at: Vector2, h: float) -> bool:
	for r: float in [0.0, 1.7]: for i in 8:
		var q := at + Vector2.from_angle(i * TAU / 8.0) * r
		var g: float = m.height(q.x, q.y, 1e4)
		if is_nan(g) or absf(g - h) > 0.25 or m.blocked(q.x, q.y, g): return false
	return true
static func _part(to: Node3D, mesh: Mesh, m: Material, at: Vector3) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh; o.material_override = m; o.position = at; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(o)
	return o
static func _box(size: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = size; return b
static func _make_cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 6: for i in 28:       # in rings: what fades with the distance needs points on the way
		for q: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
			var a := q.x * TAU / 28.0
			var v := pow(q.y / 6.0, 1.6)
			st.set_normal(Vector3(cos(a), 0, sin(a))); st.set_uv(Vector2(0, v)); st.add_vertex(Vector3(cos(a), 0, sin(a)) * lerpf(LAMP * 0.85, WIDE, v) + Vector3(0, LONG * v, 0))
	return st.commit()

## dark: 0 by day, 1 at night. thick: how much there is in the air for a beam to show in.
func step(dt: float, dark: float, thick: float) -> void:
	if not count: return
	_t += dt
	strength = dark * (0.75 + 0.5 * clampf(thick, 0.0, 1.0))
	_beam.set_shader_parameter("strength", strength); _lens.set_shader_parameter("strength", 0.15 + dark)
	visible = strength > 0.01
	for i in _heads.size():
		# Each has its own pace; a round takes between half a minute and a minute.
		var w := 0.10 + 0.021 * (i * 3 % 5)
		_heads[i].basis = Basis(Vector3.UP, i * 2.1 + 0.9 * sin(_t * w + i * 2.4)) * Basis(Vector3.RIGHT, 0.42 + 0.24 * sin(_t * w * 0.73 + i * 1.9))
