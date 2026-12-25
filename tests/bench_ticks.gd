extends SceneTree
## Tick-time benchmark: what one simulated day costs with about 500, 2,000 and 5,000 inhabitants.
##   godot --headless --path . -s res://tests/bench_ticks.gd [-- --sizes=500,2000,5000 --days=60]
##
## The towns are the SYNTHETIC FIXTURE of tests/bench_fixture.gd, not grown by play (no game reaches 5,000
## people in the time a benchmark can wait). Each town runs SETTLE_DAYS untimed days (jobs assigned,
## markets stocked); then each of the next days is timed with everything a day does: weather, production,
## markets, eating, births and deaths, wages, migration, housing, labour, prices, caravans, politics and
## statistics.

const Fixture := preload("res://tests/bench_fixture.gd")
const TARGETS: Array[int] = [500, 2000, 5000]
const SETTLE_DAYS := 20
const TIMED_DAYS := 60


func _initialize() -> void:
	var targets: Array[int] = TARGETS.duplicate()
	var days := TIMED_DAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sizes="):
			targets.clear()
			for part in a.substr(8).split(","):
				if part.is_valid_int():
					targets.append(int(part))
		elif a.begins_with("--days=") and a.substr(7).is_valid_int():
			days = maxi(1, int(a.substr(7)))
	print("Ronin: Kingdoms tick benchmark - Godot %s, %s, %s, %d logical CPUs" % [
		Engine.get_version_info()["string"], OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	print("Synthetic fixture towns (tests/bench_fixture.gd); %d settling days, then %d timed days each." % [SETTLE_DAYS, days])
	print("")
	print("target | map | houses | workplaces | inhabitants timed (min-max) | jobs filled | fixture built in | day mean | median | p95 | max | memory")
	for target in targets:
		_bench(target, days)
	quit(0)


func _bench(target: int, days: int) -> void:
	var t0 := Time.get_ticks_msec()
	var fx: Dictionary = Fixture.build(target)
	var sim: KSim = fx["sim"]
	var build_ms := Time.get_ticks_msec() - t0
	for d in SETTLE_DAYS:
		sim.step_day()
	var times := PackedFloat64Array()
	var pop_min := 1 << 30
	var pop_max := 0
	for d in days:
		var t1 := Time.get_ticks_usec()
		sim.step_day()
		times.append(float(Time.get_ticks_usec() - t1))
		pop_min = mini(pop_min, sim.people.population)
		pop_max = maxi(pop_max, sim.people.population)
	var st := RoninBench.stats(times)
	var sorted := times.duplicate()
	sorted.sort()
	var p95 := sorted[mini(sorted.size() - 1, int(ceil(0.95 * float(sorted.size()))) - 1)]
	var size: Vector2i = fx["size"]
	print("%d | %dx%d | %d | %d | %d-%d | %d of %d | %.1f s | %.2f ms | %.2f ms | %.2f ms | %.2f ms | %.0f MB" % [
		target, size.x, size.y, int(fx["houses"]), int(fx["workplaces"]), pop_min, pop_max, sim.employed,
		sim.employed + sim.vacancies, float(build_ms) / 1000.0, float(st["mean_usec"]) / 1000.0,
		float(st["median_usec"]) / 1000.0, p95 / 1000.0, float(st["max_usec"]) / 1000.0,
		float(OS.get_static_memory_usage()) / 1048576.0])
	var short: PackedStringArray = fx["short"]
	if not short.is_empty():
		print("    (the valley had no room or no suitable ground for: %s)" % ", ".join(short))
