class_name TowerLevel
extends Resource



@export var cost: int = 100
@export var damage: float = 1.0

@export var cooldown: float = 1.0

@export var attack_range: float = 150.0

@export var splash_radius: float = 0.0

@export var projectile_speed: float = 0.0

@export_range(0.0, 1.0, 0.05) var slow_factor: float = 0.0

@export var slow_duration: float = 0.0

@export var chain_targets: int = 0
@export var chain_range: float = 0.0

@export var burn_dps: float = 0.0
@export var burn_duration: float = 0.0

@export var income: int = 0

@export var units: int = 0

@export var haste: float = 0.0

@export var boss_mult: float = 1.0

@export var knockback: float = 0.0

@export var ground_time: float = 0.0

@export var stun: float = 0.0

@export var bolts: int = 0

@export var pull: float = 0.0


@export var puddle_time: float = 0.0

## Липун: радиус, в котором замедление от попадания расходится на соседей (урон не расходится).
@export var slow_radius: float = 0.0

## Лучемёт: сколько секунд стрельбы даёт полный заряд и сколько длится перезарядка (0 — значения по умолчанию).
@export var beam_fire_time: float = 0.0
@export var beam_reload_time: float = 0.0

## Салютница: искры позади цели (радиус, доля урона ракеты), огненная лужа (урон/с, длительность).
@export var rear_splash_radius: float = 0.0
@export var rear_splash_mult: float = 0.5
@export var fire_puddle_dps: float = 0.0
@export var fire_puddle_time: float = 3.0



func dps() -> float:
	return damage / cooldown * maxi(units, 1)
