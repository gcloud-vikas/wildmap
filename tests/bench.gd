extends Node
# Same walk through town on any version: frame times, triangles, draw calls, memory.
var main
var f := 0
var last := 0
var times: Array = []
var procs: Array = []
var prims: Array = []
var calls: Array = []
var start := Vector3.ZERO
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		if main.get("menu") != null:
			main.menu.home_active = false
			main.exit_menu()
		if main.get("papps") != null:
			main.papps.set_airplane(true)
		if main.get("story") != null:
			main.story._t = 9999.0
		var q := int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1
		main.settings.quality = q
		main.settings.apply()
		start = main.player.global_position
	if f > 5 and main.get("dialog") != null and main.dialog.visible:
		main.dialog.close()
	if f > 120:
		# walk/drive east then north at 8 m/s
		var t := (f - 120) / 60.0
		var p := start + Vector3(t * 8.0, 0, 0) if t < 20.0 else start + Vector3(160.0, 0, -(t - 20.0) * 8.0)
		var g: float = main.terrain.height(p.x, p.z) if main.get("terrain") != null else 0.0
		main.player.global_position = Vector3(p.x, g + 0.1, p.z)
	var now := Time.get_ticks_usec()
	if f > 150 and last > 0:
		times.append((now - last) / 1000.0)
		procs.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	last = now
	if f == 150 + 900:
		times.sort()
		var n := times.size()
		var avg := 0.0
		for x in times: avg += x
		avg /= n
		var hitch := 0
		for x in times:
			if x > 100.0: hitch += 1
		var pa := 0.0
		for x in procs: pa += x
		var pr := 0.0
		for x in prims: pr += x
		var dc := 0.0
		for x in calls: dc += x
		print("BENCH Q=%s frame avg %.1f ms p95 %.1f max %.1f hitches>100ms %d | script %.1f ms | tris %.0f | draws %.0f | mem %.0f MB | nodes %d" % [OS.get_environment("Q"), avg, times[int(n * 0.95)], times[n - 1], hitch, pa / n, pr / n, dc / n, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		get_tree().quit()
