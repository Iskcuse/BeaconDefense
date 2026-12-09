class_name FireworkBurst
extends Node2D

## Разноцветный салют: искры разлетаются из центра и гаснут.

const COLORS: Array[Color] = [Palette.RED, Palette.GOLD, Palette.FOAM, Palette.FOG_3, Palette.GREEN_4, Palette.CREAM, Palette.ORANGE]
const DURATION: float = 0.8

var radius: float = 15.0
var _elapsed: float = 0.0
var _sparks: Array = []


static func spawn(parent: Node, at: Vector2, burst_radius: float) -> FireworkBurst:
	var burst: = FireworkBurst.new()
	burst.position = at
	burst.radius = maxf(burst_radius, 8.0)
	burst.z_index = 20
	var count: int = 14 + roundi(burst.radius * 0.4)
	for i in range(count):
		var angle: float = TAU * i / count + randf_range(-0.2, 0.2)
		burst._sparks.append([Vector2.from_angle(angle), randf_range(0.6, 1.0), COLORS[randi() % COLORS.size()]])
	parent.add_child(burst)
	return burst


func _process(delta: float) -> void :
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void :
	var k: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - k, 3.0)
	if k < 0.25:
		draw_circle(Vector2.ZERO, radius * 0.45 * (1.0 - k * 4.0), Color(Palette.CREAM, 0.8), true, -1.0, false)
	for spark: Array in _sparks:
		var dir: Vector2 = spark[0]
		var reach: float = radius * float(spark[1]) * eased
		var head: Vector2 = (dir * reach + Vector2(0, k * k * 6.0)).round()
		var color: Color = spark[2]
		color.a = 1.0 - k
		var size: float = 3.0 if k < 0.5 else 2.0
		draw_rect(Rect2(head - Vector2.ONE, Vector2(size, size)), color)
		for j in range(1, 4):
			var tail: Vector2 = (dir * reach * (1.0 - 0.18 * j) + Vector2(0, k * k * 4.0)).round()
			draw_rect(Rect2(tail, Vector2.ONE * (2.0 if j == 1 else 1.0)), Color(color, color.a * (0.8 - 0.2 * j)))
