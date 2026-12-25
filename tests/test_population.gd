extends RefCounted
## Inhabitants and families: the same seed and the same decisions give the same people, day after day;
## the books of births, deaths, arrivals and departures add up; homes, families and jobs stay consistent;
## jobs go to the nearest people looking for work along the roads.


func _run(seed_v: int, days: int, hashes_every: int) -> Array:
	var sim := KSim.new()
	sim.new_game(seed_v)
	var ap := KAutoplay.new()
	var hashes: PackedStringArray = []
	var pops: PackedInt32Array = []
	for d in days:
		ap.step(sim)
		sim.step_day()
		pops.append(sim.people.population)
		if sim.day % hashes_every == 0:
			hashes.append(sim.state_hash())
	return [sim, hashes, pops, ap]


func test_same_seed_same_people(t) -> void:
	var a: Array = _run(42, 240, 40)
	var b: Array = _run(42, 240, 40)
	t.eq(a[2], b[2], "population day by day")
	t.eq(a[1], b[1], "state hash every 40 days")
	var sa: KSim = a[0]
	var sb: KSim = b[0]
	t.eq(sa.people.p_birth, sb.people.p_birth, "birth days")
	t.eq(sa.people.p_spouse, sb.people.p_spouse, "marriages")
	t.note("seed 42 after two years: %d inhabitants in %d households" % [sa.people.population, sa.people.households])


func test_different_seeds_differ(t) -> void:
	var a: Array = _run(42, 120, 120)
	var b: Array = _run(43, 120, 120)
	t.check(a[1] != b[1], "seeds 42 and 43 ended the year identical")


func test_books_add_up(t) -> void:
	var r: Array = _run(7, 480, 480)
	var sim: KSim = r[0]
	var pp := sim.people
	var alive := 0
	for p in pp.person_capacity():
		if pp.p_alive[p] == 1:
			alive += 1
			t.check(pp.h_alive[pp.p_house[p]] == 1, "person %d belongs to a household that is gone" % p)
			var sp := pp.p_spouse[p]
			if sp >= 0:
				t.check(pp.p_alive[sp] == 1 and pp.p_spouse[sp] == p, "marriage of %d is one-sided" % p)
	t.eq(alive, pp.population, "living people counted")
	var hh := 0
	for h in pp.household_capacity():
		if pp.h_alive[h] == 1:
			hh += 1
	t.eq(hh, pp.households, "households counted")
	var st := sim.stats_total
	# The founders (six families on day 0) are not counted as arrivals; everyone since was born or came.
	var founders := _day_zero_population(7)
	var change := st[KSim.ST_BIRTHS] - st[KSim.ST_DEATHS] + st[KSim.ST_IMMIGRANTS] - st[KSim.ST_EMIGRANTS]
	t.eq(founders + change, pp.population, "founders + births - deaths + arrivals - departures")
	# Weddings wait for the founders' children to come of age (18), so four years may see none.
	t.check(st[KSim.ST_BIRTHS] > 0, "no births in four years")
	t.note("four years of seed 7: %d births, %d deaths, %d weddings, %d people arrived, %d left; %d inhabitants" % [
		st[KSim.ST_BIRTHS], st[KSim.ST_DEATHS], st[KSim.ST_MARRIAGES], st[KSim.ST_IMMIGRANTS], st[KSim.ST_EMIGRANTS], pp.population])


func _day_zero_population(seed_v: int) -> int:
	var sim := KSim.new()
	sim.new_game(seed_v)
	return sim.people.population


func test_homes_and_jobs_are_consistent(t) -> void:
	var r: Array = _run(1, 360, 360)
	var sim: KSim = r[0]
	var pp := sim.people
	var b := sim.buildings
	var workers := PackedInt32Array()
	workers.resize(b.capacity())
	for p in pp.person_capacity():
		if pp.p_alive[p] != 1:
			continue
		var job := pp.p_job[p]
		if job >= 0:
			# A job is a workplace or, for builders, a construction site (houses included).
			t.check(b.alive(job) and (b.types[job] != KDefs.B_HOUSE or b.state[job] == KBuildings.ST_SITE), "person %d works at a building that is gone" % p)
			workers[job] += 1
			var age := pp.age_years(p, sim.day)
			t.check(age >= KDefs.WORK_MIN_YEARS and age <= KDefs.WORK_MAX_YEARS, "person %d works at age %d" % [p, age])
	for id in b.capacity():
		if b.alive(id) and (b.types[id] != KDefs.B_HOUSE or b.state[id] == KBuildings.ST_SITE):
			t.eq(b.workers[id], workers[id], "workers counted at building %d" % id)
			t.check(b.workers[id] <= b.job_slots(id), "building %d over its job slots" % id)
	for h in pp.household_capacity():
		if pp.h_alive[h] != 1:
			continue
		var home := pp.h_home[h]
		if home >= 0:
			t.check(b.alive(home) and b.types[home] == KDefs.B_HOUSE and b.household[home] == h, "household %d and its house disagree" % h)


## Hiring searches outward along the roads from each workplace: a hire's commute is the road distance from
## the family's door to the workplace, never beyond the longest commute, and no one left without work lives
## nearer to a workplace than the farthest person it hired.
func test_jobs_go_to_the_nearest_job_seekers(t) -> void:
	var r: Array = _run(1, 300, 300)
	var sim: KSim = r[0]
	var pp := sim.people
	var b := sim.buildings
	for k in 12:
		KPopulation.arrive_family(sim)   # more people looking for work than places, so some are passed over
	for p in pp.person_capacity():
		pp.p_job[p] = -1
		pp.p_commute[p] = 0
	KLabour.assign(sim)
	var y := KDefs.DAYS_PER_YEAR
	var seekers := PackedInt32Array()   # door tiles of adults of working age still without work
	var hires := {}                     # workplace -> [[person, door tile], ...]
	for p in pp.person_capacity():
		if pp.p_alive[p] != 1:
			continue
		var years := (sim.day - pp.p_birth[p]) / y
		if years < KDefs.WORK_MIN_YEARS or years > KDefs.WORK_MAX_YEARS:
			continue
		# The family's door on the road: its house's access tile, or the green's while it camps.
		var h := pp.p_house[p]
		var home := pp.h_home[h]
		var door := b.access[sim.green_id]
		if home >= 0:
			var lived_in := b.types[home] == KDefs.B_HOUSE and b.state[home] == KBuildings.ST_ACTIVE and b.household[home] == h
			door = b.access[home] if lived_in else -1
		var job := pp.p_job[p]
		if job < 0:
			if door >= 0:
				seekers.append(door)
			continue
		t.check(door >= 0, "person %d was hired from a home the hiring cannot reach" % p)
		if not hires.has(job):
			hires[job] = []
		(hires[job] as Array).append([p, door])
	var compared := 0
	var farthest := 0
	for w: int in hires:
		var field := sim.roads.distance_field(PackedInt32Array([b.access[w]]), KDefs.MAX_COMMUTE)
		var far := 0
		for pair: Array in hires[w]:
			var p: int = pair[0]
			t.eq(pp.p_commute[p], field[int(pair[1])], "person %d: commute against the road distance from home to work" % p)
			far = maxi(far, pp.p_commute[p])
		t.check(far <= KDefs.MAX_COMMUTE, "building %d hired beyond the longest commute" % w)
		for door in seekers:
			if field[door] >= 0:
				compared += 1
				t.check(field[door] >= far, "building %d passed over a job seeker %d steps away for one %d steps away" % [w, field[door], far])
		farthest = maxi(farthest, far)
	t.check(seekers.size() > 0 and compared > 0, "no job seeker was left within reach of a workplace, so nothing was compared")
	t.check(farthest > 0, "every hire lived at the workplace's door, so nothing was compared")
	t.note("%d workplaces hired, longest commute %d tiles, %d people left without work, %d comparisons" % [hires.size(), farthest, seekers.size(), compared])


## Young singles of two households marry and share one household; a brother and sister never marry.
func test_marriages_join_two_households(t) -> void:
	var sim := KSim.new()
	sim.new_game(5)
	var pp := sim.people
	var y := KDefs.DAYS_PER_YEAR
	var singles: Array[int] = []
	var mum := -1
	# Two women and two men, each alone in a household; the second woman and the second man share a mother.
	for spec: Array in [[KPeople.FEMALE, 21, false], [KPeople.FEMALE, 20, true], [KPeople.MALE, 23, false], [KPeople.MALE, 22, true]]:
		var h := pp.add_household(sim.day, 30.0)
		if bool(spec[2]) and mum < 0:
			mum = pp.add_person(h, sim.day - 50 * y, KPeople.FEMALE, -1, -1, 60.0)
			pp.h_members[h] += 1
			pp.h_adults[h] += 1
		var p := pp.add_person(h, sim.day - int(spec[1]) * y, int(spec[0]), mum if bool(spec[2]) else -1, -1, 60.0)
		pp.h_members[h] += 1
		pp.h_adults[h] += 1
		singles.append(p)
	var sister := singles[1]
	var brother := singles[3]
	var weddings0 := sim.stats_total[KSim.ST_MARRIAGES]
	for k in 40:
		KPopulation.marriages(sim)
	var couples := 0
	for w: int in [singles[0], singles[1]]:
		var m := pp.p_spouse[w]
		if m < 0:
			continue
		couples += 1
		t.check(singles.has(m), "woman %d married someone outside the singles" % w)
		t.eq(pp.p_spouse[m], w, "the marriage of %d is one-sided" % w)
		t.eq(pp.p_house[m], pp.p_house[w], "the couple of %d lives apart" % w)
	t.check(pp.p_spouse[sister] != brother, "a brother and sister married")
	t.check(couples >= 1, "nobody married in forty rounds")
	t.eq(sim.stats_total[KSim.ST_MARRIAGES] - weddings0, couples, "weddings counted")
	t.note("%d of the two women married; the sister %s" % [couples, "married the other man" if pp.p_spouse[sister] >= 0 else "stayed single"])
