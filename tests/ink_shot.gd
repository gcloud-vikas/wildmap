extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var A = main.avatar
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.sky.set_hour(13.0)
		main.ui.visible = false
		A._idx.female = int(OS.get_environment("FEM") if OS.get_environment("FEM") != "" else "0")
		A._idx.top = int(OS.get_environment("TOP") if OS.get_environment("TOP") != "" else "9")
		A._idx.bottom = int(OS.get_environment("BOT") if OS.get_environment("BOT") != "" else "1")
		A.tattoos = {"ua_r": ["rose", 2], "ua_l": ["tribal", 0], "fa_r": ["anchor", 1], "fa_l": ["compass", 0], "wrist_r": ["star", 0], "hand_l": ["heart", 2], "nape": ["moon", 0], "back": ["butterfly", 4], "collar": ["script", 0], "calf_r": ["lotus", 5], "calf_l": ["wave", 1], "ankle_r": ["infinity", 0]}
		A._apply()
		var gid := OS.get_environment("GARM")
		if gid != "":
			var l: Dictionary = A.current_look()
			l["garments"] = Array(gid.split(",")).map(func(x): return [x, 0])
			main.player.rebuild_body(l)
		main.teleport(main.world.spawn_point + Vector3(6, 0, 10))
	if f == 60:
		var p: Vector3 = main.player.global_position
		main.player.set_physics_process(false)
		main.cam_rig.set_target(null)
		main.cam_rig.arm.spring_length = 0.0
		var fw := Vector3(-sin(main.player.facing), 0, -cos(main.player.facing))
		var rt := Vector3(fw.z, 0, -fw.x)
		main.cam_rig.global_position = p + (fw - rt * 0.8).normalized() * 2.0 + Vector3.UP * 1.25
		main.cam_rig.look_at(p + Vector3.UP * 0.95)
	if f == 90:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/ink_front.png")
		var p: Vector3 = main.player.global_position
		var fw := Vector3(-sin(main.player.facing), 0, -cos(main.player.facing))
		var rt2 := Vector3(fw.z, 0, -fw.x)
		main.cam_rig.global_position = p + (-fw + rt2 * 0.8).normalized() * 2.0 + Vector3.UP * 1.25
		main.cam_rig.look_at(p + Vector3.UP * 0.95)
	if f == 120:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/ink_back.png")
		for e in main.console.entries.slice(0, 6):
			print("ERR ", e)
		get_tree().quit()
