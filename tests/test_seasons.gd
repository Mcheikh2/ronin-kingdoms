extends RefCounted
## Seasons and weather: a 120-day year of four seasons; winters are cold and bring snow, summers do not;
## crops grow in the growing season only, fires burn more logs in winter, ice cuts the catch, and the
## fields follow the farming year.


func test_calendar(t) -> void:
	t.eq(KDefs.DAYS_PER_YEAR, 120, "days in a year")
	t.eq(KDefs.season_of(0), KDefs.SPRING, "day 0")
	t.eq(KDefs.season_of(29), KDefs.SPRING, "day 29")
	t.eq(KDefs.season_of(30), KDefs.SUMMER, "day 30")
	t.eq(KDefs.season_of(60), KDefs.AUTUMN, "day 60")
	t.eq(KDefs.season_of(90), KDefs.WINTER, "day 90")
	t.eq(KDefs.season_of(120), KDefs.SPRING, "day 120")
	t.eq(KDefs.year_of(119), 1, "year of day 119")
	t.eq(KDefs.year_of(120), 2, "year of day 120")
	t.eq(KDefs.date_text(95), "Winter 6, Year 1", "date text")


func test_winter_is_cold_and_white(t) -> void:
	for seed_v in [7, 1, 42]:
		var w := KWeather.new()
		w.setup(seed_v)
		var temp := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		var snowy := PackedInt32Array([0, 0, 0, 0])
		for day in range(1, 241):
			w.step(day)
			var s := KDefs.season_of(day)
			temp[s] += w.temp_c / 60.0
			if w.snow > 0.3:
				snowy[s] += 1
		t.check(temp[KDefs.WINTER] < temp[KDefs.SUMMER] - 8.0, "seed %d: winter (%.1f C) not much colder than summer (%.1f C)" % [seed_v, temp[KDefs.WINTER], temp[KDefs.SUMMER]])
		t.check(snowy[KDefs.WINTER] >= 10, "seed %d: only %d snowy winter days in two years" % [seed_v, snowy[KDefs.WINTER]])
		t.eq(snowy[KDefs.SUMMER], 0, "seed %d: snow lying in summer" % seed_v)
		if seed_v == 7:
			t.note("seed 7, mean temperature by season: spring %.1f, summer %.1f, autumn %.1f, winter %.1f C; %d snowy winter days in two years" % [
				temp[0], temp[1], temp[2], temp[3], snowy[KDefs.WINTER]])


func test_fuel_and_fish_follow_the_seasons(t) -> void:
	var w := KWeather.new()
	w.setup(7)
	var fuel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var fish := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for day in range(1, 121):
		w.step(day)
		var s := KDefs.season_of(day)
		fuel[s] += w.fuel_rate(day)
		fish[s] += w.fish_factor(day)
	t.check(fuel[KDefs.WINTER] > fuel[KDefs.SUMMER] * 1.5, "winter fires do not burn more logs")
	t.check(fish[KDefs.WINTER] < fish[KDefs.SUMMER], "ice does not cut the winter catch")


func test_fields_follow_the_farming_year(t) -> void:
	var sim := KSim.new()
	sim.new_game(1)
	var ap := KAutoplay.new()
	var grain_by_season := PackedInt32Array([0, 0, 0, 0])
	var growth_by_season := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for d in 360:
		ap.step(sim)
		var before := sim.econ.ledger[KEconomy.L_PRODUCED][KDefs.GRAIN]
		var crop := sim.buildings.fb.duplicate()
		sim.step_day()
		var s := KDefs.season_of(sim.day)
		grain_by_season[s] += sim.econ.ledger[KEconomy.L_PRODUCED][KDefs.GRAIN] - before
		for id in mini(crop.size(), sim.buildings.capacity()):
			if sim.buildings.types[id] == KDefs.B_FIELD and sim.buildings.fb[id] > crop[id]:
				growth_by_season[s] += sim.buildings.fb[id] - crop[id]
	t.check(grain_by_season[KDefs.AUTUMN] > 0, "no harvest in autumn")
	t.eq(grain_by_season[KDefs.WINTER], 0, "grain harvested in winter")
	t.eq(grain_by_season[KDefs.SPRING], 0, "grain harvested in spring")
	t.check(growth_by_season[KDefs.SPRING] + growth_by_season[KDefs.SUMMER] > 1.0, "crops did not grow in spring and summer")
	t.check(growth_by_season[KDefs.AUTUMN] < 0.0001 and growth_by_season[KDefs.WINTER] < 0.0001, "crops grew in autumn or winter")
	t.note("grain harvested over three years by season: spring %d, summer %d, autumn %d, winter %d" % [
		grain_by_season[0], grain_by_season[1], grain_by_season[2], grain_by_season[3]])
