# Home screen (over a slow camera flight around the city) and the pause menu.
extends Node

const VERSION := "0.15.0"

var main
var _orbit := 0.0
var home_active := false      # the home screen (or one of its pages) is showing


const Legal = preload("res://scripts/legal.gd")


func show_home() -> void:
	main.enter_menu()
	home_active = true
	if not Legal.accepted():
		_consent()
		return
	var d = main.dialog
	d.big_title = true
	d.transparent = true
	d.logo = main.logo_texture
	var saves = main.saves
	var info = saves.slot_info(saves.main_path())
	var rows: Array = []
	if info != null:
		rows.append({"label": "Continue", "sub": _who(info) + "  ·  " + _describe(info), "color": Color("2e7d32"), "call": func(): _load(saves.main_path())})
	if main.diag != null and main.diag.crashed_last_time:
		rows.append({"label": "Wildmap closed by itself last time", "sub": "Tap to copy a report, then paste it to the developer", "color": Color("b71c1c"), "call": func():
			main.diag.copy_report()
			main.diag.crashed_last_time = false
			show_home()})
	rows.append({"label": "New game", "sub": "Create your character and start fresh", "call": _confirm_new})
	rows.append({"label": "Load saved game", "sub": "Main save or backup", "call": _load_menu})
	rows.append({"label": "Switch player", "sub": "Player %d of %d on this %s  ·  each has their own game" % [saves.slot, saves.SLOTS, "phone" if OS.has_feature("mobile") else "computer"], "call": _players})
	rows.append({"label": "Settings", "call": func(): _settings(show_home)})
	rows.append({"label": "Invite a friend", "sub": "Play together: phones close by, or on the same Wi-Fi" if OS.has_feature("mobile") else "Play together on the same Wi-Fi", "call": _invite})
	rows.append({"label": "My collection", "sub": "%d / %d rare vehicles found" % [main.collection.found.size(), main.collection.RARE.size()], "call": _collection})
	rows.append({"label": "About", "call": _about})
	d.open("WILDMAP", rows, "", Callable())


func _who(info: Dictionary) -> String:
	var pr = info.get("profile", {})
	return String(pr.get("name", "Player")) if pr is Dictionary else "Player"


# Up to three people can each keep their own game on one phone.
func _players() -> void:
	var saves = main.saves
	var rows: Array = []
	for n in range(1, saves.SLOTS + 1):
		var info = saves.slot_info(saves.main_path(n))
		if info == null:
			info = saves.slot_info(saves.backup_path(n))
		var nn: int = n
		var cur := " (current)" if n == saves.slot else ""
		if info != null:
			rows.append({"label": "Player %d: %s%s" % [n, _who(info), cur], "sub": _describe(info), "color": Color("2e7d32") if n == saves.slot else Color("2b3a4c"), "call": func():
				saves.set_slot(nn)
				show_home()})
		else:
			rows.append({"label": "Player %d: empty%s" % [n, cur], "sub": "Start a new game for another player", "call": func():
				saves.set_slot(nn)
				main.dialog.close()
				main.new_game()})
	rows.append({"label": "Back", "call": show_home})
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("Players on this phone" if OS.has_feature("mobile") else "Players on this computer", rows, "Each player has their own character, money, homes, friends and story.")


func _describe(info: Dictionary) -> String:
	var t := Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0)), true)
	return "%s  ·  %d vix  ·  played %d min" % [t.substr(0, 16), int(info.get("money", 0)), int(float(info.get("play_time", 0)) / 60.0)]


func _load(path: String) -> void:
	var d = main.saves.read_slot(path)
	if d == null:
		main.ui.toast("That save can't be loaded")
		return
	main.dialog.close()
	main.start_from_save(d)


func _load_menu() -> void:
	var saves = main.saves
	var rows: Array = []
	for slot in [[saves.main_path(), "Main save"], [saves.backup_path(), "Backup save"]]:
		var info = saves.slot_info(slot[0])
		var path: String = slot[0]
		rows.append({"label": slot[1], "sub": _describe(info) if info != null else "Empty", "enabled": info != null, "call": func(): _load(path)})
	rows.append({"label": "Copy backup code", "sub": "Move your game to another phone: send the code to yourself", "enabled": saves.has_save(), "call": func():
		if not main.in_menu:
			main.save_now(false)
		var code: String = saves.backup_code()
		DisplayServer.clipboard_set(code)
		main.dialog.open("Backup code copied", [{"label": "OK", "call": _load_menu}],
			"Your game is copied as a code (%d letters).\nPaste it into a message or note to yourself.\nOn the other phone: Load saved game > Restore from code." % code.length())})
	rows.append({"label": "Restore from code", "sub": "Copy the code first, then tap here", "call": func():
		var code := DisplayServer.clipboard_get()
		var err: String = saves.restore_code(code)
		if err != "":
			main.dialog.open("Restore", [{"label": "OK", "call": _load_menu}], err)
			return
		main.dialog.open("Restored", [{"label": "Load it now", "color": Color("2e7d32"), "call": func(): _load(saves.main_path())}, {"label": "Later", "call": _load_menu}],
			"The game from the code is now your main save.\nYour old main save was kept as the backup.")})
	rows.append({"label": "Back", "call": show_home if main.in_menu else pause})
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("Load saved game", rows, "Saved automatically every 40 seconds and when you leave the app.\nThe backup keeps the save before that.")


func _confirm_new() -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	var has_save: bool = main.saves.slot_info(main.saves.main_path()) != null
	d.open("New game", [
		{"label": "Start a new life", "color": Color("2e7d32"), "call": func():
			main.dialog.close()
			main.new_game()},
		{"label": "Back", "call": show_home},
	], "Your saves stay until you save the new game.\nThe old main save then becomes the backup." if has_save else "Make your character, then step into the city.")


func _settings(back: Callable) -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	var reopen := func(): _settings(back)
	var rows: Array = main.settings.rows(reopen)
	rows.append({"label": "Back", "call": back})
	d.open("Settings", rows)


func _invite() -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	main.net.room_menu(show_home)


func _collection() -> void:
	var col = main.collection
	var rows: Array = []
	for r in col.RARE:
		var owned: bool = col.is_found(r.id)
		rows.append({"label": r.name if owned else "???", "sub": main.CAR_SCRIPT.TYPES[r.type].name if owned else "Hidden somewhere in the %s" % r.biome, "enabled": owned})
	rows.append({"label": "Back", "call": show_home})
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("My collection  %d/%d" % [col.found.size(), col.RARE.size()], rows)


# First launch (and after the terms change): agree before playing.
func _consent() -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("Before you play", [
		{"label": "Read the Terms of Use", "call": func(): Legal.show_doc(main, "Terms of Use", Legal.TERMS, _consent)},
		{"label": "Read the Privacy Policy", "call": func(): Legal.show_doc(main, "Privacy Policy", Legal.PRIVACY, _consent)},
		{"label": "I'm 13 or older and I agree", "color": Color("2e7d32"), "call": func():
			Legal.accept()
			show_home()},
		{"label": "I don't agree (exit)", "call": func(): get_tree().quit()},
	], "Welcome to Wildmap!\nPlease read and agree to the Terms of Use and the Privacy Policy.\nShort version: it's a game for ages 13+, and we collect no data.")


func _about() -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("About", [
		{"label": "Terms of Use", "call": func(): Legal.show_doc(main, "Terms of Use", Legal.TERMS, _about)},
		{"label": "Privacy Policy", "call": func(): Legal.show_doc(main, "Privacy Policy", Legal.PRIVACY, _about)},
		{"label": "Back", "call": show_home}], "Wildmap  ·  version %s\nby VI6 Games\n\nAn offline open world: no ads, no purchases.\nBuilt with the Godot engine." % VERSION)


# ---------------------------------------------------------------- pause menu

func pause() -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = false
	d.open("Paused", [
		{"label": "Resume", "color": Color("2e7d32"), "call": func(): d.close()},
		{"label": "Save game", "call": func():
			d.close()
			main.save_now(true)},
		{"label": "Load saved game", "call": _load_menu},
		{"label": "Settings", "call": func(): _settings(pause)},
		{"label": "Quit to home screen", "call": func():
			d.close()
			main.save_now(false)
			show_home()},
	], "", func(): get_tree().paused = false)
	get_tree().paused = true


# ---------------------------------------------------------------- camera flight

func _process(delta: float) -> void:
	if not main.in_menu or main.avatar_preview:
		return
	_orbit += delta * 0.04
	var r := 520.0
	var cam = main.cam_rig
	cam.global_position = Vector3(cos(_orbit) * r, 150.0, sin(_orbit) * r)
	cam.look_at(Vector3(0, 30, 0))
