extends Node
# Top-down pictures of road junctions and bends (rounded corners check).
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
		var T = main.terrain
		var seen := []
		for k in T._junctions:
			var p := Vector3(k.x * 0.5, 0, k.y * 0.5)
			if T._city_k(p.x, p.z) > 0.3:
				continue
			var far := true
			for q in seen:
				if q.distance_to(p) < 600.0:
					far = false
			if far:
				seen.append(p)
		for q in seen.slice(0, 8):
			pts.append(Vector3(q.x, T.height(q.x, q.z), q.z))
		print("CORNERS arcs %d, shots %d" % [T.corner_arcs.size(), pts.size()])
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
	var p: Vector3 = pts[i]
	if st == 1:
		main.terrain.ensure_loaded(p)
		main.player.global_position = p + Vector3(0, 30, 0)
		main.player.set_physics_process(false)
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = p + Vector3(0, 75, 8)
		main.cam_rig.look_at(p)
	if st == 70:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/cn_%02d.png" % i)
		i += 1
		st = 0
