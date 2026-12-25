class_name KPanels
extends Control
## The four ledgers opened from the top bar: market and prices (F1), council (F2), charters (F3) and the
## chronicle (F4). One is open at a time; each is built once when opened and its figures are refreshed
## twice a second while it stays open.

var game: KGame
var current := ""
var _card: PanelContainer
var _body: VBoxContainer
var _refresh_left := 0.0
var _updaters: Array[Callable] = []


func _init(g: KGame) -> void:
	game = g
	name = "Panels"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func any_open() -> bool:
	return current != ""


func toggle(which: String) -> void:
	if current == which:
		close_all()
	else:
		open(which)


func close_all() -> void:
	current = ""
	_updaters.clear()
	if _card != null:
		_card.queue_free()
		_card = null


func open(which: String) -> void:
	if game.sim == null or game.mode != KGame.MODE_PLAY:
		return
	close_all()
	current = which
	Sfx.play("page")
	_card = PanelContainer.new()
	_card.theme_type_variation = "CardPanel"
	add_child(_card)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_card.add_child(outer)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_all)
	head.add_child(close)
	outer.add_child(head)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	outer.add_child(_body)
	match which:
		"market":
			title.text = "Market and prices"
			_build_market()
			game.tutorial.mark("market")
		"council":
			title.text = "The council of twelve"
			_build_council()
		"charters":
			title.text = "Charters of %s" % game.sim.terrain.name
			_build_charters()
			game.tutorial.mark("charters")
		"chronicle":
			title.text = "Chronicle of %s" % game.sim.terrain.name
			_build_chronicle()
	if game.tutorial.update(game.sim):
		game.hud.refresh_note()
	_run_updaters()
	_place_card.call_deferred()


func _place_card() -> void:
	if _card == null:
		return
	_card.reset_size()
	_card.position = ((size - _card.size) * 0.5).floor() + Vector2(0.0, 20.0)


func _process(delta: float) -> void:
	if _card == null or game.sim == null:
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = 0.5
		_run_updaters()


func _run_updaters() -> void:
	for u in _updaters:
		u.call()


# --- small builders ---------------------------------------------------------------------------------------

func _label(text: String, variation: String = "", min_w: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if min_w > 0.0:
		l.custom_minimum_size = Vector2(min_w, 0.0)
	return l


func _button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, 0.0)
	b.pressed.connect(cb)
	return b


func _chip(col: Color) -> Control:
	var c := ColorRect.new()
	c.color = col
	c.custom_minimum_size = Vector2(12.0, 12.0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


# --- market -------------------------------------------------------------------------------------------------

func _build_market() -> void:
	var s := game.sim
	var stores := _label("", "BoldLabel")
	_body.add_child(stores)
	_updaters.append(func() -> void:
		stores.text = "Food stores %d / %d     Materials %d / %d     Treasury %d gold" % [s.econ.class_used(0), s.econ.cap[0],
			s.econ.class_used(1), s.econ.cap[1], int(s.econ.gold)])
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	for h in ["Good", "In store", "Workshops stop at", "Price", "Against usual", "Bought a day", "Standing order", ""]:
		grid.add_child(_label(h, "SmallLabel"))
	for g in KDefs.GOOD_COUNT:
		var name_box := HBoxContainer.new()
		name_box.add_child(_chip(KPal.GOOD_COLOR[g]))
		name_box.add_child(_label(KDefs.GOOD_NAMES[g], "BoldLabel", 80.0))
		grid.add_child(name_box)
		var stock := _label("", "", 60.0)
		grid.add_child(stock)
		var limit_box := HBoxContainer.new()
		limit_box.add_child(_button("-", _nudge_limit.bind(g, -50), 28.0))
		var limit_l := _label("", "", 64.0)
		limit_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		limit_box.add_child(limit_l)
		limit_box.add_child(_button("+", _nudge_limit.bind(g, 50), 28.0))
		grid.add_child(limit_box)
		var price := _label("", "", 50.0)
		grid.add_child(price)
		var trend := _label("", "", 60.0)
		grid.add_child(trend)
		var demand := _label("", "", 60.0)
		grid.add_child(demand)
		var order := _button("", _cycle_order.bind(g), 150.0)
		grid.add_child(order)
		var level_box := HBoxContainer.new()
		level_box.add_child(_button("-", _nudge_level.bind(g, -20), 28.0))
		level_box.add_child(_button("+", _nudge_level.bind(g, 20), 28.0))
		grid.add_child(level_box)
		_updaters.append(func() -> void:
			stock.text = str(s.econ.stock[g])
			limit_l.text = "no limit" if s.econ.limit[g] <= 0 else str(s.econ.limit[g])
			var p := s.econ.price[g]
			price.text = "%.2f" % p
			var rel := p / KDefs.GOOD_BASE_PRICE[g] - 1.0
			trend.text = ("+%d%%" if rel >= 0.0 else "%d%%") % int(round(rel * 100.0))
			trend.add_theme_color_override("font_color", KPal.MADDER_DEEP if rel > 0.15 else (KPal.SAGE_DARK if rel < -0.1 else KPal.INK))
			demand.text = "%.1f" % s.econ.demand[g]
			var o := s.trade.orders[g]
			var lv := s.trade.levels[g]
			order.text = "None" if o == KTrade.ORDER_NONE else ("Buy up to %d" % lv if o == KTrade.ORDER_IMPORT else "Sell above %d" % lv))
	_body.add_child(grid)
	_body.add_child(HSeparator.new())
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 30)
	var gold_col := VBoxContainer.new()
	gold_col.add_child(_label("Treasury, last season", "HeadLabel"))
	var gold_text := _label("")
	gold_text.custom_minimum_size = Vector2(360.0, 0.0)
	gold_col.add_child(gold_text)
	bottom.add_child(gold_col)
	var trade_col := VBoxContainer.new()
	trade_col.add_child(_label("Caravans", "HeadLabel"))
	var trade_text := _label("")
	trade_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trade_text.custom_minimum_size = Vector2(440.0, 0.0)
	trade_col.add_child(trade_text)
	bottom.add_child(trade_col)
	_body.add_child(bottom)
	_updaters.append(func() -> void:
		var lines: PackedStringArray = []
		var net := 0.0
		for r in KEconomy.G_ROWS:
			var v := s.econ.gold_last_season[r]
			if absf(v) < 0.5:
				continue
			net += v
			lines.append("%s: %+d" % [KEconomy.GOLD_NAMES[r], int(round(v))])
		lines.append("Net: %+d gold" % int(round(net)))
		gold_text.text = "\n".join(lines) if lines.size() > 1 else "No season closed yet."
		var tl: PackedStringArray = []
		var post := s.trading_post_ready()
		tl.append("Trading post ready." if post >= 0 else "No trading post joined to the old road: caravans pass by.")
		for t in s.trade.towns:
			tl.append("%s, a %s: next caravan on day %d of the year." % [String(t["name"]), String(t["kind"]), int(t["next_day"]) % KDefs.DAYS_PER_YEAR + 1])
		var cs := s.trade.caravans
		for k in range(maxi(0, cs.size() - 2), cs.size()):
			var c: Dictionary = cs[k]
			tl.append("%s: %s" % [KHud._short_date(int(c["day"])), KMarket._deal_text(c["sold"], c["bought"], float(c["gold"])) if String(c["note"]) == "" else String(c["note"])])
		trade_text.text = "\n".join(tl))


func _nudge_limit(g: int, step: int) -> void:
	var cur := game.sim.econ.limit[g]
	game.set_limit(g, maxi(0, cur + step))
	Sfx.play("click")
	_run_updaters()


func _cycle_order(g: int) -> void:
	var o := (game.sim.trade.orders[g] + 1) % 3
	game.set_trade_order(g, o, game.sim.trade.levels[g])
	Sfx.play("coin")
	_run_updaters()


func _nudge_level(g: int, step: int) -> void:
	game.set_trade_order(g, game.sim.trade.orders[g], maxi(0, game.sim.trade.levels[g] + step))
	Sfx.play("click")
	_run_updaters()


# --- council ------------------------------------------------------------------------------------------------

class SeatRow:
	extends Control
	var sim: KSim

	func _init() -> void:
		custom_minimum_size = Vector2(12.0 * 34.0, 40.0)

	func _draw() -> void:
		if sim == null:
			return
		var k := 0
		for f in KDefs.FACTION_COUNT:
			for n in sim.politics.seats[f]:
				var c := Vector2(17.0 + float(k) * 34.0, 20.0)
				draw_circle(c + Vector2(1.5, 2.0), 13.0, KPal.with_alpha(KPal.WALNUT_DARK, 0.35))
				draw_circle(c, 13.0, KPal.FACTION_COLOR[f])
				draw_arc(c, 13.0, 0.0, TAU, 24, KPal.WALNUT_DARK, 1.4, true)
				KStitch.cross(self, c, 4.0, KPal.LINEN, 1.6)
				k += 1


func _build_council() -> void:
	var s := game.sim
	var seats := SeatRow.new()
	seats.sim = s
	_body.add_child(seats)
	var fac := GridContainer.new()
	fac.columns = 4
	fac.add_theme_constant_override("h_separation", 22)
	var fac_labels: Array[Label] = []
	for f in KDefs.FACTION_COUNT:
		var box := HBoxContainer.new()
		box.add_child(_chip(KPal.FACTION_COLOR[f]))
		var l := _label("", "", 170.0)
		box.add_child(l)
		fac.add_child(box)
		fac_labels.append(l)
	_body.add_child(fac)
	var mood := _label("", "BoldLabel")
	_body.add_child(mood)
	_updaters.append(func() -> void:
		seats.queue_redraw()
		for f in KDefs.FACTION_COUNT:
			fac_labels[f].text = "%s: %d seats, approval %d" % [KDefs.FACTION_SHORT[f], s.politics.seats[f], int(s.politics.approval[f])]
		mood.text = "Support for the reeve %d%%     Unrest %d%%" % [int(s.politics.support()), int(s.politics.unrest)])
	_body.add_child(HSeparator.new())
	var tax_row := HBoxContainer.new()
	tax_row.add_child(_label("Hearth tax", "BoldLabel", 120.0))
	var tax_buttons: Array[Button] = []
	for k in 3:
		var b := _button(KDefs.TAX_NAMES[k], _set_tax.bind(k), 110.0)
		tax_row.add_child(b)
		tax_buttons.append(b)
	_body.add_child(tax_row)
	var wage_row := HBoxContainer.new()
	wage_row.add_child(_label("Wages", "BoldLabel", 120.0))
	var wage_buttons: Array[Button] = []
	for k in 3:
		var b := _button(KDefs.WAGE_NAMES[k], _set_wage.bind(k), 110.0)
		wage_row.add_child(b)
		wage_buttons.append(b)
	_body.add_child(wage_row)
	var effects := _label("", "SmallLabel")
	effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effects.custom_minimum_size = Vector2(640.0, 0.0)
	_body.add_child(effects)
	_updaters.append(func() -> void:
		for k in 3:
			tax_buttons[k].add_theme_color_override("font_color", KPal.MADDER_DEEP if s.politics.tax_level == k else KPal.INK)
			tax_buttons[k].modulate = Color(1, 1, 1, 1) if s.politics.tax_level == k else Color(1, 1, 1, 0.7)
			wage_buttons[k].add_theme_color_override("font_color", KPal.MADDER_DEEP if s.politics.wage_level == k else KPal.INK)
			wage_buttons[k].modulate = Color(1, 1, 1, 1) if s.politics.wage_level == k else Color(1, 1, 1, 0.7)
		var mods: PackedStringArray = []
		for m in s.politics.modifiers:
			if int(m["until"]) > s.day and String(m["label"]) != "":
				mods.append("%s (%d days)" % [String(m["label"]), int(m["until"]) - s.day])
		for p: String in s.politics.policies:
			mods.append(String({"toll": "Toll on the old road", "relief": "Poor fund open"}.get(p, p)))
		effects.text = "Heavier taxes fill the treasury and anger every guild; better wages please the guilds and empty the treasury.\nIn force: " + (", ".join(mods) if not mods.is_empty() else "nothing"))
	_body.add_child(HSeparator.new())
	var petition := HBoxContainer.new()
	var pet_label := _label("", "StoryLabel")
	pet_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	petition.add_child(pet_label)
	var hear := _button("Hear the petition", game.menus.show_council_card)
	petition.add_child(hear)
	_body.add_child(petition)
	var past := _label("", "SmallLabel")
	_body.add_child(past)
	_updaters.append(func() -> void:
		var pending := s.politics.has_pending()
		pet_label.text = "A petition waits: %s." % String(s.politics.pending["title"]) if pending else "No petition before the council."
		hear.visible = pending
		var lines: PackedStringArray = []
		var hist := s.politics.history
		for k in range(maxi(0, hist.size() - 4), hist.size()):
			lines.append("%s  %s: %s" % [KHud._short_date(int(hist[k]["day"])), String(hist[k]["title"]), String(hist[k]["choice"])])
		past.text = "Decided:\n" + "\n".join(lines) if not lines.is_empty() else "No decisions yet.")


func _set_tax(k: int) -> void:
	game.set_tax(k)
	Sfx.play("coin")
	_run_updaters()


func _set_wage(k: int) -> void:
	game.set_wage(k)
	Sfx.play("coin")
	_run_updaters()


# --- charters ----------------------------------------------------------------------------------------------

func _build_charters() -> void:
	var s := game.sim
	var status := _label("", "StoryLabel")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(560.0, 0.0)
	_body.add_child(status)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	_body.add_child(grid)
	var claim := _button("Claim the charter", _claim, 220.0)
	_body.add_child(claim)
	_updaters.append(func() -> void:
		var tier := s.progress.tier
		if tier == 0:
			status.text = "%s is a village. A town charter opens the clay pit, kiln, brewery, watch house and chapel, and lets houses rise to townhouses and burgher houses." % s.terrain.name
		elif tier == 1:
			status.text = "%s is a town. A city charter is the crown of the valley: it ends the game in triumph (you may play on)." % s.terrain.name
		else:
			status.text = "%s is a city. There is no higher charter." % s.terrain.name
		var rows := s.progress.requirements(s)
		if rows.size() * 3 != grid.get_child_count():
			for c in grid.get_children():
				c.queue_free()
			for r in rows:
				grid.add_child(_label("", "", 260.0))
				grid.add_child(_label("", "BoldLabel", 120.0))
				grid.add_child(_label("", "", 90.0))
		for k in rows.size():
			var r: Dictionary = rows[k]
			if k * 3 + 2 >= grid.get_child_count():
				break
			(grid.get_child(k * 3) as Label).text = String(r["label"])
			(grid.get_child(k * 3 + 1) as Label).text = "%d of %d" % [int(r["have"]), int(r["need"])]
			var ok := bool(r["ok"])
			var mark := grid.get_child(k * 3 + 2) as Label
			mark.text = "met" if ok else "not yet"
			mark.add_theme_color_override("font_color", KPal.SAGE_DARK if ok else KPal.MADDER_DEEP)
		claim.visible = tier < 2
		claim.disabled = not s.progress.can_claim(s))


func _claim() -> void:
	if game.claim_charter():
		open("charters")


# --- chronicle ---------------------------------------------------------------------------------------------

func _build_chronicle() -> void:
	var s := game.sim
	var charts := GridContainer.new()
	charts.columns = 2
	charts.add_theme_constant_override("h_separation", 14)
	charts.add_theme_constant_override("v_separation", 10)
	var specs := [
		["People", [{"key": "pop", "label": "inhabitants", "color": KPal.MADDER}, {"key": "households", "label": "households", "color": KPal.WOAD}]],
		["Contentment", [{"key": "sat", "label": "contentment", "color": KPal.SAGE_DARK, "scale_max": 100.0}, {"key": "support", "label": "council support", "color": KPal.WELD_DEEP, "scale_max": 100.0}]],
		["Treasury", [{"key": "gold", "label": "gold", "color": KPal.WELD_DEEP}]],
		["Food and work", [{"key": "food_days", "label": "days of bread and fish", "color": KPal.WALNUT_LIGHT}, {"key": "unemployed", "label": "without work", "color": KPal.MADDER_LIGHT}]],
	]
	var chart_nodes: Array[KChart] = []
	for sp in specs:
		var ch := KChart.new()
		ch.sim = s
		ch.title = String(sp[0])
		var ser: Array[Dictionary] = []
		for d: Dictionary in sp[1]:
			ser.append(d)
		ch.series = ser
		ch.custom_minimum_size = Vector2(450.0, 200.0)
		charts.add_child(ch)
		chart_nodes.append(ch)
	_body.add_child(charts)
	var stats := _label("", "")
	_body.add_child(stats)
	_updaters.append(func() -> void:
		for ch in chart_nodes:
			ch.queue_redraw()
		var y := s.stats_year
		var ly := s.stats_last_year
		stats.text = "This year: %d births, %d deaths, %d weddings, %d newcomers, %d left, %d houses improved.\nLast year: %d births, %d deaths, %d weddings, %d newcomers, %d left, %d houses improved." % [
			y[KSim.ST_BIRTHS], y[KSim.ST_DEATHS], y[KSim.ST_MARRIAGES], y[KSim.ST_IMMIGRANTS], y[KSim.ST_EMIGRANTS], y[KSim.ST_UPGRADES],
			ly[KSim.ST_BIRTHS], ly[KSim.ST_DEATHS], ly[KSim.ST_MARRIAGES], ly[KSim.ST_IMMIGRANTS], ly[KSim.ST_EMIGRANTS], ly[KSim.ST_UPGRADES]])
