extends Node
# Pictures of the screens where you look at yourself, as the game shows them:
# the character creator (whole body, then a face close-up), Needleworks
# try-on, and an Ink Studio close-up. Run rendered, e.g.
#   xvfb-run -a -s "-screen 0 1280x576x24" godot --path . --rendering-driver opengl3 \
#     --resolution 1280x576 -- --tscript=creator_shot --quality=1
# Pictures: /tmp/fshots/creator_*.png
var main
var f := 0
func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/fshots/creator_%s.png" % n)
	print("CREATOR shot ", n, " preview=", main.avatar_preview, " cam=", main.cam_rig.global_position.snapped(Vector3.ONE * 0.01))
func _row(label: String) -> Dictionary:
	for r in main.dialog.rows:
		if String(r.label).begins_with(label):
			return r
	return {}
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	match f:
		5:
			DirAccess.make_dir_recursive_absolute("/tmp/fshots")
			main.menu.home_active = false
			main.exit_menu()
			main.papps.set_airplane(true)
			main.story._t = 9999.0
			main.sky.set_hour(float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 15.0)
			main.avatar.open("Create your character", 0, func(): pass, "all")
		40:
			_shot("body")
			main.preview_focus({"bone": "head", "off": 0.08, "h": 0.42})
		55:
			_shot("face")
			main.preview_turn(55.0)
		70:
			_shot("face_turned")
			main.dialog.close()
			main.preview_avatar(false)
			var shop = main.life.shops.filter(func(s): return s.type == "boutique")[0]
			main.interiors.enter("boutique", shop.door, shop.front, {"name": shop.name})
		110:
			main.dialog.close()
			main.avatar.un_menu(true)
			main.dialog.rows[0].call.call()
			_row("Try it on").call.call()
		140:
			_shot("tryon")
			main.dialog.close()
			main.interiors.exit() if main.interiors.has_method("exit") else null
		170:
			main.dialog.close()
			main.money = 5000
			main.avatar.ink_menu()
		190:
			_shot("ink_list")
			_row("Right upper arm").call.call()
		210:
			_shot("ink_arm")
			main.dialog.close()
			main.avatar.ink_menu()
			_row("Shoulder blade").call.call()
		230:
			_shot("ink_back")
			get_tree().quit()
