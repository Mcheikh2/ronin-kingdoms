class_name KEconomy
extends RefCounted
## Town stock per good (whole units), storage capacity per class, prices from supply and demand, the
## treasury, and a ledger through which every unit and coin passes. The ledger is what the conservation
## tests check: stock = start + produced - consumed - sold - built + imported - exported - lost + returned.

# Goods ledger rows.
const L_START := 0      ## stock at the start of the game
const L_PRODUCED := 1   ## made by a workplace
const L_CONSUMED := 2   ## used as a workplace input
const L_SOLD := 3       ## moved from town stock into a household pantry
const L_BUILT := 4      ## spent on construction and house upgrades
const L_IMPORTED := 5
const L_EXPORTED := 6
const L_LOST := 7       ## rats, floods, decisions
const L_RETURNED := 8   ## pantry of a household that died out, back to town stock
const L_EATEN := 9      ## household side: eaten, burnt, broken or drunk
const L_EMIGRATED := 10 ## household side: carried away by leaving families
const L_ROWS := 11

# Gold ledger rows (running totals, plus the current and last season for the UI).
const G_WAGES := 0
const G_TAXES := 1
const G_SALES := 2
const G_EXPORTS := 3
const G_IMPORTS := 4
const G_BUILD := 5
const G_EVENTS := 6
const G_FEES := 7
const G_TOLLS := 8
const G_RELIEF := 9
const G_INHERIT := 10
const G_DUES := 11      ## country folk trading at the town's markets pay dues: money from outside the valley
const G_ROWS := 12
const GOLD_NAMES: PackedStringArray = ["Wages", "Hearth tax", "Market sales", "Exports", "Imports", "Construction",
	"Council", "Upgrade fees", "Tolls", "Poor relief", "Inheritance", "Market dues"]
const GOLD_SIGN: PackedInt32Array = [-1, 1, 1, 1, -1, -1, 0, 1, 1, -1, 1, 1]

## Days of stock the market treats as "enough": less raises prices, more lowers them.
const TARGET_COVER_DAYS := 30.0
const PRICE_ELASTICITY := 0.55
const PRICE_SPEED := 0.08

var stock := PackedInt32Array()
var ledger: Array[PackedInt32Array] = []
var price := PackedFloat32Array()
var demand := PackedFloat32Array()       ## units a day, smoothed
var requested := PackedFloat32Array()    ## units asked for today
var cap := PackedInt32Array([0, 0])      ## storage capacity per class
var gold: float = 0.0
var gold_total := PackedFloat64Array()
var gold_season := PackedFloat64Array()
var gold_last_season := PackedFloat64Array()
## Price ceiling factor per good set by council decisions (0 = none).
var price_cap := PackedFloat32Array()
## Stock limit per good set by the player: workshops making it stop at this stock (0 = none).
var limit := PackedInt32Array()


func setup() -> void:
	stock = PackedInt32Array()
	stock.resize(KDefs.GOOD_COUNT)
	ledger.clear()
	for r in L_ROWS:
		var row := PackedInt32Array()
		row.resize(KDefs.GOOD_COUNT)
		ledger.append(row)
	price = KDefs.GOOD_BASE_PRICE.duplicate()
	demand = PackedFloat32Array()
	demand.resize(KDefs.GOOD_COUNT)
	requested = PackedFloat32Array()
	requested.resize(KDefs.GOOD_COUNT)
	price_cap = PackedFloat32Array()
	price_cap.resize(KDefs.GOOD_COUNT)
	limit = KDefs.DEFAULT_LIMIT.duplicate()
	gold_total = PackedFloat64Array()
	gold_total.resize(G_ROWS)
	gold_season = PackedFloat64Array()
	gold_season.resize(G_ROWS)
	gold_last_season = PackedFloat64Array()
	gold_last_season.resize(G_ROWS)


func start_stock(good: int, n: int) -> void:
	stock[good] += n
	ledger[L_START][good] += n


func at_limit(good: int) -> bool:
	return limit[good] > 0 and stock[good] >= limit[good]


func class_used(c: int) -> int:
	var s := 0
	for g in KDefs.GOOD_COUNT:
		if KDefs.GOOD_CLASS[g] == c:
			s += stock[g]
	return s


## Free storage for a good's class (never negative).
func space_for(good: int) -> int:
	var c := KDefs.GOOD_CLASS[good]
	return maxi(0, cap[c] - class_used(c))


## Add units to town stock through a ledger row. The caller checks space when it matters.
func put(good: int, n: int, row: int) -> void:
	if n <= 0:
		return
	stock[good] += n
	ledger[row][good] += n


## Take up to n units from town stock through a ledger row; returns units taken.
func take(good: int, n: int, row: int) -> int:
	var t := mini(n, stock[good])
	if t <= 0:
		return 0
	stock[good] -= t
	ledger[row][good] += t
	return t


func has_all(cost: Dictionary, times: int = 1) -> bool:
	for g: int in cost:
		if stock[g] < int(cost[g]) * times:
			return false
	return true


## Spend a {good: n} cost through a ledger row (the caller checked has_all).
func spend(cost: Dictionary, row: int, times: int = 1) -> void:
	for g: int in cost:
		take(g, int(cost[g]) * times, row)


## Household side of the ledger (pantries are outside town stock).
func household_row(good: int, n: int, row: int) -> void:
	if n > 0:
		ledger[row][good] += n


func gold_flow(row: int, amount: float) -> void:
	gold += amount
	gold_total[row] += amount
	gold_season[row] += amount


func end_season() -> void:
	gold_last_season = gold_season.duplicate()
	gold_season.fill(0.0)


func request(good: int, n: float) -> void:
	if n > 0.0:
		requested[good] += n


## Smooth today's requests into demand and move prices towards the supply-and-demand target.
func update_prices() -> void:
	for g in KDefs.GOOD_COUNT:
		demand[g] = demand[g] * 0.93 + requested[g] * 0.07
		requested[g] = 0.0
		price[g] = lerpf(price[g], target_price(g), PRICE_SPEED)
		if price_cap[g] > 0.0:
			price[g] = minf(price[g], KDefs.GOOD_BASE_PRICE[g] * price_cap[g])


## The price the market moves towards: base price scaled by how many days of demand are in stock.
func target_price(g: int) -> float:
	var d := maxf(demand[g], 0.25)
	var cover := float(stock[g]) / d
	var factor := pow(maxf(cover, 0.5) / TARGET_COVER_DAYS, -PRICE_ELASTICITY)
	return KDefs.GOOD_BASE_PRICE[g] * clampf(factor, KDefs.PRICE_MIN_FACTOR, KDefs.PRICE_MAX_FACTOR)


## Town stock implied by the ledger for one good (the conservation check).
func ledger_stock(g: int) -> int:
	return (ledger[L_START][g] + ledger[L_PRODUCED][g] - ledger[L_CONSUMED][g] - ledger[L_SOLD][g]
		- ledger[L_BUILT][g] + ledger[L_IMPORTED][g] - ledger[L_EXPORTED][g] - ledger[L_LOST][g]
		+ ledger[L_RETURNED][g])


## Units held in pantries implied by the ledger (sold - eaten - emigrated - returned).
func ledger_pantries(g: int) -> int:
	return ledger[L_SOLD][g] - ledger[L_EATEN][g] - ledger[L_EMIGRATED][g] - ledger[L_RETURNED][g]
