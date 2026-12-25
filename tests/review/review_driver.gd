extends RefCounted
## Review probe driver (loaded at run time by review_shots.gd, once the autoloads exist, so the game's
## classes compile).

var t: SceneTree
var out_dir := ""
var what := ""


func _frames(n: int) -> void:
	for k in n:
		await t.process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := t.root.get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("[review] %s %dx%d -> %s (%s)" % [shot_name, img.get_width(), img.get_height(), path, error_string(err)])


func _buttons(game: KGame, text: String) -> Array[Button]:
	var out: Array[Button] = []
	var screen: Control = game.menus._screen
	if screen == null:
		return out
	for n in screen.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and b.text == text:
			out.append(b)
	return out


func run() -> void:
	await _frames(5)
	print("[review] window %s, settings note: '%s', resolution setting %s" % [str(DisplayServer.window_get_size()), Settings.load_error, str(Settings.resolution)])
	var scene: PackedScene = load("res://scenes/main.tscn")
	var game: KGame = scene.instantiate()
	t.root.add_child(game)
	await _frames(10)
	while not game.atlas.is_ready:
		await t.process_frame
	if what == "settings":
		game.menus.show_settings("main")
		await _frames(30)
		await _shot("review-settings-refused")
	elif what == "save":
		game.menus.set_seed_text("7")
		game.menus._on_new()
		game.set_speed(0)
		var ap := KAutoplay.new()
		for chunk in 8:
			game.step_days(30, ap)
			await t.process_frame
		game.focus_tile(game.sim.terrain.green, 0.9)
		print("[review] save slot1: '%s' on %s" % [game.save_game("slot1"), KDefs.date_text(game.sim.day)])
		# Slot 2: the first half of slot 1's file, as an interrupted copy would leave it.
		var bytes := FileAccess.get_file_as_bytes(game.slot_path("slot1"))
		var f := FileAccess.open(game.slot_path("slot2"), FileAccess.WRITE)
		f.store_buffer(bytes.slice(0, bytes.size() / 2))
		f.close()
		var running_hash := game.sim.state_hash()
		game.menus.show_saves(false, "pause")
		await _frames(5)
		var loads := _buttons(game, "Load")
		print("[review] %d Load buttons" % loads.size())
		if loads.size() >= 2:
			loads[1].pressed.emit()
		await _frames(30)
		print("[review] message: '%s'; running game unchanged: %s" % [game.menus._message.text, str(game.sim.state_hash() == running_hash)])
		await _shot("review-save-refused-1280x720")
		game.menus.hide_all()
		game.panels.open("market")
		await _frames(30)
		print("[review] interface scale %.2f, top bar min width %.0f" % [game.ui_layer.scale.x, game.hud.top_min_width()])
		await _shot("review-market-1280x720")
	await _frames(2)
