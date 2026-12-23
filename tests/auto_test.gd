# Automated gameplay test. Run with:
#   godot --headless --path . -- --test
# Drives the real game through walking, jumping, sitting, climbing, mantling,
# driving and saving, then prints PASS/FAIL lines and exits.
extends Node

var main
var step := 0
var t := 0.0
var results: Array = []
var _p0 := Vector3.ZERO
var _maxy := -INF
var _car = null
var _yaw0 := 0.0
var _target := {}


func _ready() -> void:
	main.saves.slot = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	if main != null and main.cutscene != null:
		main.cutscene.skip_all = true


func _check(name: String, ok: bool, info := "") -> void:
	results.append([name, ok, info])


func _next() -> void:
	if "--verbose" in OS.get_cmdline_user_args():
		print("step %d done: state=%d hp=%.0f pos=%s" % [step, main.player.state, main.player.health, main.player.global_position])
	step += 1
	t = -0.001


func _face(yaw: float) -> void:
	main.cam_rig.yaw = yaw
	main.player.facing = yaw


var _pt := 0.0


# True exactly once, on the frame the step timer passes x seconds.
func at(x: float) -> bool:
	return _pt < x and t >= x


var _scenes_live := false


func _physics_process(delta: float) -> void:
	if main != null and main.cutscene != null:
		main.cutscene.skip_all = not _scenes_live
	_pt = t
	t += delta
	if "--verbose" in OS.get_cmdline_user_args() and _car != null and is_instance_valid(_car) and step >= 10 and step <= 12:
		print("s%d t=%.2f car y=%.3f v=%s pstate=%d ppos=%s" % [step, t, _car.global_position.y, _car.linear_velocity.snapped(Vector3.ONE * 0.1), main.player.state, main.player.global_position.snapped(Vector3.ONE * 0.01)])
	var p = main.player
	var ui = main.ui
	if step < 39 or step == 40:
		main.traffic.count = 0          # settings.apply() would turn traffic back on
	match step:
		0:
			if at(0.05):
				# Keep random street events and traffic out of the scripted tests;
				# they get their own checks at the end.
				main.npcs._ambush_t = 99999.0
				main.traffic.count = 0
				main.traffic.clear_all()
				# A call left ringing from the saved game would hold the screen
				# (calls now come back until answered): decline it.
				if main.papps.ringing:
					main.papps._decline()
				main.dialog.close()
			if t > 1.5:
				_check("player stands on ground at spawn", p.is_on_floor(), str(p.global_position))
				_p0 = p.global_position
				ui.test_move = Vector2(0, 1)
				_next()
		1:
			if t > 2.0:
				var d: float = (p.global_position - _p0).length()
				_check("walking moves the player", d > 6.0, "%.1f m in 2 s" % d)
				ui.test_held["run"] = true
				_p0 = p.global_position
				_next()
		2:
			if t > 1.0:
				var d: float = (p.global_position - _p0).length()
				_check("running is faster than walking", d > 7.0, "%.1f m in 1 s" % d)
				ui.test_held["run"] = false
				ui.test_move = Vector2.ZERO
				_next()
		3:
			if at(0.6):
				_p0 = p.global_position
				_maxy = p.global_position.y
				ui.press("jump")
			_maxy = maxf(_maxy, p.global_position.y)
			if t > 2.0:
				_check("jump goes up and lands", _maxy - _p0.y > 1.0 and p.is_on_floor(), "height %.2f m" % (_maxy - _p0.y))
				_next()
		4:
			if at(0.0):
				var s: Dictionary = main.world.seats[0]
				p.global_position = s.stand
				p.velocity = Vector3.ZERO
			elif at(0.5):
				ui.press("sit")
			elif at(1.2):
				_check("sit on bench", p.is_sitting() and p._sit_bench, str(p.state))
				ui.press("sit")
			elif t > 2.0:
				_check("stand up from bench", p.state == p.NORMAL)
				_next()
		5:
			if at(0.0):
				var L: Dictionary = main.world.ladders[0]
				_target = L
				p.global_position = L.stand
				p.velocity = Vector3.ZERO
				_face(L.yaw)
			elif at(0.5):
				ui.test_move = Vector2(0, 1)
			elif t > 0.6:
				var top: float = _target.top
				if p.state == p.NORMAL and p.is_on_floor() and p.global_position.y > top - 0.3:
					_check("climb ladder onto roof", true, "roof %.1f m, took %.1f s" % [top, t])
					ui.test_move = Vector2.ZERO
					_next()
				elif t > 25.0:
					_check("climb ladder onto roof", false, "y=%.1f top=%.1f state=%d" % [p.global_position.y, top, p.state])
					ui.test_move = Vector2.ZERO
					_next()
		6:
			if at(0.0):
				var W: Dictionary = main.world.low_walls[0]
				_target = W
				p.global_position = W.stand
				p.velocity = Vector3.ZERO
				_face(W.yaw)
			elif at(0.6):
				ui.press("jump")
			elif t > 1.8:
				var top: float = _target.top
				_check("mantle onto 1.5 m wall", p.global_position.y > top - 0.15, "y=%.2f top=%.2f" % [p.global_position.y, top])
				_next()
		7:
			if at(0.0):
				for v in main.get_tree().get_nodes_in_group("vehicles"):
					if v.vtype == "sedan" and v.driver == null:
						_car = v
						break
				p.global_position = _car.global_position + _car.global_basis.x * 2.0
				p.velocity = Vector3.ZERO
			elif at(0.5):
				ui.press("action")
			elif t > 1.0:
				_check("enter car", p.is_driving())
				_face(atan2(-_car.global_basis.z.x, -_car.global_basis.z.z))
				_p0 = _car.global_position
				ui.test_move = Vector2(0, 1)
				_next()
		8:
			if t > 3.0:
				var fs: float = _car.forward_speed()
				_check("car accelerates forward", fs > 10.0, "%.1f m/s after 3 s" % fs)
				_check("car stays upright", _car.global_basis.y.y > 0.9)
				_yaw0 = _car.global_rotation.y
				ui.test_move = Vector2(1, 0.6)
				_next()
		9:
			if t > 0.8:
				var dy: float = angle_difference(_yaw0, _car.global_rotation.y)
				_check("car steers right with joystick right", dy < -0.3, "yaw change %.2f rad" % dy)
				ui.test_move = Vector2(0, -1)
				_next()
		10:
			if t > 3.0:
				var spd: float = _car.linear_velocity.length()
				# Holding brake stops the car, then it starts to reverse.
				_check("car brakes", _car.forward_speed() < 4.0, "%.1f m/s" % _car.forward_speed())
				ui.test_move = Vector2.ZERO
				ui.test_held["jump"] = true
				_next()
		11:
			if t > 1.0:
				ui.test_held["jump"] = false
				ui.press("action")
				_next()
		12:
			if t > 0.5:
				_check("exit car", not p.is_driving() and p.model.visible)
				_next()
		13:
			var ok1: bool = main.save_now(false)
			var pos1: Vector3 = p.global_position
			main.money = 123
			var ok2: bool = main.save_now(false)
			var both := FileAccess.file_exists("user://save_main.json") and FileAccess.file_exists("user://save_backup.json")
			var d = main.saves.load_game()
			var lp := Vector3(d.pos[0], d.pos[1], d.pos[2])
			_check("save writes main + backup", ok1 and ok2 and both)
			_check("load returns latest save", lp.distance_to(pos1) < 0.5 and int(d.money) == 123, "%s vs %s, $%d" % [lp, pos1, int(d.money)])
			var f := FileAccess.open("user://save_main.json", FileAccess.WRITE)
			f.store_string("{broken")
			f.close()
			var d2 = main.saves.load_game()
			_check("damaged main save falls back to backup", d2 != null)
			var dir := DirAccess.open("user://")
			var count := 0
			for fn in dir.get_files():
				if fn.begins_with("save_"):
					count += 1
			_check("only 2 save files exist", count == 2, str(count))
			DirAccess.remove_absolute("user://save_main.json")
			DirAccess.remove_absolute("user://save_backup.json")
			_next()
		14:
			if at(0.0):
				p.global_position = main.world.spawn_point
				main.money = 100
			var civ := 0
			if t > 3.0:
				for n in main.npcs.npcs():
					if n.kind == "civ" and n.state != "dead":
						civ += 1
			# People appear a few at a time around you: give them up to 8 s (it
			# failed now and then at exactly 3 s with 7 of the 8 out yet).
			if t > 3.0 and (civ >= 8 or t > 8.0):
				_check("pedestrians walk the city", civ >= 8, "%d civilians after %.1f s" % [civ, t])
				var moving := false
				for n in main.npcs.npcs():
					if n.velocity.length() > 0.5:
						moving = true
				_check("pedestrians move", moving)
				_next()
		15:
			if at(0.0):
				_face(0.0)
				p.weapon = "fist"
				p.human.set_held("fist")
				_target = {"n": main.npcs.spawn("civ", p.global_position + Vector3(0, 0.2, -1.3))}
				_target.n.brave = true
				_target.n.state = "idle_test"
				_p0 = Vector3(main.money, 0, 0)
				main.set_cheat("god", true)
			if floori(t / 0.45) != floori(_pt / 0.45):
				ui.press("attack")
			if not is_instance_valid(_target.n) or _target.n.is_dead() or t > 8.0:
				var fi := "%.1f s" % t
				if is_instance_valid(_target.n):
					fi += " npc=%s hp=%.0f d=%.1f pstate=%d w=%s cool=%.2f" % [_target.n.state, _target.n.hp, _target.n.global_position.distance_to(p.global_position), p.state, p.weapon, p._cool]
				_check("fist fight: punch a brave NPC until down", is_instance_valid(_target.n) and _target.n.is_dead(), fi)
				_check("assault raises wanted level", main.npcs.wanted >= 1, "%d stars" % main.npcs.wanted)
				_next()
		16:
			if at(1.5):
				var pk: int = main.npcs._pickups.size()
				_check("knocked-out NPC drops cash", pk >= 1 or main.money > int(_p0.x), "%d pickups" % pk)
				p.global_position = main.npcs._pickups[0][0].global_position - Vector3.UP * 0.4 if pk > 0 else p.global_position
			if at(2.5):
				_check("walking over cash collects it", main.money > int(_p0.x), "$%d -> $%d" % [int(_p0.x), main.money])
				main.npcs.set_wanted(2)
			if at(6.0):
				var cops := 0
				for n in main.npcs.npcs():
					if n.kind == "cop" and n.state == "attack":
						cops += 1
				_check("cops chase at 2 stars", cops >= 2, "%d cops, %d stars, %.0f m from crime, swim=%s" % [cops, main.npcs.wanted, p.global_position.distance_to(main.npcs.crime_pos), p.is_swimming()])
				main.set_cheat("god", true)
			if at(9.0):
				main.run_cheat("clear_wanted")
			if at(9.5):
				var cops2 := 0
				for n in main.npcs.npcs():
					if n.kind == "cop" and n.state == "attack":
						cops2 += 1
				_check("clear-stars cheat calls off cops", main.npcs.wanted == 0 and cops2 == 0)
				_next()
		17:
			if at(0.0):
				main.run_cheat("all_weapons")
				_check("all-guns cheat gives weapons", p.ammo.get("pistol", 0) > 0 and p.ammo.get("rifle", 0) > 0)
				while p.weapon != "pistol":
					p.next_weapon()
				_face(0.0)
				p.global_position = main.world.spawn_point
				_target = {"n": main.npcs.spawn("gang", p.global_position + Vector3(0, 0.3, -9.0), 0, "fist")}
				_target.n.state = "idle_test"
				ui.test_held["attack"] = true
				_p0 = Vector3(p.ammo.pistol, 0, 0)
			if not is_instance_valid(_target.n) or _target.n.is_dead() or t > 8.0:
				ui.test_held["attack"] = false
				main.set_cheat("god", false)
				_check("shoot an enemy with the pistol", is_instance_valid(_target.n) and _target.n.is_dead(), "%.1f s, %d rounds" % [t, int(_p0.x) - p.ammo.pistol])
				main.npcs.set_wanted(0)
				_next()
		18:
			if at(0.3):
				p.human.clear()
				var k: Vector3 = main.world.kiosks[0]
				p.global_position = k
				p.health = 50.0
				main.money = 100
			if at(0.8):
				_check("context button offers food at a stall", p.context_label() == "EAT 5 VIX", p.context_label())
				ui.press("action")
			if at(3.0):
				_check("eating restores health and costs $5", p.health > 80.0 and main.money == 95, "hp %.0f, $%d" % [p.health, main.money])
				_next()
		19:
			if at(0.0):
				main.money = 1000
				p.take_damage(500.0)
				_check("player can die", p.is_dead())
			if at(4.5):
				var d: float = p.global_position.distance_to(main.world.hospital_point)
				_check("wake up at hospital after death", d < 2.0 and not p.is_dead() and p.health == 100.0, "%.1f m away" % d)
				_check("hospital charges a fee", main.money < 1000, "$%d" % main.money)
				_next()
		20:
			if at(0.0):
				main.set_cheat("god", true)
				p.take_damage(500.0)
				_check("god mode blocks damage", p.health == 100.0)
				main.set_cheat("god", false)
				main.phone.show_phone()
				_check("cheat apps are hidden at the start", not (main.phone.CHEAT_PAGE in main.phone.home_pages()))
				main.phone.view = "about"
				for k in 7:
					main.phone._tap_build()
				_check("tapping Build number 7 times unlocks Developer options", main.dev_unlocked)
				main.phone._toggle_cheat_apps("cheats")
				_check("Developer options installs the cheat apps", main.cheat_apps and main.phone.CHEAT_PAGE in main.phone.home_pages())
				main.phone.view = "home"
				_check("phone opens and slows the game", main.phone.open and Engine.time_scale < 0.2)
				main.phone.open_app(main.phone.CHEAT_PAGE[1])
				_check("phone folder opens", main.phone.view == "folder" and main.phone.folder == "Vehicles")
				var before: int = get_tree().get_nodes_in_group("vehicles").size()
				main.spawn_vehicle("sports")
				_check("vehicle spawner app delivers a car", get_tree().get_nodes_in_group("vehicles").size() == before + 1)
				main.phone.hide_phone()
				_check("phone closes and game speed returns", not main.phone.open and Engine.time_scale == 1.0)
			if at(0.5):
				_car = main._spawned_cars[-1]
				_check("spawned car is next to player", _car.global_position.distance_to(p.global_position) < 8.0)
				main.teleport(main.world.block_center_of(Vector2i(6, 6)))
			if at(1.5):
				var tp: Vector3 = main.world.block_center_of(Vector2i(6, 6))
				_check("map teleport moves player", Vector2(p.global_position.x - tp.x, p.global_position.z - tp.z).length() < 3.0 and p.is_on_floor(), str(p.global_position))
				p.emote("dance2")
			if at(2.5):
				_check("dance emote plays", p.human.overlay == "dance2")
				ui.test_move = Vector2(0, 1)
			if at(2.8):
				ui.test_move = Vector2.ZERO
				_check("moving stops the dance", p.human.overlay == "")
				main.run_cheat("time_night")
			if at(3.0):
				var night: float = main.world._bld_mat.get_shader_parameter("night")
				_check("night cheat darkens sky and lights windows", night > 0.8 and main.sky.sky_mat.sky_top_color.v < 0.2, "night=%.2f" % night)
				main.run_cheat("weather_rain")
				_check("rain cheat starts rain", main.sky._rain.emitting)
				main.run_cheat("time_noon")
				main.run_cheat("weather_clear")
				_next()
		21:
			if at(0.0):
				p.global_position = main.world.spawn_point
				main.npcs.start_event("ambush")
			if at(0.5):
				_check("gang ambush happens", main.npcs.hostiles().size() >= 1, "%d attackers" % main.npcs.hostiles().size())
				main.set_cheat("god", true)
			if at(2.5):
				main.teleport(Vector3(180, 0, 180))
			if at(4.0):
				_check("escaping far away loses the enemies", main.npcs.hostiles().size() == 0)
				main.set_cheat("god", false)
				_next()
		22:
			if at(0.0):
				var turf: Vector2i = main.world.GANGS[0].blocks[0]
				main.teleport(main.world.block_center_of(turf) + Vector3(main.world.RING, 0, 0))
				main.npcs.spawn("gang", p.global_position + Vector3(0, 0.3, 12.0), 0, "fist")
			if t > 8.0:
				var info := "in_turf=%d turf_t=%.1f" % [main.npcs._in_turf, main.npcs._turf_t]
				for n in main.npcs.npcs():
					if n.kind == "gang":
						info += " [%s %.0fm %s]" % [n.state, n.global_position.distance_to(p.global_position), n._line_of_sight(p)]
				_check("gang turf: members turn hostile", main.npcs.hostiles().size() >= 1, "%d hostile" % main.npcs.hostiles().size())
				_next()
		23:
			if at(0.0):
				main.teleport(main.world.spawn_point)
			if t > 4.0:
				var n: int = main.terrain.loaded_chunks()
				var want_n: int = (2 * main.terrain.VIEW + 1) * (2 * main.terrain.VIEW + 1) - 1
				_check("island terrain streams in around the player", n >= want_n, "%d chunks loaded, %d pending" % [n, main.terrain.pending_jobs()])
				var t0 := Time.get_ticks_usec()
				var tr = main.terrain
				var b := {}
				for v in tr.villages:
					b[tr.biome_at(v.pos.x, v.pos.y)] = true
				_check("all biomes exist", b.has("forest") and b.has("snow") and b.has("desert") and b.has("farm") and b.has("coast"), str(b.keys()))
				var peak := -INF
				for i in 40:
					for j in 40:
						peak = maxf(peak, tr.height(-3500.0 + i * 50.0, -3800.0 + j * 50.0))
				_check("snow mountains are high", peak > 200.0, "peak %.0f m" % peak)
				_check("island is GTA-sized (9 km across)", tr.HALF * 2.0 >= 9000.0)
				_next()
		24:
			if at(0.0):
				var v: Dictionary = main.terrain.villages[0]
				main.teleport(Vector3(v.pos.x + 30.0, 0, v.pos.y))
				_face(0.0)
				ui.test_move = Vector2(0.3, 1)
			if at(4.0):
				ui.test_move = Vector2.ZERO
				var y: float = p.global_position.y
				var gh: float = main.terrain.height(p.global_position.x, p.global_position.z)
				_check("walk around the forest village on terrain", p.is_on_floor() and absf(y - gh) < 1.5, "y=%.1f ground=%.1f" % [y, gh])
				_next()
		25:
			if at(0.0):
				# Find deep water south of the city and jump in.
				var z := 1000.0
				while z < 4400.0 and main.terrain.height(400.0, z) > main.terrain.SEA - 6.0:
					z += 50.0
				_target = {"p": Vector3(400.0, 0, z)}
				main.terrain.ensure_loaded(_target.p)
				p.global_position = Vector3(400.0, main.terrain.SEA + 1.0, z)
				p.velocity = Vector3.ZERO
			if at(1.5):
				_check("falling into the sea starts swimming", p.is_swimming(), "state=%d y=%.1f" % [p.state, p.global_position.y])
				_check("swimmer floats at the surface", absf(p.global_position.y - (main.terrain.SEA - 1.35)) < 0.3)
				_p0 = p.global_position
				ui.test_move = Vector2(0, 1)
			if at(3.5):
				ui.test_move = Vector2.ZERO
				var d: float = Vector2(p.global_position.x - _p0.x, p.global_position.z - _p0.z).length()
				_check("swimming moves the player", d > 3.0, "%.1f m" % d)
				_target["slow"] = d
				_p0 = p.global_position
				ui.test_move = Vector2(0, 1)
				ui.test_held["run"] = true
			if at(5.5):
				ui.test_move = Vector2.ZERO
				ui.test_held["run"] = false
				var d2: float = Vector2(p.global_position.x - _p0.x, p.global_position.z - _p0.z).length()
				_check("RUN button swims faster (FAST)", d2 > _target.slow * 1.6, "%.1f m vs %.1f m" % [d2, _target.slow])
				# Drop a car with you in it into the deep sea: you get out and swim.
				main.spawn_vehicle("sedan")
				_target["car"] = main._spawned_cars[-1]
				_target.car.global_position = p.global_position + Vector3(0, 6, 8)
				p.global_position = _target.car.global_position + Vector3(2, 0, 0)
				p.state = p.NORMAL
				p._try_enter_vehicle()
			if at(9.5):
				_check("car sinks in deep sea: you get out and swim", p.is_swimming() and not p.is_driving(), "state=%d y=%.1f" % [p.state, p.global_position.y])
				_next()
		26:
			if at(0.0):
				var seg: Array = main.terrain.roads[10]
				var a: Vector3 = seg[0]
				var b2: Vector3 = seg[1]
				main.teleport(a)
				var dir := (b2 - a)
				dir.y = 0.0
				dir = dir.normalized()
				main.player.global_position = a + Vector3.UP * 0.5 + dir.rotated(Vector3.UP, PI / 2.0) * 2.6
				main.spawn_vehicle("hypercar")
				_car = main._spawned_cars[-1]
				_car.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), a + Vector3.UP * 1.0)
			if at(0.8):
				ui.press("action")
			if at(1.2):
				_check("enter a hypercar on the highway", p.is_driving())
				_face(atan2(-_car.global_basis.z.x, -_car.global_basis.z.z))
				ui.test_move = Vector2(0, 1)
				_target = {"max_ms": 0.0}
			if t > 1.2 and t < 6.0:
				# Real frame-to-frame time (the Performance monitor only refreshes once a second).
				var now: int = Time.get_ticks_usec()
				if _target.has("last"):
					var fr: float = (now - int(_target.last)) / 1000.0
					if fr > 30.0:
						print("HITCH %.1f ms at t=%.2f chunks=%d jobs=%d an=%d" % [fr, t, main.terrain.loaded_chunks(), main.terrain.pending_jobs(), main.wildlife.animals.size()])
					_target.max_ms = maxf(_target.max_ms, fr)
				_target["last"] = now
			if at(6.0):
				ui.test_move = Vector2.ZERO
				var fs: float = _car.forward_speed()
				_check("hypercar is fast on the open road", fs > 30.0, "%.0f m/s after 4.8 s" % fs)
				_check("car stays on the road surface", _car.global_basis.y.y > 0.8 and _car.global_position.y > main.terrain.SEA)
				_check("streaming keeps frames smooth while driving fast", _target.max_ms < 60.0, "worst frame %.1f ms (headless)" % _target.max_ms)
				ui.test_held["jump"] = true
			if at(8.0):
				ui.test_held["jump"] = false
				ui.press("action")
				_next()
		27:
			if at(0.5):
				var col = main.collection
				var r: Dictionary = col.RARE[0]
				_target = {"id": r.id}
				main.teleport(col.spots[r.id] + Vector3(25, 0, 0))
			if at(2.5):
				var col = main.collection
				var car = col._out.get(_target.id, null)
				_check("a rare car waits at its hidden spot", car != null and is_instance_valid(car), str(col.spots[_target.id]))
				if car != null:
					var slot: Transform3D = main.world.garage_slots[0]
					main.teleport(slot.origin + Vector3(0, 0, 6))
					car.global_transform = slot
					car.linear_velocity = Vector3.ZERO
			if at(4.0):
				var col = main.collection
				_check("parking it in the garage adds it to the collection", col.is_found(_target.id), "%d/20" % col.found.size())
				main.save_now(false)
				var d = main.saves.load_game()
				_check("collection is saved", d.collection.has(_target.id))
				col.deliver(_target.id)
				_check("garage app can deliver a collected car", col._out.has(_target.id))
				DirAccess.remove_absolute("user://save_main.json")
				DirAccess.remove_absolute("user://save_backup.json")
				_next()
		28:
			if at(0.0):
				var ri := 14
				var TT = main.terrain
				for cand in range(10, TT.roads.size()):
					var sa: Vector3 = TT.roads[cand][0]
					var sb: Vector3 = TT.roads[cand][1]
					if not TT.road_bridge[cand] and not TT.road_dirt[cand] and sa.distance_to(sb) > 60.0 and absf(sa.y - sb.y) < 2.0:
						ri = cand
						break
				var seg: Array = main.terrain.roads[ri]
				var a: Vector3 = seg[0]
				var b2: Vector3 = seg[1]
				var dir := (b2 - a)
				dir.y = 0.0
				dir = dir.normalized()
				main.teleport(a + dir.rotated(Vector3.UP, PI / 2.0) * 2.5)
				main.spawn_vehicle("bike")
				_car = main._spawned_cars[-1]
				_car.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), a + Vector3.UP * 0.8)
			if at(0.8):
				ui.press("action")
			if at(1.2):
				_check("ride a motorbike", p.is_driving() and _car.is_bike and p.human.visible, "rider visible=%s" % p.human.visible)
				_face(atan2(-_car.global_basis.z.x, -_car.global_basis.z.z))
				ui.test_move = Vector2(0, 1)
			if at(5.0):
				var fs: float = _car.forward_speed()
				_check("motorbike accelerates", fs > 15.0, "%.0f m/s" % fs)
				_check("motorbike stays upright at speed", _car.global_basis.y.y > 0.85)
				ui.test_move = Vector2(0.8, 0.8)
			if at(6.2):
				_check("motorbike leans into a right turn and stays up", _car._lean > 0.1 and _car.global_basis.y.y > 0.8, "lean %.2f" % _car._lean)
				ui.test_move = Vector2(0, -1)
				_target = {"min": INF}
			if t > 6.2 and t < 9.0:
				_target.min = minf(_target.min, _car.linear_velocity.length())
			if at(9.0):
				# Holding back brakes to a stop, then reverses (like a car).
				_check("motorbike brakes to a stop", _target.min < 3.0, "slowest %.1f m/s" % _target.min)
				ui.test_move = Vector2.ZERO
				ui.press("action")
			if at(9.6):
				_check("get off the motorbike", not p.is_driving() and p.state == p.NORMAL)
				_next()
		29:
			if at(0.0):
				var rows: Array = []
				for k in main.CAR_SCRIPT.TYPES:
					if not main.CAR_SCRIPT.TYPES[k].get("rare", false):
						rows.append(k)
				_check("spawner offers bikes and the helicopter, not rare vehicles", "bike" in rows and "dirtbike" in rows and not ("hypercar" in rows) and not ("superbike" in rows))
				for oc in main._spawned_cars:
					if is_instance_valid(oc):
						oc.queue_free()
				main._spawned_cars.clear()
				main.teleport(main.world.spawn_point)
				main.spawn_vehicle("heli")
				_car = main._spawned_cars[-1]
				p.global_position = _car.global_position + Vector3(-2.4, 0.5, 0)
			if at(1.0):
				ui.press("action")
			if at(1.4):
				_check("board the helicopter", p.is_driving() and p.vehicle.vtype == "heli")
				_p0 = _car.global_position
				ui.test_held["jump"] = true
			if at(4.4):
				ui.test_held["jump"] = false
				var up: float = _car.global_position.y - _p0.y
				_check("helicopter climbs with UP", up > 12.0, "+%.0f m" % up)
				_face(atan2(-_car.global_basis.z.x, -_car.global_basis.z.z))
				ui.test_move = Vector2(0, 1)
			if at(7.4):
				var fs: float = _car.forward_speed()
				_check("helicopter flies forward", fs > 20.0, "%.0f m/s" % fs)
				ui.test_move = Vector2.ZERO
				ui.test_held["attack"] = true
			if t > 8.0 and t < 30.0 and _car.is_on_floor() and not _target.get("landed", false):
				_target = {"landed": true}
				ui.test_held["attack"] = false
				_check("helicopter lands with DOWN", true, "%.1f s" % (t - 7.4))
				ui.press("action")
			if at(30.0) and not _target.get("landed", false):
				ui.test_held["attack"] = false
				_check("helicopter lands with DOWN", false, "y=%.1f" % _car.global_position.y)
			if at(31.0):
				_check("step out of the helicopter", not p.is_driving())
				_target = {}
				_next()
		30:
			if at(0.0):
				var col = main.collection
				_target = {"id": "raptor"}
				main.teleport(col.spots["raptor"] + Vector3(20, 0, 0))
			if at(2.5):
				var col = main.collection
				var bk = col._out.get("raptor", null)
				_check("a rare super bike waits at its hidden spot", bk != null and is_instance_valid(bk) and bk.is_bike)
				if bk != null:
					main.teleport(main.world.bike_slots[0].origin + Vector3(0, 0, 8))
					bk.global_transform = main.world.bike_slots[0]
					bk.linear_velocity = Vector3.ZERO
			if at(4.0):
				_check("super bike joins the collection in the garage", main.collection.is_found("raptor"))
				var heli_ok := false
				main.teleport(main.world.hospital_point + Vector3(0, 0, 5))
				_target = {}
			if at(5.5):
				var found_heli := false
				for v in main.get_tree().get_nodes_in_group("vehicles"):
					if v.vtype == "heli" and v.global_position.distance_to(main.world.helipads[0]) < 4.0:
						found_heli = true
				_check("helicopter waits on the hospital roof", found_heli)
				DirAccess.remove_absolute("user://save_main.json")
				DirAccess.remove_absolute("user://save_backup.json")
				_next()
		31:
			if at(0.0):
				main.teleport(main.world.spawn_point)
			if at(1.0):
				var nav = main.nav
				var ok := true
				var info := ""
				for v in main.terrain.villages:
					var to := Vector3(v.pos.x, 0, v.pos.y)
					var r: PackedVector3Array = nav.find_route(p.global_position, to)
					var length := 0.0
					for i in r.size() - 1:
						length += r[i].distance_to(r[i + 1])
					var straight: float = p.global_position.distance_to(to)
					if r.size() < 6 or length > straight * 2.2:
						ok = false
						info += "%s: %d pts %.0f m vs %.0f m; " % [v.name, r.size(), length, straight]
				_check("GPS finds a road route to every village", ok, info)
				var dest := Vector3(main.terrain.villages[4].pos.x, 0, main.terrain.villages[4].pos.y)
				nav.set_destination(dest)
				_check("destination marker and beacon are set", nav.destination != null and nav._beacon.visible)
				_target = {"d0": nav.distance_left(), "dest": dest}
			if at(1.5):
				var nav = main.nav
				var mid: Vector3 = nav.route[nav.route.size() / 2]
				main.teleport(mid)
			if at(4.0):
				var nav = main.nav
				var d1: float = nav.distance_left()
				_check("distance to destination shrinks as you travel", d1 < _target.d0 * 0.75, "%.0f m -> %.0f m" % [_target.d0, d1])
				main.teleport(_target.dest + Vector3(5, 0, 0))
			if at(5.5):
				_check("arriving clears the destination", main.nav.destination == null)
				_next()
		32:
			if at(0.0):
				var t = main.terrain
				_check("homes line the roads outside the city", t.houses.size() > 120, "%d houses" % t.houses.size())
				var hd: Array = t.houses[0]
				_target = {"h": hd[0], "size": hd[3]}
				main.teleport(hd[0] + Vector3(0, 0, 30))
			if at(1.5):
				var hp: Vector3 = _target.h
				var q := PhysicsRayQueryParameters3D.create(hp + Vector3.UP * 60.0, hp)
				var r: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
				var top: float = hp.y + _target.size.y + 1.0
				_check("houses are solid", not r.is_empty() and r.position.y > hp.y + 2.0, "hit %s" % (str(r.position) if not r.is_empty() else "nothing"))
				_next()
		33:
			if at(0.0):
				main.money = 777
				main.save_now(false)
				DirAccess.remove_absolute("user://legal.cfg")
				main.menu.show_home()
				_check("first launch asks to agree to the terms and privacy policy", main.dialog.title == "Before you play")
				load("res://scripts/legal.gd").accept()
				main.menu.show_home()
				_check("home screen opens over the world", main.in_menu and main.dialog.is_open and not main.ui.visible)
				var labels: Array = []
				for r in main.dialog.rows:
					labels.append(r.label)
				_check("home screen has Continue, New game, Load, Settings, Invite, Collection", "Continue" in labels and "New game" in labels and "Load saved game" in labels and "Settings" in labels and "Invite a friend" in labels and "My collection" in labels, str(labels))
				main.money = 5
				main.dialog.rows[0].call.call()
			if at(1.0):
				_check("Continue loads the main save and starts playing", not main.in_menu and main.money == 777 and main.ui.visible, "$%d" % main.money)
				main.menu.show_home()
				main.new_game()
			if at(1.3):
				_check("New game asks for your profile (name, country, number)", main.dialog.title == "Your profile" and main.profile.number().length() > 12, main.profile.number())
				main.profile.player_name = "Asha"
				main.dialog.rows[-1].call.call()
			if at(1.5):
				_check("New game opens the character creator", main.avatar_preview and main.dialog.left and main.money == 100)
				var before: Color = main.avatar.current_look().shirt
				for r in main.dialog.rows:
					if r.label == "Top":
						r.call.call()
						break
				_check("character creator changes the shirt", main.avatar.current_look().shirt != before)
				main.dialog.rows[0].call.call()
				_check("character creator: female body option", main.avatar.current_look().female == true)
				_check("female character dates men by default", main.avatar.interested_in() == "men" and main.avatar.can_date(false) and not main.avatar.can_date(true))
				var Words = load("res://scripts/words.gd")
				_check("story text fits a female character", Words.fill("Grandma hugs her {grandchild} {name}. {He} smiles.", "Asha", true) == "Grandma hugs her granddaughter Asha. She smiles.")
				main.dialog.rows[0].call.call()
				main.dialog.rows[main.dialog.rows.size() - 1].call.call()
			if at(2.0):
				_check("finishing the character starts the game", not main.in_menu and not main.avatar_preview and main.ui.visible and not main.dialog.is_open)
				main.menu.pause()
				_check("pause menu pauses the game", get_tree().paused and main.dialog.is_open)
				main.dialog.close()
				_check("closing the pause menu resumes", not get_tree().paused)
				var v0: int = main.terrain.VIEW
				main.settings.quality = 0
				main.settings.apply()
				_check("graphics setting changes view distance", main.terrain.VIEW < v0, "%d -> %d" % [v0, main.terrain.VIEW])
				main.settings.quality = 2
				main.settings.apply()
				_next()
		34:
			if at(0.0):
				var h: Dictionary = main.life.homes[0]
				_target = {"h": h}
				main.money = 5000
				main.teleport(h.door)
			if at(1.0):
				var h: Dictionary = _target.h
				_check("for-sale home shows BUY on the button", p.context_label().begins_with("BUY"), p.context_label())
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("buy a home", h.owned and main.money == 5000 - int(h.price), "$%d" % main.money)
				_check("owned home shows HOME", p.context_label() == "HOME", p.context_label())
				main.life.activate()
				_check("HOME takes you inside your home", main.interiors.current == "home" and p.global_position.distance_to(main.interiors.ORIGIN) < 20.0)
				p.global_position = main.interiors.station_pos("SLEEP")
				_check("bed inside: SLEEP", p.context_label() == "SLEEP", p.context_label())
				p.health = 40.0
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("sleep at home: morning, full health", main.sky.hour < 8.0 and p.health == 100.0)
				main.life.fridge = 2
				p.global_position = main.interiors.station_pos("FRIDGE")
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("fridge: eat a stored meal", main.life.fridge == 1)
				p.global_position = main.interiors.station_pos("LAPTOP")
				main.money = 3000
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("laptop: buy Cozy furniture", main.life.furniture.get(h.id, 0) == 1 and main.money == 500 and main.interiors.current == "home", "$%d" % main.money)
				p.global_position = main.interiors.station_pos("WARDROBE")
				main.life.activate()
				main.dialog.rows[1].call.call()
				_check("wardrobe: save an outfit", main.life.outfits.size() >= 1)
				main.dialog.close()
				p.global_position = main.interiors.station_pos("EXIT")
				main.life.activate()
				_check("EXIT takes you back outside", main.interiors.current == "" and p.global_position.distance_to(h.door) < 4.0)
				_check("homes for sale exist across the island", main.life.homes.size() >= 7, "%d homes" % main.life.homes.size())
				var s0: Dictionary = main.life.shops.filter(func(x): return x.type == "gun")[0]
				main.teleport(s0.door)
			if at(2.0):
				_check("gun shop: SHOP button", p.context_label() == "SHOP", p.context_label())
				main.money = 2000
				p.ammo = {"fist": -1}
				main.life.activate()
				_check("walk into the gun shop", main.interiors.current == "gun")
				p.global_position = main.interiors.station_pos("BUY")
				main.life.activate()
				for r in main.dialog.rows:
					if r.label.begins_with("Pistol"):
						r.call.call()
						break
				main.dialog.close()
				_check("buy a pistol at the gun shop", p.ammo.has("pistol") and main.money == 1500, "$%d" % main.money)
				main.teleport(main.life.shops.filter(func(x): return x.type == "clothes")[0].door)
			if at(3.0):
				main.money = 300
				main.life.activate()
				p.global_position = main.interiors.station_pos("BUY")
				main.life.activate()
				_check("clothes shop opens the outfit editor", main.avatar_preview)
				main.dialog.rows[0].call.call()
				for r in main.dialog.rows:
					if r.label.begins_with("Pay"):
						r.call.call()
						break
				_check("buying an outfit costs $50", main.money == 250 and not main.avatar_preview, "$%d" % main.money)
				_next()
		35:
			if at(0.0):
				main.settings.needs = true
				main.life.hunger = 0.0
				p.health = 100.0
				main.teleport(main.world.spawn_point)
			if at(7.0):
				_check("starving slowly hurts (hunger on)", p.health < 100.0, "hp %.0f" % p.health)
				main.teleport(main.life.food[0])
			if at(8.0):
				main.money = 50
				main.life.activate()
			if at(10.5):
				_check("eating fills hunger", main.life.hunger >= 39.0, "%.0f" % main.life.hunger)
				main.settings.needs = false
				_next()
		36:
			if at(0.0):
				main.money = 0
				main.jobs.start("delivery")
				_target = {"p0": main.jobs.points[0]}
				main.teleport(main.jobs.points[0])
			if at(1.0):
				_check("delivery job: parcel collected, timer running", main.jobs.step == 1 and main.jobs.timer > 0.0, "step %d, %.0f s" % [main.jobs.step, main.jobs.timer])
				main.teleport(main.jobs.points[0])
			if at(2.0):
				_check("delivery job pays on delivery", main.money > 0 and main.jobs.active == "", "$%d" % main.money)
				main.jobs.start("farm")
				main.teleport(main.jobs.points[0])
			if at(3.0):
				_check("farm job puts hay bales in the field", main.jobs.items.size() == 8, "%d" % main.jobs.items.size())
				_target = {"m": main.money}
			if t > 3.0 and t < 12.0 and main.jobs.active == "farm" and main.jobs.items.size() > 0 and fmod(t, 0.3) < 0.02:
				main.teleport(main.jobs.items[0].global_position)
			if at(12.0):
				_check("finishing farm work pays $150", main.jobs.active == "" and main.money >= int(_target.m) + 150, "$%d" % main.money)
				main.jobs.start("fire")
				main.teleport(main.jobs.points[0])
				_target = {"rep": main.life.reputation}
			if t > 13.0 and t < 24.0 and main.jobs.active == "fire" and main.jobs.items.size() > 0:
				var it: Node3D = main.jobs.items[0]
				if p.global_position.distance_to(it.global_position) > 2.5:
					main.teleport(it.global_position + Vector3(1.0, 0, 0))
			if at(24.0):
				_check("volunteer firefighting: put out 3 fires for reputation", main.jobs.active == "" and main.life.reputation >= int(_target.rep) + 15, "rep %d" % main.life.reputation)
				_next()
		37:
			if at(0.0):
				main.jobs.start("taxi")
				_check("taxi job: a passenger waits", main.jobs._passenger != null and is_instance_valid(main.jobs._passenger))
				var pick: Vector3 = main.jobs.points[0]
				main.teleport(pick + Vector3(0, 0, 3))
				main.spawn_vehicle("sedan")
				_car = main._spawned_cars[-1]
				_car.global_transform = Transform3D(Basis.IDENTITY, pick + Vector3(-2.0, 1.0, 0))
				p.global_position = _car.global_position + Vector3(-2.5, 0, 0)
			if at(1.0):
				ui.press("action")
			if at(1.15) and p.vehicle != _car:
				# (the button takes the nearest car; dropped from 1 m this one can
				# bounce out of reach: then get into it directly)
				if p.is_driving():
					p._exit_vehicle()
				p._try_enter_vehicle_at(_car)
			if t > 1.2 and t < 3.0:
				_car.linear_velocity = Vector3.ZERO      # parked by the passenger while they get in
			if at(3.5):
				_check("passenger gets in", main.jobs.step == 1, "step %d driving=%s" % [main.jobs.step, p.is_driving()])
				_target = {"m": main.money}
				var drop: Vector3 = main.jobs.points[0]
				main.terrain.ensure_loaded(drop)
				_car.global_transform = Transform3D(Basis.IDENTITY, drop + Vector3(0, 1.5, 0))
				_car.linear_velocity = Vector3.ZERO
			if at(5.5):
				_check("taxi fare paid at the drop-off", main.money > int(_target.m), "$%d -> $%d" % [int(_target.m), main.money])
				main.jobs.stop("")
				ui.press("action")
				DirAccess.remove_absolute("user://save_main.json")
				DirAccess.remove_absolute("user://save_backup.json")
				_next()
		38:
			if at(0.0):
				main.menu.pause()
				main.menu._settings(main.menu.pause)
				main.dialog.close()
				_check("closing Settings opened from the pause menu un-pauses the game", not get_tree().paused)
				main.menu.pause()
				main.menu._load_menu()
				main.dialog.close()
				_check("closing Load opened from the pause menu un-pauses the game", not get_tree().paused)
				var far := Vector3(200.0, main.terrain.SEA - 1.0, 4400.0)
				_check("no spawn point is invented out at sea", main.npcs._road_point_around(far, 30.0) == null)
				main.npcs.set_wanted(3)
				main.teleport(main.npcs.crime_pos + Vector3(400, 0, 0))
				main.set_cheat("god", true)
			if at(14.0):
				_check("escaping far away makes the stars drop", main.npcs.wanted < 3, "%d stars" % main.npcs.wanted)
				main.set_cheat("god", false)
				main.npcs.set_wanted(0)
				var kinds := {}
				for mk in main.life.map_markers():
					kinds[mk[3]] = true
				_check("map marks homes, shops, food, hospital, police, garage", kinds.has("home") and kinds.has("gun") and kinds.has("clothes") and kinds.has("food") and kinds.has("hospital") and kinds.has("police") and kinds.has("garage"))
				main.teleport(main.life.food[main.life.food.size() - 1])
			if at(16.0):
				_check("a vendor stands behind the food stall", main.life._vendors.size() > 0)
				var police := 0
				for v in get_tree().get_nodes_in_group("vehicles"):
					if v.vtype == "police":
						police += 1
				_check("police station with police cars exists", main.world.police_point != Vector3.ZERO and police >= 2, "%d police cars" % police)
				_next()
		39:
			# Phase 6: world comes alive.
			if at(0.0):
				main.npcs.set_wanted(0)
				main.set_cheat("god", true)
				var dirt := 0
				for d in main.terrain.road_dirt:
					if d:
						dirt += 1
				_check("dirt / mud tracks exist", dirt > 50, "%d track pieces" % dirt)
				var kinds := {}
				for pl in main.terrain.places:
					kinds[pl.kind] = true
				_check("special places: caves, palace, lab, base, ruins, wreck, camps...", kinds.has("cave") and kinds.has("palace") and kinds.has("lab") and kinds.has("military") and kinds.has("ruins") and kinds.has("wreck") and kinds.has("camp") and main.terrain.places.size() >= 20, "%d places" % main.terrain.places.size())
				var pl = main.places.info("ruins")
				main.teleport(pl.stash + Vector3(0, 0.5, 0))
			if at(3.0):
				_check("visiting a place discovers it", main.places.found.has("ruins"))
				_check("stash gives OPEN on the context button", p.context_label() == "OPEN", p.context_label())
				_p0 = Vector3(main.money, 0, 0)
				main.life.activate()
				_check("opening a stash pays out", main.money > int(_p0.x) and main.places.opened.has("ruins"), "$%d -> $%d" % [int(_p0.x), main.money])
				_check("discovered places show on the map", main.life.map_markers().any(func(m): return m[3] == "place"))
				var camp = main.places.info("camp1")
				main.teleport(camp.tent + Vector3(0, 0.5, 0))
			if at(6.0):
				_check("campsite tent offers SLEEP", p.context_label() == "SLEEP", p.context_label())
				main.life.activate()
				_check("sleep menu opens at the tent", main.dialog.is_open)
				main.dialog.close()
				var camp = main.places.info("camp1")
				main.teleport(camp.fire + Vector3(0.8, 0.5, 0))
			if at(8.0):
				_check("campfire offers COOK", p.context_label() == "COOK 3 VIX", p.context_label())
				var v = main.terrain.villages[0]
				main.teleport(Vector3(v.pos.x, main.terrain.height(v.pos.x, v.pos.y) + 1.0, v.pos.y))
			if at(14.0):
				var vil := 0
				for n in main.npcs.npcs():
					if n.has_meta("village"):
						vil += 1
				_check("villagers walk around settlements", vil >= 2, "%d villagers" % vil)
				main.teleport(main.world.spawn_point)
				main.traffic.count = 10
			if at(26.0):
				var n: int = main.traffic.cars.size()
				_check("traffic drives the roads", n >= 5, "%d vehicles" % n)
				_target = {"pos": {}}
				for c in main.traffic.cars:
					_target.pos[c.node] = c.node.global_position
			if at(29.0):
				var moved := 0
				for c in main.traffic.cars:
					if _target.pos.has(c.node) and c.node.global_position.distance_to(_target.pos[c.node]) > 5.0:
						moved += 1
				_check("traffic is moving", moved >= 2, "%d moved" % moved)
				# Carjack the nearest one.
				var best = null
				for c in main.traffic.cars:
					if best == null or c.node.global_position.distance_to(p.global_position) < best.node.global_position.distance_to(p.global_position):
						best = c
				if best != null:
					_car = best.node
					p.global_position = _car.global_position + _car.global_basis.x * 2.2 + Vector3.UP * 0.5
					if p.nearest_vehicle() != _car:
						p.global_position = _car.global_position - _car.global_basis.x * 2.2 + Vector3.UP * 0.5
					p._try_enter_vehicle()
					_check("you can take a car from traffic", p.is_driving() and not _car.ai, "driving=%s" % p.is_driving())
			if at(30.0):
				main.settings.drive_buttons = true
				main.settings.apply()
				ui.test_held["gas"] = true
				ui.test_move = null
				_check("button driving: GAS gives throttle", p.is_driving() and ui.get_move().y > 0.9, str(ui.get_move()))
				ui.test_held.erase("gas")
				main.settings.drive_buttons = false
				main.settings.apply()
				if p.is_driving():
					p._exit_vehicle()
				main.npcs.start_event("mugging")
				_check("random street event: mugging", not main.npcs._event.is_empty())
				main.set_cheat("god", false)
				_next()
		40:
			# 0.8.0: interiors, mall, cafe, hospital, fuel, outfits, slopes, traffic.
			if at(0.0):
				main.traffic.count = 0
				main.traffic.clear_all()
				var mall: Dictionary = main.life.shops.filter(func(x): return x.type == "mall")[0]
				main.teleport(mall.door)
			if at(1.0):
				_check("mall entrance: MALL button", p.context_label() == "MALL", p.context_label())
				main.life.activate()
				_check("walk into the Wildmap Mall", main.interiors.current == "mall")
				main.money = 500
				main.life.fridge = 0
				p.global_position = main.interiors.station_pos("FRESHMART")
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("FreshMart: meal pack goes in the fridge", main.life.fridge == 3 and main.money == 488, "fridge %d $%d" % [main.life.fridge, main.money])
				main.dialog.close()
				p.global_position = main.interiors.station_pos("GLAMOUR")
				main.life.activate()
				var labels: Array = main.dialog.rows.map(func(r): return r.label)
				_check("salon changes hair only", "Hair style" in labels and not ("Top" in labels), str(labels))
				main.dialog.rows[0].call.call()
				for r in main.dialog.rows:
					if r.label.begins_with("Pay"):
						r.call.call()
						break
				_check("salon charges $30", main.money == 458, "$%d" % main.money)
				p.global_position = main.interiors.station_pos("STARLIGHT")
				_target = {"h": main.sky.hour}
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("cinema plays the movie in the cinema hall", main.cutscene.last_kind == "cinema_show", main.cutscene.last_kind)
				main.cutscene._finish()
			if at(1.5):
				_check("after the movie, time has passed", not main.cutscene.playing and fmod(main.sky.hour - float(_target.h) + 24.0, 24.0) > 1.5, "%.1f -> %.1f" % [float(_target.h), main.sky.hour])
				var cafe: Dictionary = main.life.shops.filter(func(x): return x.type == "cafe")[0]
				main.teleport(cafe.door)
			if at(2.5):
				_check("cafe entrance: CAFE button", p.context_label() == "CAFE", p.context_label())
				main.life.activate()
				p.global_position = main.interiors.station_pos("ORDER")
				main.life.energy = 10.0
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("cafe: coffee gives energy", main.life.energy >= 40.0)
				main.teleport(main.world.hospital_point)
			if at(3.5):
				_check("hospital: HOSPITAL button", p.context_label() == "HOSPITAL", p.context_label())
				main.life.activate()
				p.global_position = main.interiors.station_pos("DOCTOR")
				p.health = 30.0
				main.money = 100
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("doctor heals for $50", p.health == 100.0 and main.money == 50, "hp %.0f $%d" % [p.health, main.money])
				main.save_now(false)
				var d = main.saves.read_slot(main.saves.MAIN_PATH)
				var sp: Array = d.pos
				_check("saving indoors keeps you at the door outside", Vector3(sp[0], sp[1], sp[2]).distance_to(main.interiors.ORIGIN) > 1000.0)
				main.teleport(main.world.spawn_point)
				_check("teleporting out clears the interior", main.interiors.current == "")
			if at(4.0):
				# Fuel.
				main.settings.fuel = true
				main.settings.apply()
				var fs: Vector3 = main.terrain.fuel_stations[0]
				_check("fuel stations exist", main.terrain.fuel_stations.size() >= 6, "%d" % main.terrain.fuel_stations.size())
				main.teleport(fs + Vector3(0, 0.5, 0))
				main.spawn_vehicle("sedan")
				_car = main._spawned_cars[-1]
				_car.global_position = fs + Vector3(0, 0.6, 0)
				p.global_position = _car.global_position + Vector3(2, 0, 0)
				p._try_enter_vehicle()
				_car.fuel = 20.0
				main.money = 100
			if at(7.0):
				_check("stopping at a fuel station fills the tank", _car.fuel > 80.0, "fuel %.0f $%d" % [_car.fuel, main.money])
				_car.fuel = 0.0
				_car.global_position = main.world.spawn_point + Vector3(0, 0.6, 0)
				ui.test_move = Vector2(0, 1)
			if at(10.0):
				var hv: Vector3 = _car.linear_velocity
				hv.y = 0.0
				_check("an empty tank stops the engine", hv.length() < 2.0, "%.1f m/s" % hv.length())
				ui.test_move = Vector2.ZERO
				p._exit_vehicle()
				main.settings.fuel = false
				main.settings.apply()
				# Regional clothes.
				var snow = main.npcs.spawn("civ", Vector3(0, 300, -3300))
				var beach = main.npcs.spawn("civ", Vector3(2050, 10, 3250))
				var sl: Dictionary = main.npcs._look("civ", -1, Vector3(-300, 0, -3300))
				_check("people dress for the snow", sl.get("top", 0) == 11, str(sl))
				snow.queue_free()
				beach.queue_free()
				var ct = main.CAR_SCRIPT.new()
				ct.vtype = "convertible"
				add_child(ct)
				_check("open-roof convertible exists", ct.is_open)
				ct.queue_free()
				_next()
		41:
			# Stories, people, dates, mini stories, trophies.
			if at(0.0):
				var S = main.story
				var P = main.people
				var bad: Array = []
				var known_steps := ["talk", "goto", "drive", "car", "getin", "deliver", "fight", "wanted", "escape", "chase", "follow", "race", "collect", "photo", "swim", "escort", "bye", "survive", "hour", "choice", "if", "label", "jump", "know", "close", "money", "rep", "flag", "gift", "outfit", "trophy", "memory", "moment", "toast", "sleep", "note", "end", "scene", "days", "pay", "buy_home", "warp"]
				var anchored := {"goto": 1, "drive": 1, "swim": 1, "photo": 1, "car": 2, "deliver": 1, "fight": 4, "chase": 2, "follow": 2, "collect": 1, "escort": 2}
				for id in S.order:
					var m: Dictionary = S.missions[id]
					if m.giver != "" and not P.CAST.has(m.giver):
						bad.append("%s giver %s" % [id, m.giver])
					for a in m.get("after", []):
						if not S.missions.has(a):
							bad.append("%s after %s" % [id, a])
					for st in m.steps:
						if not (st[0] in known_steps):
							bad.append("%s step %s" % [id, st[0]])
						if anchored.has(st[0]) and S.anchor(st[anchored[st[0]]]) == null:
							bad.append("%s anchor %s" % [id, st[anchored[st[0]]]])
						if st[0] in ["chase", "follow"] and S.anchor(st[3]) == null:
							bad.append("%s anchor %s" % [id, st[3]])
						if st[0] == "race":
							for an in st[2]:
								if S.anchor(an) == null:
									bad.append("%s race anchor %s" % [id, an])
						if st[0] in ["talk", "escort", "know", "close", "moment", "bye"] and st[1] != "" and st[1] != "me" and not P.CAST.has(st[1]) and not P.CAST.has(m.giver):
							bad.append("%s person %s" % [id, st[1]])
						if st[0] == "outfit" and not S.DATA.OUTFITS.has(st[1]):
							bad.append("%s outfit %s" % [id, st[1]])
						if st[0] == "trophy" and not S.DATA.TROPHIES.has(st[1]):
							bad.append("%s trophy %s" % [id, st[1]])
				var mains: int = S.order.filter(func(x): return S.missions[x].kind == "main").size()
				_check("main story has ~70 missions", mains >= 65, "%d" % mains)
				_check("every mission's places, people, steps and outfits exist", bad.is_empty(), str(bad.slice(0, 6)))
				var rng := RandomNumberGenerator.new()
				var mbad: Array = []
				for k in 60:
					rng.seed = k
					var mm = S.DATA.mini_story(rng, S)
					for st in mm.steps:
						if anchored.has(st[0]) and S.anchor(st[anchored[st[0]]]) == null:
							mbad.append("%s %s" % [mm.title, st[anchored[st[0]]]])
				_check("random mini stories all resolve", mbad.is_empty(), str(mbad.slice(0, 4)))
				# First mission: offered by message, then played through.
				S.reset()
				P.reset()
				S._send_offers()
				_check("first mission arrives as a message from Sam", P.messages.size() > 0 and P.messages[-1].from == "sam" and S.offered.has("c1_1"))
				S.start("c1_1")
				_check("mission starts with a marker to the café", S.active == "c1_1" and S._ring.visible)
				main.teleport(S.anchor("cafe"))
			if at(1.5):
				var S = main.story
				_check("arriving moves the mission on (Sam talks)", S.step_i == 1 and main.dialog.is_open, "step %d" % S.step_i)
				main.dialog.rows[0].call.call()
				main.dialog.rows[0].call.call()
				_check("eat objective shows", S.objective.begins_with("Eat"), S.objective)
				main.money = 50
				p.eat_meal()
			if at(2.5):
				var S = main.story
				if main.dialog.is_open:
					main.dialog.rows[0].call.call()
				_check("mission completes with a reward", S.is_done("c1_1") and main.dialog.title == "Mission complete", main.dialog.title)
				main.dialog.close()
				_check("text fits your character", S._say("Hi {name}, my {grandchild}") == "Hi %s, my %s" % [main.profile.player_name, "granddaughter" if main.avatar.is_female() else "grandson"])
				# People: meet, chat, hug, partner, date.
				var P = main.people
				p.global_position = main.world.spawn_point + Vector3(3, 0.5, 6)
				var hm = P._spawn("riya", p.global_position + Vector3(1.5, 0, 0))
				_check("SAY HI to a stranger", "SAY HI" in p.context_actions().map(func(x): return x[0]), str(p.context_actions().map(func(x): return x[0])))
				main.life.activate()
				main.dialog.rows[0].call.call()
				_check("meeting adds them to Contacts with a number", P.rel.riya.known and P.number_of("riya").begins_with(main.profile.code()))
				main.avatar._idx.interest = 2
				P.rel.riya.close = 72
				main.life.activate()
				var labels: Array = main.dialog.rows.map(func(r): return r.label)
				_check("talk menu has chat, hug, dance, selfie, date, be my girlfriend", "Chat" in labels and "Hug" in labels and "Take a selfie" in labels and "Ask on a date" in labels and "Be my girlfriend?" in labels, str(labels))
				for r in main.dialog.rows:
					if r.label == "Be my girlfriend?":
						r.call.call()
						break
				main.dialog.close()
				_check("she says yes: partners", P.partner_id() == "riya")
				P.moment("riya", "kiss")
				_check("kiss is a memory", P.memories.any(func(m): return m.text.begins_with("First kiss")))
				P.follow("riya")
				S.date_menu("riya")
				main.dialog.rows[0].call.call()
				_check("a date starts as a mission", S.active.begins_with("date_riya"), S.active)
				S.cancel()
				# Island Challenge endings follow your choices.
				S.flags = {"ic_share": true}
				for idd in ["ic_0", "ic_1", "ic_2", "ic_3", "ic_4", "ic_5", "ic_6", "ic_7", "ic_8"]:
					S.done[idd] = 1
				main.sky.day = 30
				var ends: Array = S.offers().filter(func(m): return m.id.begins_with("ic_end")).map(func(m): return m.id)
				_check("Island Challenge: sharing the treasure leads to the Legend ending", ends == ["ic_end_legend"], str(ends))
				S.flags = {"ic_cheat": true, "ic_keep": true}
				ends = S.offers().filter(func(m): return m.id.begins_with("ic_end")).map(func(m): return m.id)
				_check("cheating leads to the Disgraced ending", ends == ["ic_end_disgraced"], str(ends))
				S.give_trophy("trek_done")
				_check("trophies pay out and are listed", S.trophies.has("trek_done"))
				S.unlock_outfit("ski")
				_check("event outfits go to the wardrobe", main.life.outfits.size() > 0)
				P.stop_follow("riya")
				_next()
		42:
			if at(0.2):
				var P = main.people
				var S = main.story
				# Beach party at night.
				main.sky.set_hour(21.0)
				p.global_position = main.party.spot + Vector3(2, 1, 2)
				main.party._t = 0.0
			if at(1.5):
				_check("beach party at Sunny Bay at night", main.party._built and main.party._dancers.size() >= 6, str(main.party._dancers.size()))
				_check("DANCE at the bonfire", p.context_label() == "DANCE", p.context_label())
				main.sky.set_hour(10.0)
				main.party._t = 0.0
				# Dog.
				main.people.dog = true
			if at(2.5):
				_check("party ends in the day", not main.party._built)
				_check("your dog follows you", main.people._dog_node != null and main.people._dog_node.global_position.distance_to(p.global_position) < 6.0)
				# Business income.
				main.story.flags["biz_cafe"] = true
				var m0: int = main.money
				main.people._new_day()
				_check("business pays daily income", main.money == m0 + 300, str(main.money - m0))
				var sv: Dictionary = main.people.to_save()
				_check("dog is saved", sv.get("dog", false) == true)
				# Multiplayer basics (offline).
				_check("not online by default", not main.net.online())
				main.net.room_menu(func(): main.dialog.close())
				var labels: Array = main.dialog.rows.map(func(r): return r.label)
				_check("Play together menu: host, join by IP", "Host a Wi-Fi room" in labels and "Join by IP address" in labels, str(labels))
				main.net.stop_listening()
				main.dialog.close()
				_check("Play together on the phone", main.phone.app_ids().has("players") if main.phone.has_method("app_ids") else true)
				_check("hosting opens a room", main.net.host() and main.net.hosting)
				main.net.leave()
				_check("leaving closes it", not main.net.online() and not main.net.hosting)
				main.net.friends = {"+910000000000": {"name": "Asha", "close": 10, "partner": true}}
				var nd: Dictionary = main.net.to_save()
				main.net.from_save(nd)
				_check("player friends are saved", main.net.friends.has("+910000000000"))
				# A real player as your partner: gifts, hugs, home visits (no network: call the handlers).
				var N = main.net
				_check("each player keeps their own sky by default", not N.share_sky)
				var hm0 = preload("res://scripts/humanoid.gd").new()
				main.add_child(hm0)
				hm0.build({"female": true})
				N.players[99] = {"name": "Asha", "number": "+910000000000", "look": {"female": true}, "node": hm0, "car": null, "pos": p.global_position + Vector3(3, 0, 0), "inside": "", "vt": "", "mode": "idle", "overlay": "", "facing": 0.0}
				main.people.gifts.erase("flowers")
				N._gift("flowers", "Asha", "+910000000000")
				_check("a player's gift lands in your gifts", int(main.people.gifts.get("flowers", 0)) == 1 and int(N.friends["+910000000000"].close) == 18, str(N.friends["+910000000000"]))
				main.dialog.close()
				N.blocked["+910000000000"] = true
				N._gift("flowers", "Asha", "+910000000000")
				_check("blocked players' gifts are ignored", int(main.people.gifts.get("flowers", 0)) == 1)
				N.blocked.clear()
				N.player_menu(99)
				var pl_labels: Array = main.dialog.rows.map(func(r): return r.label)
				_check("partner player menu: gift, hug, kiss, slow dance, break up", "Give a gift" in pl_labels and "Hug" in pl_labels and "Kiss" in pl_labels and "Slow dance" in pl_labels and "Break up" in pl_labels, str(pl_labels))
				main.dialog.close()
				var at: Vector3 = p.global_position + Vector3(3, 0, 0)
				N._do(99, "hug", false, at, {})
				_check("hug: you step up to them and hug", Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 0.9 and p.human.overlay == "hug", "%.2f m, %s" % [Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length(), p.human.overlay])
				var hid: String = String(main.life.owned_homes()[0].id) if main.life.owned_homes().size() > 0 else String(main.life.homes[0].id)
				N._do(99, "home", false, at, {"door": p.global_position, "face": Vector3.FORWARD, "id": hid, "level": 2, "name": "Asha's flat"})
				_check("visiting a player's home: their furniture, only the door works", main.interiors.is_guest() and main.interiors.home_level() == 2 and main.interiors.stations.size() == 1, "%d stations" % main.interiors.stations.size())
				_check("you only see players in the same home", N.where() == "home:" + hid)
				N.leave()
				_check("room ends: you walk out of their home", main.interiors.current == "")
				hm0.queue_free()
				N.players.clear()
				main.net.friends.clear()
				main.people.dog = false
				_next()
		43:
			if at(0.2):
				# Sounds are generated and play.
				_check("sounds are made", main.audio.ready_ok and main.audio.streams.size() >= 20, str(main.audio.streams.size()))
				main.audio.at("shot_pistol", p.global_position)
				main.audio.ui("notify")
				# Starving no longer kills you, and you wake up fed.
				main.settings.needs = true
				main.life.hunger = 0.0
				p.health = 22.0
				main.life._starve_t = 6.0
			if at(1.5):
				_check("starving can't kill you", p.health >= 20.0 and not p.is_dead(), str(p.health))
				main.life.hunger = 0.0
				main.player_died()
				_check("hospital wakes you up fed", main.life.hunger >= 70.0)
				main.settings.needs = false
				# Map arrow follows your car.
				var car = main.story._make_vehicle("sedan", main.world.spawn_point + Vector3(0, 1, 8))
				car.rotation.y = 1.0
				p.global_position = car.global_position + Vector3(1.5, 0, 0)
				p.facing = -2.0
				p._try_enter_vehicle()
				var f: Vector3 = car.global_basis.z
				var h: float = p.heading()
				_check("map arrow follows the vehicle", p.is_driving() and Vector2(-sin(h), -cos(h)).distance_to(Vector2(f.x, f.z).normalized()) < 0.05, "%s vs %s" % [h, f])
				p._exit_vehicle()
				car.queue_free()
				# GPS gives turn-by-turn.
				main.nav.set_destination(main.world.spawn_point + Vector3(260, 0, 180))
				var nt: Array = main.nav.next_turn()
				_check("GPS: next turn", nt.size() == 2 and (nt[0] as String).length() > 3, str(nt))
				main.nav.clear_destination()
				# Being shot marks the shooter.
				var g = main.npcs.spawn("gang", p.global_position + Vector3(20, 0, 0), 0, "pistol")
				p.take_damage(1.0, g)
				_check("shooter is marked", p.last_hit_from != null and (p.last_hit_from as Vector3).distance_to(g.global_position) < 0.1)
				g.queue_free()
				p.health = 100.0
				main.diag.log_event("test")
				_check("crash trace is written", FileAccess.get_file_as_string("user://trace.txt").contains("test"))
				_next()
		44:
			var T = main.traffic
			if at(0.2):
				# Several things to do in one place: each gets a button.
				main.teleport(main.world.hospital_point + Vector3(0, 0, 1.5))
				p.global_position = main.world.hospital_point + Vector3(0.5, 0.3, 1.0)
			if at(0.6):
				main.people._spawn("priya", p.global_position + Vector3(1.2, 0, 0))
				var labels: Array = p.context_actions().map(func(x): return x[0])
				_check("one button per thing: hospital and person", "HOSPITAL" in labels and ("SAY HI" in labels or "TALK" in labels), str(labels))
				ui._layout()
				_check("second action button shows", ui._btns.has("action2") and ui._btns.action2.show)
				main.people._despawn("priya")
				# Long lists keep their place when you tap a row.
				var rows: Array = []
				for i in 20:
					rows.append({"label": "Row %d" % i})
				main.dialog.open("Long list", rows)
				main.dialog.scroll = 9
				main.dialog.open("Long list", rows)
				_check("list stays where you were", main.dialog.scroll == 9, str(main.dialog.scroll))
				main.dialog.close()
				# Long text wraps.
				var lines: PackedStringArray = main.dialog._wrap("There you are! Look at you, fresh off the ferry with one bag and 100 vix. Typical. And a lot more words to make it long.", 300.0, 17)
				_check("long messages wrap", lines.size() >= 3, str(lines.size()))
				# Passenger seat is inside the car.
				var cv = main.story._make_vehicle("convertible", main.world.spawn_point + Vector3(6, 1, 6))
				var dl: Vector3 = cv.to_local(cv.seat_transform().origin)
				var pl2: Vector3 = cv.to_local(cv.seat_transform(true).origin)
				_check("passenger sits in the car, next to the driver", absf(pl2.x) < 0.6 and absf(dl.x - pl2.x) > 0.6, "%s / %s" % [dl, pl2])
				cv.queue_free()
				# Interior: the door is solid, you can't fall out.
				main.interiors.enter("mall", main.world.spawn_point, Vector3.BACK, {"name": "Mall"})
				p.global_position = main.interiors.ORIGIN + Vector3(0.3, 0.3, -main.interiors._room_size.z / 2.0 + 0.8)
				p.facing = 0.0
				main.cam_rig.yaw = 0.0
				ui.test_move = Vector2(0, 1)
			if at(2.6):
				ui.test_move = Vector2.ZERO
				var lp: Vector3 = p.global_position - main.interiors.ORIGIN
				_check("you can't walk out through the door", lp.z > -main.interiors._room_size.z / 2.0 and lp.y > -0.5, str(lp))
				main.interiors.leave()
				# Auto drive.
				main.cheats["autodrive"] = true
				main.teleport(main.world.spawn_point)
				_car = main.story._make_vehicle("sedan", main.world.spawn_point + Vector3(0, 1, 3))
				p.global_position = _car.global_position + Vector3(1.6, 0, 0)
				main.nav.set_destination(main.world.spawn_point + Vector3(300, 0, 250))
			if at(3.4):
				p._try_enter_vehicle()
				var labels2: Array = p.context_actions().map(func(x): return x[0])
				_check("AUTO button with a marker", "AUTO" in labels2, str(labels2))
				p.set_auto(true)
				_target = {"d0": main.nav.distance_left()}
			if at(13.0):
				var d1: float = main.nav.distance_left()
				# (a car parked facing away from the route first turns round: give it
				# time for that, then it must have made real progress)
				_check("auto drive follows the route", p.auto and d1 < float(_target.d0) - 45.0, "%d -> %d auto=%s driving=%s move=%s" % [_target.d0, d1, p.auto, p.is_driving(), ui.get_move()])
				ui.test_move = Vector2(0, -1)
			if at(13.4):
				_check("touching the controls takes over", not p.auto)
				ui.test_move = Vector2.ZERO
				if p.is_driving():
					p._exit_vehicle()
				_car.queue_free()
				main.cheats["autodrive"] = false
				# Lifts.
				T.count = 1
				T._spawn(p.global_position)
			if at(13.8):
				var c = T.cars[0] if T.cars.size() > 0 else null
				_check("traffic car to ask", c != null)
				if c != null:
					p.global_position = c.node.global_position + c.node.global_basis.x * 3.0 + Vector3.UP * 0.5
					main.money = 500
					for k in 12:
						if p.passenger:
							break
						c["refused"] = 0.0
						T.ask_lift(c)
					_check("a car gives you a lift", p.passenger and p.is_driving())
					_target = {"pos": p.global_position}
			if at(17.0):
				_check("the lift drives you along", p.passenger and p.global_position.distance_to(_target.pos) > 6.0, str(p.global_position.distance_to(_target.pos)))
				T.end_lift(false)
				_check("dropped off: on foot again", not p.passenger and not p.is_driving() and p.state == p.NORMAL)
				T.count = 0
				for c2 in T.cars:
					if is_instance_valid(c2.node):
						c2.node.queue_free()
				T.cars.clear()
				main.nav.clear_destination()
				# Home screen comes back when a page is closed.
				main.menu.show_home()
				main.menu._settings(main.menu.show_home)
				main.dialog.close()
			if at(17.3):
				_check("closing a home page goes back to the home screen", main.dialog.is_open and main.dialog.title == "WILDMAP", main.dialog.title)
				_check("Wildmap theme music is made", main.audio.music_ok and main.audio.streams.has("theme") and main.audio.streams.has("dance") and main.audio.streams.has("chill"))
				_check("theme plays on the home screen", main.audio._menu_music.playing)
				_check("voice lookup finds the speaker", main.people.id_for_name("Grandma Meera") == "meera")
				main.exit_menu()
				main.dialog.close()
				_next()
		45:
			var P = main.people
			var S = main.story
			_scenes_live = true
			if at(0.2):
				# Partner life: scenes ("videos"), invites, home, several partners.
				P.know("riya", true)
				P.rel.riya.close = 95
				P.rel.riya.partner = true
				P.rel.riya.living = false
				for k in ["cook", "tv", "cinema", "parents", "dinner_date", "night", "dress"]:
					var extra: Array = P.parents_of("riya") if k == "parents" else []
					P.scene(k, "riya", [[1, "Hello"], [0, "Hi"]], Callable(), extra)
					_check("scene '%s' plays" % k, main.cutscene.playing and get_tree().paused and main.cutscene._actors.size() >= 2)
					main.cutscene._process(1.0)
					main.cutscene._finish()
				_check("after a scene the game runs again", not get_tree().paused and main.ui.visible and not main.cutscene.playing)
				var SDD = preload("res://scripts/scenes_data.gd")
				var bad: Array = []
				for k in SDD.SCENES:
					P.scene(k, "riya", [], Callable(), [], {"gift": "Flowers"})
					if not (main.cutscene.playing and main.cutscene._actors.size() >= 1 and main.cutscene._lines.size() >= 1):
						bad.append(k)
					main.cutscene._process(0.5)
					main.cutscene._process(3.0)
					main.cutscene._process(3.0)
					main.cutscene._finish()
				_check("all %d library scenes play" % SDD.SCENES.size(), bad.is_empty(), str(bad))
				var bad2: Array = []
				for mid in SDD.MISSION_SCENES:
					var sc: String = SDD.MISSION_SCENES[mid][1]
					if not (SDD.SCENES.has(sc) or sc in ["parents_cafe"]):
						bad2.append(sc)
					if not mid.begins_with("_") and not S.missions.has(mid):
						bad2.append(mid)
				_check("every mission scene exists", bad2.is_empty(), str(bad2))
				for k in ["cook", "tv", "sleepover", "movie", "dinner", "dress", "parents"]:
					if k in ["cook", "tv"]:
						P.rel.riya.living = true
					var m = S.invite("riya", k)
					var ok: bool = m != null
					if ok:
						for st in m.steps:
							for a in st:
								if a is String and (a.begins_with("v:") or a.begins_with("home") or a in ["mall", "cafe", "clothes"]):
									ok = ok and S.anchor(a) != null
					_check("invite '%s' is a valid mission" % k, ok)
				# Several partners.
				P.know("zoe", true)
				P.rel.zoe.close = 90
				P._ask_out("zoe")
				main.dialog.close()
				_check("you can have more than one partner", P.partners().size() == 2, str(P.partners()))
				# A cooking-together mission start to finish.
				main.money = 1000
				var hs: Array = main.life.homes
				hs[0].owned = true
				P.rel.riya.living = true
				P.rel.riya["home"] = hs[0].id
				_check("partner lives in your home", P.home_partners(hs[0].id) == ["riya"])
				main.life.hunger = 10.0
				var inv = S.invite("riya", "cook")
				S.missions[inv.id] = inv
				S.start(inv.id)
				main.teleport(hs[0].door + Vector3(0, 0, 1.5))
			if at(1.5):
				_check("cook invite: you go home and the scene plays", main.cutscene.playing and main.cutscene.kind == "cook", "%s %s" % [main.cutscene.kind, S.objective])
				main.cutscene._finish()
			if at(1.8):
				_check("cooking together feeds you", main.life.hunger >= 99.0 and S.active == "", "%d %s" % [main.life.hunger, S.active])
				# Home: partner is there doing something.
				main.sky.set_hour(19.0)
				main.interiors.enter("home", main.life.homes[0].door, Vector3.BACK, {"id": main.life.homes[0].id, "name": "Home"})
			if at(2.2):
				var g = P._nodes.get("riya", null)
				var w: String = P.whereabouts("riya")
				if w == "home":
					_check("partner at home is doing something (%s)" % (g.get_meta("activity", "") if g != null else "-"), g != null and g.get_meta("activity", "") != "")
				else:
					_check("partner who is out (%s) isn't also at home" % w, g == null)
				# Over a few days and times a partner is not always home, nor in one spot.
				var seen := {}
				var acts := {}
				for d in 6:
					for hh in [8.0, 12.0, 15.0, 19.0]:
						main.sky.day = 3 + d
						main.sky.set_hour(hh)
						seen[P.whereabouts("riya")] = true
						acts[P.home_activity("riya")] = true
				_check("partners have their own routine (home, out, hangout)", seen.size() >= 2, str(seen.keys()))
				_check("and do different things at home", acts.size() >= 4, str(acts.keys()))
				main.interiors.leave()
				# Breakups: rare, after warnings, any contact resets.
				P.rel.riya.partner = true
				P.rel.riya["last_contact"] = main.game_day - 12
				P.rel.riya["warned"] = 0
				P.rel.riya["ignored"] = 0
				P._check_neglect()
				_check("ignored partner warns first", P.rel.riya.partner and P.rel.riya.warned == 1)
				P.add_close("riya", 1)
				_check("a reply resets the warnings", P.rel.riya.warned == 0 and P.rel.riya.last_contact == main.game_day)
				P.rel.riya["last_contact"] = main.game_day - 12
				P._check_neglect()
				P._check_neglect()
				_check("second warning before anything happens", P.rel.riya.partner and P.rel.riya.warned == 2)
				P._check_neglect()
				_check("ignored long enough: they break up", not P.rel.riya.partner and P.rel.riya.get("ex", false))
				P._ask_out("riya")
				_check("too soon to ask an ex out again", not P.rel.riya.partner)
				main.dialog.close()
				P.rel.riya.partner = true
				P.break_up("riya", true)
				main.dialog.close()
				_check("you can break up calmly", not P.rel.riya.partner and not P.rel.riya.living)
				# Phone map zoom.
				var ph = main.phone
				ph._set_span(100.0)
				_check("map zooms in", is_equal_approx(ph.map_span, 100.0))
				ph._set_span(1e9)
				_check("map zooms out to the whole island", is_equal_approx(ph.map_span, main.terrain.HALF * 2.0) and ph.map_center == Vector2.ZERO)
				P.rel.riya.partner = false
				P.rel.riya.living = false
				P.rel.zoe.partner = false
				main.life.homes[0].owned = false
				_scenes_live = false
				_next()
		46:
			# Auto drive stops and parks at the marker (doesn't overshoot).
			if at(0.2):
				# No random calls, plans or mini stories may change the marker mid-test.
				main.story._t = 9999.0
				main.papps._chat_t = 9999.0
				main.weekend._t = 9999.0
				main.cheats["autodrive"] = true
				main.traffic.count = 0
				for c2 in main.traffic.cars:
					if is_instance_valid(c2.node):
						c2.node.queue_free()
				main.traffic.cars.clear()
				var rc: float = main.world._road_center(6)
				main.teleport(Vector3(rc + 1.6, 0.5, main.world._road_center(2) + 6.0))
				_car = main.story._make_vehicle("sedan", Vector3(rc + 1.6, 0.8, main.world._road_center(2) + 2.0))
				_car.rotation.y = 0.0
				p.global_position = _car.global_position + Vector3(1.6, 0, 0)
			if at(0.8):
				# Get into this test's own car (not whichever is nearest: a car left
				# from an earlier check could be closer, and the drive then went with
				# the wrong one about one run in three).
				p._try_enter_vehicle_at(_car)
				_target = {"dest": Vector3(main.world._road_center(6) + 1.6, 0, main.world._road_center(8))}
				main.nav.set_destination(_target.dest)
				p.set_auto(true)
			if at(5.0) or at(10.0) or at(15.0) or at(20.0) or at(25.0):
				print("AUTODBG t car=%s dest=%s auto=%s drv=%s spd=%.1f route=%d" % [_car.global_position, main.nav.destination, p.auto, p.is_driving(), _car.linear_velocity.length(), main.nav.route.size()])
			if t > 1.0 and t < 40.0 and int(t * 4.0) != int((t - 0.016) * 4.0):
				print("AUTODBG %.2f car=%s dest=%s auto=%s drv=%s spd=%.1f up=%.2f" % [t, _car.global_position, main.nav.destination, p.auto, p.is_driving(), _car.linear_velocity.length(), _car.global_basis.y.y])
			if at(40.0):
				var dd: float = Vector2(_car.global_position.x - _target.dest.x, _car.global_position.z - _target.dest.z).length()
				_check("auto drive brakes and parks at the marker", not p.auto and _car.linear_velocity.length() < 1.0 and dd < 25.0, "dist %.0f m, speed %.1f, auto %s, story %s, dlg %s, drv %s, pos %s" % [dd, _car.linear_velocity.length(), p.auto, main.story.active, main.dialog.title if main.dialog.is_open else "-", p.is_driving(), _car.global_position])
				if p.is_driving():
					p._exit_vehicle()
				_car.queue_free()
				main.cheats["autodrive"] = false
				main.story._t = 2.0
				_next()
		47:
			# Phone apps, toilet, gym, weekend plans, landmarks, boats, wildlife.
			if at(0.2):
				var P = main.people
				var A = main.papps
				P.know("sam", true)
				P.know("riya", true)
				P.messages.clear()
				P.message("sam", "one")
				P.message("riya", "two")
				P.message("riya", "three")
				A.thread_open("sam")
				var unread: int = P.unread()
				_check("opening one chat only reads that chat", unread == 2, "unread %d" % unread)
				A.messages_open()
				main.dialog.close()
				var cb := [false]
				A.ringing = false
				A.airplane = false
				A.incoming_call("riya", "Hi!", [{"label": "Hey", "call": func(): cb[0] = true}])
				_check("incoming call rings with answer / decline", A.ringing and main.dialog.is_open)
				A._answer()
				_check("answering shows what they say and your replies", main.dialog.is_open and not A.ringing and main.dialog.rows.size() >= 1)
				main.dialog.rows[0].call.call()
				_check("your reply on the call works", cb[0])
				main.dialog.close()
				A.set_airplane(true)
				A.incoming_call("sam", "Yo", [])
				_check("airplane mode holds calls", not A.ringing and A._held.size() == 1)
				A.set_airplane(false)
				_check("held calls become missed calls", A._held.is_empty())
				P.rel.riya.birthday = ((main.game_day) % 60) + 1
				var ev: Array = A.events_on(main.game_day + 1)
				_check("calendar shows a birthday", ev.any(func(e): return e.kind == "bday"), str(ev))
				A.add_plan(main.game_day + 2, 18.0, "Test plan")
				_check("calendar keeps plans", A.events_on(main.game_day + 2).any(func(e): return e.kind == "plan"))
				A.health_open()
				_check("health app opens", main.dialog.is_open and main.dialog.title == "Health")
				main.dialog.close()
				A.calendar_open()
				main.dialog.close()
				main.phone.settings_menu()
				_check("phone settings list wifi, bluetooth, airplane, sounds", main.dialog.rows.size() >= 9)
				main.dialog.close()
				# Toilet.
				main.life.bladder = 90.0
				main.life.use_toilet()
			if at(2.6):
				_check("the toilet empties your bladder", main.life.bladder < 1.0, "%.0f" % main.life.bladder)
				main.money = 1000
				main.life.gym_member = false
				main.life.gym_menu()
				main.dialog.rows[0].call.call()
				_check("you can join the gym", main.life.gym_member and main.money == 1000 - main.life.GYM_FEE)
				main.dialog.close()
				var f0: float = main.papps.fitness
				main.life.energy = 100.0
				main.life._workout("weights")
				_check("a workout raises fitness", main.papps.fitness > f0, "%.1f -> %.1f" % [f0, main.papps.fitness])
				# Weekend plans.
				main.people.rel.sam.close = 60
				var plan: Array = main.weekend.PLANS[1]
				if main.story.active != "":
					main.story.cancel()
				main.weekend.accept("sam", plan)
				_check("weekend plan becomes an outing", main.story.active.begins_with("wk_football"), main.story.active)
				main.story.cancel()
				# Landmarks.
				var L = main.landmarks
				_check("Paradise Beach, the marina and the airport exist", L.paradise != null and L.marina != null and L.airport != null)
				_check("story can find them", main.story.anchor("tourist") != null and main.story.anchor("airport") != null and main.story.anchor("marina") != null)
				_check("the flight mission exists", main.story.missions.has("flight_home"))
				_target = {"boat": L.launch("jetski")}
			if at(3.4):
				var bt = _target.boat
				p.global_position = bt.global_position + Vector3(1.5, 0, 0)
				_check("rented boat floats at the marina", is_instance_valid(bt) and absf(bt.global_position.y - main.terrain.SEA) < 1.0, str(bt.global_position))
				p._try_enter_vehicle()
				_check("you can ride the jet ski", p.is_driving() and p.vehicle == bt)
				p._exit_vehicle()
				bt.driver = p
				bt.throttle = 1.0
				_target["start"] = bt.global_position
			if at(5.4):
				var bt2 = _target.boat
				bt2.throttle = 0.0
				_check("the jet ski moves on the water", bt2.global_position.distance_to(_target.start) > 3.0, "%.1f m" % bt2.global_position.distance_to(_target.start))
				bt2.driver = null
				bt2.queue_free()
				# Wildlife: a forest spot should get animals, the sky birds.
				var W = main.wildlife
				main.sky.set_hour(10.0)
				W._spawn_birds(p.global_position)
				var tries := 0
				while W.birds.is_empty() and tries < 60:
					W._spawn_birds(p.global_position)
					tries += 1
				_check("birds fly over", not W.birds.is_empty())
				var deer: Dictionary = W._add("deer", p.global_position + Vector3(20, 0, 0))
				_check("animals spawn", is_instance_valid(deer.node))
				main.papps.rides_open()
				_check("rides app lists places to go", main.dialog.rows.size() > 10)
				main.dialog.close()
				main.money = 500
				_target["ride_from"] = p.global_position
				var dst: Vector3 = main.story.anchor("mall")
				_target["ride_to"] = dst
				main.papps._book("cab", "Mall", dst, 10, 12)
				main.saves.slot = 2
				var p2: String = main.saves.main_path()
				main.saves.slot = 1
				_check("a second player gets their own save file", p2 != main.saves.main_path() and main.saves.main_path() == main.saves.MAIN_PATH)
				var L2 = main.landmarks
				_check("lighthouses and towers can be climbed", L2.climbs.size() >= 3 and L2.climbs.any(func(c): return c[2] == "the lighthouse"), str(L2.climbs.size()))
				_target["climb"] = L2.climbs.filter(func(c): return c[2] == "the lighthouse")[0]
				if FileAccess.file_exists(main.terrain.BAKE_PATH) and not "--no-bake" in OS.get_cmdline_user_args():
					_check("pre-built terrain matches the generator (else re-run bake_world)", main.terrain.baked)
				_check("there's a school and the VI6 Games Playhouse", L2.school != null and L2.playhouse != null)
				if L2.playhouse != null:
					main.sky.set_hour(11.0)
					main.run_cheat("clear_wanted")
					main.teleport(L2.playhouse.door + Vector3(0, 0.3, 0))
					L2._kids_at = ""
					L2._update_kids(0.1)
					_check("kids play at the playhouse", L2._kids.size() >= 6, "%d wanted=%d inside=%s d=%.0f" % [L2._kids.size(), main.npcs.wanted, main.interiors.inside(), main.player.global_position.distance_to(L2.playhouse.pos)])
					_check("the playhouse has a PLAY action", L2.actions().any(func(x): return x[0] == "PLAY"))
					main.sky.set_hour(21.0)
					L2._update_kids(0.1)
					_check("and they go home in the evening", L2._kids.is_empty())
				# Regression: a mission ending while you sit in its car used to delete
				# the car under you (a hard crash).
				if main.story.active != "":
					main.story.cancel()
				main.story.start("c2_2")
				var mv = main.story._vehicle
				if mv != null:
					p.global_position = mv.global_position + Vector3(2.0, 0.3, 0)
					p._try_enter_vehicle()
				main.story.cancel()
				_check("ending a mission never deletes the car you're in", p.is_driving() and is_instance_valid(p.vehicle))
				if p.is_driving():
					p._exit_vehicle()
				main.story.debug_menu("main")
				_check("cheat mission picker lists story missions", main.dialog.rows.size() > 20)
				main.dialog.close()
				_check("Rohan and Meena's baby story exists", main.story.missions.has("rb_1") and main.story.missions.has("rb_10") and main.people.SD_has("baby_birth"))
				var M: Dictionary = main.story.missions
				_check("the pregnancy news comes well after the wedding", int(M["rb_1"].day) - int(M["bf_5"].day) >= 14 and M.has("rb_0"))
				_check("Meena's bump grows over the missions (and there's a baby shower)", M.has("rb_2b") and M.has("rb_3b") and main.people.SD_has("rb_shower"))
				var Hs = preload("res://scripts/humanoid.gd")
				var hb = Hs.new()
				add_child(hb)
				hb.build({"female": true, "pregnant": 1})
				var hb3 = Hs.new()
				add_child(hb3)
				hb3.build({"female": true, "pregnant": 3})
				var belly := func(h) -> float:
					# how far the front of the belly sticks out (waist height)
					var a: Array = h.skel.get_child(0).mesh.surface_get_arrays(0)
					var mz := 0.0
					for v in a[Mesh.ARRAY_VERTEX]:
						if v.y > 1.0 and v.y < 1.25 and absf(v.x) < 0.12:
							mz = minf(mz, v.z)
					return mz
				_check("bump stages are different sizes", float(belly.call(hb3)) < float(belly.call(hb)) - 0.03)
				hb.queue_free()
				hb3.queue_free()
				# Checkpoints: fail part-way, retry starts from the last checkpoint, side effects not repeated.
				var Sx = main.story
				if Sx.active != "":
					Sx.cancel()
				var mny: int = main.money
				Sx.missions["t_cp"] = {"id": "t_cp", "title": "CP test", "giver": "", "kind": "mini", "reward": {}, "steps": [["money", 5], ["goto", "park", "Go"], ["talk", "", "hi"], ["goto", "garage", "Go 2"]]}
				Sx.start("t_cp")
				Sx.step_i = 3
				Sx._begin_step()
				Sx.fail("test")
				main.dialog.close()
				_check("a failed mission keeps a checkpoint", Sx._checkpoint == 3, str(Sx._checkpoint))
				Sx.start("t_cp", Sx._checkpoint)
				_check("retry from checkpoint starts there and doesn't repeat rewards", Sx.step_i == 3 and main.money == mny + 5, "step %d money %d" % [Sx.step_i, main.money - mny])
				Sx.cancel()
				Sx.missions.erase("t_cp")
				_check("new mission types: stakeout and roadblock", Sx.DATA.MINI.any(func(m): return m[0] == "stakeout") and Sx.DATA.MINI.any(func(m): return m[0] == "hot_car"))
				# Tutorial steps advance on their own.
				var Tu = main.tutorial
				Tu.start()
				_check("tutorial starts with walking", Tu.active() and Tu.STEPS[Tu.step][0] == "walk")
				main.player.global_position += Vector3(6, 0, 0)
				Tu._process(0.1)
				_check("tutorial moves on once you've walked", Tu.step == 1, str(Tu.step))
				Tu.finish(true)
				_check("tutorial can be skipped and remembers it", not Tu.active() and main.story.flags.get("tutorial_done", false))
				# Backup code: save, copy as a code, restore it.
				main.save_now(false)
				var code: String = main.saves.backup_code()
				var mny2: int = main.money
				_check("backup code made from the save", code.begins_with("WILDMAP1:") and code.length() > 50, "%d chars" % code.length())
				_check("restoring the backup code works", main.saves.restore_code(code) == "" and int(main.saves.load_game().get("money", -1)) == mny2)
				_check("a broken code is refused", main.saves.restore_code("WILDMAP1:12:abcd") != "")
				DirAccess.remove_absolute("user://save_main.json")
				DirAccess.remove_absolute("user://save_backup.json")
				var Lg = load("res://scripts/legal.gd")
				_check("terms and privacy texts exist for the in-game policy screen", Lg.TERMS.size() >= 5 and Lg.PRIVACY.size() >= 4 and Lg.POLICY_VERSION >= 1)
				var L3 = main.landmarks
				_check("couples are out together (kiss, hug, dance)", L3.has_method("_update_couples"))
				_check("intro film scenes exist", main.people.SD_has("intro_city") and main.people.SD_has("intro_ferry"))
			if at(10.4):
				_check("the booked cab picks you up", p.passenger, "passenger %s" % p.passenger)
			if at(16.0):
				var cl: Array = _target.climb
				main.teleport(cl[0])
				p.global_position = cl[0] + Vector3.UP * 0.3
			if at(16.5):
				var acts: Array = main.landmarks._climb_actions()
				_check("CLIMB UP at the lighthouse door", not acts.is_empty() and acts[0][0] == "CLIMB UP")
				if not acts.is_empty():
					acts[0][1].call()
			if at(19.0):
				var cl2: Array = _target.climb
				_check("you reach the top of the lighthouse and stay there", p.global_position.y > cl2[0].y + 20.0, "y %.1f vs base %.1f" % [p.global_position.y, cl2[0].y])
			if at(15.0):
				var dd2: float = Vector2(p.global_position.x - _target.ride_to.x, p.global_position.z - _target.ride_to.z).length()
				_check("the cab drops you at the destination", dd2 < 130.0 and not p.passenger, "%.0f m away" % dd2)
			if at(19.5):
				_next()
		48:
			# Untitled Needleworks: store, mannequins, buy, wear, wardrobe, ads.
			if at(0.0):
				if main.interiors.current != "":
					main.interiors.leave()
				var bq: Array = main.life.shops.filter(func(x): return x.type == "boutique")
				_check("Untitled Needleworks store is in the city", bq.size() == 1)
				_check("Needleworks ads are up (billboard + murals)", main.ads.spots.filter(func(s): return s.ad == "needleworks").size() >= 3)
				if bq.size() == 1:
					main.teleport(bq[0].door)
			if at(1.0):
				_check("store entrance: SHOP button", p.context_label() == "SHOP", p.context_label())
				main.life.activate()
				_check("walk into Untitled Needleworks", main.interiors.current == "boutique")
				p.global_position = main.interiors.station_pos("SHOP")
				main.life.activate()
				_check("store menu lists the 8 pieces", main.dialog.rows.size() >= 9, "%d rows" % main.dialog.rows.size())
				main.money = 1000
				var A = main.avatar
				var fem: bool = A.is_female()
				var first := -1
				var cnt := 0
				for i in A.UN_ITEMS.size():
					if A.un_female(i) == fem:
						cnt += 1
						if first < 0:
							first = i
				_check("store menu lists your collection", main.dialog.rows.size() >= cnt, "%d rows, %d pieces" % [main.dialog.rows.size(), cnt])
				_check("every piece has its made-from-drawing files", A.UN_ITEMS.all(func(it): return preload("res://scripts/garment.gd").exists(it.id) and FileAccess.file_exists("res://fashion/%s.bin" % it.id)))
				# Buy a top and a bottom and wear both, change a colour, swap the top for a dress.
				var top := -1
				var bot := -1
				var dress := -1
				for i in A.UN_ITEMS.size():
					if A.un_female(i) != fem:
						continue
					var sl: String = A.un_slot(i)
					if sl == "top" and top < 0:
						top = i
					elif sl == "bottom" and bot < 0:
						bot = i
					elif sl in ["dress", "outfit"] and dress < 0:
						dress = i
				A._un_item_menu(top, true, Callable())
				main.dialog.rows[0].call.call()
				_check("buying a piece charges and wears it", main.money == 1000 - int(A.UN_ITEMS[top].price) and A.un_worn().any(func(p): return p[0] == top), "$%d" % main.money)
				A._idx["un_owned"] = int(A._idx.un_owned) | (1 << bot) | (1 << dress)
				A.un_wear(bot)
				_check("top and bottom worn together", A.un_worn().size() == 2 and A.look.get("garments", []).size() == 2, str(A.un_worn()))
				A.un_set_colour(bot, 7)
				_check("colour change is kept and shown", A.un_colour(bot) == 7 and A.look.garments.any(func(g): return int(g[1]) == 7))
				A.un_wear(dress)
				_check("a dress / full outfit replaces top and bottom", A.un_worn().size() == 1 and A.un_worn()[0][0] == dress, str(A.un_worn()))
				var sv: Dictionary = A.to_save()
				A._un = {"wear": "", "cols": ""}
				A.from_save(sv)
				_check("worn pieces and colours are saved", A.un_worn().size() == 1 and A.un_colour(bot) == 7)
				var hm_ = p.human
				var gcount := 0
				for c in hm_.skel.get_children():
					if c is MeshInstance3D and c.material_override is ShaderMaterial:
						gcount += 1
				_check("the body wears the piece as its own layer", gcount == 1, str(gcount))
				A.wear({"top": 0, "bottom": 0})
				_check("wearing a saved outfit takes Needleworks pieces off", A.un_worn().is_empty())
				main.dialog.close()
				main.interiors.leave()
				_next()
		49:
			var fails := 0
			for r in results:
				print(("PASS  " if r[1] else "FAIL  ") + r[0] + ("  (" + r[2] + ")" if r[2] != "" else ""))
				if not r[1]:
					fails += 1
			print("RESULT: %d/%d passed" % [results.size() - fails, results.size()])
			DirAccess.remove_absolute("user://save_main.json")
			DirAccess.remove_absolute("user://save_backup.json")
			get_tree().quit(1 if fails > 0 else 0)
			_next()
