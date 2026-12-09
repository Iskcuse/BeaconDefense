class_name FloatingText
extends Node2D



const RISE: float = 10.0
const DURATION: float = 0.8
const FONT_SIZE: int = 10

var _text: String = ""
var _color: Color = Color.WHITE
var _start: Vector2
var _elapsed: float = 0.0
var _font: Font


static func spawn(parent: Node, at: Vector2, text: String, color: Color) -> FloatingText:
	var label: = FloatingText.new()
	label._text = text
	label._color = color
	label._start = at
	label.position = at.round()
	label.z_index = 20
	parent.add_child(label)
	return label


func _ready() -> void :
	var theme: Theme = ThemeDB.get_project_theme()
	_font = theme.default_font if theme != null and theme.default_font != null else ThemeDB.fallback_font


func _process(delta: float) -> void :
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	var t: float = _elapsed / DURATION

	position = (_start + Vector2(0.0, - RISE * (1.0 - pow(1.0 - t, 3.0)))).round()
	queue_redraw()


func _draw() -> void :
	var t: float = _elapsed / DURATION
	var alpha: float = 1.0 if t < 0.6 else 1.0 - (t - 0.6) / 0.4
	var width: float = _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at: = Vector2( - roundf(width * 0.5), 0.0)
	var outline: Color = Palette.INK
	outline.a = alpha
	var fill: Color = _color
	fill.a = alpha
	draw_string_outline(_font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 2, outline)
	draw_string(_font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, fill)
