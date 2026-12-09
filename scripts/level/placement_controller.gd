class_name PlacementController
extends Node2D



signal build_mode_changed(data: TowerData)
signal ghost_result_changed(result: Result)
signal tower_placed(tower: Tower)

enum Result{OK, BLOCKED, ON_PATH, OFF_PATH, OVERLAP, LIMIT, NO_MONEY}

const RESULT_HINTS: Dictionary = {
	Result.OK: "ЛКМ — построить · Shift — ещё · ПКМ — отмена", 
	Result.BLOCKED: "Здесь нельзя строить", 
	Result.ON_PATH: "Слишком близко к дороге", 
	Result.OFF_PATH: "Ловушку можно ставить только на дорогу", 
	Result.LIMIT: "Достигнут лимит таких башен", 
	Result.OVERLAP: "Мешает другая башня", 
	Result.NO_MONEY: "Недостаточно денег", 
}


@export var path_clearance: float = 2.0

var building: TowerData = null
var ghost_position: Vector2 = Vector2.ZERO
var ghost_result: Result = Result.OK

var _economy: Economy
var _paths: Array[EnemyPath] = []
var _path_width: float = 32.0
var _towers_root: Node2D
var _registry: EnemyRegistry
var _effects: Node2D
var _map: MapBuilder
var _default_tower_scene: PackedScene


func setup(economy: Economy, paths: Array[EnemyPath], towers_root: Node2D, registry: EnemyRegistry, 
		effects: Node2D, map: MapBuilder, default_tower_scene: PackedScene) -> void :
	_economy = economy
	_paths = paths
	_path_width = paths[0].path_width
	_towers_root = towers_root
	_registry = registry
	_effects = effects
	_map = map
	_default_tower_scene = default_tower_scene
	_economy.money_changed.connect( func(_money: int) -> void : _refresh_ghost())


func is_building() -> bool:
	return building != null


func begin_build(data: TowerData, at: Vector2) -> void :
	building = data
	build_mode_changed.emit(building)
	update_ghost(at)
	ghost_result_changed.emit(ghost_result)


func cancel_build() -> void :
	if building == null:
		return
	building = null
	build_mode_changed.emit(null)
	queue_redraw()


func update_ghost(at: Vector2) -> void :
	ghost_position = at.round()
	_refresh_ghost()



## Чей лимит max_count проверять (в сетевой игре лимит у каждого игрока свой).
var local_owner: int = 1


func validate(data: TowerData, at: Vector2, wallet: Economy = null, owner: int = -1) -> Result:
	var r: float = data.footprint_radius
	if data.is_trap():

		if not _map.is_road(_map.cell_of(at)) or _map.char_at(_map.cell_of(at)) == "~":
			return Result.OFF_PATH
		if EnemyPath.min_distance(_paths, at) > _path_width * 0.5 - r:
			return Result.OFF_PATH
	else:
		if not _map.is_area_buildable(at, r):
			return Result.BLOCKED
		if EnemyPath.min_distance(_paths, at) < _path_width * 0.5 + r + path_clearance:
			return Result.ON_PATH
	if data.max_count > 0 and count_of(data, owner) >= data.max_count:
		return Result.LIMIT
	for child in _towers_root.get_children():
		var other: = child as Tower
		if other == null:
			continue
		var min_dist: float = r + other.data.footprint_radius
		if at.distance_squared_to(other.global_position) < min_dist * min_dist:
			return Result.OVERLAP
	if not (wallet if wallet != null else _economy).can_afford(data.build_cost()):
		return Result.NO_MONEY
	return Result.OK



func count_of(data: TowerData, owner: int = -1) -> int:
	var who: int = owner if owner >= 0 else local_owner
	var count: int = 0
	for child in _towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.data == data and tower.owner_peer == who and not tower.is_queued_for_deletion():
			count += 1
	return count



func try_place(at: Vector2) -> Tower:
	if building == null:
		return null
	return place_tower(building, at)




func place_tower(data: TowerData, at: Vector2, wallet: Economy = null, owner: int = -1) -> Tower:
	var payer: Economy = wallet if wallet != null else _economy
	if validate(data, at, payer, owner) != Result.OK:
		return null
	if not payer.try_spend(data.build_cost()):
		return null
	var tower: = _instantiate(data, at)
	_towers_root.add_child(tower)
	Fx.dust(_effects, tower.global_position, data.footprint_radius * 2.0)
	tower_placed.emit(tower)
	_refresh_ghost()
	return tower



func spawn_puppet(data: TowerData, at: Vector2) -> Tower:
	var tower: = _instantiate(data, at)
	tower.puppet = true
	_towers_root.add_child(tower)
	Fx.dust(_effects, tower.global_position, data.footprint_radius * 2.0)
	tower_placed.emit(tower)
	_refresh_ghost()
	return tower


func _instantiate(data: TowerData, at: Vector2) -> Tower:
	var scene: PackedScene = data.scene if data.scene != null else _default_tower_scene
	var tower: = scene.instantiate() as Tower
	tower.position = _towers_root.to_local(at).round()
	tower.setup(data, _registry, _effects)
	tower.range_bonus = _map.range_bonus_at(at.round())
	return tower


func _refresh_ghost() -> void :
	if building == null:
		return
	var result: Result = validate(building, ghost_position)
	if result != ghost_result:
		ghost_result = result
		ghost_result_changed.emit(ghost_result)
	queue_redraw()


func _draw() -> void :
	if building == null:
		return
	var ok: bool = ghost_result == Result.OK
	var color: Color = Palette.VALID if ok else Palette.INVALID
	var lvl0: TowerLevel = building.levels[0]
	var attack_range: float = roundf(lvl0.splash_radius if building.is_trap()
		else lvl0.attack_range * (1.0 + _map.range_bonus_at(ghost_position))
		* Tower.range_factor_for(building, _registry.range_factor))
	var fill: Color = color
	fill.a = 0.12
	draw_circle(ghost_position, attack_range, fill, true, -1.0, false)
	draw_arc(ghost_position, attack_range, 0.0, TAU, 64, color, 1.0, false)
	draw_set_transform(ghost_position, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, building.footprint_radius + 3.0, 0.0, TAU, 32, color, 1.0, false)
	draw_set_transform(Vector2.ZERO)

	var tint: = Color(1, 1, 1, 0.7) if ok else Color(1.0, 0.55, 0.5, 0.7)
	if building.base_texture != null:
		var frames: int = building.levels.size() * (2 if building.is_trap() else 1)
		var frame: = Vector2(building.base_texture.get_width() / float(frames), building.base_texture.get_height())
		var top_left: Vector2 = ghost_position + Vector2( - floorf(frame.x / 2.0), - frame.y)
		if building.is_trap():
			top_left = ghost_position - (frame * 0.5).floor()
		draw_texture_rect_region(building.base_texture, Rect2(top_left, frame), Rect2(Vector2.ZERO, frame), tint)
	if building.head_texture != null:
		var head: Vector2 = building.head_frame_size()
		draw_texture_rect_region(building.head_texture, 
			Rect2(ghost_position + building.head_offset - (head * 0.5).floor(), head), Rect2(Vector2(head.x * 2.0, 0.0), head), tint)
