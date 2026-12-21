extends Node
var main
var f := 0
var poses: Array = []
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
func _process(_d: float) -> void:
	f += 1
	if f == 20:
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		var ids := ["riya", "zoe", "nisha", "elena", "aarav", "leo", "daniel", "vikram"]
		var cast: Array = [{"look": main.people.look_of(ids[0]), "female": true, "name": "", "id": ""}]
		var cs = main.cutscene
		cs.kind = "lineup"
		cs._cast = []
		cs.global_position = cs.SET
		cs._mb = cs.MB.new()
		cs._build_set("stage", "day")
		var mi := MeshInstance3D.new()
		mi.mesh = cs._mb.build(cs.MB.vc_material())
		cs.add_child(mi)
		for i in ids.size():
			var hm = load("res://scripts/humanoid.gd").new()
			cs.add_child(hm)
			var lk: Dictionary = main.people.look_of(ids[i])
			if OS.get_environment("SWIM") != "":
				var sw := [{"female": true, "top": 9, "bottom": 0, "shirt": Color("e53935"), "pants": Color("e53935")},
					{"female": true, "top": 18, "shirt": Color("1e88e5")},
					{"female": true, "top": 30, "shirt": Color("8e24aa")},
					{"female": true, "towel_wrap": true, "top": 9, "shirt": Color("fafafa"), "bare": true},
					{"female": false, "top": 9, "bottom": 5, "pants": Color("00897b")},
					{"female": false, "towel_wrap": true, "top": 9, "bottom": 5},
					{"female": true, "pregnant": 3, "top": 0, "shirt": Color("f48fb1")},
					{"female": true, "top": 7, "shirt": Color("ffb300")}]
				lk = lk.duplicate()
				for k in sw[i]:
					lk[k] = sw[i][k]
			if OS.get_environment("HAIR") != "":
				lk = lk.duplicate()
				lk["hair_style"] = (int(OS.get_environment("HAIR")) + i) % 19
				lk["hat"] = 0
				lk["glasses"] = 0
			if OS.get_environment("GARM") != "":
				# GARM="f_crop_shirt,f_jeans" (women) / "m_polo,..." (men): Needleworks pieces
				lk = lk.duplicate()
				var want := []
				for gid in OS.get_environment("GARM").split(","):
					if gid.begins_with("f_" if lk.get("female", false) else "m_"):
						want.append([gid, 0])
				lk["garments"] = want
			if OS.get_environment("GARMS") != "":
				# GARMS="f_a,f_b|f_c|..." : one look per person, in cast order
				var looks := OS.get_environment("GARMS").split("|")
				if i < looks.size():
					lk = lk.duplicate()
					var want2 := []
					for gid in looks[i].split(","):
						if gid != "":
							want2.append([gid, 0])
					lk["garments"] = want2
			if OS.get_environment("KID") != "":
				lk = lk.duplicate()
				lk["kid"] = true
			if OS.get_environment("PREG") != "" and lk.get("female", false):
				lk = lk.duplicate()
				lk["pregnant"] = int(OS.get_environment("PREG"))
			if OS.get_environment("WIDTH") != "":
				lk = lk.duplicate()
				lk["width"] = float(OS.get_environment("WIDTH"))
			if OS.get_environment("ACC") != "":
				lk = lk.duplicate()
				lk["acc"] = {"earrings": true, "necklace": true}
			hm.build(lk)
			if lk.get("kid", false):
				hm.scale = Vector3.ONE * 0.62
			hm.position = Vector3(-3.15 + i * 0.9, 0.8, -1.0)
			if OS.get_environment("POSE") != "":
				var ps: Array = OS.get_environment("POSE").split(",")
				var pz: String = ps[i % ps.size()]
				if pz in ["walk", "run"]:
					hm.mode = pz
					hm.speed = 1.4 if pz == "walk" else 5.0
				elif pz.begins_with("sit") or pz in ["idle", "jump", "climb"]:
					hm.mode = pz
				else:
					hm.hold(pz)
				poses.append(hm)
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
		if OS.get_environment("ZOOM") != "":
			var zx := float(OS.get_environment("ZOOM"))
			var hy := float(OS.get_environment("HY")) if OS.get_environment("HY") != "" else 1.55
			var dz := float(OS.get_environment("DZ")) if OS.get_environment("DZ") != "" else 0.9
			cam.global_position = cs.SET + Vector3(zx, hy + 0.2, dz)
			cam.look_at(cs.SET + Vector3(zx, hy, -1.0), Vector3.UP)
		if OS.get_environment("BACK") != "":
			for c in cs.get_children():
				if c is Node3D and c.has_method("build"):
					c.rotation.y = 0.0
		if OS.get_environment("ROT") != "":
			for c in cs.get_children():
				if c is Node3D and c.has_method("build"):
					c.rotation.y = PI + deg_to_rad(float(OS.get_environment("ROT")))
		cam.fov = 50
		cam.current = true
		main.ui.visible = false
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(20), 0)
		sun.light_energy = 1.1
		cs.add_child(sun)
		main.sky.sun.visible = false
	for hm in poses:
		hm.animate(_d)
	if f > 20 and main.dialog.visible:
		main.dialog.close()
	if f == 40 + int(OS.get_environment("WAIT") if OS.get_environment("WAIT") != "" else "0"):
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/lineup%s.png" % OS.get_environment("TAG"))
		get_tree().quit()
