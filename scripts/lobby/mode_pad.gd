class_name ModePad
extends Area2D


signal player_entered(pad: ModePad)
signal player_exited(pad: ModePad)


const INFO: Dictionary = {
	&"story": {"title": "Сюжет", "color": Palette.GOLD, "icon": "icon_story.png"}, 
	&"duel": {"title": "Дуэль", "color": Palette.ORANGE, "icon": "icon_duel.png"}, 
	&"multiplayer": {"title": "Мультиплеер", "color": Palette.FOAM, "icon": "icon_multiplayer.png"}, 
	&"challenge": {"title": "Челленджи", "color": Palette.FOG_3, "icon": "icon_challenge.png"}, 
}
const TRIGGER_RADIUS: float = 18.0

var mode: StringName


static func create(pad_mode: StringName, at: Vector2) -> ModePad:
	var pad: = ModePad.new()
	pad.mode = pad_mode
	pad.position = at
	return pad


func _ready() -> void :
	z_index = -1
	var shape: = CollisionShape2D.new()
	var circle: = CircleShape2D.new()
	circle.radius = TRIGGER_RADIUS
	shape.shape = circle
	add_child(shape)
	var texture_path: String = "res://assets/sprites/lobby/pad_%s.png" % mode
	if ResourceLoader.exists(texture_path):
		var glow: = FrameSprite.new()
		glow.texture = load(texture_path)
		glow.hframes = 4
		glow.fps = 6.0
		add_child(glow)
	_add_caption()
	body_entered.connect( func(body: Node2D) -> void :
		if body is LobbyPlayer: player_entered.emit(self))
	body_exited.connect( func(body: Node2D) -> void :
		if body is LobbyPlayer: player_exited.emit(self))


func title() -> String:
	return INFO[mode].title



func _add_caption() -> void :
	var caption: = HBoxContainer.new()
	caption.z_index = 30
	caption.z_as_relative = false
	caption.add_theme_constant_override("separation", 3)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_path: String = "res://assets/ui/" + String(INFO[mode].icon)
	if ResourceLoader.exists(icon_path):
		var icon: = TextureRect.new()
		icon.texture = load(icon_path)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size = Vector2(12, 12)
		caption.add_child(icon)
	var label: = Label.new()
	label.text = title()
	label.add_theme_color_override("font_color", INFO[mode].color)
	label.add_theme_color_override("font_outline_color", Palette.INK)
	label.add_theme_constant_override("outline_size", 3)
	caption.add_child(label)
	add_child(caption)

	caption.position = Vector2( - caption.get_combined_minimum_size().x * 0.5, -34).round()


func _draw() -> void :
	if get_child_count() > 0 and get_children().any( func(c: Node) -> bool: return c is FrameSprite):
		return
	var color: Color = INFO[mode].color
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, TRIGGER_RADIUS, Color(color, 0.25), true, -1.0, false)
	draw_arc(Vector2.ZERO, TRIGGER_RADIUS, 0.0, TAU, 32, color, 1.0, false)
	draw_set_transform(Vector2.ZERO)
