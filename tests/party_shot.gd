extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	var sp: Vector3 = main.party.spot
	match f:
		5:
			main.sky.set_hour(21.0)
			main.player.global_position = sp + Vector3(9, 3, 9)
			main.terrain.ensure_loaded(sp)
		120:
			main.ui.visible = false
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = sp + Vector3(12, 7, 12)
			main.cam_rig.look_at(sp)
		140:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/party.png")
			main.sky.set_hour(16.0)
		170:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/party_day.png")
			get_tree().quit()
