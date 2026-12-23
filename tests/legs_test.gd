extends Node
# Walking animals move their legs (box animals: diagonal pairs swing opposite
# ways; real model animals: the walk/gallop clip plays).
var main
var f := 0
var seen := 0.0
var clips := {}
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var W = main.wildlife
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		var p: Vector3 = main.world.spawn_point + Vector3(0, 0, 900)
		main.teleport(p)
		var a = W._add("deer", p + Vector3(6, 0, 6))
		a.state = "walk"
		a.target = a.node.global_position + Vector3(30, 0, 0)
		a.t = 20.0
		set_meta("a", a)
	if f > 10 and f < 200:
		var a = get_meta("a")
		a.state = "walk"
		a.t = 20.0
		for lg in a.legs:
			seen = maxf(seen, absf(lg.rotation.x))
		if a.get("ap") != null and (a.ap as AnimationPlayer).is_playing():
			clips[String(a.clip)] = true
	if f == 200:
		var a = get_meta("a")
		# Box animals swing their own leg pieces; real (CC0 model) animals play
		# their walk or gallop clip.
		print("LEGS deer legs=%d max swing=%.2f rad, model clips=%s" % [a.legs.size(), seen, clips.keys()])
		var boxes_ok: bool = a.legs.size() == 4 and seen > 0.2
		var model_ok: bool = a.get("ap") != null and (clips.has("Walk") or clips.has("Gallop"))
		print("LEGS: ", "PASS" if boxes_ok or model_ok else "FAIL")
		get_tree().quit()
