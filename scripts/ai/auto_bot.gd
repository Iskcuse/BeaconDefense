class_name AutoBot
extends RefCounted











const LEVEL_SCENE: = "res://scenes/levels/level.tscn"
const MATCH_TIME_LIMIT: float = 3000.0
const H: TowerData = preload("res://data/towers/harpooner.tres")
const M: TowerData = preload("res://data/towers/mortar.tres")
const B: TowerData = preload("res://data/towers/frost_bell.tres")
const R: TowerData = preload("res://data/towers/rocket.tres")
const T: TowerData = preload("res://data/towers/trap.tres")
const CHAIN: TowerData = preload("res://data/towers/chain_harpoon.tres")

const BUILD_CYCLE: Array[TowerData] = [H, T, H, M, T, B, H, T, M, H, T, B, T, M, H]
const TYPE_CAP: Dictionary = {"harpooner": 5, "mortar": 3, "frost_bell": 2, "rocket": 2, "trap": 6}

const AIR_WINDOW_SECONDS: float = 16.0
const ARMOR_WINDOW_SECONDS: float = 20.0
const SCAN_STEP: int = 8

var towers: Array[Tower] = []

var extra: TowerData = null
const EXTRA_CAP: int = 3

const ROLE_OF: Dictionary = {"chain_harpoon": H, "searchlight": H, "brazier": H, "gull_roost": H, 
	"whaler": H, "lightning_rod": H, "fishing_net": R, "beamer": H}

var send_share: float = 0.0

var peer: int = 0


var call_early: bool = false
const EARLY_CALL_MAX_LEFT: int = 3

var wait_autostart: bool = false
var sends_made: int = 0

var banned: TowerData = null
var max_towers: int = 0

var use_beam: bool = false

var signs: Array[StringName] = []
var beams_fired: int = 0
var _beam_check_left: float = 0.0

const BEAM_MIN_VALUE: float = 60.0
var _cycle: Array[TowerData] = []
var _caps: Dictionary = {}

var verbose: bool = false
var _level: Level
var _cycle_pos: int = 0
var _spots: Dictionary = {}
var _samples: Array[Vector2] = []



func play(tree: SceneTree, level_data: LevelData, endless: bool = false, time_limit: float = MATCH_TIME_LIMIT) -> Dictionary:
	BossIntro.enabled = false
	_level = (load(LEVEL_SCENE) as PackedScene).instantiate() as Level
	_level.level_data = level_data
	_level.game_over_delay = 0.0
	_configure()
	var progress: = tree.root.get_node_or_null(^"Progress") as GameProgress
	if progress != null:
		progress.endless_run = endless
	tree.root.add_child(_level)
	if progress != null:
		progress.endless_run = false
	await tree.process_frame
	_prepare_spots()
	var sim_time: float = 0.0
	var waves_log: Array = []
	var lives_at_start: Array[int] = [_level.session.lives]
	var leaks: Dictionary = {}
	_level.registry.enemy_leaked.connect( func(e: Enemy) -> void : leaks[e.data.id] = leaks.get(e.data.id, 0) + 1)
	_level.waves.wave_cleared.connect( func(index: int, _bonus: int) -> void :
		waves_log.append({"wave": index + 1, "lost": lives_at_start[0] - _level.session.lives, "leaks": leaks.duplicate()})
		leaks.clear()
		lives_at_start[0] = _level.session.lives)
	while _level.session.is_playing() and sim_time < time_limit:
		_spend()
		if use_beam:
			_beam_check_left -= 1.0 / Engine.physics_ticks_per_second
			if _beam_check_left <= 0.0:
				_beam_check_left = 0.25
				_try_beam()
		var may_press: bool = not wait_autostart or _level.waves.current_index < 0
		var press_early: bool = call_early and _level.waves.can_call_early()\
		and _level.registry.active.size() <= EARLY_CALL_MAX_LEFT
		if may_press and (_level.waves.can_start_next() or press_early):
			_level.start_next_wave()
		await tree.physics_frame
		sim_time += 1.0 / Engine.physics_ticks_per_second
	if _level.session.state == GameSession.State.LOST and (waves_log.is_empty() or waves_log[-1].wave < _level.waves.current_index + 1):
		waves_log.append({"wave": _level.waves.current_index + 1, "lost": lives_at_start[0], "leaks": leaks.duplicate()})
	var counts: Dictionary = {}
	for tower in towers:
		counts[tower.data.id] = counts.get(tower.data.id, 0) + 1
	var result: = {
		"won": _level.session.state == GameSession.State.WON, 
		"wave": _level.waves.current_index + 1, 
		"lives": _level.session.lives, 
		"money": _level.economy.money, 
		"towers": counts, 
		"waves": waves_log, 
		"beams": beams_fired, 
		"stats": _level.match_stats.duplicate(true), 
	}
	tree.paused = false
	_level.queue_free()
	await tree.process_frame
	return result


func _configure() -> void :
	_caps = TYPE_CAP.duplicate()
	_cycle = BUILD_CYCLE.duplicate()
	_level.signs_override = signs
	if extra == null:
		_level.loadout_override = [H, M, B, R, T]
		_apply_ban()
		return
	_level.loadout_override = [H, M, R, T, extra]
	_caps.erase("frost_bell")
	_caps[String(extra.id)] = mini(EXTRA_CAP, extra.max_count) if extra.max_count > 0 else EXTRA_CAP


	var role: TowerData = ROLE_OF.get(String(extra.id), B)
	var first: int = _cycle.find(role)
	for i in range(_cycle.size()):
		if _cycle[i] == B or (_cycle[i] == role and i != first):
			_cycle[i] = extra
	if extra.is_income():

		_cycle.insert(1, extra)
	elif role == B:


		_cycle.insert(3, extra)
	_apply_ban()




func _apply_ban() -> void :
	if banned == null:
		return
	var substitute: TowerData = _role(banned)
	var loadout: Array[TowerData] = []
	for data in _level.loadout_override:
		if data != banned:
			loadout.append(data)
	if not loadout.has(substitute):
		loadout.append(substitute)
	_level.loadout_override = loadout

	_caps[String(substitute.id)] = int(_caps.get(String(substitute.id), 0)) + int(_caps.get(String(banned.id), 2))
	_caps[String(banned.id)] = 0
	for i in range(_cycle.size()):
		if _cycle[i] == banned:
			_cycle[i] = substitute




func _air_tower() -> TowerData:
	if extra != null and ROLE_OF.get(String(extra.id)) == R and _count(extra) == 0:
		return extra
	return _role(R)



func _role(data: TowerData) -> TowerData:
	if data != banned:
		return data
	if data == R:
		return CHAIN
	return M if data == H else H





func attach(level: Level) -> void :
	_level = level
	_caps = TYPE_CAP.duplicate()
	_cycle = BUILD_CYCLE.duplicate()
	_prepare_spots()
	if send_share > 0.0:
		_level.waves.wave_started.connect( func(_i: int, _t: int) -> void : _send_wave_budget())



func step() -> void :
	if _level != null and _level.session.is_playing():
		_spend()



func _send_wave_budget() -> void :
	var budget: int = floori(_level.economy.money * send_share)
	var options: Array = PvpRules.SENDS.duplicate()
	options.reverse()
	var guard: int = 0
	while guard < 64:
		guard += 1
		var sent: bool = false
		for option: Dictionary in options:
			if int(option.price) <= budget and PvpRules.is_available(option, _level.waves.current_index, _level.waves.total_waves())\
			and _level.cmd_send(_level.local_peer, (option.enemy as EnemyData).id):
				budget -= int(option.price)
				sends_made += 1
				sent = true
				break
		if not sent:
			return




func _prepare_spots() -> void :
	_samples.clear()

	for path in _level.paths:
		var d: float = 0.0
		while d <= path.get_length():
			var p: Vector2 = path.sample(d)
			if p.x >= 0.0 and not _samples.any( func(q: Vector2) -> bool: return q.distance_squared_to(p) < 16.0):
				_samples.append(p)
			d += 8.0
	for data: TowerData in _level.loadout:
		if data == T:
			continue
		_spots[data] = _scan_economy() if data.is_income() else _scan_off_road(data)
	_spots[T] = _scan_traps()


func _scan_off_road(data: TowerData) -> Array[Vector2]:
	var scored: Array = []
	var radius: float = data.levels[0].attack_range
	var half_width: float = _level.paths[0].path_width * 0.5
	var size: Vector2 = _level.map.get_size_px()
	for y in range(40, int(size.y) - 24, SCAN_STEP):
		for x in range(8, int(size.x) - 8, SCAN_STEP):
			var at: = Vector2(x, y)
			if not _level.map.is_area_buildable(at, data.footprint_radius):
				continue
			if EnemyPath.min_distance(_level.paths, at) < half_width + data.footprint_radius + 2.0:
				continue
			var coverage: int = 0

			var reach: float = radius * (1.0 + _level.map.range_bonus_at(at))
			for p in _samples:
				if at.distance_squared_to(p) <= reach * reach:
					coverage += 1
			if coverage > 0:
				scored.append([coverage, at])
	scored.sort_custom( func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var result: Array[Vector2] = []
	for entry in scored:
		result.append(entry[1])
	return result



func _scan_economy() -> Array[Vector2]:
	var scored: Array = []
	var size: Vector2 = _level.map.get_size_px()
	for y in range(40, int(size.y) - 24, SCAN_STEP):
		for x in range(8, int(size.x) - 8, SCAN_STEP):
			var at: = Vector2(x, y)
			if _level.map.is_area_buildable(at, extra.footprint_radius if extra != null else 8.0):
				scored.append([EnemyPath.min_distance(_level.paths, at), at])
	scored.sort_custom( func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var result: Array[Vector2] = []
	for entry in scored:
		result.append(entry[1])
	return result



func _scan_traps() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for k in range(12):
		for path in _level.paths:
			var at: Vector2 = path.sample(path.get_length() * (0.2 + 0.7 * k / 11.0)).round()
			if at.x > 8.0:
				result.append(at)
	return result




func _spend() -> void :
	for attempt in range(4):
		var acted: bool = false
		if _air_needed() and _capacity_left(_air_tower()):
			acted = _build_or_upgrade(_air_tower())
		elif _armor_needed() and _capacity_left(_role(M)):
			acted = _build_or_upgrade(_role(M))
		elif max_towers > 0 and towers.size() >= max_towers:
			acted = _upgrade_cheapest()
		elif towers.size() >= 4 and _cheapest_upgrade_cost() <= _next_build().build_cost() * 1.5:
			acted = _upgrade_cheapest()
		else:
			acted = _build_next()
		if not acted:
			return


func _next_build() -> TowerData:
	for i in range(_cycle.size()):
		var data: TowerData = _cycle[(_cycle_pos + i) % _cycle.size()]
		if _count(data) < int(_caps.get(String(data.id), 0)):
			return data
	return H


func _build_next() -> bool:
	var data: TowerData = _next_build()
	if not _wallet().can_afford(data.build_cost()):
		return false
	if _place(data):
		_cycle_pos = (_cycle.find(data, _cycle_pos) + 1) % _cycle.size()
		return true

	_cycle_pos = (_cycle_pos + 1) % _cycle.size()
	return false


func _build_or_upgrade(data: TowerData) -> bool:
	if _count(data) < int(_caps.get(String(data.id), 0)) and (max_towers <= 0 or towers.size() < max_towers):
		if not _wallet().can_afford(data.build_cost()):
			return false
		return _place(data)
	var best: Tower = null
	for tower in towers:
		if tower.data == data and tower.can_upgrade() and (best == null or tower.level < best.level):
			best = tower
	return best != null and _upgrade(best)


func _place(data: TowerData) -> bool:
	if max_towers > 0 and towers.size() >= max_towers:
		return false
	var spots: Array[Vector2] = _aura_spots(data) if data.attack_kind == TowerData.AttackKind.AURA else _spots[data]
	for at: Vector2 in spots:
		if _level.placement.validate(data, at, _wallet()) == PlacementController.Result.OK:
			var tower: Tower = _level.placement.place_tower(data, at, _wallet())
			if tower != null:
				towers.append(tower)
				if verbose:
					print("  w%d build %s at %s, $%d left" % [_level.waves.current_index + 1, data.id, at, _level.economy.money])
				return true
	return false



func _aura_spots(data: TowerData) -> Array[Vector2]:
	var reach: float = data.levels[0].attack_range
	var scored: Array = []
	for at: Vector2 in _spots[data]:
		var near: int = 0
		for tower in towers:
			if not tower.data.is_passive() and tower.global_position.distance_squared_to(at) <= reach * reach:
				near += 1
		if near >= 1:
			scored.append([near, at])
	scored.sort_custom( func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var result: Array[Vector2] = []
	for entry in scored:
		result.append(entry[1])
	return result



func _try_beam() -> void :
	if not _level.beam_ready() or _level.registry.active.is_empty():
		return
	var from: Vector2 = _level.map.beacon_position()
	var best_value: float = 0.0
	var best_target: = Vector2.INF
	for aim: Enemy in _level.registry.active:
		var to: Vector2 = _level._beam_end(from, aim.global_position)
		var value: float = 0.0
		for enemy: Enemy in _level.registry.active:
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, from, to)
			if enemy.global_position.distance_to(closest) <= Level.BEAM_WIDTH * 0.5 + enemy.data.radius:
				var dealt: float = Damage.apply(Level.BEAM_DAMAGE, Damage.Type.LIGHT, enemy.armor)
				value += minf(dealt, enemy.hp) + (BEAM_MIN_VALUE if enemy.data.is_boss else 0.0)
		if value > best_value:
			best_value = value
			best_target = aim.global_position
	if best_value >= BEAM_MIN_VALUE and best_target.is_finite() and _level.cmd_beam(_level.local_peer, best_target):
		beams_fired += 1


func _cheapest_upgrade_cost() -> int:
	var best: Tower = null
	for tower in towers:
		if tower.can_upgrade() and (best == null or tower.level < best.level or (tower.level == best.level and tower.next_upgrade_cost() < best.next_upgrade_cost())):
			best = tower
	return best.next_upgrade_cost() if best != null else 1 << 30



func _upgrade_cheapest() -> bool:
	var best: Tower = null
	for tower in towers:
		if not tower.can_upgrade():
			continue
		if best == null or tower.level < best.level or (tower.level == best.level and tower.next_upgrade_cost() < best.next_upgrade_cost()):
			best = tower
	return best != null and _upgrade(best)


func _upgrade(tower: Tower) -> bool:
	if not _wallet().can_afford(tower.next_upgrade_cost()):
		return false
	var ok: bool
	if _peer() == _level.local_peer:
		_level.select_tower(tower)
		ok = _level.upgrade_selected()
	else:
		ok = _level.cmd_upgrade(_peer(), tower)
	if ok and verbose:
		print("  w%d upgrade %s -> L%d, $%d left" % [_level.waves.current_index + 1, tower.data.id, tower.level + 1, _level.economy.money])
	return ok


func _peer() -> int:
	return peer if peer > 0 else _level.local_peer


func _wallet() -> Economy:
	return _level.wallet_of(_peer())


func _count(data: TowerData) -> int:
	var n: int = 0
	for tower in towers:
		if tower.data == data:
			n += 1
	return n



func _air_capacity_left() -> bool:
	return _capacity_left(R)


func _capacity_left(data: TowerData) -> bool:
	if _count(data) < int(_caps.get(String(data.id), 0)):
		return true
	return towers.any( func(t: Tower) -> bool: return t.data == data and t.can_upgrade())



func _armor_needed() -> bool:
	var armored_hp: float = _threat_hp( func(e: EnemyData) -> bool: return e.armor > 0.0 and not e.flying)
	if armored_hp <= 0.0:
		return false
	var dps: float = 0.0
	for tower in towers:
		if tower.data == M:
			dps += tower.stats().dps() * 1.5
		elif tower.data == T:
			dps += tower.stats().dps() * 0.5
		elif tower.data == extra and not extra.is_income():
			var st: TowerLevel = tower.stats()
			var armor_share: float = 1.0 if extra.damage_type == Damage.Type.LIGHT else 0.5
			dps += (st.dps() + st.burn_dps) * armor_share
	return dps * ARMOR_WINDOW_SECONDS < armored_hp



func _threat_hp(matches: Callable) -> float:
	var current: int = maxi(_level.waves.current_index, 0)
	var upcoming: int = mini(_level.waves.current_index + 1, _level.waves.total_waves() - 1)
	var best: float = 0.0
	for i in [current, upcoming]:
		var wave: WaveData = _level.waves.wave_at(i)
		var total: float = 0.0
		for group in wave.groups:
			if matches.call(group.enemy):

				var toughness: float = 1.0 / (1.0 - group.enemy.armor) if group.enemy.shell else 1.0
				total += group.enemy.max_hp * toughness * wave.hp_multiplier * group.count
		best = maxf(best, total)
	return best



func _air_needed() -> bool:
	var index: int = mini(_level.waves.current_index + 1, _level.waves.total_waves() - 1)
	var air_hp: float = 0.0
	for i in [maxi(_level.waves.current_index, 0), index]:
		var wave: WaveData = _level.waves.wave_at(i)
		for group in wave.groups:
			if group.enemy.flying:
				air_hp = maxf(air_hp, group.enemy.max_hp * wave.hp_multiplier * group.count)
	if air_hp <= 0.0:
		return false
	var air_dps: float = 0.0
	for tower in towers:
		if tower.can_hit_air():
			air_dps += tower.stats().dps() * (1.0 if tower.data == R else 0.3)
	return air_dps * AIR_WINDOW_SECONDS < air_hp
