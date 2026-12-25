class_name KHud
extends Control
## The play screen's labels: the top bar (date, weather, people, contentment, treasury, food), the build
## bar, the info label for the selected building or the chosen tool, the chronicle ticker, the reeve's
## notes and short messages. It reads the simulation a few times a second and sends commands to KGame.

## The top bar's narrowest width changed (a longer name or a wider figure).
signal top_width_changed

var game: KGame
var _top: PanelContainer
var _name_label: Label
var _date_label: Label
var _weather_glyph: KGlyph
var _weather_label: Label
var _stats := {}
var _speed_buttons: Array[Button] = []
var _build_bar: PanelContainer
var _build_buttons := {}
var _toggle_chains: Button
var _toggle_soil: Button
var _info: PanelContainer
var _info_title: Label
var _info_sub: Label
var _info_body: Label
var _info_bar: ProgressBar
var _info_limit: HBoxContainer
var _info_limit_label: Label
var _limit_good := -1
var _ticker: VBoxContainer
var _ticker_seen := -1
var _tier_seen := -1
var _note: PanelContainer
var _note_title: Label
var _note_text: Label
var _toast: Label
var _toast_left := 0.0
var _toast_day := 0
var _perf: Label
var _refresh_left := 0.0


func _init(g: KGame) -> void:
	game = g
	name = "Hud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build_top()
	_build_left()
	_build_info()
	_build_ticker()
	_build_note()
	_toast = Label.new()
	_toast.theme_type_variation = "BoldLabel"
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 70.0
	_toast.offset_left = -400.0
	_toast.offset_right = 400.0
	_toast.add_theme_color_override("font_color", KPal.INK)
	_toast.add_theme_color_override("font_outline_color", KPal.LINEN)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_font_size_override("font_size", 19)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_perf = Label.new()
	_perf.theme_type_variation = "SmallLabel"
	_perf.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_perf.offset_left = -260.0
	_perf.offset_top = -26.0
	_perf.offset_right = -10.0
	_perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_perf.visible = false
	add_child(_perf)
	game.toast.connect(show_toast)
	game.tool_changed.connect(refresh_info)
	game.tool_changed.connect(_refresh_build_buttons)


# --- building the widgets -------------------------------------------------------------------------------

func _stat(parent: Control, key: String, glyph: String, tip: String) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.tooltip_text = tip
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(KGlyph.new(glyph, 22.0))
	var l := Label.new()
	l.theme_type_variation = "StatLabel"
	l.custom_minimum_size = Vector2(54.0, 0.0)
	box.add_child(l)
	parent.add_child(box)
	_stats[key] = l


func _glyph_button(glyph: String, tip: String, cb: Callable, px: float = 20.0) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(38.0, 34.0)
	b.focus_mode = Control.FOCUS_NONE
	var g := KGlyph.new(glyph, px)
	g.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	g.offset_left = -px * 0.5
	g.offset_top = -px * 0.5
	g.offset_right = px * 0.5
	g.offset_bottom = px * 0.5
	b.add_child(g)
	b.pressed.connect(cb)
	return b


func _build_top() -> void:
	_top = PanelContainer.new()
	_top.theme_type_variation = "BarPanel"
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.offset_left = 8.0
	_top.offset_right = -8.0
	_top.offset_top = 6.0
	_top.minimum_size_changed.connect(top_width_changed.emit)
	add_child(_top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_top.add_child(row)
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", -4)
	_name_label = Label.new()
	_name_label.theme_type_variation = "HeadLabel"
	name_box.add_child(_name_label)
	_date_label = Label.new()
	_date_label.theme_type_variation = "SmallLabel"
	name_box.add_child(_date_label)
	row.add_child(name_box)
	var weather := HBoxContainer.new()
	_weather_glyph = KGlyph.new("sun", 24.0)
	weather.add_child(_weather_glyph)
	_weather_label = Label.new()
	_weather_label.custom_minimum_size = Vector2(150.0, 0.0)
	weather.add_child(_weather_label)
	row.add_child(weather)
	row.add_child(VSeparator.new())
	_stat(row, "pop", "people", "Inhabitants (households in brackets)")
	_stat(row, "homes", "home", "Free houses / families camping on the green")
	_stat(row, "sat", "content", "Mean contentment of the inhabitants (0-100)")
	_stat(row, "gold", "coin", "Gold in the treasury")
	_stat(row, "food", "loaf", "Days the bread and fish in store would last")
	_stat(row, "store", "store", "Food stores and materials stores: used / room")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 4)
	var glyphs := ["pause", "play", "fast", "faster"]
	var tips := ["Pause (Space)", "Normal speed (1)", "Fast (2)", "Fastest (3)"]
	for k in 4:
		var b := _glyph_button(glyphs[k], tips[k], game.set_speed.bind(k))
		speeds.add_child(b)
		_speed_buttons.append(b)
	row.add_child(speeds)
	row.add_child(VSeparator.new())
	var panels := HBoxContainer.new()
	panels.add_theme_constant_override("separation", 4)
	panels.add_child(_glyph_button("market", "Market and prices (F1)", game.panels.toggle.bind("market")))
	panels.add_child(_glyph_button("council", "Council (F2)", game.panels.toggle.bind("council")))
	panels.add_child(_glyph_button("charter", "Charters (F3)", game.panels.toggle.bind("charters")))
	panels.add_child(_glyph_button("chronicle", "Chronicle (F4)", game.panels.toggle.bind("chronicle")))
	panels.add_child(_glyph_button("menu", "Menu (Esc)", game.menus.show_pause))
	row.add_child(panels)


## The top bar's narrowest width at interface size 100%, its margins included, in interface units.
func top_min_width() -> float:
	return _top.get_combined_minimum_size().x + _top.offset_left - _top.offset_right


func _build_left() -> void:
	_build_bar = PanelContainer.new()
	_build_bar.theme_type_variation = "BarPanel"
	_build_bar.position = Vector2(8.0, 76.0)
	add_child(_build_bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_build_bar.add_child(col)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 4)
	tools.add_child(_tool_button("road", "Road  R", "Lay a road: press and drag. 1 gold a tile; a bridge needs planks.", game.select_tool.bind(KGame.TOOL_ROAD)))
	tools.add_child(_tool_button("demolish", "Clear  X", "Clear a road or a building (the green and the old road's end stay).", game.select_tool.bind(KGame.TOOL_DEMOLISH)))
	col.add_child(tools)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 4)
	_toggle_chains = _tool_button("chains", "Chains  C", "Show the production chains: goods flowing from workplaces to stores and on to workshops.", game.toggle_chains)
	_toggle_soil = _tool_button("soil", "Soil  V", "Show the soil's fertility.", game.toggle_soil)
	_toggle_chains.toggle_mode = true
	_toggle_soil.toggle_mode = true
	toggles.add_child(_toggle_chains)
	toggles.add_child(_toggle_soil)
	col.add_child(toggles)
	for cat in KDefs.CATEGORY_NAMES.size():
		var head := Label.new()
		head.theme_type_variation = "SmallLabel"
		head.text = KDefs.CATEGORY_NAMES[cat]
		col.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 3)
		for type in KDefs.BUILDING_COUNT:
			var d := KDefs.building(type)
			if type == KDefs.B_GREEN or int(d["cat"]) != cat:
				continue
			var b := Button.new()
			b.theme_type_variation = "ToolButton"
			var key := String(d["key"])
			b.text = String(d["name"]) + ("  " + key if key != "" else "")
			b.custom_minimum_size = Vector2(128.0, 30.0)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = "%s\n%s\nCost: %s%s" % [String(d["name"]), String(d["desc"]), KDefs.cost_text(type),
				"\nWorkers: %d" % int(d["workers"]) if int(d["workers"]) > 0 else ""]
			b.pressed.connect(game.select_tool.bind(type))
			grid.add_child(b)
			_build_buttons[type] = b
		col.add_child(grid)


func _tool_button(glyph: String, text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = "ToolButton"
	b.text = text
	b.tooltip_text = tip
	b.icon = null
	b.custom_minimum_size = Vector2(128.0, 32.0)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var g := KGlyph.new(glyph, 18.0)
	g.position = Vector2(8.0, 7.0)
	b.add_child(g)
	b.add_theme_constant_override("h_separation", 0)
	b.text = "      " + text
	b.pressed.connect(cb)
	return b


func _build_info() -> void:
	_info = PanelContainer.new()
	_info.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_info.offset_left = -330.0
	_info.offset_right = -8.0
	_info.offset_top = 76.0
	add_child(_info)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_info.add_child(col)
	_info_title = Label.new()
	_info_title.theme_type_variation = "HeadLabel"
	col.add_child(_info_title)
	_info_sub = Label.new()
	_info_sub.theme_type_variation = "SmallLabel"
	_info_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_sub.custom_minimum_size = Vector2(290.0, 0.0)
	col.add_child(_info_sub)
	col.add_child(HSeparator.new())
	_info_bar = ProgressBar.new()
	_info_bar.custom_minimum_size = Vector2(0.0, 14.0)
	_info_bar.show_percentage = false
	col.add_child(_info_bar)
	_info_body = Label.new()
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.custom_minimum_size = Vector2(290.0, 0.0)
	col.add_child(_info_body)
	_info_limit = HBoxContainer.new()
	_info_limit_label = Label.new()
	_info_limit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_limit.add_child(_info_limit_label)
	for step in [-50, 50]:
		var b := Button.new()
		b.text = "-50" if step < 0 else "+50"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_nudge_limit.bind(step))
		_info_limit.add_child(b)
	col.add_child(_info_limit)
	_info.visible = false


func _build_ticker() -> void:
	var strip := PanelContainer.new()
	var sb := KTheme.box(KPal.with_alpha(KPal.LINEN, 0.88), KPal.with_alpha(KPal.LINEN_DEEP, 0.8), 8.0)
	sb.shadow = Color(0, 0, 0, 0)
	sb.edge = KPal.with_alpha(KPal.WALNUT, 0.5)
	strip.add_theme_stylebox_override("panel", sb)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	strip.offset_left = 8.0
	strip.offset_top = -140.0
	strip.offset_right = 520.0
	strip.offset_bottom = -8.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	_ticker = VBoxContainer.new()
	_ticker.alignment = BoxContainer.ALIGNMENT_END
	_ticker.add_theme_constant_override("separation", 0)
	_ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(_ticker)
	for k in 5:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.clip_text = true
		l.custom_minimum_size = Vector2(490.0, 0.0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ticker.add_child(l)


func _build_note() -> void:
	_note = PanelContainer.new()
	_note.theme_type_variation = "NotePanel"
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_note.offset_left = -270.0
	_note.offset_right = 270.0
	_note.offset_top = -150.0
	_note.offset_bottom = -14.0
	add_child(_note)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_note.add_child(col)
	var head := HBoxContainer.new()
	_note_title = Label.new()
	_note_title.theme_type_variation = "HeadLabel"
	_note_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_note_title)
	var hide := Button.new()
	hide.text = "Hide notes"
	hide.theme_type_variation = "ToolButton"
	hide.focus_mode = Control.FOCUS_NONE
	hide.pressed.connect(_hide_notes)
	head.add_child(hide)
	col.add_child(head)
	_note_text = Label.new()
	_note_text.theme_type_variation = "StoryLabel"
	_note_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_text.custom_minimum_size = Vector2(500.0, 0.0)
	col.add_child(_note_text)
	_note.visible = false


# --- refreshing -------------------------------------------------------------------------------------------

func rebuild() -> void:
	_ticker_seen = -1
	_tier_seen = -1
	refresh_speed()
	refresh_toggles()
	refresh_note()
	refresh_info()
	_refresh_build_buttons()
	_refresh_stats()


func _process(delta: float) -> void:
	if not visible or game.sim == null:
		return
	if _toast_left > 0.0:
		_toast_left -= delta
		if game.sim.day - _toast_day > 6:
			_toast_left = minf(_toast_left, 0.3)
		_toast.modulate.a = clampf(_toast_left / 0.6, 0.0, 1.0)
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = 0.2
	_refresh_stats()
	_refresh_ticker()
	if game.selected >= 0 or game.tool != KGame.TOOL_SELECT:
		refresh_info()
	if _perf.visible:
		_perf.text = "frame %.1f ms   day %.2f ms" % [game.frame_times.mean(), game.tick_times.mean() / 1000.0]


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode == KEY_F10:
		_perf.visible = not _perf.visible


func _refresh_stats() -> void:
	var s := game.sim
	if s.progress.tier != _tier_seen:
		# A new charter unlocks buildings: their buttons wake up.
		_tier_seen = s.progress.tier
		_refresh_build_buttons()
	_name_label.text = "%s of %s" % [KDefs.TIER_NAMES[s.progress.tier], s.terrain.name]
	_date_label.text = KDefs.date_text(s.day)
	var w := s.weather.today
	_weather_glyph.kind = ["sun", "cloud", "rain", "storm", "snow"][w]
	var extra := ""
	if s.weather.flooding(s.day):
		extra = ", flood"
	elif s.weather.drought(s.day):
		extra = ", drought"
	_weather_label.text = "%s, %d°C%s" % [KWeather.NAMES[w], int(round(s.weather.temp_c)), extra]
	(_stats["pop"] as Label).text = "%d (%d)" % [s.people.population, s.people.households]
	(_stats["homes"] as Label).text = "%d / %d" % [s.free_houses(), s.homeless_households]
	(_stats["sat"] as Label).text = "%d" % int(round(s.mean_sat))
	(_stats["gold"] as Label).text = "%d" % int(s.econ.gold)
	(_stats["food"] as Label).text = "%d d" % int(s.food_days())
	var cap := s.econ.cap
	(_stats["store"] as Label).text = "%d%% / %d%%" % [int(100.0 * s.econ.class_used(0) / maxf(1.0, cap[0])), int(100.0 * s.econ.class_used(1) / maxf(1.0, cap[1]))]
	var food_l: Label = _stats["food"]
	food_l.add_theme_color_override("font_color", KPal.MADDER if s.food_days() < 8.0 else KPal.INK)
	var gold_l: Label = _stats["gold"]
	gold_l.add_theme_color_override("font_color", KPal.MADDER if s.econ.gold < 50.0 else KPal.INK)


func refresh_speed() -> void:
	for k in _speed_buttons.size():
		var b := _speed_buttons[k]
		b.button_pressed = false
		b.modulate = Color(1, 1, 1, 1) if k == game.speed else Color(1, 1, 1, 0.55)


func refresh_toggles() -> void:
	if _toggle_chains == null:
		return
	_toggle_chains.set_pressed_no_signal(game.overlay.show_chains)
	_toggle_soil.set_pressed_no_signal(game.show_soil)


func _refresh_build_buttons() -> void:
	if game.sim == null:
		return
	for type: int in _build_buttons:
		var b: Button = _build_buttons[type]
		var locked := int(KDefs.building(type)["tier"]) > game.sim.progress.tier
		b.disabled = locked
		b.modulate = Color(1, 1, 1, 1) if game.tool == type or game.tool == KGame.TOOL_SELECT else Color(1, 1, 1, 0.8)
		b.add_theme_color_override("font_color", KPal.MADDER_DEEP if game.tool == type else KPal.INK)


func _refresh_ticker() -> void:
	var ev := game.sim.events
	var last_day := -1 if ev.is_empty() else int(ev[ev.size() - 1]["day"]) * 1000 + ev.size()
	if last_day == _ticker_seen:
		return
	_ticker_seen = last_day
	var colors := [KPal.INK, KPal.WOAD_DEEP, KPal.WALNUT, KPal.MADDER_DEEP, KPal.WELD_DEEP, KPal.WOAD]
	var n := _ticker.get_child_count()
	for k in n:
		var l: Label = _ticker.get_child(k)
		var idx := ev.size() - n + k
		if idx < 0:
			l.text = ""
			continue
		var e: Dictionary = ev[idx]
		l.text = "%s  %s" % [_short_date(int(e["day"])), String(e["text"])]
		l.add_theme_color_override("font_color", colors[clampi(int(e["kind"]), 0, colors.size() - 1)])


static func _short_date(day: int) -> String:
	return "%s %d, Y%d" % [KDefs.SEASON_NAMES[KDefs.season_of(day)].substr(0, 3), KDefs.day_in_season(day) + 1, KDefs.year_of(day)]


func refresh_note() -> void:
	var step := game.tutorial.current()
	_note.visible = not step.is_empty() and game.mode == KGame.MODE_PLAY
	if _note.visible:
		_note_title.text = "%s  (%d of %d)" % [String(step["title"]), game.tutorial.step + 1, KTutorial.STEPS.size()]
		_note_text.text = String(step["text"])


func _hide_notes() -> void:
	game.tutorial.hidden = true
	Settings.tutorial = false
	Settings.save_settings()
	refresh_note()


func show_toast(text: String, kind: int) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", KPal.MADDER_DEEP if kind == 1 else KPal.INK)
	_toast_left = 3.2
	_toast_day = game.sim.day if game.sim != null else 0
	_toast.modulate.a = 1.0


func hover_changed() -> void:
	if game.tool != KGame.TOOL_SELECT:
		refresh_info()


# --- the info label -------------------------------------------------------------------------------------

func refresh_info() -> void:
	if _info == null or game.sim == null:
		return
	if game.tool != KGame.TOOL_SELECT:
		_tool_info()
	elif game.selected >= 0 and game.sim.buildings.alive(game.selected):
		_building_info(game.selected)
	else:
		_info.visible = false


func _tool_info() -> void:
	var s := game.sim
	_info.visible = true
	_info_bar.visible = false
	_info_limit.visible = false
	if game.tool == KGame.TOOL_ROAD:
		_info_title.text = "Road"
		_info_sub.text = "Press on the map and drag; release to build. Right-click or Esc to stop."
		var why := ""
		if s.terrain.in_bounds(game.hover.x, game.hover.y):
			why = s.can_road(game.hover.x, game.hover.y)
		_info_body.text = "1 gold a tile. A bridge over water needs %d planks and %d gold.%s" % [KDefs.BRIDGE_PLANKS, KDefs.BRIDGE_GOLD,
			"\nHere: " + why + "." if why != "" else ""]
		return
	if game.tool == KGame.TOOL_DEMOLISH:
		_info_title.text = "Clear"
		_info_sub.text = "Click a road or a building to clear it. Materials are not returned."
		_info_body.text = ""
		return
	var d := KDefs.building(game.tool)
	_info_title.text = String(d["name"])
	_info_sub.text = String(d["desc"])
	var at := KOverlayView.anchor_for(game.tool, game.hover)
	var why := s.can_place(game.tool, at.x, at.y)
	var lines: PackedStringArray = ["Cost: " + KDefs.cost_text(game.tool)]
	if int(d["workers"]) > 0:
		lines.append("Workers: %d" % int(d["workers"]))
	lines.append("Here: " + ("it can be built." if why == "" else why + "."))
	_info_body.text = "\n".join(lines)
	_info_body.add_theme_color_override("font_color", KPal.INK if why == "" else KPal.MADDER_DEEP)


func _building_info(id: int) -> void:
	var s := game.sim
	var b := s.buildings
	var type := b.types[id]
	var d := KDefs.building(type)
	_info.visible = true
	_info_body.add_theme_color_override("font_color", KPal.INK)
	_info_limit.visible = false
	_info_bar.visible = false
	var lines: PackedStringArray = []
	_info_title.text = String(d["name"])
	_info_sub.text = String(d["desc"])
	if b.state[id] == KBuildings.ST_SITE:
		var total := float(d["build"])
		var done := 1.0 - b.build_left[id] / maxf(0.001, total)
		_info_bar.visible = true
		_info_bar.value = done * 100.0
		lines.append("Being built: %d%%, %d builders at work." % [int(done * 100.0), b.workers[id]])
		if b.access[id] < 0:
			lines.append("No road to the village: builders cannot reach it.")
		_info_body.text = "\n".join(lines)
		return
	if type == KDefs.B_HOUSE:
		_info_title.text = KDefs.HOUSE_LEVEL_NAMES[int(b.level[id])]
		var h := b.household[id]
		if h < 0:
			lines.append("Empty: the next family without a home moves in.")
		else:
			var pp := s.people
			lines.append("A family of %d: %d adults, %d children." % [pp.h_members[h], pp.h_adults[h], pp.h_children[h]])
			lines.append("Fed %d%%, warm %d%%, contentment %d." % [int(pp.h_fed[h] * 100.0), int(pp.h_warm[h] * 100.0), int(pp.h_sat[h])])
			lines.append("Savings %d gold; %d at work." % [int(pp.h_coins[h]), pp.h_workers[h]])
			lines.append("Pantry: %d bread, %d fish, %d logs, %d pottery, %d ale." % [pp.h_bread[h], pp.h_fish[h], pp.h_logs[h], pp.h_pottery[h], pp.h_ale[h]])
			var lvl := int(b.level[id])
			if lvl < 4:
				var miss := KHousing.missing(s, id, lvl + 1)
				if miss.is_empty():
					lines.append("Rising to a %s soon (materials and a fee of %d gold)." % [KDefs.HOUSE_LEVEL_NAMES[lvl + 1].to_lower(), int(KDefs.HOUSE_UPGRADE_FEE[lvl + 1])])
				else:
					lines.append("To become a %s it needs: %s." % [KDefs.HOUSE_LEVEL_NAMES[lvl + 1].to_lower(), ", ".join(miss)])
		_info_body.text = "\n".join(lines)
		return
	var slots := b.job_slots(id)
	if slots > 0:
		lines.append("Workers: %d of %d." % [b.workers[id], slots])
	if type == KDefs.B_FIELD:
		lines.append("Sown %d%%, grown %d%%, harvested %d%%." % [int(b.fa[id] * 100.0), int(b.fb[id] * 100.0), int(b.fc[id] * 100.0)])
		lines.append("Soil fertility %d%%." % int(s.field_fertility(id) * 100.0))
	var out_g := KOverlayView.output_good(type)
	if out_g >= 0 and type != KDefs.B_FIELD:
		var flow := s.flow[id] if id < s.flow.size() else 0.0
		lines.append("Making %.1f %s a day." % [flow, KDefs.GOOD_NAMES[out_g].to_lower()])
		var inp: Dictionary = d["inp"]
		if not inp.is_empty():
			var parts: PackedStringArray = []
			for g: int in inp:
				parts.append("%d %s" % [int(inp[g]), KDefs.GOOD_NAMES[g].to_lower()])
			var out: Dictionary = d["out"]
			lines.append("Each batch: %s into %d %s." % [", ".join(parts), int(out[out_g]), KDefs.GOOD_NAMES[out_g].to_lower()])
		if s.econ.limit[out_g] > 0 or inp.size() > 0:
			_limit_good = out_g
			_info_limit.visible = true
			_info_limit_label.text = "Stop at %d %s in store" % [s.econ.limit[out_g], KDefs.GOOD_NAMES[out_g].to_lower()] if s.econ.limit[out_g] > 0 else "No stock limit for %s" % KDefs.GOOD_NAMES[out_g].to_lower()
	var store: Array = d["store"]
	if int(store[0]) > 0 or int(store[1]) > 0:
		lines.append("Room: %d food, %d materials. Town stores: %d / %d food, %d / %d materials." % [int(store[0]), int(store[1]),
			s.econ.class_used(0), s.econ.cap[0], s.econ.class_used(1), s.econ.cap[1]])
	if type == KDefs.B_MARKET or type == KDefs.B_GREEN:
		var served := 0
		for hid in b.capacity():
			if b.alive(hid) and b.types[hid] == KDefs.B_HOUSE and b.household[hid] >= 0 and s.market_for(b.household[hid]) == id:
				served += 1
		lines.append("Serves %d homes along the roads." % served)
	if type == KDefs.B_WATCH or type == KDefs.B_CHAPEL:
		var covered := 0
		for hid in b.capacity():
			if b.alive(hid) and b.types[hid] == KDefs.B_HOUSE and (s.watch_covers(hid) if type == KDefs.B_WATCH else s.chapel_covers(hid)):
				covered += 1
		lines.append("Within reach: %d homes." % covered)
	if type == KDefs.B_TRADING_POST:
		lines.append("Ready for caravans." if s.trading_post_ready() == id else "Needs workers and a road joined to the old road.")
	var fl := b.flags[id]
	if fl != 0:
		var why: PackedStringArray = []
		for bit: int in KBuildings.FLAG_TEXT:
			if fl & bit != 0:
				why.append(String(KBuildings.FLAG_TEXT[bit]))
		lines.append("Stalled: " + ", ".join(why) + ".")
	_info_body.text = "\n".join(lines)


func _nudge_limit(step: int) -> void:
	if _limit_good < 0 or game.sim == null:
		return
	var cur := game.sim.econ.limit[_limit_good]
	game.set_limit(_limit_good, maxi(0, cur + step))
	Sfx.play("click")
	refresh_info()
