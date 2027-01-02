class_name FakeNet
extends Node
## Stands in for the map services during the tests: answers every request on a local port with
## the test town, one place name and one elevation tile.

var log: Array[String] = []
var port := 0
var refuse := 0                    # so many requests get an error first
var _server := TCPServer.new()
var _open: Array[Dictionary] = []

func _ready() -> void:
	for p in range(18080, 18120): if _server.listen(p, "127.0.0.1") == OK: port = p; break
func _process(_dt: float) -> void:
	while _server.is_connection_available(): _open.append({ "s": _server.take_connection(), "b": PackedByteArray() })
	for c in _open.duplicate():
		var s: StreamPeerTCP = c.s
		s.poll()
		if s.get_status() != StreamPeerTCP.STATUS_CONNECTED: _open.erase(c); continue
		if s.get_available_bytes() > 0: c.b.append_array(s.get_data(s.get_available_bytes())[1])
		var t: String = c.b.get_string_from_ascii()
		var at := t.find("\r\n\r\n")
		if at < 0: continue
		var need := 0
		for l in t.left(at).split("\r\n"): if l.to_lower().begins_with("content-length:"): need = int(l.get_slice(":", 1))
		if c.b.size() < at + 4 + need: continue
		_open.erase(c)
		var path := t.get_slice(" ", 1)
		log.append(path + " " + t.substr(at + 4).left(80))
		var body := PackedByteArray()
		if path.begins_with("/search"): body = '[{"lat":"48.137","lon":"11.575","display_name":"Testheim, Bayern","address":{"country_code":"de"}}]'.to_utf8_buffer() if "Testheim" in path else "[]".to_utf8_buffer()
		elif path.begins_with("/reverse"): body = '{"name":"Testdorf","display_name":"Testdorf, Bayern","address":{"country_code":"de"}}'.to_utf8_buffer()
		elif path.ends_with("/v1/health"): body = '{"ok":true}'.to_utf8_buffer()
		elif path.ends_with(".png"): body = FileAccess.get_file_as_bytes("res://tests/elevation-tile.png")
		else: body = FileAccess.get_file_as_bytes("res://tests/overpass-test-town.json")
		var ok := refuse <= 0
		refuse -= 1
		s.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if ok else "429 Too Many Requests", body.size()]).to_ascii_buffer())
		s.put_data(body)
