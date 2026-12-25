class_name KAutoplay
extends RefCounted
## A scripted player. It only uses KSim's public commands (place, build_road, road_line, decide,
## set_trade_order, claim_charter), the same ones the UI calls, so a test driven by it exercises the
## real rules. It lays a street grid around the green, houses the families, builds the food, fuel and
## building chains, trades, answers the council by a fixed rule and claims charters when it can.

const DX: PackedInt32Array = [1, -1, 0, 0]
const DY: PackedInt32Array = [0, 0, 1, -1]

var streets_radius: int = 0
var actions: int = 0
var log_lines: PackedStringArray = []
var verbose: bool = false
## When false a pending council card is left for someone else (the capture tour shows it on screen).
var decide_council: bool = true
## Decisions taken: {day, title, option}.
var decisions: Array[Dictionary] = []
## Building type -> day before which no new site search is made (after a failed search).
var _cooldown: Dictionary = {}
## Road distance from the green, refreshed for each site search (keeps the town within walking reach).
var _gfield := PackedInt32Array()
## Farthest road distance from the green at which the autoplay builds.
const MAX_ROAD_FROM_GREEN := 70
## Workplaces bound to a resource (clay, stone, fish, timber) may stand a little farther out.
const MAX_ROAD_FROM_GREEN_RESOURCE := 95
var _max_rd := MAX_ROAD_FROM_GREEN


func step(sim: KSim) -> void:
	if sim.game_over():
		return
	if sim.politics.has_pending() and decide_council:
		_decide(sim)
	if sim.day % 3 != 0:
		return
	if sim.progress.can_claim(sim):
		sim.claim_charter()
		_say(sim, "claimed a charter")
	_expand_streets(sim)
	_build(sim)
	if sim.day % 15 == 0:
		_trade(sim)
	if KDefs.day_in_season(sim.day) == 0:
		_purse(sim)


func _say(sim: KSim, text: String) -> void:
	actions += 1
	if verbose:
		print("[autoplay day %d] %s" % [sim.day, text])
	log_lines.append("day %d: %s" % [sim.day, text])


# --- purse ---

## Once a season: a full treasury beside poor households lightens the hearth tax and raises wages, so the
## money goes back to the people who buy the town's bread; a thin treasury puts both back to fair.
func _purse(sim: KSim) -> void:
	var pp := sim.people
	var coins := 0.0
	var n := 0
	for h in pp.household_capacity():
		if pp.h_alive[h] == 1:
			coins += pp.h_coins[h]
			n += 1
	var per_home := coins / float(maxi(n, 1))
	var reserve := 1500.0 + 6.0 * float(pp.population)
	var tax := sim.politics.tax_level
	var wage := sim.politics.wage_level
	if sim.econ.gold > reserve and per_home < 25.0:
		tax = 0
		wage = 2
	elif sim.econ.gold < 500.0:
		tax = 1
		wage = 1
	if tax != sim.politics.tax_level or wage != sim.politics.wage_level:
		sim.set_tax(tax)
		sim.set_wage(wage)
		_say(sim, "purse: tax %s, wages %s" % [KDefs.TAX_NAMES[tax], KDefs.WAGE_NAMES[wage]])


# --- council ---

func _decide(sim: KSim) -> void:
	var card := sim.politics.pending
	var opts: Array = card["options"]
	var pick := 0
	var eff: Dictionary = opts[0]["effects"]
	var cost := -float(eff.get("gold", 0.0))
	if cost > sim.econ.gold * 0.35:
		pick = 1
	if eff.has("goods"):
		var gd: Dictionary = eff["goods"]
		for g: int in gd:
			if sim.econ.stock[g] + int(gd[g]) < 0:
				pick = 1
	match String(card["id"]):
		"duke_tax":
			pick = 0 if sim.econ.gold > 150.0 else 1
		"wage_demand":
			pick = 0 if sim.econ.gold > 400.0 else 1
		"fever":
			pick = 0
		"bandits":
			pick = 0 if sim.econ.gold > 200.0 else 1
		"monopoly":
			pick = 1
	pick = mini(pick, opts.size() - 1)
	decisions.append({"day": sim.day, "title": String(card["title"]), "option": pick})
	sim.decide(pick)
	_say(sim, "council: %s -> %s" % [String(card["title"]), String(opts[pick]["label"])])


# --- streets ---

## Streets every 5 rows and every 9 columns around the green, out to a radius that grows with the town.
func _expand_streets(sim: KSim) -> void:
	var want := clampi(8 + sim.people.population / 12, 8, 36)
	if want <= streets_radius or sim.econ.gold < 40.0:
		return
	var g := sim.terrain.green
	var cx := g.x + 1
	var cy := g.y + 1
	var r := mini(want, streets_radius + 4)
	for k in range(-10, 11):
		var y := cy + 2 + 5 * k
		if absi(y - cy) > r:
			continue
		for x in range(cx - r, cx + r + 1):
			_try_road(sim, x, y)
	for k in range(-6, 7):
		var x := cx + 2 + 9 * k
		if absi(x - cx) > r:
			continue
		for y in range(cy - r, cy + r + 1):
			_try_road(sim, x, y)
	streets_radius = r


func _try_road(sim: KSim, x: int, y: int) -> void:
	if not sim.terrain.in_bounds(x, y):
		return
	var i := sim.terrain.idx(x, y)
	if sim.terrain.water[i] != 0 or sim.terrain.slope[i] > 0.3 or sim.econ.gold < 30.0:
		return
	if sim.can_road(x, y) == "":
		sim.build_road(x, y)


## Build a road from the nearest existing road to a tile next to the rectangle; true when joined.
func _connect(sim: KSim, rect: Rect2i) -> bool:
	var t := sim.terrain
	var start := PackedInt32Array()
	for yy in range(rect.position.y - 1, rect.end.y + 1):
		for xx in range(rect.position.x - 1, rect.end.x + 1):
			if not t.in_bounds(xx, yy) or Rect2i(rect).has_point(Vector2i(xx, yy)):
				continue
			if (xx < rect.position.x or xx >= rect.end.x) and (yy < rect.position.y or yy >= rect.end.y):
				continue
			start.append(t.idx(xx, yy))
	var town := sim.town_component()
	if town <= 0:
		return false
	var prev := {}
	var queue := PackedInt32Array()
	for s in start:
		if sim.buildings.occ[s] >= 0 or t.water[s] != 0:
			continue
		if sim.roads.road[s] != 0 and sim.roads.component(s) == town:
			return true
		prev[s] = -1
		queue.append(s)
	var head := 0
	var found := -1
	while head < queue.size() and found < 0 and head < 12000:
		var i := queue[head]
		head += 1
		var x := i % t.w
		var y := i / t.w
		for k in 4:
			var nx: int = x + DX[k]
			var ny: int = y + DY[k]
			if not t.in_bounds(nx, ny):
				continue
			var j := t.idx(nx, ny)
			if prev.has(j) or sim.buildings.occ[j] >= 0 or t.water[j] != 0 or t.slope[j] > 0.35:
				continue
			if rect.has_point(Vector2i(nx, ny)):
				continue
			prev[j] = i
			if sim.roads.road[j] != 0 and sim.roads.component(j) == town:
				found = j
				break
			queue.append(j)
	if found < 0:
		return false
	var cur: int = prev[found]
	var path := PackedInt32Array()
	while cur >= 0:
		path.append(cur)
		cur = prev[cur]
	if not _gfield.is_empty() and (_gfield[found] < 0 or _gfield[found] + path.size() > _max_rd + 10):
		return false
	if sim.econ.gold < float(path.size()) * KDefs.ROAD_GOLD + 20.0:
		return false
	for i in path:
		sim.build_road(i % t.w, i / t.w)
	return true


# --- buildings ---

func _count(sim: KSim, type: int) -> int:
	return sim.buildings.count_type(type, true)


## Occupied houses with no market or green in reach.
func _uncovered_homes(sim: KSim) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b := sim.buildings
	for id in b.capacity():
		if b.types[id] != KDefs.B_HOUSE or b.state[id] != KBuildings.ST_ACTIVE or b.household[id] < 0:
			continue
		if id < sim.house_market.size() and (sim.house_market[id] >= 0 or sim.house_green[id] == 1):
			continue
		out.append(id)
	return out


func _sites_of(sim: KSim, type: int) -> int:
	return sim.buildings.count_type(type, true) - sim.buildings.count_type(type)


func _build(sim: KSim) -> void:
	var pop := sim.people.population
	var tier := sim.progress.tier
	var households := sim.people.households
	var houses := _count(sim, KDefs.B_HOUSE)
	var free := sim.free_houses()
	var sites := 0
	for id in sim.buildings.capacity():
		if sim.buildings.types[id] >= 0 and sim.buildings.state[id] == KBuildings.ST_SITE:
			sites += 1
	if sites >= 4 + sim.people.population / 15:
		return
	var fields := _count(sim, KDefs.B_FIELD)
	var season := KDefs.season_of(sim.day)
	# Fields bear only if sown in spring: plan them for the people expected by the harvest.
	var want_fields := 2 + (pop + 15) / 13
	var house_sites := houses - sim.buildings.count_type(KDefs.B_HOUSE)
	var spring_sowing := season == KDefs.SPRING or (season == KDefs.SUMMER and KDefs.day_in_season(sim.day) < 10)
	# The opening the tutorial suggests: two fields while it is spring, roofs for the camping families,
	# the bakery for the stored flour, fuel, fish and the mill; then more fields for the harvest.
	if fields < 2 and (spring_sowing or season == KDefs.WINTER) and _place_best(sim, KDefs.B_FIELD):
		return
	if houses < households and house_sites < 2 and _place_best(sim, KDefs.B_HOUSE):
		return
	if _count(sim, KDefs.B_BAKERY) < 1 and _place_best(sim, KDefs.B_BAKERY):
		return
	if _count(sim, KDefs.B_WOODCUTTER) < 1 and _place_best(sim, KDefs.B_WOODCUTTER):
		return
	if _count(sim, KDefs.B_FISHER) < 1 and _place_best(sim, KDefs.B_FISHER):
		return
	if _count(sim, KDefs.B_MILL) < 1 and _place_best(sim, KDefs.B_MILL):
		return
	if fields < want_fields and (spring_sowing or season == KDefs.WINTER) and _place_best(sim, KDefs.B_FIELD):
		return
	if fields < 2 and _place_best(sim, KDefs.B_FIELD):
		return
	if _count(sim, KDefs.B_FISHER) < 1 + pop / 50 and _place_best(sim, KDefs.B_FISHER):
		return
	if houses < households + 1 + pop / 40 and free == 0 and _place_best(sim, KDefs.B_HOUSE):
		return
	if _count(sim, KDefs.B_WOODCUTTER) < 1 + pop / 25 and _place_best(sim, KDefs.B_WOODCUTTER):
		return
	# Shortages: one more producer while a staple is out and nothing new for it is being built.
	if sim.econ.stock[KDefs.LOGS] < 15 and _sites_of(sim, KDefs.B_WOODCUTTER) == 0 and _count(sim, KDefs.B_WOODCUTTER) < 2 + pop / 15 \
			and _place_best(sim, KDefs.B_WOODCUTTER):
		return
	if sim.food_days() < 3.0 and sim.econ.stock[KDefs.FLOUR] < 40 and sim.econ.stock[KDefs.GRAIN] > 100 \
			and _sites_of(sim, KDefs.B_MILL) == 0 and _count(sim, KDefs.B_MILL) < 1 + pop / 70 and _place_best(sim, KDefs.B_MILL):
		return
	if sim.food_days() < 3.0 and sim.econ.stock[KDefs.FLOUR] >= 40 and _sites_of(sim, KDefs.B_BAKERY) == 0 \
			and _count(sim, KDefs.B_BAKERY) < 1 + pop / 50 and _place_best(sim, KDefs.B_BAKERY):
		return
	if _count(sim, KDefs.B_MILL) < 1 + pop / 100 and _place_best(sim, KDefs.B_MILL):
		return
	# Grain piling up while the bakers wait for flour: another mill.
	if sim.econ.stock[KDefs.GRAIN] > 300 + pop and sim.econ.stock[KDefs.FLOUR] < 80 and _sites_of(sim, KDefs.B_MILL) == 0 \
			and _count(sim, KDefs.B_MILL) < 2 + pop / 40 and _place_best(sim, KDefs.B_MILL):
		return
	if _count(sim, KDefs.B_BAKERY) < 1 + pop / 60 and _place_best(sim, KDefs.B_BAKERY):
		return
	var stores_building := _count(sim, KDefs.B_GRANARY) + _count(sim, KDefs.B_STOREHOUSE) \
		- sim.buildings.count_type(KDefs.B_GRANARY) - sim.buildings.count_type(KDefs.B_STOREHOUSE)
	var food_stock := sim.econ.class_used(0) - sim.econ.stock[KDefs.GRAIN] / 2
	if stores_building == 0 and food_stock > sim.econ.cap[0] * 0.6 and _place_best(sim, KDefs.B_GRANARY):
		return
	if stores_building == 0 and (sim.econ.class_used(1) > sim.econ.cap[1] * 0.75 or (pop > 60 and _count(sim, KDefs.B_STOREHOUSE) == 0)) and _place_best(sim, KDefs.B_STOREHOUSE):
		return
	if _count(sim, KDefs.B_QUARRY) < (1 if pop > 30 else 0) + pop / 200 and _place_best(sim, KDefs.B_QUARRY):
		return
	if _count(sim, KDefs.B_SAWMILL) < (1 if pop > 35 else 0) + pop / 180 and _place_best(sim, KDefs.B_SAWMILL):
		return
	if _count(sim, KDefs.B_MARKET) < (1 if pop > 50 else 0) + pop / 220 and _place_best(sim, KDefs.B_MARKET):
		return
	# A market where homes have none in reach.
	if _sites_of(sim, KDefs.B_MARKET) == 0 and _uncovered_homes(sim).size() >= 3 and _place_best(sim, KDefs.B_MARKET):
		return
	if pop > 45 and _count(sim, KDefs.B_TRADING_POST) == 0 and _place_best(sim, KDefs.B_TRADING_POST):
		return
	if tier >= 1:
		if _count(sim, KDefs.B_CLAYPIT) < 1 and _place_best(sim, KDefs.B_CLAYPIT):
			return
		if _count(sim, KDefs.B_KILN) < 1 + pop / 300 and _place_best(sim, KDefs.B_KILN):
			return
		if _count(sim, KDefs.B_WATCH) < 1 + pop / 150 and _place_best(sim, KDefs.B_WATCH):
			return
		if _count(sim, KDefs.B_BREWERY) < 1 + pop / 260 and _place_best(sim, KDefs.B_BREWERY):
			return
		if _count(sim, KDefs.B_CHAPEL) < 1 + pop / 400 and _place_best(sim, KDefs.B_CHAPEL):
			return
	# Work for the jobless.
	if sim.unemployed > sim.vacancies + 5:
		for t in [KDefs.B_FISHER, KDefs.B_WOODCUTTER, KDefs.B_QUARRY, KDefs.B_SAWMILL, KDefs.B_MILL, KDefs.B_BAKERY]:
			if _sites_of(sim, t) == 0 and _place_best(sim, t):
				return
	if houses < households + 2 + pop / 30 and sim.unemployed <= sim.vacancies + 3 and _place_best(sim, KDefs.B_HOUSE):
		return


## Score candidate positions near the green and place the best one, joining it to the roads if needed.
func _place_best(sim: KSim, type: int) -> bool:
	var d := KDefs.building(type)
	if int(d["tier"]) > sim.progress.tier or not sim.econ.has_all(d["cost"]) or sim.econ.gold < float(d["gold"]) + 15.0:
		return false
	if sim.day < int(_cooldown.get(type, -1)):
		return false
	var t := sim.terrain
	var g := t.green
	var cx := g.x + 1
	var cy := g.y + 1
	var bw := int(d["w"])
	var bh := int(d["h"])
	var radius := 18 + streets_radius
	_max_rd = MAX_ROAD_FROM_GREEN
	if int(d["rule"]) != KDefs.RULE_NONE:
		radius = 46
		_max_rd = MAX_ROAD_FROM_GREEN_RESOURCE
	var cands: Array[Vector4] = []   # score, x, y, needs_road
	# A new market goes where homes have none in reach.
	var market_target := Vector2(-1, -1)
	if type == KDefs.B_MARKET:
		var homes := _uncovered_homes(sim)
		if not homes.is_empty():
			market_target = Vector2.ZERO
			for hid in homes:
				market_target += sim.buildings.center(hid)
			market_target /= float(homes.size())
	var stride := 2 if radius > 30 else 1
	var town := sim.town_component()
	_gfield = sim.roads.distance_field(PackedInt32Array([sim.buildings.access[sim.green_id]]), 200)
	for y in range(maxi(0, cy - radius), mini(t.h - bh, cy + radius), stride):
		for x in range(maxi(0, cx - radius), mini(t.w - bw, cx + radius), stride):
			var why := sim.can_place(type, x, y)
			var needs_road := false
			if why == KSim.WHY_ROAD:
				needs_road = true
			elif why != "":
				continue
			var dist := Vector2(x - cx, y - cy).length() * 1.4
			if not needs_road:
				var acc := sim.roads.access_tile(x, y, bw, bh, town)
				var rd := _gfield[acc] if acc >= 0 else -1
				if rd < 0 or rd > _max_rd:
					continue
				dist = float(rd)
			var s := -dist * 0.05
			match type:
				KDefs.B_FIELD:
					s += t.rect_mean(t.fertility, x, y, 3, 3) * 3.0 - (1.5 if t.flood_zone[t.idx(x + 1, y + 1)] == 1 else 0.0)
				KDefs.B_WOODCUTTER:
					s += float(mini(t.trees_near(x + 1, y + 1, 6), 260)) / 120.0
				KDefs.B_QUARRY:
					s += t.rect_mean(t.stone, x, y, 2, 2, 1) * 3.0
				KDefs.B_CLAYPIT:
					s += t.rect_mean(t.clay, x, y, 2, 2, 1) * 3.0
				KDefs.B_FISHER:
					s += sim_fish_near(t, x, y) * 2.0
				KDefs.B_HOUSE:
					s -= dist * 0.05
				KDefs.B_MARKET:
					if market_target.x >= 0.0:
						s = -Vector2(x + 1.5, y + 1.5).distance_to(market_target) * 0.2
				KDefs.B_TRADING_POST:
					var e := t.entry
					s -= Vector2(x - e.x, y - e.y).length() * 0.02
			if needs_road:
				s -= 0.6 if int(d["rule"]) != KDefs.RULE_NONE else 50.0
			cands.append(Vector4(s, x, y, 1.0 if needs_road else 0.0))
	cands.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x > b.x or (a.x == b.x and (a.z < b.z or (a.z == b.z and a.y < b.y))))
	# The best few: a spot off the roads is tried by building a road to it first.
	var tries := 0
	for c in cands:
		if tries >= 4:
			break
		var at := Vector2i(int(c.y), int(c.z))
		if c.w > 0.5:
			tries += 1
			if not _connect(sim, Rect2i(at.x, at.y, bw, bh)):
				continue
			sim.refresh_network()
		var id := sim.place(type, at.x, at.y)
		if id >= 0:
			_say(sim, "placed %s at %d,%d" % [String(d["name"]), at.x, at.y])
			return true
		tries += 1
	_cooldown[type] = sim.day + 30
	return false


static func sim_fish_near(t: KTerrain, x: int, y: int) -> float:
	var s := 0.0
	for yy in range(maxi(0, y - 1), mini(t.h, y + 3)):
		for xx in range(maxi(0, x - 1), mini(t.w, x + 3)):
			s = maxf(s, t.fish[t.idx(xx, yy)])
	return s


# --- trade ---

func _trade(sim: KSim) -> void:
	if sim.buildings.count_type(KDefs.B_TRADING_POST) == 0:
		return
	var e := sim.econ
	# Make planks and stone to sell: raise their stock limits once caravans come.
	sim.set_limit(KDefs.PLANKS, 320)
	sim.set_limit(KDefs.STONE, 360)
	sim.set_trade_order(KDefs.STONE, KTrade.ORDER_IMPORT if e.stock[KDefs.STONE] < 40 else KTrade.ORDER_EXPORT, 60 if e.stock[KDefs.STONE] < 40 else 220)
	sim.set_trade_order(KDefs.LOGS, KTrade.ORDER_IMPORT if e.stock[KDefs.LOGS] < 50 else KTrade.ORDER_NONE, 100)
	sim.set_trade_order(KDefs.PLANKS, KTrade.ORDER_IMPORT if e.stock[KDefs.PLANKS] < 30 else KTrade.ORDER_EXPORT, 60 if e.stock[KDefs.PLANKS] < 30 else 180)
	var grain_keep := 300 + sim.people.population * 8
	sim.set_trade_order(KDefs.GRAIN, KTrade.ORDER_EXPORT if e.stock[KDefs.GRAIN] > grain_keep else KTrade.ORDER_NONE, grain_keep)
	sim.set_trade_order(KDefs.POTTERY, KTrade.ORDER_EXPORT, 50)
	sim.set_trade_order(KDefs.ALE, KTrade.ORDER_EXPORT, 80)
