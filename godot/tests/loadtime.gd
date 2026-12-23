extends Node
## How long a world takes from the menu to the street, step by step (uses the release library in exported games only):
## godot --headless --path . res://tests/loadtime.tscn -- map=stuttgart
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	var t := Time.get_ticks_msec()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	print("the game itself: %d ms" % (Time.get_ticks_msec() - t))
	for k in 2:
		t = Time.get_ticks_msec()
		var last := [t, "start"]
		var step := func(what: String, _f: float) -> void:
			var now := Time.get_ticks_msec()
			if what != last[1]: print("  %5d ms  %s" % [now - last[0], last[1]]); last[0] = now; last[1] = what
		main.world.progress.connect(step)
		await main.world.load_map(MapPackage.find(a.get("map", "stuttgart")))
		step.call("", 1.0)
		main.world.progress.disconnect(step)
		var u := Time.get_ticks_msec()
		main.start({ "seed": 7 })
		print("  %5d ms  first frame of the game" % (Time.get_ticks_msec() - u))
		print("%s, round %d: %d ms" % [a.get("map", "stuttgart"), k + 1, Time.get_ticks_msec() - t])
	get_tree().quit()
