class_name Weather
## Rain, fog and snowfall, and what they leave on the ground: wetness, puddles, snow (port of
## web/src/weather.js and weathercycle.js). In the cycle the weather changes by itself.

const STATES := {
	"clear": { "rain": 0.0, "fog": 0.0, "snow": 0.0, "cloud": 0.0, "label": "Clear" },
	"overcast": { "rain": 0.0, "fog": 0.12, "snow": 0.0, "cloud": 1.0, "label": "Overcast" },
	"fog": { "rain": 0.0, "fog": 0.75, "snow": 0.0, "cloud": 0.75, "label": "Fog" },
	"rain": { "rain": 0.45, "fog": 0.1, "snow": 0.0, "cloud": 0.85, "label": "Rain" },
	"storm": { "rain": 1.0, "fog": 0.25, "snow": 0.0, "cloud": 1.0, "label": "Heavy rain" },
	"snow": { "rain": 0.0, "fog": 0.15, "snow": 0.5, "cloud": 0.85, "label": "Snow" },
	"blizzard": { "rain": 0.0, "fog": 0.45, "snow": 1.0, "cloud": 1.0, "label": "Blizzard" },
	# After the rain and after the snow: chosen by hand. The cycle gets there by itself. New ones go to the end (Packets: state).
	"wet": { "rain": 0.0, "fog": 0.12, "snow": 0.0, "cloud": 1.0, "label": "Overcast, wet" },
	"snowy": { "rain": 0.0, "fog": 0.12, "snow": 0.0, "cloud": 1.0, "label": "Overcast, snowy" },
}
const ORDER: Array[String] = ["clear", "overcast", "wet", "snowy", "fog", "rain", "storm", "snow", "blizzard", "cycle"]
## For the options and the phone.
const CHOICES := [["cycle", "CHANGING"], ["clear", "CLEAR"], ["overcast", "OVERCAST"], ["wet", "OVERCAST, WET"], ["snowy", "OVERCAST, SNOWY"], ["fog", "FOG"], ["rain", "RAIN"], ["storm", "STORM"], ["snow", "SNOW"], ["blizzard", "BLIZZARD"]]
## Up to here puddles are puddles. What falls after that closes to a sheet of water, on roads first (wx_soak).
const FULL := 0.22
const XMAS_ORDER: Array[String] = ["cycle", "snow", "blizzard", "snowy", "clear"]

var rain := 0.0
var fog := 0.0
var cloud := 0.0                  # how much of the sun the clouds keep
var snow := 0.0
var wet := 0.0
var puddles := 0.0
var cover := 0.0
var event := ""                   # the festival (Seasons)
var xmas: bool:                    # snow lies whatever the date
	get: return event == "xmas"
	set(v): event = "xmas" if v else ""
var preset := "clear"              # a state, or "cycle"
var state := "clear"               # where the cycle is
var left := 0.0
var rng := RandomNumberGenerator.new()

func set_preset(name: String) -> void:
	preset = name if name == "cycle" or STATES.has(name) else "clear"
	if preset == "cycle": left = 0.0
	else:
		state = preset
		rain = STATES[preset].rain; fog = STATES[preset].fog; snow = STATES[preset].snow; cloud = STATES[preset].cloud
		# Under clouds the ground stays as it is, so whoever chooses them chooses the ground as well.
		match preset:
			"overcast": wet = 0.0; puddles = 0.0; cover = 0.0
			"wet": wet = 1.0; puddles = 0.7; cover = 0.0
			"snowy": wet = 0.0; puddles = 0.0; cover = 1.0

func next_preset() -> String:
	var l := XMAS_ORDER if xmas else ORDER
	return l[(l.find(preset) + 1) % l.size()]

## Likely next states by season: snow in winter, rain otherwise, at Christmas never rain.
func weights(doy: int) -> Dictionary:
	var w := _weights(doy)
	for k: String in Era.now.weather(): if w.has(k): w[k] *= Era.now.weather()[k]
	return w
func _weights(doy: int) -> Dictionary:
	if xmas: return { "clear": 2.0, "overcast": 1.5, "fog": 0.5, "snow": 5.0, "blizzard": 1.2 }
	if Seasons.LIST.get(event, {}).has("weather"): return Seasons.LIST[event].weather.duplicate()
	var winter := doy < 60 or doy > 334
	var shoulder := not winter and (doy < 100 or doy > 300)
	return { "clear": 4.0, "overcast": 2.5, "fog": 1.0, "rain": 0.4 if winter else 2.2, "storm": 0.1 if winter else 0.7,
		"snow": 2.8 if winter else (0.4 if shoulder else 0.0), "blizzard": 0.7 if winter else 0.0 }

## sun_k: 0 at night .. 1 in full sun. Only the sun dries and thaws: nothing does at night and under clouds. Rain washes snow away.
func step(dt: float, doy: int, sun_k: float) -> void:
	if preset == "cycle":
		left -= dt
		if left <= 0.0:
			var w := weights(doy)
			w.erase(state)
			var total := 0.0
			for k: String in w: total += w[k]
			var r := rng.randf() * total
			for k: String in w:
				r -= w[k]
				if r <= 0.0: state = k; break
			left = 60.0 + 120.0 * rng.randf()
		var s: Dictionary = STATES[state]
		var k := minf(1.0, dt / 8.0)
		rain += (s.rain - rain) * k; fog += (s.fog - fog) * k; snow += (s.snow - snow) * k; cloud += (s.cloud - cloud) * k
	var sunny := sun_k * (1.0 - smoothstep(0.2, 0.6, cloud))
	# Snow settles in about a minute of heavy snowfall and melts over minutes.
	if snow > 0.02: cover = minf(1.0, cover + dt * snow * 0.017)
	elif cover > 0.0: cover = maxf(0.0, cover - dt * (0.0075 * sunny + 0.02 * rain) * (0.1 if xmas else 1.0))
	if xmas: cover = maxf(cover, 0.8)
	if rain > 0.02:
		wet = minf(1.0, wet + dt * (0.08 + 0.35 * rain))
		puddles = minf(1.0, puddles + dt * rain * (0.004 if puddles < FULL else 0.008))
	else:
		puddles = maxf(0.0, puddles - dt * sunny * (0.0033 if puddles < FULL else 0.008))
		wet = maxf(minf(wet, 0.3) if puddles > 0.005 else 0.0, wet - dt * sunny * 0.014)
	# Where it never dries.
	var damp := Era.now.number("damp", 0.0)
	if damp > 0.0 and cover < 0.05: wet = maxf(wet, damp); puddles = maxf(puddles, damp * 0.2)

func soak() -> float: return smoothstep(FULL * 0.5, 0.9, puddles)
func label() -> String:
	if snow > 0.7: return "blizzard"
	if snow > 0.05: return "snow"
	if rain > 0.6: return "heavy rain"
	if rain > 0.02: return "rain"
	if fog > 0.3: return "fog"
	if cloud > 0.9: return "overcast, snowy" if cover > 0.3 else "overcast, wet" if wet > 0.3 or puddles > 0.01 else "overcast"
	if cover > 0.3: return "snowy"
	if puddles > 0.01: return "wet"
	return STATES[state].label.to_lower() if preset == "cycle" else ""
