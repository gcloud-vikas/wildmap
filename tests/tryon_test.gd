extends Node
# Needleworks: "Try it on" puts the piece on you with the preview camera on,
# and it comes off again if you leave without buying.
var main
var f := 0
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
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		var shop = main.life.shops.filter(func(s): return s.type == "boutique")[0]
		main.interiors.enter("boutique", shop.door, shop.front, {"name": shop.name})
	if f == 40:
		main.dialog.close()
		main.avatar.un_menu(true)
		main.dialog.rows[0].call.call()          # first piece
		print("TRY item menu: ", main.dialog.title, " preview=", main.avatar_preview)
		_row("Try it on").call.call()
		var g: Array = main.avatar.look.get("garments", [])
		print("TRY wearing after try-on: ", g, " preview=", main.avatar_preview, " left=", main.dialog.left)
		var ok: bool = g.size() == 1 and main.avatar_preview and main.dialog.left
		set_meta("ok", ok)
	if f == 80:
		if OS.get_environment("SHOT") != "":
			get_viewport().get_texture().get_image().save_png("/tmp/fshots/tryon.png")
		var ok: bool = get_meta("ok")
		main.dialog.close()
		var g2: Array = main.avatar.look.get("garments", [])
		print("TRY after closing without buying: ", g2, " preview=", main.avatar_preview)
		ok = ok and g2.is_empty() and not main.avatar_preview
		print("TRY: ", "PASS" if ok else "FAIL")
		get_tree().quit()
