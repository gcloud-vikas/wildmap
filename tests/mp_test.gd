# Two-instance multiplayer check: run one with  -- --mp-host  and one with
#   -- --mp-join  on the same machine; each prints what it sees and quits.
extends Node

var main
var t := 0.0
var role := ""


func _process(delta: float) -> void:
	t += delta
	if t > 3.0 and t - delta <= 3.0:
		if role == "host":
			main.net.host()
		else:
			main.net.join("127.0.0.1")
	if role == "join" and fmod(t, 2.0) < delta and t > 5.0 and not main.net.online() and t < 12.0:
		main.net.join("127.0.0.1")
	if t > 4.0 and role == "join":
		main.player.global_position = main.world.spawn_point + Vector3(5, 1, 5)
	if t > (19.0 if role == "host" else 16.0):
		var n: int = main.net.players.size()
		var seen := ""
		for id in main.net.players:
			var pl: Dictionary = main.net.players[id]
			seen += "%s@%s " % [pl.name, str(pl.node.global_position.snapped(Vector3.ONE)) if pl.node != null else "none"]
		print("MP %s: online=%s players=%d %s" % [role, main.net.online(), n, seen])
		get_tree().quit()
