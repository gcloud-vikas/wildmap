extends Node
var main
var f := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
func _process(_d: float) -> void:
	f += 1
	if f == 20:
		var ids := ["riya", "zoe", "nisha", "elena", "aarav", "leo", "daniel", "vikram"]
		var cast: Array = [{"look": main.people.look_of(ids[0]), "female": true, "name": "", "id": ""}]
		var cs = main.cutscene
		cs.kind = "lineup"
		cs._cast = []
		cs.global_position = cs.SET
		cs._mb = cs.MB.new()
		cs._build_set("pier", "day")
		var mi := MeshInstance3D.new()
		mi.mesh = cs._mb.build(cs.MB.vc_material())
		cs.add_child(mi)
		for i in ids.size():
			var hm = load("res://scripts/humanoid.gd").new()
			cs.add_child(hm)
			var lk: Dictionary = main.people.look_of(ids[i]).duplicate()
			lk["top"] = 9
			lk["bottom"] = 5
			hm.build(lk)
			hm.position = Vector3(-3.15 + i * 0.9, 0.5, -1.0)
			hm.rotation.y = PI
			var l := Label3D.new()
			l.text = main.people.name_of(ids[i])
			l.font_size = 64
			l.pixel_size = 0.004
			l.outline_size = 12
			l.position = Vector3(0, 2.15, 0)
			l.rotation.y = PI
			hm.add_child(l)
		var cam := Camera3D.new()
		cam.environment = cs._environment("day")
		cs.add_child(cam)
		cam.global_position = cs.SET + Vector3(0, 1.85, 4.6)
		cam.look_at(cs.SET + Vector3(0, 1.75, -1.0), Vector3.UP)
		cam.fov = 50
		cam.current = true
		main.ui.visible = false
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
		sun.light_energy = 1.1
		cs.add_child(sun)
		main.sky.sun.visible = false
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/home/claude/deliver/Wildmap-dateable-swimwear.png")
		get_tree().quit()
