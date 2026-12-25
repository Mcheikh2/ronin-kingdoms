extends RefCounted
## Production chains conserve goods: every unit in the town's stores and in the households' pantries is
## accounted for by the ledger (start + produced - used - sold - built + imported - exported - lost +
## returned), workshops turn inputs into outputs at their recipe, and every coin of the treasury is booked.

const PANTRY_GOODS: Array[int] = [KDefs.BREAD, KDefs.FISH, KDefs.LOGS, KDefs.POTTERY, KDefs.ALE]


func _pantry(sim: KSim, g: int) -> int:
	var pp := sim.people
	var n := 0
	for h in pp.household_capacity():
		if pp.h_alive[h] != 1:
			continue
		match g:
			KDefs.BREAD:
				n += pp.h_bread[h]
			KDefs.FISH:
				n += pp.h_fish[h]
			KDefs.LOGS:
				n += pp.h_logs[h]
			KDefs.POTTERY:
				n += pp.h_pottery[h]
			KDefs.ALE:
				n += pp.h_ale[h]
	return n


func _check_books(t, sim: KSim, when: String, start_gold: float = 700.0) -> void:
	var e := sim.econ
	for g in KDefs.GOOD_COUNT:
		t.eq(e.stock[g], e.ledger_stock(g), "%s: %s in store vs ledger" % [when, KDefs.GOOD_NAMES[g]])
		t.check(e.stock[g] >= 0, "%s: negative stock of %s" % [when, KDefs.GOOD_NAMES[g]])
	for g in PANTRY_GOODS:
		t.eq(_pantry(sim, g), e.ledger_pantries(g), "%s: %s in pantries vs ledger" % [when, KDefs.GOOD_NAMES[g]])
	var booked := start_gold
	for r in KEconomy.G_ROWS:
		booked += e.gold_total[r]
	t.near(e.gold, booked, 0.05, "%s: treasury vs booked gold" % when)


func test_goods_conserved_through_two_years(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var ap := KAutoplay.new()
	_check_books(t, sim, "day 0")
	for d in 240:
		ap.step(sim)
		sim.step_day()
		if sim.day % 60 == 0:
			_check_books(t, sim, "day %d" % sim.day)
	var e := sim.econ
	t.check(e.ledger[KEconomy.L_PRODUCED][KDefs.FLOUR] > 0 and e.ledger[KEconomy.L_PRODUCED][KDefs.BREAD] > 0,
		"the grain-flour-bread chain never ran")
	t.check(e.ledger[KEconomy.L_EATEN][KDefs.BREAD] > 0, "nobody ate bread")
	t.note("after two years: %d bread baked, %d eaten, %d flour milled, %d grain harvested" % [
		e.ledger[KEconomy.L_PRODUCED][KDefs.BREAD], e.ledger[KEconomy.L_EATEN][KDefs.BREAD],
		e.ledger[KEconomy.L_PRODUCED][KDefs.FLOUR], e.ledger[KEconomy.L_PRODUCED][KDefs.GRAIN]])


func test_mill_follows_its_recipe(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	sim.econ.gold = 5000.0
	# The founders' village with one mill and nothing else that uses grain.
	var mill := -1
	var g := sim.terrain.green
	for r in range(3, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if mill < 0 and sim.can_place(KDefs.B_MILL, g.x + dx, g.y + dy) == "":
					mill = sim.place(KDefs.B_MILL, g.x + dx, g.y + dy)
	t.check(mill >= 0, "no room for a mill by the green")
	if mill < 0:
		return
	sim.finish_construction(mill)
	var e := sim.econ
	var used0 := e.ledger[KEconomy.L_CONSUMED][KDefs.GRAIN]
	var made0 := e.ledger[KEconomy.L_PRODUCED][KDefs.FLOUR]
	for d in 20:
		sim.step_day()
	var used := e.ledger[KEconomy.L_CONSUMED][KDefs.GRAIN] - used0
	var made := e.ledger[KEconomy.L_PRODUCED][KDefs.FLOUR] - made0
	var d := KDefs.building(KDefs.B_MILL)
	var per_in := int((d["inp"] as Dictionary)[KDefs.GRAIN])
	var per_out := int((d["out"] as Dictionary)[KDefs.FLOUR])
	t.check(made > 0, "the mill made no flour in 20 days (workers %d)" % sim.buildings.workers[mill])
	t.eq(used * per_out, made * per_in, "grain used vs flour made (recipe %d grain -> %d flour)" % [per_in, per_out])
	_check_books(t, sim, "after milling", 5000.0)


func test_stock_limit_stops_a_workshop(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	sim.econ.gold = 5000.0
	var cutter := -1
	var g := sim.terrain.green
	for r in range(3, 24):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if cutter < 0 and sim.can_place(KDefs.B_WOODCUTTER, g.x + dx, g.y + dy) == "":
					cutter = sim.place(KDefs.B_WOODCUTTER, g.x + dx, g.y + dy)
	t.check(cutter >= 0, "no room for a woodcutter near the green")
	if cutter < 0:
		return
	sim.finish_construction(cutter)
	var e := sim.econ
	sim.set_limit(KDefs.LOGS, 1)
	var made0 := e.ledger[KEconomy.L_PRODUCED][KDefs.LOGS]
	for d in 12:
		sim.step_day()
	t.eq(e.ledger[KEconomy.L_PRODUCED][KDefs.LOGS] - made0, 0, "logs felled while the store is above its limit")
	t.check((sim.buildings.flags[cutter] & KBuildings.F_LIMIT) != 0, "the woodcutter does not show it is resting at the limit")
	sim.set_limit(KDefs.LOGS, 0)
	made0 = e.ledger[KEconomy.L_PRODUCED][KDefs.LOGS]
	for d in 12:
		sim.step_day()
	t.check(e.ledger[KEconomy.L_PRODUCED][KDefs.LOGS] - made0 > 0, "the woodcutter did not go back to work when the limit was lifted")
	_check_books(t, sim, "after the limit", 5000.0)
