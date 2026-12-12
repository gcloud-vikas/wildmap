# Renders a few views to PNG for a visual check. Run with a display:
#   godot --path . --rendering-driver opengl3 -- --shots <out_dir>
extends Node

var main
var out_dir := "/tmp/shots"
var frame := 0
var shot := 0


func _process(_delta: float) -> void:
	frame += 1
	var p = main.player
	var cam = main.cam_rig
	if frame == 5:
		cam.yaw = 0.6
		cam.pitch = -0.25
	if frame == 60:
		_save("1_spawn_park")
		var car = main.get_tree().get_nodes_in_group("vehicles")[0]
		p.global_position = car.global_position + car.global_basis.x * 2.0
		main.ui.press("action")
	if frame == 75:
		var car = p.vehicle
		cam.yaw = atan2(-car.global_basis.z.x, -car.global_basis.z.z) + 0.5
		cam.pitch = -0.2
	if frame == 130:
		_save("2_car")
		main.ui.press("action")
	if frame == 145:
		var L: Dictionary = main.world.ladders[0]
		p.global_position = L.stand
		p.facing = L.yaw
		cam.yaw = L.yaw + 0.9
		cam.pitch = -0.1
	if frame == 200:
		_save("3_ladder")
		cam.set_target(null)
		cam.global_position = Vector3(160, 120, 160)
		cam.rotation = Vector3(-0.55, 0.78, 0)
		cam.arm.spring_length = 0.0
	if frame == 230:
		_save("4_city_aerial")
		get_tree().quit()


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + name + ".png")
	print("saved ", name)
