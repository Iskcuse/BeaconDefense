class_name MenuWidgets



const UI: = "res://assets/ui/"
const CARD_WIDTH: float = 184.0


static func tex(file: String) -> Texture2D:
	var path: String = UI + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func button(text: String, icon_file: String, on_pressed: Callable, min_width: float = 132.0) -> Button:
	var b: = Button.new()
	b.text = text
	b.icon = tex(icon_file)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_width, 22)
	b.pressed.connect( func() -> void : Sfx.play(&"ui_click"))
	b.pressed.connect(on_pressed)
	return b


static func label(text: String, color: Color, font_size: int = 10, centered: bool = false) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if font_size != 10:
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_outline_color", Palette.INK)
		l.add_theme_constant_override("outline_size", 4)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func wrapped(text: String, color: Color, width: float) -> Label:
	var l: = label(text, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


static func icon(file: String) -> TextureRect:
	var rect: = TextureRect.new()
	rect.texture = tex(file)
	rect.custom_minimum_size = Vector2(12, 12)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func spacer(height: float) -> Control:
	var s: = Control.new()
	s.custom_minimum_size = Vector2(0, height)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s



static func modal(parent: Control, title: String, min_width: float = 240.0) -> Array:
	var shade: = ColorRect.new()
	shade.color = Color(Palette.INK, 0.55)
	parent.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: = CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(min_width, 0)
	panel.add_child(column)
	column.add_child(label(title, Palette.GOLD, 20, true))
	return [shade, column]



static func map_card(level: LevelData, progress: GameProgress, on_play: Callable) -> Control:
	var unlocked: bool = progress == null or progress.is_unlocked(level)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	column.add_child(label(level.display_name, Palette.GOLD if unlocked else Palette.SLATE_4))
	var difficulty_colors: Array[Color] = [Palette.GREEN_4, Palette.GOLD, Palette.ORANGE]
	var info: = "%s · входов: %d" % [level.difficulty_name(), level.paths.size()]
	column.add_child(label(info, difficulty_colors[level.difficulty] if unlocked else Palette.SLATE_4))
	var preview_box: = PanelContainer.new()
	preview_box.theme_type_variation = &"InsetPanel"
	var preview: = TextureRect.new()
	preview.texture = MapPreview.build(level, 4)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if not unlocked:
		preview.modulate = Color(0.45, 0.45, 0.55)
	preview_box.add_child(preview)
	column.add_child(preview_box)
	var description: = wrapped(level.description, Palette.SLATE_5, CARD_WIDTH - 14)
	description.custom_minimum_size.y = 36
	column.add_child(description)
	var stars_row: = HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 2)
	var earned: int = progress.stars(level) if progress else 0
	for i in range(3):
		stars_row.add_child(icon("icon_star.png" if i < earned else "icon_star_empty.png"))
	column.add_child(stars_row)
	if unlocked:
		column.add_child(button("Играть", "icon_play.png", on_play.bind(level)))
	else:
		var required: LevelData = progress.find_level(level.requires) if progress else null
		var lock: = wrapped("Пройдите «%s»" % (required.display_name if required else "?"), Palette.SLATE_4, CARD_WIDTH - 14)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(lock)
	return panel



static func settings_rows(column: Control, progress: GameProgress) -> void :
	var music_on: = CheckButton.new()
	music_on.text = "Музыка включена"
	music_on.icon = tex("icon_music.png")
	music_on.focus_mode = Control.FOCUS_NONE
	music_on.button_pressed = progress.music_enabled if progress else true
	music_on.toggled.connect( func(on: bool) -> void :
		if progress: progress.set_music_enabled(on)
		Sfx.play(&"ui_click"))
	column.add_child(music_on)
	var music: = slider_row(column, "icon_music.png", "Музыка", progress.music_volume if progress else 0.8)
	music.value_changed.connect( func(v: float) -> void :
		if progress: progress.set_music_volume(v))
	var sfx: = slider_row(column, "icon_sfx.png", "Звуки", progress.sfx_volume if progress else 0.9)
	sfx.value_changed.connect( func(v: float) -> void :
		if progress: progress.set_sfx_volume(v)
		Sfx.play(&"coin"))
	var shake: = CheckButton.new()
	shake.text = "Тряска экрана"
	shake.icon = tex("icon_shake.png")
	shake.focus_mode = Control.FOCUS_NONE
	shake.button_pressed = progress.shake_enabled if progress else true
	shake.toggled.connect( func(on: bool) -> void :
		if progress: progress.set_shake_enabled(on)
		Sfx.play(&"ui_click"))
	column.add_child(shake)


static func slider_row(parent: Control, icon_file: String, title: String, value: float) -> HSlider:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(icon(icon_file))
	var l: = label(title, Palette.SLATE_5)
	l.custom_minimum_size = Vector2(56, 0)
	row.add_child(l)
	var slider: = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	parent.add_child(row)
	return slider
