class_name KDefs
extends RefCounted
## Constants and data tables of Ronin: Kingdoms: calendar, goods, buildings, houses, factions.
## Everything balance-related lives here so a change is one row, not a new system.

# --- calendar ---------------------------------------------------------------------------------------
const DAYS_PER_SEASON := 30
const DAYS_PER_YEAR := 120
const SEASON_NAMES: PackedStringArray = ["Spring", "Summer", "Autumn", "Winter"]
const SPRING := 0
const SUMMER := 1
const AUTUMN := 2
const WINTER := 3

const ADULT_YEARS := 16
const WORK_MIN_YEARS := 15
const WORK_MAX_YEARS := 64
const ELDER_YEARS := 60
const MARRY_MIN_YEARS := 18
const MARRY_MAX_YEARS := 45
const FERTILE_MAX_YEARS := 42

# --- goods ------------------------------------------------------------------------------------------
const GRAIN := 0
const FLOUR := 1
const BREAD := 2
const FISH := 3
const LOGS := 4
const PLANKS := 5
const STONE := 6
const CLAY := 7
const POTTERY := 8
const ALE := 9
const GOOD_COUNT := 10
const GOOD_NAMES: PackedStringArray = ["Grain", "Flour", "Bread", "Fish", "Logs", "Planks", "Stone", "Clay", "Pottery", "Ale"]
const GOOD_BASE_PRICE: PackedFloat32Array = [0.6, 0.8, 1.0, 1.2, 0.5, 2.0, 1.5, 0.5, 4.0, 1.5]
## Storage class of each good: 0 = food stores (granary), 1 = materials (storehouse).
const GOOD_CLASS: PackedInt32Array = [0, 0, 0, 0, 1, 1, 1, 1, 1, 0]
## Default stock limit per good: workshops stop when the town holds this much (0 = no limit).
const DEFAULT_LIMIT: PackedInt32Array = [0, 400, 0, 0, 400, 160, 200, 150, 80, 160]
const LIMIT_MAX := 5000
const PRICE_MIN_FACTOR := 0.7
const PRICE_MAX_FACTOR := 3.0

# --- factions ---------------------------------------------------------------------------------------
const F_FARMERS := 0
const F_CRAFTS := 1
const F_MERCHANTS := 2
const F_COMMONS := 3
const FACTION_COUNT := 4
const FACTION_NAMES: PackedStringArray = ["Farmers' Guild", "Craft Guilds", "Merchants' League", "The Commons"]
const FACTION_SHORT: PackedStringArray = ["Farmers", "Crafts", "Merchants", "Commons"]

# --- policies ---------------------------------------------------------------------------------------
const TAX_NAMES: PackedStringArray = ["Light", "Fair", "Heavy"]
const TAX_FACTOR: PackedFloat32Array = [0.6, 1.0, 1.6]
## Share of savings above the keep (base + per member) taken with the hearth tax each season.
const TITHE_SHARE: PackedFloat32Array = [0.25, 0.4, 0.6]
const TITHE_KEEP_BASE := 12.0
const TITHE_KEEP_MEMBER := 5.0
const WAGE_NAMES: PackedStringArray = ["Lean", "Fair", "Generous"]
const WAGE_PER_DAY: PackedFloat32Array = [2.4, 3.0, 3.8]

# --- houses -----------------------------------------------------------------------------------------
const HOUSE_LEVEL_NAMES: PackedStringArray = ["", "Hut", "Cottage", "Townhouse", "Burgher house"]
const HOUSE_CAPACITY: PackedInt32Array = [0, 5, 7, 9, 12]
const HOUSE_HEARTH_TAX: PackedFloat32Array = [0.0, 5.0, 10.0, 20.0, 32.0]
const HOUSE_COMFORT: PackedFloat32Array = [0.0, 0.5, 0.7, 0.85, 1.0]
## Materials (good -> amount) and the household's fee to rise to each level.
const HOUSE_UPGRADE_COST: Array[Dictionary] = [{}, {}, {5: 6}, {5: 8, 6: 10}, {5: 10, 6: 16, 8: 4}]
const HOUSE_UPGRADE_FEE: PackedFloat32Array = [0.0, 0.0, 10.0, 25.0, 60.0]
## Charter tier needed for each house level.
const HOUSE_LEVEL_TIER: PackedInt32Array = [0, 0, 0, 1, 1]

# --- buildings --------------------------------------------------------------------------------------
const B_GREEN := 0
const B_HOUSE := 1
const B_FIELD := 2
const B_GRANARY := 3
const B_STOREHOUSE := 4
const B_WOODCUTTER := 5
const B_FISHER := 6
const B_MILL := 7
const B_BAKERY := 8
const B_MARKET := 9
const B_QUARRY := 10
const B_SAWMILL := 11
const B_CLAYPIT := 12
const B_KILN := 13
const B_BREWERY := 14
const B_TRADING_POST := 15
const B_WATCH := 16
const B_CHAPEL := 17
const BUILDING_COUNT := 18

const CAT_HOMES := 0
const CAT_FOOD := 1
const CAT_INDUSTRY := 2
const CAT_TOWN := 3
const CATEGORY_NAMES: PackedStringArray = ["Homes & roads", "Food", "Industry", "Town"]

## Placement rules.
const RULE_NONE := 0
const RULE_WATER := 1    ## must touch river or lake
const RULE_STONE := 2    ## stone under or beside the footprint
const RULE_CLAY := 3     ## clay under or beside the footprint
const RULE_FOREST := 4   ## standing forest within reach

## One row per building type. Keys:
## name, w, h, tier, cat, cost {good: n}, gold, build (worker-days), workers, faction, rule,
## inp {good: n} and out {good: n} per batch, rate (batches per worker-day), store [food, materials],
## reach (road tiles for markets, radius in tiles for watch and chapel), key (hotkey), desc.
const BUILDINGS: Array[Dictionary] = [
	{"name": "Village Green", "w": 3, "h": 3, "tier": 99, "cat": CAT_TOWN, "cost": {}, "gold": 0, "build": 0.0,
		"workers": 0, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [1000, 600], "reach": 26, "key": "", "desc": "Where the first families camp. Stores goods and serves as a small market."},
	{"name": "House", "w": 2, "h": 2, "tier": 0, "cat": CAT_HOMES, "cost": {4: 8}, "gold": 5, "build": 6.0,
		"workers": 0, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 0], "reach": 0, "key": "H", "desc": "A hut for one family. Rises to cottage, townhouse and burgher house as its needs are met."},
	{"name": "Field", "w": 3, "h": 3, "tier": 0, "cat": CAT_FOOD, "cost": {4: 4}, "gold": 5, "build": 4.0,
		"workers": 1, "faction": F_FARMERS, "rule": RULE_NONE, "inp": {}, "out": {0: 1}, "rate": 0.0,
		"store": [0, 0], "reach": 0, "key": "F", "desc": "Sown in spring, grown in summer, harvested in autumn. Yield follows fertility and weather."},
	{"name": "Granary", "w": 2, "h": 2, "tier": 0, "cat": CAT_FOOD, "cost": {4: 20, 5: 10, 6: 10}, "gold": 40, "build": 20.0,
		"workers": 0, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [1500, 0], "reach": 0, "key": "G", "desc": "Stores grain, flour, bread, fish and ale."},
	{"name": "Storehouse", "w": 2, "h": 2, "tier": 0, "cat": CAT_INDUSTRY, "cost": {4: 20, 5: 10}, "gold": 15, "build": 16.0,
		"workers": 0, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 1000], "reach": 0, "key": "B", "desc": "Stores logs, planks, stone, clay and pottery."},
	{"name": "Woodcutter", "w": 2, "h": 2, "tier": 0, "cat": CAT_INDUSTRY, "cost": {4: 10}, "gold": 10, "build": 8.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_FOREST, "inp": {}, "out": {4: 1}, "rate": 3.0,
		"store": [0, 0], "reach": 6, "key": "L", "desc": "Fells trees within six tiles and replants what it fells; the forest grows back."},
	{"name": "Fisher", "w": 2, "h": 2, "tier": 0, "cat": CAT_FOOD, "cost": {4: 10, 5: 5}, "gold": 10, "build": 8.0,
		"workers": 2, "faction": F_FARMERS, "rule": RULE_WATER, "inp": {}, "out": {3: 1}, "rate": 4.0,
		"store": [0, 0], "reach": 0, "key": "N", "desc": "Fishes the river. Ice cuts the catch in winter."},
	{"name": "Mill", "w": 2, "h": 2, "tier": 0, "cat": CAT_FOOD, "cost": {4: 15, 5: 15, 6: 10}, "gold": 50, "build": 20.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_NONE, "inp": {0: 2}, "out": {1: 2}, "rate": 5.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Grinds grain into flour."},
	{"name": "Bakery", "w": 2, "h": 2, "tier": 0, "cat": CAT_FOOD, "cost": {4: 10, 5: 10, 6: 15}, "gold": 40, "build": 18.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_NONE, "inp": {1: 10, 4: 1}, "out": {2: 20}, "rate": 1.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Bakes flour into bread, burning logs."},
	{"name": "Market", "w": 3, "h": 3, "tier": 0, "cat": CAT_TOWN, "cost": {4: 20, 5: 20, 6: 10}, "gold": 60, "build": 24.0,
		"workers": 2, "faction": F_MERCHANTS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 0], "reach": 34, "key": "M", "desc": "Sells food and goods to every home within reach along the roads."},
	{"name": "Quarry", "w": 2, "h": 2, "tier": 0, "cat": CAT_INDUSTRY, "cost": {4: 12}, "gold": 12, "build": 10.0,
		"workers": 3, "faction": F_CRAFTS, "rule": RULE_STONE, "inp": {}, "out": {6: 1}, "rate": 1.5,
		"store": [0, 0], "reach": 0, "key": "Q", "desc": "Cuts stone where the rock shows."},
	{"name": "Sawmill", "w": 2, "h": 2, "tier": 0, "cat": CAT_INDUSTRY, "cost": {4: 20, 6: 10}, "gold": 40, "build": 16.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_NONE, "inp": {4: 3}, "out": {5: 2}, "rate": 1.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Saws logs into planks."},
	{"name": "Clay pit", "w": 2, "h": 2, "tier": 1, "cat": CAT_INDUSTRY, "cost": {4: 10, 5: 5}, "gold": 12, "build": 8.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_CLAY, "inp": {}, "out": {7: 1}, "rate": 3.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Digs clay from the river banks."},
	{"name": "Kiln", "w": 2, "h": 2, "tier": 1, "cat": CAT_INDUSTRY, "cost": {5: 10, 6: 20}, "gold": 50, "build": 18.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_NONE, "inp": {7: 2, 4: 1}, "out": {8: 2}, "rate": 1.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Fires clay into pottery, burning logs."},
	{"name": "Brewery", "w": 2, "h": 2, "tier": 1, "cat": CAT_FOOD, "cost": {5: 15, 6: 15}, "gold": 60, "build": 20.0,
		"workers": 2, "faction": F_CRAFTS, "rule": RULE_NONE, "inp": {0: 3}, "out": {9: 3}, "rate": 1.0,
		"store": [0, 0], "reach": 0, "key": "", "desc": "Brews ale from grain."},
	{"name": "Trading post", "w": 3, "h": 3, "tier": 0, "cat": CAT_TOWN, "cost": {4: 20, 5: 25, 6: 15}, "gold": 80, "build": 26.0,
		"workers": 2, "faction": F_MERCHANTS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 0], "reach": 0, "key": "T", "desc": "Receives caravans from the neighbouring towns. Needs a road to the valley's old road."},
	{"name": "Watch house", "w": 2, "h": 2, "tier": 1, "cat": CAT_TOWN, "cost": {5: 10, 6: 20}, "gold": 50, "build": 18.0,
		"workers": 2, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 0], "reach": 14, "key": "", "desc": "Keeps the peace within fourteen tiles."},
	{"name": "Chapel", "w": 3, "h": 3, "tier": 1, "cat": CAT_TOWN, "cost": {5: 20, 6: 40}, "gold": 120, "build": 40.0,
		"workers": 1, "faction": F_COMMONS, "rule": RULE_NONE, "inp": {}, "out": {}, "rate": 0.0,
		"store": [0, 0], "reach": 18, "key": "", "desc": "A place of rest and feast days within eighteen tiles."},
]

const TIER_NAMES: PackedStringArray = ["Village", "Town", "City"]

# --- roads --------------------------------------------------------------------------------------------
const ROAD_GOLD := 1
const BRIDGE_PLANKS := 4
const BRIDGE_GOLD := 5

# --- ground classes (terrain) -------------------------------------------------------------------------
const G_MEADOW := 0
const G_FOREST := 1
const G_ROCK := 2
const G_WATER := 3
const G_MARSH := 4
const G_HEATH := 5
const GROUND_NAMES: PackedStringArray = ["Meadow", "Forest", "Rock", "Water", "Marsh", "Heath"]

## Builders per construction site.
const SITE_BUILDERS := 3
## Commute limit along roads, in tiles.
const MAX_COMMUTE := 90
## Storage must be within this road distance of a producer.
const STORAGE_REACH := 90


static func building(type: int) -> Dictionary:
	return BUILDINGS[type]


static func year_of(day: int) -> int:
	return day / DAYS_PER_YEAR + 1


static func season_of(day: int) -> int:
	return (day % DAYS_PER_YEAR) / DAYS_PER_SEASON


static func day_in_season(day: int) -> int:
	return day % DAYS_PER_SEASON


static func date_text(day: int) -> String:
	return "%s %d, Year %d" % [SEASON_NAMES[season_of(day)], day_in_season(day) + 1, year_of(day)]


static func cost_text(type: int) -> String:
	var d := BUILDINGS[type]
	var parts: PackedStringArray = []
	var cost: Dictionary = d["cost"]
	for g: int in cost:
		parts.append("%d %s" % [int(cost[g]), GOOD_NAMES[g].to_lower()])
	if int(d["gold"]) > 0:
		parts.append("%d gold" % int(d["gold"]))
	return ", ".join(parts) if not parts.is_empty() else "free"
