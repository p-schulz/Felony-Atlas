class_name Era
extends RefCounted
## Another time for a city. What there is of it lies in eras/<id>.json: what the map generator does
## differently (the shape, kept in the map package) and how things look (the skin, put on when the
## package is loaded). A package without an era is today, and for today nothing at all is changed.
## Experimental: only offered in developer mode. docs/eras-plan.md

const DIR := "res://eras/"
const TODAY := ""

## The one of the city that is loaded.
static var now := Era.new()
static var _read := {}             # id -> Era

var id := TODAY
var data := {}

## All there are, today first.
static func all() -> Array[Era]:
	var l: Array[Era] = [Era.new()]
	if not ClassDB.class_has_method("OsmAgentView", "set_hover"): return l      # a library from before
	for f in DirAccess.get_files_at(DIR): if f.get_extension() == "json": l.append(of(f.get_basename()))
	return l
## Today for one that this version does not know.
static func of(name: String) -> Era:
	if name == TODAY or not name.is_valid_filename(): return Era.new()
	if not _read.has(name):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + name + ".json")) if FileAccess.file_exists(DIR + name + ".json") else null
		var e := Era.new()
		if d is Dictionary: e.id = name; e.data = d
		_read[name] = e
	return _read[name]
static func known(name: String) -> bool: return name == TODAY or of(name).id == name
## May a world of that time be played here and now?
static func allowed(name: String) -> bool: return name == TODAY or Settings.get_value("dev") and known(name)

func title() -> String: return data.get("name", "TODAY")
func about() -> String: return data.get("about", "")
func generator() -> Dictionary: return data.get("generator", {})
func surfaces() -> Dictionary: return data.get("surfaces", {})
func cars() -> Dictionary: return data.get("cars", {})
## Ten colours in place of Game.CAR_COLORS, or none.
func car_colours() -> PackedInt32Array:
	var a := PackedInt32Array()
	for c: String in cars().get("colours", []): a.append(c.hex_to_int())
	return a
func car_colour(c: int) -> int:
	var i := Game.CAR_COLORS.find(c)
	return car_colours()[i] if i >= 0 and cars().has("colours") else c
## A city that is painted: colours and measures for shaders/paint.gdshaderinc. Empty: it is built.
func paint() -> Dictionary: return data.get("paint", {})
func number(k: String, usual: float) -> float: return data.get(k, usual)
## Colours of the street lamps, or none for the usual one.
func lamps() -> Array: return data.get("lamps", []).map(func(c: String) -> Color: return Color(c))
func weather() -> Dictionary: return data.get("weather", {})
## What the table of daylight says otherwise at a height of the sun, in whole degrees.
func light(e: float) -> Dictionary: return data.get("light", {}).get(str(roundi(e)), {})
