extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f == 3:
		main.ui.visible = false
		main.cam_rig.set_target(null)
		main.cam_rig.arm.spring_length = 0.0
		var c: Camera3D = main.cam_rig.cam
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = 460.0
		c.far = 2000.0
		main.cam_rig.global_position = Vector3(0, 600, 0)
		main.cam_rig.rotation = Vector3(-PI / 2.0, 0, 0)
		main.sky.env.fog_enabled = false
	if f == 40:
		get_viewport().get_texture().get_image().save_png("/tmp/map_top.png")
	if f > 40 and main.terrain.map_ready():
		var img: Image = main.terrain.map_image.duplicate()
		img.resize(960, 960, Image.INTERPOLATE_NEAREST)
		img.save_png("/tmp/island_map.png")
		get_tree().quit()
