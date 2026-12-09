class_name NetSession
extends Node







signal peer_joined(peer_id: int, info: Dictionary)
signal peer_left(peer_id: int)

signal joined(host_info: Dictionary)

signal join_failed(reason: String)

signal disconnected(reason: String)
signal match_requested(level_id: StringName)

signal hosts_changed(hosts: Array)

## Список игроков в комнате изменился (на хосте и у гостей).
signal peers_changed

const PORT: int = 24565
const DISCOVERY_PORT: int = 24566


const PROTOCOL: String = "last_beacon/8"
## Кооператив: хост + до 3 гостей = 4 игрока. Дуэль — только 1 на 1.
const MAX_GUESTS: int = 3
const MAX_PLAYERS: int = MAX_GUESTS + 1

const NAME_MAX: int = 16
const ANNOUNCE_INTERVAL: float = 1.0

const HOST_TTL: float = 3.5
const HOST_COLOR: = Palette.GOLD
const GUEST_COLOR: = Palette.GREEN_4
## Цвета игроков по слоту: 0 — хост, 1..3 — гости.
const SLOT_COLORS: Array[Color] = [Palette.GOLD, Palette.GREEN_4, Palette.SEA_3, Palette.FOG_3]

static var _slot_of: Dictionary = {}

enum Role{NONE, HOST, GUEST}

const MODE_COOP: = "coop"
const MODE_PVP: = "pvp"

var role: Role = Role.NONE

var in_match: bool = false
var match_mode: String = MODE_COOP
var player_name: String = ""

var peers: Dictionary = {}

var port: int = PORT
var discovery_port: int = DISCOVERY_PORT

var last_notice: String = ""

var _announce: PacketPeerUDP
var _listen: PacketPeerUDP
var _announce_left: float = 0.0
var _hosts: Dictionary = {}
var _clock: float = 0.0


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	if player_name.is_empty():
		var progress: = get_node_or_null(^"/root/Progress") as GameProgress
		player_name = display_name(progress.nickname if progress != null else "")
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	var progress_node: = get_node_or_null(^"/root/Progress") as GameProgress
	if progress_node != null:
		progress_node.progress_changed.connect(_on_progress_changed)


func _on_progress_changed() -> void :
	if role == Role.GUEST and not in_match and peers.has(1):
		send_loadout()
	elif role == Role.HOST and not in_match and not peers.is_empty():
		peers[1] = _local_info()
		peers[1]["slot"] = 0
		_broadcast_peers()
		peers_changed.emit()




static func clean_name(raw: String) -> String:
	var result: String = ""
	for i in range(raw.length()):
		var code: int = raw.unicode_at(i)
		var allowed: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90)\
		or (code >= 97 and code <= 122) or (code >= 1040 and code <= 1103)\
		or code == 1025 or code == 1105 or code == 32 or code == 45 or code == 95
		if allowed:
			result += raw[i]
	return result.strip_edges().left(NAME_MAX).strip_edges()



static func display_name(raw: String) -> String:
	var cleaned: String = clean_name(raw)
	return cleaned if not cleaned.is_empty() else "Игрок"


static func game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


func is_active() -> bool:
	return role != Role.NONE


func is_host() -> bool:
	return role == Role.HOST


func local_id() -> int:
	return multiplayer.get_unique_id() if is_active() else 1



func partner_id() -> int:
	if role == Role.GUEST:
		return 1
	for id in peers:
		if id != 1:
			return id
	return 0


func has_partner() -> bool:
	return partner_id() != 0


## Сколько игроков в комнате (включая себя).
func player_count() -> int:
	return maxi(peers.size(), 1)


## Все игроки, кроме себя.
func other_ids() -> Array:
	var me: int = local_id()
	var result: Array = []
	for id in peers:
		if int(id) != me:
			result.append(int(id))
	result.sort()
	return result


## Игроки по порядку слотов (хост первым).
func ordered_ids() -> Array:
	var result: Array = peers.keys()
	result.sort_custom( func(a: int, b: int) -> bool: return slot_of(a) < slot_of(b))
	return result


static func slot_of(peer_id: int) -> int:
	if peer_id == 1:
		return 0
	return int(_slot_of.get(peer_id, 1))


static func color_of(peer_id: int) -> Color:
	return SLOT_COLORS[clampi(slot_of(peer_id), 0, SLOT_COLORS.size() - 1)]


func _rebuild_slots() -> void :
	_slot_of.clear()
	for id in peers:
		_slot_of[int(id)] = int(peers[id].get("slot", 0 if int(id) == 1 else 1))


func _free_slot() -> int:
	var used: Dictionary = {}
	for id in peers:
		used[int(peers[id].get("slot", 0))] = true
	for slot in range(1, MAX_PLAYERS):
		if not used.has(slot):
			return slot
	return MAX_PLAYERS - 1


func name_of(peer_id: int) -> String:
	if peer_id == local_id():
		return player_name
	return str(peers.get(peer_id, {}).get("name", "Игрок"))



func loadout_of(peer_id: int) -> PackedStringArray:
	return peers.get(peer_id, {}).get("loadout", PackedStringArray())


func _local_info() -> Dictionary:
	var ids: = PackedStringArray()
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	if progress != null:
		for tower in progress.loadout():
			ids.append(String(tower.id))
	else:
		for id in GameProgress.DEFAULT_LOADOUT:
			ids.append(String(id))
	return {"name": player_name, "version": game_version(), "protocol": PROTOCOL, "loadout": ids}




func host() -> Error:
	leave()
	var peer: = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_GUESTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	peers = {1: _local_info()}
	peers[1]["slot"] = 0
	_rebuild_slots()
	_start_announce()
	return OK



## Возвращает "" если матч запущен, иначе причину отказа.
func start_match(level: LevelData, mode: String = MODE_COOP) -> String:
	if not is_host():
		return "Матч запускает хост"
	if mode == MODE_PVP and peers.size() != 2:
		return "Дуэль — только для двоих игроков"
	peers[1] = _local_info()
	for id in peers:
		if (peers[id].get("loadout", PackedStringArray()) as PackedStringArray).is_empty():
			return "У игрока «%s» пустой набор башен — нужна хотя бы одна башня" % name_of(int(id))
	peers[1]["slot"] = 0
	_broadcast_peers()
	_begin_match.rpc(String(level.id), mode)
	return ""


@rpc("authority", "call_local", "reliable")
func _begin_match(level_id: String, mode: String) -> void :
	in_match = true
	match_mode = MODE_PVP if mode == MODE_PVP else MODE_COOP
	_stop_announce()
	match_requested.emit(StringName(level_id))
	var progress: = get_node_or_null(^"/root/Progress") as GameProgress
	if progress != null and is_inside_tree() and get_parent() == get_tree().root:
		var level: LevelData = progress.find_level(StringName(level_id))
		if level != null:
			if match_mode == MODE_PVP:
				progress.start_pvp(level, true)
			else:
				progress.start_level(level, true)



func end_match() -> void :
	in_match = false
	if is_host() and peers.size() < MAX_PLAYERS:
		_start_announce()




func join(address: String, server_port: int = -1) -> Error:
	leave()
	var peer: = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address.strip_edges(), server_port if server_port > 0 else port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	role = Role.GUEST
	return OK


func _on_connected_to_server() -> void :
	_hello.rpc_id(1, _local_info())


@rpc("any_peer", "reliable")
func _hello(info: Dictionary) -> void :
	if not is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var reason: String = ""
	if str(info.get("protocol", "")) != PROTOCOL or str(info.get("version", "")) != game_version():
		reason = "Разные версии игры: у хоста %s, у вас %s" % [game_version(), str(info.get("version", "?"))]
	elif in_match:
		reason = "Хост уже играет"
	elif peers.size() >= MAX_PLAYERS:
		reason = "Комната заполнена (%d игрока)" % MAX_PLAYERS
	if not reason.is_empty():
		_reject.rpc_id(sender, reason)
		return
	var clean: = {
		"name": display_name(str(info.get("name", ""))), 
		"version": str(info.get("version", "")), 
		"loadout": _clean_loadout(info.get("loadout", PackedStringArray())), 
		"slot": _free_slot(), 
	}
	peers[sender] = clean
	_rebuild_slots()
	if peers.size() >= MAX_PLAYERS:
		_stop_announce()
	_welcome.rpc_id(sender, peers[1], sender)
	_broadcast_peers()
	peer_joined.emit(sender, clean)
	peers_changed.emit()


## Хост рассылает всем гостям актуальный список игроков (имена, слоты/цвета, наборы башен).
func _broadcast_peers() -> void :
	if not is_host():
		return
	for id in peers:
		if int(id) != 1:
			_sync_peers.rpc_id(int(id), peers)


@rpc("authority", "reliable")
func _sync_peers(all: Dictionary) -> void :
	var me: int = multiplayer.get_unique_id()
	var mine: Dictionary = peers.get(me, _local_info())
	var result: Dictionary = {}
	for id in all:
		var info: Dictionary = all[id]
		var clean: Dictionary = {
			"name": display_name(str(info.get("name", ""))), 
			"version": str(info.get("version", "")), 
			"loadout": _clean_loadout(info.get("loadout", PackedStringArray())), 
			"slot": clampi(int(info.get("slot", 1)), 0, MAX_PLAYERS - 1), 
		}
		if int(id) == me:
			clean["name"] = mine.get("name", player_name)
			clean["loadout"] = mine.get("loadout", clean.loadout)
		result[int(id)] = clean
	if not result.has(me):
		result[me] = mine
	peers = result
	_rebuild_slots()
	peers_changed.emit()


static func _clean_loadout(raw: Variant) -> PackedStringArray:
	var result: = PackedStringArray()
	if typeof(raw) != TYPE_PACKED_STRING_ARRAY and typeof(raw) != TYPE_ARRAY:
		return result
	for id in raw:
		if result.size() < GameProgress.LOADOUT_SIZE and GameProgress.find_tower(StringName(str(id))) != null\
		and not result.has(str(id)):
			result.append(str(id))
	return result


@rpc("authority", "reliable")
func _welcome(host_info: Dictionary, _your_id: int) -> void :
	var host_clean: Dictionary = host_info.duplicate()
	host_clean["name"] = display_name(str(host_info.get("name", "")))
	host_clean["slot"] = 0
	peers = {1: host_clean, multiplayer.get_unique_id(): _local_info()}
	_rebuild_slots()
	joined.emit(host_clean)


@rpc("authority", "reliable")
func _reject(reason: String) -> void :


	leave.call_deferred()
	join_failed.emit.call_deferred(reason)



func send_loadout() -> void :
	if role == Role.GUEST:
		_update_loadout.rpc_id(1, _local_info().loadout)


@rpc("any_peer", "reliable")
func _update_loadout(ids: PackedStringArray) -> void :
	var sender: int = multiplayer.get_remote_sender_id()
	if is_host() and peers.has(sender):
		peers[sender]["loadout"] = _clean_loadout(ids)
		_broadcast_peers()
		peers_changed.emit()




func leave() -> void :
	_stop_announce()
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = Role.NONE
	in_match = false
	peers.clear()
	_slot_of.clear()
	peers_changed.emit()


func _on_peer_connected(_id: int) -> void :
	pass


func _on_peer_disconnected(id: int) -> void :
	if not is_host():
		return
	var left_name: String = name_of(id)
	var was_known: bool = peers.erase(id)
	if was_known:
		_broadcast_peers()
		peer_left.emit(id)
		peers_changed.emit()
		if in_match:
			last_notice = "Игрок «%s» отключился" % left_name
			disconnected.emit(last_notice)
		else:
			_start_announce()


func _on_connection_failed() -> void :
	role = Role.NONE
	last_notice = "Не удалось подключиться. Проверьте IP и брандмауэр."
	join_failed.emit(last_notice)
	leave.call_deferred()


func _on_server_disconnected() -> void :
	var was_match: bool = in_match
	leave.call_deferred()
	last_notice = "Хост закрыл игру" if was_match else "Связь с хостом потеряна"
	disconnected.emit(last_notice)




func _start_announce() -> void :
	if _announce != null:
		return
	_announce = PacketPeerUDP.new()
	_announce.set_broadcast_enabled(true)
	_announce_left = 0.0


func _stop_announce() -> void :
	if _announce != null:
		_announce.close()
		_announce = null



func start_discovery() -> Error:
	stop_discovery()
	_listen = PacketPeerUDP.new()
	var err: Error = _listen.bind(discovery_port)
	if err != OK:
		_listen = null
	_hosts.clear()
	return err


func is_discovering() -> bool:
	return _listen != null


func stop_discovery() -> void :
	if _listen != null:
		_listen.close()
		_listen = null
	_hosts.clear()


func discovered_hosts() -> Array:
	var list: Array = _hosts.values()
	list.sort_custom( func(a: Dictionary, b: Dictionary) -> bool: return str(a.name) < str(b.name))
	return list


func _process(delta: float) -> void :
	_clock += delta
	if _announce != null:
		_announce_left -= delta
		if _announce_left <= 0.0:
			_announce_left = ANNOUNCE_INTERVAL
			var packet: PackedByteArray = JSON.stringify({
				"game": PROTOCOL, "name": player_name, "port": port, "version": game_version(), 
			}).to_utf8_buffer()
			for address in ["255.255.255.255", "127.0.0.1"]:
				_announce.set_dest_address(address, discovery_port)
				_announce.put_packet(packet)
	if _listen != null:
		var changed: bool = false
		while _listen.get_available_packet_count() > 0:
			var packet: PackedByteArray = _listen.get_packet()
			var ip: String = _listen.get_packet_ip()
			var data: Variant = JSON.parse_string(packet.get_string_from_utf8())
			if typeof(data) != TYPE_DICTIONARY or str(data.get("game", "")) != PROTOCOL:
				continue
			var key: String = "%s:%d" % [ip, int(data.get("port", PORT))]
			if not _hosts.has(key):
				changed = true
			_hosts[key] = {"ip": ip, "port": int(data.get("port", PORT)), "name": display_name(str(data.get("name", ""))), 
				"version": str(data.get("version", "")), "seen": _clock}
		for key in _hosts.keys():
			if _clock - float(_hosts[key].seen) > HOST_TTL:
				_hosts.erase(key)
				changed = true
		if changed:
			hosts_changed.emit(discovered_hosts())



static func local_addresses() -> PackedStringArray:
	var result: = PackedStringArray()
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return result
