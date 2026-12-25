class_name KPeople
extends RefCounted
## Persons and households as structs of arrays with free lists. No node per person.
## A free person slot has alive = 0; a free household slot has h_alive = 0.

const FEMALE := 0
const MALE := 1

# --- persons ---
var p_alive := PackedByteArray()
var p_birth := PackedInt32Array()        ## day of birth (negative for people born before day 0)
var p_sex := PackedByteArray()
var p_house := PackedInt32Array()        ## household id
var p_spouse := PackedInt32Array()       ## person id or -1
var p_mother := PackedInt32Array()       ## person id or -1 (may point at a dead or reused slot: check p_alive)
var p_father := PackedInt32Array()       ## person id or -1 (same caveat)
var p_job := PackedInt32Array()          ## building id or -1
var p_commute := PackedInt32Array()      ## road tiles to work, 0 if none
var p_fed := PackedFloat32Array()        ## 0..1
var p_warm := PackedFloat32Array()       ## 0..1
var p_sat := PackedFloat32Array()        ## 0..100
var p_free := PackedInt32Array()
var population: int = 0

# --- households ---
var h_alive := PackedByteArray()
var h_home := PackedInt32Array()         ## house building id, -1 while camping at the green
var h_coins := PackedFloat32Array()
var h_bread := PackedInt32Array()
var h_fish := PackedInt32Array()
var h_logs := PackedInt32Array()
var h_pottery := PackedInt32Array()
var h_ale := PackedInt32Array()
var h_members := PackedInt32Array()      ## counted each day
var h_adults := PackedInt32Array()
var h_children := PackedInt32Array()
var h_workers := PackedInt32Array()      ## employed members
var h_fed := PackedFloat32Array()        ## share of today's food need met
var h_warm := PackedFloat32Array()       ## share of today's fuel need met
var h_eat_acc := PackedFloat32Array()    ## fractional portions owed
var h_fuel_acc := PackedFloat32Array()
var h_goods_acc := PackedFloat32Array()
var h_ale_acc := PackedFloat32Array()
var h_sat := PackedFloat32Array()        ## mean satisfaction of members, yesterday
var h_low_days := PackedInt32Array()     ## consecutive days with low satisfaction
var h_camp_days := PackedInt32Array()    ## consecutive days without a home
var h_formed := PackedInt32Array()
var h_free := PackedInt32Array()
var households: int = 0


func person_capacity() -> int:
	return p_alive.size()


func household_capacity() -> int:
	return h_alive.size()


func add_household(day: int, coins: float) -> int:
	var id: int
	if h_free.size() > 0:
		id = h_free[h_free.size() - 1]
		h_free.resize(h_free.size() - 1)
	else:
		id = h_alive.size()
		h_alive.append(0)
		h_home.append(-1)
		h_coins.append(0.0)
		h_bread.append(0)
		h_fish.append(0)
		h_logs.append(0)
		h_pottery.append(0)
		h_ale.append(0)
		h_members.append(0)
		h_adults.append(0)
		h_children.append(0)
		h_workers.append(0)
		h_fed.append(0.0)
		h_warm.append(0.0)
		h_eat_acc.append(0.0)
		h_fuel_acc.append(0.0)
		h_goods_acc.append(0.0)
		h_ale_acc.append(0.0)
		h_sat.append(0.0)
		h_low_days.append(0)
		h_camp_days.append(0)
		h_formed.append(0)
	h_alive[id] = 1
	h_home[id] = -1
	h_coins[id] = coins
	h_bread[id] = 0
	h_fish[id] = 0
	h_logs[id] = 0
	h_pottery[id] = 0
	h_ale[id] = 0
	h_members[id] = 0
	h_adults[id] = 0
	h_children[id] = 0
	h_workers[id] = 0
	h_fed[id] = 1.0
	h_warm[id] = 1.0
	h_eat_acc[id] = 0.0
	h_fuel_acc[id] = 0.0
	h_goods_acc[id] = 0.0
	h_ale_acc[id] = 0.0
	h_sat[id] = 60.0
	h_low_days[id] = 0
	h_camp_days[id] = 0
	h_formed[id] = day
	households += 1
	return id


func remove_household(id: int) -> void:
	h_alive[id] = 0
	h_home[id] = -1
	h_members[id] = 0
	h_free.append(id)
	households -= 1


func add_person(household_id: int, birth_day: int, sex: int, mother: int, father: int, sat: float) -> int:
	var id: int
	if p_free.size() > 0:
		id = p_free[p_free.size() - 1]
		p_free.resize(p_free.size() - 1)
	else:
		id = p_alive.size()
		p_alive.append(0)
		p_birth.append(0)
		p_sex.append(0)
		p_house.append(-1)
		p_spouse.append(-1)
		p_mother.append(-1)
		p_father.append(-1)
		p_job.append(-1)
		p_commute.append(0)
		p_fed.append(1.0)
		p_warm.append(1.0)
		p_sat.append(60.0)
	p_alive[id] = 1
	p_birth[id] = birth_day
	p_sex[id] = sex
	p_house[id] = household_id
	p_spouse[id] = -1
	p_mother[id] = mother
	p_father[id] = father
	p_job[id] = -1
	p_commute[id] = 0
	p_fed[id] = 1.0
	p_warm[id] = 1.0
	p_sat[id] = sat
	population += 1
	return id


## Remove a person; the caller fixes job counts. Clears the spouse link.
func remove_person(id: int) -> void:
	var s := p_spouse[id]
	if s >= 0 and s < p_alive.size() and p_alive[s] == 1 and p_spouse[s] == id:
		p_spouse[s] = -1
	p_alive[id] = 0
	p_spouse[id] = -1
	p_job[id] = -1
	p_house[id] = -1
	p_free.append(id)
	population -= 1


func age_years(id: int, day: int) -> int:
	return (day - p_birth[id]) / KDefs.DAYS_PER_YEAR


## Living members of a household, in id order.
func members_of(household_id: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in p_alive.size():
		if p_alive[i] == 1 and p_house[i] == household_id:
			out.append(i)
	return out
