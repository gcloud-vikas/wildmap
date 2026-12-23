# In-game touchscreen smartphone. Every cheat is an app.
# Swipe left/right between home pages, tap apps, swipe down (or tap PHONE) to close.
# The game slows right down while the phone is open.
extends Control
const Vix := preload("res://scripts/vix.gd")

var main
var open := false
var view := "home"            # home | folder | spawner | map | emotes | text
var page := 0
var folder := ""
var text_title := ""
var text_body := ""

var _press_pos := Vector2.ZERO
var _press_index := -1
var _font: Font
var _hits: Array = []         # [Rect2, callable] rebuilt each draw
var _last_tap := Vector2.ZERO
var map_mode := "island"      # island | city (kept for old callers)
# Zoomable map: centre (world x, z) and how many metres fit across the map.
var map_center := Vector2.ZERO
var map_span := 900.0
var _map_area := Rect2()
var _touches := {}            # finger index -> position
var _pinch_d0 := 0.0
var _span0 := 900.0
var _map_dragged := false
var garage_page := 0
var gallery_page := 0
var photo_i := 0
var _map_tex: ImageTexture

const HOME := [
	[
		{"id": "contacts", "label": "Contacts", "color": Color("43a047"), "icon": "C"},
		{"id": "messages", "label": "Messages", "color": Color("1e88e5"), "icon": "M"},
		{"id": "map", "label": "Map", "color": Color("00897b"), "icon": "Mp"},
		{"id": "emotes", "label": "Moves", "color": Color("8e24aa"), "icon": "Mv"},
		{"id": "garage", "label": "Garage", "color": Color("f9a825"), "icon": "Ga"},
		{"id": "jobs", "label": "Jobs", "color": Color("6d4c41"), "icon": "J"},
		{"id": "settings", "label": "Settings", "color": Color("607d8b"), "icon": "St"},
		{"id": "missions", "label": "Missions", "color": Color("6a1b9a"), "icon": "★"},
	],
	[
		{"id": "trophies", "label": "Trophies", "color": Color("ff8f00"), "icon": "T"},
		{"id": "memories", "label": "Memories", "color": Color("d81b60"), "icon": "♥"},
		{"id": "me", "label": "Me", "color": Color("00897b"), "icon": "Me"},
		{"id": "players", "label": "Play together", "color": Color("00695c"), "icon": "MP"},
		{"id": "rides", "label": "Rides", "color": Color("fbc02d"), "icon": "Rd"},
		{"id": "camera", "label": "Camera", "color": Color("37474f"), "icon": "Ca"},
		{"id": "gallery", "label": "Gallery", "color": Color("e65100"), "icon": "Ph"},
		{"id": "calendar", "label": "Calendar", "color": Color("c62828"), "icon": "31"},
		{"id": "health", "label": "Health", "color": Color("ec407a"), "icon": "♥+"},
	],
]
# Only on the phone once "Cheat apps" is switched on in Developer options.
const CHEAT_LIST_APP := {"id": "cheatlist", "label": "Cheat List", "color": Color("546e7a"), "icon": "?"}
const CHEAT_PAGE := [
	{"id": "f_weapons", "label": "Weapons", "color": Color("c62828"), "icon": "W", "folder": "Weapons"},
	{"id": "f_vehicles", "label": "Vehicles", "color": Color("ef6c00"), "icon": "V", "folder": "Vehicles"},
	{"id": "f_player", "label": "Player", "color": Color("2e7d32"), "icon": "P", "folder": "Player"},
	{"id": "f_world", "label": "World", "color": Color("1565c0"), "icon": "Wd", "folder": "World"},
	{"id": "f_police", "label": "Police", "color": Color("283593"), "icon": "Po", "folder": "Police"},
	{"id": "cheatlist", "label": "Cheat List", "color": Color("546e7a"), "icon": "?"},
]


func home_pages() -> Array:
	var pages: Array = [HOME[0], HOME[1]]
	if main.cheat_apps:
		pages.append(CHEAT_PAGE)
	return pages


# kind: once (runs once), toggle (on/off), open (opens a screen)
const FOLDERS := {
	"Weapons": [
		{"id": "all_weapons", "label": "All Guns", "kind": "once", "icon": "AG"},
		{"id": "full_ammo", "label": "Full Ammo", "kind": "once", "icon": "FA"},
		{"id": "inf_ammo", "label": "Inf Ammo", "kind": "toggle", "icon": "IA"},
	],
	"Vehicles": [
		{"id": "spawner", "label": "Spawner", "kind": "open", "icon": "Sp"},
		{"id": "autodrive", "label": "Auto Drive", "kind": "toggle", "icon": "AD"},
		{"id": "teleport", "label": "Map Teleport", "kind": "toggle", "icon": "Tp"},
	],
	"Player": [
		{"id": "god", "label": "God Mode", "kind": "toggle", "icon": "G"},
		{"id": "heal", "label": "Health+", "kind": "once", "icon": "H"},
		{"id": "money", "label": "+10K vix", "kind": "once", "icon": "V"},
		{"id": "super_jump", "label": "Super Jump", "kind": "toggle", "icon": "SJ"},
		{"id": "fast_run", "label": "Fast Run", "kind": "toggle", "icon": "FR"},
	],
	"World": [
		{"id": "mission_pick", "label": "Missions", "kind": "open", "icon": "Ms"},
		{"id": "mission_done", "label": "Complete Mission", "kind": "once", "icon": "Ok"},
		{"id": "time_morning", "label": "Morning", "kind": "once", "icon": "6"},
		{"id": "time_noon", "label": "Noon", "kind": "once", "icon": "12"},
		{"id": "time_evening", "label": "Evening", "kind": "once", "icon": "18"},
		{"id": "time_night", "label": "Night", "kind": "once", "icon": "0"},
		{"id": "weather_clear", "label": "Clear", "kind": "once", "icon": "Cl"},
		{"id": "weather_rain", "label": "Rain", "kind": "once", "icon": "Rn"},
		{"id": "weather_fog", "label": "Fog", "kind": "once", "icon": "Fg"},
		{"id": "slowmo", "label": "Slow-mo", "kind": "toggle", "icon": "Sm"},
	],
	"Police": [
		{"id": "clear_wanted", "label": "Clear Stars", "kind": "once", "icon": "0*"},
		{"id": "raise_wanted", "label": "Add Star", "kind": "once", "icon": "+*"},
		{"id": "never_wanted", "label": "Never Wanted", "kind": "toggle", "icon": "NW"},
		{"id": "calm_gangs", "label": "Calm Gangs", "kind": "toggle", "icon": "CG"},
	],
}

const EMOTES := [
	["wave", "Wave"], ["raise_hand", "Raise hand"], ["point", "Point"], ["hands_up", "Hands up"],
	["dance1", "Dance 1"], ["dance2", "Dance 2"], ["dance3", "Dance 3"], ["sit", "Sit down"],
	["phone", "Phone call"],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visible = false


func _s() -> float:
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
	return size.y / 720.0


func show_phone() -> void:
	open = true
	visible = true
	view = "home"
	page = 0
	main.ui.blocked = true
	main.ui.release_all()
	_apply_time_scale()
	queue_redraw()


func hide_phone() -> void:
	open = false
	visible = false
	main.ui.blocked = false
	_apply_time_scale()


func _apply_time_scale() -> void:
	var base := 0.35 if main.cheats.get("slowmo", false) else 1.0
	Engine.time_scale = 0.1 if open else base


func phone_rect() -> Rect2:
	var h := size.y * 0.9
	var w := h * 0.5
	return Rect2(Vector2(size.x * 0.5 - w / 2.0, size.y * 0.05), Vector2(w, h))


func _screen_rect() -> Rect2:
	var r := phone_rect()
	var s := _s()
	return Rect2(r.position + Vector2(14, 44) * s, r.size - Vector2(28, 110) * s)


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() == 2:
			var ps: Array = _touches.values()
			_pinch_d0 = (ps[0] as Vector2).distance_to(ps[1])
			_span0 = map_span
			_map_dragged = true
		if event.pressed and _press_index == -1:
			_press_index = event.index
			_press_pos = event.position
			_map_dragged = false
		elif not event.pressed and event.index == _press_index:
			_press_index = -1
			if not (_map_dragged and view == "map"):
				_gesture(_press_pos, event.position)
			_map_dragged = false
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if view == "map" and _map_area.size.x > 0.0:
			if _touches.size() >= 2 and _pinch_d0 > 1.0:
				# Pinch to zoom.
				var ps2: Array = _touches.values()
				var d: float = (ps2[0] as Vector2).distance_to(ps2[1])
				if d > 1.0:
					_set_span(_span0 * _pinch_d0 / d)
			elif _touches.size() == 1 and _map_area.has_point(_press_pos):
				# Drag to move the map.
				if event.position.distance_to(_press_pos) > 12.0 * _s():
					_map_dragged = true
				if _map_dragged:
					map_center -= event.relative * map_span / _map_area.size.x
					_clamp_center()
					queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and view == "map" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_set_span(map_span * (0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25))
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_P or event.physical_keycode == KEY_ESCAPE:
			hide_phone()


func _gesture(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var r := phone_rect()
	var s := _s()
	if d.y > 110.0 * s and absf(d.x) < d.y:
		hide_phone()
		return
	if view in ["gallery", "photo"] and absf(d.x) > 60.0 * s and absf(d.x) > absf(d.y):
		if view == "gallery":
			gallery_page = clampi(gallery_page + (1 if d.x < 0.0 else -1), 0, maxi(0, int((main.papps.photos.size() - 1) / 6)))
		else:
			photo_i = clampi(photo_i + (1 if d.x < 0.0 else -1), 0, main.papps.photos.size() - 1)
		queue_redraw()
		return
	if view == "home" and absf(d.x) > 60.0 * s and absf(d.x) > absf(d.y):
		page = clampi(page + (1 if d.x < 0.0 else -1), 0, home_pages().size() - 1)
		queue_redraw()
		return
	if d.length() > 25.0 * s:
		return
	if not r.has_point(b):
		hide_phone()
		return
	tap(b)


func tap(p: Vector2) -> void:
	_last_tap = p
	for h in _hits:
		if (h[0] as Rect2).has_point(p):
			h[1].call()
			queue_redraw()
			return


# ---------------------------------------------------------------- actions

func open_app(app: Dictionary) -> void:
	if main.tutorial != null:
		main.tutorial.note("app:" + String(app.get("id", "")))
	if app.has("folder"):
		view = "folder"
		folder = app.folder
		return
	match app.id:
		"contacts":
			hide_phone()
			_contacts()
		"messages":
			hide_phone()
			main.papps.messages_open()
		"rides":
			hide_phone()
			main.papps.rides_open()
		"camera":
			hide_phone()
			var where: String = main.story.where_text(main.player.global_position)
			main.player.human.play("photo", 1.2)
			get_tree().create_timer(0.5).timeout.connect(func():
				main.audio.ui("notify", -8.0)
				main.papps.snap("Photo at %s, day %d" % [where, main.game_day])
				main.ui.toast("Saved to Gallery"))
		"gallery":
			view = "gallery"
			gallery_page = maxi(0, int((main.papps.photos.size() - 1) / 6))
		"calendar":
			hide_phone()
			main.papps.calendar_open()
		"health":
			hide_phone()
			main.papps.health_open()
		"missions":
			hide_phone()
			_missions()
		"trophies":
			hide_phone()
			_trophies()
		"players":
			hide_phone()
			# Nearby rooms work without Wi-Fi (Bluetooth / Wi-Fi Direct).
			if not main.papps.wifi and not main.net.nearby_ok():
				main.dialog.open("Play together", [{"label": "Turn on Wi-Fi", "call": func():
					main.papps.wifi = true
					main.net.room_menu(func(): main.dialog.close())}, {"label": "Close", "call": func(): main.dialog.close()}], "Wi-Fi is off. Playing together needs Wi-Fi.")
			else:
				main.net.room_menu(func(): main.dialog.close())
		"memories":
			hide_phone()
			_memories()
		"me":
			hide_phone()
			var pr = main.profile
			main.dialog.open(pr.player_name, [{"label": "Close", "call": func(): main.dialog.close()}],
				"Phone: %s\nCountry: %s\nDay %d on the island\nReputation: %d\nMissions done: %d" % [pr.number(), pr.COUNTRIES[pr.country][0], main.game_day, main.life.reputation, int(main.story.stats.get("missions", 0))])
		"map":
			view = "map"
			map_mode = "island"
			_map_tex = ImageTexture.create_from_image(main.terrain.map_image)
			map_center = Vector2(main.player.global_position.x, main.player.global_position.z)
			_set_span(map_span)
		"garage":
			view = "garage"
			garage_page = 0
		"settings":
			hide_phone()
			settings_menu()
		"jobs":
			hide_phone()
			main.dialog.open("Jobs & volunteering", main.jobs.rows(), "Reputation: %d   ·   Jobs done: %d" % [main.life.reputation, main.jobs.done_count])
		"emotes":
			view = "emotes"
		"cheatlist":
			var lines := []
			for f in FOLDERS:
				lines.append("[%s]" % f)
				for c in FOLDERS[f]:
					lines.append("  %s%s" % [c.label, "  (on/off)" if c.kind == "toggle" else ""])
			_text("Cheat List", "\n".join(lines))


func _contacts() -> void:
	var P = main.people
	var rows: Array = []
	for id in P.CAST:
		if not P.rel[id].known:
			continue
		var pid: String = id
		var tag := "♥ " if P.rel[id].partner else ""
		rows.append({"label": tag + P.name_of(id), "sub": "%s  %s" % [P.CAST[id][2], P.number_of(id)], "value": P._hearts(id), "call": func(): _contact(pid)})
	if rows.is_empty():
		rows.append({"label": "No contacts yet", "sub": "Meet people around the island (SAY HI)", "enabled": false})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Contacts", rows, "My number: %s" % main.profile.number())


func _contact(id: String) -> void:
	var P = main.people
	var rows: Array = []
	for m in main.story.offers_from(id):
		var mid: String = m.id
		rows.append({"label": "★ " + m.title, "sub": "Start mission", "color": Color("6a1b9a"), "call": func():
			main.dialog.close()
			main.story.start(mid)})
	rows.append({"label": "Call", "sub": "Talk on the phone", "call": func(): main.papps.call_out(id)})
	rows.append({"label": "Meet up", "sub": "Ask them to come to you", "enabled": P.rel[id].close >= 20 and not P.is_following(id) and not main.interiors.inside(), "call": func():
		main.dialog.close()
		P.follow(id)
		main.ui.toast("%s is on the way" % P.name_of(id))})
	if P.CAST[id][5] or P.rel[id].partner:
		rows.append({"label": "Ask on a date", "enabled": P.rel[id].close >= 25, "call": func():
			main.dialog.close()
			if not P.is_following(id):
				P.follow(id)
			main.story.date_menu(id)})
	rows.append({"label": "Back", "call": _contacts})
	main.dialog.open(P.name_of(id), rows, "%s   %s\nLikes %s · Birthday: day %d" % [P.number_of(id), P._hearts(id), P.rel[id].likes, P.rel[id].birthday])


func _messages() -> void:
	var P = main.people
	var rows: Array = []
	for i in range(P.messages.size() - 1, -1, -1):
		var m: Dictionary = P.messages[i]
		var txt: String = m.text
		rows.append({"label": P.name_of(m.from), "sub": txt.substr(0, 60) + ("…" if txt.length() > 60 else ""), "value": "Day %d" % m.day, "color": Color("1565c0") if not m.read else Color("2b3a4c"), "call": func():
			main.dialog.open(P.name_of(m.from), [{"label": "Back", "call": _messages}, {"label": "Reply ♥" if P.rel.get(m.from, {}).get("partner", false) else "Reply 👍", "call": func():
				P.add_close(m.from, 1)
				main.ui.toast("Sent")
				_messages()}], txt)})
		m.read = true
		if rows.size() >= 40:
			break
	if rows.is_empty():
		rows.append({"label": "No messages yet", "enabled": false})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Messages", rows, "")


func _missions() -> void:
	var S = main.story
	var rows: Array = []
	if S.active != "":
		rows.append({"label": "▶ " + S.missions[S.active].title, "sub": S.objective, "color": Color("6a1b9a"), "enabled": true, "call": func(): main.dialog.close()})
		rows.append({"label": "Give up this mission", "call": func():
			S.cancel()
			_missions()})
	for wid in S.waiting:
		var w: Dictionary = S.waiting[wid]
		var id2: String = wid
		rows.append({"label": "⏳ " + S.missions[wid].title, "sub": "Waiting: %s (starts by itself)" % w.get("what", ""), "enabled": S.active == "" and S._in_hours(float(w.h0), float(w.h1)), "call": func():
			main.dialog.close()
			S.start(id2)})
	for m in S.offers():
		var mid: String = m.id
		var kind: String = {"main": "Story", "challenge": "Island Challenge", "people": "Friends & family", "mini": "Mini story"}.get(m.get("kind", "main"), "")
		rows.append({"label": m.title, "sub": "%s · from %s" % [kind, main.people.name_of(m.giver)], "enabled": S.active == "", "call": func():
			main.dialog.close()
			S.start(mid)})
	if rows.is_empty():
		rows.append({"label": "Nothing right now", "sub": "Live a little — new missions arrive by message", "enabled": false})
	if S.active == "" and not S.done.is_empty():
		rows.append({"label": "Replay a mission", "sub": "Play any finished mission again (no rewards)", "call": func(): _replay_list()})
	if main.maker != null:
		rows.append({"label": "Mission Maker", "sub": "Make your own missions from the game's blocks", "color": Color("4527a0"), "call": func(): main.maker.open()})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Missions", rows, "Story missions done: %d" % int(S.stats.get("main_missions", 0)))


func _replay_list() -> void:
	var S = main.story
	var rows: Array = []
	for id in S.order:
		if not S.is_done(id) or S.missions[id].get("kind", "main") in ["date", "mini"]:
			continue
		var mid: String = id
		rows.append({"label": S.missions[id].title, "sub": "from %s" % main.people.name_of(S.missions[id].giver), "call": func():
			main.dialog.close()
			S.start(mid, 0, true)})
	if rows.is_empty():
		rows.append({"label": "Nothing finished yet", "enabled": false})
	rows.append({"label": "Back", "call": func(): _missions()})
	main.dialog.open("Replay a mission", rows, "")


func _trophies() -> void:
	var D = main.story.DATA
	var rows: Array = []
	var n := 0
	for id in D.TROPHIES:
		var t: Array = D.TROPHIES[id]
		var got: bool = main.story.trophies.has(id)
		if got:
			n += 1
		rows.append({"label": ("🏆 " if got else "· ") + t[0], "sub": t[1], "value": "%d vix" % t[2] if t[2] > 0 else "", "enabled": got})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Trophies  %d / %d" % [n, D.TROPHIES.size()], rows, "")


func _memories() -> void:
	var rows: Array = [{"label": "▶ Watch the intro again", "sub": "How you came to Wildmap", "color": Color("6a1b9a"), "call": func():
		main.dialog.close()
		main.story.play_intro(Callable())}]
	var mem: Array = main.people.memories
	for i in range(mem.size() - 1, -1, -1):
		rows.append({"label": mem[i].text, "value": "Day %d" % mem[i].day, "enabled": true})
	if mem.is_empty():
		rows.append({"label": "No memories yet", "sub": "Selfies, dates and big moments show up here", "enabled": false})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Memories", rows, "")


func run_cheat(c: Dictionary) -> void:
	match c.kind:
		"open":
			if c.id == "spawner":
				view = "spawner"
			elif c.id == "mission_pick":
				hide_phone()
				main.story.debug_menu()
		"toggle":
			var on: bool = not main.cheats.get(c.id, false)
			main.set_cheat(c.id, on)
			main.ui.toast("%s %s" % [c.label, "ON" if on else "OFF"])
			_apply_time_scale()
		_:
			if c.id == "mission_done":
				hide_phone()
				main.run_cheat(c.id)
				return
			main.run_cheat(c.id)
			main.ui.toast(c.label)


func _text(title: String, body: String) -> void:
	view = "text"
	text_title = title
	text_body = body


var _build_taps := 0


func _settings_row(id: String) -> void:
	if id == "about":
		view = "about"
	elif id == "dev":
		view = "dev"
	elif id == "game":
		hide_phone()
		main.menu._settings(func(): main.dialog.close())


func _dev_row(id: String) -> void:
	match id:
		"cheats":
			_toggle_cheat_apps(id)
		"console":
			main.settings.dev_console = not main.settings.dev_console
			main.settings.save_settings()
			main.settings.apply()
			main.ui.toast("Developer console " + ("ON" if main.settings.dev_console else "OFF"))
		"console_open":
			hide_phone()
			main.console.show_console(true)
		"studio_off":
			main.settings.studio = false
			main.settings.save_settings()
			main.ui.toast("Studio tools hidden")
	queue_redraw()


# Studio tools (the developer console switch) stay hidden from players:
# 10 quick taps on the "Developer options" title shows them on this device.
var _studio_taps := 0
var _studio_t := 0
var _studio_fails := 0
var _studio_lock_until := 0
const STUDIO_HASH := "1227304c97480358eea7a87ed855d3978c11c6cd2dd7d792387e8948b32a8452"   # never the password itself


func _tap_studio() -> void:
	var now := Time.get_ticks_msec()
	if now - _studio_t > 1500:
		_studio_taps = 0
	_studio_t = now
	_studio_taps += 1
	if _studio_taps >= 10 and not main.settings.studio:
		_studio_taps = 0
		if now < _studio_lock_until:
			main.ui.toast("Try again later")
			return
		main.text_input.ask("Password", "", func(t: String):
			# Only a salted SHA-256 of the password is in the code (public repo).
			if ("wildmap-studio:" + t).sha256_text() == STUDIO_HASH:
				_studio_fails = 0
				main.settings.studio = true
				main.settings.save_settings()
				main.ui.toast("Studio tools on")
			else:
				_studio_fails += 1
				if _studio_fails >= 3:
					_studio_fails = 0
					_studio_lock_until = Time.get_ticks_msec() + 120000
				main.ui.toast("Wrong password")
			queue_redraw(), true)


func _toggle_cheat_apps(_id: String) -> void:
	main.set_cheat_apps(not main.cheat_apps)
	main.ui.toast("Cheat apps installed on your home screen" if main.cheat_apps else "Cheat apps removed")


# Tap "Build number" 7 times to become a developer (like a real Android phone).
func _tap_build() -> void:
	if main.dev_unlocked:
		main.ui.toast("You are already a developer")
		return
	_build_taps += 1
	var left := 7 - _build_taps
	if left <= 0:
		main.dev_unlocked = true
		_build_taps = 0
		main.ui.toast("You are now a developer!")
	elif left <= 4:
		main.ui.toast("You are now %d steps away from being a developer" % left)


func back() -> void:
	match view:
		"home":
			hide_phone()
		"about", "dev":
			hide_phone()
			settings_menu()
		"photo":
			view = "gallery"
		"spawner":
			view = "folder"
		_:
			view = "home"


# ---------------------------------------------------------------- drawing

func _process(_delta: float) -> void:
	if open:
		queue_redraw()


func _draw() -> void:
	if not open or size.y < 10.0:
		return
	_hits.clear()
	var s := _s()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	var r := phone_rect()
	_round_rect(r, 28 * s, Color("111317"))
	var sc := _screen_rect()
	_round_rect(sc, 12 * s, main.papps.wall_color() if main.papps != null else Color("1c2633"))
	# Status bar
	var hour: float = main.sky.hour if main.sky else 12.0
	_text_at(Vector2(sc.position.x + 12 * s, r.position.y + 30 * s), "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)], 16, Color.WHITE)
	var mt := Vix.amount(main.money)
	var mfs := int(16 * s)
	var mtw: float = _font.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs).x
	_text_at(Vector2(sc.end.x - 12 * s - mtw, r.position.y + 30 * s), mt, 16, Color("7cff8a"))
	Vix.draw_coin(self, Vector2(sc.end.x - 24 * s - mtw, r.position.y + 25 * s), 8.5 * s)
	# Nav buttons
	var nav_y := r.end.y - 36 * s
	var back_r := Rect2(Vector2(r.position.x + r.size.x * 0.2 - 30 * s, nav_y - 20 * s), Vector2(60, 40) * s)
	var home_r := Rect2(Vector2(r.position.x + r.size.x * 0.5 - 30 * s, nav_y - 20 * s), Vector2(60, 40) * s)
	var close_r := Rect2(Vector2(r.position.x + r.size.x * 0.8 - 30 * s, nav_y - 20 * s), Vector2(60, 40) * s)
	_text_at(back_r.position + Vector2(20, 28) * s, "<", 22, Color(1, 1, 1, 0.8))
	draw_circle(home_r.get_center(), 11 * s, Color(1, 1, 1, 0.8))
	_text_at(close_r.position + Vector2(20, 28) * s, "x", 22, Color(1, 1, 1, 0.8))
	_hits.append([back_r, back])
	_hits.append([home_r, func(): view = "home"])
	_hits.append([close_r, hide_phone])

	match view:
		"home":
			var pages := home_pages()
			page = clampi(page, 0, pages.size() - 1)
			_draw_grid(sc, pages[page], func(a): open_app(a), false)
			for i in pages.size():
				draw_circle(Vector2(sc.get_center().x + (i - (pages.size() - 1) / 2.0) * 18 * s, sc.end.y - 14 * s), 4 * s, Color(1, 1, 1, 0.9 if i == page else 0.3))
			_text_at(Vector2(sc.position.x + 12 * s, sc.end.y - 30 * s), "swipe for more  ·  swipe down to close", 12, Color(1, 1, 1, 0.4))
		"folder":
			_title(sc, folder)
			_draw_grid(Rect2(sc.position + Vector2(0, 40 * s), sc.size - Vector2(0, 40 * s)), FOLDERS[folder], func(c): run_cheat(c), true)
		"spawner":
			_title(sc, "Vehicle Spawner")
			var rows := []
			for k in main.CAR_SCRIPT.TYPES:
				if not main.CAR_SCRIPT.TYPES[k].get("rare", false):
					rows.append([k, main.CAR_SCRIPT.TYPES[k].name])
			rows.append(["heli", "Helicopter"])
			_draw_list(sc, rows, func(id): main.spawn_vehicle(id); hide_phone())
		"emotes":
			_title(sc, "Moves")
			_draw_list(sc, EMOTES, func(id): hide_phone(); main.player.emote(id))
		"map":
			_title(sc, "Map  ·  tap to set destination")
			var area := Rect2(sc.position + Vector2(8, 44) * s, Vector2(sc.size.x - 16 * s, sc.size.x - 16 * s))
			_draw_zoom_map(area)
			var bw := (sc.size.x - 30 * s) / 2.0
			var y0 := area.end.y + 8 * s
			var b1 := Rect2(Vector2(sc.position.x + 10 * s, y0), Vector2(bw, 34 * s))
			var b2 := Rect2(Vector2(b1.end.x + 10 * s, y0), Vector2(bw, 34 * s))
			var b3 := Rect2(Vector2(sc.position.x + 10 * s, y0 + 42 * s), Vector2(bw, 34 * s))
			var b4 := Rect2(Vector2(b1.end.x + 10 * s, y0 + 42 * s), Vector2(bw, 34 * s))
			# Zoom buttons and "me" on the map itself.
			var zb := 34 * s
			var zp := Rect2(Vector2(area.end.x - zb - 6 * s, area.position.y + 6 * s), Vector2(zb, zb))
			var zm := Rect2(zp.position + Vector2(0, zb + 6 * s), Vector2(zb, zb))
			var zme := Rect2(zm.position + Vector2(0, zb + 6 * s), Vector2(zb, zb))
			for zz in [[zp, "+", func(): _set_span(map_span * 0.6)], [zm, "−", func(): _set_span(map_span / 0.6)], [zme, "◎", func():
					map_center = Vector2(main.player.global_position.x, main.player.global_position.z)
					_clamp_center()]]:
				_round_rect(zz[0], 8 * s, Color(0.1, 0.12, 0.16, 0.85))
				_text_at((zz[0] as Rect2).position + Vector2(10, 24) * s, zz[1], 18, Color.WHITE)
				_hits.push_front([zz[0], zz[2]])
			_button(b1, "Zoom to city", func():
				map_center = Vector2.ZERO
				_set_span(main.world.city_half() * 2.4))
			_button(b2, "Whole island", func(): _set_span(main.terrain.HALF * 2.0))
			var nav = main.nav
			if nav.destination != null:
				_button(b3, "Clear marker", func(): nav.clear_destination())
				if main.cheats.get("teleport", false):
					_button(b4, "Teleport there", func():
						var d: Vector3 = nav.destination
						hide_phone()
						main.teleport(d, true))
				_text_at(Vector2(sc.position.x + 12 * s, y0 + 100 * s), "Route  " + nav.distance_text(), 14, Color("ff9fe0"))
			_text_at(Vector2(sc.position.x + 12 * s, y0 + 122 * s), "H home  G guns  C clothes  Cf cafe  M mall", 11, Color(1, 1, 1, 0.7))
			_text_at(Vector2(sc.position.x + 12 * s, y0 + 138 * s), "F food  + hospital  P police  Ga garage  T camp  * place", 11, Color(1, 1, 1, 0.7))
		"garage":
			_draw_garage(sc)
		"psettings":
			_title(sc, "Settings")
			var rows := [["about", "About phone"], ["game", "Game settings"]]
			if main.dev_unlocked:
				rows.insert(1, ["dev", "Developer options"])
			_draw_list(sc, rows, _settings_row)
		"about":
			_title(sc, "About phone")
			var y := sc.position.y + 62 * s
			var pa = main.papps
			var used: float = 11.4 + pa.photos.size() * 0.06 + main.people.messages.size() * 0.001
			for line in ["Phone name: %s's WildPhone" % main.profile.player_name, "Model: WildPhone X  ·  VI Mobile",
					"Phone number: %s" % main.profile.number(), "IMEI: 35 %06d %06d" % [absi(main.profile.player_name.hash()) % 1000000, absi(main.profile.number().hash()) % 1000000],
					"WildOS version 6.0  ·  Island 2026", "Processor: Palm 8-core 2.4 GHz", "RAM: 8 GB",
					"Storage: %.1f GB used of 64 GB" % used, "Photos: %d  ·  Contacts: %d" % [pa.photos.size(), main.people.rel.values().filter(func(r): return r.known).size()],
					"Battery health: 98%", "Game: Wildmap %s" % main.menu.VERSION]:
				_text_at(Vector2(sc.position.x + 14 * s, y), line, 13, Color(1, 1, 1, 0.8))
				y += 21 * s
			var br := Rect2(Vector2(sc.position.x + 10 * s, y), Vector2(sc.size.x - 20 * s, 44 * s))
			_round_rect(br, 8 * s, Color("2b3a4c"))
			_text_at(br.position + Vector2(12, 19) * s, "Build number", 15, Color.WHITE)
			_text_at(br.position + Vector2(12, 36) * s, "WMX.2026.12.13", 11, Color(1, 1, 1, 0.6))
			_hits.append([br, _tap_build])
		"gallery":
			_draw_gallery(sc)
		"photo":
			_draw_photo(sc)
		"dev":
			_title(sc, "Developer options")
			# hidden: tap the title 10 times quickly (studio tools, for VI6 Games only)
			_hits.append([Rect2(sc.position, Vector2(sc.size.x, 46 * s)), _tap_studio])
			var on: bool = main.cheat_apps
			var drows := [["cheats", "Cheat apps:  " + ("ON" if on else "OFF")]]
			if main.settings.studio:
				drows.append(["console", "Developer console:  " + ("ON" if main.settings.dev_console else "OFF")])
				if main.settings.dev_console:
					drows.append(["console_open", "Open the console"])
				drows.append(["studio_off", "Hide studio tools"])
			_draw_list(sc, drows, _dev_row)
		"text":
			_title(sc, text_title)
			var lines := text_body.split("\n")
			# Long lists (like the cheat list) flow into two smaller columns.
			var two := lines.size() > 14
			var fs := 12 if two else 15
			var lh := (16.0 if two else 22.0) * s
			var y0 := sc.position.y + 70 * s
			var per := int((sc.end.y - y0 - 30 * s) / lh)
			for i in lines.size():
				var col := int(i / per) if two else 0
				var x := sc.position.x + 10 * s + col * sc.size.x * 0.5
				_text_at(Vector2(x, y0 + (i % per if two else i) * lh), lines[i], fs, Color(1, 1, 1, 0.85))


func _title(sc: Rect2, t: String) -> void:
	var s := _s()
	_text_at(Vector2(sc.position.x + 14 * s, sc.position.y + 30 * s), t, 20, Color.WHITE)


func _draw_grid(area: Rect2, apps: Array, on_tap: Callable, cheats: bool) -> void:
	var s := _s()
	var cols := 3
	var cell := area.size.x / cols
	for i in apps.size():
		var a: Dictionary = apps[i]
		var cx := area.position.x + (i % cols) * cell + cell / 2.0
		var cy := area.position.y + 20 * s + int(i / cols) * (cell + 8 * s) + cell * 0.4
		var ir := Rect2(Vector2(cx - cell * 0.3, cy - cell * 0.3), Vector2(cell * 0.6, cell * 0.6))
		var col: Color = a.get("color", Color("37474f"))
		var on := false
		if cheats:
			col = Color("455a64")
			if a.kind == "toggle":
				on = main.cheats.get(a.id, false)
				col = Color("2e7d32") if on else Color("455a64")
			elif a.kind == "open":
				col = Color("ef6c00")
		_round_rect(ir, 12 * s, col)
		if on:
			_round_rect_outline(ir, 12 * s, Color("b9f6ca"))
		var icon: String = a.get("icon", "")
		var fs := int(20 * s)
		var tw := _font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_text_at(Vector2(cx - tw / 2.0, cy + fs * 0.35), icon, 20, Color.WHITE)
		var lw := _font.get_string_size(a.label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x
		_text_at(Vector2(cx - lw / 2.0, ir.end.y + 16 * s), a.label, 12, Color(1, 1, 1, 0.85))
		var app := a
		_hits.append([ir.grow(6 * s), func(): on_tap.call(app)])


func _draw_list(sc: Rect2, rows: Array, on_tap: Callable) -> void:
	var s := _s()
	var y := sc.position.y + 50 * s
	for row in rows:
		var rr := Rect2(Vector2(sc.position.x + 10 * s, y), Vector2(sc.size.x - 20 * s, 34 * s))
		_round_rect(rr, 8 * s, Color("2b3a4c"))
		_text_at(rr.position + Vector2(14, 23) * s, row[1], 16, Color.WHITE)
		var id: String = row[0]
		_hits.append([rr, func(): on_tap.call(id)])
		y += 38 * s


func _set_span(v: float) -> void:
	map_span = clampf(v, 60.0, main.terrain.HALF * 2.0)
	_clamp_center()
	queue_redraw()


func _clamp_center() -> void:
	var h: float = main.terrain.HALF
	var lim: float = maxf(0.0, h - map_span / 2.0)
	map_center = map_center.clamp(Vector2(-lim, -lim), Vector2(lim, lim))


# One map for everything: pinch / + − to zoom, drag to move, tap to drop a
# pin (it snaps onto the nearest road), streets and shop names when close.
func _draw_zoom_map(area: Rect2) -> void:
	_map_area = area
	var t = main.terrain
	var w = main.world
	var half: float = t.HALF
	var k: float = area.size.x / map_span
	var c0 := map_center
	var to_screen := func(p: Vector3) -> Vector2:
		return area.get_center() + (Vector2(p.x, p.z) - c0) * k
	if _map_tex == null or not t.map_ready():
		_map_tex = ImageTexture.create_from_image(t.map_image)
	var tw: float = _map_tex.get_width()
	var src := Rect2((c0 - Vector2(map_span, map_span) / 2.0 + Vector2(half, half)) / (2.0 * half) * tw, Vector2(map_span, map_span) / (2.0 * half) * tw)
	draw_texture_rect_region(_map_tex, area, src)
	# The city in detail when zoomed in.
	if map_span < 1600.0:
		var bs: float = w.BLOCK * k
		for idx in w.blocks:
			var b: Dictionary = w.blocks[idx]
			var c: Vector2 = to_screen.call(b.center)
			if not area.grow(bs).has_point(c):
				continue
			var col := Color("6fae55") if b.park else Color("c9c3b6")
			if b.gang >= 0:
				col = (w.GANGS[b.gang].color as Color).lerp(Color.WHITE, 0.35)
			if idx == w.HOSPITAL_BLOCK:
				col = Color("f2f2f2")
			var r := Rect2(c - Vector2(bs, bs) / 2.0, Vector2(bs, bs)).intersection(area)
			if r.size.x > 0.0 and r.size.y > 0.0:
				draw_rect(r, col)
	# Village names when zoomed out, shop names when zoomed right in.
	if map_span > 700.0:
		for v in t.villages:
			var vp: Vector2 = to_screen.call(Vector3(v.pos.x, 0, v.pos.y))
			if area.has_point(vp):
				draw_circle(vp, 3.0 * _s(), Color.WHITE)
				_text_at(vp + Vector2(5, 4) * _s(), v.name, 10, Color(1, 1, 1, 0.9))
	elif map_span < 260.0:
		for sh in main.life.shops:
			var sp: Vector2 = to_screen.call(sh.door)
			if area.grow(-10).has_point(sp):
				_text_at(sp + Vector2(10, -6) * _s(), sh.name, 10, Color(1, 1, 1, 0.95))
	_draw_nav(to_screen, area)
	# Scale bar.
	var metres: float = [50.0, 100.0, 250.0, 500.0, 1000.0, 2000.0][clampi(int(log(map_span / 120.0) / log(2.2)), 0, 5)]
	var bar: float = metres * k
	var by := area.end.y - 10 * _s()
	draw_line(Vector2(area.position.x + 8 * _s(), by), Vector2(area.position.x + 8 * _s() + bar, by), Color.WHITE, 2.0)
	_text_at(Vector2(area.position.x + 10 * _s() + bar, by + 4 * _s()), ("%d m" % metres) if metres < 1000 else ("%d km" % int(metres / 1000)), 10, Color.WHITE)
	_hits.append([area, func():
		var m := _last_tap
		var wp: Vector2 = c0 + (m - area.get_center()) / k
		var p := Vector3(wp.x, 0, wp.y)
		# Snap the pin onto the nearest road if one is close.
		var nav = main.nav
		var ni: int = nav.nearest_node(p)
		if ni >= 0:
			var best: Vector3 = nav.nodes[ni]
			for e in nav.edges[ni]:
				var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), nav.nodes[ni] * Vector3(1, 0, 1), nav.nodes[e[0]] * Vector3(1, 0, 1))
				if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length():
					best = q
			if Vector2(best.x - p.x, best.z - p.z).length() < maxf(25.0, map_span * 0.03):
				p = best
		nav.set_destination(p)])


func _draw_map(area: Rect2) -> void:
	var w = main.world
	var half: float = w.city_half() + 60.0
	draw_rect(area, Color("4f7d3c"))
	var to_screen := func(p: Vector3) -> Vector2:
		return area.position + Vector2((p.x + half) / (2.0 * half) * area.size.x, (p.z + half) / (2.0 * half) * area.size.y)
	var city_tl: Vector2 = to_screen.call(Vector3(-w.city_half(), 0, -w.city_half()))
	var city_br: Vector2 = to_screen.call(Vector3(w.city_half(), 0, w.city_half()))
	draw_rect(Rect2(city_tl, city_br - city_tl), Color("55585c"))
	for idx in w.blocks:
		var b: Dictionary = w.blocks[idx]
		var c: Vector2 = to_screen.call(b.center)
		var bs: float = w.BLOCK / (2.0 * half) * area.size.x
		var col := Color("6fae55") if b.park else Color("c9c3b6")
		if b.gang >= 0:
			col = (w.GANGS[b.gang].color as Color).lerp(Color.WHITE, 0.35)
		if idx == w.HOSPITAL_BLOCK:
			col = Color("f2f2f2")
		draw_rect(Rect2(c - Vector2(bs, bs) / 2.0, Vector2(bs, bs)), col)
		if idx == w.HOSPITAL_BLOCK:
			draw_rect(Rect2(c - Vector2(bs * 0.1, bs * 0.3), Vector2(bs * 0.2, bs * 0.6)), Color("d0202a"))
			draw_rect(Rect2(c - Vector2(bs * 0.3, bs * 0.1), Vector2(bs * 0.6, bs * 0.2)), Color("d0202a"))
	_draw_nav(to_screen, area)
	_hits.append([area, func():
		var m := _last_tap
		var wx: float = (m.x - area.position.x) / area.size.x * 2.0 * half - half
		var wz: float = (m.y - area.position.y) / area.size.y * 2.0 * half - half
		main.nav.set_destination(Vector3(wx, 0, wz))])


func _button(r: Rect2, label: String, cb: Callable) -> void:
	_round_rect(r, 8 * _s(), Color("2b3a4c"))
	_text_at(r.position + Vector2(10, 23) * _s(), label, 13, Color.WHITE)
	_hits.append([r, cb])


# Map icons: homes, shops, food, hospital, police, garage.
func _draw_markers(to_screen: Callable, area: Rect2, small: bool) -> void:
	var s := _s()
	for mk in main.life.map_markers():
		var p: Vector2 = to_screen.call(mk[0])
		if not area.grow(-4).has_point(p):
			continue
		if mk[3] == "food":
			draw_circle(p, (2.5 if small else 4.0) * s, mk[2])
			continue
		var r := (6.5 if small else 9.0) * s
		draw_circle(p, r + 1.5 * s, Color(0, 0, 0, 0.7))
		draw_circle(p, r, mk[2])
		var fs := int((9 if small else 12) * s)
		var tw := _font.get_string_size(mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, p + Vector2(-tw / 2.0, fs * 0.36), mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if mk[3] != "home" or not mk[2].is_equal_approx(Color("fdd835")) else Color.BLACK)


# Draws the player's arrow, the destination pin and the route on a map.
func _draw_nav(to_screen: Callable, area: Rect2) -> void:
	_draw_markers(to_screen, area, map_span > 1500.0)
	var nav = main.nav
	if nav.destination != null:
		var pts := PackedVector2Array()
		for rp in nav.route:
			pts.append(to_screen.call(rp))
		var poly := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
		for part in Geometry2D.intersect_polyline_with_polygon(pts, poly):
			draw_polyline(part, Color("ff3fbf"), 3.0 * _s())
		var dp: Vector2 = to_screen.call(nav.destination)
		if area.has_point(dp):
			draw_circle(dp - Vector2(0, 10) * _s(), 7 * _s(), Color("ff3fbf"))
			draw_colored_polygon(PackedVector2Array([dp, dp + Vector2(-6, -9) * _s(), dp + Vector2(6, -9) * _s()]), Color("ff3fbf"))
			draw_circle(dp - Vector2(0, 10) * _s(), 3 * _s(), Color.WHITE)
	var pp: Vector2 = to_screen.call(main.player.global_position)
	if area.has_point(pp):
		var f: float = main.player.heading()
		var fd := Vector2(-sin(f), -cos(f))
		var sd := Vector2(-fd.y, fd.x)
		var s := _s()
		draw_colored_polygon(PackedVector2Array([pp + fd * 10 * s, pp - fd * 6 * s + sd * 7 * s, pp - fd * 2 * s, pp - fd * 6 * s - sd * 7 * s]), Color("ffeb3b"))
		draw_arc(pp, 12 * s, 0, TAU, 24, Color(0, 0, 0, 0.7), 2.0)


func _draw_island(area: Rect2) -> void:
	var t = main.terrain
	if _map_tex == null or not t.map_ready():
		_map_tex = ImageTexture.create_from_image(t.map_image)
	draw_texture_rect(_map_tex, area, false)
	var half: float = t.HALF
	var to_screen := func(p: Vector3) -> Vector2:
		return area.position + Vector2((p.x + half) / (2.0 * half) * area.size.x, (p.z + half) / (2.0 * half) * area.size.y)
	for v in t.villages:
		var vp: Vector2 = to_screen.call(Vector3(v.pos.x, 0, v.pos.y))
		draw_circle(vp, 3.0 * _s(), Color.WHITE)
		_text_at(vp + Vector2(5, 4) * _s(), v.name, 10, Color(1, 1, 1, 0.9))
	var gz: Vector2 = to_screen.call(main.world.garage_zone.get_center())
	draw_rect(Rect2(gz - Vector2(4, 4) * _s(), Vector2(8, 8) * _s()), Color("f9a825"))
	if not t.map_ready():
		_text_at(area.position + Vector2(10, 20) * _s(), "Mapping the island...", 13, Color.WHITE)
	_draw_nav(to_screen, area)
	_hits.append([area, func():
		var m := _last_tap
		var wx: float = (m.x - area.position.x) / area.size.x * 2.0 * half - half
		var wz: float = (m.y - area.position.y) / area.size.y * 2.0 * half - half
		main.nav.set_destination(Vector3(wx, 0, wz))])


func _draw_garage(sc: Rect2) -> void:
	var s := _s()
	var col = main.collection
	_title(sc, "Garage  %d/%d" % [col.found.size(), col.RARE.size()])
	_text_at(Vector2(sc.position.x + 14 * s, sc.position.y + 52 * s), "Find rare cars, park them in your garage", 11, Color(1, 1, 1, 0.6))
	var per := 7
	var y := sc.position.y + 66 * s
	for i in range(garage_page * per, mini((garage_page + 1) * per, col.RARE.size())):
		var r: Dictionary = col.RARE[i]
		var rr := Rect2(Vector2(sc.position.x + 10 * s, y), Vector2(sc.size.x - 20 * s, 38 * s))
		var owned: bool = col.is_found(r.id)
		_round_rect(rr, 8 * s, Color("2b3a4c") if owned else Color("222a33"))
		if owned:
			draw_rect(Rect2(rr.position + Vector2(8, 10) * s, Vector2(18, 18) * s), r.color)
			_text_at(rr.position + Vector2(34, 18) * s, r.name, 15, Color.WHITE)
			_text_at(rr.position + Vector2(34, 33) * s, main.CAR_SCRIPT.TYPES[r.type].name + "  ·  tap to deliver", 10, Color(1, 1, 1, 0.6))
			var id: String = r.id
			_hits.append([rr, func(): hide_phone(); col.deliver(id)])
		else:
			_text_at(rr.position + Vector2(12, 18) * s, "???", 15, Color(1, 1, 1, 0.5))
			_text_at(rr.position + Vector2(12, 33) * s, "Hidden somewhere in the %s" % r.biome, 10, Color(1, 1, 1, 0.45))
		y += 43 * s
	var pages := int(ceil(col.RARE.size() / float(per)))
	var nav := Rect2(Vector2(sc.position.x + 10 * s, sc.end.y - 44 * s), Vector2(sc.size.x - 20 * s, 34 * s))
	_round_rect(nav, 8 * s, Color("2b3a4c"))
	_text_at(nav.position + Vector2(14, 23) * s, "Page %d/%d  ·  tap for next" % [garage_page + 1, pages], 13, Color.WHITE)
	_hits.append([nav, func(): garage_page = (garage_page + 1) % pages])


func _round_rect(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	draw_style_box(sb, r)


func _round_rect_outline(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(int(3 * _s()))
	sb.set_corner_radius_all(int(rad))
	draw_style_box(sb, r)


func _text_at(p: Vector2, t: String, fs: int, col: Color) -> void:
	draw_string(_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * _s()), col)


# ---------------------------------------------------------------- gallery

func _draw_gallery(sc: Rect2) -> void:
	var s := _s()
	var ph: Array = main.papps.photos
	_title(sc, "Gallery  ·  %d photo%s" % [ph.size(), "" if ph.size() == 1 else "s"])
	if ph.is_empty():
		_text_at(Vector2(sc.position.x + 14 * s, sc.position.y + 80 * s), "No photos yet.", 15, Color(1, 1, 1, 0.8))
		_text_at(Vector2(sc.position.x + 14 * s, sc.position.y + 104 * s), "Take photos with the Camera app", 13, Color(1, 1, 1, 0.6))
		_text_at(Vector2(sc.position.x + 14 * s, sc.position.y + 122 * s), "or a selfie with a friend.", 13, Color(1, 1, 1, 0.6))
		return
	var pages := int((ph.size() - 1) / 6) + 1
	gallery_page = clampi(gallery_page, 0, pages - 1)
	var cw := (sc.size.x - 30 * s) / 2.0
	var chh := cw * 0.62
	# Newest first.
	for k in 6:
		var i: int = ph.size() - 1 - (gallery_page * 6 + k)
		if i < 0:
			break
		var x := sc.position.x + 10 * s + (k % 2) * (cw + 10 * s)
		var y := sc.position.y + 46 * s + int(k / 2) * (chh + 30 * s)
		var r := Rect2(Vector2(x, y), Vector2(cw, chh))
		var t: Texture2D = main.papps.photo_tex(i)
		if t != null:
			draw_texture_rect(t, r, false)
		else:
			_round_rect(r, 6 * s, Color("37474f"))
		var cap: String = ph[i].caption
		_text_at(Vector2(x, r.end.y + 14 * s), cap.substr(0, 22) + ("…" if cap.length() > 22 else ""), 11, Color(1, 1, 1, 0.8))
		var ii := i
		_hits.append([r, func():
			photo_i = ii
			view = "photo"])
	if pages > 1:
		_text_at(Vector2(sc.position.x + 12 * s, sc.end.y - 14 * s), "page %d / %d  ·  swipe for more" % [gallery_page + 1, pages], 12, Color(1, 1, 1, 0.5))


func _draw_photo(sc: Rect2) -> void:
	var s := _s()
	var ph: Array = main.papps.photos
	if ph.is_empty():
		view = "gallery"
		return
	photo_i = clampi(photo_i, 0, ph.size() - 1)
	var p: Dictionary = ph[photo_i]
	_title(sc, "Day %d" % int(p.day))
	var t: Texture2D = main.papps.photo_tex(photo_i)
	var w := sc.size.x - 16 * s
	var r := Rect2(Vector2(sc.position.x + 8 * s, sc.position.y + 50 * s), Vector2(w, w * (float(t.get_height()) / t.get_width() if t != null else 0.56)))
	if t != null:
		draw_texture_rect(t, r, false)
	var words: PackedStringArray = String(p.caption).split(" ")
	var line := ""
	var y := r.end.y + 24 * s
	for wd in words:
		if _font.get_string_size(line + " " + wd, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s)).x > w and line != "":
			_text_at(Vector2(sc.position.x + 12 * s, y), line, 15, Color.WHITE)
			y += 22 * s
			line = wd
		else:
			line = wd if line == "" else line + " " + wd
	_text_at(Vector2(sc.position.x + 12 * s, y), line, 15, Color.WHITE)
	_text_at(Vector2(sc.position.x + 12 * s, sc.end.y - 14 * s), "%d / %d  ·  swipe for next" % [ph.size() - photo_i, ph.size()], 12, Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- settings

func settings_menu() -> void:
	var pa = main.papps
	var net_name: String = "%s Home WiFi" % main.profile.player_name if main.interiors.inside() and main.interiors.current == "home" else "Island Free WiFi"
	var rows: Array = [
		{"label": "Wi-Fi", "value": "ON" if pa.wifi else "OFF", "sub": ("Connected: " + net_name) if pa.wifi and not pa.airplane else "Needed to play together", "call": func():
			pa.wifi = not pa.wifi
			settings_menu()},
		{"label": "Bluetooth", "value": "ON" if pa.bluetooth else "OFF", "sub": "Hands-free calls in your car" if pa.bluetooth else "Off", "call": func():
			pa.bluetooth = not pa.bluetooth
			if pa.bluetooth and main.player.is_driving():
				main.ui.toast("Connected to car")
			settings_menu()},
		{"label": "Airplane mode", "value": "ON" if pa.airplane else "OFF", "sub": "No calls or messages until you turn it off", "call": func():
			pa.set_airplane(not pa.airplane)
			if pa.airplane:
				pa.wifi = false
				pa.bluetooth = false
			settings_menu()},
		{"label": "Silent mode", "value": "ON" if pa.silent else "OFF", "sub": "Vibrate only", "call": func():
			pa.silent = not pa.silent
			settings_menu()},
		{"label": "Ringtone", "value": pa.RINGTONES[pa.ringtone], "sub": "Tap to change", "call": func():
			pa.ringtone = (pa.ringtone + 1) % pa.RINGTONES.size()
			main.audio.ui("ring", 0.0)
			settings_menu()},
		{"label": "Message tone", "value": pa.MSG_TONES[pa.msg_tone], "sub": "Tap to change", "call": func():
			pa.msg_tone = (pa.msg_tone + 1) % pa.MSG_TONES.size()
			main.audio.ui("notify", 0.0)
			settings_menu()},
		{"label": "Wallpaper", "value": pa.WALLPAPERS[pa.wallpaper][0], "sub": "Tap to change", "call": func():
			pa.wallpaper = (pa.wallpaper + 1) % pa.WALLPAPERS.size()
			settings_menu()},
		{"label": "Game settings", "sub": "Sound, music, voices, graphics, controls", "call": func(): main.menu._settings(func(): main.dialog.close())},
	]
	if main.dev_unlocked:
		rows.append({"label": "Developer options", "call": func():
			main.dialog.close()
			show_phone()
			view = "dev"})
	rows.append({"label": "About phone", "call": func():
		main.dialog.close()
		show_phone()
		view = "about"})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Settings", rows, "")
