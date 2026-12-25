class_name KMarket
extends RefCounted
## Money and goods between the town and its households, and with the neighbours: households shop at
## the market in reach at market prices, the treasury pays wages and collects the hearth tax, the poor
## fund pays jobless households, and caravans trade at the trading post.

const GREEN_SALES_PER_DAY := 140
const MARKET_SALES_PER_DAY := 480
## Daily dues per occupied house served, paid by country folk who come to trade (gold from outside).
const MARKET_DUES := 0.12
const GREEN_DUES := 0.06


static func shop(sim: KSim) -> void:
	var pp := sim.people
	var day := sim.day
	if sim.politics.mod_active("market_closed", day):
		return
	var b := sim.buildings
	var left := PackedInt32Array()
	left.resize(b.capacity())
	for id in b.capacity():
		if b.types[id] == KDefs.B_GREEN:
			left[id] = GREEN_SALES_PER_DAY
		elif b.types[id] == KDefs.B_MARKET and b.state[id] == KBuildings.ST_ACTIVE:
			var slots := int(KDefs.building(KDefs.B_MARKET)["workers"])
			left[id] = MARKET_SALES_PER_DAY * b.workers[id] / slots
	var fuel_base := sim.weather.fuel_rate(day)
	var cold_soon := KDefs.season_of(day) >= KDefs.AUTUMN
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0 or (h + day) & 1 != 0:
			continue
		var m := sim.market_for(h)
		if m < 0 or left[m] <= 0:
			continue
		var adults := pp.h_adults[h]
		var kids := pp.h_children[h]
		var members := adults + kids
		var eat := float(adults) + 0.5 * float(kids)
		var food_target := int(ceil(eat * KPopulation.FOOD_DAYS_TARGET))
		var home := pp.h_home[h]
		var lvl := 0 if home < 0 else int(b.level[home])
		# Fish first up to its share (variety), bread for the rest, then fish again if bread is short.
		var fish_target := int(food_target * 0.4)
		var eat2 := ceili(eat * 2.0)
		left[m] -= _buy(sim, h, KDefs.FISH, fish_target - pp.h_fish[h], left[m], ceili(eat2 * 0.4))
		var bread_want := food_target - pp.h_fish[h] - pp.h_bread[h]
		left[m] -= _buy(sim, h, KDefs.BREAD, bread_want, left[m], eat2)
		var short := food_target - pp.h_fish[h] - pp.h_bread[h]
		if short > 0:
			left[m] -= _buy(sim, h, KDefs.FISH, short, left[m], 0)
		var burn := fuel_base * (0.7 + 0.1 * float(members))
		var logs_target := int(ceil(burn * 8.0)) + (2 if cold_soon else 0)
		left[m] -= _buy(sim, h, KDefs.LOGS, logs_target - pp.h_logs[h], left[m], ceili(burn * 2.0))
		var pot_target := 2 if lvl >= 3 else (1 if pp.h_coins[h] > 12.0 or lvl >= 2 else 0)
		left[m] -= _buy(sim, h, KDefs.POTTERY, pot_target - pp.h_pottery[h], left[m], 1)
		var ale_target := adults * 2 if (lvl >= 3 or pp.h_coins[h] > 25.0) else 0
		left[m] -= _buy(sim, h, KDefs.ALE, ale_target - pp.h_ale[h], left[m], ceili(0.2 * float(adults)))
	sim.market_left = left


## Buy up to `want` units of a good for household h; returns units bought. What the household will use
## before its next trip (`need`, at most `want`) counts as demand whether or not it is met, so a pantry
## being refilled does not read as a shortage.
static func _buy(sim: KSim, h: int, good: int, want: int, market_left: int, need: int) -> int:
	if want <= 0:
		return 0
	var econ := sim.econ
	econ.request(good, float(mini(need, want)))
	var p := sim.price_paid(good)
	var pp := sim.people
	var afford := int(floor(pp.h_coins[h] / maxf(p, 0.01)))
	var n := mini(mini(want, econ.stock[good]), mini(afford, market_left))
	if n <= 0:
		return 0
	econ.take(good, n, KEconomy.L_SOLD)
	var cost := float(n) * p
	pp.h_coins[h] -= cost
	econ.gold_flow(KEconomy.G_SALES, cost)
	match good:
		KDefs.BREAD:
			pp.h_bread[h] += n
		KDefs.FISH:
			pp.h_fish[h] += n
		KDefs.LOGS:
			pp.h_logs[h] += n
		KDefs.POTTERY:
			pp.h_pottery[h] += n
		KDefs.ALE:
			pp.h_ale[h] += n
	return n


## Daily: country folk from the farms around the valley trade at every staffed market (and the green),
## paying dues in proportion to the homes it serves. The one steady income from outside the valley.
static func dues(sim: KSim) -> void:
	if sim.politics.mod_active("market_closed", sim.day):
		return
	var b := sim.buildings
	var total := 0.0
	for id in b.capacity():
		if b.types[id] != KDefs.B_HOUSE or b.state[id] != KBuildings.ST_ACTIVE or b.household[id] < 0:
			continue
		if id >= sim.house_market.size():
			continue
		var m := sim.house_market[id]
		if m >= 0 and b.workers[m] > 0:
			total += MARKET_DUES
		elif sim.house_green[id] == 1:
			total += GREEN_DUES
	if total > 0.0:
		sim.econ.gold_flow(KEconomy.G_DUES, total)


## Daily wages from the treasury to every working member; the poor fund for households without a wage.
static func wages(sim: KSim) -> void:
	var pp := sim.people
	var econ := sim.econ
	var wage := KDefs.WAGE_PER_DAY[sim.politics.wage_level]
	sim.wages_unpaid = econ.gold < -200.0
	var relief := sim.politics.policies.has("relief")
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0:
			continue
		var n := pp.h_workers[h]
		if n > 0 and not sim.wages_unpaid:
			var pay := wage * float(n)
			pp.h_coins[h] += pay
			econ.gold_flow(KEconomy.G_WAGES, -pay)
		elif n == 0 and relief and pp.h_adults[h] > 0 and econ.gold > 0.0:
			pp.h_coins[h] += 1.0
			econ.gold_flow(KEconomy.G_RELIEF, -1.0)


## The tax collector comes at the start and in the middle of each season: the hearth tax by house level
## (at the season's start only) and a share of savings above what the household keeps for bad days. The
## share brings wages that found nothing to buy back to the treasury, which pays for the town's building.
static func hearth_tax(sim: KSim, with_hearth: bool = true) -> void:
	var pp := sim.people
	var factor := KDefs.TAX_FACTOR[sim.politics.tax_level]
	var share := KDefs.TITHE_SHARE[sim.politics.tax_level]
	for h in pp.household_capacity():
		if pp.h_alive[h] == 0 or pp.h_home[h] < 0:
			continue
		var keep := KDefs.TITHE_KEEP_BASE + KDefs.TITHE_KEEP_MEMBER * float(pp.h_members[h])
		var due := KDefs.HOUSE_HEARTH_TAX[sim.buildings.level[pp.h_home[h]]] * factor if with_hearth else 0.0
		due += maxf(0.0, pp.h_coins[h] - keep) * share
		var paid := minf(due, maxf(pp.h_coins[h], 0.0))
		pp.h_coins[h] -= paid
		sim.econ.gold_flow(KEconomy.G_TAXES, paid)
		if paid < due:
			pp.h_low_days[h] += 5


## Caravans from the neighbouring towns, each on its own schedule.
static func caravans(sim: KSim) -> void:
	var tr := sim.trade
	var econ := sim.econ
	var day := sim.day
	var post := sim.trading_post_ready()
	for t in tr.towns.size():
		var town: Dictionary = tr.towns[t]
		if day < int(town["next_day"]):
			continue
		town["next_day"] = day + int(town["interval"])
		if post < 0:
			continue
		var name := String(town["name"])
		var bandits := sim.politics.mod_sum("bandits", day)
		if bandits > 0.0 and sim.rng_social.next_float() < bandits:
			_record(tr, day, t, {}, {}, 0.0, "robbed on the old road")
			sim.log_event("The caravan from %s was robbed on the old road." % name, 1)
			continue
		var mod := sim.politics.mod_sum("trade", day) + sim.politics.mod_sum("treaty", day, -1, t)
		if sim.politics.policies.has("toll"):
			mod -= 0.05
		var cap := KTrade.CARAVAN_UNITS
		var sold := {}
		var bought := {}
		var gold := 0.0
		var factor: PackedFloat32Array = town["factor"]
		for g in KDefs.GOOD_COUNT:
			if tr.orders[g] != KTrade.ORDER_EXPORT or cap <= 0:
				continue
			var q := mini(econ.stock[g] - tr.levels[g], cap)
			if q <= 0:
				continue
			var p := tr.their_buy(t, g, mod)
			econ.take(g, q, KEconomy.L_EXPORTED)
			econ.gold_flow(KEconomy.G_EXPORTS, p * float(q))
			gold += p * float(q)
			cap -= q
			sold[g] = q
			factor[g] = maxf(0.4, factor[g] * (1.0 - 0.0025 * float(q)))
		cap = KTrade.CARAVAN_UNITS
		for g in KDefs.GOOD_COUNT:
			if tr.orders[g] != KTrade.ORDER_IMPORT or cap <= 0:
				continue
			var p := tr.their_sell(t, g, mod)
			var q := mini(mini(tr.levels[g] - econ.stock[g], cap), mini(econ.space_for(g), int(floor(maxf(econ.gold, 0.0) / p))))
			if q <= 0:
				continue
			econ.put(g, q, KEconomy.L_IMPORTED)
			econ.gold_flow(KEconomy.G_IMPORTS, -p * float(q))
			gold -= p * float(q)
			cap -= q
			bought[g] = q
			factor[g] = minf(2.5, factor[g] * (1.0 + 0.0025 * float(q)))
		town["factor"] = factor
		if sim.politics.policies.has("toll"):
			econ.gold_flow(KEconomy.G_TOLLS, KTrade.TOLL_GOLD)
		_record(tr, day, t, sold, bought, gold, "")
		if not sold.is_empty() or not bought.is_empty():
			sim.log_event("Caravan from %s: %s." % [name, _deal_text(sold, bought, gold)], 1)


static func _record(tr: KTrade, day: int, town: int, sold: Dictionary, bought: Dictionary, gold: float, note: String) -> void:
	tr.caravans.append({"day": day, "town": town, "sold": sold, "bought": bought, "gold": gold, "note": note})
	if tr.caravans.size() > 12:
		tr.caravans.remove_at(0)


static func _deal_text(sold: Dictionary, bought: Dictionary, gold: float) -> String:
	var parts: PackedStringArray = []
	for g: int in sold:
		parts.append("sold %d %s" % [int(sold[g]), KDefs.GOOD_NAMES[g].to_lower()])
	for g: int in bought:
		parts.append("bought %d %s" % [int(bought[g]), KDefs.GOOD_NAMES[g].to_lower()])
	return "%s (%+d gold)" % [", ".join(parts), int(round(gold))]
