class_name Weather
## Rain, fog and snowfall, and what they leave on the ground: wetness, puddles, snow (port of
## web/src/weather.js and weathercycle.js). In the cycle the weather changes by itself.

const STATES := {
	"clear": { "rain": 0.0, "fog": 0.0, "snow": 0.0, "label": "Clear" },
	"overcast": { "rain": 0.0, "fog": 0.3, "snow": 0.0, "label": "Overcast" },
	"fog": { "rain": 0.0, "fog": 0.75, "snow": 0.0, "label": "Fog" },
	"rain": { "rain": 0.45, "fog": 0.1, "snow": 0.0, "label": "Rain" },
	"storm": { "rain": 1.0, "fog": 0.25, "snow": 0.0, "label": "Heavy rain" },
	"snow": { "rain": 0.0, "fog": 0.15, "snow": 0.5, "label": "Snow" },
	"blizzard": { "rain": 0.0, "fog": 0.45, "snow": 1.0, "label": "Blizzard" },
}
const ORDER: Array[String] = ["clear", "fog", "rain", "storm", "snow", "blizzard", "cycle"]
const XMAS_ORDER: Array[String] = ["cycle", "snow", "blizzard", "clear"]

var rain := 0.0
var fog := 0.0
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
		rain = STATES[preset].rain; fog = STATES[preset].fog; snow = STATES[preset].snow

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

## sun_k: 0 at night .. 1 in full sun (dries faster).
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
		rain += (s.rain - rain) * k; fog += (s.fog - fog) * k; snow += (s.snow - snow) * k
	# Snow settles in about a minute of heavy snowfall and melts over minutes.
	if snow > 0.02: cover = minf(1.0, cover + dt * snow * 0.017)
	elif cover > 0.0: cover = maxf(0.0, cover - dt * (0.0015 + 0.006 * sun_k + 0.02 * rain) * (0.1 if xmas else 1.0))
	if xmas: cover = maxf(cover, 0.8)
	if rain > 0.02:
		wet = minf(1.0, wet + dt * (0.08 + 0.35 * rain))
		var cap := 0.06 + 0.16 * rain
		if puddles < cap: puddles = minf(cap, puddles + dt * rain * 0.0025)
	else:
		puddles = maxf(0.0, puddles - dt * (0.0008 + 0.0025 * sun_k))
		wet = maxf(minf(wet, 0.3) if puddles > 0.005 else 0.0, wet - dt * (0.004 + 0.01 * sun_k))
	# Where it never dries.
	var damp := Era.now.number("damp", 0.0)
	if damp > 0.0 and cover < 0.05: wet = maxf(wet, damp); puddles = maxf(puddles, damp * 0.2)

func label() -> String:
	if snow > 0.7: return "blizzard"
	if snow > 0.05: return "snow"
	if rain > 0.6: return "heavy rain"
	if rain > 0.02: return "rain"
	if fog > 0.3: return "fog"
	if cover > 0.3: return "snowy"
	if puddles > 0.01: return "wet"
	return STATES[state].label.to_lower() if preset == "cycle" else ""
