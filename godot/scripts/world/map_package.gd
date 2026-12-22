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
			if p.open(dir + f): out.append({ "path": dir + f, "id": f.get_basename(), "title": p.manifest.title, "half": p.manifest.half })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.title < b.title if a.title != b.title else a.half < b.half)
	return out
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
	return true
func has(name: String) -> bool: return _zip.file_exists(name)
func bytes(name: String) -> PackedByteArray: return _zip.read_file(name) if _zip.file_exists(name) else PackedByteArray()
func text(name: String) -> String: return bytes(name).get_string_from_utf8()
func json(name: String) -> Variant: return JSON.parse_string(text(name))
func image(name: String) -> Texture2D:
	var b := bytes(name)
	var img := Image.new()
	if b.is_empty() or img.load_png_from_buffer(b) != OK: return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
