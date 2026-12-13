# Renders each region of the island for a visual check:
#   godot --path . --rendering-driver opengl3 -- --world-shots <out_dir>
extends Node

var main
var out_dir := "/tmp/wshots"
var frame := 0
var i := 0
var spots := []


func _ready() -> void:
	var t = main.terrain
	for v in t.villages:
		spots.append([v.name, Vector3(v.pos.x + 40.0, 0, v.pos.y + 10.0), 0.7, -0.12])
	spots.append(["Snow peaks", Vector3(-2300, 0, -2300), 3.6, -0.05])
	spots.append(["Desert mesas", Vector3(-3100, 0, 900), 2.2, -0.08])
	spots.append(["Farmland", Vector3(2900, 0, 700), 1.0, -0.15])
	spots.append(["Highway", Vector3(0, 0, -900), 0.0, -0.1])
	spots.append(["Coast", Vector3(400, 0, 3200), 3.14, -0.1])


func _process(_delta: float) -> void:
	frame += 1
	if i >= spots.size():
		get_tree().quit()
		return
	var s: Array = spots[i]
	var local := frame % 90
	if local == 1:
		main.ui.visible = false
		main.teleport(s[1])
		main.cam_rig.yaw = s[2]
		main.cam_rig.pitch = s[3]
	if local == 89:
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%02d_%s.png" % [out_dir, i, s[0].replace(" ", "_")])
		print("saved ", s[0])
		i += 1
