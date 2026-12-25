class_name KMenus
extends Control
## The screens that stop play: the title screen, the pause menu (Esc), save and load slots, settings, the
## council's petition card and the end of the game. Each sits on a linen veil that blocks the map.

var game: KGame
var _veil: ColorRect
var _screen: Control
var _kind := ""
var _back_to := ""
var _seed_edit: LineEdit
var _message: Label


func _init(g: KGame) -> void:
	game = g
	name = "Menus"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_veil = ColorRect.new()
	_veil.color = KPal.with_alpha(KPal.LINEN_SHADE, 0.55)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.visible = false
	add_child(_veil)


func current() -> String:
	return _kind


func blocks_time() -> bool:
	return _kind != "" and game.mode == KGame.MODE_PLAY


## Close the pause menu, or a screen opened from it, and bring back what still waits for the player: the
## end of the game or the council's petition (both hold the clock, so losing them would stall the game).
func resume() -> void:
	hide_all()
	if game.mode != KGame.MODE_PLAY or game.sim == null:
		return
	if game.end_shown:
		show_end()
	elif game.held_by_card and game.sim.politics.has_pending():
		show_council_card()


func hide_all() -> void:
	_kind = ""
	_veil.visible = false
	if _screen != null:
		_screen.queue_free()
		_screen = null


func _open(kind: String, veil: bool) -> VBoxContainer:
	hide_all()
	_kind = kind
	_veil.visible = veil
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	add_child(card)
	_screen = card
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	_center.call_deferred(card)
	return col


func _center(card: Control) -> void:
	if card == null or not is_instance_valid(card) or card != _screen:
		return
	card.reset_size()
	if _kind == "main":
		card.position = Vector2(64.0, ((size.y - card.size.y) * 0.5)).floor()
	else:
		card.position = ((size - card.size) * 0.5).floor()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or (event as InputEventKey).keycode != KEY_ESCAPE:
		return
	match _kind:
		"pause":
			resume()
			get_viewport().set_input_as_handled()
		"settings", "saves":
			_go_back()
			get_viewport().set_input_as_handled()


func _title(col: VBoxContainer, text: String, size_px: int = 30) -> void:
	var l := Label.new()
	l.theme_type_variation = "TitleLabel"
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	col.add_child(l)


func _button(col: Control, text: String, cb: Callable, min_w: float = 300.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 40.0)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		cb.call())
	col.add_child(b)
	return b


func _text(col: Control, text: String, variation: String = "", width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0.0)
	col.add_child(l)
	return l


# --- title screen ------------------------------------------------------------------------------------------

func show_main() -> void:
	var col := _open("main", false)
	_title(col, "Ronin: Kingdoms", 54)
	_text(col, "Found a village in a river valley and raise it, family by family, to a chartered city.", "StoryLabel", 380.0)
	col.add_child(HSeparator.new())
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	_text(seed_row, "Valley seed", "BoldLabel")
	_seed_edit = LineEdit.new()
	_seed_edit.text = str(_fresh_seed())
	_seed_edit.custom_minimum_size = Vector2(130.0, 36.0)
	_seed_edit.max_length = 10
	seed_row.add_child(_seed_edit)
	var another := Button.new()
	another.text = "Another"
	another.tooltip_text = "Pick another valley at random"
	another.pressed.connect(func() -> void:
		Sfx.play("click")
		_seed_edit.text = str(_fresh_seed()))
	seed_row.add_child(another)
	col.add_child(seed_row)
	_button(col, "Found a new village", _on_new)
	var latest := game.latest_slot()
	var cont := _button(col, "Continue", _on_continue)
	cont.disabled = latest == ""
	if latest != "":
		var info := KSaveIO.peek(game.slot_path(latest))
		cont.text = "Continue: %s, %s" % [String(info.get("name", "")), KDefs.date_text(int(info.get("day", 0)))]
	_button(col, "Load a saved village", show_saves.bind(false, "main"))
	_button(col, "Settings", show_settings.bind("main"))
	_button(col, "Quit", func() -> void: get_tree().quit())
	_message = _text(col, "", "SmallLabel", 380.0)
	col.add_child(HSeparator.new())
	_text(col, "Mouse: build and select, wheel to zoom, right-drag to pan.  Keys: WASD pan, Space pause, Esc menu.", "SmallLabel", 380.0)


static func _fresh_seed() -> int:
	return int(Time.get_unix_time_from_system()) % 1000000


func seed_text() -> String:
	return _seed_edit.text if _seed_edit != null else ""


func set_seed_text(t: String) -> void:
	if _seed_edit != null:
		_seed_edit.text = t


## The "Found a new village" button: reads the seed field (digits only; anything else is hashed).
func _on_new() -> void:
	var t := seed_text().strip_edges()
	var seed_value := int(t) if t.is_valid_int() else absi(hash(t)) % 1000000
	game.new_game(seed_value)


func _on_continue() -> void:
	var slot := game.latest_slot()
	if slot == "":
		return
	var err := game.load_game(slot)
	if err != "" and _message != null:
		_message.text = err


# --- pause ------------------------------------------------------------------------------------------------

func show_pause() -> void:
	if game.mode != KGame.MODE_PLAY:
		return
	var col := _open("pause", true)
	_title(col, "The reeve rests")
	_text(col, "%s, %s" % [game.sim.terrain.name, KDefs.date_text(game.sim.day)], "SmallLabel")
	_button(col, "Return to the valley", resume)
	_button(col, "Save", show_saves.bind(true, "pause"))
	_button(col, "Load", show_saves.bind(false, "pause"))
	_button(col, "Settings", show_settings.bind("pause"))
	_button(col, "Leave to the title screen", game.to_menu)
	_button(col, "Quit to desktop", func() -> void: get_tree().quit())


func _go_back() -> void:
	match _back_to:
		"pause":
			show_pause()
		"main":
			show_main()
		_:
			resume()


# --- save and load -----------------------------------------------------------------------------------------

func show_saves(saving: bool, back_to: String) -> void:
	_back_to = back_to
	var col := _open("saves", back_to != "main")
	_title(col, "Save the village" if saving else "Load a village")
	var slots := Array(KGame.SLOTS)
	if not saving:
		slots.append(KGame.AUTOSAVE)
	var msg := Label.new()
	for slot: String in slots:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := KSaveIO.peek(game.slot_path(slot))
		var label := "Autosave" if slot == KGame.AUTOSAVE else "Slot %s" % slot.substr(4)
		var desc := "empty"
		if info.get("exists", false):
			if info.get("error", false):
				desc = "unreadable"
			else:
				desc = "%s, %s  (%s)" % [String(info["name"]), KDefs.date_text(int(info["day"])), Time.get_datetime_string_from_unix_time(int(info["modified"]), true)]
		_text(row, label, "BoldLabel").custom_minimum_size = Vector2(90.0, 0.0)
		_text(row, desc, "", 0.0).custom_minimum_size = Vector2(420.0, 0.0)
		var b := Button.new()
		b.custom_minimum_size = Vector2(110.0, 36.0)
		if saving:
			b.text = "Save here"
			b.pressed.connect(func() -> void:
				var err := game.save_game(slot)
				Sfx.play("click" if err == "" else "error")
				if err == "":
					show_saves(true, back_to)
					_message.text = "Saved."
				else:
					msg.text = err)
		else:
			b.text = "Load"
			b.disabled = not info.get("exists", false)
			b.pressed.connect(func() -> void:
				var err := game.load_game(slot)
				if err != "":
					msg.text = "This save was refused: " + err)
		row.add_child(b)
		col.add_child(row)
	msg.theme_type_variation = "BoldLabel"
	msg.add_theme_color_override("font_color", KPal.MADDER_DEEP)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(640.0, 0.0)
	col.add_child(msg)
	_message = msg
	_button(col, "Back", _go_back, 160.0)


# --- settings ----------------------------------------------------------------------------------------------

func show_settings(back_to: String) -> void:
	_back_to = back_to
	var col := _open("settings", back_to != "main")
	_title(col, "Settings")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	_slider(grid, "Master volume", Settings.master_volume, func(v: float) -> void: Settings.master_volume = v)
	_slider(grid, "Music", Settings.music_volume, func(v: float) -> void: Settings.music_volume = v)
	_slider(grid, "Effects", Settings.sfx_volume, func(v: float) -> void: Settings.sfx_volume = v)
	_option(grid, "Window", Array(Settings.WINDOW_MODES), Settings.window_mode, func(i: int) -> void: Settings.window_mode = i)
	var res_names: Array = []
	for r in Settings.RESOLUTIONS:
		res_names.append("%d x %d" % [r.x, r.y])
	_option(grid, "Resolution (windowed)", res_names, maxi(0, Settings.RESOLUTIONS.find(Settings.resolution)),
		func(i: int) -> void: Settings.resolution = Settings.RESOLUTIONS[i])
	var scale_names: Array = []
	for v in Settings.UI_SCALES:
		scale_names.append("%d%%" % int(round(v * 100.0)))
	var scale_idx := 2
	for k in Settings.UI_SCALES.size():
		if is_equal_approx(Settings.UI_SCALES[k], Settings.ui_scale):
			scale_idx = k
	_option(grid, "Interface size", scale_names, scale_idx, func(i: int) -> void: Settings.ui_scale = Settings.UI_SCALES[i])
	_text(grid, "Reeve's notes", "BoldLabel")
	var tut := CheckBox.new()
	tut.text = "Show the first-game notes"
	tut.button_pressed = Settings.tutorial
	tut.toggled.connect(func(on: bool) -> void:
		Settings.tutorial = on
		game.tutorial.hidden = not on
		game.hud.refresh_note()
		_apply_settings())
	grid.add_child(tut)
	grid.add_child(Control.new())
	if Settings.load_error != "":
		_text(col, Settings.load_error, "SmallLabel", 520.0)
	_text(col, "Settings are kept in settings.cfg in the game's data folder (user://, see the README).", "SmallLabel", 560.0)
	_button(col, "Back", _go_back, 160.0)


func _apply_settings() -> void:
	Settings.apply(true)
	var err := Settings.save_settings()
	if err != OK:
		game.toast.emit("Settings could not be saved (%s)." % error_string(err), 1)


func _slider(grid: GridContainer, label: String, value: float, setter: Callable) -> void:
	_text(grid, label, "BoldLabel")
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(260.0, 28.0)
	var shown := Label.new()
	shown.custom_minimum_size = Vector2(52.0, 0.0)
	shown.text = "%d%%" % int(round(value * 100.0))
	s.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		shown.text = "%d%%" % int(round(v * 100.0))
		Settings.apply(false)
		Settings.save_settings())
	grid.add_child(s)
	grid.add_child(shown)


func _option(grid: GridContainer, label: String, names: Array, selected: int, setter: Callable) -> void:
	_text(grid, label, "BoldLabel")
	var o := OptionButton.new()
	for n in names:
		o.add_item(String(n))
	o.selected = selected
	o.custom_minimum_size = Vector2(260.0, 36.0)
	o.item_selected.connect(func(i: int) -> void:
		setter.call(i)
		_apply_settings())
	grid.add_child(o)
	grid.add_child(Control.new())


# --- the council's petition ----------------------------------------------------------------------------------

func show_council_card() -> void:
	if game.sim == null or not game.sim.politics.has_pending():
		return
	var card := game.sim.politics.pending
	var col := _open("council", true)
	var fac := int(card.get("faction", KDefs.F_COMMONS))
	var who := HBoxContainer.new()
	var chip := ColorRect.new()
	chip.color = KPal.FACTION_COLOR[fac]
	chip.custom_minimum_size = Vector2(14.0, 14.0)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(chip)
	_text(who, "  %s petitions the council" % KDefs.FACTION_NAMES[fac], "SmallLabel")
	col.add_child(who)
	_title(col, String(card["title"]), 34)
	_text(col, String(card["text"]), "StoryLabel", 560.0)
	col.add_child(HSeparator.new())
	var opts: Array = card["options"]
	for k in opts.size():
		var opt: Dictionary = opts[k]
		var b := _button(col, String(opt["label"]), _decide.bind(k), 560.0)
		b.add_theme_font_size_override("font_size", 18)
		_text(col, effects_text(opt["effects"]), "SmallLabel", 560.0)
	_text(col, "The game waits for the council's answer.", "SmallLabel")


func _decide(option: int) -> void:
	game.decide(option)
	hide_all()


## A council option's effects in words.
static func effects_text(eff: Dictionary) -> String:
	var parts: PackedStringArray = []
	if eff.has("gold"):
		parts.append("%+d gold" % int(round(float(eff["gold"]))))
	if eff.has("goods"):
		var gd: Dictionary = eff["goods"]
		for g: int in gd:
			parts.append("%+d %s" % [int(gd[g]), KDefs.GOOD_NAMES[g].to_lower()])
	if eff.has("approval"):
		var ad: Dictionary = eff["approval"]
		for f: int in ad:
			parts.append("%s %+d" % [KDefs.FACTION_SHORT[f], int(round(float(ad[f])))])
	if eff.has("unrest"):
		parts.append("unrest %+d" % int(round(float(eff["unrest"]))))
	if eff.has("wage"):
		parts.append("wages rise a step")
	if eff.has("policy"):
		var pd: Dictionary = eff["policy"]
		for k: String in pd:
			parts.append(String({"toll": "a toll on every caravan", "relief": "a poor fund for households without a wage"}.get(k, k)))
	if eff.has("mod"):
		var md: Dictionary = eff["mod"]
		parts.append("%s for %d days" % [String(md.get("label", md["kind"])), int(md["days"])])
	if eff.has("families"):
		parts.append("%d families settle" % int(eff["families"]))
	return "Nothing changes." if parts.is_empty() else ", ".join(parts)


# --- the end ------------------------------------------------------------------------------------------------

func show_end() -> void:
	var s := game.sim
	var col := _open("end", true)
	var won := s.progress.outcome == KProgression.OUTCOME_VICTORY
	_title(col, ("%s is a city" % s.terrain.name) if won else KProgression.OUTCOME_TEXT[s.progress.outcome], 40)
	var why := ""
	match s.progress.outcome:
		KProgression.OUTCOME_VICTORY:
			why = "The duke's seal is set on a city charter. Bells ring in every street you laid."
		KProgression.OUTCOME_FAMINE:
			why = "For a month the stores stood empty and a third of the people went hungry. The survivors scatter down the valley."
		KProgression.OUTCOME_REVOLT:
			why = "The guilds and the commons rose together and the council named another reeve."
		_:
			why = "The last families packed their carts and left the valley to the forest."
	_text(col, why, "StoryLabel", 520.0)
	_text(col, "%d years, %d inhabitants at the end, %s charter." % [KDefs.year_of(s.day), s.people.population, KDefs.TIER_NAMES[s.progress.tier].to_lower()], "BoldLabel")
	if won:
		_button(col, "Play on", func() -> void:
			game.continue_after_end()
			hide_all())
	_button(col, "Load a save", show_saves.bind(false, "end"))
	_button(col, "Found another village", func() -> void:
		game.to_menu())
	_button(col, "Leave to the title screen", game.to_menu)
