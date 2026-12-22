extends Node
# New game: the opening runs ferry -> pier (Sam) -> drive -> park lunch, then
# the game starts with the first job (taxi shift) active and "Welcome" done.
var main
var f := 0
var _shot_t := 0
var _shot_n := 0
var scenes := []
func _process(_d):
	f += 1
	# PLAYSHOTS=dir: a picture every 2 seconds, to look the run over afterwards
	if OS.get_environment("PLAYSHOTS") != "" and Time.get_ticks_msec() - _shot_t > 2000:
		_shot_t = Time.get_ticks_msec()
		DirAccess.make_dir_recursive_absolute(OS.get_environment("PLAYSHOTS"))
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("PLAYSHOTS") + "/%05d.jpg" % _shot_n, 0.7)
		_shot_n += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		Engine.time_scale = 1.0
		main.reset_state()
		main.story.on_new_game()
	if main.cutscene.playing:
		var k = main.cutscene.get("kind")
		if k != null and not (k in scenes):
			scenes.append(k)
	if f > 30 and not main.cutscene.playing and (main.story.active != "" or scenes.size() >= 6) and main.story.step_i >= 0 and f % 60 == 0 and scenes.size() >= 6 or f > 30000:
		var S = main.story
		print("OPEN scenes: ", scenes, " c1_3 done=", main.story.is_done("c1_3"), " offered=", main.story.offered.keys())
		print("OPEN events: ", main.diag.get("_events") if main.diag.get("_events") != null else main.diag.get("events"))
		print("OPEN active=%s c1_1 done=%s money=%d hunger=%d objective=%s" % [S.active, S.is_done("c1_1"), main.money, main.life.hunger, S.objective])
		var ok: bool = S.active == "c1_3" and S.is_done("c1_1") and S.available("c1_2") == false
		print("OPEN: ", "PASS" if ok else "FAIL")
		get_tree().quit()
