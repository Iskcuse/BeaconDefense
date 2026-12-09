class_name Journal












const TRIAL_PEARLS: int = 5
const SIGN_SLOTS: int = 2

const TRIALS: Dictionary = {
	&"level_01": [[&"no_tower", &"frost_bell"], [&"max_towers", 8], [&"no_leak", &"fog_brute"]], 
	&"level_04": [[&"no_tower", &"rocket"], [&"max_towers", 8], [&"no_leak", &"fog_manta"]], 
	&"level_02": [[&"no_tower", &"trap"], [&"max_towers", 8], [&"no_leak", &"fog_wisp"]], 
	&"level_05": [[&"no_tower", &"rocket"], [&"max_towers", 8], [&"no_leak", &"fog_shellback"]], 
	&"level_03": [[&"no_tower", &"frost_bell"], [&"max_towers", 8], [&"no_leak", &"fog_colossus"]], 
	&"level_06": [[&"no_tower", &"trap"], [&"max_towers", 9], [&"no_leak", &"fog_brute"]], 
	&"level_07": [[&"no_tower", &"mortar"], [&"max_towers", 9], [&"no_leak", &"fog_wisp"]], 
	&"level_08": [[&"no_tower", &"rocket"], [&"max_towers", 9], [&"no_leak", &"fog_shellback"]], 
	&"level_09": [[&"no_tower", &"frost_bell"], [&"max_towers", 9], [&"no_leak", &"fog_manta"]], 
	&"level_10": [[&"no_tower", &"trap"], [&"max_towers", 9], [&"no_leak", &"fog_colossus"]], 
	&"level_11": [[&"no_tower", &"mortar"], [&"max_towers", 10], [&"no_leak", &"fog_runner"]], 
	&"level_12": [[&"no_tower", &"rocket"], [&"max_towers", 10], [&"no_leak", &"fog_brute"]], 
	&"level_13": [[&"no_tower", &"frost_bell"], [&"max_towers", 10], [&"no_leak", &"fog_manta"]], 
	&"level_14": [[&"no_tower", &"trap"], [&"max_towers", 10], [&"no_leak", &"fog_shellback"]], 
	&"level_15": [[&"no_tower", &"harpooner"], [&"max_towers", 10], [&"no_leak", &"fog_colossus"]], 
}

const SIGNS: Array[Dictionary] = [
	{"id": &"stockpiler", "name": "Запасливый", "cost": 30, 
		"desc": "+$100 на старте, но бонус за волну на 5% меньше."}, 
	{"id": &"trader", "name": "Скупщик", "cost": 30, 
		"desc": "Продажа возвращает 85% вместо 70%, но ранний вызов волны не даёт бонуса."}, 
	{"id": &"lamplighter", "name": "Фонарщик", "cost": 40, 
		"desc": "Маяк и фонари светят на 16 дальше, но луч маяка заряжается на 40 с дольше."}, 
	{"id": &"keeper", "name": "Смотритель", "cost": 45, 
		"desc": "Луч маяка заряжается вдвое быстрее, но на старте на $100 меньше."}, 
	{"id": &"signalman", "name": "Сигнальщик", "cost": 45, 
		"desc": "Бонус за ранний вызов вдвое больше, но отсчёт до волны на 30% короче."}, 
	{"id": &"fisher", "name": "Рыбак", "cost": 50, 
		"desc": "Летуны приносят вдвое больше денег, наземные враги — на 10% меньше."}, 
]


const STOCKPILER_MONEY: int = 100
const STOCKPILER_BONUS: float = 0.95
const TRADER_SELL: float = 0.85
const LAMPLIGHTER_LIGHT: float = 16.0
const LAMPLIGHTER_BEAM: float = 40.0
const KEEPER_BEAM: float = 0.5
const KEEPER_MONEY: int = -100
const SIGNALMAN_EARLY: float = 2.0
const SIGNALMAN_DELAY: float = 0.7
const FISHER_AIR: float = 2.0
const FISHER_GROUND: float = 0.9

const ENEMY_NAMES_GEN: Dictionary = {
	&"fog_walker": "Туманника", &"fog_runner": "Бегуна", &"fog_brute": "Глыбы", &"fog_manta": "Ската", 
	&"fog_wisp": "Призрака", &"fog_shellback": "Ракушника", &"fog_colossus": "Колосса", 
	&"fog_bubbler": "Пузырника", &"fog_hopper": "Прыгуна", &"fog_rime": "Инеевика", &"fog_snowball": "Снежного кома", 
	&"fog_phoenix": "Феникса", &"fog_ember": "Тлеющего", &"fog_armadillo": "Броненосца", &"fog_stonethrower": "Каменщика", &"fog_golem": "Каменного голема", &"fog_golem_mini": "Мини-голема", &"fog_owl": "Совы", 
}
const TOWER_NAMES_GEN: Dictionary = {
	&"harpooner": "Гарпунщиков", &"mortar": "Мортир", &"frost_bell": "Ледяного колокола", &"rocket": "Ракетниц", 
	&"trap": "Капканов", 
}


static func trials_of(level_id: StringName) -> Array:
	return TRIALS.get(level_id, [])


static func trial_text(trial: Array) -> String:
	match trial[0]:
		&"no_tower":
			return "Без %s" % TOWER_NAMES_GEN.get(trial[1], String(trial[1]))
		&"max_towers":
			return "Не больше %d башен" % trial[1]
		&"no_leak":
			return "Ни одного прорыва %s" % ENEMY_NAMES_GEN.get(trial[1], String(trial[1]))
	return "?"




static func trial_met(trial: Array, stats: Dictionary) -> bool:
	match trial[0]:
		&"no_tower":
			return not (stats.get("built", {}) as Dictionary).has(trial[1])
		&"max_towers":
			return int(stats.get("peak_towers", 0)) <= int(trial[1])
		&"no_leak":
			return int((stats.get("leaked", {}) as Dictionary).get(trial[1], 0)) == 0
	return false


static func find_sign(id: StringName) -> Dictionary:
	for sign: Dictionary in SIGNS:
		if sign.id == id:
			return sign
	return {}


static func signs_total_cost() -> int:
	var total: int = 0
	for sign: Dictionary in SIGNS:
		total += int(sign.cost)
	return total
