# Stress test: travel all over the island, drive, fight, day and night, for a
# few minutes, printing memory as it goes. Run:
#   godot --path . -- --soak [minutes]
extends Node

var main
var t := 0.0
var leg := 0.0
var minutes := 6.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42
	var args := OS.get_cmdline_user_args()
	var i := args.find("--soak")
	if i + 1 < args.size() and args[i + 1].is_valid_float():
		minutes = float(args[i + 1])


func _process(delta: float) -> void:
	t += delta
	leg += delta
	if leg > 7.0:
		leg = 0.0
		var p = main.player
		if p.is_driving():
			p._exit_vehicle()
		var r := _rng.randf()
		if r < 0.35:
			var pl = main.terrain.places[_rng.randi() % main.terrain.places.size()]
			main.teleport(pl.pos + Vector3(0, 2, 0))
		elif r < 0.7:
			var v = main.terrain.villages[_rng.randi() % main.terrain.villages.size()]
			main.teleport(Vector3(v.pos.x, main.terrain.height(v.pos.x, v.pos.y) + 2.0, v.pos.y))
		else:
			main.teleport(main.world.spawn_point)
		main.sky.set_hour(_rng.randf_range(0.0, 24.0))
		main.npcs.start_event(["ambush", "mugging", "thief", "gangfight", "cash", "bandits"][_rng.randi() % 6])
		main.spawn_vehicle(["sedan", "bike", "truck", "heli", "bus"][_rng.randi() % 5])
	if leg > 2.0 and leg < 2.1 and not main.player.is_driving():
		main.player._try_enter_vehicle()
	if main.player.is_driving():
		main.ui.test_move = Vector2(sin(t * 0.3) * 0.6, 1.0)
	if t > minutes * 60.0:
		print(main.diag.heartbeat())
		print("SOAK DONE %.0f s" % t)
		get_tree().quit()
