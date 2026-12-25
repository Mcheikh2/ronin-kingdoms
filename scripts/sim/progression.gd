class_name KProgression
extends RefCounted
## Charters and the end of the game. The village claims a town charter and then a city charter by meeting
## their requirements; the city charter is the victory. The game is lost to famine, to revolt (unrest at
## 100) or when everyone has left.

const OUTCOME_NONE := 0
const OUTCOME_VICTORY := 1
const OUTCOME_FAMINE := 2
const OUTCOME_REVOLT := 3
const OUTCOME_ABANDONED := 4
const OUTCOME_TEXT: PackedStringArray = ["", "City charter granted", "Famine", "Revolt", "Abandoned"]

const FAMINE_DAYS := 30
const FAMINE_SHARE := 0.3
## A famine is hunger with the stores nearly empty; hunger beside full stores is poverty (unrest, not famine).
const FAMINE_STORE_DAYS := 6.0

var tier: int = 0                  ## 0 village, 1 town, 2 city
var outcome: int = OUTCOME_NONE
var outcome_day: int = -1
var famine_days: int = 0
var prosperous_days: int = 0       ## consecutive days with nearly everyone fed and content
var charter_days := PackedInt32Array([0, -1, -1])
var continued: bool = false        ## the player chose to keep playing after the end


## Requirements of the next charter, as rows {label, have, need, ok}.
func requirements(sim: KSim) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if tier == 0:
		rows.append(_row("Inhabitants", sim.people.population, 110))
		rows.append(_row("Cottages or better", sim.houses_at_least(2), 10))
		rows.append(_row("Market built", sim.buildings.count_type(KDefs.B_MARKET), 1))
		rows.append(_row("Gold in the treasury", int(sim.econ.gold), 300))
		rows.append(_row("Mean contentment", int(sim.mean_sat), 52))
		rows.append(_row("Days of food in store", int(sim.store_days()), 30))
	elif tier == 1:
		rows.append(_row("Inhabitants", sim.people.population, 360))
		rows.append(_row("Townhouses or better", sim.houses_at_least(3), 24))
		rows.append(_row("Burgher houses", sim.houses_at_least(4), 6))
		rows.append(_row("Chapel built", sim.buildings.count_type(KDefs.B_CHAPEL), 1))
		rows.append(_row("Gold in the treasury", int(sim.econ.gold), 1200))
		rows.append(_row("Mean contentment", int(sim.mean_sat), 60))
		rows.append(_row("Days of prosperity in a row", prosperous_days, 60))
	return rows


func _row(label: String, have: int, need: int) -> Dictionary:
	return {"label": label, "have": have, "need": need, "ok": have >= need}


func can_claim(sim: KSim) -> bool:
	if tier >= 2 or outcome != OUTCOME_NONE:
		return false
	for r in requirements(sim):
		if not r["ok"]:
			return false
	return true


## Daily checks for famine, revolt, abandonment and prosperity.
func step(sim: KSim) -> void:
	var pop := sim.people.population
	if pop > 0 and float(sim.hungry) / float(pop) >= FAMINE_SHARE and sim.food_days() < FAMINE_STORE_DAYS:
		famine_days += 1
	else:
		famine_days = maxi(0, famine_days - 2)
	if float(sim.hungry) <= float(pop) * 0.03 and sim.mean_sat >= 58.0:
		prosperous_days += 1
	else:
		prosperous_days = 0
	if outcome != OUTCOME_NONE:
		return
	if famine_days >= FAMINE_DAYS:
		_end(OUTCOME_FAMINE, sim.day)
	elif sim.politics.unrest >= 100.0:
		_end(OUTCOME_REVOLT, sim.day)
	elif pop == 0:
		_end(OUTCOME_ABANDONED, sim.day)


func _end(kind: int, day: int) -> void:
	outcome = kind
	outcome_day = day


func claim(sim: KSim) -> bool:
	if not can_claim(sim):
		return false
	tier += 1
	charter_days[tier] = sim.day
	if tier == 2:
		_end(OUTCOME_VICTORY, sim.day)
	return true


func get_state() -> PackedInt32Array:
	return PackedInt32Array([tier, outcome, outcome_day, famine_days, prosperous_days, charter_days[0],
		charter_days[1], charter_days[2], 1 if continued else 0])


func set_state(a: PackedInt32Array) -> void:
	tier = clampi(a[0], 0, 2)
	outcome = clampi(a[1], 0, 4)
	outcome_day = a[2]
	famine_days = maxi(0, a[3])
	prosperous_days = maxi(0, a[4])
	charter_days = PackedInt32Array([a[5], a[6], a[7]])
	continued = a[8] != 0
