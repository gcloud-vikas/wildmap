extends Node
# Your own swimwear: save a swimwear outfit, pick it at the wardrobe
# ("Swimwear underneath"), jump in the sea: you swim in it; back on land you
# are in your clothes again. Non-swim outfits can't be picked.
var main
var f := 0
var bad := 0
var z := 1000.0


func _check(name: String, ok: bool, info := "") -> void:
	print(("SWIMC ok   " if ok else "SWIMC FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1


func _row(label: String) -> Dictionary:
	for r in main.dialog.rows:
		if r.label == label:
			return r
	return {}


func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var p = main.player
	if f == 5:
		main.settings.auto_swimwear = true     # this test is about changing in the water
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.life.reset()
		main.avatar._idx.female = 1
		main.avatar._idx.top = 0
		main.avatar._idx.bottom = 0
		main.avatar._apply()
		var everyday: Dictionary = main.avatar.to_save()
		main.life.store_outfit(everyday)                       # outfit 1: not swimwear
		var bikini := everyday.duplicate()
		bikini["top"] = 30
		bikini["bottom"] = 5
		bikini["shirt"] = 4
		main.life.store_outfit(bikini)                         # outfit 2: swimwear
		main.interiors._wardrobe_menu()
		var r := _row("Swimwear underneath")
		_check("wardrobe has a swimwear choice, None first", not r.is_empty() and r.value == "None", str(r.get("value", "")))
		_check("outfit 2 marked as swimwear", _row("Wear outfit 2").get("sub", "") == "Swimwear")
		_check("outfit 1 not marked", not _row("Wear outfit 1").has("sub"))
		r.call.call()
		r = _row("Swimwear underneath")
		_check("< > picks outfit 2 (the only swimwear)", r.value == "Outfit 2", r.value)
		_check("choice stored", main.life.swim_outfit.get("top", -1) == 30)
		var sv: Dictionary = main.life.to_save()
		main.life.from_save(sv)
		_check("choice survives a save", main.life.swim_outfit.get("top", -1) == 30)
		r.call.call()
		_check("< > cycles back to None", _row("Swimwear underneath").value == "None" and main.life.swim_outfit.is_empty())
		_row("Swimwear underneath").call.call()
		main.dialog.close()
		while z < 4400.0 and main.terrain.height(400.0, z) > main.terrain.SEA - 6.0:
			z += 50.0
		main.terrain.ensure_loaded(Vector3(400, 0, z))
		p.global_position = Vector3(400.0, main.terrain.SEA + 1.0, z)
		p.velocity = Vector3.ZERO
	if f == 120:
		_check("swimming", p.is_swimming())
		var l: Dictionary = p.body_look
		_check("swims in the chosen bikini", int(l.get("top", -1)) == 30 and int(l.get("bottom", -1)) == 5, "top=%s bottom=%s" % [l.get("top"), l.get("bottom")])
		_check("chosen colour kept", l.get("shirt") == main.avatar.SHIRTS[4])
		main.life.swim_outfit = {}
		p._in_swimwear = false
	if f == 125:
		p.state = p.SWIM
	if f == 140:
		var l2: Dictionary = p.body_look
		_check("with Default: the standard swimwear", int(l2.get("top", -1)) == 9, str(l2.get("top")))
		# Setting off (the default now): swim in your clothes...
		main.settings.auto_swimwear = false
		p.state = p.NORMAL
	if f == 150:
		_check("off: clothes back on land", not p._in_swimwear)
		p.state = p.SWIM
	if f == 160:
		_check("off: swim in your clothes", not p._in_swimwear and int(p.body_look.get("top", -1)) == int(main.avatar.look.get("top", -2)))
		# ...unless you changed at a restroom / WC: then it stays on, in and out.
		p.change_swimwear(true)
		p.state = p.NORMAL
	if f == 180:
		_check("changed at a WC: swimwear stays on out of the water", p._in_swimwear and int(p.body_look.get("top", -1)) == 9)
		var cr: Array = main.life.swim_change_rows(false)
		_check("restrooms offer: back into your clothes", cr.size() == 1 and String(cr[0].label).begins_with("Back"))
		p.change_swimwear(false)
		_check("WC: back into clothes", not p._in_swimwear)
		print("SWIMC: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
