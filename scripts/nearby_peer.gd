# A Godot MultiplayerPeer that runs over Google Nearby Connections (Bluetooth,
# BLE, Wi-Fi Direct; no internet, no router). Same star shape as ENet: the host
# is peer 1, everyone else talks only to the host, and Godot's SceneMultiplayer
# relays between clients. So net.gd works unchanged on top of it.
#
# The Android side is the WildmapNearby plugin (android/nearby). On anything
# but an Android build with the plugin, available() is false and the game
# offers Wi-Fi rooms only.
#
# Wire format (one Nearby BYTES payload per Godot packet):
#   [0] kind: 0 = game packet, 1 = "your peer id is" (host -> new client)
#   [1..4] for kind 1: the id (u32, little endian); for kind 0: nothing
#   rest:   the packet
extends MultiplayerPeerExtension

const SINGLETON := "WildmapNearby"

var nb: Object = null                  # the Android plugin singleton
var server := false
var _id := 0
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel := 0
var _refuse := false
var _in: Array = []                    # [from_id, PackedByteArray]
var _cur_from := 0
var ep_of := {}                        # peer id -> endpoint id
var id_of := {}                        # endpoint id -> peer id
var host_ep := ""                      # client: the host's endpoint

signal room_found(endpoint: String, room: String)
signal room_lost(endpoint: String)
signal failed(reason: String)


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


# plugin: the Android singleton (default), or a stand-in for tests.
func _init(plugin: Object = null) -> void:
	if plugin == null and available():
		plugin = Engine.get_singleton(SINGLETON)
	if plugin != null:
		nb = plugin
		nb.endpoint_found.connect(func(e, n): room_found.emit(e, n))
		nb.endpoint_lost.connect(func(e): room_lost.emit(e))
		nb.connected.connect(_on_connected)
		nb.disconnected.connect(_on_disconnected)
		nb.connect_failed.connect(func(_e, why): _fail("Couldn't join: %s" % why))
		nb.payload.connect(_on_payload)
		nb.error.connect(func(why): _fail(str(why)))


func permissions_ok() -> bool:
	return nb != null and nb.hasPermissions()


func ask_permissions() -> void:
	if nb != null:
		nb.requestPermissions()


func host(room: String) -> void:
	server = true
	_id = 1
	_status = MultiplayerPeer.CONNECTION_CONNECTED
	nb.startHosting(room)


func look_for_rooms(player_name: String) -> void:
	nb.startLooking(player_name)


func stop_looking() -> void:
	if nb != null:
		nb.stopLooking()


func join(endpoint: String) -> void:
	server = false
	_id = 0
	host_ep = endpoint
	_status = MultiplayerPeer.CONNECTION_CONNECTING
	nb.joinRoom(endpoint)


func _fail(why: String) -> void:
	failed.emit(why)
	if not server and _status == MultiplayerPeer.CONNECTION_CONNECTING:
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED


# ---------------------------------------------------------------- plugin events

func _on_connected(ep: String, _name: String) -> void:
	if server:
		if _refuse or id_of.size() >= 3:
			nb.kick(ep)
			return
		var pid := 2 + (randi() & 0x3fffffff)
		while ep_of.has(pid):
			pid = 2 + (randi() & 0x3fffffff)
		ep_of[pid] = ep
		id_of[ep] = pid
		var b := PackedByteArray([1, 0, 0, 0, 0])
		b.encode_u32(1, pid)
		nb.send(ep, b)
		peer_connected.emit(pid)
	elif ep == host_ep:
		id_of[ep] = 1
		ep_of[1] = ep
		# Wait for our id before saying "connected".


func _on_disconnected(ep: String) -> void:
	if not id_of.has(ep):
		return
	var pid: int = id_of[ep]
	id_of.erase(ep)
	ep_of.erase(pid)
	if server:
		peer_disconnected.emit(pid)
	else:
		_status = MultiplayerPeer.CONNECTION_DISCONNECTED
		peer_disconnected.emit(1)


func _on_payload(ep: String, data: PackedByteArray) -> void:
	if data.is_empty():
		return
	if data[0] == 1 and not server and ep == host_ep and data.size() >= 5:
		_id = data.decode_u32(1)
		_status = MultiplayerPeer.CONNECTION_CONNECTED
		peer_connected.emit(1)
		return
	if data[0] != 0 or not id_of.has(ep):
		return
	_in.append([id_of[ep], data.slice(1)])


# ---------------------------------------------------------------- MultiplayerPeer

func _get_available_packet_count() -> int:
	return _in.size()


func _get_packet_script() -> PackedByteArray:
	if _in.is_empty():
		return PackedByteArray()
	var p: Array = _in.pop_front()
	_cur_from = p[0]
	return p[1]


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if nb == null or _status != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var b := PackedByteArray([0])
	b.append_array(buffer)
	if server:
		if _target == 0:
			for pid in ep_of:
				nb.send(ep_of[pid], b)
		elif _target < 0:
			for pid in ep_of:
				if pid != -_target:
					nb.send(ep_of[pid], b)
		elif ep_of.has(_target):
			nb.send(ep_of[_target], b)
	elif host_ep != "":
		nb.send(host_ep, b)
	return OK


func _get_max_packet_size() -> int:
	return 32000


# Godot asks who sent the NEXT packet before it reads it.
func _get_packet_peer() -> int:
	return int(_in[0][0]) if not _in.is_empty() else _cur_from


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return 0


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_target_peer(peer: int) -> void:
	_target = peer


func _is_server() -> bool:
	return server


func _is_server_relay_supported() -> bool:
	return true


func _poll() -> void:
	pass


func _close() -> void:
	if nb != null:
		nb.stopAll()
	for pid in ep_of.keys():
		if server:
			peer_disconnected.emit(pid)
	ep_of.clear()
	id_of.clear()
	_in.clear()
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	server = false
	_id = 0


func _disconnect_peer(peer: int, _force: bool) -> void:
	if ep_of.has(peer):
		nb.kick(ep_of[peer])
		_on_disconnected(ep_of[peer])


func _get_unique_id() -> int:
	return _id


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable


func _is_refusing_new_connections() -> bool:
	return _refuse


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status
