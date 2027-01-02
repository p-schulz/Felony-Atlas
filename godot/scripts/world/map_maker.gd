class_name MapMaker
extends Node
## Makes map packages in the game: any place from the internet, or a file of OpenStreetMap data.
## The data comes from the game's own map server (docs/map-server.md), from the public ones when that
## does not answer, and from a cache when the place was asked for lately. OsmGenerator
## (godot/core/src/gen) does the work on a thread. Results land in user://maps/ and are ordinary packages from then on.

signal progress(text: String)

const DIR := "user://maps/"
static var kept := "user://cache/"   # answers of the servers
const KEEP_DAYS := 30
const KEEP_MB := 200
const CITIES := "res://cities/"      # map data that came with the game
## Which of server/queries/ the generator's question is. A new one gets the next number.
const QUERY := 5
## Road segments longer than this many metres are bent into curves; 0 keeps them straight.
const SMOOTH := 10.0
const FILES: Array[String] = ["osm", "xml", "json", "gz", "fmap"]

## Replaced by the tests.
static var tile_host := ""         # instead of the one the generator names
static var nominatim := "https://nominatim.openstreetmap.org/search"
static var pictures := "https://tile.openstreetmap.org/%d/%d/%d.png"
static var overpass: Array[String] = ["https://overpass-api.de/api/interpreter", "https://overpass.private.coffee/api/interpreter"]

static var _well := {}              # server -> [whether it answered, until when that counts (ms)]

var error := ""                    # why the last call gave nothing
var busy := false
var era := Era.TODAY                # what is built is built for this time
var _cancelled := false
var _gen: RefCounted               # OsmGenerator, while it works
var _thread: Thread
var _requests: Array[HTTPRequest] = []
var _asked := -10000

func cancel() -> void:
	if not busy: return
	_cancelled = true
	for r in _requests: r.cancel_request(); r.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())
	if _gen: _gen.cancel()
func _exit_tree() -> void:
	if _gen: _gen.cancel()
	if _thread and _thread.is_started(): _thread.wait_to_finish()

## Largest half extent on this device, in metres.
static func max_half() -> int: return 500 if Settings.light else 2000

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
	var lang := OS.get_locale_language()
	var key := "place-%s.json" % (lang + "|" + q.strip_edges().to_lower()).md5_text()
	var had := _recall(key)
	var known: Variant = JSON.parse_string(had.get_string_from_utf8()) if had else null
	if known is Dictionary and known: NetLog.note("map", "place known from before: " + key); return known
	progress.emit("Searching")
	var own := await up()
	if own:
		var s := await _fetch("%s/v1/search?lang=%s&text=%s" % [own, lang, q.strip_edges().uri_encode()], "", 30)
		var d: Variant = JSON.parse_string(s.body.get_string_from_utf8()) if s.ok else null
		if d is Dictionary:
			if not d.has("lat"): error = "No place of that name."; return {}
			_remember(key, s.body)
			return d
	# At most one question a second, as the service asks.
	var wait := _asked + 1100 - Time.get_ticks_msec()
	if wait > 0: await get_tree().create_timer(wait / 1000.0).timeout
	_asked = Time.get_ticks_msec()
	var r := await _fetch(nominatim + "?format=jsonv2&limit=1&addressdetails=1&q=" + q.strip_edges().uri_encode(), "", 20, ["Accept-Language: " + lang])
	if not r.ok: error = Lang.t("The place search does not answer (%s).") % r.why; return {}
	var l: Variant = JSON.parse_string(r.body.get_string_from_utf8())
	if not l is Array or l.is_empty(): error = "No place of that name."; return {}
	var a: Variant = l[0].get("address")
	var r2 := { "lat": str(l[0].lat).to_float(), "lon": str(l[0].lon).to_float(), "title": str(l[0].display_name).get_slice(",", 0), "country": a.get("country_code") if a is Dictionary else null }
	_remember(key, JSON.stringify(r2).to_utf8_buffer())
	return r2

## What lies at a point, as search() has it; its position for a name when nobody knows.
func name_at(lat: float, lon: float) -> Dictionary:
	var out := { "lat": lat, "lon": lon, "title": "%.4f, %.4f" % [lat, lon], "country": null }
	var lang := OS.get_locale_language()
	var key := "place-at-%s_%.3f_%.3f.json" % [lang, lat, lon]
	var b := _recall(key)
	if b.is_empty():
		var own := await up()
		var r := await _fetch("%s/v1/name?lang=%s&lat=%.5f&lon=%.5f" % [own, lang, lat, lon], "", 15) if own else { "ok": false }
		if r.ok: b = r.body
		else:
			r = await _fetch(nominatim.trim_suffix("search") + "reverse?format=jsonv2&zoom=12&addressdetails=1&lat=%.5f&lon=%.5f" % [lat, lon], "", 15, ["Accept-Language: " + lang])
			var l: Variant = JSON.parse_string(r.body.get_string_from_utf8()) if r.ok else null
			if l is Dictionary and l.has("display_name"):
				var a: Variant = l.get("address")
				b = JSON.stringify({ "title": l.name if l.get("name") else str(l.display_name).get_slice(",", 0), "country": a.get("country_code") if a is Dictionary else null }).to_utf8_buffer()
		if b: _remember(key, b)
	var d: Variant = JSON.parse_string(b.get_string_from_utf8()) if b else null
	if d is Dictionary and d.get("title"): out.title = d.title; out.country = d.get("country")
	return out
## A picture of the map (256 x 256, zoom, column, row) for choosing a place, or null. Only what somebody looks at, as its makers ask.
func picture(z: int, x: int, y: int) -> Image:
	var f := kept + "tiles/%d_%d_%d.png" % [z, x, y]
	var img := Image.new()
	if FileAccess.file_exists(f) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(f) < KEEP_DAYS * 86400.0 and img.load_png_from_buffer(FileAccess.get_file_as_bytes(f)) == OK: return img
	var own := await up()
	for url: String in ([own + "/v1/tile/%d/%d/%d"] if own else []) + [pictures]:
		var r := await _fetch(url % [z, x, y], "", 15)
		if not r.ok or img.load_png_from_buffer(r.body) != OK: continue
		DirAccess.make_dir_recursive_absolute(f.get_base_dir())
		var o := FileAccess.open(f, FileAccess.WRITE)
		if o: o.store_buffer(r.body); o.close()
		return img
	return null
## The oldest pictures go when there are too many.
static func tidy_pictures(most := 4000) -> void:
	var l: Array[Array] = []
	for n in DirAccess.get_files_at(kept + "tiles/"): l.append([FileAccess.get_modified_time(kept + "tiles/" + n), n])
	l.sort()
	for i in l.size() - most: DirAccess.remove_absolute(kept + "tiles/" + l[i][1])

## Downloads and builds the square around a place. Returns the package's path, or "".
func make_online(place: Dictionary, half: int, terrain: bool) -> String:
	if not _begin(): return ""
	var path := await _online(place, half, terrain)
	busy = false
	if _cancelled and path == "": error = "Cancelled."
	return path
func _online(place: Dictionary, half: int, terrain: bool) -> String:
	var o := { "lat": place.lat, "lon": place.lon, "half": half, "country": place.get("country"), "title": place.title }
	var plan: Dictionary = ClassDB.instantiate("OsmGenerator").plan(o)
	if plan.has("error"): error = _plain(plan.error); return ""
	var key := "map-%d-%.4f_%.4f_%d.osm" % [QUERY, place.lat, place.lon, half]
	var osm := _recall(key)
	var had := not osm.is_empty()
	var why := ""
	NetLog.note("map", "city of %d x %d m around %.5f, %.5f%s" % [half * 2, half * 2, place.lat, place.lon, ": map data known from before, %s" % NetLog.size(osm.size()) if had else ""])
	var own := await up() if not had else ""
	if own:
		progress.emit(Lang.t("Asking %s") % own.get_slice("/", 2))
		var r := await _fetch("%s/v1/map?lat=%.6f&lon=%.6f&half=%d&q=%d" % [own, place.lat, place.lon, half, QUERY], "", 230)
		if _cancelled: return ""
		if r.ok: osm = r.body
	for url in overpass:
		if osm: break
		var host := url.get_slice("/", 2)
		progress.emit(Lang.t("Asking %s") % host)
		var r := await _fetch(url, "data=" + str(plan.query).uri_encode(), 200, ["Content-Type: application/x-www-form-urlencoded"])
		if _cancelled: return ""
		if r.ok:
			var tail: String = r.body.slice(maxi(0, r.body.size() - 2000)).get_string_from_utf8()
			var bad := RegEx.create_from_string("(?i)\"remark\".*(runtime error|timed out|out of memory)").search(tail) != null
			if not bad and r.body.slice(0, 200).get_string_from_utf8().strip_edges().begins_with("{"): osm = r.body; break
			r.why = "server overloaded"
			NetLog.note("map", "%s: the answer is not whole, server overloaded" % host)
		why = "%s: %s" % [host, r.why]
	if osm.is_empty(): NetLog.note("map", "nobody gave map data"); error = Lang.t("No map data (%s).") % why; return ""
	if not had: _remember(key, osm)
	var tiles := {}
	if terrain:
		tiles = await _tiles(plan.tiles)
		if _cancelled: return ""
		if tiles.is_empty(): progress.emit("No elevation data, flat ground")
	o.has_buildings = true
	return await _generate(o, osm, tiles)

## The cities that came with the game and are not built yet: [{ id, title, country, lat, lon, half }].
static func cities() -> Array:
	var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(CITIES + "cities.json"))
	return l.filter(func(c: Dictionary) -> bool: return FileAccess.file_exists(CITIES + c.id + ".osm.gz")) if l is Array else []
## Builds one of them, without any network.
func make_city(c: Dictionary) -> String:
	if not _begin(): return ""
	progress.emit(Lang.t("Reading %s") % c.title)
	await get_tree().process_frame
	var osm := FileAccess.get_file_as_bytes(CITIES + c.id + ".osm.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var path := ""
	if osm.is_empty(): error = "The file cannot be read."
	else: path = await _generate({ "lat": c.lat, "lon": c.lon, "half": mini(int(c.half), max_half()), "country": c.country, "title": c.title, "has_buildings": true }, osm)
	busy = false
	if _cancelled and path == "": error = "Cancelled."
	return path

## The map server: the player's choice, else the one the game was published with; "" for none.
static func server() -> String:
	var s: String = Settings.get_value("map_server").strip_edges()
	if s == "": s = ProjectSettings.get_setting("felony/map_server", "")
	if s and not "://" in s: s = "https://" + s
	return s.trim_suffix("/")

## The same if it answers, else "": then the public ones are asked. Nobody waits for a dead one longer than a few seconds, and that once in five minutes.
func up() -> String:
	var s := server()
	if s == "": return ""
	if not _well.has(s) or Time.get_ticks_msec() > _well[s][1]:
		var r := await _fetch(s + "/v1/health", "", 5)
		if _cancelled: return ""
		_well[s] = [r.ok, Time.get_ticks_msec() + 300000]
		NetLog.note("map", "%s %s" % [s, "answers" if r.ok else "does not answer, the public servers are asked for five minutes"])
	return s if _well[s][0] else ""

# ---------- what was asked before ----------
static func _recall(name: String) -> PackedByteArray:
	var f := kept + name + ".gz"
	if not FileAccess.file_exists(f) or Time.get_unix_time_from_system() - FileAccess.get_modified_time(f) > KEEP_DAYS * 86400.0: return PackedByteArray()
	return FileAccess.get_file_as_bytes(f).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
static func _remember(name: String, data: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(kept)
	var o := FileAccess.open(kept + name + ".gz", FileAccess.WRITE)
	if o == null: return
	o.store_buffer(data.compress(FileAccess.COMPRESSION_GZIP)); o.close()
	# The oldest go when it gets too much.
	var l: Array[Array] = []
	var sum := 0
	for n in DirAccess.get_files_at(kept):
		if not (n.begins_with("map-") or n.begins_with("place-")): continue
		var size := FileAccess.get_size(kept + n)
		l.append([FileAccess.get_modified_time(kept + n), n, size]); sum += size
	l.sort()
	for q in l:
		if sum <= KEEP_MB * 1000000: break
		DirAccess.remove_absolute(kept + q[1]); sum -= q[2]

## Elevation tiles as RGB bytes, or nothing when one is missing.
func _tiles(urls: PackedStringArray) -> Dictionary:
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
			out[u] = img.get_data()
			progress.emit(Lang.t("Elevation, %d of %d tiles") % [out.size(), urls.size()])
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
	if _cancelled and path == "": error = "Cancelled."
	return path
func _file(file: String) -> String:
	progress.emit(Lang.t("Reading %s") % file.get_file())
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
	var e: Dictionary = ClassDB.instantiate("OsmGenerator").extent(b)
	if e.has("error"): error = _plain(e.error); return ""
	return await _generate({ "lat": e.lat, "lon": e.lon, "half": mini(int(e.half), max_half()), "country": e.get("country"), "title": file.get_file().get_slice(".", 0).capitalize() }, b)

func _begin() -> bool:
	if busy: return false
	busy = true; error = ""; _cancelled = false
	return true

func _generate(o: Dictionary, osm: PackedByteArray, tiles := {}) -> String:
	if _cancelled: return ""
	var slug: String = RegEx.create_from_string("[^a-z0-9]+").sub(str(o.title).to_lower(), "-", true).trim_prefix("-").trim_suffix("-")
	o.name = "%s-%d-%s" % [slug if slug else "map", 2 * o.half, ("%.3f,%.3f" % [o.lat, o.lon]).md5_text().left(5)]
	o.smooth = SMOOTH
	if era: o.name += "-" + era; o.era = era; o.merge(Era.of(era).generator())
	else: o.region = Region.generator(o.get("country"), o.lat, o.lon)
	var path: String = DIR + o.name + ".fmap"
	_gen = ClassDB.instantiate("OsmGenerator")
	_gen.begin(o, osm, tiles)
	var r := {}
	_thread = Thread.new()
	_thread.start(_work.bind(_gen, path))
	while _thread.is_alive():
		progress.emit(_gen.stage())
		await get_tree().process_frame
	r = _thread.wait_to_finish()
	_thread = null
	_gen = null
	if r.has("error"): error = _plain(r.error); return ""
	return path
func _work(gen: RefCounted, path: String) -> Dictionary:
	while gen.step(): pass
	return _store(gen.take(), path)
func _plain(e: String) -> String:
	if e == "cancelled": return "Cancelled."
	push_warning("Map generator: " + e)
	return Lang.t("The map cannot be built: %s.") % e

static func _store(r: Dictionary, path: String) -> Dictionary:
	if r.has("error"): return r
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

## What went wrong, for the log.
const RESULTS := { HTTPRequest.RESULT_CANT_CONNECT: "cannot connect", HTTPRequest.RESULT_CANT_RESOLVE: "name not found", HTTPRequest.RESULT_CONNECTION_ERROR: "connection broke",
	HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "TLS failed, the certificate perhaps", HTTPRequest.RESULT_NO_RESPONSE: "no response", HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED: "cannot be unpacked",
	HTTPRequest.RESULT_TIMEOUT: "no answer in time", HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: "redirected too often" }
## A GET, or a POST with a body: { ok, body, why }.
func _fetch(url: String, body: String, timeout: float, headers: Array = []) -> Dictionary:
	if _cancelled: return { "ok": false, "why": "cancelled" }
	var r := HTTPRequest.new()
	r.timeout = timeout; r.use_threads = true
	r.accept_gzip = true
	var proxy := RegEx.create_from_string("^(?:http://)?([^:/@]+):(\\d+)/?$").search(OS.get_environment("HTTPS_PROXY"))
	if proxy: r.set_https_proxy(proxy.get_string(1), int(proxy.get_string(2)))
	add_child(r); _requests.append(r)
	var h := PackedStringArray(headers)
	h.append("User-Agent: FelonyAtlas/%s (Godot game)" % ProjectSettings.get_setting("application/config/version", "0"))
	var out := { "ok": false, "why": "no connection", "body": PackedByteArray() }
	var what := ("POST " if body else "GET ") + url
	var since := Time.get_ticks_msec()
	if timeout > 60.0: NetLog.note("http", "%s, waiting up to %d s" % [what, int(timeout)])      # a long silence should not look like none
	if r.request(url, h, HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET, body) == OK:
		var tick := Timer.new()
		r.add_child(tick)
		tick.timeout.connect(func() -> void: if r.get_downloaded_bytes() > 100000: progress.emit(Lang.t("Downloading, %.1f MB") % (r.get_downloaded_bytes() / 1048576.0)))
		tick.start(0.5)
		var a: Array = await r.request_completed
		out.ok = a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200
		out.body = a[3]
		if a[0] == HTTPRequest.RESULT_TIMEOUT: out.why = "no answer in time"
		elif a[0] == HTTPRequest.RESULT_SUCCESS: out.why = "HTTP %d" % a[1]
		var said: String = "%d, %s" % [a[1], NetLog.size(out.body.size())] if a[0] == HTTPRequest.RESULT_SUCCESS else "cancelled" if _cancelled else RESULTS.get(a[0], "failed, %d" % a[0])
		if a[0] == HTTPRequest.RESULT_SUCCESS and a[1] != 200 and out.body: said += ", " + Packets.clean(out.body.slice(0, 300).get_string_from_utf8())
		NetLog.note("http", "%s: %s in %.1f s" % [what, said, (Time.get_ticks_msec() - since) / 1000.0])
	else: NetLog.note("http", what + ": not a usable address")
	_requests.erase(r)
	r.queue_free()
	return out
