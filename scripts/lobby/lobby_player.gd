class_name LobbyPlayer
extends CharacterBody2D



const SHEET: = "res://assets/sprites/lobby/keeper.png"
const PUFF: = "res://assets/sprites/lobby/snow_puff.png"
const ROW_DOWN: int = 0
const ROW_UP: int = 1
const ROW_SIDE: int = 2


@export var speed: float = 72.0

## Множитель скорости при зажатом Shift (спринт).
@export var sprint_multiplier: float = 1.8

## Лёд: разгон и торможение (пикс/с²) и макс. скорость относительно обычной.
@export var ice_accel: float = 110.0
@export var ice_friction: float = 28.0
@export var ice_speed_factor: float = 1.35

## Лобби передаёт сюда проверку «стоит ли игрок на льду».
var ice_checker: Callable
var on_ice: bool = false

@export var walk_fps: float = 8.0

@export var puff_step: float = 22.0


var controls_enabled: bool = true

var facing: int = LobbyPresence.Dir.DOWN
var is_moving: bool = false
var _sprite: Sprite2D
var _row: int = ROW_DOWN
var _anim_time: float = 0.0
var _distance_since_puff: float = 0.0
var _effects_root: Node


func _ready() -> void :
	var shape: = CollisionShape2D.new()
	var circle: = CircleShape2D.new()
	circle.radius = 4.0
	shape.shape = circle
	shape.position = Vector2(0, -2)
	add_child(shape)
	if ResourceLoader.exists(SHEET):
		_sprite = Sprite2D.new()
		_sprite.texture = load(SHEET)
		_sprite.hframes = 4
		_sprite.vframes = 3
		_sprite.offset = Vector2(0, -12)
		add_child(_sprite)



func set_effects_root(root: Node) -> void :
	_effects_root = root


func _physics_process(delta: float) -> void :
	var input: = Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting: bool = controls_enabled and Input.is_key_pressed(KEY_SHIFT)
	var target: Vector2 = input * speed * (sprint_multiplier if sprinting else 1.0)
	on_ice = ice_checker.is_valid() and bool(ice_checker.call(global_position))
	if on_ice:

		if input != Vector2.ZERO:
			velocity = velocity.move_toward(target * ice_speed_factor, ice_accel * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, ice_friction * delta)
	else:
		velocity = target
	var before: Vector2 = global_position
	move_and_slide()
	_animate(input, delta, global_position.distance_to(before))


func _animate(input: Vector2, delta: float, moved: float) -> void :
	is_moving = input != Vector2.ZERO or (on_ice and moved > 0.05)
	if input != Vector2.ZERO:
		if absf(input.x) > absf(input.y):
			_row = ROW_SIDE
			facing = LobbyPresence.Dir.LEFT if input.x < 0.0 else LobbyPresence.Dir.RIGHT
			if _sprite != null:
				_sprite.flip_h = input.x < 0.0
		else:
			_row = ROW_DOWN if input.y > 0.0 else ROW_UP
			facing = LobbyPresence.Dir.DOWN if input.y > 0.0 else LobbyPresence.Dir.UP
		var sprint_anim: float = sprint_multiplier if controls_enabled and Input.is_key_pressed(KEY_SHIFT) else 1.0
		_anim_time += delta * walk_fps * sprint_anim
		_distance_since_puff += moved
		if not on_ice and _distance_since_puff >= puff_step and _effects_root != null and ResourceLoader.exists(PUFF):
			_distance_since_puff = 0.0
			_effects_root.add_child(FrameSprite.effect(PUFF, 4, 12.0, global_position + Vector2(0, -4)))
	else:
		_anim_time = 0.0
	if _sprite != null:
		_sprite.frame = _row * 4 + (floori(_anim_time) % 4 if input != Vector2.ZERO else 0)
	else:
		queue_redraw()


func _draw() -> void :
	if _sprite != null:
		return
	draw_circle(Vector2.ZERO, 5.0, Palette.SHADOW, true, -1.0, false)
	draw_rect(Rect2(-4, -16, 8, 14), Palette.ORANGE)
	draw_rect(Rect2(-4, -20, 8, 5), Palette.CREAM)
	draw_rect(Rect2(-4, -22, 8, 3), Palette.RED)
