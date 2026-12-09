class_name BossIntro
extends CanvasLayer





signal finished


static var enabled: bool = true

const BAR_HEIGHT: float = 40.0
const CAMERA_ZOOM: float = 2.0
const MOVE_TIME: float = 0.6

const NET_HOLD: float = 4.5

var _level: Level
var _blocking: bool = false
var _active: bool = false
var _top: ColorRect
var _bottom: ColorRect
var _card: PanelContainer
var _portrait: TextureRect
var _name: Label
var _description: Label
var _stats: Label
var _tip: Label
var _button: Button
var _camera_rest: Vector2
var _camera: Camera2D
var _anim_time: float = 0.0
var _boss: EnemyData


func setup(level: Level) -> void :
	_level = level
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = level.get_node_or_null(^"Camera2D") as Camera2D
	_build()
	visible = false


func is_active() -> bool:
	return _active


func _build() -> void :
	_top = _bar(true)
	_bottom = _bar(false)
	_card = PanelContainer.new()
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = -210.0
	_card.offset_right = 210.0
	_card.offset_top = - BAR_HEIGHT - 100.0
	_card.offset_bottom = - BAR_HEIGHT - 4.0

	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_card)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_card.add_child(row)
	var frame: = PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.custom_minimum_size = Vector2(76, 76)
	row.add_child(frame)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(68, 68)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_portrait)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var warning: = Label.new()
	warning.text = "Из Тумана выходит босс"
	warning.add_theme_color_override("font_color", Palette.ORANGE)
	column.add_child(warning)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", Palette.GOLD)
	_name.add_theme_color_override("font_outline_color", Palette.INK)
	_name.add_theme_constant_override("outline_size", 4)
	column.add_child(_name)
	_description = _text(Palette.SLATE_5)
	column.add_child(_description)
	_stats = _text(Palette.WHITE)
	column.add_child(_stats)
	_tip = _text(Palette.FOAM)
	column.add_child(_tip)
	_button = Button.new()
	_button.text = "В бой!"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(80, 20)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.pressed.connect(close)
	column.add_child(_button)


func _bar(top: bool) -> ColorRect:
	var bar: = ColorRect.new()
	bar.color = Palette.INK
	bar.anchor_right = 1.0
	if top:
		bar.offset_bottom = BAR_HEIGHT
	else:
		bar.anchor_top = 1.0
		bar.anchor_bottom = 1.0
		bar.offset_top = - BAR_HEIGHT
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	return bar


static func _text(color: Color) -> Label:
	var label: = Label.new()
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(320, 0)
	return label



func play(boss: EnemyData, hp_multiplier: float) -> void :
	_boss = boss
	_active = true
	_blocking = not _level.is_net() and not _level.pvp
	visible = true
	_name.text = boss.display_name
	_description.text = boss.description
	_stats.text = stats_text(boss, hp_multiplier)
	_tip.text = "Совет: " + tip_for(boss)
	_button.visible = _blocking
	_anim_time = 0.0
	_update_portrait()

	_top.offset_top = - BAR_HEIGHT
	_top.offset_bottom = 0.0
	_bottom.offset_top = 0.0
	_bottom.offset_bottom = BAR_HEIGHT
	_card.modulate.a = 0.0
	var tween: = create_tween().set_parallel(true)
	tween.tween_property(_top, "offset_top", 0.0, MOVE_TIME * 0.5)
	tween.tween_property(_top, "offset_bottom", BAR_HEIGHT, MOVE_TIME * 0.5)
	tween.tween_property(_bottom, "offset_top", - BAR_HEIGHT, MOVE_TIME * 0.5)
	tween.tween_property(_bottom, "offset_bottom", 0.0, MOVE_TIME * 0.5)
	tween.chain().tween_property(_card, "modulate:a", 1.0, 0.25)
	if _blocking:
		_level.placement.cancel_build()
		_level.cancel_beam_aim()
		_level.cutscene = true
		_level.get_tree().paused = true
		if _camera != null:
			_camera_rest = _camera.position
			var zoom_tween: = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			zoom_tween.tween_property(_camera, "position", _focus_point(), MOVE_TIME)
			zoom_tween.tween_property(_camera, "zoom", Vector2.ONE * CAMERA_ZOOM, MOVE_TIME)
	else:
		get_tree().create_timer(NET_HOLD, true, false, true).timeout.connect(close)


func close() -> void :
	if not _active:
		return
	_active = false
	var tween: = create_tween().set_parallel(true)
	tween.tween_property(_card, "modulate:a", 0.0, 0.2)
	tween.tween_property(_top, "offset_top", - BAR_HEIGHT, MOVE_TIME * 0.5)
	tween.tween_property(_top, "offset_bottom", 0.0, MOVE_TIME * 0.5)
	tween.tween_property(_bottom, "offset_top", 0.0, MOVE_TIME * 0.5)
	tween.tween_property(_bottom, "offset_bottom", BAR_HEIGHT, MOVE_TIME * 0.5)
	if _blocking and _camera != null:
		var back: = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		back.tween_property(_camera, "position", _camera_rest, MOVE_TIME)
		back.tween_property(_camera, "zoom", Vector2.ONE, MOVE_TIME)
		tween.chain().tween_interval(MOVE_TIME * 0.5)
	tween.chain().tween_callback( func() -> void :
		visible = false
		if _blocking:
			_level.cutscene = false
			if _level.session.is_playing():
				_level.get_tree().paused = false
		finished.emit())



func _focus_point() -> Vector2:
	var path: EnemyPath = _level.paths[0]
	var point: Vector2 = path.sample(minf(64.0, path.get_length()))
	var view: Vector2 = Vector2(640, 360) / CAMERA_ZOOM
	var size: Vector2 = _level.map.get_size_px()
	return Vector2(clampf(point.x, view.x * 0.5, size.x - view.x * 0.5), clampf(point.y, view.y * 0.5, 360.0 - view.y * 0.5))


static func stats_text(boss: EnemyData, hp_multiplier: float) -> String:
	var parts: PackedStringArray = ["HP %d" % roundi(boss.max_hp * hp_multiplier), "скорость %d" % roundi(boss.speed)]
	if boss.armor > 0.0:
		parts.append("броня %d%%" % roundi(boss.armor * 100.0))
	if boss.slow_resistance > 0.0:
		parts.append("замедление вполсилы" if is_equal_approx(boss.slow_resistance, 0.5)\
		else "сопр. замедлению %d%%" % roundi(boss.slow_resistance * 100.0))
	if boss.flying:
		parts.append("летает")
	parts.append("урон маяку %d" % boss.base_damage)
	return " · ".join(parts)



static func tip_for(boss: EnemyData) -> String:
	var tips: PackedStringArray = []
	if boss.flying:
		tips.append("летает — нужны Ракетницы и башни по воздуху")
	if boss.armor >= 0.3:
		tips.append("броню пробивают взрыв Мортиры, огонь Жаровни и свет Прожектора")
	if boss.slow_resistance >= 0.4:
		tips.append("Колокол и Капкан держат его вполсилы")
	if boss.speed <= 12.0:
		tips.append("он медленный — успейте улучшить башни у конца дороги")
	if tips.is_empty():
		tips.append("сосредоточьте урон на нём, режим цели «Сильный»")

	return "; ".join(tips.slice(0, 2)) + "."


func _process(delta: float) -> void :
	if not visible or _boss == null:
		return
	_anim_time += delta * _boss.anim_fps
	_update_portrait()


func _update_portrait() -> void :
	if _boss.texture == null:
		_portrait.texture = null
		return
	var atlas: = _portrait.texture as AtlasTexture
	if atlas == null or atlas.atlas != _boss.texture:
		atlas = AtlasTexture.new()
		atlas.atlas = _boss.texture
		_portrait.texture = atlas
	var width: float = _boss.texture.get_width() / float(maxi(_boss.frame_count, 1))
	atlas.region = Rect2(width * (int(_anim_time) % maxi(_boss.frame_count, 1)), 0, width, _boss.texture.get_height())


func _unhandled_input(event: InputEvent) -> void :
	if not _active or not _blocking:
		return
	if event.is_action_pressed("start_wave") or event.is_action_pressed("cancel") or event.is_action_pressed("ui_accept"):
		close()
		get_viewport().set_input_as_handled()
