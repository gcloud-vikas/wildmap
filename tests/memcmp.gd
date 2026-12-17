extends Node
# Same steps in 0.12.0 and now: new game + intro, stand at the spawn with traffic, log memory.
var main
var t := 0.0
var started := false
var next_log := 0.0
var peak := 0.0
func _process(d):
	t += d
	if main == null:
		main = get_tree().current_scene
	if not started and t > 3.0:
		started = true
		main.menu.home_active = false
		main.reset_state()
		main.avatar.reset()
		main.profile.reset()
		main.player.revive_at(main.world.spawn_point)
		if main.dialog != null:
			main.dialog.close()
		main.exit_menu()
		if main.story != null:
			main.story.on_new_game()
		next_log = t
	var sm := OS.get_static_memory_usage() / 1048576.0
	peak = maxf(peak, sm)
	if started and t >= next_log:
		next_log += 5.0
		var tr = main.get("traffic")
		var cars := 0
		if tr != null and tr.get("cars") != null:
			cars = tr.cars.size()
		var jobs := 0
		var ch := 0
		if main.terrain.get("_queue") != null:
			jobs = main.terrain._queue.size() + main.terrain._inflight.size()
		if main.terrain.get("chunks") != null:
			ch = main.terrain.chunks.size()
		var cam := get_viewport().get_camera_3d()
		print("MEM t=%d static=%.1fMB peak=%.1fMB objs=%d nodes=%d cars=%d chunks=%d jobs=%d cut=%s cam=%s" % [t, sm, peak,
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), cars, ch, jobs,
			str(main.cutscene.playing) if main.get("cutscene") != null and main.cutscene.get("playing") != null else "?", str(cam.global_position.round()) if cam else "-"])
	if t > 100.0:
		get_tree().quit()
