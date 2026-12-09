class_name Level
extends Node2D



signal selection_changed(tower: Tower)

signal tower_built(tower: Tower)
signal tower_upgraded(tower: Tower)
signal tower_sold(tower: Tower)
signal tower_retargeted(tower: Tower)

signal partner_money_changed(money: int)

signal net_notice(text: String)

signal send_requested(board: Level, option: Dictionary)

signal pvp_changed

signal early_called(bonus: int)

signal beam_fired(from: Vector2, to: Vector2)

signal lightning_flashed



enum NetRole{OFFLINE, HOST, CLIENT}


@export var level_data: LevelData

@export var money_override: int = -1


@export var loadout_override: Array[TowerData] = []

@export_range(0.0, 1.0, 0.05) var sell_ratio: float = 0.7


@export var coop_money_bonus: float = 1.2
@export var tower_scene: PackedScene

@export var game_over_delay: float = 0.6

const SPEED_STEPS: Array[float] = [1.0, 2.0, 3.0]
const COOP_PLAYERS: int = 2

## Кооператив: общий бонус к деньгам команды (1.0 = как в одиночку) по числу игроков.
const COOP_MONEY_BONUS: Dictionary = {2: 1.3, 3: 1.4, 4: 1.5}
## Кооператив: сколько башен может поставить КАЖДЫЙ игрок, по числу игроков.
const COOP_TOWER_LIMIT: Dictionary = {2: 30, 3: 25, 4: 20}

const BEAM_DAMAGE: float = 32.5
const BEAM_COOLDOWN: float = 120.0
const BEAM_REVEAL: float = 6.0
const BEAM_WIDTH: float = 24.0

const FOG_RANGE_FACTOR: float = 0.9
const FOG_LIGHT_FACTOR: float = 0.75
const STORM_BURN_FACTOR: float = 0.5
const STORM_REVEAL: float = 1.0

const BEAM_LAMP: = Vector2(0, -50)
const DEFAULT_LEVEL: LevelData = preload("res://data/levels/level_01.tres")

@onready var map: MapBuilder = $Ground
@onready var paths_root: Node2D = $Paths
@onready var registry: EnemyRegistry = $World / Enemies
@onready var towers_root: Node2D = $World / Towers
@onready var effects: Node2D = $Effects
@onready var economy: Economy = $Economy
@onready var session: GameSession = $GameSession
@onready var waves: WaveManager = $WaveManager
@onready var placement: PlacementController = $Placement
@onready var hud: Hud = $HUD


var wave_set: WaveSet
var loadout: Array[TowerData] = []
var starting_money: int = 0
var base_lives: int = 0
var paths: Array[EnemyPath] = []

var selected_tower: Tower = null
var _speed_index: int = 0

var net_role: NetRole = NetRole.OFFLINE
var net: NetSession
var net_sync: NetSync

var partner_ghost: PartnerGhost

var _ghosts: Dictionary = {}

var local_peer: int = 1

var wallets: Dictionary = {}
var partner_money: int = 0

var beam_cooldown_left: float = 0.0

var aiming_beam: bool = false
var _beam_aim: Node2D

var weather: WaveData.Weather = WaveData.Weather.CLEAR
var _strike_left: float = 0.0
var _weather_layer: WeatherLayer

var _coop_carry: float = 0.0
var _next_tower_id: int = 1
var _net_paused: bool = false

var cutscene: bool = false


var pvp: bool = false
var board_owner: int = 1
var pvp_match: Node

var pvp_income: int = 0

var pvp_outgoing: int = 0
var pvp_incoming: int = 0



@export var signs_override: Array[StringName] = []
var signs: Array[StringName] = []

var beam_cooldown: float = BEAM_COOLDOWN

var match_stats: Dictionary = {"built": {}, "peak_towers": 0, "leaked": {}}
var _hint_check_left: float = 0.0

const CLINK_GAP: float = 0.1
var _clink_left: float = 0.0

signal shell_clinked(enemy: Enemy)

signal tower_frozen(tower: Tower, seconds: float)

const RIME_RADIUS: float = 60.0
const RIME_FREEZE: float = 2.0

const STONE_RANGE: float = 96.0
const STONE_STUN: float = 1.5
const STONE_SELF_STOP: float = 1.0

signal tower_stoned(tower: Tower, seconds: float)


func _ready() -> void :
	Engine.time_scale = 1.0
	_detect_net()
	_apply_level_data()
	_apply_signs()
	economy.setup(starting_money)
	wallets[local_peer] = economy
	if net_role == NetRole.HOST and not pvp:
		for peer_id in net.other_ids():
			_setup_partner_wallet(peer_id)
	waves.external_timer = pvp
	session.setup(base_lives)
	registry.setup(paths)
	waves.setup(wave_set, registry)
	map.theme = level_data.theme
	map.build(level_data.layout, paths)
	placement.setup(economy, paths, towers_root, registry, effects, map, tower_scene)
	placement.local_owner = local_peer
	_setup_lights()
	_weather_layer = WeatherLayer.new()
	_weather_layer.name = "Weather"
	_weather_layer.area = map.get_size_px()

	_weather_layer.z_index = placement.z_index - 2
	add_child(_weather_layer)
	_beam_aim = Node2D.new()
	_beam_aim.name = "BeamAim"
	_beam_aim.z_index = placement.z_index
	_beam_aim.draw.connect(_draw_beam_aim)
	add_child(_beam_aim)

	registry.enemy_killed.connect(_on_enemy_killed)
	registry.enemy_spawned.connect(_on_enemy_spawned)
	registry.enemy_leaked.connect(_on_enemy_leaked)
	registry.enemy_cracked.connect(_on_enemy_cracked)
	registry.enemy_deflected.connect(_on_enemy_deflected)
	registry.enemy_ability.connect(_on_enemy_ability)
	waves.wave_cleared.connect(_on_wave_cleared)
	if not pvp:
		waves.all_waves_cleared.connect(session.declare_victory)
	session.state_changed.connect(_on_session_state_changed)
	waves.wave_started.connect(_on_wave_started)
	placement.tower_placed.connect(_on_tower_placed)

	if net_role != NetRole.OFFLINE:
		registry.puppet = net_role == NetRole.CLIENT
		if net_role == NetRole.CLIENT:
			waves.set_physics_process(false)
		net_sync = NetSync.new()
		net_sync.name = "NetSync"
		add_child(net_sync)
		net_sync.setup(self)
		if not pvp:
			net.disconnected.connect(_on_net_disconnected)
			_setup_partner_ghost()
	var progress_node: = get_node_or_null(^"/root/Progress") as GameProgress
	endless = progress_node != null and progress_node.endless_run and not is_net() and not pvp
	waves.endless = endless
	hud.setup(self)
	_setup_ai_trial()
	Sfx.play_music()


func _apply_level_data() -> void :
	if level_data == null:
		var progress: = get_node_or_null(^"/root/Progress") as GameProgress
		level_data = progress.selected_level if progress != null and progress.selected_level != null else DEFAULT_LEVEL
	wave_set = level_data.wave_set
	loadout = _pick_loadout()
	starting_money = money_override if money_override >= 0 else level_data.starting_money
	if net_role != NetRole.OFFLINE and not pvp:

		starting_money = ceili(starting_money * coop_bonus() / float(coop_players()))
	base_lives = level_data.base_lives
	for i in range(level_data.paths.size()):
		var path: = EnemyPath.new()
		path.name = "Path%d" % i
		path.curve = level_data.build_curve(i)
		path.path_width = level_data.path_width
		paths_root.add_child(path)
		paths.append(path)



func configure_pvp(duel: Node, owner_peer: int, role: NetRole, session: NetSession) -> void :
	pvp = true
	pvp_match = duel
	board_owner = owner_peer
	local_peer = owner_peer
	net_role = role
	net = session


func _detect_net() -> void :
	if pvp:
		return
	if net == null and get_parent() != null:
		net = get_parent().get_node_or_null(^"Net") as NetSession
	if net == null or not net.is_active() or not net.in_match:
		net = null
		return
	net_role = NetRole.HOST if net.is_host() else NetRole.CLIENT
	local_peer = net.local_id()


func is_net() -> bool:
	return net_role != NetRole.OFFLINE



func coop_players() -> int:
	if net == null or pvp:
		return 1
	return clampi(net.player_count(), COOP_PLAYERS, NetSession.MAX_PLAYERS)


func coop_bonus() -> float:
	return float(COOP_MONEY_BONUS.get(coop_players(), coop_money_bonus))



func tower_limit() -> int:
	if not is_net() or pvp:
		return -1
	return int(COOP_TOWER_LIMIT.get(coop_players(), 30))


func towers_of(peer_id: int) -> int:
	var count: int = 0
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.owner_peer == peer_id and not tower.is_queued_for_deletion():
			count += 1
	return count


func at_tower_limit(peer_id: int) -> bool:
	var limit: int = tower_limit()
	return limit >= 0 and towers_of(peer_id) >= limit





func signs_allowed() -> bool:
	return not is_net() and not pvp


func has_sign(id: StringName) -> bool:
	return signs.has(id)


func _apply_signs() -> void :
	signs.clear()
	if not signs_allowed():
		return
	var progress: = _progress()
	var chosen: Array[StringName] = signs_override if not signs_override.is_empty() else (
		progress.equipped_signs() if progress != null else ([] as Array[StringName]))
	for id in chosen:
		if not Journal.find_sign(id).is_empty() and not signs.has(id) and signs.size() < Journal.SIGN_SLOTS:
			signs.append(id)
	if has_sign(&"stockpiler"):
		starting_money += Journal.STOCKPILER_MONEY
	if has_sign(&"keeper"):
		starting_money = maxi(starting_money + Journal.KEEPER_MONEY, 0)
		beam_cooldown *= Journal.KEEPER_BEAM
	if has_sign(&"lamplighter"):
		beam_cooldown += Journal.LAMPLIGHTER_BEAM
	if has_sign(&"trader"):
		sell_ratio = Journal.TRADER_SELL
		waves.early_bonus_mult *= 0.0
	if has_sign(&"signalman"):
		waves.early_bonus_mult *= Journal.SIGNALMAN_EARLY
		waves.auto_start_delay *= Journal.SIGNALMAN_DELAY



func trials_allowed() -> bool:
	return not is_net() and not pvp and not endless and ai_trial_enemy == null\
	and not Journal.trials_of(level_data.id).is_empty()



func kill_reward(enemy: Enemy) -> int:
	var reward: int = enemy.reward()
	if reward <= 0 or not has_sign(&"fisher"):
		return reward
	return ceili(reward * Journal.FISHER_AIR) if enemy.data.flying else floori(reward * Journal.FISHER_GROUND)


func _on_enemy_spawned(enemy: Enemy) -> void :
	var progress: = _progress()
	if progress != null and not pvp:
		progress.mark_enemy_seen(enemy.data.id)


func is_client() -> bool:
	return net_role == NetRole.CLIENT



func _may_command(peer_id: int) -> bool:
	return not pvp or peer_id == board_owner


func _setup_partner_wallet(peer_id: int) -> void :
	if peer_id == 0 or wallets.has(peer_id):
		return
	var wallet: = Economy.new()
	wallet.name = "Wallet%d" % peer_id
	add_child(wallet)
	wallet.setup(starting_money)
	wallets[peer_id] = wallet
	wallet.money_changed.connect( func(money: int) -> void :
		partner_money = money
		partner_money_changed.emit(money))
	partner_money = wallet.money


func wallet_of(peer_id: int) -> Economy:
	return wallets.get(peer_id, economy)



func apply_net_money(money_by_peer: Dictionary) -> void :
	for peer_id in money_by_peer:
		var money: int = int(money_by_peer[peer_id])
		if int(peer_id) == local_peer:
			economy.set_money(money)
		elif money != partner_money:
			partner_money = money
			partner_money_changed.emit(money)



var endless: bool = false

var endless_record: bool = false



var ai_trial_enemy: EnemyData


func _setup_ai_trial() -> void :
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	if progress == null or progress.ai_trial_enemy == null or is_net() or pvp:
		return
	ai_trial_enemy = progress.ai_trial_enemy
	waves.queue_extra(ai_trial_enemy, false)
	waves.wave_started.connect( func(index: int, _total: int) -> void :
		for i in range(ai_trial_copies(index + 1)):
			waves.queue_extra(ai_trial_enemy, false))
	net_notice.emit("Испытание: «%s» идёт в каждой волне" % ai_trial_enemy.display_name)


static func ai_trial_copies(wave_index: int) -> int:
	return 1 + wave_index / 3


func _pick_loadout() -> Array[TowerData]:
	if not loadout_override.is_empty():
		return loadout_override
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	if progress != null:
		return progress.loadout()
	return level_data.loadout


func _exit_tree() -> void :
	Engine.time_scale = 1.0




func request_build(index: int) -> void :
	if not session.is_playing() or index < 0 or index >= loadout.size():
		return
	var data: TowerData = loadout[index]
	if placement.building == data:
		placement.cancel_build()
		return
	select_tower(null)
	cancel_beam_aim()
	placement.begin_build(data, get_global_mouse_position())


func cancel_build() -> void :
	placement.cancel_build()


func select_tower(tower: Tower) -> void :
	if selected_tower == tower:
		return
	if is_instance_valid(selected_tower):
		selected_tower.selected = false
	selected_tower = tower
	if selected_tower != null:
		selected_tower.selected = true
	selection_changed.emit(selected_tower)


func upgrade_selected() -> bool:
	if selected_tower == null:
		return false
	if is_client():
		net_sync.request_upgrade(selected_tower)
		return true
	return cmd_upgrade(local_peer, selected_tower)


func sell_selected() -> bool:
	if selected_tower == null:
		return false
	if is_client():
		net_sync.request_sell(selected_tower)
		return true
	return cmd_sell(local_peer, selected_tower)


func cycle_targeting_selected() -> void :
	if selected_tower == null:
		return
	if is_client():
		net_sync.request_targeting(selected_tower)
	else:
		cmd_cycle_targeting(local_peer, selected_tower)


func start_next_wave() -> void :
	if pvp:
		return
	if is_client():
		net_sync.request_wave()
	else:
		cmd_start_wave(local_peer)



func can_control(peer_id: int, tower: Tower) -> bool:
	return tower != null and is_instance_valid(tower) and _may_command(peer_id)\
	and ( not is_net() or tower.owner_peer == peer_id)




func cmd_build(peer_id: int, data: TowerData, at: Vector2) -> Tower:
	if not session.is_playing() or data == null or not _may_command(peer_id):
		return null
	if at_tower_limit(peer_id):
		if peer_id == local_peer:
			net_notice.emit("Лимит башен: %d на игрока" % tower_limit())
		return null
	var tower: Tower = placement.place_tower(data, at, wallet_of(peer_id), peer_id)
	if tower == null:
		return null
	tower.owner_peer = peer_id
	tower.net_id = _next_tower_id
	_next_tower_id += 1
	if is_net():
		tower.owner_color = NetSession.color_of(peer_id)
		tower.fired.connect(net_sync.on_tower_fired)
	tower_built.emit(tower)
	return tower


func cmd_upgrade(peer_id: int, tower: Tower) -> bool:
	if not session.is_playing() or not can_control(peer_id, tower) or not tower.can_upgrade():
		return false
	if not wallet_of(peer_id).try_spend(tower.next_upgrade_cost()):
		if peer_id == local_peer:
			Sfx.play_from(self, &"ui_error")
		return false
	tower.apply_upgrade()
	show_upgrade(tower)
	tower_upgraded.emit(tower)
	return true



func show_upgrade(tower: Tower) -> void :
	tower.play_upgrade()
	refresh_lights()
	Fx.dust(effects, tower.global_position, tower.data.footprint_radius * 2.5)
	FloatingText.spawn(effects, tower.click_center() + Vector2(0, -10), "▲ ур.%d" % (tower.level + 1), Palette.GREEN_4)
	Sfx.play_from(self, &"upgrade")
	if tower == selected_tower:
		selection_changed.emit(tower)


func cmd_sell(peer_id: int, tower: Tower) -> bool:
	if not session.is_playing() or not can_control(peer_id, tower):
		return false
	var refund: int = tower.sell_value(sell_ratio)
	wallet_of(peer_id).earn(refund)
	tower_sold.emit(tower)
	remove_tower(tower, "+$%d" % refund)
	return true



func remove_tower(tower: Tower, label: String) -> void :
	if tower == selected_tower:
		select_tower(null)

	if _is_own_tower(tower):
		FloatingText.spawn(effects, tower.click_center() + Vector2(0, -8), label, Palette.GOLD)
	Fx.dust(effects, tower.global_position, tower.data.footprint_radius * 2.0)
	Sfx.play_from(self, &"sell")

	towers_root.remove_child(tower)
	tower.queue_free()
	refresh_lights()



func is_own_board() -> bool:
	return not pvp or (pvp_match != null and pvp_match.call(&"my_board") == self)



func _is_own_tower(tower: Tower) -> bool:
	return is_own_board() and (pvp or tower.owner_peer == local_peer)


func cmd_cycle_targeting(peer_id: int, tower: Tower) -> bool:
	if not can_control(peer_id, tower) or not tower.has_targeting():
		return false
	tower.cycle_targeting()
	tower_retargeted.emit(tower)
	if tower == selected_tower:
		selection_changed.emit(tower)
	return true


func cmd_start_wave(_peer_id: int) -> bool:
	if pvp or not session.is_playing():
		return false
	if waves.can_call_early():

		var bonus: int = waves.call_early()
		share_money(bonus)
		Sfx.play_from(self, &"coin")
		early_called.emit(bonus)
		return true
	return waves.start_next_wave()



func cmd_send(peer_id: int, enemy_id: StringName) -> bool:
	if not pvp or not session.is_playing() or not _may_command(peer_id):
		return false
	var option: Dictionary = PvpRules.find(enemy_id)
	if option.is_empty() or not PvpRules.is_available(option, waves.current_index, waves.total_waves()):
		return false
	if pvp_outgoing >= PvpRules.MAX_SENDS_PER_WAVE:
		return false
	if not wallet_of(peer_id).try_spend(int(option.price)):
		return false
	pvp_income += PvpRules.income_gain(option, pvp_income)
	pvp_outgoing += 1
	send_requested.emit(self, option)
	pvp_changed.emit()
	return true



func request_send(enemy_id: StringName) -> void :
	if is_client():
		net_sync.request_send(enemy_id)
	elif not cmd_send(local_peer, enemy_id):
		Sfx.play_from(self, &"ui_error")
		return
	Sfx.play_from(self, &"coin")



func apply_pvp_state(income: int, outgoing: int, incoming: int) -> void :
	if income != pvp_income or outgoing != pvp_outgoing or incoming != pvp_incoming:
		pvp_income = income
		pvp_outgoing = outgoing
		pvp_incoming = incoming
		pvp_changed.emit()


func find_tower(id: int) -> Tower:
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.net_id == id:
			return tower
	return null


func cycle_speed() -> float:
	if is_client() or pvp:
		return Engine.time_scale
	_speed_index = (_speed_index + 1) % SPEED_STEPS.size()
	Engine.time_scale = SPEED_STEPS[_speed_index]
	return Engine.time_scale


func restart() -> void :
	if pvp:
		if pvp_match != null and pvp_match.has_method(&"rematch"):
			pvp_match.rematch()
		return
	_drop_net_if_alone()
	if is_net():
		if net_role == NetRole.HOST:
			net.start_match(level_data)
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()



var last_stars: int = 0


func is_paused() -> bool:
	if cutscene:
		return false
	if is_net() or pvp:
		return _net_paused and session.is_playing()
	return get_tree().paused and session.is_playing()




func set_paused(paused: bool) -> void :
	if not session.is_playing():
		return
	if paused:
		placement.cancel_build()
		cancel_beam_aim()
	if is_net() or pvp:
		_net_paused = paused
		return
	get_tree().paused = paused


func go_to_menu() -> void :
	var progress: = _progress()
	if progress != null:
		if net != null:
			progress.return_pad = &"duel" if pvp else &"multiplayer"
		elif pvp:
			progress.return_pad = &"duel"
	if net != null:
		net.leave()
	if progress != null:
		progress.go_to_menu()



func next_level() -> LevelData:
	var progress: = _progress()
	if progress == null:
		return null
	var next: LevelData = progress.next_level(level_data)
	return next if next != null and progress.is_unlocked(next) else null


func play_next_level() -> void :
	if pvp:
		return
	_drop_net_if_alone()
	var next: LevelData = next_level()
	if next == null or net_role == NetRole.CLIENT:
		return
	if net_role == NetRole.HOST:
		net.start_match(next)
	else:
		_progress().start_level(next)



func _drop_net_if_alone() -> void :
	if net_role == NetRole.HOST and not net.has_partner():
		net.leave()
		net_role = NetRole.OFFLINE


func _on_net_disconnected(reason: String) -> void :
	net_notice.emit(reason)
	if net_role == NetRole.HOST:

		for peer_id in wallets.keys():
			if peer_id != local_peer and not net.peers.has(peer_id):
				wallets.erase(peer_id)
	if net_role == NetRole.CLIENT:

		await get_tree().create_timer(2.0, true, false, true).timeout
		if is_inside_tree():
			go_to_menu()


func _progress() -> GameProgress:
	return get_node_or_null(^"/root/Progress") as GameProgress




func _unhandled_input(event: InputEvent) -> void :
	if not session.is_playing():
		return
	if event.is_action_pressed("cancel"):
		if aiming_beam:
			cancel_beam_aim()
		elif placement.is_building():
			placement.cancel_build()
		elif selected_tower != null:
			select_tower(null)
		else:
			set_paused(true)
		get_viewport().set_input_as_handled()
		return
	for i in range(loadout.size()):
		if event.is_action_pressed("build_%d" % (i + 1)):
			request_build(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("beam"):
		if aiming_beam:
			cancel_beam_aim()
		else:
			begin_beam_aim()
	elif event.is_action_pressed("upgrade_tower"):
		upgrade_selected()
	elif event.is_action_pressed("sell_tower"):
		sell_selected()
	elif event.is_action_pressed("cycle_targeting"):
		cycle_targeting_selected()
	elif event.is_action_pressed("start_wave"):
		start_next_wave()
	elif event.is_action_pressed("toggle_speed"):
		cycle_speed()
	elif event.is_action_pressed("pause_game"):
		set_paused(true)
	elif event.is_action_pressed("toggle_mute"):
		Sfx.toggle_mute()
	elif event is InputEventMouseMotion:
		if placement.is_building():
			placement.update_ghost(get_global_mouse_position())
		elif aiming_beam:
			_beam_aim.queue_redraw()
	elif event is InputEventMouseButton:
		var mb: = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_on_world_left_click(get_global_mouse_position(), mb.shift_pressed)
			get_viewport().set_input_as_handled()


func _on_world_left_click(at: Vector2, keep_building: bool) -> void :
	if aiming_beam:

		if request_beam(at):
			cancel_beam_aim()
		return
	if placement.is_building():
		var ok: bool
		if is_client():

			ok = placement.validate(placement.building, at.round()) == PlacementController.Result.OK
			if ok and at_tower_limit(local_peer):
				ok = false
				net_notice.emit("Лимит башен: %d на игрока" % tower_limit())
			if ok:
				net_sync.request_build(placement.building, at.round())
		else:
			ok = cmd_build(local_peer, placement.building, at) != null
		if not ok:
			Sfx.play_from(self, &"ui_error")
		elif not keep_building:
			placement.cancel_build()
		return
	select_tower(tower_at(at))


func tower_at(at: Vector2) -> Tower:
	var best: Tower = null
	var best_dist_sq: float = INF
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower == null:
			continue

		var center: Vector2 = tower.click_center()
		var reach: float = tower.data.footprint_radius + 4.0
		var dist_sq: float = at.distance_squared_to(center)
		if dist_sq <= reach * reach and dist_sq < best_dist_sq:
			best = tower
			best_dist_sq = dist_sq
	return best



func _setup_partner_ghost() -> void :
	partner_ghost = PartnerGhost.new()
	partner_ghost.name = "PartnerGhost"
	partner_ghost.z_index = placement.z_index
	add_child(partner_ghost)
	move_child(partner_ghost, placement.get_index())
	_ghosts.clear()
	session.state_changed.connect( func(_state: GameSession.State) -> void : _hide_all_ghosts())
	net.peer_left.connect( func(peer_id: int) -> void :
		var ghost: PartnerGhost = _ghosts.get(peer_id)
		if ghost != null:
			ghost.hide_ghost())
	net.disconnected.connect( func(_reason: String) -> void : _hide_all_ghosts())



func ghost_for(peer_id: int) -> PartnerGhost:
	if _ghosts.is_empty() and partner_ghost != null:
		_ghosts[peer_id] = partner_ghost
		return partner_ghost
	var ghost: PartnerGhost = _ghosts.get(peer_id)
	if ghost == null:
		ghost = PartnerGhost.new()
		ghost.name = "PartnerGhost%d" % peer_id
		ghost.z_index = placement.z_index
		add_child(ghost)
		move_child(ghost, placement.get_index())
		_ghosts[peer_id] = ghost
	return ghost


func _hide_all_ghosts() -> void :
	if partner_ghost != null:
		partner_ghost.hide_ghost()
	for peer_id in _ghosts:
		(_ghosts[peer_id] as PartnerGhost).hide_ghost()





static func storm_interval(wave_index: int) -> float:
	return 12.0 + float(posmod(wave_index * 5 + 3, 7))



func forecast() -> WaveData.Weather:
	var next: int = waves.current_index + 1
	return waves.wave_at(next).weather if next < waves.total_waves() else WaveData.Weather.CLEAR


func _set_weather(value: WaveData.Weather) -> void :
	_strike_left = storm_interval(waves.current_index)
	if weather == value:
		return
	weather = value
	registry.range_factor = FOG_RANGE_FACTOR if value == WaveData.Weather.FOG else 1.0
	registry.burn_factor = STORM_BURN_FACTOR if value == WaveData.Weather.STORM else 1.0
	registry.storm = value == WaveData.Weather.STORM
	_weather_layer.set_weather(value)
	refresh_lights()
	placement.queue_redraw()
	for child in towers_root.get_children():
		(child as Tower).queue_redraw()
	if selected_tower != null:
		selection_changed.emit(selected_tower)



func _strike() -> void :
	if not registry.puppet:
		registry.reveal_all(STORM_REVEAL)
	_weather_layer.flash()
	Sfx.play_from(self, &"thunder")
	lightning_flashed.emit()




func beam_ready() -> bool:
	return beam_cooldown_left <= 0.0


func begin_beam_aim() -> void :

	if not session.is_playing() or not beam_ready() or cutscene or is_paused():
		return
	placement.cancel_build()
	select_tower(null)
	aiming_beam = true
	_beam_aim.queue_redraw()


func cancel_beam_aim() -> void :
	if aiming_beam:
		aiming_beam = false
		_beam_aim.queue_redraw()



func request_beam(target: Vector2) -> bool:
	if not is_client():
		return cmd_beam(local_peer, target)
	if not session.is_playing() or not beam_ready() or _is_beacon_point(target):
		return false
	net_sync.request_beam(target)
	return true




func cmd_beam(peer_id: int, target: Vector2) -> bool:
	if not session.is_playing() or not beam_ready() or not _may_command(peer_id)\
	or not target.is_finite() or _is_beacon_point(target):
		return false
	var from: Vector2 = map.beacon_position()
	var to: Vector2 = _beam_end(from, target)
	beam_cooldown_left = beam_cooldown
	registry.reveal_all(BEAM_REVEAL)

	for enemy: Enemy in registry.active.duplicate():
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, from, to)
		if enemy.global_position.distance_to(closest) <= BEAM_WIDTH * 0.5 + enemy.data.radius:
			enemy.take_damage(BEAM_DAMAGE, Damage.Type.LIGHT)
	show_beam(from, to)
	return true



func show_beam(from: Vector2, to: Vector2) -> void :

	effects.add_child(FadeEffect.beam(from, to, BEAM_WIDTH, Palette.BEACON_LIGHT, 0.5))
	effects.add_child(FadeEffect.beam(from + BEAM_LAMP, from, 8.0, Palette.BEACON_LIGHT, 0.5))
	effects.add_child(FadeEffect.ring(from + BEAM_LAMP, 14.0, Palette.GOLD, 0.4))
	Sfx.play_from(self, &"lighthouse_beam")
	ShakeCamera.add_from(self, 0.25)
	beam_fired.emit(from, to)


func _is_beacon_point(point: Vector2) -> bool:
	return point.distance_squared_to(map.beacon_position()) < 1.0



func _beam_end(from: Vector2, target: Vector2) -> Vector2:
	var direction: Vector2 = from.direction_to(target)
	var size: Vector2 = map.get_size_px()
	var length: float = INF
	if direction.x != 0.0:
		length = minf(length, ((size.x if direction.x > 0.0 else 0.0) - from.x) / direction.x)
	if direction.y != 0.0:
		length = minf(length, ((size.y if direction.y > 0.0 else 0.0) - from.y) / direction.y)
	return from + direction * length


func _draw_beam_aim() -> void :
	var target: Vector2 = get_global_mouse_position()
	if not aiming_beam or _is_beacon_point(target):
		return
	var from: Vector2 = map.beacon_position()
	var to: Vector2 = _beam_end(from, target)
	_beam_aim.draw_line(from, to, Color(Palette.BEACON_LIGHT, 0.25), BEAM_WIDTH, false)
	_beam_aim.draw_dashed_line(from, to, Palette.GOLD, 1.0, 4.0, false)



func _refresh_upgrade_hints() -> void :
	var show: bool = session.is_playing() and not placement.is_building() and is_own_board()
	var wallet: Economy = wallet_of(local_peer)
	for child in towers_root.get_children():
		var tower: = child as Tower
		tower.upgrade_hint = show and wallet != null and _is_own_tower(tower) and tower.can_upgrade()\
		and wallet.money >= tower.next_upgrade_cost()


## Авто-волна: следующая волна вызывается сама, как только закончился выход врагов текущей. Бонус за ранний вызов не даётся.
var auto_skip: bool = false


func set_auto_skip(on: bool) -> void :
	auto_skip = on and not pvp and not is_client()


func _update_auto_skip() -> void :
	if not auto_skip or pvp or is_client() or not session.is_playing() or is_paused() or cutscene:
		return
	if waves.current_index < 0:
		return
	if waves.can_call_early():
		waves.call_early()
	elif waves.can_start_next():
		waves.start_next_wave()


## Лучемёт: HUD ставит true, пока зажата кнопка «Зарядка» в панели башни.
var charge_button_held: bool = false
var _charge_tower: Tower
var _charge_sent: bool = false


func cmd_charge(peer_id: int, tower: Tower, on: bool) -> bool:
	if not can_control(peer_id, tower) or not tower.data.is_beam():
		return false
	tower.charging_held = on
	return true


func _send_charge(tower: Tower, on: bool) -> void :
	if tower == null or not is_instance_valid(tower):
		return
	if is_client():
		net_sync.request_charge(tower, on)
	else:
		cmd_charge(local_peer, tower, on)


func _own_beam_tower() -> Tower:
	for child in towers_root.get_children():
		var t: = child as Tower
		if t != null and t.data.is_beam() and not t.is_queued_for_deletion() and can_control(local_peer, t):
			return t
	return null


func _update_charge_input() -> void :
	if not is_own_board():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	var typing: bool = focus is LineEdit
	var key_c: bool = Input.is_key_pressed(KEY_C) and not typing and session.is_playing()
	var tower: Tower = selected_tower if is_instance_valid(selected_tower) else null
	var own_beam: bool = tower != null and tower.data.is_beam() and can_control(local_peer, tower)
	if not own_beam and key_c:

		tower = _own_beam_tower()
		own_beam = tower != null
	var want: bool = own_beam and ((charge_button_held and tower == selected_tower) or key_c)
	if _charge_tower != tower and _charge_sent:
		_send_charge(_charge_tower, false)
		_charge_sent = false
	_charge_tower = tower
	if want != _charge_sent and (own_beam or _charge_sent):
		_send_charge(tower, want)
		_charge_sent = want


func _physics_process(delta: float) -> void :
	_update_charge_input()
	_update_auto_skip()
	_hint_check_left -= delta
	if _hint_check_left <= 0.0:
		_hint_check_left = 0.2
		_refresh_upgrade_hints()
	_clink_left = maxf(_clink_left - delta, 0.0)

	if aiming_beam and not beam_ready():
		cancel_beam_aim()
	if weather == WaveData.Weather.STORM and session.is_playing():
		_strike_left -= delta
		if _strike_left <= 0.0:
			_strike_left += storm_interval(waves.current_index)
			_strike()

	if beam_cooldown_left > 0.0 and session.is_playing():
		beam_cooldown_left = maxf(beam_cooldown_left - delta, 0.0)





var _lights_layer: Node2D
var _map_lights: Array = []


func _setup_lights() -> void :
	_map_lights = map.light_sources()
	if has_sign(&"lamplighter"):
		_map_lights = _map_lights.map( func(light: Array) -> Array: return [light[0], light[1] + Journal.LAMPLIGHTER_LIGHT])
	if wave_set.waves.any( func(w: WaveData) -> bool: return w.has_hidden()):
		_lights_layer = Node2D.new()
		_lights_layer.name = "Lights"
		add_child(_lights_layer)
		move_child(_lights_layer, map.get_index() + 1)
		_lights_layer.draw.connect(_draw_lights)
	refresh_lights()



func refresh_lights() -> void :
	var factor: float = FOG_LIGHT_FACTOR if weather == WaveData.Weather.FOG else 1.0
	var lights: Array = _map_lights.map( func(light: Array) -> Array: return [light[0], light[1] * factor])
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.data.damage_type == Damage.Type.LIGHT and not tower.data.is_beam():
			lights.append([tower.global_position, tower.attack_range()])
	registry.light_sources = lights
	if _lights_layer != null:
		_lights_layer.queue_redraw()


func _draw_lights() -> void :


	for light in registry.light_sources:
		var center: Vector2 = light[0]
		var radius: float = light[1]
		var dashes: int = maxi(ceili(TAU * radius / 4.0), 8)
		for i in range(dashes):
			var angle: float = TAU * i / dashes
			for step in [0.0, 1.0 / radius]:
				var at: Vector2 = (center + Vector2.from_angle(angle + step) * radius).round()
				_lights_layer.draw_rect(Rect2(at, Vector2.ONE), Palette.BEACON_LIGHT)




func _on_enemy_killed(enemy: Enemy) -> void :
	var reward: int = kill_reward(enemy)
	share_money(reward)
	Fx.puff(effects, enemy.body_center(), enemy.data.color, enemy.data.radius * 1.6)
	if reward > 0 and is_own_board():
		FloatingText.spawn(effects, enemy.body_center() + Vector2(0, -6), "+%d" % reward, Palette.GOLD)
	Sfx.play_from(self, enemy.data.death_sound)
	Sfx.play_from(self, &"coin")
	ShakeCamera.add_from(self, enemy.data.death_shake)


func _on_enemy_leaked(enemy: Enemy) -> void :
	var leaked: Dictionary = match_stats.leaked
	leaked[enemy.data.id] = int(leaked.get(enemy.data.id, 0)) + 1
	session.damage_base(enemy.data.base_damage)
	Sfx.play_from(self, &"leak")
	ShakeCamera.add_from(self, 0.3 if enemy.data.base_damage < 10 else 0.7)



func _on_enemy_ability(enemy: Enemy, kind: StringName) -> void :
	match kind:
		&"leap":
			Fx.dust(effects, enemy.global_position, enemy.data.radius * 2.0)
		&"rime":
			if registry.puppet:
				return
			var tower: Tower = _nearest_tower(enemy.global_position, RIME_RADIUS)
			if tower != null:
				freeze_tower(tower, RIME_FREEZE)
				tower_frozen.emit(tower, RIME_FREEZE)
		&"stone":
			if registry.puppet:
				return
			var target: Tower = _nearest_tower(enemy.global_position, STONE_RANGE)
			if target != null and not target.data.is_passive():
				enemy.apply_stun(STONE_SELF_STOP)
				stone_tower(target, STONE_STUN, enemy.body_center())
				tower_stoned.emit(target, STONE_STUN)
		&"rebirth":
			Fx.explosion(effects, enemy.body_center(), 14.0, Palette.GOLD)
			Sfx.play_from(self, &"phoenix_rebirth")
		&"bubble":
			effects.add_child(FadeEffect.ring(enemy.global_position, Enemy.BUBBLE_RADIUS, Palette.FOAM, 0.4))
			Sfx.play_from(self, &"bubble_pop")
		&"bubble_pop":
			Fx.hit(effects, enemy.body_center(), Palette.FOAM)
			Sfx.play_from(self, &"bubble_pop")
		&"ember_heal":
			Fx.hit(effects, enemy.body_center(), Palette.ORANGE)
			Sfx.play_from(self, &"ember_hiss")



func stone_tower(tower: Tower, seconds: float, from: Vector2 = Vector2.INF) -> void :
	tower.freeze(seconds, Palette.SLATE_3)
	if from.is_finite():
		effects.add_child(FadeEffect.tracer(from, tower.click_center(), Palette.SLATE_4, 0.25))
	Fx.dust(effects, tower.global_position, tower.data.footprint_radius * 2.0)
	Fx.hit(effects, tower.click_center(), Palette.SLATE_5)
	Sfx.play_from(self, &"shell_clink")
	ShakeCamera.add_from(self, 0.1)


func freeze_tower(tower: Tower, seconds: float) -> void :
	tower.freeze(seconds)
	if tower.frozen_left > 0.0:
		effects.add_child(FadeEffect.ring(tower.global_position, tower.data.footprint_radius + 6.0, Palette.FOAM, 0.5))
		Fx.frost(effects, tower.click_center())
		Sfx.play_from(self, &"rime_freeze")


func _nearest_tower(point: Vector2, radius: float) -> Tower:
	var best: Tower = null
	var best_dist: float = radius * radius
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower == null or tower.data.is_passive():
			continue
		var dist: float = point.distance_squared_to(tower.global_position)
		if dist <= best_dist:
			best_dist = dist
			best = tower
	return best


func _on_enemy_deflected(enemy: Enemy) -> void :

	if registry.puppet:
		return
	if show_shell_clink(enemy):
		shell_clinked.emit(enemy)



func show_shell_clink(enemy: Enemy) -> bool:
	if _clink_left > 0.0 or enemy == null or not enemy.is_inside_tree():
		return false
	_clink_left = CLINK_GAP
	Fx.hit(effects, enemy.body_center(), Palette.SLATE_4)
	Sfx.play_from(self, &"shell_clink")
	return true


func _on_enemy_cracked(enemy: Enemy) -> void :
	FloatingText.spawn(effects, enemy.body_center() + Vector2(0, -10), "Треск!", Palette.CREAM)
	Fx.dust(effects, enemy.global_position, enemy.data.radius * 2.0)
	Sfx.play_from(self, &"shell_crack")


func _on_wave_cleared(_index: int, bonus: int) -> void :
	_set_weather(WaveData.Weather.CLEAR)
	if bonus > 0:
		Sfx.play_from(self, &"sell")
	if is_client():
		return
	if has_sign(&"stockpiler"):
		bonus = floori(bonus * Journal.STOCKPILER_BONUS)
	share_money(bonus)
	_pay_income()




func share_money(amount: int) -> void :
	if amount <= 0:
		return
	if wallets.size() > 1 and not pvp:

		var total: float = amount * coop_bonus() + _coop_carry

		amount = floori(total + 1e-06)
		_coop_carry = total - amount
		if amount <= 0:
			return
	var peers: Array = wallets.keys()
	peers.sort()
	var each: int = amount / peers.size()
	var rest: int = amount % peers.size()
	var poorest: int = peers[0]
	for peer_id in peers:
		if wallet_of(peer_id).money < wallet_of(poorest).money:
			poorest = peer_id
	for peer_id in peers:
		wallet_of(peer_id).earn(each + (rest if peer_id == poorest else 0))



func _pay_income() -> int:
	var total: int = 0
	for child in towers_root.get_children():
		var tower: = child as Tower
		if tower == null or not tower.data.is_income():
			continue
		var income: int = tower.stats().income
		wallet_of(tower.owner_peer).earn(income)
		total += income
		if _is_own_tower(tower):
			FloatingText.spawn(effects, tower.click_center() + Vector2(0, -12), "+%d" % income, Palette.GOLD)
	return total


func _on_wave_started(index: int, _total: int) -> void :
	_set_weather(waves.wave_at(index).weather)

	for child in towers_root.get_children():
		(child as Tower).refundable = false
	if selected_tower != null:
		selection_changed.emit(selected_tower)
	var wave: WaveData = waves.wave_at(index)
	if wave.has_boss():
		Sfx.play_from(self, &"boss_warning")
		ShakeCamera.add_from(self, 0.5)
	else:
		Sfx.play_from(self, &"wave_start")


func _on_tower_placed(tower: Tower) -> void :
	match_stats.built[tower.data.id] = true
	match_stats.peak_towers = maxi(int(match_stats.peak_towers), towers_root.get_child_count())
	refresh_lights()
	tower.play_spawn()
	Sfx.play_from(self, &"build")
	ShakeCamera.add_from(self, 0.08)


func _on_session_state_changed(state: GameSession.State) -> void :
	cancel_beam_aim()
	var won: bool = state == GameSession.State.WON
	var progress: = _progress()
	last_stars = GameProgress.stars_for_result(won, session.lives, session.max_lives)
	if progress != null and endless:
		last_stars = 0
		endless_record = progress.record_endless(level_data, waves.current_index)
	elif progress != null and not pvp:
		progress.record_result(level_data, won, session.lives, session.max_lives)
		progress.last_trials = []
		progress.last_trial_pearls = 0
		if won and trials_allowed():
			progress.record_trials(level_data, match_stats)
	placement.cancel_build()
	select_tower(null)
	Sfx.stop_music(0.4)
	Sfx.play_from(self, &"victory" if state == GameSession.State.WON else &"defeat")
	if not is_inside_tree():
		return
	await get_tree().create_timer(game_over_delay, true, false, true).timeout
	get_tree().paused = true
