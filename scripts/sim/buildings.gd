class_name KBuildings
extends RefCounted
## Buildings as a struct of arrays with a free list, plus an occupancy grid (tile -> building id).
## A free slot has type -1. Ids are slot indices; they are stable while the building stands.

const ST_SITE := 0
const ST_ACTIVE := 1

# Status flags shown to the player (why a building is idle).
const F_NO_ROAD := 1
const F_NO_STORAGE := 2
const F_NO_INPUT := 4
const F_STORE_FULL := 8
const F_FLOODED := 16
const F_STRIKE := 32
const F_NO_WORKERS := 64
const F_NO_RESOURCE := 128
const F_NO_ENTRY := 256
const F_LIMIT := 512
const FLAG_TEXT := {
	1: "no road to the village", 2: "no storage within reach", 4: "waiting for inputs", 8: "storage full",
	16: "flooded", 32: "on strike", 64: "no workers", 128: "nothing left to take", 256: "no road to the old road",
	512: "stock limit reached"}

var types := PackedInt32Array()
var bx := PackedInt32Array()
var by := PackedInt32Array()
var state := PackedByteArray()
var build_left := PackedFloat32Array()   ## worker-days left on a site
var workers := PackedInt32Array()        ## assigned workers (or builders on a site)
var progress := PackedFloat32Array()     ## production progress in batches
var level := PackedByteArray()           ## house level 1..4
var household := PackedInt32Array()      ## house: household id or -1
var access := PackedInt32Array()         ## road tile index or -1
var flags := PackedInt32Array()
var fa := PackedFloat32Array()           ## field: sown share; house: unused
var fb := PackedFloat32Array()           ## field: crop growth 0..1
var fc := PackedFloat32Array()           ## field: harvested share
var need_days := PackedInt32Array()      ## house: days its next level's needs were met (+) or its own unmet (-)
var built_day := PackedInt32Array()
var occ := PackedInt32Array()            ## tile -> building id, -1 free
var free_list := PackedInt32Array()
var revision: int = 0
var map_w: int = 0


func setup(w: int, h: int) -> void:
	map_w = w
	occ = PackedInt32Array()
	occ.resize(w * h)
	occ.fill(-1)


func capacity() -> int:
	return types.size()


func alive(id: int) -> bool:
	return id >= 0 and id < types.size() and types[id] >= 0


func add(type: int, x: int, y: int, day: int, as_site: bool) -> int:
	var id: int
	if free_list.size() > 0:
		id = free_list[free_list.size() - 1]
		free_list.resize(free_list.size() - 1)
	else:
		id = types.size()
		types.append(0)
		bx.append(0)
		by.append(0)
		household.append(0)
		access.append(0)
		flags.append(0)
		workers.append(0)
		need_days.append(0)
		built_day.append(0)
		build_left.append(0.0)
		progress.append(0.0)
		fa.append(0.0)
		fb.append(0.0)
		fc.append(0.0)
		state.append(0)
		level.append(0)
	var d := KDefs.building(type)
	types[id] = type
	bx[id] = x
	by[id] = y
	state[id] = ST_SITE if as_site and float(d["build"]) > 0.0 else ST_ACTIVE
	build_left[id] = float(d["build"]) if state[id] == ST_SITE else 0.0
	workers[id] = 0
	progress[id] = 0.0
	level[id] = 1 if type == KDefs.B_HOUSE else 0
	household[id] = -1
	access[id] = -1
	flags[id] = 0
	fa[id] = 0.0
	fb[id] = 0.0
	fc[id] = 0.0
	need_days[id] = 0
	built_day[id] = day
	for yy in range(y, y + int(d["h"])):
		for xx in range(x, x + int(d["w"])):
			occ[yy * map_w + xx] = id
	revision += 1
	return id


func remove(id: int) -> void:
	var d := KDefs.building(types[id])
	for yy in range(by[id], by[id] + int(d["h"])):
		for xx in range(bx[id], bx[id] + int(d["w"])):
			occ[yy * map_w + xx] = -1
	types[id] = -1
	household[id] = -1
	workers[id] = 0
	free_list.append(id)
	revision += 1


func rect(id: int) -> Rect2i:
	var d := KDefs.building(types[id])
	return Rect2i(bx[id], by[id], int(d["w"]), int(d["h"]))


func center(id: int) -> Vector2:
	var r := rect(id)
	return Vector2(r.position) + Vector2(r.size) * 0.5


func job_slots(id: int) -> int:
	if types[id] < 0:
		return 0
	if state[id] == ST_SITE:
		return KDefs.SITE_BUILDERS
	return int(KDefs.building(types[id])["workers"])


## Ids of live buildings of a type, active only unless include_sites.
func of_type(type: int, include_sites: bool = false) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in types.size():
		if types[id] == type and (include_sites or state[id] == ST_ACTIVE):
			out.append(id)
	return out


func count_type(type: int, include_sites: bool = false) -> int:
	var c := 0
	for id in types.size():
		if types[id] == type and (include_sites or state[id] == ST_ACTIVE):
			c += 1
	return c


func live_count() -> int:
	return types.size() - free_list.size()


## Rebuild the occupancy grid from the arrays (after loading).
func rebuild_occupancy(h: int) -> void:
	occ = PackedInt32Array()
	occ.resize(map_w * h)
	occ.fill(-1)
	for id in types.size():
		if types[id] < 0:
			continue
		var d := KDefs.building(types[id])
		for yy in range(by[id], by[id] + int(d["h"])):
			for xx in range(bx[id], bx[id] + int(d["w"])):
				occ[yy * map_w + xx] = id
	revision += 1
