class_name GameProgress
extends Node







signal progress_changed

signal settings_changed

## Запуск уровня отменён (например, пустой набор башен).
signal start_blocked(reason: String)

const EMPTY_LOADOUT_TEXT: String = "Нужна хотя бы одна башня в наборе, чтобы начать игру"

const SAVE_PATH: = "user://progress.cfg"



const LEVELS: Array[LevelData] = [
	preload("res://data/levels/level_01.tres"), 
	preload("res://data/levels/level_04.tres"), 
	preload("res://data/levels/level_02.tres"), 
	preload("res://data/levels/level_05.tres"), 
	preload("res://data/levels/level_03.tres"), 
	preload("res://data/levels/level_06.tres"), 
	preload("res://data/levels/level_07.tres"), 
	preload("res://data/levels/level_08.tres"), 
	preload("res://data/levels/level_09.tres"), 
	preload("res://data/levels/level_10.tres"), 
	preload("res://data/levels/level_11.tres"), 
	preload("res://data/levels/level_12.tres"), 
	preload("res://data/levels/level_13.tres"), 
	preload("res://data/levels/level_14.tres"), 
	preload("res://data/levels/level_15.tres"), 
	preload("res://data/levels/level_17.tres"), 
]
const LEVELS_PER_LOCATION: int = 5

## Ивентовые карты: не входят в кампанию (не влияют на звёзды X/45 и локации), открыты всем сразу.
const EVENT_LEVELS: Array[LevelData] = [
	preload("res://data/levels/level_16.tres"), 
]


static func is_event(level: LevelData) -> bool:
	return EVENT_LEVELS.has(level)

const LOCATIONS: Array[Dictionary] = [
	{"name": "Маячный архипелаг", "theme": "grass", "description": "Родные острова. Первые пять побед открывают новые башни."}, 
	{"name": "Ледяные шхеры", "theme": "frost", "description": "Полярная ночь: больше Глыб и Призраков, свет решает всё."}, 
	{"name": "Пепельные рифы", "theme": "ash", "description": "Вулканический пепел и стаи Скатов. Здесь рождается Туман."}, 
	{"name": "Каменистые Пики", "theme": "stone", "description": "Голые скалы и камнепады: Каменщики швыряют камни в башни, Броненосцы скатываются по склонам."}, 
]

const TOWERS: Array[TowerData] = [
	preload("res://data/towers/harpooner.tres"), 
	preload("res://data/towers/mortar.tres"), 
	preload("res://data/towers/frost_bell.tres"), 
	preload("res://data/towers/rocket.tres"), 
	preload("res://data/towers/trap.tres"), 
	preload("res://data/towers/windmill.tres"), 
	preload("res://data/towers/chain_harpoon.tres"), 
	preload("res://data/towers/brazier.tres"), 
	preload("res://data/towers/searchlight.tres"), 
	preload("res://data/towers/gull_roost.tres"), 
	preload("res://data/towers/boatswain.tres"), 
	preload("res://data/towers/whaler.tres"), 
	preload("res://data/towers/water_cannon.tres"), 
	preload("res://data/towers/fishing_net.tres"), 
	preload("res://data/towers/oil_barrel.tres"), 
	preload("res://data/towers/lightning_rod.tres"), 
	preload("res://data/towers/anchor.tres"), 
	preload("res://data/towers/whirlpool.tres"), 
	preload("res://data/towers/lipun.tres"), 
	preload("res://data/towers/beamer.tres"), 
	preload("res://data/towers/salut.tres"), 
]
const LOADOUT_SIZE: int = 5

const LOADOUT_SETS: int = 3

const DEFAULT_LOADOUT: Array[StringName] = [&"harpooner", &"mortar", &"frost_bell", &"rocket", &"trap"]


const PEARLS_PER_STAR: Array[int] = [10, 15, 20]

## Промокоды: КОД -> сколько жемчуга начислить. Каждый код можно ввести один раз.
## Чтобы добавить новый код — просто допишите строку сюда (буквы в ВЕРХНЕМ регистре).
const PROMO_CODES: Dictionary = {
	"BEACON100": 100,
	"WINTER2026": 300,
	"LIGHTHOUSE": 500,
	"67": 67,
	"68": 68,
	"69": 69,
}

enum CodeResult { OK, UNKNOWN, ALREADY_USED, EMPTY }

## Тестовый код для разработчика: работает только при запуске из редактора (debug-сборка), сколько угодно раз.
const DEV_CODE: String = "DEV1000"
const DEV_CODE_PEARLS: int = 1000
const NICKNAME_MIN: int = 2
const TWO_STARS_LIVES: float = 0.6
const THREE_STARS_LIVES: float = 0.9
const MENU_SCENE: = "res://scenes/lobby/lobby.tscn"
const LEVEL_SCENE: = "res://scenes/levels/level.tscn"
const PVP_SCENE: = "res://scenes/pvp/pvp_match.tscn"


var persist: bool = true

var selected_level: LevelData

var ai_trial_enemy: EnemyData

var endless_run: bool = false
var _endless_best: Dictionary = {}

var music_volume: float = 0.8

var music_enabled: bool = true
var sfx_volume: float = 0.9
var shake_enabled: bool = true

var fullscreen: bool = false

var _windowed_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED


var last_pearls: int = 0

## true — last_pearls начислены за повторную победу (а не за новые звёзды).
var last_pearls_repeat: bool = false

var last_reward: TowerData
var pearls: int = 0


var nickname: String = ""

## Куда поставить игрока в лобби после матча (&"multiplayer" / &"duel"); пусто — на обычный старт.
var return_pad: StringName = &""

## Постоянный уникальный ID игрока (создаётся один раз, не меняется при смене ника).
var player_id: String = ""

var _redeemed_codes: Dictionary = {}

var last_code_reward: int = 0

var _stars: Dictionary = {}
var _unlocked: Dictionary = {}

var _loadouts: Array = []
var _active_set: int = 0
var _loadout: Array[StringName] = DEFAULT_LOADOUT.duplicate()

var _trials_done: Dictionary = {}
var _seen_enemies: Dictionary = {}
var _signs_owned: Dictionary = {}
var _signs_equipped: Array[StringName] = []

var last_trials: Array[int] = []
var last_trial_pearls: int = 0


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_from_disk()
	if player_id.is_empty():
		_ensure_player_id()
		save_to_disk()
	_ensure_sets()
	apply_settings()
	if fullscreen:
		_apply_window_mode()


static func stars_for_result(won: bool, lives: int, max_lives: int) -> int:
	if not won or max_lives <= 0:
		return 0
	var ratio: float = float(lives) / max_lives
	if ratio >= THREE_STARS_LIVES:
		return 3
	if ratio >= TWO_STARS_LIVES:
		return 2
	return 1



static func is_valid_nickname(raw: String) -> bool:
	var trimmed: String = raw.strip_edges()
	return trimmed.length() >= NICKNAME_MIN and NetSession.clean_name(trimmed) == trimmed



func set_nickname(raw: String) -> bool:
	if not is_valid_nickname(raw):
		return false
	nickname = raw.strip_edges()
	save_to_disk()
	progress_changed.emit()
	return true


func stars(level: LevelData) -> int:
	return int(_stars.get(level.id, 0))


func total_stars() -> int:
	var total: int = 0
	for level in LEVELS:
		total += int(_stars.get(level.id, 0))
	return total


func is_unlocked(level: LevelData) -> bool:
	if is_event(level):
		return true

	if level.requires.is_empty() or stars(level) > 0:
		return true
	return int(_stars.get(level.requires, 0)) > 0


static func location_of(level: LevelData) -> int:
	return maxi(LEVELS.find(level), 0) / LEVELS_PER_LOCATION


static func location_levels(location: int) -> Array[LevelData]:
	var result: Array[LevelData] = []
	for i in range(location * LEVELS_PER_LOCATION, mini((location + 1) * LEVELS_PER_LOCATION, LEVELS.size())):
		result.append(LEVELS[i])
	return result



func is_location_unlocked(location: int) -> bool:
	var levels: Array[LevelData] = location_levels(location)
	return not levels.is_empty() and is_unlocked(levels[0])


## Сколько жемчуга всего даёт уровень за указанное число звёзд.
static func pearls_for_stars(level: LevelData, star_count: int) -> int:
	if level.pearl_reward > 0:
		return roundi(level.pearl_reward * clampi(star_count, 0, 3) / 3.0)
	return clampi(star_count, 0, 3) * pearls_per_star(level)


static func pearls_per_star(level: LevelData) -> int:
	return PEARLS_PER_STAR[clampi(level.difficulty, 0, PEARLS_PER_STAR.size() - 1)]



func record_result(level: LevelData, won: bool, lives: int, max_lives: int) -> int:
	var earned: int = stars_for_result(won, lives, max_lives)
	last_pearls = 0
	last_reward = null

	if won and stars(level) == 0 and not level.reward_tower.is_empty():
		var tower: TowerData = find_tower(level.reward_tower)
		if tower != null and grant_tower(tower):
			last_reward = tower
	last_pearls_repeat = false
	if earned > stars(level):
		last_pearls = pearls_for_stars(level, earned) - pearls_for_stars(level, stars(level))
		pearls += last_pearls
		_stars[level.id] = earned
		save_to_disk()
		progress_changed.emit()
	elif won and earned > 0:

		last_pearls = repeat_pearls(level, earned)
		last_pearls_repeat = last_pearls > 0
		pearls += last_pearls
		save_to_disk()
		progress_changed.emit()
	return earned


## Повторная победа: 25% от награды за звёзды этой победы, округлено до числа, кратного 5 (минимум 5).
const REPEAT_SHARE: float = 0.25


static func repeat_pearls(level: LevelData, star_count: int) -> int:
	var raw: float = pearls_for_stars(level, star_count) * REPEAT_SHARE
	return maxi(5, roundi(raw / 5.0) * 5)



func next_level(level: LevelData) -> LevelData:
	var index: int = LEVELS.find(level)
	return LEVELS[index + 1] if index >= 0 and index + 1 < LEVELS.size() else null




func trial_done(level: LevelData, index: int) -> bool:
	return _trials_done.has("%s:%d" % [level.id, index])


func trials_done_count() -> int:
	return _trials_done.size()




func record_trials(level: LevelData, stats: Dictionary) -> Array[int]:
	last_trials = []
	last_trial_pearls = 0
	var trials: Array = Journal.trials_of(level.id)
	for i in range(trials.size()):
		if not trial_done(level, i) and Journal.trial_met(trials[i], stats):
			_trials_done["%s:%d" % [level.id, i]] = true
			last_trials.append(i)
	if not last_trials.is_empty():
		last_trial_pearls = last_trials.size() * Journal.TRIAL_PEARLS
		pearls += last_trial_pearls
		save_to_disk()
		progress_changed.emit()
	return last_trials


func is_enemy_seen(id: StringName) -> bool:
	return _seen_enemies.has(id)



func mark_enemy_seen(id: StringName) -> bool:
	if id.is_empty() or _seen_enemies.has(id):
		return false
	_seen_enemies[id] = true
	save_to_disk()
	return true


func owns_sign(id: StringName) -> bool:
	return _signs_owned.has(id)


func can_buy_sign(id: StringName) -> bool:
	var sign: Dictionary = Journal.find_sign(id)
	return not sign.is_empty() and not owns_sign(id) and pearls >= int(sign.cost)



func buy_sign(id: StringName) -> bool:
	if not can_buy_sign(id):
		return false
	pearls -= int(Journal.find_sign(id).cost)
	_signs_owned[id] = true
	if _signs_equipped.size() < Journal.SIGN_SLOTS:
		_signs_equipped.append(id)
	save_to_disk()
	progress_changed.emit()
	return true



func toggle_sign(id: StringName) -> bool:
	if _signs_equipped.has(id):
		_signs_equipped.erase(id)
	elif owns_sign(id) and _signs_equipped.size() < Journal.SIGN_SLOTS:
		_signs_equipped.append(id)
	else:
		return false
	save_to_disk()
	progress_changed.emit()
	return true


func equipped_signs() -> Array[StringName]:
	return _signs_equipped.duplicate()




static func find_tower(id: StringName) -> TowerData:
	for tower in TOWERS:
		if tower.id == id:
			return tower
	return null


func is_tower_unlocked(tower: TowerData) -> bool:
	return tower.unlock_cost <= 0 or _unlocked.has(tower.id)



func grant_tower(tower: TowerData) -> bool:
	if is_tower_unlocked(tower):
		return false
	_unlocked[tower.id] = true
	if _loadout.size() < LOADOUT_SIZE:
		_loadout.append(tower.id)
	save_to_disk()
	progress_changed.emit()
	return true


func can_unlock(tower: TowerData) -> bool:
	return not is_tower_unlocked(tower) and tower_level_passed(tower) and pearls >= tower.unlock_cost



func tower_level_passed(tower: TowerData) -> bool:
	return tower.requires_level.is_empty() or int(_stars.get(tower.requires_level, 0)) > 0



static func campaign_number(level_id: StringName) -> int:
	for i in range(LEVELS.size()):
		if LEVELS[i].id == level_id:
			return i + 1
	return 0



func unlock_tower(tower: TowerData) -> bool:
	if not can_unlock(tower):
		return false
	pearls -= tower.unlock_cost
	_unlocked[tower.id] = true
	if _loadout.size() < LOADOUT_SIZE:
		_loadout.append(tower.id)
	save_to_disk()
	progress_changed.emit()
	return true



func loadout() -> Array[TowerData]:
	var result: Array[TowerData] = []
	for id in _loadout:
		var tower: TowerData = find_tower(id)
		if tower != null and is_tower_unlocked(tower) and not result.has(tower):
			result.append(tower)
	return result


func has_playable_loadout() -> bool:
	return not loadout().is_empty()



func _can_start(forced: bool) -> bool:
	if forced or has_playable_loadout():
		return true
	start_blocked.emit(EMPTY_LOADOUT_TEXT)
	return false



func loadout_of(index: int) -> Array[TowerData]:
	_ensure_sets()
	var result: Array[TowerData] = []
	for id in (_loadouts[clampi(index, 0, LOADOUT_SETS - 1)] as Array):
		var tower: TowerData = find_tower(id)
		if tower != null and is_tower_unlocked(tower) and not result.has(tower):
			result.append(tower)
	return result


func active_set() -> int:
	return _active_set



func set_active_set(index: int) -> void :
	_ensure_sets()
	index = clampi(index, 0, LOADOUT_SETS - 1)
	if index == _active_set:
		return
	_active_set = index
	_loadout = _loadouts[index]
	save_to_disk()
	progress_changed.emit()



func _ensure_sets() -> void :
	while _loadouts.size() < LOADOUT_SETS:
		var fresh: Array[StringName] = _loadout if _loadouts.is_empty() else DEFAULT_LOADOUT.duplicate()
		_loadouts.append(fresh)
	_loadout = _loadouts[_active_set]


func in_loadout(tower: TowerData) -> bool:
	return loadout().has(tower)



func toggle_loadout(tower: TowerData) -> bool:
	var current: Array[TowerData] = loadout()
	if current.has(tower):
		current.erase(tower)
	else:
		if not is_tower_unlocked(tower) or current.size() >= LOADOUT_SIZE:
			return false
		current.append(tower)
	_loadout.clear()
	for t in current:
		_loadout.append(t.id)
	save_to_disk()
	progress_changed.emit()
	return true


static func find_level(id: StringName) -> LevelData:
	for level in LEVELS:
		if level.id == id:
			return level
	for level in EVENT_LEVELS:
		if level.id == id:
			return level
	return null





func start_endless(level: LevelData) -> void :
	if not _can_start(false):
		return
	ai_trial_enemy = null
	selected_level = level
	endless_run = true
	_change_scene(LEVEL_SCENE)


func endless_best(level: LevelData) -> int:
	return int(_endless_best.get(level.id, 0))



func record_endless(level: LevelData, wave: int) -> bool:
	if wave <= endless_best(level):
		return false
	_endless_best[level.id] = wave
	save_to_disk()
	progress_changed.emit()
	return true


func start_level(level: LevelData, forced: bool = false) -> void :
	if not _can_start(forced):
		return
	endless_run = false
	ai_trial_enemy = null
	selected_level = level
	_change_scene(LEVEL_SCENE)



func start_pvp(level: LevelData, forced: bool = false) -> void :
	if not _can_start(forced):
		return
	endless_run = false
	ai_trial_enemy = null
	selected_level = level
	_change_scene(PVP_SCENE)



func start_ai_trial(level: LevelData, enemy: EnemyData) -> void :
	if not _can_start(false):
		return
	endless_run = false
	selected_level = level
	ai_trial_enemy = enemy
	_change_scene(LEVEL_SCENE)


func go_to_menu() -> void :
	_change_scene(MENU_SCENE)


func _change_scene(path: String) -> void :
	var tree: SceneTree = get_tree()
	tree.paused = false
	Engine.time_scale = 1.0
	tree.change_scene_to_file(path)




func set_music_volume(value: float) -> void :
	music_volume = clampf(value, 0.0, 1.0)

	if music_volume > 0.001:
		music_enabled = true
	apply_settings()
	save_to_disk()


func set_sfx_volume(value: float) -> void :
	sfx_volume = clampf(value, 0.0, 1.0)
	apply_settings()
	save_to_disk()


func set_music_enabled(value: bool) -> void :
	music_enabled = value
	apply_settings()
	save_to_disk()



func toggle_music() -> bool:
	set_music_enabled( not music_enabled)
	return music_enabled


func set_shake_enabled(value: bool) -> void :
	shake_enabled = value
	apply_settings()
	save_to_disk()


func set_fullscreen(value: bool) -> void :
	fullscreen = value
	_apply_window_mode()
	apply_settings()
	save_to_disk()


func _unhandled_input(event: InputEvent) -> void :

	if event.is_action_pressed("toggle_fullscreen"):
		set_fullscreen( not fullscreen)
		get_viewport().set_input_as_handled()




func _apply_window_mode() -> void :
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if fullscreen and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		_windowed_mode = mode
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:

		DisplayServer.window_set_mode(_windowed_mode)


func apply_settings() -> void :
	_set_bus(&"Music", music_volume if music_enabled else 0.0)
	_set_bus(&"SFX", sfx_volume)
	ShakeCamera.shake_enabled = shake_enabled
	settings_changed.emit()


static func _set_bus(bus: StringName, linear: float) -> void :
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))




static func normalize_code(code: String) -> String:
	return code.strip_edges().replace(" ", "").to_upper()


func is_code_redeemed(code: String) -> bool:
	return _redeemed_codes.has(normalize_code(code))


func redeem_code(code: String) -> CodeResult:
	last_code_reward = 0
	var key: String = normalize_code(code)
	if key.is_empty():
		return CodeResult.EMPTY

	if key == DEV_CODE and OS.is_debug_build():
		last_code_reward = DEV_CODE_PEARLS
		pearls += DEV_CODE_PEARLS
		save_to_disk()
		progress_changed.emit()
		return CodeResult.OK
	if not PROMO_CODES.has(key):
		return CodeResult.UNKNOWN
	if _redeemed_codes.has(key):
		return CodeResult.ALREADY_USED
	last_code_reward = int(PROMO_CODES[key])
	pearls += last_code_reward
	_redeemed_codes[key] = true
	save_to_disk()
	progress_changed.emit()
	return CodeResult.OK


func save_to_disk() -> void :
	if not persist:
		return
	var config: = ConfigFile.new()
	for id in _stars:
		config.set_value("stars", String(id), _stars[id])
	config.set_value("towers", "pearls", pearls)
	for id in _endless_best:
		config.set_value("endless", String(id), _endless_best[id])
	config.set_value("towers", "unlocked", PackedStringArray(_unlocked.keys()))
	config.set_value("towers", "loadout", PackedStringArray(_loadout))
	_ensure_sets()
	var sets: Array = []
	for ids in _loadouts:
		sets.append(PackedStringArray(ids))
	config.set_value("towers", "loadout_sets", sets)
	config.set_value("towers", "active_set", _active_set)
	config.set_value("journal", "trials", PackedStringArray(_trials_done.keys()))
	config.set_value("journal", "seen", PackedStringArray(_seen_enemies.keys()))
	config.set_value("journal", "signs", PackedStringArray(_signs_owned.keys()))
	config.set_value("journal", "equipped", PackedStringArray(_signs_equipped))
	config.set_value("codes", "redeemed", PackedStringArray(_redeemed_codes.keys()))
	config.set_value("settings", "music_volume", music_volume)
	config.set_value("settings", "music_enabled", music_enabled)
	config.set_value("settings", "sfx_volume", sfx_volume)
	config.set_value("settings", "shake_enabled", shake_enabled)
	config.set_value("settings", "fullscreen", fullscreen)
	if not nickname.is_empty():
		config.set_value("player", "nickname", nickname)
	_ensure_player_id()
	config.set_value("player", "id", player_id)
	config.save(SAVE_PATH)


func load_from_disk() -> void :
	var config: = ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	_stars.clear()
	if config.has_section("stars"):
		for key in config.get_section_keys("stars"):
			_stars[StringName(key)] = clampi(int(config.get_value("stars", key, 0)), 0, 3)
	pearls = maxi(int(config.get_value("towers", "pearls", 0)), 0)
	_endless_best.clear()
	if config.has_section("endless"):
		for key in config.get_section_keys("endless"):
			_endless_best[StringName(key)] = maxi(int(config.get_value("endless", key, 0)), 0)
	_unlocked.clear()
	for id in config.get_value("towers", "unlocked", PackedStringArray()):
		if find_tower(StringName(id)) != null:
			_unlocked[StringName(id)] = true
	_loadouts.clear()
	var sets: Array = config.get_value("towers", "loadout_sets", [])
	if sets.is_empty():
		sets = [config.get_value("towers", "loadout", PackedStringArray(DEFAULT_LOADOUT))]
	for i in range(LOADOUT_SETS):
		var ids: Array[StringName] = []
		var source: Variant = sets[i] if i < sets.size() else PackedStringArray(DEFAULT_LOADOUT)
		for id in source:
			if ids.size() < LOADOUT_SIZE:
				ids.append(StringName(id))
		_loadouts.append(ids)
	_active_set = clampi(int(config.get_value("towers", "active_set", 0)), 0, LOADOUT_SETS - 1)
	_loadout = _loadouts[_active_set]
	_trials_done.clear()
	for key in config.get_value("journal", "trials", PackedStringArray()):
		_trials_done[String(key)] = true
	_seen_enemies.clear()
	for id in config.get_value("journal", "seen", PackedStringArray()):
		_seen_enemies[StringName(id)] = true
	_signs_owned.clear()
	for id in config.get_value("journal", "signs", PackedStringArray()):
		if not Journal.find_sign(StringName(id)).is_empty():
			_signs_owned[StringName(id)] = true
	_signs_equipped.clear()
	for id in config.get_value("journal", "equipped", PackedStringArray()):
		if _signs_owned.has(StringName(id)) and _signs_equipped.size() < Journal.SIGN_SLOTS:
			_signs_equipped.append(StringName(id))
	_redeemed_codes.clear()
	for key in config.get_value("codes", "redeemed", PackedStringArray()):
		_redeemed_codes[String(key)] = true
	music_volume = float(config.get_value("settings", "music_volume", music_volume))
	music_enabled = bool(config.get_value("settings", "music_enabled", music_enabled))
	sfx_volume = float(config.get_value("settings", "sfx_volume", sfx_volume))
	shake_enabled = bool(config.get_value("settings", "shake_enabled", shake_enabled))
	fullscreen = bool(config.get_value("settings", "fullscreen", fullscreen))
	var saved_nickname: String = str(config.get_value("player", "nickname", ""))
	nickname = saved_nickname if is_valid_nickname(saved_nickname) else ""
	player_id = str(config.get_value("player", "id", ""))
	if not _is_valid_player_id(player_id):
		player_id = ""
		_ensure_player_id()
		save_to_disk()



static func _is_valid_player_id(id: String) -> bool:
	return id.length() == 11 and id.begins_with("LB-")


func _ensure_player_id() -> void :
	if _is_valid_player_id(player_id):
		return
	var alphabet: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng: = RandomNumberGenerator.new()
	rng.randomize()
	var id: String = "LB-"
	for i in range(8):
		id += alphabet[rng.randi_range(0, alphabet.length() - 1)]
	player_id = id



func reset(keep_settings: bool = true) -> void :
	_endless_best.clear()
	endless_run = false
	_stars.clear()
	pearls = 0
	last_pearls = 0
	_unlocked.clear()
	_loadout = DEFAULT_LOADOUT.duplicate()
	_loadouts.clear()
	_active_set = 0
	_ensure_sets()
	_trials_done.clear()
	_seen_enemies.clear()
	_signs_owned.clear()
	_signs_equipped.clear()
	last_trials = []
	last_trial_pearls = 0
	_redeemed_codes.clear()
	if not keep_settings:
		music_volume = 0.8
		music_enabled = true
		sfx_volume = 0.9
		shake_enabled = true
		fullscreen = false
	progress_changed.emit()
