class_name OilPuddle
extends Node2D






const IGNITED_TIME: float = 3.0

const SLOW_LINGER: float = 0.3

const BURN_TIME: float = 1.5
const FLICKER_FPS: float = 8.0

signal ignited(puddle: OilPuddle)

var radius: float = 16.0
var slow_factor: float = 0.4
var burn_dps: float = 4.0
var life: float = 6.0
var puppet: bool = false
var is_ignited: bool = false

var _registry: EnemyRegistry
var _flicker: float = 0.0


func setup(registry: EnemyRegistry, at: Vector2, s: TowerLevel, is_puppet: bool) -> void :
	_registry = registry
	global_position = at.round()
	radius = s.splash_radius
	slow_factor = s.slow_factor
	burn_dps = s.burn_dps
	life = s.puddle_time
	puppet = is_puppet

	z_index = -1


func _physics_process(delta: float) -> void :
	tick(delta)


func tick(delta: float) -> void :
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	_flicker = fmod(_flicker + delta * FLICKER_FPS, 2.0)
	if is_ignited:
		queue_redraw()
	for enemy in _registry.get_in_radius(global_position, radius, true, false):
		if not is_ignited and enemy.is_burning():
			ignite()
		if puppet:
			continue
		if slow_factor > 0.0:
			enemy.apply_slow(slow_factor, SLOW_LINGER)
		if is_ignited and burn_dps > 0.0:
			enemy.apply_burn(burn_dps, BURN_TIME * _registry.burn_factor, Damage.Type.FIRE)


func ignite() -> void :
	if is_ignited:
		return
	is_ignited = true
	life = minf(life, IGNITED_TIME)
	Sfx.play_from(self, &"oil_ignite")
	ignited.emit(self)
	queue_redraw()


func _draw() -> void :

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	var fade: float = clampf(life / 0.6, 0.0, 1.0)
	if is_ignited:
		draw_circle(Vector2.ZERO, radius, Color(Palette.RED_DARK, 0.75 * fade), true, -1.0, false)
		draw_circle(Vector2.ZERO, radius * 0.7, Color(Palette.ORANGE, 0.8 * fade), true, -1.0, false)
		draw_circle(Vector2.ZERO, radius * 0.35, Color(Palette.GOLD, 0.9 * fade), true, -1.0, false)
	else:
		draw_circle(Vector2.ZERO, radius, Color(Palette.INK, 0.7 * fade), true, -1.0, false)
		draw_circle(Vector2( - radius * 0.3, - radius * 0.3), radius * 0.3, Color(Palette.SLATE_3, 0.6 * fade), true, -1.0, false)
	draw_set_transform(Vector2.ZERO)
	if is_ignited:
		var step: int = floori(_flicker)
		for i in range(6):
			var angle: float = TAU * i / 6.0 + step * 0.5
			var at: = Vector2(cos(angle) * radius * 0.8, sin(angle) * radius * 0.4).round()
			draw_rect(Rect2(at + Vector2(-1, -3 - (i + step) % 2), Vector2(2, 3)), Palette.GOLD if i % 2 == 0 else Palette.ORANGE)
