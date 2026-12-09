class_name FrameSprite
extends Sprite2D



@export var fps: float = 0.0
@export var one_shot: bool = false

var _time: float = 0.0


static func effect(texture_path: String, frames: int, frames_per_second: float, at: Vector2) -> FrameSprite:
	var sprite: = FrameSprite.new()
	sprite.texture = Fx.texture(texture_path)
	sprite.hframes = frames
	sprite.fps = frames_per_second
	sprite.one_shot = true
	sprite.position = at.round()
	return sprite


func _ready() -> void :
	set_process(fps > 0.0 and hframes > 1)


func _process(delta: float) -> void :
	_time += delta
	var index: int = floori(_time * fps)
	if one_shot and index >= hframes:
		queue_free()
		return
	frame = index % hframes
