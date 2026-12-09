class_name Projectile
extends Node2D






class HitSpec:
	var damage: float = 0.0
	var damage_type: Damage.Type = Damage.Type.PHYSICAL
	var splash_radius: float = 0.0
	var hits_ground: bool = true
	var hits_air: bool = false
	var slow_factor: float = 0.0
	var slow_duration: float = 0.0
	var slow_radius: float = 0.0
	var slow_tint: Color = Color(0, 0, 0, 0)

	var rear_radius: float = 0.0
	var rear_mult: float = 0.5
	var puddle_dps: float = 0.0
	var puddle_visual: bool = false
	var puddle_time: float = 3.0
	var stun: float = 0.0
	var color: Color = Color.WHITE
	var hit_sound: StringName
	var impact_shake: float = 0.0

	var boss_mult: float = 1.0

const ARC_HEIGHT_PER_PX: float = 0.3
const HIT_DISTANCE: float = 3.0

var _hit: HitSpec
var _registry: EnemyRegistry
var _effects: Node
var _texture: Texture2D
var _shadow: Texture2D


var _lobbed: bool = false
var _from: Vector2
var _to: Vector2
var _flight_time: float = 1.0
var _elapsed: float = 0.0
var _arc_height: float = 0.0
var _ground_pos: Vector2


var _target: Enemy
## Последняя точка цели на земле — чтобы взорваться там, даже если цель погибла в полёте.
var _last_ground: Vector2 = Vector2.INF
var _speed: float = 0.0
var _dir: Vector2 = Vector2.RIGHT


func launch_lobbed(from: Vector2, to: Vector2, speed: float, hit: HitSpec, registry: EnemyRegistry, 
		effects: Node, texture: Texture2D) -> void :
	_lobbed = true
	_from = from
	_to = to
	_flight_time = maxf(from.distance_to(to) / speed, 0.05)
	_arc_height = from.distance_to(to) * ARC_HEIGHT_PER_PX
	_ground_pos = from
	position = from
	_init_common(hit, registry, effects, texture)
	_shadow = Fx.texture(Fx.SHADOW)


func launch_homing(from: Vector2, target: Enemy, speed: float, hit: HitSpec, registry: EnemyRegistry, 
		effects: Node, texture: Texture2D) -> void :
	_lobbed = false
	_target = target
	_to = target.body_center()
	_dir = from.direction_to(_to)
	_speed = speed
	position = from
	_init_common(hit, registry, effects, texture)


func _init_common(hit: HitSpec, registry: EnemyRegistry, effects: Node, texture: Texture2D) -> void :
	_hit = hit
	_registry = registry
	_effects = effects
	_texture = texture

	if hit.hits_air and not hit.hits_ground:
		z_index = Enemy.FLYING_Z


func _physics_process(delta: float) -> void :
	if _lobbed:
		_update_lobbed(delta)
	else:
		_update_homing(delta)
	queue_redraw()


func _update_lobbed(delta: float) -> void :
	_elapsed += delta
	var k: float = clampf(_elapsed / _flight_time, 0.0, 1.0)
	_ground_pos = _from.lerp(_to, k)

	position = _ground_pos + Vector2(0.0, - _arc_height * 4.0 * k * (1.0 - k))
	if k >= 1.0:
		_explode(_to, _to)
		queue_free()


func _update_homing(delta: float) -> void :
	var target_alive: bool = is_instance_valid(_target) and _target.is_alive()
	if target_alive:
		_to = _target.body_center()
		_last_ground = _target.global_position
	var step: float = _speed * delta
	if position.distance_to(_to) <= maxf(step, HIT_DISTANCE):
		var ground: Vector2 = _last_ground if _last_ground.is_finite() else _to
		if target_alive:
			if _hit.splash_radius > 0.0:
				_explode(_target.global_position, _to)
			else:
				_apply(_target)
				Fx.hit(_effects, _to, _hit.color)
				Sfx.play_from(self, _hit.hit_sound)
		elif _hit.splash_radius > 0.0:

			_explode(ground, _to)
		if _hit.rear_radius > 0.0:
			_firework(_target if target_alive else null, ground)
		queue_free()
		return
	_dir = position.direction_to(_to)
	position = position.move_toward(_to, step)



func _explode(ground_point: Vector2, visual_point: Vector2) -> void :
	for enemy in _registry.get_in_radius(ground_point, _hit.splash_radius, _hit.hits_ground, _hit.hits_air):
		_apply(enemy)
	Fx.explosion(_effects, visual_point, _hit.splash_radius, _hit.color)
	Sfx.play_from(self, _hit.hit_sound)
	ShakeCamera.add_from(self, _hit.impact_shake)


## Салютница: искры разлетаются ПОЗАДИ цели (по направлению полёта) и бьют и землю, и воздух.
func _firework(target: Enemy, ground: Vector2) -> void :
	if target == null:
		Fx.hit(_effects, _to, _hit.color)
		Sfx.play_from(self, _hit.hit_sound)
	var center: Vector2 = ground + _dir.normalized() * _hit.rear_radius
	if _hit.damage > 0.0:
		for enemy in _registry.get_in_radius(center, _hit.rear_radius, true, true):
			if enemy != target and enemy.is_alive():
				enemy.take_damage(_hit.damage * _hit.rear_mult * (_hit.boss_mult if enemy.data.is_boss else 1.0), _hit.damage_type)
	FireworkBurst.spawn(_effects, center + Vector2(0, -6), _hit.rear_radius)
	if _hit.puddle_visual:
		FirePuddle.spawn(_effects, _registry, center, _hit.rear_radius, _hit.puddle_dps, _hit.puddle_time)


func _apply(enemy: Enemy) -> void :
	enemy.take_damage(_hit.damage * (_hit.boss_mult if enemy.data.is_boss else 1.0), _hit.damage_type)
	if _hit.stun > 0.0 and enemy.is_alive():
		enemy.apply_stun(_hit.stun * (TowerData.BOSS_CONTROL if enemy.data.is_boss else 1.0))
	if _hit.slow_factor > 0.0:
		enemy.apply_slow(_hit.slow_factor, _hit.slow_duration, _hit.slow_tint)
		if _hit.slow_radius > 0.0:
			for other in _registry.get_in_radius(enemy.global_position, _hit.slow_radius, _hit.hits_ground, _hit.hits_air):
				if other != enemy:
					other.apply_slow(_hit.slow_factor, _hit.slow_duration, _hit.slow_tint)
			Fx.hit(_effects, enemy.body_center(), _hit.color if _hit.slow_tint.a > 0.0 else Palette.FOAM)


func _draw() -> void :
	if _lobbed:

		var ground: Vector2 = (_ground_pos - position).round()
		if _shadow != null:
			draw_texture(_shadow, ground - _shadow.get_size() * 0.5)
		else:
			draw_circle(ground, 2.0, Palette.SHADOW, true, -1.0, false)
		if _texture != null:
			draw_texture(_texture, - (_texture.get_size() * 0.5).round())
		else:
			draw_circle(Vector2.ZERO, 3.0, Palette.INK, true, -1.0, false)
			draw_circle(Vector2.ZERO, 2.0, _hit.color, true, -1.0, false)
	else:
		if _texture != null:
			var frame_w: float = _texture.get_width() / float(Tower.DIRECTIONS)
			var frame_h: float = _texture.get_height()
			var region: = Rect2(Tower.direction_index(_dir) * frame_w, 0.0, frame_w, frame_h)
			draw_texture_rect_region(_texture, Rect2( - Vector2(frame_w, frame_h) * 0.5, Vector2(frame_w, frame_h)), region)
		else:
			draw_line( - _dir * 4.0, _dir * 2.0, _hit.color, 1.0, false)
