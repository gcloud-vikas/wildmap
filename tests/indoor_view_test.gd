extends Node
# Inside any place you must never see the sea or the sky, and the try-on
# camera must stay inside the room so you can see yourself.
# For each room: stand at every station (wardrobe, shop counters...), open the
# try-on preview, check the camera is inside the walls, the sea is hidden and
# the backdrop is a plain colour. Saves one picture per room.
var main
var f := 0
var kinds := ["home", "clothes", "boutique", "mall", "life", "cafe", "pub", "hospital", "gun"]
var k := 0
var st := 0
var spots: Array = []
var si := 0
var bad := 0
var checked := 0


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(14.0)
	if f < 20:
		return
	if k >= kinds.size():
		# Leaving puts the world back.
		main.interiors.leave()
		var ok_out: bool = main.cam_rig.cam.environment == null and main.water.visible
		print("after leaving: sea back=", ok_out)
		if not ok_out:
			bad += 1
		print("checked %d spots, %d bad" % [checked, bad])
		print("INDOOR_VIEW " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
		return
	st += 1
	if st == 1:
		main.dialog.close()
		main.avatar_preview = false
		var info := {"name": kinds[k].to_upper()}
		main.interiors.enter(kinds[k], Vector3(0, 0, 0), Vector3(0, 0, 1), info)
		spots = [main.player.global_position]
		for s in main.interiors.stations:
			spots.append((s[0] as Vector3) + Vector3(0, 0.05, 0))
		si = 0
	elif st >= 5 and si < spots.size():
		var ph := (st - 5) % 6
		if ph == 0:
			main.preview_avatar(false)
			main.player.global_position = spots[si]
			main.player.facing = randf() * TAU
		elif ph == 2:
			main.preview_avatar(true)
		elif ph == 4:
			var c: Vector3 = main.cam_rig.global_position
			var inside: bool = main.interiors.clamp_inside(c, 0.0).distance_to(c) < 0.01
			var env = main.cam_rig.cam.environment
			var plain: bool = env != null and env.background_mode == Environment.BG_COLOR
			var sea_hidden: bool = not main.water.visible
			checked += 1
			if not (inside and plain and sea_hidden):
				bad += 1
				print("BAD ", kinds[k], " spot ", si, " cam ", c - main.interiors.ORIGIN, " inside=", inside, " plain=", plain, " sea_hidden=", sea_hidden)
			if si == spots.size() - 1 or (kinds[k] == "home" and si == 0):
				pass
			if si == 0 or (kinds[k] == "home" and str(main.interiors.stations[si - 1][2]).contains("WARD")):
				get_viewport().get_texture().get_image().save_png("/tmp/fshots/iv_%s_%d.png" % [kinds[k], si])
			si += 1
	elif si >= spots.size():
		main.preview_avatar(false)
		k += 1
		st = 0
