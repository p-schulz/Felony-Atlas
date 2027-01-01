class_name MapIcons
## The pictures for places and things on both maps, from one sheet (tools/make-map-icons.py draws it).

const NAMES := ["garage", "guns", "food", "medic", "clothes", "jewel", "house", "race", "firm", "office", "depot", "station", "clinic", "stop", "bank", "trader",
	"fuel", "rank", "wash", "buyer", "bar", "barber", "pizza", "coffee", "bread", "ice", "fish", "bowl", "basket", "beer", "music", "film", "dice", "gym", "laundry", "theatre", "needle",
	"heli", "boat", "taxi", "siren", "sight", "metro", "event", "money", "tank", "phone", "goal", "cctv", "mall"]
## What the sign over the door says, where that is more than the kind of place.
const SIGNS := { "PIZZA": "pizza", "CAFE": "coffee", "BAKERY": "bread", "WAFFLES": "bread", "ICE": "ice", "SUSHI": "fish", "FISH": "fish", "NOODLES": "bowl", "ASIA": "bowl", "MARKET": "basket", "24/7": "basket", "KIOSK": "basket",
	"PUB": "beer", "CLUB": "music", "CINEMA": "film", "CASINO": "dice", "GYM": "gym", "LAUNDRY": "laundry", "THEATRE": "theatre", "HAIR": "barber", "TATTOO": "needle", "BAR": "bar" }
const CELL := 128.0
const SHEET := preload("res://assets/icons/map.svg")
## On the small map the first of these come on top.
const RANK := ["house", "mall", "garage", "race", "station", "guns", "clinic", "bank", "fuel", "firm", "office", "depot", "trader", "buyer", "stop", "rank", "wash", "jewel", "medic", "barber", "clothes", "bar", "food"]

static func of(q: Dictionary) -> String: return SIGNS.get(q.word, q.kind) if q.kind in ["food", "bar", "firm"] else q.kind
## The item it is drawn on should filter with mipmaps (ready()).
static func ready(on: CanvasItem) -> void: on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
static func draw(on: CanvasItem, name: String, at: Vector2, px: float, tint := Color.WHITE) -> void:
	var i := maxi(0, NAMES.find(name))
	on.draw_texture_rect_region(SHEET, Rect2(at - Vector2(px, px) / 2.0, Vector2(px, px)), Rect2(Vector2(i % 8, i / 8) * CELL, Vector2(CELL, CELL)), tint)
