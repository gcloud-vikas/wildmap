extends Node
# Tattoos are cut by what covers the skin: a bikini band over the shoulder
# blade hides the part under it, a tank top hides the collarbone, bare skin
# shows everything. Also times the mask work.
const H = preload("res://scripts/humanoid.gd")
const MB = preload("res://scripts/mesh_builder.gd")
var main
var f := 0
var bad := 0
func _check(name: String, ok: bool, info := "") -> void:
	print(("INKM ok   " if ok else "INKM FAIL ") + name + ("  (" + info + ")" if info != "" else ""))
	if not ok:
		bad += 1
func _share(look: Dictionary, sid: String) -> float:
	var key := var_to_str(look) + str(MB.shape)
	H.warm(look)
	var info: Dictionary = H._skin_cache[key]
	var t0 := Time.get_ticks_usec()
	var m: Dictionary = H._masks_of(info)
	var dt := (Time.get_ticks_usec() - t0) / 1000.0
	if dt > 0.5:
		print("INKM masks took %.1f ms" % dt)
	return float(m[sid][3])
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f < 5:
		return
	var base := {"female": true, "top": 9, "bottom": 5, "skin": Color("c68642"), "shirt": Color("1e3a8a")}
	var bik := base.duplicate()
	_check("bikini: shoulder blade mostly under the band", _share(bik, "back") < 0.35, "%.2f" % _share(bik, "back"))
	_check("bikini: collarbone shows", _share(bik, "collar") > 0.6, "%.2f" % _share(bik, "collar"))
	_check("bikini: upper arm shows", _share(bik, "ua_r") > 0.9)
	var tank := base.duplicate()
	tank["top"] = 6
	tank["bottom"] = 1
	_check("tank top: shoulder blade covered", _share(tank, "back") == 0.0)
	_check("tank top: collarbone covered (cloth, not skin)", _share(tank, "collar") == 0.0)
	var man := {"female": false, "top": 9, "bottom": 8, "skin": Color("8d5524")}
	_check("shirtless: back fully shows", _share(man, "back") > 0.95, "%.2f" % _share(man, "back"))
	var tee := man.duplicate()
	tee["top"] = 0
	_check("t-shirt: upper arm covered, forearm shows", _share(tee, "ua_r") == 0.0 and _share(tee, "fa_r") > 0.9)
	print("INKM: " + ("PASS" if bad == 0 else "FAIL"))
	get_tree().quit()
