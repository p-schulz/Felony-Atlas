extends Node
## Can every roof stair be climbed? Someone walks up each of them and steps onto the roof:
## godot --headless --path . res://tests/climb.tscn -- map=stuttgart [list]
func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	var file: String = a.get("map", "stuttgart")
	await main.world.load_map(file if file.is_absolute_path() else MapPackage.find(file))
	var ok := 0
	var up := 0
	var kinds := {}
	var list: Array = main.world.objects.stairs
	for s: Dictionary in list:
		var P: Array = s.path
		var way := func(i: int) -> Vector2: return Vector2(P[i + 1].x - P[i].x, P[i + 1].y - P[i].y).normalized()
		var kind: String = "straight" if P.size() < 6 else ("turning back" if way.call(0).dot(way.call(3)) < -0.9 else "round a corner")
		var p := PlayerBody.new(main.world.map, P[0].x, P[0].y)
		p.h = p.surface(p.x, p.y, P[0].h, 1.0)
		var there := true
		for i in range(1, P.size()): there = there and _to(p, Vector2(P[i].x, P[i].y), 0.35)
		there = there and absf(p.h - P[-1].h) < 0.7
		var roof := false
		if there:
			for d in 16:
				var q := PlayerBody.new(main.world.map, p.x, p.y)
				q.h = p.h
				var to := Vector2(p.x, p.y) + Vector2.from_angle(d * PI / 8.0) * 2.4
				if _to(q, to, 0.4) and absf(q.h - s.top) < 0.6: roof = true; break
		up += int(there); ok += int(roof)
		if not kinds.has(kind): kinds[kind] = [0, 0]
		kinds[kind][0] += 1; kinds[kind][1] += int(roof)
		if not roof and a.has("list"): print("  %s at %.1f,%.1f: %s, h %.1f of %.1f" % [kind, P[0].x, P[0].y, "no way onto the roof" if there else "stuck", p.h, P[-1].h])
	print("%s: %d stairs, %d climbed, %d onto the roof  %s" % [file.get_file(), list.size(), up, ok, kinds])
	get_tree().quit()
func _to(p: PlayerBody, to: Vector2, near: float) -> bool:
	var k := Intent.new()
	var none: Array[CarBody] = []
	var n := int(Vector2(p.x, p.y).distance_to(to) / 1.7 / 0.05 * 1.4) + 20
	for i in n:
		var d := to - Vector2(p.x, p.y)
		if d.length() < near: return true
		k.move = d.normalized()
		p.update(0.05, k, none)
	return false
