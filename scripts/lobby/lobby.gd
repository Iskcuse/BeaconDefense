class_name Lobby
extends Node2D





const LAYOUT: MapLayout = preload("res://data/maps/lobby_map.tres")
const MENU_SCENE: PackedScene = preload("res://scenes/menu/main_menu.tscn")

var builder: LobbyBuilder
var player: LobbyPlayer
var ui: LobbyUI
var menu: MainMenu
var presence: LobbyPresence
var pads: Dictionary = {}

var remotes: Dictionary = {}
var _props: Node2D
var _current_pad: ModePad
var _progress: GameProgress


func _ready() -> void :
	_progress = get_node_or_null(^"/root/Progress") as GameProgress
	builder = LobbyBuilder.new()
	builder.z_index = -10
	add_child(builder)
	var world: = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_props = Node2D.new()
	_props.y_sort_enabled = true
	world.add_child(_props)
	var effects: = Node2D.new()
	effects.z_index = 5
	add_child(effects)
	builder.props_root = _props
	builder.build(LAYOUT)

	for mode: StringName in builder.pad_positions:
		var pad: = ModePad.create(mode, builder.pad_positions[mode])
		pad.player_entered.connect(_on_pad_entered)
		pad.player_exited.connect(_on_pad_exited)
		add_child(pad)
		pads[mode] = pad

	player = LobbyPlayer.new()
	player.position = builder.spawn_position
	if _progress != null and not _progress.return_pad.is_empty() and builder.pad_positions.has(_progress.return_pad):

		player.position = builder.pad_positions[_progress.return_pad] + Vector2(0, 14)
	if _progress != null:
		_progress.return_pad = &""
	player.ice_checker = builder.is_ice_at
	player.set_effects_root(effects)
	_props.add_child(player)
	_add_camera()

	var layer: = CanvasLayer.new()
	add_child(layer)
	ui = LobbyUI.new()
	layer.add_child(ui)
	ui.setup(_progress)
	ui.modal_changed.connect( func(_open: bool) -> void : _update_controls())
	ui.screen_requested.connect(open_screen)

	menu = MENU_SCENE.instantiate() as MainMenu
	menu.embedded = true
	menu.opened.connect(_update_controls)
	menu.closed.connect(_on_menu_closed)
	menu.nickname_set.connect( func(nickname: String) -> void :
		if presence != null: presence.player_name = NetSession.display_name(nickname))
	add_child(menu)

	_start_presence()

	if _progress != null and _progress.nickname.is_empty():
		open_screen(&"nick")
	Sfx.play_music()
	_update_controls()


func _process(_delta: float) -> void :
	if presence == null:
		return
	presence.update_local(player.global_position, player.facing, player.is_moving)
	for id: String in presence.players:
		var state: Dictionary = presence.players[id]
		var keeper: RemoteKeeper = remotes.get(id)
		if keeper != null:
			keeper.apply_state(state.pos, state.dir, state.moving)



func open_screen(screen: StringName) -> void :
	ui.close_modal()
	menu.open_screen(screen)
	_update_controls()


func _on_menu_closed() -> void :
	ui.refresh()
	ui.update_music_button()
	_update_controls()



func _update_controls() -> void :
	var menu_open: bool = menu != null and menu.is_open()
	var busy: bool = ui.is_modal_open() or menu_open
	player.controls_enabled = not busy

	ui.set_chrome_visible( not busy)
	ui.show_prompt(_current_pad.mode if _current_pad != null else &"", busy)


func _add_camera() -> void :
	var camera: = Camera2D.new()
	var size: Vector2 = builder.get_size_px()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	player.add_child(camera)
	var snow: = Snowfall.new()
	snow.position = Vector2(0, -200)
	camera.add_child(snow)




func _start_presence() -> void :
	presence = LobbyPresence.new()
	presence.player_name = NetSession.display_name(_progress.nickname if _progress != null else "")
	presence.player_joined.connect(_on_player_joined)
	presence.player_left.connect(_on_player_left)
	add_child(presence)


func _on_player_joined(id: String, player_name: String) -> void :
	var state: Dictionary = presence.players[id]
	var keeper: = RemoteKeeper.create(player_name, state.pos)
	_props.add_child(keeper)
	remotes[id] = keeper


func _on_player_left(id: String) -> void :
	var keeper: RemoteKeeper = remotes.get(id)
	if keeper != null:
		keeper.queue_free()
	remotes.erase(id)




func _on_pad_entered(pad: ModePad) -> void :
	_current_pad = pad
	_update_controls()
	Sfx.play(&"ui_click")


func _on_pad_exited(pad: ModePad) -> void :
	if _current_pad == pad:
		_current_pad = null
		_update_controls()
