class_name Waiting
## What the loading screen says about the work at hand, besides what it is.

const STAGES := {
	"Searching": ["Looking it up. Somebody has to live there."],
	"Reading the map": ["Volunteers drew this. We are about to drive over it.", "It folds badly, like all maps."],
	"Laying out the streets": ["One of them will be a one-way street. Yours.", "Straightening nothing. The medieval planners knew what they did."],
	"Paving": ["Fresh asphalt. Enjoy it, it will not last.", "No roadworks. That is how you know it is not real."],
	"Paths and tracks": ["Pavements, for emergencies.", "The cycle path ends here. They always do."],
	"Houses": ["Most of them without a lift.", "Counting windows. Nobody looks out of them, until you do something.", "Every wall is load-bearing. You will check."],
	"Ground and districts": ["Putting hills where the cyclists are.", "Asking the districts who belongs to whom. They disagree."],
	"Trees and furniture": ["Planting trees. They win against most cars.", "Benches, bins, lamp posts. In your hands: ammunition."],
	"Signs": ["Speed limits. As a suggestion.", "Hanging up signs so you can say you saw none."],
	"Traffic": ["Everybody gets a destination. You get a warrant.", "Teaching drivers to indicate. Without success."],
	"Packing": ["A whole city in one file. The mayor was not asked.", "Folding it up. Some parts are left over."],
	"Opening the map": ["Unfolding the city. Mind the crease.", "The city was here the whole time. It is only waking up."],
	"Streets and traffic": ["The rush hour is being delivered.", "The lights turn red as soon as you are ready."],
	"Lights and signs": ["Switching on the lamps. You are welcome to leave them on.", "Almost done. This has been said before."],
	"Elevation": ["Measuring hills. The handbrake will thank us."],
	"Downloading": ["The city comes through the cable. The narrow streets first."],
	"Asking": ["Asking a server politely. It has other customers.", "Somebody mapped every bench there. Respect."],
}
const ANY: Array[String] = ["Parking the police where you will not expect them.", "Hiding the packages. Badly.", "Briefing the pedestrians. They will not listen.", "Checking the brakes. Of the others.", "The insurance has asked us to stop.", "Nothing is stuck. This is called suspense."]
const STAY := 4.5                  # s: long enough to read it

static var _said := ""
static var _since := -INF

## For a stage of the work (not translated), at a time in s.
static func line(stage: String, t: float) -> String:
	if t >= _since and t - _since < STAY and _said: return _said
	var l: Array = ANY
	for k: String in STAGES: if stage.begins_with(k): l = STAGES[k]; break
	# Who waits long has read what there is about one stage.
	var fresh := l.filter(func(s: String) -> bool: return s != _said)
	if fresh.is_empty() or randf() < 0.3: fresh = ANY.filter(func(s: String) -> bool: return s != _said)
	_said = fresh[randi() % fresh.size()]; _since = t
	return _said
static func all() -> Array: return STAGES.values().reduce(func(a: Array, b: Array) -> Array: return a + b, []) + ANY
