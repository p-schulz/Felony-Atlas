class_name MapPackage
## A baked map (.fmap, a zip; see docs/map-package.md): finding, opening and reading one.

const DIRS: Array[String] = ["res://maps/", "user://maps/"]

var path: String
var manifest: Dictionary
var _zip := ZIPReader.new()

## The packages that came with the game and those in the user folder: [{ path, id, title, half }].
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for dir in DIRS:
		if not DirAccess.dir_exists_absolute(dir): continue
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() != "fmap": continue
			var p := MapPackage.new()
			if p.open(dir + f): out.append({ "path": dir + f, "id": f.get_basename(), "title": p.manifest.title, "half": p.manifest.half, "lat": p.manifest.get("lat", 0.0), "lon": p.manifest.get("lon", 0.0), "era": p.manifest.get("era", Era.TODAY) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.title < b.title if a.title != b.title else a.half < b.half)
	return out
## Metres east and north of a map's middle; exact enough for a city.
static func local(map: Dictionary, lat: float, lon: float) -> Vector2:
	var a := deg_to_rad(map.lat)
	var w := 1.0 - 0.00669437999 * sin(a) * sin(a)
	return Vector2(deg_to_rad(lon - map.lon) * 6378137.0 / sqrt(w) * cos(a), deg_to_rad(lat - map.lat) * 6378137.0 * (1.0 - 0.00669437999) / pow(w, 1.5))
static func find(id: String) -> String:
	if id.ends_with(".fmap") and FileAccess.file_exists(id): return id
	for dir in DIRS:
		if FileAccess.file_exists(dir + id + ".fmap"): return dir + id + ".fmap"
	return ""

func open(file: String) -> bool:
	path = file
	if _zip.open(file) != OK: return false
	var m: Variant = JSON.parse_string(text("manifest.json"))
	if not m is Dictionary or m.get("format") != 1.0:
		push_warning("%s is not a map package of format 1" % file)
		return false
	manifest = m
	_key_now = _ground_key()
	return true
## The same city, whoever has it: what the players of a session compare.
func mark() -> String: return (text("manifest.json").md5_text() + bytes("objects.json").get_string_from_utf8().md5_text() + text("traffic.json").md5_text()).md5_text()
func has(name: String) -> bool: return _zip.file_exists(name)
func bytes(name: String) -> PackedByteArray: return _zip.read_file(name) if _zip.file_exists(name) else PackedByteArray()
func text(name: String) -> String: return bytes(name).get_string_from_utf8()
func json(name: String) -> Variant: return JSON.parse_string(text(name))

## The same from any thread: each call has a reader of its own.
var _spare: Array[ZIPReader] = []
var _lock := Mutex.new()
func bytes_from_thread(name: String) -> PackedByteArray:
	_lock.lock()
	var z: ZIPReader = _spare.pop_back() if _spare else null
	_lock.unlock()
	if z == null:
		z = ZIPReader.new()
		if z.open(path) != OK: return PackedByteArray()
	var b := z.read_file(name)
	_lock.lock(); _spare.append(z); _lock.unlock()
	return b
func close() -> void: _zip.close(); _spare.clear()

## minimap.png. Maps made in the game are painted when they are first played
## (map_painter.gd); the pictures stay in files next to the map.
func _picture_file(name: String) -> String: return "%s.%s" % [path, name]
func has_picture(name: String) -> bool:
	return has(name) or FileAccess.file_exists(_picture_file(name)) and FileAccess.get_modified_time(_picture_file(name)) >= FileAccess.get_modified_time(path)
func picture(name: String, inside: bool) -> Image:
	var b := bytes_from_thread(name) if inside else FileAccess.get_file_as_bytes(_picture_file(name))
	var img := Image.new()
	if b.is_empty() or img.load_png_from_buffer(b) != OK: return null
	img.generate_mipmaps()
	return img
## The ground worked out from the meshes, in a zip of its own next to the map (or in the user folder,
## for the maps that came with the game).
const GROUND := 5                  # counts up when what is in it changes
func _ground_file() -> String: return path + ".ground" if not path.begins_with("res://") else "user://ground/%s.ground" % path.get_file()
## (The size too: a map baked anew may have the same manifest.)
func _ground_key() -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	return ("%d %s %d" % [GROUND, text("manifest.json").md5_text(), f.get_length() if f else 0]).to_utf8_buffer()
func ground() -> MapPackage:                # null: not yet
	var p := MapPackage.new()
	p.path = _ground_file()
	if not FileAccess.file_exists(p.path) or p._zip.open(p.path) != OK: return null
	if p.bytes("key") == _ground_key(): return p
	p.close(); return null
func forget_ground() -> void: DirAccess.remove_absolute(_ground_file())
func keep_ground(pack: Callable, parts: Array[String]) -> void:
	var f := _ground_file()
	DirAccess.make_dir_recursive_absolute(f.get_base_dir())
	var z := ZIPPacker.new()
	if z.open(f + ".part") != OK: return
	z.compression_level = 1
	var ok := true
	for n: String in ["key"] + parts:
		ok = ok and z.start_file(n) == OK and z.write_file(_key_now if n == "key" else pack.call(n)) == OK
		z.close_file()
	z.close()
	if ok: DirAccess.rename_absolute(f + ".part", f)
	else: DirAccess.remove_absolute(f + ".part")
var _key_now: PackedByteArray      # read in open(): other threads leave the reader alone
func keep_picture(name: String, img: Image) -> void:
	var f := _picture_file(name)
	if img.save_png(f + ".part") == OK: DirAccess.rename_absolute(f + ".part", f)
