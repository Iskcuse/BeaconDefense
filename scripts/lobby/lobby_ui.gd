class_name LobbyUI
extends Control





signal screen_requested(screen: StringName)
signal modal_changed(open: bool)


const PAD_SCREENS: Dictionary = {&"story": &"campaign", &"duel": &"duel", &"multiplayer": &"coop"}

var _progress: GameProgress
var _modal: Control
var _prompt: PanelContainer
var _prompt_label: Label
var _prompt_mode: StringName
var _music_button: Button
var _stars_label: Label
var _pearls_label: Label

var _chrome: Array[Control] = []


func setup(progress: GameProgress) -> void :
	_progress = progress
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_left()
	_build_left_column()
	_build_right_column()
	_build_bottom_right()
	_build_prompt()



func set_chrome_visible(on: bool) -> void :
	for control in _chrome:
		control.visible = on


func is_modal_open() -> bool:
	return _modal != null


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("cancel") and _modal != null:
		close_modal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and _modal == null and _prompt.visible:
		open_mode(_prompt_mode)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_music"):
		_toggle_music()
		get_viewport().set_input_as_handled()




func _build_top_left() -> void :
	var panel: = PanelContainer.new()
	panel.position = Vector2(4, 4)
	add_child(panel)
	_chrome.append(panel)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	row.add_child(MenuWidgets.icon("icon_star.png"))
	_stars_label = MenuWidgets.label("", Palette.GOLD)
	row.add_child(_stars_label)
	row.add_child(MenuWidgets.icon("icon_pearl.png"))
	_pearls_label = MenuWidgets.label("", Palette.CREAM)
	row.add_child(_pearls_label)
	refresh()



func refresh() -> void :
	var total: int = _progress.total_stars() if _progress else 0
	_stars_label.text = "%d / %d" % [total, GameProgress.LEVELS.size() * 3]
	_pearls_label.text = str(_progress.pearls if _progress else 0)


func _build_left_column() -> void :
	var column: = VBoxContainer.new()
	column.position = Vector2(4, 30)
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_chrome.append(column)
	for mode: StringName in [&"story", &"duel", &"multiplayer"]:
		var info: Dictionary = ModePad.INFO[mode]
		var b: = MenuWidgets.button(info.title, info.icon, open_mode.bind(mode), 104.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(b)


func _build_right_column() -> void :
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	for entry: Array in [["Башни", "icon_towers.png", &"towers"], ["Журнал", "icon_map.png", &"journal"], 
			["Лаборатория ИИ", "icon_settings.png", &"lab"]]:
		var screen: StringName = entry[2]
		var b: = MenuWidgets.button(entry[0], entry[1], func() -> void : screen_requested.emit(screen), 112.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(b)

	var challenge: = MenuWidgets.button("Челленджи", "icon_challenge.png", open_mode.bind(&"challenge"), 112.0)
	challenge.alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(challenge)
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_chrome.append(column)


func _build_bottom_right() -> void :
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var codes: = MenuWidgets.button("", "icon_code.png", open_codes, 24.0)
	codes.tooltip_text = "Коды"
	row.add_child(codes)
	_music_button = MenuWidgets.button("", "icon_music.png", _toggle_music, 24.0)
	_music_button.tooltip_text = "Музыка вкл/выкл [N]"
	row.add_child(_music_button)
	var settings: = MenuWidgets.button("", "icon_settings.png", func() -> void : screen_requested.emit(&"settings"), 24.0)
	settings.tooltip_text = "Настройки"
	row.add_child(settings)
	var quit: = MenuWidgets.button("", "icon_exit.png", func() -> void : get_tree().quit(), 24.0)
	quit.tooltip_text = "Выйти из игры"
	row.add_child(quit)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_chrome.append(row)
	update_music_button()


func _toggle_music() -> void :
	if _progress != null:
		_progress.toggle_music()
	update_music_button()


func update_music_button() -> void :
	var on: bool = _progress.music_enabled if _progress else true
	_music_button.modulate = Color.WHITE if on else Color(0.5, 0.5, 0.6)


func _build_prompt() -> void :
	_prompt = PanelContainer.new()
	_prompt.theme_type_variation = &"InsetPanel"
	_prompt.visible = false
	add_child(_prompt)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_prompt.add_child(row)
	row.add_child(MenuWidgets.icon("icon_key_e.png"))
	_prompt_label = MenuWidgets.label("", Palette.WHITE)
	row.add_child(_prompt_label)



func show_prompt(mode: StringName, blocked: bool = false) -> void :
	_prompt_mode = mode
	_prompt.visible = not mode.is_empty() and _modal == null and not blocked
	if not mode.is_empty():
		_prompt_label.text = ModePad.INFO[mode].title
		_prompt.reset_size()
		_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 30)




func open_mode(mode: StringName) -> void :
	if PAD_SCREENS.has(mode):
		screen_requested.emit(PAD_SCREENS[mode])
	elif mode == &"challenge":
		_open_in_development()


func _open_in_development() -> void :
	close_modal()
	var parts: Array = MenuWidgets.modal(self, "Челленджи", 260.0)
	_modal = parts[0]
	var column: VBoxContainer = parts[1]
	var row: = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.add_child(MenuWidgets.icon("icon_lock.png"))
	row.add_child(MenuWidgets.label("В разработке", Palette.FOG_4))
	column.add_child(row)
	var text: = MenuWidgets.wrapped("Особые правила: две башни на всю игру, ускоренные волны, бой без потерь. "
		+ "Появятся в одном из следующих обновлений.", Palette.SLATE_5, 248.0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)
	var back: = MenuWidgets.button("Назад", "icon_back.png", close_modal)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	_prompt.visible = false
	modal_changed.emit(true)


func open_codes() -> void :
	close_modal()
	var parts: Array = MenuWidgets.modal(self, "Коды", 240.0)
	_modal = parts[0]
	var column: VBoxContainer = parts[1]
	var hint: = MenuWidgets.wrapped("Введите код, чтобы получить жемчуг для покупки башен.", Palette.SLATE_5, 228.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	var input: = LineEdit.new()
	input.placeholder_text = "КОД"
	input.max_length = 32
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size = Vector2(160, 22)
	input.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(input)
	var status: = MenuWidgets.label("", Palette.SLATE_5, 10, true)
	column.add_child(status)
	var submit: = func() -> void :
		if _progress == null:
			return
		var result: GameProgress.CodeResult = _progress.redeem_code(input.text)
		match result:
			GameProgress.CodeResult.OK:
				status.text = "+%d жемчуга!" % _progress.last_code_reward
				status.add_theme_color_override("font_color", Palette.GREEN_4)
				Sfx.play(&"coin")
				input.text = ""
				refresh()
			GameProgress.CodeResult.ALREADY_USED:
				status.text = "Этот код уже использован"
				status.add_theme_color_override("font_color", Palette.GOLD)
			GameProgress.CodeResult.EMPTY:
				status.text = "Введите код"
				status.add_theme_color_override("font_color", Palette.SLATE_5)
			_:
				status.text = "Неверный код"
				status.add_theme_color_override("font_color", Palette.RED)
	input.text_submitted.connect( func(_t: String) -> void : submit.call())
	var buttons: = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	buttons.add_child(MenuWidgets.button("Активировать", "icon_pearl.png", submit, 96.0))
	buttons.add_child(MenuWidgets.button("Назад", "icon_back.png", close_modal, 72.0))
	column.add_child(buttons)
	_prompt.visible = false
	modal_changed.emit(true)
	input.grab_focus.call_deferred()


func close_modal() -> void :
	if _modal == null:
		return
	_modal.queue_free()
	_modal = null
	show_prompt(_prompt_mode)
	modal_changed.emit(false)
