class_name Enemy
extends Node2D





signal died(enemy: Enemy)

signal shell_cracked(enemy: Enemy)

signal shell_deflected(enemy: Enemy)

signal ability_triggered(enemy: Enemy, kind: StringName)

const HIT_FLASH_TIME: float = 0.1
const HIT_FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")

const FLY_HEIGHT: float = 12.0

const FLYING_Z: int = 3

const SHELL_BURN_SECONDS: float = 1.5

var data: EnemyData
var hp: float = 0.0
var max_hp: float = 0.0

var armor: float = 0.0
var cracked: bool = false

var progress: float = 0.0

var speed_multiplier: float = 1.0

var net_id: int = 0
var path_index: int = 0

var bounty: int = -1


const REGEN_PER_SECOND: float = 0.03
const DASH_PERIOD: float = 4.0
const DASH_TIME: float = 0.7
const DASH_MULTIPLIER: float = 2.2
var _ability_time: float = 0.0







const LEAP_PERIOD: float = 4.0
const LEAP_DISTANCE: float = 36.0
const RIME_PERIOD: float = 5.0

## Броненосец: катится вдвое быстрее, пока HP выше 25/30 от максимума.
const ROLL_HP_RATIO: float = 25.0 / 30.0
const ROLL_SPEED_MULT: float = 2.0
## Каменщик: бросок раз в STONE_PERIOD секунд (первый — через STONE_FIRST).
const STONE_PERIOD: float = 10.0
const STONE_FIRST: float = 5.0
## Сова: невидима BLINK_HIDE секунд, потом видна BLINK_SHOW.
const BLINK_HIDE: float = 2.5
const BLINK_SHOW: float = 2.0

var _net_cloaked: bool = false
var _is_net_puppet: bool = false
var _was_cloaked: bool = false
const GROW_PER_SECOND: float = 0.04
const GROW_MAX: float = 2.0
const REBIRTH_HP: float = 0.5
const EMBER_HEAL: float = 0.5
const BUBBLE_RADIUS: float = 40.0

var shielded: bool = false:
	set(value):
		if shielded != value:
			shielded = value
			queue_redraw()

var reborn: bool = false
var _base_max_hp: float = 0.0
var _net_slowed: bool = false
var _net_burning: bool = false


var revealed: bool = false:
	set(value):
		if revealed != value:
			revealed = value
			_apply_visual_state()

var reveal_left: float = 0.0

var _path: EnemyPath
var _alive: bool = true
var _hit_flash_left: float = 0.0
var _slow_factor: float = 0.0

const ICE_TINT: Color = Color(0.616, 0.878, 0.878, 1.0)
var _slow_tint: Color = ICE_TINT
var _net_green: bool = false
var _slow_left: float = 0.0
var _burn_dps: float = 0.0
var _burn_left: float = 0.0
var _burn_type: Damage.Type = Damage.Type.FIRE

var _burn_time: float = 0.0
var _anim_time: float = 0.0

var _stun_left: float = 0.0

var _grounded_left: float = 0.0

var _push_immune_left: float = 0.0
var _net_stunned: bool = false
var _net_grounded: bool = false
var _sprite: Sprite2D
var _flash_material: ShaderMaterial

var _body_height: float = 10.0
var _lift: float = 0.0


func setup(enemy_data: EnemyData, path: EnemyPath, start_progress: float = 0.0, hp_multiplier: float = 1.0) -> void :
	data = enemy_data
	max_hp = data.max_hp * hp_multiplier
	hp = max_hp
	_base_max_hp = max_hp
	armor = data.armor
	_path = path
	progress = start_progress
	global_position = _path.sample(progress)
	_body_height = data.radius * 2.0
	if data.flying:
		_lift = FLY_HEIGHT
		z_index = FLYING_Z
	if data.texture != null:
		_create_sprite()


func _create_sprite() -> void :
	var shadow_tex: Texture2D = Fx.texture(Fx.SHADOW)
	if shadow_tex != null:
		var shadow: = Sprite2D.new()
		shadow.texture = shadow_tex
		shadow.show_behind_parent = true
		add_child(shadow)
	_sprite = Sprite2D.new()
	_sprite.texture = data.texture
	_sprite.hframes = data.frame_count * (2 if data.shell else 1)
	var frame_size: Vector2 = data.texture.get_size() / Vector2(_sprite.hframes, 1)
	_sprite.offset = Vector2(0, - floorf(frame_size.y / 2.0) - _lift)

	_sprite.show_behind_parent = true
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	_sprite.material = _flash_material
	add_child(_sprite)
	_body_height = frame_size.y



func advance(delta: float) -> bool:
	_update_slow(delta)
	_update_burn(delta)
	if not _alive:
		return false
	_update_control(delta)
	_update_ability(delta)
	progress += current_speed() * delta
	if progress >= _path.get_length():
		_alive = false
		return true
	var new_position: Vector2 = _path.sample(progress)
	var dx: float = new_position.x - global_position.x
	global_position = new_position
	if _sprite != null:
		if absf(dx) > 0.001:
			_sprite.flip_h = dx < 0.0
		_anim_time += delta * data.anim_fps * maxf(speed_multiplier, 0.15)
		_update_frame()
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(_hit_flash_left - delta, 0.0)
		_apply_visual_state()
	return false




func take_damage(amount: float, type: Damage.Type) -> float:
	if shielded and _alive and amount > 0.0:
		shielded = false
		ability_triggered.emit(self, &"bubble_pop")
		return 0.0
	var intact: bool = _alive and data.shell and not cracked
	var dealt: float = _deal(amount, type, true)
	if intact and _alive:
		if type != Damage.Type.EXPLOSIVE:
			shell_deflected.emit(self)
		elif amount > 0.0:
			crack()
	return dealt



func crack() -> void :
	if cracked or not data.shell or not _alive:
		return
	cracked = true
	armor = 0.0
	_update_frame()
	queue_redraw()
	shell_cracked.emit(self)



func _update_frame() -> void :
	if _sprite != null:
		if data.alt_texture != null:
			var want: Texture2D = data.alt_texture if is_rolling() else data.texture
			if _sprite.texture != want:
				_sprite.texture = want
		_sprite.frame = floori(_anim_time) % data.frame_count + (data.frame_count if cracked else 0)


func _deal(amount: float, type: Damage.Type, flash: bool) -> float:
	if not _alive:
		return 0.0
	if data.ability == &"ember" and type == Damage.Type.FIRE:

		var heal: float = Damage.apply(amount, type, armor) * EMBER_HEAL
		hp = minf(hp + heal, max_hp)
		if flash:
			ability_triggered.emit(self, &"ember_heal")
		queue_redraw()
		return 0.0
	var dealt: float = Damage.apply(amount, type, armor)
	hp -= dealt
	if flash:
		_hit_flash_left = HIT_FLASH_TIME
		_apply_visual_state()
	elif hp < max_hp:
		queue_redraw()
	if hp <= 0.0 and data.ability == &"rebirth" and not reborn:

		reborn = true
		hp = max_hp * REBIRTH_HP
		_burn_left = 0.0
		_burn_dps = 0.0
		_apply_visual_state()
		ability_triggered.emit(self, &"rebirth")
		return dealt
	if hp <= 0.0:
		_alive = false
		died.emit(self)
	return dealt




func apply_burn(dps: float, duration: float, type: Damage.Type = Damage.Type.FIRE) -> void :
	if not _alive or dps <= 0.0 or duration <= 0.0 or data.ability == &"ember":
		return
	if dps > _burn_dps + 0.001 or _burn_left <= 0.0:
		_burn_dps = dps
		_burn_left = duration
	elif is_equal_approx(dps, _burn_dps):
		_burn_left = maxf(_burn_left, duration)
	_burn_type = type
	_apply_visual_state()


func is_burning() -> bool:
	return _net_burning or (_burn_left > 0.0 and _burn_dps > 0.0)


func _update_burn(delta: float) -> void :
	if _burn_left <= 0.0:
		return
	var step: float = minf(delta, _burn_left)
	_burn_left -= delta

	_deal(_burn_dps * step, _burn_type, false)
	if data.shell and not cracked:
		_burn_time += step

		if _burn_time >= SHELL_BURN_SECONDS - 0.0001:
			crack()
	if _burn_left <= 0.0:
		_burn_left = 0.0
		_burn_dps = 0.0
		_burn_time = 0.0
		_apply_visual_state()




func apply_slow(factor: float, duration: float, tint: Color = Color(0, 0, 0, 0)) -> void :
	_slow_tint = tint if tint.a > 0.0 else ICE_TINT
	if not _alive or factor <= 0.0 or duration <= 0.0:
		return
	var effective: float = clampf(factor * (1.0 - data.slow_resistance), 0.0, 1.0)
	if effective > _slow_factor + 0.001 or _slow_left <= 0.0:
		_slow_factor = effective
		_slow_left = duration
	elif is_equal_approx(effective, _slow_factor):
		_slow_left = maxf(_slow_left, duration)
	speed_multiplier = 1.0 - _slow_factor
	_apply_visual_state()


func is_slowed() -> bool:
	return _net_slowed or (_slow_left > 0.0 and _slow_factor > 0.0)





func apply_stun(seconds: float) -> void :
	if not _alive or seconds <= 0.0:
		return
	_stun_left = maxf(_stun_left, seconds)
	_apply_visual_state()


func is_stunned() -> bool:
	return _net_stunned or _stun_left > 0.0



func ground(seconds: float) -> void :
	if not _alive or not data.flying or seconds <= 0.0:
		return
	_grounded_left = maxf(_grounded_left, seconds)
	_apply_lift()


func is_grounded() -> bool:
	return data.flying and (_net_grounded or _grounded_left > 0.0)





func knock_back(pixels: float, immune: float = 0.0) -> bool:
	if not _alive or pixels <= 0.0 or (immune > 0.0 and _push_immune_left > 0.0):
		return false
	progress = maxf(progress - pixels, 0.0)
	global_position = _path.sample(progress)
	_push_immune_left = maxf(_push_immune_left, immune)
	return true


func _update_control(delta: float) -> void :
	_push_immune_left = maxf(_push_immune_left - delta, 0.0)
	if _stun_left > 0.0:
		_stun_left = maxf(_stun_left - delta, 0.0)
		if _stun_left == 0.0:
			_apply_visual_state()
	if _grounded_left > 0.0:
		_grounded_left = maxf(_grounded_left - delta, 0.0)
		if _grounded_left == 0.0:
			_apply_lift()



func _apply_lift() -> void :
	if not data.flying:
		return
	_lift = 0.0 if is_grounded() else FLY_HEIGHT
	z_index = 0 if is_grounded() else FLYING_Z
	if _sprite != null:
		var frame_height: float = data.texture.get_height()
		_sprite.offset = Vector2(0, - floorf(frame_height / 2.0) - _lift)
	queue_redraw()




func net_flags() -> int:
	return (1 if is_slowed() else 0) | (2 if is_burning() else 0) | (4 if revealed else 0) | (8 if cracked else 0)\
	| (16 if is_grounded() else 0) | (32 if is_stunned() else 0) | (64 if shielded else 0) | (128 if reborn else 0) | (256 if _slow_tint != ICE_TINT and is_slowed() else 0) | (512 if is_cloaked() else 0)



func net_apply(target_progress: float, new_hp: float, new_max_hp: float, new_speed_multiplier: float, flags: int) -> void :
	var error: float = target_progress - progress
	progress = target_progress if absf(error) > 24.0 else progress + error * 0.5
	global_position = _path.sample(minf(progress, _path.get_length()))
	hp = new_hp
	max_hp = new_max_hp
	speed_multiplier = new_speed_multiplier
	_net_slowed = flags & 1 != 0
	_net_burning = flags & 2 != 0
	revealed = flags & 4 != 0
	if flags & 8 != 0:
		crack()
	_net_stunned = flags & 32 != 0
	_net_green = flags & 256 != 0
	_is_net_puppet = true
	var cloak_now: bool = flags & 512 != 0
	if cloak_now != _net_cloaked:
		_net_cloaked = cloak_now
		_apply_visual_state()
	shielded = flags & 64 != 0
	var was_reborn: bool = reborn
	reborn = flags & 128 != 0
	if reborn and not was_reborn:
		ability_triggered.emit(self, &"rebirth")
	var grounded: bool = flags & 16 != 0
	if grounded != _net_grounded:
		_net_grounded = grounded
		_apply_lift()
	_apply_visual_state()


func _update_slow(delta: float) -> void :
	if _slow_left <= 0.0:
		return
	_slow_left -= delta
	if _slow_left <= 0.0:
		_slow_factor = 0.0
		speed_multiplier = 1.0
		_apply_visual_state()



func remaining_distance() -> float:
	return _path.get_length() - progress


func current_speed() -> float:
	if is_stunned():
		return 0.0
	var base: float = data.cracked_speed if cracked else data.speed
	return base * speed_multiplier * (DASH_MULTIPLIER if is_dashing() else 1.0) * (ROLL_SPEED_MULT if is_rolling() else 1.0)


func is_cloaked() -> bool:
	if data.ability != &"blink":
		return false
	if _is_net_puppet:
		return _net_cloaked
	return fmod(_ability_time, BLINK_HIDE + BLINK_SHOW) < BLINK_HIDE


func is_rolling() -> bool:
	return data.ability == &"roll" and hp > max_hp * ROLL_HP_RATIO


func is_dashing() -> bool:
	return data.ability == &"dash" and fmod(_ability_time, DASH_PERIOD) >= DASH_PERIOD - DASH_TIME


func _update_ability(delta: float) -> void :
	if data.ability == &"" or data.ability == &"none":
		return
	var before: float = _ability_time
	_ability_time += delta
	match data.ability:
		&"regen":
			if hp < max_hp:
				hp = minf(hp + max_hp * REGEN_PER_SECOND * delta, max_hp)
				queue_redraw()
		&"leap":
			if floori(_ability_time / LEAP_PERIOD) > floori(before / LEAP_PERIOD) and not is_stunned():
				progress = minf(progress + LEAP_DISTANCE, _path.get_length())
				ability_triggered.emit(self, &"leap")
		&"rime":
			if floori(_ability_time / RIME_PERIOD) > floori(before / RIME_PERIOD):
				ability_triggered.emit(self, &"rime")
		&"blink":
			var cloaked: bool = is_cloaked()
			if cloaked != _was_cloaked:
				_was_cloaked = cloaked
				_apply_visual_state()
		&"stone":
			var shift: float = STONE_PERIOD - STONE_FIRST
			if floori((_ability_time + shift) / STONE_PERIOD) > floori((before + shift) / STONE_PERIOD):
				ability_triggered.emit(self, &"stone")
		&"grow":
			if max_hp < _base_max_hp * GROW_MAX:
				var grown: float = minf(max_hp * (1.0 + GROW_PER_SECOND * delta), _base_max_hp * GROW_MAX)
				hp += grown - max_hp
				max_hp = grown
				queue_redraw()


func reward() -> int:
	return data.reward if bounty < 0 else bounty


func is_alive() -> bool:
	return _alive



func is_flying() -> bool:
	return data.flying and not is_grounded()



func is_targetable_by(hits_ground: bool, hits_air: bool) -> bool:
	if (data.hidden or is_cloaked()) and not revealed:
		return false
	return _alive and (hits_air if is_flying() else hits_ground)



func body_center() -> Vector2:
	return global_position + Vector2(0.0, - _body_height * 0.5 - _lift)



func predict_position(seconds: float) -> Vector2:
	return _path.sample(progress + current_speed() * seconds)


func _apply_visual_state() -> void :
	if _flash_material != null:
		_flash_material.set_shader_parameter("flash", 1.0 if _hit_flash_left > 0.0 else 0.0)
		_flash_material.set_shader_parameter("tint", 0.45 if is_slowed() or is_stunned() else 0.0)
		var green: bool = (_net_green or _slow_tint != ICE_TINT) and is_slowed() and not is_stunned()
		_flash_material.set_shader_parameter("tint_color", Color(0.56, 0.86, 0.36, 1.0) if green else ICE_TINT)
	if _sprite != null:

		_sprite.self_modulate = Color.WHITE.lerp(Palette.GOLD, 0.6) if is_burning() else Color.WHITE

		if (data.hidden or is_cloaked()) and not revealed:
			_sprite.self_modulate.a = 0.35
	queue_redraw()


func _draw() -> void :
	if _sprite == null:
		_draw_fallback_body()
	if shielded:

		var center: = Vector2(0.0, - _body_height * 0.5 - _lift).round()
		var r: float = roundf(maxf(_body_height * 0.5, data.radius) + 2.0)
		draw_arc(center, r, 0.0, TAU, 24, Palette.FOAM, 1.0, false)
		draw_rect(Rect2(center + Vector2( - r * 0.5, - r * 0.6).round(), Vector2(2, 1)), Palette.WHITE)
	if hp < max_hp:
		var bar_width: float = maxf(10.0, roundf(_body_height * 0.75))
		var top_left: = Vector2( - roundf(bar_width * 0.5), - _body_height - 4.0 - _lift)
		draw_rect(Rect2(top_left - Vector2.ONE, Vector2(bar_width + 2.0, 4.0)), Palette.INK)
		draw_rect(Rect2(top_left, Vector2(bar_width, 2.0)), Palette.SLATE_2)
		var fill: float = roundf(bar_width * clampf(hp / max_hp, 0.0, 1.0))
		draw_rect(Rect2(top_left, Vector2(fill, 2.0)), Palette.GOLD if data.is_boss else Palette.HP_FILL)


func _draw_fallback_body() -> void :
	var r: float = data.radius
	draw_circle(Vector2.ZERO, r, Palette.SHADOW, true, -1.0, false)
	var body: Color = Palette.HIT_FLASH if _hit_flash_left > 0.0 else data.color
	if is_slowed():
		body = body.lerp(Palette.FOAM, 0.45)
	if is_burning():
		body = body.lerp(Palette.ORANGE, 0.5)
	var center: = Vector2(0.0, - r - _lift)
	draw_circle(center, r, Palette.ENEMY_DARK, true, -1.0, false)
	draw_circle(center, r - 1.0, body, true, -1.0, false)
