extends SceneTree
## Example: grow a village without a window and print its chronicle, year by year.
##
##   godot --headless --path . -s res://examples/headless_village.gd -- --seed=7 --years=6
##
## The simulation (scripts/sim/) is plain RefCounted classes, so a script can found a valley, let the
## built-in scripted player (KAutoplay) make the decisions, or give its own commands (place, road_line,
## set_tax, decide, claim_charter...) between days. The same seed always gives the same valley and the same
## history; the state hash printed at the end proves it run after run.


func _initialize() -> void:
	var seed_value := 7
	var years := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed=") and a.substr(7).is_valid_int():
			seed_value = int(a.substr(7))
		elif a.begins_with("--years=") and a.substr(8).is_valid_int():
			years = clampi(int(a.substr(8)), 1, 40)
	var sim := KSim.new()
	sim.new_game(seed_value)
	var player := KAutoplay.new()
	print("%s (seed %d): %d founders camp on the green." % [sim.terrain.name, seed_value, sim.people.population])
	print("end of year | inhabitants | houses | employed | contentment | gold | food days | charter")
	for y in years:
		for d in KDefs.DAYS_PER_YEAR:
			player.step(sim)
			if not sim.step_day():
				break
		print("%11d | %11d | %6d | %8d | %11.0f | %4.0f | %9.0f | %s" % [y + 1, sim.people.population,
			sim.buildings.count_type(KDefs.B_HOUSE), sim.employed, sim.mean_sat, sim.econ.gold, sim.food_days(),
			KDefs.TIER_NAMES[sim.progress.tier]])
		if sim.game_over():
			print("The game ended: %s." % KProgression.OUTCOME_TEXT[sim.progress.outcome])
			break
	print("Last events:")
	for e in sim.events.slice(maxi(0, sim.events.size() - 6)):
		print("  %s  %s" % [KDefs.date_text(int(e["day"])), String(e["text"])])
	print("State hash on %s: %s" % [KDefs.date_text(sim.day), sim.state_hash()])
	quit(0)
