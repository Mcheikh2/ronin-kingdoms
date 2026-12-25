extends RefCounted
## Market prices answer supply and demand: scarce goods dear, plentiful goods cheap, prices move a little
## each day towards their target, stay inside their bounds and under a council price cap, and caravans
## carry surplus away for gold.


func _econ() -> KEconomy:
	var e := KEconomy.new()
	e.setup()
	return e


func test_scarcity_raises_the_price(t) -> void:
	var e := _econ()
	var g := KDefs.BREAD
	e.demand[g] = 40.0
	var base := KDefs.GOOD_BASE_PRICE[g]
	var last := INF
	for stock in [0, 100, 600, 1200, 2400, 6000]:
		e.stock[g] = stock
		var p := e.target_price(g)
		t.check(p <= last + 1e-6, "price must not rise as stock grows (stock %d: %.3f after %.3f)" % [stock, p, last])
		t.check(p >= base * KDefs.PRICE_MIN_FACTOR - 1e-6 and p <= base * KDefs.PRICE_MAX_FACTOR + 1e-6, "price out of bounds at stock %d" % stock)
		last = p
	e.stock[g] = 0
	t.check(e.target_price(g) > base * 2.0, "an empty store should more than double the price")
	e.stock[g] = int(40.0 * KEconomy.TARGET_COVER_DAYS)
	t.near(e.target_price(g), base, 0.001, "thirty days of stock is the usual price")


func test_demand_raises_the_price(t) -> void:
	var e := _econ()
	var g := KDefs.FISH
	e.stock[g] = 300
	e.demand[g] = 5.0
	var low := e.target_price(g)
	e.demand[g] = 50.0
	t.check(e.target_price(g) > low, "more demand for the same stock should raise the price")


func test_prices_move_day_by_day(t) -> void:
	var e := _econ()
	var g := KDefs.ALE
	e.stock[g] = 0
	var prev := e.price[g]
	for d in 60:
		e.request(g, 20.0)
		e.update_prices()
		t.check(e.price[g] >= prev - 1e-6, "price fell on day %d while the store stayed empty" % d)
		t.check(e.price[g] - prev <= KDefs.GOOD_BASE_PRICE[g] * KDefs.PRICE_MAX_FACTOR * KEconomy.PRICE_SPEED + 1e-4, "price jumped on day %d" % d)
		prev = e.price[g]
	t.check(e.price[g] > KDefs.GOOD_BASE_PRICE[g] * 1.5, "two months of shortage should raise the price well above usual")
	# Then the stores fill and the price comes down.
	e.stock[g] = 5000
	for d in 60:
		e.request(g, 20.0)
		e.update_prices()
	t.check(e.price[g] < KDefs.GOOD_BASE_PRICE[g], "full stores should bring the price below usual (%.2f)" % e.price[g])


func test_council_price_cap(t) -> void:
	var e := _econ()
	var g := KDefs.BREAD
	e.stock[g] = 0
	e.price_cap[g] = 1.2
	for d in 90:
		e.request(g, 30.0)
		e.update_prices()
	t.check(e.price[g] <= KDefs.GOOD_BASE_PRICE[g] * 1.2 + 1e-5, "price above the council's cap: %.3f" % e.price[g])


func test_town_shortage_shows_in_prices(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var ap := KAutoplay.new()
	for d in 200:
		ap.step(sim)
		sim.step_day()
	var before := sim.econ.price[KDefs.BREAD]
	# Rats in the granary: every loaf and every sack of flour lost.
	sim.econ.take(KDefs.BREAD, sim.econ.stock[KDefs.BREAD], KEconomy.L_LOST)
	sim.econ.take(KDefs.FLOUR, sim.econ.stock[KDefs.FLOUR], KEconomy.L_LOST)
	for d in 8:
		sim.step_day()
	t.check(sim.econ.price[KDefs.BREAD] > before, "bread did not get dearer after the stores were emptied (%.2f -> %.2f)" % [before, sim.econ.price[KDefs.BREAD]])
	t.note("bread %.2f gold before the rats, %.2f eight days after" % [before, sim.econ.price[KDefs.BREAD]])


func test_caravans_carry_surplus_away(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	var ap := KAutoplay.new()
	for d in 480:
		ap.step(sim)
		sim.step_day()
	var e := sim.econ
	var exported := 0
	for g in KDefs.GOOD_COUNT:
		exported += e.ledger[KEconomy.L_EXPORTED][g]
	t.check(sim.trading_post_ready() >= 0, "no trading post after four years")
	t.check(sim.trade.caravans.size() > 0, "no caravan came in four years")
	t.check(exported > 0 and e.gold_total[KEconomy.G_EXPORTS] > 0.0, "caravans bought nothing (%d units, %.0f gold)" % [exported, e.gold_total[KEconomy.G_EXPORTS]])
