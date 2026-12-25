class_name KValleyGen
extends RefCounted
## Builds the starting valley. The shape (two ridges, a meandering valley floor falling towards one edge, a
## side valley) is made here from the seed; Ronin WorldKit then erodes it and computes climate, drainage,
## rivers, biomes, fertility, timber and stone (generate_from_elevation, stopped after the resources stage).
## Clay, flood zones, the village green and the old road are derived here from WorldKit's layers.

const CELL_KM := 0.1
const RIVER_THRESHOLD_M3S := 0.05
## WorldKit rain is calibrated for km-sized cells; at 0.1 km cells it gives 3,000 to 4,800 mm a year, so it is
## scaled down to a temperate valley (docs/UPSTREAM-FEEDBACK.md).
const RAINFALL_SCALE := 0.22
## A cell is river when its discharge is at least this share of the valley's largest discharge.
const RIVER_SHARE := 0.16

## Last WorldKit world, kept for inspection by tests and tools.
static var last_world: WorldKitData = null
## Milliseconds the WorldKit stages took in the last call.
static var last_worldkit_msec: float = 0.0


static func generate(seed_value: int, w: int = 128, h: int = 88) -> KTerrain:
	var elev := valley_shape(seed_value, w, h)
	var p := WorldKitParams.new()
	p.world_seed = seed_value
	p.width = w
	p.height = h
	p.map_width_km = float(w) * CELL_KM
	p.latitude_north_deg = 51.0
	p.latitude_south_deg = 50.0
	p.wind_mode = WorldKitParams.WindMode.FIXED
	p.wind_from_deg = 250.0
	p.max_elevation_m = 600.0
	p.erosion_iterations = 3
	p.erosion_strength = 0.03
	p.thermal_iterations = 2
	p.river_threshold_m3s = RIVER_THRESHOLD_M3S
	p.lake_min_depth_m = 3.0
	p.lake_min_area_km2 = 0.25
	p.rainfall_scale = RAINFALL_SCALE
	p.settlement_count = 0
	p.city_count = 0
	p.town_count = 0
	p.roads_enabled = false
	var gen := WorldKitGenerator.new()
	gen.stop_after = &"resources"
	gen.hash_stages = false
	var t0 := Time.get_ticks_usec()
	var world: WorldKitData = gen.generate_from_elevation(p, elev)
	last_worldkit_msec = float(Time.get_ticks_usec() - t0) / 1000.0
	last_world = world
	var t := from_world(world, seed_value)
	return t


## The valley's elevation in metres before erosion.
static func valley_shape(seed_value: int, w: int, h: int) -> PackedFloat32Array:
	var rng := RoninRng.new(seed_value, 0x56414C4C)
	var flip := rng.chance(0.5)
	var axis_y := float(h) * rng.range_float(0.42, 0.58)
	var amp := float(h) * rng.range_float(0.07, 0.14)
	var wave := float(w) * rng.range_float(0.55, 1.05)
	var phase := rng.range_float(0.0, TAU)
	var side_x := float(w) * rng.range_float(0.3, 0.7)
	var side_north := rng.chance(0.5)
	var ridge := rng.range_float(260.0, 360.0)
	var noise := FastNoiseLite.new()
	noise.seed = int(rng.next_u32() & 0x7FFFFFFF)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.seed = int(rng.next_u32() & 0x7FFFFFFF)
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fine.frequency = 0.11
	var out := PackedFloat32Array()
	out.resize(w * h)
	var half := float(h) * 0.5
	for y in h:
		for x in w:
			var fx := float(x)
			var t := fx / float(w - 1)
			if flip:
				t = 1.0 - t
			var center := axis_y + amp * sin(fx / wave * TAU + phase) + noise.get_noise_2d(fx * 0.4, 999.0) * 6.0
			var d := absf(float(y) - center) / half
			var floor_m := lerpf(170.0, 112.0, t)
			var e := floor_m + ridge * pow(clampf(d, 0.0, 1.6), 1.7)
			# A side valley cutting into one ridge.
			var on_side := (float(y) < center) == side_north
			if on_side:
				var sx := side_x + (center - float(y)) * 0.35 * (1.0 if side_north else -1.0)
				var dx := (fx - sx) / (float(w) * 0.06)
				e -= ridge * 0.55 * exp(-dx * dx) * clampf(d * 1.4, 0.0, 1.0)
			# Rough hills on the slopes, a nearly smooth floor (pits on the floor would become lakes).
			var rough := smoothstep(0.08, 0.5, d)
			e += noise.get_noise_2d(fx, float(y)) * (3.0 + 80.0 * rough)
			e += fine.get_noise_2d(fx, float(y)) * (1.0 + 7.0 * rough)
			out[y * w + x] = maxf(e, 5.0)
	return out


## Convert a WorldKit world into game terrain.
static func from_world(world: WorldKitData, seed_value: int) -> KTerrain:
	var t := KTerrain.new()
	var w: int = world.width
	var h: int = world.height
	var n := w * h
	t.w = w
	t.h = h
	t.seed_value = seed_value
	t.name = world.name
	t.elev = world.elevation.duplicate()
	t.slope = world.slope.duplicate()
	t.fertility = PackedFloat32Array()
	t.fertility.resize(n)
	t.water = PackedByteArray()
	t.water.resize(n)
	t.ground = PackedByteArray()
	t.ground.resize(n)
	t.forest = PackedByteArray()
	t.forest.resize(n)
	t.forest_max = PackedByteArray()
	t.forest_max.resize(n)
	t.stone = PackedFloat32Array()
	t.stone.resize(n)
	t.clay = PackedFloat32Array()
	t.clay.resize(n)
	t.fish = PackedFloat32Array()
	t.fish.resize(n)
	t.flood_zone = PackedByteArray()
	t.flood_zone.resize(n)
	var timber: PackedFloat32Array = world.resource_layers[&"timber"]
	var stone_l: PackedFloat32Array = world.resource_layers[&"stone"]
	var fish_l: PackedFloat32Array = world.resource_layers[&"fish"]
	# Rivers: WorldKit's discharge, keeping the main stem and the larger tributaries only.
	var qmax := 0.0
	for i in n:
		if world.water[i] != WorldKitData.Water.LAKE:
			qmax = maxf(qmax, world.discharge[i])
	for i in n:
		var wt: int = world.water[i]
		if wt == WorldKitData.Water.LAKE:
			t.water[i] = 2
		elif wt == WorldKitData.Water.OCEAN or (wt == WorldKitData.Water.RIVER and world.discharge[i] >= qmax * RIVER_SHARE):
			t.water[i] = 1
	# Fertility normalised over land to 0.25..1.
	var fmax := 0.0001
	for i in n:
		if t.water[i] == 0:
			fmax = maxf(fmax, world.fertility[i])
	for i in n:
		t.fertility[i] = 0.0 if t.water[i] != 0 else clampf(0.25 + 0.75 * world.fertility[i] / fmax, 0.0, 1.0)
	# Distance to water (4-neighbour breadth-first), for forests, clay and floods.
	var dist := _water_distance(t)
	var rng := RoninRng.new(seed_value, 0x464F5245)
	var patches := FastNoiseLite.new()
	patches.seed = int(rng.next_u32() & 0x7FFFFFFF)
	patches.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patches.frequency = 0.07
	patches.fractal_octaves = 3
	# Forest score: WorldKit timber, slope and noise patches; the top share of the land becomes forest.
	var score := PackedFloat32Array()
	score.resize(n)
	var land: Array[float] = []
	var rocky: Array[float] = []
	for i in n:
		if t.water[i] != 0 or dist[i] < 2:
			score[i] = -1.0
			continue
		var x := i % w
		var y := i / w
		score[i] = timber[i] * 0.5 + patches.get_noise_2d(float(x), float(y)) * 0.55 + clampf(t.slope[i] * 2.5, 0.0, 0.35)
		land.append(score[i])
		rocky.append(stone_l[i] + t.slope[i])
	land.sort()
	rocky.sort()
	var forest_cut: float = land[int(float(land.size()) * 0.64)] if land.size() > 0 else 1.0
	var rock_cut: float = rocky[int(float(rocky.size()) * 0.975)] if rocky.size() > 0 else 1.0
	var smax := 0.0001
	for i in n:
		smax = maxf(smax, stone_l[i] + t.slope[i])
	for i in n:
		var g := KDefs.G_MEADOW
		var sv := stone_l[i] + t.slope[i]
		if t.water[i] != 0:
			g = KDefs.G_WATER
		elif dist[i] >= 2 and sv >= rock_cut:
			g = KDefs.G_ROCK
		elif score[i] >= forest_cut:
			g = KDefs.G_FOREST
		elif dist[i] <= 1 and t.slope[i] < 0.03 and world.moisture[i] > 0.5:
			g = KDefs.G_MARSH
		elif t.elev[i] > 330.0:
			g = KDefs.G_HEATH
		t.ground[i] = g
		if g == KDefs.G_FOREST:
			var full := 6 + int(RoninRng.hash_u32(seed_value, i, 91) % 7)
			t.forest[i] = full
			t.forest_max[i] = full
		elif (g == KDefs.G_MEADOW or g == KDefs.G_HEATH) and RoninRng.hash_unit(seed_value, i, 92) < 0.05:
			t.forest[i] = 2
			t.forest_max[i] = 3
		t.stone[i] = 0.0 if t.water[i] != 0 else clampf(sv / smax * 0.8 + (0.4 if g == KDefs.G_ROCK else 0.0), 0.0, 1.0)
		if t.water[i] != 0:
			t.fish[i] = clampf(0.45 + fish_l[i] * 1.5, 0.0, 1.0)
		elif dist[i] >= 1 and dist[i] <= 2 and t.slope[i] < 0.06:
			var x2 := i % w
			var y2 := i / w
			var patch := patches.get_noise_2d(float(x2) * 2.3 + 300.0, float(y2) * 2.3)
			if patch > 0.05:
				t.clay[i] = clampf(0.45 + patch * 1.4, 0.0, 1.0)
	_flood_zones(t, dist)
	_place_green(t, dist, rng)
	_old_road(t)
	return t


static func _water_distance(t: KTerrain) -> PackedInt32Array:
	var n := t.size()
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(1 << 20)
	var queue := PackedInt32Array()
	for i in n:
		if t.water[i] != 0:
			dist[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % t.w
		var y := i / t.w
		var nd := dist[i] + 1
		for k in 4:
			var nx := x + (1 if k == 0 else (-1 if k == 1 else 0))
			var ny := y + (1 if k == 2 else (-1 if k == 3 else 0))
			if nx < 0 or ny < 0 or nx >= t.w or ny >= t.h:
				continue
			var j := ny * t.w + nx
			if dist[j] > nd:
				dist[j] = nd
				queue.append(j)
	return dist


## Land within three tiles of the river and at most 2.5 m above the nearest water floods in a spring flood.
static func _flood_zones(t: KTerrain, dist: PackedInt32Array) -> void:
	for y in t.h:
		for x in t.w:
			var i := y * t.w + x
			if t.water[i] != 0 or dist[i] > 3:
				continue
			var low := INF
			for yy in range(maxi(0, y - 3), mini(t.h, y + 4)):
				for xx in range(maxi(0, x - 3), mini(t.w, x + 4)):
					var j := yy * t.w + xx
					if t.water[j] == 1:
						low = minf(low, t.elev[j])
			if low < INF and t.elev[i] - low <= 2.5:
				t.flood_zone[i] = 1


## The village green: the best flat, dry, fertile 3 x 3 site a few tiles from the river, near forest.
static func _place_green(t: KTerrain, dist: PackedInt32Array, _rng: RoninRng) -> void:
	var best := -INF
	var best_at := Vector2i(t.w / 2, t.h / 2)
	var margin := 14
	for y in range(margin, t.h - margin - 3):
		for x in range(margin, t.w - margin - 3):
			var ok := true
			var fert := 0.0
			var max_slope := 0.0
			for yy in range(y, y + 3):
				for xx in range(x, x + 3):
					var i := yy * t.w + xx
					if t.water[i] != 0 or t.flood_zone[i] != 0 or t.ground[i] == KDefs.G_ROCK:
						ok = false
					fert += t.fertility[i]
					max_slope = maxf(max_slope, t.slope[i])
			if not ok or max_slope > 0.12:
				continue
			var c := (y + 1) * t.w + x + 1
			var dw := float(dist[c])
			if dw < 4.0 or dw > 14.0:
				continue
			var trees := float(t.trees_near(x + 1, y + 1, 16))
			var s := fert / 9.0 * 2.0 - absf(dw - 7.0) * 0.08 + minf(trees / 400.0, 1.0) * 0.8 - max_slope * 4.0
			s -= absf(float(x) - float(t.w) * 0.5) / float(t.w) * 0.6
			s += RoninRng.hash_unit(t.seed_value, c, 5) * 0.05
			if s > best:
				best = s
				best_at = Vector2i(x, y)
	t.green = best_at
	for yy in range(best_at.y, best_at.y + 3):
		for xx in range(best_at.x, best_at.x + 3):
			t.clear_tile(yy * t.w + xx)


## The old road: from the green to the nearer west or east map edge, avoiding water and steep ground.
static func _old_road(t: KTerrain) -> void:
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, t.w, t.h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	for y in t.h:
		for x in t.w:
			var i := y * t.w + x
			if t.water[i] != 0:
				astar.set_point_solid(Vector2i(x, y), true)
			else:
				var cost := 1.0 + t.slope[i] * 30.0 + (2.0 if t.ground[i] == KDefs.G_FOREST else 0.0)
				astar.set_point_weight_scale(Vector2i(x, y), cost)
	for yy in range(t.green.y, t.green.y + 3):
		for xx in range(t.green.x, t.green.x + 3):
			astar.set_point_solid(Vector2i(xx, yy), true)
	var start := Vector2i(t.green.x + 1, t.green.y + 3)
	if t.water[start.y * t.w + start.x] != 0:
		start = Vector2i(t.green.x + 1, t.green.y - 1)
	var west := t.green.x + 1 < t.w / 2
	var edge_x := 0 if west else t.w - 1
	# Candidate edge tiles: dry, gentle; take the cheapest path among a few rows near the start row.
	var best_path: Array[Vector2i] = []
	var best_len := 1 << 30
	for dy in range(-20, 21, 4):
		var ey := clampi(start.y + dy, 1, t.h - 2)
		var ei := ey * t.w + edge_x
		if t.water[ei] != 0 or t.slope[ei] > 0.25:
			continue
		var path: Array[Vector2i] = astar.get_id_path(start, Vector2i(edge_x, ey))
		if path.is_empty():
			continue
		var cost := 0.0
		for p in path:
			cost += astar.get_point_weight_scale(p)
		if int(cost) < best_len:
			best_len = int(cost)
			best_path = path
	t.old_road = PackedInt32Array()
	for p in best_path:
		t.old_road.append(p.y * t.w + p.x)
		t.clear_tile(p.y * t.w + p.x)
	if not best_path.is_empty():
		t.entry = best_path[best_path.size() - 1]
