extends Node
var main
var f := 0
var cam: Camera3D
var nodes: Array = []
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _setup(cs, set_name: String, looks: Array) -> void:
	for n in nodes:
		n.queue_free()
	nodes.clear()
	for c in cs.get_children():
		if c != cam:
			c.queue_free()
	cs._mb = cs.MB.new()
	cs._build_set(set_name, "day")
	var mi := MeshInstance3D.new()
	mi.mesh = cs._mb.build(cs.MB.vc_material())
	cs.add_child(mi)
	for i in looks.size():
		var hm = load("res://scripts/humanoid.gd").new()
		cs.add_child(hm)
		hm.build(looks[i])
		hm.position = Vector3(-2.7 + i * 0.9, 0.5 if set_name == "pier" else 0.0, -1.0)
		hm.rotation.y = PI
		nodes.append(hm)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
	sun.light_energy = 1.1
	cs.add_child(sun)

func _process(_d: float) -> void:
	f += 1
	var cs = main.cutscene
	var light := Color("f6d7bd")
	var tan := Color("d9a77e")
	var brown := Color("8a5a3b")
	var dark := Color("5e3b26")
	var blond := Color("d9c27a")
	var red := Color("a33a2a")
	var black := Color("1a120b")
	var beach := [
		{"female": true, "skin": light, "hair": blond, "hair_style": 7, "top": 9, "shirt": Color("26c6da"), "bottom": 9, "pants": Color("eceff1"), "shoe": 2, "shoes": Color("f2f2f2"), "glasses": 1},
		{"female": true, "skin": brown, "hair": black, "hair_style": 4, "top": 18, "shirt": Color("ef5350"), "shoe": 2, "shoes": Color("8b4513"), "acc": {"necklace": true}},
		{"female": true, "skin": light, "hair": red, "hair_style": 7, "top": 9, "shirt": Color("1a237e"), "pattern": 1, "bottom": 6, "pants": Color("6f8fb8"), "shoe": 2, "shoes": Color("1565c0")},
		{"female": false, "skin": tan, "hair": black, "hair_style": 0, "facial": 4, "top": 12, "shirt": Color("fafafa"), "bottom": 8, "pants": Color("2e7d32"), "pattern": 2, "shoe": 2, "shoes": Color("8b4513")},
		{"female": false, "skin": light, "hair": blond, "hair_style": 5, "top": 6, "shirt": Color("fafafa"), "bottom": 8, "pants": Color("fbc02d"), "shoe": 2, "shoes": Color("bdbdbd")},
		{"female": false, "skin": dark, "hair": black, "hair_style": 5, "top": 9, "bottom": 8, "pants": Color("26a69a"), "shoe": 2, "shoes": Color("1a1a1a"), "acc": {"necklace": true}},
		{"female": false, "skin": brown, "hair": black, "hair_style": 2, "facial": 5, "top": 13, "shirt": Color("1a237e"), "bottom": 1, "pants": Color("c9b48a"), "shoe": 2, "shoes": Color("8b4513")},
	]
	var party := [
		{"female": true, "skin": light, "hair": blond, "hair_style": 7, "top": 15, "shirt": Color("c62828"), "shoe": 3, "shoes": Color("c0392b"), "acc": {"necklace": true, "earrings": true}},
		{"female": true, "skin": brown, "hair": black, "hair_style": 4, "top": 16, "shirt": Color("5b1f6b"), "shoe": 3, "shoes": Color("6a1b9a"), "acc": {"earrings": true}},
		{"female": true, "skin": light, "hair": red, "hair_style": 7, "top": 14, "shirt": Color("1b1b1b"), "bottom": 7, "pants": Color("9e9e9e"), "shoe": 1, "shoes": Color("1a1a1a")},
		{"female": false, "skin": tan, "hair": black, "hair_style": 0, "facial": 4, "top": 1, "shirt": Color("1b1b1b"), "pants": Color("1b1b1b"), "shoe": 4, "acc": {"necklace": true, "watch": true}},
		{"female": false, "skin": light, "hair": blond, "hair_style": 5, "top": 13, "shirt": Color("7986cb"), "bottom": 1, "pants": Color("1f3a5f"), "shoe": 0, "shoes": Color("1a1a1a")},
		{"female": false, "skin": dark, "hair": black, "hair_style": 5, "top": 17, "shirt": Color("8d1c2e"), "pants": Color("1b1b1b"), "shoe": 4},
		{"female": false, "skin": brown, "hair": black, "hair_style": 2, "facial": 5, "top": 4, "shirt": Color("1b1b1b"), "pants": Color("1b1b1b"), "shoe": 4},
	]
	var details := [
		{"female": false, "skin": tan, "hair": black, "hair_style": 0, "hair_tex": 1, "top": 0, "print": 4, "shirt": Color("1b1b1b"), "bottom": 0, "pants": Color("1f3a5f"), "belt": 1, "shoe": 0, "shoes": Color("f2f2f2")},
		{"female": true, "skin": light, "hair": Color("6b4a2b"), "hair_style": 1, "hair_tex": 3, "top": 6, "print": 2, "shirt": Color("fafafa"), "bottom": 0, "pants": Color("6f8fb8"), "belt": 2, "shoe": 0, "shoes": Color("f2f2f2")},
		{"female": false, "skin": brown, "hair": Color("3b2414"), "hair_style": 5, "hair_tex": 2, "top": 2, "shirt": Color("c62828"), "bottom": 3, "pants": Color("212121"), "shoe": 0, "shoes": Color("1a1a1a")},
		{"female": true, "skin": dark, "hair": Color("e57399"), "hair_style": 7, "hair_tex": 2, "top": 1, "shirt": Color("e3f2fd"), "bottom": 10, "pants": Color("212121"), "belt": 2, "shoe": 3, "shoes": Color("1a1a1a")},
		{"female": false, "skin": light, "hair": blond, "hair_style": 9, "hair_tex": 1, "top": 23, "shirt": Color("212121"), "bottom": 0, "pants": Color("2c3240"), "belt": 2, "shoe": 1, "shoes": Color("3e2723")},
		{"female": true, "skin": tan, "hair": Color("6a1b9a"), "hair_style": 3, "hair_tex": 3, "top": 29, "print": 3, "shirt": Color("26a69a"), "bottom": 1, "pants": Color("212121"), "shoe": 0, "shoes": Color("f2f2f2")},
		{"female": false, "skin": dark, "hair": black, "hair_style": 8, "hair_tex": 2, "top": 28, "shirt": Color("f5f5dc"), "bottom": 0, "pants": Color("c9b48a"), "belt": 1, "shoe": 4},
	]
	var hairs1 := []
	var hairs2 := []
	var hst := [[10, true, Color("1a120b")], [11, true, Color("6b4a2b")], [12, true, Color("d9c27a")], [13, true, Color("1a120b")], [14, true, Color("e57399")], [15, false, Color("3b2414")], [16, false, Color("6b4a2b")]]
	for i2 in hst.size():
		var hh: Array = hst[i2]
		hairs1.append({"female": hh[1], "skin": [light, tan, brown, dark][i2 % 4], "hair": hh[2], "hair_style": hh[0], "top": 0, "shirt": Color("eceff1"), "pants": Color("37474f")})
	var hst2 := [[17, false, 0], [18, false, 0], [10, false, 0], [0, false, 1], [0, false, 2], [1, true, 1], [1, true, 2]]
	for i3 in hst2.size():
		var h2: Array = hst2[i3]
		hairs2.append({"female": h2[1], "skin": [dark, light, brown, tan][i3 % 4], "hair": [black, Color("6b4a2b"), blond, red][i3 % 4], "hair_style": h2[0], "hair_type": h2[2], "top": 0, "shirt": Color("90caf9"), "pants": Color("37474f")})
	if "--hair" in OS.get_cmdline_user_args():
		beach = hairs1
		party = hairs1
	if "--details" in OS.get_cmdline_user_args():
		beach = details
		party = details
	if f == 2:
		main.story._t = 9999.0
		main.dialog.close()
	if f == 20:
		main.dialog.close()
		cs.kind = "lineup"
		cs._cast = []
		cs.global_position = cs.SET
		cam = Camera3D.new()
		cam.environment = cs._environment("day")
		cs.add_child(cam)
		cam.global_position = cs.SET + Vector3(0, 1.7, 4.2)
		cam.look_at(cs.SET + Vector3(0, 1.4, -1.0), Vector3.UP)
		cam.fov = 50
		cam.current = true
		main.ui.visible = false
		main.sky.sun.visible = false
		_setup(cs, "pier", beach)
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/home/claude/deliver/Wildmap-outfits-beach.png")
		_setup(cs, "flat", party)
		cam.environment = cs._environment("indoor")
		cam.global_position = cs.SET + Vector3(0, 1.6, 3.5)
		cam.look_at(cs.SET + Vector3(0, 1.2, -1.0), Vector3.UP)
		cam.fov = 62
		var l := OmniLight3D.new()
		l.position = Vector3(0, 2.6, 1.5)
		l.omni_range = 9.0
		l.light_energy = 1.4
		cs.add_child(l)
	if f == 45 and ("--details" in OS.get_cmdline_user_args() or "--hair" in OS.get_cmdline_user_args()):
		for n in nodes:
			n.rotation.y = 0.0
	if f == 60:
		get_viewport().get_texture().get_image().save_png("/home/claude/deliver/Wildmap-outfits-party.png")
		get_tree().quit()
