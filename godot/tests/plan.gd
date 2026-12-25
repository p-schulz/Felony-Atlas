extends SceneTree
## Prints what the game asks OpenStreetMap for around a place, as JSON (tools/fetch-cities.mjs):
## godot --headless --path godot -s res://tests/plan.gd -- <lat> <lon> <half>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	print("PLAN " + JSON.stringify(ClassDB.instantiate("OsmGenerator").plan({ "lat": a[0].to_float(), "lon": a[1].to_float(), "half": a[2].to_float(), "country": null, "title": "" })))
	quit()
