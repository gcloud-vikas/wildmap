extends Node
# Indoor people have life: mall shoppers walk, diners eat, shopkeepers greet
# you, everyone is solid and reacts to a punch; mannequins stay still.
var main
var f := 0
var ok := true
var p0 := []
var ws := []
func _check(what: String, c: bool) -> void:
	print("IN %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var I = main.interiors
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		var shop = main.life.shops.filter(func(s): return s.type == "mall")[0]
		I.enter("mall", shop.door, shop.front, {"name": shop.name})
	if f == 40:
		var walkers: Array = I._life.filter(func(l): return l.kind == "walker")
		var diners: Array = I._life.filter(func(l): return l.kind == "diner")
		_check("mall shoppers walking (%d)" % walkers.size(), walkers.size() >= 6)
		_check("people eating in the food court (%d)" % diners.size(), diners.size() >= 4 and diners[0].hm.overlay == "eat")
		ws = walkers
		for l in walkers:
			p0.append(l.hm.position)
	if f == 400:
		var moved := 0
		for i in ws.size():
			if (ws[i].hm.position - p0[i]).length() > 1.0:
				moved += 1
		_check("shoppers moved (%d of %d)" % [moved, p0.size()], moved >= 3)
		var l0 = I._life.filter(func(l): return l.kind == "walker")[0]
		var hit = preload("res://scripts/weapons.gd")
		l0.body.take_damage(10.0, main.player)
		_check("a punched shopper reacts", l0.upset > 0.0)
		var k = I._life.filter(func(l): return l.kind == "keeper")[0]
		main.player.global_position = I.ORIGIN + k.hm.position + Vector3(0, 0.3, 2.0)
		set_meta("k", k)
	if f == 460:
		_check("shopkeeper greets you", get_meta("k").waved)
		I.exit() if I.has_method("exit") else (I.leave() if I.has_method("leave") else null)
		var shop = main.life.shops.filter(func(s): return s.type == "boutique")[0]
		I.enter("boutique", shop.door, shop.front, {"name": shop.name})
	if f == 500:
		var st: Array = I._life.filter(func(l): return l.kind == "statue")
		_check("mannequins stay mannequins (%d)" % st.size(), st.size() >= 10)
		print("IN: ", "PASS" if ok else "FAIL")
		get_tree().quit()
