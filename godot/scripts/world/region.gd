class_name Region
## How a part of the world builds: regions/<id>.json. The walls, roofs and heights of houses the map says
## nothing about, cornices, porches, water tanks (core/src/gen/region.cpp), and what the game adds when a city is
## loaded: fire escapes, air conditioners, the colour of taxis. A file names its countries and may have places
## with ways of their own ("only": nothing but those, the rest of the country is as ever). Where there is none, houses are as ever. Another time (Era) has no regions.

const DIR := "res://regions/"
const TAXI := 0xe9deb4

static var now := {}               # of the city that is loaded
static var _all: Array = []

## { kinds, streets, taxi, fronts } for a place; empty: none. Places go over their country, kind by kind.
static func of(country: Variant, lat: float, lon: float) -> Dictionary:
	if _all.is_empty(): for f in DirAccess.get_files_at(DIR): if f.get_extension() == "json":
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + f))
		if d is Dictionary: d.id = f.get_basename(); _all.append(d)
	for d: Dictionary in _all: if str(country) in d.countries:
		var r := d.duplicate(true); r.erase("places")
		var found := false
		for k: String in ["kinds", "streets"]: if not r.has(k): r[k] = {}
		for p: Dictionary in d.get("places", []):
			if p.get("country", country) != country: continue
			if p.has("area"):
				if not Geometry2D.is_point_in_polygon(Vector2(lon, lat), PackedVector2Array(p.area.map(func(q: Array) -> Vector2: return Vector2(q[1], q[0])))): continue
			elif p.has("at") and Vector2((lat - p.at[0]) * 110.574, (lon - p.at[1]) * 111.32 * cos(deg_to_rad(lat))).length() > p.km: continue
			r.name = p.name; found = true
			for k: String in p.get("kinds", {}): r.kinds[k] = r.kinds.get(k, {}).merged(p.kinds[k], true)
			for k: String in ["streets", "fronts", "trees"]: r[k] = r.get(k, {}).merged(p.get(k, {}), true)
			for k: String in ["taxi", "red_roofs"]: if p.has(k): r[k] = p[k]
			break
		if d.get("only") and not found: return {}
		return r
	return {}
## What the generator wants to know, as text; "": nothing.
static func generator(country: Variant, lat: float, lon: float) -> String:
	var r := of(country, lat, lon)
	if r.is_empty(): return ""
	r.streets.taxi = taxi(r)
	return JSON.stringify({ "kinds": r.kinds, "streets": r.streets, "arena": r.get("arena") })
static func taxi(r := now) -> int: return r.taxi.hex_to_int() if r.has("taxi") else TAXI
