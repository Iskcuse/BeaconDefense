class_name PvpRules






const FIRST_WAVE_DELAY: float = 25.0

const WAVE_BREAK: float = 15.0

const MAX_QUEUED: int = 40


const MAX_SENDS_PER_WAVE: int = 12



const INCOME_SOFTCAP: float = 150.0


const SEND_INTERVAL: float = 0.7
const SEND_DELAY: float = 2.0


const SENDS: Array[Dictionary] = [
	{"enemy": preload("res://data/enemies/fog_runner.tres"), "price": 12, "income": 3, "from_wave": 1}, 
	{"enemy": preload("res://data/enemies/fog_walker.tres"), "price": 15, "income": 3, "from_wave": 1}, 
	{"enemy": preload("res://data/enemies/fog_manta.tres"), "price": 35, "income": 7, "from_wave": 4}, 
	{"enemy": preload("res://data/enemies/fog_brute.tres"), "price": 60, "income": 12, "from_wave": 6}, 
]



static func income_gain(option: Dictionary, current_income: int) -> int:
	return maxi(1, roundi(float(option.income) * INCOME_SOFTCAP / (INCOME_SOFTCAP + maxf(current_income, 0.0))))


static func find(enemy_id: StringName) -> Dictionary:
	for option in SENDS:
		if (option.enemy as EnemyData).id == enemy_id:
			return option
	return {}




static func is_available(option: Dictionary, wave_index: int, total_waves: int = 1 << 30) -> bool:
	return wave_index + 2 >= int(option.from_wave) and wave_index + 1 < total_waves
