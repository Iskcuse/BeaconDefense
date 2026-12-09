class_name ShakeCamera
extends Camera2D






@export var max_offset: float = 5.0

@export var decay: float = 1.6


static var shake_enabled: bool = true
static var _current: ShakeCamera

var trauma: float = 0.0


func _enter_tree() -> void :
	_current = self


func _exit_tree() -> void :
	if _current == self:
		_current = null


static func add(amount: float) -> void :
	if shake_enabled and is_instance_valid(_current):
		_current.trauma = minf(_current.trauma + amount, 1.0)



static func add_from(source: Node, amount: float) -> void :
	if not Sfx.is_quiet(source):
		add(amount)



static func set_shake_target(camera: ShakeCamera) -> void :
	_current = camera


func _process(delta: float) -> void :
	if trauma <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	trauma = maxf(trauma - decay * delta, 0.0)
	var strength: float = trauma * trauma * max_offset
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength
	offset = offset.round()
