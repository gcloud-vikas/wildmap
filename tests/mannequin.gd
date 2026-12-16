extends Node
# Renders plain grey front/back/side views of the male and female body, flat
# (orthographic) on white, so Vikas can draw clothes on top of them.
const Humanoid = preload("res://scripts/humanoid.gd")
const SIZE := 2.2      # metres shown top to bottom
const PX := Vector2i(1000, 1200)
var vp: SubViewport
var cam: Camera3D
var hm
var jobs := []
var f := 0
var main
func _ready():
	vp = SubViewport.new()
	vp.size = PX
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 0.9)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-30, 20, 0)
	l.light_energy = 0.7
	vp.add_child(l)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SIZE
	vp.add_child(cam)
	for g in ["male", "female"]:
		for v in [["front", PI], ["back", 0.0], ["side", PI * 0.5]]:
			jobs.append([g, v[0], v[1]])
func _look(fem: bool) -> Dictionary:
	# A bare shop dummy: one tone everywhere, no face, no garment details.
	var g := Color("c3c8cc")
	return {"female": fem, "mannequin": true, "bare": true, "skin": g, "shirt": g, "pants": g, "shoes": g,
		"hair": g, "hair_style": 2, "top": 6 if fem else 0, "bottom": 0, "facial": 0,
		"lips": g, "eyes": g, "brows": g}
func _process(_d):
	f += 1
	if jobs.is_empty():
		get_tree().quit()
		return
	var j: Array = jobs[0]
	var st := f % 20
	if st == 1:
		if hm: hm.queue_free()
		hm = Humanoid.new()
		vp.add_child(hm)
		hm.build(_look(j[0] == "female"))
		hm.rotation.y = j[2]
		cam.position = Vector3(0, SIZE * 0.5 - 0.1, 6)
	if st == 19:
		vp.get_texture().get_image().save_png("/tmp/fshots/mq_%s_%s.png" % [j[0], j[1]])
		print("MQ ", j)
		jobs.pop_front()
