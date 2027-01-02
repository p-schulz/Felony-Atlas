extends Node
## What the player chose, kept in user://settings.cfg. Defaults depend on the platform:
## phones start with the small map, no shadows and fewer lights.

signal changed(key: String)

const PATH := "user://settings.cfg"
const RADII: Array[int] = [150, 250, 400, 600, 0]
const SIZES: Array[int] = [100, 90, 80, 70, 60, 50]
## The picture of the comic pages: developer mode, Tools > Comic picture.
const COMIC := { "comic_brightness": 100, "comic_contrast": 100, "comic_saturation": 100, "comic_warmth": 0, "comic_vignette": 0, "comic_grain": 100, "comic_rain": 100, "comic_steps": 8, "comic_fps": 24 }
## The ink look (Options > Graphics > Ink look, or F6); percent of what is built in, and which inks.
const INKED := { "ink_brightness": 100, "ink_contrast": 100, "ink_saturation": 100, "ink_dark": 100, "ink_mid": 100, "ink_light": 100, "ink_half": 100, "ink_lift": 15, "ink_ground": 100,
	"ink_tint": "pages", "ink_accent": "red", "ink_red": 100, "ink_hue": 100, "ink_hatch": 100, "ink_wobble": 100 }
## A painted city (Era.paint): developer mode, Tools > Paint, or F6 while one plays there.
const PAINTED := { "deco_style": "city", "paint_brightness": 10, "paint_saturation": 100, "paint_windows": 100, "paint_far": 50 }
const LOOK := { "shade": 170, "brightness": 100, "contrast": 100, "saturation": 100 }
const RANGES := { "paint_brightness": [0, 100], "paint_saturation": [0, 200], "paint_windows": [0, 200], "paint_far": [0, 100], "ink_brightness": [60, 180], "ink_contrast": [50, 160], "ink_saturation": [0, 200], "ink_mid": [50, 160], "ink_light": [60, 145], "ink_half": [0, 200], "ink_lift": [0, 100], "ink_ground": [0, 200], "ink_red": [0, 160], "ink_dark": [0, 200], "ink_hatch": [0, 160], "ink_wobble": [0, 300], "ink_hue": [0, 200],
	"brightness": [60, 180], "contrast": [50, 160], "saturation": [0, 200], "shade": [50, 300], "pitch": [10, 85], "peek_size": [50, 250], "eyes_much": [20, 150], "hard_damage": [10, 200], "hard_police": [30, 200], "hard_time": [50, 300], "ink": [30, 200],
	"comic_brightness": [60, 180], "comic_contrast": [50, 160], "comic_saturation": [0, 200], "comic_warmth": [-100, 100], "comic_vignette": [0, 100], "comic_grain": [0, 300], "comic_rain": [20, 300] }   # sliders, in steps of 10 (pitch: 5)

const CHOICES := { "deco_style": ["city", "plate", "gouache"], "eyes": ["all", "protan", "deutan", "tritan"], "ink_tint": ["pages", "cold", "sepia", "grey", "petrol"], "ink_accent": ["red", "amber", "petrol", "violet", "none"], "inked": ["off", "films", "moves", "always"], "films": ["dark", "ink", "city"], "backdrops": ["drawn", "city"], "day_minutes": [6, 12, 24, 48, 120, 240, 480, 1440, 0], "ui_scale": [0.75, 0.9, 1.0, 1.15, 1.3, 1.5], "text_size": [100, 125, 150, 175, 200], "names": ["invented", "real"], "scenes": ["comic", "film", "dialog"], "intro": ["both", "comic", "film", "none"], "comic_steps": [4, 6, 8, 12, 24], "comic_fps": [12, 24, 30, 60], "fps": [0, 30, 60, 90, 120, 144], "scale3d": [50, 60, 75, 85, 100], "msaa": [0, 1, 2, 3], "shadow_size": [2048, 4096, 8192], "view": [25, 35, 50, 75, 100, 125, 150], "objects": [30, 50, 75, 100, 150, 200], "detail": ["low", "medium", "high", "ultra"] }

var light: bool = OS.has_feature("mobile")
var touch: bool = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
var values := {
	"map": "stuttgart-small" if light else "stuttgart",
	"theme": "street",                              # of menus, scanner and display, one of Look.ORDER
	"language": "auto",                             # or "en", "de"
	"traffic_radius": 150 if light else 250,        # m simulated around the view, 0 the whole map
	"fuel": false,
	"hard_damage": 100,                             # percent: what hurts the player,
	"hard_police": 100,                             # how fast stars come and how slowly they go,
	"hard_time": 100,                               # and the seconds one has for a job
	"clips": true,                                  # people walk, run and wait after animated clips; false: by formula
	"interiors": true,                              # doors lead into rooms; false: everything is settled at the door
	"scenes": "comic",                              # the story on comic pages; "film": its talks as films; "dialog": all in the dialog box
	"replay": true,                                 # keep the last seconds for the photo mode
	"size": 100,                                    # percent: vehicles and people against the city
	"time": "day",
	"day_minutes": 24,                              # how long a day takes; 0: the clock stands still
	"real_time": false,                             # the clock of the computer instead
	"weather": "cycle",
	"controls": "standard",                         # or "turn"
	"camera": "above",                              # or "tilt", "follow": tilted and turning with the player
	"pitch": 55,                                    # degrees below the horizon that the tilted camera looks
	"dev": false,                                   # developer mode: what is not finished can be reached
	"net_live": true,                               # developers: what goes over the network, also in the console
	"climb_all": false,                             # developers: up whole fronts of houses, not only walls and fences
	"event": "auto",                                # the festival: by the calendar, "none", or one of Seasons.ORDER
	"blood": false,
	"retro": false,
	"contact": not light,                           # soft dark where things meet; Forward+ only
	"sky": true,                                    # clouds, stars and moon behind the tilted camera
	"cloud_shadows": not light,                     # of the clouds, drifting over the city
	"mirrors": not light,                           # wet ground reflects the street; Forward+ only
	"style": "gritty",                              # or "clean": light and colours as they were
	"outline": true,                                # ink lines around cars, people and things
	"comic": true,                                  # words for sounds, ink, shaking
	"minimap": true,
	"glow": not touch,
	"classic": true,
	"shadows": not light,
	"traffic_shadows": false,                       # false: of all vehicles only the player's casts one
	"room_shadows": not light,                      # lamps indoors throw real ones; Forward+ with all lamps real
	"brightness": LOOK.brightness,
	"contrast": LOOK.contrast,                                # percent, of the finished picture
	"saturation": LOOK.saturation,
	"shade": LOOK.shade,                                   # percent: how dark shade is against sunlight
	"ink": 100,                                     # percent: how thick the outlines are
	"inked": "films",                               # the city drawn in ink like the comic pages: "off", before the story pages ("films"), what "moves", "always"
	"films": "dark",                                # films in the game: the light of Nocturne on black houses, "ink", or the "city" as it is
	"backdrops": "drawn",                           # behind the people on the story pages: drawn places, or this "city" (Stills)
	"leaves": "green",                              # until winter; season: blossom and autumn too
	"textures": "plain" if light else "fine",       # fine: relief, and full size on the desktop
	"lighting": "near" if light else "full",        # which lamps and headlights are real lights
	"ui_scale": 1.0,
	"text_size": 100,                               # percent: dialog, messages, orders
	"flashes": true,                                # false: nothing flickers or strobes
	"impact": true,                                 # the clock halts at a blow, colours drain at low health
	"eyes": "all",                                  # which colours they see: "all", or without red, green, blue: "protan", "deutan", "tritan"
	"eyes_much": 100,                               # percent of the correction
	"swap_ab": false,                               # in menus: B selects and A goes back, as on Nintendo's
	"rumble": true,                                 # controllers and phones
	"peek": "open",                                 # a house that hides the player: "open" (a round window), "shift" (the camera moves)
	"peek_size": 100,                               # % of the radius of that window, and of the one in tree crowns
	"shake": true,                                  # the camera, at a bang
	"names": "invented",                            # of shops and firms, or "real" as on the map
	"map_server": "",                               # instead of the one the game was published with
	"keys": {}, "pad": {},                          # see Keys
	"fullscreen": false,
	"vsync": true,
	"fps": 0,                                       # at most so many pictures a second, 0: as many as there are
	"scale3d": 100,                                 # percent of the resolution the city is drawn in
	"msaa": 1 if light else 2,                      # smooth edges: 0 off, then 2, 4, 8 samples
	"shadow_size": 2048 if light else 4096,
	"view": 100,                                    # percent of the distance at which streets are there
	"objects": 100,                                 # percent of the distance at which vehicles, people, plants and things are drawn
	"detail": "medium" if light else "high",        # how soon they get simpler meshes, see detail_scale()
	"show_fps": false,
	"perf": "off",                                  # the profiler on the screen: off, short, full
	"party_size": 4, "party_who": "friends", "party_rule": "friendly",      # a session: how many, "friends" or "invited", "friendly" or "open"
	"setup": false,                                 # the questions of the first start are answered
	"sound": true,
	"effects": true,                                # everything but radio, music and the menu
	"echo": true,                                   # in tunnels, stations and halls
	"muffle": true,                                 # the street from indoors, everything under water
	"passing": true,                                # vehicles rush past: pitch and air
	"chase": true,                                  # music while the police are after the player
	"radio": true,
	"intro": "both",                                # what a new world begins with: comic pages, a short film, both, "none"
	"music": true,                                  # on the title screen
	"volume": 80,                                   # percent
}
## Tests and command line runs change settings without keeping them.
var volatile := false
## Nothing was kept yet: the very first start.
var fresh := true

func _init() -> void:
	values.merge(COMIC); values.merge(INKED); values.merge(PAINTED)
	var born := values.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		fresh = false
		values.setup = true                      # unless the file says otherwise: from before there were questions
		for k: String in values:
			var v: Variant = cfg.get_value("game", k, values[k])
			if typeof(v) == typeof(values[k]): values[k] = v
		if cfg.get_value("game", "scenes", "") is bool and not cfg.get_value("game", "scenes"): values.scenes = "dialog"      # it was a switch once
		if cfg.get_value("game", "intro", "") is bool: values.intro = "none" if not cfg.get_value("game", "intro") else "both" if values.scenes == "comic" else "film"
		# There was a switch for Christmas alone. Who had it off in December wants none of this.
		if not cfg.has_section_key("game", "event") and cfg.get_value("game", "xmas", true) == false and Seasons.today() in ["xmas", "newyear"]: values.event = "none"
	values.keys = _ints(values.keys); values.pad = _ints(values.pad)
	if values.event not in ["auto", "none"] and values.event not in Seasons.ORDER: values.event = "auto"
	for k: String in CHOICES: if not values[k] in CHOICES[k]: values[k] = born[k]
	if not values.traffic_radius in RADII: values.traffic_radius = 250
	if not values.size in SIZES: values.size = 100
	for k: String in RANGES: values[k] = clampi(values[k], RANGES[k][0], RANGES[k][1])
	if not values.perf in ["off", "short", "full"]: values.perf = "off"
	if not values.textures in ["plain", "fine"]: values.textures = "plain"
	if not values.lighting in ["near", "full"]: values.lighting = "near"
	if not values.camera in ["above", "tilt", "follow"]: values.camera = "above"
	if not values.theme in Look.ORDER: values.theme = "street"
	if not values.language in ["auto", "en", "de"]: values.language = "auto"
func painted() -> Array: return PAINTED.keys().map(get_value)
static func _ints(d: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in d: if (k is String or k is int) and d[k] is int: out[k] = d[k]
	return out
func _ready() -> void: Lang.apply(values.language); Look.wear(values.theme); _see()
## The last layer of all: colours for eyes that miss some. Not there at all as long as nobody needs it.
var _eyes: CanvasLayer
func _see() -> void:
	var kind: int = CHOICES.eyes.find(values.eyes)
	if kind == 0:
		if _eyes: _eyes.queue_free(); _eyes = null
		return
	if not _eyes:
		_eyes = CanvasLayer.new(); _eyes.layer = 120
		var r := ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.material = ShaderMaterial.new(); r.material.shader = load("res://shaders/eyes.gdshader")
		_eyes.add_child(r); add_child(_eyes)
	var m: ShaderMaterial = _eyes.get_child(0).material
	m.set_shader_parameter("kind", kind); m.set_shader_parameter("much", values.eyes_much / 100.0)

## On and off so many times a second; slowly for whoever wants nothing to flash.
func blink(hz: float) -> bool: return fmod(Time.get_ticks_msec() / 1000.0 * (hz if values.flashes else minf(hz, 0.5)), 1.0) < 0.5
## Letters of text one has to read in time.
func letters(px: float) -> int: return roundi(px * values.text_size / 100.0)

## LEVEL OF DETAIL in the options: how much further away than usual meshes stay fine.
const DETAIL := { "low": 0.5, "medium": 0.75, "high": 1.0, "ultra": 1.6 }
func detail_scale() -> float: return DETAIL[values.detail]
## m to which vehicles, people and street furniture are drawn.
func object_reach() -> float: return (160.0 if light else 260.0) * values.objects / 100.0

func get_value(key: String) -> Variant: return values[key]

func put(key: String, value: Variant) -> void:
	if values[key] == value: return
	values[key] = value
	if key == "language": Lang.apply(value)
	if key in ["eyes", "eyes_much"]: _see()
	if key in ["language", "theme"]: Look.wear(values.theme)
	changed.emit(key)
	if volatile: return
	var cfg := ConfigFile.new()
	for k: String in values: cfg.set_value("game", k, values[k])
	cfg.save(PATH)
