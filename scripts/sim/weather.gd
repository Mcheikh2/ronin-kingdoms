class_name KWeather
extends RefCounted
## Seasons and weather. Each day gets a weather state from a seeded Markov chain per season; seasons roll
## for a spring flood, a summer drought and a harsh winter. Everything is drawn from this object's own
## RoninRng stream, whose state is saved.

const CLEAR := 0
const CLOUDY := 1
const RAIN := 2
const STORM := 3
const SNOW := 4
const NAMES: PackedStringArray = ["Clear", "Overcast", "Rain", "Storm", "Snow"]

## Transition weights from each state, per season: rows CLEAR, CLOUDY, RAIN, STORM, SNOW.
const MARKOV: Array = [
	# spring
	[[5, 3, 2, 0, 0], [3, 4, 3, 0, 0], [2, 3, 4, 1, 0], [1, 3, 4, 2, 0], [2, 3, 3, 0, 2]],
	# summer
	[[7, 2, 1, 0, 0], [4, 3, 2, 1, 0], [3, 3, 3, 1, 0], [3, 3, 2, 2, 0], [5, 3, 2, 0, 0]],
	# autumn
	[[4, 4, 2, 0, 0], [2, 4, 3, 1, 0], [1, 3, 4, 2, 0], [1, 3, 3, 3, 0], [2, 3, 3, 0, 2]],
	# winter
	[[4, 4, 0, 0, 2], [2, 4, 1, 0, 3], [1, 3, 2, 0, 4], [1, 2, 1, 1, 5], [1, 3, 0, 1, 5]],
]
const SEASON_TEMP: PackedFloat32Array = [9.0, 18.0, 10.0, -1.0]

var rng := RoninRng.new(1)
var today: int = CLEAR
var temp_c: float = 9.0
var snow: float = 0.0             ## snow cover 0..1
var wet: float = 0.3              ## soil wetness 0..1 (rain raises, sun dries)
var flood_start: int = -1
var flood_end: int = -1
var drought_start: int = -1
var drought_end: int = -1
var harsh_winter: bool = false
var last_harsh: bool = false
var floods: int = 0
var droughts: int = 0


func setup(seed_value: int) -> void:
	rng = RoninRng.new(seed_value, 0x57454154)


func flooding(day: int) -> bool:
	return flood_start >= 0 and day >= flood_start and day < flood_end


func drought(day: int) -> bool:
	return drought_start >= 0 and day >= drought_start and day < drought_end


## Advance to `day` (called once per day, in order).
func step(day: int) -> void:
	var season := KDefs.season_of(day)
	if KDefs.day_in_season(day) == 0:
		_season_start(day, season)
	var row: Array = MARKOV[season][today]
	var total := 0
	for v: int in row:
		total += v
	var r := rng.next_int(total)
	var next := 0
	for k in row.size():
		r -= int(row[k])
		if r < 0:
			next = k
			break
	if drought(day) and (next == RAIN or next == STORM):
		next = CLEAR if rng.chance(0.6) else CLOUDY
	if season == KDefs.SPRING and flooding(day) and next == CLEAR:
		next = RAIN
	today = next
	var base := SEASON_TEMP[season]
	if season == KDefs.WINTER and harsh_winter:
		base -= 6.0
	if drought(day):
		base += 4.0
	temp_c = base + rng.range_float(-4.0, 4.0)
	if today == SNOW and temp_c >= 1.5:
		today = RAIN
	elif (today == RAIN or today == STORM) and temp_c < 0.5:
		today = SNOW
	match today:
		RAIN, STORM:
			wet = minf(1.0, wet + 0.25)
		SNOW:
			wet = minf(1.0, wet + 0.05)
		_:
			wet = maxf(0.0, wet - (0.12 if season == KDefs.SUMMER else 0.06))
	if today == SNOW:
		snow = minf(1.0, snow + 0.3)
	elif temp_c > 1.0:
		snow = maxf(0.0, snow - (0.12 if season != KDefs.WINTER else 0.04))


func _season_start(day: int, season: int) -> void:
	match season:
		KDefs.SPRING:
			var chance := 0.16 + (0.18 if last_harsh else 0.0)
			if rng.chance(chance):
				flood_start = day + rng.range_int(4, 14)
				flood_end = flood_start + rng.range_int(6, 11)
				floods += 1
		KDefs.SUMMER:
			if rng.chance(0.2):
				drought_start = day + rng.range_int(0, 8)
				drought_end = drought_start + rng.range_int(16, 30)
				droughts += 1
		KDefs.WINTER:
			harsh_winter = rng.chance(0.22)
			last_harsh = harsh_winter
		KDefs.AUTUMN:
			harsh_winter = false


## Multiplier on crop growth today.
func growth_factor(day: int) -> float:
	if drought(day):
		return 0.2
	match today:
		RAIN:
			return 1.25
		CLOUDY:
			return 1.05
		STORM:
			return 0.8
	return 0.95 + wet * 0.2


## Multiplier on outdoor work (sowing, harvest, building) today.
func work_factor() -> float:
	match today:
		STORM:
			return 0.4
		SNOW:
			return 0.6
		RAIN:
			return 0.85
	return 1.0


## Multiplier on the fishing catch today.
func fish_factor(day: int) -> float:
	var season := KDefs.season_of(day)
	var f := 1.0
	if season == KDefs.WINTER:
		f = 0.25 if harsh_winter else 0.45
	elif season == KDefs.SUMMER:
		f = 1.1
	if drought(day):
		f *= 0.7
	if today == STORM:
		f *= 0.5
	return f


## Logs a household burns per day, before its size is counted.
func fuel_rate(day: int) -> float:
	match KDefs.season_of(day):
		KDefs.SPRING:
			return 0.08
		KDefs.SUMMER:
			return 0.04
		KDefs.AUTUMN:
			return 0.16
	return 0.5 if harsh_winter else 0.34


func describe(day: int) -> String:
	var s := NAMES[today]
	if drought(day):
		s += ", drought"
	if flooding(day):
		s += ", flood"
	if KDefs.season_of(day) == KDefs.WINTER and harsh_winter:
		s += ", hard frost"
	return "%s, %d°C" % [s, int(round(temp_c))]


func get_state() -> PackedFloat64Array:
	return PackedFloat64Array([today, temp_c, snow, wet, flood_start, flood_end, drought_start, drought_end,
		1 if harsh_winter else 0, 1 if last_harsh else 0, floods, droughts])


func set_state(a: PackedFloat64Array) -> void:
	today = clampi(int(a[0]), 0, 4)
	temp_c = a[1]
	snow = a[2]
	wet = a[3]
	flood_start = int(a[4])
	flood_end = int(a[5])
	drought_start = int(a[6])
	drought_end = int(a[7])
	harsh_winter = a[8] != 0.0
	last_harsh = a[9] != 0.0
	floods = int(a[10])
	droughts = int(a[11])
