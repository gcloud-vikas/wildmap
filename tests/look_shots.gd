extends Node
# Fixed views to compare the look before / after visual changes:
# --tag=name saves /tmp/fshots/look_<tag>_<n>.png
var main
var f := 0
var tag := "x"
var views := [
	# [camera, look at, hour]
	[Vector3(30, 4, -2330), Vector3(0, 2, -2380), 14.0],        # Pinewood village
	[Vector3(-1450, 30, -3080), Vector3(-1550, 15, -3200), 13.0], # Frostpeak hills
	[Vector3(12, 2.2, 30), Vector3(0, 1.5, 0), 15.0],             # city park / street
	[Vector3(6, 1.8, -2370), Vector3(-6, 1.4, -2390), 11.0],      # Pinewood close: houses, trees, fence
	[Vector3(-3260, 20, 60), Vector3(-3417, 10, 0), 16.0],         # red bridge, river
	[Vector3(3680, 30, 300), Vector3(3830, 6, 380), 17.0],         # Port Marlin bridge, beach
	[Vector3(-2300, 12, 2700), Vector3(-2350, 3, 2750), 12.0],     # desert town
	[Vector3(2000, 14, 1440), Vector3(2000, 2, 1500), 10.0],       # farm
	[Vector3(-2700, 3, -1440), Vector3(-2700, 4, -1500), 14.0],    # forest (Timber Camp)
	[Vector3(2440, 6, -1740), Vector3(2400, 2.5, -1800), 15.0],    # Elk Ridge village close
	[Vector3(-560, 3, 760), Vector3(-600, 3, 700), 11.0],          # meadow with trees
	[Vector3(-1300, 2.5, -1150), Vector3(-1330, 3, -1200), 13.0],  # forest close
	[Vector3(-2050, 2.5, 2300), Vector3(-2090, 2.5, 2260), 13.0],  # desert close
]
var i := 0
var st := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--tag="):
				tag = a.substr(6)
			if a.begins_with("--only="):
				views = [views[int(a.substr(7))]]
			if a.begins_with("--shape="):
				# force a graphics shape level (0 blocks, 1 low-poly, 2 ultra) and rebuild
				preload("res://scripts/mesh_builder.gd").shape = int(a.substr(8))
				main.terrain.rebuild_all()
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		return
	if f < 6:
		return
	if i >= views.size():
		get_tree().quit()
		return
	st += 1
	var v: Array = views[i]
	if st == 1:
		main.sky.set_hour(v[2])
		main.terrain.ensure_loaded(v[1])
		main.terrain.ensure_loaded(v[0])
		main.player.global_position = v[1] + Vector3(4, 0, 4)
		main.player.global_position.y = main.terrain.height(main.player.global_position.x, main.player.global_position.z) + 0.2
		main.player.set_physics_process(false)
		main.cam_rig.set_target(null)
	if st > 1:
		# heights in the list are above the ground there
		var T = main.terrain
		var c: Vector3 = v[0]
		var t: Vector3 = v[1]
		c.y += maxf(T.height(c.x, c.z), T.SEA)
		t.y += maxf(T.height(t.x, t.z), T.SEA)
		main.sky.set_hour(v[2])
		main.cam_rig.global_position = c
		main.cam_rig.look_at(t)
	if st == 150:
		print("LOOK view %d tris %d draws %d" % [i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/look_%s_%d.png" % [tag, i])
		i += 1
		st = 0
