class_name TowerData
extends Resource


@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D

@export var unlock_cost: int = 0

@export var requires_level: StringName


enum AttackKind{
	PROJECTILE, 
	PULSE, 
	TRAP, 
	INCOME, 
	SUMMON, 
	AURA, 
	PUDDLE, 
	PULL, 
	BEAM, 
}
enum ProjectileStyle{HOMING, LOBBED}

enum Category{GROUND, AIR, TRAP, ECONOMY, SUPPORT}

const CATEGORY_NAMES: Dictionary = {
	Category.GROUND: "Наземная", 
	Category.AIR: "Воздушная", 
	Category.TRAP: "Ловушка", 
	Category.ECONOMY: "Экономика", 
	Category.SUPPORT: "Поддержка", 
}


const BOSS_CONTROL: float = 0.35


const CHAIN_FALLOFF: float = 0.75

@export var damage_type: Damage.Type = Damage.Type.PHYSICAL
@export var attack_kind: AttackKind = AttackKind.PROJECTILE
@export var projectile_style: ProjectileStyle = ProjectileStyle.HOMING

@export var hits_ground: bool = true
@export var hits_air: bool = false

## Если >= 0: башня начинает бить воздух с этого уровня (0 — первый уровень).
@export var air_from_level: int = -1
## Если >= 0: башня начинает бить землю с этого уровня (при hits_ground = false).
@export var ground_from_level: int = -1

@export var max_count: int = 0
@export var default_targeting: Targeting.Mode = Targeting.Mode.FIRST

@export var footprint_radius: float = 22.0

@export var levels: Array[TowerLevel] = []

@export_group("Visual")

@export var base_texture: Texture2D

@export var head_texture: Texture2D

@export var head_offset: Vector2 = Vector2(0, -14)

## Если true: в head_texture по строке на каждый уровень (строка = уровень, 8 направлений по горизонтали).
@export var head_per_level: bool = false

## Расстояние от центра головы до дула (откуда вылетает снаряд).
@export var muzzle_distance: float = 6.0

## Цельный спрайт башни (без отдельной головы): башня разворачивается к цели влево/вправо.
@export var flip_facing: bool = false

## Цвет оттенка замедленных этой башней врагов (прозрачный — обычный ледяной).
@export var slow_tint: Color = Color(0, 0, 0, 0)
## Для flip_facing: где дуло относительно основания башни, когда она смотрит вправо.
@export var muzzle_offset: Vector2 = Vector2.ZERO

@export var projectile_texture: Texture2D

@export var fire_sound: StringName
@export var hit_sound: StringName

@export_range(0.0, 1.0, 0.01) var impact_shake: float = 0.0

@export var color: Color = Color.WHITE

@export var scene: PackedScene


func category() -> Category:
	if attack_kind == AttackKind.TRAP:
		return Category.TRAP
	if attack_kind == AttackKind.INCOME:
		return Category.ECONOMY
	if attack_kind == AttackKind.AURA:
		return Category.SUPPORT
	if hits_air and not hits_ground and ground_from_level < 0:
		return Category.AIR
	return Category.GROUND


func head_frame_size() -> Vector2:
	if head_texture == null:
		return Vector2.ZERO
	var rows: int = levels.size() if head_per_level else 1
	return Vector2(head_texture.get_width() / 8.0, head_texture.get_height() / float(maxi(rows, 1)))


func hits_air_at(level: int) -> bool:
	return hits_air or (air_from_level >= 0 and level >= air_from_level)


func hits_ground_at(level: int) -> bool:
	return hits_ground or (ground_from_level >= 0 and level >= ground_from_level)


func can_ever_hit_air() -> bool:
	return hits_air or air_from_level >= 0


func is_beam() -> bool:
	return attack_kind == AttackKind.BEAM


func is_income() -> bool:
	return attack_kind == AttackKind.INCOME



func is_passive() -> bool:
	return attack_kind == AttackKind.INCOME or attack_kind == AttackKind.AURA


func is_trap() -> bool:
	return attack_kind == AttackKind.TRAP


func max_level() -> int:
	return levels.size() - 1


func build_cost() -> int:
	return levels[0].cost



func total_cost(level: int) -> int:
	var total: int = 0
	for i in range(level + 1):
		total += levels[i].cost
	return total
