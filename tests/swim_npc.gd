extends Node
# You swim off the beach with a wanted level and a partner following: nobody
# on foot may end up in the water.
var main
var f := 0
var t := 0.0
func _physics_process(d):
	f += 1
	if f == 10:
		main.story._t = 9999.0
		var L = main.landmarks
		var bb := Basis(Vector3.UP, L.paradise.yaw)
		var pp: Vector3 = L.paradise.pos
		var shore: Vector3 = main.story._shore(Vector2(pp.x, pp.z), false)
		var sea: Vector3 = main.story._shore(Vector2(pp.x, pp.z), true)
		main.teleport(sea)
		main.people.know("riya", true)
		main.people.follow("riya")
		main.npcs.set_wanted(2)
		for k in 4:
			var c = main.npcs.spawn("cop", shore + Vector3(k * 2.0 - 3.0, 1, -6), -1, "pistol")
			c.attack(main.player)
	if f > 10:
		t += d
	if f > 10 and t > 15.0:
		var wet := 0
		var n := 0
		for npc in get_tree().get_nodes_in_group("npcs"):
			n += 1
			if main.terrain.is_water(npc.global_position.x, npc.global_position.z):
				wet += 1
		var fw := 0
		for id in main.people.followers:
			var hm = main.people._nodes.get(id)
			if hm and main.terrain.is_water(hm.global_position.x, hm.global_position.z):
				fw += 1
		print("SWIM CHECK player_swimming=%s npcs=%d in_water=%d followers_in_water=%d" % [main.player.is_swimming(), n, wet, fw])
		get_tree().quit()
