class_name MapMaker
extends Node
## Makes map packages in the game: any place from the internet, or a file of OpenStreetMap data.
## The generator is the web edition's (assets/generator/generator.js, see
## tools/bundle-generator.mjs): a worker runs it on the web, the engine in osmcore elsewhere.
## Results land in user://maps/ and are ordinary packages from then on.

signal progress(text: String)

const DIR := "user://maps/"
const AGENT := "User-Agent: FelonyAtlas/0.1 (Godot game)"
const FILES: Array[String] = ["osm", "xml", "json", "gz", "fmap"]

## Replaced by the tests.
static var tile_host := ""         # instead of the one the generator names
static var nominatim := "https://nominatim.openstreetmap.org/search"
static var overpass: Array[String] = ["https://overpass-api.de/api/interpreter", "https://overpass.private.coffee/api/interpreter", "https://maps.mail.ru/osm/tools/overpass/api/interpreter"]

var error := ""                    # why the last call gave nothing
var busy := false
var _cancelled := false
var _script: RefCounted            # OsmScript, not on the web
var _thread: Thread
var _requests: Array[HTTPRequest] = []
var _asked := -10000

signal _done(result: Dictionary)

func cancel() -> void:
	if not busy: return
	_cancelled = true
	for r in _requests: r.cancel_request(); r.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())
	if _script: _script.cancel()
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("window.felonyWorker?.terminate()", true)
		_done.emit({ "error": "cancelled" })
func _exit_tree() -> void:
	if _script: _script.cancel()
	if _thread and _thread.is_started(): _thread.wait_to_finish()

## Largest half extent on this device, in metres.
static func max_half() -> int: return 500 if Settings.light else 1000

## "48.137, 11.575" -> [lat, lon], else empty.
static func parse_lat_lon(s: String) -> Array[float]:
	var re := RegEx.create_from_string("^(-?\\d{1,2}(?:\\.\\d+)?)\\s*[,; ]\\s*(-?\\d{1,3}(?:\\.\\d+)?)$")
	var m := re.search(s.strip_edges())
	if m == null: return []
	var lat := m.get_string(1).to_float()
	var lon := m.get_string(2).to_float()
	if absf(lat) > 85.0 or absf(lon) > 180.0: return []
	return [lat, lon]

## A place name or coordinates -> { lat, lon, title, country }; empty with `error` set.
func search(q: String) -> Dictionary:
	error = ""
	var ll := parse_lat_lon(q)
	if ll: return { "lat": ll[0], "lon": ll[1], "title": "%.4f, %.4f" % ll, "country": null }
	if q.strip_edges() == "": error = "Type a place or coordinates."; return {}
	# At most one question a second, as the service asks.
	var wait := _asked + 1100 - Time.get_ticks_msec()
	if wait > 0: await get_tree().create_timer(wait / 1000.0).timeout
	_asked = Time.get_ticks_msec()
	progress.emit("Searching")
	var r := await _fetch(nominatim + "?format=jsonv2&limit=1&addressdetails=1&q=" + q.strip_edges().uri_encode(), "", 20, ["Accept-Language: " + OS.get_locale_language()])
	if not r.ok: error = "The place search does not answer (%s)." % r.why; return {}
	var l: Variant = JSON.parse_string(r.body.get_string_from_utf8())
	if not l is Array or l.is_empty(): error = "No place of that name."; return {}
	var a: Variant = l[0].get("address")
	return { "lat": str(l[0].lat).to_float(), "lon": str(l[0].lon).to_float(), "title": str(l[0].display_name).get_slice(",", 0), "country": a.get("country_code") if a is Dictionary else null }

## Downloads and builds the square around a place. Returns the package's path, or "".
func make_online(place: Dictionary, half: int, terrain: bool) -> String:
	if not _begin(): return ""
	var path := await _online(place, half, terrain)
	busy = false
	return path
func _online(place: Dictionary, half: int, terrain: bool) -> String:
	var o := { "lat": place.lat, "lon": place.lon, "half": half, "country": place.get("country"), "title": place.title }
	var plan := await _answer("plan", o)
	if plan.is_empty(): return ""
	var osm := PackedByteArray()
	var why := ""
	for url in overpass:
		var host := url.get_slice("/", 2)
		progress.emit("Asking " + host)
		var r := await _fetch(url, "data=" + str(plan.query).uri_encode(), 200, ["Content-Type: application/x-www-form-urlencoded"])
		if _cancelled: return ""
		if r.ok:
			var tail: String = r.body.slice(maxi(0, r.body.size() - 2000)).get_string_from_utf8()
			var bad := RegEx.create_from_string("(?i)\"remark\".*(runtime error|timed out|out of memory)").search(tail) != null
			if not bad and r.body.slice(0, 200).get_string_from_utf8().strip_edges().begins_with("{"): osm = r.body; break
			r.why = "server overloaded"
		why = "%s: %s" % [host, r.why]
	if osm.is_empty(): error = "No map data (%s)." % why; return ""
	if terrain:
		var got := await _tiles(plan.tiles)
		if _cancelled: return ""
		if got.is_empty(): progress.emit("No elevation data, flat ground")
		else: o.tiles = got
	o.has_buildings = true
	return await _generate(o, osm)

## Elevation tiles as base64 of their RGB bytes, or nothing when one is missing.
func _tiles(urls: Array) -> Dictionary:
	var out := {}
	var next := [0]
	var open := [mini(6, urls.size())]
	var failed := [false]
	var worker := func() -> void:
		while next[0] < urls.size() and not failed[0]:
			var u: String = urls[next[0]]
			next[0] += 1
			var r := await _fetch(tile_host + "/" + "/".join(u.split("/").slice(-3)) if tile_host else u, "", 30)
			var img := Image.new()
			if not r.ok or img.load_png_from_buffer(r.body) != OK or img.get_size() != Vector2i(256, 256): failed[0] = true; break
			img.convert(Image.FORMAT_RGB8)
			out[u] = Marshalls.raw_to_base64(img.get_data())
			progress.emit("Elevation, %d of %d tiles" % [out.size(), urls.size()])
		open[0] -= 1
	for i: int in open[0]: worker.call()
	while open[0] > 0: await get_tree().process_frame
	return {} if failed[0] else out

## Builds a package from a file: OSM XML or Overpass JSON (also .gz), or a bundle of the web
## edition. Finished packages (.fmap) are copied.
func make_file(file: String) -> String:
	if not _begin(): return ""
	var path := await _file(file)
	busy = false
	return path
func _file(file: String) -> String:
	progress.emit("Reading " + file.get_file())
	await get_tree().process_frame
	if file.get_extension() == "fmap":
		if not MapPackage.new().open(file): error = "This map package cannot be read."; return ""
		DirAccess.make_dir_recursive_absolute(DIR)
		var to := DIR + file.get_file()
		if DirAccess.copy_absolute(file, to) != OK: error = "The map package cannot be copied."; return ""
		return to
	var b := FileAccess.get_file_as_bytes(file)
	if b.size() > 2 and b[0] == 0x1f and b[1] == 0x8b: b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if b.is_empty(): error = "The file cannot be read."; return ""
	var e := await _answer("extent", {}, b)
	if e.is_empty(): return ""
	return await _generate({ "lat": e.lat, "lon": e.lon, "half": mini(int(e.half), max_half()), "country": e.get("country"), "title": file.get_file().get_slice(".", 0).capitalize() }, b)

func _begin() -> bool:
	if busy: return false
	busy = true; error = ""; _cancelled = false
	return true

func _generate(o: Dictionary, osm: PackedByteArray) -> String:
	var slug: String = RegEx.create_from_string("[^a-z0-9]+").sub(str(o.title).to_lower(), "-", true).trim_prefix("-").trim_suffix("-")
	o.name = "%s-%d-%s" % [slug if slug else "map", 2 * o.half, ("%.3f,%.3f" % [o.lat, o.lon]).md5_text().left(5)]
	var t0 := Time.get_ticks_msec()
	var tick := Timer.new()
	add_child(tick)
	var say := func() -> void: progress.emit("Building streets and houses, %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	tick.timeout.connect(say); tick.start(1.0); say.call()
	var path: String = DIR + o.name + ".fmap"
	var r := await _run("generate", o, osm, path)
	tick.queue_free()
	if r.has("error"): error = _plain(r.error); return ""
	return path
func _answer(command: String, o: Dictionary, text := PackedByteArray()) -> Dictionary:
	var r := await _run(command, o, text)
	if r.has("error"): error = _plain(r.error); return {}
	var d: Variant = JSON.parse_string(r.files["answer"].get_string_from_utf8())
	return d if d is Dictionary else {}
func _plain(e: String) -> String:
	if e == "cancelled": return "Cancelled."
	push_warning("Map generator: " + e)
	return "The map cannot be built: %s." % e.get_slice("\n", 0).trim_prefix("Error: ")

## Runs a command of the generator; with `save`, its files become a package there.
func _run(command: String, o: Dictionary, text: PackedByteArray, save := "") -> Dictionary:
	if _cancelled: return { "error": "cancelled" }
	var source := FileAccess.get_file_as_string("res://assets/generator/generator.js")
	var options := JSON.stringify(o, "", false, true)
	if OS.has_feature("web"): _run_browser.call_deferred(source, command, options, text, save)
	else:
		_script = ClassDB.instantiate("OsmScript")
		_thread = Thread.new()
		_thread.start(_run_native.bind(_script, source, command, options, text, save))
	var r: Dictionary = await _done
	if _thread: _thread.wait_to_finish(); _thread = null
	_script = null
	return r
func _run_native(js: RefCounted, source: String, command: String, options: String, text: PackedByteArray, save: String) -> void:
	var r: Dictionary = js.run(source, command, options, text)
	_finish.call_deferred(_store(r, save) if save and r.has("files") else r)
func _finish(r: Dictionary) -> void: _done.emit(r)

const WORKER := """
window.felonyRun = (source, command, options, text, done) => {
	const tail = `
onmessage = async e => {
	try {
		const enc = new TextEncoder(), files = (await felony(...e.data)).map(f => ({ name: f.name, data: typeof f.data === 'string' ? enc.encode(f.data) : f.data }));
		postMessage({ files }, files.map(f => f.data.buffer));
	} catch (err) { postMessage({ error: String(err?.message ?? err) }); }
};`;
	const url = URL.createObjectURL(new Blob([source, tail], { type: 'text/javascript' }));
	const w = window.felonyWorker = new Worker(url);
	const end = r => { w.terminate(); URL.revokeObjectURL(url); done(r); };
	w.onmessage = m => end(m.data);
	w.onerror = m => end({ error: String(m.message ?? 'worker failed') });
	w.postMessage([command, options, text]);
};
"""
var _callback: JavaScriptObject    # has to stay alive
func _run_browser(source: String, command: String, options: String, text: PackedByteArray, save: String) -> void:
	JavaScriptBridge.eval(WORKER, true)
	_callback = JavaScriptBridge.create_callback(func(args: Array) -> void:
		var m: JavaScriptObject = args[0]
		var r := {}
		if m.files == null: r.error = str(m.error)
		else:
			r.files = {}
			for i: int in m.files.length: r.files[str(m.files[i].name)] = JavaScriptBridge.js_buffer_to_packed_byte_array(m.files[i].data)
		_done.emit(_store(r, save) if save and r.has("files") else r))
	JavaScriptBridge.get_interface("window").felonyRun(source, command, options, text.get_string_from_utf8(), _callback)

static func _store(r: Dictionary, path: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var z := ZIPPacker.new()
	var part := path + ".part"
	if z.open(part) != OK: return { "error": "The map cannot be saved" }
	z.compression_level = 3
	for n: String in r.files:
		if z.start_file(n) != OK or z.write_file(r.files[n]) != OK: z.close(); DirAccess.remove_absolute(part); return { "error": "The map cannot be saved" }
		z.close_file()
	z.close()
	if DirAccess.rename_absolute(part, path) != OK: return { "error": "The map cannot be saved" }
	return {}

## A GET, or a POST with a body: { ok, body, why }.
func _fetch(url: String, body: String, timeout: float, headers: Array = []) -> Dictionary:
	if _cancelled: return { "ok": false, "why": "cancelled" }
	var r := HTTPRequest.new()
	r.timeout = timeout; r.use_threads = not OS.has_feature("web")
	r.accept_gzip = true
	var proxy := RegEx.create_from_string("^(?:http://)?([^:/@]+):(\\d+)/?$").search(OS.get_environment("HTTPS_PROXY"))
	if proxy: r.set_https_proxy(proxy.get_string(1), int(proxy.get_string(2)))
	add_child(r); _requests.append(r)
	var h := PackedStringArray(headers)
	if not OS.has_feature("web"): h.append(AGENT)
	var out := { "ok": false, "why": "no connection", "body": PackedByteArray() }
	if r.request(url, h, HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET, body) == OK:
		var tick := Timer.new()
		r.add_child(tick)
		tick.timeout.connect(func() -> void: if r.get_downloaded_bytes() > 100000: progress.emit("Downloading, %.1f MB" % (r.get_downloaded_bytes() / 1048576.0)))
		tick.start(0.5)
		var a: Array = await r.request_completed
		out.ok = a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200
		out.body = a[3]
		if a[0] == HTTPRequest.RESULT_TIMEOUT: out.why = "no answer in time"
		elif a[0] == HTTPRequest.RESULT_SUCCESS: out.why = "HTTP %d" % a[1]
	_requests.erase(r)
	r.queue_free()
	return out
