extends Node
# Pictures of sitting in the open world: you on a street bench, and the diners in
# the café. Also measures where the seated player's lowest point and hips are
# against the bench's seat (feet on the ground, hips on the wood).
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --tscript=sit_world_shot
# Pictures go to /tmp/sitw/.
var main
var f := 0
var seat
var cam: Camera3D
func _aim(pos: Vector3, at: Vector3) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 50.0
		get_tree().root.add_child(cam)
	cam.global_position = pos
	cam.look_at(at)
	cam.make_current()
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var p = main.player
	if f == 5:
		DirAccess.make_dir_recursive_absolute("/tmp/sitw")
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(13.0)
		var best = null
		var bd := 1e9
		for s in main.world.seats:
			var d: float = (s.pos as Vector3).distance_to(p.global_position)
			if d < bd:
				bd = d
				best = s
		seat = best
		p.global_position = (seat.stand as Vector3) + Vector3.UP * 0.1
	if f == 30:
		p._start_sit()
	if f == 70:
		print("SITW player y=%.3f seat=%.3f" % [p.global_position.y, (seat.pos as Vector3).y])
		main.ui.visible = false
		main.cam_rig.set_target(null)
		var fw: Vector3 = Basis(Vector3.UP, seat.yaw) * Vector3(0, 0, -1)
		var side: Vector3 = Basis(Vector3.UP, seat.yaw) * Vector3(1, 0, 0)
		var at: Vector3 = p.global_position + Vector3.UP * 0.75
		_aim(at + fw * 1.3 + side * 1.0 + Vector3.UP * 0.15, at + Vector3.DOWN * 0.2)
	if f == 80:
		get_viewport().get_texture().get_image().save_png("/tmp/sitw/bench.png")
		var side2: Vector3 = Basis(Vector3.UP, seat.yaw) * Vector3(1, 0, 0)
		var at2: Vector3 = p.global_position + Vector3.UP * 0.6
		_aim(at2 + side2 * 1.8, at2)
	if f == 90:
		get_viewport().get_texture().get_image().save_png("/tmp/sitw/bench_side.png")
		p._do_sit(0.0)
		main.ui.visible = true
		main.interiors.enter("cafe", p.global_position, Vector3.FORWARD, {"name": "Cafe"})
	if f == 130:
		main.ui.visible = false
		if main.dialog.has_method("close"):
			main.dialog.close()
		main.cam_rig.set_target(null)
		var o: Vector3 = main.interiors.ORIGIN
		_aim(o + Vector3(-1.9, 1.1, -0.4), o + Vector3(-4.0, 0.45, -1.5))
	if f == 140:
		get_viewport().get_texture().get_image().save_png("/tmp/sitw/cafe.png")
		get_tree().quit()
