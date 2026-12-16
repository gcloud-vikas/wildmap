extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var T = main.terrain
	print("BAKED loaded=", T.baked, " chunks=", T._bake_index.size())
	var mx := -9999.0
	var mn := 9999.0
	for zz in range(-5000, 5000, 40):
		for xx in range(-5000, 5000, 40):
			var hh: float = T.height(xx, zz)
			mx = maxf(mx, hh)
			mn = minf(mn, hh)
	print("HEIGHT RANGE ", mn, " .. ", mx)
	var keys := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 40:
		keys.append(Vector2i(rng.randi_range(-34, 34), rng.randi_range(-34, 34)))
	var worst_h := 0.0
	var worst_c := 0.0
	var tb := 0
	var tc := 0
	for res in [32, 16, 8]:
		for k in keys:
			var t0 := Time.get_ticks_usec()
			var a: Dictionary = T._compute_chunk(k, res, res == 32)
			var t1 := Time.get_ticks_usec()
			T.baked = false
			var b: Dictionary = T._compute_chunk(k, res, res == 32)
			var t2 := Time.get_ticks_usec()
			T.baked = true
			if res == 32:
				tb += t1 - t0
				tc += t2 - t1
			if a.all_city:
				continue
			for q in a.verts.size():
				worst_h = maxf(worst_h, absf(a.verts[q].y - b.verts[q].y))
				var ca: Color = a.cols[q]
				var cb: Color = b.cols[q]
				if res == 32:
					worst_c = maxf(worst_c, maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))))
	print("BAKE CHECK worst_height_diff_m=%.3f worst_colour_diff=%.3f baked_ms=%.2f computed_ms=%.2f" % [worst_h, worst_c, tb / 1000.0 / keys.size(), tc / 1000.0 / keys.size()])
	get_tree().quit()
