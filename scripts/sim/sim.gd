class_name KSim
extends RefCounted
## The whole simulation of one valley: state, the day step and every command the player can give.
## The UI, the autoplay and the tests all call the same functions here. Nothing in this class touches
## nodes, input or drawing.

const ST_BIRTHS := 0
const ST_DEATHS := 1
const ST_MARRIAGES := 2
const ST_IMMIGRANTS := 3
const ST_EMIGRANTS := 4
const ST_UPGRADES := 5
const ST_COUNT := 6
const HISTORY_EVERY := 5
const HISTORY_KEYS: PackedStringArray = ["pop", "households", "sat", "gold", "food_days", "unemployed", "bread_price", "support"]
## The reason can_place gives when a site touches no road of the village's network.
const WHY_ROAD := "must touch a road to the village"

var seed_value: int = 0
var day: int = 0
var terrain: KTerrain
var roads := KRoads.new()
var buildings := KBuildings.new()
var people := KPeople.new()
var econ := KEconomy.new()
var weather := KWeather.new()
var politics := KPolitics.new()
var trade := KTrade.new()
var progress := KProgression.new()
var rng_pop := RoninRng.new(1)
var rng_social := RoninRng.new(1)
var green_id: int = -1
var stats_total := PackedInt32Array()
var stats_year := PackedInt32Array()
var stats_last_year := PackedInt32Array()
var history: Dictionary = {}
var events: Array[Dictionary] = []   ## {day, text, kind} newest last; kind 0 people, 1 trade, 2 houses, 3 council, 4 charter, 5 weather

# Derived every day from the state (and after loading); never saved.
var mean_sat: float = 0.0
var hungry: int = 0
var unemployed: int = 0
var employed: int = 0
var vacancies: int = 0
var homeless_households: int = 0
var faction_members := PackedInt32Array([0, 0, 0, 0])
var faction_sat := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var wages_unpaid: bool = false
var market_left := PackedInt32Array()
# Network caches, rebuilt when roads or buildings change.
var house_market := PackedInt32Array()
var house_green := PackedByteArray()
var storage_reach := PackedByteArray()
var _net_dirty := true
var labour_dirty := true
## Per building: 1 when a staffed watch house (or chapel) reaches it. Rebuilt before the households are
## counted whenever buildings or staffing changed, so a house checks its cover in O(1).
var cover_watch := PackedByteArray()
var cover_chapel := PackedByteArray()
var _cover_key := PackedInt32Array()
# Output per building per day, smoothed, for the production overlay (cosmetic, not saved).
var flow := PackedFloat32Array()
var flow_today := PackedFloat32Array()


# --- setup -------------------------------------------------------------------------------------------

## A new game on the valley of `seed`. `w` and `h` set the map size (tests use smaller maps).
func new_game(seed_in: int, w: int = 128, h: int = 88) -> void:
	seed_value = seed_in
	terrain = KValleyGen.generate(seed_in, w, h)
	_setup_common()
	day = 0
	weather.setup(seed_in)
	politics.setup(seed_in)
	trade.setup(seed_in)
	rng_pop = RoninRng.new(seed_in, 0x504F5055)
	rng_social = RoninRng.new(seed_in, 0x534F4349)
	econ.setup()
	var g := terrain.green
	green_id = buildings.add(KDefs.B_GREEN, g.x, g.y, 0, false)
	for i in terrain.old_road:
		roads.set_road(i, 1)
	# A ring of road around the green, where the ground allows.
	for yy in range(g.y - 1, g.y + 4):
		for xx in range(g.x - 1, g.x + 4):
			if not terrain.in_bounds(xx, yy):
				continue
			var i := terrain.idx(xx, yy)
			if buildings.occ[i] < 0 and terrain.water[i] == 0 and roads.road[i] == 0:
				roads.set_road(i, 1)
				terrain.clear_tile(i)
	econ.start_stock(KDefs.BREAD, 480)
	econ.start_stock(KDefs.FISH, 120)
	econ.start_stock(KDefs.FLOUR, 200)
	econ.start_stock(KDefs.GRAIN, 500)
	econ.start_stock(KDefs.LOGS, 180)
	econ.start_stock(KDefs.PLANKS, 80)
	econ.start_stock(KDefs.STONE, 60)
	econ.gold = 700.0
	refresh_network()
	for k in 6:
		KPopulation.arrive_family(self)
	stats_total.fill(0)
	stats_year.fill(0)
	events.clear()
	log_event("The founders camp on the green of %s." % terrain.name, 0)
	refresh_stats()
	_sample_history()


func _setup_common() -> void:
	roads = KRoads.new()
	roads.setup(terrain.w, terrain.h)
	buildings = KBuildings.new()
	buildings.setup(terrain.w, terrain.h)
	people = KPeople.new()
	econ = KEconomy.new()
	weather = KWeather.new()
	politics = KPolitics.new()
	trade = KTrade.new()
	progress = KProgression.new()
	stats_total = PackedInt32Array()
	stats_total.resize(ST_COUNT)
	stats_year = PackedInt32Array()
	stats_year.resize(ST_COUNT)
	stats_last_year = PackedInt32Array()
	stats_last_year.resize(ST_COUNT)
	history = {}
	for k in HISTORY_KEYS:
		history[k] = PackedFloat32Array()
	_net_dirty = true
	labour_dirty = true


# --- the day -----------------------------------------------------------------------------------------

func game_over() -> bool:
	return progress.outcome != KProgression.OUTCOME_NONE and not progress.continued


## Advance one day. Returns false when the game has ended (and the player has not chosen to continue).
func step_day() -> bool:
	if game_over():
		return false
	day += 1
	weather.step(day)
	if KDefs.day_in_season(day) == 0:
		econ.end_season()
		KMarket.hearth_tax(self)
		if day % KDefs.DAYS_PER_YEAR == 0:
			stats_last_year = stats_year.duplicate()
			stats_year.fill(0)
		_weather_news()
	elif KDefs.day_in_season(day) == KDefs.DAYS_PER_SEASON / 2:
		KMarket.hearth_tax(self, false)
	if day == weather.flood_start:
		log_event("The river breaks its banks.", 5)
	elif day == weather.drought_start:
		log_event("A drought settles on the valley.", 5)
	if _net_dirty:
		refresh_network()
	_begin_flow_day()
	refresh_cover()
	KProduction.step(self)
	KMarket.shop(self)
	KMarket.dues(self)
	KPopulation.step(self)
	KMarket.wages(self)
	if day % 10 == 3:
		KPopulation.marriages(self)
	if day % 10 == 7:
		KPopulation.elders_move(self)
	KPopulation.migration(self)
	KHousing.assign_homes(self)
	KHousing.upgrades(self)
	# Jobs are filled every fifth day, and the next day whenever buildings, roads, homes or workers change.
	if labour_dirty or day % 5 == 0:
		KLabour.assign(self)
		labour_dirty = false
	econ.update_prices()
	KMarket.caravans(self)
	trade.relax()
	terrain.regrow(day)
	refresh_stats()
	_politics_step()
	progress.step(self)
	if progress.outcome != KProgression.OUTCOME_NONE and progress.outcome_day == day:
		log_event("The end: %s." % KProgression.OUTCOME_TEXT[progress.outcome], 4)
	_end_flow_day()
	if day % HISTORY_EVERY == 0:
		_sample_history()
	return true


func _weather_news() -> void:
	var season := KDefs.season_of(day)
	if season == KDefs.WINTER and weather.harsh_winter:
		log_event("A hard winter begins: households burn more logs.", 5)
	else:
		log_event("%s begins." % KDefs.SEASON_NAMES[season], 5)


func _politics_step() -> void:
	var pol := politics
	for label in pol.expire(day):
		if label == "Chapel promised" and buildings.count_type(KDefs.B_CHAPEL, true) == 0:
			pol.approval[KDefs.F_COMMONS] -= 15.0
			log_event("The promised chapel was never begun; the Commons remember.", 3)
		else:
			log_event("%s has ended." % label, 3)
	econ.price_cap.fill(0.0)
	for m in pol.modifiers:
		if m["kind"] == "price_cap" and int(m["until"]) > day:
			econ.price_cap[int(m["good"])] = float(m["value"])
	var tax_off: float = [6.0, 0.0, -10.0][pol.tax_level]
	var wage_off: float = [-10.0, 0.0, 6.0][pol.wage_level]
	for f in KDefs.FACTION_COUNT:
		var target := mean_sat
		if f < KDefs.F_COMMONS:
			target = faction_sat[f] if faction_members[f] > 0 else 55.0
			target += wage_off
		target += tax_off
		if f == KDefs.F_MERCHANTS and pol.policies.has("toll"):
			target -= 6.0
		if f == KDefs.F_COMMONS and pol.policies.has("relief"):
			target += 5.0
		if wages_unpaid:
			target -= 15.0
		pol.approval[f] = clampf(pol.approval[f] + (target - pol.approval[f]) * 0.03, 0.0, 100.0)
	var support := pol.support()
	if mean_sat < 38.0 or support < 30.0:
		pol.unrest += maxf(0.0, 38.0 - mean_sat) * 0.08 + maxf(0.0, 30.0 - support) * 0.06
	else:
		pol.unrest -= 0.6
	pol.unrest = clampf(pol.unrest, 0.0, 100.0)
	for f in 3:
		if pol.approval[f] < 22.0 and day >= pol.strike_cooldown[f] and faction_members[f] >= 3:
			pol.strike_until[f] = day + 10
			pol.strike_cooldown[f] = day + 70
			log_event("The %s strike for ten days." % KDefs.FACTION_NAMES[f], 3)
	pol.update_seats(faction_members, people.population)
	var card := pol.maybe_offer(self)
	if not card.is_empty():
		log_event("The council is called: %s." % String(card["title"]), 3)


# --- derived state -----------------------------------------------------------------------------------

func refresh_stats() -> void:
	var pp := people
	var total := 0.0
	var n := 0
	hungry = 0
	unemployed = 0
	employed = 0
	faction_members = PackedInt32Array([0, 0, 0, 0])
	var fsum := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for i in pp.person_capacity():
		if pp.p_alive[i] == 0:
			continue
		n += 1
		total += pp.p_sat[i]
		if pp.p_fed[i] < 0.4:
			hungry += 1
		var job := pp.p_job[i]
		if job >= 0:
			employed += 1
			var f := int(KDefs.building(buildings.types[job])["faction"]) if buildings.state[job] == KBuildings.ST_ACTIVE else KDefs.F_CRAFTS
			faction_members[f] += 1
			fsum[f] += pp.p_sat[i]
		else:
			var years := (day - pp.p_birth[i]) / KDefs.DAYS_PER_YEAR
			if years >= KDefs.WORK_MIN_YEARS and years <= KDefs.WORK_MAX_YEARS:
				unemployed += 1
	mean_sat = total / float(n) if n > 0 else 0.0
	for f in KDefs.FACTION_COUNT:
		faction_sat[f] = fsum[f] / float(faction_members[f]) if faction_members[f] > 0 else 0.0
	homeless_households = 0
	for h in pp.household_capacity():
		if pp.h_alive[h] == 1 and pp.h_home[h] < 0:
			homeless_households += 1
	vacancies = 0
	for id in buildings.capacity():
		if buildings.types[id] >= 0 and buildings.access[id] >= 0:
			vacancies += maxi(0, buildings.job_slots(id) - buildings.workers[id])


## Rebuild access tiles, storage capacity and reach, and market reach after roads or buildings change.
func refresh_network() -> void:
	var b := buildings
	var bc := b.capacity()
	# The green's road network is the village's; a building on a road cut off from it has no access.
	if green_id >= 0 and b.alive(green_id):
		var gr := b.rect(green_id)
		b.access[green_id] = roads.access_tile(gr.position.x, gr.position.y, gr.size.x, gr.size.y)
	var town := town_component()
	for id in bc:
		if b.types[id] < 0:
			b.access[id] = -1
			continue
		if id == green_id:
			continue
		var r := b.rect(id)
		b.access[id] = roads.access_tile(r.position.x, r.position.y, r.size.x, r.size.y, town) if town > 0 else -1
	econ.cap = storage_capacity()
	# Storage reach per class.
	var src0 := PackedInt32Array()
	var src1 := PackedInt32Array()
	for id in bc:
		if b.types[id] < 0 or b.state[id] != KBuildings.ST_ACTIVE or b.access[id] < 0:
			continue
		var st: Array = KDefs.building(b.types[id])["store"]
		if int(st[0]) > 0:
			src0.append(b.access[id])
		if int(st[1]) > 0:
			src1.append(b.access[id])
	var reach0 := roads.distance_field(src0, KDefs.STORAGE_REACH)
	var reach1 := roads.distance_field(src1, KDefs.STORAGE_REACH)
	storage_reach = PackedByteArray()
	storage_reach.resize(bc)
	for id in bc:
		if b.types[id] < 0 or b.access[id] < 0:
			continue
		var out: Dictionary = KDefs.building(b.types[id])["out"]
		var ok := true
		for g: int in out:
			var field: PackedInt32Array = reach0 if KDefs.GOOD_CLASS[g] == 0 else reach1
			if field[b.access[id]] < 0:
				ok = false
		storage_reach[id] = 1 if ok else 0
	# Market reach per house: the nearest market, and whether the green is in reach.
	house_market = PackedInt32Array()
	house_market.resize(bc)
	house_market.fill(-1)
	house_green = PackedByteArray()
	house_green.resize(bc)
	var best := PackedInt32Array()
	best.resize(bc)
	best.fill(1 << 30)
	for m in bc:
		var mt := b.types[m]
		if (mt != KDefs.B_MARKET and mt != KDefs.B_GREEN) or b.state[m] != KBuildings.ST_ACTIVE or b.access[m] < 0:
			continue
		var reach := int(KDefs.building(mt)["reach"])
		var field := roads.distance_field(PackedInt32Array([b.access[m]]), reach)
		for id in bc:
			if b.types[id] != KDefs.B_HOUSE or b.access[id] < 0:
				continue
			var dd := field[b.access[id]]
			if dd < 0:
				continue
			if mt == KDefs.B_GREEN:
				house_green[id] = 1
			elif dd < best[id]:
				best[id] = dd
				house_market[id] = m
	_net_dirty = false


## The road component the village green opens onto (0 when the green has no road).
func town_component() -> int:
	if green_id < 0 or not buildings.alive(green_id):
		return 0
	var gr := buildings.rect(green_id)
	var a := roads.access_tile(gr.position.x, gr.position.y, gr.size.x, gr.size.y)
	return roads.component(a) if a >= 0 else 0


func mark_network_dirty() -> void:
	_net_dirty = true
	labour_dirty = true


func storage_capacity() -> PackedInt32Array:
	var c := PackedInt32Array([0, 0])
	var b := buildings
	for id in b.capacity():
		if b.types[id] < 0 or b.state[id] != KBuildings.ST_ACTIVE:
			continue
		var st: Array = KDefs.building(b.types[id])["store"]
		c[0] += int(st[0])
		c[1] += int(st[1])
	return c


func storage_ok(id: int) -> bool:
	return id < storage_reach.size() and storage_reach[id] == 1


## The market a household shops at today: its house's market if staffed, else the green if in reach.
func market_for(h: int) -> int:
	var home := people.h_home[h]
	if home < 0:
		return green_id
	if home >= house_market.size():
		return -1
	var m := house_market[home]
	if m >= 0 and buildings.types[m] == KDefs.B_MARKET and buildings.workers[m] > 0:
		return m
	if house_green[home] == 1:
		return green_id
	return -1


func price_paid(good: int) -> float:
	var p := econ.price[good]
	if (good == KDefs.PLANKS or good == KDefs.POTTERY) and politics.mod_active("monopoly", day):
		p *= 1.0 + politics.mod_sum("monopoly", day)
	return p


## Mark every house within reach of a staffed watch house or chapel.
func refresh_cover() -> void:
	var b := buildings
	var bc := b.capacity()
	var sources := PackedInt32Array()
	for w in bc:
		var t := b.types[w]
		if (t == KDefs.B_WATCH or t == KDefs.B_CHAPEL) and b.state[w] == KBuildings.ST_ACTIVE and b.workers[w] > 0:
			sources.append(w)
	# Coverage changes only when buildings change or a watch house or chapel gains or loses its staff.
	var key := PackedInt32Array([b.revision, bc])
	key.append_array(sources)
	if key == _cover_key and cover_watch.size() == bc:
		return
	_cover_key = key
	cover_watch = PackedByteArray()
	cover_watch.resize(bc)
	cover_chapel = PackedByteArray()
	cover_chapel.resize(bc)
	if sources.is_empty():
		return
	var sc := PackedVector2Array()
	var r2 := PackedFloat64Array()
	for w in sources:
		sc.append(b.center(w))
		var r := float(KDefs.building(b.types[w])["reach"])
		r2.append(r * r)
	for id in bc:
		if b.types[id] != KDefs.B_HOUSE:
			continue
		var c := b.center(id)
		for k in sources.size():
			if c.distance_squared_to(sc[k]) <= r2[k]:
				if b.types[sources[k]] == KDefs.B_WATCH:
					cover_watch[id] = 1
				else:
					cover_chapel[id] = 1


func watch_covers(house: int) -> bool:
	return house >= 0 and house < cover_watch.size() and cover_watch[house] == 1


func chapel_covers(house: int) -> bool:
	return house >= 0 and house < cover_chapel.size() and cover_chapel[house] == 1


## Safety 0..1 for a home: a watch house in reach, or what a small village gives by itself.
func safety_at(home: int) -> float:
	if home < 0:
		return 0.5
	if watch_covers(home):
		return 1.0
	var pop := float(people.population)
	return clampf(0.85 - maxf(0.0, pop - 120.0) / 480.0 * 0.5, 0.35, 0.85)


## Satisfaction points from policy and council modifiers, the same for everyone.
func town_sat_modifier() -> float:
	var m: float = [4.0, 0.0, -8.0][politics.tax_level] + [-6.0, 0.0, 5.0][politics.wage_level]
	m += politics.mod_sum("sat", day)
	if wages_unpaid:
		m -= 10.0
	return m


func field_fertility(id: int) -> float:
	return terrain.rect_mean(terrain.fertility, buildings.bx[id], buildings.by[id], 3, 3)


func fish_richness(id: int) -> float:
	var r := buildings.rect(id)
	var s := 0.0
	var n := 0
	for yy in range(maxi(0, r.position.y - 1), mini(terrain.h, r.end.y + 1)):
		for xx in range(maxi(0, r.position.x - 1), mini(terrain.w, r.end.x + 1)):
			var i := terrain.idx(xx, yy)
			if terrain.water[i] != 0:
				s += terrain.fish[i]
				n += 1
	return clampf(s / float(n), 0.2, 1.2) if n > 0 else 0.0


func in_flood_zone(id: int) -> bool:
	var r := buildings.rect(id)
	for yy in range(r.position.y, r.end.y):
		for xx in range(r.position.x, r.end.x):
			if terrain.flood_zone[terrain.idx(xx, yy)] == 1:
				return true
	return false


## An active, staffed trading post joined by road to the old road's map-edge tile, or -1.
func trading_post_ready() -> int:
	if terrain.entry.x < 0:
		return -1
	var entry := terrain.idx(terrain.entry.x, terrain.entry.y)
	if roads.road[entry] == 0:
		return -1
	var ec := roads.component(entry)
	for id in buildings.capacity():
		if buildings.types[id] == KDefs.B_TRADING_POST and buildings.state[id] == KBuildings.ST_ACTIVE \
				and buildings.workers[id] > 0 and buildings.access[id] >= 0 and roads.component(buildings.access[id]) == ec:
			return id
	return -1


func first_free_house() -> int:
	var b := buildings
	for id in b.capacity():
		if b.types[id] == KDefs.B_HOUSE and b.state[id] == KBuildings.ST_ACTIVE and b.household[id] < 0:
			return id
	return -1


func free_houses() -> int:
	var c := 0
	var b := buildings
	for id in b.capacity():
		if b.types[id] == KDefs.B_HOUSE and b.state[id] == KBuildings.ST_ACTIVE and b.household[id] < 0:
			c += 1
	return c


func houses_at_least(lvl: int) -> int:
	var c := 0
	var b := buildings
	for id in b.capacity():
		if b.types[id] == KDefs.B_HOUSE and b.state[id] == KBuildings.ST_ACTIVE and int(b.level[id]) >= lvl:
			c += 1
	return c


func household_has_room(h: int) -> bool:
	var home := people.h_home[h]
	if home < 0:
		return people.h_members[h] < 4
	return people.h_members[h] < KDefs.HOUSE_CAPACITY[buildings.level[home]]


func guild_members(f: int) -> int:
	return faction_members[f]


## Days the bread and fish in store would feed everyone.
func food_days() -> float:
	var eat := maxf(1.0, float(people.population) * 0.85)
	return float(econ.stock[KDefs.BREAD] + econ.stock[KDefs.FISH]) / eat


## Days all food in store would feed everyone once milled and baked (a unit of grain or flour makes two
## loaves).
func store_days() -> float:
	var eat := maxf(1.0, float(people.population) * 0.85)
	var units := econ.stock[KDefs.BREAD] + econ.stock[KDefs.FISH] + 2 * (econ.stock[KDefs.FLOUR] + econ.stock[KDefs.GRAIN])
	return float(units) / eat


# --- people and households ---------------------------------------------------------------------------

func set_home(h: int, house: int) -> void:
	var old := people.h_home[h]
	if old >= 0 and buildings.household[old] == h:
		buildings.household[old] = -1
	people.h_home[h] = house
	if house >= 0:
		buildings.household[house] = h
	labour_dirty = true


## Move a person to another household (keeps the job). Dissolves the old household if it empties.
func move_person(p: int, to_h: int) -> void:
	var from_h := people.p_house[p]
	if from_h == to_h:
		return
	people.p_house[p] = to_h
	people.h_members[to_h] += 1
	people.h_members[from_h] -= 1
	if people.h_members[from_h] <= 0:
		dissolve_household(from_h)


## A household with no members left: pantry and coins go back to the town, the house is freed.
func dissolve_household(h: int) -> void:
	var pp := people
	if pp.h_alive[h] == 0:
		return
	var goods := {KDefs.BREAD: pp.h_bread[h], KDefs.FISH: pp.h_fish[h], KDefs.LOGS: pp.h_logs[h],
		KDefs.POTTERY: pp.h_pottery[h], KDefs.ALE: pp.h_ale[h]}
	for g: int in goods:
		var n: int = goods[g]
		if n > 0:
			econ.put(g, n, KEconomy.L_RETURNED)
	pp.h_bread[h] = 0
	pp.h_fish[h] = 0
	pp.h_logs[h] = 0
	pp.h_pottery[h] = 0
	pp.h_ale[h] = 0
	if pp.h_coins[h] > 0.0:
		econ.gold_flow(KEconomy.G_INHERIT, pp.h_coins[h])
	pp.h_coins[h] = 0.0
	set_home(h, -1)
	pp.remove_household(h)


func kill_person(p: int) -> void:
	var pp := people
	var h := pp.p_house[p]
	var job := pp.p_job[p]
	if job >= 0 and buildings.alive(job):
		buildings.workers[job] = maxi(0, buildings.workers[job] - 1)
		labour_dirty = true
	pp.remove_person(p)
	pp.h_members[h] -= 1
	if pp.h_members[h] <= 0:
		dissolve_household(h)


## A whole household leaves the valley with its pantry and coins.
func household_leaves(h: int, why: String) -> void:
	var pp := people
	var n := 0
	for p in pp.members_of(h):
		var job := pp.p_job[p]
		if job >= 0 and buildings.alive(job):
			buildings.workers[job] = maxi(0, buildings.workers[job] - 1)
		pp.remove_person(p)
		n += 1
	econ.household_row(KDefs.BREAD, pp.h_bread[h], KEconomy.L_EMIGRATED)
	econ.household_row(KDefs.FISH, pp.h_fish[h], KEconomy.L_EMIGRATED)
	econ.household_row(KDefs.LOGS, pp.h_logs[h], KEconomy.L_EMIGRATED)
	econ.household_row(KDefs.POTTERY, pp.h_pottery[h], KEconomy.L_EMIGRATED)
	econ.household_row(KDefs.ALE, pp.h_ale[h], KEconomy.L_EMIGRATED)
	pp.h_bread[h] = 0
	pp.h_fish[h] = 0
	pp.h_logs[h] = 0
	pp.h_pottery[h] = 0
	pp.h_ale[h] = 0
	set_home(h, -1)
	pp.remove_household(h)
	labour_dirty = true
	stats_add(ST_EMIGRANTS, n)
	log_event("A family of %d %s." % [n, why], 0)


# --- building and roads (player commands) -------------------------------------------------------------

## Why a building cannot go here, or "" when it can.
func can_place(type: int, x: int, y: int) -> String:
	if type <= KDefs.B_GREEN or type >= KDefs.BUILDING_COUNT:
		return "unknown building"
	var d := KDefs.building(type)
	if int(d["tier"]) > progress.tier:
		return "needs the %s charter" % KDefs.TIER_NAMES[int(d["tier"])].to_lower()
	var bw := int(d["w"])
	var bh := int(d["h"])
	if x < 0 or y < 0 or x + bw > terrain.w or y + bh > terrain.h:
		return "outside the valley"
	var steep_ok := type == KDefs.B_QUARRY
	for yy in range(y, y + bh):
		for xx in range(x, x + bw):
			var i := terrain.idx(xx, yy)
			if buildings.occ[i] >= 0:
				return "something stands here"
			if roads.road[i] != 0:
				return "a road runs here"
			if terrain.water[i] != 0:
				return "water"
			if not terrain.is_buildable(i, steep_ok):
				return "too steep"
	match int(d["rule"]):
		KDefs.RULE_WATER:
			if not terrain.touches_water(x, y, bw, bh):
				return "must touch the river"
		KDefs.RULE_STONE:
			if terrain.rect_mean(terrain.stone, x, y, bw, bh, 1) < 0.22:
				return "no stone here"
		KDefs.RULE_CLAY:
			if terrain.rect_mean(terrain.clay, x, y, bw, bh, 1) < 0.12:
				return "no clay here"
		KDefs.RULE_FOREST:
			if terrain.trees_near(x + bw / 2, y + bh / 2, int(d["reach"])) < 30:
				return "too few trees near"
	var town := town_component()
	if town <= 0 or roads.access_tile(x, y, bw, bh, town) < 0:
		return WHY_ROAD
	if not econ.has_all(d["cost"]):
		return "not enough materials"
	if econ.gold < float(d["gold"]):
		return "not enough gold"
	return ""


## Place a building site; returns its id or -1.
func place(type: int, x: int, y: int) -> int:
	if can_place(type, x, y) != "":
		return -1
	var d := KDefs.building(type)
	econ.spend(d["cost"], KEconomy.L_BUILT)
	econ.gold_flow(KEconomy.G_BUILD, -float(d["gold"]))
	var id := buildings.add(type, x, y, day, true)
	for yy in range(y, y + int(d["h"])):
		for xx in range(x, x + int(d["w"])):
			terrain.clear_tile(terrain.idx(xx, yy))
	_grow_building_arrays()
	mark_network_dirty()
	return id


func _grow_building_arrays() -> void:
	var bc := buildings.capacity()
	if flow.size() < bc:
		flow.resize(bc)
		flow_today.resize(bc)


func finish_construction(id: int) -> void:
	var b := buildings
	b.state[id] = KBuildings.ST_ACTIVE
	b.build_left[id] = 0.0
	b.workers[id] = 0
	b.revision += 1
	for p in people.person_capacity():
		if people.p_alive[p] == 1 and people.p_job[p] == id:
			people.p_job[p] = -1
			people.p_commute[p] = 0
	mark_network_dirty()
	if b.types[id] != KDefs.B_HOUSE:
		log_event("The %s is finished." % String(KDefs.building(b.types[id])["name"]).to_lower(), 2)


func can_road(x: int, y: int) -> String:
	if not terrain.in_bounds(x, y):
		return "outside the valley"
	var i := terrain.idx(x, y)
	if roads.road[i] != 0:
		return "already a road"
	if buildings.occ[i] >= 0:
		return "something stands here"
	if terrain.water[i] != 0:
		if econ.stock[KDefs.PLANKS] < KDefs.BRIDGE_PLANKS or econ.gold < KDefs.BRIDGE_GOLD:
			return "a bridge needs %d planks and %d gold" % [KDefs.BRIDGE_PLANKS, KDefs.BRIDGE_GOLD]
	elif econ.gold < KDefs.ROAD_GOLD:
		return "not enough gold"
	return ""


func build_road(x: int, y: int) -> bool:
	if can_road(x, y) != "":
		return false
	var i := terrain.idx(x, y)
	if terrain.water[i] != 0:
		econ.spend({KDefs.PLANKS: KDefs.BRIDGE_PLANKS}, KEconomy.L_BUILT)
		econ.gold_flow(KEconomy.G_BUILD, -KDefs.BRIDGE_GOLD)
		roads.set_road(i, 2)
	else:
		econ.gold_flow(KEconomy.G_BUILD, -KDefs.ROAD_GOLD)
		roads.set_road(i, 1)
		terrain.clear_tile(i)
	mark_network_dirty()
	return true


## The tiles of an L-shaped road from a to b: along x first, then along y.
static func line_tiles(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x := a.x
	var sx := 1 if b.x >= a.x else -1
	while true:
		out.append(Vector2i(x, a.y))
		if x == b.x:
			break
		x += sx
	var yy := a.y
	var sy := 1 if b.y >= a.y else -1
	while yy != b.y:
		yy += sy
		out.append(Vector2i(b.x, yy))
	return out


## Build every buildable tile of an L-shaped road; returns tiles built.
func road_line(a: Vector2i, b: Vector2i) -> int:
	var n := 0
	for p in line_tiles(a, b):
		if build_road(p.x, p.y):
			n += 1
	return n


## Remove the road or building at a tile (the green and the old road's edge tile stay). Returns true if done.
func demolish(x: int, y: int) -> bool:
	if not terrain.in_bounds(x, y):
		return false
	var i := terrain.idx(x, y)
	var id := buildings.occ[i]
	if id >= 0:
		if id == green_id:
			return false
		if buildings.types[id] == KDefs.B_HOUSE and buildings.household[id] >= 0:
			set_home(buildings.household[id], -1)
		for p in people.person_capacity():
			if people.p_alive[p] == 1 and people.p_job[p] == id:
				people.p_job[p] = -1
				people.p_commute[p] = 0
		buildings.remove(id)
		mark_network_dirty()
		return true
	if roads.road[i] != 0:
		if terrain.entry.x == x and terrain.entry.y == y:
			return false
		roads.set_road(i, 0)
		mark_network_dirty()
		return true
	return false


# --- policy, trade, council, charters --------------------------------------------------------------------

func set_tax(level: int) -> void:
	politics.tax_level = clampi(level, 0, 2)


func set_wage(level: int) -> void:
	politics.wage_level = clampi(level, 0, 2)


## The stock at which workshops making `good` stop (0 = no limit).
func set_limit(good: int, n: int) -> void:
	if good >= 0 and good < KDefs.GOOD_COUNT:
		econ.limit[good] = clampi(n, 0, KDefs.LIMIT_MAX)


func set_trade_order(good: int, mode: int, level: int) -> void:
	if good >= 0 and good < KDefs.GOOD_COUNT:
		trade.set_order(good, mode, level)


## Decide the pending council card. Returns false when there is none or the option is invalid.
func decide(option: int) -> bool:
	if not politics.has_pending():
		return false
	var card := politics.pending
	var opts: Array = card["options"]
	if option < 0 or option >= opts.size():
		return false
	apply_effects(opts[option]["effects"])
	politics.history.append({"day": day, "title": String(card["title"]), "choice": String(opts[option]["label"])})
	if politics.history.size() > 30:
		politics.history.remove_at(0)
	log_event("Council: %s - %s." % [String(card["title"]), String(opts[option]["label"]).to_lower()], 3)
	politics.pending = {}
	return true


func apply_effects(eff: Dictionary) -> void:
	if eff.has("gold"):
		econ.gold_flow(KEconomy.G_EVENTS, float(eff["gold"]))
	if eff.has("goods"):
		var gd: Dictionary = eff["goods"]
		for g: int in gd:
			var n := int(gd[g])
			if n < 0:
				econ.take(g, -n, KEconomy.L_LOST)
	if eff.has("approval"):
		var ad: Dictionary = eff["approval"]
		for f: int in ad:
			politics.approval[f] = clampf(politics.approval[f] + float(ad[f]), 0.0, 100.0)
	if eff.has("unrest"):
		politics.unrest = clampf(politics.unrest + float(eff["unrest"]), 0.0, 100.0)
	if eff.has("wage"):
		politics.wage_level = clampi(politics.wage_level + int(eff["wage"]), 0, 2)
	if eff.has("policy"):
		var pd: Dictionary = eff["policy"]
		for k: String in pd:
			politics.policies[k] = int(pd[k])
	if eff.has("mod"):
		var md: Dictionary = eff["mod"]
		politics.add_modifier(String(md["kind"]), float(md["value"]), day + int(md["days"]), String(md.get("label", "")),
			int(md.get("good", -1)), int(md.get("town", -1)))
	if eff.has("families"):
		for k in int(eff["families"]):
			KPopulation.arrive_family(self)


func claim_charter() -> bool:
	if not progress.claim(self):
		return false
	if progress.tier == 1:
		log_event("The duke grants %s a town charter. New buildings and townhouses are open." % terrain.name, 4)
	else:
		log_event("%s is a city. The charter is granted with prosperity." % terrain.name, 4)
	return true


# --- bookkeeping -------------------------------------------------------------------------------------

func stats_add(kind: int, n: int) -> void:
	stats_total[kind] += n
	stats_year[kind] += n


func log_event(text: String, kind: int) -> void:
	events.append({"day": day, "text": text, "kind": kind})
	if events.size() > 80:
		events.remove_at(0)


func note_output(id: int, _good: int, n: int) -> void:
	if id < flow_today.size():
		flow_today[id] += float(n)


func _begin_flow_day() -> void:
	_grow_building_arrays()
	flow_today.fill(0.0)


func _end_flow_day() -> void:
	for id in flow.size():
		flow[id] = flow[id] * 0.93 + flow_today[id] * 0.07


func _sample_history() -> void:
	var vals := [float(people.population), float(people.households), mean_sat, econ.gold, food_days(),
		float(unemployed), econ.price[KDefs.BREAD], politics.support()]
	for k in HISTORY_KEYS.size():
		var arr: PackedFloat32Array = history[HISTORY_KEYS[k]]
		arr.append(float(vals[k]))
		history[HISTORY_KEYS[k]] = arr


## A hash of the whole saved state (KSaveIO's bytes): equal hashes mean identical games.
func state_hash() -> String:
	var bytes := KSaveIO.to_bytes(self)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()
