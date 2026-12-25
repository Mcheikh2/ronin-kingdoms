extends SceneTree
## Review probe (2026-12-25 review, see VERIFICATION.md): the scripted player on many valleys for up to 13
## years. Checks the books every year, counts engine and script errors, and records when each charter came
## and how the game ended. Without arguments it runs the review's thirteen seeds (about four minutes).
##   godot --headless --path . -s res://tests/review/soak.gd [-- --seeds=1,2,3 --years=13]

class Errs:
	extends Logger
	var count := 0
	var last := ""
	func _log_error(_f: String, file: String, line: int, code: String, rationale: String, _n: bool, _t: int, _b: Array[ScriptBacktrace]) -> void:
		count += 1
		last = "%s (%s:%d)" % [rationale if rationale != "" else code, file, line]
	func _log_message(_m: String, _e: bool) -> void:
		pass

var errs := Errs.new()

func _books(sim: KSim) -> String:
	var e := sim.econ
	for g in KDefs.GOOD_COUNT:
		if e.stock[g] != e.ledger_stock(g) or e.stock[g] < 0:
			return "stock of %s %d vs ledger %d" % [KDefs.GOOD_NAMES[g], e.stock[g], e.ledger_stock(g)]
	var pp := sim.people
	var alive := 0
	for p in pp.person_capacity():
		if pp.p_alive[p] == 1:
			alive += 1
			if pp.h_alive[pp.p_house[p]] != 1:
				return "person %d in a dead household" % p
	if alive != pp.population:
		return "population %d vs %d alive" % [pp.population, alive]
	var booked := 700.0
	for r in KEconomy.G_ROWS:
		booked += e.gold_total[r]
	if absf(booked - e.gold) > 0.5:
		return "treasury %.2f vs booked %.2f" % [e.gold, booked]
	return ""

func _initialize() -> void:
	OS.add_logger(errs)
	var seeds: PackedInt64Array = [1, 2, 3, 7, 42, 99, 1234, 4242, 77, 20261225, -5, 0, 9999999999]
	var years := 13
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = PackedInt64Array()
			for s in a.substr(8).split(","):
				seeds.append(int(s))
		elif a.begins_with("--years="):
			years = int(a.substr(8))
	for s in seeds:
		var e0 := errs.count
		var t0 := Time.get_ticks_msec()
		var sim := KSim.new()
		sim.new_game(s)
		var ap := KAutoplay.new()
		var problem := ""
		var worst_debt := sim.econ.gold
		var pops: PackedInt32Array = []
		var max_day_ms := 0.0
		for d in years * KDefs.DAYS_PER_YEAR:
			ap.step(sim)
			var t1 := Time.get_ticks_usec()
			var alive := sim.step_day()
			max_day_ms = maxf(max_day_ms, float(Time.get_ticks_usec() - t1) / 1000.0)
			worst_debt = minf(worst_debt, sim.econ.gold)
			if sim.day % KDefs.DAYS_PER_YEAR == 0:
				pops.append(sim.people.population)
				if problem == "":
					problem = _books(sim)
			if not alive:
				break
		print("seed %d (%s): day %d, outcome '%s' on day %d, town charter day %d, city charter day %d, pop by year %s, lowest treasury %.0f, slowest day %.1f ms, books: %s, errors %d%s, %.1f s" % [
			s, sim.terrain.name, sim.day, KProgression.OUTCOME_TEXT[sim.progress.outcome], sim.progress.outcome_day,
			sim.progress.charter_days[1], sim.progress.charter_days[2], str(pops), worst_debt, max_day_ms,
			"ok" if problem == "" else problem, errs.count - e0, (" last: " + errs.last) if errs.count > e0 else "",
			float(Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)
