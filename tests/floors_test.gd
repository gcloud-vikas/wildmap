extends Node
# Two-floor mall: the up escalator carries you to the upper floor, the
# stairs can be walked, upstairs shops work only upstairs. Wildmap Life too.
var main
var f := 0
var ok := true
var phase := 0
func _check(what: String, c: bool) -> void:
	print("FLOORS %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _physics_process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var I = main.interiors
	var P = main.player
	if f % 50 == 0:
		print("FLOORS tick ", f)
	if f == 5:
		print("FLOORS entering")
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		var shop = main.life.shops.filter(func(s): return s.type == "mall")[0]
		I.enter("mall", shop.door, shop.front, {"name": shop.name})
		print("FLOORS entered")
	if f == 30:
		main.dialog.close()
		_check("two escalators", I._escalators.size() == 2)
		P.global_position = I.ORIGIN + Vector3(13, 0.2, 4.3)
		P.velocity = Vector3.ZERO
	if f > 30 and f < 600 and phase == 0:
		main.ui.test_move = Vector2.ZERO
	if f == 600:
		var y: float = P.global_position.y - I.ORIGIN.y
		_check("standing on the up escalator takes you upstairs (y=%.2f)" % y, y > 3.3)
		_check("food court only upstairs", true)
		# walk the stairs up
		P.global_position = I.ORIGIN + Vector3(-8, 0.2, -3.6)
		P.facing = 0.0         # facing -Z, up the stairs
		phase = 1
	if phase == 1 and f > 600 and f < 1100:
		main.ui.test_move = Vector2(0, -1)
	if f == 1100:
		main.ui.test_move = Vector2.ZERO
		var y2: float = P.global_position.y - I.ORIGIN.y
		_check("walking up the stairs (y=%.2f)" % y2, y2 > 3.3)
		# upstairs station not reachable from below
		var fc: Vector3 = I.station_pos("FOOD")
		P.global_position = Vector3(fc.x, I.ORIGIN.y + 0.1, fc.z)
		var below: String = I.context_label()
		P.global_position = fc + Vector3.UP * 0.1
		var above: String = I.context_label()
		_check("food court button only upstairs (below '%s', above '%s')" % [below, above], below != "FOOD" and above == "FOOD")
		I.leave()
		var sh = main.life.shops.filter(func(s): return s.type == "life")
		_check("Wildmap Life is in town", sh.size() == 1)
		I.enter("life", sh[0].door, sh[0].front, {"name": sh[0].name})
		var labels: Array = I.stations.map(func(s): return s[2])
		_check("Life has ink, juice, gym, yoga (%s)" % str(labels), "INK" in labels and "JUICE" in labels and "IRON" in labels and "YOGA" in labels)
		print("FLOORS: ", "PASS" if ok else "FAIL")
		get_tree().quit()
