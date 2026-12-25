class_name KPolitics
extends RefCounted
## The town council: four factions with approval and seats, the tax and wage policy, timed modifiers,
## unrest and strikes, and a deck of petitions and events. An event is offered as a card with options;
## the player (or the autoplay) picks one and KSim applies its effects. The deck is data: each event has an
## eligibility rule and options built from the current state, so the numbers on the card are the numbers
## that will be applied.

const EVENT_IDS: PackedStringArray = ["seed_grain", "newcomers", "bread_price", "wage_demand", "toll", "chapel_friar",
	"rats", "hard_winter", "flood_relief", "fair", "treaty", "bandits", "duke_tax", "fever", "monopoly", "poor_relief"]

var approval := PackedFloat32Array([62.0, 62.0, 62.0, 62.0])
var seats := PackedInt32Array([3, 3, 1, 5])
var tax_level: int = 1
var wage_level: int = 1
var unrest: float = 0.0
var strike_until := PackedInt32Array([0, 0, 0, 0])
var strike_cooldown := PackedInt32Array([0, 0, 0, 0])
var policies: Dictionary = {}          ## name -> int (toll, relief)
var modifiers: Array[Dictionary] = []  ## {kind, value, until, label, good, town}
var pending: Dictionary = {}           ## the event card waiting for a decision
var next_event_day: int = 16
var last_event_day: Dictionary = {}    ## id -> day it was last offered
var history: Array[Dictionary] = []    ## {day, title, choice}
var rng := RoninRng.new(1)


func setup(seed_value: int) -> void:
	rng = RoninRng.new(seed_value, 0x504F4C49)


func has_pending() -> bool:
	return not pending.is_empty()


func on_strike(faction: int, day: int) -> bool:
	return day < strike_until[faction]


## Sum of active modifiers of a kind (optionally for one good or town).
func mod_sum(kind: String, day: int, good: int = -1, town: int = -1) -> float:
	var s := 0.0
	for m in modifiers:
		if m["kind"] == kind and int(m["until"]) > day:
			if good >= 0 and int(m.get("good", -1)) != good:
				continue
			if town >= 0 and int(m.get("town", -1)) != town:
				continue
			s += float(m["value"])
	return s


func mod_active(kind: String, day: int) -> bool:
	for m in modifiers:
		if m["kind"] == kind and int(m["until"]) > day:
			return true
	return false


func add_modifier(kind: String, value: float, until_day: int, label: String, good: int = -1, town: int = -1) -> void:
	modifiers.append({"kind": kind, "value": value, "until": until_day, "label": label, "good": good, "town": town})


## Drop expired modifiers. Returns the labels of those that ended today (for the event log).
func expire(day: int) -> PackedStringArray:
	var ended: PackedStringArray = []
	var keep: Array[Dictionary] = []
	for m in modifiers:
		if int(m["until"]) > day:
			keep.append(m)
		elif String(m["label"]) != "":
			ended.append(String(m["label"]))
	modifiers = keep
	return ended


## Seats on the council of 12: the guilds by their members, the commons the rest.
func update_seats(members: PackedInt32Array, population: int) -> void:
	var total := maxi(1, population)
	var guild_seats := 0
	for f in 3:
		seats[f] = clampi(int(round(12.0 * float(members[f]) / float(total) * 1.6)), 1 if members[f] > 0 else 0, 5)
		guild_seats += seats[f]
	seats[KDefs.F_COMMONS] = maxi(2, 12 - guild_seats)


## Council support: approval weighted by seats, 0..100.
func support() -> float:
	var s := 0.0
	var n := 0
	for f in KDefs.FACTION_COUNT:
		s += approval[f] * float(seats[f])
		n += seats[f]
	return s / float(maxi(1, n))


# --- the deck ---------------------------------------------------------------------------------------

## Whether an event may be offered now.
func eligible(id: String, sim: KSim) -> bool:
	var day := sim.day
	var season := KDefs.season_of(day)
	var last := int(last_event_day.get(id, -100000))
	if day - last < 240:
		return false
	var pop := sim.people.population
	var econ := sim.econ
	match id:
		"seed_grain":
			return season == KDefs.SPRING and sim.buildings.count_type(KDefs.B_FIELD) >= 1 and econ.stock[KDefs.GRAIN] >= 40
		"newcomers":
			return pop >= 20 and sim.free_houses() >= 2
		"bread_price":
			return econ.price[KDefs.BREAD] > KDefs.GOOD_BASE_PRICE[KDefs.BREAD] * 1.45 and pop >= 30
		"wage_demand":
			return wage_level < 2 and approval[KDefs.F_CRAFTS] < 58.0 and sim.guild_members(KDefs.F_CRAFTS) >= 6
		"toll":
			return sim.buildings.count_type(KDefs.B_TRADING_POST) >= 1 and not policies.has("toll")
		"chapel_friar":
			return sim.progress.tier >= 1 and sim.buildings.count_type(KDefs.B_CHAPEL, true) == 0 and pop >= 80
		"rats":
			return econ.stock[KDefs.GRAIN] >= 200 and sim.buildings.count_type(KDefs.B_GRANARY) >= 1
		"hard_winter":
			return season == KDefs.AUTUMN and pop >= 30
		"flood_relief":
			return sim.weather.flood_end >= 0 and day - sim.weather.flood_end < 20 and day >= sim.weather.flood_end and econ.stock[KDefs.BREAD] >= 60
		"fair":
			return season == KDefs.SUMMER and pop >= 60 and econ.gold >= 80
		"treaty":
			return sim.buildings.count_type(KDefs.B_TRADING_POST) >= 1 and econ.gold >= 60
		"bandits":
			return sim.buildings.count_type(KDefs.B_TRADING_POST) >= 1 and day >= KDefs.DAYS_PER_YEAR
		"duke_tax":
			return season == KDefs.AUTUMN and day >= KDefs.DAYS_PER_YEAR and econ.gold >= 100
		"fever":
			return (season == KDefs.WINTER or season == KDefs.SPRING) and pop >= 80
		"monopoly":
			return sim.progress.tier >= 1 and sim.guild_members(KDefs.F_CRAFTS) >= 12
		"poor_relief":
			return sim.unemployed >= 8 and not policies.has("relief")
	return false


## Build the card for an event: title, text, faction and options with their effects.
func build_event(id: String, sim: KSim) -> Dictionary:
	var day := sim.day
	var econ := sim.econ
	var e := {"id": id, "day": day, "title": "", "text": "", "faction": KDefs.F_COMMONS, "options": []}
	var opts: Array[Dictionary] = []
	match id:
		"seed_grain":
			e["title"] = "Seed corn for the spring"
			e["faction"] = KDefs.F_FARMERS
			e["text"] = "The Farmers' Guild asks for forty measures of grain from the town stores to sow wider furrows. They promise a richer harvest."
			opts.append({"label": "Give forty measures", "effects": {"goods": {KDefs.GRAIN: -40}, "approval": {0: 12.0},
				"mod": {"kind": "yield_farm", "value": 0.15, "days": 120, "label": "Seed corn sown"}}})
			opts.append({"label": "Keep the stores shut", "effects": {"approval": {0: -10.0}}})
		"newcomers":
			e["title"] = "Families at the ford"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "Three families whose village burned are waiting at the ford. They ask to settle in the empty houses."
			opts.append({"label": "Welcome them", "effects": {"families": 3, "approval": {3: -3.0, 1: 4.0}}})
			opts.append({"label": "Send them on", "effects": {"approval": {3: 2.0}}})
		"bread_price":
			var cost := float(clampi(sim.people.population / 2, 30, 160))
			e["title"] = "The price of bread"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "Bread sells at %.2f gold a loaf and the Commons are angry. They ask the council to fix the price for a season." % econ.price[KDefs.BREAD]
			opts.append({"label": "Fix the price (%d gold)" % int(cost), "effects": {"gold": -cost, "approval": {3: 12.0, 2: -6.0},
				"mod": {"kind": "price_cap", "value": 1.0, "days": 30, "label": "Bread price fixed", "good": KDefs.BREAD}}})
			opts.append({"label": "Let the market decide", "effects": {"approval": {3: -10.0, 2: 4.0}, "unrest": 8.0}})
		"wage_demand":
			e["title"] = "The guilds want better pay"
			e["faction"] = KDefs.F_CRAFTS
			e["text"] = "Millers, bakers and sawyers say %s wages do not feed their families. They ask for the next rate of pay." % KDefs.WAGE_NAMES[wage_level].to_lower()
			opts.append({"label": "Raise wages to %s" % KDefs.WAGE_NAMES[mini(2, wage_level + 1)].to_lower(), "effects": {"wage": 1, "approval": {1: 15.0, 0: 6.0}}})
			opts.append({"label": "Refuse", "effects": {"approval": {1: -14.0}, "unrest": 4.0}})
		"toll":
			e["title"] = "A toll on the old road"
			e["faction"] = KDefs.F_MERCHANTS
			e["text"] = "The treasurer proposes a toll of six gold on every caravan. The Merchants' League says the neighbours will raise their prices in return."
			opts.append({"label": "Levy the toll", "effects": {"policy": {"toll": 1}, "approval": {2: -10.0, 3: 3.0}}})
			opts.append({"label": "Keep the road free", "effects": {"approval": {2: 6.0}}})
		"chapel_friar":
			e["title"] = "A friar asks for a chapel"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "A travelling friar offers to serve the town if it raises a chapel. The Commons would welcome feast days."
			opts.append({"label": "Promise a chapel within a year", "effects": {"approval": {3: 8.0},
				"mod": {"kind": "promise_chapel", "value": 1.0, "days": 120, "label": "Chapel promised"}}})
			opts.append({"label": "Not now", "effects": {"approval": {3: -5.0}}})
		"rats":
			var lost := int(econ.stock[KDefs.GRAIN] * 0.25)
			e["title"] = "Rats in the granary"
			e["faction"] = KDefs.F_FARMERS
			e["text"] = "Rats are in the grain. A ratcatcher from downriver asks thirty gold; without him the stores will lose about %d measures." % lost
			opts.append({"label": "Pay the ratcatcher (30 gold)", "effects": {"gold": -30.0}})
			opts.append({"label": "Leave it to the cats", "effects": {"goods": {KDefs.GRAIN: -lost}, "approval": {0: -6.0}}})
		"hard_winter":
			e["title"] = "An almanac warns of frost"
			e["faction"] = KDefs.F_CRAFTS
			e["text"] = "The almanac foretells a long frost. The woodcutters offer to work longer days until winter if the guilds are paid for it."
			opts.append({"label": "Pay for longer days (40 gold)", "effects": {"gold": -40.0, "approval": {1: 5.0},
				"mod": {"kind": "yield_wood", "value": 0.5, "days": 30, "label": "Woodcutters' long days"}}})
			opts.append({"label": "Trust the weather", "effects": {}})
		"flood_relief":
			e["title"] = "After the flood"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "The river has gone down, leaving mud in the low houses. The Commons ask for sixty loaves from the town stores."
			opts.append({"label": "Give sixty loaves", "effects": {"goods": {KDefs.BREAD: -60}, "approval": {3: 10.0},
				"mod": {"kind": "sat", "value": 4.0, "days": 30, "label": "Flood relief"}}})
			opts.append({"label": "Each to their own", "effects": {"approval": {3: -8.0}}})
		"fair":
			e["title"] = "A summer fair"
			e["faction"] = KDefs.F_MERCHANTS
			e["text"] = "The Merchants' League wants to hold a fair on the green: minstrels, stalls and a pig race. It costs sixty gold."
			opts.append({"label": "Hold the fair (60 gold)", "effects": {"gold": -60.0, "approval": {2: 10.0, 3: 6.0},
				"mod": {"kind": "sat", "value": 7.0, "days": 40, "label": "Fair-day cheer"}}})
			opts.append({"label": "Not this year", "effects": {"approval": {2: -6.0}}})
		"treaty":
			var town := rng.next_int(sim.trade.towns.size())
			e["title"] = "A treaty with %s" % String(sim.trade.towns[town]["name"])
			e["faction"] = KDefs.F_MERCHANTS
			e["text"] = "The reeve of %s offers better prices for a year in return for fifty gold of goodwill." % String(sim.trade.towns[town]["name"])
			opts.append({"label": "Sign (50 gold)", "effects": {"gold": -50.0, "approval": {2: 8.0},
				"mod": {"kind": "treaty", "value": 0.12, "days": 120, "label": "Treaty with %s" % String(sim.trade.towns[town]["name"]), "town": town}}})
			opts.append({"label": "Decline", "effects": {}})
		"bandits":
			e["title"] = "Bandits on the old road"
			e["faction"] = KDefs.F_MERCHANTS
			e["text"] = "Outlaws have robbed a carter on the old road. The League asks for guards; without them caravans may be lost."
			opts.append({"label": "Hire guards (50 gold)", "effects": {"gold": -50.0, "approval": {2: 6.0}}})
			opts.append({"label": "Risk it", "effects": {"approval": {2: -8.0},
				"mod": {"kind": "bandits", "value": 0.3, "days": 120, "label": "Bandits on the road"}}})
		"duke_tax":
			var due := float(int(maxf(30.0, econ.gold * 0.12)))
			e["title"] = "The duke's collector"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "The duke's tax collector has come for the yearly tribute of %d gold. Refusing would anger the duke, who controls the roads." % int(due)
			opts.append({"label": "Pay %d gold" % int(due), "effects": {"gold": -due}})
			opts.append({"label": "Refuse", "effects": {"unrest": 6.0, "approval": {3: 4.0, 2: -8.0},
				"mod": {"kind": "trade", "value": -0.15, "days": 120, "label": "The duke's displeasure"}}})
		"fever":
			e["title"] = "A fever in the lanes"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "A fever is spreading among the old and the very young. The wise woman says closing the market for ten days would slow it."
			opts.append({"label": "Close the market for ten days", "effects": {"approval": {2: -8.0, 3: 4.0},
				"mod": {"kind": "market_closed", "value": 1.0, "days": 10, "label": "Market closed"}}})
			opts.append({"label": "Keep trading", "effects": {"approval": {2: 3.0},
				"mod": {"kind": "fever", "value": 2.0, "days": 20, "label": "Fever"}}})
		"monopoly":
			e["title"] = "A guild monopoly"
			e["faction"] = KDefs.F_CRAFTS
			e["text"] = "The craft guilds ask for a charter giving them sole right to sell planks and pottery. Prices would rise."
			opts.append({"label": "Grant the charter", "effects": {"approval": {1: 15.0, 2: -10.0, 3: -4.0},
				"mod": {"kind": "monopoly", "value": 0.2, "days": 120, "label": "Guild monopoly"}}})
			opts.append({"label": "Refuse", "effects": {"approval": {1: -8.0, 2: 4.0}}})
		"poor_relief":
			e["title"] = "Alms for the jobless"
			e["faction"] = KDefs.F_COMMONS
			e["text"] = "%d people are without work. The Commons ask for a poor fund paying a coin a day to every household without a wage." % sim.unemployed
			opts.append({"label": "Open the poor fund", "effects": {"policy": {"relief": 1}, "approval": {3: 10.0, 2: -3.0}}})
			opts.append({"label": "Refuse", "effects": {"approval": {3: -8.0}, "unrest": 3.0}})
	e["options"] = opts
	return e


## Choose the next event, if one is due. Returns the card or an empty dictionary.
func maybe_offer(sim: KSim) -> Dictionary:
	if has_pending() or sim.day < next_event_day:
		return {}
	var pool: PackedStringArray = []
	for id in EVENT_IDS:
		if eligible(id, sim):
			pool.append(id)
	if pool.is_empty():
		next_event_day = sim.day + 6
		return {}
	var id: String = pool[rng.next_int(pool.size())]
	last_event_day[id] = sim.day
	pending = build_event(id, sim)
	next_event_day = sim.day + rng.range_int(26, 44)
	return pending
