# The phone's everyday side: phone calls you can answer and talk through,
# message threads, phone settings (Wi-Fi, Bluetooth, sounds, airplane mode,
# wallpaper), the Gallery (real photos of your moments), the Calendar
# (birthdays, anniversaries, plans, with reminders) and the Health app.
extends Node

var main

# ---------------------------------------------------------------- settings
var wifi := true
var bluetooth := false
var airplane := false
var silent := false
var ringtone := 0
var msg_tone := 0
var wallpaper := 0
const RINGTONES := ["Island Chime", "Classic Ring", "Marimba", "Retro Beep"]
const MSG_TONES := ["Ping", "Pop", "Bubble"]
const WALLPAPERS := [["Night Blue", Color("1c2633")], ["Sunset", Color("4a2337")], ["Forest", Color("1d3326")], ["Ocean", Color("123a4a")], ["Graphite", Color("26272b")]]

# Calls and messages that arrive while in airplane mode wait until it's off.
var _held: Array = []

# ---------------------------------------------------------------- gallery
var photos: Array = []          # {file, caption, day}
var _shot_n := 0
const MAX_PHOTOS := 60

# ---------------------------------------------------------------- calendar
var plans: Array = []           # {day, hour, text, who}
var _last_remind_day := -1

# ---------------------------------------------------------------- health
var steps_today := 0
var steps_log: Array = []       # last 7 days
var fitness := 20.0             # 0..100, from running, swimming and the gym
var workouts := 0
var _walk_acc := 0.0
var _last_pos := Vector3.ZERO
var _day := -1


func reset() -> void:
	wifi = true
	bluetooth = false
	airplane = false
	silent = false
	ringtone = 0
	msg_tone = 0
	wallpaper = 0
	_held.clear()
	photos.clear()
	plans.clear()
	steps_today = 0
	steps_log.clear()
	fitness = 20.0
	workouts = 0
	_last_remind_day = -1
	_day = -1


func to_save() -> Dictionary:
	return {"wifi": wifi, "bt": bluetooth, "air": airplane, "silent": silent, "ring": ringtone, "tone": msg_tone,
		"wall": wallpaper, "photos": photos, "shot_n": _shot_n, "plans": plans, "steps": steps_today,
		"steps_log": steps_log, "fit": fitness, "workouts": workouts, "remind": _last_remind_day}


func from_save(d) -> void:
	reset()
	if not (d is Dictionary):
		return
	wifi = bool(d.get("wifi", true))
	bluetooth = bool(d.get("bt", false))
	airplane = bool(d.get("air", false))
	silent = bool(d.get("silent", false))
	ringtone = int(d.get("ring", 0))
	msg_tone = int(d.get("tone", 0))
	wallpaper = int(d.get("wall", 0))
	var ph = d.get("photos", [])
	if ph is Array:
		for p in ph:
			if p is Dictionary and FileAccess.file_exists(String(p.get("file", ""))):
				photos.append(p)
	_shot_n = int(d.get("shot_n", photos.size()))
	var pl = d.get("plans", [])
	if pl is Array:
		plans = pl.duplicate(true)
	steps_today = int(d.get("steps", 0))
	var sl = d.get("steps_log", [])
	if sl is Array:
		steps_log = sl.duplicate()
	fitness = float(d.get("fit", 20.0))
	workouts = int(d.get("workouts", 0))
	_last_remind_day = int(d.get("remind", -1))


func wall_color() -> Color:
	return WALLPAPERS[clampi(wallpaper, 0, WALLPAPERS.size() - 1)][1]


func tone_pitch(name: String) -> float:
	if name == "ring":
		return [1.0, 0.8, 1.25, 1.5][clampi(ringtone, 0, 3)]
	return [1.0, 1.3, 0.75][clampi(msg_tone, 0, 2)]


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null:
		return
	if main.game_day != _day:
		if _day != -1:
			steps_log.append(steps_today)
			if steps_log.size() > 7:
				steps_log.pop_front()
			steps_today = 0
		_day = main.game_day
	# Steps: about 1.3 steps a metre on foot.
	var pp: Vector3 = main.player.global_position
	if not main.player.is_driving():
		var d := Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length()
		if d < 12.0:
			_walk_acc += d * 1.3
			if _walk_acc >= 1.0:
				var n := int(_walk_acc)
				steps_today += n
				_walk_acc -= n
				fitness = minf(100.0, fitness + n * 0.00008)
	_last_pos = pp
	_remind()
	chat_calls(delta)


# Morning reminders for today's and tomorrow's events.
func _remind() -> void:
	if main.game_day == _last_remind_day or main.sky.hour < 7.0 or main.cutscene.playing:
		return
	_last_remind_day = main.game_day
	var today := events_on(main.game_day)
	var tomorrow := events_on(main.game_day + 1)
	if not today.is_empty():
		main.ui.toast("Today: " + ", ".join(today.map(func(e): return e.text)))
	elif not tomorrow.is_empty():
		main.ui.toast("Tomorrow: " + ", ".join(tomorrow.map(func(e): return e.text)))


# ---------------------------------------------------------------- calendar

func add_plan(day: int, hour: float, text: String, who := "") -> void:
	plans.append({"day": day, "hour": hour, "text": text, "who": who})
	plans.sort_custom(func(a, b): return a.day * 100 + a.hour < b.day * 100 + b.hour)
	while plans.size() > 40:
		plans.pop_front()


func events_on(day: int) -> Array:
	var out: Array = []
	var P = main.people
	var doy := ((day - 1) % 60) + 1
	for id in P.rel:
		var r: Dictionary = P.rel[id]
		if not r.known:
			continue
		if int(r.birthday) == doy:
			out.append({"text": "%s's birthday" % P.name_of(id), "kind": "bday"})
		if r.partner and r.has("since"):
			var d0: int = int(r.since)
			if day > d0 and (day - d0) % 60 == 0:
				out.append({"text": "Anniversary with %s ♥ (%d year%s)" % [P.name_of(id), (day - d0) / 60, "" if (day - d0) / 60 == 1 else "s"], "kind": "anniv"})
			elif day - d0 == 7:
				out.append({"text": "One week with %s ♥" % P.name_of(id), "kind": "anniv"})
			elif day - d0 == 30:
				out.append({"text": "Half a year with %s ♥" % P.name_of(id), "kind": "anniv"})
	for p in plans:
		if int(p.day) == day:
			out.append({"text": "%02d:00 %s" % [int(p.hour), p.text], "kind": "plan"})
	if main.life.gym_member and (day - 1) % 7 in [1, 3]:
		out.append({"text": "Gym class 18:00", "kind": "gym"})
	if day % 7 == 6 or day % 7 == 0:
		out.append({"text": "Weekend", "kind": "weekend"})
	return out


func calendar_open() -> void:
	var rows: Array = []
	for i in 14:
		var day: int = main.game_day + i
		var ev := events_on(day)
		var nice: Array = ev.filter(func(e): return e.kind != "weekend")
		var dname: String = day_name(day)
		var label := ("Today" if i == 0 else "Tomorrow" if i == 1 else dname) + "  ·  day %d" % day
		if nice.is_empty():
			if i < 3 or not ev.is_empty():
				rows.append({"label": label, "sub": "Weekend - free" if not ev.is_empty() else "Nothing planned", "enabled": false})
			continue
		rows.append({"label": label, "sub": "  ·  ".join(nice.map(func(e): return e.text)), "color": Color("6a1b9a") if i == 0 else Color("2b3a4c")})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Calendar", rows, "%s, day %d   ·   Birthdays, anniversaries and plans remind you in the morning" % [day_name(main.game_day), main.game_day])


func day_name(day: int) -> String:
	return ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][(day - 1) % 7]


func is_weekend(day := -1) -> bool:
	if day < 0:
		day = main.game_day
	return (day - 1) % 7 >= 5


# ---------------------------------------------------------------- health

func health_open() -> void:
	var L = main.life
	var p = main.player
	var hist := ""
	var all: Array = steps_log + [steps_today]
	var mx := 1
	for v in all:
		mx = maxi(mx, int(v))
	for i in all.size():
		var v: int = all[i]
		var bar := "█".repeat(int(12.0 * v / mx))
		hist += "%s %s %d\n" % ["Today" if i == all.size() - 1 else "%-5s" % ("-%dd" % (all.size() - 1 - i)), bar, v]
	var fit_word: String = "Couch potato" if fitness < 25 else "Getting there" if fitness < 50 else "Fit" if fitness < 75 else "Athlete"
	var rows: Array = [
		{"label": "Health", "value": "%d%%" % int(p.health), "enabled": false},
		{"label": "Food", "value": "%d%%" % int(L.hunger), "enabled": false},
		{"label": "Energy", "value": "%d%%" % int(L.energy), "enabled": false},
		{"label": "Bladder", "value": "%d%%" % int(L.bladder), "sub": "Find a toilet when it's high", "enabled": false},
		{"label": "Fitness", "value": "%d / 100" % int(fitness), "sub": fit_word + ("  ·  gym member" if L.gym_member else "  ·  join the gym to train"), "enabled": false},
		{"label": "Steps today", "value": str(steps_today), "sub": "Goal 6,000  ·  %d%%" % mini(999, int(steps_today * 100.0 / 6000.0)), "enabled": false},
		{"label": "Workouts", "value": str(workouts), "enabled": false},
		{"label": "Close", "call": func(): main.dialog.close()},
	]
	main.dialog.open("Health", rows, "Steps, last days:\n" + hist.strip_edges())


func run_speed_bonus() -> float:
	return 1.0 + fitness / 100.0 * 0.12


# ---------------------------------------------------------------- gallery

# Takes a photo of this moment (the game view, without buttons or menus).
func snap(caption: String) -> void:
	if DisplayServer.get_name() == "headless" or main.get_viewport() == null:
		return
	_snap.call_deferred(caption)


func _snap(caption: String) -> void:
	var hide: Array = []
	for n in [main.ui, main.dialog, main.phone]:
		if n != null and n.visible:
			hide.append(n)
			n.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = main.get_viewport().get_texture().get_image()
	for n in hide:
		if is_instance_valid(n):
			n.visible = true
	if img == null or img.is_empty():
		return
	var w := 480
	img.resize(w, maxi(1, int(img.get_height() * float(w) / img.get_width())), Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute("user://gallery")
	_shot_n += 1
	var file := "user://gallery/s%d_p_%d.jpg" % [main.saves.slot, _shot_n]
	if img.save_jpg(file, 0.8) != OK:
		return
	photos.append({"file": file, "caption": caption, "day": main.game_day})
	while photos.size() > MAX_PHOTOS:
		var old: Dictionary = photos.pop_front()
		DirAccess.remove_absolute(String(old.file))


var _tex_cache := {}


func photo_tex(i: int) -> Texture2D:
	if i < 0 or i >= photos.size():
		return null
	var f: String = photos[i].file
	if _tex_cache.has(f):
		return _tex_cache[f]
	var img := Image.load_from_file(f)
	if img == null or img.is_empty():
		return null
	var t := ImageTexture.create_from_image(img)
	if _tex_cache.size() > 16:
		_tex_cache.clear()
	_tex_cache[f] = t
	return t


# ---------------------------------------------------------------- messages

# Conversations, newest first; opening one marks only that one as read.
func messages_open() -> void:
	var P = main.people
	var threads := {}
	var order: Array = []
	for i in range(P.messages.size() - 1, -1, -1):
		var m: Dictionary = P.messages[i]
		if not threads.has(m.from):
			threads[m.from] = {"last": m, "unread": 0, "n": 0}
			order.append(m.from)
		threads[m.from].n += 1
		if not m.read:
			threads[m.from].unread += 1
	var rows: Array = []
	for who in order:
		var t: Dictionary = threads[who]
		var w: String = who
		var txt: String = t.last.text
		rows.append({"label": ("● " if t.unread > 0 else "") + P.name_of(who), "sub": txt.substr(0, 56) + ("…" if txt.length() > 56 else ""),
			"value": ("%d new" % t.unread) if t.unread > 0 else "Day %d" % t.last.day,
			"color": Color("1565c0") if t.unread > 0 else Color("2b3a4c"), "call": func(): thread_open(w)})
	if rows.is_empty():
		rows.append({"label": "No messages yet", "enabled": false})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Messages", rows, "%d unread" % P.unread() if P.unread() > 0 else "")


func thread_open(who: String) -> void:
	var P = main.people
	var lines: Array = []
	for m in P.messages:
		if m.from == who:
			lines.append(m)
			m.read = true
	# Each message is its own bubble; the chat scrolls and opens at the newest.
	var rows: Array = []
	for m in lines.slice(maxi(0, lines.size() - 40)):
		rows.append({"bubble": String(m.text), "sub": "Day %d, %02d:00" % [m.day, int(m.get("hour", 12))], "label": ""})
	if lines.is_empty():
		rows.append({"bubble": "No messages yet.", "sub": "", "label": ""})
	if P.rel.has(who) and P.rel[who].partner:
		P.rel[who]["pending"] = 0
	var partner: bool = P.rel.get(who, {}).get("partner", false)
	if P.rel.has(who):
		for rep in (["Love you ❤️", "Miss you! See you soon", "Can't wait 😘"] if partner else ["👍", "Thanks! Talk soon", "Haha, nice"]):
			var r: String = rep
			rows.append({"label": "Reply: " + r, "call": func():
				P.add_close(who, 1)
				main.ui.toast("Sent")
				messages_open()})
		rows.append({"label": "Call %s" % P.name_of(who), "call": func(): call_out(who)})
	rows.append({"label": "Back", "call": messages_open})
	main.dialog.open("Chat · " + P.name_of(who), rows, "")
	main.dialog.scroll_to_end()


# ---------------------------------------------------------------- calls

var ringing := false
var _ring_t := 0.0
var _ring_start := 0
var _call: Dictionary = {}


# Somebody rings you. lines: what they say once you pick up. choices: your
# answers [{label, call}]. declined: runs if you don't pick up.
func incoming_call(who: String, line: String, choices: Array, declined := Callable()) -> void:
	var P = main.people
	if airplane:
		_held.append([who, line, choices, declined])
		return
	# Never ring over a scene: try again once it's over.
	if main.cutscene != null and main.cutscene.playing:
		get_tree().create_timer(3.0).timeout.connect(func(): incoming_call(who, line, choices, declined))
		return
	if ringing:
		if declined.is_valid():
			declined.call()
		P.message(who, "Tried to call you " + line, "notify")
		return
	ringing = true
	_call = {"who": who, "line": line, "choices": choices, "declined": declined}
	_ring_t = 0.0
	_ring_start = Time.get_ticks_msec()
	_ring_loop()
	_show_call()


# The Answer / Decline screen. Another box opening on top (e.g. "Mission
# complete") hides it; the ring loop brings it back once that box is closed.
func _show_call() -> void:
	var P = main.people
	var who: String = _call.who
	main.dialog.open("Incoming call", [
		{"label": "Answer", "color": Color("2e7d32"), "call": _answer},
		{"label": "Decline", "color": Color("c62828"), "call": _decline},
	], "%s\n%s%s" % [P.name_of(who), P.number_of(who) if P.rel.has(who) else "", "\n(on silent)" if silent else ""],
		func():
			# Closing the call screen (X / back) declines the call.
			if ringing:
				ringing = false
				var cb: Callable = _call.get("declined", Callable())
				main.people.message(_call.who, "Missed call", "notify")
				if cb.is_valid():
					cb.call())


func _ring_loop() -> void:
	if not ringing:
		return
	# Nobody picks up after ~25 s: it rings out as a missed call.
	if Time.get_ticks_msec() - _ring_start > 25000:
		ringing = false
		if main.dialog.title == "Incoming call":
			main.dialog.close()
		var cb: Callable = _call.get("declined", Callable())
		main.people.message(_call.who, "Missed call", "notify")
		if cb.is_valid():
			cb.call()
		return
	if not main.dialog.is_open and not main.cutscene.playing:
		if main.phone.open:
			main.phone.hide_phone()
		_show_call()
	elif main.dialog.title != "Incoming call":
		_ring_start += 2600       # hidden behind another box: don't ring out yet
	main.audio.ui("ring", 0.0)
	if not silent:
		Input.vibrate_handheld(400)
	get_tree().create_timer(2.6).timeout.connect(_ring_loop)


func _answer() -> void:
	ringing = false
	var who: String = _call.who
	var P = main.people
	if not (bluetooth and main.player.is_driving()):
		main.player.human.play("phone", 6.0)
	elif bluetooth:
		main.ui.toast("Hands-free via Bluetooth")
	var rows: Array = []
	for c in _call.choices:
		var cc: Dictionary = c
		rows.append({"label": cc.label, "color": cc.get("color", Color("2b3a4c")), "call": func():
			main.player.human.clear()
			cc.call.call()})
	if rows.is_empty():
		rows.append({"label": "Bye!", "call": func(): main.dialog.close()})
	main.dialog.open(P.name_of(who), rows, "\"%s\"" % _call.line)


func _decline() -> void:
	ringing = false
	main.dialog.close()
	var cb: Callable = _call.get("declined", Callable())
	main.people.message(_call.who, "Missed call", "notify")
	if cb.is_valid():
		cb.call()


func set_airplane(on: bool) -> void:
	airplane = on
	if not on and not _held.is_empty():
		main.ui.toast("%d missed call%s while in airplane mode" % [_held.size(), "" if _held.size() == 1 else "s"])
		for h in _held:
			main.people.message(h[0], "Missed call " + h[1], "notify")
			var cb: Callable = h[3]
			if cb.is_valid():
				cb.call()
		_held.clear()


# You ring somebody.
func call_out(id: String) -> void:
	var P = main.people
	if airplane:
		main.ui.toast("Airplane mode is on")
		return
	if not (bluetooth and main.player.is_driving()):
		main.player.human.play("phone", 8.0)
	main.audio.ui("ringback", -4.0)
	main.dialog.open("Calling " + P.name_of(id), [], "Calling %s..." % P.number_of(id))
	get_tree().create_timer(2.2).timeout.connect(func():
		var partner: bool = P.rel[id].partner
		var hello: String = ["Hey! Good to hear from you.", "Hi! What's up?", "Oh hi, I was just thinking about you."][randi() % 3]
		if partner:
			hello = ["Hi you ❤️ I missed your voice.", "Hey babe! What's up?", "There you are! How's your day?"][randi() % 3]
		var rows: Array = [
			{"label": "Just wanted to say hi", "call": func():
				if P._limit(id):
					P.add_close(id, 2)
				main.dialog.open(P.name_of(id), [{"label": "Bye!", "call": func(): main.dialog.close()}], "\"%s\"" % ["Aww, that's sweet. Talk soon!", "Ha, hi to you too! Take care.", "You made my day. Bye!"][randi() % 3])},
			{"label": "How are you doing?", "call": func():
				if P._limit(id):
					P.add_close(id, 1)
				main.dialog.open(P.name_of(id), [{"label": "Bye!", "call": func(): main.dialog.close()}], "\"%s\"" % ["Busy day, but good! I've been into %s lately." % P.rel[id].likes, "Tired, honestly. But better now.", "Great! Let's hang out soon, yeah?"][randi() % 3])},
		]
		if P.rel[id].close >= 20 and not P.is_following(id) and not main.interiors.inside():
			rows.append({"label": "Want to meet up?", "call": func():
				main.dialog.close()
				P.follow(id)
				main.ui.toast("%s is on the way" % P.name_of(id))})
		if is_weekend() and P.rel[id].close >= 30:
			rows.append({"label": "Plans this weekend?", "call": func(): main.weekend.offer(id)})
		rows.append({"label": "Bye", "call": func():
			main.player.human.clear()
			main.dialog.close()})
		main.audio.talk(main.player.global_position + Vector3.UP * 1.6, P.is_female(id), -6.0)
		main.dialog.open(P.name_of(id), rows, "\"%s\"" % hello))


# Friends and partners sometimes ring just to chat.
var _chat_t := 400.0


func chat_calls(delta: float) -> void:
	if main.story.active != "" or main.cutscene.playing or main.dialog.is_open or ringing or main.phone.open:
		return
	_chat_t -= delta
	if _chat_t > 0.0:
		return
	_chat_t = randf_range(500.0, 1100.0)
	var P = main.people
	var pool: Array = []
	for id in P.rel:
		if P.rel[id].known and P.rel[id].close >= 35:
			pool.append(id)
	if pool.is_empty():
		return
	var who: String = pool[randi() % pool.size()]
	var partner: bool = P.rel[who].partner
	var line: String = (["Hey! Just thinking about you. What are you up to?", "Miss you! Are you eating properly?", "I saw something funny and thought of you 😄"] if partner
		else ["Hey, long time! How's island life?", "Yo! You busy? Just calling to catch up.", "Hi! Did you hear the news? Never mind, just wanted to chat!"])[randi() % 3]
	incoming_call(who, line, [
		{"label": "Miss you too ❤️" if partner else "All good! You?", "call": func():
			P.add_close(who, 2)
			main.dialog.open(P.name_of(who), [{"label": "Bye!", "call": func(): main.dialog.close()}], "\"%s\"" % ("Aww. See you soon, okay?" if partner else "Same old, same old. Catch you later!"))},
		{"label": "Can I call you back?", "call": func():
			main.dialog.open(P.name_of(who), [{"label": "Bye", "call": func(): main.dialog.close()}], "\"Sure, no worries!\"")},
	])


# ---------------------------------------------------------------- rides (cab / bus)

var _ride: Dictionary = {}


func _ride_places() -> Array:
	var out: Array = []
	var S = main.story
	if main.nav.destination != null:
		out.append(["Your map pin", main.nav.destination])
	for h in main.life.owned_homes():
		out.append(["Home: " + main.life.home_name(h.id), h.door])
	for a in [["mall", "Wildmap Mall"], ["cafe", "Bean & Brew Café"], ["pub", "The Rusty Anchor"], ["clothes", "Threads Clothing"], ["hospital", "Hospital"],
			["tourist", "Paradise Beach"], ["marina", "Island Marina"], ["airport", "Wildmap Airport"]]:
		var p = S.anchor(a[0])
		if p != null:
			out.append([a[1], p])
	for v in main.terrain.villages:
		out.append([v.name, Vector3(v.pos.x, 0, v.pos.y)])
	return out


func rides_open() -> void:
	if not _ride.is_empty():
		main.dialog.open("Rides", [{"label": "Cancel my ride", "call": func():
			_ride.clear()
			main.dialog.close()
			main.ui.toast("Ride cancelled")}, {"label": "Close", "call": func(): main.dialog.close()}], "Your ride is on the way.")
		return
	var rows: Array = []
	var pp: Vector3 = main.player.global_position
	for pl in _ride_places():
		var dest: Vector3 = pl[1]
		var km: float = Vector2(dest.x - pp.x, dest.z - pp.z).length() / 1000.0
		if km < 0.15:
			continue
		var nm: String = pl[0]
		rows.append({"label": nm, "value": "%.1f km" % km, "call": func(): _ride_choose(nm, dest)})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Rides", rows, "Where to? A cab picks you up where you are. The bus is cheaper but slower.")


func _ride_choose(nm: String, dest: Vector3) -> void:
	var pp: Vector3 = main.player.global_position
	var km: float = Vector2(dest.x - pp.x, dest.z - pp.z).length() / 1000.0
	var cab := 6 + int(km * 3.0)
	var bus := 2 if km < 1.5 else 4
	var cab_min := int(ceil(km * 1000.0 / 14.0 / 60.0 * 60.0))       # game minutes at ~50 km/h
	var bus_min := int(cab_min * 1.7) + 10
	main.dialog.open("Rides · " + nm, [
		{"label": "Cab", "value": "%d vix" % cab, "sub": "Arrives in a minute  ·  about %d min ride" % cab_min, "enabled": main.money >= cab, "call": func(): _book("cab", nm, dest, cab, cab_min)},
		{"label": "Bus", "value": "%d vix" % bus, "sub": "Next bus soon  ·  about %d min, a few stops" % bus_min, "enabled": main.money >= bus, "call": func(): _book("bus", nm, dest, bus, bus_min)},
		{"label": "Back", "call": rides_open},
	], "%.1f km to %s" % [km, nm])


func _book(kind: String, nm: String, dest: Vector3, fare: int, minutes: int) -> void:
	main.dialog.close()
	if main.player.is_driving() or main.interiors.inside():
		main.ui.toast("Step outside first - the %s picks you up on the street" % kind)
		return
	main.money -= fare
	_ride = {"kind": kind, "name": nm, "dest": dest, "min": minutes}
	main.nav.set_destination(dest)
	main.ui.toast(("Cab booked: arriving in a moment" if kind == "cab" else "Bus booked: it stops for you shortly") + "  (%d vix)" % fare)
	get_tree().create_timer(4.0).timeout.connect(_ride_arrives)


# The cab (or bus) pulls up beside you; get in and the trip passes in a fade.
func _ride_arrives() -> void:
	if _ride.is_empty() or main.player.is_dead() or main.player.is_driving() or main.interiors.inside():
		_ride.clear()
		return
	var pp: Vector3 = main.player.global_position
	var f: Vector3 = main.cam_rig.forward_flat()
	var side := Vector3(f.z, 0, -f.x)
	var at: Vector3 = pp + side * 4.0 + Vector3.UP * 0.6
	at.y = maxf(at.y, main.terrain.ground_height(at.x, at.z) + 0.6)
	var car = main.story._make_vehicle("bus" if _ride.kind == "bus" else "taxi", at)
	car.body_color = Color("fdd835") if _ride.kind == "cab" else Color("1e88e5")
	car.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), at)
	car.freeze = true
	_ride["car"] = car
	main.audio.at("horn", at, -6.0)
	main.player.board_lift(car)
	main.ui.toast("Hop in! Off to %s" % _ride.name)
	get_tree().create_timer(2.2).timeout.connect(_ride_go)


func _ride_go() -> void:
	if _ride.is_empty():
		return
	var car = _ride.get("car")
	if not main.player.passenger:
		# You got out: the driver leaves.
		if is_instance_valid(car):
			car.queue_free()
		_ride.clear()
		main.ui.toast("Ride cancelled")
		return
	var dest: Vector3 = _ride.dest
	var minutes: int = _ride.min
	var nm: String = _ride.name
	var kind: String = _ride.kind
	main.interiors.fade(func():
		if main.player.passenger:
			main.player.leave_lift()
		if is_instance_valid(car):
			car.queue_free()
		# Drop-off on the nearest road to the destination.
		var n: int = main.nav.nearest_node(dest)
		var drop: Vector3 = main.nav.nodes[n] if Vector2(main.nav.nodes[n].x - dest.x, main.nav.nodes[n].z - dest.z).length() < 120.0 else dest
		main.teleport(drop)
		main.sky.set_hour(fmod(main.sky.hour + minutes / 60.0, 24.0))
		main.nav.clear_destination()
		_ride.clear()
		main.ui.toast(("\"Here you are!\" " if kind == "cab" else "Your stop! ") + nm), 1.4)
