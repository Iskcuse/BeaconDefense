class_name UiKit


const UI_DIR: = "res://assets/ui/"


static func tex(file: String) -> Texture2D:
	var path: String = UI_DIR + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func icon(file: String) -> TextureRect:
	var rect: = TextureRect.new()
	rect.texture = tex(file)
	rect.custom_minimum_size = Vector2(12, 12)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect



static func slider_row(parent: Control, icon_file: String, title: String, value: float) -> HSlider:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(icon(icon_file))
	var label: = Label.new()
	label.text = title
	label.add_theme_color_override("font_color", Palette.SLATE_5)
	label.custom_minimum_size = Vector2(56, 0)
	row.add_child(label)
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
