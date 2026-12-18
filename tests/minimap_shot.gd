extends Node
# Pictures of the minimap in different places (river, forest, coast, city).
var main
var f := 0
var spots := [Vector3(-3300, 0, -40), Vector3(1800, 0, -2200), Vector3(0, 0, 60), Vector3(-1500, 0, 2600)]
var i := 0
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
		main.sky.set_hour(13.0)
	if f > 10 and i < spots.size():
		var st := (f - 10) % 150
		if st == 1:
			var p: Vector3 = spots[i]
			main.terrain.ensure_loaded(p)
			main.teleport(Vector3(p.x, main.terrain.ground_height(p.x, p.z) + 1.0, p.z))
		if st == 140:
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/fshots/mm_%d.png" % i)
			i += 1
	if i >= spots.size():
		get_tree().quit()
