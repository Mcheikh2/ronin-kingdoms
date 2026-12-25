class_name KCaptureTour
extends Node
## The screenshot tour (only with --ronin-shots=DIR). It drives the real game through the controller's
## commands, the same functions the buttons and keys call. Years pass through KGame.step_days with the
## built-in autoplayer (KAutoplay) making the decisions; every screenshot names how it was reached in
## docs/screenshots/README.md. With --ronin-perf=FILE it also measures frame and day times late in the game.

var game: KGame
var perf_path := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ronin-perf="):
			perf_path = arg.substr("--ronin-perf=".length()).strip_edges().trim_prefix("\"").trim_suffix("\"")
	_run.call_deferred()


func _wait_atlas() -> void:
	while not game.atlas.is_ready:
		await get_tree().process_frame


## Run days in chunks so the window keeps drawing. The ground then shows the day reached at once: its
## season colours ease over about a second of real time, which a tour that runs a day a frame outpaces.
func _days(n: int, ap: KAutoplay) -> void:
	var left := n
	while left > 0:
		var k := mini(left, 30)
		game.step_days(k, ap)
		left -= k
		game.ground.settle()
		await get_tree().process_frame


func _run() -> void:
	game.tour_hold = true
	await _wait_atlas()
	await RoninCapture.frames(20)
	var sim := game.sim
	# 1. Title: the backdrop valley, grown for two years by the autoplayer behind the menu.
	game.step_days(250, game.backdrop_autoplay)
	game.focus_tile(game.sim.terrain.green + Vector2i(-6, 0), 0.8)
	await RoninCapture.shot("01-title", 40)

	# 2. A new valley, founded through the title screen's own button handler.
	game.menus.set_seed_text("7")
	game.menus._on_new()
	sim = game.sim
	game.set_speed(0)
	game.focus_tile(sim.terrain.green, 0.62)
	await RoninCapture.shot("02-new-valley", 40)

	# 3. The early village: a season and a half of play; then the house tool shows where the next home fits.
	var ap := KAutoplay.new()
	game.set_speed(1)
	await _days(150, ap)
	game.set_speed(1)
	game.focus_tile(sim.terrain.green, 1.15)
	game.select_tool(KDefs.B_HOUSE)
	game.hover = _free_spot(KDefs.B_HOUSE)
	game.hud.refresh_info()
	await RoninCapture.frames(30)
	await RoninCapture.shot("03-early-village", 30)
	game.cancel_tool()

	# 4. The production chains overlay (key C) in the second autumn.
	await _days(_days_until(KDefs.AUTUMN, 12), ap)
	game.focus_tile(sim.terrain.green, 0.85)
	game.toggle_chains()
	await RoninCapture.shot("04-production-chains", 30)
	game.toggle_chains()

	# 5. Winter: snow on the fields and roofs, chimney smoke, falling snow.
	var guard := 0
	while not (KDefs.season_of(sim.day) == KDefs.WINTER and sim.weather.snow > 0.55 and sim.weather.today == KWeather.SNOW) and guard < 400:
		await _days(1, ap)
		guard += 1
	game.focus_tile(sim.terrain.green, 1.2)
	await RoninCapture.frames(90)
	await RoninCapture.shot("05-winter", 20)

	# 6. The market and prices ledger (F1).
	game.panels.open("market")
	await RoninCapture.shot("06-market-and-prices", 30)
	game.panels.close_all()

	# 7. A council petition, left for the player: the autoplayer stops answering until it is shown.
	ap.decide_council = false
	guard = 0
	while not sim.politics.has_pending() and guard < 400:
		await _days(1, ap)
		guard += 1
	game.focus_tile(sim.terrain.green, 0.9)
	if game.menus.current() != "council":
		game.menus.show_council_card()
	await RoninCapture.shot("07-council-petition", 30)
	game.menus._decide(0)
	ap.decide_council = true

	# 8. Years later, the town works towards the city charter: the charters ledger (F3).
	await _days(420, ap)
	game.menus.hide_all()
	game.held_by_card = false
	game.focus_tile(sim.terrain.green, 0.72)
	game.panels.open("charters")
	await RoninCapture.shot("08-charters", 30)
	game.panels.close_all()

	# 9. The autoplayer wins the city charter (the end screen of a won game), then plays on.
	await _days(420, ap)
	guard = 0
	while not game.end_shown and guard < 30:
		await _days(30, ap)
		guard += 1
	game.focus_tile(sim.terrain.green, 0.72)
	if game.end_shown:
		await RoninCapture.frames(30)
		await RoninCapture.shot("09-city-charter", 30)
		game.continue_after_end()
	game.menus.hide_all()
	game.held_by_card = false

	# 10. The town in its summer, with 11. the chronicle's charts (F4).
	await _days(_days_until(KDefs.SUMMER, 20), ap)
	game.menus.hide_all()
	game.held_by_card = false
	game.focus_tile(sim.terrain.green, 0.72)
	await RoninCapture.frames(30)
	await RoninCapture.shot("10-late-town", 30)
	game.panels.open("chronicle")
	await RoninCapture.shot("11-chronicle-charts", 30)
	game.panels.close_all()

	# 12. Settings, opened from the pause menu.
	game.menus.show_pause()
	game.menus.show_settings("pause")
	await RoninCapture.shot("12-settings", 20)
	game.menus.hide_all()

	print("[tour] shots done, perf file: ", perf_path)
	if perf_path != "":
		await _measure()
	RoninCapture.finish()


func _days_until(season: int, day_in: int) -> int:
	var d := game.sim.day
	var target := (d / KDefs.DAYS_PER_YEAR) * KDefs.DAYS_PER_YEAR + season * KDefs.DAYS_PER_SEASON + day_in
	while target <= d:
		target += KDefs.DAYS_PER_YEAR
	return target - d


## A tile where a building of `type` can be placed near the green (for the placement ghost).
func _free_spot(type: int) -> Vector2i:
	var sim := game.sim
	var g := sim.terrain.green
	for r in range(2, 20):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var tile := g + Vector2i(dx, dy)
				var at := KOverlayView.anchor_for(type, tile)
				if sim.can_place(type, at.x, at.y) == "":
					return tile
	return g


## Frame and day timing at normal speed and at the fastest speed, late in the game.
func _measure() -> void:
	print("[tour] measuring frame times")
	game.tour_hold = false
	var lines: PackedStringArray = []
	var sim := game.sim
	lines.append("Ronin: Kingdoms frame timing, %s, day %d, %d inhabitants, %d buildings" % [Time.get_datetime_string_from_system(), sim.day, sim.people.population, sim.buildings.live_count()])
	lines.append("window %s, renderer %s, adapter %s" % [str(get_viewport().get_visible_rect().size), str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), RenderingServer.get_video_adapter_name()])
	for spd in [1, 3]:
		game.set_speed(spd)
		game.frame_times = RoninBench.new(600)
		game.tick_times = RoninBench.new(600)
		var calls := RoninBench.new(600)
		for k in 300:
			await get_tree().process_frame
			calls.push(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var ft := game.frame_times.ordered()
		var st := RoninBench.stats(ft)
		lines.append("speed %d (%.1f days/s): frame mean %.2f ms, median %.2f ms, max %.2f ms; draw calls mean %.0f; day step mean %.2f ms over %d days" % [
			spd, KGame.SPEEDS[spd], float(st["mean_usec"]), float(st["median_usec"]), float(st["max_usec"]), calls.mean(),
			game.tick_times.mean() / 1000.0, game.tick_times.size()])
		print(lines[lines.size() - 1])
	# Where the time goes: the same view with one layer hidden at a time, vsync off.
	game.set_speed(1)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var probes := [["everything shown", []], ["without walkers and smoke", [game.life]], ["without overlay", [game.overlay]],
		["without buildings and roads", [game.structures]], ["without the map border", [game.structures._border]], ["without roads", [game.structures._roads]], ["without fields", [game.structures._fields]], ["without buildings", [game.structures._builds]], ["without the valley floor", [game.ground]], ["without the interface", [game.ui_layer]]]
	for pr: Array in probes:
		var hidden: Array = pr[1]
		print("[tour] probe ", pr[0])
		for n: Variant in hidden:
			n.visible = false
		for k in 30:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for k in 120:
			await get_tree().process_frame
		var ms := float(Time.get_ticks_usec() - t0) / 120000.0
		lines.append("vsync off, %s: %.2f ms a frame" % [String(pr[0]), ms])
		print(lines[lines.size() - 1])
		for n: Variant in hidden:
			n.visible = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var f := FileAccess.open(perf_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("\n".join(lines))
