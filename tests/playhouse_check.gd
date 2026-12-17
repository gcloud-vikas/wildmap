extends Node
# Playhouse: lamp beside (not in) the gate; kids on clear ground, solid.
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var L = main.landmarks
	var pl = L.playhouse
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(12.0)
		main.teleport(pl.pos + Vector3(0, 0, 24))
	if f == 120:
		var kids: Array = L._kids.filter(func(k): return is_instance_valid(k) and k.has_method("animate"))
		var bodies: Array = L._kids.filter(func(k): return is_instance_valid(k) and k is StaticBody3D)
		var space = main.get_world_3d().direct_space_state
		var inside := 0
		for k in kids:
			var q := PhysicsPointQueryParameters3D.new()
			q.position = k.global_position + Vector3(0, 0.6, 0)
			for hit in space.intersect_point(q, 8):
				if not (hit.collider in bodies):
					inside += 1
		print("PLAY kids=%d bodies=%d kids inside something=%d" % [kids.size(), bodies.size(), inside])
		# walk the player into a kid on the ground
		var k0 = kids[kids.size() - 1]
		main.player.global_position = k0.global_position + Vector3(2.5, 0.2, 0)
		set_meta("k0", k0)
		set_meta("ok", inside == 0 and bodies.size() == kids.size())
	if f > 120 and f < 300:
		var k0 = get_meta("k0")
		var dir: Vector3 = (k0.global_position - main.player.global_position)
		dir.y = 0
		main.player.velocity = Vector3(dir.normalized().x * 3.0, main.player.velocity.y, dir.normalized().z * 3.0)
		main.player.move_and_slide()
	if f == 300:
		var k0 = get_meta("k0")
		var d := Vector2(main.player.global_position.x - k0.global_position.x, main.player.global_position.z - k0.global_position.z).length()
		print("PLAY player stopped %.2f m from the kid" % d)
		set_meta("ok", get_meta("ok") and d > 0.3)
		if DisplayServer.get_name() != "headless":
			main.player.visible = false
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = pl.pos + Vector3(-6, 9, 32)
			main.cam_rig.look_at(pl.pos + Vector3(0, 0, 8))
	if f == 340:
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/playhouse.png")
		print("PLAY: ", "PASS" if get_meta("ok") else "FAIL")
		get_tree().quit()
