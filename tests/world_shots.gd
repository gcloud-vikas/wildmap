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
	if "--gps-only" in OS.get_cmdline_user_args():
		spots.append(["GPS", Vector3(0, 0, 200), 0.0, -0.25])
		spots.append(["GPS phone", Vector3(0, 0, 200), 0.0, -0.25])
		return
	var only := ["Harbor Point", "Frostpeak Lodge", "Igloo Camp", "Oasis Springs", "Millbrook", "Lighthouse Point", "Timber Camp", "Dune Rock"]
	for v in t.villages:
		if v.name in only:
			var vp := Vector3(v.pos.x, 0, v.pos.y)
			var back := Vector3(1, 0, 1).normalized()
			if v.kind == "port" or v.kind == "lighthouse":
				back = Vector3(-v.sea.x, 0, -v.sea.y)
			var cam_pos: Vector3 = vp + back * 70.0
			spots.append([v.name, cam_pos, atan2(back.x, back.z), -0.2])
	spots.append(["City aerial", Vector3(0, 0, 420), 0.0, -0.35])
	spots.append(["GPS", Vector3(0, 0, 200), 0.0, -0.25])


func _process(_delta: float) -> void:
	frame += 1
	if i >= spots.size():
		get_tree().quit()
		return
	var s: Array = spots[i]
	var local := frame % 90
	if local == 1:
		main.ui.visible = s[0] == "GPS"
		main.teleport(s[1])
		main.cam_rig.yaw = s[2]
		main.cam_rig.pitch = s[3]
		if s[0] == "GPS":
			var v: Dictionary = main.terrain.villages[8]
			main.nav.set_destination(Vector3(v.pos.x, 0, v.pos.y))
		if s[0] == "GPS phone":
			main.ui.visible = true
			main.phone.show_phone()
			main.phone.open_app(main.phone.HOME[0][2])
		if s[0] == "City aerial":
			main.player.global_position = Vector3(0, 140, 520)
			main.cam_rig.arm.spring_length = 0.0
	if local == 89:
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%02d_%s.png" % [out_dir, i, s[0].replace(" ", "_")])
		print("saved ", s[0])
		i += 1
