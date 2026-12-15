extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var nav = main.nav
	var from: Vector3 = main.world.spawn_point
	var bad := 0
	for v in main.terrain.villages:
		var to := Vector3(v.pos.x, 0, v.pos.y)
		var r: PackedVector3Array = nav.find_route(from, to)
		if r.size() < 6:
			bad += 1
			print("ROUTE FAIL ", v.name)
	print("ROUTES DONE bad=", bad, " bridges=", main.terrain.road_bridge.count(true), " segs=", main.terrain.roads.size())
	get_tree().quit()
