class_name KPopulation
extends RefCounted
## Daily life of every inhabitant: households eat, burn logs, break pottery and drink ale from their
## pantries; persons' fed and warm levels follow their household's; satisfaction follows needs, home,
## work and policy; births and deaths are drawn every fourth day per person (staggered by id). Marriages,
## elders moving in with their children, immigration and emigration of whole families are here too.

## Annual death rate by age band (years): <1, 1-14, 15-49, 50-59, 60-69, 70-79, 80+.
const MORTALITY: PackedFloat32Array = [0.06, 0.006, 0.005, 0.015, 0.04, 0.10, 0.28]
const BIRTH_RATE := 0.32          ## births a year for a married, fed, content woman 18-42 with room at home
const FOOD_DAYS_TARGET := 6.0
const CAMP_SLOTS := 2
## Days a family camps on the green waiting for a free house before it gives up and leaves.
const CAMP_DAYS := 75
## What a jobless adult gathers in a day (berries, roots, eels, deadwood): eaten and burnt at once, so it
## never enters the goods ledger. Enough to keep a family alive, not to keep it fed.
const FORAGE_FOOD: PackedFloat32Array = [0.5, 0.55, 0.5, 0.15]
const FORAGE_WOOD := 0.25


static func _mortality(years: int) -> float:
	if years < 1:
		return MORTALITY[0]
	if years < 15:
		return MORTALITY[1]
	if years < 50:
		return MORTALITY[2]
	if years < 60:
		return MORTALITY[3]
	if years < 70:
		return MORTALITY[4]
	if years < 80:
		return MORTALITY[5]
	return MORTALITY[6]


static func step(sim: KSim) -> void:
	var pp := sim.people
	var econ := sim.econ
	var day := sim.day
	var season := KDefs.season_of(day)
	var fuel_base := sim.weather.fuel_rate(day)
	var hc := pp.household_capacity()
	# Per-household part of today's satisfaction target.
	var hbase := PackedFloat32Array()
	hbase.resize(hc)
	var town_mod := sim.town_sat_modifier()
	var prev_members := PackedInt32Array()
	prev_members.resize(hc)
	for h in hc:
		if pp.h_alive[h] == 0:
			continue
		var adults := pp.h_adults[h]
		var kids := pp.h_children[h]
		var members := adults + kids
		var jobless := maxi(0, adults - pp.h_workers[h])
		# Food: what jobless adults gather first, then the pantry.
		var need_food := float(adults) + 0.5 * float(kids)
		var forage := minf(need_food, float(jobless) * FORAGE_FOOD[season])
		pp.h_eat_acc[h] += need_food - forage
		var portions := int(pp.h_eat_acc[h])
		if portions > 0:
			pp.h_eat_acc[h] -= float(portions)
			var eaten := _eat(pp, econ, h, portions)
			pp.h_fed[h] = (forage + float(eaten)) / (forage + float(portions))
		elif forage > 0.0 and forage >= need_food:
			pp.h_fed[h] = 1.0
		# Fuel: gathered deadwood first, then logs from the pantry.
		var need_wood := fuel_base * (0.7 + 0.1 * float(members))
		var gathered := minf(need_wood, float(jobless) * FORAGE_WOOD * fuel_base * 4.0)
		pp.h_fuel_acc[h] += need_wood - gathered
		var need_logs := int(pp.h_fuel_acc[h])
		if need_logs > 0:
			pp.h_fuel_acc[h] -= float(need_logs)
			var burnt := mini(need_logs, pp.h_logs[h])
			pp.h_logs[h] -= burnt
			econ.household_row(KDefs.LOGS, burnt, KEconomy.L_EATEN)
			pp.h_warm[h] = (gathered + float(burnt)) / (gathered + float(need_logs))
		elif gathered > 0.0 and gathered >= need_wood:
			pp.h_warm[h] = 1.0
		# Pottery wears out; ale is drunk.
		pp.h_goods_acc[h] += float(maxi(1, members)) / 400.0
		if pp.h_goods_acc[h] >= 1.0:
			pp.h_goods_acc[h] -= 1.0
			if pp.h_pottery[h] > 0:
				pp.h_pottery[h] -= 1
				econ.household_row(KDefs.POTTERY, 1, KEconomy.L_EATEN)
		pp.h_ale_acc[h] += 0.1 * float(adults)
		var drinks := int(pp.h_ale_acc[h])
		var ale_ok := pp.h_ale[h] > 0
		if drinks > 0:
			pp.h_ale_acc[h] -= float(drinks)
			var drunk := mini(drinks, pp.h_ale[h])
			pp.h_ale[h] -= drunk
			econ.household_row(KDefs.ALE, drunk, KEconomy.L_EATEN)
			ale_ok = drunk == drinks
		# Household part of the satisfaction target (housing, goods, safety, faith, ale, policy).
		var home := pp.h_home[h]
		var lvl := 0 if home < 0 else int(sim.buildings.level[home])
		var housing := 0.15 if home < 0 else KDefs.HOUSE_COMFORT[lvl]
		var goods := 1.0 if pp.h_pottery[h] > 0 else (0.55 if lvl <= 1 else 0.0)
		var safety := sim.safety_at(home)
		var extra := town_mod
		if home >= 0 and sim.chapel_covers(home):
			extra += 6.0
		if lvl >= 3:
			extra += 4.0 if ale_ok else -4.0
		elif ale_ok:
			extra += 2.0
		hbase[h] = 100.0 * (0.14 * housing + 0.10 * goods + 0.10 * safety + 0.12) + extra
		# Counted again below; yesterday's count decides whether a birth has room.
		prev_members[h] = pp.h_members[h]
		pp.h_members[h] = 0
		pp.h_adults[h] = 0
		pp.h_children[h] = 0
		pp.h_workers[h] = 0
	var hsat := PackedFloat32Array()
	hsat.resize(hc)
	var fever := sim.politics.mod_sum("fever", day)
	var deaths := PackedInt32Array()
	var mothers := PackedInt32Array()
	var rng := sim.rng_pop
	for i in pp.person_capacity():
		if pp.p_alive[i] == 0:
			continue
		var h := pp.p_house[i]
		var age_days := day - pp.p_birth[i]
		var years := age_days / KDefs.DAYS_PER_YEAR
		pp.p_fed[i] += (pp.h_fed[h] - pp.p_fed[i]) * 0.25
		var warm_target := pp.h_warm[h] if season >= KDefs.AUTUMN else maxf(pp.h_warm[h], 0.85)
		pp.p_warm[i] += (warm_target - pp.p_warm[i]) * 0.25
		var job := pp.p_job[i]
		var emp := 1.0
		if years >= KDefs.WORK_MIN_YEARS and years <= KDefs.WORK_MAX_YEARS and job < 0:
			emp = 0.25
		var target := hbase[h] + 100.0 * (0.30 * pp.p_fed[i] + 0.12 * pp.p_warm[i] + 0.12 * emp)
		if pp.p_commute[i] > 30:
			target -= 3.0
		pp.p_sat[i] += (clampf(target, 0.0, 100.0) - pp.p_sat[i]) * 0.06
		pp.h_members[h] += 1
		if years >= KDefs.ADULT_YEARS:
			pp.h_adults[h] += 1
		else:
			pp.h_children[h] += 1
		if job >= 0:
			pp.h_workers[h] += 1
		hsat[h] += pp.p_sat[i]
		if (i + day) & 3 != 0:
			continue
		# Death: age, hunger, cold, fever.
		var annual := _mortality(years)
		if pp.p_fed[i] < 0.35:
			annual += (0.35 - pp.p_fed[i]) * 2.5
		if season == KDefs.WINTER and pp.p_warm[i] < 0.4:
			annual += (0.4 - pp.p_warm[i]) * (2.4 if years < 2 or years >= 60 else 1.2)
		if fever > 0.0 and (years < 2 or years >= 60):
			annual *= 1.0 + fever * 3.0
		if rng.next_float() < annual * 4.0 / float(KDefs.DAYS_PER_YEAR):
			deaths.append(i)
			continue
		# Birth: married woman of age, husband at home, room in the house.
		if pp.p_sex[i] == KPeople.FEMALE and years >= KDefs.MARRY_MIN_YEARS and years <= KDefs.FERTILE_MAX_YEARS:
			var s := pp.p_spouse[i]
			if s >= 0 and pp.p_house[s] == h and pp.h_home[h] >= 0 \
					and prev_members[h] < KDefs.HOUSE_CAPACITY[sim.buildings.level[pp.h_home[h]]]:
				var rate := BIRTH_RATE * clampf(pp.p_fed[i], 0.0, 1.0) * (0.6 + 0.6 * pp.p_sat[i] / 100.0)
				if rng.next_float() < rate * 4.0 / float(KDefs.DAYS_PER_YEAR):
					mothers.append(i)
	for h in hc:
		if pp.h_alive[h] == 1:
			if pp.h_members[h] > 0:
				pp.h_sat[h] = hsat[h] / float(pp.h_members[h])
			else:
				sim.dissolve_household(h)
	for m in mothers:
		if pp.p_alive[m] == 0:
			continue
		var hh := pp.p_house[m]
		var sex := KPeople.FEMALE if rng.next_float() < 0.49 else KPeople.MALE
		pp.add_person(hh, day, sex, m, pp.p_spouse[m], pp.p_sat[m])
		pp.h_members[hh] += 1
		pp.h_children[hh] += 1
		sim.stats_add(KSim.ST_BIRTHS, 1)
	for d in deaths:
		if pp.p_alive[d] == 1:
			sim.kill_person(d)
			sim.stats_add(KSim.ST_DEATHS, 1)


## Eat `portions` from the pantry, half fish and half bread when both are there. Returns portions eaten.
static func _eat(pp: KPeople, econ: KEconomy, h: int, portions: int) -> int:
	var fish_share := portions / 2
	var from_fish := mini(fish_share, pp.h_fish[h])
	var from_bread := mini(portions - from_fish, pp.h_bread[h])
	var rest := portions - from_fish - from_bread
	if rest > 0:
		var more_fish := mini(rest, pp.h_fish[h] - from_fish)
		from_fish += more_fish
	pp.h_fish[h] -= from_fish
	pp.h_bread[h] -= from_bread
	econ.household_row(KDefs.FISH, from_fish, KEconomy.L_EATEN)
	econ.household_row(KDefs.BREAD, from_bread, KEconomy.L_EATEN)
	return from_fish + from_bread


# --- families ---------------------------------------------------------------------------------------

## Every tenth day: unmarried adults of different households may marry. A couple founds its own household
## when a house is free; otherwise one moves in with the other's family if there is room; otherwise they wait.
static func marriages(sim: KSim) -> void:
	var pp := sim.people
	var day := sim.day
	var men := PackedInt32Array()
	var women := PackedInt32Array()
	for i in pp.person_capacity():
		if pp.p_alive[i] == 0 or pp.p_spouse[i] >= 0:
			continue
		var years := (day - pp.p_birth[i]) / KDefs.DAYS_PER_YEAR
		if years < KDefs.MARRY_MIN_YEARS or years > KDefs.MARRY_MAX_YEARS:
			continue
		if pp.p_sex[i] == KPeople.MALE:
			men.append(i)
		else:
			women.append(i)
	if men.is_empty() or women.is_empty():
		return
	var rng := sim.rng_social
	rng.shuffle_i32(women)
	var taken := {}
	for wf in women:
		if not rng.chance(0.3):
			continue
		var wy := (day - pp.p_birth[wf]) / KDefs.DAYS_PER_YEAR
		var start := rng.next_int(men.size())
		for k in men.size():
			var m := men[(start + k) % men.size()]
			if taken.has(m) or pp.p_house[m] == pp.p_house[wf]:
				continue
			if pp.p_mother[m] >= 0 and pp.p_mother[m] == pp.p_mother[wf]:
				continue
			var my := (day - pp.p_birth[m]) / KDefs.DAYS_PER_YEAR
			if absi(my - wy) > 10:
				continue
			if _marry(sim, wf, m):
				taken[m] = true
				sim.stats_add(KSim.ST_MARRIAGES, 1)
			break


static func _marry(sim: KSim, wf: int, m: int) -> bool:
	var pp := sim.people
	var hw := pp.p_house[wf]
	var hm := pp.p_house[m]
	var free := sim.first_free_house()
	if free >= 0:
		var coins := pp.h_coins[hw] * 0.15 + pp.h_coins[hm] * 0.15
		pp.h_coins[hw] *= 0.85
		pp.h_coins[hm] *= 0.85
		var nh := pp.add_household(sim.day, coins)
		sim.move_person(wf, nh)
		sim.move_person(m, nh)
		sim.set_home(nh, free)
	elif sim.household_has_room(hm):
		sim.move_person(wf, hm)
	elif sim.household_has_room(hw):
		sim.move_person(m, hw)
	else:
		return false
	pp.p_spouse[wf] = m
	pp.p_spouse[m] = wf
	return true


## Every tenth day: widowed elders living alone move in with a child's household that has room,
## freeing their house for a young family (the cure for houses held by single elders).
static func elders_move(sim: KSim) -> void:
	var pp := sim.people
	var day := sim.day
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0 or pp.h_members[h] != 1 or pp.h_home[h] < 0:
			continue
		var members := pp.members_of(h)
		if members.size() != 1:
			continue
		var e := members[0]
		if (day - pp.p_birth[e]) / KDefs.DAYS_PER_YEAR < KDefs.ELDER_YEARS or pp.p_spouse[e] >= 0:
			continue
		for c in pp.person_capacity():
			if pp.p_alive[c] == 0 or c == e:
				continue
			if pp.p_mother[c] != e and pp.p_father[c] != e:
				continue
			var th := pp.p_house[c]
			if th == h or pp.h_home[th] < 0 or not sim.household_has_room(th):
				continue
			pp.h_coins[th] += pp.h_coins[h]
			pp.h_coins[h] = 0.0
			pp.h_bread[th] += pp.h_bread[h]
			pp.h_fish[th] += pp.h_fish[h]
			pp.h_logs[th] += pp.h_logs[h]
			pp.h_pottery[th] += pp.h_pottery[h]
			pp.h_ale[th] += pp.h_ale[h]
			pp.h_bread[h] = 0
			pp.h_fish[h] = 0
			pp.h_logs[h] = 0
			pp.h_pottery[h] = 0
			pp.h_ale[h] = 0
			sim.move_person(e, th)
			sim.log_event("An elder moved in with family, freeing a house.", 0)
			break


## Daily: families arrive when there is room and the town is attractive; unhappy or homeless families leave.
static func migration(sim: KSim) -> void:
	var pp := sim.people
	var day := sim.day
	var free := sim.free_houses()
	var camping := sim.homeless_households
	var room := free + maxi(0, CAMP_SLOTS - camping)
	if room > 0:
		var attract := clampf((sim.mean_sat - 30.0) / 40.0, 0.1, 1.0)
		attract *= 1.0 if sim.food_days() >= 8.0 else 0.35
		attract *= 1.0 if sim.store_days() >= 60.0 else 0.4
		attract *= 1.0 if sim.vacancies > 0 else 0.6
		if sim.unemployed > sim.vacancies + 4:
			attract *= 0.3
		var chance := 0.24 * attract * (1.5 if pp.population < 40 else 1.0) * (1.0 if free > 0 else 0.25)
		if sim.rng_social.next_float() < chance:
			arrive_family(sim)
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0:
			continue
		if pp.h_home[h] < 0:
			pp.h_camp_days[h] += 1
			if pp.h_camp_days[h] >= CAMP_DAYS:
				sim.household_leaves(h, "left: no house was free")
				continue
		else:
			pp.h_camp_days[h] = 0
		if (h + day) % 5 != 0:
			continue
		if pp.h_sat[h] < 32.0:
			pp.h_low_days[h] += 5
		else:
			pp.h_low_days[h] = 0
		if pp.h_low_days[h] >= 30 and sim.rng_social.next_float() < 0.35:
			sim.household_leaves(h, "left in discontent")


## A family arrives at the old road: a couple, up to three children, sometimes a grandparent.
static func arrive_family(sim: KSim) -> int:
	var pp := sim.people
	var rng := sim.rng_social
	var day := sim.day
	var h := pp.add_household(day, float(rng.range_int(25, 50)))
	var y := KDefs.DAYS_PER_YEAR
	var mother := pp.add_person(h, day - rng.range_int(18 * y, 38 * y), KPeople.FEMALE, -1, -1, 58.0)
	var father := pp.add_person(h, pp.p_birth[mother] - rng.range_int(-3 * y, 5 * y), KPeople.MALE, -1, -1, 58.0)
	pp.p_spouse[mother] = father
	pp.p_spouse[father] = mother
	var kids := rng.range_int(0, 3)
	var mother_years := (day - pp.p_birth[mother]) / y
	for k in kids:
		var max_age := clampi(mother_years - 18, 0, 12)
		pp.add_person(h, day - rng.range_int(0, max_age * y + y - 1), rng.next_int(2), mother, father, 58.0)
	var size := 2 + kids
	if rng.chance(0.12):
		pp.add_person(h, day - rng.range_int(60 * y, 70 * y), rng.next_int(2), -1, -1, 55.0)
		size += 1
	pp.h_members[h] = size
	pp.h_adults[h] = size - kids
	pp.h_children[h] = kids
	var free := sim.first_free_house()
	if free >= 0:
		sim.set_home(h, free)
	sim.stats_add(KSim.ST_IMMIGRANTS, size)
	sim.log_event("A family of %d arrived by the old road." % size, 0)
	return h
