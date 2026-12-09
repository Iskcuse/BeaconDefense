class_name FirePuddle
extends Node2D

## Огненный след салюта: жжёт наземных врагов, которые в него наступают.

const TICK: float = 0.25

var radius: float = 15.0
var dps: float = 5.0
var lifetime: float = 3.0
var _registry: EnemyRegistry
var _left: float = 0.0
var _tick_left: float = 0.0


static func spawn(parent: Node, registry: EnemyRegistry, at: Vector2, puddle_radius: float, damage_per_second: float, seconds: float) -> FirePuddle:
	var puddle: = FirePuddle.new()
	puddle._registry = registry
	puddle.position = at
	puddle.radius = puddle_radius
	puddle.dps = damage_per_second
	puddle.lifetime = seconds
	puddle._left = seconds
	puddle.z_index = -1
	parent.add_child(puddle)
	return puddle


func _physics_process(delta: float) -> void :
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += TICK
		if dps > 0.0 and _registry != null:
			for enemy in _registry.get_in_radius(global_position, radius, true, false):
				enemy.take_damage(dps * TICK, Damage.Type.FIRE)
	queue_redraw()


func _draw() -> void :
	var fade: float = clampf(_left / minf(lifetime, 0.6), 0.0, 1.0)
	var t: float = Time.get_ticks_msec() * 0.012
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(Palette.RED_DARK, 0.45 * fade), true, -1.0, false)
	draw_circle(Vector2.ZERO, radius * 0.7, Color(Palette.ORANGE, 0.45 * fade), true, -1.0, false)
	draw_set_transform(Vector2.ZERO)
	for i in range(5):
		var a: float = TAU * i / 5.0 + t * 0.3
		var at: Vector2 = (Vector2(cos(a) * radius * 0.6, sin(a) * radius * 0.3)).round()
		var h: float = 2.0 + roundf(1.5 + sin(t + i * 1.7) * 1.5)
		draw_rect(Rect2(at + Vector2(0, - h), Vector2(1, h)), Color(Palette.GOLD, fade))
		draw_rect(Rect2(at + Vector2(0, - h - 1), Vector2(1, 1)), Color(Palette.CREAM, fade))
