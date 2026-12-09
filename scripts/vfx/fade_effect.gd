class_name FadeEffect
extends Node2D



enum Kind{RING, TRACER, BEAM}

var _kind: Kind = Kind.RING
var _color: Color = Color.WHITE
var _duration: float = 0.25
var _elapsed: float = 0.0
var _radius: float = 8.0
var _tracer_to: Vector2 = Vector2.ZERO


static func ring(at: Vector2, radius: float, color: Color, duration: float = 0.25) -> FadeEffect:
	var effect: = FadeEffect.new()
	effect._kind = Kind.RING
	effect.position = at
	effect._radius = radius
	effect._color = color
	effect._duration = duration
	return effect


static func tracer(from: Vector2, to: Vector2, color: Color, duration: float = 0.08) -> FadeEffect:
	var effect: = FadeEffect.new()
	effect._kind = Kind.TRACER
	effect.position = from
	effect._tracer_to = to - from
	effect._color = color
	effect._duration = duration
	return effect



static func beam(from: Vector2, to: Vector2, width: float, color: Color, duration: float) -> FadeEffect:
	var effect: = FadeEffect.tracer(from, to, color, duration)
	effect._kind = Kind.BEAM
	effect._radius = width
	return effect


func _process(delta: float) -> void :
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void :
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var c: Color = _color
	c.a *= 1.0 - t
	match _kind:
		Kind.RING:
			var r: float = roundf(_radius * (0.5 + 0.5 * t))
			var fill: Color = c
			fill.a *= 0.25
			draw_circle(Vector2.ZERO, r, fill, true, -1.0, false)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, c, 1.0, false)
		Kind.TRACER:
			draw_line(Vector2.ZERO, _tracer_to, c, 1.0, false)
		Kind.BEAM:
			var glow: Color = c
			glow.a *= 0.35
			draw_line(Vector2.ZERO, _tracer_to, glow, roundf(_radius), false)
			draw_line(Vector2.ZERO, _tracer_to, c, roundf(_radius * 0.3), false)
