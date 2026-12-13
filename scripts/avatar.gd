# Avatar creator: pick skin, hair, clothes and build. Live preview on the player.
extends Node

const SKINS := [Color("f6d7bd"), Color("f1c7a5"), Color("d9a77e"), Color("b07a52"), Color("8a5a3b"), Color("5e3b26")]
const HAIRS := [Color("1a120b"), Color("3b2414"), Color("6b4a2b"), Color("b8915a"), Color("d9c27a"), Color("a33a2a"), Color("777777")]
const STYLES := ["Short", "Long", "Buzz"]
const SHIRTS := [Color("2f6db5"), Color("e74c3c"), Color("2ecc71"), Color("f1c40f"), Color("9b59b6"), Color("ecf0f1"), Color("1b1b1b"), Color("e67e22"), Color("1abc9c"), Color("ff7eb6"), Color("7f5539")]
const PANTS := [Color("2c3240"), Color("1f3a5f"), Color("3d3d3d"), Color("6d5a46"), Color("7f8c8d"), Color("c9b48a"), Color("8e2b2b")]
const SHOES := [Color("1a1a1a"), Color("f2f2f2"), Color("8b4513"), Color("c0392b")]
const BUILDS := [["Slim", 0.9], ["Regular", 1.0], ["Broad", 1.12]]

var main
var look := {}
var _idx := {"skin": 2, "hair": 0, "style": 0, "shirt": 0, "pants": 0, "shoes": 0, "build": 1}
var _done := Callable()
var _start_idx := {}
var _price := 0


func current_look() -> Dictionary:
	return {
		"skin": SKINS[_idx.skin], "hair": HAIRS[_idx.hair], "hair_style": _idx.style,
		"shirt": SHIRTS[_idx.shirt], "pants": PANTS[_idx.pants], "shoes": SHOES[_idx.shoes],
		"width": BUILDS[_idx.build][1],
	}


func to_save() -> Dictionary:
	return _idx.duplicate()


func from_save(d) -> void:
	if d is Dictionary:
		for k in _idx:
			if d.has(k):
				_idx[k] = int(d[k])
	_apply()


func reset() -> void:
	_idx = {"skin": 2, "hair": 0, "style": 0, "shirt": 0, "pants": 0, "shoes": 0, "build": 1}
	_apply()


func _apply() -> void:
	look = current_look()
	if main and main.player:
		main.player.rebuild_body(look)


# price > 0: a shop visit, charged only if you change something.
func open(title: String, price: int, done: Callable) -> void:
	_done = done
	_price = price
	_start_idx = _idx.duplicate()
	_show(title)


func _cycle(key: String, n: int, title: String) -> void:
	_idx[key] = (_idx[key] + 1) % n
	_apply()
	_show(title)


func _show(title: String) -> void:
	var d = main.dialog
	d.big_title = false
	d.transparent = true
	d.left = true
	var rows := [
		{"label": "Skin tone", "value": "%d / %d" % [_idx.skin + 1, SKINS.size()], "call": func(): _cycle("skin", SKINS.size(), title)},
		{"label": "Hair style", "value": STYLES[_idx.style], "call": func(): _cycle("style", STYLES.size(), title)},
		{"label": "Hair colour", "value": "%d / %d" % [_idx.hair + 1, HAIRS.size()], "call": func(): _cycle("hair", HAIRS.size(), title)},
		{"label": "Shirt", "value": "%d / %d" % [_idx.shirt + 1, SHIRTS.size()], "call": func(): _cycle("shirt", SHIRTS.size(), title)},
		{"label": "Trousers", "value": "%d / %d" % [_idx.pants + 1, PANTS.size()], "call": func(): _cycle("pants", PANTS.size(), title)},
		{"label": "Shoes", "value": "%d / %d" % [_idx.shoes + 1, SHOES.size()], "call": func(): _cycle("shoes", SHOES.size(), title)},
		{"label": "Build", "value": BUILDS[_idx.build][0], "call": func(): _cycle("build", BUILDS.size(), title)},
		{"label": "Done" if _price == 0 else "Buy outfit  $%d" % _price, "color": Color("2e7d32"), "call": _finish},
	]
	if _price > 0:
		rows.append({"label": "Cancel", "call": func():
			_idx = _start_idx.duplicate()
			_apply()
			main.dialog.close()})
	d.open(title, rows, "Tap a row to change it.", func(): main.preview_avatar(false))
	main.preview_avatar(true)


func _finish() -> void:
	if _price > 0 and _idx != _start_idx:
		if main.money < _price:
			main.ui.toast("Not enough money")
			return
		main.money -= _price
		main.ui.toast("New outfit  -$%d" % _price)
	main.dialog.close()
	if _done.is_valid():
		_done.call()
