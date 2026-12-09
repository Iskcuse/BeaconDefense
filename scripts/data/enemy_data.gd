class_name EnemyData
extends Resource


@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Stats")
@export var max_hp: float = 10.0

@export var speed: float = 80.0

@export_range(0.0, 0.9, 0.05) var armor: float = 0.0

@export var reward: int = 2

@export var base_damage: int = 1

@export var flying: bool = false

@export var hidden: bool = false

@export_range(0.0, 1.0, 0.05) var slow_resistance: float = 0.0

@export var is_boss: bool = false




@export var shell: bool = false
@export var cracked_speed: float = 0.0

@export_group("Visual")

@export var radius: float = 14.0

@export var texture: Texture2D

## Второй спрайт (например, Броненосец в клубке). Тот же размер кадра и число кадров.
@export var alt_texture: Texture2D
@export var frame_count: int = 4

@export var anim_fps: float = 6.0

@export var death_sound: StringName = &"enemy_death"

@export_range(0.0, 1.0, 0.01) var death_shake: float = 0.0

@export var color: Color = Color.WHITE

@export var scene: PackedScene

@export_group("Abilities")

@export var ability: StringName = &""

## Во что распадается после смерти (2 штуки). Пусто — не распадается.
@export var split_child: EnemyData
