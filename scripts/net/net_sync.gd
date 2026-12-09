class_name NetSync
extends Node







const SNAPSHOT_HZ: float = 15.0

const ENEMY_FIELDS: int = 8


const GHOST_HZ: float = 10.0

const GHOST_CHANNEL: int = 1
const MAX_SHOTS: int = 96

var _level: Level
var _net: NetSession
var _catalog: Array[EnemyData] = []
var _catalog_index: Dictionary = {}
var _ready_peers: Dictionary = {}
var _shots: = PackedInt32Array()
var _snap_left: float = 0.0
var _ghost_left: float = 0.0

var _ghost_sent: bool = false

var snapshots_received: int = 0

var _gone: Dictionary = {}


func setup(level: Level) -> void :
	_level = level
	_net = level.net
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_catalog()
	if _level.net_role == Level.NetRole.HOST:
		_level.tower_built.connect(_on_tower_built)
		_level.tower_upgraded.connect( func(t: Tower) -> void : _broadcast(&"_ev_tower_upgraded", [t.net_id, t.level]))
		_level.tower_sold.connect( func(t: Tower) -> void : _broadcast(&"_ev_tower_sold", [t.net_id, t.sell_value(_level.sell_ratio)]))
		_level.tower_retargeted.connect( func(t: Tower) -> void : _broadcast(&"_ev_tower_target", [t.net_id, int(t.targeting_mode)]))
		_level.registry.enemy_killed.connect( func(e: Enemy) -> void : _broadcast(&"_ev_enemy_died", [e.net_id, e.reward()]))
		_level.registry.enemy_leaked.connect( func(e: Enemy) -> void : _broadcast(&"_ev_enemy_leaked", [e.net_id]))
		_level.beam_fired.connect( func(from: Vector2, to: Vector2) -> void : _broadcast(&"_ev_beam", [from, to]))
		_level.registry.enemy_cracked.connect( func(e: Enemy) -> void : _broadcast(&"_ev_enemy_cracked", [e.net_id]))
		_level.shell_clinked.connect( func(e: Enemy) -> void : _broadcast(&"_ev_shell_clink", [e.net_id]))
		_level.tower_frozen.connect( func(t: Tower, s: float) -> void : _broadcast(&"_ev_tower_frozen", [t.net_id, s]))
		_level.tower_stoned.connect( func(t: Tower, s: float) -> void : _broadcast(&"_ev_tower_stoned", [t.net_id, s]))
		_level.waves.wave_started.connect( func(i: int, _t: int) -> void : _broadcast(&"_ev_wave_started", [i]))
		_level.waves.wave_cleared.connect( func(i: int, b: int) -> void : _broadcast(&"_ev_wave_cleared", [i, b]))
		_level.session.state_changed.connect( func(st: GameSession.State) -> void :
			_broadcast(&"_ev_game_over", [st == GameSession.State.WON, _level.session.lives]))
		_net.peer_left.connect( func(id: int) -> void : _ready_peers.erase(id))
	else:
		_net.send_loadout()
		_send_ready.call_deferred()


func _send_ready() -> void :
	_req_ready.rpc_id(1)



func _build_catalog() -> void :
	var seen: Dictionary = {}
	for wave in _level.wave_set.waves:
		for group in wave.groups:
			seen[group.enemy.id] = group.enemy
			if group.enemy.split_child != null:
				seen[group.enemy.split_child.id] = group.enemy.split_child
	var ids: Array = seen.keys()
	ids.sort()
	for id in ids:
		_catalog_index[seen[id]] = _catalog.size()
		_catalog.append(seen[id])


func _broadcast(method: StringName, args: Array) -> void :
	for peer_id in _ready_peers:
		callv(&"rpc_id", [peer_id, method] + args)


func is_partner_ready() -> bool:
	return not _ready_peers.is_empty()




func request_build(data: TowerData, at: Vector2) -> void :
	_req_build.rpc_id(1, String(data.id), at)


func request_upgrade(tower: Tower) -> void :
	_req_upgrade.rpc_id(1, tower.net_id)


func request_sell(tower: Tower) -> void :
	_req_sell.rpc_id(1, tower.net_id)


func request_targeting(tower: Tower) -> void :
	_req_target.rpc_id(1, tower.net_id)


func request_charge(tower: Tower, on: bool) -> void :
	_req_charge.rpc_id(1, tower.net_id, on)


@rpc("any_peer", "reliable")
func _req_charge(net_id: int, on: bool) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0:
		_level.cmd_charge(peer_id, _level.find_tower(net_id), on)


func request_wave() -> void :
	_req_wave.rpc_id(1)


func request_send(enemy_id: StringName) -> void :
	_req_send.rpc_id(1, String(enemy_id))


func _host_sender() -> int:
	if _level == null or _level.net_role != Level.NetRole.HOST:
		return 0
	return multiplayer.get_remote_sender_id()


func _deny(peer_id: int) -> void :
	_ev_error.rpc_id(peer_id)


func request_beam(target: Vector2) -> void :
	_req_beam.rpc_id(1, target)


@rpc("any_peer", "reliable")
func _req_beam(target: Vector2) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_beam(peer_id, target):
		_deny(peer_id)


@rpc("authority", "reliable")
func _ev_beam(from: Vector2, to: Vector2) -> void :
	_level.beam_cooldown_left = _level.beam_cooldown
	_level.show_beam(from, to)


@rpc("any_peer", "reliable")
func _req_ready() -> void :
	var peer_id: int = _host_sender()
	if peer_id == 0:
		return


	if not _level.pvp:
		_level._setup_partner_wallet(peer_id)
	_ready_peers[peer_id] = true

	for child in _level.towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.net_id > 0:
			_send_tower(peer_id, tower)
	_snap_left = 0.0


@rpc("any_peer", "reliable")
func _req_build(tower_id: String, at: Vector2) -> void :
	var peer_id: int = _host_sender()
	if peer_id == 0:
		return
	var data: TowerData = GameProgress.find_tower(StringName(tower_id))

	if data == null or not _net.loadout_of(peer_id).has(tower_id) or _level.cmd_build(peer_id, data, at) == null:
		_deny(peer_id)


@rpc("any_peer", "reliable")
func _req_upgrade(net_id: int) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_upgrade(peer_id, _level.find_tower(net_id)):
		_deny(peer_id)


@rpc("any_peer", "reliable")
func _req_sell(net_id: int) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_sell(peer_id, _level.find_tower(net_id)):
		_deny(peer_id)


@rpc("any_peer", "reliable")
func _req_target(net_id: int) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_cycle_targeting(peer_id, _level.find_tower(net_id)):
		_deny(peer_id)


@rpc("any_peer", "reliable")
func _req_send(enemy_id: String) -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_send(peer_id, StringName(enemy_id)):
		_deny(peer_id)


@rpc("any_peer", "reliable")
func _req_wave() -> void :
	var peer_id: int = _host_sender()
	if peer_id != 0 and not _level.cmd_start_wave(peer_id):
		_deny(peer_id)




func _on_tower_built(tower: Tower) -> void :
	for peer_id in _ready_peers:
		_send_tower(peer_id, tower)


func _send_tower(peer_id: int, tower: Tower) -> void :
	_ev_tower_built.rpc_id(peer_id, tower.net_id, tower.owner_peer, String(tower.data.id), tower.global_position, 
		tower.level, int(tower.targeting_mode))


func on_tower_fired(tower: Tower, target: Enemy) -> void :
	if _shots.size() < MAX_SHOTS * 2 and is_partner_ready():
		_shots.append(tower.net_id)
		_shots.append(target.net_id if target != null else 0)


@rpc("authority", "reliable")
func _ev_error() -> void :
	Sfx.play_from(self, &"ui_error")


@rpc("authority", "reliable")
func _ev_tower_built(net_id: int, owner_peer: int, tower_id: String, at: Vector2, level: int, mode: int) -> void :
	var data: TowerData = GameProgress.find_tower(StringName(tower_id))
	if data == null or _level.find_tower(net_id) != null:
		return
	var tower: Tower = _level.placement.spawn_puppet(data, at)
	tower.net_id = net_id
	tower.owner_peer = owner_peer
	tower.owner_color = NetSession.color_of(owner_peer)
	tower.targeting_mode = mode as Targeting.Mode
	tower.set_level_silent(level)


@rpc("authority", "reliable")
func _ev_tower_upgraded(net_id: int, level: int) -> void :
	var tower: Tower = _level.find_tower(net_id)
	if tower == null:
		return
	if level == tower.level + 1:
		tower.apply_upgrade()
		_level.show_upgrade(tower)
	else:
		tower.set_level_silent(level)


@rpc("authority", "reliable")
func _ev_tower_sold(net_id: int, refund: int) -> void :
	var tower: Tower = _level.find_tower(net_id)
	if tower != null:
		_level.remove_tower(tower, "+$%d" % refund)


@rpc("authority", "reliable")
func _ev_tower_target(net_id: int, mode: int) -> void :
	var tower: Tower = _level.find_tower(net_id)
	if tower == null:
		return
	tower.targeting_mode = mode as Targeting.Mode
	tower.stats_changed.emit(tower)
	if tower == _level.selected_tower:
		_level.selection_changed.emit(tower)


@rpc("authority", "reliable")
func _ev_wave_started(index: int) -> void :
	_level.waves.mirror_started(index)


@rpc("authority", "reliable")
func _ev_wave_cleared(index: int, bonus: int) -> void :
	_level.waves.mirror_cleared(index, bonus)


@rpc("authority", "reliable")

func _ev_enemy_died(enemy_id: int, reward: int) -> void :
	var enemy: Enemy = _level.registry.find_by_net_id(enemy_id)
	if enemy == null:
		_gone[enemy_id] = true
		return
	Fx.puff(_level.effects, enemy.body_center(), enemy.data.color, enemy.data.radius * 1.6)
	if reward > 0 and _level.is_own_board():
		FloatingText.spawn(_level.effects, enemy.body_center() + Vector2(0, -6), "+%d" % reward, Palette.GOLD)
	Sfx.play_from(self, enemy.data.death_sound)
	Sfx.play_from(self, &"coin")
	ShakeCamera.add_from(self, enemy.data.death_shake)
	_forget(enemy)



@rpc("authority", "reliable")
func _ev_enemy_cracked(enemy_id: int) -> void :
	var enemy: Enemy = _level.registry.find_by_net_id(enemy_id)
	if enemy != null:
		enemy.crack()



@rpc("authority", "reliable")
func _ev_tower_frozen(tower_net_id: int, seconds: float) -> void :
	for child in _level.towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.net_id == tower_net_id:
			_level.freeze_tower(tower, seconds)
			return



@rpc("authority", "reliable")
func _ev_tower_stoned(tower_net_id: int, seconds: float) -> void :
	var tower: Tower = _level.find_tower(tower_net_id)
	if tower != null:
		_level.stone_tower(tower, seconds)



@rpc("authority", "unreliable_ordered")
func _ev_shell_clink(enemy_id: int) -> void :
	_level.show_shell_clink(_level.registry.find_by_net_id(enemy_id))


@rpc("authority", "reliable")
func _ev_enemy_leaked(enemy_id: int) -> void :
	var enemy: Enemy = _level.registry.find_by_net_id(enemy_id)
	if enemy == null:
		_gone[enemy_id] = true
		return
	Sfx.play_from(self, &"leak")
	ShakeCamera.add_from(self, 0.3 if enemy.data.base_damage < 10 else 0.7)
	_forget(enemy)


func _forget(enemy: Enemy) -> void :
	_gone[enemy.net_id] = true
	if _gone.size() > 512:
		_gone.clear()
	_level.registry.remove_puppet(enemy)


@rpc("authority", "reliable")
func _ev_game_over(won: bool, lives: int) -> void :
	_level.session.set_lives(lives)
	if won:
		_level.session.declare_victory()
	else:
		_level.session.declare_defeat()





func _share_ghost(delta: float) -> void :
	var peers: Array = _ready_peers.keys() if _level.net_role == Level.NetRole.HOST else [1]
	if peers.is_empty() or not _net.is_active():
		return
	var placement: PlacementController = _level.placement
	if placement.is_building() and _level.session.is_playing() and not _level.is_paused():
		_ghost_left -= delta / maxf(Engine.time_scale, 0.001)
		if _ghost_left > 0.0:
			return
		_ghost_left = 1.0 / GHOST_HZ
		_ghost_sent = true
		for peer_id in peers:
			_ghost.rpc_id(peer_id, String(placement.building.id), placement.ghost_position, _level.local_peer)
	elif _ghost_sent:
		_ghost_sent = false
		_ghost_left = 0.0
		for peer_id in peers:
			_ghost_off.rpc_id(peer_id, _level.local_peer)




func _ghost_owner(claimed_owner: int) -> int:
	if _level == null or _level.partner_ghost == null:
		return 0
	var sender: int = multiplayer.get_remote_sender_id()
	if _level.net_role == Level.NetRole.HOST:
		return sender if _ready_peers.has(sender) else 0

	if sender != 1 or claimed_owner == _level.local_peer or claimed_owner == 0:
		return 0
	return claimed_owner



func _relay_ghost(owner_id: int, method: StringName, args: Array) -> void :
	if _level.net_role != Level.NetRole.HOST:
		return
	for peer_id in _ready_peers:
		if peer_id != owner_id:
			callv(&"rpc_id", [peer_id, method] + args)


@rpc("any_peer", "unreliable_ordered", "call_remote", GHOST_CHANNEL)
func _ghost(tower_id: String, at: Vector2, claimed_owner: int) -> void :
	var owner_id: int = _ghost_owner(claimed_owner)
	if owner_id == 0:
		return
	var ghost: PartnerGhost = _level.ghost_for(owner_id)
	ghost.owner_name = _net.name_of(owner_id)
	ghost.apply(owner_id, StringName(tower_id), at)
	_relay_ghost(owner_id, &"_ghost", [tower_id, at, owner_id])


@rpc("any_peer", "reliable", "call_remote", GHOST_CHANNEL)
func _ghost_off(claimed_owner: int) -> void :
	var owner_id: int = _ghost_owner(claimed_owner)
	if owner_id == 0:
		return
	_level.ghost_for(owner_id).hide_ghost()
	_relay_ghost(owner_id, &"_ghost_off", [owner_id])




func _physics_process(delta: float) -> void :
	if _level != null and not _level.pvp:
		_share_ghost(delta)
	if _level == null or _level.net_role != Level.NetRole.HOST or _ready_peers.is_empty():
		return

	_snap_left -= delta / maxf(Engine.time_scale, 0.001)
	if _snap_left > 0.0:
		return
	_snap_left = 1.0 / SNAPSHOT_HZ
	for peer_id in _ready_peers:
		_snapshot.rpc_id(peer_id, build_snapshot(peer_id))
	_shots = PackedInt32Array()



func build_snapshot(peer_id: int) -> Array:
	var enemies: = PackedFloat32Array()
	for enemy in _level.registry.active:
		enemies.append_array([enemy.net_id, _catalog_index.get(enemy.data, 0), enemy.path_index, enemy.progress, 
			enemy.hp, enemy.max_hp, enemy.speed_multiplier, enemy.net_flags()])
	var money: Dictionary = {}
	if _level.wallets.has(peer_id):
		money[peer_id] = _level.wallet_of(peer_id).money
	var waves: WaveManager = _level.waves

	var income: int = _level.pvp_income if peer_id == _level.local_peer else 0
	var beams: = PackedFloat32Array()
	for child in _level.towers_root.get_children():
		var tower: = child as Tower
		if tower != null and tower.data.is_beam():
			beams.append_array([tower.net_id, tower.charge, 1.0 if tower.reloading else 0.0, 1.0 if tower.charging_held else 0.0])
	return [_level.session.lives, waves.current_index, int(waves.phase), waves.get_countdown(), Engine.time_scale, 
		money, enemies, _shots, income, _level.pvp_outgoing, waves.queued_extra.size(), 
		_level.beam_cooldown_left, beams]


@rpc("authority", "unreliable_ordered")
func _snapshot(snapshot: Array) -> void :
	if _level == null or _level.net_role != Level.NetRole.CLIENT or snapshot.size() < 8:
		return
	snapshots_received += 1
	_level.session.set_lives(int(snapshot[0]))
	_level.waves.mirror_state(int(snapshot[1]), int(snapshot[2]) as WaveManager.Phase, float(snapshot[3]))
	Engine.time_scale = clampf(float(snapshot[4]), 0.5, 3.0)
	_level.apply_net_money(snapshot[5])
	_apply_enemies(snapshot[6])
	if snapshot.size() >= 11:
		_level.apply_pvp_state(int(snapshot[8]), int(snapshot[9]), int(snapshot[10]))
	if snapshot.size() >= 12:
		_level.beam_cooldown_left = float(snapshot[11])
	if snapshot.size() >= 13:
		var beams: PackedFloat32Array = snapshot[12]
		for i in range(0, beams.size() - 3, 4):
			var beam_tower: Tower = _level.find_tower(int(beams[i]))
			if beam_tower != null:
				beam_tower.set_beam_state(beams[i + 1], beams[i + 2] > 0.5)
				beam_tower.charging_held = beams[i + 3] > 0.5
	var shots: PackedInt32Array = snapshot[7]
	for i in range(0, shots.size() - 1, 2):
		var tower: Tower = _level.find_tower(shots[i])
		if tower != null:
			tower.play_remote_attack(_level.registry.find_by_net_id(shots[i + 1]) if shots[i + 1] != 0 else null)


func _apply_enemies(data: PackedFloat32Array) -> void :
	var registry: EnemyRegistry = _level.registry
	var seen: Dictionary = {}
	for i in range(0, data.size() - ENEMY_FIELDS + 1, ENEMY_FIELDS):
		var id: int = int(data[i])
		var type_index: int = int(data[i + 1])
		if type_index < 0 or type_index >= _catalog.size() or _gone.has(id):
			continue
		seen[id] = true
		var enemy: Enemy = registry.find_by_net_id(id)
		if enemy == null:
			enemy = registry.spawn(_catalog[type_index], data[i + 3], 1.0, int(data[i + 2]))
			enemy.net_id = id
		enemy.net_apply(data[i + 3], data[i + 4], data[i + 5], data[i + 6], int(data[i + 7]))

	for enemy in registry.active.duplicate():
		if not seen.has(enemy.net_id):
			registry.remove_puppet(enemy)
