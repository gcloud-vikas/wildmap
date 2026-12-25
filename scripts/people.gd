# The people of Wildmap: story characters, friends, relatives and people you
# can date. Tracks who you know (Contacts), how close you are, partners,
# living together, birthdays, gifts and memories; puts people in the world at
# their hangouts; lets them follow you (on foot, in cars, indoors); and does
# the moments: chat, hug, hold hands, slow dance, kiss, selfies, dates.
# On screen romance stays at hugs, holding hands, dancing and kissing.
extends Node

const Humanoid = preload("res://scripts/humanoid.gd")
const Words = preload("res://scripts/words.gd")

# id: [name, female, role, hangout anchor, look seed, dateable]
const CAST := {
	"sam": ["Sam", true, "Cousin", "cafe", 1, false],
	"marco": ["Marco", false, "Garage owner", "garage", 2, false],
	"dex": ["Dex", false, "Street racer", "gang1", 3, false],
	"asha": ["Detective Asha", true, "Police detective", "police", 4, false],
	"viper": ["Viper", false, "Red Cobras boss", "gang0", 5, false],
	"kara": ["Kara", true, "Blue Wolves boss", "gang1", 6, false],
	"rattler": ["Rattler", false, "Coyote bandit", "v:Dune Rock", 7, false],
	"lin": ["Dr Lin", true, "Nova scientist", "p:lab", 8, false],
	"varga": ["Minister Varga", false, "Government official", "p:palace", 9, false],
	"raj": ["Captain Raj", false, "Pilot", "p:base", 10, false],
	"tom": ["Old Tom", false, "Hermit", "p:hermit", 11, false],
	"maya": ["Maya", true, "Island Challenge host", "park", 12, false],
	"zane": ["Zane", false, "Rival athlete", "park", 13, false],
	"rohan": ["Rohan", false, "Best friend", "pub", 14, false],
	"priya": ["Priya", true, "Friend", "mall", 15, false],
	"kabir": ["Kabir", false, "Friend", "pub", 16, false],
	"tara": ["Tara", true, "Friend", "beach", 17, false],
	"dev": ["Uncle Dev", false, "Uncle, fisherman", "v:Harbor Point", 18, false],
	"meera": ["Grandma Meera", true, "Grandma", "v:Millbrook", 19, false],
	"anya": ["Anya", true, "Little sister", "home", 20, false],
	"riya": ["Riya", true, "", "cafe", 21, true],
	"zoe": ["Zoe", true, "", "beach:Sunny Bay", 22, true],
	"nisha": ["Nisha", true, "", "mall", 23, true],
	"elena": ["Elena", true, "", "park", 24, true],
	"aarav": ["Aarav", false, "", "pub", 25, true],
	"leo": ["Leo", false, "", "beach:Lighthouse Point", 26, true],
	"daniel": ["Daniel", false, "", "clothes", 27, true],
	"vikram": ["Vikram", false, "", "v:Millbrook", 28, true],
	"meena": ["Meena", true, "Rohan's wife", "v:Lighthouse Point", 35, false],
	"sofia": ["Sofia", true, "Model", "tourist", 29, true],
	"jade": ["Jade", true, "DJ", "v:Sunny Bay", 30, true],
	"luna": ["Luna", true, "Fitness coach", "v:Oakfield", 31, true],
	"kai": ["Kai", false, "Lifeguard", "marina", 32, true],
	"marcus": ["Marcus", false, "Club owner", "v:Port Marlin", 33, true],
	"adrian": ["Adrian", false, "Fashion designer", "v:Harbor Point", 34, true],
}
const LIKES := ["the beach", "coffee", "movies", "the mountains", "dancing", "cars", "the stars", "food", "shopping", "nature"]
const GIFTS := [["flowers", "Flowers", 20], ["chocolates", "Chocolates", 15], ["teddy", "Teddy bear", 35], ["perfume", "Perfume", 60], ["jewellery", "Jewellery", 150]]

var main
var rel := {}               # id -> {known, close, partner, living, talks_day, talks, birthday, likes, gift_like}
var gifts := {}             # gift id -> count you carry
var memories: Array = []    # [{day, text}]
var messages: Array = []    # [{from, text, day, hour, read}]
var _home_guest := ""
var _home_guests: Array = []
var _busy_until := {}        # id -> msec: doing a moment with you, don't follow        # partner shown inside your home
var followers: Array = []   # ids following you
var _nodes := {}            # id -> Humanoid in the world
var _t := 0.0
var _last_day := -1
var _rng := RandomNumberGenerator.new()


func setup() -> void:
	_rng.seed = 4242
	for id in CAST:
		rel[id] = _new_rel(id)


func _new_rel(id: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = id.hash()
	return {"known": false, "close": 0, "partner": false, "living": false, "talks_day": -1, "talks": 0,
		"birthday": 1 + r.randi() % 60, "likes": LIKES[r.randi() % LIKES.size()], "gift_like": GIFTS[r.randi() % GIFTS.size()][0],
		"dates": 0}


func reset() -> void:
	for id in _nodes.keys():
		_despawn(id)
	followers.clear()
	dog = false
	if _dog_node != null and is_instance_valid(_dog_node):
		_dog_node.queue_free()
	gifts.clear()
	memories.clear()
	messages.clear()
	for id in CAST:
		rel[id] = _new_rel(id)


func to_save() -> Dictionary:
	return {"rel": rel, "gifts": gifts, "memories": memories, "messages": messages.slice(maxi(0, messages.size() - 80)), "followers": followers, "dog": dog}


func from_save(d) -> void:
	reset()
	if not (d is Dictionary):
		return
	var r = d.get("rel", {})
	for id in r:
		if rel.has(id) and r[id] is Dictionary:
			rel[id].merge(r[id], true)
	var g = d.get("gifts", {})
	if g is Dictionary:
		gifts = g.duplicate()
	var m = d.get("memories", [])
	if m is Array:
		memories = m.duplicate(true)
	var ms = d.get("messages", [])
	if ms is Array:
		messages = ms.duplicate(true)
	dog = bool(d.get("dog", false))
	var f = d.get("followers", [])
	if f is Array:
		for id in f:
			if rel.has(id):
				followers.append(String(id))


# ---------------------------------------------------------------- basics

# Which person a dialog title names ("" if none).
func id_for_name(n: String) -> String:
	for id in CAST:
		if CAST[id][0] == n:
			return id
	return ""


func name_of(id: String) -> String:
	return CAST[id][0] if CAST.has(id) else id.capitalize()


func is_female(id: String) -> bool:
	return CAST[id][1] if CAST.has(id) else false


func day() -> int:
	return int(main.play_time / 1440.0) + 1 if main.get("game_day") == null else main.game_day


func know(id: String, quiet := false) -> void:
	if not rel.has(id) or rel[id].known:
		return
	rel[id].known = true
	rel[id].close = maxi(rel[id].close, 5)
	if not quiet:
		main.ui.toast("%s added to your Contacts" % name_of(id))


func add_close(id: String, n: int) -> void:
	if not rel.has(id):
		return
	var before: int = rel[id].close
	rel[id].close = clampi(before + n, 0, 100)
	# Any time together (a chat, a reply, a date, a gift) counts as keeping in touch.
	if n > 0:
		rel[id]["last_contact"] = main.game_day
		rel[id]["pending"] = 0
		rel[id]["ignored"] = 0
		rel[id]["warned"] = 0
	if n > 0 and before < 40 and rel[id].close >= 40:
		remember("You and %s became close friends" % name_of(id))


func remember(text: String) -> void:
	memories.append({"day": main.game_day, "text": text})
	if memories.size() > 200:
		memories.pop_front()


func message(from: String, text: String, sound := "notify") -> void:
	var t := Words.fill(text, main.profile.player_name, main.avatar.is_female(), is_female(from))
	messages.append({"from": from, "text": t, "day": main.game_day, "hour": int(main.sky.hour), "read": false})
	if rel.has(from) and rel[from].partner:
		rel[from]["pending"] = int(rel[from].get("pending", 0)) + 1
	if messages.size() > 120:
		messages.pop_front()
	main.ui.toast(("%s is calling..." if sound == "ring" else "Message from %s") % name_of(from))
	if main.audio != null:
		main.audio.ui(sound, -2.0)


func unread() -> int:
	var n := 0
	for m in messages:
		if not m.read:
			n += 1
	return n


func partner_id() -> String:
	for id in rel:
		if rel[id].partner:
			return id
	return ""


# Everyone you're seeing (you can have up to three).
func partners() -> Array:
	var out: Array = []
	for id in rel:
		if rel[id].partner:
			out.append(id)
	return out


# Partners living in one of your homes ("" home id = your first home).
func home_partners(home_id: String) -> Array:
	var hs: Array = main.life.owned_homes()
	var first: String = hs[0].id if not hs.is_empty() else ""
	var out: Array = []
	for id in partners():
		if rel[id].living:
			var hid: String = rel[id].get("home", "")
			if hid == home_id or (hid == "" and home_id == first):
				out.append(id)
	return out


# A short scene ("video") with someone. extra: more cast entries.
func scene(kind: String, id: String, lines: Array, done: Callable = Callable(), extra: Array = [], vars := {}) -> void:
	if main.diag != null:
		main.diag.log_event("scene " + kind)
	if kind == "parents_cafe":
		kind = "parents"
		extra = parents_of(id)
	var you := {"look": main.avatar.current_look(), "female": main.avatar.is_female(), "name": main.profile.player_name, "id": "", "vo": "player"}
	var cast: Array = [you]
	var spec: Dictionary = preload("res://scripts/scenes_data.gd").SCENES.get(kind, {})
	if spec.has("cast") and not spec.has("bespoke"):
		# Library scene: cast tokens -> people.
		cast = []
		var r := RandomNumberGenerator.new()
		r.seed = hash(kind) + Time.get_ticks_msec()
		for tok in spec.cast:
			match tok:
				"you":
					cast.append(you)
				"partner":
					if vars.has("pp"):
						# A real player (Play together) as your partner in the scene.
						var ppc: Dictionary = vars.pp.duplicate()
						ppc["vo"] = "partner"
						cast.append(ppc)
						continue
					var pid: String = id if id != "" else partner_id()
					if pid == "":
						pid = "riya"
					cast.append({"look": look_of(pid), "female": is_female(pid), "name": name_of(pid), "id": pid, "vo": "partner"})
				"f1", "f2", "f3":
					# Friends picked for this outing (weekend plans), or a stranger.
					var fl: Array = vars.get("friends", [])
					var fi: int = int(tok.substr(1)) - 1
					if fi < fl.size() and rel.has(fl[fi]):
						var fid: String = fl[fi]
						cast.append({"look": look_of(fid), "female": is_female(fid), "name": name_of(fid), "id": fid, "vo": "fr" + tok.substr(1)})
						vars[tok] = name_of(fid)
					else:
						var lk2: Dictionary = main.npcs._look("civ", -1, Vector3.ZERO)
						var nm2: String = (["Mia", "Ravi", "Jo"] if lk2.get("female", false) else ["Alex", "Ravi", "Tom"])[fi % 3]
						cast.append({"look": lk2, "female": bool(lk2.get("female", false)), "name": nm2, "id": "", "vo": "fr" + tok.substr(1)})
						vars[tok] = nm2
				"doc":
					# The hospital's doctor: white coat, glasses.
					var dl: Dictionary = main.npcs._look("civ", -1, Vector3.ZERO)
					dl.merge({"female": true, "top": 1, "shirt": Color("fafafa"), "pants": Color("546e7a"), "glasses": 2, "hair_style": 3, "pregnant": false}, true)
					cast.append({"look": dl, "female": true, "name": "Dr Kapoor", "id": "", "vo": "doc"})
				"nurse":
					var nl: Dictionary = main.npcs._look("civ", -1, Vector3.ZERO)
					nl.merge({"female": true, "top": 0, "shirt": Color("4db6ac"), "pants": Color("4db6ac"), "hair_style": 4, "pregnant": false}, true)
					cast.append({"look": nl, "female": true, "name": "Nurse Joy", "id": "", "vo": "nurse"})
				"x", "xf", "xm", "kid":
					var lk: Dictionary = main.npcs._look("civ", -1, Vector3.ZERO)
					if tok == "xf":
						lk["female"] = true
					elif tok == "xm":
						lk["female"] = false
					if tok == "kid":
						lk["kid"] = true        # the child's body on Medium+
					cast.append({"look": lk, "female": bool(lk.get("female", false)), "name": "", "id": "", "kid": tok == "kid", "vo": "kid" if tok == "kid" else "crowd"})
				_:
					cast.append({"look": look_of(tok), "female": is_female(tok), "name": name_of(tok), "id": tok})
		if lines.is_empty():
			for ln in spec.get("lines", []):
				var t: String = ln[1]
				t = t.replace("{name}", main.profile.player_name)
				for k in vars:
					t = t.replace("{%s}" % k, str(vars[k]))
				lines.append([ln[0], t, ln[1]])     # (the line as written: the key of its recording)
	else:
		if id != "":
			cast.append({"look": look_of(id), "female": is_female(id), "name": name_of(id), "id": id})
		cast.append_array(extra)
		# A hand-built scene's partner speaks in the partner's acted voice.
		var toks: Array = spec.get("cast", [])
		for i in mini(toks.size(), cast.size()):
			if toks[i] == "partner" and not cast[i].has("vo"):
				cast[i] = cast[i].duplicate()
				cast[i]["vo"] = "partner"
		if lines.is_empty() and spec.has("lines"):
			lines = spec.lines.duplicate()
	main.cutscene.play(kind, cast, lines, done)


# What someone wears to bed: pyjamas, a nightgown, a sleep tank and shorts or
# a big tee (always the same choice for the same person).
func sleep_look(look: Dictionary, id := "") -> Dictionary:
	var l := look.duplicate(true)
	var female: bool = l.get("female", false)
	# Mostly light summer sets (it's a tropical island), pyjamas now and then.
	var opts: Array = [35, 36, 33, 34, 35, 36, 31, 32] if female else [37, 33, 37, 34, 31]
	var h: int = absi(hash(id if id != "" else "you"))
	l["top"] = opts[h % opts.size()]
	var cols: Array = [Color("f8bbd0"), Color("b3e5fc"), Color("c5e1a5"), Color("fff9c4"), Color("d1c4e9"), Color("90a4ae"), Color("ffccbc"), Color("80cbc4")] if female else [Color("90a4ae"), Color("1a237e"), Color("546e7a"), Color("8d6e63"), Color("37474f"), Color("b3e5fc")]
	l["shirt"] = cols[int(h / 7) % cols.size()]
	l["pattern"] = 0
	l["shoe"] = 5
	l["hat"] = 0
	l["glasses"] = 0
	var acc: Dictionary = (l.get("acc", {}) as Dictionary).duplicate()
	acc["backpack"] = false
	acc["scarf"] = false
	acc["gloves"] = false
	l["acc"] = acc
	return l


func SD_has(kind: String) -> bool:
	return preload("res://scripts/scenes_data.gd").SCENES.has(kind)


# Two older relatives of a partner, for "meet the parents".
func parents_of(id: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + "parents")
	var out: Array = []
	for f in [true, false]:
		var lk: Dictionary = main.npcs._look("civ", -1, Vector3.ZERO)
		lk["female"] = f
		lk["hair"] = Color("8a8a8a")
		lk["top"] = 5 if f else 1
		if not f:
			lk["facial"] = 2
		out.append({"look": lk, "female": f, "name": ("%s's mum" if f else "%s's dad") % name_of(id), "id": ""})
	return out


func number_of(id: String) -> String:
	return main.profile.local_number(id)


# ---------------------------------------------------------------- looks

func look_of(id: String) -> Dictionary:
	var c: Array = CAST.get(id, ["", false, "", "", 0, false])
	var r := RandomNumberGenerator.new()
	r.seed = int(c[4]) * 7919 + 13
	var f: bool = c[1]
	var skins := [Color("f6d7bd"), Color("f1c7a5"), Color("d9a77e"), Color("b07a52"), Color("8a5a3b"), Color("5e3b26")]
	var hairs := [Color("1a120b"), Color("3b2414"), Color("6b4a2b"), Color("b8915a"), Color("a33a2a"), Color("777777")]
	var l := {
		"female": f, "skin": skins[r.randi() % skins.size()], "hair": hairs[r.randi() % hairs.size()],
		"hair_style": [1, 3, 4, 7, 5][r.randi() % 5] if f else [0, 2, 5, 6][r.randi() % 4],
		"shirt": Color.from_hsv(r.randf(), 0.55, 0.8), "pants": [Color("2c3240"), Color("1f3a5f"), Color("6d5a46"), Color("3d3d3d")][r.randi() % 4],
		"top": [0, 1, 2, 3, 6, 7][r.randi() % 6] if f else [0, 1, 2, 3, 5][r.randi() % 5],
		"bottom": [0, 2, 0][r.randi() % 3] if f else 0, "facial": 0 if f else [0, 1, 2, 4][r.randi() % 4],
		"shoe": [0, 3, 2][r.randi() % 3] if f else 0,
		"acc": {"earrings": f and r.randf() < 0.7, "watch": r.randf() < 0.5, "necklace": f and r.randf() < 0.4},
	}
	# The eight you can date: each one designed, not random.
	var design := {
		"riya": {"skin": Color("f1c7a5"), "hair": Color("1a120b"), "hair_style": 1, "top": 7, "shirt": Color("1a1a1a"), "bottom": 0, "pants": Color("1a1a1a"), "shoe": 3, "lips": Color("c2185b"), "acc": {"earrings": true, "necklace": true, "watch": false}},
		"zoe": {"skin": Color("f6d7bd"), "hair": Color("d8b25a"), "hair_style": 3, "top": 6, "shirt": Color("00acc1"), "bottom": 1, "pants": Color("f5f5f5"), "shoe": 2, "glasses": 1, "lips": Color("e57373"), "acc": {"earrings": false, "necklace": false, "watch": true}},
		"nisha": {"skin": Color("b07a52"), "hair": Color("1a120b"), "hair_style": 4, "top": 5, "shirt": Color("d81b60"), "bottom": 0, "pants": Color("f8f1e5"), "shoe": 2, "lips": Color("c62828"), "acc": {"earrings": true, "necklace": true, "watch": false}},
		"elena": {"skin": Color("e8b896"), "hair": Color("a33a2a"), "hair_style": 5, "top": 3, "shirt": Color("6a1b9a"), "bottom": 2, "pants": Color("263238"), "shoe": 1, "glasses": 2, "lips": Color("b0414a"), "acc": {"earrings": true, "necklace": false, "watch": false}},
		"aarav": {"skin": Color("d9a77e"), "hair": Color("1a120b"), "hair_style": 0, "top": 1, "shirt": Color("1e88e5"), "bottom": 0, "pants": Color("37474f"), "shoe": 0, "facial": 1, "acc": {"watch": true}},
		"leo": {"skin": Color("f1c7a5"), "hair": Color("c9a45c"), "hair_style": 1, "top": 0, "shirt": Color("ff7043"), "bottom": 1, "pants": Color("0277bd"), "shoe": 2, "facial": 0, "acc": {"necklace": true}},
		"daniel": {"skin": Color("8a5a3b"), "hair": Color("1a120b"), "hair_style": 5, "top": 2, "shirt": Color("546e7a"), "bottom": 0, "pants": Color("1f3a5f"), "shoe": 0, "facial": 3, "acc": {}},
		"vikram": {"skin": Color("b07a52"), "hair": Color("1a120b"), "hair_style": 2, "top": 4, "shirt": Color("212121"), "bottom": 0, "pants": Color("212121"), "shoe": 4, "facial": 4, "acc": {"watch": true}},
		"sofia": {"skin": Color("d9a77e"), "hair": Color("3b2414"), "hair_style": 8, "top": 19, "shirt": Color("e91e63"), "shoe": 3, "shoes": Color("212121"), "glasses": 1, "lips": Color("c62828"), "acc": {"earrings": true, "necklace": true, "watch": false}},
		"jade": {"skin": Color("f6d7bd"), "hair": Color("a33a2a"), "hair_style": 8, "top": 23, "shirt": Color("1b1b1b"), "bottom": 11, "pants": Color("1b1b1b"), "shoe": 1, "shoes": Color("141414"), "lips": Color("6d2c3a"), "acc": {"earrings": true, "tattoo": true}},
		"luna": {"skin": Color("8a5a3b"), "hair": Color("1a120b"), "hair_style": 3, "top": 14, "shirt": Color("26c6da"), "bottom": 3, "pants": Color("263238"), "shoe": 0, "shoes": Color("f2f2f2"), "lips": Color("e57373"), "acc": {"watch": true, "earrings": true}},
		"kai": {"skin": Color("b07a52"), "hair": Color("1a120b"), "hair_style": 5, "top": 9, "bottom": 5, "pants": Color("e53935"), "shoe": 2, "shoes": Color("1a1a1a"), "glasses": 1, "toned": true, "acc": {"necklace": true}},
		"marcus": {"skin": Color("5e3b26"), "hair": Color("1a120b"), "hair_style": 9, "top": 26, "shirt": Color("111111"), "pants": Color("111111"), "shoe": 4, "facial": 1, "toned": true, "acc": {"watch": true, "necklace": true}},
		"adrian": {"skin": Color("f1c7a5"), "hair": Color("6b4a2b"), "hair_style": 9, "top": 27, "shirt": Color("37474f"), "pants": Color("c9b48a"), "shoe": 4, "facial": 1, "toned": true, "acc": {"watch": true}},
	}
	if design.has(id):
		for k in design[id]:
			l[k] = design[id][k]
	if id == "meena":
		l.merge({"skin": Color("b07a52"), "hair": Color("1a120b"), "hair_style": 1, "top": 5, "shirt": Color("ffb300"), "pants": Color("f8f1e5"), "shoe": 2, "acc": {"earrings": true, "necklace": true}}, true)
		var F: Dictionary = main.story.flags if main != null and main.story != null else {}
		if F.get("meena_pregnant", false) and not F.get("baby_born", false):
			# The bump grows through the story: 0 early on, then small, showing, big.
			var st := 3 if F.get("meena_bump3", false) else (2 if F.get("meena_bump2", false) else (1 if F.get("meena_bump1", false) else 0))
			if st > 0:
				l["pregnant"] = st
			l["top"] = 7
			l["shirt"] = Color("f48fb1")
	match id:
		"meera":
			l.hair = Color("cfcfcf")
			l.hair_style = 4
			l.top = 8
			l.shirt = Color("7b1fa2")
		"dev":
			l.hair = Color("777777")
			l.facial = 5
			l.hat = 1
			l.hat_color = Color("1565c0")
		"asha":
			l.top = 3
			l.shirt = Color("37474f")
			l.hair_style = 3
		"marco":
			l.top = 0
			l.shirt = Color("455a64")
			l.facial = 4
		"varga":
			l.top = 4
			l.shirt = Color("212121")
			l.pants = Color("212121")
			l.shoe = 4
		"lin":
			l.top = 1
			l.shirt = Color("eceff1")
			l.glasses = 2
		"anya":
			l.width = 0.85
			l.hair_style = 3
		"viper":
			l.shirt = Color("b3202a")
			l.top = 3
		"kara":
			l.shirt = Color("2747b8")
			l.top = 3
		"tom":
			l.hair = Color("bdbdbd")
			l.facial = 5
			l.top = 3
			l.shirt = Color("5d4037")
	return l


# ---------------------------------------------------------------- the world

# Where someone hangs out (Vector3) or null if the place doesn't exist.
# Where someone is right now: "home" (partners who live with you), their
# "hangout" spot, or "out" (at work, shopping, wherever: not on the map).
# Worked out per 3-hour block, so it changes through the day but stays put
# while you look around. Only ever one place at a time.
func whereabouts(id: String) -> String:
	var h: float = main.sky.hour
	var block: int = int(h / 3.0)
	var r: float = float(absi(hash("%s:%d:%d" % [id, main.game_day, block])) % 1000) / 1000.0
	var lives: bool = rel.has(id) and rel[id].get("living", false)
	if lives:
		if h >= 22.5 or h < 6.0:
			return "home"
		if h < 9.0:
			return "home" if r < 0.8 else "out"
		if h < 17.0:
			return "hangout" if r < 0.4 else ("out" if r < 0.7 else "home")
		return "home" if r < 0.6 else ("hangout" if r < 0.85 else "out")
	if h < 8.0 or h >= 22.0:
		return "out"
	return "hangout" if r < 0.75 else "out"


# What a partner is up to at home (never the same as someone else there).
var force_acts: Array = []   # tests/screenshots only


func home_activity(id: String, taken: Array = []) -> String:
	if not force_acts.is_empty():
		return force_acts.pop_front()
	var h: float = main.sky.hour
	var opts: Array
	if h >= 22.5 or h < 6.0:
		return "sleep"
	elif h < 10.0:
		opts = ["cook", "eat", "shower", "changing", "workout", "phone"]
	elif h < 17.0:
		opts = ["tv", "laptop", "desk", "read", "workout", "nap", "bath", "phone", "cook"]
	else:
		opts = ["cook", "eat", "tv", "bath", "shower", "laptop", "read", "phone"]
	var r: int = absi(hash("%s:%d:%d:act" % [id, main.game_day, int(h / 2.0)]))
	for k in opts.size():
		var a: String = opts[(r + k) % opts.size()]
		# One on the bed at a time in the daytime.
		if a in ["read", "nap"] and ("read" in taken or "nap" in taken):
			continue
		if not (a in taken):
			return a
	return opts[r % opts.size()]


func hangout(id: String):
	var a: String = CAST[id][3]
	if a == "home":
		return null
	var p = main.story.anchor(a) if main.story != null else null
	if p == null:
		return null
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s:%d" % [id, main.game_day])
	var ang := r.randf() * TAU
	var q: Vector3 = (p as Vector3) + Vector3(cos(ang), 0, sin(ang)) * r.randf_range(9.0, 15.0)
	# Never on a street or road (and in the city, close by on the pavement):
	# try other spots, else right at the place.
	var hc: float = main.world.city_half()
	var in_city: bool = absf(p.x) < hc + 20.0 and absf(p.z) < hc + 20.0
	for k in 10:
		var bad: bool = main.world.on_street(q.x, q.z) if in_city else main.terrain.on_road(q.x, q.z)
		if not bad:
			break
		ang = r.randf() * TAU
		q = (p as Vector3) + Vector3(cos(ang), 0, sin(ang)) * (r.randf_range(1.5, 4.0) if in_city else r.randf_range(9.0, 15.0))
		if k == 9:
			q = p
	# Never stand in the sea: step back toward the spot until it's dry.
	for i in 6:
		if not main.terrain.is_water(q.x, q.z):
			break
		q = q.lerp(p, 0.4)
	return q


func _spawn(id: String, pos: Vector3, look := {}) -> Node3D:
	var hm = Humanoid.new()
	main.add_child(hm)
	hm.build(look if not look.is_empty() else look_of(id))
	hm.global_position = _ground(pos)
	hm.set_meta("person", id)
	_nodes[id] = hm
	return hm


func _despawn(id: String) -> void:
	if _nodes.has(id):
		if is_instance_valid(_nodes[id]):
			_nodes[id].queue_free()
		_nodes.erase(id)


func node_of(id: String):
	return _nodes.get(id, null)


func _ground(p: Vector3) -> Vector3:
	var space = main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 30.0)
	q.collision_mask = 1
	q.exclude = [main.player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit:
		return hit.position
	if main.interiors.inside():
		return Vector3(p.x, main.interiors.ORIGIN.y, p.z)
	return Vector3(p.x, main.terrain.ground_height(p.x, p.z), p.z)


func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null:
		return
	_update_followers(delta)
	_update_dog(delta)
	for id in _nodes:
		var hm = _nodes[id]
		if is_instance_valid(hm):
			hm.animate(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	_update_hangouts()
	if main.game_day != _last_day:
		_last_day = main.game_day
		_new_day()
	_hourly()


# People appear at their hangouts in the daytime when you're near.
func _update_hangouts() -> void:
	var pp: Vector3 = main.player.global_position
	var awake: bool = main.sky.hour > 8.0 and main.sky.hour < 22.0
	for id in CAST:
		if id in followers or id == _home_guest or id in _home_guests:
			continue
		if main.story != null and main.story.busy_with(id):
			continue
		var h = hangout(id) if awake and whereabouts(id) == "hangout" else null
		var near: bool = h != null and Vector2(h.x - pp.x, h.z - pp.z).length() < 70.0 and not main.interiors.inside()
		# Strangers you could meet only appear once the story has introduced the place.
		if near and not rel[id].known and not CAST[id][5]:
			near = false
		if near and not _nodes.has(id):
			var hm := _spawn(id, h)
			hm.rotation.y = randf() * TAU
			# Doing something while they hang out.
			var dr: int = absi(hash("%s:%d:pose" % [id, main.game_day]))
			match dr % 5:
				1:
					hm.hold("phone")
				2:
					# Sit on the grass only out of town (never on a street,
					# a pavement or a road).
					var hc2: float = main.world.city_half()
					if (absf(h.x) > hc2 + 20.0 or absf(h.z) > hc2 + 20.0) and not main.terrain.on_road(h.x, h.z) and not main.terrain.is_water(h.x, h.z):
						hm.mode = "sit_ground"
					else:
						hm.hold("phone")
				3:
					hm.hold("eat")
				4:
					hm.hold("photo")
		elif not near and _nodes.has(id):
			_despawn(id)


# The nearest person you can talk to.
func nearest(r := 2.6) -> String:
	var pp: Vector3 = main.player.global_position
	var best := ""
	var bd := r
	for id in _nodes:
		var hm = _nodes[id]
		if is_instance_valid(hm):
			var d: float = hm.global_position.distance_to(pp)
			if d < bd:
				bd = d
				best = id
	return best


func context_label() -> String:
	var id := nearest()
	if id == "":
		return ""
	if not rel[id].known:
		return "SAY HI"
	return "TALK"


func activate() -> bool:
	var id := nearest()
	if id == "":
		return false
	var hm = _nodes[id]
	hm.look_at(Vector3(main.player.global_position.x, hm.global_position.y, main.player.global_position.z), Vector3.UP)
	hm.rotate_y(PI)
	if not rel[id].known:
		_meet(id)
	else:
		talk_menu(id)
	return true


func _meet(id: String) -> void:
	know(id, true)
	add_close(id, 5)
	var lines := ["Hi! I'm %s." % name_of(id), "Oh, hey there. %s." % name_of(id), "Hello! Haven't seen you around. I'm %s." % name_of(id)]
	main.dialog.open(name_of(id), [
		{"label": "Nice to meet you, I'm %s" % main.profile.player_name, "call": func():
			add_close(id, 3)
			main.dialog.close()
			main.ui.toast("%s added to your Contacts (%s)" % [name_of(id), number_of(id)])
			remember("Met %s" % name_of(id))},
	], lines[randi() % lines.size()] + "\nThey like %s." % rel[id].likes)


# ---------------------------------------------------------------- talking

func _hearts(id: String) -> String:
	var c: int = rel[id].close
	return "♥".repeat(int(c / 20)) + "♡".repeat(5 - int(c / 20))


func talk_menu(id: String) -> void:
	var r: Dictionary = rel[id]
	var who = _nodes.get(id, null)
	if main.audio != null and who != null and is_instance_valid(who):
		main.audio.talk(who.global_position + Vector3.UP * 1.6, is_female(id), -2.0)
	var rows: Array = []
	var dateable: bool = CAST[id][5] and main.avatar.can_date(is_female(id))
	if main.story != null:
		for m in main.story.offers_from(id):
			var mid: String = m.id
			rows.append({"label": "★ " + m.title, "sub": "Mission", "color": Color("6a1b9a"), "call": func():
				main.dialog.close()
				main.story.start(mid)})
	rows.append({"label": "Chat", "sub": "Talk about %s" % r.likes, "call": func(): _chat(id)})
	rows.append({"label": "Compliment", "call": func(): _compliment(id)})
	if not gifts.is_empty():
		rows.append({"label": "Give a gift", "call": func(): _gift_menu(id)})
	if id in followers:
		rows.append({"label": "Bye for now", "sub": "They'll head home", "call": func():
			stop_follow(id)
			main.dialog.close()})
	else:
		rows.append({"label": "Come with me", "sub": "Hang out together", "enabled": r.close >= 15 or r.partner, "call": func():
			follow(id)
			main.dialog.close()})
	rows.append({"label": "Hug", "enabled": r.close >= 35, "call": func():
		main.dialog.close()
		moment(id, "hug")})
	rows.append({"label": "High five", "call": func():
		main.dialog.close()
		moment(id, "high_five")})
	rows.append({"label": "Dance together", "enabled": r.close >= 25, "call": func():
		main.dialog.close()
		moment(id, "slow_dance" if r.partner else "dance")})
	rows.append({"label": "Take a selfie", "call": func():
		main.dialog.close()
		moment(id, "selfie")})
	if r.partner:
		rows.append({"label": "Hold hands", "call": func():
			main.dialog.close()
			follow(id)
			_holding = id
			main.ui.toast("Holding hands")})
		rows.append({"label": "Kiss", "call": func():
			main.dialog.close()
			moment(id, "kiss")})
		if not r.living:
			rows.append({"label": "Move in together", "sub": "You need a home of your own", "enabled": r.close >= 85 and main.life.owned_homes().size() > 0, "call": func(): _move_in(id)})
	# At home together.
	if r.partner and main.interiors.current == "home":
		rows.append({"label": "Cook together", "sub": "A meal for two", "call": func():
			main.dialog.close()
			together(id, "cook")})
		rows.append({"label": "Watch TV together", "call": func():
			main.dialog.close()
			together(id, "tv")})
		if main.sky.hour >= 20.0 or main.sky.hour < 5.0:
			rows.append({"label": "Goodnight", "sub": "Sleep until morning", "call": func():
				main.dialog.close()
				together(id, "night")})
	if r.partner:
		rows.append({"label": "Break up", "sub": "End it, calmly", "color": Color("5d4037"), "call": func():
			main.dialog.open("Break up with %s?" % name_of(id), [
				{"label": "Yes, end it", "color": Color("6d4c41"), "call": func(): break_up(id, true)},
				{"label": "No", "call": func(): talk_menu(id)},
			], "They'll move out and you'll be friends. You can try again later.")})
		rows.append({"label": "Dress me up", "sub": "Let %s pick your outfit" % name_of(id), "call": func():
			main.dialog.close()
			together(id, "dress")})
	if dateable or r.partner:
		rows.append({"label": "Ask on a date", "enabled": r.close >= 25, "call": func():
			main.dialog.close()
			main.story.date_menu(id)})
	if dateable and not r.partner:
		rows.append({"label": "Be my %s?" % ("girlfriend" if is_female(id) else "boyfriend"), "enabled": r.close >= 70, "call": func(): _ask_out(id)})
	rows.append({"label": "Bye", "call": func(): main.dialog.close()})
	var role: String = CAST[id][2]
	var hello := ""
	if r.get("ex", false) and not r.partner:
		hello = "\"Oh... hi.\"\n"
	main.dialog.open(name_of(id), rows, hello + "%s%s   %s   ·   %s" % [role, " · " if role != "" else "", _hearts(id), number_of(id)])


func _limit(id: String) -> bool:
	var r: Dictionary = rel[id]
	if r.talks_day != main.game_day:
		r.talks_day = main.game_day
		r.talks = 0
	r.talks += 1
	return r.talks <= 4


func _chat(id: String) -> void:
	var ok := _limit(id)
	var topics := [
		"You talk about %s for a while." % rel[id].likes,
		"%s tells you a funny story from last week." % name_of(id),
		"You swap stories about the island.",
		"%s asks how life on the island is going." % name_of(id),
	]
	if ok:
		add_close(id, 4)
	main.dialog.open(name_of(id), [{"label": "OK", "call": func(): talk_menu(id)}], topics[randi() % topics.size()] + ("" if ok else "\n(They need a break from chatting today.)"))


func _compliment(id: String) -> void:
	var ok := _limit(id)
	var close: int = rel[id].close
	if ok:
		add_close(id, 3 if close > 20 else 1)
	main.dialog.open(name_of(id), [{"label": "OK", "call": func(): talk_menu(id)}], ["\"Aw, thank you!\"", "\"You're sweet.\"", "\"Ha! Stop it.\""][randi() % 3])


func _gift_menu(id: String) -> void:
	var rows: Array = []
	for g in GIFTS:
		var gid: String = g[0]
		if int(gifts.get(gid, 0)) > 0:
			rows.append({"label": g[1], "value": "x%d" % gifts[gid], "call": func(): _give(id, gid)})
	rows.append({"label": "Back", "call": func(): talk_menu(id)})
	main.dialog.open("Give %s a gift" % name_of(id), rows, "")


func _give(id: String, gid: String) -> void:
	gifts[gid] = int(gifts[gid]) - 1
	if gifts[gid] <= 0:
		gifts.erase(gid)
	var bonus := 8
	var line := "\"Thank you, that's lovely!\""
	var gname := gid
	for g in GIFTS:
		if g[0] == gid:
			gname = g[1]
	var fav: bool = gid == rel[id].gift_like
	if fav:
		bonus = 18
		line = "\"How did you know? I love these!\""
	var bday: bool = rel[id].birthday == _doy()
	if bday:
		bonus += 15
		line += "\n\"And you remembered my birthday!\""
		remember("Gave %s a birthday present" % name_of(id))
	add_close(id, bonus)
	var after := func(): main.dialog.open(name_of(id), [{"label": "OK", "call": func(): talk_menu(id)}], line)
	main.dialog.close()
	if bday:
		scene("birthday", id, [[0, "Happy birthday, %s!" % name_of(id)], [-1, "Make a wish."], [1, "A %s too? Best birthday ever!" % gname.to_lower()]], after)
	else:
		scene("gift", id, [[0, "This is for you."], [1, "For me? What is it?"],
			[1, ("%s! How did you know? I love these!" if fav else "%s! That's so sweet, thank you!") % gname]], after)


# ---------------------------------------------------------------- breakups
# Rare and low-key: a partner only leaves after you ignore their messages and
# calls for a long while, and they warn you twice first. Any chat, reply, date
# or gift resets it.

func ignored_invite(id: String) -> void:
	if rel.has(id) and rel[id].partner:
		rel[id]["ignored"] = int(rel[id].get("ignored", 0)) + 1


func _check_neglect() -> void:
	for id in partners():
		var r: Dictionary = rel[id]
		r["ignored"] = int(r.get("ignored", 0)) + int(r.get("pending", 0))
		r["pending"] = 0
		var days: int = main.game_day - int(r.get("last_contact", main.game_day))
		var neglect: int = int(r.ignored) + maxi(0, days - 2)
		var warned: int = int(r.get("warned", 0))
		if neglect >= 9 and warned >= 2:
			break_up(id, false)
		elif neglect >= 6 and warned == 1:
			r.warned = 2
			message(id, ["Are we still a thing? You never answer anymore.", "I feel like I'm the only one trying here...", "Call me when you remember I exist."][randi() % 3])
		elif neglect >= 4 and warned == 0:
			r.warned = 1
			message(id, ["Hey, we haven't seen each other in ages. Miss you.", "Busy week? You didn't reply...", "Everything okay with us?"][randi() % 3])


func break_up(id: String, by_you: bool) -> void:
	var r: Dictionary = rel[id]
	r.partner = false
	r.living = false
	r.erase("home")
	r.close = mini(int(r.close), 45)
	r["ex"] = true
	r["ex_until"] = main.game_day + 5
	r["warned"] = 0
	r["ignored"] = 0
	if id in followers:
		stop_follow(id)
	remember("You and %s broke up" % name_of(id))
	if by_you:
		main.dialog.open(name_of(id), [{"label": "Bye", "call": func(): main.dialog.close()}], ["\"Okay... I get it. Take care of yourself.\"", "\"Oh. Right. Well... no hard feelings.\"", "\"I kind of saw it coming. Friends?\""][randi() % 3])
	else:
		message(id, ["Hey. I think we want different things. Let's just be friends. Take care x", "I'm done waiting. We're over, but no hard feelings.", "This isn't working. Let's stay friends, okay?"][randi() % 3])


func _ask_out(id: String) -> void:
	if rel[id].get("ex", false) and main.game_day < int(rel[id].get("ex_until", 0)):
		main.dialog.open(name_of(id), [{"label": "OK", "call": func(): main.dialog.close()}], "\"It's too soon. Give it some time.\"")
		return
	var others: int = partners().size()
	# Already seeing someone: they need to be really close, and three is the limit.
	var yes: bool = rel[id].close >= 70 and others == 0 or (others > 0 and others < 3 and rel[id].close >= 85)
	if yes:
		rel[id].partner = true
		rel[id]["since"] = main.game_day
		know(id, true)
		remember("You and %s became a couple" % name_of(id))
		_play_both(id, "hug", 2.0)
		main.dialog.open(name_of(id), [{"label": "♥", "call": func(): main.dialog.close()}], "\"Yes! I was hoping you'd ask.\"")
	elif others > 0:
		main.dialog.open(name_of(id), [{"label": "OK", "call": func(): main.dialog.close()}], "\"Aren't you already seeing someone? Ask me again when we're closer.\"" if others < 3 else "\"You're seeing three people already!\"")
	else:
		main.dialog.open(name_of(id), [{"label": "OK", "call": func(): main.dialog.close()}], "\"Let's get to know each other a bit more first.\"")


func _move_in(id: String) -> void:
	var hs: Array = main.life.owned_homes()
	if hs.size() > 1 and not rel[id].has("home_pick"):
		var rows: Array = []
		for h in hs:
			var hh: Dictionary = h
			var who: Array = home_partners(hh.id).map(func(x): return name_of(x))
			rows.append({"label": hh.name, "sub": ("Lives here: " + ", ".join(who)) if not who.is_empty() else "Empty", "call": func():
				rel[id]["home"] = hh.id
				rel[id]["home_pick"] = true
				main.dialog.close()
				_move_in(id)})
		main.dialog.open("Which home?", rows, "Where will %s live?" % name_of(id))
		return
	rel[id].erase("home_pick")
	if not rel[id].has("home") and not hs.is_empty():
		rel[id]["home"] = hs[0].id
	rel[id].living = true
	remember("%s moved in with you" % name_of(id))
	main.dialog.close()
	scene("moving_in", id, [])


func _doy() -> int:
	return ((main.game_day - 1) % 60) + 1


# ---------------------------------------------------------------- moments

var _holding := ""
var dog := false
var _dog_node: Node3D


func _make_dog() -> Node3D:
	var mb = preload("res://scripts/mesh_builder.gd").new()
	var c := Color("a1887f")
	mb.add_box(Vector3(0, 0.38, 0), Vector3(0.28, 0.26, 0.7), c)
	mb.add_box(Vector3(0, 0.55, -0.42), Vector3(0.22, 0.22, 0.26), c)
	mb.add_box(Vector3(0, 0.5, -0.58), Vector3(0.12, 0.1, 0.12), c.darkened(0.3))
	for e in [-0.08, 0.08]:
		mb.add_box(Vector3(e, 0.7, -0.4), Vector3(0.06, 0.12, 0.06), c.darkened(0.4))
	mb.add_box(Vector3(0, 0.5, 0.4), Vector3(0.06, 0.06, 0.25), c, Basis(Vector3.RIGHT, 0.6))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(preload("res://scripts/mesh_builder.gd").vc_material())
	main.add_child(mi)
	# Legs hinged at the hip, so it trots.
	var lmb = preload("res://scripts/mesh_builder.gd").new()
	lmb.add_box(Vector3(0, -0.13, 0), Vector3(0.08, 0.26, 0.08), c.darkened(0.15))
	var lmesh = lmb.build(preload("res://scripts/mesh_builder.gd").vc_material())
	_dog_legs.clear()
	for lz in [0.25, -0.25]:
		for lx in [-0.1, 0.1]:
			var lg := MeshInstance3D.new()
			lg.mesh = lmesh
			lg.position = Vector3(lx, 0.26, lz)
			mi.add_child(lg)
			_dog_legs.append(lg)
	return mi


var _dog_legs: Array = []
var _dog_phase := 0.0


func _dog_stride(speed: float, delta: float) -> void:
	_dog_phase = fmod(_dog_phase + speed * 9.0 * delta, TAU)
	var amp := clampf(speed / 3.0, 0.0, 1.4) * 0.5
	var offs := [0.0, PI, PI, 0.0]
	for i in _dog_legs.size():
		var lg: MeshInstance3D = _dog_legs[i]
		if is_instance_valid(lg):
			lg.rotation.x = sin(_dog_phase + offs[i]) * amp if speed > 0.1 else lg.rotation.x * 0.8


func _update_dog(delta: float) -> void:
	if not dog:
		return
	var p = main.player
	if _dog_node == null or not is_instance_valid(_dog_node):
		_dog_node = _make_dog()
		_dog_node.global_position = _ground(p.global_position + Vector3(1, 0, 1))
	_dog_node.visible = not p.is_driving()
	if p.is_driving():
		_dog_node.global_position = p.vehicle.global_position
		return
	var target: Vector3 = p.global_position + Vector3(-cos(p.facing), 0, sin(p.facing)) * 1.2 + p.global_basis.z * 0.6
	var d := target - _dog_node.global_position
	d.y = 0.0
	if d.length() > 40.0:
		_dog_node.global_position = _ground(target)
	elif d.length() > 0.5:
		var spd := 2.0 if d.length() < 3.0 else 7.5
		_dog_node.global_position = _ground(_dog_node.global_position + d.normalized() * minf(d.length(), spd * delta))
		_dog_node.rotation.y = atan2(-d.x, -d.z)
		_dog_stride(spd, delta)
		_dog_node.position.y += absf(sin(_dog_phase)) * 0.04
	else:
		_dog_stride(0.0, delta)


func moment(id: String, kind: String) -> void:
	var hm = _nodes.get(id, null)
	if hm == null or not is_instance_valid(hm):
		return
	var p = main.player
	# Face each other, close together.
	var pp: Vector3 = p.global_position
	var to: Vector3 = hm.global_position - pp
	to.y = 0.0
	if to.length() < 0.1:
		to = Vector3.FORWARD
	to = to.normalized()
	var gap := 0.48 if kind in ["hug", "kiss", "slow_dance"] else (0.9 if kind == "high_five" else 1.1)
	if kind == "selfie":
		hm.global_position = _ground(pp + Vector3(-to.z, 0, to.x) * 0.6)
		hm.rotation.y = p.facing
		p.human.play("selfie", 2.0)
		hm.play(["heart_hands", "wave", "point"][randi() % 3], 2.0)
		var where: String = main.story.where_text(pp) if main.story != null else "the island"
		remember("Selfie with %s at %s" % [name_of(id), where])
		var cap := "Selfie with %s at %s" % [name_of(id), where]
		get_tree().create_timer(0.7).timeout.connect(func(): main.papps.snap(cap))
		main.ui.toast("Selfie saved to Gallery")
		add_close(id, 2)
		return
	hm.global_position = _ground(pp + to * gap)
	p.facing = atan2(-to.x, -to.z)
	hm.rotation.y = p.facing + PI
	var len: float = {"hug": 2.2, "kiss": 2.0, "slow_dance": 6.0, "dance": 5.0, "high_five": 0.8}.get(kind, 2.0)
	# Stay put for the moment instead of walking back to the follow spot.
	_busy_until[id] = Time.get_ticks_msec() + int(len * 1000.0) + 300
	p.velocity = Vector3.ZERO
	p.human.rotation.y = p.facing
	var anim: String = kind if kind != "dance" else ["dance1", "dance2", "dance3"][randi() % 3]
	p.human.play(anim, len)
	hm.play(anim, len)
	match kind:
		"hug":
			add_close(id, 2)
		"kiss":
			add_close(id, 3)
			if not rel[id].get("kissed", false):
				rel[id]["kissed"] = true
				remember("First kiss with %s" % name_of(id))
		"slow_dance", "dance":
			add_close(id, 3)
			remember("Danced with %s" % name_of(id))


func _play_both(id: String, anim: String, t: float) -> void:
	if anim in ["hug", "kiss", "slow_dance", "high_five"]:
		moment(id, anim)
		return
	var hm = _nodes.get(id, null)
	if hm != null and is_instance_valid(hm):
		hm.play(anim, t)
	main.player.human.play(anim, t)


# ---------------------------------------------------------------- following you

func follow(id: String) -> void:
	if id in followers:
		return
	followers.append(id)
	if not _nodes.has(id):
		_spawn(id, main.player.global_position - main.player.global_basis.z * -2.0)
	main.ui.toast("%s is with you" % name_of(id))


func stop_follow(id: String) -> void:
	followers.erase(id)
	if _holding == id:
		_holding = ""
	main.ui.toast("Bye, %s!" % name_of(id))
	_despawn(id)


func is_following(id: String) -> bool:
	return id in followers


func _update_followers(delta: float) -> void:
	var p = main.player
	var i := 0
	for id in followers:
		i += 1
		if not _nodes.has(id) or not is_instance_valid(_nodes[id]):
			_spawn(id, p.global_position + Vector3(1.5 * i, 0, 1.5))
		var hm = _nodes[id]
		if Time.get_ticks_msec() < int(_busy_until.get(id, 0)) and not p.is_driving():
			continue
		if p.is_driving():
			# Riding along: hidden in closed cars, shown on bikes and open cars.
			var v = p.vehicle
			var show: bool = v.get("is_bike") == true or v.get("is_open") == true
			hm.visible = show and i == 1
			if show and i == 1:
				hm.global_transform = v.seat_transform(true)
				hm.mode = "ride"
			else:
				hm.global_position = v.global_position
			continue
		hm.visible = true
		var target: Vector3 = p.global_position
		var side_v := Vector3(cos(p.facing), 0, -sin(p.facing))
		target += side_v * (0.7 if _holding == id else 1.3 * i) + p.global_basis.z * (0.0 if _holding == id else 0.9)
		var d: Vector3 = target - hm.global_position
		d.y = 0.0
		var dist := d.length()
		# You're swimming: they wait on the shore instead of walking on the seabed.
		var wet_t: bool = main.terrain.is_water(target.x, target.z)
		if dist > 45.0 or p.global_position.distance_to(hm.global_position) > 60.0:
			if not wet_t:
				hm.global_position = _ground(target)
			continue
		var spd := 0.0
		var nxt: Vector3 = hm.global_position + d / maxf(dist, 0.01) * 0.8
		if dist > 0.4 and main.terrain.is_water(nxt.x, nxt.z):
			dist = 0.0
			hm.rotation.y = lerp_angle(hm.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-4.0 * delta))
		if dist > 0.4:
			spd = 1.6 if dist < 3.0 else (4.5 if dist < 12.0 else 7.0)
			var step := minf(dist, spd * delta)
			var np: Vector3 = hm.global_position + d / dist * step
			np = _ground(np)
			hm.global_position = np
			hm.rotation.y = lerp_angle(hm.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * delta))
		elif p.velocity.length() < 0.3:
			hm.rotation.y = lerp_angle(hm.rotation.y, p.facing, 1.0 - exp(-4.0 * delta))
		hm.mode = "idle" if spd < 0.3 else ("run" if spd > 4.0 else "walk")
		hm.speed = spd
		if _holding == id and dist < 2.0:
			if hm.overlay != "hold_hand_l":
				hm.hold("hold_hand_l")
			if p.human.overlay == "":
				p.human.hold("hold_hand")
		elif _holding == id and hm.overlay == "hold_hand_l":
			hm.clear()


# Put followers next to you (entering a building, teleporting).
func bring_followers() -> void:
	var p = main.player
	var i := 0
	for id in followers:
		i += 1
		if _nodes.has(id) and is_instance_valid(_nodes[id]):
			_nodes[id].global_position = _ground(p.global_position + Vector3(1.2 * i, 0, 0.8))


# ---------------------------------------------------------------- daily life

func _new_day() -> void:
	# Your business pays a share every day.
	var F: Dictionary = main.story.flags
	for b in [["biz_garage", "Marco's garage", 400], ["biz_cafe", "Sam's café", 300], ["biz_club", "your club", 500]]:
		if F.get(b[0], false):
			main.money += int(b[2])
			main.ui.toast("Income from %s: +%d vix" % [b[1], b[2]])
	var pid := partner_id()
	var doy := _doy()
	for id in rel:
		var r: Dictionary = rel[id]
		if not r.known:
			continue
		if r.birthday == (doy % 60) + 1:
			message(id, "Tomorrow's my birthday, just saying 😉")
		if r.birthday == doy and id == pid:
			r["bday_wait"] = true
	_check_neglect()
	if pid != "" and rel[pid].get("bday_wait", false) and rel[pid].birthday != doy:
		rel[pid]["bday_wait"] = false
		add_close(pid, -10)
		message(pid, "You forgot my birthday...")


var _hour_done := {}


func _hourly() -> void:
	var h := int(main.sky.hour)
	var key := "%d:%d" % [main.game_day, h]
	if _hour_done.has(key):
		return
	_hour_done = {key: true}
	var pid := partner_id()
	if pid != "" and h == 8 and not rel[pid].living:
		message(pid, ["Good morning {name}! ☀", "Morning! Thinking of you.", "Good morning, sleepyhead"][randi() % 3])
	if pid != "" and h == 21 and rel[pid].living == false and randf() < 0.4:
		message(pid, "Miss you. Dinner tomorrow?")
	if h == 19 and randf() < 0.25:
		var friends := ["rohan", "priya", "kabir", "tara"].filter(func(x): return rel[x].known)
		if not friends.is_empty():
			var f: String = friends[randi() % friends.size()]
			message(f, ["Pub tonight? 🍻", "Movie at the mall?", "Beach later?"][randi() % 3])
	# Jealousy: out with someone else while you have a partner.
	if pid != "":
		for id in followers:
			if id != pid and CAST[id][5] and randf() < 0.3:
				add_close(pid, -8)
				message(pid, "Who was that I saw you with? 😒")
				break


# Bedtime at home with your partner.
# Things you do together (each plays a short scene).
func together(id: String, kind: String, done: Callable = Callable()) -> void:
	var n := name_of(id)
	match kind:
		"cook":
			scene("cook", id, [[1, "You chop, I'll stir. Deal?"], [0, "Deal. What are we making?"], [1, "My famous curry. Taste this!"], [-1, "Dinner for two."]], func():
				main.life.hunger = 100.0
				add_close(id, 6)
				remember("Cooked dinner with %s" % n)
				if done.is_valid():
					done.call())
		"tv":
			scene("tv", id, [[1, "Okay, one episode. Just one."], [-1, "Three episodes later..."], [1, "Okay ONE more."]], func():
				main.sky.set_hour(fmod(main.sky.hour + 2.0, 24.0))
				main.life.energy = minf(100.0, main.life.energy + 15.0)
				add_close(id, 5)
				remember("TV night with %s" % n)
				if done.is_valid():
					done.call())
		"night":
			scene("night", id, [[1, "Today was a good day."], [0, "Every day's good with you."], [1, "Goodnight."], [-1, "..."]], func():
				main.places.sleep_until_morning()
				add_close(id, 4)
				main.life.hunger = minf(100.0, main.life.hunger + 40.0)
				main.people.message(id, "Morning! Breakfast is on the table ☕")
				remember("Spent the night together with %s" % n)
				if done.is_valid():
					done.call())
		"love":
			scene("love", id, [], func():
				main.places.sleep_until_morning()
				add_close(id, 6)
				main.life.energy = 100.0
				main.people.message(id, "Morning, sleepyhead ❤️")
				remember("A night with %s" % n)
				if done.is_valid():
					done.call())
		"dress":
			var f: bool = main.avatar.is_female()
			var pick: Dictionary = {"top": [7, 8, 4][randi() % 3], "bottom": 2, "shoe": 3, "necklace": 1, "earrings": 1, "hat": 0} if f else {"top": [4, 5, 1][randi() % 3], "bottom": 0, "shoe": 4, "watch": 1, "hat": 0}
			main.avatar.wear(pick)
			scene("dress", id, [[1, "Turn around... slowly."], [1, "Hmm. Now the other way."], [1, "Perfect. You look amazing!"]], func():
				add_close(id, 3)
				remember("%s picked your outfit" % n)
				if done.is_valid():
					done.call())


func bedtime_lines() -> String:
	var pid := partner_id()
	if pid == "" or not rel[pid].living:
		return ""
	return "Goodnight, %s." % name_of(pid)


func good_morning_together() -> void:
	var pid := partner_id()
	if pid == "" or not rel[pid].living:
		return
	main.life.hunger = minf(100.0, main.life.hunger + 40.0)
	main.life.energy = minf(100.0, main.life.energy + 10.0)
	add_close(pid, 2)
	main.ui.toast("Breakfast together with %s" % name_of(pid))
