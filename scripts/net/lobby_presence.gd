class_name LobbyPresence
extends Node









signal player_joined(id: String, player_name: String)
signal player_left(id: String)

const PROTOCOL: String = "last_beacon/lobby1"
const BASE_PORT: int = 24570
const PORT_SPAN: int = 4
const SEND_RATE: float = 10.0
const TTL: float = 3.0

enum Dir{DOWN, UP, RIGHT, LEFT}


var bound_port: int = -1
var local_id: String = ""
var player_name: String = "Игрок"

var players: Dictionary = {}

var base_port: int = BASE_PORT

var _socket: PacketPeerUDP
var _send_left: float = 0.0
var _clock: float = 0.0
var _state: Dictionary = {"x": 0.0, "y": 0.0, "d": Dir.DOWN, "m": false}


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	if local_id.is_empty():
		local_id = "%08x%08x" % [randi(), Time.get_ticks_usec() & 4294967295]
	start()


func start() -> void :
	stop()
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true)
	for offset in range(PORT_SPAN):
		if _socket.bind(base_port + offset) == OK:
			bound_port = base_port + offset
			break
	if bound_port < 0:
		push_warning("LobbyPresence: все порты %d..%d заняты — других игроков не будет видно" % [base_port, base_port + PORT_SPAN - 1])


func stop() -> void :
	if _socket != null:
		_socket.close()
		_socket = null
	bound_port = -1


func _exit_tree() -> void :
	stop()



func update_local(position: Vector2, dir: int, moving: bool) -> void :
	_state = {"x": roundf(position.x), "y": roundf(position.y), "d": dir, "m": moving}


func _process(delta: float) -> void :
	if _socket == null:
		return
	_clock += delta
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = 1.0 / SEND_RATE
		_broadcast()
	_receive()
	for id: String in players.keys():
		if _clock - float(players[id].seen) > TTL:
			players.erase(id)
			player_left.emit(id)


func _broadcast() -> void :
	var packet: = {"game": PROTOCOL, "id": local_id, "name": player_name}
	packet.merge(_state)
	var bytes: PackedByteArray = JSON.stringify(packet).to_utf8_buffer()
	for address in ["255.255.255.255", "127.0.0.1"]:
		for offset in range(PORT_SPAN):
			var port: int = base_port + offset
			if address == "127.0.0.1" and port == bound_port:
				continue
			_socket.set_dest_address(address, port)
			_socket.put_packet(bytes)


func _receive() -> void :
	while _socket.get_available_packet_count() > 0:
		var data: Variant = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY or str(data.get("game", "")) != PROTOCOL:
			continue
		var id: String = str(data.get("id", "")).left(32)
		if id.is_empty() or id == local_id:
			continue
		var pos: = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var entry: Dictionary = players.get(id, {})
		var is_new: bool = entry.is_empty()
		entry.name = NetSession.display_name(str(data.get("name", "")))
		entry.pos = pos
		entry.dir = clampi(int(data.get("d", 0)), 0, 3)
		entry.moving = bool(data.get("m", false))
		entry.seen = _clock
		players[id] = entry
		if is_new:
			player_joined.emit(id, entry.name)
