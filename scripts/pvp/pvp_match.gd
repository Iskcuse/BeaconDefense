class_name PvpMatch
extends Node








signal finished(winner_index: int)

enum Mode{LOCAL_BOT, NET_HOST, NET_GUEST}

const LEVEL_SCENE: = "res://scenes/levels/level.tscn"
const MINIMAP_SIZE: = Vector2(192, 108)

const BOT_PEER: int = 2


var level_data: LevelData

var bot_both: bool = false
var bot_send_shares: Array[float] = [0.0, 0.25]

var headless: bool = false

var mode: Mode = Mode.LOCAL_BOT
var net: NetSession
var boards: Array[Level] = []

var my_index: int = 0
var bots: Array = [null, null]
var winner_index: int = -2

var _timer: float = 0.0
var _minimap: TextureRect
var _minimap_label: Label
var _minimap_panel: PanelContainer

var _minimap_body: Array[Control] = []
var _minimap_toggle: Button

static var minimap_collapsed: bool = false

var viewing_opponent: bool = false
var _opponent_view: Control
var _opponent_label: Label


func _ready() -> void :
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	if level_data == null:
		level_data = progress.selected_level if progress != null and progress.selected_level != null else GameProgress.LEVELS[0]
	net = get_parent().get_node_or_null(^"Net") as NetSession if get_parent() != null else null
	if net != null and net.is_active() and net.in_match:
		mode = Mode.NET_HOST if net.is_host() else Mode.NET_GUEST
	else:
		net = null
		mode = Mode.LOCAL_BOT
	my_index = 1 if mode == Mode.NET_GUEST else 0
	for i in range(2):
		_make_board(i)
	var camera: = boards[my_index].get_node_or_null(^"Camera2D") as ShakeCamera
	if camera != null:
		ShakeCamera.set_shake_target(camera)
	if is_authority():
		_timer = PvpRules.FIRST_WAVE_DELAY
		for i in range(2):
			boards[i].send_requested.connect(_on_send.bind(i))
			boards[i].session.state_changed.connect(_on_board_state.bind(i))
	if net != null:
		net.disconnected.connect(_on_disconnected)
	for i in range(2):
		if bots[i] != null:
			(bots[i] as AutoBot).attach(boards[i])
	if not headless:
		_build_minimap()



func is_authority() -> bool:
	return mode != Mode.NET_GUEST


func my_board() -> Level:
	return boards[my_index]


func opponent_board() -> Level:
	return boards[1 - my_index]


func _owner_of(index: int) -> int:
	if index == 0:
		return 1
	match mode:
		Mode.NET_HOST:
			return net.partner_id()
		Mode.NET_GUEST:
			return net.local_id()
	return BOT_PEER


func _make_board(index: int) -> void :
	var is_main: bool = index == my_index and not headless
	var view: Node
	if is_main:
		view = Node.new()
	else:
		var sub: = SubViewport.new()
		sub.size = Vector2i(640, 360)
		sub.set_meta(&"quiet", true)
		sub.render_target_update_mode = SubViewport.UPDATE_DISABLED if headless else SubViewport.UPDATE_ALWAYS
		sub.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		sub.gui_disable_input = true
		view = sub
	view.name = "View%d" % (index + 1)
	add_child(view)
	var level: = (load(LEVEL_SCENE) as PackedScene).instantiate() as Level
	level.name = "Board%d" % (index + 1)
	level.level_data = level_data
	level.game_over_delay = 0.0 if headless else 1.2
	var role: Level.NetRole = Level.NetRole.OFFLINE
	if mode == Mode.NET_HOST:
		role = Level.NetRole.HOST
	elif mode == Mode.NET_GUEST:
		role = Level.NetRole.CLIENT
	level.configure_pvp(self, _owner_of(index), role, net)
	var is_bot: bool = mode == Mode.LOCAL_BOT and (index == 1 or bot_both)
	if is_bot or (index != my_index and mode != Mode.NET_GUEST):

		var standard: Array[TowerData] = []
		for id in GameProgress.DEFAULT_LOADOUT:
			standard.append(GameProgress.find_tower(id))
		level.loadout_override = standard
	view.add_child(level)
	if not is_main:
		(level.get_node(^"HUD") as CanvasLayer).visible = false
	if is_bot:
		var bot: = AutoBot.new()
		bot.send_share = bot_send_shares[index]
		bots[index] = bot
	boards.append(level)




func _physics_process(delta: float) -> void :
	for bot in bots:
		if bot != null:
			(bot as AutoBot).step()
	if not is_authority() or winner_index != -2:
		return
	var spawning: bool = boards.any( func(b: Level) -> bool: return b.waves.is_spawning())
	var waves: WaveManager = boards[0].waves
	if waves.current_index + 1 >= waves.total_waves():
		_check_final()
		for board in boards:
			board.waves.set_countdown(-1.0)
		return
	if not spawning:
		_timer -= delta
	for board in boards:
		board.waves.set_countdown(maxf(_timer, 0.0) if not spawning else -1.0)
	if _timer <= 0.0 and not spawning:
		_start_wave()


func _start_wave() -> void :
	for board in boards:
		board.waves.advance()
		board.economy.earn(board.pvp_income)
		board.pvp_outgoing = 0
		board.pvp_changed.emit()
	_timer = PvpRules.WAVE_BREAK



func countdown() -> float:
	return boards[my_index].waves.get_countdown()


func _on_send(_board: Level, option: Dictionary, from_index: int) -> void :
	var target: Level = boards[1 - from_index]
	target.waves.queue_extra(option.enemy as EnemyData)
	target.pvp_changed.emit()





func _check_final() -> void :
	for board in boards:
		if board.waves.is_spawning() or board.registry.has_enemies():
			return
	var lives_a: int = boards[0].session.lives
	var lives_b: int = boards[1].session.lives
	_finish(0 if lives_a > lives_b else (1 if lives_b > lives_a else -1))


func _on_board_state(state: GameSession.State, index: int) -> void :
	if winner_index == -2 and state == GameSession.State.LOST:
		_finish(1 - index)


func _finish(winner: int) -> void :
	if winner_index != -2:
		return
	winner_index = winner
	for i in range(2):
		if winner == -1 or i == winner:
			boards[i].session.declare_victory()
		else:
			boards[i].session.declare_defeat()
	finished.emit(winner)



func result_for(board: Level) -> String:
	if winner_index == -2:

		if board.session.state == GameSession.State.PLAYING:
			return ""
		if board.session.state == GameSession.State.WON:
			return "draw" if opponent_of(board).session.state == GameSession.State.WON else "win"
		return "lose"
	if winner_index == -1:
		return "draw"
	return "win" if boards[winner_index] == board else "lose"


func opponent_of(board: Level) -> Level:
	return boards[1] if board == boards[0] else boards[0]


func opponent_name() -> String:
	if mode == Mode.LOCAL_BOT:
		return "Бот"
	return net.name_of(net.partner_id())


func rematch() -> void :
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	match mode:
		Mode.NET_HOST:
			if net.has_partner():
				net.start_match(level_data, NetSession.MODE_PVP)
			else:

				net.leave()
				if progress != null:
					progress.start_pvp(level_data)
		Mode.LOCAL_BOT:
			if progress != null:
				progress.start_pvp(level_data)


func _on_disconnected(reason: String) -> void :
	my_board().net_notice.emit(reason)
	if mode == Mode.NET_HOST:

		_finish(0)
	elif mode == Mode.NET_GUEST:
		await get_tree().create_timer(2.0, true, false, true).timeout
		if is_inside_tree():
			my_board().go_to_menu()




func _build_minimap() -> void :
	var layer: = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var panel: = PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = - MINIMAP_SIZE.x - 10.0
	panel.offset_right = -4.0
	panel.offset_top = 30.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	_minimap_panel = panel
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var header: = HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	_minimap_label = Label.new()
	_minimap_label.add_theme_color_override("font_color", Palette.ORANGE)
	_minimap_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_minimap_label.clip_text = true
	header.add_child(_minimap_label)
	_minimap_toggle = Button.new()
	_minimap_toggle.focus_mode = Control.FOCUS_NONE
	_minimap_toggle.custom_minimum_size = Vector2(16, 14)
	_minimap_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_minimap_toggle.pressed.connect( func() -> void :
		Sfx.play(&"ui_click")
		_set_minimap_collapsed( not minimap_collapsed))
	header.add_child(_minimap_toggle)
	_minimap = TextureRect.new()
	_minimap.texture = (get_node(NodePath("View%d" % (2 - my_index))) as SubViewport).get_texture()
	_minimap.custom_minimum_size = MINIMAP_SIZE
	_minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_minimap)
	_minimap_body.append(_minimap)
	var look: = Button.new()
	look.text = "Карта соперника →"
	look.focus_mode = Control.FOCUS_NONE
	look.custom_minimum_size = Vector2(0, 16)
	look.tooltip_text = "Смотреть карту соперника на весь экран [→]"
	look.pressed.connect( func() -> void : set_viewing_opponent(true))
	column.add_child(look)
	_minimap_body.append(look)
	_set_minimap_collapsed(minimap_collapsed)
	_build_opponent_view()



func _set_minimap_collapsed(value: bool) -> void :
	minimap_collapsed = value
	for control in _minimap_body:
		control.visible = not value
	if _minimap_toggle != null:
		_minimap_toggle.icon = _arrow_icon( not value)
		_minimap_toggle.tooltip_text = "Показать карту соперника" if value else "Свернуть карту соперника"
	if _minimap_panel != null:
		_minimap_panel.custom_minimum_size = Vector2(MINIMAP_SIZE.x + 6.0, 0) if value else Vector2.ZERO
		_minimap_panel.reset_size()



static func _arrow_icon(up: bool) -> Texture2D:
	var image: = Image.create(7, 4, false, Image.FORMAT_RGBA8)
	for row in range(4):
		var y: int = 3 - row if up else row
		for x in range(row, 7 - row):
			image.set_pixel(x, y, Palette.WHITE)
	return ImageTexture.create_from_image(image)




func _build_opponent_view() -> void :
	var layer: = CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_opponent_view = Control.new()
	_opponent_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_opponent_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_opponent_view.visible = false
	layer.add_child(_opponent_view)
	var full: = TextureRect.new()
	full.texture = _minimap.texture
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	full.stretch_mode = TextureRect.STRETCH_SCALE
	full.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opponent_view.add_child(full)
	var bar: = PanelContainer.new()
	bar.anchor_right = 1.0
	bar.offset_left = 4.0
	bar.offset_right = -4.0
	bar.offset_top = 3.0
	_opponent_view.add_child(bar)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var back: = Button.new()
	back.text = "← Моя карта"
	back.focus_mode = Control.FOCUS_NONE
	back.tooltip_text = "Вернуться к своей карте [←]"
	back.pressed.connect( func() -> void : set_viewing_opponent(false))
	row.add_child(back)
	_opponent_label = Label.new()
	_opponent_label.add_theme_color_override("font_color", Palette.ORANGE)
	_opponent_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_opponent_label)


func set_viewing_opponent(value: bool) -> void :
	if headless or _opponent_view == null or viewing_opponent == value:
		return
	viewing_opponent = value
	_opponent_view.visible = value
	_minimap_panel.visible = not value
	var me: Level = my_board()
	me.placement.cancel_build()
	me.cancel_beam_aim()
	me.set_process_unhandled_input( not value)
	Sfx.play(&"ui_click")


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("view_opponent"):
		set_viewing_opponent(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("view_self"):
		set_viewing_opponent(false)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void :
	if _minimap_label == null:
		return
	var other: Level = opponent_board()
	_minimap_label.text = "%s · жизни %d · волна %d" % [opponent_name(), other.session.lives, other.waves.current_index + 1]
	if viewing_opponent:
		var me: Level = my_board()
		_opponent_label.text = "%s: жизни %d, башен %d · вы: жизни %d, $%d" % [opponent_name(), other.session.lives, 
			other.towers_root.get_child_count(), me.session.lives, me.economy.money]
	_place_minimap()



func _place_minimap() -> void :
	var tower: Tower = my_board().selected_tower
	var left: bool = false
	if tower != null and is_instance_valid(tower):
		var width: float = _minimap_panel.get_viewport_rect().size.x
		left = tower.get_global_transform_with_canvas().origin.x <= width * 0.5
	var target: float = 0.0 if left else 1.0
	if not is_equal_approx(_minimap_panel.anchor_left, target):
		_minimap_panel.anchor_left = target
		_minimap_panel.anchor_right = target
		_minimap_panel.offset_left = 4.0 if left else - MINIMAP_SIZE.x - 10.0
		_minimap_panel.offset_right = MINIMAP_SIZE.x + 10.0 if left else -4.0
