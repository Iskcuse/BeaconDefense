class_name LevelData
extends Resource



const DIFFICULTY_NAMES: Array[String] = ["Лёгкая", "Средняя", "Сложная"]

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_range(0, 2) var difficulty: int = 0
@export var layout: MapLayout


@export var paths: Array[PackedVector2Array] = []
@export var path_width: float = 32.0
@export var wave_set: WaveSet
@export var loadout: Array[TowerData] = []
@export var starting_money: int = 400
@export var base_lives: int = 100

@export var requires: StringName

@export var theme: StringName = &"grass"

@export var reward_tower: StringName

## Сколько жемчуга всего за 3 звезды (0 — обычная награда по сложности). Делится по звёздам: 1/3, 2/3, всё.
@export var pearl_reward: int = 0


func difficulty_name() -> String:
	return DIFFICULTY_NAMES[clampi(difficulty, 0, DIFFICULTY_NAMES.size() - 1)]



func build_curve(path_index: int) -> Curve2D:
	var curve: = Curve2D.new()
	for point in paths[path_index]:
		curve.add_point(point)
	return curve
