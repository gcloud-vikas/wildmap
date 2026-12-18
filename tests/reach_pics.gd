extends Node
# Pictures of entrance problems found by reach_audit: --at=x,y,z,fx,fz;...
var main
var f := 0
var pts: Array = []
var i := 0
var st := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--at="):
				for part in a.substr(5).split(";"):
					var v := part.split(",")
					pts.append([Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), 0, float(v[4]))])
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(13.0)
		main.ui.visible = false
		return
	if f < 6:
		return
	if i >= pts.size():
		get_tree().quit()
		return
	st += 1
	var p: Vector3 = pts[i][0]
	var fr: Vector3 = pts[i][1]
	if st == 1:
		main.terrain.ensure_loaded(p)
		main.player.global_position = p + fr * 12.0 + Vector3(0, 30, 0)
		main.player.set_physics_process(false)
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = p + fr * 9.0 + Vector3(0, 5.0, 0) + fr.cross(Vector3.UP) * 3.0
		main.cam_rig.look_at(p + Vector3(0, 1.0, 0))
	if st == 60:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/rp_%02d.png" % i)
		i += 1
		st = 0
