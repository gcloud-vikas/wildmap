extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f == 5:
		main.papps.set_airplane(true)
		main.sky.set_hour(11.0)
		main.ui.visible = false
		var sp: Vector3 = main.world.spawn_point
		main.player.global_position = sp + Vector3(0, 0.5, 2)
		main.landmarks._sl_t = 0.0
	if f == 40:
		var sp2: Vector3 = main.world.spawn_point
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = sp2 + Vector3(0, 4.0, 16.0)
		main.cam_rig.look_at(sp2 + Vector3(0, 0.8, 6.0))
	if f == 70:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/street_park.png")
		main.sky.set_weather("rain")
		main.sky.set_hour(16.0)
		for n in get_tree().get_nodes_in_group("npcs"):
			n._rain_on = false
	if f == 130:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/street_rain.png")
		get_tree().quit()
