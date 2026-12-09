class_name WaveManager
extends Node



signal wave_started(index: int, total: int)
signal wave_cleared(index: int, bonus: int)
signal all_waves_cleared
signal phase_changed(phase: Phase)

enum Phase{
	WAITING, 
	SPAWNING, 
	CLEARING, 
	FINISHED, 
}


@export var auto_start_delay: float = 12.0


const EARLY_BONUS_PER_SECOND: float = 2.0

var early_bonus_mult: float = 1.0


var external_timer: bool = false

var queued_extra: Array[EnemyData] = []

var _queued_sent: Array[bool] = []

var phase: Phase = Phase.WAITING

var current_index: int = -1

var _wave_set: WaveSet
var _registry: EnemyRegistry
var _schedule: Array = []
var _schedule_pos: int = 0
var _wave_time: float = 0.0
var _countdown: float = -1.0


func setup(wave_set: WaveSet, registry: EnemyRegistry) -> void :
	_wave_set = wave_set
	_registry = registry



var endless: bool = false
var _generated: Dictionary = {}


func wave_at(index: int) -> WaveData:
	if index < _wave_set.waves.size():
		return _wave_set.waves[index]
	if not _generated.has(index):
		_generated[index] = EndlessWaves.make(_wave_set, index)
	return _generated[index]



func base_waves() -> int:
	return _wave_set.waves.size()


func total_waves() -> int:
	if endless:
		return 1 << 30
	return _wave_set.waves.size()


func can_start_next() -> bool:
	return phase == Phase.WAITING and current_index + 1 < total_waves()



func get_countdown() -> float:
	if external_timer:
		return _countdown
	return _countdown if phase == Phase.WAITING else -1.0


func set_countdown(seconds: float) -> void :
	_countdown = seconds



func queue_extra(data: EnemyData, from_opponent: bool = true) -> void :
	queued_extra.append(data)
	_queued_sent.append(from_opponent)




func advance() -> bool:
	if phase == Phase.SPAWNING or current_index + 1 >= total_waves():
		return false
	if phase == Phase.CLEARING:
		_finish_wave()
	return start_next_wave()




func can_call_early() -> bool:

	return phase == Phase.CLEARING and not external_timer and current_index + 1 < total_waves()\
	and _registry.has_enemies()




func call_early() -> int:
	if not can_call_early():
		return 0
	var bonus: int = early_bonus_now()
	_finish_wave()
	start_next_wave()
	return bonus



func early_bonus_now() -> int:
	return ceili(EARLY_BONUS_PER_SECOND * auto_start_delay * early_bonus_mult) if can_call_early() else 0



func is_spawning() -> bool:
	return phase == Phase.SPAWNING


func start_next_wave() -> bool:
	if not can_start_next():
		return false
	current_index += 1
	_schedule = wave_at(current_index).build_schedule(_registry.path_count())
	_add_queued_extra()
	_schedule_pos = 0
	_wave_time = 0.0
	_countdown = -1.0
	_set_phase(Phase.SPAWNING)
	wave_started.emit(current_index, total_waves())
	return true




func mirror_started(index: int) -> void :
	current_index = index
	_countdown = -1.0
	_set_phase(Phase.SPAWNING)
	wave_started.emit(current_index, total_waves())


func mirror_cleared(index: int, bonus: int) -> void :
	current_index = index
	wave_cleared.emit(index, bonus)


func mirror_state(index: int, new_phase: Phase, countdown: float) -> void :
	current_index = index
	_countdown = countdown
	if new_phase != phase:
		_set_phase(new_phase)


func _add_queued_extra() -> void :
	if queued_extra.is_empty():
		return
	var count: int = mini(queued_extra.size(), PvpRules.MAX_QUEUED)
	for i in range(count):

		_schedule.append([PvpRules.SEND_DELAY + i * PvpRules.SEND_INTERVAL, queued_extra[i], -1, 
			_queued_sent[i] if i < _queued_sent.size() else true])
	queued_extra = queued_extra.slice(count)
	_queued_sent = _queued_sent.slice(count)
	_schedule.sort_custom( func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _physics_process(delta: float) -> void :
	tick(delta)


func tick(delta: float) -> void :
	match phase:
		Phase.WAITING:
			if _countdown >= 0.0 and not external_timer:
				_countdown -= delta
				if _countdown <= 0.0:
					start_next_wave()
		Phase.SPAWNING:
			_wave_time += delta
			_spawn_due()
			if _schedule_pos >= _schedule.size():
				_set_phase(Phase.CLEARING)
		Phase.CLEARING:
			if not _registry.has_enemies():
				_finish_wave()


func _spawn_due() -> void :
	while _schedule_pos < _schedule.size() and _schedule[_schedule_pos][0] <= _wave_time:
		var spawn_time: float = _schedule[_schedule_pos][0]
		var data: EnemyData = _schedule[_schedule_pos][1]

		var late_by: float = _wave_time - spawn_time
		var path_index: int = _schedule[_schedule_pos][2]
		if path_index < 0:
			path_index = _schedule_pos % maxi(_registry.path_count(), 1)
		var enemy: Enemy = _registry.spawn(data, data.speed * late_by, wave_at(current_index).hp_multiplier, path_index)
		if _schedule[_schedule_pos].size() > 3 and _schedule[_schedule_pos][3]:
			enemy.bounty = 0
		_schedule_pos += 1


func _finish_wave() -> void :
	var bonus: int = wave_at(current_index).clear_bonus
	wave_cleared.emit(current_index, bonus)
	if current_index + 1 >= total_waves():
		_set_phase(Phase.FINISHED)
		all_waves_cleared.emit()
	else:
		_countdown = -1.0 if external_timer else auto_start_delay
		_set_phase(Phase.WAITING)


func _set_phase(new_phase: Phase) -> void :
	phase = new_phase
	phase_changed.emit(phase)
