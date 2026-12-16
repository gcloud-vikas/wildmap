# Local multiplayer over Wi-Fi or a phone hotspot (no internet needed).
# One phone hosts a room, up to 3 friends join. Each player sees the others
# walking, driving, emoting; you can share numbers, teleport to each other,
# and do moments together (wave, high five, hug, dance, and kiss with your
# partner). Each phone runs its own traffic and people; the host's clock and
# weather are shared.
#
# Rooms are found automatically by a broadcast on the local network; if a
# network blocks that, join by typing the host's IP address.
# On Android builds with the Nearby plugin there is also "Nearby" rooms:
# Bluetooth / Wi-Fi Direct, no router or hotspot needed (scripts/nearby_peer.gd).
extends Node

const PORT := 47800
const DISCOVERY_PORT := 47801
const MAX_PLAYERS := 4
const Humanoid = preload("res://scripts/humanoid.gd")
const CAR = preload("res://scripts/car.gd")
const NearbyPeer = preload("res://scripts/nearby_peer.gd")

var main
var peer: MultiplayerPeer
var nearby = null            # one NearbyPeer, reused (its plugin signals connect once)
var near_rooms := {}         # endpoint -> {name, seen}
var via_nearby := false
var hosting := false
var room_name := ""
var players := {}            # peer id -> {name, number, look, female, node, car, pos, ...}
var rooms := {}              # ip -> {name, players, seen}
var friends := {}            # number -> {name, close, partner}
var _udp: PacketPeerUDP
var _listen: PacketPeerUDP
var _bcast_t := 0.0
var _send_t := 0.0


func online() -> bool:
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func(): main.ui.toast("Joined the room!"); _hello())
	multiplayer.connection_failed.connect(func(): main.ui.toast("Couldn't join the room"); leave())
	multiplayer.server_disconnected.connect(func(): main.ui.toast("The host left the room"); leave())


# ---------------------------------------------------------------- rooms

func nearby_ok() -> bool:
	return NearbyPeer.available()


func _nearby() -> Object:
	if nearby == null and nearby_ok():
		nearby = NearbyPeer.new()
		nearby.room_found.connect(func(e, n): near_rooms[e] = {"name": n, "seen": Time.get_ticks_msec()})
		nearby.room_lost.connect(func(e): near_rooms.erase(e))
		nearby.failed.connect(func(why):
			if main != null:
				main.ui.toast(str(why))
				if main.diag != null:
					main.diag.log_event("nearby: %s" % why))
	return nearby


# Android asks once for "Nearby devices" (or location on older phones).
func _nearby_ready() -> bool:
	var n = _nearby()
	if n == null:
		return false
	if not n.permissions_ok():
		n.ask_permissions()
		main.ui.toast("Allow \"Nearby devices\", then tap again")
		return false
	return true


func host_nearby() -> bool:
	if not _nearby_ready():
		return false
	leave()
	room_name = "%s's island" % main.profile.player_name
	nearby.host(room_name)
	peer = nearby
	multiplayer.multiplayer_peer = peer
	hosting = true
	via_nearby = true
	main.ui.toast("Room open nearby: %s" % room_name)
	return true


func look_nearby() -> void:
	if nearby_ok() and not online() and _nearby_ready():
		nearby.look_for_rooms(main.profile.player_name)


func join_nearby(endpoint: String) -> void:
	if not _nearby_ready():
		return
	leave()
	nearby.join(endpoint)
	peer = nearby
	multiplayer.multiplayer_peer = peer
	hosting = false
	via_nearby = true
	main.ui.toast("Joining %s..." % near_rooms.get(endpoint, {}).get("name", "the room"))


func local_ip() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"


func host() -> bool:
	leave()
	var ep := ENetMultiplayerPeer.new()
	peer = ep
	var err := ep.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		peer = null
		main.ui.toast("Couldn't open a room (error %d)" % err)
		return false
	multiplayer.multiplayer_peer = peer
	hosting = true
	room_name = "%s's island" % main.profile.player_name
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	main.ui.toast("Room open: %s (%s)" % [room_name, local_ip()])
	return true


func join(ip: String) -> bool:
	leave()
	var ec := ENetMultiplayerPeer.new()
	peer = ec
	var err := ec.create_client(ip, PORT)
	if err != OK:
		peer = null
		main.ui.toast("Couldn't connect (error %d)" % err)
		return false
	multiplayer.multiplayer_peer = peer
	hosting = false
	main.ui.toast("Joining %s..." % ip)
	return true


func leave() -> void:
	for id in players.keys():
		_remove_player(id)
	players.clear()
	if peer != null:
		peer.close()
	peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	hosting = false
	via_nearby = false
	if _udp != null:
		_udp.close()
		_udp = null


func start_listening() -> void:
	rooms.clear()
	if _listen != null:
		return
	_listen = PacketPeerUDP.new()
	var err := _listen.bind(DISCOVERY_PORT)
	if err != OK:
		_listen = null


func stop_listening() -> void:
	if _listen != null:
		_listen.close()
		_listen = null


func _process(delta: float) -> void:
	if main == null:
		return
	# Host: tell the local network the room is open.
	if hosting and _udp != null:
		_bcast_t -= delta
		if _bcast_t <= 0.0:
			_bcast_t = 1.0
			var msg := "WILDMAP|%s|%d" % [room_name, players.size() + 1]
			_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
			_udp.put_packet(msg.to_utf8_buffer())
	# Looking for rooms.
	if _listen != null:
		while _listen.get_available_packet_count() > 0:
			var pkt := _listen.get_packet().get_string_from_utf8()
			var ip := _listen.get_packet_ip()
			var bits := pkt.split("|")
			if bits.size() >= 3 and bits[0] == "WILDMAP" and ip != local_ip():
				rooms[ip] = {"name": bits[1], "players": int(bits[2]), "seen": Time.get_ticks_msec()}
	if not online():
		return
	# Send my state 10 times a second.
	_send_t -= delta
	if _send_t <= 0.0:
		_send_t = 0.1
		var p = main.player
		var drive_t := ""
		var vt := Transform3D()
		if p.is_driving():
			drive_t = p.vehicle.vtype
			vt = p.vehicle.global_transform
		_state.rpc(p.global_position, p.facing, p.human.mode, p.human.overlay, drive_t, vt, main.interiors.current)
		if hosting:
			_clock.rpc(main.sky.hour, main.sky.weather)
	for id in players:
		_animate_remote(players[id], delta)


# ---------------------------------------------------------------- players

func _on_peer_connected(id: int) -> void:
	players[id] = {"name": "Player", "number": "", "look": {}, "node": null, "car": null, "pos": Vector3.ZERO, "facing": 0.0, "mode": "idle", "overlay": "", "vt": "", "inside": ""}
	_hello_to(id)


func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		main.ui.toast("%s left" % players[id].name)
	_remove_player(id)
	players.erase(id)


func _remove_player(id: int) -> void:
	if not players.has(id):
		return
	for k in ["node", "car"]:
		var n = players[id].get(k)
		if n != null and is_instance_valid(n):
			n.queue_free()
		players[id][k] = null


func _hello() -> void:
	for id in multiplayer.get_peers():
		_hello_to(id)


func _hello_to(id: int) -> void:
	_intro.rpc_id(id, main.profile.player_name, main.profile.number(), main.avatar.to_save(), main.avatar.look)


@rpc("any_peer", "reliable")
func _intro(pname: String, number: String, idx: Dictionary, look: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		_on_peer_connected(id)
	var pl: Dictionary = players[id]
	pl.name = pname
	pl.number = number
	pl.look = look
	if pl.node != null and is_instance_valid(pl.node):
		pl.node.queue_free()
	var hm = Humanoid.new()
	main.add_child(hm)
	hm.build(look)
	var tag := Label3D.new()
	tag.text = pname
	tag.font_size = 48
	tag.pixel_size = 0.006
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 8
	tag.position = Vector3(0, 2.25, 0)
	tag.modulate = Color("80deea")
	hm.add_child(tag)
	pl.node = hm
	main.ui.toast("%s joined" % pname)


@rpc("any_peer", "unreliable_ordered")
func _state(pos: Vector3, facing: float, mode: String, overlay: String, vtype: String, vt: Transform3D, inside: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var pl: Dictionary = players[id]
	pl.pos = pos
	pl.facing = facing
	pl.mode = mode
	pl.overlay = overlay
	pl.inside = inside
	if vtype != pl.vt:
		if pl.car != null and is_instance_valid(pl.car):
			pl.car.queue_free()
		pl.car = null
		pl.vt = vtype
		if vtype != "" and vtype != "heli":
			var c = CAR.new()
			c.vtype = vtype
			c.ai = true
			c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			c.freeze = true
			main.add_child(c)
			pl.car = c
	pl.vt_xf = vt


@rpc("authority", "unreliable_ordered")
func _clock(hour: float, weather: String) -> void:
	if absf(main.sky.hour - hour) > 0.2:
		main.sky.hour = hour
	if main.sky.weather != weather:
		main.sky.set_weather(weather)


func _animate_remote(pl: Dictionary, delta: float) -> void:
	var hm = pl.node
	if hm == null or not is_instance_valid(hm):
		return
	# Only show people who are in the same place as you (outside, or the same room).
	var same: bool = pl.inside == main.interiors.current
	hm.visible = same
	if pl.car != null and is_instance_valid(pl.car):
		pl.car.visible = same
		var xf: Transform3D = pl.get("vt_xf", pl.car.global_transform)
		pl.car.global_transform = pl.car.global_transform.interpolate_with(xf, 1.0 - exp(-12.0 * delta))
		hm.visible = same and (pl.car.is_bike or pl.car.is_open)
		if hm.visible:
			hm.global_transform = pl.car.seat_transform()
			hm.mode = "ride"
	else:
		hm.global_position = hm.global_position.lerp(pl.pos, 1.0 - exp(-12.0 * delta))
		if hm.global_position.distance_to(pl.pos) > 30.0:
			hm.global_position = pl.pos
		hm.rotation.y = lerp_angle(hm.rotation.y, pl.facing, 1.0 - exp(-12.0 * delta))
		hm.mode = pl.mode
	if pl.overlay != hm.overlay:
		if pl.overlay == "":
			hm.clear()
		else:
			hm.hold(pl.overlay)
	hm.animate(delta)


# ---------------------------------------------------------------- together

func nearest_player(r := 3.0) -> int:
	var pp: Vector3 = main.player.global_position
	var best := -1
	var bd := r
	for id in players:
		var hm = players[id].node
		if hm != null and is_instance_valid(hm) and hm.visible:
			var d: float = hm.global_position.distance_to(pp)
			if d < bd:
				bd = d
				best = id
	return best


func is_friend(id: int) -> bool:
	return friends.has(players[id].number)


func is_partner(id: int) -> bool:
	return friends.has(players[id].number) and friends[players[id].number].get("partner", false)


func player_menu(id: int) -> void:
	var pl: Dictionary = players[id]
	var rows: Array = []
	if not is_friend(id):
		rows.append({"label": "Share my number", "sub": main.profile.number(), "call": func():
			_share.rpc_id(id, main.profile.player_name, main.profile.number())
			main.ui.toast("Sent your number to %s" % pl.name)
			main.dialog.close()})
	rows.append({"label": "Wave", "call": func(): _together(id, "wave")})
	rows.append({"label": "High five", "call": func(): _together(id, "high_five")})
	rows.append({"label": "Hug", "enabled": is_friend(id), "call": func(): _together(id, "hug")})
	rows.append({"label": "Dance together", "call": func(): _together(id, "dance2")})
	if is_friend(id) and main.avatar.can_date(pl.look.get("female", false)):
		if is_partner(id):
			rows.append({"label": "Slow dance", "call": func(): _together(id, "slow_dance")})
			rows.append({"label": "Kiss", "call": func(): _together(id, "kiss")})
		else:
			rows.append({"label": "Ask to be your partner", "call": func():
				_ask_partner.rpc_id(id, main.profile.player_name, main.profile.number())
				main.ui.toast("Asked %s..." % pl.name)
				main.dialog.close()})
	rows.append({"label": "Bye", "call": func(): main.dialog.close()})
	main.dialog.open(pl.name, rows, pl.number + ("   ♥ partner" if is_partner(id) else ("   friend" if is_friend(id) else "")))


func _together(id: int, anim: String) -> void:
	main.dialog.close()
	var len := 6.0 if anim in ["slow_dance", "dance2"] else 2.0
	main.player.human.play(anim, len)
	_moment.rpc_id(id, anim, len)


@rpc("any_peer", "reliable")
func _moment(anim: String, len: float) -> void:
	main.player.human.play(anim, len)


@rpc("any_peer", "reliable")
func _share(pname: String, number: String) -> void:
	friends[number] = {"name": pname, "close": 10, "partner": false}
	main.ui.toast("%s shared their number: %s" % [pname, number])
	if not _shared_back.has(number):
		_shared_back[number] = true
		_share.rpc_id(multiplayer.get_remote_sender_id(), main.profile.player_name, main.profile.number())


var _shared_back := {}


@rpc("any_peer", "reliable")
func _ask_partner(pname: String, number: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	main.dialog.open(pname, [
		{"label": "Yes ♥", "call": func():
			if friends.has(number):
				friends[number].partner = true
			_partner_yes.rpc_id(from, main.profile.number())
			main.ui.toast("You and %s are together ♥" % pname)
			main.dialog.close()},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], "%s asks you to be their partner." % pname)


@rpc("any_peer", "reliable")
func _partner_yes(number: String) -> void:
	if friends.has(number):
		friends[number].partner = true
		main.ui.toast("%s said yes ♥" % friends[number].name)


func teleport_to(id: int) -> void:
	var hm = players[id].node
	if hm != null and is_instance_valid(hm):
		main.teleport(hm.global_position + Vector3(2, 0.5, 0))


func to_save() -> Dictionary:
	return {"friends": friends.duplicate(true)}


func from_save(d) -> void:
	var f = d.get("friends", {}) if d is Dictionary else {}
	friends = f.duplicate(true) if f is Dictionary else {}


# ---------------------------------------------------------------- menu

func room_menu(back: Callable) -> void:
	var rows: Array = []
	if online():
		rows.append({"label": "In room: %s" % (room_name if hosting else "joined"), "sub": ("%d players · nearby (Bluetooth / Wi-Fi Direct)" % (players.size() + 1)) if via_nearby else ("%d players · your IP %s" % [players.size() + 1, local_ip()]), "enabled": false})
		for id in players:
			var pid: int = id
			rows.append({"label": players[id].name, "sub": players[id].number, "call": func():
				main.dialog.close()
				teleport_to(pid)
				if main.in_menu:
					main.exit_menu()})
		rows.append({"label": "Leave the room", "call": func():
			leave()
			room_menu(back)})
	else:
		if nearby_ok():
			rows.append({"label": "Host a nearby room", "sub": "Bluetooth / Wi-Fi Direct: phones close by, no Wi-Fi needed", "call": func():
				if host_nearby():
					room_menu(back)})
		rows.append({"label": "Host a Wi-Fi room", "sub": "Friends on the same Wi-Fi or your hotspot can join", "call": func():
			if host():
				room_menu(back)})
		start_listening()
		look_nearby()
		for ep in near_rooms:
			var rep: String = ep
			rows.append({"label": "Join %s" % near_rooms[ep].name, "sub": "Nearby (Bluetooth / Wi-Fi Direct)", "color": Color("1565c0"), "call": func():
				stop_listening()
				join_nearby(rep)
				main.dialog.close()
				if main.in_menu:
					main.exit_menu()})
		var now := Time.get_ticks_msec()
		for ip in rooms:
			if now - int(rooms[ip].seen) < 4000:
				var rip: String = ip
				rows.append({"label": "Join %s" % rooms[ip].name, "sub": "%s · %d player(s)" % [ip, rooms[ip].players], "color": Color("00695c"), "call": func():
					stop_listening()
					join(rip)
					main.dialog.close()
					if main.in_menu:
						main.exit_menu()})
		rows.append({"label": "Refresh", "sub": "Looking for rooms nearby...", "call": func(): room_menu(back)})
		rows.append({"label": "Join by IP address", "call": func():
			main.text_input.ask("Host's IP address", "192.168.", func(t: String):
				if t != "":
					stop_listening()
					join(t)
					if main.in_menu:
						main.exit_menu()
				else:
					room_menu(back))})
	rows.append({"label": "Back", "call": func():
		stop_listening()
		if nearby != null and not online():
			nearby.stop_looking()
		back.call()})
	main.dialog.big_title = false
	main.dialog.transparent = false
	main.dialog.open("Play together", rows, ("Nearby rooms: phones close together, Bluetooth on. Wi-Fi rooms: same Wi-Fi or one phone's hotspot." if nearby_ok() else "Everyone on the same Wi-Fi, or connected to one phone's hotspot.") + "\nNo internet needed. Up to 4 players.")
