extends RefCounted
## Roads and pathfinding: walkers and workers follow the road network, take the shortest way, lose the way
## when a road is cut, and bridges cost planks.

const EAST := Vector2i(1, 0)
const NORTH := Vector2i(0, -1)
const SOUTH := Vector2i(0, 1)


func _sim() -> KSim:
	var sim := KSim.new()
	sim.new_game(7)
	sim.econ.gold = 100000.0
	return sim


## Build road tiles from `start` (exclusive) in direction `dir` while the ground allows; returns them.
func _extend(sim: KSim, start: Vector2i, dir: Vector2i, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var p := start
	for k in n:
		p += dir
		if not sim.terrain.in_bounds(p.x, p.y) or sim.terrain.water[sim.terrain.idx(p.x, p.y)] != 0:
			break
		if not sim.build_road(p.x, p.y):
			break
		out.append(p)
	return out


func _tile(sim: KSim, i: int) -> Vector2i:
	return Vector2i(i % sim.terrain.w, i / sim.terrain.w)


## A road tile on the green's ring with open ground to the east.
func _start(sim: KSim) -> Vector2i:
	var g := sim.terrain.green
	for y in range(g.y - 1, g.y + 4):
		var p := Vector2i(g.x + 3, y)
		var i := sim.terrain.idx(p.x, p.y)
		if sim.roads.road[i] == 1:
			return p
	return _tile(sim, sim.buildings.access[sim.green_id])


func _check_path(t, sim: KSim, path: PackedVector2Array, a: Vector2i, b: Vector2i, what: String) -> void:
	t.check(path.size() >= 2, "%s: no path" % what)
	if path.size() < 2:
		return
	t.eq(Vector2i(path[0]), a, "%s: path start" % what)
	t.eq(Vector2i(path[path.size() - 1]), b, "%s: path end" % what)
	for k in path.size():
		var p := Vector2i(path[k])
		t.check(sim.roads.road[sim.terrain.idx(p.x, p.y)] != 0, "%s: step %d at %s is not a road" % [what, k, str(p)])
		if k > 0:
			var q := Vector2i(path[k - 1])
			t.eq(absi(p.x - q.x) + absi(p.y - q.y), 1, "%s: steps %d and %d are not neighbours" % [what, k - 1, k])


func test_path_follows_the_roads(t) -> void:
	var sim := _sim()
	var a := _start(sim)
	var east := _extend(sim, a, EAST, 10)
	t.check(east.size() >= 4, "could not lay a road east of the green (%d tiles)" % east.size())
	var corner := east[east.size() - 1]
	var north := _extend(sim, corner, NORTH, 6)
	if north.is_empty():
		north = _extend(sim, corner, SOUTH, 6)
	t.check(north.size() >= 2, "could not turn the road")
	var b := north[north.size() - 1]
	sim.refresh_network()
	var path := sim.roads.path(sim.terrain.idx(a.x, a.y), sim.terrain.idx(b.x, b.y))
	_check_path(t, sim, path, a, b, "L-shaped road")
	t.eq(path.size(), east.size() + north.size() + 1, "path length along the L")
	t.eq(sim.roads.road_distance(sim.terrain.idx(a.x, a.y), sim.terrain.idx(b.x, b.y)), east.size() + north.size(), "road distance")


func test_shortest_way_is_taken(t) -> void:
	var sim := _sim()
	var a := _start(sim)
	var straight := _extend(sim, a, EAST, 9)
	t.check(straight.size() >= 6, "no room for the straight road")
	var b := straight[straight.size() - 1]
	# A detour: up three tiles, across, and down again to the same end.
	var up := _extend(sim, a, NORTH, 3)
	if up.size() == 3:
		var across := _extend(sim, up[2], EAST, straight.size())
		if across.size() == straight.size():
			_extend(sim, across[across.size() - 1], SOUTH, 2)
	sim.refresh_network()
	var ia := sim.terrain.idx(a.x, a.y)
	var ib := sim.terrain.idx(b.x, b.y)
	t.eq(sim.roads.road_distance(ia, ib), straight.size(), "distance takes the straight road, not the detour")
	t.eq(sim.roads.path(ia, ib).size(), straight.size() + 1, "path takes the straight road")


func test_cut_road_loses_the_way(t) -> void:
	var sim := _sim()
	var a := _start(sim)
	var east := _extend(sim, a, EAST, 10)
	t.check(east.size() >= 5, "could not lay the road")
	var b := east[east.size() - 1]
	sim.refresh_network()
	var ia := sim.terrain.idx(a.x, a.y)
	var ib := sim.terrain.idx(b.x, b.y)
	t.check(sim.roads.component(ia) == sim.roads.component(ib), "joined road in one network")
	var cut := east[2]
	t.check(sim.demolish(cut.x, cut.y), "demolish a road tile")
	sim.refresh_network()
	t.check(sim.roads.path(ia, ib).is_empty(), "a path still found across the cut")
	t.check(sim.roads.component(ia) != sim.roads.component(ib), "cut road still one network")
	t.check(sim.can_place(KDefs.B_HOUSE, b.x, b.y + 1) != "" , "a house beyond the cut must not count as joined")


func test_bridges_cost_planks(t) -> void:
	var sim := _sim()
	var tr := sim.terrain
	var w := Vector2i(-1, -1)
	for i in tr.size():
		if tr.water[i] != 0 and sim.roads.road[i] == 0 and sim.buildings.occ[i] < 0:
			w = _tile(sim, i)
			break
	t.check(w.x >= 0, "no water tile found")
	var have := sim.econ.stock[KDefs.PLANKS]
	sim.econ.take(KDefs.PLANKS, have, KEconomy.L_LOST)
	t.check(sim.can_road(w.x, w.y).contains("bridge"), "a bridge without planks is refused with a reason")
	t.check(not sim.build_road(w.x, w.y), "bridge built without planks")
	sim.econ.put(KDefs.PLANKS, 10, KEconomy.L_IMPORTED)
	var built_before := sim.econ.ledger[KEconomy.L_BUILT][KDefs.PLANKS]
	t.check(sim.build_road(w.x, w.y), "bridge with planks")
	t.eq(sim.roads.road[tr.idx(w.x, w.y)], 2, "a road on water is a bridge")
	t.eq(sim.econ.stock[KDefs.PLANKS], 10 - KDefs.BRIDGE_PLANKS, "planks left after the bridge")
	t.eq(sim.econ.ledger[KEconomy.L_BUILT][KDefs.PLANKS] - built_before, KDefs.BRIDGE_PLANKS, "bridge planks in the ledger")
