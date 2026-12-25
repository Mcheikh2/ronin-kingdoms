class_name KTutorial
extends RefCounted
## The reeve's notes: a short first-game guide. Each note names one thing to do and is done when the
## town shows it (a road laid, houses built, a field sown, a panel opened). Notes can be hidden at any time.

const STEPS: Array[Dictionary] = [
	{"id": "road", "title": "Lay a road",
		"text": "Six founding families camp on the green. Press R and drag from the green's road to lay a road where houses will stand. Every building must touch a road joined to the green."},
	{"id": "houses", "title": "Raise houses",
		"text": "Press H and place houses beside the road. A family moves into each finished house; families left camping too long leave the valley."},
	{"id": "fields", "title": "Sow fields",
		"text": "Press F to place fields on good soil (press V to see the soil). Fields are sown in spring and summer and harvested in autumn."},
	{"id": "wood", "title": "Fell timber",
		"text": "Houses and workshops are built from logs. Place a woodcutter (L) where the forest is thick; it replants what it fells."},
	{"id": "bread", "title": "Grain to bread",
		"text": "A mill grinds grain into flour and a bakery bakes flour into bread. Build both, then press C to see the production chains."},
	{"id": "market", "title": "Watch the market",
		"text": "Press F1 for the market. Prices rise when stores run low and fall when they fill; caravans buy and sell at the trading post."},
	{"id": "charter", "title": "Seek a charter",
		"text": "Press F3 for the charters. Meet the duke's terms to become a town, then a city. The council (F2) will call you to decide petitions; keep the guilds content."},
]

var step := 0
var hidden := false
var flags := {}
var _start_roads := -1


func reset(sim: KSim) -> void:
	step = 0
	flags = {}
	_start_roads = _road_count(sim)


func done() -> bool:
	return step >= STEPS.size()


func current() -> Dictionary:
	if hidden or done():
		return {}
	return STEPS[step]


func mark(flag: String) -> void:
	flags[flag] = true


## Advance past every note whose task the town already shows. Returns true when the note changed.
func update(sim: KSim) -> bool:
	if sim == null or done():
		return false
	if _start_roads < 0:
		_start_roads = _road_count(sim)
	var before := step
	while step < STEPS.size() and _met(String(STEPS[step]["id"]), sim):
		step += 1
	return step != before


func _met(id: String, sim: KSim) -> bool:
	var b := sim.buildings
	match id:
		"road":
			return _road_count(sim) >= _start_roads + 6
		"houses":
			return b.count_type(KDefs.B_HOUSE, true) >= 3
		"fields":
			return b.count_type(KDefs.B_FIELD, true) >= 2
		"wood":
			return b.count_type(KDefs.B_WOODCUTTER, true) >= 1
		"bread":
			return b.count_type(KDefs.B_MILL, true) >= 1 and b.count_type(KDefs.B_BAKERY, true) >= 1
		"market":
			return flags.has("market")
		"charter":
			return flags.has("charters") or sim.progress.tier >= 1
	return false


static func _road_count(sim: KSim) -> int:
	var n := 0
	for v in sim.roads.road:
		if v != 0:
			n += 1
	return n
