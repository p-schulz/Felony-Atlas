class_name Packets
## Every message between the players: its number, its layout, its limits. Written and read here and
## nowhere else. What does not fit exactly is thrown away, not repaired: it may come from anyone.

const PROTOCOL := 3                # counts up whenever a layout changes

enum { HELLO = 1, NO, WELCOME, READY, ROSTER, STATE, CLOCK, CHAT, TOOK, LEFT, BUMP, PING, PONG, BYE,
	CITY, WITH, GONE, DENY, SCARE, LEVER, FELL, SHOT, BLAST, FIRE, BROKE, HARM, KEEP, NEWS, SQUAD, HEAT, GIVE, MARK, JOB, DID, HORN }

## Names of the fields and what they are: u8, u16, u32, i32, f32, unit (0 .. 1 in a byte), turn (an angle),
## cm (-327 .. 327 in hundredths), s<n> (text of at most n letters), raw (bytes, for core/src/traffic/net_feed.cpp),
## or a list: [layout, most].
const CAR: Array[Array] = [["type", "u8"], ["color", "u32"], ["L", "cm"], ["W", "cm"], ["H", "cm"], ["pitch", "turn"], ["roll", "turn"], ["turret_yaw", "turn"], ["gait", "f32"],
	["dents", "u16"], ["glass", "u8"], ["torn", "u16"], ["service", "u8"], ["brake", "u8"], ["door", "cm"], ["is", "u8"], ["whole", "unit"]]
const BODY: Array[Array] = [["slot", "u8"], ["t", "u32"], ["flags", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["yaw", "turn"], ["vx", "cm"], ["vy", "cm"], ["shirt", "u32"],
	["pace", "unit"], ["course", "turn"], ["gait", "f32"], ["aim", "u8"], ["move", "u8"], ["strike", "unit"], ["act", "cm"], ["into", "cm"], ["ride", "u8"], ["fall", "unit"], ["health", "unit"], ["heat", "u8"], ["gun", "u8"], ["aboard", "u8"], ["car", [CAR, 1]]]
const AMMO: Array[Array] = [["gun", "u8"], ["n", "i32"]]
const KEPT: Array[Array] = [["money", "i32"], ["jacket", "u32"], ["health", "unit"], ["armour", "unit"], ["gun", "u8"], ["ammo", [AMMO, 16]]]
const SPOT: Array[Array] = [["x", "f32"], ["y", "f32"], ["h", "f32"], ["done", "u8"], ["text", "s80"]]
const ALL := {
	HELLO: [["protocol", "u16"], ["version", "s16"]],
	NO: [["why", "u8"]],
	WELCOME: [["slot", "u8"], ["map", "s64"], ["title", "s80"], ["mark", "s32"], ["half", "f32"], ["seed", "u32"], ["size", "u8"], ["classic", "u8"], ["fuel", "u8"], ["rule", "u8"], ["kept", [KEPT, 1]], ["x", "f32"], ["y", "f32"], ["h", "f32"]],
	READY: [],
	ROSTER: [["list", [[["slot", "u8"], ["name", "s32"], ["here", "u8"], ["ping", "u16"], ["squad", "u8"], ["leads", "u8"]], 8]]],
	STATE: [["list", [BODY, 8]]],
	CLOCK: [["day", "u16"], ["hour", "f32"], ["minutes", "u16"], ["festival", "u8"], ["state", "u8"], ["rain", "unit"], ["fog", "unit"], ["snow", "unit"], ["wet", "unit"], ["puddles", "unit"], ["cover", "unit"]],
	CHAT: [["from", "u8"], ["to", "u8"], ["text", "s160"]],
	TOOK: [["id", "i32"]],
	LEFT: [["id", "i32"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["yaw", "turn"], ["wreck", "u8"], ["car", [CAR, 1]]],
	BUMP: [["to", "u8"], ["from", "u8"], ["id", "i32"], ["x", "cm"], ["y", "cm"], ["spin", "cm"]],
	PING: [["t", "u32"]],
	PONG: [["t", "u32"]],
	BYE: [["why", "u8"]],
	# From here on `slot` is who says it, set by the host, and `to`, where there is one, who it is for: shared.gd, squad.gd, together.gd.
	CITY: [["raw", "raw"]],
	WITH: [["slot", "u8"], ["raw", "raw"]],
	GONE: [["slot", "u8"], ["id", "i32"], ["man", "u8"]],
	DENY: [["id", "i32"], ["what", "u8"]],
	SCARE: [["slot", "u8"], ["x", "f32"], ["y", "f32"], ["r", "u8"], ["secs", "u8"]],
	LEVER: [["slot", "u8"], ["id", "i32"], ["do", "u8"], ["lever", "cm"], ["turn", "cm"]],
	FELL: [["slot", "u8"], ["id", "i32"], ["man", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["yaw", "turn"], ["ux", "cm"], ["uy", "cm"], ["power", "cm"], ["at", "cm"], ["state", "u8"], ["ride", "u8"], ["gait", "f32"], ["shirt", "u8"], ["hex", "i32"], ["size", "cm"], ["burns", "u8"]],
	SHOT: [["slot", "u8"], ["gun", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["to", [[["x", "f32"], ["y", "f32"], ["h", "f32"]], 8]]],
	BLAST: [["slot", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["r", "cm"], ["dmg", "u16"], ["how", "u8"]],
	FIRE: [["slot", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["r", "cm"], ["secs", "u8"]],
	BROKE: [["slot", "u8"], ["quiet", "u8"], ["list", [[["x", "f32"], ["y", "f32"], ["vx", "cm"], ["vy", "cm"], ["speed", "cm"]], 120]]],
	HARM: [["slot", "u8"], ["to", "u8"], ["what", "u8"], ["id", "i32"], ["dmg", "u16"], ["power", "cm"], ["x", "f32"], ["y", "f32"], ["burns", "u8"]],
	KEEP: KEPT,
	NEWS: [["slot", "u8"], ["what", "u8"], ["by", "u8"]],
	SQUAD: [["slot", "u8"], ["to", "u8"], ["do", "u8"]],
	HEAT: [["slot", "u8"], ["to", "u8"], ["heat", "cm"], ["x", "f32"], ["y", "f32"]],
	GIVE: [["slot", "u8"], ["to", "u8"], ["n", "u32"]],
	MARK: [["slot", "u8"], ["to", "u8"], ["on", "u8"], ["x", "f32"], ["y", "f32"]],
	JOB: [["slot", "u8"], ["to", "u8"], ["state", "u8"], ["title", "s48"], ["text", "s120"], ["i", "u8"], ["n", "u8"], ["left", "u16"], ["reward", "i32"], ["spots", [SPOT, 4]]],
	DID: [["slot", "u8"], ["to", "u8"], ["what", "u8"], ["n", "u8"]],
	HORN: [["slot", "u8"], ["x", "f32"], ["y", "f32"], ["h", "f32"], ["yaw", "turn"], ["type", "u8"]],
}
const BIGGEST := 4096              # bytes; no message comes near it

static func write(kind: int, d := {}) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(kind)
	_lay(b, ALL[kind], d)
	return b.data_array
static func _lay(b: StreamPeerBuffer, layout: Array, d: Dictionary) -> void:
	for f: Array in layout:
		var v: Variant = d.get(f[0], 0)
		if f[1] is Array:
			var l: Array = v if v is Array else []
			var n := mini(l.size(), f[1][1])
			b.put_u8(n)
			for i in n: _lay(b, f[1][0], l[i])
			continue
		match f[1]:
			"u8": b.put_u8(clampi(int(v), 0, 255))
			"u16": b.put_u16(clampi(int(v), 0, 65535))
			"u32": b.put_u32(int(v) & 0xffffffff)
			"i32": b.put_32(clampi(int(v), -0x80000000, 0x7fffffff))
			"f32": b.put_float(v)
			"unit": b.put_u8(clampi(roundi(float(v) * 255.0), 0, 255))
			"turn": b.put_u16(roundi(fposmod(float(v), TAU) / TAU * 65536.0) & 65535)
			"cm": b.put_16(clampi(roundi(float(v) * 100.0), -32767, 32767))
			"raw": var r: PackedByteArray = v if v is PackedByteArray else PackedByteArray(); b.put_u16(r.size()); b.put_data(r)
			_:
				var s := clean(str(v)).left(int(f[1].substr(1))).to_utf8_buffer()
				b.put_u16(s.size()); b.put_data(s)

## { kind, ... } or empty if it is not a message.
static func read(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > BIGGEST: return {}
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var kind := b.get_u8()
	if not ALL.has(kind): return {}
	var out := {}
	if not _take(b, ALL[kind], out) or b.get_available_bytes() != 0: return {}
	out.kind = kind
	return out
const WIDE := { "u8": 1, "u16": 2, "u32": 4, "i32": 4, "f32": 4, "unit": 1, "turn": 2, "cm": 2 }
static func _take(b: StreamPeerBuffer, layout: Array, out: Dictionary) -> bool:
	for f: Array in layout:
		if f[1] is Array:
			if b.get_available_bytes() < 1: return false
			var n := b.get_u8()
			if n > f[1][1]: return false
			var l: Array[Dictionary] = []
			for i in n:
				var q := {}
				if not _take(b, f[1][0], q): return false
				l.append(q)
			out[f[0]] = l
			continue
		if b.get_available_bytes() < WIDE.get(f[1], 2): return false
		match f[1]:
			"u8": out[f[0]] = b.get_u8()
			"u16": out[f[0]] = b.get_u16()
			"u32": out[f[0]] = b.get_u32()
			"i32": out[f[0]] = b.get_32()
			"f32":
				var v := b.get_float()
				if not is_finite(v) or absf(v) > 1e5: return false
				out[f[0]] = v
			"unit": out[f[0]] = b.get_u8() / 255.0
			"turn": out[f[0]] = wrapf(b.get_u16() / 65536.0 * TAU, -PI, PI)
			"cm": out[f[0]] = b.get_16() / 100.0
			"raw":
				var n := b.get_u16()
				if n > 1300 or n > b.get_available_bytes(): return false
				out[f[0]] = b.get_data(n)[1] if n else PackedByteArray()
			_:
				var most := int(f[1].substr(1))
				var n := b.get_u16()
				if n > most * 4 or n > b.get_available_bytes(): return false
				var s: PackedByteArray = b.get_data(n)[1] if n else PackedByteArray()
				if not _is_text(s): return false
				var t := s.get_string_from_utf8()
				if t.length() > most: return false
				out[f[0]] = clean(t)
	return true
## Well-formed UTF-8 (Godot would fill the log with complaints otherwise).
static func _is_text(s: PackedByteArray) -> bool:
	var i := 0
	while i < s.size():
		var c := s[i]
		var more := 0 if c < 0x80 else 1 if c >= 0xc2 and c < 0xe0 else 2 if c >= 0xe0 and c < 0xf0 else 3 if c >= 0xf0 and c < 0xf5 else -1
		if more < 0 or c == 0 or i + more >= s.size(): return false
		for k in more: if s[i + 1 + k] & 0xc0 != 0x80: return false
		if more > 1:
			var code := c & (0x0f if more == 2 else 0x07)
			for k in more: code = code << 6 | s[i + 1 + k] & 0x3f
			if code < (0x800 if more == 2 else 0x10000) or code > 0x10ffff or code >= 0xd800 and code < 0xe000: return false
		i += 1 + more
	return true
## Without line breaks and without the signs that turn the direction of what follows.
static func clean(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 32 or c >= 0x7f and c < 0xa0 or c >= 0x200b and c <= 0x200f or c >= 0x2028 and c <= 0x202e or c >= 0x2060 and c <= 0x206f or c == 0xfeff: continue
		out += s[i]
	return out.strip_edges()
