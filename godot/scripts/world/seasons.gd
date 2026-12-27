class_name Seasons
## The festivals: when they are, and what the light, the trees and the sky make of them. What is put up
## for them is in Festive, what there is to do in Feast, who dresses up in core/src/traffic/agents.h.

## In the order of core/src/traffic/agents.h (Feast), counted from 1.
const ORDER: Array[String] = ["newyear", "carnival", "easter", "midsummer", "fair", "halloween", "thanks", "xmas"]
## doy: the day the city takes it for. weather: how likely what is, instead of the usual for the day.
## bare: trees at least this green or coloured, whatever the date. color: of its things on the map.
const LIST := {
	"newyear": { "name": "New Year's Eve", "doy": 365, "tip": "ROCKETS OVER THE ROOFS AFTER DARK, MOST OF THEM AT MIDNIGHT", "color": 0xffd84a },
	"carnival": { "name": "Carnival", "doy": 48, "tip": "HALF THE CITY IN COSTUME, CONFETTI, SWEETS IN THE STREET", "weather": { "clear": 4.0, "overcast": 3.0, "fog": 0.5, "rain": 0.5 }, "color": 0xff5ad0 },
	"easter": { "name": "Easter", "doy": 106, "tip": "HIDDEN EGGS, AND RABBITS THAT WALK UPRIGHT", "weather": { "clear": 5.0, "overcast": 2.0, "rain": 0.7 }, "color": 0x8fe07a },
	"midsummer": { "name": "Midsummer", "doy": 172, "tip": "MAYPOLES, WREATHS, AND FIRES TO JUMP OVER", "weather": { "clear": 6.0, "overcast": 1.5, "rain": 0.4 }, "color": 0xff9a3a },
	"fair": { "name": "Autumn fair", "doy": 268, "tip": "TENTS, BUNTING, LEATHER TROUSERS, GINGERBREAD HEARTS", "weather": { "clear": 5.0, "overcast": 2.5, "rain": 0.6 }, "color": 0x6fb6ff },
	"halloween": { "name": "Halloween", "doy": 304, "bare": 0.45, "tip": "PUMPKINS TO SMASH. SOME OF THEM MIND", "weather": { "clear": 2.0, "overcast": 3.0, "fog": 5.0, "rain": 0.7 }, "color": 0xff8a1f },
	"thanks": { "name": "Thanksgiving", "doy": 327, "bare": 0.25, "tip": "TURKEYS ON THE RUN. THEY KNOW WHAT DAY IT IS", "weather": { "clear": 4.0, "overcast": 3.0, "fog": 1.0, "rain": 0.6 }, "color": 0xd9a04a },
	"xmas": { "name": "Christmas", "doy": 358, "tip": "SNOW, LIGHTS, AND SANTA, WHO HAD IT COMING", "color": 0xff4a3a },
}

static func number(id: String) -> int: return ORDER.find(id) + 1
## Easter Sunday: [month, day] (Gauss, as put down by Meeus, Jones and Butcher).
@warning_ignore_start("integer_division")
static func easter(year: int) -> Array[int]:
	var a := year % 19
	var b := year / 100
	var c := year % 100
	var h := (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
	var l := (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
	var m := (a + 11 * h + 22 * l) / 451
	var n := h + l - 7 * m + 114
	return [n / 31, n % 31 + 1]
static func _day(y: int, m: int, d: int) -> int: return int(Time.get_unix_time_from_datetime_dict({ "year": y, "month": m, "day": d, "hour": 0, "minute": 0, "second": 0 })) / 86400
@warning_ignore_restore("integer_division")
## What a date is in a country ("de", "us"; "": anywhere), "" on ordinary days.
static func on(y: int, m: int, d: int, country := "") -> String:
	var at := country.to_lower()
	if m == 12 and d == 31 or m == 1 and d == 1: return "newyear"
	if m == 12 or m == 1 and d <= 6: return "xmas"
	var e := easter(y)
	var days := _day(y, m, d) - _day(y, e[0], e[1])
	if days >= -52 and days <= -47: return "carnival"
	if days >= -7 and days <= 1: return "easter"
	if m == 6 and d >= 19 and d <= 26: return "midsummer"
	if (m == 9 and d >= 18 or m == 10 and d <= 5) and at in ["", "de", "at", "ch"]: return "fair"
	if m == 10 and d >= 25 or m == 11 and d == 1: return "halloween"
	if m == 11 and at in ["", "us"]:
		# The fourth Thursday, and the days around it. Day 0 of the clock was a Thursday.
		var thursday := 22 + posmod(-_day(y, 11, 22), 7)
		if d >= thursday - 3 and d <= thursday + 3: return "thanks"
	return ""
static func today(country := "") -> String:
	var t := Time.get_date_dict_from_system()
	return on(t.year, t.month, t.day, country)
## What the setting asks for: a festival, none, or whatever the calendar says.
static func chosen(country := "") -> String:
	var v: String = Settings.get_value("event")
	return today(country) if v == "auto" else "" if v == "none" else v
