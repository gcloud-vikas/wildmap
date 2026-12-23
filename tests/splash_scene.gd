# Stages a bright street scene and renders it for the splash screen background.
# Render with today's look: --splash-scene --quality=2 at 1920x1080 (rendered),
# then tools/branding/make2.py composes branding/splash.png from /tmp/splash_bg.png.
extends Node

const CAR = preload("res://scripts/car.gd")
var main
var f := 0
var b := Vector3.ZERO


func _car(t: String, col: Color, pos: Vector3, yaw: float) -> void:
	var c = CAR.new()
	c.vtype = t
	c.body_color = col
	main.add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)


func _process(_d: float) -> void:
	f += 1
	var w = main.world
	var p = main.player
	match f:
		2:
			main.ui.visible = false
			main.sky.set_hour(11.5)
			main.sky.set_weather("clear")
			var park := Vector2i(int(w.BLOCKS / 2.0) - 1, int(w.BLOCKS / 2.0) - 1)
			var c: Vector3 = w.block_center_of(park)
			b = Vector3(c.x, 0.0, c.z + w.BLOCK / 2.0 + w.ROAD / 2.0)
			main.teleport(b + Vector3(-2.0, 0, 7.6))
		6:
			_car("classic", Color("3cc6d0"), b + Vector3(-6.0, 0.6, 2.8), PI * 0.62)
			_car("taxi", Color("f4c20d"), b + Vector3(-30.0, 0.6, -2.8), -PI * 0.5)
			_car("van", Color("e67e22"), b + Vector3(-17.0, 0.6, -3.0), -PI * 0.5)
			_car("bike", Color("e74c3c"), b + Vector3(-11.0, 0.5, 8.3), PI * 0.5)
			var looks := [b + Vector3(-15.0, 0.3, 8.0), b + Vector3(-4.5, 0.3, -8.6), b + Vector3(-12.0, 0.3, -9.0), b + Vector3(-22.0, 0.3, -10.5), b + Vector3(-25.0, 0.3, 8.3)]
			for i in looks.size():
				var n = main.npcs.spawn("civ", looks[i])
				n.state = "posed"
				n.facing = [-1.2, -1.8, -0.6, -1.4, -1.0][i]
				n.human.rotation.y = n.facing
				if i == 1:
					n.human.hold("wave")
				if i == 3:
					n.human.hold("dance1")
		10:
			# Out in the open on the pavement (not behind the street lamp).
			p.global_position = b + Vector3(-4.6, 0.3, 6.2)
			p.facing = -1.1
			p.human.rotation.y = p.facing
			p.emote("wave")
		40:
			var cam = main.cam_rig
			cam.set_target(null)
			cam.arm.spring_length = 0.0
			cam.cam.fov = 60.0
			cam.global_position = b + Vector3(9.0, 3.0, 2.0)
			cam.look_at(b + Vector3(-16.0, 4.5, -2.0))
		75:
			p.emote("wave")
		88:
			get_viewport().get_texture().get_image().save_png("/tmp/splash_bg.png")
			print("saved splash bg")
			get_tree().quit()
