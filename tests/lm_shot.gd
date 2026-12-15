extends Node
var main
var f := 0
var shots := []
var i := 0
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		var L = main.landmarks
		var b := Basis(Vector3.UP, L.paradise.yaw)
		shots.append(["paradise", L.paradise.pos + b * Vector3(-30, 25, -45), L.paradise.pos + b * Vector3(0, 0, 15)])
		var b2 := Basis(Vector3.UP, L.marina.yaw)
		shots.append(["marina", L.marina.pos + b2 * Vector3(-25, 18, -20), L.marina.pos + b2 * Vector3(0, 0, 25)])
		var b3 := Basis(Vector3.UP, L.airport.yaw)
		shots.append(["airport", L.airport.pos + b3 * Vector3(-90, 45, -110), L.airport.pos + b3 * Vector3(0, 0, 10)])
		main.sky.set_hour(12.0)
		main.ui.visible = false
		print("SEA ", main.terrain.SEA, " paradise ", L.paradise.pos, " h at +40z ", main.terrain.height((L.paradise.pos + b * Vector3(0,0,40)).x, (L.paradise.pos + b * Vector3(0,0,40)).z))
		print("launch h ", main.terrain.height(L.marina.launch.x, L.marina.launch.z))
	if f >= 10 and i < shots.size():
		var sh: Array = shots[i]
		var st := (f - 10) % 90
		if st == 0:
			main.player.global_position = sh[2] + Vector3(0, 2, 0)
			main.terrain.ensure_loaded(sh[2])
			main.landmarks._t = 0.0
		if st == 40:
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = sh[1]
			main.cam_rig.look_at(sh[2])
		if st == 80:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/lm_%s.png" % sh[0])
			i += 1
	if i >= shots.size() and f > 20:
		get_tree().quit()
