extends SceneTree
# Turnaround of people wearing Needleworks pieces on a plain grey backdrop:
# front, three-quarter, side, back for each look. No city, no stage.
#   xvfb-run godot --path . --rendering-driver opengl3 -s tests/wear_sheet.gd
# env LOOKS="f:f_wrap_top,f_jeans|m:m_tee,m_shorts|k:|kf:" (one row per look; k = boy, kf = girl), OUT, Q (quality 0-3),
# HAT=1..5, or HAT=cols (hats 1-4 across the row, HAT0=1 for 2-5),
#     FEET=1 (close-up of the lower legs), SKIN (index 0-5), POSE (walk/run/sit, frame WAIT)

const Hum := preload("res://scripts/humanoid.gd")
const MB := preload("res://scripts/mesh_builder.gd")
const SKINS := [Color("f6d7bd"), Color("f1c7a5"), Color("d9a77e"), Color("b07a52"), Color("8a5a3b"), Color("5e3b26")]


func _init() -> void:
	var q := int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	MB.detail = q
	MB.shape = 0 if q == 0 else (2 if q >= 3 else 1)
	var looks := OS.get_environment("LOOKS").split("|")
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("5a5d63")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b4bac4")
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.0
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 200, 0)
	fill.light_energy = 0.4
	root.add_child(fill)
	var yaws := [0.0, -35.0, -90.0, 180.0]
	var rows := looks.size()
	var feet := OS.get_environment("FEET") != ""
	var row_h := 0.75 if feet else 2.05
	var people := []
	for r in rows:
		var parts := looks[r].split(":")
		var fem := parts[0].begins_with("f") or parts[0] == "kf"
		var kid := parts[0].begins_with("k")      # "k:" a boy, "kf:" a girl
		var g := []
		for id in parts[1].split(","):
			if id != "":
				g.append([id, 0])
		for k in 4:
			var hm = Hum.new()
			root.add_child(hm)
			var lk := {"female": fem, "skin": SKINS[(r * 2 + (3 if fem else 1)) % 6 if OS.get_environment("SKIN") == "" else int(OS.get_environment("SKIN"))],
				"hair_style": (int(OS.get_environment("HAIR")) if OS.get_environment("HAIR") != "" else (1 if fem else 0)), "hair": Color("2a1a10"), "garments": g}
			if kid:
				lk["kid"] = true
			if OS.get_environment("HAT") == "cols":
				lk["hat"] = k + 1 + (int(OS.get_environment("HAT0")) if OS.get_environment("HAT0") != "" else 0)
				lk["hat_color"] = Color("c62828")
			elif OS.get_environment("HAT") != "":
				lk["hat"] = int(OS.get_environment("HAT"))     # 1 cap .. 5 helmet
				lk["hat_color"] = Color("c62828")
			if OS.get_environment("TOP") != "":
				lk["top"] = int(OS.get_environment("TOP"))     # e.g. 9 = swimwear (inners)
				lk["shirt"] = Color(OS.get_environment("TOPC")) if OS.get_environment("TOPC") != "" else Color("1e88e5")
			if OS.get_environment("BOTTOM") != "":
				lk["bottom"] = int(OS.get_environment("BOTTOM"))
				lk["pants"] = Color(OS.get_environment("BOTC")) if OS.get_environment("BOTC") != "" else lk.get("shirt", Color("1e88e5"))
			if OS.get_environment("TOPM") != "" and not fem:
				lk["top"] = int(OS.get_environment("TOPM"))
			hm.build(lk)
			hm.position = Vector3(-1.95 + k * 1.3, -r * row_h - (0.0 if not feet else 0.0), 0)
			hm.rotation_degrees.y = (-35.0 if OS.get_environment("HAT") == "cols" else yaws[k]) + 180.0
			if OS.get_environment("POSE") != "":
				hm.mode = OS.get_environment("POSE")
				hm.speed = 1.4
			people.append(hm)
	for _i in 4:
		await process_frame
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	if feet:
		cam.size = rows * row_h + 0.1
		cam.position = Vector3(0, 0.3 - (rows - 1) * row_h * 0.5, 8)
	else:
		cam.size = rows * row_h + 0.15
		cam.position = Vector3(0, 0.95 - (rows - 1) * row_h * 0.5, 8)
	cam.keep_aspect = Camera3D.KEEP_WIDTH if not feet else Camera3D.KEEP_HEIGHT
	cam.size = 5.4 if not feet else cam.size
	if OS.get_environment("CAM") != "":
		# CAM="x,y,size": a close look at one part of the sheet
		var cv := OS.get_environment("CAM").split(",")
		cam.position = Vector3(float(cv[0]), float(cv[1]), 8)
		cam.size = float(cv[2])
	root.add_child(cam)
	cam.current = true
	var wait := int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 6
	for _i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "/tmp/fshots/wear.png"
	get_root().get_texture().get_image().save_png(out)
	print("WEAR ", out)
	quit()
