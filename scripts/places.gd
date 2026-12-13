# Special places around the island: discovery, name signs, hidden stashes,
# guards (gangs, soldiers, security), restricted areas, and campsites where
# you can cook a meal and sleep in a tent.
extends Node

const Signs = preload("res://scripts/signs.gd")
const MB = preload("res://scripts/mesh_builder.gd")
const W = preload("res://scripts/weapons.gd")

var main
var found := {}             # place id -> true (shown on the map)
var opened := {}            # place id -> true (stash taken)
var _crates := {}           # place id -> MeshInstance3D
var _signs := {}            # place id -> Label3D
var _guards := {}           # place id -> Array of npcs spawned this visit
var _away := {}             # place id -> true once the player has left (guards may come back)
var _inside := ""           # restricted place the player is in
var _t := 0.0
var _crate_mesh: ArrayMesh

# What each stash holds: [cash, weapon or "", rounds, armour, reveal_map]
const LOOT := {
	"palace": [4000, "pistol", 48, true, false],
	"lab": [1500, "rifle", 90, false, false],
	"military": [1000, "rifle", 120, true, false],
	"observatory": [800, "", 0, false, true],
	"ruins": [3000, "", 0, false, false],
	"wreck": [2000, "shotgun", 20, false, false],
	"hideout": [2500, "smg", 120, false, false],
	"mine": [1800, "", 0, true, false],
	"cave": [1200, "pistol", 36, false, false],
	"crash": [1500, "pistol", 36, true, false],
	"radio": [600, "", 0, false, true],
	"mudpit": [1000, "", 0, false, false],
	"hermit": [1500, "bat", 0, false, false],
}

# Who guards a place: [npc kind, count, weapons, hostile on sight]
const GUARDS := {
	"military": ["soldier", 5, ["rifle", "rifle", "smg"], false],
	"lab": ["security", 3, ["pistol"], false],
	"palace": ["security", 4, ["pistol"], false],
	"hideout": ["gang", 4, ["pistol", "smg", "bat"], true],
	"mine": ["gang", 3, ["bat", "pistol"], true],
}
# Walking in here makes the police / soldiers come after you.
const RESTRICTED := {"military": 3, "lab": 2}


func setup() -> void:
	var mb := MB.new()
	mb.add_box(Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.7), Color("6d4c2b"))
	mb.add_box(Vector3(0, 0.72, 0), Vector3(1.14, 0.12, 0.74), Color("4e3420"))
	mb.add_box(Vector3(0, 0.4, -0.36), Vector3(0.22, 0.28, 0.04), Color("f1c40f"))
	mb.add_box(Vector3(0, 0.36, 0), Vector3(1.16, 0.08, 0.76), Color("c9a227"))
	_crate_mesh = mb.build(MB.vc_material())
	# Fixed vehicles that belong to places.
	for pl in places():
		var b := Basis(Vector3.UP, pl.yaw)
		match pl.kind:
			"military":
				_fix("heli", pl.pos + b * Vector3(18, 0.3, -14), pl.yaw)
				_fix("van", pl.pos + b * Vector3(6, 0.5, -24), pl.yaw)
			"mudpit":
				_fix("dirtbike", pl.pos + b * Vector3(-30, 0.5, 18), pl.yaw)
				_fix("dirtbike", pl.pos + b * Vector3(-27, 0.5, 18), pl.yaw)
			"hideout":
				_fix("dirtbike", pl.pos + b * Vector3(6, 0.5, -10), pl.yaw)
			"camp":
				if pl.id in ["camp1", "camp4", "camp7"]:
					_fix("dirtbike", pl.pos + b * Vector3(6, 0.5, -6), pl.yaw)


func _fix(t: String, pos: Vector3, yaw: float) -> void:
	main._fixed.append({"type": t, "pos": pos, "yaw": yaw, "node": null})


func places() -> Array:
	return main.terrain.places


func info(id: String):
	for pl in places():
		if pl.id == id:
			return pl
	return null


func reset() -> void:
	found.clear()
	opened.clear()
	for id in _crates:
		if is_instance_valid(_crates[id]):
			_crates[id].queue_free()
	_crates.clear()


func to_save() -> Dictionary:
	return {"found": found.keys(), "opened": opened.keys()}


func from_save(d) -> void:
	reset()
	if d is Dictionary:
		for id in d.get("found", []):
			found[String(id)] = true
		for id in d.get("opened", []):
			opened[String(id)] = true


func count_found() -> int:
	var n := 0
	for pl in places():
		if pl.kind != "camp" and found.has(pl.id):
			n += 1
	return n


func count_total() -> int:
	return places().filter(func(p): return p.kind != "camp").size()


# ---------------------------------------------------------------- map

func map_markers() -> Array:
	var m: Array = []
	for pl in places():
		if pl.kind == "camp":
			m.append([pl.pos, "T", Color("ef6c00"), "camp"])
		elif found.has(pl.id):
			m.append([pl.pos, "*", Color("00bcd4") if not opened.has(pl.id) else Color("607d8b"), "place"])
	return m


# ---------------------------------------------------------------- context button

func _near_point(p, r := 2.4) -> bool:
	if p == null:
		return false
	var pp: Vector3 = main.player.global_position
	return Vector2(p.x - pp.x, p.z - pp.z).length() < r and absf(p.y - pp.y) < 3.5


func context_label() -> String:
	for pl in places():
		if Vector2(pl.pos.x - main.player.global_position.x, pl.pos.z - main.player.global_position.z).length() > pl.r + 10.0:
			continue
		if pl.kind == "camp":
			if _near_point(pl.tent, 2.6):
				return "SLEEP"
			if _near_point(pl.fire, 2.6):
				return "COOK $3"
		elif not opened.has(pl.id) and _near_point(pl.stash, 2.0):
			return "OPEN"
	return ""


func activate() -> bool:
	for pl in places():
		if Vector2(pl.pos.x - main.player.global_position.x, pl.pos.z - main.player.global_position.z).length() > pl.r + 10.0:
			continue
		if pl.kind == "camp":
			if _near_point(pl.tent, 2.6):
				_sleep_menu(pl)
				return true
			if _near_point(pl.fire, 2.6):
				if main.money < 3:
					main.ui.toast("Not enough money")
				else:
					main.money += 2          # eat_meal takes $5; a campfire meal costs $3
					main.player.eat_meal()
					main.ui.toast("Cooked a meal on the fire")
				return true
		elif not opened.has(pl.id) and _near_point(pl.stash, 2.0):
			_open_stash(pl)
			return true
	return false


func _sleep_menu(pl: Dictionary) -> void:
	main.dialog.open(pl.name, [
		{"label": "Sleep in the tent", "sub": "Until morning. Restores health and energy, then saves", "call": func():
			main.dialog.close()
			sleep_until_morning()},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], "A quiet spot to rest away from home.")


func sleep_until_morning() -> void:
	main.sky.set_hour(7.0)
	main.player.health = 100.0
	main.life.energy = 100.0
	main.save_now(false)
	main.ui.toast("Good morning!")


func _open_stash(pl: Dictionary) -> void:
	var loot: Array = LOOT.get(pl.kind, [500, "", 0, false, false])
	opened[pl.id] = true
	var msg := "Found +$%d" % loot[0]
	main.money += int(loot[0])
	if loot[1] != "":
		main.player.give_weapon(loot[1], int(loot[2]))
		msg += ", %s" % W.DATA[loot[1]].name
	if loot[3]:
		main.player.armor = 100.0
		msg += ", armour"
	if loot[4]:
		for p in places():
			found[p.id] = true
		msg += " - every special place is now on your map"
	main.ui.toast(msg)
	if _crates.has(pl.id) and is_instance_valid(_crates[pl.id]):
		_crates[pl.id].queue_free()
		_crates.erase(pl.id)
	main.save_now(false)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if main == null or main.in_menu or main.player == null:
		return
	_t += delta
	if _t < 0.4:
		return
	_t = 0.0
	var pp: Vector3 = main.player.global_position
	var now_inside := ""
	for pl in places():
		var d := Vector2(pl.pos.x - pp.x, pl.pos.z - pp.z).length()
		# Discovery.
		if d < pl.r + 30.0 and not found.has(pl.id):
			found[pl.id] = true
			if pl.kind == "camp":
				main.ui.toast("Campsite: cook and sleep here")
			else:
				main.ui.toast("Discovered: %s  (%d / %d)" % [pl.name, count_found(), count_total()])
		# Name sign.
		var want_sign := d < 220.0
		if want_sign and not _signs.has(pl.id):
			var front: Vector3 = pl.front
			var sp: Vector3 = pl.pos + front * (pl.r * 0.75 + 2.0) + Vector3.UP * 3.2
			sp.y = main.terrain.height(sp.x, sp.z) + 3.2
			var l := Signs.on_wall(main, pl.name.to_upper(), sp, front, 1.0 if pl.r > 20.0 else 0.7, Color("ffe082"))
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_signs[pl.id] = l
		elif not want_sign and _signs.has(pl.id):
			_signs[pl.id].queue_free()
			_signs.erase(pl.id)
		# Stash crate.
		if pl.stash != null and not opened.has(pl.id):
			var want := d < 120.0
			if want and not _crates.has(pl.id):
				var mi := MeshInstance3D.new()
				mi.mesh = _crate_mesh
				main.add_child(mi)
				mi.global_position = pl.stash
				mi.rotation.y = pl.yaw
				_crates[pl.id] = mi
			elif not want and _crates.has(pl.id):
				_crates[pl.id].queue_free()
				_crates.erase(pl.id)
		# Guards.
		if GUARDS.has(pl.kind):
			_update_guards(pl, d)
		# Restricted areas.
		if RESTRICTED.has(pl.kind) and d < pl.r - 4.0:
			now_inside = pl.id
			if _inside != pl.id:
				main.ui.toast("Restricted area: %s!" % pl.name)
				if main.npcs.wanted < RESTRICTED[pl.kind]:
					main.npcs.set_wanted(RESTRICTED[pl.kind])
				for g in _guards.get(pl.id, []):
					if is_instance_valid(g) and not g.is_dead():
						g.attack(main.player)
	_inside = now_inside


func _update_guards(pl: Dictionary, d: float) -> void:
	var g: Array = GUARDS[pl.kind]
	if d > 300.0:
		_away[pl.id] = true
	if d < 95.0 and (not _guards.has(pl.id) or _away.get(pl.id, false)):
		_away[pl.id] = false
		var list: Array = []
		var b := Basis(Vector3.UP, pl.yaw)
		var gang: int = randi() % main.world.GANGS.size()
		for i in int(g[1]):
			var a: float = float(i) / float(g[1]) * TAU
			var local := Vector3(cos(a) * pl.r * 0.45, 0, sin(a) * pl.r * 0.45 - pl.r * 0.2)
			if pl.kind in ["palace", "lab", "military"]:
				local = Vector3(-6.0 + i * 4.0, 0, -pl.r * 0.55)     # at the gate
			var p: Vector3 = pl.pos + b * local
			p.y = main.terrain.height(p.x, p.z) + 0.3
			var kind := "gang" if g[0] == "gang" else "cop"
			var over := {}
			if g[0] == "soldier":
				over = {"shirt": Color("556b2f"), "pants": Color("3b4a24"), "hair_style": 2}
			elif g[0] == "security":
				over = {"shirt": Color("263238"), "pants": Color("212121"), "hair_style": 2}
			var n = main.npcs.spawn(kind, p, gang, g[2][i % g[2].size()], over)
			n.state = "guard"
			n.facing = pl.yaw + PI
			n.set_meta("home", p)
			n.roam_center = p
			n.roam_r = 6.0
			list.append(n)
		_guards[pl.id] = list
	# Hostile guards notice you up close.
	if g[3] and d < pl.r + 25.0:
		for n in _guards.get(pl.id, []):
			if is_instance_valid(n) and n.state == "guard" and n.global_position.distance_to(main.player.global_position) < 32.0 and not main.player.is_dead():
				n.attack(main.player)
