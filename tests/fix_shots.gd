# Renders the scenes from Vikas's bug report: -- --fix-shots
extends Node

var main
var out_dir := "/tmp/fshots"
var f := 0
var bike
var car


func _process(_d: float) -> void:
	f += 1
	var p = main.player
	var cam = main.cam_rig
	var ui = main.ui
	var P = main.people
	match f:
		2:
			DirAccess.make_dir_recursive_absolute(out_dir)
			ui.visible = false
			main.traffic.count = 0
			main.teleport(main.world.spawn_point + Vector3(30, 0, 34))
			main.sky.set_hour(12.0)
		10:
			# A traffic bike with its rider.
			bike = load("res://scripts/car.gd").new()
			bike.vtype = "bike"
			bike.ai = true
			bike.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			bike.freeze = true
			main.add_child(bike)
			bike.global_transform = Transform3D(Basis.looking_at(Vector3.LEFT, Vector3.UP), p.global_position + Vector3(0, 0.03, 4))
			var h = load("res://scripts/humanoid.gd").new()
			main.add_child(h)
			h.build({})
			h.mode = "ride"
			h.global_transform = bike.seat_transform()
			cam.set_target(bike)
			cam.yaw = 1.2
			cam.pitch = -0.25
		40:
			_save("1_traffic_bike")
			bike.queue_free()
			# A parked bike from the city spawns.
			var pb = null
			for v in get_tree().get_nodes_in_group("vehicles"):
				if v.get("is_bike") and not v.ai:
					if pb == null or v.global_position.distance_to(p.global_position) < pb.global_position.distance_to(p.global_position):
						pb = v
			print("parked bike ", pb.vtype, " at ", pb.global_position, " freeze=", pb.freeze, " sleeping=", pb.sleeping)
			main.teleport(pb.global_position + Vector3(3, 0, 3))
			cam.set_target(pb)
			cam.yaw = 0.8
			cam.pitch = -0.3
		41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58:
			pass
		59:
			_save("0_parked_bike")
			cam.set_target(p)
			# Partner riding in an open car.
			P.know("riya", true)
			P.rel.riya.close = 90
			P.rel.riya.partner = true
			P.follow("riya")
			car = main.story._make_vehicle("convertible", p.global_position + Vector3(3, 0.6, 0))
		60:
			p.global_position = car.global_position + Vector3(1.5, 0, 0)
			p._try_enter_vehicle()
		80:
			cam.yaw = atan2(-car.global_basis.z.x, -car.global_basis.z.z) + 2.3
			cam.pitch = -0.35
		110:
			_save("2_open_car_passenger")
			p._exit_vehicle()
		130:
			P.moment("riya", "hug")
			cam.yaw = p.facing + 1.6
			cam.pitch = -0.1
		150:
			_save("3_hug")
			# Partner walking along behind.
			ui.test_move = Vector2(0, 1)
		230:
			cam.yaw = p.facing + PI
			cam.pitch = -0.2
		240:
			_save("4_follow_walk")
			ui.test_move = Vector2.ZERO
			main.interiors.enter("mall", main.world.spawn_point, Vector3.BACK, {"name": "Mall"})
		260:
			# Walk at the door and look back.
			p.global_position = main.interiors.ORIGIN + Vector3(0.5, 0.3, -main.interiors._room_size.z / 2.0 + 0.6)
			cam.yaw = 0.0
			cam.pitch = -0.2
		300:
			_save("5_interior_door")
			ui.test_move = Vector2(0, -1)
		360:
			print("inside after pushing into the door: ", p.global_position - main.interiors.ORIGIN)
			_save("6_after_push")
			get_tree().quit()


func _save(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
	print("saved ", n)
