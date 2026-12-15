extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	match f:
		20:
			main.interiors.enter("home", main.player.global_position, Vector3.FORWARD, {"id": main.life.homes[0].id})
		50:
			main.ui.visible = false
			main.cam_rig.set_target(null)
			var o: Vector3 = main.interiors.ORIGIN
			main.cam_rig.global_position = o + Vector3(1.0, 2.6, 1.5)
			main.cam_rig.look_at(o + Vector3(4.5, 0.4, -2.5))
		60:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/home.png")
			get_tree().quit()
