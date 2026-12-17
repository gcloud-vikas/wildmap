extends Node
# Ink Studio: choose a place, browse designs (shown on you), pay; the tattoo
# is drawn on the skin, hidden under sleeves, back on bare arms; saved.
var main
var f := 0
var ok := true
func _check(what: String, c: bool) -> void:
	print("INK %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _row(label: String) -> Dictionary:
	for r in main.dialog.rows:
		if r.label == label:
			return r
	return {}
func _drawn(sid: String) -> bool:
	for n in main.player.human.find_children("tattoo_" + sid, "", true, false):
		return true
	return false
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var A = main.avatar
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.money = 1000
		A.tattoos = {}
		A._idx.top = 6           # a tank top: bare arms
		A._idx.female = 0
		A._apply()
		var shop = main.life.shops.filter(func(s): return s.type == "life")[0]
		main.interiors.enter("life", shop.door, shop.front, {"name": shop.name})
	if f == 40:
		main.dialog.close()
		var st: Vector3 = main.interiors.station_pos("INK")
		_check("Ink Studio in Wildmap Life", st != Vector3.ZERO)
		A.ink_menu()
		_check("studio menu lists 12 places", main.dialog.rows.size() >= 12 and main.avatar_preview)
		_row("Right upper arm").call.call()
		_row("Design").call.call()           # next design: heart
		_check("trying it on shows it (%s)" % str(A.current_look().get("tattoos", {})), _drawn("ua_r"))
		_row("Get this tattoo").call.call()
		_check("bought: saved on you (%s)" % str(A.tattoos), A.tattoos.get("ua_r", [""])[0] == "heart" and main.money == 910)
		main.dialog.close()
		_check("still drawn after closing", _drawn("ua_r"))
		A._idx.top = 2           # long sleeves
		A._apply()
		_check("hidden under long sleeves", not _drawn("ua_r"))
		A._idx.top = 6
		A._apply()
		_check("back on bare arms", _drawn("ua_r"))
		var sv: Dictionary = JSON.parse_string(JSON.stringify(A.to_save()))
		A.tattoos = {}
		A.from_save(sv)
		_check("kept in the save", A.tattoos.get("ua_r", [""])[0] == "heart")
		# try something, then leave without paying: it goes
		A.ink_menu()
		_row("Right calf").call.call()
		main.dialog.close()
		_check("unbought try-on removed", not A.current_look().get("tattoos", {}).has("calf_r"))
		print("INK: ", "PASS" if ok else "FAIL")
		get_tree().quit()
