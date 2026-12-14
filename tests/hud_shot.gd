extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	var p = main.player
	match f:
		5:
			main.sky.set_hour(11.0)
			main.traffic.count = 8
			var b = main.world.parking_bays[3]
			var d: Vector3 = b[1]
			var c: Vector3 = main.world._nearest_road_axis(b[0])
			main.teleport(c + d * 12.0)
			main.cam_rig.yaw = atan2(d.x, d.z)
		60:
			main.teleport(main.world.hospital_point + Vector3(0.6, 0, 1.2))
			main.people._spawn("priya", main.world.hospital_point + Vector3(1.8, 0.3, 1.5))
			main.cam_rig.pitch = -0.5
		90:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/hud.png")
			get_tree().quit()
		40:
			main.cam_rig.pitch = -0.45
		55:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/parking.png")
