# Renders a few views to PNG for a visual check. Run with a display:
#   godot --path . --rendering-driver opengl3 -- --shots <out_dir>
extends Node

var main
var out_dir := "/tmp/shots"
var frame := 0


func _process(_delta: float) -> void:
	frame += 1
	var p = main.player
	var cam = main.cam_rig
	match frame:
		2:
			p.global_position = main.world.spawn_point
		5:
			cam.yaw = 2.6
			cam.pitch = -0.2
		150:
			_save("1_street_people")
			p.emote("wave")
			cam.yaw = p.facing + PI
			cam.pitch = -0.15
		185:
			_save("2_wave")
			p.emote("dance1")
		215:
			_save("3_dance")
			main.run_cheat("all_weapons")
			while p.weapon != "rifle":
				p.next_weapon()
			main.ui.test_held["attack"] = true
			cam.yaw = p.facing + 0.6
		240:
			_save("4_shooting")
			main.ui.test_held["attack"] = false
			p.human.clear()
			main.phone.show_phone()
			main.set_cheat_apps(true)
			main.phone.open_app(main.phone.CHEAT_PAGE[2])
		250:
			_save("5_phone_player_cheats")
			main.phone.view = "map"
		258:
			_save("6_phone_map")
			main.phone.hide_phone()
			main.run_cheat("time_night")
			cam.yaw = 0.8
			cam.pitch = -0.05
		300:
			_save("7_night")
			main.run_cheat("time_noon")
			main.spawn_vehicle("police")
			main.spawn_vehicle("sports")
		320:
			cam.set_target(main._spawned_cars[-1])
			cam.yaw = 2.2
			cam.pitch = -0.25
		360:
			_save("8_cars")
			get_tree().quit()


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + name + ".png")
	print("saved ", name)
