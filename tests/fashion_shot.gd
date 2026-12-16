extends Node
# Renders Needleworks pieces on bodies (front, back, side), for checking against the sheets.
# xvfb-run ... -- --tscript=fashion_shot [--set=a+b+c,...] [--colour=n]
const Humanoid = preload("res://scripts/humanoid.gd")
var main
var vp: SubViewport
var cam: Camera3D
var hm
var jobs := []
var f := 0
var walk := false
var hs := []
func _ready():
	vp = SubViewport.new()
	vp.size = Vector2i(1500, 900)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e8ecef")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.72)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 25, 0)
	l.light_energy = 0.9
	vp.add_child(l)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.position = Vector3(0, 1.0, 6)
	vp.add_child(cam)
	var sets := "f:f_cap+f_crop_shirt+f_denim_shorts+f_sneakers,f:f_halter_dress+f_necklace+f_bangles,f:f_kurti+f_jeans,f:f_crop_hoodie+f_cargo_jeans+f_sneakers,f:f_crop_sweater+f_jeans,f:f_plunge_dress,m:m_cap+m_polo+m_jeans+m_sneakers,m:m_tuxedo+m_chain,m:m_hoodie+m_cargo_jeans+m_bracelet,m:m_henley+m_linen_trousers,m:m_knit_vest+m_jeans,m:m_camp_shirt+m_linen_trousers"
	var colour := 0
	for a2 in OS.get_cmdline_user_args():
		if a2 == "--walk":
			walk = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			sets = a.substr(6)
		if a.begins_with("--colour="):
			colour = int(a.substr(9))
	var n := 0
	for s in sets.split(","):
		var fem: bool = s.begins_with("f:")
		var g := []
		for id in s.substr(2).split("+"):
			g.append([id, colour])
		jobs.append([n, fem, g])
		n += 1
func _process(_d):
	f += 1
	if jobs.is_empty():
		get_tree().quit()
		return
	var j: Array = jobs[0]
	var st := f % 24
	if st == 1:
		if hm:
			hm.queue_free()
		var row := Node3D.new()
		vp.add_child(row)
		hm = row
		hs.clear()
		for k in 3:
			var h = Humanoid.new()
			hs.append(h)
			row.add_child(h)
			h.build({"female": j[1], "skin": Color("c68e64"), "hair": Color("2a1b10"), "hair_style": 7 if j[1] else 0, "garments": j[2]})
			h.position.x = -1.3 + k * 1.3
			h.rotation.y = [0.0, PI, -PI * 0.5][k]
			if walk:
				h.mode = "walk"
				h.speed = 2.0
	for h in hs:
		if is_instance_valid(h):
			h.animate(0.03)
	if st == 22:
		vp.get_texture().get_image().save_png("/tmp/fshots/fs_%02d.png" % j[0])
		print("FS ", j)
		jobs.pop_front()
