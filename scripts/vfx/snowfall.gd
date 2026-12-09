class_name Snowfall
extends CPUParticles2D



const FLAKES: = "res://assets/sprites/lobby/snowflake.png"


@export var area_width: float = 680.0


func _ready() -> void :
	amount = 110
	lifetime = 10.0
	preprocess = 10.0
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(area_width * 0.5, 4.0)
	direction = Vector2(0.15, 1.0)
	spread = 12.0
	gravity = Vector2(0.0, 4.0)
	initial_velocity_min = 12.0
	initial_velocity_max = 26.0
	color = Color(Palette.WHITE, 0.85)
	z_index = 40
	if ResourceLoader.exists(FLAKES):
		texture = load(FLAKES)
		var mat: = CanvasItemMaterial.new()
		mat.particles_animation = true
		mat.particles_anim_h_frames = 3
		mat.particles_anim_v_frames = 1
		mat.particles_anim_loop = false
		material = mat
		anim_offset_max = 1.0
	emitting = true
