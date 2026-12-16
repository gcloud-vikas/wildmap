extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var T = main.terrain
	var keys := []
	for i in 12:
		keys.append(Vector2i(8 + i * 2, 5 + i))
	for res in [32, 16, 8]:
		var tc := 0
		var ti := 0
		for k in keys:
			var t0 := Time.get_ticks_usec()
			var d = T._compute_chunk(k, res, res == 32)
			var t1 := Time.get_ticks_usec()
			T._instantiate(d)
			var t2 := Time.get_ticks_usec()
			tc += t1 - t0
			ti += t2 - t1
		print("RES ", res, " compute_ms=", tc / 1000.0 / keys.size(), " instantiate_ms=", ti / 1000.0 / keys.size())
	# also time props+houses vs heights
	var t3 := Time.get_ticks_usec()
	for k in keys:
		for jj in 33:
			for ii in 33:
				T.height(k.x * 128.0 + ii * 4.0, k.y * 128.0 + jj * 4.0)
	print("HEIGHT33 ms=", (Time.get_ticks_usec() - t3) / 1000.0 / keys.size())
	var t4 := Time.get_ticks_usec()
	for k in keys:
		for jj in 33:
			for ii in 33:
				T.on_road(k.x * 128.0 + ii * 4.0, k.y * 128.0 + jj * 4.0)
	print("ONROAD33 ms=", (Time.get_ticks_usec() - t4) / 1000.0 / keys.size())
	get_tree().quit()
