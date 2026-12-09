class_name JournalPanel
extends CenterContainer






signal back_requested

const ENEMIES: Array[EnemyData] = [
	preload("res://data/enemies/fog_walker.tres"), 
	preload("res://data/enemies/fog_runner.tres"), 
	preload("res://data/enemies/fog_brute.tres"), 
	preload("res://data/enemies/fog_manta.tres"), 
	preload("res://data/enemies/fog_wisp.tres"), 
	preload("res://data/enemies/fog_shellback.tres"), 
	preload("res://data/enemies/fog_colossus.tres"), 
	preload("res://data/enemies/fog_bubbler.tres"), 
	preload("res://data/enemies/fog_hopper.tres"), 
	preload("res://data/enemies/fog_rime.tres"), 
	preload("res://data/enemies/fog_snowball.tres"), 
	preload("res://data/enemies/fog_phoenix.tres"), 
	preload("res://data/enemies/fog_ember.tres"), 
	preload("res://data/enemies/fog_armadillo.tres"), 
	preload("res://data/enemies/fog_stonethrower.tres"), 
	preload("res://data/enemies/fog_golem.tres"), 
	preload("res://data/enemies/fog_owl.tres"), 
]
const TABS: Array[String] = ["Испытания", "Бестиарий", "Знаки"]

const ABILITY_NAMES: Dictionary = {
	&"bubble": "пузыри", &"leap": "прыжки", &"rime": "морозит башни", &"grow": "растёт", 
	&"rebirth": "возрождается", &"ember": "огонь лечит", &"roll": "катится клубком", &"stone": "бросает камни", &"blink": "исчезает", 
}

var _progress: GameProgress
var _tab: int = 0
var _location: int = 0
var _pearls: Label
var _tab_buttons: Array[Button] = []
var _body: VBoxContainer
var _detail: Label


func setup(progress: GameProgress) -> void :
	_progress = progress
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel: = PanelContainer.new()
	add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var header: = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	var title: = _label("Журнал смотрителя", Palette.GOLD, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UiKit.icon("icon_pearl.png"))
	_pearls = _label("", Palette.CREAM, 10)
	_pearls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_pearls)
	var tabs: = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	column.add_child(tabs)
	for i in range(TABS.size()):
		var button: = Button.new()
		button.text = TABS[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(96, 20)
		button.pressed.connect( func() -> void :
			Sfx.play(&"ui_click")
			_tab = i
			refresh())
		tabs.add_child(button)
		_tab_buttons.append(button)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(600, 214)
	_body.add_theme_constant_override("separation", 3)
	column.add_child(_body)
	_detail = _label("", Palette.SLATE_5, 10)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(600, 26)
	column.add_child(_detail)
	var back: = Button.new()
	back.text = "Назад"
	back.icon = UiKit.tex("icon_back.png")
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(132, 22)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect( func() -> void :
		Sfx.play(&"ui_click")
		back_requested.emit())
	column.add_child(back)


func open(tab: int = -1) -> void :
	if tab >= 0:
		_tab = tab
	_detail.text = ""
	refresh()


func refresh() -> void :
	_pearls.text = "Жемчуг: %d" % (_progress.pearls if _progress else 0)
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].button_pressed = i == _tab
	for child in _body.get_children():
		child.queue_free()
	match _tab:
		0:
			_fill_trials()
		1:
			_fill_bestiary()
		2:
			_fill_signs()




func _fill_trials() -> void :
	var nav: = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	_body.add_child(nav)
	nav.add_child(_small("<", func() -> void : _switch_location(-1)))
	var info: Dictionary = GameProgress.LOCATIONS[_location]
	var done_total: int = _progress.trials_done_count() if _progress else 0
	var name_label: = _label("%s" % info.name, Palette.GOLD, 10)
	name_label.custom_minimum_size = Vector2(180, 0)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(name_label)
	nav.add_child(_small(">", func() -> void : _switch_location(1)))
	var summary: = _label("Выполнено %d из %d · по %d жемчуга за испытание" % [done_total, 
		GameProgress.LEVELS.size() * 3, Journal.TRIAL_PEARLS], Palette.SLATE_5, 10)
	nav.add_child(summary)
	for level: LevelData in GameProgress.location_levels(_location):
		var number: int = GameProgress.LEVELS.find(level) + 1
		var open: bool = _progress == null or _progress.is_unlocked(level)
		var row: = VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		_body.add_child(row)
		row.add_child(_label("%d. %s" % [number, level.display_name if open else "???"], 
			Palette.CREAM if open else Palette.SLATE_4, 10))
		var line: = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		row.add_child(line)
		var trials: Array = Journal.trials_of(level.id)
		for i in range(trials.size()):
			var done: bool = _progress != null and _progress.trial_done(level, i)
			var text: String = ("✓ " if done else "· ") + Journal.trial_text(trials[i])
			var trial_label: = _label(text, Palette.GREEN_4 if done else (Palette.SLATE_5 if open else Palette.SLATE_3), 10)
			trial_label.custom_minimum_size = Vector2(196, 0)
			line.add_child(trial_label)


func _switch_location(step: int) -> void :
	Sfx.play(&"ui_click")
	_location = posmod(_location + step, GameProgress.LOCATIONS.size())
	refresh()




func _fill_bestiary() -> void :
	var grid: = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_body.add_child(grid)
	for enemy in ENEMIES:
		grid.add_child(_enemy_card(enemy))
	var seen: int = ENEMIES.filter( func(e: EnemyData) -> bool: return _progress != null and _progress.is_enemy_seen(e.id)).size()
	_body.add_child(_label("Встречено %d из %d. Враг попадает в журнал при первой встрече." % [seen, ENEMIES.size()], 
		Palette.SLATE_5, 10))


func _enemy_card(enemy: EnemyData) -> Control:
	var seen: bool = _progress != null and _progress.is_enemy_seen(enemy.id)
	var card: = PanelContainer.new()
	card.custom_minimum_size = Vector2(116, 50)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	card.add_child(row)
	var portrait: = TextureRect.new()
	portrait.custom_minimum_size = Vector2(24, 24)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if enemy.texture != null:
		var atlas: = AtlasTexture.new()
		atlas.atlas = enemy.texture
		var frames: int = enemy.frame_count * (2 if enemy.shell else 1)
		atlas.region = Rect2(0, 0, enemy.texture.get_width() / float(frames), enemy.texture.get_height())
		portrait.texture = atlas
	if not seen:
		portrait.modulate = Color(Palette.INK, 1.0)
	row.add_child(portrait)
	var text: = VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(_label(enemy.display_name if seen else "???", Palette.GOLD if seen else Palette.SLATE_4, 10))
	if seen:
		text.add_child(_label("HP %d · ск. %d" % [roundi(enemy.max_hp), roundi(enemy.speed)], Palette.SLATE_5, 10))
		var traits: Array[String] = []
		if enemy.armor > 0.0:
			traits.append("бр. %d%%" % roundi(enemy.armor * 100.0))
		if enemy.flying:
			traits.append("летает")
		if enemy.hidden:
			traits.append("скрыт")
		if enemy.is_boss:
			traits.append("босс")
		text.add_child(_label(" · ".join(traits) if not traits.is_empty() else "без брони", Palette.SLATE_5, 10))
		if ABILITY_NAMES.has(enemy.ability):
			text.add_child(_label(ABILITY_NAMES[enemy.ability], Palette.GOLD, 10))
	card.mouse_entered.connect( func() -> void :
		_detail.text = enemy.description if seen else "Этот враг ещё не встречался.")
	return card




func _fill_signs() -> void :
	var slots_row: = HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 6)
	_body.add_child(slots_row)
	var equipped: Array[StringName] = _progress.equipped_signs() if _progress else ([] as Array[StringName])
	slots_row.add_child(_label("Надето %d/%d:" % [equipped.size(), Journal.SIGN_SLOTS], Palette.SLATE_5, 10))
	for i in range(Journal.SIGN_SLOTS):
		var slot: = PanelContainer.new()
		slot.theme_type_variation = &"InsetPanel"
		slot.custom_minimum_size = Vector2(110, 18)
		var text: String = String(Journal.find_sign(equipped[i]).name) if i < equipped.size() else "пусто"
		slot.add_child(_label(text, Palette.GOLD if i < equipped.size() else Palette.SLATE_4, 10))
		slots_row.add_child(slot)
	slots_row.add_child(_label("Только одиночная игра", Palette.SLATE_4, 10))
	var grid: = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_body.add_child(grid)
	for sign: Dictionary in Journal.SIGNS:
		grid.add_child(_sign_card(sign, equipped))


func _sign_card(sign: Dictionary, equipped: Array[StringName]) -> Control:
	var id: StringName = sign.id
	var owned: bool = _progress != null and _progress.owns_sign(id)
	var worn: bool = equipped.has(id)
	var card: = PanelContainer.new()
	card.custom_minimum_size = Vector2(298, 0)
	card.mouse_entered.connect( func() -> void : _detail.text = "%s: %s" % [sign.name, sign.desc])
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	card.add_child(row)
	var text: = VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(_label(sign.name, Palette.GOLD if owned else Palette.SLATE_5, 10))
	var desc: = _label(sign.desc, Palette.SLATE_5 if owned else Palette.SLATE_4, 10)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(220, 0)
	text.add_child(desc)
	var action: = Button.new()
	action.focus_mode = Control.FOCUS_NONE
	action.custom_minimum_size = Vector2(62, 20)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not owned:
		action.text = str(sign.cost)
		action.icon = UiKit.tex("icon_pearl.png")
		action.disabled = _progress == null or not _progress.can_buy_sign(id)
		action.tooltip_text = "Купить за %d жемчуга" % sign.cost
		action.pressed.connect( func() -> void :
			if _progress != null and _progress.buy_sign(id):
				Sfx.play(&"upgrade")
				_detail.text = "Куплен Знак «%s»." % sign.name
			refresh())
	else:
		action.toggle_mode = true
		action.button_pressed = worn
		action.text = "Надет" if worn else "Надеть"
		action.disabled = not worn and equipped.size() >= Journal.SIGN_SLOTS
		action.pressed.connect( func() -> void :
			Sfx.play(&"ui_click")
			if _progress != null:
				_progress.toggle_sign(id)
			refresh())
	row.add_child(action)
	return card




func _small(text: String, on_pressed: Callable) -> Button:
	var button: = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(22, 18)
	button.pressed.connect(on_pressed)
	return button


static func _label(text: String, color: Color, font_size: int) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font_size != 10:
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_outline_color", Palette.INK)
		label.add_theme_constant_override("outline_size", 4)
	return label
