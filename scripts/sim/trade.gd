class_name KTrade
extends RefCounted
## Three neighbouring towns with their own prices and caravans, and the town's standing orders per good:
## import up to a level, export above a level, or neither. A caravan trades at the trading post when it
## arrives, if the post is built, staffed and joined to the old road.

const ORDER_NONE := 0
const ORDER_IMPORT := 1
const ORDER_EXPORT := 2
const CARAVAN_UNITS := 160
const TOLL_GOLD := 6.0

## Each profile: what the town sells cheaply and what it pays well for.
const PROFILES: Array[Dictionary] = [
	{"kind": "market town downriver", "cheap": [0, 3, 1], "dear": [8, 5]},
	{"kind": "quarry town in the hills", "cheap": [6, 7], "dear": [2, 9]},
	{"kind": "timber town in the forest", "cheap": [4, 5], "dear": [0, 8]},
]

var towns: Array[Dictionary] = []   ## {name, kind, days, interval, next_day, factor: PackedFloat32Array, base: PackedFloat32Array}
var orders := PackedInt32Array()
var levels := PackedInt32Array()
var caravans: Array[Dictionary] = []  ## recent caravans {day, town, bought, sold, gold, note}
var rng := RoninRng.new(1)


func setup(seed_value: int) -> void:
	rng = RoninRng.new(seed_value, 0x54524144)
	orders = PackedInt32Array()
	orders.resize(KDefs.GOOD_COUNT)
	levels = PackedInt32Array()
	levels.resize(KDefs.GOOD_COUNT)
	for g in KDefs.GOOD_COUNT:
		levels[g] = 100
	var name_rng: RandomNumberGenerator = WorldKitSeed.rng_for(seed_value, WorldKitSeed.SALT_NAMES + 31)
	var tongue = WorldKitNames.tongue_for(seed_value + 17)
	var used: Array[String] = []
	towns.clear()
	var order := [0, 1, 2]
	rng.shuffle(order)
	for k in 3:
		var prof: Dictionary = PROFILES[int(order[k])]
		var base := PackedFloat32Array()
		base.resize(KDefs.GOOD_COUNT)
		for g in KDefs.GOOD_COUNT:
			base[g] = 1.0 + rng.range_float(-0.08, 0.08)
		for g: int in prof["cheap"]:
			base[g] = 0.72 + rng.range_float(-0.05, 0.05)
		for g: int in prof["dear"]:
			base[g] = 1.38 + rng.range_float(-0.06, 0.06)
		var nm: String = WorldKitNames.make(tongue, name_rng)
		while used.has(nm):
			nm = WorldKitNames.make(tongue, name_rng)
		used.append(nm)
		towns.append({"name": nm, "kind": String(prof["kind"]), "days": rng.range_int(3, 9),
			"interval": rng.range_int(24, 34), "next_day": rng.range_int(10, 30),
			"factor": base.duplicate(), "base": base})


## What a town pays us per unit, and what it charges us, today.
func their_buy(town: int, good: int, mod: float) -> float:
	var f: float = (towns[town]["factor"] as PackedFloat32Array)[good]
	return KDefs.GOOD_BASE_PRICE[good] * f * 0.88 * (1.0 + mod)


func their_sell(town: int, good: int, mod: float) -> float:
	var f: float = (towns[town]["factor"] as PackedFloat32Array)[good]
	return KDefs.GOOD_BASE_PRICE[good] * f * 1.12 / maxf(0.5, 1.0 + mod)


## Daily: prices drift back to each town's own level.
func relax() -> void:
	for t in towns:
		var f: PackedFloat32Array = t["factor"]
		var b: PackedFloat32Array = t["base"]
		for g in KDefs.GOOD_COUNT:
			f[g] = lerpf(f[g], b[g], 0.01)
		t["factor"] = f


func set_order(good: int, mode: int, level: int) -> void:
	orders[good] = clampi(mode, 0, 2)
	levels[good] = clampi(level, 0, 5000)
