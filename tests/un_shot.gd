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
		main.sky.set_hour(16.0)
		var A = main.ads
		var bf = A.spots.filter(func(s): return s.ad == "needleworks" and s.kind == "mural" and s.w == 12.0)[0]
		shots.append(["facade", bf.pos + bf.n * 22.0 + Vector3(0, -2.0, 0), bf.pos + Vector3(0, -2.5, 0)]); print("FAC ", bf.pos, bf.n)
		var bb = A.spots.filter(func(s): return s.ad == "needleworks" and s.kind == "billboard")
		if bb.size() > 0:
			shots.append(["billboard", bb[0].pos + bb[0].n * 18.0 + Vector3(0, 5, 0), bb[0].pos + Vector3(0, 6.7, 0)])
		var mv = A.spots.filter(func(s): return s.ad == "vi6" and s.kind == "billboard")[0]
		shots.append(["vi", mv.pos + mv.n * 16.0 + Vector3(0, 5, 0), mv.pos + Vector3(0, 6.7, 0)])
		var pl = main.landmarks.playhouse
		var pn := Vector3(-sin(pl.yaw), 0, -cos(pl.yaw)) * -1.0
		shots.append(["playhouse", pl.logo + Vector3(sin(pl.yaw), 0, cos(pl.yaw)) * 22.0 + Vector3(0, -3, 0), pl.logo])
		shots.append(["inside", null, null])
		shots.append(["inside_l", null, -1.0])
		shots.append(["inside_r", null, 1.0])
	if f >= 10 and i < shots.size():
		var sh: Array = shots[i]
		var st := (f - 10) % 70
		if st == 0:
			main.dialog.close()
			if sh[1] == null:
				if main.interiors.current != "boutique":
					var shop = main.life.shops.filter(func(s): return s.type == "boutique")[0]
					main.interiors.enter("boutique", shop.door, shop.front, {"name": shop.name})
			else:
				main.player.global_position = sh[2] + Vector3(0, -4, 0)
				main.terrain.ensure_loaded(sh[2])
				main.ads._t = 0.0
		if st == 30:
			main.dialog.close()
			main.cam_rig.set_target(null)
			if sh[1] == null:
				var o: Vector3 = main.interiors.ORIGIN
				main.player.visible = false
				if sh[2] == null:
					main.cam_rig.global_position = o + Vector3(0, 1.8, -4.6)
					main.cam_rig.look_at(o + Vector3(0, 1.6, 3.0))
				else:
					main.cam_rig.global_position = o + Vector3(-sh[2] * 1.0, 1.5, -0.2)
					main.cam_rig.look_at(o + Vector3(sh[2] * 5.8, 1.1, -0.2))
			else:
				main.cam_rig.global_position = sh[1]
				main.cam_rig.look_at(sh[2])
		if st == 60:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/un_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 20:
		get_tree().quit()
