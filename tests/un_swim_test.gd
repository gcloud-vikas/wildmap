extends Node
# Untitled Needleworks swimwear: the string bikini and the swim briefs are in
# the store, count as swimwear (wardrobe "Swimwear underneath"), and stay on
# in the water.
var main
var f := 0
var bad := 0
var z := 1000.0
func _check(name: String, ok: bool, info := "") -> void:
	print(("UNSW ok   " if ok else "UNSW FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1
func _idx_of(id: String) -> int:
	for i in main.avatar.UN_ITEMS.size():
		if main.avatar.UN_ITEMS[i].id == id:
			return i
	return -1
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var A = main.avatar
	var p = main.player
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		main.life.reset()
		_check("bikini in the collection", _idx_of("f_string_bikini") >= 0)
		_check("briefs in the collection", _idx_of("m_swim_briefs") >= 0)
		A._idx.female = 1
		A._apply()
		A.un_wear(_idx_of("f_string_bikini"))
		A._apply()
		var o: Dictionary = A.to_save()
		_check("an outfit with the bikini counts as swimwear", A.is_swim_outfit(o), String(o.get("un_wear", "")))
		# Needleworks inners: the satin set counts; the bralette only with swim bottoms
		var keep_w := String(A._un.get("wear", ""))
		A._un["wear"] = ""
		A.un_wear(_idx_of("f_satin_set"))
		_check("satin set counts as inners", A.is_swim_outfit(A.to_save()))
		A._un["wear"] = ""
		A.un_wear(_idx_of("f_rib_bralette"))
		var ob: Dictionary = A.to_save()
		ob["bottom"] = 0
		_check("bralette with trousers is not inners", not A.is_swim_outfit(ob))
		ob["bottom"] = 5
		_check("bralette with swim bottoms is inners", A.is_swim_outfit(ob))
		A._un["wear"] = ""
		A.un_wear(_idx_of("f_stick_set"))
		_check("stick-on set counts as inners", A.is_swim_outfit(A.to_save()))
		A._un["wear"] = keep_w
		A._apply()
		var l: Dictionary = A.look_in(o)
		_check("swimming look keeps the bikini", str(l.get("garments", [])).contains("f_string_bikini"))
		_check("worn now: bikini", A.worn_swim().size() == 1)
		main.life.swim_outfit = {}
		while z < 4400.0 and main.terrain.height(400.0, z) > main.terrain.SEA - 6.0:
			z += 50.0
		main.terrain.ensure_loaded(Vector3(400, 0, z))
		p.global_position = Vector3(400.0, main.terrain.SEA + 1.0, z)
		p.velocity = Vector3.ZERO
	if f == 120:
		_check("swimming", p.is_swimming())
		_check("swims in the Needleworks bikini", str(p.body_look.get("garments", [])).contains("f_string_bikini"), str(p.body_look.get("garments", [])))
		A._idx.female = 0
		A._un["wear"] = ""
		A.un_wear(_idx_of("m_swim_briefs"))
		A._apply()
		_check("men: briefs outfit counts as swimwear", A.is_swim_outfit(A.to_save()))
		print("UNSW: " + ("PASS" if bad == 0 else "FAIL"))
		get_tree().quit()
