# Avatar creator: pick skin, hair, clothes and build. Live preview on the player.
extends Node
const Tattoo = preload("res://scripts/tattoo.gd")

const SKINS := [Color("f6d7bd"), Color("f1c7a5"), Color("d9a77e"), Color("b07a52"), Color("8a5a3b"), Color("5e3b26")]
const HAIRS := [Color("1a120b"), Color("3b2414"), Color("6b4a2b"), Color("b8915a"), Color("d9c27a"), Color("a33a2a"), Color("777777"),
	Color("e8e4d8"), Color("7b1e3a"), Color("e57399"), Color("3f51b5"), Color("6a1b9a"), Color("00897b")]
const STYLES := ["Short", "Long", "Buzz", "Ponytail", "Bun", "Curly", "Mohawk", "Bob", "Wavy blowout", "Slicked back",
	"Big afro", "Long curly", "Long wavy", "Braids", "Pixie", "Side part", "Man bun", "Dreadlocks", "Undercut"]
const HAIR_TYPES := ["Straight", "Wavy", "Curly"]
const INTERESTS := ["Auto", "Men", "Women", "Everyone"]   # Auto = the opposite of your body
const BOTTOMS := ["Jeans / trousers", "Shorts", "Skirt", "Track pants", "Dhoti", "Swim shorts", "Denim shorts", "Sparkly skirt", "Board shorts", "Sarong", "Pencil skirt", "Leather mini skirt"]
const TOPS := ["T-shirt", "Shirt", "Hoodie", "Jacket", "Suit", "Kurta", "Tank top", "Dress", "Saree", "Swimwear", "Wetsuit", "Puffer jacket",
	"Open shirt", "Hawaiian shirt", "Crop top", "Party dress", "Jumpsuit", "Blazer", "One-piece swimsuit",
	"Bodycon mini dress", "Little black dress", "One-shoulder gown", "Backless evening dress", "Leather jacket", "Silk blouse", "Satin slip dress",
	"Open-collar tux", "Knit polo", "Linen shirt", "Gym tank", "High-waist bikini",
	"Pyjamas", "Nightgown", "Sleep tank & shorts", "Big sleep tee", "Cami & shorts", "Short nightie", "Tee & sleep shorts"]
const PATTERNS := ["Plain", "Stripes", "Flowers"]
# Untitled Needleworks: Vikas's fashion house. Every piece is made from his own
# drawing (docs/fashion/designs -> tools/fashion/fashion_import.py -> fashion/),
# worn over the body as its own layer, in any colour, and they mix freely:
# one per slot (hat, top, bottom, shoes, neck, wrist); a dress is top + bottom,
# the tuxedo is top + bottom + shoes. Sold only at the Needleworks store.
const Garment = preload("res://scripts/garment.gd")
const UN_ITEMS := [
	{"id": "f_halter_dress", "name": "Scarlet Halter Dress", "price": 220},
	{"id": "f_plunge_dress", "name": "Scarlet Plunge Dress", "price": 230},
	{"id": "f_kurti", "name": "Brocade Kurti", "price": 190},
	{"id": "f_crop_shirt", "name": "Cream Cropped Shirt", "price": 95},
	{"id": "f_crop_hoodie", "name": "Blush Cropped Hoodie", "price": 120},
	{"id": "f_crop_sweater", "name": "Blush Cropped Sweater", "price": 110},
	{"id": "f_denim_shorts", "name": "Denim Shorts", "price": 80},
	{"id": "f_jeans", "name": "Turn-Up Jeans", "price": 130},
	{"id": "f_cargo_jeans", "name": "Cargo Jeans", "price": 140},
	{"id": "f_cap", "name": "Two-Tone Cap", "price": 45},
	{"id": "f_sneakers", "name": "Canvas Sneakers", "price": 70},
	{"id": "f_necklace", "name": "Turquoise Collar Necklace", "price": 160},
	{"id": "f_bangles", "name": "Stacked Bangles", "price": 90},
	{"id": "m_tuxedo", "name": "Velvet Tuxedo", "price": 450},
	{"id": "m_hoodie", "name": "Burgundy Hoodie", "price": 130},
	{"id": "m_henley", "name": "Forest Henley", "price": 110},
	{"id": "m_polo", "name": "Navy Polo", "price": 90},
	{"id": "m_camp_shirt", "name": "Sky Camp Shirt", "price": 95},
	{"id": "m_knit_vest", "name": "Knit Vest", "price": 85},
	{"id": "m_jeans", "name": "Turn-Up Jeans", "price": 130},
	{"id": "m_cargo_jeans", "name": "Cargo Jeans", "price": 140},
	{"id": "m_linen_trousers", "name": "Linen Drawstring Trousers", "price": 120},
	{"id": "m_cap", "name": "Snapback Cap", "price": 45},
	{"id": "m_sneakers", "name": "Canvas Sneakers", "price": 70},
	{"id": "m_chain", "name": "Gold Chain", "price": 150},
	{"id": "m_bracelet", "name": "Beaded Bracelet", "price": 60},
	{"id": "f_string_bikini", "name": "Teal String Bikini", "price": 140},
	{"id": "m_swim_briefs", "name": "Navy Swim Briefs", "price": 80},
	# 2026-12 collection (drawn on the new bodies). Keep new pieces at the end:
	# what you own is saved by position in this list.
	{"id": "f_wrap_top", "name": "Rust Halter Wrap Top", "price": 95},
	{"id": "f_rib_bralette", "name": "Cream Rib Bralette", "price": 70},
	{"id": "f_denim_jacket", "name": "Cropped Denim Jacket", "price": 150},
	{"id": "f_satin_set", "name": "Blush Satin Lounge Set", "price": 140},
	{"id": "f_maxi_skirt", "name": "Embroidered Maxi Skirt", "price": 170},
	{"id": "f_pleated_skirt", "name": "Navy Pleated Skirt", "price": 90},
	{"id": "f_sarong", "name": "Emerald Wrap Skirt", "price": 110},
	{"id": "f_tiered_pants", "name": "Sand Tiered Pants", "price": 120},
	{"id": "f_bike_shorts", "name": "Charcoal Bike Shorts", "price": 60},
	{"id": "m_tee", "name": "Charcoal Fitted Tee", "price": 55},
	{"id": "m_denim_jacket", "name": "Denim Trucker Jacket", "price": 160},
	{"id": "m_lounge_set", "name": "Charcoal Tee and Shorts Set", "price": 110},
	{"id": "m_shorts", "name": "Charcoal Drawstring Shorts", "price": 70},
	{"id": "f_glasses", "name": "Tortoiseshell Cat-Eye Glasses", "price": 85},
	{"id": "f_earrings", "name": "Crystal Drop Earrings", "price": 120},
	{"id": "f_pendant", "name": "Crystal Teardrop Pendant", "price": 140},
	{"id": "f_backpack", "name": "Slate Day Backpack", "price": 130},
	{"id": "m_glasses", "name": "Black Square Glasses", "price": 80},
	{"id": "m_earrings", "name": "Silver Hoop Earrings", "price": 90},
	{"id": "m_chunky_chain", "name": "Silver Cuban Chain", "price": 180},
	{"id": "m_backpack", "name": "Olive Field Backpack", "price": 140},
	{"id": "f_stick_set", "name": "Charcoal Stick-On Set", "price": 110},
]
const SLOT_NAMES := {"top": "Top", "bottom": "Bottom", "dress": "Dress", "outfit": "Full outfit", "shoes": "Shoes", "hat": "Cap", "neck": "Necklace", "wrist": "Wrist",
	"face": "Glasses", "ears": "Earrings", "back": "Backpack"}
# What a piece in one slot takes off when you put it on.
const SLOT_CLEARS := {"top": ["top", "dress", "outfit"], "bottom": ["bottom", "dress", "outfit"], "dress": ["top", "bottom", "dress", "outfit"],
	"outfit": ["top", "bottom", "dress", "outfit", "shoes"], "shoes": ["shoes", "outfit"], "hat": ["hat"], "neck": ["neck"], "wrist": ["wrist"],
	"face": ["face"], "ears": ["ears"], "back": ["back"]}


func un_female(i: int) -> bool:
	return String(UN_ITEMS[i].id).begins_with("f_")


func un_slot(i: int) -> String:
	return Garment.slot(UN_ITEMS[i].id)


func un_owns(i: int) -> bool:
	return (int(_idx.get("un_owned", 0)) >> i) & 1 == 1


# Worn pieces: [[item index, colour], ...] (kept as text in the save).
func un_worn() -> Array:
	var out := []
	for part in String(_un.get("wear", "")).split(",", false):
		var ab := part.split(":")
		if ab.size() == 2 and int(ab[0]) < UN_ITEMS.size():
			out.append([int(ab[0]), int(ab[1])])
	return out


func un_colour(i: int) -> int:
	for part in String(_un.get("cols", "")).split(",", false):
		var ab := part.split(":")
		if ab.size() == 2 and int(ab[0]) == i:
			return int(ab[1])
	return 0


func _set_worn(arr: Array) -> void:
	_un["wear"] = ",".join(arr.map(func(p): return "%d:%d" % [p[0], p[1]]))


func un_wear(i: int) -> void:
	var sl := un_slot(i)
	var clears: Array = SLOT_CLEARS.get(sl, [sl])
	var w := un_worn().filter(func(p): return not (un_slot(p[0]) in clears))
	w.append([i, un_colour(i)])
	_set_worn(w)
	_apply()


func un_take_off(i: int) -> void:
	_set_worn(un_worn().filter(func(p): return p[0] != i))
	_apply()


func un_set_colour(i: int, c: int) -> void:
	var cols := {}
	for part in String(_un.get("cols", "")).split(",", false):
		var ab := part.split(":")
		if ab.size() == 2:
			cols[int(ab[0])] = int(ab[1])
	cols[i] = c
	var parts := []
	for k in cols:
		parts.append("%d:%d" % [k, cols[k]])
	_un["cols"] = ",".join(parts)
	_set_worn(un_worn().map(func(p): return [p[0], c] if p[0] == i else p))
	_apply()


# Take off pieces covering these slots (changing your basics in a wardrobe).
func _un_clear(slots: Array) -> void:
	var w := un_worn()
	var keep := []
	for p in w:
		var sl := un_slot(p[0])
		var hit := false
		for s2 in slots:
			if s2 in SLOT_CLEARS.get(sl, [sl]) or s2 == sl:
				hit = true
		if not hit:
			keep.append(p)
	if keep.size() != w.size():
		_set_worn(keep)


# The Needleworks collection: buy (in the store) or wear what you own (anywhere).
func un_menu(in_store: bool, back: Callable = Callable()) -> void:
	var rows: Array = []
	var worn := un_worn().map(func(p): return p[0])
	for i in UN_ITEMS.size():
		if un_female(i) != is_female():
			continue
		var has := un_owns(i)
		if not in_store and not has:
			continue
		var ii := i
		rows.append({"label": UN_ITEMS[i].name,
			"value": "Wearing" if worn.has(i) else ("Owned" if has else "%d vix" % UN_ITEMS[i].price),
			"sub": "%s · %s" % [SLOT_NAMES.get(un_slot(i), ""), Garment.COLOURS[un_colour(i)][0]],
			"call": func(): _un_item_menu(ii, in_store, back)})
	if rows.is_empty():
		rows.append({"label": "Nothing yet", "sub": "Untitled Needleworks is by the park", "enabled": false})
	if not worn.is_empty():
		rows.append({"label": "Take all Needleworks pieces off", "call": func():
			_set_worn([])
			_apply()
			un_menu(in_store, back)})
	rows.append({"label": "Close", "call": func():
		main.dialog.close()
		if back.is_valid():
			back.call()})
	_un_open("Untitled Needleworks", rows, "Handmade fashion. Every piece carries the leather patch.\nMix them any way you like, in any colour." if in_store else "Your Needleworks pieces")


func _un_item_menu(i: int, in_store: bool, back: Callable) -> void:
	var it: Dictionary = UN_ITEMS[i]
	var has := un_owns(i)
	var wearing := un_worn().any(func(p): return p[0] == i)
	var rows: Array = []
	if not has:
		rows.append({"label": "Buy", "value": "%d vix" % it.price, "color": Color("00695c"), "call": func():
			if main.money < int(it.price):
				main.ui.toast("Not enough money")
				return
			main.money -= int(it.price)
			_idx["un_owned"] = int(_idx.get("un_owned", 0)) | (1 << i)
			main.ui.toast("Bought: %s" % it.name)
			un_wear(i)
			_un_item_menu(i, in_store, back)})
		rows.append({"label": "Take it off" if wearing else "Try it on", "sub": "Trying it on (not bought yet)" if wearing else "See it on you before buying", "call": func():
			if wearing:
				un_take_off(i)
			else:
				un_wear(i)
			_un_item_menu(i, in_store, back)})
	elif wearing:
		rows.append({"label": "Take it off", "call": func():
			un_take_off(i)
			_un_item_menu(i, in_store, back)})
	else:
		rows.append({"label": "Wear it", "call": func():
			un_wear(i)
			_un_item_menu(i, in_store, back)})
	rows.append({"label": "Colour", "value": Garment.COLOURS[un_colour(i)][0], "sub": "Tap to change (free)", "call": func():
		un_set_colour(i, (un_colour(i) + 1) % Garment.COLOURS.size())
		_un_item_menu(i, in_store, back),
		"prev": func():
			un_set_colour(i, (un_colour(i) - 1 + Garment.COLOURS.size()) % Garment.COLOURS.size())
			_un_item_menu(i, in_store, back)})
	rows.append({"label": "Back", "call": func():
		# Leaving the store: a try-on you didn't buy comes off.
		if not un_owns(i) and un_worn().any(func(p): return p[0] == i):
			un_take_off(i)
		un_menu(in_store, back)})
	_un_open(it.name, rows, "%s · Untitled Needleworks" % SLOT_NAMES.get(un_slot(i), ""))


# The Needleworks menus sit on the left with you shown on the right (like the
# character creator), so trying a piece on, or a colour, is visible at once.
func _un_open(title: String, rows: Array, msg: String) -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = true
	d.left = true
	d.open(title, rows, msg, func():
		main.preview_avatar(false)
		# Leaving without buying: a try-on you didn't buy comes off.
		var keep := un_worn().filter(func(p): return un_owns(p[0]))
		if keep.size() != un_worn().size():
			_set_worn(keep)
			_apply())
	if not main.avatar_preview:
		main.preview_avatar(true)


const HAIR_TEX := ["Smooth", "Strands", "Highlights", "Ombre"]
const PRINTS := ["No print", "Chest stripe", "Heart", "Star", "VI dice", "Sun"]
const BELTS := ["No belt", "Brown belt", "Black belt", "White belt"]
const FACIAL := ["Clean shaven", "Stubble", "Moustache", "Goatee", "Short beard", "Full beard"]
const GLASSES := ["None", "Sunglasses", "Glasses"]
const SHOE_TYPES := ["Sneakers", "Boots", "Sandals", "Heels", "Formal", "Barefoot"]
const LIPS := [Color("b0414a"), Color("8a4a3a"), Color("d81b60"), Color("c62828"), Color("6d2c3a"), Color("e57373")]
const EYES := [Color("1a1a1a"), Color("4e342e"), Color("1565c0"), Color("2e7d32"), Color("607d8b")]
const ACC_KEYS := [["earrings", "Earrings"], ["necklace", "Necklace"], ["watch", "Watch"], ["backpack", "Backpack"], ["scarf", "Scarf"], ["gloves", "Gloves"], ["tattoo", "Arm tattoo"]]
const HATS := ["No hat", "Cap", "Beanie", "Sun hat", "Cowboy hat", "Helmet"]
const HAT_COLORS := [Color("c62828"), Color("1565c0"), Color("212121"), Color("f9a825"), Color("efebe9"), Color("6d4c41"), Color("2e7d32")]
const SHIRTS := [Color("2f6db5"), Color("e74c3c"), Color("2ecc71"), Color("f1c40f"), Color("9b59b6"), Color("ecf0f1"), Color("1b1b1b"), Color("e67e22"), Color("1abc9c"), Color("ff7eb6"), Color("7f5539"),
	Color("c62828"), Color("5b1f6b"), Color("26c6da"), Color("ff7043"), Color("1a237e"), Color("8d1c2e")]
const PANTS := [Color("2c3240"), Color("1f3a5f"), Color("3d3d3d"), Color("6d5a46"), Color("7f8c8d"), Color("c9b48a"), Color("8e2b2b"),
	Color("6f8fb8"), Color("bdbdbd"), Color("26a69a"), Color("fbc02d"), Color("1565c0"), Color("eceff1")]
const SHOES := [Color("1a1a1a"), Color("f2f2f2"), Color("8b4513"), Color("c0392b")]
const BUILDS := [["Slim", 0.9], ["Regular", 1.0], ["Broad", 1.12], ["Toned", 1.02]]

var main
var look := {}
var _idx := {"skin": 2, "hair": 0, "style": 0, "shirt": 0, "pants": 0, "shoes": 0, "build": 1, "female": 0, "bottom": 0, "hat": 0, "hatc": 0, "beard": 0, "interest": 0, "top": 0, "shoe": 0, "glasses": 0, "lips": -1, "eyes": 0, "earrings": 0, "necklace": 0, "watch": 0, "backpack": 0, "scarf": 0, "gloves": 0, "tattoo": 0, "pattern": 0, "hair_tex": 0, "print": 0, "belt": 0, "hair_type": 0, "un_item": -1, "un_owned": 0}
var _mode := "all"
var _done := Callable()
var _start_idx := {}
var _price := 0


# Your look, with the Needleworks pieces you're wearing (cutscenes use this too).
# Tattoos you have ({spot: [design, ink]}) and the one being tried in the studio.
var tattoos := {}
var _ink_try := {}


func current_look() -> Dictionary:
	var d := _base_look()
	if d.get("lips") == null:
		d.erase("lips")       # natural: the body works it out from the skin
	var tt := tattoos.duplicate()
	for k in _ink_try:
		if _ink_try[k] == null:
			tt.erase(k)
		else:
			tt[k] = _ink_try[k]
	if not tt.is_empty():
		d["tattoos"] = tt
	var g := []
	for p in un_worn():
		if un_female(p[0]) == is_female() and Garment.exists(UN_ITEMS[p[0]].id):
			g.append([UN_ITEMS[p[0]].id, p[1]])
	if not g.is_empty():
		d["garments"] = g
	# In the Ink Studio while you choose: studio wear that shows that spot.
	if not _ink_wear.is_empty():
		d.merge(_ink_wear, true)
		d.erase("garments")
	return d


func _base_look() -> Dictionary:
	return {
		"skin": SKINS[_idx.skin], "hair": HAIRS[_idx.hair], "hair_style": _idx.style,
		"shirt": SHIRTS[_idx.shirt], "pants": PANTS[_idx.pants], "shoes": SHOES[_idx.shoes],
		"width": BUILDS[_idx.build][1], "toned": _idx.build == 3,
		"female": _idx.female == 1, "bottom": _idx.bottom, "hat": _idx.hat,
		"hat_color": HAT_COLORS[_idx.hatc], "facial": int(_idx.beard),
		"top": int(_idx.top), "shoe": int(_idx.shoe), "glasses": int(_idx.glasses), "pattern": int(_idx.get("pattern", 0)),
		"hair_tex": int(_idx.get("hair_tex", 0)), "hair_type": int(_idx.get("hair_type", 0)), "print": int(_idx.get("print", 0)), "belt": int(_idx.get("belt", 0)),
		"eyes": EYES[int(_idx.eyes)],
		"lips": LIPS[int(_idx.lips)] if int(_idx.lips) >= 0 else null,
		"acc": {"earrings": _idx.earrings == 1, "necklace": _idx.necklace == 1, "watch": _idx.watch == 1,
			"backpack": _idx.backpack == 1, "scarf": _idx.scarf == 1, "gloves": _idx.gloves == 1,
			"tattoo": _idx.tattoo == 1, "scarf_color": SHIRTS[(_idx.shirt + 3) % SHIRTS.size()],
			"pack_color": HAT_COLORS[_idx.hatc]},
	}


var _un := {"wear": "", "cols": ""}    # Needleworks: worn pieces + chosen colours


func to_save() -> Dictionary:
	var d := _idx.duplicate()
	d["un_wear"] = _un.wear
	d["un_cols"] = _un.cols
	d["tattoos"] = tattoos
	return d


func from_save(d) -> void:
	if d is Dictionary:
		for k in _idx:
			if d.has(k):
				_idx[k] = int(d[k])
		_un = {"wear": String(d.get("un_wear", "")), "cols": String(d.get("un_cols", ""))}
		tattoos = {}
		var tsv = d.get("tattoos", {})
		if tsv is Dictionary:
			for k in tsv:
				var v = tsv[k]
				if v is Array and v.size() >= 2:
					tattoos[String(k)] = [String(v[0]), int(v[1])]
	_apply()


func is_female() -> bool:
	return int(_idx.get("female", 0)) == 1


# Who the player can date: "men", "women" or "everyone".
func interested_in() -> String:
	match int(_idx.get("interest", 0)):
		1:
			return "men"
		2:
			return "women"
		3:
			return "everyone"
	return "men" if is_female() else "women"


func interested_in_label() -> String:
	var i := int(_idx.get("interest", 0))
	if i == 0:
		return "Auto (%s)" % interested_in().capitalize()
	return INTERESTS[i]


# Can this person (female or not) be a partner for the player?
func can_date(person_female: bool) -> bool:
	var w := interested_in()
	return w == "everyone" or (w == "women") == person_female


# Swim pieces: tops Swimwear, Wetsuit, One-piece swimsuit, High-waist bikini;
# bottoms Swim shorts, Board shorts.
const SWIM_TOPS := [9, 10, 18, 30]
const SWIM_BOTTOMS := [5, 8]


# A saved outfit counts as swimwear when it has a swim piece in it. Women
# need a swim top (decorum: never topless); men a swim top or swim bottoms.
# Needleworks swimwear: these count as swimwear and stay on in the water.
# Needleworks inners (the satin set, the rib bralette) count too: you can change
# into them at a WC like swimwear.
const UN_SWIM := ["f_string_bikini", "m_swim_briefs", "f_satin_set", "f_rib_bralette", "f_stick_set"]


# The Needleworks swim pieces in an un_wear string ("index:colour,...").
func _swim_pieces(wear: String) -> Array:
	var out := []
	for part in wear.split(",", false):
		var ab := part.split(":")
		if ab.size() == 2 and int(ab[0]) < UN_ITEMS.size() and String(UN_ITEMS[int(ab[0])].id) in UN_SWIM:
			out.append([String(UN_ITEMS[int(ab[0])].id), int(ab[1])])
	return out


# The Needleworks swim pieces you're wearing now.
func worn_swim() -> Array:
	return _swim_pieces(String(_un.get("wear", "")))


func is_swim_outfit(o: Dictionary) -> bool:
	var top := int(o.get("top", -1))
	var bottom := int(o.get("bottom", -1))
	if top in SWIM_TOPS:
		return true
	var un := _swim_pieces(String(o.get("un_wear", "")))
	for p in un:
		# The bikini is a full set; men's briefs on their own are swimwear too.
		if p[0] in ["f_string_bikini", "f_satin_set", "f_stick_set"] or (p[0] == "m_swim_briefs" and not is_female()):
			return true
		# the bralette is the top: with swim bottoms under it (never topless, never bottomless)
		if p[0] == "f_rib_bralette" and bottom in SWIM_BOTTOMS:
			return true
	return not is_female() and bottom in SWIM_BOTTOMS and top in SWIM_TOPS + [6, 0]


# The look you'd have in a saved outfit, without changing what you wear now.
# Needleworks pieces come off for a swim.
func look_in(o: Dictionary) -> Dictionary:
	var keep := _idx.duplicate()
	for k in ["shirt", "pants", "shoes", "bottom", "hat", "hatc", "top", "shoe", "glasses", "earrings", "necklace", "watch", "backpack", "scarf", "gloves", "pattern"]:
		if o.has(k):
			_idx[k] = int(o[k])
	var l := current_look()
	_idx = keep
	l.erase("garments")
	# Needleworks swim pieces stay on (other Needleworks clothes come off).
	var sw := _swim_pieces(String(o.get("un_wear", "")))
	if not sw.is_empty():
		l["garments"] = sw
	return l


# Put on a saved outfit (clothes only; body and hair stay).
func wear(o: Dictionary) -> void:
	for k in ["shirt", "pants", "shoes", "bottom", "hat", "hatc", "top", "shoe", "glasses", "earrings", "necklace", "watch", "backpack", "scarf", "gloves", "pattern"]:
		if o.has(k):
			_idx[k] = int(o[k])
	# Saved outfits remember their Needleworks pieces; other outfits take off the
	# pieces over the clothes they set.
	if o.has("un_wear"):
		_un["wear"] = String(o.un_wear)
	else:
		var sl := []
		if o.has("top") or o.has("shirt"):
			sl.append("top")
		if o.has("bottom") or o.has("pants"):
			sl.append("bottom")
		if o.has("shoe") or o.has("shoes"):
			sl.append("shoes")
		if o.has("hat"):
			sl.append("hat")
		_un_clear(sl)
	_apply()


func reset() -> void:
	tattoos = {}
	_ink_try = {}
	_idx = {"skin": 2, "hair": 0, "style": 0, "shirt": 0, "pants": 0, "shoes": 0, "build": 1, "female": 0, "bottom": 0, "hat": 0, "hatc": 0, "beard": 0, "interest": 0, "top": 0, "shoe": 0, "glasses": 0, "lips": -1, "eyes": 0, "earrings": 0, "necklace": 0, "watch": 0, "backpack": 0, "scarf": 0, "gloves": 0, "tattoo": 0, "pattern": 0, "hair_tex": 0, "print": 0, "belt": 0, "hair_type": 0, "un_item": -1, "un_owned": 0}
	_un = {"wear": "", "cols": ""}
	_apply()


func _apply() -> void:
	look = current_look()
	# Wearing a piece from Untitled Needleworks: it goes over the basics.
	if main and main.player:
		main.player.rebuild_body(look)


# price > 0: a shop visit, charged only if you change something.
# mode: "all" (character creator), "clothes" (shop / wardrobe), "hair" (salon).
var _back := Callable()


# back: a "Back" row to the step before (new game: your profile).
func open(title: String, price: int, done: Callable, mode := "all", back := Callable()) -> void:
	_mode = mode
	_done = done
	_back = back
	_price = price
	_start_idx = _idx.duplicate()
	_show(title)


func _cycle(key: String, n: int, title: String, step := 1) -> void:
	_idx[key] = (int(_idx[key]) + step + n) % n
	# Changing your basics takes off the Needleworks piece over them.
	if key in ["top", "shirt", "pattern", "print"]:
		_un_clear(["top"])
	elif key in ["bottom", "pants", "belt"]:
		_un_clear(["bottom"])
	elif key in ["shoe", "shoes"]:
		_un_clear(["shoes"])
	elif key in ["hat", "hatc"]:
		_un_clear(["hat"])
	_apply()
	_show(title)


func _show(title: String) -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = true
	d.left = true
	var rows: Array = []
	if _mode == "all":
		rows.append({"label": "Body", "value": "Female" if _idx.female == 1 else "Male", "call": func():
			_idx.female = 1 - _idx.female
			if _idx.female == 1 and _idx.style in [0, 2, 6]:
				_idx.style = 1
				_idx.beard = 0
			_apply()
			_show(title)})
		rows.append({"label": "Skin tone", "value": "%d / %d" % [_idx.skin + 1, SKINS.size()], "call": func(): _cycle("skin", SKINS.size(), title), "prev": func(): _cycle("skin", SKINS.size(), title, -1)})
		rows.append({"label": "Build", "value": BUILDS[_idx.build][0], "call": func(): _cycle("build", BUILDS.size(), title), "prev": func(): _cycle("build", BUILDS.size(), title, -1)})
		rows.append({"label": "Interested in", "sub": "Who you can date", "value": interested_in_label(), "call": func():
			_idx.interest = (int(_idx.get("interest", 0)) + 1) % INTERESTS.size()
			_show(title),
			"prev": func():
				_idx.interest = (int(_idx.get("interest", 0)) + INTERESTS.size() - 1) % INTERESTS.size()
				_show(title)})
	if _mode in ["all", "hair"]:
		rows.append({"label": "Hair style", "value": STYLES[_idx.style], "call": func(): _cycle("style", STYLES.size(), title), "prev": func(): _cycle("style", STYLES.size(), title, -1)})
		rows.append({"label": "Hair colour", "value": "%d / %d" % [_idx.hair + 1, HAIRS.size()], "call": func(): _cycle("hair", HAIRS.size(), title), "prev": func(): _cycle("hair", HAIRS.size(), title, -1)})
		# Hair type / texture shape the block hair (Low graphics); the real heads have their own.
		if preload("res://scripts/mesh_builder.gd").shape == 0:
			rows.append({"label": "Hair type", "value": HAIR_TYPES[int(_idx.get("hair_type", 0))], "call": func(): _cycle("hair_type", HAIR_TYPES.size(), title), "prev": func(): _cycle("hair_type", HAIR_TYPES.size(), title, -1)})
			rows.append({"label": "Hair texture", "value": HAIR_TEX[int(_idx.get("hair_tex", 0))], "call": func(): _cycle("hair_tex", HAIR_TEX.size(), title), "prev": func(): _cycle("hair_tex", HAIR_TEX.size(), title, -1)})
		if _idx.female == 0:
			rows.append({"label": "Facial hair", "value": FACIAL[int(_idx.beard)], "call": func(): _cycle("beard", FACIAL.size(), title), "prev": func(): _cycle("beard", FACIAL.size(), title, -1)})
		rows.append({"label": "Lip colour", "value": "Natural" if int(_idx.lips) < 0 else "%d / %d" % [int(_idx.lips) + 1, LIPS.size()], "call": func():
			_idx.lips = int(_idx.lips) + 1
			if _idx.lips >= LIPS.size():
				_idx.lips = -1
			_apply()
			_show(title),
			"prev": func():
				_idx.lips = int(_idx.lips) - 1
				if _idx.lips < -1:
					_idx.lips = LIPS.size() - 1
				_apply()
				_show(title)})
		rows.append({"label": "Eye colour", "value": "%d / %d" % [int(_idx.eyes) + 1, EYES.size()], "call": func(): _cycle("eyes", EYES.size(), title), "prev": func(): _cycle("eyes", EYES.size(), title, -1)})
	if _mode in ["all", "clothes"]:
		rows.append({"label": "Outfit style", "value": TOPS[int(_idx.top)], "call": func(): _cycle("top", TOPS.size(), title), "prev": func(): _cycle("top", TOPS.size(), title, -1)})
		rows.append({"label": "Top", "sub": "Colour", "value": "%d / %d" % [_idx.shirt + 1, SHIRTS.size()], "call": func(): _cycle("shirt", SHIRTS.size(), title), "prev": func(): _cycle("shirt", SHIRTS.size(), title, -1)})
		rows.append({"label": "Pattern", "value": PATTERNS[int(_idx.get("pattern", 0))], "call": func():
			_idx["pattern"] = (int(_idx.get("pattern", 0)) + 1) % PATTERNS.size()
			_apply()
			_show(title),
			"prev": func():
				_idx["pattern"] = (int(_idx.get("pattern", 0)) + PATTERNS.size() - 1) % PATTERNS.size()
				_apply()
				_show(title)})
		rows.append({"label": "Print", "sub": "On tees, tanks, hoodies", "value": PRINTS[int(_idx.get("print", 0))], "call": func(): _cycle("print", PRINTS.size(), title), "prev": func(): _cycle("print", PRINTS.size(), title, -1)})
		rows.append({"label": "Bottoms", "value": BOTTOMS[_idx.bottom], "call": func(): _cycle("bottom", BOTTOMS.size(), title), "prev": func(): _cycle("bottom", BOTTOMS.size(), title, -1)})
		rows.append({"label": "Belt", "value": BELTS[int(_idx.get("belt", 0))], "call": func(): _cycle("belt", BELTS.size(), title), "prev": func(): _cycle("belt", BELTS.size(), title, -1)})
		rows.append({"label": "Bottoms colour", "value": "%d / %d" % [_idx.pants + 1, PANTS.size()], "call": func(): _cycle("pants", PANTS.size(), title), "prev": func(): _cycle("pants", PANTS.size(), title, -1)})
		rows.append({"label": "Shoes", "value": SHOE_TYPES[int(_idx.shoe)], "call": func(): _cycle("shoe", SHOE_TYPES.size(), title), "prev": func(): _cycle("shoe", SHOE_TYPES.size(), title, -1)})
		rows.append({"label": "Shoe colour", "value": "%d / %d" % [_idx.shoes + 1, SHOES.size()], "call": func(): _cycle("shoes", SHOES.size(), title), "prev": func(): _cycle("shoes", SHOES.size(), title, -1)})
		rows.append({"label": "Glasses", "value": GLASSES[int(_idx.glasses)], "call": func(): _cycle("glasses", GLASSES.size(), title), "prev": func(): _cycle("glasses", GLASSES.size(), title, -1)})
		for ak in ACC_KEYS:
			var key: String = ak[0]
			if key == "tattoo":
				continue          # tattoos: placed anywhere with the pointer (below / Ink Studio)
			rows.append({"label": ak[1], "value": "On" if int(_idx[key]) == 1 else "Off", "call": func(): _cycle(key, 2, title), "prev": func(): _cycle(key, 2, title, -1)})
		if _mode == "all":
			var nt := tattoos.size()
			rows.append({"label": "Tattoos", "value": ("%d" % nt) if nt > 0 else "None", "sub": "Place one anywhere with the pointer", "call": func():
				ink_free(0, func(): _show(title))})
		rows.append({"label": "Hat", "value": HATS[_idx.hat], "call": func(): _cycle("hat", HATS.size(), title), "prev": func(): _cycle("hat", HATS.size(), title, -1)})
		if _idx.hat > 0:
			rows.append({"label": "Hat colour", "value": "%d / %d" % [_idx.hatc + 1, HAT_COLORS.size()], "call": func(): _cycle("hatc", HAT_COLORS.size(), title), "prev": func(): _cycle("hatc", HAT_COLORS.size(), title, -1)})
	if _back.is_valid():
		rows.append({"label": "Back: your profile", "call": func():
			var b := _back
			main.dialog.on_close = Callable()
			main.dialog.close()
			main.preview_avatar(false)
			b.call()})
	rows.append({"label": "Done" if _price == 0 else "Pay  %d vix" % _price, "color": Color("2e7d32"), "call": _finish})
	if _price > 0:
		rows.append({"label": "Cancel", "call": func():
			_idx = _start_idx.duplicate()
			_apply()
			main.dialog.close()})
	d.open(title, rows, "Tap a row to change it." if OS.has_feature("mobile") else "Click a row to change it.", func(): main.preview_avatar(false))
	main.preview_avatar(true)


func _finish() -> void:
	if _price > 0 and _idx != _start_idx:
		if main.money < _price:
			main.ui.toast("Not enough money")
			return
		main.money -= _price
		main.ui.toast(("New hairstyle" if _mode == "hair" else "New outfit") + "  -%d vix" % _price)
		if main.story != null:
			main.story.note("bought_clothes" if _mode == "clothes" else "new_hair")
		if _mode == "clothes" and main.life.has_method("store_outfit"):
			main.life.store_outfit(to_save())
	main.dialog.close()
	if _done.is_valid():
		_done.call()


# ---------------------------------------------------------------- Ink Studio
# Pick a place on the body, browse designs and inks (shown on you while you
# choose), then pay. Laser removal too. Places under your clothes are marked.
var _ink_turned := false


func ink_menu() -> void:
	_ink_clear_try()
	if not _ink_wear.is_empty():
		_ink_wear = {}
		_apply()
	main.preview_focus({})
	var rows: Array = []
	var bare := preload("res://scripts/humanoid.gd").bare_zones(current_look())
	for sp in Tattoo.SPOTS:
		var sid: String = sp[0]
		var has: bool = tattoos.has(sid)
		var sub := ("%s, %s ink" % [Tattoo.design_name(tattoos[sid][0]), Tattoo.INKS[int(tattoos[sid][1])][0]]) if has else "From %d vix" % int(sp[5])
		if not bare.get(sp[3], false):
			sub += " · under your clothes right now"
		rows.append({"label": sp[1], "value": "✓" if has else "", "sub": sub, "call": func(): _ink_spot(sid)})
	rows.push_front({"label": "Anywhere on the body", "sub": "Move a pointer over you, try it, turn it, pick the size", "color": Color("6a1b9a"), "call": func(): ink_free(-1, ink_menu)})
	for k in tattoos:
		if String(k).begins_with("x"):
			var kk: String = k
			var td: Array = tattoos[k]
			rows.append({"label": "Your %s" % Tattoo.design_name(String(td[0])), "value": "✓", "sub": "%s ink · placed by you · laser removal %d vix" % [Tattoo.INKS[int(td[1])][0], Tattoo.REMOVE_PRICE], "enabled": main.money >= Tattoo.REMOVE_PRICE, "call": func():
				main.money -= Tattoo.REMOVE_PRICE
				tattoos.erase(kk)
				_apply()
				main.save_now(false)
				main.ui.toast("Tattoo removed  -%d vix" % Tattoo.REMOVE_PRICE)
				ink_menu()})
	rows.append({"label": "Turn around", "sub": "See your back", "call": func():
		_ink_turn()
		ink_menu()})
	rows.append({"label": "Close", "call": func(): main.dialog.close()})
	_ink_open("Ink Studio", rows, "Pick a place for your tattoo. You'll see it on you before you pay.")


# ---- a tattoo anywhere: a pointer on your body
# Height (up / down) moves the pointer, Turn spins you so another side faces
# the pointer; the tattoo is tried on right there while you pick the design,
# ink, angle and size. price -1: the studio's price by size; 0: free
# (character creator). back: where to go after.
const FREE_SIZES := [["Small", 0.06, 45], ["Medium", 0.09, 70], ["Large", 0.13, 100], ["Extra large", 0.18, 140]]
var _fr := {"h": 1.3, "turn": 0, "di": 0, "ink": 0, "rot": 0, "size": 1}
var _pointer: MeshInstance3D = null


func ink_free(price: int, back: Callable) -> void:
	var P = main.player
	if not main.avatar_preview:
		main.preview_avatar(true)
	P.human.rotation.y = deg_to_rad(float(_fr.turn))
	var cam: Vector3 = main.cam_rig.cam.global_position
	var aim: Vector3 = P.global_position + Vector3.UP * float(_fr.h)
	var hit: Dictionary = P.human.pick_skin(cam, aim)
	var sz: Array = FREE_SIZES[int(_fr.size)]
	var data := []
	if not hit.is_empty():
		var pl: Vector3 = hit.pos
		data = [Tattoo.DESIGNS[int(_fr.di)][0], int(_fr.ink), hit.bone, pl.x, pl.y, pl.z, float(hit.yaw), float(_fr.rot), float(sz[1])]
		_ink_try["x_try"] = data
	else:
		_ink_try.erase("x_try")
	_apply()
	_show_pointer(hit)
	var cost: int = int(sz[2]) if price < 0 else price
	var nd := Tattoo.DESIGNS.size()
	var ni := Tattoo.INKS.size()
	var again := func(): ink_free(price, back)
	var step := func(key: String, by, lo, hi, wrap := false):
		var v = _fr[key] + by
		if wrap:
			v = posmod(int(v), int(hi))
		else:
			v = clampf(float(v), float(lo), float(hi))
		_fr[key] = v
		again.call()
	var rows: Array = []
	rows.append({"label": "Pointer up / down", "value": "%.2f m" % float(_fr.h), "sub": "Moves the pointer along your body", "call": func(): step.call("h", 0.04, 0.12, 1.78), "prev": func(): step.call("h", -0.04, 0.12, 1.78)})
	rows.append({"label": "Turn me", "value": "%d°" % int(_fr.turn), "sub": "Another side of you faces the pointer", "call": func(): step.call("turn", 15, 0, 360, true), "prev": func(): step.call("turn", -15, 0, 360, true)})
	rows.append({"label": "Design", "value": Tattoo.DESIGNS[int(_fr.di)][1], "call": func(): step.call("di", 1, 0, nd, true), "prev": func(): step.call("di", -1, 0, nd, true)})
	rows.append({"label": "Ink", "value": Tattoo.INKS[int(_fr.ink)][0], "call": func(): step.call("ink", 1, 0, ni, true), "prev": func(): step.call("ink", -1, 0, ni, true)})
	rows.append({"label": "Turn the tattoo", "value": "%d°" % int(_fr.rot), "call": func(): step.call("rot", 15, 0, 360, true), "prev": func(): step.call("rot", -15, 0, 360, true)})
	rows.append({"label": "Size", "value": String(sz[0]), "call": func(): step.call("size", 1, 0, FREE_SIZES.size() - 1), "prev": func(): step.call("size", -1, 0, FREE_SIZES.size() - 1)})
	if not data.is_empty():
		rows.append({"label": "Get it here" if cost > 0 else "Put it here", "value": ("%d vix" % cost) if cost > 0 else "", "color": Color("2e7d32"), "enabled": main.money >= cost, "call": func():
			main.money -= cost
			var n := 1
			while tattoos.has("x%d" % n):
				n += 1
			tattoos["x%d" % n] = data
			_ink_try.erase("x_try")
			_apply()
			if cost > 0:
				main.save_now(false)
				main.ui.toast("New tattoo: %s!  -%d vix" % [Tattoo.design_name(String(data[0])), cost])
			_free_done(back)})
	else:
		rows.append({"label": "Point at your skin", "sub": "Move the pointer or turn: it's off your body or on top of you", "enabled": false})
	if tattoos.size() > 0:
		rows.append({"label": "Remove the last one", "value": ("%d vix" % Tattoo.REMOVE_PRICE) if price != 0 else "", "sub": "Laser removal" if price != 0 else "", "enabled": price == 0 or main.money >= Tattoo.REMOVE_PRICE, "call": func():
			var keys := tattoos.keys()
			tattoos.erase(keys[keys.size() - 1])
			if price != 0:
				main.money -= Tattoo.REMOVE_PRICE
			_apply()
			again.call()})
	rows.append({"label": "Back", "call": func():
		_ink_try.erase("x_try")
		_apply()
		_free_done(back)})
	_ink_open("Tattoo anywhere", rows, "The red dot is the pointer: it's tried on you right there." + ("" if not hit.is_empty() else "\n(The pointer isn't on bare skin.)"))


func _free_done(back: Callable) -> void:
	_show_pointer({})
	if main.player != null and main.player.human != null:
		main.player.human.rotation.y = 0.0
	_fr.turn = 0
	if back.is_valid():
		back.call()


func _show_pointer(hit: Dictionary) -> void:
	if hit.is_empty():
		if _pointer != null and is_instance_valid(_pointer):
			_pointer.queue_free()
		_pointer = null
		return
	if _pointer == null or not is_instance_valid(_pointer):
		_pointer = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.012
		sm.height = 0.024
		_pointer.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("ff1744")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		_pointer.material_override = m
		main.add_child(_pointer)
	_pointer.global_position = (hit.world as Vector3) + (hit.normal as Vector3) * 0.01


# Close-up for each tattoo place: [bone, height offset, metres in view, turn]
# (turn: "side" shows that bone's side to the camera, "back", or "front").
const INK_VIEW := {
	"ua": [0.0, -0.15, 0.55, "side"], "fa": [0.0, -0.12, 0.45, "side"],
	"wrist": [0.0, -0.24, 0.35, "side"], "hand": [0.0, -0.3, 0.35, "side"],
	"nape": [0.0, 0.08, 0.4, "back"], "back": [0.0, 0.05, 0.6, "back"],
	"collar": [0.0, 0.17, 0.45, "front"], "calf": [0.0, -0.2, 0.6, "back"],
	"ankle": [0.0, -0.4, 0.4, "side"],
}


var _ink_wear := {}       # studio wear while choosing a tattoo (shows the spot)


# What to wear in the studio so the spot shows: a tank top for arms and the
# collarbone, the top off (men) or a sports top (women) for the back and neck,
# shorts for calves and ankles. Your own clothes come back when you leave.
func _ink_studio_wear(zone: String) -> void:
	var w := {}
	match zone:
		"ua", "fa", "wrist", "hand", "collar":
			w = {"top": 6}
		"nape", "back":
			w = {"top": 9}
		"calf", "ankle":
			w = {"bottom": 1}
	if w != _ink_wear:
		_ink_wear = w
		_apply()


func _ink_view(sp: Array) -> void:
	var v: Array = INK_VIEW.get(String(sp[3]), [])
	if v.is_empty() or main.player == null or main.player.human == null:
		main.preview_focus({})
		return
	var bone := String(sp[2])
	var hm = main.player.human
	var sx: float = signf(hm.to_local(hm.bone_world(bone)).x)
	var turn := 0.0
	match String(v[3]):
		"side": turn = sx * 1.25
		"back": turn = PI
	if _ink_turned:
		turn += PI
	hm.rotation.y = turn
	main.preview_focus({"bone": bone, "off": float(v[1]), "h": float(v[2])})


func _ink_spot(sid: String) -> void:
	var sp: Array = Tattoo.spot(sid)
	var cur = _ink_try.get(sid, tattoos.get(sid, null))
	if cur == null:
		cur = [Tattoo.DESIGNS[0][0], 0]
	_ink_try[sid] = cur
	_ink_wear = {}
	_ink_studio_wear(String(sp[3]))
	_apply()
	_ink_view(sp)
	var di: int = Tattoo.design_index(String(cur[0]))
	var ink := int(cur[1])
	var nd := Tattoo.DESIGNS.size()
	var ni := Tattoo.INKS.size()
	var same: bool = tattoos.has(sid) and tattoos[sid][0] == cur[0] and int(tattoos[sid][1]) == ink
	var rows: Array = []
	rows.append({"label": "Design", "value": Tattoo.DESIGNS[di][1], "sub": "%d of %d" % [di + 1, nd], "call": func():
		_ink_try[sid] = [Tattoo.DESIGNS[(di + 1) % nd][0], ink]
		_ink_spot(sid),
		"prev": func():
			_ink_try[sid] = [Tattoo.DESIGNS[(di - 1 + nd) % nd][0], ink]
			_ink_spot(sid)})
	rows.append({"label": "Ink", "value": Tattoo.INKS[ink][0], "call": func():
		_ink_try[sid] = [cur[0], (ink + 1) % ni]
		_ink_spot(sid),
		"prev": func():
			_ink_try[sid] = [cur[0], (ink - 1 + ni) % ni]
			_ink_spot(sid)})
	var price: int = int(sp[5])
	if not same:
		rows.append({"label": "Get this tattoo", "value": "%d vix" % price, "color": Color("2e7d32"), "enabled": main.money >= price, "call": func():
			main.money -= price
			tattoos[sid] = [String(cur[0]), ink]
			_ink_try.erase(sid)
			_apply()
			main.save_now(false)
			main.ui.toast("New tattoo: %s on your %s!  -%d vix" % [Tattoo.design_name(String(cur[0])), String(sp[1]).to_lower(), price])
			ink_menu()})
	if tattoos.has(sid):
		rows.append({"label": "Laser removal", "value": "%d vix" % Tattoo.REMOVE_PRICE, "enabled": main.money >= Tattoo.REMOVE_PRICE, "call": func():
			main.money -= Tattoo.REMOVE_PRICE
			tattoos.erase(sid)
			_ink_try.erase(sid)
			_apply()
			main.save_now(false)
			main.ui.toast("Tattoo removed  -%d vix" % Tattoo.REMOVE_PRICE)
			ink_menu()})
	rows.append({"label": "Turn around", "sub": "See your back", "call": func():
		_ink_turn()
		_ink_spot(sid)})
	rows.append({"label": "Back", "call": func():
		_ink_try.erase(sid)
		_apply()
		ink_menu()})
	var note := "" if preload("res://scripts/humanoid.gd").bare_zones(current_look()).get(sp[3], false) else "\n(Hidden under what you're wearing now: it shows with lighter clothes.)"
	_ink_open(String(sp[1]), rows, "Browse with < >: it's shown on you." + note)


func _ink_turn() -> void:
	_ink_turned = not _ink_turned
	if main.player != null and main.player.human != null:
		main.player.human.rotation.y = PI if _ink_turned else 0.0


func _ink_clear_try() -> void:
	if not _ink_try.is_empty():
		_ink_try.clear()
		_apply()


func _ink_open(title: String, rows: Array, msg: String) -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = true
	d.left = true
	d.open(title, rows, msg, func():
		main.preview_avatar(false)
		if _ink_turned:
			_ink_turn()
		_show_pointer({})
		if main.player != null and main.player.human != null:
			main.player.human.rotation.y = 0.0
		if not _ink_wear.is_empty():
			_ink_wear = {}
			_apply()
		_ink_clear_try())
	if not main.avatar_preview:
		main.preview_avatar(true)
