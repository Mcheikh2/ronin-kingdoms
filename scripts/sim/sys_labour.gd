class_name KLabour
extends RefCounted
## Employment by distance along the roads. Every few days: jobs that no longer exist are released, then
## each workplace with vacancies, in priority order, searches outward along the roads (breadth-first from
## its access tile) and hires unemployed adults from the nearest homes first.

## Hiring priority by building type (lower hires first). Sites use SITE_RANK.
const RANK: PackedInt32Array = [9, 9, 0, 9, 9, 1, 0, 1, 1, 3, 5, 5, 5, 6, 6, 7, 7, 7]
const SITE_RANK := 4


static func assign(sim: KSim) -> void:
	var b := sim.buildings
	var pp := sim.people
	var day := sim.day
	var bc := b.capacity()
	var count := PackedInt32Array()
	count.resize(bc)
	var y := KDefs.DAYS_PER_YEAR
	# 1. Keep valid jobs up to each building's slots; release the rest.
	for i in pp.person_capacity():
		if pp.p_alive[i] == 0:
			continue
		var job := pp.p_job[i]
		if job < 0:
			continue
		var years := (day - pp.p_birth[i]) / y
		if not b.alive(job) or years < KDefs.WORK_MIN_YEARS or years > KDefs.WORK_MAX_YEARS or count[job] >= b.job_slots(job) or b.access[job] < 0:
			pp.p_job[i] = -1
			pp.p_commute[i] = 0
			continue
		count[job] += 1
	for id in bc:
		b.workers[id] = count[id] if b.types[id] >= 0 else 0
	# 2. Unemployed adults per household (linked lists, ascending id).
	var hc := pp.household_capacity()
	var head := PackedInt32Array()
	head.resize(hc)
	head.fill(-1)
	var nxt := PackedInt32Array()
	nxt.resize(pp.person_capacity())
	nxt.fill(-1)
	for i in range(pp.person_capacity() - 1, -1, -1):
		if pp.p_alive[i] == 0 or pp.p_job[i] >= 0:
			continue
		var years := (day - pp.p_birth[i]) / y
		if years < KDefs.WORK_MIN_YEARS or years > KDefs.WORK_MAX_YEARS:
			continue
		var h := pp.p_house[i]
		nxt[i] = head[h]
		head[h] = i
	# 3. Homes by their access tile; camping families live at the green.
	var at_tile := {}
	for id in bc:
		if b.types[id] == KDefs.B_HOUSE and b.state[id] == KBuildings.ST_ACTIVE and b.household[id] >= 0 and b.access[id] >= 0:
			var key := b.access[id]
			if not at_tile.has(key):
				at_tile[key] = []
			(at_tile[key] as Array).append(b.household[id])
	var green := sim.green_id
	if green >= 0 and b.access[green] >= 0:
		for h in hc:
			if pp.h_alive[h] == 1 and pp.h_home[h] < 0:
				var key := b.access[green]
				if not at_tile.has(key):
					at_tile[key] = []
				(at_tile[key] as Array).append(h)
	# 4. Workplaces in priority order.
	var order: Array[int] = []
	for id in bc:
		if b.types[id] < 0 or b.access[id] < 0:
			continue
		if b.workers[id] < b.job_slots(id):
			order.append(id)
	order.sort_custom(func(a: int, c: int) -> bool:
		var ra := SITE_RANK if b.state[a] == KBuildings.ST_SITE else RANK[b.types[a]]
		var rc := SITE_RANK if b.state[c] == KBuildings.ST_SITE else RANK[b.types[c]]
		return ra < rc or (ra == rc and a < c))
	# Homes that still have unemployed adults, and each road tile's distance to the nearest of them. A
	# workplace with no such home within commuting reach skips its search, and hiring stops when nobody is
	# left: both only skip searches that would hire no one, so the result is the same as searching from
	# every workplace (the full searches made a day cost 0.2 s in a town of 5,000).
	var left := 0
	for key: int in at_tile:
		for h: int in at_tile[key]:
			var q := head[h]
			while q >= 0:
				left += 1
				q = nxt[q]
	if left == 0:
		return
	var reach := _reach(sim, at_tile, head)
	# Hiring empties homes, so the reach field grows stale; after a run of searches that could not fill
	# their places it is measured again from the homes that still have someone to hire.
	var unfilled := 0
	var hired_since := 0
	var tiles := PackedInt32Array()
	var dist := PackedInt32Array()
	for id in order:
		if left <= 0:
			break
		if unfilled >= 24 and hired_since > 0:
			reach = _reach(sim, at_tile, head)
			unfilled = 0
			hired_since = 0
		if reach[b.access[id]] < 0:
			continue
		var need := b.job_slots(id) - b.workers[id]
		sim.roads.ring_search(b.access[id], KDefs.MAX_COMMUTE, tiles, dist)
		for k in tiles.size():
			if need <= 0:
				break
			var t := tiles[k]
			if not at_tile.has(t):
				continue
			for h: int in at_tile[t]:
				while need > 0 and head[h] >= 0:
					var p := head[h]
					head[h] = nxt[p]
					pp.p_job[p] = id
					pp.p_commute[p] = dist[k]
					b.workers[id] += 1
					need -= 1
					left -= 1
					hired_since += 1
				if need <= 0:
					break
		if need > 0:
			unfilled += 1


## Road distance from every tile to the nearest home that still has an unemployed adult (-1 beyond the
## longest commute).
static func _reach(sim: KSim, at_tile: Dictionary, head: PackedInt32Array) -> PackedInt32Array:
	var src := PackedInt32Array()
	for key: int in at_tile:
		for h: int in at_tile[key]:
			if head[h] >= 0:
				src.append(key)
				break
	return sim.roads.distance_field(src, KDefs.MAX_COMMUTE)
