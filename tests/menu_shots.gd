# Screenshots of the home screen, character creator, shop, home and jobs:
#   godot --path . --rendering-driver opengl3 -- --menu-shots
extends Node

var main
var f := 0
var out := "/tmp/mshots"


func _process(_d: float) -> void:
	f += 1
	match f:
		90:
			_save("1_home_screen")
			main.new_game()
		140:
			main.dialog.rows[3].call.call()
			main.dialog.rows[1].call.call()
		170:
			_save("2_character_creator")
			main.dialog.rows[main.dialog.rows.size() - 1].call.call()
		180:
			main.money = 4000
			main.teleport(main.life.shops[0].door)
		230:
			main.life.activate()
		240:
			_save("3_gun_shop")
			main.dialog.close()
			main.teleport(main.life.homes[0].door)
		290:
			main.cam_rig.yaw = main.player.facing + PI * 0.75
		300:
			_save("4_home_for_sale")
			main.life.activate()
		310:
			_save("5_buy_home")
			main.dialog.close()
			main.phone.show_phone()
			main.phone.open_app(main.phone.HOME[0][5])
		320:
			_save("6_jobs")
			main.dialog.rows[1].call.call()
		380:
			_save("7_job_running")
			main.menu.pause()
		390:
			_save("8_pause")
			get_tree().paused = false
			get_tree().quit()


func _save(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)
