extends Node
# Plays every mission start to finish the way a player would (teleporting
# between places to save time): walks/drives to markers, gets in vehicles,
# picks things up, fights, answers dialogs. Reports any step that never
# completes. Time-based steps (wait for night, escape the police, survive,
# races and chases) are skipped forward and listed separately.
var main
var f := 0
var _shot_t := 0
var _shot_n := 0
var stuck: Array = []
var skipped := {}
var played := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _w(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _close_dialogs() -> void:
	var D = main.dialog
	var guard := 0
	while D.is_open and guard < 10:
		guard += 1
		var rows: Array = D.rows
		var picked := false
		for r in rows:
			if r.get("enabled", true) and r.has("call") and not String(r.get("label", "")).begins_with("Close"):
				r.call.call()
				picked = true
				break
		if not picked:
			D.close()
		await _w(0.1)

func _to(p: Vector3) -> void:
	var pl = main.player
	if pl.is_driving() and pl.vehicle != null:
		var v = pl.vehicle
		main.terrain.ensure_loaded(p)
		v.global_position = p + Vector3.UP * 1.0
		v.linear_velocity = Vector3.ZERO
	else:
		main.teleport(p)
	await _w(0.4)

func _play(id: String) -> void:
	var S = main.story
	if S.active != "":
		S.cancel()
	main.npcs.set_wanted(0)
	var m: Dictionary = S.missions[id]
	if m.giver != "" and main.people.rel.has(m.giver):
		main.people.know(m.giver, true)
		if m.get("partner", false):
			main.people.rel[m.giver].partner = true
			main.people.rel[m.giver].close = 100
	main.player.health = 100.0
	# A player saves up with jobs before a mission that buys something (c1_4's
	# City Loft): the harness does no jobs, so it gets that money first.
	var need: int = S.cost_of(id) if S.has_method("cost_of") else 0
	if need > 0 and main.money < need:
		print("MISSION %s: earning %d vix first (jobs, as a player would)" % [id, need - main.money])
		main.money = need
	S.start(id)
	played += 1
	var last_i := -1
	var same := 0
	var guard := 0
	while S.active == id and guard < 120:
		guard += 1
		await _close_dialogs()
		if S.active != id:
			break
		var s: Array = S._step()
		var k: String = s[0]
		if S.step_i == last_i:
			same += 1
		else:
			same = 0
			last_i = S.step_i
		if same > 6:
			stuck.append("%s step %d (%s): %s" % [id, S.step_i, k, S.objective])
			S._next()
			continue
		match k:
			"goto", "swim", "photo", "escort":
				if S._st.has("p"):
					if k == "escort":
						var hm = main.people.node_of(S._st.who)
						await _to(S._st.p)
						if hm != null:
							hm.global_position = main.player.global_position + Vector3(1.5, 0, 0)
					else:
						if k == "swim" and main.player.is_driving():
							main.player._exit_vehicle()      # a swim is done on foot, like a player would
							await _w(0.5)
						await _to(S._st.p)
						if k == "swim":
							main.ui.test_held["run"] = true
							await _w(4.0)
							main.ui.test_held["run"] = false
							if not main.player.is_swimming():
								print("SWIMDBG st=%d dlg=%s y=%.2f sea=%.2f ground=%.2f" % [main.player.state, main.dialog.visible, main.player.global_position.y, main.terrain.SEA, main.terrain.height(S._st.p.x, S._st.p.z)])
					if k == "photo":
						S.activate()
			"drive", "deliver":
				var v = S._vehicle if (S._vehicle != null and is_instance_valid(S._vehicle)) else null
				if not main.player.is_driving():
					if v == null:
						main.spawn_vehicle("sedan")
						v = main._spawned_cars[-1]
					main.teleport(v.global_position + Vector3(2.5, 0, 0))
					await _w(0.3)
					main.player.global_position = v.global_position + Vector3(2.0, 0.3, 0)
					main.player._try_enter_vehicle()
				if S._st.has("p"):
					await _to(S._st.p)
			"getin":
				var v2 = S._vehicle
				if v2 != null and is_instance_valid(v2):
					main.teleport(v2.global_position + Vector3(2.5, 0, 0))
					await _w(0.3)
					main.player.global_position = v2.global_position + Vector3(2.0, 0.3, 0)
					var ok: bool = main.player._try_enter_vehicle()
					if not ok:
						stuck.append("%s getin: could not reach the vehicle at %s" % [id, v2.global_position])
			"collect":
				for it in S._st.get("items", []).duplicate():
					if is_instance_valid(it):
						var ip: Vector3 = it.global_position
						await _to(ip)
						main.player.global_position = ip
						await _w(0.2)
			"fight":
				if S._st.has("p"):
					await _to(S._st.p)
					await _w(0.6)
					for fo in S._st.get("foes", []):
						if is_instance_valid(fo) and fo.has_method("take_damage"):
							fo.take_damage(9999.0, main.player)
			"wanted", "escape", "survive", "hour", "race", "chase", "follow", "note", "jump", "wait":
				skipped[k] = int(skipped.get(k, 0)) + 1
				if k == "escape":
					main.npcs.set_wanted(0)
				S._next()
			_:
				pass
		await _w(0.35)
	if S.active == id:
		stuck.append("%s: still running after many steps (step %d %s)" % [id, S.step_i, S._step()[0]])
		S.cancel()

func _process(_d: float) -> void:
	f += 1
	# PLAYSHOTS=dir: a picture every 2 seconds, to look the run over afterwards
	if OS.get_environment("PLAYSHOTS") != "" and Time.get_ticks_msec() - _shot_t > 2000:
		_shot_t = Time.get_ticks_msec()
		DirAccess.make_dir_recursive_absolute(OS.get_environment("PLAYSHOTS"))
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("PLAYSHOTS") + "/%05d.jpg" % _shot_n, 0.7)
		_shot_n += 1
	if f != 5:
		return
	main.story._t = 99999.0
	main.papps._chat_t = 99999.0
	main.weekend._t = 99999.0
	main.cheats["god"] = true
	main.cutscene.skip_all = true
	var S = main.story
	var ids: Array = S.order.duplicate()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--only="):
			only = String(a).substr(7)
	for id in ids:
		if only != "" and not String(id).begins_with(only):
			continue
		await _play(id)
	# The random mini stories, once each, at a nearby village.
	var D = load("res://scripts/story_data.gd")
	var rng := RandomNumberGenerator.new()
	if only == "" or only.begins_with("mini"):
		for mp in D.MINI:
			# Same rule as the game: coast stories only happen at port villages.
			var pool: Array = main.terrain.villages
			if mp.size() > 3 and mp[3] == "coast":
				pool = pool.filter(func(x): return x.kind == "port")
			var v: Dictionary = pool[rng.randi() % pool.size()]
			var m = D.mini_story(rng, S, mp[0], v)
			if m == null:
				continue
			m.id = "mini_test_" + mp[0]
			if only.begins_with("mini_test_") and not String(m.id).begins_with(only):
				continue
			S.missions[m.id] = m
			await _play(m.id)
	for s in stuck:
		print("MISSION STUCK ", s)
	print("MISSION PLAY played=%d stuck=%d skipped=%s" % [played, stuck.size(), skipped])
	for sf in ["user://save_main.json", "user://save_backup.json"]:
		DirAccess.remove_absolute(sf)
	get_tree().quit()
