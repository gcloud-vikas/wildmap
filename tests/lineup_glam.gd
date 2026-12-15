extends Node
var main
var f := 0
var cam: Camera3D
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _setup(cs, set_name: String, looks: Array, names: Array) -> void:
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
		hm.position = Vector3(-(looks.size() - 1) * 0.45 + i * 0.9, 0.5 if set_name == "pier" else 0.0, -1.0)
		hm.rotation.y = PI
		var l := Label3D.new()
		l.text = names[i]
		l.font_size = 26
		l.pixel_size = 0.004
		l.outline_size = 10
		l.position = Vector3(0, 2.05 + (i % 2) * 0.16, 0)
		l.rotation.y = PI
		hm.add_child(l)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
	sun.light_energy = 1.1
	cs.add_child(sun)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0, 2.6, 1.5)
	lt.omni_range = 9.0
	lt.light_energy = 1.2
	cs.add_child(lt)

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
	var chest := Color("3b2414")
	var women := [
		{"female": true, "skin": tan, "hair": chest, "hair_style": 8, "top": 19, "shirt": Color("e91e63"), "shoe": 3, "shoes": Color("212121"), "acc": {"earrings": true}, "lips": Color("c62828")},
		{"female": true, "skin": light, "hair": blond, "hair_style": 8, "top": 20, "shirt": Color("141414"), "shoe": 3, "shoes": Color("141414"), "acc": {"necklace": true, "earrings": true}, "lips": Color("c62828")},
		{"female": true, "skin": dark, "hair": black, "hair_style": 4, "top": 21, "shirt": Color("ffb300"), "shoe": 3, "shoes": Color("ffb300"), "acc": {"earrings": true}},
		{"female": true, "skin": brown, "hair": black, "hair_style": 1, "top": 25, "shirt": Color("8e1b3a"), "shoe": 3, "shoes": Color("8e1b3a"), "acc": {"necklace": true}},
		{"female": true, "skin": light, "hair": red, "hair_style": 8, "top": 23, "shirt": Color("1b1b1b"), "bottom": 11, "pants": Color("1b1b1b"), "shoe": 1, "shoes": Color("141414"), "glasses": 1},
		{"female": true, "skin": tan, "hair": black, "hair_style": 3, "top": 24, "shirt": Color("fce4ec"), "bottom": 10, "pants": Color("263238"), "shoe": 3, "shoes": Color("141414"), "acc": {"watch": true}},
		{"female": true, "skin": brown, "hair": chest, "hair_style": 8, "top": 30, "shirt": Color("ff7043"), "shoe": 2, "shoes": Color("ffcc80"), "glasses": 1},
	]
	var wnames := ["Bodycon mini", "Little black dress", "One-shoulder gown", "Satin slip dress", "Leather + mini", "Silk blouse + pencil", "High-waist bikini"]
	var men := [
		{"female": false, "skin": tan, "hair": black, "hair_style": 9, "facial": 1, "top": 26, "shirt": Color("111111"), "pants": Color("111111"), "shoe": 4, "acc": {"watch": true}, "toned": true},
		{"female": false, "skin": light, "hair": chest, "hair_style": 0, "facial": 1, "top": 23, "shirt": Color("1b1b1b"), "pants": Color("1f3a5f"), "shoe": 1, "shoes": Color("141414"), "glasses": 1, "toned": true},
		{"female": false, "skin": brown, "hair": black, "hair_style": 2, "facial": 4, "top": 27, "shirt": Color("37474f"), "pants": Color("c9b48a"), "shoe": 4, "acc": {"watch": true}, "toned": true},
		{"female": false, "skin": dark, "hair": black, "hair_style": 5, "top": 28, "shirt": Color("f5f0e1"), "pants": Color("c9b48a"), "shoe": 2, "shoes": Color("8b4513"), "acc": {"necklace": true}, "toned": true},
		{"female": false, "skin": tan, "hair": blond, "hair_style": 9, "facial": 1, "top": 29, "shirt": Color("212121"), "bottom": 3, "pants": Color("37474f"), "shoe": 0, "shoes": Color("f2f2f2"), "toned": true},
		{"female": false, "skin": light, "hair": blond, "hair_style": 5, "top": 9, "bottom": 5, "pants": Color("1565c0"), "pattern": 1, "shoe": 2, "shoes": Color("1a1a1a"), "glasses": 1, "toned": true},
	]
	var mnames := ["Open-collar tux", "Leather jacket", "Knit polo", "Linen shirt", "Gym tank", "Designer trunks"]
	if f == 2:
		main.story._t = 9999.0
	if f == 20:
		main.dialog.close()
		cs.kind = "lineup"
		cs._cast = []
		cs.global_position = cs.SET
		cam = Camera3D.new()
		cs.add_child(cam)
		cam.current = true
		main.ui.visible = false
		main.sky.sun.visible = false
		cam.environment = cs._environment("day")
		cam.global_position = cs.SET + Vector3(0, 1.55, 4.4)
		cam.look_at(cs.SET + Vector3(0, 1.15, -1.0), Vector3.UP)
		cam.fov = 52
		var ids := ["sofia", "jade", "luna", "kai", "marcus", "adrian"]
		var lk: Array = []
		var nm: Array = []
		for id in ids:
			lk.append(main.people.look_of(id))
			nm.append("%s - %s" % [main.people.name_of(id), main.people.CAST[id][2]])
		_setup(cs, "pier", lk, nm)
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/home/claude/deliver/Wildmap-new-characters.png")
		var ids2 := ["riya", "zoe", "nisha", "elena", "sofia", "jade", "aarav", "leo"]
		var lk2: Array = []
		var nm2: Array = []
		for id in ids2:
			lk2.append(main.people.sleep_look(main.people.look_of(id), id))
			nm2.append(main.people.name_of(id))
		_setup(cs, "pier", lk2, nm2)
	if f == 60:
		get_viewport().get_texture().get_image().save_png("/home/claude/deliver/Wildmap-sleepwear.png")
		get_tree().quit()
