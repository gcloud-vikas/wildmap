# Mission Maker: make your own missions from the game's existing blocks
# (go somewhere, someone talks, get a vehicle, drive, fight, lose the police,
# collect, survive, a scene, wait for a time of day, a message). Only what
# the game already has: no new places, people, shapes or scenes.
# Your missions live on this phone only (user://my_missions.json, a few KB)
# and play like any mission (Phone > Missions > Mission Maker).
extends RefCounted

const PATH := "user://my_missions.json"
const MAX_MISSIONS := 30
const MAX_STEPS := 30

# Places you can use (the game's own anchors), shown with their names.
const PLACES := [
	["park", "City park"], ["cafe", "Bean & Brew Café"], ["mall", "Wildmap Mall"], ["clothes", "Threads Clothing"],
	["pub", "The pub"], ["gun", "Gun store"], ["garage", "Garage"], ["hospital", "Hospital"], ["police", "Police station"],
	["home", "Your home"], ["fuel", "Fuel station"], ["tourist", "Paradise Beach"], ["marina", "Marina"], ["airport", "Airport"],
	["hw_n", "North highway"], ["hw_s", "South highway"], ["hw_e", "East highway"], ["hw_w", "West highway"],
	["v:Pinewood", "Pinewood"], ["v:Timber Camp", "Timber Camp"], ["v:Elk Ridge", "Elk Ridge"], ["v:Frostpeak Lodge", "Frostpeak Lodge"],
	["v:Glacier Bay", "Glacier Bay"], ["v:Prairie Rest", "Prairie Rest"], ["v:Coyote Flats", "Coyote Flats"], ["v:Dune Rock", "Dune Rock"],
	["v:Oasis Springs", "Oasis Springs"], ["v:Saltwater Cove", "Saltwater Cove"], ["v:Greenfield", "Greenfield"], ["v:Millbrook", "Millbrook"],
	["v:Oakfield", "Oakfield"], ["v:Sunny Bay", "Sunny Bay"], ["v:Harbor Point", "Harbor Point"], ["v:Port Marlin", "Port Marlin"],
	["v:Lighthouse Point", "Lighthouse Point"],
]
const VEHICLES := [["sedan", "Sedan"], ["sports", "Sports car"], ["taxi", "Taxi"], ["van", "Van"], ["muscle", "Muscle car"],
	["rally", "Rally car"], ["bike", "Street bike"], ["dirtbike", "Dirt bike"], ["truck", "Truck"], ["police", "Police car"]]
const WEAPON_SETS := [["Fists", ["fist"]], ["Bats", ["bat"]], ["Fists and bats", ["fist", "bat"]], ["Pistols", ["pistol"]], ["Pistols and SMGs", ["pistol", "smg"]]]
const BLOCKS := [
	["goto", "Go to a place"], ["talk", "Someone says something"], ["car", "Get a vehicle"], ["drive", "Drive to a place"],
	["fight", "Fight a group"], ["wanted", "Lose the police"], ["collect", "Collect things"], ["survive", "Survive an attack"],
	["scene", "Play a scene"], ["hour", "Wait for a time of day"], ["toast", "Show a message"],
]

var main
var list: Array = []          # [{name, reward, blocks: [{type, ...}]}]
var _edit := -1
var _draft := {}


func setup(m) -> void:
	main = m
	_load()
	_register_all()


# ---------------------------------------------------------------- storage
func _load() -> void:
	list = []
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Array:
		for m in d:
			if m is Dictionary and m.has("blocks"):
				list.append(m)


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list))


# ---------------------------------------------------------------- into missions
func mission_id(i: int) -> String:
	return "my_%d" % i


func _register_all() -> void:
	var S = main.story
	if S == null:
		return
	for k in S.missions.keys():
		if String(k).begins_with("my_"):
			S.missions.erase(k)
	for i in list.size():
		S.missions[mission_id(i)] = to_mission(i)


func to_mission(i: int) -> Dictionary:
	var m: Dictionary = list[i]
	var steps: Array = []
	for b in m.blocks:
		steps.append_array(steps_of(b))
	return {"id": mission_id(i), "title": String(m.get("name", "My mission")), "giver": "", "after": [], "day": 0, "msg": "",
		"steps": steps, "reward": {"money": int(m.get("reward", 0))}, "kind": "custom"}


func steps_of(b: Dictionary) -> Array:
	var pl: String = b.get("place", "park")
	var pn: String = place_name(pl)
	match String(b.type):
		"goto":
			return [["goto", pl, "Go to %s" % pn]]
		"talk":
			return [["talk", String(b.get("who", "sam")), String(b.get("text", "Hi!"))]]
		"car":
			var vn: String = _name_in(VEHICLES, String(b.get("vehicle", "sedan")))
			return [["car", String(b.get("vehicle", "sedan")), pl], ["getin", "Get in the %s at %s" % [vn.to_lower(), pn]]]
		"drive":
			return [["drive", pl, "Drive to %s" % pn]]
		"fight":
			var ws: Array = WEAPON_SETS[clampi(int(b.get("weapons", 2)), 0, WEAPON_SETS.size() - 1)][1]
			return [["goto", pl, "Go to %s" % pn], ["fight", "gang", clampi(int(b.get("n", 4)), 1, 10), ws, pl, "Fight them!"]]
		"wanted":
			return [["wanted", clampi(int(b.get("stars", 2)), 1, 3)], ["escape", "Lose the police!"]]
		"collect":
			return [["collect", pl, clampi(int(b.get("n", 4)), 1, 10), "Pick them all up around %s" % pn]]
		"survive":
			return [["survive", clampi(int(b.get("secs", 60)), 20, 240), "gang", "Hold on!"]]
		"scene":
			return [["scene", String(b.get("scene", "sunset")), "", []]]
		"hour":
			var h := clampi(int(b.get("h", 18)), 0, 23)
			return [["hour", float(h), float((h + 3) % 24), "Wait until %d:00" % h]]
		"toast":
			return [["toast", String(b.get("text", "Well done!"))]]
	return []


static func place_name(key: String) -> String:
	for p in PLACES:
		if p[0] == key:
			return p[1]
	return key


static func _name_in(arr: Array, key: String) -> String:
	for p in arr:
		if p[0] == key:
			return p[1]
	return key


static func _idx_in(arr: Array, key: String) -> int:
	for i in arr.size():
		if arr[i][0] == key:
			return i
	return 0


func block_text(b: Dictionary) -> String:
	var pn := place_name(String(b.get("place", "park")))
	match String(b.type):
		"goto": return "Go to %s" % pn
		"talk": return "%s: \"%s\"" % [_who_name(String(b.get("who", "sam"))), String(b.get("text", "Hi!")).left(28)]
		"car": return "Get a %s at %s" % [_name_in(VEHICLES, String(b.get("vehicle", "sedan"))).to_lower(), pn]
		"drive": return "Drive to %s" % pn
		"fight": return "Fight %d (%s) at %s" % [int(b.get("n", 4)), String(WEAPON_SETS[int(b.get("weapons", 2))][0]).to_lower(), pn]
		"wanted": return "Lose the police (%d stars)" % int(b.get("stars", 2))
		"collect": return "Collect %d things at %s" % [int(b.get("n", 4)), pn]
		"survive": return "Survive %d seconds" % int(b.get("secs", 60))
		"scene": return "Scene: %s" % String(b.get("scene", "sunset")).replace("_", " ")
		"hour": return "Wait until %d:00" % int(b.get("h", 18))
		"toast": return "Message: \"%s\"" % String(b.get("text", "")).left(30)
	return String(b.type)


func _who_name(id: String) -> String:
	if id == "me":
		return "You"
	return main.people.name_of(id) if main.people != null else id


func _people_ids() -> Array:
	var out := ["me"]
	for id in main.people.CAST:
		out.append(id)
	return out


# Scenes that play on their own: no one-off person (x / partner / friends)
# needed, and not the private ones (bed, bath, washroom, spa, hospital).
static var _scenes_cache: Array = []


func _scene_ids() -> Array:
	if not _scenes_cache.is_empty():
		return _scenes_cache
	var out: Array = []
	var SC: Dictionary = preload("res://scripts/scenes_data.gd").SCENES
	for k in SC:
		var key: String = k
		var bad := false
		for w in ["love", "night", "together", "toilet", "shower", "bath", "spa", "massage", "surgery", "recovery", "shot", "kiss", "wedding", "date"]:
			if key.contains(w):
				bad = true
		for c in SC[k].get("cast", []):
			if String(c) in ["x", "partner", "f1", "f2", "f3"]:
				bad = true
		if not bad:
			out.append(key)
	out.sort()
	if out.is_empty():
		out = ["sunset"]
	_scenes_cache = out
	return out


# ---------------------------------------------------------------- menus
func open() -> void:
	var rows: Array = []
	var S = main.story
	rows.append({"label": "Make a new mission", "color": Color("6a1b9a"), "enabled": list.size() < MAX_MISSIONS, "call": func():
		_edit = -1
		_draft = {"name": "My mission %d" % (list.size() + 1), "reward": 100, "blocks": []}
		_editor()})
	for i in list.size():
		var ii := i
		var m: Dictionary = list[i]
		rows.append({"label": String(m.get("name", "")), "sub": "%d steps · reward %d vix%s" % [(m.blocks as Array).size(), int(m.get("reward", 0)), " · played" if S.is_done(mission_id(i)) else ""], "call": func(): _mission_menu(ii)})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	main.dialog.open("Mission Maker", rows, "Build missions from the game's own blocks: its places, people, vehicles, fights and scenes. Nothing new can be added. Saved on this %s only." % ("phone" if OS.has_feature("mobile") else "computer"))


func _mission_menu(i: int) -> void:
	var S = main.story
	var m: Dictionary = list[i]
	var rows: Array = []
	rows.append({"label": "Play it", "color": Color("2e7d32"), "enabled": S.active == "" and (m.blocks as Array).size() > 0, "call": func():
		main.dialog.close()
		_register_all()
		# your own missions pay their reward once; after that they're replays
		S.start(mission_id(i), 0, S.is_done(mission_id(i)))})
	rows.append({"label": "Edit", "call": func():
		_edit = i
		_draft = (list[i] as Dictionary).duplicate(true)
		_editor()})
	rows.append({"label": "Delete", "sub": "Can't be undone", "call": func():
		main.dialog.open("Delete \"%s\"?" % String(m.get("name", "")), [
			{"label": "Delete", "color": Color("c62828"), "call": func():
				list.remove_at(i)
				_save()
				_register_all()
				open()},
			{"label": "Keep it", "call": func(): _mission_menu(i)}], "")})
	rows.append({"label": "Back", "call": open})
	main.dialog.open(String(m.get("name", "")), rows, "")


func _editor() -> void:
	var rows: Array = []
	var blocks: Array = _draft.blocks
	rows.append({"label": "Name", "value": String(_draft.name).left(20), "call": func():
		main.text_input.ask("Mission name", String(_draft.name), func(t: String):
			if t.strip_edges() != "":
				_draft.name = t.strip_edges().left(40)
			_editor(), false, 40)})
	rows.append({"label": "Reward", "value": "%d vix" % int(_draft.reward), "call": func():
		_draft.reward = mini(int(_draft.reward) + 50, 2000)
		_editor(),
		"prev": func():
			_draft.reward = maxi(int(_draft.reward) - 50, 0)
			_editor()})
	for j in blocks.size():
		var jj := j
		rows.append({"label": "%d. %s" % [j + 1, block_text(blocks[j])], "call": func(): _block_menu(jj)})
	rows.append({"label": "+ Add a step", "color": Color("6a1b9a"), "enabled": blocks.size() < MAX_STEPS, "call": _add_menu})
	rows.append({"label": "Save", "color": Color("2e7d32"), "enabled": not blocks.is_empty(), "call": func():
		if _edit >= 0 and _edit < list.size():
			list[_edit] = _draft
		else:
			list.append(_draft)
		_save()
		_register_all()
		main.ui.toast("Saved: %s" % String(_draft.name))
		open()})
	rows.append({"label": "Cancel", "call": open})
	main.dialog.open("Mission: " + String(_draft.name), rows, "Steps play in order. Tap a step to change, move or remove it.")


func _add_menu() -> void:
	var rows: Array = []
	for bk in BLOCKS:
		var t: String = bk[0]
		rows.append({"label": bk[1], "call": func():
			var b := {"type": t, "place": "park"}
			match t:
				"talk": b.merge({"who": "sam", "text": "Hey! Ready?"})
				"car": b.merge({"vehicle": "sedan"})
				"fight": b.merge({"n": 4, "weapons": 2})
				"wanted": b.merge({"stars": 2})
				"collect": b.merge({"n": 4})
				"survive": b.merge({"secs": 60})
				"scene": b.merge({"scene": _scene_ids()[0]})
				"hour": b.merge({"h": 18})
				"toast": b.merge({"text": "Well done!"})
			(_draft.blocks as Array).append(b)
			_block_menu((_draft.blocks as Array).size() - 1)})
	rows.append({"label": "Back", "call": _editor})
	main.dialog.open("Add a step", rows, "Only the game's own blocks.")


func _block_menu(j: int) -> void:
	var blocks: Array = _draft.blocks
	var b: Dictionary = blocks[j]
	var rows: Array = []
	var again := func(): _block_menu(j)
	var cyc := func(key: String, arr: Array, by: int):
		var i := (_idx_in(arr, String(b.get(key, arr[0][0]))) + by + arr.size()) % arr.size()
		b[key] = arr[i][0]
		again.call()
	var num := func(key: String, by: int, lo: int, hi: int):
		b[key] = clampi(int(b.get(key, lo)) + by, lo, hi)
		again.call()
	var t: String = b.type
	if t in ["goto", "car", "drive", "fight", "collect"]:
		rows.append({"label": "Place", "value": place_name(String(b.place)), "call": func(): cyc.call("place", PLACES, 1), "prev": func(): cyc.call("place", PLACES, -1)})
	match t:
		"talk":
			var ppl := _people_ids()
			var wi: int = maxi(ppl.find(String(b.get("who", "sam"))), 0)
			rows.append({"label": "Who", "value": _who_name(ppl[wi]), "call": func():
				b.who = ppl[(wi + 1) % ppl.size()]
				again.call(),
				"prev": func():
					b.who = ppl[(wi - 1 + ppl.size()) % ppl.size()]
					again.call()})
			rows.append({"label": "What they say", "value": String(b.get("text", "")).left(18), "call": func():
				main.text_input.ask("What they say", String(b.get("text", "")), func(tx: String):
					if tx.strip_edges() != "":
						b.text = tx.strip_edges().left(120)
					again.call(), false, 120)})
		"car":
			rows.append({"label": "Vehicle", "value": _name_in(VEHICLES, String(b.vehicle)), "call": func(): cyc.call("vehicle", VEHICLES, 1), "prev": func(): cyc.call("vehicle", VEHICLES, -1)})
		"fight":
			rows.append({"label": "How many", "value": str(int(b.n)), "call": func(): num.call("n", 1, 1, 10), "prev": func(): num.call("n", -1, 1, 10)})
			rows.append({"label": "Weapons", "value": WEAPON_SETS[int(b.weapons)][0], "call": func():
				b.weapons = (int(b.weapons) + 1) % WEAPON_SETS.size()
				again.call(),
				"prev": func():
					b.weapons = (int(b.weapons) - 1 + WEAPON_SETS.size()) % WEAPON_SETS.size()
					again.call()})
		"wanted":
			rows.append({"label": "Stars", "value": str(int(b.stars)), "call": func(): num.call("stars", 1, 1, 3), "prev": func(): num.call("stars", -1, 1, 3)})
		"collect":
			rows.append({"label": "How many", "value": str(int(b.n)), "call": func(): num.call("n", 1, 1, 10), "prev": func(): num.call("n", -1, 1, 10)})
		"survive":
			rows.append({"label": "Seconds", "value": str(int(b.secs)), "call": func(): num.call("secs", 10, 20, 240), "prev": func(): num.call("secs", -10, 20, 240)})
		"scene":
			var sc := _scene_ids()
			var si: int = maxi(sc.find(String(b.scene)), 0)
			rows.append({"label": "Scene", "value": String(sc[si]).replace("_", " "), "sub": "%d of %d" % [si + 1, sc.size()], "call": func():
				b.scene = sc[(si + 1) % sc.size()]
				again.call(),
				"prev": func():
					b.scene = sc[(si - 1 + sc.size()) % sc.size()]
					again.call()})
		"hour":
			rows.append({"label": "Time", "value": "%d:00" % int(b.h), "call": func(): num.call("h", 1, 0, 23), "prev": func(): num.call("h", -1, 0, 23)})
		"toast":
			rows.append({"label": "Message", "value": String(b.get("text", "")).left(18), "call": func():
				main.text_input.ask("Message", String(b.get("text", "")), func(tx: String):
					if tx.strip_edges() != "":
						b.text = tx.strip_edges().left(120)
					again.call(), false, 120)})
	if j > 0:
		rows.append({"label": "Move up", "call": func():
			blocks.remove_at(j)
			blocks.insert(j - 1, b)
			_block_menu(j - 1)})
	if j < blocks.size() - 1:
		rows.append({"label": "Move down", "call": func():
			blocks.remove_at(j)
			blocks.insert(j + 1, b)
			_block_menu(j + 1)})
	rows.append({"label": "Remove this step", "color": Color("c62828"), "call": func():
		blocks.remove_at(j)
		_editor()})
	rows.append({"label": "Done", "call": _editor})
	main.dialog.open("Step %d: %s" % [j + 1, block_text(b)], rows, "")
