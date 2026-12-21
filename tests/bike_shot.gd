extends Node
# The motorbikes in a row (street, dirt, super, street from behind). env AT="x,y,z" moves the camera.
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
		var types := ["bike", "dirtbike", "superbike", "bike"]
		var base: Vector3 = main.world.spawn_point + Vector3(-12, 0.6, -8)
		for i in types.size():
			var c = C.new()
			c.vtype = types[i]
			c.body_color = [Color("e53935"), Color("1e88e5"), Color("fdd835"), Color("ffffff"), Color("ff7043"), Color("43a047"), Color("eceff1"), Color("8e24aa")][i]
			main.add_child(c)
			c.global_position = base + Vector3(i * 2.4, 0, 0)
			c.rotation.y = 1.3 if i < 3 else -0.5
			c.freeze = true
		main.player.global_position = base + Vector3(0, 0, 40)
	if f == 60:
		var base: Vector3 = main.world.spawn_point + Vector3(-12, 0.6, -8)
		var cam := Camera3D.new()
		cam.fov = 40.0
		main.add_child(cam)
		var at := OS.get_environment("AT")
		cam.global_position = base + (Vector3(3.6, 1.5, 4.6) if at == "" else str_to_var("Vector3(" + at + ")"))
		cam.look_at(Vector3(cam.global_position.x, base.y + 0.6, base.z))
		cam.current = true
	if f == 120:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/bikes.png")
		get_tree().quit()
