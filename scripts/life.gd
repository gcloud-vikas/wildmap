# Everyday life: homes to buy, shops, food, reputation, and (optional) hunger
# and energy. Also decides what the context button does near these places.
extends Node

const MB = preload("res://scripts/mesh_builder.gd")
const W = preload("res://scripts/weapons.gd")
const Signs = preload("res://scripts/signs.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

var main
var hunger := 100.0
var energy := 100.0
var bladder := 0.0             # 0 empty .. 100 really need to go
var gym_member := false
var _gym_day := -1
var _pee_warn_t := 0.0
var reputation := 0
var homes: Array = []          # {id, name, price, door: Vector3, owned}
var shops: Array = []          # {type, name, door: Vector3}
var food: Array = []           # Vector3 stand points for food stalls
var food_centers: Array = []   # counter centre of each stall (the vendor stands behind it)
var _vendors := {}             # food index -> humanoid
var _labels := {}              # key -> Label3D shown near the player
var _signs := {}               # home id -> sign node
var _starve_t := 0.0
var _warn_t := 0.0
var fridge := 0                # meals stored in your fridge at home
var outfits: Array = []        # saved outfits (avatar index dicts)
var swim_outfit := {}          # the saved outfit you swim in ({} = the default swimwear)
var furniture := {}            # home id -> furniture level (0..3)
const MAX_OUTFITS := 8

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
	_add_home("loft", "City Loft (by the garage)", 1200, gc + Vector3(-10, 0.1, -4.6), Vector3.BACK)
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
			# a home you can walk up to: level door, no cliff or water
			# between it and the road (otherwise only as a last resort)
			if not _walkable_home(hd):
				d += 100000.0
			if d < bd:
				bd = d
				best = hd
		if best != null:
			_add_home(tg[0], tg[1], tg[2], _door(best), Basis(Vector3.UP, best[1]) * Vector3(0, 0, -1))
	# Shops: two in the city next to the start, plus every town shop.
	var city_names := {"gun": "Bullseye Guns", "clothes": "Threads Clothing", "cafe": "Bean & Brew Cafe", "mall": "Wildmap Mall", "pub": "The Rusty Anchor Pub", "boutique": "Untitled Needleworks", "life": "Wildmap Life"}
	for sf in w.shop_fronts:
		shops.append({"type": sf.type, "name": city_names.get(sf.type, "Shop"), "door": sf.door, "front": sf.normal})
	var n := 0
	var town_types := ["gun", "cafe", "clothes", "cafe"]
	var town_names := {"gun": "Town Gun Store", "clothes": "Town Outfitters", "cafe": "Town Cafe"}
	for hd in t.houses:
		if hd[4] == "shop":
			var typ: String = town_types[n % town_types.size()]
			shops.append({"type": typ, "name": town_names[typ], "door": _door(hd), "hd": hd, "front": Basis(Vector3.UP, hd[1]) * Vector3(0, 0, -1)})
			n += 1
		elif hd[4] in ["kiosk", "stall"]:
			food.append(_door(hd))
			food_centers.append(hd[0])
	for i in w.kiosks.size():
		food.append(w.kiosks[i])
		food_centers.append(w.kiosk_centers[i])


	_find_fish_spots()
	_build_public_toilets()
	_build_changing_rooms()


# ---------------------------------------------------------------- public toilets
# Small WC blocks: in the city parks, at fuel stations and in every village.
# On the map as "WC"; walk up and tap RESTROOM.
var toilets: Array = []          # door points
var changing_rooms: Array = []   # door points of beach / riverside changing huts


func _build_public_toilets() -> void:
	var t = main.terrain
	var w = main.world
	var spots: Array = []         # [ground point, facing]
	for idx in w.blocks:
		var bl: Dictionary = w.blocks[idx]
		if bl.park:
			var c: Vector3 = bl.center
			spots.append([c + Vector3(w.BLOCK / 2.0 - 5.0, 0, w.BLOCK / 2.0 - 5.0), Vector3(-1, 0, 0)])
	for fs in t.fuel_stations:
		spots.append([fs, Vector3.ZERO])
	for v in t.villages:
		spots.append([Vector3(v.pos.x, 0, v.pos.y), Vector3.ZERO])
	var root := Node3D.new()
	root.name = "PublicToilets"
	add_child(root)
	var MBs = preload("res://scripts/mesh_builder.gd")
	var mb = MBs.new()
	var body := StaticBody3D.new()
	root.add_child(body)
	for sp in spots:
		var p: Vector3 = sp[0]
		var face: Vector3 = sp[1]
		var in_city: bool = absf(p.x) < t.city_half and absf(p.z) < t.city_half
		if not in_city:
			# a free spot near it: off the road, away from buildings, dry
			var found := false
			for tries in 40:
				var ang := tries * 0.785 + 0.3
				var r := 14.0 + tries * 1.5
				var q := p + Vector3(cos(ang), 0, sin(ang)) * r
				if t.is_water(q.x, q.z) or t.on_road(q.x, q.z) or t.on_road(q.x + 3.0, q.z) or t.on_road(q.x - 3.0, q.z):
					continue
				var clear := true
				var gk := Vector2i(floori(q.x / t.CHUNK), floori(q.z / t.CHUNK))
				for hi in t._house_grid.get(gk, []):
					var hd: Array = t.houses[hi]
					var hp: Vector3 = hd[0]
					if Vector2(hp.x - q.x, hp.z - q.z).length() < maxf(hd[3].x, hd[3].z) * 0.6 + 4.0:
						clear = false
						break
				# level ground under the hut and at its door, so it never
				# hangs off a slope or sits in a hole
				if clear:
					var fc := p - q
					fc.y = 0
					fc = fc.normalized() if fc.length() > 0.1 else Vector3.BACK
					var h0: float = t.ground_height(q.x, q.z)
					for o in [Vector3(1.6, 0, 1.6), Vector3(-1.6, 0, 1.6), Vector3(1.6, 0, -1.6), Vector3(-1.6, 0, -1.6), fc * 2.4, fc * 4.0]:
						if absf(t.ground_height(q.x + o.x, q.z + o.z) - h0) > 0.6 or t.is_water(q.x + o.x, q.z + o.z):
							clear = false
							break
				if clear:
					p = q
					found = true
					break
			if not found:
				continue
			# door toward the nearest road (or the spot it belongs to)
			face = (sp[0] - p)
			face.y = 0
			face = face.normalized() if face.length() > 0.1 else Vector3.BACK
		p.y = t.ground_height(p.x, p.z)
		var yaw := atan2(-face.x, -face.z)
		var bas := Basis(Vector3.UP, yaw)
		mb.add_box(p + Vector3.UP * 1.3, Vector3(2.6, 2.6, 2.2), Color("e3f2fd"), bas)
		mb.add_box(p + Vector3.UP * -0.45, Vector3(2.8, 1.0, 2.4), Color("9e9e9e"), bas)   # plinth: no gap under it
		mb.add_box(p + Vector3.UP * 2.68, Vector3(2.9, 0.16, 2.5), Color("1565c0"), bas)
		mb.add_box(p + bas * Vector3(0, 1.0, -1.11), Vector3(0.9, 2.0, 0.04), Color("42a5f5"), bas)
		mb.add_box(p + bas * Vector3(0, 2.25, -1.12), Vector3(1.4, 0.4, 0.04), Color("0d47a1"), bas)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.6, 2.6, 2.2)
		cs.shape = bx
		cs.transform = Transform3D(bas, p + Vector3.UP * 1.3)
		body.add_child(cs)
		var sign := Label3D.new()
		sign.text = "WC"
		sign.font_size = 72
		sign.pixel_size = 0.006
		sign.modulate = Color.WHITE
		sign.outline_size = 0
		sign.transform = Transform3D(bas.rotated(Vector3.UP, PI), p + bas * Vector3(0, 2.25, -1.15))
		root.add_child(sign)
		toilets.append(p + bas * Vector3(0, 0.1, -2.4))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MBs.vc_material())
	root.add_child(mi)

func _walkable_home(hd: Array) -> bool:
	var t = main.terrain
	var door := _door(hd)
	var fr: Vector3 = Basis(Vector3.UP, hd[1]) * Vector3(0, 0, -1)
	var a := door + fr * 1.6
	var ga: float = t.ground_height(a.x, a.z)
	if absf(door.y - ga) > 0.9:
		return false
	var rp := nearest_road_point(a)
	var dist := Vector2(rp.x - a.x, rp.z - a.z).length()
	var n := maxi(int(dist), 1)
	var prev := ga
	for k in range(1, n + 1):
		var q := a.lerp(rp, float(k) / n)
		var h: float = t.ground_height(q.x, q.z)
		if absf(h - prev) / (dist / n) > 1.2:
			return false
		if t.is_water(q.x, q.z) and not t.on_road(q.x, q.z):
			return false
		prev = h
	return true


func nearest_road_point(p: Vector3) -> Vector3:
	var best := p
	var bd := INF
	for r in main.terrain.roads:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var u := clampf(Vector2(p.x - a.x, p.z - a.z).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var c := a.lerp(b, u)
		var d := Vector2(c.x - p.x, c.z - p.z).length_squared()
		if d < bd:
			bd = d
			best = c
	return best


# ---------------------------------------------------------------- changing rooms
# Little huts where people swim and picnic: Paradise Beach, the seaside
# villages' beaches and every campsite. Change into swimwear there (and back).
func _build_changing_rooms() -> void:
	var t = main.terrain
	var seeds: Array = []      # [point, toward (door faces it)]
	for pl in t.places:
		if pl.kind == "tourist":
			var b := Basis(Vector3.UP, pl.yaw)
			seeds.append([pl.pos + b * Vector3(-30, 0, -4), pl.pos])
			seeds.append([pl.pos + b * Vector3(30, 0, -4), pl.pos])
		elif pl.kind == "camp":
			seeds.append([pl.pos, pl.pos])
	for v in t.villages:
		if (v.sea as Vector2).length() > 0.5:
			var c: Vector2 = v.pos + v.sea * 26.0
			seeds.append([Vector3(c.x, 0, c.y), Vector3(c.x, 0, c.y) + Vector3(v.sea.x, 0, v.sea.y) * 20.0])
	var root := Node3D.new()
	root.name = "ChangingRooms"
	add_child(root)
	var MBs = preload("res://scripts/mesh_builder.gd")
	var mb = MBs.new()
	var body := StaticBody3D.new()
	root.add_child(body)
	for sd in seeds:
		var p0: Vector3 = sd[0]
		var p = null
		for tries in 48:
			var ang := tries * 0.785 + 0.6
			var r := 6.0 + tries * 1.2
			var q: Vector3 = p0 + Vector3(cos(ang), 0, sin(ang)) * r
			if t.is_water(q.x, q.z) or t.on_road(q.x, q.z) or t.ground_height(q.x, q.z) < t.SEA + 0.4:
				continue
			var clear := true
			var gk := Vector2i(floori(q.x / t.CHUNK), floori(q.z / t.CHUNK))
			for hi in t._house_grid.get(gk, []):
				var hd: Array = t.houses[hi]
				if Vector2(hd[0].x - q.x, hd[0].z - q.z).length() < maxf(hd[3].x, hd[3].z) * 0.6 + 3.5:
					clear = false
					break
			for wc in toilets + changing_rooms:
				if Vector2(wc.x - q.x, wc.z - q.z).length() < 7.0:
					clear = false
			if t.place_at(q, 2.0) != null and not (t.place_at(q, 2.0).kind in ["camp", "tourist"]):
				clear = false
			if not clear:
				continue
			var fc: Vector3 = (sd[1] as Vector3) - q
			fc.y = 0
			fc = fc.normalized() if fc.length() > 0.5 else Vector3.BACK
			var h0: float = t.ground_height(q.x, q.z)
			for o in [Vector3(1.4, 0, 1.4), Vector3(-1.4, 0, 1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, -1.4), fc * 2.2, fc * 3.6]:
				if absf(t.ground_height(q.x + o.x, q.z + o.z) - h0) > 0.5 or t.is_water(q.x + o.x, q.z + o.z):
					clear = false
					break
			if clear:
				p = q
				sd[1] = q + fc
				break
		if p == null:
			continue
		var pp: Vector3 = p
		var face: Vector3 = (sd[1] as Vector3) - pp
		face.y = 0
		face = face.normalized()
		pp.y = t.ground_height(pp.x, pp.z)
		var bas := Basis(Vector3.UP, atan2(-face.x, -face.z))
		# striped beach hut on a little base
		mb.add_box(pp + Vector3.UP * -0.4, Vector3(2.6, 1.0, 2.4), Color("9e9e9e"), bas)
		for k in 5:
			var cx := -0.96 + k * 0.48
			mb.add_box(pp + bas * Vector3(cx, 1.25, 0), Vector3(0.48, 2.5, 2.0), Color("fff3e0") if k % 2 == 0 else Color("4fc3f7"), bas)
		mb.add_box(pp + Vector3.UP * 2.6, Vector3(2.8, 0.2, 2.4), Color("ff7043"), bas)
		mb.add_box(pp + bas * Vector3(0, 1.0, -1.02), Vector3(0.9, 2.0, 0.04), Color("ff8a65"), bas)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.4, 2.5, 2.0)
		cs.shape = bx
		cs.transform = Transform3D(bas, pp + Vector3.UP * 1.25)
		body.add_child(cs)
		var sign := Label3D.new()
		sign.text = "CHANGING"
		sign.font_size = 56
		sign.pixel_size = 0.005
		sign.modulate = Color("37474f")
		sign.outline_size = 0
		sign.transform = Transform3D(bas.rotated(Vector3.UP, PI), pp + bas * Vector3(0, 2.25, -1.06))
		root.add_child(sign)
		changing_rooms.append(pp + bas * Vector3(0, 0.1, -2.0))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build(MBs.vc_material())
	root.add_child(mi)


func _changing_menu() -> void:
	var P = main.player
	var rows: Array = []
	if P.swim_changed:
		rows.append({"label": "Back into your clothes", "call": func():
			main.dialog.close()
			P.change_swimwear(false)
			main.ui.toast("Back in your clothes")})
	else:
		rows.append({"label": "Into swimwear", "sub": "Your swimwear choice from the home wardrobe, if you set one", "call": func():
			main.dialog.close()
			P.change_swimwear(true)
			main.ui.toast("Changed into swimwear")})
	main.dialog.open("Changing Room", rows)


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


func _add_home(id: String, name: String, price: int, door: Vector3, front: Vector3) -> void:
	homes.append({"id": id, "name": name, "price": price, "door": door, "owned": false, "front": front})


# Yard boards for every home (needs boards.setup() to have run).
func add_boards() -> void:
	var t = main.terrain
	for h in homes:
		var f: Vector3 = h.front
		var side := Vector3(-f.z, 0, f.x)
		var p: Vector3 = (h.door as Vector3) + f * 1.4 + side * 2.6
		p.y = t.ground_height(p.x, p.z) if h.id != "loft" else (h.door as Vector3).y - 0.1
		main.boards.add("home_" + h.id, p, f, "", "", 1.6, 0.8, 0.9)
		_update_sign(h)
	# Town shop names on their fronts.
	for s in shops:
		if s.has("hd"):
			main.boards.set_text("shop_%s" % str(s.hd[0]), s.name.to_upper())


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


# Everything you can do where you stand, best first: [[label, callable], ...].
# Each one gets its own button, so a friend standing by the mall door doesn't
# hide the MALL button.
func actions() -> Array:
	var out: Array = []
	var st: String = main.story.context_label()
	if st != "":
		out.append([st, func(): main.story.activate()])
	if main.interiors.inside():
		var il: String = main.interiors.context_label()
		if il != "":
			out.append([il, func(): main.interiors.activate()])
		var ipc: String = main.people.context_label()
		if ipc != "":
			out.append([ipc, func(): main.people.activate()])
		return out
	if fish_label() != "":
		out.append([fish_label(), func(): _fish()])
	var h = _near(homes, "door")
	if h != null:
		var hh: Dictionary = h
		out.append(["HOME" if hh.owned else "BUY $%s" % _short(hh.price), func():
			if hh.owned:
				main.interiors.enter("home", hh.door, hh.front, {"id": hh.id, "name": hh.name})
			else:
				_buy_menu(hh)])
	var s = _near(shops, "door")
	if s != null:
		var ss: Dictionary = s
		out.append([{"cafe": "CAFE", "mall": "MALL", "pub": "PUB"}.get(ss.type, "SHOP"), func():
			main.interiors.enter(ss.type, ss.door, ss.get("front", Vector3.BACK), {"name": ss.name})])
	if _near([main.world.hospital_point], "", 3.0) != null:
		out.append(["HOSPITAL", func(): main.interiors.enter("hospital", main.world.hospital_point, Vector3.BACK, {"name": "Wildmap Hospital"})])
	var pc: String = main.people.context_label()
	if pc != "":
		out.append([pc, func(): main.people.activate()])
	if main.net.online() and main.net.nearest_player() >= 0:
		out.append(["PLAYER", func(): main.net.player_menu(main.net.nearest_player())])
	out.append_array(main.landmarks.actions())
	if main.party.context_label() != "":
		out.append(["DANCE", func(): main.party.activate()])
	if _near(food, "") != null:
		out.append(["EAT $5", func(): main.player.eat_meal()])
	if _near(toilets, "", 2.6) != null:
		out.append(["RESTROOM", func(): use_toilet()])
	if _near(changing_rooms, "", 2.6) != null:
		out.append(["CHANGE", func(): _changing_menu()])
	var pl: String = main.places.context_label()
	if pl != "":
		out.append([pl, func(): main.places.activate()])
	return out


func context_label() -> String:
	var st: String = main.story.context_label()
	if st != "":
		return st
	if main.interiors.inside():
		var il: String = main.interiors.context_label()
		return il if il != "" else main.people.context_label()
	var fish := fish_label()
	if fish != "":
		return fish
	var h = _near(homes, "door")
	if h != null:
		return "HOME" if h.owned else "BUY $%s" % _short(h.price)
	var s = _near(shops, "door")
	if s != null:
		return {"cafe": "CAFE", "mall": "MALL", "pub": "PUB"}.get(s.type, "SHOP")
	if _near([main.world.hospital_point], "", 3.0) != null:
		return "HOSPITAL"
	var pc: String = main.people.context_label()
	if pc != "":
		return pc
	if main.net.online() and main.net.nearest_player() >= 0:
		return "PLAYER"
	if main.party.context_label() != "":
		return "DANCE"
	if _near(food, "") != null:
		return "EAT $5"
	return main.places.context_label()


func _short(v: int) -> String:
	return "%dK" % int(v / 1000) if v >= 1000 else str(v)


# Returns true if it handled the context button.
func activate() -> bool:
	var acts := actions()
	if not acts.is_empty():
		acts[0][1].call()
		return true
	return false


func _activate_old() -> bool:
	if main.story.activate():
		return true
	if main.interiors.inside():
		return main.interiors.activate() or main.people.activate()
	if fish_label() != "":
		_fish()
		return true
	var h = _near(homes, "door")
	if h != null:
		if h.owned:
			main.interiors.enter("home", h.door, h.front, {"id": h.id, "name": h.name})
		else:
			_buy_menu(h)
		return true
	var s = _near(shops, "door")
	if s != null:
		main.interiors.enter(s.type, s.door, s.get("front", Vector3.BACK), {"name": s.name})
		return true
	if _near([main.world.hospital_point], "", 3.0) != null:
		main.interiors.enter("hospital", main.world.hospital_point, Vector3.BACK, {"name": "Wildmap Hospital"})
		return true
	if main.people.activate():
		return true
	if main.net.online() and main.net.nearest_player() >= 0:
		main.net.player_menu(main.net.nearest_player())
		return true
	if main.party.activate():
		return true
	if _near(food, "") != null:
		main.player.eat_meal()
		return true
	return main.places.activate()


func _buy_menu(h: Dictionary) -> void:
	main.dialog.open(h.name, [
		{"label": "Buy for $%d" % h.price, "enabled": main.money >= h.price, "color": Color("2e7d32"), "call": func():
			main.money -= h.price
			h.owned = true
			_update_sign(h)
			main.dialog.close()
			main.ui.toast("You bought %s!" % h.name)
			main.save_now(false)
			main.people.scene("keys", "", [[1, "Here are your keys. %s is all yours." % h.name], [0, "My own place!"]])},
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
	if h.owned:
		main.boards.set_text("home_" + h.id, "MY HOME", Color("2e7d32"))
	else:
		main.boards.set_text("home_" + h.id, "FOR SALE $%s" % _commas(h.price), Color("e65100"))


# Everything the map should mark: [position, letter, colour, kind].
# Cached: the minimap asks every frame.
var _mk_cache: Array = []
var _mk_time := -10.0


func map_markers() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _mk_time < 0.5 and not _mk_cache.is_empty():
		return _mk_cache
	_mk_time = now
	_mk_cache = _build_markers()
	return _mk_cache


func _build_markers() -> Array:
	var m: Array = []
	var w = main.world
	m.append([w.hospital_point, "+", Color("e53935"), "hospital"])
	m.append([w.police_point, "P", Color("1e88e5"), "police"])
	m.append([w.garage_zone.get_center(), "Ga", Color("f9a825"), "garage"])
	for h in homes:
		m.append([h.door, "H", Color("43a047") if h.owned else Color("fdd835"), "home"])
	var icon := {"gun": ["G", Color("c62828")], "clothes": ["C", Color("8e24aa")], "cafe": ["Cf", Color("6d4c41")], "mall": ["M", Color("00838f")], "pub": ["Pb", Color("1b5e20")], "boutique": ["UN", Color("c77d2e")], "life": ["L", Color("2e7d32")]}
	for s in shops:
		var ic: Array = icon.get(s.type, ["S", Color.GRAY])
		m.append([s.door, ic[0], ic[1], s.type])
	for f in food:
		m.append([f, "F", Color("fb8c00"), "food"])
	for fsp in fish_spots:
		m.append([fsp, "Fi", Color("0288d1"), "fish"])
	for fs in main.terrain.fuel_stations:
		m.append([fs, "Fu", Color("e53935"), "fuel"])
	for wc in toilets:
		m.append([wc, "WC", Color("1565c0"), "toilet"])
	for cr in changing_rooms:
		m.append([cr, "CR", Color("ff7043"), "changing"])
	m.append_array(main.places.map_markers())
	var L = main.landmarks
	if L != null:
		if L.playhouse != null:
			m.append([L.playhouse.door, "VI", Color("7e57c2"), "playhouse"])
		if L.school != null:
			m.append([L.school.gate, "Sc", Color("c62828"), "school"])
	return m


func _process(delta: float) -> void:
	if main.in_menu:
		return
	# For-sale / home signs appear when you are near.
	var pp: Vector3 = main.player.global_position
	_update_labels_and_vendors(pp, delta)
	_update_refuel(pp, delta)
	_update_fishing(delta)
	if not main.settings.needs or main.player.is_dead():
		return
	hunger = maxf(0.0, hunger - delta * 100.0 / 1200.0)
	# About every 10 game hours (sooner after drinks).
	bladder = minf(100.0, bladder + delta * 100.0 / 600.0)
	if bladder >= 80.0 and not main.cutscene.playing:
		_pee_warn_t -= delta
		if _pee_warn_t <= 0.0:
			_pee_warn_t = 45.0
			main.ui.toast("You need the toilet! Public WCs are on the map (blue WC), or home, the mall, a café, the pub" if bladder >= 95.0 else "You'll need a toilet soon")
	var rest: bool = main.player.is_sitting()
	energy = clampf(energy + delta * (100.0 / 300.0 if rest else -100.0 / 1800.0), 0.0, 100.0)
	if hunger <= 0.0:
		# Starving: you get weaker (never below 20 health) and get a clear warning.
		_starve_t += delta
		if _starve_t > 5.0:
			_starve_t = 0.0
			if main.player.health > 20.0:
				main.player.health = maxf(20.0, main.player.health - 1.0)
		_warn_t -= delta
		if _warn_t <= 0.0:
			_warn_t = 30.0
			main.ui.toast("You're starving! Eat at a food stall, café or your fridge")
	elif hunger < 15.0:
		_warn_t -= delta
		if _warn_t <= 0.0:
			_warn_t = 60.0
			main.ui.toast("You're getting hungry - find some food")


func _label(key: String, want: bool, text: String, pos: Vector3, normal: Vector3, h: float, col: Color) -> void:
	var has: bool = _labels.has(key) and is_instance_valid(_labels[key])
	if want and not has:
		_labels[key] = Signs.on_wall(main, text, pos, normal, h, col)
		_labels[key].billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	elif want and has and _labels[key].text != text:
		_labels[key].text = text
	elif not want and has:
		_labels[key].queue_free()
		_labels.erase(key)


var _label_t := 0.0


func _update_labels_and_vendors(pp: Vector3, delta: float) -> void:
	for v in _vendors.values():
		if is_instance_valid(v):
			v.animate(delta)
	_label_t += delta
	if _label_t < 0.5:
		return
	_label_t = 0.0
	# Vendors behind food counters near the player.
	for i in food.size():
		var stand: Vector3 = food[i]
		var near: bool = stand.distance_to(pp) < 90.0
		var has: bool = _vendors.has(i) and is_instance_valid(_vendors[i])
		if near and not has:
			var c: Vector3 = food_centers[i]
			var dir: Vector3 = stand - c
			dir.y = 0.0
			dir = dir.normalized()
			var hm = Humanoid.new()
			main.add_child(hm)
			hm.build({"shirt": [Color("e74c3c"), Color("f1c40f"), Color("ecf0f1")][i % 3], "skin": [Color("f1c7a5"), Color("b07a52"), Color("8a5a3b")][i % 3], "hair_style": i % 3})
			hm.global_position = Vector3(c.x, c.y, c.z) - dir * 0.75
			hm.rotation.y = atan2(-dir.x, -dir.z)
			_vendors[i] = hm
		elif not near and has:
			_vendors[i].queue_free()
			_vendors.erase(i)
		if has and stand.distance_to(pp) < 6.0 and _vendors[i].overlay == "" and randf() < 0.1:
			_vendors[i].play("wave", 1.5)


var _fuel_msg := 0.0


# Stop under a fuel station canopy and the tank fills up ($1 per 4%).
func _update_refuel(pp: Vector3, delta: float) -> void:
	_fuel_msg -= delta
	if not main.settings.fuel or not main.player.is_driving():
		return
	var v = main.player.vehicle
	if v.get("fuel") == null or v.fuel >= 99.9 or v.linear_velocity.length() > 1.5:
		return
	for fs in main.terrain.fuel_stations:
		if Vector2(fs.x - pp.x, fs.z - pp.z).length() < 9.0:
			if main.money <= 0:
				if _fuel_msg <= 0.0:
					main.ui.toast("No money for fuel")
					_fuel_msg = 3.0
				return
			var add: float = minf(100.0 - v.fuel, 25.0 * delta)
			v.fuel += add
			_fuel_paid += add
			while _fuel_paid >= 4.0:
				_fuel_paid -= 4.0
				main.money -= 1
			if _fuel_msg <= 0.0:
				main.ui.toast("Filling up...")
				_fuel_msg = 3.0
			if v.fuel >= 99.9:
				main.ui.toast("Tank full")
			return


var _fuel_paid := 0.0


func _commas(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func on_ate() -> void:
	hunger = minf(100.0, hunger + 40.0)
	bladder = minf(100.0, bladder + 8.0)


func on_drink() -> void:
	bladder = minf(100.0, bladder + 15.0)


# A toilet visit: the door closes, a moment of black, a flush. That's all.
func use_toilet() -> void:
	main.dialog.close()
	if bladder < 15.0:
		main.ui.toast("You don't need to go right now")
		return
	# A short, decent scene: into the cubicle, the door shuts, a flush,
	# hands washed at the sink. (Just a blink if you're in a scene already.)
	if main.cutscene == null or main.cutscene.playing:
		main.interiors.fade(func():
			bladder = 0.0
			main.audio.ui("flush", -2.0)
			main.ui.toast("Much better"))
		return
	main.people.scene("toilet", "", [], func():
		bladder = 0.0
		main.ui.toast("Much better"))


func toilet_row() -> Dictionary:
	return {"label": "Use the restroom", "sub": "Bladder %d%%" % int(bladder), "call": use_toilet}


# Bladder too full: no sprinting until you find a toilet.
func too_full() -> bool:
	return main.settings.needs and bladder >= 100.0


# ---------------------------------------------------------------- gym

const GYM_FEE := 250


# Yoga studio (Wildmap Life, upstairs): a class calms you and gives energy.
func spa_menu() -> void:
	main.dialog.open("Serene Spa", [
		{"label": "Full body oil massage", "value": "$40", "sub": "An hour on the table: energy +50", "enabled": main.money >= 40, "call": func():
			main.money -= 40
			main.dialog.close()
			main.people.scene("spa_massage", "", [], func():
				energy = minf(100.0, energy + 50.0)
				main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
				main.ui.toast("Relaxed from head to toe. Energy +50"))},
		{"label": "Head and shoulder massage", "value": "$20", "sub": "Twenty minutes in the chair: energy +20", "enabled": main.money >= 20, "call": func():
			main.money -= 20
			main.dialog.close()
			main.people.scene("spa_shoulders", "", [], func():
				energy = minf(100.0, energy + 20.0)
				main.ui.toast("Shoulders loose again. Energy +20"))},
		{"label": "Close", "call": func(): main.dialog.close()},
	], "Massage oils, warm towels, soft music.")


func yoga_menu() -> void:
	main.dialog.open("Yoga Studio", [
		{"label": "Yoga class", "value": "$10", "sub": "An hour of stretching and calm: energy +30", "enabled": main.money >= 10, "call": func():
			main.money -= 10
			main.dialog.close()
			main.people.scene("yoga_class", "", [], func():
				energy = minf(100.0, energy + 30.0)
				main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
				main.papps.fitness = minf(100.0, main.papps.fitness + 1.0)
				main.ui.toast("Stretched and calm. Energy +30"))},
		{"label": "Close", "call": func(): main.dialog.close()},
	], "Classes every hour. Mats provided.")


func gym_menu() -> void:
	var rows: Array = []
	if not gym_member:
		rows.append({"label": "Join Iron Gym", "value": "$%d" % GYM_FEE, "sub": "Lifetime membership: workouts, classes, showers", "enabled": main.money >= GYM_FEE, "call": func():
			main.money -= GYM_FEE
			gym_member = true
			main.people.remember("Joined Iron Gym")
			main.ui.toast("Welcome to Iron Gym! Classes Tuesday and Thursday at 18:00")
			gym_menu()})
		rows.append({"label": "Day pass workout", "value": "$15", "enabled": main.money >= 15, "call": func():
			main.money -= 15
			_workout("solo")})
	else:
		var cls: bool = (main.game_day - 1) % 7 in [1, 3] and main.sky.hour >= 17.5 and main.sky.hour < 20.0
		rows.append({"label": "Weights", "sub": "Strength  ·  1 hour", "call": func(): _workout("weights")})
		rows.append({"label": "Treadmill", "sub": "Cardio  ·  1 hour", "call": func(): _workout("run")})
		rows.append({"label": "Group class" + (" (on now!)" if cls else ""), "sub": "Tue & Thu 18:00  ·  extra fitness, meet people", "enabled": cls, "call": func(): _workout("class")})
	rows.append({"label": "Showers", "sub": "Freshen up", "call": func():
		main.dialog.close()
		main.people.scene("shower", "", [], func():
			main.life.energy = minf(100.0, main.life.energy + 10.0))})
	rows.append(toilet_row())
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	var pa = main.papps
	main.dialog.open("Iron Gym", rows, "Fitness %d / 100   ·   Workouts %d" % [int(pa.fitness), pa.workouts] + ("   ·   Member" if gym_member else ""))


func _workout(kind: String) -> void:
	main.dialog.close()
	if energy < 15.0:
		main.ui.toast("Too tired to work out. Eat or rest first")
		return
	var pa = main.papps
	var first_today: bool = _gym_day != main.game_day
	_gym_day = main.game_day
	main.people.scene("gym_" + ("class" if kind == "class" else "weights" if kind == "weights" else "run"), "", [], func():
		main.sky.set_hour(fmod(main.sky.hour + 1.0, 24.0))
		var gain: float = (6.0 if kind == "class" else 4.0) * (1.0 if first_today else 0.35)
		pa.fitness = minf(100.0, pa.fitness + gain)
		pa.workouts += 1
		energy = maxf(0.0, energy - 20.0)
		hunger = maxf(0.0, hunger - 12.0)
		main.player.health = minf(100.0, main.player.health + 10.0)
		if pa.workouts == 1:
			main.people.remember("First workout at Iron Gym")
		main.ui.toast("Workout done! Fitness %d" % int(pa.fitness) + ("" if first_today else "  (less gain: you already trained today)")))


func to_save() -> Dictionary:
	var owned: Array = []
	for h in homes:
		if h.owned:
			owned.append(h.id)
	return {"homes": owned, "rep": reputation, "hunger": hunger, "energy": energy, "bladder": bladder, "gym": gym_member, "gym_day": _gym_day,
		"fridge": fridge, "outfits": outfits.duplicate(true), "furniture": furniture.duplicate(), "swim_outfit": swim_outfit.duplicate(true)}


func from_save(d) -> void:
	reset()
	if not (d is Dictionary):
		return
	reputation = int(d.get("rep", 0))
	hunger = float(d.get("hunger", 100.0))
	energy = float(d.get("energy", 100.0))
	bladder = float(d.get("bladder", 0.0))
	gym_member = bool(d.get("gym", false))
	_gym_day = int(d.get("gym_day", -1))
	fridge = int(d.get("fridge", 0))
	var of = d.get("outfits", [])
	if of is Array:
		outfits = of.duplicate(true)
	var so = d.get("swim_outfit", {})
	if so is Dictionary:
		swim_outfit = so.duplicate(true)
	var fu = d.get("furniture", {})
	if fu is Dictionary:
		for k in fu:
			furniture[String(k)] = int(fu[k])
	var owned = d.get("homes", [])
	for h in homes:
		h.owned = owned is Array and h.id in owned
		_update_sign(h)


# ---------------------------------------------------------------- fishing
var fish_spots: Array = []     # pier ends
var _fishing := 0              # 0 no, 1 waiting for a bite, 2 bite!
var _fish_t := 0.0
const FISH := [["Sardine", 8], ["Mackerel", 15], ["Sea bass", 30], ["Snapper", 45], ["Tuna", 90], ["Swordfish", 160], ["Old boot", 0]]


func _find_fish_spots() -> void:
	fish_spots.clear()
	var t = main.terrain
	for hd in t.houses:
		if hd[4] == "pier":
			var sz: Vector3 = hd[3]
			var e: Vector3 = hd[0] + Basis(Vector3.UP, hd[1]) * Vector3(0, 0, -sz.z + 7.0)
			e.y = t.SEA + 1.6
			fish_spots.append(e)


func fish_label() -> String:
	if main.player.is_driving() or main.interiors.inside():
		return ""
	if _fishing == 2:
		return "REEL IN!"
	if _fishing == 1:
		return "STOP FISHING"
	var pp: Vector3 = main.player.global_position
	for f in fish_spots:
		if (f as Vector3).distance_to(pp) < 6.0:
			return "FISH"
	return ""


func _fish() -> void:
	match _fishing:
		0:
			_fishing = 1
			_fish_t = randf_range(3.0, 9.0)
			main.player.human.hold("fish")
			main.ui.toast("Line's in the water... wait for a bite")
		1:
			_fishing = 0
			main.player.human.clear()
		2:
			_fishing = 0
			main.player.human.clear()
			var f: Array = FISH[randi() % FISH.size()]
			if f[1] == 0:
				main.ui.toast("You caught... an old boot.")
			else:
				main.money += int(f[1])
				if randf() < 0.3:
					fridge += 1
				main.ui.toast("Caught a %s! +$%d" % [f[0], f[1]])
				if f[1] >= 160:
					main.people.scene("big_catch", "", [[1, "Pull! PULL!"], [-1, "A swordfish! The biggest catch the pier has seen."]])
			if main.story != null:
				main.story.note("fish")
				main.story._bump("fish")


func _update_fishing(delta: float) -> void:
	if _fishing == 0:
		return
	if main.player.velocity.length() > 1.0 or main.player.is_driving():
		_fishing = 0
		main.player.human.clear()
		return
	_fish_t -= delta
	if _fishing == 1 and _fish_t <= 0.0:
		_fishing = 2
		_fish_t = 1.4
		main.ui.toast("BITE! Tap REEL IN!")
	elif _fishing == 2 and _fish_t <= 0.0:
		_fishing = 1
		_fish_t = randf_range(3.0, 9.0)
		main.ui.toast("It got away...")


func store_outfit(o: Dictionary) -> void:
	for x in outfits:
		if x == o:
			return
	outfits.append(o.duplicate())
	while outfits.size() > MAX_OUTFITS:
		outfits.pop_front()


func home_name(id: String) -> String:
	for h in homes:
		if h.id == id:
			return h.name
	return "Home"


func reset() -> void:
	fridge = 0
	outfits.clear()
	swim_outfit = {}
	furniture.clear()
	reputation = 0
	hunger = 100.0
	energy = 100.0
	bladder = 0.0
	gym_member = false
	_gym_day = -1
	for h in homes:
		h.owned = false
	for h in homes:
		_update_sign(h)
