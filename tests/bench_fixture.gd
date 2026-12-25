extends RefCounted
## The SYNTHETIC FIXTURE town of the tick benchmark (tests/bench_ticks.gd): built for measurement, not grown
## by play. A valley of the size the target needs, a grid of roads (a road every 5th row and every 14th
## column, bridges where it crosses the river), finished houses and workplaces in fixed proportions (about
## 150 jobs per 100 houses), full stores and treasury, the town charter, and one family per house brought in
## by the game's own arrival code. The end of the game is switched off (progress.continued) so an unrest or
## famine outcome cannot stop a measurement.

const PEOPLE_PER_HOUSE := 3.6   ## founding families: two adults, 0-3 children, sometimes an elder
const SEED := 7

## Workplaces and stores per 100 houses.
const PER_100_HOUSES := {
	KDefs.B_FIELD: 40, KDefs.B_GRANARY: 6, KDefs.B_STOREHOUSE: 4, KDefs.B_WOODCUTTER: 8,
	KDefs.B_FISHER: 6, KDefs.B_MILL: 5, KDefs.B_BAKERY: 8, KDefs.B_MARKET: 4, KDefs.B_QUARRY: 3,
	KDefs.B_SAWMILL: 5, KDefs.B_CLAYPIT: 3, KDefs.B_KILN: 3, KDefs.B_BREWERY: 5, KDefs.B_WATCH: 3,
	KDefs.B_CHAPEL: 2,
}


static func map_size(target: int) -> Vector2i:
	if target <= 600:
		return Vector2i(128, 88)     # the game's own map
	if target <= 2500:
		return Vector2i(192, 132)
	return Vector2i(288, 200)


## Build the town. Returns {sim, houses, workplaces, short} (short: buildings the valley had no room for).
static func build(target: int) -> Dictionary:
	var size := map_size(target)
	var sim := KSim.new()
	sim.new_game(SEED, size.x, size.y)
	sim.econ.gold = 1.0e9
	for g: int in [KDefs.LOGS, KDefs.PLANKS, KDefs.STONE]:
		sim.econ.start_stock(g, 2000000)   # building materials for the fixture; the stores are set below
	sim.progress.tier = 1
	sim.progress.continued = true
	var houses_wanted := int(ceil(float(target) / PEOPLE_PER_HOUSE))
	var quotas := {KDefs.B_HOUSE: houses_wanted, KDefs.B_TRADING_POST: 1}
	for type: int in PER_100_HOUSES:
		quotas[type] = maxi(1, int(round(float(PER_100_HOUSES[type]) * float(houses_wanted) / 100.0)))
	var placed := {}
	for type: int in quotas:
		placed[type] = 0
	# Grow the built square ring by ring until every house has its place (or the valley is full).
	var radius := int(ceil(sqrt(float(houses_wanted) * 14.0 / 0.6) * 0.5))
	var done_r := -1
	var limit_r := maxi(size.x, size.y)
	while true:
		_road_grid(sim, radius)
		_place_rings(sim, quotas, placed, done_r + 1, radius)
		done_r = radius
		if int(placed[KDefs.B_HOUSE]) >= houses_wanted or radius >= limit_r:
			break
		radius += 8
	var b := sim.buildings
	for id in b.capacity():
		if b.alive(id) and b.state[id] == KBuildings.ST_SITE:
			sim.finish_construction(id)
	sim.refresh_network()
	var families := int(placed[KDefs.B_HOUSE]) - sim.people.households
	for k in maxi(0, families):
		KPopulation.arrive_family(sim)
	KHousing.assign_homes(sim)
	var p := maxi(sim.people.population, 1)
	for spec: Array in [[KDefs.GRAIN, 12], [KDefs.FLOUR, 6], [KDefs.BREAD, 40], [KDefs.FISH, 15], [KDefs.LOGS, 14],
			[KDefs.PLANKS, 4], [KDefs.STONE, 3], [KDefs.CLAY, 2], [KDefs.POTTERY, 3], [KDefs.ALE, 3]]:
		sim.econ.stock[int(spec[0])] = p * int(spec[1])   # set directly: the fixture's ledger is not checked
	sim.econ.gold = 2000.0 * float(p)
	sim.refresh_stats()
	var workplaces := 0
	var short: PackedStringArray = []
	for type: int in quotas:
		if type != KDefs.B_HOUSE:
			workplaces += int(placed[type])
		if int(placed[type]) < int(quotas[type]):
			short.append("%s %d of %d" % [String(KDefs.building(type)["name"]).to_lower(), int(placed[type]), int(quotas[type])])
	return {"sim": sim, "houses": int(placed[KDefs.B_HOUSE]), "workplaces": workplaces, "short": short, "size": size}


## Roads on every 5th row and every 14th column of the square of `radius` around the green.
static func _road_grid(sim: KSim, radius: int) -> void:
	var c := sim.terrain.green + Vector2i(1, 1)
	var g := sim.terrain.green
	for y in range(maxi(0, c.y - radius), mini(sim.terrain.h, c.y + radius + 1)):
		var row := posmod(y - (g.y - 1), 5) == 0
		for x in range(maxi(0, c.x - radius), mini(sim.terrain.w, c.x + radius + 1)):
			if row or posmod(x - (g.x - 1), 14) == 0:
				sim.build_road(x, y)


## Visit the rings r_from..r_to around the green; on each free tile place the building type that is
## furthest behind its quota and fits there.
static func _place_rings(sim: KSim, quotas: Dictionary, placed: Dictionary, r_from: int, r_to: int) -> void:
	var c := sim.terrain.green + Vector2i(1, 1)
	var types: Array = quotas.keys()
	for r in range(maxi(0, r_from), r_to + 1):
		for y in range(c.y - r, c.y + r + 1):
			var edge := y == c.y - r or y == c.y + r
			var step := 1 if edge else 2 * r
			var x := c.x - r
			while x <= c.x + r:
				_try_tile(sim, x, y, types, quotas, placed)
				if step <= 0:
					break
				x += step


static func _try_tile(sim: KSim, x: int, y: int, types: Array, quotas: Dictionary, placed: Dictionary) -> void:
	var tr := sim.terrain
	if not tr.in_bounds(x, y):
		return
	var i := tr.idx(x, y)
	if sim.buildings.occ[i] >= 0 or sim.roads.road[i] != 0 or tr.water[i] != 0:
		return
	types.sort_custom(func(a: int, b: int) -> bool:
		return float(placed[a]) / float(quotas[a]) < float(placed[b]) / float(quotas[b]))
	for type: int in types:
		if int(placed[type]) >= int(quotas[type]):
			continue
		if sim.can_place(type, x, y) == "":
			sim.place(type, x, y)
			placed[type] = int(placed[type]) + 1
			return
