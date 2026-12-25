class_name KHousing
extends RefCounted
## Homes for families and the rise and fall of houses. A house rises a level after its household has met
## the next level's needs for 30 days and the town has the materials and the family the fee; it falls a
## level after its own level's needs have gone unmet for 40 days.

const RISE_DAYS := 30
const FALL_DAYS := 40


## Daily: camping households take free houses (lowest id first, so the result is deterministic).
static func assign_homes(sim: KSim) -> void:
	var pp := sim.people
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0 or pp.h_home[h] >= 0:
			continue
		var free := sim.first_free_house()
		if free < 0:
			return
		sim.set_home(h, free)


## Whether the household in house `id` meets the needs of house level `lvl`.
static func meets(sim: KSim, id: int, lvl: int) -> bool:
	var h := sim.buildings.household[id]
	if h < 0:
		return false
	var pp := sim.people
	if lvl <= 1:
		return true
	if pp.h_fed[h] < 0.7 or sim.market_for(h) < 0:
		return false
	if pp.h_logs[h] <= 0 and pp.h_warm[h] < 0.7:
		return false
	if lvl >= 3:
		# Pottery and two kinds of food or drink in the pantry: bread, fish, ale.
		var kinds := (1 if pp.h_bread[h] > 0 else 0) + (1 if pp.h_fish[h] > 0 else 0) + (1 if pp.h_ale[h] > 0 else 0)
		if pp.h_pottery[h] <= 0 or kinds < 2:
			return false
		if not sim.watch_covers(id):
			return false
	if lvl >= 4:
		if pp.h_ale[h] <= 0 or not sim.chapel_covers(id) or pp.h_sat[h] < 62.0:
			return false
	return true


## Every tenth day for each house (staggered by id): rise, fall or hold.
static func upgrades(sim: KSim) -> void:
	var b := sim.buildings
	var day := sim.day
	var tier := sim.progress.tier
	for id in b.capacity():
		if b.types[id] != KDefs.B_HOUSE or b.state[id] != KBuildings.ST_ACTIVE or (id + day) % 10 != 0:
			continue
		var h := b.household[id]
		var lvl := int(b.level[id])
		if h < 0:
			b.need_days[id] = 0
			continue
		if lvl < 4 and KDefs.HOUSE_LEVEL_TIER[lvl + 1] <= tier and meets(sim, id, lvl + 1):
			b.need_days[id] = maxi(0, b.need_days[id]) + 10
			if b.need_days[id] >= RISE_DAYS:
				_try_rise(sim, id, h, lvl)
		elif lvl >= 2 and not meets(sim, id, lvl):
			b.need_days[id] = mini(0, b.need_days[id]) - 10
			if b.need_days[id] <= -FALL_DAYS:
				b.level[id] = lvl - 1
				b.need_days[id] = 0
				b.revision += 1
				sim.log_event("A %s fell back to a %s." % [KDefs.HOUSE_LEVEL_NAMES[lvl].to_lower(), KDefs.HOUSE_LEVEL_NAMES[lvl - 1].to_lower()], 2)
		else:
			b.need_days[id] = 0


static func _try_rise(sim: KSim, id: int, h: int, lvl: int) -> void:
	var cost: Dictionary = KDefs.HOUSE_UPGRADE_COST[lvl + 1]
	var fee := KDefs.HOUSE_UPGRADE_FEE[lvl + 1]
	var pp := sim.people
	if not sim.econ.has_all(cost) or pp.h_coins[h] < fee:
		return
	sim.econ.spend(cost, KEconomy.L_BUILT)
	pp.h_coins[h] -= fee
	sim.econ.gold_flow(KEconomy.G_FEES, fee)
	var b := sim.buildings
	b.level[id] = lvl + 1
	b.need_days[id] = 0
	b.revision += 1
	sim.stats_add(KSim.ST_UPGRADES, 1)


## What the household in house `id` lacks for house level `lvl`, in words (empty when every need is met).
static func missing(sim: KSim, id: int, lvl: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var h := sim.buildings.household[id]
	if h < 0:
		out.append("a family")
		return out
	if lvl <= 1:
		return out
	var pp := sim.people
	if KDefs.HOUSE_LEVEL_TIER[lvl] > sim.progress.tier:
		out.append("the %s charter" % KDefs.TIER_NAMES[KDefs.HOUSE_LEVEL_TIER[lvl]].to_lower())
	if pp.h_fed[h] < 0.7:
		out.append("enough food")
	if sim.market_for(h) < 0:
		out.append("a market in reach")
	if pp.h_logs[h] <= 0 and pp.h_warm[h] < 0.7:
		out.append("firewood")
	if lvl >= 3:
		var kinds := (1 if pp.h_bread[h] > 0 else 0) + (1 if pp.h_fish[h] > 0 else 0) + (1 if pp.h_ale[h] > 0 else 0)
		if pp.h_pottery[h] <= 0:
			out.append("pottery")
		if kinds < 2:
			out.append("two of bread, fish and ale")
		if not sim.watch_covers(id):
			out.append("a watch house near")
	if lvl >= 4:
		if pp.h_ale[h] <= 0:
			out.append("ale")
		if not sim.chapel_covers(id):
			out.append("a chapel near")
		if pp.h_sat[h] < 62.0:
			out.append("contentment of 62")
	return out
