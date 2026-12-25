extends RefCounted
## The interface, driven headless: the real main scene boots to the title screen, and the same functions
## the buttons and keys call found a village, pick tools, build, lay roads, demolish, change speed, pause,
## open the ledgers, answer the council, save and load through the slot screens, end the game and keep the
## player's settings. Key presses go through the game's own input handler as InputEventKey events; one test
## pushes mouse and key events into the window's viewport, so they cross the interface before the map.

const SAVE_DIR := "user://tests/ui-saves"
const SETTINGS_FILE := "user://tests/settings-test.cfg"


func _boot(t) -> KGame:
	_clear_saves()
	var scene: PackedScene = load("res://scenes/main.tscn")
	var game: KGame = scene.instantiate()
	game.save_dir = SAVE_DIR
	t.root.add_child(game)
	for k in 3:
		await t.process_frame
	return game


func _finish(t, game: KGame) -> void:
	game.queue_free()
	await t.process_frame
	await t.process_frame
	_clear_saves()


func _clear_saves() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var d := DirAccess.open(SAVE_DIR)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)


## A key press through the game's input handler, as the keyboard would deliver it.
func _key(game: KGame, k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	game._unhandled_input(ev)


func _esc_to_menus(game: KGame) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	game.menus._unhandled_key_input(ev)


## Wait (real time, frame by frame) until the game's day passes `day`, or give up after `ms`.
func _wait_for_day(t, game: KGame, day: int, ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while game.sim.day <= day and Time.get_ticks_msec() - t0 < ms:
		await t.process_frame
	return game.sim.day > day


## The top-left tile of a spot near the green where a house can stand.
func _house_spot(sim: KSim) -> Vector2i:
	var g := sim.terrain.green
	for r in range(2, 18):
		for y in range(g.y - r, g.y + r + 1):
			for x in range(g.x - r, g.x + r + 1):
				if sim.terrain.in_bounds(x, y) and sim.can_place(KDefs.B_HOUSE, x, y) == "":
					return Vector2i(x, y)
	return Vector2i(-1, -1)


## The screen point at the middle of a map tile, through the camera's current transform.
func _screen_of(game: KGame, tile: Vector2i) -> Vector2:
	return game.world.get_canvas_transform() * ((Vector2(tile) + Vector2(0.5, 0.5)) * KGame.TILE)


## Events pushed into the window's viewport, the way the operating system's events arrive: they pass
## through the interface (_input, the controls under the pointer, shortcuts) before the map sees them.
func _push(game: KGame, ev: InputEvent) -> void:
	game.get_viewport().push_input(ev)


func _push_key(game: KGame, k: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		_push(game, ev)


func _push_button(game: KGame, p: Vector2, button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = p
	ev.global_position = p
	ev.pressed = pressed
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	_push(game, ev)


func _push_motion(game: KGame, p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	_push(game, ev)


## The buttons of the menu screen now shown (screens being replaced stay in the tree until the frame ends).
func _buttons(game: KGame, text: String = "") -> Array[Button]:
	var out: Array[Button] = []
	var screen: Control = game.menus._screen
	if screen == null:
		return out
	for n in screen.find_children("*", "Button", true, false):
		var b := n as Button
		if b != null and (text == "" or b.text == text):
			out.append(b)
	return out


func test_title_screen_boots(t) -> void:
	var game: KGame = await _boot(t)
	t.eq(game.mode, KGame.MODE_MENU, "the game starts on the title screen")
	t.eq(game.menus.current(), "main", "the title menu is shown")
	t.check(not game.hud.visible, "the map's top bar is hidden behind the title")
	t.check(game.sim != null, "a valley lives behind the title")
	var d0 := game.sim.day
	for k in 12:
		await t.process_frame
	t.check(game.sim.day > d0, "the title's valley does not move on (day %d -> %d)" % [d0, game.sim.day])
	# The backdrop plays on past an end of its game instead of standing still behind the title.
	game.sim.progress._end(KProgression.OUTCOME_FAMINE, game.sim.day)
	d0 = game.sim.day
	for k in 12:
		await t.process_frame
	t.check(game.sim.day > d0, "the title's valley stopped at the end of its game (day %d -> %d)" % [d0, game.sim.day])
	t.eq(game.menus.current(), "main", "the backdrop's end showed an end screen over the title")
	t.check(game.menus.seed_text().is_valid_int(), "the seed field holds a number")
	_key(game, KEY_ESCAPE)
	t.eq(game.menus.current(), "main", "Esc on the title screen opened something")
	t.eq(_buttons(game, "Continue").size(), 1, "the title has a Continue button")
	if _buttons(game, "Continue").size() == 1:
		t.check(_buttons(game, "Continue")[0].disabled, "Continue is offered with no save on disk")
	await _finish(t, game)


func test_found_a_village_from_the_title(t) -> void:
	var game: KGame = await _boot(t)
	game.menus.set_seed_text("4242")
	game.menus._on_new()
	game.tutorial.hidden = false
	t.eq(game.mode, KGame.MODE_PLAY, "the new village is in play")
	t.eq(game.sim.seed_value, 4242, "the valley comes from the typed seed")
	t.eq(game.menus.current(), "", "the title menu closed")
	t.check(game.hud.visible, "the top bar shows")
	t.eq(game.speed, 1, "play starts at normal speed")
	t.eq(game.sim.day, 0, "the village starts on day 0")
	t.eq(String(game.tutorial.current().get("id", "")), "road", "the first reeve's note asks for a road")
	# A word as the seed is turned into a number the same way each time.
	game.to_menu()
	await t.process_frame
	t.eq(game.mode, KGame.MODE_MENU, "Leave to the title screen")
	game.menus.set_seed_text("Hollow Brook")
	game.menus._on_new()
	var first := game.sim.seed_value
	var first_name := game.sim.terrain.name
	game.to_menu()
	await t.process_frame
	game.menus.set_seed_text("Hollow Brook")
	game.menus._on_new()
	t.eq(game.sim.seed_value, first, "the same words give the same seed")
	t.eq(game.sim.terrain.name, first_name, "the same words give the same valley")
	await _finish(t, game)


func test_build_lay_roads_and_demolish(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(4242)
	game.tutorial.hidden = false
	var sim := game.sim
	# The road tool: press on a road tile, release a few tiles away.
	_key(game, KEY_R)
	t.eq(game.tool, KGame.TOOL_ROAD, "R picks the road tool")
	var roads0 := KTutorial._road_count(sim)
	var g := sim.terrain.green
	var laid := false
	for start: Vector2i in [Vector2i(g.x + 3, g.y), Vector2i(g.x - 1, g.y), Vector2i(g.x, g.y + 3), Vector2i(g.x, g.y - 1),
			Vector2i(g.x + 3, g.y + 2), Vector2i(g.x - 1, g.y + 2)]:
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if laid:
				break
			game._press(start)
			game._release(start + dir * 8)
			laid = KTutorial._road_count(sim) >= roads0 + 6
	t.check(laid, "dragging the road tool laid fewer than six road tiles around the green")
	t.check(game.tutorial.update(sim), "laying a road did not complete the first note")
	t.eq(String(game.tutorial.current().get("id", "")), "houses", "the next note asks for houses")
	# A house through its key and a click on the map.
	_key(game, KEY_H)
	t.eq(game.tool, KDefs.B_HOUSE, "H picks the house")
	var at := _house_spot(sim)
	t.check(at.x >= 0, "no spot for a house near the green")
	if at.x >= 0:
		var d := KDefs.building(KDefs.B_HOUSE)
		var click := at + Vector2i(int(d["w"]) / 2, int(d["h"]) / 2)
		var before := sim.buildings.count_type(KDefs.B_HOUSE, true)
		game._press(click)
		var id := sim.buildings.occ[sim.terrain.idx(at.x, at.y)]
		t.check(id >= 0, "the click placed nothing")
		if id >= 0:
			t.eq(sim.buildings.types[id], KDefs.B_HOUSE, "the click placed a house")
		t.eq(sim.buildings.count_type(KDefs.B_HOUSE, true), before + 1, "one house site more")
		t.check(game.place_building(KDefs.B_HOUSE, at) != "", "a second house on the same tiles was allowed")
		t.eq(sim.buildings.count_type(KDefs.B_HOUSE, true), before + 1, "the refused house was placed anyway")
		# A building of a later charter is refused and the tool stays.
		game.select_tool(KDefs.B_GREEN)
		t.eq(game.tool, KDefs.B_HOUSE, "the village green was picked as a tool")
		var locked := -1
		for type in range(KDefs.B_GREEN + 1, KDefs.BUILDING_COUNT):
			if int(KDefs.building(type)["tier"]) > sim.progress.tier:
				locked = type
				break
		t.check(locked >= 0, "every building is open from the start")
		game.select_tool(locked)
		t.eq(game.tool, KDefs.B_HOUSE, "a building of a later charter was picked")
		# Esc puts the tool down; a click then selects.
		_key(game, KEY_ESCAPE)
		t.eq(game.tool, KGame.TOOL_SELECT, "Esc put the tool down")
		game._press(at)
		t.eq(game.selected, id, "a click selects the building under it")
		_key(game, KEY_ESCAPE)
		t.eq(game.selected, -1, "Esc clears the selection")
		# Demolish with X and a click.
		_key(game, KEY_X)
		t.eq(game.tool, KGame.TOOL_DEMOLISH, "X picks demolish")
		game._press(at)
		t.eq(sim.buildings.occ[sim.terrain.idx(at.x, at.y)], -1, "the house site still stands after demolish")
		t.eq(sim.buildings.count_type(KDefs.B_HOUSE, true), before, "house sites after demolish")
	_key(game, KEY_ESCAPE)
	t.eq(game.menus.current(), "", "Esc with a tool in hand opened the menu")
	_key(game, KEY_ESCAPE)
	t.eq(game.menus.current(), "pause", "Esc with nothing in hand opens the pause menu")
	await _finish(t, game)


## Mouse and keyboard events pushed into the viewport (not calls into the controller) reach the map
## through the interface: keys pick tools, a drag lays a road, a click places a house, the wheel zooms,
## and a click on a build-bar button is taken by the button, not by the map under it.
func test_mouse_and_keys_reach_the_map_through_the_interface(t) -> void:
	# Without a display the window is 64 x 64 pixels; give it the game's own size so the interface lays
	# itself out as on screen and the map has room around the bars.
	var old_size: Vector2i = t.root.size
	t.root.size = Vector2i(1600, 900)
	var game: KGame = await _boot(t)
	game.new_game(4242)
	game.set_speed(0)
	var sim := game.sim
	var g := sim.terrain.green
	game.focus_tile(g, 1.0)
	await t.process_frame
	await t.process_frame
	var view := game.get_viewport().get_visible_rect()
	t.eq(view.size, Vector2(1600, 900), "the window took the game's size")
	# A road: R, then press on a tile beside the green's road and drag eight tiles away.
	_push_key(game, KEY_R)
	t.eq(game.tool, KGame.TOOL_ROAD, "R from the viewport picks the road tool")
	var roads0 := KTutorial._road_count(sim)
	var laid := false
	for start: Vector2i in [Vector2i(g.x + 3, g.y), Vector2i(g.x - 1, g.y), Vector2i(g.x, g.y + 3), Vector2i(g.x, g.y - 1)]:
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if laid:
				break
			var a := _screen_of(game, start)
			var b := _screen_of(game, start + dir * 8)
			if not view.has_point(a) or not view.has_point(b):
				continue
			_push_motion(game, a)
			_push_button(game, a, MOUSE_BUTTON_LEFT, true)
			_push_motion(game, b)
			_push_button(game, b, MOUSE_BUTTON_LEFT, false)
			laid = KTutorial._road_count(sim) >= roads0 + 6
	t.check(laid, "a mouse drag laid fewer than six road tiles")
	# A house: H, then a click on a free spot.
	_push_key(game, KEY_H)
	t.eq(game.tool, KDefs.B_HOUSE, "H from the viewport picks the house")
	var at := _house_spot(sim)
	t.check(at.x >= 0, "no spot for a house near the green")
	if at.x >= 0:
		var d := KDefs.building(KDefs.B_HOUSE)
		var click := at + Vector2i(int(d["w"]) / 2, int(d["h"]) / 2)
		var p := _screen_of(game, click)
		t.check(view.has_point(p), "the house spot is on screen")
		t.eq(game.tile_at_screen(p), click, "the screen point maps back to its tile")
		var before := sim.buildings.count_type(KDefs.B_HOUSE, true)
		_push_motion(game, p)
		_push_button(game, p, MOUSE_BUTTON_LEFT, true)
		_push_button(game, p, MOUSE_BUTTON_LEFT, false)
		t.eq(sim.buildings.count_type(KDefs.B_HOUSE, true), before + 1, "a mouse click placed a house")
	# Right click puts the tool down; the wheel zooms in.
	var centre := view.get_center()
	_push_button(game, centre, MOUSE_BUTTON_RIGHT, true)
	_push_button(game, centre, MOUSE_BUTTON_RIGHT, false)
	t.eq(game.tool, KGame.TOOL_SELECT, "right click puts the tool down")
	var zoom0 := game.camera.zoom.x
	_push_button(game, centre, MOUSE_BUTTON_WHEEL_UP, true)
	_push_button(game, centre, MOUSE_BUTTON_WHEEL_UP, false)
	t.check(game.camera.zoom.x > zoom0, "the wheel zooms in")
	# A click on the build bar's Field button picks the field and builds nothing under the button.
	var field_buttons: Array[Button] = []
	for n in game.hud.find_children("*", "Button", true, false):
		var bt := n as Button
		if bt != null and bt.is_visible_in_tree() and bt.text.begins_with("Field"):
			field_buttons.append(bt)
	t.check(field_buttons.size() == 1, "one Field button on the build bar")
	if field_buttons.size() == 1:
		await t.process_frame
		var bp := field_buttons[0].get_global_rect().get_center()
		var count0 := sim.buildings.live_count()
		_push_motion(game, bp)
		_push_button(game, bp, MOUSE_BUTTON_LEFT, true)
		_push_button(game, bp, MOUSE_BUTTON_LEFT, false)
		t.eq(game.tool, KDefs.B_FIELD, "clicking the Field button picks the field")
		t.eq(sim.buildings.live_count(), count0, "the click on the button also built on the map")
	await _finish(t, game)
	t.root.size = old_size


func test_speed_pause_and_menus_stop_time(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(5)
	_key(game, KEY_3)
	t.eq(game.speed, 3, "3 picks the fastest speed")
	t.check(await _wait_for_day(t, game, game.sim.day, 3000), "days do not pass at speed 3")
	_key(game, KEY_SPACE)
	t.eq(game.speed, 0, "Space pauses")
	await t.process_frame
	var d := game.sim.day
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600:
		await t.process_frame
	t.eq(game.sim.day, d, "days passed while paused")
	_key(game, KEY_SPACE)
	t.eq(game.speed, 1, "Space again resumes at normal speed")
	_key(game, KEY_3)
	_key(game, KEY_ESCAPE)
	t.eq(game.menus.current(), "pause", "Esc opens the pause menu")
	t.check(game.menus.blocks_time(), "the pause menu does not stop time")
	await t.process_frame
	d = game.sim.day
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600:
		await t.process_frame
	t.eq(game.sim.day, d, "days passed behind the pause menu")
	game.menus.show_settings("pause")
	t.eq(game.menus.current(), "settings", "Settings opens from the pause menu")
	_esc_to_menus(game)
	t.eq(game.menus.current(), "pause", "Esc in settings goes back to the pause menu")
	game.menus.show_saves(true, "pause")
	t.eq(game.menus.current(), "saves", "Save opens the slots")
	_esc_to_menus(game)
	t.eq(game.menus.current(), "pause", "Esc in the slots goes back to the pause menu")
	_esc_to_menus(game)
	t.eq(game.menus.current(), "", "Esc in the pause menu returns to the valley")
	t.check(await _wait_for_day(t, game, game.sim.day, 3000), "time does not run again after the menu")
	await _finish(t, game)


func test_ledgers_and_map_views(t) -> void:
	var game: KGame = await _boot(t)
	game.panels.toggle("market")
	t.eq(game.panels.current, "", "a ledger opened on the title screen")
	game.new_game(11)
	game.step_days(20, KAutoplay.new())   # the autoplayer answers petitions, so no card covers the map
	var keys: Array[Key] = [KEY_F1, KEY_F2, KEY_F3, KEY_F4]
	var names: PackedStringArray = ["market", "council", "charters", "chronicle"]
	for k in keys.size():
		_key(game, keys[k])
		t.eq(game.panels.current, names[k], "key %s" % OS.get_keycode_string(keys[k]))
		game.panels._run_updaters()
		await t.process_frame
	_key(game, KEY_F4)
	t.eq(game.panels.current, "", "the same key closes its ledger")
	_key(game, KEY_F1)
	_key(game, KEY_ESCAPE)
	t.eq(game.panels.current, "", "Esc closes the ledger")
	t.eq(game.menus.current(), "", "Esc closing a ledger also opened the menu")
	game.step_days(340, KAutoplay.new())   # a village of a year and more, with workplaces side by side
	_key(game, KEY_C)
	t.check(game.overlay.show_chains, "C shows the production chains")
	await t.process_frame
	t.near(game.ground._season_shown, game.ground._season_value(), 0.001, "the ground still shows an old season after 340 days stepped at once")
	var tags: Array[Dictionary] = game.overlay._tags
	t.check(tags.size() >= 10, "the chain view tags the workplaces' output")
	var covered := 0
	for i in tags.size():
		for j in range(i + 1, tags.size()):
			if Rect2(tags[i]["box"]).intersects(Rect2(tags[j]["box"])):
				covered += 1
	t.eq(covered, 0, "chain tags covering one another")
	var a := Rect2(0.0, 0.0, 80.0, 20.0)
	var placed: Array[Rect2] = [a]
	t.eq(KOverlayView.free_spot(a, placed), Rect2(0.0, -23.0, 80.0, 20.0), "a tag on top of another moves up one height")
	t.note("%d chain tags, none covering another" % tags.size())
	_key(game, KEY_C)
	t.check(not game.overlay.show_chains, "C again hides them")
	_key(game, KEY_V)
	t.check(game.show_soil, "V shows the soil")
	_key(game, KEY_V)
	t.check(not game.show_soil, "V again hides it")
	await _finish(t, game)


## The smaller windows the settings offer: the top bar, with every ledger button, stays on the screen.
func test_the_top_bar_fits_narrow_windows(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(7)
	game.step_days(400, KAutoplay.new())
	await t.process_frame
	var size0: Vector2i = t.root.size
	for res: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900)]:
		t.root.size = res
		for k in 3:
			await t.process_frame
		var s := game.ui_layer.scale.x
		var right := game.hud._top.get_global_rect().end.x * s
		t.check(right <= float(res.x) + 0.5, "at %dx%d the top bar ends at %.0f px, off the screen" % [res.x, res.y, right])
		t.note("%dx%d: interface at %d%%, top bar ends at %.0f px" % [res.x, res.y, roundi(s * 100.0), right])
	# The largest interface size asked for in a 1600-wide window is kept only as far as the bar fits.
	var scale0: float = Settings.ui_scale
	Settings.ui_scale = 1.5
	Settings.changed.emit()
	await t.process_frame
	var s15 := game.ui_layer.scale.x
	var right15 := game.hud._top.get_global_rect().end.x * s15
	t.check(right15 <= 1600.5, "at 150%% the top bar ends at %.0f px, off the screen" % right15)
	t.check(s15 > 1.0, "asking for a larger interface left it at %d%%" % roundi(s15 * 100.0))
	t.note("1600x900 at 150%% asked: interface at %d%%, top bar ends at %.0f px" % [roundi(s15 * 100.0), right15])
	Settings.ui_scale = scale0
	Settings.changed.emit()
	t.root.size = size0
	await t.process_frame
	await _finish(t, game)


func test_council_card_waits_for_an_answer(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(1)
	var ap := KAutoplay.new()
	ap.decide_council = false
	for k in 500:
		game.step_days(1, ap)
		if game.held_by_card:
			break
	t.check(game.held_by_card, "no petition reached the council in 500 days")
	if game.held_by_card:
		t.eq(game.menus.current(), "council", "the petition card is shown")
		t.check(game.menus.blocks_time(), "the card does not stop time")
		var decided := game.sim.politics.history.size()
		# Esc opens the pause menu over the card; leaving it brings the card back.
		_key(game, KEY_ESCAPE)
		t.eq(game.menus.current(), "pause", "Esc over the petition opens the pause menu")
		_esc_to_menus(game)
		t.eq(game.menus.current(), "council", "the petition is back after the pause menu")
		var buttons := _buttons(game)
		t.check(buttons.size() >= 2, "the card offers fewer than two answers")
		if buttons.size() >= 1:
			buttons[0].pressed.emit()
		t.check(not game.held_by_card, "the answer did not release the game")
		t.eq(game.menus.current(), "", "the card stays after the answer")
		t.eq(game.sim.politics.history.size(), decided + 1, "the answer is not in the council's record")
	await _finish(t, game)


func test_save_and_load_through_the_slots(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(77)
	var ap := KAutoplay.new()
	game.step_days(31, ap)
	t.check(FileAccess.file_exists(game.slot_path(KGame.AUTOSAVE)), "no autosave at the turn of the season")
	# Save from the pause menu's slot screen.
	_key(game, KEY_ESCAPE)
	game.menus.show_saves(true, "pause")
	var save_buttons := _buttons(game, "Save here")
	t.eq(save_buttons.size(), KGame.SLOTS.size(), "one Save button per slot")
	if save_buttons.is_empty():
		await _finish(t, game)
		return
	save_buttons[0].pressed.emit()
	t.check(FileAccess.file_exists(game.slot_path("slot1")), "slot 1 was not written")
	var saved_day := game.sim.day
	var saved_hash := game.sim.state_hash()
	game.menus.hide_all()
	game.step_days(20, ap)
	t.check(game.sim.state_hash() != saved_hash, "the game did not move on after saving")
	# A damaged file in slot 2 is refused and the running game stays as it was.
	var f := FileAccess.open(game.slot_path("slot2"), FileAccess.WRITE)
	f.store_string("RSIM this is not a village")
	f.close()
	var running := game.sim
	var running_hash := running.state_hash()
	game.menus.show_saves(false, "pause")
	var load_buttons := _buttons(game, "Load")
	t.eq(load_buttons.size(), KGame.SLOTS.size() + 1, "one Load button per slot and the autosave")
	if load_buttons.size() >= 3:
		t.check(load_buttons[2].disabled, "slot 3 is empty but its Load button is enabled")
		load_buttons[1].pressed.emit()
		t.check(game.menus._message.text.begins_with("This save was refused"), "the damaged slot's refusal is not shown: '%s'" % game.menus._message.text)
		t.check(game.sim == running and game.sim.state_hash() == running_hash, "a refused load changed the running game")
		t.eq(game.load_game("slot3"), "There is no save in this slot.", "loading an empty slot")
		t.check(game.sim == running, "loading an empty slot changed the running game")
		# Slot 1 loads the saved day exactly.
		load_buttons[0].pressed.emit()
		t.eq(game.sim.day, saved_day, "the loaded day")
		t.eq(game.sim.state_hash(), saved_hash, "the loaded game is the saved game")
		t.eq(game.menus.current(), "", "the slot screen stays after a load")
	var saved_name := game.sim.terrain.name
	t.eq(game.latest_slot(), "slot1", "the newest readable save")
	# Continue on the title screen opens the newest save.
	game.to_menu()
	await t.process_frame
	var cont := _buttons(game, "Continue: %s, %s" % [saved_name, KDefs.date_text(saved_day)])
	t.eq(cont.size(), 1, "the title's Continue button names the newest save")
	game.menus._on_continue()
	t.eq(game.mode, KGame.MODE_PLAY, "Continue did not start the game")
	t.eq(game.sim.state_hash(), saved_hash, "Continue opened another game")
	await _finish(t, game)


func test_end_of_the_game(t) -> void:
	var game: KGame = await _boot(t)
	game.new_game(3)
	game.sim.progress.outcome = KProgression.OUTCOME_FAMINE
	game._check_end()
	t.check(game.end_shown, "a famine did not end the game")
	t.eq(game.menus.current(), "end", "the end screen is shown")
	t.eq(_buttons(game, "Play on").size(), 0, "a lost game offers to play on")
	t.check(not game.sim.step_day(), "the lost game goes on")
	_key(game, KEY_ESCAPE)
	t.eq(game.menus.current(), "pause", "Esc on the end screen opens the pause menu")
	_buttons(game, "Return to the valley")[0].pressed.emit()
	t.eq(game.menus.current(), "end", "the end screen is back after the pause menu")
	_buttons(game, "Leave to the title screen")[0].pressed.emit()
	t.eq(game.mode, KGame.MODE_MENU, "leaving the end screen")
	game.new_game(3)
	game.sim.progress.outcome = KProgression.OUTCOME_VICTORY
	game._check_end()
	t.eq(game.menus.current(), "end", "the victory screen is shown")
	var play_on := _buttons(game, "Play on")
	t.eq(play_on.size(), 1, "a won game offers to play on")
	if play_on.size() == 1:
		play_on[0].pressed.emit()
		t.check(not game.end_shown and game.menus.current() == "", "Play on did not return to the valley")
		t.check(game.sim.step_day(), "the city does not go on after Play on")
	await _finish(t, game)


func test_settings_are_kept_and_bad_files_ignored(t) -> void:
	DirAccess.make_dir_recursive_absolute(SETTINGS_FILE.get_base_dir())
	var script: GDScript = load("res://scripts/core/settings.gd")
	var a: Node = script.new()
	a.path = SETTINGS_FILE
	a.master_volume = 0.35
	a.music_volume = 0.2
	a.sfx_volume = 0.9
	a.window_mode = 1
	a.resolution = Vector2i(1920, 1080)
	a.ui_scale = 1.25
	a.tutorial = false
	t.eq(a.save_settings(), OK, "settings written")
	t.check(not FileAccess.file_exists(SETTINGS_FILE + ".tmp"), "the temporary settings file was left behind")
	var b: Node = script.new()
	b.path = SETTINGS_FILE
	t.check(b.load_settings(), "settings read back")
	t.near(b.master_volume, 0.35, 0.0001, "master volume kept")
	t.near(b.music_volume, 0.2, 0.0001, "music volume kept")
	t.near(b.sfx_volume, 0.9, 0.0001, "effects volume kept")
	t.eq(b.window_mode, 1, "window mode kept")
	t.eq(b.resolution, Vector2i(1920, 1080), "resolution kept")
	t.near(b.ui_scale, 1.25, 0.0001, "interface size kept")
	t.eq(b.tutorial, false, "tutorial choice kept")
	t.eq(b.load_error, "", "no complaint about a good file")
	# Damaged: defaults, a note, no crash. The line check refuses it before Godot's parser prints an error.
	var f := FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
	f.store_string("[audio\nmaster = = 0.3\n")
	f.close()
	t.check(not b.load_settings(), "a damaged settings file was accepted")
	t.check(b.load_error.contains("unreadable"), "damaged settings: '%s'" % b.load_error)
	t.near(b.master_volume, 0.8, 0.0001, "damaged settings: master volume back to default")
	t.eq(b.resolution, Vector2i(1600, 900), "damaged settings: resolution back to default")
	# Wrong types and values out of range: each falls back or is clamped.
	f = FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
	f.store_string("[audio]\nmaster=\"loud\"\nmusic=7.5\nsfx=-2\n[video]\nwindow_mode=9\nresolution=Vector2i(13, 7)\nui_scale=0.93\n[game]\ntutorial=\"yes\"\n")
	f.close()
	t.check(b.load_settings(), "a readable settings file with bad values was refused whole")
	t.near(b.master_volume, 0.8, 0.0001, "a word for the master volume")
	t.near(b.music_volume, 1.0, 0.0001, "music volume above 1")
	t.near(b.sfx_volume, 0.0, 0.0001, "effects volume below 0")
	t.eq(b.window_mode, 2, "window mode out of range")
	t.eq(b.resolution, Vector2i(1600, 900), "a resolution not on the list")
	t.near(b.ui_scale, 0.9, 0.0001, "interface size snaps to the nearest offered")
	t.eq(b.tutorial, true, "a word for the tutorial switch")
	# Edited by hand: spaces around "=", Windows line ends and a comment are still a plain file.
	f = FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
	f.store_string("; turned down\r\n[audio]\r\nmaster = 0.3\r\n\r\n[video]\r\nresolution = Vector2i( 1280 , 720 )\r\n")
	f.close()
	t.check(b.load_settings(), "a hand-edited plain settings file was refused: '%s'" % b.load_error)
	t.near(b.master_volume, 0.3, 0.0001, "hand-edited master volume")
	t.eq(b.resolution, Vector2i(1280, 720), "hand-edited resolution")
	# A file that tries to build engine objects or load a resource is refused before it is parsed, however
	# the name and its bracket are spaced: Godot's parser accepts spaces, tabs and comments between them,
	# and Resource("path") runs the static initialiser of the script it loads.
	var hostile: PackedStringArray = [
		"[audio]\nmaster=Object(Node,\"script\":null)\n",
		"[audio]\nmaster=Object (RefCounted,\"script\":null)\n",
		"[audio]\nmaster=Object\t(RefCounted,\"script\":null)\n",
		"[audio]\nmaster=Object;x\n(RefCounted,\"script\":null)\n",
		"[audio]\nmaster=Resource (\"res://icon.svg\")\n",
		"[audio]\nmaster=ExtResource(\"1\")\n",
		"[audio]\nmaster=[Resource(\"res://icon.svg\")]\n",
	]
	for text in hostile:
		f = FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		t.check(not b.load_settings(), "a settings file with an object was accepted: %s" % text.c_escape())
		var want := "unreadable" if text.contains(";") else "objects"
		t.check(b.load_error.contains(want), "object settings: '%s'" % b.load_error)
		t.near(b.master_volume, 0.8, 0.0001, "object settings: master volume back to default")
	# A missing file is not an error.
	DirAccess.remove_absolute(SETTINGS_FILE)
	t.check(not b.load_settings(), "a missing settings file reads as present")
	t.eq(b.load_error, "", "a missing settings file is reported as a problem")
	a.free()
	b.free()
