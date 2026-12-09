class_name MainMenu
extends Node2D



const BACKGROUND_LEVEL: LevelData = preload("res://data/levels/level_01.tres")
const UI: = "res://assets/ui/"


signal opened

signal closed

signal nickname_set(nickname: String)



@export var embedded: bool = false
const CARD_WIDTH: float = 118.0

var _progress: GameProgress
var _ui_root: Control
var _main_panel: Control
var _maps_panel: Control
var _settings_panel: Control
var _towers_panel: Control
var _journal_panel: JournalPanel

var _towers_return: Control
var _tower_detail: Label

var _tower_info: Control
var _tower_info_body: VBoxContainer
var _net_panel: Control

var _nick_panel: Control
var _nick_body: VBoxContainer
var _nick_status: Label

var _nick_pending: String = ""
var _nick_first_run: bool = false

var _nick_from_settings: bool = false
var _nick_back: Button
var _net_body: VBoxContainer
var _net_status: Label
var _ip_edit: LineEdit
var _net: NetSession

var _net_mode: String = NetSession.MODE_COOP

var _location: int = -1
var _lab_panel: Control
var _lab_client: ClaudeEnemyClient
var _lab_prompt: LineEdit
var _lab_status: Label
var _lab_result: VBoxContainer
var _lab_preview: TextureRect
var _lab_create: Button
var _lab_trial: Button
var _lab_spec: AiEnemySpec
var _lab_data: EnemyData
var _lab_frame: float = 0.0
var _stars_label: Label


func _ready() -> void :
	_progress = get_node_or_null(^"/root/Progress") as GameProgress
	_net = get_node_or_null(^"/root/Net") as NetSession
	if not embedded:
		_build_background()
	_build_ui()
	if embedded:
		_hide_all()
	else:
		_show(_main_panel)
	if _progress != null:
		_progress.start_blocked.connect(_on_start_blocked)
	if _net != null:
		_connect_net()
		if not _net.last_notice.is_empty():
			if embedded:
				open_screen(&"coop")
			else:
				_open_net()
	Sfx.play_music()




func open_screen(screen: StringName) -> void :
	_ui_root.visible = true
	match screen:
		&"campaign":
			_open_maps()
		&"duel":
			_net_mode = NetSession.MODE_PVP
			_open_net()
		&"coop":
			_net_mode = NetSession.MODE_COOP
			_open_net()
		&"towers":
			_open_towers(_main_panel)
		&"journal":
			_open_journal()
		&"lab":
			_open_lab()
		&"settings":
			_show(_settings_panel)
		&"nick":

			_nick_first_run = true
			_open_nick()
	opened.emit()


func is_open() -> bool:
	return _ui_root != null and _ui_root.visible


func _hide_all() -> void :
	if _net != null:
		_net.stop_discovery()
	for p: Control in [_main_panel, _maps_panel, _settings_panel, _towers_panel, _net_panel, _lab_panel, _nick_panel, 
			_journal_panel]:
		p.visible = false
	if _tower_info != null:
		_tower_info.visible = false
	_ui_root.visible = false


func _unhandled_input(event: InputEvent) -> void :
	if embedded and not is_open():
		return
	if _nick_first_run and event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		return
	if _maps_panel != null and _maps_panel.visible:
		if event.is_action_pressed("view_self"):
			_switch_location(-1)
		elif event.is_action_pressed("view_opponent"):
			_switch_location(1)
	if event.is_action_pressed("cancel") and _tower_info != null and _tower_info.visible:
		_tower_info.visible = false
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cancel") and not _main_panel.visible:
		_show(_main_panel)
		get_viewport().set_input_as_handled()




func _build_background() -> void :
	var world: = Node2D.new()
	add_child(world)
	var paths_root: = Node2D.new()
	world.add_child(paths_root)
	var paths: Array[EnemyPath] = []
	for i in range(BACKGROUND_LEVEL.paths.size()):
		var path: = EnemyPath.new()
		path.curve = BACKGROUND_LEVEL.build_curve(i)
		path.path_width = BACKGROUND_LEVEL.path_width
		paths_root.add_child(path)
		paths.append(path)
	var map: = MapBuilder.new()
	map.z_index = -10
	var props: = Node2D.new()
	props.y_sort_enabled = true
	var overlay: = Node2D.new()
	overlay.z_index = 6
	world.add_child(map)
	world.add_child(props)
	world.add_child(overlay)
	map.props_root = props
	map.overlay_root = overlay
	map.build(BACKGROUND_LEVEL.layout, paths)




func _build_ui() -> void :
	var layer: = CanvasLayer.new()
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)
	var shade: = ColorRect.new()
	shade.color = Color(Palette.INK, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(shade)
	_main_panel = _build_main_panel()
	_maps_panel = _build_maps_panel()
	_settings_panel = _build_settings_panel()
	_towers_panel = _build_towers_panel()
	_net_panel = _build_net_panel()
	_nick_panel = _build_nick_panel()
	_lab_panel = _build_lab_panel()
	_tower_info = _build_tower_info()
	_journal_panel = JournalPanel.new()
	_ui_root.add_child(_journal_panel)
	_journal_panel.setup(_progress)
	_journal_panel.back_requested.connect( func() -> void : _show(_main_panel))


func _build_main_panel() -> Control:
	var center: = _centered()
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	var logo_tex: Texture2D = _tex("logo.png")
	if logo_tex != null:
		var logo: = TextureRect.new()
		logo.texture = logo_tex
		logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		column.add_child(logo)
	else:
		column.add_child(_label("LAST BEACON", Palette.GOLD, 30, true))
	column.add_child(_spacer(8))
	var play: = _button("Играть", "icon_play.png", func() -> void : _open_maps())
	column.add_child(play)
	column.add_child(_button("Сетевая игра", "icon_map.png", func() -> void : _open_net()))
	column.add_child(_button("Башни", "icon_pearl.png", func() -> void : _open_towers(_main_panel)))
	column.add_child(_button("Журнал", "icon_map.png", func() -> void : _open_journal()))
	column.add_child(_button("Лаборатория ИИ", "icon_settings.png", func() -> void : _open_lab()))
	column.add_child(_button("Настройки", "icon_settings.png", func() -> void : _show(_settings_panel)))
	column.add_child(_button("Выход", "icon_exit.png", func() -> void : get_tree().quit()))
	column.add_child(_spacer(6))
	_stars_label = _label("", Palette.GOLD, 10, true)
	column.add_child(_stars_label)
	return center


func _build_maps_panel() -> Control:
	var center: = _centered()
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	center.add_child(column)

	var header: = HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	var title: = _label("", Palette.GOLD, 20, true)
	title.name = "LocationTitle"
	title.custom_minimum_size = Vector2(300, 0)
	header.add_child(title)
	var location_info: = _label("", Palette.SLATE_5, 10, true)
	location_info.name = "LocationInfo"
	column.add_child(location_info)
	var cards: = HBoxContainer.new()
	cards.name = "Cards"
	cards.add_theme_constant_override("separation", 4)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(cards)

	var bottom: = HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 8)
	column.add_child(bottom)
	bottom.add_child(_button("Назад", "icon_back.png", func() -> void : _show(_main_panel)))
	bottom.add_child(_button("Набор башен", "icon_pearl.png", func() -> void : _open_towers(_maps_panel)))

	var event: = _button("Ивент", "icon_star.png", _open_event_maps)
	event.name = "EventButton"
	event.tooltip_text = "Ивентовые карты — открыты всем"
	bottom.add_child(event)
	var next: = _button("Следующий", "icon_map.png", func() -> void : _switch_location(1))
	next.name = "NextLocation"
	bottom.add_child(next)
	var air_warning: = _label("В наборе нет защиты от воздуха — Скатов будет нечем сбить", Palette.ORANGE, 10, true)
	air_warning.name = "MapsAirWarning"
	column.add_child(air_warning)
	return center




func _build_lab_panel() -> Control:
	_lab_client = ClaudeEnemyClient.new()
	add_child(_lab_client)
	_lab_client.finished.connect(_on_lab_finished)
	_lab_client.failed.connect( func(reason: String) -> void :
		Sfx.play(&"ui_error")
		_lab_create.disabled = false
		_lab_create.text = "Создать"
		_set_lab_status(reason, Palette.ORANGE))
	var center: = _centered()
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	column.custom_minimum_size = Vector2(380, 0)
	panel.add_child(column)
	column.add_child(_label("Лаборатория ИИ", Palette.GOLD, 20, true))
	column.add_child(_label("Опишите врага словами — Claude придумает его в рамках бюджета.", Palette.SLATE_5, 10, true))
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_lab_prompt = LineEdit.new()
	_lab_prompt.placeholder_text = "например: быстрый бронированный краб"
	_lab_prompt.max_length = ClaudeEnemyClient.PROMPT_MAX
	_lab_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lab_prompt.text_submitted.connect( func(_t: String) -> void : _lab_generate())
	row.add_child(_lab_prompt)
	_lab_create = _button("Создать", "icon_play.png", _lab_generate)
	_lab_create.custom_minimum_size = Vector2(84, 22)
	row.add_child(_lab_create)
	column.add_child(row)
	_lab_status = _label("", Palette.SLATE_5, 10, false)
	_lab_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_lab_status)
	var result_row: = HBoxContainer.new()
	result_row.add_theme_constant_override("separation", 8)
	var preview_box: = PanelContainer.new()
	preview_box.theme_type_variation = &"InsetPanel"
	preview_box.custom_minimum_size = Vector2(84, 84)
	_lab_preview = TextureRect.new()
	_lab_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lab_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lab_preview.custom_minimum_size = Vector2(72, 72)
	preview_box.add_child(_lab_preview)
	result_row.add_child(preview_box)
	_lab_result = VBoxContainer.new()
	_lab_result.add_theme_constant_override("separation", 2)
	_lab_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_row.add_child(_lab_result)
	column.add_child(result_row)
	_lab_trial = _button("Испытать на «Маячном острове»", "icon_map.png", func() -> void :
		if _progress != null and _lab_data != null:
			_progress.start_ai_trial(GameProgress.LEVELS[0], _lab_data))
	_lab_trial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lab_trial.disabled = true
	column.add_child(_lab_trial)
	var key_row: = HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 4)
	var key_edit: = LineEdit.new()
	key_edit.secret = true
	key_edit.placeholder_text = "Ключ Claude API — хранится только на этом компьютере"
	key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_row.add_child(key_edit)
	var save: = _button("Сохранить", "icon_settings.png", func() -> void :
		if ClaudeEnemyClient.save_key(key_edit.text) == OK:
			key_edit.text = ""
			_refresh_lab_mode())
	save.custom_minimum_size = Vector2(84, 22)
	key_row.add_child(save)
	column.add_child(key_row)
	var back: = _button("Назад", "icon_back.png", func() -> void : _show(_main_panel))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	return center


func _open_lab() -> void :
	_show(_lab_panel)
	_refresh_lab_mode()


func _refresh_lab_mode() -> void :
	if ClaudeEnemyClient.has_key():
		_set_lab_status("Claude Haiku 5.5 · бюджет %d очков (≈ одна Глыба)" % int(AiEnemySpec.DEFAULT_BUDGET), Palette.GREEN_4)
	else:
		_set_lab_status("Ключ API не задан — работает офлайн-генератор по ключевым словам.", Palette.SLATE_4)


func _set_lab_status(text: String, color: Color) -> void :
	_lab_status.text = text
	_lab_status.add_theme_color_override("font_color", color)


func _lab_generate() -> void :
	if _lab_create.disabled:
		return
	var problem: String = ClaudeEnemyClient.check_prompt(_lab_prompt.text)
	if not problem.is_empty():
		_set_lab_status(problem, Palette.ORANGE)
		return
	_lab_create.disabled = true
	_lab_create.text = "Думаю…"
	_set_lab_status("Claude придумывает врага…" if ClaudeEnemyClient.has_key() else "Собираем врага по ключевым словам…", Palette.SLATE_5)
	_lab_client.create(_lab_prompt.text)


func _on_lab_finished(spec: AiEnemySpec) -> void :
	_lab_create.disabled = false
	_lab_create.text = "Создать"
	_lab_spec = spec
	_lab_data = spec.to_enemy_data()
	Sfx.play(&"build")
	_clear(_lab_result)
	_lab_result.add_child(_label(spec.display_name, Palette.GOLD, 10, false))
	var description: = _label(spec.description, Palette.SLATE_5, 10, false)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lab_result.add_child(description)
	_lab_result.add_child(_label(spec.stats_text(), Palette.WHITE, 10, false))
	for note in spec.adjustments:
		var line: = _label("• " + note, Palette.ORANGE, 10, false)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lab_result.add_child(line)
	_set_lab_status("Создано: %s" % ("Claude Haiku 5.5" if spec.source == "claude" else "офлайн-генератор"), Palette.GREEN_4)
	_lab_trial.disabled = false
	_lab_frame = 0.0


func _process(delta: float) -> void :

	if _lab_data == null or _lab_preview == null or not _lab_panel.visible:
		return
	_lab_frame += delta * _lab_data.anim_fps
	var size: Vector2 = _lab_data.texture.get_size()
	var frame_width: float = size.x / _lab_data.frame_count
	var atlas: = _lab_preview.texture as AtlasTexture
	if atlas == null or atlas.atlas != _lab_data.texture:
		atlas = AtlasTexture.new()
		atlas.atlas = _lab_data.texture
		_lab_preview.texture = atlas
	atlas.region = Rect2(frame_width * (int(_lab_frame) % _lab_data.frame_count), 0, frame_width, size.y)




func _build_net_panel() -> Control:
	var center: = _centered()
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(300, 0)
	panel.add_child(column)
	column.add_child(_label("Сетевая игра", Palette.GOLD, 20, true))
	_net_body = VBoxContainer.new()
	_net_body.add_theme_constant_override("separation", 5)
	column.add_child(_net_body)
	_net_status = _label("", Palette.ORANGE, 10, true)
	_net_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_net_status)
	var back: = _button("Назад", "icon_back.png", func() -> void :
		if _net != null:
			_net.leave()
		_show(_main_panel))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	return center


func _on_start_blocked(reason: String) -> void :
	Sfx.play(&"ui_error")
	if _net_panel != null and _net_panel.visible:
		_set_net_status(reason, Palette.ORANGE)
	elif _lab_panel != null and _lab_panel.visible:
		_set_lab_status(reason, Palette.ORANGE)
	elif _maps_panel != null and _maps_panel.visible:
		_refresh_maps_loadout()


func _connect_net() -> void :
	_net.peer_joined.connect( func(_id: int, info: Dictionary) -> void :
		Sfx.play(&"build")
		_set_net_status("Подключился игрок «%s»" % info.get("name", "?"), Palette.GREEN_4)
		_refresh_net())
	_net.peer_left.connect( func(_id: int) -> void :
		_set_net_status("Игрок отключился", Palette.ORANGE)
		_refresh_net())
	_net.peers_changed.connect( func() -> void :
		if _net_panel != null and _net_panel.visible:
			_refresh_net.call_deferred())
	_net.joined.connect( func(_info: Dictionary) -> void :
		Sfx.play(&"build")
		_set_net_status("", Palette.ORANGE)
		_refresh_net())

	_net.join_failed.connect( func(reason: String) -> void :
		Sfx.play(&"ui_error")
		_set_net_status(reason, Palette.ORANGE)
		_net.last_notice = ""
		_refresh_net.call_deferred())
	_net.disconnected.connect( func(reason: String) -> void :
		_set_net_status(reason, Palette.ORANGE)
		_net.last_notice = ""
		_refresh_net.call_deferred())
	_net.hosts_changed.connect( func(_hosts: Array) -> void :
		if _net_panel.visible and not _net.is_active():
			_refresh_net())


func _open_net() -> void :
	if _net == null:
		return
	if _progress != null and _progress.nickname.is_empty():
		_open_nick()
		return
	if not _net.last_notice.is_empty():
		_set_net_status(_net.last_notice, Palette.ORANGE)
		_net.last_notice = ""
	_show(_net_panel)
	_refresh_net()




func _build_nick_panel() -> Control:
	var center: = _centered()
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(300, 0)
	panel.add_child(column)
	column.add_child(_label("Ваш ник", Palette.GOLD, 20, true))
	_nick_body = VBoxContainer.new()
	_nick_body.add_theme_constant_override("separation", 5)
	column.add_child(_nick_body)
	_nick_status = _label("", Palette.ORANGE, 10, true)
	_nick_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_nick_status)
	_nick_back = _button("Назад", "icon_back.png", func() -> void :
		if _nick_from_settings:
			_nick_from_settings = false
			_show(_settings_panel)
		else:
			_show(_main_panel))
	_nick_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_nick_back)
	return center


func _open_nick() -> void :
	_nick_pending = ""
	_nick_status.text = ""
	_nick_back.visible = not _nick_first_run
	_show_nick_input(_progress.nickname if _progress != null and _nick_from_settings else "")
	_show(_nick_panel)


func _show_nick_input(typed: String) -> void :
	_clear(_nick_body)
	_nick_body.add_child(_label("Добро пожаловать на маяк!" if _nick_first_run else "", Palette.GOLD, 10, true))
	_nick_body.add_child(_label("Под этим именем вас увидят другие игроки.", Palette.SLATE_5, 10, true))
	if _progress != null and not _progress.player_id.is_empty():
		_nick_body.add_child(_label("Ваш ID: %s" % _progress.player_id, Palette.SLATE_4, 10, true))
	var edit: = LineEdit.new()
	edit.max_length = NetSession.NAME_MAX
	edit.placeholder_text = "От 2 до %d знаков" % NetSession.NAME_MAX
	edit.text = typed
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.text_submitted.connect(_submit_nickname)
	_nick_body.add_child(edit)
	var next: = _button("Дальше", "icon_play.png", func() -> void : _submit_nickname(edit.text))
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_nick_body.add_child(next)
	if edit.is_inside_tree():
		edit.grab_focus.call_deferred()



func _submit_nickname(raw: String) -> void :
	if not GameProgress.is_valid_nickname(raw):
		Sfx.play(&"ui_error")
		_nick_status.text = "Только буквы, цифры, пробел, «-» и «_», от %d до %d знаков" % [
			GameProgress.NICKNAME_MIN, NetSession.NAME_MAX]
		return
	_nick_pending = raw.strip_edges()
	_nick_status.text = ""
	_clear(_nick_body)
	_nick_body.add_child(_label("«%s»" % _nick_pending, Palette.CREAM, 20, true))
	_nick_body.add_child(_label("Ник можно сменить позже в настройках. Всё верно?", Palette.SLATE_5, 10, true))
	var row: = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	_nick_body.add_child(row)
	row.add_child(_button("Исправить", "icon_back.png", func() -> void :
		var typed: String = _nick_pending
		_nick_pending = ""
		_show_nick_input(typed)))
	row.add_child(_button("Да, это я", "icon_play.png", _confirm_nickname))


func _confirm_nickname() -> void :
	if _nick_pending.is_empty() or _progress == null or not _progress.set_nickname(_nick_pending):
		return
	_nick_pending = ""
	if _net != null:
		_net.player_name = _progress.nickname
	nickname_set.emit(_progress.nickname)
	if _nick_from_settings:
		_nick_from_settings = false
		_show(_settings_panel)
		return
	if _nick_first_run:
		_nick_first_run = false
		_show(_main_panel)
		return
	_open_net()


func _set_net_status(text: String, color: Color) -> void :
	_net_status.text = text
	_net_status.add_theme_color_override("font_color", color)


func _refresh_net() -> void :
	if _net == null or _net_body == null:
		return
	var typed: String = _ip_edit.text if is_instance_valid(_ip_edit) else ""
	_clear(_net_body)
	_net_body.add_child(_label("Вы: %s · порт %d (UDP)" % [_net.player_name, _net.port], Palette.SLATE_5, 10, true))
	match _net.role:
		NetSession.Role.HOST:
			_build_host_lobby()
		NetSession.Role.GUEST:
			_build_guest_lobby()
		_:
			_build_net_start()
			_ip_edit.text = typed


func _build_net_start() -> void :
	if not _net.is_discovering() and _net.start_discovery() != OK:
		_set_net_status("Автопоиск недоступен (порт %d занят) — подключайтесь по IP" % _net.discovery_port, Palette.SLATE_4)
	var create: = _button("Создать игру", "icon_play.png", func() -> void :
		_net.stop_discovery()
		var err: Error = _net.host()
		if err != OK:
			_set_net_status("Не удалось открыть порт %d: %s" % [_net.port, error_string(err)], Palette.ORANGE)
		_refresh_net())
	create.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_net_body.add_child(create)
	var bot_duel: = _button("Дуэль с ботом", "icon_play.png", func() -> void :
		_net.stop_discovery()
		if _progress != null:
			_progress.start_pvp(GameProgress.LEVELS[0]))
	bot_duel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bot_duel.tooltip_text = "Тренировка дуэли: ваша карта против карты бота, «Маячный остров»"
	_net_body.add_child(bot_duel)
	_net_body.add_child(_label("Игры в локальной сети:", Palette.SLATE_5, 10, false))
	var hosts: Array = _net.discovered_hosts()
	if hosts.is_empty():
		_net_body.add_child(_label("Ищем… (другой компьютер должен нажать «Создать игру»)", Palette.SLATE_4, 10, false))
	for host_info: Dictionary in hosts:
		var join: = _button("%s · %s" % [host_info.name, host_info.ip], "icon_map.png", func() -> void :
			_join(str(host_info.ip), int(host_info.port)))
		join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(host_info.version) != NetSession.game_version():
			join.disabled = true
			join.tooltip_text = "Другая версия игры: %s" % host_info.version
		_net_body.add_child(join)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "IP хоста, например 192.168.1.5"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.text_submitted.connect( func(text: String) -> void : _join(text, -1))
	row.add_child(_ip_edit)
	var connect_button: = _button("По IP", "icon_play.png", func() -> void : _join(_ip_edit.text, -1))
	connect_button.custom_minimum_size = Vector2(70, 22)
	row.add_child(connect_button)
	_net_body.add_child(row)


func _join(address: String, server_port: int) -> void :
	if address.strip_edges().is_empty():
		_set_net_status("Введите IP хоста", Palette.ORANGE)
		return
	_net.stop_discovery()
	var err: Error = _net.join(address, server_port)
	if err != OK:
		_set_net_status("Ошибка подключения: %s" % error_string(err), Palette.ORANGE)
		return
	_set_net_status("Подключаемся к %s…" % address.strip_edges(), Palette.SLATE_5)
	_refresh_net()


func _build_host_lobby() -> void :
	var addresses: PackedStringArray = NetSession.local_addresses()
	var ip_text: String = ", ".join(addresses) if not addresses.is_empty() else "нет сети"
	_net_body.add_child(_label("Вы хост. Ваш IP: %s" % ip_text, Palette.GOLD, 10, true))
	var partner: int = _net.partner_id()
	var count: int = _net.player_count()
	_add_players_list()
	if partner == 0:
		_net_body.add_child(_label("Ждём игроков… (до %d)" % NetSession.MAX_PLAYERS, Palette.SLATE_5, 10, true))
	var duel_blocked: bool = _net_mode == NetSession.MODE_PVP and count != 2
	if duel_blocked and count > 2:
		_net_body.add_child(_label("Дуэль — только для двоих игроков", Palette.ORANGE, 10, true))
	var modes: = HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 4)
	var group: = ButtonGroup.new()
	for mode: Array in [[NetSession.MODE_COOP, "Вместе", "Одна карта на всех (до 4 игроков), жизни общие"], 
			[NetSession.MODE_PVP, "Дуэль", "У каждого своя карта, отправляйте врагов сопернику"]]:
		var toggle: = Button.new()
		toggle.text = mode[1]
		toggle.tooltip_text = mode[2]
		toggle.toggle_mode = true
		toggle.button_group = group
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.custom_minimum_size = Vector2(90, 20)
		toggle.button_pressed = _net_mode == mode[0]
		toggle.pressed.connect( func() -> void :
			_net_mode = mode[0]
			Sfx.play(&"ui_click")
			_refresh_net.call_deferred())
		modes.add_child(toggle)
	_net_body.add_child(modes)
	_net_body.add_child(_label("Карта (открытые у хоста):", Palette.SLATE_5, 10, false))
	var grid: = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	_net_body.add_child(grid)
	for level in GameProgress.EVENT_LEVELS + GameProgress.LEVELS:
		if _progress != null and not _progress.is_unlocked(level):
			continue
		var start: = Button.new()
		start.text = ("★ %s" % level.display_name) if GameProgress.is_event(level) else "%d. %s" % [GameProgress.LEVELS.find(level) + 1, level.display_name]
		start.focus_mode = Control.FOCUS_NONE
		start.custom_minimum_size = Vector2(126, 18)
		start.tooltip_text = "%s · %s" % ["Ивент" if GameProgress.is_event(level) else GameProgress.LOCATIONS[GameProgress.location_of(level)].name, level.difficulty_name()]
		start.disabled = partner == 0 or duel_blocked
		start.pressed.connect( func() -> void :
			Sfx.play(&"ui_click")
			var error: String = _net.start_match(level, _net_mode)
			if not error.is_empty():
				Sfx.play(&"ui_error")
				_set_net_status(error, Palette.ORANGE))
		grid.add_child(start)
	_net_body.add_child(_lobby_row("Закрыть игру"))


func _build_guest_lobby() -> void :
	if not _net.peers.has(1):
		_net_body.add_child(_label("Подключаемся…", Palette.SLATE_5, 10, true))
	else:
		_net_body.add_child(_label("Вы в игре у «%s»" % _net.name_of(1), NetSession.HOST_COLOR, 10, true))
		_add_players_list()
		_net_body.add_child(_label("Ждём, пока хост выберет карту", Palette.SLATE_5, 10, true))
	_net_body.add_child(_lobby_row("Отключиться"))


func _add_players_list() -> void :
	var row: = HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	row.add_child(_label("Игроки %d/%d:" % [_net.player_count(), NetSession.MAX_PLAYERS], Palette.SLATE_5, 10, false))
	for peer_id in _net.ordered_ids():
		var player_name: String = _net.name_of(peer_id)
		if peer_id == _net.local_id():
			player_name += " (вы)"
		var empty: bool = (_progress != null and not _progress.has_playable_loadout()) if peer_id == _net.local_id()\
		else _net.loadout_of(peer_id).is_empty()
		if empty:
			player_name += " — пустой набор!"
		row.add_child(_label(player_name, Palette.ORANGE if empty else NetSession.color_of(peer_id), 10, false))
	_net_body.add_child(row)


func _lobby_row(leave_text: String) -> Control:
	var row: = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(_button("Набор башен", "icon_pearl.png", func() -> void : _open_towers(_net_panel)))
	row.add_child(_button(leave_text, "icon_exit.png", func() -> void :
		_net.leave()
		_refresh_net()))
	return row




func _build_towers_panel() -> Control:
	var center: = _centered()
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	var header: = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	var title: = _label("Башни", Palette.GOLD, 20, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var pearls: = _label("", Palette.CREAM, 10, false)
	pearls.name = "Pearls"
	pearls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_icon("icon_pearl.png"))
	header.add_child(pearls)
	var loadout_row: = HBoxContainer.new()
	loadout_row.add_theme_constant_override("separation", 6)
	column.add_child(loadout_row)
	var loadout_title: = _label("", Palette.SLATE_5, 10, false)
	loadout_title.name = "LoadoutTitle"
	loadout_title.custom_minimum_size = Vector2(70, 0)
	loadout_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loadout_row.add_child(loadout_title)
	var set_buttons: = HBoxContainer.new()
	set_buttons.name = "SetButtons"
	set_buttons.add_theme_constant_override("separation", 2)
	loadout_row.add_child(set_buttons)
	var slots: = HBoxContainer.new()
	slots.name = "Slots"
	slots.add_theme_constant_override("separation", 2)
	loadout_row.add_child(slots)

	var air_warning: = _label("Нет защиты от воздуха!", Palette.ORANGE, 10, false)
	air_warning.name = "AirWarning"
	air_warning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loadout_row.add_child(air_warning)
	var grid: = GridContainer.new()
	grid.name = "Grid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)

	var scroll: = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(6 * 98 + 5 * 4 + 10, 214)
	scroll.add_child(grid)
	column.add_child(scroll)
	_tower_detail = _label("", Palette.SLATE_5, 10, false)
	_tower_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tower_detail.custom_minimum_size = Vector2(0, 12)
	column.add_child(_tower_detail)
	var back: = _button("Назад", "icon_back.png", func() -> void :
		if _towers_return == _maps_panel:
			_open_maps()
		elif _towers_return == _net_panel:
			_open_net()
		else:
			_show(_main_panel))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	return center


func _open_journal(tab: int = -1) -> void :
	_journal_panel.open(tab)
	_show(_journal_panel)


func _open_towers(from: Control) -> void :
	_towers_return = from
	_refresh_towers()
	_show(_towers_panel)


func _refresh_towers() -> void :
	var pearls: = _towers_panel.find_child("Pearls", true, false) as Label
	pearls.text = "Жемчуг: %d" % (_progress.pearls if _progress else 0)
	var loadout: Array[TowerData] = _current_loadout()
	var title: = _towers_panel.find_child("LoadoutTitle", true, false) as Label
	title.text = "Набор %d/%d" % [loadout.size(), GameProgress.LOADOUT_SIZE]
	_fill_set_buttons(_towers_panel.find_child("SetButtons", true, false) as HBoxContainer, _refresh_towers)
	_fill_loadout_slots(_towers_panel.find_child("Slots", true, false) as HBoxContainer, loadout, true)
	var air_label: = _towers_panel.find_child("AirWarning", true, false) as Label
	air_label.text = "Набор пуст — нужна хотя бы одна башня!" if loadout.is_empty() else "Нет защиты от воздуха!"
	air_label.visible = not loadout.any(
		func(tower: TowerData) -> bool: return tower.can_ever_hit_air())
	var grid: = _towers_panel.find_child("Grid", true, false) as GridContainer
	_clear(grid)
	for tower in GameProgress.TOWERS:
		grid.add_child(_tower_card(tower, loadout))



func _build_tower_info() -> Control:
	var overlay: = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	_ui_root.add_child(overlay)
	var dim: = ColorRect.new()
	dim.color = Color(Palette.INK, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect( func(event: InputEvent) -> void :
		var click: = event as InputEventMouseButton
		if click != null and click.pressed:
			overlay.visible = false)
	overlay.add_child(dim)
	var center: = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)
	_tower_info_body = VBoxContainer.new()
	_tower_info_body.add_theme_constant_override("separation", 4)
	panel.add_child(_tower_info_body)
	return overlay



func _show_tower_info(tower: TowerData) -> void :
	_clear(_tower_info_body)
	var s: TowerLevel = tower.levels[0]
	var header: = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	_tower_info_body.add_child(header)
	var portrait: = TextureRect.new()
	portrait.texture = tower.icon
	portrait.custom_minimum_size = Vector2(24, 24)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	header.add_child(portrait)
	var titles: = VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	header.add_child(titles)
	titles.add_child(_label(tower.display_name, Palette.GOLD, 10, false))
	var targets: String = "земля и воздух" if tower.hits_ground and tower.hits_air else (
		"воздух" if tower.hits_air else ("земля" if tower.hits_ground else "—"))
	if not tower.hits_air and tower.air_from_level >= 0:
		targets += " (воздух с ур. %d)" % (tower.air_from_level + 1)
	if not tower.hits_ground and tower.ground_from_level >= 0:
		targets += " (земля с ур. %d)" % (tower.ground_from_level + 1)
	titles.add_child(_label("%s · цели: %s" % [TowerData.CATEGORY_NAMES[tower.category()], targets], Palette.SLATE_5, 10, false))
	var stats: = GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 12)
	_tower_info_body.add_child(stats)
	var rows: Array = []
	if s.dps() > 0.0 and not tower.is_passive():
		rows.append(["Урон в секунду", "%.1f" % s.dps()])
	if s.haste > 0.0:
		rows.append(["Ускорение соседей", "+%d%%" % roundi(s.haste * 100.0)])
	if s.income > 0:
		rows.append(["Доход за волну", "$%d" % s.income])
	if s.burn_dps > 0.0:
		rows.append(["Горение", "%s/с" % String.num(s.burn_dps)])
	if s.slow_factor > 0.0 and not tower.is_trap():
		rows.append(["Липкость/замедление", "%d%%" % roundi(s.slow_factor * 100.0)])
	if tower.is_beam():
		rows.append(["Лампа (радиус)", str(roundi(s.splash_radius))])
		var fire: float = s.beam_fire_time if s.beam_fire_time > 0.0 else Tower.BEAM_FIRE_TIME
		var reload: float = s.beam_reload_time if s.beam_reload_time > 0.0 else Tower.BEAM_RELOAD_TIME
		rows.append(["Энергия заряда", ("%s сек." % String.num(fire)).replace(".0 ", " ").replace(".", ",").replace(",,", ".").replace("сек,", "сек.")])
		rows.append(["Перезарядка", ("%s сек." % String.num(reload)).replace(".", ",").replace("сек,", "сек.")])
	if tower.is_trap():
		rows.append(["Радиус", str(roundi(s.splash_radius))])
	elif not tower.is_income():
		rows.append(["Дальность", str(roundi(s.attack_range))])
	rows.append(["Цена", "$%d" % tower.build_cost()])
	for row: Array in rows:
		stats.add_child(_label(row[0], Palette.SLATE_5, 10, false))
		stats.add_child(_label(row[1], Palette.CREAM, 10, false))
	var desc: = _label(tower.description, Palette.SLATE_5, 10, false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(300, 0)
	_tower_info_body.add_child(desc)
	var status: String = ""
	if _progress != null and not _progress.is_tower_unlocked(tower):
		if not _progress.tower_level_passed(tower):
			status = "Откроется после победы на уровне %d, потом — %d жемчуга" % [
				GameProgress.campaign_number(tower.requires_level), tower.unlock_cost]
		else:
			status = "Открыть за %d жемчуга" % tower.unlock_cost
	if not status.is_empty():
		_tower_info_body.add_child(_label(status, Palette.ORANGE, 10, false))
	var close: = _button("Закрыть", "icon_back.png", func() -> void : _tower_info.visible = false)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tower_info_body.add_child(close)
	_tower_info.visible = true


func _current_loadout() -> Array[TowerData]:
	if _progress != null:
		return _progress.loadout()
	var fallback: Array[TowerData] = []
	for id in GameProgress.DEFAULT_LOADOUT:
		fallback.append(GameProgress.find_tower(id))
	return fallback



func _fill_loadout_slots(box: HBoxContainer, loadout: Array[TowerData], numbered: bool) -> void :
	_clear(box)
	for i in range(GameProgress.LOADOUT_SIZE):
		var slot: = PanelContainer.new()
		slot.theme_type_variation = &"InsetPanel"
		slot.custom_minimum_size = Vector2(26, 26)
		if i < loadout.size():
			var rect: = TextureRect.new()
			rect.texture = loadout[i].icon
			rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			slot.add_child(rect)
			slot.tooltip_text = "[%d] %s" % [i + 1, loadout[i].display_name] if numbered else loadout[i].display_name
		box.add_child(slot)




func _tower_card(tower: TowerData, loadout: Array[TowerData]) -> Control:
	var unlocked: bool = _progress == null or _progress.is_tower_unlocked(tower)
	var chosen: bool = loadout.has(tower)
	var card: = PanelContainer.new()
	card.theme_type_variation = &"InsetPanel" if not chosen else &""
	card.custom_minimum_size = Vector2(98, 0)
	card.gui_input.connect( func(event: InputEvent) -> void :
		var click: = event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play(&"ui_click")
			_show_tower_info(tower))
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = tower.display_name
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var portrait: = TextureRect.new()
	portrait.texture = tower.icon

	portrait.custom_minimum_size = Vector2(48, 48)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		portrait.modulate = Color(0.45, 0.45, 0.55)
	column.add_child(portrait)
	var name_label: = _label(tower.display_name, Palette.GOLD if unlocked else Palette.SLATE_4, 10, true)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.clip_text = true
	column.add_child(name_label)
	var action: = Button.new()
	action.focus_mode = Control.FOCUS_NONE
	action.custom_minimum_size = Vector2(0, 20)
	if not unlocked:

		action.text = str(tower.unlock_cost)
		action.icon = _tex("icon_pearl.png")
		var level_locked: bool = _progress != null and not _progress.tower_level_passed(tower)
		action.tooltip_text = "Открыть за %d жемчуга" % tower.unlock_cost
		if level_locked:
			var required: LevelData = GameProgress.find_level(tower.requires_level)
			action.tooltip_text = "Сначала пройдите уровень %d «%s»" % [GameProgress.campaign_number(tower.requires_level), 
				required.display_name if required else "?"]
		action.disabled = _progress == null or not _progress.can_unlock(tower)
		action.pressed.connect( func() -> void :
			if _progress != null and _progress.unlock_tower(tower):
				Sfx.play(&"upgrade")
				_tower_detail.text = "Открыта башня «%s»." % tower.display_name
				_refresh_towers())
	else:

		action.text = "%d" % tower.build_cost()
		action.icon = _tex("icon_coin.png")
		action.toggle_mode = true
		action.button_pressed = chosen
		action.disabled = not chosen and loadout.size() >= GameProgress.LOADOUT_SIZE
		action.tooltip_text = "В наборе — нажмите, чтобы убрать" if chosen else "Взять в набор"
		action.pressed.connect( func() -> void :
			Sfx.play(&"ui_click")
			if _progress != null and not _progress.toggle_loadout(tower):
				Sfx.play(&"ui_error")
			_refresh_towers())
	column.add_child(action)
	return card

static func _clear(node: Node) -> void :
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _build_settings_panel() -> Control:
	var center: = _centered()
	var panel: = PanelContainer.new()
	center.add_child(panel)
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size = Vector2(240, 0)
	panel.add_child(column)
	column.add_child(_label("Настройки", Palette.GOLD, 20, true))
	var music: = _slider_row(column, "icon_music.png", "Музыка", _progress.music_volume if _progress else 0.8)
	music.value_changed.connect( func(v: float) -> void :
		if _progress: _progress.set_music_volume(v))
	var sfx: = _slider_row(column, "icon_sfx.png", "Звуки", _progress.sfx_volume if _progress else 0.9)
	sfx.value_changed.connect( func(v: float) -> void :
		if _progress: _progress.set_sfx_volume(v)
		Sfx.play(&"coin"))
	var shake_row: = HBoxContainer.new()
	shake_row.add_theme_constant_override("separation", 6)
	shake_row.add_child(_icon("icon_shake.png"))
	var shake: = CheckButton.new()
	shake.text = "Тряска экрана"
	shake.focus_mode = Control.FOCUS_NONE
	shake.button_pressed = _progress.shake_enabled if _progress else true
	shake.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake.toggled.connect( func(on: bool) -> void :
		if _progress: _progress.set_shake_enabled(on)
		Sfx.play(&"ui_click"))
	shake_row.add_child(shake)
	column.add_child(shake_row)
	var screen_row: = HBoxContainer.new()
	screen_row.add_theme_constant_override("separation", 6)

	var gap: = Control.new()
	gap.custom_minimum_size = _icon("icon_shake.png").get_combined_minimum_size()
	screen_row.add_child(gap)
	var screen: = CheckButton.new()
	screen.name = "Fullscreen"
	screen.text = "Полный экран (F11)"
	screen.focus_mode = Control.FOCUS_NONE
	screen.button_pressed = _progress.fullscreen if _progress else false
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.toggled.connect( func(on: bool) -> void :
		if _progress: _progress.set_fullscreen(on)
		Sfx.play(&"ui_click"))
	screen_row.add_child(screen)
	column.add_child(screen_row)
	if _progress != null:

		_progress.settings_changed.connect( func() -> void : screen.set_pressed_no_signal(_progress.fullscreen))
	var nick: = _button("Сменить ник", "icon_settings.png", func() -> void :
		_nick_first_run = false
		_nick_from_settings = true
		_open_nick())
	nick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(nick)
	var back: = _button("Назад", "icon_back.png", func() -> void : _show(_main_panel))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
	return center


func _open_maps() -> void :
	_maps_event = false
	_maps_panel.find_child("EventButton", true, false).visible = true
	if _location < 0:
		_location = _current_location()
	var cards: = _maps_panel.find_child("Cards", true, false) as HBoxContainer
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for level in GameProgress.location_levels(_location):
		cards.add_child(_map_card(level))
	var info: Dictionary = GameProgress.LOCATIONS[_location]
	var unlocked: bool = _progress == null or _progress.is_location_unlocked(_location)
	(_maps_panel.find_child("LocationTitle", true, false) as Label).text = info.name
	(_maps_panel.find_child("LocationInfo", true, false) as Label).text = info.description if unlocked\
	else "Откроется после финала предыдущей локации"
	var next_location: int = posmod(_location + 1, GameProgress.LOCATIONS.size())
	var next: = _maps_panel.find_child("NextLocation", true, false) as Button
	next.text = "Следующий"
	next.tooltip_text = "%s [→]" % GameProgress.LOCATIONS[next_location].name
	_refresh_maps_loadout()
	_show(_maps_panel)


var _maps_event: bool = false


func _open_event_maps() -> void :
	Sfx.play(&"ui_click")
	_maps_event = true
	_maps_panel.find_child("EventButton", true, false).visible = false
	var cards: = _maps_panel.find_child("Cards", true, false) as HBoxContainer
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for level in GameProgress.EVENT_LEVELS:
		cards.add_child(_map_card(level))
	(_maps_panel.find_child("LocationTitle", true, false) as Label).text = "Ивент"
	(_maps_panel.find_child("LocationInfo", true, false) as Label).text = "Особые карты: открыты сразу, играются и в одиночку, и по сети"
	var next: = _maps_panel.find_child("NextLocation", true, false) as Button
	next.text = "Кампания"
	next.tooltip_text = GameProgress.LOCATIONS[_location].name if _location >= 0 else ""
	_refresh_maps_loadout()
	_show(_maps_panel)


func _refresh_maps_loadout() -> void :
	var loadout: Array[TowerData] = _current_loadout()
	var maps_label: = _maps_panel.find_child("MapsAirWarning", true, false) as Label
	maps_label.text = GameProgress.EMPTY_LOADOUT_TEXT if loadout.is_empty() else "В наборе нет защиты от воздуха — Скатов будет нечем сбить"
	maps_label.visible = not loadout.any(
		func(tower: TowerData) -> bool: return tower.can_ever_hit_air())



func _fill_set_buttons(box: HBoxContainer, on_change: Callable) -> void :
	_clear(box)
	var active: int = _progress.active_set() if _progress else 0
	for i in range(GameProgress.LOADOUT_SETS):
		var button: = Button.new()
		button.text = str(i + 1)
		button.toggle_mode = true
		button.button_pressed = i == active
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(20, 22)
		button.tooltip_text = "Набор %d" % (i + 1)
		button.pressed.connect( func() -> void :
			Sfx.play(&"ui_click")
			if _progress != null:
				_progress.set_active_set(i)
			on_change.call())
		box.add_child(button)



func _current_location() -> int:
	if _progress == null:
		return 0
	var result: int = 0
	for i in range(GameProgress.LOCATIONS.size()):
		if _progress.is_location_unlocked(i):
			result = i
	return result


func _switch_location(step: int) -> void :
	if _maps_event:
		Sfx.play(&"ui_click")
		_open_maps()
		return
	var target: int = posmod(_location + step, GameProgress.LOCATIONS.size())
	if target != _location:
		_location = target
		Sfx.play(&"ui_click")
		_open_maps()


func _small_button(text: String, on_pressed: Callable) -> Button:
	var button: = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(24, 20)
	button.pressed.connect(on_pressed)
	return button


func _map_card(level: LevelData) -> Control:
	var unlocked: bool = _progress == null or _progress.is_unlocked(level)
	var number: int = GameProgress.EVENT_LEVELS.find(level) + 1 if GameProgress.is_event(level) else GameProgress.LEVELS.find(level) + 1
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.tooltip_text = level.description
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	column.add_child(_label("%d. %s" % [number, level.display_name], Palette.GOLD if unlocked else Palette.SLATE_4, 10, false))
	var difficulty_colors: Array[Color] = [Palette.GREEN_4, Palette.GOLD, Palette.ORANGE]
	var info: = "%s · входов %d" % [level.difficulty_name(), level.paths.size()]
	column.add_child(_label(info, difficulty_colors[level.difficulty] if unlocked else Palette.SLATE_4, 10, false))
	var preview_box: = PanelContainer.new()
	preview_box.theme_type_variation = &"InsetPanel"
	var preview: = TextureRect.new()
	preview.texture = MapPreview.build(level, 2)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	if not unlocked:
		preview.modulate = Color(0.45, 0.45, 0.55)
	preview_box.add_child(preview)
	column.add_child(preview_box)

	var reward: TowerData = GameProgress.find_tower(level.reward_tower) if not level.reward_tower.is_empty() else null
	if reward != null and (_progress == null or _progress.stars(level) == 0):
		var reward_row: = HBoxContainer.new()
		reward_row.add_theme_constant_override("separation", 2)
		var icon: = TextureRect.new()
		icon.texture = reward.icon
		icon.custom_minimum_size = Vector2(16, 16)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		reward_row.add_child(icon)
		reward_row.add_child(_label("Награда: " + reward.display_name, Palette.GREEN_4, 10, false))
		reward_row.tooltip_text = "Первая победа открывает башню «%s» бесплатно" % reward.display_name
		column.add_child(reward_row)
	var stars_row: = HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 2)
	var earned: int = _progress.stars(level) if _progress else 0
	for i in range(3):
		stars_row.add_child(_icon("icon_star.png" if i < earned else "icon_star_empty.png"))
	column.add_child(stars_row)
	if unlocked:
		var play: = _button("Играть", "icon_play.png", func() -> void : _start(level))
		play.custom_minimum_size = Vector2(0, 20)
		column.add_child(play)
		if _progress != null and _progress.stars(level) > 0:
			var best: int = _progress.endless_best(level)
			var endless: = _button("∞" + (" рекорд %d" % best if best > 0 else " Бесконечно"), "", 
				func() -> void : _progress.start_endless(level))
			endless.custom_minimum_size = Vector2(0, 18)
			endless.tooltip_text = "Бесконечный режим: волны без конца, после 20-й — всё сильнее. Рекорд: %d" % best
			column.add_child(endless)
	else:
		var required: LevelData = _progress.find_level(level.requires) if _progress else null
		var lock: = _label("Пройдите «%s»" % (required.display_name if required else "?"), Palette.SLATE_4, 10, true)
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock.custom_minimum_size = Vector2(CARD_WIDTH - 14, 0)
		column.add_child(lock)
	return panel


func _start(level: LevelData) -> void :
	if _progress != null:
		_progress.start_level(level)


func _show(panel: Control) -> void :
	if embedded and panel == _main_panel:
		_hide_all()
		closed.emit()
		return
	if panel != _net_panel and _net != null:
		_net.stop_discovery()
	for p: Control in [_main_panel, _maps_panel, _settings_panel, _towers_panel, _net_panel, _lab_panel, _nick_panel, 
			_journal_panel]:
		p.visible = p == panel
	if _tower_info != null:
		_tower_info.visible = false
	if panel == _main_panel and _stars_label != null:
		var total: int = _progress.total_stars() if _progress else 0
		var pearls: int = _progress.pearls if _progress else 0
		_stars_label.text = "Звёзды: %d из %d · Жемчуг: %d" % [total, GameProgress.LEVELS.size() * 3, pearls]




func _centered() -> CenterContainer:
	var center: = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(center)
	return center


func _button(text: String, icon_file: String, on_pressed: Callable) -> Button:
	var button: = Button.new()
	button.text = text
	button.icon = _tex(icon_file)
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(132, 22)
	button.pressed.connect( func() -> void : Sfx.play(&"ui_click"))
	button.pressed.connect(on_pressed)
	return button


func _label(text: String, color: Color, font_size: int, centered: bool) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	if font_size != 10:
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_outline_color", Palette.INK)
		label.add_theme_constant_override("outline_size", 4)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _icon(file: String) -> TextureRect:
	return UiKit.icon(file)


func _slider_row(parent: Control, icon_file: String, title: String, value: float) -> HSlider:
	return UiKit.slider_row(parent, icon_file, title, value)


static func _spacer(height: float) -> Control:
	var spacer: = Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


static func _tex(file: String) -> Texture2D:
	var path: String = UI + file
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
