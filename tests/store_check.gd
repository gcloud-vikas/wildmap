extends Node
# Needleworks store: shopkeeper and mannequins facing, close-ups of the clothes.
var main
var f := 0
var shots := []
var i := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f > 5 and main.dialog.is_open:
		main.dialog.close()
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.ui.visible = false
		main.sky.set_hour(14.0)
		var shop = main.life.shops.filter(func(s): return s.type == "boutique")[0]
		main.interiors.enter("boutique", shop.door, shop.front, {"name": shop.name})
		var o: Vector3 = main.interiors.ORIGIN
		shots = [
			["keeper", o + Vector3(0, 1.6, 0.6), o + Vector3(0, 1.4, 3.7)],
			["sweater", o + Vector3(-4.3, 1.5, 3.4), o + Vector3(-5.8, 1.2, 2.2)],
			["mhoodie", o + Vector3(4.3, 1.5, -2.0), o + Vector3(5.8, 1.2, -1.1)],
			["tux", o + Vector3(4.3, 1.5, -3.6), o + Vector3(5.8, 1.2, -2.75)],
		]
	if f > 60 and i < shots.size():
		var st := (f - 60) % 30
		if st == 1:
			main.dialog.close()
			main.player.visible = false
			main.cam_rig.set_target(null)
			main.cam_rig.global_position = shots[i][1]
			main.cam_rig.look_at(shots[i][2])
		if st == 25:
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/sc_%s.png" % shots[i][0])
			i += 1
	if i >= shots.size() and f > 70:
		get_tree().quit()
