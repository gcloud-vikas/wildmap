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


func _check(name: String, ok: bool, info := "") -> void:
	results.append([name, ok, info])


func _next() -> void:
	step += 1
	t = -0.001


func _face(yaw: float) -> void:
	main.cam_rig.yaw = yaw
	main.player.facing = yaw


var _pt := 0.0


# True exactly once, on the frame the step timer passes x seconds.
func at(x: float) -> bool:
	return _pt < x and t >= x


func _physics_process(delta: float) -> void:
	_pt = t
	t += delta
	var p = main.player
	var ui = main.ui
	match step:
		0:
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
				_car = main.get_tree().get_nodes_in_group("vehicles")[0]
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
			if t > 1.5:
				var dy: float = angle_difference(_yaw0, _car.global_rotation.y)
				_check("car steers right with joystick right", dy < -0.3, "yaw change %.2f rad" % dy)
				ui.test_move = Vector2(0, -1)
				_next()
		10:
			if t > 3.0:
				var spd: float = _car.linear_velocity.length()
				_check("car brakes", spd < 4.0, "%.1f m/s" % spd)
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
			_check("load returns latest save", lp.distance_to(pos1) < 0.5 and int(d.money) == 123)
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
			var fails := 0
			for r in results:
				print(("PASS  " if r[1] else "FAIL  ") + r[0] + ("  (" + r[2] + ")" if r[2] != "" else ""))
				if not r[1]:
					fails += 1
			print("RESULT: %d/%d passed" % [results.size() - fails, results.size()])
			get_tree().quit(1 if fails > 0 else 0)
			_next()
