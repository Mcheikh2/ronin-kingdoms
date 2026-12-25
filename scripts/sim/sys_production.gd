class_name KProduction
extends RefCounted
## Daily construction and production. Works on KSim's arrays; keeps no state of its own.

## Grain per field tile at full growth and fertility 1.
const YIELD_PER_TILE := 170.0
const SOW_PER_WORKER := 0.12
const HARVEST_PER_WORKER := 0.13
const GROWTH_PER_DAY := 1.0 / 48.0


static func step(sim: KSim) -> void:
	var b := sim.buildings
	var day := sim.day
	var season := KDefs.season_of(day)
	var work_f := sim.weather.work_factor()
	var flooding := sim.weather.flooding(day)
	for id in b.types.size():
		var type := b.types[id]
		if type < 0:
			continue
		var flags := 0
		if b.access[id] < 0 and type != KDefs.B_GREEN:
			flags |= KBuildings.F_NO_ROAD
		if flooding and sim.in_flood_zone(id):
			flags |= KBuildings.F_FLOODED
		# Construction sites.
		if b.state[id] == KBuildings.ST_SITE:
			if b.workers[id] == 0:
				flags |= KBuildings.F_NO_WORKERS
			elif flags & KBuildings.F_FLOODED == 0:
				b.build_left[id] -= float(b.workers[id]) * work_f
				if b.build_left[id] <= 0.0:
					sim.finish_construction(id)
			b.flags[id] = flags
			continue
		var d := KDefs.building(type)
		var slots := int(d["workers"])
		if slots == 0 or (float(d["rate"]) <= 0.0 and type != KDefs.B_FIELD):
			b.flags[id] = flags if slots == 0 else flags | (KBuildings.F_NO_WORKERS if b.workers[id] == 0 else 0)
			continue
		var faction := int(d["faction"])
		if sim.politics.on_strike(faction, day):
			flags |= KBuildings.F_STRIKE
		if b.workers[id] == 0:
			flags |= KBuildings.F_NO_WORKERS
		if not sim.storage_ok(id):
			flags |= KBuildings.F_NO_STORAGE
		if flags & (KBuildings.F_STRIKE | KBuildings.F_NO_WORKERS | KBuildings.F_NO_STORAGE | KBuildings.F_FLOODED | KBuildings.F_NO_ROAD) != 0:
			if type == KDefs.B_FIELD and flooding and flags & KBuildings.F_FLOODED != 0:
				b.fb[id] *= 0.9
			if type == KDefs.B_FIELD:
				_field_season_bookkeeping(sim, id, season, day)
			b.flags[id] = flags
			continue
		var staff := float(b.workers[id])
		if type == KDefs.B_FIELD:
			flags |= _field(sim, id, staff, season, day, work_f)
		else:
			flags |= _workshop(sim, id, type, d, staff, season, day)
		b.flags[id] = flags


## Field year: sow in spring (or late, in summer, for a smaller crop), grow until autumn, harvest in
## autumn, rest in winter.
static func _field(sim: KSim, id: int, staff: float, season: int, day: int, work_f: float) -> int:
	var b := sim.buildings
	var flags := 0
	var fert := sim.field_fertility(id)
	match season:
		KDefs.SPRING, KDefs.SUMMER:
			if b.fa[id] < 1.0:
				b.fa[id] = minf(1.0, b.fa[id] + SOW_PER_WORKER * staff * work_f)
			if b.fa[id] > 0.0:
				var g := GROWTH_PER_DAY * (0.55 + 0.6 * fert) * sim.weather.growth_factor(day)
				b.fb[id] = minf(1.0, b.fb[id] + g)
		KDefs.AUTUMN:
			if b.fb[id] > 0.0 and b.fc[id] < 1.0:
				var share := minf(1.0 - b.fc[id], HARVEST_PER_WORKER * staff * work_f)
				var bonus := 1.0 + sim.politics.mod_sum("yield_farm", day)
				var grain := share * b.fb[id] * b.fa[id] * 9.0 * YIELD_PER_TILE * fert * bonus
				b.progress[id] += grain
				var whole := int(b.progress[id])
				if whole > 0:
					# Grain leaves a margin of the stores free for flour, bread and fish.
					var margin := maxi(60, sim.econ.cap[0] * 15 / 100)
					var room := sim.econ.space_for(KDefs.GRAIN) - margin
					if room <= 0:
						return KBuildings.F_STORE_FULL
					var put := mini(whole, room)
					sim.econ.put(KDefs.GRAIN, put, KEconomy.L_PRODUCED)
					sim.note_output(id, KDefs.GRAIN, put)
					b.progress[id] -= float(put)
					if put < whole:
						flags |= KBuildings.F_STORE_FULL
				b.fc[id] += share
		KDefs.WINTER:
			_field_season_bookkeeping(sim, id, season, day)
	return flags


## Winter clears the field (an unharvested crop rots in the ground).
static func _field_season_bookkeeping(sim: KSim, id: int, season: int, _day: int) -> void:
	if season == KDefs.WINTER:
		var b := sim.buildings
		b.fa[id] = 0.0
		b.fb[id] = 0.0
		b.fc[id] = 0.0
		b.progress[id] = 0.0


static func _workshop(sim: KSim, id: int, type: int, d: Dictionary, staff: float, season: int, day: int) -> int:
	var b := sim.buildings
	var econ := sim.econ
	var inp: Dictionary = d["inp"]
	var out: Dictionary = d["out"]
	var rate := float(d["rate"]) * staff
	match type:
		KDefs.B_WOODCUTTER:
			var c := b.center(id)
			# Woodcutters replant two saplings a worker-day where they have felled.
			sim.terrain.plant_near(int(c.x), int(c.y), int(d["reach"]), int(2.0 * staff))
			if sim.terrain.trees_near(int(c.x), int(c.y), int(d["reach"])) <= 0:
				return KBuildings.F_NO_RESOURCE
			rate *= (1.0 + sim.politics.mod_sum("yield_wood", day)) * sim.weather.work_factor()
		KDefs.B_FISHER:
			rate *= sim.fish_richness(id) * sim.weather.fish_factor(day)
		KDefs.B_QUARRY:
			rate *= clampf(sim.terrain.rect_mean(sim.terrain.stone, b.bx[id], b.by[id], 2, 2, 1) * 1.4, 0.15, 1.2)
		KDefs.B_CLAYPIT:
			rate *= clampf(sim.terrain.rect_mean(sim.terrain.clay, b.bx[id], b.by[id], 2, 2, 1) * 1.6, 0.15, 1.2)
	# The player's stock limit: idle (no input requested) while the town holds enough.
	for g: int in out:
		if econ.at_limit(g):
			b.progress[id] = minf(b.progress[id], 1.0)
			return KBuildings.F_LIMIT
	# Industry asks the market for its inputs (this moves the prices of intermediate goods).
	for g: int in inp:
		econ.request(g, rate * float(inp[g]))
	b.progress[id] += rate
	var flags := 0
	while b.progress[id] >= 1.0:
		if not econ.has_all(inp):
			flags |= KBuildings.F_NO_INPUT
			b.progress[id] = minf(b.progress[id], 1.0)
			break
		# Room by storage class, counting what the batch takes out of the same class.
		var room_ok := true
		for c in 2:
			var net := 0
			var probe := -1
			for g: int in out:
				if KDefs.GOOD_CLASS[g] == c:
					net += int(out[g])
					probe = g
			for g: int in inp:
				if KDefs.GOOD_CLASS[g] == c:
					net -= int(inp[g])
			if probe >= 0 and net > 0 and econ.space_for(probe) < net:
				room_ok = false
		if not room_ok:
			flags |= KBuildings.F_STORE_FULL
			b.progress[id] = minf(b.progress[id], 1.0)
			break
		if type == KDefs.B_WOODCUTTER:
			var c := b.center(id)
			if sim.terrain.fell_near(int(c.x), int(c.y), int(d["reach"]), 1) == 0:
				flags |= KBuildings.F_NO_RESOURCE
				b.progress[id] = 0.0
				break
		econ.spend(inp, KEconomy.L_CONSUMED)
		for g: int in out:
			econ.put(g, int(out[g]), KEconomy.L_PRODUCED)
			sim.note_output(id, g, int(out[g]))
		b.progress[id] -= 1.0
	return flags
