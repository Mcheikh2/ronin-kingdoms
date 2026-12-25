extends RefCounted
## The valley generator: the same seed gives the same valley, different seeds differ, and every valley is
## playable (a green on dry buildable ground, a river, the old road reaching the green, and the resources
## the economy needs).


func test_same_seed_same_valley(t) -> void:
	var a := KValleyGen.generate(11, 96, 64)
	var b := KValleyGen.generate(11, 96, 64)
	t.eq(a.name, b.name, "valley name")
	t.eq(a.green, b.green, "green position")
	t.check(a.water == b.water, "water layer differs between two runs of seed 11")
	t.check(a.ground == b.ground, "ground layer differs between two runs of seed 11")
	t.check(a.fertility == b.fertility, "fertility layer differs between two runs of seed 11")
	t.check(a.old_road == b.old_road, "old road differs between two runs of seed 11")


func test_different_seeds_differ(t) -> void:
	var a := KValleyGen.generate(11, 96, 64)
	var b := KValleyGen.generate(12, 96, 64)
	t.check(a.water != b.water or a.fertility != b.fertility, "seeds 11 and 12 made the same valley")


func test_every_valley_is_playable(t) -> void:
	for seed_v in [1, 7, 42, 2026, 99]:
		var sim := KSim.new()
		sim.new_game(seed_v)
		var tr := sim.terrain
		var g := tr.green
		t.check(tr.in_bounds(g.x, g.y) and tr.in_bounds(g.x + 2, g.y + 2), "seed %d: green outside the map" % seed_v)
		var water := 0
		var clay := 0
		var stone := 0
		var trees := 0
		for i in tr.size():
			if tr.water[i] != 0:
				water += 1
			if tr.clay[i] >= 0.12:
				clay += 1
			if tr.stone[i] >= 0.22:
				stone += 1
			if tr.forest[i] > 0:
				trees += 1
			t.check(tr.fertility[i] >= 0.0 and tr.fertility[i] <= 1.0, "seed %d: fertility out of range" % seed_v)
		t.check(water > 40, "seed %d: no river (%d water tiles)" % [seed_v, water])
		t.check(clay > 0 and stone > 0 and trees > 200, "seed %d: missing resources (clay %d, stone %d, trees %d)" % [seed_v, clay, stone, trees])
		# The old road brings newcomers from the valley's edge to the green.
		var entry := tr.idx(tr.entry.x, tr.entry.y)
		var green_access := sim.buildings.access[sim.green_id]
		t.check(green_access >= 0, "seed %d: the green touches no road" % seed_v)
		t.check(sim.roads.path(entry, green_access).size() > 1, "seed %d: the old road does not reach the green" % seed_v)
		t.eq(sim.people.households, 6, "seed %d: founding families" % seed_v)
		if seed_v == 99:
			t.note("valley 99 is %s: %d water tiles, %d clay, %d stone, %d wooded tiles" % [tr.name, water, clay, stone, trees])


func test_small_maps_work(t) -> void:
	var sim := KSim.new()
	sim.new_game(5, 64, 48)
	t.eq(sim.terrain.w, 64, "map width")
	t.check(sim.green_id >= 0 and sim.buildings.alive(sim.green_id), "green exists on a small map")
	for d in 30:
		t.check(sim.step_day(), "small map day %d" % d)
