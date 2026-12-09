class_name EnemyRegistry
extends Node2D



signal enemy_killed(enemy: Enemy)
signal enemy_leaked(enemy: Enemy)

signal enemy_cracked(enemy: Enemy)
signal enemy_deflected(enemy: Enemy)

@export var default_enemy_scene: PackedScene

var active: Array[Enemy] = []

signal enemy_spawned(enemy: Enemy)

signal enemy_ability(enemy: Enemy, kind: StringName)

var puppet: bool = false

var range_factor: float = 1.0
var burn_factor: float = 1.0

var storm: bool = false

var light_sources: Array = []

const REVEAL_LINGER: float = 0.3

var _next_id: int = 1

var _paths: Array[EnemyPath] = []


func setup(paths: Array[EnemyPath]) -> void :
	_paths = paths


func path_count() -> int:
	return _paths.size()



func spawn(data: EnemyData, start_progress: float = 0.0, hp_multiplier: float = 1.0, path_index: int = 0) -> Enemy:
	var scene: PackedScene = data.scene if data.scene != null else default_enemy_scene
	var enemy: = scene.instantiate() as Enemy
	add_child(enemy)
	var index: int = clampi(path_index, 0, _paths.size() - 1)
	enemy.setup(data, _paths[index], start_progress, hp_multiplier)
	enemy.path_index = index
	enemy.net_id = _next_id
	_next_id += 1
	enemy.died.connect(_on_enemy_died)
	enemy.shell_cracked.connect(enemy_cracked.emit)
	enemy.shell_deflected.connect(enemy_deflected.emit)
	enemy.ability_triggered.connect(enemy_ability.emit)
	active.append(enemy)
	enemy_spawned.emit(enemy)
	return enemy



func _split(enemy: Enemy) -> void :
	var multiplier: float = enemy.max_hp / maxf(enemy.data.max_hp, 0.001)
	for i in range(2):
		var child: Enemy = spawn(enemy.data.split_child, maxf(enemy.progress - 6.0 * i, 0.0), multiplier, enemy.path_index)
		child.bounty = 0 if enemy.bounty == 0 else -1



func _bubble(source: Enemy) -> void :
	for enemy in get_in_radius(source.global_position, Enemy.BUBBLE_RADIUS, true, true):
		if enemy != source and enemy.is_alive() and not enemy.data.is_boss:
			enemy.shielded = true
	enemy_ability.emit(source, &"bubble")


func find_by_net_id(id: int) -> Enemy:
	for enemy in active:
		if enemy.net_id == id:
			return enemy
	return null



func remove_puppet(enemy: Enemy) -> void :
	active.erase(enemy)
	enemy.queue_free()


func has_enemies() -> bool:
	return not active.is_empty()



func get_in_radius(point: Vector2, radius: float, hits_ground: bool = true, hits_air: bool = true) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for enemy in active:
		if not enemy.is_targetable_by(hits_ground, hits_air):
			continue
		var reach: float = radius + enemy.data.radius
		if point.distance_squared_to(enemy.global_position) <= reach * reach:
			result.append(enemy)
	return result


func _physics_process(delta: float) -> void :
	tick(delta)


func tick(delta: float) -> void :
	var i: int = active.size() - 1
	while i >= 0:
		var enemy: Enemy = active[i]
		if (enemy.data.hidden or enemy.data.ability == &"blink") and not puppet:
			_update_reveal(enemy, delta)
		if enemy.advance(delta) and not puppet:
			active.remove_at(i)
			enemy_leaked.emit(enemy)
			enemy.queue_free()
		i -= 1


func _update_reveal(enemy: Enemy, delta: float) -> void :
	enemy.reveal_left = maxf(enemy.reveal_left - delta, 0.0)
	for light in light_sources:
		var radius: float = light[1]
		if enemy.global_position.distance_squared_to(light[0]) <= radius * radius:

			enemy.reveal_left = maxf(enemy.reveal_left, REVEAL_LINGER)
			break
	enemy.revealed = enemy.reveal_left > 0.0



func reveal_all(seconds: float) -> void :
	for enemy in active:
		if enemy.data.hidden:
			enemy.reveal_left = maxf(enemy.reveal_left, seconds)
			enemy.revealed = true


func _on_enemy_died(enemy: Enemy) -> void :
	if enemy.data.split_child != null and not puppet:
		_split(enemy)
	if enemy.data.ability == &"bubble" and not puppet:
		_bubble(enemy)
	active.erase(enemy)
	enemy_killed.emit(enemy)
	enemy.queue_free()
