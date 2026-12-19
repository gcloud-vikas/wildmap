extends Node
# A row of cars to look at (one of each kind), in the park.
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		main.sky.set_hour(14.0)
		var C = preload("res://scripts/car.gd")
		var types := ["sedan", "sports", "taxi", "police", "supercar", "muscle", "van", "hypercar"]
		var base: Vector3 = main.world.spawn_point + Vector3(-12, 0.6, -8)
		for i in types.size():
			var c = C.new()
			c.vtype = types[i]
			c.body_color = [Color("e53935"), Color("1e88e5"), Color("fdd835"), Color("ffffff"), Color("ff7043"), Color("43a047"), Color("eceff1"), Color("8e24aa")][i]
			main.add_child(c)
			c.global_position = base + Vector3(i * 3.2, 0, 0)
			c.rotation.y = 0.6
			c.freeze = true
		main.player.global_position = base + Vector3(0, 0, 20)
	if f == 60:
		var base: Vector3 = main.world.spawn_point + Vector3(-12, 0.6, -8)
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = base + Vector3(11, 4.5, 11)
		main.cam_rig.look_at(base + Vector3(11, 0.5, 0))
	if f == 120:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/cars.png")
		get_tree().quit()
