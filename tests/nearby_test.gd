extends Node
# Two "phones" in one process: a fake Nearby plugin per phone, wired together,
# each with its own SceneMultiplayer. Checks hosting, finding, joining, ids,
# RPCs both ways, a third phone and leaving. godot --headless --path . -- --tscript=nearby_test
const NearbyPeer = preload("res://scripts/nearby_peer.gd")
var main
var results := []

class Fake extends Object:
	signal endpoint_found(e: String, n: String)
	signal endpoint_lost(e: String)
	signal connected(e: String, n: String)
	signal disconnected(e: String)
	signal connect_failed(e: String, why: String)
	signal payload(e: String, data: PackedByteArray)
	signal error(why: String)
	var me := ""
	var net: Dictionary          # shared: name -> Fake, "adv" -> {name: room}
	var links := {}
	func hasPermissions() -> bool: return true
	func requestPermissions() -> void: pass
	func startHosting(room: String) -> void: net.adv[me] = room
	func startLooking(_n: String) -> void:
		for k in net.adv:
			endpoint_found.emit.call_deferred(k, net.adv[k])
	func stopLooking() -> void: pass
	func joinRoom(e: String) -> void:
		var h: Fake = net[e]
		links[e] = true
		h.links[me] = true
		h.connected.emit.call_deferred(me, me)
		connected.emit.call_deferred(e, e)
	func send(e: String, d: PackedByteArray) -> void:
		if links.has(e):
			net[e].payload.emit.call_deferred(me, d)
	func kick(e: String) -> void:
		if links.has(e):
			links.erase(e)
			net[e].links.erase(me)
			net[e].disconnected.emit.call_deferred(me)
			disconnected.emit.call_deferred(e)
	func stopAll() -> void:
		net.adv.erase(me)
		for e in links.keys():
			kick(e)
	func maxPacket() -> int: return 32768

class Phone extends Node:
	var got := []
	@rpc("any_peer", "reliable")
	func hello(t: String) -> void:
		got.append([multiplayer.get_remote_sender_id(), t])

func _ok(n: String, c: bool, info := "") -> void:
	results.append([n, c, info])

func _ready() -> void:
	_run.call_deferred()

func _phone(name: String, net: Dictionary) -> Array:
	var f := Fake.new()
	f.me = name
	f.net = net
	net[name] = f
	var root := Node.new()
	root.name = name
	add_child(root)
	var ph := Phone.new()
	ph.name = "P"
	root.add_child(ph)
	var sm := SceneMultiplayer.new()
	get_tree().set_multiplayer(sm, root.get_path())
	var np = NearbyPeer.new(f)
	return [f, root, ph, sm, np]

func _wait(n := 10) -> void:
	for i in n:
		await get_tree().process_frame

func _run() -> void:
	var net := {"adv": {}}
	var A := _phone("A", net)
	var B := _phone("B", net)
	var C := _phone("C", net)
	var found := []
	B[4].room_found.connect(func(e, n): found.append([e, n]))
	A[4].host("Vikas's island")
	A[3].multiplayer_peer = A[4]
	_ok("host is peer 1 and connected", A[3].get_unique_id() == 1 and A[4].get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	B[4].look_for_rooms("Asha")
	await _wait()
	_ok("client finds the room by name", found.size() == 1 and found[0][1] == "Vikas's island", str(found))
	var joined := [false]
	B[3].connected_to_server.connect(func(): joined[0] = true)
	B[4].join("A")
	B[3].multiplayer_peer = B[4]
	await _wait(20)
	_ok("client joins and gets its own id", joined[0] and B[3].get_unique_id() > 1, "id %d" % B[3].get_unique_id())
	_ok("host sees the client", A[3].get_peers().has(B[3].get_unique_id()), str(A[3].get_peers()))
	B[2].rpc_id(1, "hello", "hi host")
	await _wait(10)
	_ok("client -> host RPC", A[2].got.size() == 1 and A[2].got[0][1] == "hi host" and A[2].got[0][0] == B[3].get_unique_id(), str(A[2].got))
	A[2].rpc("hello", "hi all")
	await _wait(10)
	_ok("host -> client RPC", B[2].got.size() == 1 and B[2].got[0][0] == 1, str(B[2].got))
	C[4].join("A")
	C[3].multiplayer_peer = C[4]
	await _wait(20)
	_ok("third phone joins", C[3].get_unique_id() > 1 and A[3].get_peers().size() == 2)
	await _wait(10)
	_ok("clients see each other (relay)", B[3].get_peers().has(C[3].get_unique_id()) and C[3].get_peers().has(B[3].get_unique_id()), "B %s C %s" % [B[3].get_peers(), C[3].get_peers()])
	C[2].rpc_id(B[3].get_unique_id(), "hello", "hi B")
	await _wait(15)
	_ok("client -> client RPC through the host", B[2].got.size() == 2 and B[2].got[1][0] == C[3].get_unique_id(), str(B[2].got))
	var big := "x".repeat(20000)
	B[2].rpc_id(1, "hello", big)
	await _wait(10)
	_ok("20 KB packet arrives", A[2].got.size() == 2 and String(A[2].got[1][1]).length() == 20000)
	var left := [false]
	A[3].peer_disconnected.connect(func(_id): left[0] = true)
	C[4].close()
	await _wait(10)
	_ok("leaving tells the host", left[0] and A[3].get_peers().size() == 1, str(A[3].get_peers()))
	var gone := [false]
	B[3].server_disconnected.connect(func(): gone[0] = true)
	A[4].close()
	await _wait(10)
	_ok("host closing tells clients", gone[0])
	var fails := 0
	for r in results:
		print(("PASS  " if r[1] else "FAIL  ") + r[0] + ("  (" + str(r[2]) + ")" if str(r[2]) != "" else ""))
		if not r[1]:
			fails += 1
	print("NEARBY RESULT: %d/%d" % [results.size() - fails, results.size()])
	get_tree().quit(1 if fails else 0)
