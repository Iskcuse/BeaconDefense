class_name RemoteKeeper
extends Node2D



const SHEET: = "res://assets/sprites/lobby/keeper.png"
const WALK_FPS: float = 8.0

const SNAP_DISTANCE: float = 80.0

var target: Vector2 = Vector2.ZERO
var dir: int = LobbyPresence.Dir.DOWN
var moving: bool = false
var _sprite: Sprite2D
var _name_label: Label
var _anim_time: float = 0.0


static func create(player_name: String, at: Vector2) -> RemoteKeeper:
	var keeper: = RemoteKeeper.new()
	keeper.position = at
	keeper.target = at
	keeper.set_meta(&"player_name", player_name)
	return keeper


func _ready() -> void :
	if ResourceLoader.exists(SHEET):
		_sprite = Sprite2D.new()
		_sprite.texture = load(SHEET)
		_sprite.hframes = 4
		_sprite.vframes = 3
		_sprite.offset = Vector2(0, -12)
		add_child(_sprite)
	_name_label = Label.new()
	_name_label.add_theme_color_override("font_color", Palette.GREEN_4)
	_name_label.add_theme_color_override("font_outline_color", Palette.INK)
	_name_label.add_theme_constant_override("outline_size", 3)
	_name_label.z_index = 30
	_name_label.z_as_relative = false
	add_child(_name_label)
	set_player_name(str(get_meta(&"player_name", "Игрок")))


func set_player_name(player_name: String) -> void :
	_name_label.text = player_name
	_name_label.reset_size()
	_name_label.position = Vector2( - roundf(_name_label.size.x * 0.5), -38)


func apply_state(at: Vector2, new_dir: int, is_moving: bool) -> void :
	target = at
	dir = new_dir
	moving = is_moving


func _process(delta: float) -> void :
	var distance: float = position.distance_to(target)
	if distance > SNAP_DISTANCE:
		position = target
	else:

		position = position.move_toward(target, maxf(90.0 * delta, distance * 12.0 * delta))
	var walking: bool = moving or distance > 1.0
	_anim_time = _anim_time + delta * WALK_FPS if walking else 0.0
	if _sprite != null:
		var row: int = [0, 1, 2, 2][dir]
		_sprite.flip_h = dir == LobbyPresence.Dir.LEFT
		_sprite.frame = row * 4 + (floori(_anim_time) % 4 if walking else 0)
	else:
		queue_redraw()


func _draw() -> void :
	if _sprite != null:
		return
	draw_rect(Rect2(-4, -16, 8, 14), Palette.GREEN_3)
	draw_rect(Rect2(-4, -22, 8, 6), Palette.CREAM)
