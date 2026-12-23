# Weekend plans: on Saturdays and Sundays friends (or your partner) suggest
# something to do together - beach volleyball, football in the park, a
# picnic, karaoke, a board-game night, a hike, a boat trip. Saying no is fine.
# You can also ask on the phone ("Plans this weekend?").
extends Node

var main
var _asked_day := -1
var _t := 60.0

# id, title, where (story anchor), scene, couple-only, invite text, memory, cost
const PLANS := [
	["volleyball", "Beach volleyball", "tourist", "wk_volleyball", false, "Beach volleyball at Paradise Beach today? We need a fourth!", "Beach volleyball at Paradise Beach", 0],
	["football", "Football in the park", "park", "wk_football", false, "Kickabout in the park this afternoon? Bring your legs.", "Football in the park", 0],
	["karaoke", "Karaoke night", "pub", "wk_karaoke", false, "Karaoke at the pub tonight. You're singing. No excuses 🎤", "Karaoke night at the pub", 20],
	["games", "Board game night", "home", "wk_games", false, "Board game night at yours? I'll bring snacks 🎲", "Board game night", 0],
	["hike", "Weekend hike", "p:radio:front", "wk_hike", false, "Hike up Radio Tower Hill? The view is amazing on a clear day.", "Hiked Radio Tower Hill with friends", 0],
	["boat", "Boat trip", "marina", "wk_boat", false, "Boat trip from the marina? Someone saw dolphins yesterday!", "Boat trip with friends", 30],
	["picnic", "Picnic for two", "park", "wk_picnic", true, "Picnic in the park, just us two? I'll pack the food ❤️", "Picnic in the park", 0],
]


func reset() -> void:
	_asked_day = -1


func to_save() -> Dictionary:
	return {"asked": _asked_day}


func from_save(d) -> void:
	reset()
	if d is Dictionary:
		_asked_day = int(d.get("asked", -1))


func _process(delta: float) -> void:
	if main == null or main.in_menu or main.papps == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 30.0
	var S = main.story
	if not main.papps.is_weekend() or _asked_day == main.game_day:
		return
	var h: float = main.sky.hour
	if h < 9.0 or h > 16.0 or S.active != "" or main.cutscene.playing or main.dialog.is_open or main.papps.ringing or main.phone.open:
		return
	var who := _pick_host()
	if who == "":
		return
	_asked_day = main.game_day
	var plan: Array = _pick_plan(who)
	var P = main.people
	P.message(who, plan[5], "notify")
	main.dialog.open("Weekend plans · " + P.name_of(who), [
		{"label": "I'm in!", "color": Color("2e7d32"), "call": func(): accept(who, plan)},
		{"label": "Maybe next weekend", "call": func():
			main.dialog.close()
			P.message(who, "No problem, next time! 🙂", "notify")
			P.rel[who]["pending"] = maxi(0, int(P.rel[who].get("pending", 0)) - 2)},
	], "\"%s\"" % plan[5])


func _pick_host() -> String:
	var P = main.people
	var pool: Array = []
	for id in P.rel:
		if P.rel[id].known and P.rel[id].close >= 25:
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]


func _pick_plan(who: String, only := "") -> Array:
	var partner: bool = main.people.rel[who].partner
	var opts: Array = []
	for p in PLANS:
		if only != "" and p[0] != only:
			continue
		if p[4] and not partner:
			continue
		if p[2] == "home" and main.life.owned_homes().is_empty():
			continue
		opts.append(p)
	return opts[randi() % opts.size()]


# Friends who come along: the host plus up to two more you know well.
func _friends(host: String) -> Array:
	var P = main.people
	var out: Array = [host]
	var pool: Array = []
	for id in P.rel:
		if id != host and P.rel[id].known and P.rel[id].close >= 15:
			pool.append(id)
	pool.shuffle()
	for id in pool:
		if out.size() >= 3:
			break
		out.append(id)
	return out


# From a phone call: pick what to do together.
func offer(who: String) -> void:
	var P = main.people
	var rows: Array = []
	for p in PLANS:
		if p[4] and not P.rel[who].partner:
			continue
		if p[2] == "home" and main.life.owned_homes().is_empty():
			continue
		var pp: Array = p
		rows.append({"label": pp[1], "sub": ("%d vix" % pp[7]) if pp[7] > 0 else "Free", "call": func(): accept(who, pp)})
	rows.append({"label": "Never mind", "call": func(): main.dialog.close()})
	main.dialog.open(P.name_of(who), rows, "\"Ooh, yes! What do you fancy?\"")


func accept(who: String, plan: Array) -> void:
	main.dialog.close()
	var S = main.story
	if S.active != "":
		main.ui.toast("Finish or give up your current mission first")
		return
	var P = main.people
	var friends: Array = [who] if plan[4] else _friends(who)
	var names: Array = friends.map(func(f): return P.name_of(f))
	var steps: Array = []
	steps.append(["goto", plan[2], "%s: meet %s" % [plan[1], " & ".join(names)]])
	if plan[7] > 0:
		steps.append(["money", -int(plan[7])])
	steps.append(["scene", plan[3], who, [], {"friends": friends}])
	for f in friends:
		steps.append(["close", f, 5 if f == who else 3])
	steps.append(["memory", "%s with %s" % [plan[6], " & ".join(names)]])
	var m := {"id": "wk_%s_%d" % [plan[0], randi() % 100000], "title": plan[1], "giver": who, "msg": plan[5],
		"steps": steps, "kind": "date", "reward": {}, "repeat": false}
	S.missions[m.id] = m
	main.papps.add_plan(main.game_day, main.sky.hour, plan[1] + " with " + ", ".join(names), who)
	main.papps.fitness = minf(100.0, main.papps.fitness + (2.0 if plan[0] in ["volleyball", "football", "hike"] else 0.0))
	S.start(m.id)
