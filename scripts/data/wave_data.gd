class_name WaveData
extends Resource



enum Weather{CLEAR, STORM, FOG}

@export var weather: Weather = Weather.CLEAR

@export var groups: Array[SpawnGroup] = []

@export var clear_bonus: int = 100

@export var hp_multiplier: float = 1.0




func build_schedule(path_count: int = 1) -> Array:
	var schedule: Array = []
	for group in groups:
		for i in range(group.count):
			var path: int = group.path_index if group.path_index >= 0 else i % maxi(path_count, 1)
			schedule.append([group.start_delay + group.interval * i, group.enemy, mini(path, path_count - 1)])
	schedule.sort_custom( func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return schedule


func total_hp() -> float:
	var total: float = 0.0
	for group in groups:
		total += group.enemy.max_hp * group.count
	return total * hp_multiplier


func has_boss() -> bool:
	for group in groups:
		if group.enemy.is_boss:
			return true
	return false


func has_flying() -> bool:
	for group in groups:
		if group.enemy.flying:
			return true
	return false


func has_shell() -> bool:
	for group in groups:
		if group.enemy.shell:
			return true
	return false


func has_hidden() -> bool:
	for group in groups:
		if group.enemy.hidden:
			return true
	return false


func total_reward() -> int:
	var total: int = 0
	for group in groups:
		total += group.enemy.reward * group.count
	return total



func boss_data() -> EnemyData:
	for group in groups:
		if group.enemy.is_boss:
			return group.enemy
	return null
