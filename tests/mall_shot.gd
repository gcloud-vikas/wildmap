extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var I = main.interiors
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		var kind: String = OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "mall"
		var shop = main.life.shops.filter(func(s): return s.type == kind)[0]
		I.enter(kind, shop.door, shop.front, {"name": shop.name})
	if f == 100:
		main.dialog.close()
		main.player.visible = false
		main.cam_rig.set_target(null)
		main.cam_rig.arm.spring_length = 0.0
		var sz: Vector3 = I._room_size
		main.cam_rig.global_position = I.ORIGIN + Vector3(0, 2.0, -sz.z / 2.0 + 1.0)
		main.cam_rig.look_at(I.ORIGIN + Vector3(0, 2.4, sz.z / 2.0))
	if f == 130:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/b1.png")
		var sz: Vector3 = I._room_size
		main.cam_rig.global_position = I.ORIGIN + Vector3(-sz.x / 2.0 + 2.0, I.UPPER_Y + 1.7, -sz.z / 2.0 + 2.0)
		main.cam_rig.look_at(I.ORIGIN + Vector3(sz.x / 4.0, 1.0, sz.z / 4.0))
	if f == 160:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/b2.png")
		get_tree().quit()
