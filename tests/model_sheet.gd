extends Node
# Grid of ready-made models (houses, cars) to look at.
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
		var ML = preload("res://scripts/model_lib.gd")
		var MBs = preload("res://scripts/mesh_builder.gd")
		var mb = MBs.new()
		var names: Array = []
		var pre := OS.get_environment("PREFIX")
		for k in ML.models:
			for pp in pre.split(","):
				if String(k).begins_with(pp):
					names.append(k)
					break
		names.sort()
		var base: Vector3 = Vector3(400, 0, 400)
		main.terrain.ensure_loaded(base)
		var g: float = main.terrain.height(base.x, base.z) + 0.3
		var sc := float(OS.get_environment("SCALE")) if OS.get_environment("SCALE") != "" else 6.0
		for i in names.size():
			var p := base + Vector3((i % 6) * sc * 2.2, 0, (i / 6) * sc * 2.2)
			p.y = g
			mb.add_model(names[i], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), p))
			var l := Label3D.new()
			l.text = String(names[i])
			l.font_size = 64
			l.position = p + Vector3(0, sc * 1.6, 0)
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			main.add_child(l)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build(MBs.vc_material())
		main.add_child(mi)
		main.player.global_position = base + Vector3(-20, g + 1, -20)
		main.player.set_physics_process(false)
		var rows := int(ceil(names.size() / 6.0))
		main.cam_rig.set_target(null)
		main.cam_rig.global_position = base + Vector3(sc * 5.5, g + sc * 4.0, -sc * 5.0)
		main.cam_rig.look_at(base + Vector3(sc * 5.5, g, rows * sc * 1.1))
	if f == 120:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/sheet_%s.png" % OS.get_environment("PREFIX").left(8))
		get_tree().quit()
