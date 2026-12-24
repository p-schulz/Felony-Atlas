extends Node
## What the player chose, kept in user://settings.cfg. Defaults depend on the platform:
## phones and browsers start with the small map, no shadows and fewer lights.

signal changed(key: String)

const PATH := "user://settings.cfg"
const RADII: Array[int] = [150, 250, 400, 600, 0]
const SIZES: Array[int] = [100, 90, 80, 70, 60, 50]
const LOOK := { "shade": 170, "contrast": 100, "saturation": 100 }
const RANGES := { "contrast": [50, 160], "saturation": [0, 200], "shade": [50, 300], "pitch": [35, 85] }   # sliders, in steps of 10 (pitch: 5)

var light: bool = OS.has_feature("mobile") or OS.has_feature("web")
var touch: bool = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
var values := {
	"map": "stuttgart-small" if light else "stuttgart",
	"language": "auto",                             # or "en", "de"
	"traffic_radius": 150 if light else 250,        # m simulated around the view, 0 the whole map
	"fuel": false,
	"replay": true,                                 # keep the last seconds for the photo mode
	"size": 100,                                    # percent: vehicles and people against the city
	"time": "day",
	"weather": "cycle",
	"controls": "standard",                         # or "turn"
	"camera": "above",                              # or "tilt", "follow": tilted and turning with the player
	"pitch": 55,                                    # degrees below the horizon that the tilted camera looks
	"xmas": false,
	"xmas_season": 0,                               # the winter the switch was set for
	"blood": false,
	"retro": false,
	"contact": not light,                           # soft dark where things meet; Forward+ only
	"mirrors": not light,                           # wet ground reflects the street; Forward+ only
	"style": "gritty",                              # or "clean": light and colours as they were
	"outline": true,                                # ink lines around cars, people and things
	"comic": true,                                  # words for sounds, ink, shaking
	"minimap": true,
	"glow": not touch,
	"classic": true,
	"shadows": not light,
	"contrast": LOOK.contrast,                                # percent, of the finished picture
	"saturation": LOOK.saturation,
	"shade": LOOK.shade,                                   # percent: how dark shade is against sunlight
	"leaves": "green",                              # season: blossom, autumn and bare branches
	"textures": "plain" if light else "fine",       # fine: relief, and full size on the desktop
	"lighting": "near" if light else "full",        # which lamps and headlights are real lights
	"ui_scale": 1.0,
	"sound": true,
	"radio": true,
	"intro": true,                                  # a new world begins with a short film
	"music": true,                                  # on the title screen
	"volume": 80,                                   # percent
}
## Tests and command line runs change settings without keeping them.
var volatile := false

func _init() -> void:
	var d := Time.get_date_dict_from_system()
	var season: int = d.year if d.month == 12 else d.year - 1
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k: String in values:
			var v: Variant = cfg.get_value("game", k, values[k])
			if typeof(v) == typeof(values[k]): values[k] = v
	# Christmas mode is on by itself from December to Epiphany, once per winter.
	var advent: bool = d.month == 12 or (d.month == 1 and d.day <= 6)
	if advent and values.xmas_season != season:
		values.xmas = true
		values.xmas_season = season
	elif not advent and values.xmas_season != season and values.xmas:
		values.xmas = false
	if not values.traffic_radius in RADII: values.traffic_radius = 250
	if not values.size in SIZES: values.size = 100
	for k: String in RANGES: values[k] = clampi(values[k], RANGES[k][0], RANGES[k][1])
	if not values.textures in ["plain", "fine"]: values.textures = "plain"
	if not values.lighting in ["near", "full"]: values.lighting = "near"
	if not values.camera in ["above", "tilt", "follow"]: values.camera = "above"
	if not values.language in ["auto", "en", "de"]: values.language = "auto"
func _ready() -> void: Lang.apply(values.language)

func get_value(key: String) -> Variant: return values[key]

func put(key: String, value: Variant) -> void:
	if values[key] == value: return
	values[key] = value
	if key == "language": Lang.apply(value)
	changed.emit(key)
	if volatile: return
	var cfg := ConfigFile.new()
	for k: String in values: cfg.set_value("game", k, values[k])
	cfg.save(PATH)
