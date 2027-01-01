class_name Lang
## German text. The English strings in the code and in story.json are the keys; lang/de.json holds
## the translations. What has no entry stays English.

const PATH := "res://lang/de.json"
const HUES := { "white": "weiß", "silver": "silbern", "grey": "grau", "black": "schwarz", "maroon": "dunkelrot", "red": "rot", "brown": "braun", "orange": "orangefarben",
	"olive": "olivgrün", "yellow": "gelb", "green": "grün", "teal": "türkisfarben", "navy": "dunkelblau", "blue": "blau", "purple": "violett", "pink": "rosafarben" }
## [word, neuter]
const NOUNS := { "car": ["Wagen", false], "van": ["Transporter", false], "bus": ["Bus", false], "truck": ["Laster", false], "tank": ["Panzer", false],
	"motorcycle": ["Motorrad", true], "bicycle": ["Fahrrad", true], "e-scooter": ["E-Scooter", false], "helicopter": ["Hubschrauber", false], "speedboat": ["Motorboot", true], "rowing boat": ["Ruderboot", true] }
## Article and ending of the adjective: masculine, neuter.
const CASES := { "der": ["der", "e", "das", "e"], "den": ["den", "en", "das", "e"], "dem": ["dem", "en", "dem", "en"], "ein": ["ein", "er", "ein", "es"], "dein": ["dein", "er", "dein", "es"], "einen": ["einen", "en", "ein", "es"], "car": ["", "er", "", "es"] }
static var _loaded := false

static func t(s: String) -> String: return TranslationServer.translate(s) if s else ""
static func german() -> bool: return TranslationServer.get_locale().begins_with("de")
## choice: "auto" follows the system.
static func apply(choice: String) -> void:
	if not _loaded:
		_loaded = true
		var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if all is Dictionary: take(all)
	TranslationServer.set_locale(("de" if OS.get_locale_language() == "de" else "en") if choice == "auto" else choice)
static var _de: Translation
static func take(all: Dictionary) -> void:
	if _de: TranslationServer.remove_translation(_de)
	_de = Translation.new()
	_de.locale = "de"
	for k: String in all: _de.add_message(k, all[k])
	TranslationServer.add_translation(_de)
## Puts a vehicle into a text: {car} in English; {der}, {den}, {dem}, {ein}, {einen} in German,
## with a capital at the start of a sentence: "{Der} steht da" -> "Der rote Wagen steht da".
static func vehicle(text: String, color: int, type: String) -> String:
	var hue := Jobs.color_name(color)
	var what := Game.type_name(type)
	if not german(): return text.replace("{car}", hue + " " + what)
	var noun: Array = NOUNS.get(what, [what, false])
	for k: String in CASES:
		var at := 2 if noun[1] else 0
		var full := ("%s %s%s %s" % [CASES[k][at], HUES.get(hue, hue), CASES[k][at + 1], noun[0]]).strip_edges()
		text = text.replace("{%s}" % k, full).replace("{%s}" % k.capitalize(), full.left(1).to_upper() + full.substr(1))
	return text
