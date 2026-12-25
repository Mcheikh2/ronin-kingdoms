extends RefCounted
## Multi-year growth under a scripted player (KAutoplay: streets, homes, the food, fuel and building
## chains, trade, a fixed rule for the council, the purse and charters, using only the commands the
## interface uses). The village must grow into a town, keep its people fed and win the city charter.


func test_village_grows_over_four_years(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	var ap := KAutoplay.new()
	var pop_by_year := PackedInt32Array()
	for d in 480:
		ap.step(sim)
		t.check(sim.step_day(), "the game ended on day %d: %s" % [sim.day, KProgression.OUTCOME_TEXT[sim.progress.outcome]])
		if sim.day % KDefs.DAYS_PER_YEAR == 0:
			pop_by_year.append(sim.people.population)
	t.eq(pop_by_year.size(), 4, "years run")
	for k in range(1, pop_by_year.size()):
		t.check(pop_by_year[k] > pop_by_year[k - 1], "population did not grow in year %d (%s)" % [k + 1, str(pop_by_year)])
	t.check(sim.people.population >= 150, "only %d inhabitants after four years" % sim.people.population)
	t.check(sim.progress.tier >= 1, "no town charter after four years")
	t.check(sim.houses_at_least(2) >= 20, "few cottages after four years (%d)" % sim.houses_at_least(2))
	t.check(float(sim.hungry) <= float(sim.people.population) * 0.1, "%d of %d hungry" % [sim.hungry, sim.people.population])
	t.note("seed 1, inhabitants at each year's end: %s; %d houses, %.0f gold, contentment %.0f" % [str(pop_by_year),
		sim.buildings.count_type(KDefs.B_HOUSE), sim.econ.gold, sim.mean_sat])


func test_city_charter_is_won(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	var ap := KAutoplay.new()
	var d := 0
	while sim.progress.outcome == KProgression.OUTCOME_NONE and d < 1440:
		ap.step(sim)
		sim.step_day()
		d += 1
	t.eq(sim.progress.outcome, KProgression.OUTCOME_VICTORY, "outcome after up to twelve years")
	t.note("seed 1: city charter on day %d (%s) with %d inhabitants; town charter on day %d; %d council decisions" % [
		sim.progress.outcome_day, KDefs.date_text(sim.progress.outcome_day), sim.people.population, sim.progress.charter_days[1],
		ap.decisions.size()])


func test_scripted_player_is_deterministic(t) -> void:
	var a := KSim.new()
	var b := KSim.new()
	a.new_game(3)
	b.new_game(3)
	var pa := KAutoplay.new()
	var pb := KAutoplay.new()
	for d in 300:
		pa.step(a)
		pb.step(b)
		a.step_day()
		b.step_day()
	t.eq(pa.log_lines, pb.log_lines, "the scripted player's actions")
	t.eq(a.state_hash(), b.state_hash(), "state after 300 days")
