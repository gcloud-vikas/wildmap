extends Node
# Studio tools (developer console switch): 10 taps on the Developer options
# title ask for the password; a wrong one doesn't unlock, the right one does.
# The password is not in this file: STUDIO_PW env var (skips that check if unset).
var main
var f := 0
var bad := 0
func _check(n: String, ok: bool) -> void:
	print(("STUDIO ok   " if ok else "STUDIO FAIL ") + n)
	if not ok:
		bad += 1
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 5:
		main.settings.studio = false
		var ph = main.phone_ui if main.get("phone_ui") != null else null
		if ph == null:
			for c in main.find_children("*", "", true, false):
				if c.has_method("_tap_studio"):
					ph = c
					break
		for i in 10:
			ph._tap_studio()
		_check("10 taps ask for a password", main.text_input.visible and main.text_input._edit.secret)
		main.text_input._edit.text = "wrong"
		main.text_input._ok()
		_check("wrong password: still hidden", not main.settings.studio)
		var pw := OS.get_environment("STUDIO_PW")
		if pw != "":
			for i in 10:
				ph._tap_studio()
			main.text_input._edit.text = pw
			main.text_input._ok()
			_check("right password: studio tools on", main.settings.studio)
			main.settings.studio = false
			main.settings.save_settings()
		print("STUDIO: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
