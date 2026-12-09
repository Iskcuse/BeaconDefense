class_name Hud
extends CanvasLayer


@onready var _money_label: Label = %MoneyLabel
@onready var _lives_label: Label = %LivesLabel
@onready var _wave_label: Label = %WaveLabel
@onready var _countdown_label: Label = %CountdownLabel
@onready var _next_wave_button: Button = %NextWaveButton
@onready var _speed_button: Button = %SpeedButton
@onready var _build_buttons_box: HBoxContainer = %BuildButtons
@onready var _hint_label: Label = %HintLabel
@onready var _tower_panel: TowerPanel = %TowerPanel
@onready var _game_over: Control = %GameOver
@onready var _game_over_title: Label = %GameOverTitle
@onready var _game_over_summary: Label = %GameOverSummary
@onready var _restart_button: Button = %RestartButton
@onready var _leak_flash: ColorRect = %LeakFlash
@onready var _wave_banner: Control = %WaveBanner
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_sub: Label = %BannerSub


const BANNER_HOLD: float = 1.8

var _level: Level
var _build_buttons: Array[Button] = []
var _last_money: int = 0

var _tower_count_label: Label
var _last_lives: int = 0
var _seen_flying: bool = false
var _seen_hidden: bool = false
var _seen_shell: bool = false
var _pause_overlay: Control
var _pause_button: Button
var _beam_button: Button

var _weather_label: Label

const WEATHER_NAMES: Array[String] = ["ясно", "гроза", "туман"]
const WEATHER_HINTS: Array[String] = ["", "Гроза: огонь горит вдвое меньше, молнии открывают Призраков", 
	"Туман: дальность башен -10% (кроме Прожектора), свет маяка и фонарей -25%"]
var _music_button: Button
var _music_slider: HSlider
var _sfx_slider: HSlider
var _progress: GameProgress
var _stars_row: HBoxContainer
var _next_button: Button
var _menu_button: Button
var _banner_tween: Tween
var _money_tween: Tween
var _leak_tween: Tween
var _boss_intro: BossIntro
var _send_buttons: Array[Button] = []
var _send_panel: PanelContainer
var _pvp_info: Label


func setup(level: Level) -> void :
	_level = level
	_progress = get_node_or_null(^"/root/Progress") as GameProgress
	_level.economy.money_changed.connect(_on_money_changed)
	_level.session.lives_changed.connect(_on_lives_changed)
	_level.session.state_changed.connect(_on_state_changed)
	_level.waves.wave_started.connect(_on_wave_started)
	_level.waves.phase_changed.connect( func(_p: WaveManager.Phase) -> void : _refresh_wave())
	_level.waves.wave_cleared.connect(_on_wave_cleared)
	_level.selection_changed.connect(_on_selection_changed)
	_level.placement.build_mode_changed.connect(_on_build_mode_changed)
	_level.placement.ghost_result_changed.connect(_on_ghost_result_changed)

	_next_wave_button.pressed.connect(_level.start_next_wave)

	_level.early_called.connect( func(bonus: int) -> void :
		_banner_sub.text += " · ранний вызов +$%d" % bonus)
	_speed_button.pressed.connect(_on_speed_pressed)
	_tower_panel.upgrade_requested.connect( func() -> void : _level.upgrade_selected())
	_tower_panel.sell_requested.connect( func() -> void : _level.sell_selected())
	_tower_panel.targeting_requested.connect(_level.cycle_targeting_selected)
	_tower_panel.charge_held.connect( func(on: bool) -> void : _level.charge_button_held = on)
	_restart_button.pressed.connect(_level.restart)

	_create_build_buttons()
	_boss_intro = BossIntro.new()
	add_child(_boss_intro)
	_boss_intro.setup(_level)
	_build_beam_button()
	_build_weather_label()
	_build_pause_controls()
	_extend_game_over()
	if _level.is_net() and not _level.pvp:
		_build_net_widgets()
	if _level.pvp:
		_build_pvp_panel()
	if not _level.is_net() and not _level.pvp:
		_level.net_notice.connect( func(text: String) -> void : _show_banner("Лаборатория ИИ", text, Palette.FOG_4))
	_connect_click_sounds(self)
	if _progress != null:
		_progress.settings_changed.connect(_refresh_audio_controls)
	_refresh_audio_controls()
	_last_money = _level.economy.money
	_last_lives = _level.session.lives
	_on_money_changed(_level.economy.money)
	_on_lives_changed(_level.session.lives, _level.session.max_lives)
	_refresh_wave()
	_on_selection_changed(null)
	_game_over.visible = false
	_set_hint("Выберите башню (1–%d) и поставьте у дороги. Пробел — волна." % _level.loadout.size(), Palette.UI_TEXT)
	if _level.pvp:
		_set_hint("Дуэль: волны по таймеру. Отправляйте врагов сопернику — это поднимает ваш доход.", Palette.UI_TEXT)
	elif _level.is_net():
		var names: PackedStringArray = []
		for peer_id in _level.net.other_ids():
			names.append("«%s»" % _level.net.name_of(peer_id))
		_set_hint("Играете вместе с %s. Цвет кольца под башней — чья она. Награды делятся поровну. Лимит башен: %d на игрока."
			% [", ".join(names), _level.tower_limit()], Palette.UI_TEXT)


func _unhandled_input(event: InputEvent) -> void :

	if event.is_action_pressed("toggle_music"):
		_toggle_music()
		get_viewport().set_input_as_handled()
		return

	if _level != null and _level.is_paused() and (event.is_action_pressed("cancel") or event.is_action_pressed("pause_game")):
		_set_paused(false)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void :
	if _level != null and _pause_overlay != null:
		_pause_overlay.visible = _level.is_paused()
	if _level == null:
		return
	_refresh_beam_button()
	_refresh_weather()
	if _tower_count_label != null:
		var limit: int = _level.tower_limit()
		var count: int = _level.towers_of(_level.local_peer)
		_tower_count_label.text = "%d/%d" % [count, limit]
		_tower_count_label.add_theme_color_override("font_color", Palette.RED if count >= limit else Palette.SLATE_5)
	var countdown: float = _level.waves.get_countdown()
	var early: int = _level.waves.early_bonus_now() if not _level.pvp else 0
	_countdown_label.visible = countdown >= 0.0 or early > 0
	if countdown >= 0.0:
		_countdown_label.text = "через %d с" % ceili(countdown)
	else:
		_countdown_label.text = ""

	if early > 0:
		_countdown_label.text += (" · " if countdown >= 0.0 else "") + "+$%d" % early


func _create_build_buttons() -> void :
	for i in range(_level.loadout.size()):
		var data: TowerData = _level.loadout[i]
		var button: = Button.new()
		button.text = "%s\n$%d" % [data.display_name, data.build_cost()]
		button.icon = data.icon
		button.tooltip_text = "[%d] %s" % [i + 1, data.description]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(92, 36)
		button.pressed.connect(_level.request_build.bind(i))
		_build_buttons_box.add_child(button)
		_build_buttons.append(button)


func _on_money_changed(money: int) -> void :
	_money_label.text = str(money)
	if money > _last_money:
		_flash_label(_money_label, Palette.WHITE, Palette.GOLD)
	_last_money = money
	for i in range(_build_buttons.size()):
		_build_buttons[i].disabled = money < _level.loadout[i].build_cost()
	if _level.selected_tower != null:
		_on_selection_changed(_level.selected_tower)


func _on_lives_changed(lives: int, max_lives: int) -> void :
	_lives_label.text = "%d/%d" % [lives, max_lives]
	if lives < _last_lives:
		_flash_label(_lives_label, Palette.RED, Palette.UI_LIVES)
		_flash_leak()
	_last_lives = lives


func _refresh_wave() -> void :
	var waves: WaveManager = _level.waves
	if waves.endless:
		_wave_label.text = "Волна %d/∞" % (waves.current_index + 1)
	else:
		_wave_label.text = "Волна %d/%d" % [waves.current_index + 1, waves.total_waves()]
	_next_wave_button.disabled = not (waves.can_start_next() or waves.can_call_early())
	_next_wave_button.text = "Начать волну" if waves.current_index < 0 else "Вызвать волну"
	if _level.pvp:
		_next_wave_button.disabled = true
		_next_wave_button.text = "Волны по таймеру"
		_refresh_pvp()


func _on_wave_started(index: int, total: int) -> void :
	_refresh_wave()
	var wave: WaveData = _level.waves.wave_at(index)
	var title: String = ("Волна %d" % (index + 1)) if _level.waves.endless else "Волна %d из %d" % [index + 1, total]
	if wave.has_boss():
		var boss: EnemyData = wave.boss_data()
		if not BossIntro.enabled or (_level.pvp and _level.pvp_match != null and _level.pvp_match.get(&"headless")):
			_show_banner("Босс!", boss.display_name, Palette.ORANGE)
		else:
			_boss_intro.play(boss, wave.hp_multiplier)
	elif wave.has_flying() and not _seen_flying:
		_seen_flying = true
		_show_banner(title, "Летят Скаты — " + air_hint(_level.loadout), Palette.FOAM)
	elif wave.has_shell() and not _seen_shell:
		_seen_shell = true
		_show_banner(title, "Раковину колют взрыв (Мортира) и огонь (Жаровня)", Palette.GOLD)
	elif wave.has_flying():
		_show_banner(title, "В небе Скаты", Palette.FOAM)
	elif wave.has_hidden() and not _seen_hidden:
		_seen_hidden = true
		_show_banner(title, "Призраки видны только в свете: маяк, фонари, Прожектор", Palette.GOLD)
	elif _has_armored(wave):
		_show_banner(title, "Идут Глыбы — броню пробивает взрыв", Palette.SLATE_5)
	elif wave.has_shell():
		_show_banner(title, "Идут Ракушники — колите раковины", Palette.SLATE_5)
	else:
		_show_banner(title, "Туман наступает", Palette.SLATE_5)

	if not _level.placement.is_building():
		_set_hint("", Palette.UI_TEXT)


func _on_wave_cleared(index: int, bonus: int) -> void :
	if index + 1 >= _level.waves.total_waves():
		return

	if not _seen_flying and _level.waves.wave_at(index + 1).has_flying():
		_show_banner("Волна зачищена", "Бонус +$%d · дальше летят Скаты!" % bonus, Palette.FOAM)
		return
	_show_banner("Волна зачищена", "Бонус +$%d" % bonus, Palette.GOLD)



static func air_hint(loadout: Array[TowerData]) -> String:
	var names: PackedStringArray = []
	for data in loadout:
		if data.can_ever_hit_air():
			names.append(data.display_name)
	if names.is_empty():
		return "в наборе нет башен против воздуха!"
	return "по воздуху бьют: " + ", ".join(names)


static func _has_armored(wave: WaveData) -> bool:
	for group in wave.groups:
		if group.enemy.armor > 0.0 and not group.enemy.flying and not group.enemy.shell:
			return true
	return false


func _show_banner(title: String, subtitle: String, subtitle_color: Color) -> void :
	_banner_title.text = title
	_banner_sub.text = subtitle
	_banner_sub.add_theme_color_override("font_color", subtitle_color)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_wave_banner.modulate.a = 0.0
	_wave_banner.position.y = 34.0
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(_wave_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_property(_wave_banner, "position:y", 40.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(BANNER_HOLD)
	_banner_tween.chain().tween_property(_wave_banner, "modulate:a", 0.0, 0.4)



func _flash_label(label: Label, from: Color, to: Color) -> void :
	var tween: = create_tween()
	label.add_theme_color_override("font_color", from)
	tween.tween_method( func(c: Color) -> void : label.add_theme_color_override("font_color", c), from, to, 0.35)



func _flash_leak() -> void :
	if _leak_tween != null and _leak_tween.is_valid():
		_leak_tween.kill()
	_leak_flash.color.a = 0.28
	_leak_tween = create_tween()
	_leak_tween.tween_property(_leak_flash, "color:a", 0.0, 0.45)



func _connect_click_sounds(node: Node) -> void :
	for child in node.get_children():
		if child is BaseButton:
			(child as BaseButton).pressed.connect( func() -> void : Sfx.play(&"ui_click"))
		_connect_click_sounds(child)


func _set_hint(text: String, color: Color) -> void :
	_hint_label.text = text
	_hint_label.visible = not text.is_empty()
	_hint_label.add_theme_color_override("font_color", color)


func _on_speed_pressed() -> void :
	_speed_button.text = "×%d" % roundi(_level.cycle_speed())


func _on_build_mode_changed(data: TowerData) -> void :
	for i in range(_build_buttons.size()):
		_build_buttons[i].set_pressed_no_signal(_level.loadout[i] == data)
	if data == null:
		_set_hint("", Palette.UI_TEXT)


func _on_ghost_result_changed(result: PlacementController.Result) -> void :
	var ok: bool = result == PlacementController.Result.OK
	_set_hint(PlacementController.RESULT_HINTS[result], Palette.UI_TEXT if ok else Palette.ORANGE)


func _on_selection_changed(tower: Tower) -> void :
	_tower_panel.visible = tower != null
	if _send_panel != null:

		_send_panel.visible = tower == null or tower.get_global_transform_with_canvas().origin.x > \
		_tower_panel.get_viewport_rect().size.x * 0.5
	if tower == null:
		return
	var can_afford: bool = tower.can_upgrade() and _level.economy.can_afford(tower.next_upgrade_cost())
	_tower_panel.clear_owner_style()
	_tower_panel.show_tower(tower, can_afford, _level.sell_ratio)
	if _level.is_net() and not _level.can_control(_level.local_peer, tower):
		_tower_panel.show_foreign(_level.net.name_of(tower.owner_peer), tower.owner_color, tower.data.is_income())
	_place_tower_panel(tower)



func _place_tower_panel(tower: Tower) -> void :
	var viewport_width: float = _tower_panel.get_viewport_rect().size.x
	var tower_on_right: bool = tower.get_global_transform_with_canvas().origin.x > viewport_width * 0.5
	var margin: float = 4.0
	var width: float = _tower_panel.custom_minimum_size.x
	if tower_on_right:
		_tower_panel.anchor_left = 0.0
		_tower_panel.anchor_right = 0.0
		_tower_panel.offset_left = margin
		_tower_panel.offset_right = margin + width
		_tower_panel.grow_horizontal = Control.GROW_DIRECTION_END
	else:
		_tower_panel.anchor_left = 1.0
		_tower_panel.anchor_right = 1.0
		_tower_panel.offset_left = - margin - width
		_tower_panel.offset_right = - margin
		_tower_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _build_weather_label() -> void :
	var panel: = PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	panel.position = Vector2(6, 33)
	add_child(panel)

	move_child(panel, mini(_wave_banner.get_index(), _tower_panel.get_index()))
	_weather_label = Label.new()
	_weather_label.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(_weather_label)
	panel.visible = _level.wave_set.waves.any(
		func(wave: WaveData) -> bool: return wave.weather != WaveData.Weather.CLEAR)
	_weather_label.visible = panel.visible
	_refresh_weather()


func _refresh_weather() -> void :
	if not _weather_label.visible:
		return
	var now: WaveData.Weather = _level.weather
	var next: WaveData.Weather = _level.forecast()
	var text: String = "Дальше: %s" % WEATHER_NAMES[next]
	if now != WaveData.Weather.CLEAR:
		text = "Сейчас: %s · дальше: %s" % [WEATHER_NAMES[now], WEATHER_NAMES[next]]
	if _weather_label.text != text:
		_weather_label.text = text
		_weather_label.tooltip_text = WEATHER_HINTS[now if now != WaveData.Weather.CLEAR else next]
		_weather_label.add_theme_color_override("font_color", 
			Palette.SLATE_5 if now == WaveData.Weather.CLEAR else Palette.GOLD)
		(_weather_label.get_parent() as PanelContainer).reset_size()



func _build_beam_button() -> void :
	_beam_button = Button.new()
	_beam_button.focus_mode = Control.FOCUS_NONE
	_beam_button.tooltip_text = "Луч маяка [Q]: урон %s светом по линии и раскрытие Призраков на %d с" % [
		String.num(Level.BEAM_DAMAGE), roundi(Level.BEAM_REVEAL)]
	_beam_button.pressed.connect( func() -> void :
		if _level.aiming_beam:
			_level.cancel_beam_aim()
		else:
			_level.begin_beam_aim())
	var row: Node = _speed_button.get_parent()
	row.add_child(_beam_button)
	row.move_child(_beam_button, _speed_button.get_index())
	_refresh_beam_button()
	_build_auto_skip_button(row)


func _build_auto_skip_button(row: Node) -> void :
	if _level.pvp:
		return
	var auto: = Button.new()
	auto.text = "Авто"
	auto.toggle_mode = true
	auto.focus_mode = Control.FOCUS_NONE
	auto.tooltip_text = "Авто-волна: следующая волна вызывается сама, как только враги текущей вышли на карту.\nБонус за ранний вызов при этом не даётся."
	if _level.is_client():
		auto.disabled = true
		auto.tooltip_text = "Авто-волну включает хост"
	auto.toggled.connect( func(on: bool) -> void : _level.set_auto_skip(on))
	row.add_child(auto)
	row.move_child(auto, _next_wave_button.get_index() + 1)


func _refresh_beam_button() -> void :
	var ready: bool = _level.beam_ready()
	_beam_button.disabled = not ready or not _level.session.is_playing()
	_beam_button.text = ("Цельтесь" if _level.aiming_beam else "Луч [Q]") if ready\
	else "Луч %d с" % ceili(_level.beam_cooldown_left)


func _build_pause_controls() -> void :
	_music_button = Button.new()
	_music_button.focus_mode = Control.FOCUS_NONE
	_music_button.custom_minimum_size = Vector2(22, 0)
	_music_button.pressed.connect(_toggle_music)
	_speed_button.get_parent().add_child(_music_button)

	_pause_button = Button.new()
	_pause_button.icon = _ui_tex("icon_pause.png")
	_pause_button.text = "" if _pause_button.icon != null else "II"
	_pause_button.tooltip_text = "Пауза [Esc]"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(22, 0)
	_pause_button.pressed.connect( func() -> void : _set_paused(true))
	_speed_button.get_parent().add_child(_pause_button)

	_pause_overlay = ColorRect.new()
	(_pause_overlay as ColorRect).color = Color(Palette.INK, 0.6)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)
	move_child(_pause_overlay, _game_over.get_index())
	var center: = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.custom_minimum_size = Vector2(160, 0)
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var title: = Label.new()
	title.text = "Пауза"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Palette.GOLD)
	column.add_child(title)
	var level_name: = Label.new()
	level_name.text = _level.level_data.display_name
	level_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_name.add_theme_color_override("font_color", Palette.SLATE_5)
	column.add_child(level_name)
	var volume: = _progress.music_volume if _progress != null else 0.8
	_music_slider = UiKit.slider_row(column, "icon_music.png", "Музыка", volume)
	_music_slider.value_changed.connect( func(v: float) -> void :
		if _progress != null: _progress.set_music_volume(v))
	volume = _progress.sfx_volume if _progress != null else 0.9
	_sfx_slider = UiKit.slider_row(column, "icon_sfx.png", "Звуки", volume)
	_sfx_slider.value_changed.connect( func(v: float) -> void :
		if _progress != null: _progress.set_sfx_volume(v)
		Sfx.play(&"coin"))
	column.add_child(_menu_action("Продолжить", "icon_play.png", func() -> void : _set_paused(false)))
	var restart: = _menu_action("Начать заново", "icon_restart.png", _level.restart)
	restart.visible = not _level.is_client()
	column.add_child(restart)
	if _level.is_net():
		var note: = Label.new()
		note.text = "Игра по сети не останавливается"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_color_override("font_color", Palette.SLATE_4)
		column.add_child(note)
	column.add_child(_menu_action("В меню", "icon_back.png", _level.go_to_menu))


func _toggle_music() -> void :
	if _progress != null:
		_progress.toggle_music()



func _refresh_audio_controls() -> void :
	var enabled: bool = _progress == null or _progress.music_enabled
	if _music_button != null:
		_music_button.icon = _ui_tex("icon_music.png" if enabled else "icon_music_off.png")
		_music_button.text = "" if _music_button.icon != null else ("♪" if enabled else "×")
		_music_button.tooltip_text = "Музыка: %s [N]" % ("вкл" if enabled else "выкл")
	if _progress != null and _music_slider != null:
		_music_slider.set_value_no_signal(_progress.music_volume)
		_sfx_slider.set_value_no_signal(_progress.sfx_volume)


func _set_paused(paused: bool) -> void :
	_level.set_paused(paused)
	_pause_overlay.visible = _level.is_paused()



func _build_net_widgets() -> void :
	var row: HBoxContainer = _money_label.get_parent()
	var own_marker: = ColorRect.new()
	own_marker.color = NetSession.color_of(_level.local_peer)
	own_marker.custom_minimum_size = Vector2(3, 12)
	own_marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(own_marker)
	row.move_child(own_marker, _money_label.get_index() - 1)
	if _level.tower_limit() > 0:
		var towers_icon: = TextureRect.new()
		towers_icon.texture = _ui_tex("icon_towers.png")
		towers_icon.custom_minimum_size = Vector2(12, 12)
		towers_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		towers_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		towers_icon.tooltip_text = "Ваши башни / лимит на игрока"
		towers_icon.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(towers_icon)
		row.move_child(towers_icon, _money_label.get_index() + 1)
		_tower_count_label = Label.new()
		_tower_count_label.custom_minimum_size = Vector2(30, 0)
		row.add_child(_tower_count_label)
		row.move_child(_tower_count_label, towers_icon.get_index() + 1)
	_level.net_notice.connect( func(text: String) -> void : _show_banner("Сетевая игра", text, Palette.ORANGE))
	if _level.is_client():
		_speed_button.disabled = true
		_speed_button.tooltip_text = "Скорость меняет хост"



func _build_pvp_panel() -> void :
	_speed_button.disabled = true
	_speed_button.tooltip_text = "В дуэли скорость обычная"
	var panel: = PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -112.0
	panel.offset_right = -4.0
	panel.offset_top = 152.0
	add_child(panel)
	_send_panel = panel
	move_child(panel, _tower_panel.get_index())
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var title: = Label.new()
	title.text = "Сопернику"
	title.add_theme_color_override("font_color", Palette.ORANGE)
	column.add_child(title)
	for option: Dictionary in PvpRules.SENDS:
		var enemy: EnemyData = option.enemy
		var button: = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 18)
		button.add_theme_constant_override("icon_max_width", 14)
		button.text = "$%d  +%d" % [option.price, option.income]
		button.icon = _enemy_icon(enemy)
		button.tooltip_text = "%s в следующую волну соперника.\nДоход +$%d за волну. Доступно с волны %d." % [
			enemy.display_name, option.income, option.from_wave]
		button.pressed.connect( func() -> void : _level.request_send(enemy.id))
		column.add_child(button)
		_send_buttons.append(button)
	_pvp_info = Label.new()
	_pvp_info.add_theme_color_override("font_color", Palette.SLATE_5)
	column.add_child(_pvp_info)
	_level.pvp_changed.connect(_refresh_pvp)
	_level.economy.money_changed.connect( func(_m: int) -> void : _refresh_pvp())
	_level.net_notice.connect( func(text: String) -> void : _show_banner("Дуэль", text, Palette.ORANGE))
	_refresh_pvp()


static func _enemy_icon(enemy: EnemyData) -> Texture2D:
	if enemy.texture == null:
		return null
	var atlas: = AtlasTexture.new()
	atlas.atlas = enemy.texture
	atlas.region = Rect2(0, 0, enemy.texture.get_width() / float(maxi(enemy.frame_count, 1)), enemy.texture.get_height())
	return atlas


func _refresh_pvp() -> void :
	if _pvp_info == null:
		return
	var waves: WaveManager = _level.waves
	for i in range(_send_buttons.size()):
		var option: Dictionary = PvpRules.SENDS[i]
		_send_buttons[i].disabled = not PvpRules.is_available(option, waves.current_index, waves.total_waves())\
		or _level.economy.money < int(option.price) or not _level.session.is_playing()\
		or _level.pvp_outgoing >= PvpRules.MAX_SENDS_PER_WAVE

		var gain: int = PvpRules.income_gain(option, _level.pvp_income)
		_send_buttons[i].text = "$%d  +%d" % [option.price, gain]
		_send_buttons[i].tooltip_text = "%s в следующую волну соперника.\nДоход +$%d за волну (убывает с ростом дохода). Доступно с волны %d." % [
			(option.enemy as EnemyData).display_name, gain, option.from_wave]
	var incoming: int = _level.pvp_incoming if _level.is_client() else waves.queued_extra.size()
	_pvp_info.text = "Доход +$%d/волна\nОтпр. %d/%d · к вам %d" % [_level.pvp_income, _level.pvp_outgoing, 
		PvpRules.MAX_SENDS_PER_WAVE, incoming]



func _extend_game_over() -> void :
	var column: VBoxContainer = _restart_button.get_parent()
	_stars_row = HBoxContainer.new()
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.add_theme_constant_override("separation", 4)
	column.add_child(_stars_row)
	column.move_child(_stars_row, _game_over_title.get_index() + 1)
	_next_button = _menu_action("Следующая карта", "icon_play.png", _level.play_next_level)
	column.add_child(_next_button)
	column.move_child(_next_button, _restart_button.get_index())
	_restart_button.text = "Ещё раз"
	_restart_button.icon = _ui_tex("icon_restart.png")
	_menu_button = _menu_action("В меню", "icon_back.png", _level.go_to_menu)
	column.add_child(_menu_button)


func _menu_action(text: String, icon_file: String, on_pressed: Callable) -> Button:
	var button: = Button.new()
	button.text = text
	button.icon = _ui_tex(icon_file)
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 22)
	button.pressed.connect(on_pressed)
	return button


static func _ui_tex(file: String) -> Texture2D:
	var path: String = "res://assets/ui/" + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _on_state_changed(state: GameSession.State) -> void :
	var won: bool = state == GameSession.State.WON
	for child in _stars_row.get_children():
		_stars_row.remove_child(child)
		child.queue_free()
	_stars_row.visible = won
	for i in range(3):
		var star: = TextureRect.new()
		star.texture = _ui_tex("star_big.png" if i < _level.last_stars else "star_big_empty.png")
		star.custom_minimum_size = Vector2(24, 24)
		star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_stars_row.add_child(star)
	_next_button.visible = won and _level.next_level() != null and not _level.is_client()
	_restart_button.visible = not _level.is_client()
	_game_over_title.text = "Маяк выстоял!" if won else "Туман поглотил маяк"
	_game_over_title.add_theme_color_override("font_color", Palette.UI_MONEY if won else Palette.UI_LIVES)
	_game_over_summary.text = "Волна %d из %d · Жизни: %d" % [
		_level.waves.current_index + 1, _level.waves.total_waves(), _level.session.lives]
	if won and _progress != null and _progress.last_pearls > 0:
		_game_over_summary.text += ("\nПовторная победа: +%d жемчуга" if _progress.last_pearls_repeat else "\nНовые звёзды: +%d жемчуга") % _progress.last_pearls
	if won and _progress != null and _progress.last_trial_pearls > 0:
		var names: Array[String] = []
		var trials: Array = Journal.trials_of(_level.level_data.id)
		for i in _progress.last_trials:
			names.append(Journal.trial_text(trials[i]))
		_game_over_summary.text += "\nИспытания: %s — +%d жемчуга" % [", ".join(names), _progress.last_trial_pearls]
	if won and _progress != null and _progress.last_reward != null:
		_game_over_summary.text += "\nОткрыта башня: %s — уже в наборе" % _progress.last_reward.display_name
	if _level.is_client():
		_game_over_summary.text += "\nСледующий матч запускает хост"
	if _level.pvp:
		_show_pvp_result()
	if _level.endless:
		_show_endless_result()
	_game_over.visible = true
	_tower_panel.visible = false
	_pause_overlay.visible = false


func _show_endless_result() -> void :
	var survived: int = _level.waves.current_index
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	var best: int = progress.endless_best(_level.level_data) if progress != null else survived
	_game_over_title.text = "Новый рекорд!" if _level.endless_record else "Туман прорвался"
	_game_over_title.add_theme_color_override("font_color", Palette.UI_MONEY if _level.endless_record else Palette.UI_LIVES)
	_game_over_summary.text = "Бесконечный режим · продержались %d волн\nРекорд на этой карте: %d" % [survived, best]
	_stars_row.visible = false
	_next_button.visible = false


func _show_pvp_result() -> void :

	var duel: Node = _level.pvp_match
	var result: String = duel.call(&"result_for", _level) if duel != null else ""
	var titles: Dictionary = {"win": "Победа в дуэли!", "lose": "Поражение в дуэли", "draw": "Ничья"}
	_game_over_title.text = titles.get(result, "Дуэль окончена")
	_game_over_title.add_theme_color_override("font_color", Palette.UI_LIVES if result == "lose" else Palette.UI_MONEY)
	var other: Level = duel.call(&"opponent_of", _level) if duel != null else null
	_game_over_summary.text = "Ваши жизни: %d · у соперника (%s): %d\nВолна %d · доход от отправок +$%d" % [
		_level.session.lives, duel.call(&"opponent_name") if duel != null else "?", other.session.lives if other != null else 0, 
		_level.waves.current_index + 1, _level.pvp_income]
	if _level.is_client():
		_game_over_summary.text += "\nРеванш запускает хост"
	_stars_row.visible = false
	_next_button.visible = false
	_restart_button.text = "Реванш"
