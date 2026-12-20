extends Node
var main
var f := 0
func _process(_d):
	f += 1
	if f == 3:
		var H = load("res://scripts/humanoid.gd")
		H.body_data()
		for sh in [0, 1]:
			preload("res://scripts/mesh_builder.gd").shape = sh
			var t0 := Time.get_ticks_usec()
			for i in 20:
				var h = H.new()
				add_child(h)
				h.build({"female": i % 2 == 0, "shirt": Color(randf(), randf(), randf()), "top": i % 10, "width": 1.0 + i * 0.001})
				h.queue_free()
			print("TIME shape ", sh, " per person ms ", (Time.get_ticks_usec() - t0) / 20000.0)
		get_tree().quit()
