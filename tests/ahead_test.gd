extends Node
# Marker far away -> its land is built ahead, then teleporting there needs no building.
var main
var f := 0
var dest := Vector3(-1800, 0, 1500)
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var T = main.terrain
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.nav.set_destination(dest)
	if f == 5 or f % 60 == 0:
		var c := Vector2i(floori(dest.x / T.CHUNK), floori(dest.z / T.CHUNK))
		var ready := 0
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var h = T._chunks.get(c + Vector2i(dx, dz), null)
				if h != null and h.collide:
					ready += 1
		print("AHEAD f=%d jobs=%d chunks=%d ready_at_marker=%d/9" % [f, T.pending_jobs(), T._chunks.size(), ready])
		if ready == 9 or f > 2400:
			var t0 := Time.get_ticks_usec()
			main.teleport(dest)
			print("AHEAD teleport took %.1f ms (ready %d/9)" % [(Time.get_ticks_usec() - t0) / 1000.0, ready])
			get_tree().quit()
