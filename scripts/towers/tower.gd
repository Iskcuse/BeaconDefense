class_name Tower
extends Node2D


















signal stats_changed(tower: Tower)

signal fired(tower: Tower, target: Enemy)


const MAX_SHOTS_PER_TICK: int = 8
const DIRECTIONS: int = 8

const RECOIL_TIME: float = 0.12

const TRAP_SPRUNG_TIME: float = 0.5

const SPIN_FPS: float = 10.0

const GULL_REACH: float = 34.0

const GULL_SPEED: float = 40.0
const GULL_FLY_HEIGHT: float = 14.0
const GULL_DIVE_TIME: float = 0.18
const GULL_FLAP_FPS: float = 6.0

const HASTE_REFRESH: float = 0.25

const PUSH_IMMUNE: float = 1.0

const STORM_BOLT_MULT: float = 1.5
const STORM_EXTRA_BOLTS: int = 1

const MAX_PUDDLES: int = 2

## Лучемёт: полный заряд держится BEAM_FIRE_TIME секунд стрельбы, перезарядка с нуля — BEAM_RELOAD_TIME.
const BEAM_FIRE_TIME: float = 10.0
const BEAM_RELOAD_TIME: float = 15.0
## Зажатая кнопка «Зарядка» ускоряет зарядку во столько раз.
const BEAM_CHARGE_BOOST: float = 2.0
## Зажатая «Зарядка» во время стрельбы подзаряжает со скоростью 15% от обычной перезарядки.
const BEAM_FIRING_CHARGE: float = 0.15
const BEAM_TICK: float = 0.1
## Сколько держится подсветка невидимок лампой после того, как луч ушёл.
const BEAM_REVEAL_LINGER: float = 0.4
const BEAM_VISUAL_TIME: float = 0.2

var data: TowerData
var level: int = 0

var range_bonus: float = 0.0
var targeting_mode: Targeting.Mode = Targeting.Mode.FIRST

var invested: int = 0


var refundable: bool = true

var frozen_left: float = 0.0

var net_id: int = 0
var owner_peer: int = 1
var owner_color: Color = Color(0, 0, 0, 0):
	set(value):
		owner_color = value
		queue_redraw()

var puppet: bool = false
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

var upgrade_hint: bool = false:
	set(value):
		if upgrade_hint != value:
			upgrade_hint = value
			queue_redraw()

var _registry: EnemyRegistry
var _effects: Node2D
var _cooldown_left: float = 0.0
var _aim_dir: Vector2 = Vector2.DOWN
var _recoil_left: float = 0.0
var _sprung_left: float = 0.0
var _spin: float = 0.0
var _base_sprite: Sprite2D
var _head_sprite: Sprite2D
var _drop_tweens: Array[Tween] = []

var _gulls: Array[Sprite2D] = []
var _gull_cooldowns: Array[float] = []
var _gull_dive: Array[float] = []
var _gull_dive_offset: Array[Vector2] = []
var _orbit: float = 0.0
var _flap: float = 0.0

var haste: float = 0.0
var _haste_check_left: float = 0.0
var _puddles: Array[OilPuddle] = []

## Лучемёт: заряд 0..1, перезарядка, зажата ли кнопка «Зарядка».
var charge: float = 1.0
var reloading: bool = false
var charging_held: bool = false
var _beam_target: Enemy
var _beam_tick_left: float = 0.0
var _beam_visual_left: float = 0.0
var _beam_was_firing: bool = false

var facing_left: bool = false


func setup(tower_data: TowerData, registry: EnemyRegistry, effects: Node2D) -> void :
	data = tower_data
	_registry = registry
	_effects = effects
	level = 0
	invested = data.build_cost()
	targeting_mode = data.default_targeting
	if data.is_trap():

		z_index = -1
	if data.base_texture != null:
		_base_sprite = Sprite2D.new()
		_base_sprite.texture = data.base_texture
		var frames: int = data.levels.size() * (2 if data.is_trap() else 1)
		_base_sprite.hframes = frames
		if not data.is_trap():
			_base_sprite.offset = Vector2(0, - floorf(data.base_texture.get_height() / 2.0))
		add_child(_base_sprite)
	if data.head_texture != null:
		_head_sprite = Sprite2D.new()
		_head_sprite.texture = data.head_texture
		if data.head_per_level:
			_head_sprite.vframes = data.levels.size()
		_head_sprite.hframes = DIRECTIONS
		add_child(_head_sprite)
	if data.attack_kind == TowerData.AttackKind.SUMMON:
		_sync_gulls()
	_update_visuals()


func stats() -> TowerLevel:
	return data.levels[level]


func can_hit_air() -> bool:
	return data.hits_air_at(level)


func can_hit_ground() -> bool:
	return data.hits_ground_at(level)



func attack_range() -> float:
	return stats().attack_range * (1.0 + range_bonus) * weather_factor()



func weather_factor() -> float:
	return range_factor_for(data, _registry.range_factor) if _registry != null else 1.0



static func range_factor_for(tower_data: TowerData, factor: float) -> float:
	return 1.0 if tower_data.damage_type == Damage.Type.LIGHT else factor




func freeze(seconds: float, tint: Color = Palette.FOAM) -> void :
	if data.is_passive() or seconds <= 0.0:
		return
	frozen_left = maxf(frozen_left, seconds)
	modulate = Color.WHITE.lerp(tint, 0.55)


func can_upgrade() -> bool:
	return level < data.max_level()



func next_upgrade_cost() -> int:
	return data.levels[level + 1].cost if can_upgrade() else -1


func apply_upgrade() -> void :
	assert (can_upgrade())
	level += 1
	invested += stats().cost
	refundable = false
	_sync_gulls()
	_update_visuals()
	stats_changed.emit(self)
	queue_redraw()


func sell_value(sell_ratio: float) -> int:
	return invested if refundable else floori(invested * sell_ratio)


func cycle_targeting() -> void :
	targeting_mode = Targeting.next_mode(targeting_mode)
	stats_changed.emit(self)



func has_targeting() -> bool:
	return data.attack_kind in [TowerData.AttackKind.PROJECTILE, TowerData.AttackKind.SUMMON, TowerData.AttackKind.PUDDLE, 
		TowerData.AttackKind.BEAM]



func _spins() -> bool:
	return data.attack_kind in [TowerData.AttackKind.INCOME, TowerData.AttackKind.AURA, TowerData.AttackKind.PULL]



static func direction_index(dir: Vector2) -> int:
	return posmod(roundi(dir.angle() / (TAU / DIRECTIONS)), DIRECTIONS)


func _physics_process(delta: float) -> void :
	tick(delta)


func tick(delta: float) -> void :
	if _recoil_left > 0.0:
		_recoil_left = maxf(_recoil_left - delta, 0.0)
		_update_visuals()
	if _sprung_left > 0.0:
		_sprung_left = maxf(_sprung_left - delta, 0.0)
		if _sprung_left == 0.0:
			_update_visuals()
	if _spins():
		var frame: int = floori(_spin)
		_spin = fmod(_spin + delta * SPIN_FPS * (0.5 if data.attack_kind == TowerData.AttackKind.AURA else 1.0), DIRECTIONS)
		if floori(_spin) != frame:
			_update_visuals()
	if data.is_passive():
		return
	if frozen_left > 0.0:
		frozen_left = maxf(frozen_left - delta, 0.0)
		if frozen_left == 0.0:
			modulate = Color.WHITE
		return
	_haste_check_left -= delta
	if _haste_check_left <= 0.0:
		_haste_check_left = HASTE_REFRESH
		haste = haste_from_neighbours()
	if data.attack_kind == TowerData.AttackKind.SUMMON:
		_tick_gulls(delta)
		return
	if data.is_beam():
		_tick_beam(delta)
		return
	if puppet:
		return
	_cooldown_left -= delta * (1.0 + haste)
	var shots: int = 0
	while _cooldown_left <= 0.0 and shots < MAX_SHOTS_PER_TICK:
		var s: TowerLevel = stats()
		var target: Enemy = Targeting.pick(_registry.active, global_position, attack_range(), targeting_mode, 
			can_hit_ground(), can_hit_air())
		if target == null:

			_cooldown_left = 0.0
			return
		match data.attack_kind:
			TowerData.AttackKind.PROJECTILE:
				_fire(target, s)
			TowerData.AttackKind.PULSE:
				_pulse(s)
			TowerData.AttackKind.TRAP:
				_spring(s)
			TowerData.AttackKind.PUDDLE:
				_throw_barrel(target, s)
			TowerData.AttackKind.PULL:
				_whirl(s)
		fired.emit(self, target)

		_cooldown_left += s.cooldown
		shots += 1



func play_remote_attack(target: Enemy) -> void :
	var s: TowerLevel = stats()
	match data.attack_kind:
		TowerData.AttackKind.PROJECTILE:
			if target != null and target.is_inside_tree():
				_fire(target, s)
		TowerData.AttackKind.PULSE:
			_pulse(s)
		TowerData.AttackKind.TRAP:
			_spring(s)
		TowerData.AttackKind.PUDDLE:
			if target != null and target.is_inside_tree():
				_throw_barrel(target, s)
		TowerData.AttackKind.PULL:
			_whirl(s)
		TowerData.AttackKind.SUMMON:
			if target != null and target.is_inside_tree():
				_peck(_nearest_gull(target.global_position), target, s)
		TowerData.AttackKind.BEAM:
			if target != null and target.is_inside_tree():
				if _beam_target != target:
					Sfx.play_from(self, data.fire_sound)
				_beam_target = target
				_beam_visual_left = BEAM_VISUAL_TIME
				_face(target.global_position)
				_update_visuals()



func set_level_silent(new_level: int) -> void :
	while level < mini(new_level, data.max_level()):
		level += 1
		invested += stats().cost
		refundable = false
	_sync_gulls()
	_update_visuals()
	stats_changed.emit(self)
	queue_redraw()


func muzzle_local() -> Vector2:
	if data.flip_facing:
		return Vector2(data.muzzle_offset.x * (-1.0 if facing_left else 1.0), data.muzzle_offset.y)
	return data.head_offset + _aim_dir * data.muzzle_distance


func _face(target_pos: Vector2) -> void :
	_aim_dir = global_position.direction_to(target_pos)
	if data.flip_facing and absf(target_pos.x - global_position.x) > 2.0:
		facing_left = target_pos.x < global_position.x


func _fire(target: Enemy, s: TowerLevel) -> void :
	Sfx.play_from(self, data.fire_sound)
	_face(target.global_position)
	_recoil_left = RECOIL_TIME
	_update_visuals()
	var muzzle: Vector2 = global_position + muzzle_local()
	if s.projectile_speed <= 0.0:
		_hit_instant(target, s, muzzle)
		return
	var projectile: = Projectile.new()
	var hit: = Projectile.HitSpec.new()
	hit.damage = 0.0 if puppet else s.damage
	hit.damage_type = data.damage_type
	hit.splash_radius = s.splash_radius
	hit.hits_ground = can_hit_ground()
	hit.hits_air = can_hit_air()
	hit.slow_factor = 0.0 if puppet else s.slow_factor
	hit.slow_duration = s.slow_duration
	hit.slow_radius = s.slow_radius
	hit.slow_tint = data.slow_tint
	hit.rear_radius = s.rear_splash_radius
	hit.rear_mult = s.rear_splash_mult
	hit.puddle_dps = 0.0 if puppet else s.fire_puddle_dps
	hit.puddle_visual = s.fire_puddle_dps > 0.0
	hit.puddle_time = s.fire_puddle_time
	hit.stun = 0.0 if puppet else s.stun
	hit.color = data.color
	hit.hit_sound = data.hit_sound
	hit.impact_shake = data.impact_shake
	hit.boss_mult = s.boss_mult
	if data.projectile_style == TowerData.ProjectileStyle.LOBBED:
		var aim_point: Vector2 = _lead_target(target, s.projectile_speed)
		projectile.launch_lobbed(muzzle, aim_point, s.projectile_speed, hit, _registry, _effects, data.projectile_texture)
	else:
		projectile.launch_homing(muzzle, target, s.projectile_speed, hit, _registry, _effects, data.projectile_texture)
	_effects.add_child(projectile)


func _hit_instant(target: Enemy, s: TowerLevel, muzzle: Vector2) -> void :
	if s.bolts > 0:
		_hit_bolts(target, s)
		return
	if s.chain_targets > 0:
		_hit_chain(target, s, muzzle)
		return
	if s.knockback > 0.0:

		_effects.add_child(FadeEffect.beam(muzzle, target.body_center(), 3.0, data.color, 0.12))
	else:
		_effects.add_child(FadeEffect.tracer(muzzle, target.body_center(), data.color))
	if s.splash_radius > 0.0:
		_damage_area(target.global_position, s.splash_radius, s)
		Fx.explosion(_effects, target.global_position, s.splash_radius, data.color)
	else:
		_damage_one(target, s)
		Fx.hit(_effects, target.body_center(), data.color)
	Sfx.play_from(self, data.hit_sound)
	ShakeCamera.add_from(self, data.impact_shake)




func _hit_chain(first: Enemy, s: TowerLevel, muzzle: Vector2) -> void :
	var struck: Array[Enemy] = []
	var target: Enemy = first
	var from_point: Vector2 = muzzle
	var power: float = 1.0
	for i in range(s.chain_targets + 1):
		var at: Vector2 = target.body_center()
		var foot: Vector2 = target.global_position
		_effects.add_child(FadeEffect.tracer(from_point, at, data.color, 0.12))
		Fx.hit(_effects, at, data.color)
		struck.append(target)
		_damage_one(target, s, power)
		target = _nearest_unstruck(foot, s.chain_range, struck)
		if target == null:
			break
		from_point = at
		power *= TowerData.CHAIN_FALLOFF
	Sfx.play_from(self, data.hit_sound)




func _hit_bolts(first: Enemy, s: TowerLevel) -> void :
	var count: int = s.bolts + (STORM_EXTRA_BOLTS if _registry.storm else 0)
	var power: float = STORM_BOLT_MULT if _registry.storm else 1.0
	var targets: Array[Enemy] = [first]
	var others: Array[Enemy] = _registry.get_in_radius(global_position, attack_range(), can_hit_ground(), can_hit_air())
	others.erase(first)
	others.sort_custom( func(a: Enemy, b: Enemy) -> bool: return a.hp > b.hp)
	targets.append_array(others.slice(0, count))
	for enemy in targets:
		var at: Vector2 = enemy.body_center()
		_effects.add_child(FadeEffect.tracer(at + Vector2(-3, -40), at + Vector2(1, -20), Palette.WHITE, 0.12))
		_effects.add_child(FadeEffect.tracer(at + Vector2(1, -20), at, data.color, 0.12))
		Fx.hit(_effects, at, data.color)
		_damage_one(enemy, s, power)
	Sfx.play_from(self, data.hit_sound)


func _nearest_unstruck(point: Vector2, radius: float, struck: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_dist: float = INF
	for enemy in _registry.get_in_radius(point, radius, can_hit_ground(), can_hit_air()):
		if struck.has(enemy):
			continue
		var dist: float = point.distance_squared_to(enemy.global_position)
		if dist < best_dist:
			best_dist = dist
			best = enemy
	return best



func _pulse(s: TowerLevel) -> void :
	Sfx.play_from(self, data.fire_sound)
	_effects.add_child(FadeEffect.ring(global_position, attack_range(), Palette.FOAM, 0.35))
	for enemy in _registry.get_in_radius(global_position, attack_range(), can_hit_ground(), can_hit_air()):
		_damage_one(enemy, s)
		Fx.frost(_effects, enemy.body_center())
	_recoil_left = RECOIL_TIME
	_update_visuals()



func _spring(s: TowerLevel) -> void :
	Sfx.play_from(self, data.fire_sound)
	ShakeCamera.add_from(self, data.impact_shake)
	_damage_area(global_position, s.splash_radius, s)
	Fx.trap_snap(_effects, global_position)
	_sprung_left = TRAP_SPRUNG_TIME
	_update_visuals()



func _throw_barrel(target: Enemy, s: TowerLevel) -> void :
	Sfx.play_from(self, data.fire_sound)
	_aim_dir = global_position.direction_to(target.global_position)
	_recoil_left = RECOIL_TIME
	_update_visuals()
	var puddle: = OilPuddle.new()
	_effects.add_child(puddle)
	puddle.setup(_registry, target.global_position, s, puppet)
	_effects.add_child(FadeEffect.tracer(global_position + data.head_offset, target.global_position, data.color, 0.1))
	Fx.puff(_effects, target.global_position, Palette.SLATE_2, s.splash_radius)
	var alive: Array[OilPuddle] = []
	for old in _puddles:
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			alive.append(old)
	_puddles = alive
	_puddles.append(puddle)
	while _puddles.size() > MAX_PUDDLES:
		_puddles.pop_front().queue_free()




func _whirl(s: TowerLevel) -> void :
	Sfx.play_from(self, data.fire_sound)
	_effects.add_child(FadeEffect.ring(global_position, attack_range(), data.color, 0.45))
	_effects.add_child(FadeEffect.ring(global_position, attack_range() * 0.5, Palette.FOAM, 0.3))
	_recoil_left = RECOIL_TIME
	_update_visuals()
	var groups: Dictionary = {}
	for enemy in _registry.get_in_radius(global_position, attack_range(), can_hit_ground(), can_hit_air()):
		if not groups.has(enemy.path_index):
			groups[enemy.path_index] = []
		groups[enemy.path_index].append(enemy)
	for list: Array in groups.values():
		var centre: float = 0.0
		for enemy: Enemy in list:
			centre += enemy.progress
		centre /= list.size()
		for enemy: Enemy in list:
			_damage_one(enemy, s)
			if puppet or enemy.progress <= centre:
				continue
			var reach: float = s.pull * (TowerData.BOSS_CONTROL if enemy.data.is_boss else 1.0)
			enemy.knock_back(minf(reach, enemy.progress - centre))
			Fx.frost(_effects, enemy.body_center())



## ---------- Лучемёт ----------

func beam_charge_rate() -> float:
	return (BEAM_CHARGE_BOOST if charging_held else 1.0) / beam_reload_time()


func beam_fire_time() -> float:
	return stats().beam_fire_time if stats().beam_fire_time > 0.0 else BEAM_FIRE_TIME


func beam_reload_time() -> float:
	return stats().beam_reload_time if stats().beam_reload_time > 0.0 else BEAM_RELOAD_TIME


func _tick_beam(delta: float) -> void :
	_beam_visual_left = maxf(_beam_visual_left - delta, 0.0)
	if puppet:

		if _beam_visual_left <= 0.0 and _beam_target != null:
			_beam_target = null
		queue_redraw()
		return
	if reloading:
		charge = minf(charge + delta * beam_charge_rate(), 1.0)
		if charge >= 1.0:
			reloading = false
		_beam_target = null
		_beam_was_firing = false
		queue_redraw()
		return
	var s: TowerLevel = stats()
	var target: Enemy = Targeting.pick(_registry.active, global_position, attack_range(), targeting_mode, 
		can_hit_ground(), can_hit_air())
	if target == null:
		charge = minf(charge + delta * beam_charge_rate(), 1.0)
		_beam_target = null
		_beam_was_firing = false
		_beam_tick_left = 0.0
		queue_redraw()
		return
	if not _beam_was_firing:
		Sfx.play_from(self, data.fire_sound)
	_beam_was_firing = true
	_beam_target = target
	_beam_visual_left = BEAM_VISUAL_TIME
	_face(target.global_position)
	_update_visuals()
	charge = maxf(charge - delta / beam_fire_time(), 0.0)
	if charging_held and charge > 0.0:
		charge = minf(charge + delta * BEAM_FIRING_CHARGE / beam_reload_time(), 1.0)
	_beam_tick_left -= delta
	while _beam_tick_left <= 0.0:
		_beam_tick_left += BEAM_TICK
		_beam_hit(target, s, BEAM_TICK * (1.0 + haste))
		fired.emit(self, target)
	if charge <= 0.0:
		reloading = true
		_beam_target = null
		_beam_was_firing = false
	queue_redraw()



func _beam_hit(target: Enemy, s: TowerLevel, seconds: float) -> void :
	var lamp: float = s.splash_radius
	var center: Vector2 = target.global_position

	if lamp > 0.0:
		for enemy in _registry.active:
			if enemy.data.hidden and enemy.global_position.distance_squared_to(center) <= lamp * lamp:
				enemy.reveal_left = maxf(enemy.reveal_left, BEAM_REVEAL_LINGER)
				enemy.revealed = true
	var dps_level: TowerLevel = s
	var victims: Array[Enemy] = [target]
	if lamp > 0.0:
		victims = _registry.get_in_radius(center, lamp, can_hit_ground(), can_hit_air())
		if not victims.has(target):
			victims.append(target)
	for enemy in victims:
		if not enemy.is_alive():
			continue
		var control: float = s.boss_mult if enemy.data.is_boss else 1.0
		enemy.take_damage(dps_level.damage / maxf(dps_level.cooldown, 0.01) * seconds * control, data.damage_type)



func set_beam_state(new_charge: float, is_reloading: bool) -> void :
	charge = clampf(new_charge, 0.0, 1.0)
	reloading = is_reloading
	queue_redraw()


func haste_from_neighbours() -> float:
	var best: float = 0.0
	var parent: Node = get_parent()
	if parent == null:
		return 0.0
	for child in parent.get_children():
		var other: = child as Tower
		if other == null or other == self or other.data == null or other.data.attack_kind != TowerData.AttackKind.AURA:
			continue
		if other.is_queued_for_deletion():
			continue
		var reach: float = other.attack_range()
		if other.global_position.distance_squared_to(global_position) <= reach * reach:
			best = maxf(best, other.stats().haste)
	return best


func _damage_area(point: Vector2, radius: float, s: TowerLevel) -> void :
	for enemy in _registry.get_in_radius(point, radius, can_hit_ground(), can_hit_air()):
		_damage_one(enemy, s)


func _damage_one(enemy: Enemy, s: TowerLevel, power: float = 1.0) -> void :
	if puppet:
		return
	var control: float = TowerData.BOSS_CONTROL if enemy.data.is_boss else 1.0
	if s.burn_dps > 0.0 and data.attack_kind != TowerData.AttackKind.PUDDLE:
		enemy.apply_burn(s.burn_dps, s.burn_duration * _registry.burn_factor, data.damage_type)
	if s.ground_time > 0.0 and enemy.is_flying():
		enemy.ground(s.ground_time * control)
	if s.damage > 0.0:
		enemy.take_damage(s.damage * power * (s.boss_mult if enemy.data.is_boss else 1.0), data.damage_type)
	if not enemy.is_alive():
		return
	if s.slow_factor > 0.0 and data.attack_kind != TowerData.AttackKind.PUDDLE:
		enemy.apply_slow(s.slow_factor, s.slow_duration)
	if s.stun > 0.0:
		enemy.apply_stun(s.stun * control)
	if s.knockback > 0.0:
		enemy.knock_back(s.knockback * control, PUSH_IMMUNE)





func gull_positions() -> Array:
	var result: Array = []
	for i in range(_gulls.size()):
		result.append(_gull_position(i))
	return result


func _gull_position(i: int) -> Vector2:
	var angle: float = _orbit + TAU * i / maxi(_gulls.size(), 1)
	return global_position + Vector2.from_angle(angle) * attack_range()



func _sync_gulls() -> void :
	if data.attack_kind != TowerData.AttackKind.SUMMON:
		return
	while _gulls.size() < stats().units:
		var gull: = Sprite2D.new()
		gull.texture = data.projectile_texture
		gull.hframes = 2 if data.projectile_texture != null else 1
		gull.z_index = Enemy.FLYING_Z + 1
		add_child(gull)
		_gulls.append(gull)
		_gull_cooldowns.append(0.0)
		_gull_dive.append(0.0)
		_gull_dive_offset.append(Vector2.ZERO)
	_place_gulls()


func _tick_gulls(delta: float) -> void :
	_orbit = fmod(_orbit + delta * GULL_SPEED / maxf(attack_range(), 1.0), TAU)
	_flap = fmod(_flap + delta * GULL_FLAP_FPS, 2.0)
	var s: TowerLevel = stats()
	for i in range(_gulls.size()):
		_gull_dive[i] = maxf(_gull_dive[i] - delta, 0.0)
		if puppet:
			continue
		_gull_cooldowns[i] -= delta * (1.0 + haste)
		if _gull_cooldowns[i] > 0.0:
			continue
		var target: Enemy = Targeting.pick(_registry.active, _gull_position(i), GULL_REACH, targeting_mode, 
			can_hit_ground(), can_hit_air())
		if target == null:

			_gull_cooldowns[i] = 0.0
			continue
		_peck(i, target, s)
		fired.emit(self, target)
		_gull_cooldowns[i] += s.cooldown
	_place_gulls()



func _peck(i: int, target: Enemy, s: TowerLevel) -> void :
	if i < 0:
		return
	var from: Vector2 = _gull_position(i)
	_gull_dive[i] = GULL_DIVE_TIME
	_gull_dive_offset[i] = (target.global_position - from).limit_length(10.0)
	_damage_one(target, s)
	Fx.hit(_effects, target.body_center(), data.color)
	Sfx.play_from(self, data.hit_sound)


func _nearest_gull(point: Vector2) -> int:
	var best: int = -1
	var best_dist: float = INF
	for i in range(_gulls.size()):
		var dist: float = point.distance_squared_to(_gull_position(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _place_gulls() -> void :
	for i in range(_gulls.size()):
		var ground: Vector2 = _gull_position(i)
		var dive: Vector2 = _gull_dive_offset[i] * (_gull_dive[i] / GULL_DIVE_TIME) if _gull_dive[i] > 0.0 else Vector2.ZERO
		var gull: Sprite2D = _gulls[i]
		gull.global_position = (ground + dive + Vector2(0.0, - GULL_FLY_HEIGHT)).round()
		gull.frame = floori(_flap) % gull.hframes

		gull.flip_h = Vector2.from_angle(_orbit + TAU * i / _gulls.size() + PI / 2.0).x < 0.0
	if not _gulls.is_empty():
		queue_redraw()



func _lead_target(target: Enemy, projectile_speed: float) -> Vector2:
	var aim: Vector2 = target.global_position
	for i in range(2):
		var flight_time: float = global_position.distance_to(aim) / projectile_speed
		aim = target.predict_position(flight_time)
	return aim


func _update_visuals() -> void :
	if _base_sprite != null:
		_base_sprite.frame = level + (data.levels.size() if _sprung_left > 0.0 else 0)

		if data.attack_kind == TowerData.AttackKind.PULSE:
			_base_sprite.position.x = 1.0 if _recoil_left > 0.0 else 0.0
		if data.flip_facing:
			_base_sprite.flip_h = facing_left
			_base_sprite.position.x = ((1.0 if facing_left else -1.0) if _recoil_left > 0.0 and not data.is_beam() else 0.0)
	if _head_sprite != null:
		_head_sprite.frame = (floori(_spin) if _spins() else direction_index(_aim_dir))\
		+ (level * DIRECTIONS if data.head_per_level else 0)
		var recoil: Vector2 = - _aim_dir * 1.5 if _recoil_left > 0.0 else Vector2.ZERO
		_head_sprite.position = (data.head_offset + recoil).round()
	if _base_sprite == null:
		queue_redraw()



func play_spawn() -> void :
	if data.is_trap():
		return
	if data.attack_kind == TowerData.AttackKind.AURA:
		Sfx.play_from(self, data.fire_sound)
	_animate_drop(-10.0, 0.3, Tween.TRANS_BOUNCE)



func play_upgrade() -> void :
	modulate = Color(2.2, 2.2, 2.2)
	var tween: = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.3)
	if data.attack_kind == TowerData.AttackKind.AURA:
		Sfx.play_from(self, data.fire_sound)
	if not data.is_trap():
		_animate_drop(-4.0, 0.25, Tween.TRANS_QUAD)


func _animate_drop(height: float, duration: float, transition: Tween.TransitionType) -> void :
	for tween in _drop_tweens:
		if tween.is_valid():
			tween.kill()
	_drop_tweens.clear()

	var rests: Array[Vector2] = [Vector2.ZERO, data.head_offset.round()]
	var sprites: Array[Sprite2D] = [_base_sprite, _head_sprite]
	for i in range(sprites.size()):
		var sprite: Sprite2D = sprites[i]
		if sprite == null:
			continue
		sprite.position = rests[i] + Vector2(0.0, height)
		var tween: = sprite.create_tween()
		tween.tween_property(sprite, "position", rests[i], duration).set_trans(transition).set_ease(Tween.EASE_OUT)
		_drop_tweens.append(tween)



func click_center() -> Vector2:
	if data.is_trap():
		return global_position
	return global_position + Vector2(0.0, data.head_offset.y * 0.6)


func _draw() -> void :
	var r: float = data.footprint_radius
	if selected:
		var shown_range: float = roundf(stats().splash_radius if data.is_trap() else attack_range())
		draw_circle(Vector2.ZERO, shown_range, Palette.RANGE_FILL, true, -1.0, false)
		draw_arc(Vector2.ZERO, shown_range, 0.0, TAU, 64, Palette.RANGE_EDGE, 1.0, false)
	if data.is_trap():
		if selected:
			draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 32, Palette.CREAM, 1.0, false)
		if owner_color.a > 0.0:
			draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 24, owner_color, 1.0, false)
		if _base_sprite == null:
			var c: Color = Palette.SLATE_3 if _sprung_left > 0.0 else Palette.ORANGE
			draw_rect(Rect2( - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), c)
		if upgrade_hint:
			_draw_upgrade_hint()
		return

	for i in range(_gulls.size()):
		draw_set_transform(to_local(_gull_position(i)).round(), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 3.0, Palette.SHADOW, true, -1.0, false)
	draw_set_transform(Vector2.ZERO)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r + 3.0, Palette.SHADOW, true, -1.0, false)
	if owner_color.a > 0.0:

		draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 32, owner_color, 2.0, false)
	if selected:
		draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 32, Palette.CREAM, 1.0, false)
	draw_set_transform(Vector2.ZERO)
	if _base_sprite == null:
		_draw_fallback_body(r)
	if upgrade_hint:
		_draw_upgrade_hint()
	if data.is_beam():
		_draw_beam()



func _draw_beam() -> void :

	if _beam_target != null and is_instance_valid(_beam_target) and _beam_target.is_inside_tree() and _beam_visual_left > 0.0:
		var from: Vector2 = (muzzle_local() if data.flip_facing else data.head_offset + _aim_dir * 5.0).round()
		var to: Vector2 = to_local(_beam_target.body_center()).round()
		var flicker: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.03)
		draw_line(from, to, Color(data.color, 0.65 * flicker), 3.0, false)
		draw_line(from, to, Color(Palette.CREAM, 0.9), 1.0, false)
		var lamp: float = stats().splash_radius
		var foot: Vector2 = to_local(_beam_target.global_position).round()
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, maxf(lamp, 4.0), Color(Palette.CREAM, 0.18 * flicker), true, -1.0, false)
		draw_arc(Vector2.ZERO, maxf(lamp, 4.0), 0.0, TAU, 24, Color(data.color, 0.7), 1.0, false)
		draw_set_transform(Vector2.ZERO)

	var top: Vector2 = (data.head_offset + Vector2(-8, -12)).round()
	draw_rect(Rect2(top - Vector2(1, 1), Vector2(18, 4)), Palette.INK)
	draw_rect(Rect2(top, Vector2(16, 2)), Palette.SLATE_2)
	var fill_color: Color = Palette.ORANGE if reloading else (Palette.FOG_3 if charge < 1.0 else Palette.FOAM)
	if charging_held and charge < 1.0:
		fill_color = Palette.GOLD
	draw_rect(Rect2(top, Vector2(roundf(16.0 * charge), 2)), fill_color)



func _draw_upgrade_hint() -> void :
	var top: Vector2 = Vector2(0, -9) if data.is_trap() else (data.head_offset + Vector2(0, -12)).round()
	draw_colored_polygon(PackedVector2Array([top + Vector2(-4, 2), top + Vector2(0, -2), top + Vector2(4, 2), 
		top + Vector2(4, 4), top + Vector2(0, 0), top + Vector2(-4, 4)]), Palette.INK)
	draw_colored_polygon(PackedVector2Array([top + Vector2(-3, 2), top + Vector2(0, -1), top + Vector2(3, 2), 
		top + Vector2(3, 3), top + Vector2(0, 0), top + Vector2(-3, 3)]), Palette.GOLD)


func _draw_fallback_body(r: float) -> void :
	var top: Vector2 = data.head_offset
	draw_rect(Rect2(Vector2( - r, top.y), Vector2(r * 2.0, - top.y)), Palette.PLAYER_DARK)
	draw_circle(top, r, data.color, true, -1.0, false)
	if _head_sprite == null and data.attack_kind == TowerData.AttackKind.PROJECTILE:
		draw_line(top, top + _aim_dir * r * 1.2, Palette.INK, 3.0, false)
	for i in range(level):
		draw_rect(Rect2(Vector2( - r + 2.0 + i * 4.0, -3.0), Vector2(2.0, 2.0)), Palette.CREAM)
