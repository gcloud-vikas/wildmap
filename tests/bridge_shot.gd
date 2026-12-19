extends Node
# Pictures of the big suspension bridge (west main road).
var main
var f := 0
var views := [
	[Vector3(-3300, 40, 150), Vector3(-3417, 12, 0)],
	[Vector3(-3260, 6, 0), Vector3(-3417, 8, 0)],
	[Vector3(-3420, 4, 80), Vector3(-3417, 14, 0)],
	[Vector3(-3600, 70, -160), Vector3(-3417, 5, 0)],
]
var i := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		# --views=fx,fy,fz,tx,ty,tz;...  (default: the west bridge)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--views="):
				views = []
				for part in a.substr(8).split(";"):
					var v := part.split(",")
					views.append([Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5]))])
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		main.sky.set_hour(15.0)
		main.player.visible = false
	if f > 10 and i < views.size():
		var st := (f - 10) % 90
		if st == 1:
			main.player.global_position = views[i][0] + Vector3(0, -30, 0)
			main.terrain.ensure_loaded(views[i][1])
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = views[i][0]
			main.cam_rig.look_at(views[i][1])
		if st == 85:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/bridge_%d.png" % i)
			i += 1
	if i >= views.size():
		get_tree().quit()
