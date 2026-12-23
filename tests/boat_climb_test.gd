extends Node
# Swimming next to a free jet ski / speedboat: a CLIMB IN button puts you at the
# wheel; getting out in open water drops you back into a swim.
#   godot --headless --path . -- --tscript=boat_climb_test
var main
var f := 0
var bad := 0
var z := 1000.0
var bt
func _check(name: String, ok: bool, info := "") -> void:
	print(("BOAT ok   " if ok else "BOAT FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1
func _names(acts: Array) -> String:
	var n: Array = []
	for a in acts:
		n.append(a[0])
	return ",".join(n)
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var p = main.player
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.life.reset()
		while z < 4400.0 and main.terrain.height(400.0, z) > main.terrain.SEA - 6.0:
			z += 50.0
		main.terrain.ensure_loaded(Vector3(400, 0, z))
		p.global_position = Vector3(400.0, main.terrain.SEA + 1.0, z)
		p.velocity = Vector3.ZERO
	if f == 90:
		_check("swimming", p.is_swimming())
		_check("no boat near: no CLIMB IN", not _names(p.context_actions()).contains("CLIMB IN"), _names(p.context_actions()))
		bt = main.landmarks.launch("speedboat")
		bt.global_position = Vector3(402.0, main.terrain.SEA, z)
	if f == 110:
		var acts: Array = p.context_actions()
		_check("boat beside you: CLIMB IN", _names(acts).contains("CLIMB IN"), _names(acts))
		for a in acts:
			if a[0] == "CLIMB IN":
				a[1].call()
	if f == 130:
		_check("at the wheel", p.is_driving() and p.vehicle == bt)
		p._exit_vehicle()
	if f == 220:
		_check("back in the water", p.is_swimming(), "state %d" % p.state)
		print("BOAT: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
