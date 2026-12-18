extends Node
# Pictures of beach-goers: Paradise Beach and a seaside village beach.
var main
var f := 0
var shots: Array = []
var i := 0
var st := 0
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
		main.sky.set_hour(12.0)
		var L = main.landmarks
		var b := Basis(Vector3.UP, L.paradise.yaw)
		var pp: Vector3 = L.paradise.pos
		shots.append([pp + b * Vector3(0, 0, 18), pp + b * Vector3(-4, 8, 2)])
		shots.append([pp + b * Vector3(6, 0, 18), pp + b * Vector3(10, 3, 12)])
		for v in main.terrain.villages:
			if (v.sea as Vector2).length() > 0.5:
				var cp: Vector3 = L.village_shore(v)
				var s3 := Vector3(v.sea.x, 0, v.sea.y)
				shots.append([cp - s3 * 7.0, cp - s3 * 22.0 + Vector3(0, 7, 0) + Vector3(-s3.z, 0, s3.x) * 8.0])
				if shots.size() >= 4:
					break
		return
	if f < 6:
		return
	if i >= shots.size():
		print("BEACH walkers %d" % main.landmarks._walkers.size())
		get_tree().quit()
		return
	st += 1
	var look_at: Vector3 = shots[i][0]
	var from: Vector3 = shots[i][1]
	if st == 1:
		main.terrain.ensure_loaded(look_at)
		main.player.global_position = Vector3(look_at.x, main.terrain.height(look_at.x, look_at.z) + 0.2, look_at.z) + (from - look_at).normalized() * 3.0
		main.player.set_physics_process(false)
		main.player.visible = false
		main.ui.visible = false
	if st > 1:
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = from
		main.cam_rig.look_at(Vector3(look_at.x, main.terrain.height(look_at.x, look_at.z) + 0.5, look_at.z))
	if st == 120 and i in [0, 2]:
		# close-up of a face-down sunbather (bare back) near this spot
		var best = null
		var bd := 60.0
		var pool: Array = main.landmarks._tourists.duplicate()
		for k in main.landmarks._village_beach:
			pool.append_array(main.landmarks._village_beach[k])
		for hm in pool:
			if is_instance_valid(hm) and hm is Node3D and hm.has_method("animate") and hm.rotation.x < -1.0:
				var dd: float = hm.global_position.distance_to(look_at)
				if dd < bd:
					bd = dd
					best = hm
		if best != null:
			shots[i][0] = best.global_position
			shots[i][1] = best.global_position + Vector3(2.2, 2.0, 2.2)
	if st == 199:
		var nv := 0
		for k in main.landmarks._village_beach:
			nv += main.landmarks._village_beach[k].size()
		print("BEACH shot %d tourists %d village %d walkers %d hour %.1f" % [i, main.landmarks._tourists.size(), nv, main.landmarks._walkers.size(), main.sky.hour])
	if st == 200:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/beach_%d.png" % i)
		i += 1
		st = 0
