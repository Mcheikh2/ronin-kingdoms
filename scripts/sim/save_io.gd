class_name KSaveIO
extends RefCounted
## Saving and loading. A save is a Ronin Sim snapshot (RoninSnapshotWriter / RoninSnapshot): named, typed
## sections, a schema version and a checksum over the whole payload. Writing goes through a temporary file
## and a rename (RoninSnapshot.write_file) after the previous save is copied to "<file>.bak".
## Loading refuses, with a sentence the player can read: a missing file, a truncated file, a damaged file
## (checksum), another program's file, a newer save version, any section of the wrong type or size, and
## indices or values out of range. Nothing replaces the running game unless every check passed.
## Nested state (council cards, modifiers, towns, the event log) is stored with var_to_bytes and read with
## bytes_to_var, which never decodes objects.

const SCHEMA := 1
const GAME_ID := "ronin-kingdoms"
const SAVE_DIR := "user://saves"

const I32 := RoninSnapshot.T_I32
const F32 := RoninSnapshot.T_F32
const F64 := RoninSnapshot.T_F64
const I64 := RoninSnapshot.T_I64
const BYTES := RoninSnapshot.T_BYTES
const INT := RoninSnapshot.T_INT
const FLOAT := RoninSnapshot.T_FLOAT
const STR := RoninSnapshot.T_STRING

const TERRAIN_SECTIONS := {"t_elev": F32, "t_slope": F32, "t_water": BYTES, "t_ground": BYTES, "t_fert": F32,
	"t_forest": BYTES, "t_forest_max": BYTES, "t_stone": F32, "t_clay": F32, "t_fish": F32, "t_flood": BYTES, "road": BYTES}
const BUILDING_SECTIONS := {"b_types": I32, "b_x": I32, "b_y": I32, "b_state": BYTES, "b_build_left": F32,
	"b_workers": I32, "b_progress": F32, "b_level": BYTES, "b_household": I32, "b_flags": I32, "b_fa": F32,
	"b_fb": F32, "b_fc": F32, "b_need": I32, "b_built": I32}
const PERSON_SECTIONS := {"p_alive": BYTES, "p_birth": I32, "p_sex": BYTES, "p_house": I32, "p_spouse": I32,
	"p_mother": I32, "p_father": I32, "p_job": I32, "p_commute": I32, "p_fed": F32, "p_warm": F32, "p_sat": F32}
const HOUSEHOLD_SECTIONS := {"h_alive": BYTES, "h_home": I32, "h_coins": F32, "h_bread": I32, "h_fish": I32,
	"h_logs": I32, "h_pottery": I32, "h_ale": I32, "h_members": I32, "h_adults": I32, "h_children": I32,
	"h_workers": I32, "h_fed": F32, "h_warm": F32, "h_eat_acc": F32, "h_fuel_acc": F32, "h_goods_acc": F32,
	"h_ale_acc": F32, "h_sat": F32, "h_low_days": I32, "h_camp_days": I32, "h_formed": I32}


static func slot_path(slot: String) -> String:
	return SAVE_DIR.path_join(slot + ".rksave")


static func to_bytes(sim: KSim) -> PackedByteArray:
	var w := RoninSnapshotWriter.new()
	var t := sim.terrain
	w.put_string(&"game", GAME_ID)
	w.put_string(&"version", str(ProjectSettings.get_setting("application/config/version", "0")))
	w.put_int(&"seed", sim.seed_value)
	w.put_int(&"day", sim.day)
	w.put_int(&"green_id", sim.green_id)
	w.put_int(&"flags", (1 if sim.labour_dirty else 0) | (2 if sim.wages_unpaid else 0))
	w.put_int(&"t_w", t.w)
	w.put_int(&"t_h", t.h)
	w.put_string(&"t_name", t.name)
	w.put_f32(&"t_elev", t.elev)
	w.put_f32(&"t_slope", t.slope)
	w.put_bytes(&"t_water", t.water)
	w.put_bytes(&"t_ground", t.ground)
	w.put_f32(&"t_fert", t.fertility)
	w.put_bytes(&"t_forest", t.forest)
	w.put_bytes(&"t_forest_max", t.forest_max)
	w.put_f32(&"t_stone", t.stone)
	w.put_f32(&"t_clay", t.clay)
	w.put_f32(&"t_fish", t.fish)
	w.put_bytes(&"t_flood", t.flood_zone)
	w.put_i32(&"t_points", PackedInt32Array([t.green.x, t.green.y, t.entry.x, t.entry.y, 1 if t.river_axis_flip else 0]))
	w.put_i32(&"t_old_road", t.old_road)
	w.put_bytes(&"road", sim.roads.road)
	var b := sim.buildings
	w.put_i32(&"b_types", b.types)
	w.put_i32(&"b_x", b.bx)
	w.put_i32(&"b_y", b.by)
	w.put_bytes(&"b_state", b.state)
	w.put_f32(&"b_build_left", b.build_left)
	w.put_i32(&"b_workers", b.workers)
	w.put_f32(&"b_progress", b.progress)
	w.put_bytes(&"b_level", b.level)
	w.put_i32(&"b_household", b.household)
	w.put_i32(&"b_flags", b.flags)
	w.put_f32(&"b_fa", b.fa)
	w.put_f32(&"b_fb", b.fb)
	w.put_f32(&"b_fc", b.fc)
	w.put_i32(&"b_need", b.need_days)
	w.put_i32(&"b_built", b.built_day)
	w.put_i32(&"b_free", b.free_list)
	var pp := sim.people
	w.put_bytes(&"p_alive", pp.p_alive)
	w.put_i32(&"p_birth", pp.p_birth)
	w.put_bytes(&"p_sex", pp.p_sex)
	w.put_i32(&"p_house", pp.p_house)
	w.put_i32(&"p_spouse", pp.p_spouse)
	w.put_i32(&"p_mother", pp.p_mother)
	w.put_i32(&"p_father", pp.p_father)
	w.put_i32(&"p_job", pp.p_job)
	w.put_i32(&"p_commute", pp.p_commute)
	w.put_f32(&"p_fed", pp.p_fed)
	w.put_f32(&"p_warm", pp.p_warm)
	w.put_f32(&"p_sat", pp.p_sat)
	w.put_i32(&"p_free", pp.p_free)
	w.put_bytes(&"h_alive", pp.h_alive)
	w.put_i32(&"h_home", pp.h_home)
	w.put_f32(&"h_coins", pp.h_coins)
	w.put_i32(&"h_bread", pp.h_bread)
	w.put_i32(&"h_fish", pp.h_fish)
	w.put_i32(&"h_logs", pp.h_logs)
	w.put_i32(&"h_pottery", pp.h_pottery)
	w.put_i32(&"h_ale", pp.h_ale)
	w.put_i32(&"h_members", pp.h_members)
	w.put_i32(&"h_adults", pp.h_adults)
	w.put_i32(&"h_children", pp.h_children)
	w.put_i32(&"h_workers", pp.h_workers)
	w.put_f32(&"h_fed", pp.h_fed)
	w.put_f32(&"h_warm", pp.h_warm)
	w.put_f32(&"h_eat_acc", pp.h_eat_acc)
	w.put_f32(&"h_fuel_acc", pp.h_fuel_acc)
	w.put_f32(&"h_goods_acc", pp.h_goods_acc)
	w.put_f32(&"h_ale_acc", pp.h_ale_acc)
	w.put_f32(&"h_sat", pp.h_sat)
	w.put_i32(&"h_low_days", pp.h_low_days)
	w.put_i32(&"h_camp_days", pp.h_camp_days)
	w.put_i32(&"h_formed", pp.h_formed)
	w.put_i32(&"h_free", pp.h_free)
	var e := sim.econ
	w.put_i32(&"e_stock", e.stock)
	var led := PackedInt32Array()
	for row in e.ledger:
		led.append_array(row)
	w.put_i32(&"e_ledger", led)
	w.put_f32(&"e_price", e.price)
	w.put_f32(&"e_demand", e.demand)
	w.put_f32(&"e_requested", e.requested)
	w.put_f32(&"e_price_cap", e.price_cap)
	w.put_i32(&"e_limit", e.limit)
	w.put_i32(&"e_cap", e.cap)
	w.put_float(&"e_gold", e.gold)
	w.put_f64(&"e_gold_total", e.gold_total)
	w.put_f64(&"e_gold_season", e.gold_season)
	w.put_f64(&"e_gold_last", e.gold_last_season)
	w.put_i64(&"w_rng", sim.weather.rng.get_state())
	w.put_f64(&"w_state", sim.weather.get_state())
	var pol := sim.politics
	w.put_i64(&"pol_rng", pol.rng.get_state())
	w.put_f32(&"pol_approval", pol.approval)
	w.put_i32(&"pol_seats", pol.seats)
	w.put_i32(&"pol_levels", PackedInt32Array([pol.tax_level, pol.wage_level, pol.next_event_day]))
	w.put_float(&"pol_unrest", pol.unrest)
	w.put_i32(&"pol_strike", pol.strike_until)
	w.put_i32(&"pol_cool", pol.strike_cooldown)
	w.put_bytes(&"pol_dicts", var_to_bytes({"policies": pol.policies, "modifiers": pol.modifiers, "pending": pol.pending,
		"last": pol.last_event_day, "history": pol.history}))
	w.put_i64(&"tr_rng", sim.trade.rng.get_state())
	w.put_i32(&"tr_orders", sim.trade.orders)
	w.put_i32(&"tr_levels", sim.trade.levels)
	w.put_bytes(&"tr_dicts", var_to_bytes({"towns": sim.trade.towns, "caravans": sim.trade.caravans}))
	w.put_i32(&"pr_state", sim.progress.get_state())
	w.put_i64(&"rng_pop", sim.rng_pop.get_state())
	w.put_i64(&"rng_social", sim.rng_social.get_state())
	w.put_i32(&"st_total", sim.stats_total)
	w.put_i32(&"st_year", sim.stats_year)
	w.put_i32(&"st_last", sim.stats_last_year)
	for k in KSim.HISTORY_KEYS:
		w.put_f32(StringName("hist_" + k), sim.history[k])
	w.put_bytes(&"events", var_to_bytes(sim.events))
	return w.finish(SCHEMA, sim.day)


## Parse and validate. Returns {"ok": bool, "error": String, "sim": KSim or null}.
static func from_bytes(bytes: PackedByteArray) -> Dictionary:
	var snap := RoninSnapshot.from_bytes(bytes)
	if snap.error != OK:
		match snap.error:
			ERR_FILE_EOF:
				return _fail("The save file is truncated (%d bytes). It may have been cut off while copying." % bytes.size())
			ERR_FILE_UNRECOGNIZED:
				return _fail("This file is not a Ronin: Kingdoms save.")
			ERR_FILE_CANT_OPEN:
				return _fail("The save was written by a newer version of the save format.")
			_:
				return _fail("The save file is damaged (%s)." % snap.error_text)
	if snap.schema > SCHEMA:
		return _fail("The save was made by a newer version of Ronin: Kingdoms (save version %d; this build reads up to %d)." % [snap.schema, SCHEMA])
	if snap.type_of(&"game") != STR or snap.get_string(&"game") != GAME_ID:
		return _fail("This file is a save of another program, not of Ronin: Kingdoms.")
	var err := _check_types(snap)
	if err != "":
		return _fail(err)
	var sim := KSim.new()
	err = _restore(snap, sim)
	if err != "":
		return _fail(err)
	return {"ok": true, "error": "", "sim": sim}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "sim": null}


static func _check_types(snap: RoninSnapshot) -> String:
	var expect := {"seed": INT, "day": INT, "green_id": INT, "flags": INT, "t_w": INT, "t_h": INT, "t_name": STR,
		"t_points": I32, "t_old_road": I32, "b_free": I32, "p_free": I32, "h_free": I32, "e_stock": I32,
		"e_ledger": I32, "e_price": F32, "e_demand": F32, "e_requested": F32, "e_price_cap": F32, "e_limit": I32, "e_cap": I32,
		"e_gold": FLOAT, "e_gold_total": F64, "e_gold_season": F64, "e_gold_last": F64, "w_rng": I64, "w_state": F64,
		"pol_rng": I64, "pol_approval": F32, "pol_seats": I32, "pol_levels": I32, "pol_unrest": FLOAT,
		"pol_strike": I32, "pol_cool": I32, "pol_dicts": BYTES, "tr_rng": I64, "tr_orders": I32, "tr_levels": I32,
		"tr_dicts": BYTES, "pr_state": I32, "rng_pop": I64, "rng_social": I64, "st_total": I32, "st_year": I32,
		"st_last": I32, "events": BYTES}
	for group in [TERRAIN_SECTIONS, BUILDING_SECTIONS, PERSON_SECTIONS, HOUSEHOLD_SECTIONS]:
		expect.merge(group)
	for k in KSim.HISTORY_KEYS:
		expect["hist_" + k] = F32
	for name: String in expect:
		if not snap.has(StringName(name)):
			return "The save file is incomplete: section '%s' is missing." % name
		if snap.type_of(StringName(name)) != int(expect[name]):
			return "The save file is inconsistent: section '%s' is a %s, expected a %s." % [name,
				RoninSnapshot.type_name(snap.type_of(StringName(name))), RoninSnapshot.type_name(int(expect[name]))]
	var w := snap.get_int(&"t_w")
	var h := snap.get_int(&"t_h")
	if w < 16 or h < 16 or w > 1024 or h > 1024:
		return "The save file is inconsistent: a map of %d x %d tiles." % [w, h]
	for name: String in TERRAIN_SECTIONS:
		if snap.count_of(StringName(name)) != w * h:
			return "The save file is inconsistent: '%s' does not cover the map." % name
	for group: Dictionary in [BUILDING_SECTIONS, PERSON_SECTIONS, HOUSEHOLD_SECTIONS]:
		var n := -1
		for name: String in group:
			var c := snap.count_of(StringName(name))
			if n < 0:
				n = c
			elif c != n:
				return "The save file is inconsistent: '%s' has %d entries, expected %d." % [name, c, n]
	var fixed := {"t_points": 5, "e_stock": KDefs.GOOD_COUNT, "e_ledger": KEconomy.L_ROWS * KDefs.GOOD_COUNT,
		"e_price": KDefs.GOOD_COUNT, "e_demand": KDefs.GOOD_COUNT, "e_requested": KDefs.GOOD_COUNT,
		"e_price_cap": KDefs.GOOD_COUNT, "e_limit": KDefs.GOOD_COUNT, "e_cap": 2, "e_gold_total": KEconomy.G_ROWS, "e_gold_season": KEconomy.G_ROWS,
		"e_gold_last": KEconomy.G_ROWS, "w_rng": 4, "w_state": 12, "pol_rng": 4, "pol_approval": 4, "pol_seats": 4,
		"pol_levels": 3, "pol_strike": 4, "pol_cool": 4, "tr_rng": 4, "tr_orders": KDefs.GOOD_COUNT,
		"tr_levels": KDefs.GOOD_COUNT, "pr_state": 9, "rng_pop": 4, "rng_social": 4, "st_total": KSim.ST_COUNT,
		"st_year": KSim.ST_COUNT, "st_last": KSim.ST_COUNT}
	for name: String in fixed:
		if snap.count_of(StringName(name)) != int(fixed[name]):
			return "The save file is inconsistent: '%s' has %d values, expected %d." % [name, snap.count_of(StringName(name)), int(fixed[name])]
	return ""


static func _restore(snap: RoninSnapshot, sim: KSim) -> String:
	var w := snap.get_int(&"t_w")
	var h := snap.get_int(&"t_h")
	var n := w * h
	var t := KTerrain.new()
	t.w = w
	t.h = h
	t.seed_value = snap.get_int(&"seed")
	t.name = snap.get_string(&"t_name")
	t.elev = snap.get_f32(&"t_elev")
	t.slope = snap.get_f32(&"t_slope")
	t.water = snap.get_bytes(&"t_water")
	t.ground = snap.get_bytes(&"t_ground")
	t.fertility = snap.get_f32(&"t_fert")
	t.forest = snap.get_bytes(&"t_forest")
	t.forest_max = snap.get_bytes(&"t_forest_max")
	t.stone = snap.get_f32(&"t_stone")
	t.clay = snap.get_f32(&"t_clay")
	t.fish = snap.get_f32(&"t_fish")
	t.flood_zone = snap.get_bytes(&"t_flood")
	var pts := snap.get_i32(&"t_points")
	t.green = Vector2i(pts[0], pts[1])
	t.entry = Vector2i(pts[2], pts[3])
	t.river_axis_flip = pts[4] != 0
	t.old_road = snap.get_i32(&"t_old_road")
	for i in n:
		if t.water[i] > 2 or t.ground[i] > KDefs.G_HEATH or t.forest[i] > KTerrain.MAX_TREES or t.forest_max[i] > KTerrain.MAX_TREES:
			return "The save file is inconsistent: terrain value out of range at tile %d." % i
		if not (is_finite(t.elev[i]) and is_finite(t.fertility[i]) and is_finite(t.stone[i]) and is_finite(t.clay[i]) and is_finite(t.fish[i])):
			return "The save file is inconsistent: a terrain number is not finite."
	if not t.in_bounds(t.green.x, t.green.y) or (t.entry.x >= 0 and not t.in_bounds(t.entry.x, t.entry.y)):
		return "The save file is inconsistent: the green or the old road lies outside the map."
	for r in t.old_road:
		if r < 0 or r >= n:
			return "The save file is inconsistent: the old road leaves the map."
	sim.seed_value = t.seed_value
	sim.day = snap.get_int(&"day")
	if sim.day < 0 or sim.day > 10000000:
		return "The save file is inconsistent: day %d." % sim.day
	sim.terrain = t
	sim._setup_common()
	sim.roads.road = snap.get_bytes(&"road")
	for i in n:
		if sim.roads.road[i] > 2:
			return "The save file is inconsistent: road value out of range."
	sim.roads.rebuild()
	# Buildings.
	var b := sim.buildings
	b.types = snap.get_i32(&"b_types")
	b.bx = snap.get_i32(&"b_x")
	b.by = snap.get_i32(&"b_y")
	b.state = snap.get_bytes(&"b_state")
	b.build_left = snap.get_f32(&"b_build_left")
	b.workers = snap.get_i32(&"b_workers")
	b.progress = snap.get_f32(&"b_progress")
	b.level = snap.get_bytes(&"b_level")
	b.household = snap.get_i32(&"b_household")
	b.flags = snap.get_i32(&"b_flags")
	b.fa = snap.get_f32(&"b_fa")
	b.fb = snap.get_f32(&"b_fb")
	b.fc = snap.get_f32(&"b_fc")
	b.need_days = snap.get_i32(&"b_need")
	b.built_day = snap.get_i32(&"b_built")
	b.free_list = snap.get_i32(&"b_free")
	b.access = PackedInt32Array()
	b.access.resize(b.types.size())
	var bc := b.types.size()
	var pp := sim.people
	var hc := snap.count_of(&"h_alive")
	var pc := snap.count_of(&"p_alive")
	var covered := PackedByteArray()
	covered.resize(n)
	for id in bc:
		var ty := b.types[id]
		if ty < -1 or ty >= KDefs.BUILDING_COUNT:
			return "The save file is inconsistent: building %d has an unknown type." % id
		if ty < 0:
			continue
		var d := KDefs.building(ty)
		if b.bx[id] < 0 or b.by[id] < 0 or b.bx[id] + int(d["w"]) > w or b.by[id] + int(d["h"]) > h:
			return "The save file is inconsistent: building %d lies outside the map." % id
		for yy in range(b.by[id], b.by[id] + int(d["h"])):
			for xx in range(b.bx[id], b.bx[id] + int(d["w"])):
				if covered[yy * w + xx] != 0:
					return "The save file is inconsistent: two buildings overlap at %d, %d." % [xx, yy]
				covered[yy * w + xx] = 1
		if b.state[id] > 1 or b.level[id] > 4 or b.workers[id] < 0 or b.workers[id] > 50:
			return "The save file is inconsistent: building %d has an impossible state." % id
		if ty == KDefs.B_HOUSE and b.level[id] < 1:
			return "The save file is inconsistent: house %d has no level." % id
		if b.household[id] < -1 or b.household[id] >= hc:
			return "The save file is inconsistent: building %d names a missing household." % id
		if not (is_finite(b.build_left[id]) and is_finite(b.progress[id]) and is_finite(b.fa[id]) and is_finite(b.fb[id]) and is_finite(b.fc[id])):
			return "The save file is inconsistent: building %d has a number that is not finite." % id
	for f in b.free_list:
		if f < 0 or f >= bc or b.types[f] != -1:
			return "The save file is inconsistent: the free building list is wrong."
	sim.green_id = snap.get_int(&"green_id")
	if sim.green_id < 0 or sim.green_id >= bc or b.types[sim.green_id] != KDefs.B_GREEN:
		return "The save file is inconsistent: the village green is missing."
	b.map_w = w
	b.rebuild_occupancy(h)
	# Households.
	pp.h_alive = snap.get_bytes(&"h_alive")
	pp.h_home = snap.get_i32(&"h_home")
	pp.h_coins = snap.get_f32(&"h_coins")
	pp.h_bread = snap.get_i32(&"h_bread")
	pp.h_fish = snap.get_i32(&"h_fish")
	pp.h_logs = snap.get_i32(&"h_logs")
	pp.h_pottery = snap.get_i32(&"h_pottery")
	pp.h_ale = snap.get_i32(&"h_ale")
	pp.h_members = snap.get_i32(&"h_members")
	pp.h_adults = snap.get_i32(&"h_adults")
	pp.h_children = snap.get_i32(&"h_children")
	pp.h_workers = snap.get_i32(&"h_workers")
	pp.h_fed = snap.get_f32(&"h_fed")
	pp.h_warm = snap.get_f32(&"h_warm")
	pp.h_eat_acc = snap.get_f32(&"h_eat_acc")
	pp.h_fuel_acc = snap.get_f32(&"h_fuel_acc")
	pp.h_goods_acc = snap.get_f32(&"h_goods_acc")
	pp.h_ale_acc = snap.get_f32(&"h_ale_acc")
	pp.h_sat = snap.get_f32(&"h_sat")
	pp.h_low_days = snap.get_i32(&"h_low_days")
	pp.h_camp_days = snap.get_i32(&"h_camp_days")
	pp.h_formed = snap.get_i32(&"h_formed")
	pp.h_free = snap.get_i32(&"h_free")
	pp.households = 0
	for hh in hc:
		if pp.h_alive[hh] > 1:
			return "The save file is inconsistent: household %d is neither alive nor free." % hh
		if pp.h_alive[hh] == 0:
			continue
		pp.households += 1
		var home := pp.h_home[hh]
		if home < -1 or home >= bc or (home >= 0 and (b.types[home] != KDefs.B_HOUSE or b.household[home] != hh)):
			return "The save file is inconsistent: household %d lives in a house that is not its own." % hh
		if pp.h_bread[hh] < 0 or pp.h_fish[hh] < 0 or pp.h_logs[hh] < 0 or pp.h_pottery[hh] < 0 or pp.h_ale[hh] < 0:
			return "The save file is inconsistent: household %d holds a negative amount." % hh
		if not (is_finite(pp.h_coins[hh]) and is_finite(pp.h_fed[hh]) and is_finite(pp.h_sat[hh])):
			return "The save file is inconsistent: household %d has a number that is not finite." % hh
	for id in bc:
		var hh := b.household[id]
		if hh >= 0 and (pp.h_alive[hh] != 1 or pp.h_home[hh] != id):
			return "The save file is inconsistent: house %d and its household disagree." % id
	# Persons.
	pp.p_alive = snap.get_bytes(&"p_alive")
	pp.p_birth = snap.get_i32(&"p_birth")
	pp.p_sex = snap.get_bytes(&"p_sex")
	pp.p_house = snap.get_i32(&"p_house")
	pp.p_spouse = snap.get_i32(&"p_spouse")
	pp.p_mother = snap.get_i32(&"p_mother")
	pp.p_father = snap.get_i32(&"p_father")
	pp.p_job = snap.get_i32(&"p_job")
	pp.p_commute = snap.get_i32(&"p_commute")
	pp.p_fed = snap.get_f32(&"p_fed")
	pp.p_warm = snap.get_f32(&"p_warm")
	pp.p_sat = snap.get_f32(&"p_sat")
	pp.p_free = snap.get_i32(&"p_free")
	pp.population = 0
	for p in pc:
		if pp.p_alive[p] > 1:
			return "The save file is inconsistent: person %d is neither alive nor free." % p
		if pp.p_alive[p] == 0:
			continue
		pp.population += 1
		var hh := pp.p_house[p]
		if hh < 0 or hh >= hc or pp.h_alive[hh] != 1:
			return "The save file is inconsistent: person %d belongs to no household." % p
		var job := pp.p_job[p]
		if job < -1 or job >= bc or (job >= 0 and b.types[job] < 0):
			return "The save file is inconsistent: person %d works at a building that does not exist." % p
		for link in [pp.p_spouse[p], pp.p_mother[p], pp.p_father[p]]:
			if int(link) < -1 or int(link) >= pc:
				return "The save file is inconsistent: person %d has a family link out of range." % p
		if pp.p_sex[p] > 1 or pp.p_birth[p] > sim.day or not (is_finite(pp.p_fed[p]) and is_finite(pp.p_warm[p]) and is_finite(pp.p_sat[p])):
			return "The save file is inconsistent: person %d has an impossible value." % p
	for f in pp.p_free:
		if f < 0 or f >= pc or pp.p_alive[f] != 0:
			return "The save file is inconsistent: the free person list is wrong."
	for f in pp.h_free:
		if f < 0 or f >= hc or pp.h_alive[f] != 0:
			return "The save file is inconsistent: the free household list is wrong."
	# Economy.
	var e := sim.econ
	e.setup()
	e.stock = snap.get_i32(&"e_stock")
	var led := snap.get_i32(&"e_ledger")
	for r in KEconomy.L_ROWS:
		e.ledger[r] = led.slice(r * KDefs.GOOD_COUNT, (r + 1) * KDefs.GOOD_COUNT)
	e.price = snap.get_f32(&"e_price")
	e.demand = snap.get_f32(&"e_demand")
	e.requested = snap.get_f32(&"e_requested")
	e.price_cap = snap.get_f32(&"e_price_cap")
	e.limit = snap.get_i32(&"e_limit")
	e.cap = snap.get_i32(&"e_cap")
	e.gold = snap.get_float(&"e_gold")
	e.gold_total = snap.get_f64(&"e_gold_total")
	e.gold_season = snap.get_f64(&"e_gold_season")
	e.gold_last_season = snap.get_f64(&"e_gold_last")
	if not is_finite(e.gold):
		return "The save file is inconsistent: the treasury is not a number."
	for g in KDefs.GOOD_COUNT:
		if e.limit[g] < 0 or e.limit[g] > KDefs.LIMIT_MAX:
			return "The save file is inconsistent: the stock limit of %s is out of range." % KDefs.GOOD_NAMES[g].to_lower()
		if e.stock[g] < 0 or not (is_finite(e.price[g]) and e.price[g] > 0.0 and is_finite(e.demand[g])):
			return "The save file is inconsistent: the market of %s is impossible." % KDefs.GOOD_NAMES[g].to_lower()
	# Weather, council, trade, charters, random streams.
	sim.weather.rng.set_state(snap.get_i64(&"w_rng"))
	sim.weather.set_state(snap.get_f64(&"w_state"))
	var pol := sim.politics
	pol.rng.set_state(snap.get_i64(&"pol_rng"))
	pol.approval = snap.get_f32(&"pol_approval")
	pol.seats = snap.get_i32(&"pol_seats")
	var lv := snap.get_i32(&"pol_levels")
	if lv[0] < 0 or lv[0] > 2 or lv[1] < 0 or lv[1] > 2:
		return "The save file is inconsistent: the tax or wage rate is out of range."
	pol.tax_level = lv[0]
	pol.wage_level = lv[1]
	pol.next_event_day = lv[2]
	pol.unrest = clampf(snap.get_float(&"pol_unrest"), 0.0, 100.0)
	pol.strike_until = snap.get_i32(&"pol_strike")
	pol.strike_cooldown = snap.get_i32(&"pol_cool")
	var pd: Variant = bytes_to_var(snap.get_bytes(&"pol_dicts"))
	var err := _restore_politics(pd, pol)
	if err != "":
		return err
	sim.trade.rng.set_state(snap.get_i64(&"tr_rng"))
	sim.trade.orders = snap.get_i32(&"tr_orders")
	sim.trade.levels = snap.get_i32(&"tr_levels")
	for g in KDefs.GOOD_COUNT:
		if sim.trade.orders[g] < 0 or sim.trade.orders[g] > 2:
			return "The save file is inconsistent: a trade order is unknown."
	var td: Variant = bytes_to_var(snap.get_bytes(&"tr_dicts"))
	err = _restore_trade(td, sim.trade)
	if err != "":
		return err
	sim.progress.set_state(snap.get_i32(&"pr_state"))
	sim.rng_pop.set_state(snap.get_i64(&"rng_pop"))
	sim.rng_social.set_state(snap.get_i64(&"rng_social"))
	sim.stats_total = snap.get_i32(&"st_total")
	sim.stats_year = snap.get_i32(&"st_year")
	sim.stats_last_year = snap.get_i32(&"st_last")
	for k in KSim.HISTORY_KEYS:
		sim.history[k] = snap.get_f32(StringName("hist_" + k))
	var ev: Variant = bytes_to_var(snap.get_bytes(&"events"))
	if not (ev is Array):
		return "The save file is inconsistent: the event log is not a list."
	sim.events.clear()
	for item: Variant in ev:
		if not (item is Dictionary) or not (item.get("text") is String) or not (item.get("day") is int) or not (item.get("kind") is int):
			return "The save file is inconsistent: an event log entry is malformed."
		sim.events.append(item)
	var fl := snap.get_int(&"flags")
	sim.labour_dirty = fl & 1 != 0
	sim.wages_unpaid = fl & 2 != 0
	sim.refresh_network()
	sim.refresh_cover()
	sim.refresh_stats()
	sim.flow = PackedFloat32Array()
	sim.flow.resize(bc)
	sim.flow_today = PackedFloat32Array()
	sim.flow_today.resize(bc)
	return ""


static func _restore_politics(v: Variant, pol: KPolitics) -> String:
	if not (v is Dictionary):
		return "The save file is inconsistent: the council's records are not readable."
	var d: Dictionary = v
	for key in ["policies", "modifiers", "pending", "last", "history"]:
		if not d.has(key):
			return "The save file is inconsistent: the council's records lack '%s'." % key
	if not (d["policies"] is Dictionary) or not (d["modifiers"] is Array) or not (d["pending"] is Dictionary) \
			or not (d["last"] is Dictionary) or not (d["history"] is Array):
		return "The save file is inconsistent: the council's records have the wrong shape."
	pol.policies = {}
	for k: Variant in d["policies"]:
		if not (k is String) or not (d["policies"][k] is int):
			return "The save file is inconsistent: a council policy is malformed."
		pol.policies[k] = d["policies"][k]
	pol.modifiers.clear()
	for m: Variant in d["modifiers"]:
		if not (m is Dictionary) or not (m.get("kind") is String) or not (m.get("until") is int) \
				or not (m.get("value") is float) or not (m.get("label") is String) or not (m.get("good") is int) or not (m.get("town") is int):
			return "The save file is inconsistent: a council modifier is malformed."
		if int(m["good"]) < -1 or int(m["good"]) >= KDefs.GOOD_COUNT or int(m["town"]) < -1 or int(m["town"]) >= 3:
			return "The save file is inconsistent: a council modifier points nowhere."
		pol.modifiers.append(m)
	var card: Dictionary = d["pending"]
	if not card.is_empty():
		var e := _check_card(card)
		if e != "":
			return e
	pol.pending = card
	pol.last_event_day = {}
	for k: Variant in d["last"]:
		if not (k is String) or not (d["last"][k] is int):
			return "The save file is inconsistent: the council calendar is malformed."
		pol.last_event_day[k] = d["last"][k]
	pol.history.clear()
	for item: Variant in d["history"]:
		if not (item is Dictionary) or not (item.get("title") is String) or not (item.get("choice") is String) or not (item.get("day") is int):
			return "The save file is inconsistent: the council history is malformed."
		pol.history.append(item)
	return ""


## A pending card must have the shape build_event makes, and only effects apply_effects knows.
static func _check_card(card: Dictionary) -> String:
	var bad := "The save file is inconsistent: the waiting council card is malformed."
	if not (card.get("id") is String) or not KPolitics.EVENT_IDS.has(String(card["id"])):
		return bad
	if not (card.get("title") is String) or not (card.get("text") is String) or not (card.get("faction") is int) or not (card.get("options") is Array):
		return bad
	var opts: Array = card["options"]
	if opts.is_empty() or opts.size() > 4:
		return bad
	for o: Variant in opts:
		if not (o is Dictionary) or not (o.get("label") is String) or not (o.get("effects") is Dictionary):
			return bad
		var eff: Dictionary = o["effects"]
		for k: Variant in eff:
			match k:
				"gold", "unrest":
					if not (eff[k] is float or eff[k] is int):
						return bad
				"wage", "families":
					if not (eff[k] is int) or absi(int(eff[k])) > 5:
						return bad
				"goods", "approval":
					if not (eff[k] is Dictionary):
						return bad
					for g: Variant in eff[k]:
						var limit := KDefs.GOOD_COUNT if k == "goods" else KDefs.FACTION_COUNT
						if not (g is int) or int(g) < 0 or int(g) >= limit or not (eff[k][g] is int or eff[k][g] is float):
							return bad
				"policy":
					if not (eff[k] is Dictionary):
						return bad
					for p: Variant in eff[k]:
						if not (p is String) or not (eff[k][p] is int):
							return bad
				"mod":
					var md: Variant = eff[k]
					if not (md is Dictionary) or not (md.get("kind") is String) or not (md.get("days") is int) \
							or not (md.get("value") is float or md.get("value") is int):
						return bad
					if md.has("good") and (not (md["good"] is int) or int(md["good"]) < -1 or int(md["good"]) >= KDefs.GOOD_COUNT):
						return bad
					if md.has("town") and (not (md["town"] is int) or int(md["town"]) < -1 or int(md["town"]) >= 3):
						return bad
				_:
					return bad
	return ""


static func _restore_trade(v: Variant, tr: KTrade) -> String:
	if not (v is Dictionary) or not (v.get("towns") is Array) or not (v.get("caravans") is Array):
		return "The save file is inconsistent: the trade records are not readable."
	var towns: Array = v["towns"]
	if towns.size() != 3:
		return "The save file is inconsistent: there must be three neighbouring towns."
	tr.towns.clear()
	for t: Variant in towns:
		if not (t is Dictionary) or not (t.get("name") is String) or not (t.get("kind") is String) or not (t.get("days") is int) \
				or not (t.get("interval") is int) or not (t.get("next_day") is int) or not (t.get("factor") is PackedFloat32Array) \
				or not (t.get("base") is PackedFloat32Array):
			return "The save file is inconsistent: a neighbouring town is malformed."
		if (t["factor"] as PackedFloat32Array).size() != KDefs.GOOD_COUNT or (t["base"] as PackedFloat32Array).size() != KDefs.GOOD_COUNT or int(t["interval"]) < 1:
			return "The save file is inconsistent: a neighbouring town's prices are incomplete."
		tr.towns.append(t)
	tr.caravans.clear()
	for c: Variant in v["caravans"]:
		if not (c is Dictionary) or not (c.get("day") is int) or not (c.get("town") is int) or not (c.get("gold") is float) \
				or not (c.get("sold") is Dictionary) or not (c.get("bought") is Dictionary) or not (c.get("note") is String):
			return "The save file is inconsistent: a caravan record is malformed."
		tr.caravans.append(c)
	return ""


## Write a save: the old file is kept as "<path>.bak", the new one goes through a temporary file.
static func save_file(sim: KSim, path: String) -> Error:
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var mk := DirAccess.make_dir_recursive_absolute(dir)
		if mk != OK:
			return mk
	var bytes := to_bytes(sim)
	if FileAccess.file_exists(path):
		var copy := DirAccess.copy_absolute(path, path + ".bak")
		if copy != OK:
			return copy
	return RoninSnapshot.write_file(path, bytes)


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail("There is no save in this slot.")
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return _fail("The save file is empty.")
	return from_bytes(bytes)


## Slot summary for the load menu without restoring the game: {exists, day, name, error}.
static func peek(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"exists": false}
	var snap := RoninSnapshot.from_bytes(FileAccess.get_file_as_bytes(path))
	if snap.error != OK or snap.schema > SCHEMA or snap.get_string(&"game") != GAME_ID:
		return {"exists": true, "error": true}
	return {"exists": true, "error": false, "day": snap.get_int(&"day"), "name": snap.get_string(&"t_name"),
		"modified": FileAccess.get_modified_time(path)}
