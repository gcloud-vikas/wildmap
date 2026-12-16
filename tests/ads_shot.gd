extends Node
var main
var f := 0
var shots := []
var i := 0
func _process(_d):
	f += 1
	if f == 5:
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		main.sky.set_hour(17.0)
		var A = main.ads
		var bb = A.spots.filter(func(s): return s.kind == "billboard")[0]
		shots.append(["billboard", bb.pos + bb.n * 22.0 + Vector3(0, 5, 0), bb.pos + Vector3(0, 6.5, 0)])
		var mu = A.spots.filter(func(s): return s.kind == "mural")[0]
		shots.append(["mural", mu.pos + mu.n * 28.0 + Vector3(0, 3, 0), mu.pos + Vector3(0, 5, 0)])
		var po = A.spots.filter(func(s): return s.kind == "poster")[0]
		shots.append(["posters", po.pos + po.n * 7.0 + Vector3(0, 1.4, 0), po.pos + Vector3(0, 1.8, 0)])
	if f >= 10 and i < shots.size():
		var sh: Array = shots[i]
		var st := (f - 10) % 60
		if st == 0:
			main.dialog.close()
			main.player.global_position = sh[2]
			main.terrain.ensure_loaded(sh[2])
			main.ads._t = 0.0
		if st == 20:
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = sh[1]
			main.cam_rig.look_at(sh[2])
		if st == 50:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/ad_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 20:
		get_tree().quit()
