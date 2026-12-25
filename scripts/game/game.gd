class_name KGame
extends Node
## The game controller: owns the simulation, the fixed-tick clock, the map views, the camera and the
## interface, and turns input into the simulation's commands. Every button of the interface and every
## step of the capture tour calls the functions in the "commands" section below.

signal sim_bound
signal toast(text: String, kind: int)
signal tool_changed
signal day_passed

const MODE_MENU := 0
const MODE_PLAY := 1
## Days per second at each speed (0 = paused).
const SPEEDS: PackedFloat32Array = [0.0, 0.6, 1.5, 4.0]
const SLOTS: PackedStringArray = ["slot1", "slot2", "slot3"]
const AUTOSAVE := "autosave"
const TILE := 24.0
const ZOOM_MIN := 0.45
const ZOOM_MAX := 2.2
## The title's backdrop valley: the scripted player grows it for 25 years without an end (the earlier
## seed 20261225 starved in its second summer, a few seconds after the title appeared).
const MENU_SEED := 2

const TOOL_SELECT := KOverlayView.TOOL_SELECT
const TOOL_ROAD := KOverlayView.TOOL_ROAD
const TOOL_DEMOLISH := KOverlayView.TOOL_DEMOLISH

var sim: KSim
var mode := MODE_MENU
var speed := 1
var tool := TOOL_SELECT
var selected := -1
var hover := Vector2i(-1, -1)
var drag_from := Vector2i(-1, -1)
var tutorial := KTutorial.new()
var backdrop_autoplay: KAutoplay
var clock := RoninClock.new(1, 2)
var tick_times := RoninBench.new(240)
var frame_times := RoninBench.new(240)
var save_dir := KSaveIO.SAVE_DIR
var held_by_card := false
var end_shown := false
var show_soil := false
var capture_mode := false
## Set by the capture tour: the clock does not advance days by itself, so only the tour's own steps move
## the calendar and every tour run gives the same pictures.
var tour_hold := false

var world: Node2D
var ground: KGroundView
var structures: KStructureView
var life: KLifeView
var overlay: KOverlayView
var camera: Camera2D
var atlas: KArtAtlas
var fx: KWeatherFx
var ui_layer: CanvasLayer
var ui_root: Control
var hud: KHud
var panels: KPanels
var menus: KMenus

var _panning := false
var _pan_last := Vector2.ZERO
var _menu_drift := 0.0
var _last_day := -1


func _ready() -> void:
	capture_mode = RoninCapture.enabled
	clock.max_steps_per_frame = 3
	clock.budget_usec = 14000
	atlas = KArtAtlas.new()
	add_child(atlas)
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	ground = KGroundView.new()
	structures = KStructureView.new()
	structures.atlas = atlas
	life = KLifeView.new()
	life.atlas = atlas
	overlay = KOverlayView.new()
	overlay.atlas = atlas
	for n: Node in [ground, structures, life, overlay]:
		world.add_child(n)
	camera = Camera2D.new()
	world.add_child(camera)
	camera.make_current()
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 1
	add_child(fx_layer)
	fx = KWeatherFx.new()
	fx_layer.add_child(fx)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 2
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.theme = KTheme.build()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)
	hud = KHud.new(self)
	panels = KPanels.new(self)
	menus = KMenus.new(self)
	for c: Control in [hud, panels, menus]:
		ui_root.add_child(c)
	get_viewport().size_changed.connect(_layout_ui)
	Settings.changed.connect(_layout_ui)
	hud.top_width_changed.connect(_layout_ui, CONNECT_DEFERRED)
	_layout_ui()
	_start_menu()
	Sfx.start_music()
	if capture_mode:
		# The tour drives the game through its commands; the real pointer, wherever it rests, must not
		# light up buttons or raise tooltips in the pictures.
		get_viewport().gui_disable_input = true
		# A close request in the middle of the tour (another program closing windows) is noted and
		# ignored; the tour quits by itself when it is done.
		get_tree().auto_accept_quit = false
		var tour := KCaptureTour.new()
		tour.game = self
		add_child(tour)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and capture_mode:
		print("[tour] a request to close the window arrived during the capture and was ignored")


func _layout_ui() -> void:
	var s: float = Settings.ui_scale
	var vp := get_viewport().get_visible_rect().size
	# The top bar keeps the town's figures and every ledger button in one row. A window too narrow for it at
	# the chosen interface size (1280 or 1366 wide at 100%, or 1600 at 125%) gets a smaller interface
	# instead of a bar that runs off the screen; the size steps by 5% so changing figures do not make it
	# breathe.
	var need := hud.top_min_width()
	if need * s > vp.x:
		s = maxf(0.5, floorf(vp.x / need * 20.0) / 20.0)
	ui_layer.scale = Vector2(s, s)
	ui_root.position = Vector2.ZERO
	ui_root.size = vp / s


# --- binding a simulation to the views ----------------------------------------------------------------

func _bind(s: KSim) -> void:
	sim = s
	overlay.show_markers = true
	ground.bind(sim)
	structures.bind(sim)
	life.bind(sim)
	overlay.bind(sim)
	fx.sim = sim
	selected = -1
	overlay.selected = -1
	end_shown = false
	held_by_card = false
	_last_day = sim.day
	clock.reset()
	camera.limit_left = int(-KStructureView.BORDER)
	camera.limit_top = int(-KStructureView.BORDER)
	camera.limit_right = int(sim.terrain.w * TILE + KStructureView.BORDER)
	camera.limit_bottom = int(sim.terrain.h * TILE + KStructureView.BORDER)
	sim_bound.emit()


func _start_menu() -> void:
	mode = MODE_MENU
	var s := KSim.new()
	s.new_game(MENU_SEED)
	backdrop_autoplay = KAutoplay.new()
	_bind(s)
	overlay.show_markers = false
	focus_tile(sim.terrain.green, 0.8)
	set_speed(1)
	menus.show_main()
	hud.visible = false


# --- the frame ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	frame_times.push(delta * 1000.0)
	if sim == null:
		return
	if mode == MODE_MENU:
		# The title's valley lives: the autoplayer founds a village behind the menu, and plays on past an
		# end (as a player may) so the backdrop never stands still.
		var t0 := Time.get_ticks_usec()
		if sim.game_over():
			sim.progress.continued = true
		if Engine.get_process_frames() % 2 == 0 and not tour_hold:
			backdrop_autoplay.step(sim)
			sim.step_day()
		tick_times.push(float(Time.get_ticks_usec() - t0))
		_menu_drift += delta
		camera.position += Vector2(cos(_menu_drift * 0.05), sin(_menu_drift * 0.031)) * delta * 9.0
	else:
		_pan_keys(delta)
		clock.time_scale = SPEEDS[speed]
		clock.paused = speed == 0 or held_by_card or end_shown or menus.blocks_time() or tour_hold
		clock.advance(delta, _tick)
	life.day_frac = float(sim.day) + clock.alpha
	life.view_rect = _view_rect()
	overlay.tool = tool
	overlay.hover = hover
	overlay.drag_from = drag_from
	_clamp_camera()


func _tick() -> void:
	var t0 := Time.get_ticks_usec()
	var alive := sim.step_day()
	tick_times.push(float(Time.get_ticks_usec() - t0))
	if not alive:
		_check_end()
		return
	_after_day()


func _after_day(show_card: bool = true) -> void:
	if KDefs.day_in_season(sim.day) == 0 and sim.day > 0 and mode == MODE_PLAY and not capture_mode:
		var err := save_game(AUTOSAVE, true)
		if err != "":
			toast.emit("Autosave failed: " + err, 1)
	if tutorial.update(sim):
		hud.refresh_note()
	if show_card and sim.politics.has_pending() and not held_by_card and mode == MODE_PLAY:
		held_by_card = true
		Sfx.play("bell")
		menus.show_council_card()
	_check_end()
	day_passed.emit()


func _check_end() -> void:
	if mode == MODE_PLAY and sim.game_over() and not end_shown:
		end_shown = true
		Sfx.play("charter" if sim.progress.outcome == KProgression.OUTCOME_VICTORY else "bell")
		menus.show_end()


# --- camera ---------------------------------------------------------------------------------------------

func _view_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var z := camera.zoom.x
	return Rect2(camera.get_screen_center_position() - vp * 0.5 / z, vp / z)


func _clamp_camera() -> void:
	if sim == null:
		return
	var m := Vector2(sim.terrain.w, sim.terrain.h) * TILE
	camera.position = camera.position.clamp(Vector2.ZERO, m)


func focus_tile(tile: Vector2i, zoom: float = -1.0) -> void:
	camera.position = (Vector2(tile) + Vector2(1.5, 1.5)) * TILE
	if zoom > 0.0:
		camera.zoom = Vector2(zoom, zoom)
	camera.reset_smoothing()


func zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := _screen_to_world(screen_pos)
	var z := clampf(camera.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	var after := _screen_to_world(screen_pos)
	camera.position += before - after


func _screen_to_world(p: Vector2) -> Vector2:
	return world.get_canvas_transform().affine_inverse() * p


func tile_at_screen(p: Vector2) -> Vector2i:
	var w := _screen_to_world(p)
	return Vector2i(floori(w.x / TILE), floori(w.y / TILE))


func _pan_keys(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v != Vector2.ZERO:
		camera.position += v.normalized() * 900.0 * delta / camera.zoom.x


# --- input ------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if capture_mode:
		return   # the capture tour drives the game; stray pointer or key events would change its pictures
	if mode != MODE_PLAY or sim == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning:
			camera.position -= (mm.position - _pan_last) / camera.zoom.x
			_pan_last = mm.position
		hover = tile_at_screen(mm.position)
		hud.hover_changed()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					zoom_at(1.12, mb.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					zoom_at(1.0 / 1.12, mb.position)
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
				_pan_last = mb.position
			MOUSE_BUTTON_RIGHT:
				if mb.pressed and tool != TOOL_SELECT:
					cancel_tool()
				else:
					_panning = mb.pressed
					_pan_last = mb.position
			MOUSE_BUTTON_LEFT:
				hover = tile_at_screen(mb.position)
				if mb.pressed:
					_press(hover)
				else:
					_release(hover)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		if _key((event as InputEventKey).keycode):
			get_viewport().set_input_as_handled()


func _press(tile: Vector2i) -> void:
	if tool == TOOL_ROAD:
		drag_from = tile
	elif tool == TOOL_DEMOLISH:
		demolish_at(tile)
	elif tool >= 0 and tool < KDefs.BUILDING_COUNT:
		place_building(tool, KOverlayView.anchor_for(tool, tile))
	else:
		select_at(tile)


func _release(tile: Vector2i) -> void:
	if tool == TOOL_ROAD and drag_from.x >= 0:
		lay_road(drag_from, tile)
		drag_from = Vector2i(-1, -1)


## Keys of the map (Esc, speeds, tools, overlays, panels). Returns true when used.
func _key(k: Key) -> bool:
	match k:
		KEY_ESCAPE:
			if tool != TOOL_SELECT:
				cancel_tool()
			elif panels.any_open():
				panels.close_all()
			elif selected >= 0:
				select_building(-1)
			else:
				menus.show_pause()
		KEY_SPACE:
			toggle_pause()
		KEY_1:
			set_speed(1)
		KEY_2:
			set_speed(2)
		KEY_3:
			set_speed(3)
		KEY_R:
			select_tool(TOOL_ROAD)
		KEY_X:
			select_tool(TOOL_DEMOLISH)
		KEY_C:
			toggle_chains()
		KEY_V:
			toggle_soil()
		KEY_F1:
			panels.toggle("market")
		KEY_F2:
			panels.toggle("council")
		KEY_F3:
			panels.toggle("charters")
		KEY_F4:
			panels.toggle("chronicle")
		_:
			var letter := OS.get_keycode_string(k)
			for type in KDefs.BUILDING_COUNT:
				if String(KDefs.building(type)["key"]) == letter and letter != "":
					select_tool(type)
					return true
			return false
	return true


# --- commands (the interface and the capture tour call these) -------------------------------------------

func new_game(seed_value: int) -> void:
	var s := KSim.new()
	s.new_game(seed_value)
	mode = MODE_PLAY
	backdrop_autoplay = null
	_bind(s)
	tutorial = KTutorial.new()
	tutorial.hidden = not Settings.tutorial
	tutorial.reset(sim)
	focus_tile(sim.terrain.green, 1.0)
	set_speed(1)
	cancel_tool()
	menus.hide_all()
	panels.close_all()
	hud.visible = true
	hud.rebuild()
	toast.emit("The founders of %s camp on the green." % sim.terrain.name, 0)


func slot_path(slot: String) -> String:
	return save_dir.path_join(slot + ".rksave")


## Save to a slot. Returns "" or a sentence saying what went wrong.
func save_game(slot: String, quiet: bool = false) -> String:
	if sim == null or mode != MODE_PLAY:
		return "no game to save"
	var err := KSaveIO.save_file(sim, slot_path(slot))
	if err != OK:
		return "could not write the save (%s)" % error_string(err)
	if not quiet:
		toast.emit("Saved: %s, %s." % [sim.terrain.name, KDefs.date_text(sim.day)], 0)
	return ""


## Load a slot. Returns "" or the reason the save was refused (the running game is untouched then).
func load_game(slot: String) -> String:
	var res := KSaveIO.load_file(slot_path(slot))
	if not res["ok"]:
		Sfx.play("error")
		return String(res["error"])
	mode = MODE_PLAY
	backdrop_autoplay = null
	_bind(res["sim"])
	tutorial = KTutorial.new()
	tutorial.hidden = not Settings.tutorial
	tutorial.reset(sim)
	tutorial.step = KTutorial.STEPS.size() if sim.day > 60 else 0
	focus_tile(sim.terrain.green, 1.0)
	set_speed(1)
	cancel_tool()
	menus.hide_all()
	panels.close_all()
	hud.visible = true
	hud.rebuild()
	toast.emit("Loaded: %s, %s." % [sim.terrain.name, KDefs.date_text(sim.day)], 0)
	if sim.politics.has_pending():
		held_by_card = true
		menus.show_council_card()
	return ""


## The newest readable save (autosave included), or "".
func latest_slot() -> String:
	var best := ""
	var best_t := -1
	for slot in Array(SLOTS) + [AUTOSAVE]:
		var info := KSaveIO.peek(slot_path(slot))
		if info.get("exists", false) and not info.get("error", true) and int(info["modified"]) > best_t:
			best_t = int(info["modified"])
			best = slot
	return best


func to_menu() -> void:
	panels.close_all()
	menus.hide_all()
	_start_menu()


func set_speed(n: int) -> void:
	speed = clampi(n, 0, SPEEDS.size() - 1)
	hud.refresh_speed()


func toggle_pause() -> void:
	set_speed(1 if speed == 0 else 0)


func select_tool(t: int) -> void:
	if t >= 0 and t < KDefs.BUILDING_COUNT and int(KDefs.building(t)["tier"]) >= KDefs.TIER_NAMES.size():
		Sfx.play("error")   # the village green: placed once by the founders, never by the player
		return
	if t >= 0 and t < KDefs.BUILDING_COUNT and int(KDefs.building(t)["tier"]) > sim.progress.tier:
		toast.emit("The %s needs the %s charter." % [String(KDefs.building(t)["name"]).to_lower(), KDefs.TIER_NAMES[int(KDefs.building(t)["tier"])].to_lower()], 1)
		Sfx.play("error")
		return
	tool = t
	drag_from = Vector2i(-1, -1)
	Sfx.play("click")
	tool_changed.emit()


func cancel_tool() -> void:
	tool = TOOL_SELECT
	drag_from = Vector2i(-1, -1)
	tool_changed.emit()


## Place a building with its top-left tile at `at`. Returns "" or why it cannot go there.
func place_building(type: int, at: Vector2i) -> String:
	var why := sim.can_place(type, at.x, at.y)
	if why != "":
		toast.emit("%s: %s." % [String(KDefs.building(type)["name"]), why], 1)
		Sfx.play("error")
		return why
	sim.place(type, at.x, at.y)
	Sfx.play("place")
	return ""


func lay_road(a: Vector2i, b: Vector2i) -> int:
	var n := sim.road_line(a, b)
	if n > 0:
		Sfx.play("road")
	elif a == b and sim.terrain.in_bounds(a.x, a.y):
		var why := sim.can_road(a.x, a.y)
		if why != "":
			toast.emit("Road: %s." % why, 1)
			Sfx.play("error")
	return n


func demolish_at(tile: Vector2i) -> bool:
	var ok := sim.demolish(tile.x, tile.y)
	if ok:
		Sfx.play("demolish")
		if selected >= 0 and not sim.buildings.alive(selected):
			select_building(-1)
	return ok


func select_at(tile: Vector2i) -> void:
	if not sim.terrain.in_bounds(tile.x, tile.y):
		select_building(-1)
		return
	select_building(sim.buildings.occ[sim.terrain.idx(tile.x, tile.y)])


func select_building(id: int) -> void:
	selected = id
	overlay.selected = id
	hud.refresh_info()
	if id >= 0:
		Sfx.play("click")


func toggle_chains() -> void:
	overlay.show_chains = not overlay.show_chains
	Sfx.play("page")
	hud.refresh_toggles()


func toggle_soil() -> void:
	show_soil = not show_soil
	ground.set_show_fertility(show_soil)
	Sfx.play("page")
	hud.refresh_toggles()


func decide(option: int) -> bool:
	var ok := sim.decide(option)
	if ok:
		held_by_card = false
		Sfx.play("click")
	return ok


func claim_charter() -> bool:
	var ok := sim.claim_charter()
	if ok:
		Sfx.play("charter")
		toast.emit("%s is granted a %s charter." % [sim.terrain.name, KDefs.TIER_NAMES[sim.progress.tier].to_lower()], 0)
		hud.rebuild()
	return ok


func continue_after_end() -> void:
	sim.progress.continued = true
	end_shown = false


func set_tax(level: int) -> void:
	sim.set_tax(level)


func set_wage(level: int) -> void:
	sim.set_wage(level)


func set_limit(good: int, n: int) -> void:
	sim.set_limit(good, n)


func set_trade_order(good: int, order_mode: int, level: int) -> void:
	sim.set_trade_order(good, order_mode, level)


## Run `days` days at once (the capture tour and the debug key use it), with or without the autoplayer.
func step_days(days: int, player: KAutoplay = null) -> void:
	for k in days:
		if player != null:
			player.step(sim)
		var t0 := Time.get_ticks_usec()
		if not sim.step_day():
			_check_end()
			break
		tick_times.push(float(Time.get_ticks_usec() - t0))
		_after_day(player == null or not player.decide_council)
