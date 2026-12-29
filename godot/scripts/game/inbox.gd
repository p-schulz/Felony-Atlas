class_name Inbox
extends RefCounted
## What people said to the player and what the player said back, by person: the messages in the
## scanner. Kept with the world (SaveGame), in the words it was heard in.

const MOST := 40                   # lines kept of one person
const CHATTER: Array[String] = ["scanner", "fare", "phone"]      # they never want an answer: not counted as unread

var threads := {}                  # who -> { lines: [[mine, text, day, hour]], unread }
var order: Array[String] = []      # whoever spoke last comes first

## A batch as the dialog box gets it: [{ who, text }]. An answer belongs to whom it is given.
func hear(lines: Array) -> void:
	var other := ""
	for l: Dictionary in lines: if l.who != "self": other = l.who; break
	if other == "": return         # talking to oneself is not a message
	for l: Dictionary in lines:
		if l.who != "self": other = l.who
		_add(other, l.who == "self", Signs.plain(Lang.t(l.text)))
func _add(who: String, mine: bool, text: String) -> void:
	if not threads.has(who): threads[who] = { "lines": [], "unread": 0 }
	var t: Dictionary = threads[who]
	t.lines.append([mine, text, Game.world.day, Game.world.hour])
	if t.lines.size() > MOST: t.lines = t.lines.slice(-MOST)
	if not mine and who not in CHATTER: t.unread = mini(t.unread + 1, MOST)
	order.erase(who); order.push_front(who)
func unread() -> int:
	var n := 0
	for t: Dictionary in threads.values(): n += t.unread
	return n
func read(who: String) -> void: if threads.has(who): threads[who].unread = 0

func capture() -> Dictionary: return { "threads": threads.duplicate(true), "order": order.duplicate() }
func restore(s: Dictionary) -> void:
	threads = s.get("threads", {}).duplicate(true)
	order.assign(s.get("order", []))
	order = order.filter(func(w: String) -> bool: return threads.has(w))
