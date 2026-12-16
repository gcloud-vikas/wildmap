extends Node
var main
var f := 0
var shots := []
var i := 0
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		var L = main.landmarks
		var b := Basis(Vector3.UP, L.playhouse.yaw)
		shots.append(["playhouse", L.playhouse.pos + b * Vector3(10, 10, 32), L.playhouse.pos + b * Vector3(0, 3, -6)])
		shots.append(["logo", L.playhouse.pos + b * Vector3(0, 9, 14), L.playhouse.logo])
		var b2 := Basis(Vector3.UP, L.school.yaw)
		shots.append(["school", L.school.pos + b2 * Vector3(0, 9, 24), L.school.pos + b2 * Vector3(0, 2, -6)])
		main.sky.set_hour(11.0)
		main.game_day = 3
		main.ui.visible = false
	if f >= 10 and i < shots.size():
		var sh: Array = shots[i]
		var st := (f - 10) % 90
		if st == 0:
			main.player.global_position = sh[2] + Vector3(0, 2, 0)
			main.terrain.ensure_loaded(sh[2])
		if st == 40:
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = sh[1]
			main.cam_rig.look_at(sh[2])
		if st == 80:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/k_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 20:
		get_tree().quit()
