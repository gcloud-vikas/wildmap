extends Node
var main
var f := 0
var bridges: Array = []
func _process(_d: float) -> void:
	f += 1
	var t = main.terrain
	if f == 10:
		for i in t.roads.size():
			if t.road_bridge[i]:
				bridges.append(i)
		print("BRIDGES ", bridges.size())
		if bridges.is_empty():
			get_tree().quit()
			return
		var seg: Array = t.roads[bridges[0]]
		var mid: Vector3 = (seg[0] + seg[1]) * 0.5
		var d: Vector3 = (seg[1] - seg[0]).normalized()
		print("first bridge at ", mid.snapped(Vector3.ONE), " len ", seg[0].distance_to(seg[1]))
		main.sky.set_hour(11.0)
		var side := Vector3(-d.z, 0, d.x)
		main.teleport(mid + side * 30.0 + Vector3.UP * 2.0)
		main.player.global_position = mid + side * 30.0 + Vector3.UP * 4.0
		main.cam_rig.yaw = atan2(side.x, side.z)
		main.cam_rig.pitch = -0.15
		main.ui.visible = false
	if f == 120:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/bridge.png")
		get_tree().quit()
