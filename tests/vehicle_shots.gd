# Renders bikes and the helicopter: -- --vehicle-shots <dir>
extends Node

var main
var out_dir := "/tmp/vshots"
var f := 0
var bike


func _process(_d: float) -> void:
	f += 1
	var p = main.player
	var cam = main.cam_rig
	var ui = main.ui
	match f:
		2:
			ui.visible = false
			main.teleport(main.world.spawn_point + Vector3(30, 0, 34))
		10:
			main.spawn_vehicle("superbike")
			bike = main._spawned_cars[-1]
			bike.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), p.global_position + Vector3(0, 0.6, 3))
			p.global_position = bike.global_position + Vector3(1.8, 0, 0)
		30:
			p._try_enter_vehicle()
		35:
			ui.test_move = Vector2(0.6, 0.5)
			cam.pitch = -0.15
		90:
			cam.yaw = atan2(-bike.global_basis.z.x, -bike.global_basis.z.z) + 1.9
		100:
			_save("1_superbike_ride")
			ui.test_move = Vector2.ZERO
			ui.test_held["jump"] = true
		160:
			ui.test_held["jump"] = false
			p._exit_vehicle()
		170:
			main.spawn_vehicle("heli")
			p.global_position = main._spawned_cars[-1].global_position + Vector3(2.5, 0.5, 0)
		180:
			p._try_enter_vehicle()
		185:
			ui.test_held["jump"] = true
		260:
			ui.test_held["jump"] = false
			ui.test_move = Vector2(0.3, 1)
			cam.pitch = -0.3
		330:
			_save("2_heli_flight")
			get_tree().quit()


func _save(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
	print("saved ", n)
