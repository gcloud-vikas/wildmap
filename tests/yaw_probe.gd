extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f == 10:
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		var o: Vector3 = main.world.spawn_point + Vector3(6, 0, 6)
		var H = preload("res://scripts/humanoid.gd")
		for k in 2:
			var h = H.new()
			main.add_child(h)
			h.build({"top": 0, "shirt": Color("e53935") if k == 0 else Color("1e88e5"), "hair_style": 0})
			h.global_position = main.people._ground(o + Vector3(-0.8 + k * 1.6, 0, 0))
			h.rotation.y = 0.0 if k == 0 else PI
			h.mode = "sit_bench" if false else "idle"
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = o + Vector3(0, 1.6, 4.0)
		main.cam_rig.look_at(o + Vector3(0, 1.2, 0))
	if f == 39:
		main.dialog.close()
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/yaw.png")
		get_tree().quit()
