extends RefCounted
## Political events, the council and charters: petitions arrive and wait for a decision, a decision
## applies its effects exactly once, harsh policy costs approval, charters need their requirements, and
## the game ends in famine when the stores are empty and the people hungry, in revolt when unrest reaches
## 100, and when everyone has left.


func _clone(sim: KSim) -> KSim:
	var res := KSaveIO.from_bytes(KSaveIO.to_bytes(sim))
	return res["sim"]


func test_petition_waits_and_decides_once(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var ap := KAutoplay.new()
	ap.decide_council = false
	var d := 0
	while not sim.politics.has_pending() and d < 400:
		ap.step(sim)
		sim.step_day()
		d += 1
	t.check(sim.politics.has_pending(), "no petition reached the council in 400 days")
	if not sim.politics.has_pending():
		return
	var card := sim.politics.pending
	var opts: Array = card["options"]
	t.check(opts.size() >= 2, "a petition offers a choice")
	var eff: Dictionary = opts[0]["effects"]
	var gold0 := sim.econ.gold
	var events0 := sim.politics.history.size()
	t.check(not sim.decide(opts.size()), "an option that does not exist is refused")
	t.check(sim.decide(0), "deciding the petition")
	t.check(not sim.politics.has_pending(), "the petition is still pending after the decision")
	t.near(sim.econ.gold - gold0, float(eff.get("gold", 0.0)), 0.001, "gold effect of '%s'" % String(opts[0]["label"]))
	t.eq(sim.politics.history.size(), events0 + 1, "decision recorded")
	t.check(not sim.decide(0), "the same petition decided twice")
	t.note("first petition on day %d: %s, decided '%s'" % [sim.day, String(card["title"]), String(opts[0]["label"])])


func test_heavy_tax_costs_approval(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	var ap := KAutoplay.new()
	for d in 240:
		ap.step(sim)
		sim.step_day()
	var fair := _clone(sim)
	var heavy := _clone(sim)
	heavy.set_tax(2)
	heavy.set_wage(0)
	var sum_fair := 0.0
	var sum_heavy := 0.0
	for d in 120:
		fair.step_day()
		heavy.step_day()
		sum_fair += fair.politics.support()
		sum_heavy += heavy.politics.support()
	t.check(sum_heavy < sum_fair, "heavy tax and lean wages did not lower council support (%.1f vs %.1f)" % [sum_heavy / 120.0, sum_fair / 120.0])
	t.check(heavy.mean_sat < fair.mean_sat, "heavy tax did not lower contentment")
	t.check(heavy.econ.gold > fair.econ.gold, "heavy tax did not fill the treasury faster")
	t.note("a year of heavy tax and lean wages: support %.0f vs %.0f, contentment %.0f vs %.0f, treasury %.0f vs %.0f" % [
		sum_heavy / 120.0, sum_fair / 120.0, heavy.mean_sat, fair.mean_sat, heavy.econ.gold, fair.econ.gold])


func test_charters_need_their_requirements(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	t.check(not sim.progress.can_claim(sim), "a new village could claim the town charter")
	t.check(not sim.claim_charter(), "claimed a charter without meeting it")
	t.eq(sim.progress.tier, 0, "tier of a new village")
	t.check(sim.can_place(KDefs.B_CHAPEL, sim.terrain.green.x + 6, sim.terrain.green.y).contains("charter"), "a chapel before the town charter")
	var ap := KAutoplay.new()
	var d := 0
	while sim.progress.tier == 0 and d < 600:
		ap.step(sim)
		sim.step_day()
		d += 1
	t.eq(sim.progress.tier, 1, "town charter within five years")
	t.check(sim.progress.charter_days[1] > 0 and sim.progress.charter_days[1] <= sim.day, "charter day recorded")
	var rows := sim.progress.requirements(sim)
	t.check(rows.size() >= 5, "city charter lists its requirements")
	t.note("seed 1 became a town on day %d" % sim.progress.charter_days[1])


func test_famine_ends_the_game(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var e := sim.econ
	var days := 0
	while sim.progress.outcome == KProgression.OUTCOME_NONE and days < 200:
		for g in [KDefs.BREAD, KDefs.FISH, KDefs.FLOUR, KDefs.GRAIN]:
			e.take(g, e.stock[g], KEconomy.L_LOST)
		sim.step_day()
		days += 1
	t.eq(sim.progress.outcome, KProgression.OUTCOME_FAMINE, "outcome with empty stores")
	t.check(sim.game_over(), "the game goes on after a famine")
	t.check(not sim.step_day(), "a day passed after the end")
	sim.progress.continued = true
	t.check(sim.step_day(), "the player may play on after the end")
	t.note("the famine ended the game on day %d" % sim.progress.outcome_day)


func test_revolt_ends_the_game(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var pol := sim.politics
	pol.unrest = 90.0
	var days := 0
	while sim.progress.outcome == KProgression.OUTCOME_NONE and days < 60:
		pol.approval.fill(0.0)   # no faction stands behind the council
		sim.step_day()
		days += 1
	t.eq(sim.progress.outcome, KProgression.OUTCOME_REVOLT, "outcome with no support and unrest rising")
	t.check(pol.unrest >= 100.0, "the revolt came before unrest reached 100 (%.1f)" % pol.unrest)
	t.check(sim.game_over(), "the game goes on after a revolt")
	t.check(not sim.step_day(), "a day passed after the end")
	t.note("unrest went from 90 to the revolt in %d days" % days)


func test_an_empty_valley_ends_the_game(t) -> void:
	var sim := KSim.new()
	sim.new_game(7)
	var pp := sim.people
	var tries := 0
	while sim.progress.outcome == KProgression.OUTCOME_NONE and tries < 20:
		for h in pp.household_capacity():
			if pp.h_alive[h] == 1:
				sim.household_leaves(h, "left the valley")
		t.eq(pp.population, 0, "people left behind when every family left")
		sim.step_day()   # a family may still come by the old road that day; then it leaves too
		tries += 1
	t.eq(sim.progress.outcome, KProgression.OUTCOME_ABANDONED, "outcome of an empty valley")
	t.eq(pp.population, 0, "people in the valley it calls abandoned")
	t.check(sim.game_over(), "the game goes on in an empty valley")
	t.check(not sim.step_day(), "a day passed after the end")
	t.note("abandoned on day %d after %d round(s) of leaving" % [sim.progress.outcome_day, tries])
