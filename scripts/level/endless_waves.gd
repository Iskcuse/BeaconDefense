class_name EndlessWaves








const HP_GROWTH: float = 1.18
const COUNT_GROWTH: float = 0.08
const MIN_INTERVAL: float = 0.3
const BOSS_EVERY: int = 10
const TEMPLATE_SPAN: int = 10
const BOSS_HP_POWER: float = 0.5


const WORLD_MOBS: Array[EnemyData] = [
	preload("res://data/enemies/fog_bubbler.tres"), 
	preload("res://data/enemies/fog_rime.tres"), 
	preload("res://data/enemies/fog_phoenix.tres"), 
	preload("res://data/enemies/fog_hopper.tres"), 
	preload("res://data/enemies/fog_snowball.tres"), 
	preload("res://data/enemies/fog_ember.tres"), 
]
const WORLD_MOB_BASE: int = 4



static func make(base: WaveSet, index: int) -> WaveData:
	var count: int = base.waves.size()
	var over: int = index - count + 1
	var templates: Array[WaveData] = []
	for i in range(maxi(count - TEMPLATE_SPAN, 0), count):
		if not base.waves[i].has_boss():
			templates.append(base.waves[i])
	var template: WaveData = templates[(over - 1) % templates.size()]
	var scale: float = 1.0 + COUNT_GROWTH * over
	var wave: = WaveData.new()
	wave.hp_multiplier = base.waves[count - 1].hp_multiplier * pow(HP_GROWTH, over)
	wave.clear_bonus = 100 + 15 * (index + 1)

	wave.weather = template.weather
	for group in template.groups:
		var copy: = SpawnGroup.new()
		copy.enemy = group.enemy
		copy.count = ceili(group.count * scale)
		copy.interval = maxf(group.interval / sqrt(scale), MIN_INTERVAL)
		copy.start_delay = group.start_delay
		copy.path_index = group.path_index
		wave.groups.append(copy)
	var mixed: = SpawnGroup.new()
	mixed.enemy = WORLD_MOBS[(over - 1) % WORLD_MOBS.size()]
	mixed.count = WORLD_MOB_BASE + over / 3
	mixed.interval = maxf(1.0 / sqrt(scale), MIN_INTERVAL)
	mixed.start_delay = 4.0
	wave.groups.append(mixed)
	if (index + 1) % BOSS_EVERY == 0:
		var boss: EnemyData = _find_boss(base)
		if boss != null:
			var group: = SpawnGroup.new()

			var scaled: = boss.duplicate() as EnemyData
			scaled.max_hp = boss.max_hp * pow(wave.hp_multiplier, BOSS_HP_POWER) / wave.hp_multiplier
			group.enemy = scaled
			group.count = 1 + over / (BOSS_EVERY * 3)
			group.interval = 6.0
			wave.groups.append(group)
			wave.weather = WaveData.Weather.CLEAR
	return wave


static func _find_boss(base: WaveSet) -> EnemyData:
	for wave in base.waves:
		var boss: EnemyData = wave.boss_data()
		if boss != null:
			return boss
	return null
