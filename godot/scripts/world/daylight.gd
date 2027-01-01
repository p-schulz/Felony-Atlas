class_name Daylight
## Sun position, times of day and the light they make (port of web/src/sun.js and the lighting
## table of web/src/lighting.js). Colours here are linear.

const PRESETS: Array[String] = ["dawn", "day", "dusk", "night"]
# Over the sun's elevation in degrees. sky: zenith, middle, horizon.
const KEYS := [
	{ "e": -14.0, "sun": "9fb3ea", "sun_i": 0.0, "hs": "3a4a78", "hg": "14141c", "hi": 0.8, "ex": 1.2, "sky": ["03050c", "0b1226", "1a2240"], "fog": "0c1222", "night": 1.0 },
	{ "e": -7.0, "sun": "9fb3ea", "sun_i": 0.0, "hs": "46528a", "hg": "1a1a24", "hi": 0.82, "ex": 1.18, "sky": ["070b1e", "1c2450", "3d3a66"], "fog": "1e2240", "night": 0.95 },
	{ "e": -2.0, "sun": "ff7040", "sun_i": 0.0, "hs": "9a86b8", "hg": "3a3040", "hi": 0.95, "ex": 1.1, "sky": ["1d2656", "7c6a9c", "e88a68"], "fog": "6a5a7c", "night": 0.75 },
	{ "e": 2.0, "sun": "ff8a50", "sun_i": 1.3, "hs": "d0a8bf", "hg": "4a3c42", "hi": 1.05, "ex": 1.05, "sky": ["2c3566", "b8728a", "f39a5e"], "fog": "a67f86", "night": 0.5 },
	{ "e": 8.0, "sun": "ffb684", "sun_i": 1.8, "hs": "f3cdb6", "hg": "5a4c45", "hi": 1.15, "ex": 1.05, "sky": ["5f6f9a", "e9a98f", "f6cfa0"], "fog": "d9b3a2", "night": 0.15 },
	{ "e": 20.0, "sun": "ffe6c4", "sun_i": 2.1, "hs": "e4e8ee", "hg": "5b5348", "hi": 1.3, "ex": 1.05, "sky": ["5f86bd", "a3bad3", "d4d9dc"], "fog": "c4cbd2", "night": 0.0 },
	{ "e": 45.0, "sun": "fff4e0", "sun_i": 2.2, "hs": "dfe9f3", "hg": "5b5348", "hi": 1.4, "ex": 1.05, "sky": ["5a83c0", "9fbbd9", "c9d6e1"], "fog": "b9c8d6", "night": 0.0 },
]

# The gritty style, over the same elevations: violet shade that keeps its drawing at night, dust by day.
const GRIT := [
	{ "e": -14.0, "sun": "8f9cf0", "hs": "605c98", "hg": "33283f", "hi": 1.55, "sky": ["090816", "1a1738", "3a2d5e"], "fog": "1c1836" },
	{ "e": -7.0, "sun": "8f9cf0", "hs": "6a63a6", "hg": "392c44", "hi": 1.55, "sky": ["0d0c22", "2b2352", "5a3f70"], "fog": "2a2348" },
	{ "e": -2.0, "ex": 1.4, "sun": "ff7040", "hs": "9a78b8", "hg": "463440", "hi": 1.6, "sky": ["1f2250", "7d5f92", "e0825c"], "fog": "5e4a66" },
	{ "e": 2.0, "ex": 1.5, "sun": "ff8240", "hs": "c79ca4", "hg": "4e3c3a", "hi": 1.75, "sky": ["30345e", "b06c78", "ee9450"], "fog": "8f6c66" },
	{ "e": 8.0, "ex": 1.8, "sun": "ffac70", "hs": "dcb89c", "hg": "5a483a", "hi": 1.95, "sky": ["66708e", "d9a284", "eec692"], "fog": "b8957c" },
	{ "e": 20.0, "ex": 1.55, "sun": "ffdcae", "hs": "d8d0c6", "hg": "5c4e3e", "hi": 2.2, "sky": ["7088a6", "adb2b4", "d6cab4"], "fog": "aa9c8a" },
	{ "e": 45.0, "ex": 1.18, "sun": "ffe9c8", "hs": "d6d4cc", "hg": "5c4e3e", "hi": 2.3, "sky": ["6a86ac", "a8b4bc", "cfc8b8"], "fog": "a89c8c" },
]

var sun_color: Color
var sun_intensity: float
var dir: Vector3                  # toward the light
var hemi_sky: Color
var hemi_ground: Color
var hemi_intensity: float
var exposure: float
var sky: Array[Color]
var fog: Color
var night: float                  # by the sun alone
var dark: float                   # when lamps come on (earlier in heavy weather)

static func declination(doy: int) -> float: return deg_to_rad(23.44) * sin(TAU * (284 + doy) / 365.0)

## Azimuth from north, clockwise, and elevation, in degrees; hour in local solar time.
static func sun_position(lat: float, hour: float, doy: int) -> Vector2:
	var phi := deg_to_rad(lat)
	var dec := declination(doy)
	var a := deg_to_rad((hour - 12.0) * 15.0)
	var el := asin(clampf(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(a), -1.0, 1.0))
	var az := atan2(sin(a), cos(a) * sin(phi) - tan(dec) * cos(phi)) + PI
	return Vector2(rad_to_deg(az), rad_to_deg(el))

## Sunrise and sunset in solar hours (6 and 18 in polar day and night).
static func sun_times(lat: float, doy: int) -> Vector2:
	var phi := deg_to_rad(lat)
	var dec := declination(doy)
	var c := (sin(deg_to_rad(-0.833)) - sin(phi) * sin(dec)) / (cos(phi) * cos(dec))
	if c <= -1.0 or c >= 1.0: return Vector2(6.0, 18.0)
	var h := rad_to_deg(acos(c)) / 15.0
	return Vector2(12.0 - h, 12.0 + h)

static func preset_hour(name: String, lat: float, doy: int) -> float:
	var t := sun_times(lat, doy)
	match name:
		"dawn": return t.x + 0.42
		"dusk": return t.y - 0.42
		"night": return 23.5
	return 13.0

static func clock_text(hour: float) -> String:
	var m := roundi(fposmod(hour, 24.0) * 60.0) % 1440
	@warning_ignore("integer_division")
	return "%02d:%02d" % [m / 60, m % 60]

static func today() -> int:
	var d := Time.get_date_dict_from_system()
	@warning_ignore("integer_division")
	return int(Time.get_unix_time_from_datetime_dict({ "year": d.year, "month": d.month, "day": d.day }) - Time.get_unix_time_from_datetime_dict({ "year": d.year, "month": 1, "day": 1 })) / 86400 + 1

static func sun_vector(azimuth: float, elevation: float) -> Vector3:
	var a := deg_to_rad(azimuth)
	var e := deg_to_rad(elevation)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))

static func _hex(s: String) -> Color: return Color(s).srgb_to_linear()
static func _mix(a: String, b: String, t: float) -> Color: return _hex(a).lerp(_hex(b), t)
static func _grey(c: Color, k: float, darker: float) -> Color:
	var l := c.r * 0.3 + c.g * 0.55 + c.b * 0.15
	var o := c.lerp(Color(l, l, l), k) * (1.0 - darker)
	return Color(o.r, o.g, o.b)

## Some way towards another light under the same sun.
func toward(o: Daylight, k: float) -> Daylight:
	for c: String in ["sun_color", "hemi_sky", "hemi_ground", "fog"]: set(c, (get(c) as Color).lerp(o.get(c), k))
	for c: String in ["sun_intensity", "hemi_intensity", "exposure", "night", "dark"]: set(c, lerpf(get(c), o.get(c), k))
	for i in 3: sky[i] = sky[i].lerp(o.sky[i], k)
	return self
static func at(sun: Vector2, rain: float, fog_amount: float, snow: float, cover: float, grit := false, era: Era = null, cloud := 0.0) -> Daylight:
	var o := Daylight.new()
	var e := sun.y
	var i := 0
	while i < KEYS.size() - 2 and e > KEYS[i + 1].e: i += 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	if grit: a = a.merged(GRIT[i], true); b = b.merged(GRIT[i + 1], true)
	if era and era.id: a = a.merged(era.light(a.e), true); b = b.merged(era.light(b.e), true)
	var t := clampf((e - a.e) / (b.e - a.e), 0.0, 1.0)
	o.hemi_sky = _mix(a.hs, b.hs, t)
	o.hemi_ground = _mix(a.hg, b.hg, t)
	o.hemi_intensity = lerpf(a.hi, b.hi, t)
	o.exposure = lerpf(a.ex, b.ex, t)
	for k in 3: o.sky.append(_mix(a.sky[k], b.sky[k], t))
	o.fog = _mix(a.fog, b.fog, t)
	o.night = lerpf(a.night, b.night, t)
	# The sun above the horizon, a dim moon below; both nearly dark where they trade places.
	if e > -2.2:
		o.dir = sun_vector(sun.x, e)
		o.sun_intensity = lerpf(a.sun_i, b.sun_i, t) * smoothstep(-2.2, 1.0, e)
		o.sun_color = _mix(a.sun, b.sun, t)
	else:
		o.dir = sun_vector(200.0, 52.0)
		o.sun_intensity = 0.45 * (1.0 - smoothstep(-9.0, -2.5, e))
		o.sun_color = _hex(a.sun)
	var oc := minf(1.0, maxf(rain, maxf(snow * 0.85, maxf(fog_amount * 0.75, cloud))))
	if oc > 0.0:
		o.sun_intensity *= 1.0 - 0.82 * oc
		o.hemi_intensity *= 1.0 - 0.18 * oc
		o.hemi_sky = _grey(o.hemi_sky, 0.6 * oc, 0.1 * oc)
		o.fog = _grey(o.fog, 0.7 * oc, 0.12 * oc)
		for k in 3: o.sky[k] = _grey(o.sky[k], 0.75 * oc, 0.22 * oc).lerp(o.fog, minf(1.0, fog_amount * 1.1))
	# Snow on the ground throws light back up, at night the light of the city.
	if cover > 0.0:
		o.hemi_ground = o.hemi_ground.lerp(_hex("c9d3de"), 0.65 * cover)
		o.hemi_intensity *= 1.0 + cover * (0.2 + 1.5 * o.night)
	# Clouds alone are no reason for lamps at noon.
	o.dark = minf(1.0, o.night + (1.0 - o.night) * 0.45 * minf(1.0, maxf(rain, maxf(snow * 0.85, maxf(fog_amount * 0.75, cloud * 0.25)))))
	return o
