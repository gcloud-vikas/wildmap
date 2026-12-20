extends Node
# Row of every land animal (real models on Medium+), one walking, one standing, with a person for scale.
var main
var f := 0
var ws: Array = []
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
		var W = main.wildlife
		for a in W.animals:
			if is_instance_valid(a.node):
				a.node.queue_free()
		W.animals.clear()
		W.set_process(false)
		var kinds := ["cow", "horse", "deer", "sheep", "goat", "camel", "boar", "dog", "snowfox", "cat", "rabbit"]
		var base: Vector3 = Vector3(400, 0, 400)
		main.terrain.ensure_loaded(base)
		for i in kinds.size():
			for j in 2:
				var p := base + Vector3(i * 3.2, 0, j * 4.0)
				var a: Dictionary = W._add(kinds[i], p)
				a.node.rotation.y = PI * 0.5 if j == 0 else 0.0
				a.speed = float(W.KINDS[kinds[i]][2]) if j == 0 else 0.0
				a.state = "walk" if j == 0 else "idle"
				ws.append(a)
				if j == 0:
					var l := Label3D.new()
					l.text = kinds[i]
					l.font_size = 48
					l.position = a.node.global_position + Vector3(0, 2.6, 0)
					l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					main.add_child(l)
		var g: float = main.terrain.height(base.x, base.z)
		main.player.global_position = base + Vector3(-2.5, g + 0.1, 2.0)
		main.player.set_physics_process(false)
		main.cam_rig.set_target(null)
		var cx := float(OS.get_environment("CX")) if OS.get_environment("CX") != "" else 6.0
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = base + Vector3(cx, g + 1.6, -3.5)
		main.cam_rig.look_at(base + Vector3(cx, g + 0.5, 2.0))
	if f > 5:
		for a in ws:
			main.wildlife._clip(a, float(a.speed), float(main.wildlife.KINDS[a.kind][2]))
	if f == 150:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/animals%s.png" % OS.get_environment("CX"))
		get_tree().quit()
