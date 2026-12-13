# Everyday life: homes to buy, shops, food, reputation, and (optional) hunger
# and energy. Also decides what the context button does near these places.
extends Node

const MB = preload("res://scripts/mesh_builder.gd")
const W = preload("res://scripts/weapons.gd")

var main
var hunger := 100.0
var energy := 100.0
var reputation := 0
var homes: Array = []          # {id, name, price, door: Vector3, owned}
var shops: Array = []          # {type, name, door: Vector3}
var food: Array = []           # Vector3 stand points for food stalls
var _signs := {}               # home id -> sign node
var _starve_t := 0.0

const GUNS := [
	["bat", "Baseball bat", 100],
	["pistol", "Pistol + 24 rounds", 500],
	["shotgun", "Shotgun + 10 shells", 1200],
	["smg", "SMG + 60 rounds", 1500],
	["rifle", "Rifle + 60 rounds", 3000],
]


func setup() -> void:
	var t = main.terrain
	var w = main.world
	# Homes for sale around the island.
	var gc: Vector3 = w.block_center_of(w.GARAGE_BLOCK)
	_add_home("loft", "City Loft (by the garage)", 2500, gc + Vector3(-10, 0.1, -4.6))
	var targets := [
		["suburb", "Suburb House", 12000, Vector2(0, t.city_half + 260.0), ["house"]],
		["harbor", "Harbor Point Apartment", 15000, _village_pos("Harbor Point"), ["house"]],
		["pinewood", "Pinewood Cabin", 18000, _village_pos("Pinewood"), ["house", "cabin"]],
		["farm", "Millbrook Farmhouse", 22000, _village_pos("Millbrook"), ["farmhouse"]],
		["ranch", "Oasis Desert Ranch", 28000, _village_pos("Oasis Springs"), ["adobe"]],
		["chalet", "Frostpeak Ski Chalet", 35000, _village_pos("Frostpeak Lodge"), ["cabin"]],
		["villa", "Sunny Bay Beach Villa", 45000, _village_pos("Sunny Bay"), ["house"]],
	]
	for tg in targets:
		var best = null
		var bd := INF
		for hd in t.houses:
			if not (hd[4] in tg[4]):
				continue
			var d: float = Vector2(hd[0].x, hd[0].z).distance_to(tg[3])
			if d < bd:
				bd = d
				best = hd
		if best != null:
			_add_home(tg[0], tg[1], tg[2], _door(best))
	# Shops: two in the city next to the start, plus every town shop.
	for sf in w.shop_fronts:
		shops.append({"type": sf.type, "name": "Bullseye Guns" if sf.type == "gun" else "Threads Clothing", "door": sf.door})
	var n := 0
	for hd in t.houses:
		if hd[4] == "shop":
			var typ := "gun" if n % 2 == 0 else "clothes"
			shops.append({"type": typ, "name": "Town Gun Store" if typ == "gun" else "Town Outfitters", "door": _door(hd)})
			n += 1
		elif hd[4] in ["kiosk", "stall"]:
			food.append(_door(hd))
	for k in w.kiosks:
		food.append(k)


func _village_pos(name: String) -> Vector2:
	for v in main.terrain.villages:
		if v.name == name:
			return v.pos
	return Vector2.ZERO


func _door(hd: Array) -> Vector3:
	var bas := Basis(Vector3.UP, hd[1])
	var sz: Vector3 = hd[3]
	var p: Vector3 = hd[0] + bas * Vector3(0, 0, -(sz.z / 2.0 + 1.6))
	p.y = main.terrain.height(p.x, p.z) + 0.1
	return p


func _add_home(id: String, name: String, price: int, door: Vector3) -> void:
	homes.append({"id": id, "name": name, "price": price, "door": door, "owned": false})


func owned_homes() -> Array:
	return homes.filter(func(h): return h.owned)


# ---------------------------------------------------------------- context button

func _near(list: Array, key: String, r := 2.6):
	var pp: Vector3 = main.player.global_position
	for it in list:
		var p: Vector3 = it[key] if key != "" else it
		if Vector2(p.x - pp.x, p.z - pp.z).length() < r and absf(p.y - pp.y) < 3.0:
			return it
	return null


func context_label() -> String:
	var h = _near(homes, "door")
	if h != null:
		return "HOME" if h.owned else "BUY $%s" % _short(h.price)
	var s = _near(shops, "door")
	if s != null:
		return "SHOP"
	if _near(food, "") != null:
		return "EAT $5"
	return ""


func _short(v: int) -> String:
	return "%dK" % int(v / 1000) if v >= 1000 else str(v)


# Returns true if it handled the context button.
func activate() -> bool:
	var h = _near(homes, "door")
	if h != null:
		if h.owned:
			_home_menu(h)
		else:
			_buy_menu(h)
		return true
	var s = _near(shops, "door")
	if s != null:
		if s.type == "gun":
			_gun_shop(s)
		else:
			main.avatar.open(s.name, 50, Callable())
		return true
	if _near(food, "") != null:
		main.player.eat_meal()
		return true
	return false


func _buy_menu(h: Dictionary) -> void:
	main.dialog.open(h.name, [
		{"label": "Buy for $%d" % h.price, "enabled": main.money >= h.price, "color": Color("2e7d32"), "call": func():
			main.money -= h.price
			h.owned = true
			_update_sign(h)
			main.dialog.close()
			main.ui.toast("You bought %s!" % h.name)
			main.save_now(false)},
		{"label": "Not now", "call": func(): main.dialog.close()},
	], "Your own place: sleep here, change outfits, save.\nYou have $%d." % main.money)


func _home_menu(h: Dictionary) -> void:
	main.dialog.open(h.name, [
		{"label": "Sleep until morning", "sub": "Restores health and energy, then saves", "call": func():
			main.dialog.close()
			main.sky.set_hour(7.0)
			main.player.health = 100.0
			energy = 100.0
			main.save_now(false)
			main.ui.toast("Good morning!")},
		{"label": "Wardrobe", "sub": "Change your look for free", "call": func(): main.avatar.open("Wardrobe", 0, Callable())},
		{"label": "Save game", "call": func():
			main.dialog.close()
			main.save_now(true)},
		{"label": "Leave", "call": func(): main.dialog.close()},
	], "Welcome home.")


func _gun_shop(s: Dictionary) -> void:
	var rows: Array = []
	var p = main.player
	for g in GUNS:
		var id: String = g[0]
		var price: int = g[2]
		var have: bool = p.ammo.has(id)
		var label: String = g[1]
		if have and id != "bat":
			label = W.DATA[id].name + " ammo"
			price = maxi(60, int(price / 5))
		elif have:
			continue
		rows.append({"label": label, "value": "$%d" % price, "enabled": main.money >= price, "call": func():
			main.money -= price
			p.give_weapon(id, int(W.DATA[id].get("pickup", 0)))
			main.ui.toast("Bought %s" % W.DATA[id].name)
			_gun_shop(s)})
	rows.append({"label": "Body armour", "value": "$250", "enabled": main.money >= 250 and p.armor < 100.0, "call": func():
		main.money -= 250
		p.armor = 100.0
		main.ui.toast("Armour on")
		_gun_shop(s)})
	main.dialog.open(s.name, rows, "You have $%d." % main.money)


# ---------------------------------------------------------------- signs + needs

func _update_sign(h: Dictionary) -> void:
	if _signs.has(h.id) and is_instance_valid(_signs[h.id]):
		_signs[h.id].queue_free()
	var mb := MB.new()
	var col := Color("2e7d32") if h.owned else Color("f1c40f")
	mb.add_box(Vector3(0, 0.7, 0), Vector3(0.1, 1.4, 0.1), Color("5d4037"))
	mb.add_box(Vector3(0, 1.5, 0), Vector3(1.2, 0.7, 0.08), col)
	mb.add_box(Vector3(0, 1.5, 0.05), Vector3(0.9, 0.12, 0.02), Color("ffffff"))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MB.vc_material())
	main.add_child(mi)
	mi.global_position = (h.door as Vector3) + Vector3(1.6, -0.1, 0)
	_signs[h.id] = mi


func _process(delta: float) -> void:
	if main.in_menu:
		return
	# For-sale / home signs appear when you are near.
	var pp: Vector3 = main.player.global_position
	for h in homes:
		var near: bool = (h.door as Vector3).distance_to(pp) < 200.0
		var has: bool = _signs.has(h.id) and is_instance_valid(_signs[h.id])
		if near and not has:
			_update_sign(h)
		elif not near and has:
			_signs[h.id].queue_free()
			_signs.erase(h.id)
	if not main.settings.needs or main.player.is_dead():
		return
	hunger = maxf(0.0, hunger - delta * 100.0 / 1200.0)
	var rest: bool = main.player.is_sitting()
	energy = clampf(energy + delta * (100.0 / 300.0 if rest else -100.0 / 1800.0), 0.0, 100.0)
	if hunger <= 0.0:
		_starve_t += delta
		if _starve_t > 5.0:
			_starve_t = 0.0
			main.player.take_damage(1.0)


func on_ate() -> void:
	hunger = minf(100.0, hunger + 40.0)


func to_save() -> Dictionary:
	var owned: Array = []
	for h in homes:
		if h.owned:
			owned.append(h.id)
	return {"homes": owned, "rep": reputation, "hunger": hunger, "energy": energy}


func from_save(d) -> void:
	reset()
	if not (d is Dictionary):
		return
	reputation = int(d.get("rep", 0))
	hunger = float(d.get("hunger", 100.0))
	energy = float(d.get("energy", 100.0))
	var owned = d.get("homes", [])
	for h in homes:
		h.owned = owned is Array and h.id in owned


func reset() -> void:
	reputation = 0
	hunger = 100.0
	energy = 100.0
	for h in homes:
		h.owned = false
	for id in _signs.keys():
		if is_instance_valid(_signs[id]):
			_signs[id].queue_free()
	_signs.clear()
