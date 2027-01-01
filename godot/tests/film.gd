extends Node
## Stills from the films: godot --path . res://tests/film.tscn -- film=intro|trailer|story map=stuttgart every=1.5
## out=/tmp/f size=960x540 from=0 to=99 fps=24, shot=3 for one alone. every=0 with --fixed-fps 24: every picture, to render a film in pieces. sound=1 with --write-movie x.avi --fixed-fps 24: the sound, nothing drawn. One picture every so many seconds, named after the time.

func _ready() -> void:
	Settings.volatile = true
	SaveGame.dir = "user://test-worlds/"
	var a := {}
	for s in OS.get_cmdline_user_args(): a[s.get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Lang.apply(a.get("lang", "en"))
	if a.has("size"): get_window().size = Vector2i(int(a.size.get_slice("x", 0)), int(a.size.get_slice("x", 1)))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.menu.visible = false
	var story: bool = a.get("film", "intro") == "story"
	var trailer: bool = story or a.get("film", "intro") == "trailer"
	Settings.values.merge(Showreel.CHOSEN if trailer else { "event": "none", "time": a.get("time", "day"), "weather": a.get("weather", "clear") }, true)
	if trailer: main.world.reach = 4000.0
	if a.has("dark"): main.film.dark = true          # black houses, as in the films of the game
	if a.has("ink"): Settings.values.inked = "moves"; main.film.drawn = true          # what moves, in ink
	await main.world.load_map(MapPackage.find(a.get("map", "stuttgart")))
	main.start({ "seed": int(a.get("seed", "7")), "film": true })
	main.menu.visible = false
	main.set_process(false)
	if trailer:
		main.world.doy = 171
		RenderingServer.render_loop_enabled = false
		while main.world.tiles_here() < main.world.package.manifest.tiles.size(): main.world.follow(0.05); await get_tree().process_frame
	var shots := StoryTrailer.shots() if story else Showreel.shots() if trailer else Intro.shots()
	if a.has("shot"): shots = shots.slice(int(a.shot), int(a.shot) + 1)
	main.film.title = trailer
	if trailer: print("frame: %.2f s; cuts %s" % [shots.reduce(func(n: float, q: Dictionary) -> float: return n + q.secs, 0.0), shots.map(func(q: Dictionary) -> float: return snappedf(q.secs, 0.01))])
	main.film.play(shots, (StoryTrailer.QUIET if story else Showreel.SONG) if a.has("sound") else "", -2.0)
	if a.has("sound"): print("frame: begins at %d" % Engine.get_process_frames())
	var step := 1.0 / float(a.get("fps", "24"))
	var next := float(a.get("from", "0"))
	var every := float(a.get("every", "1.5"))
	var time := 0.0
	seed(7)
	RenderingServer.render_loop_enabled = false
	while Cinema.on and time < float(a.get("to", "99")):
		main.film.tick(step)
		if not Cinema.on: break
		main.advance(step * main.film.pace, main.film.keys)
		time += step
		if a.has("sound") or int(time / step) % 12 == 0: await get_tree().process_frame
		if a.has("sound") or time < next or DisplayServer.get_name() == "headless": continue
		next += every
		RenderingServer.render_loop_enabled = true
		for i in 1 if every == 0.0 else 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s-%05.2f.jpg" % [a.get("out", "/tmp/film"), time], 0.97 if every == 0.0 else 0.9)
		RenderingServer.render_loop_enabled = false
	print("frame: over after %.2f s, %d vehicles" % [time, Game.traffic.vehicle_count() if Game.traffic else 0])
	get_tree().quit()
