extends Node
# Public toilets exist, are on the map, have a RESTROOM button, and a visit
# plays the restroom scene (not a black screen) and empties the bladder.
var main
var f := 0
var ok := true
func _check(what: String, c: bool) -> void:
	print("WC %s %s" % ["ok  " if c else "FAIL", what])
	ok = ok and c
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	var L = main.life
	if f == 5:
		main.menu.home_active = false
		main.exit_menu()
		main.papps.set_airplane(true)
		main.story._t = 9999.0
		_check("public toilets built (%d)" % L.toilets.size(), L.toilets.size() >= 15)
		var on_map: int = L.map_markers().filter(func(m): return m[3] == "toilet").size()
		_check("on the map (%d)" % on_map, on_map == L.toilets.size())
		var city: int = L.toilets.filter(func(p): return absf(p.x) < main.terrain.city_half and absf(p.z) < main.terrain.city_half).size()
		_check("some in the city parks (%d)" % city, city > 0)
		var p: Vector3 = L.toilets[0]
		main.player.global_position = p + Vector3.UP * 0.3
	if f == 20:
		var acts: Array = L.actions().map(func(a): return a[0])
		_check("RESTROOM button at a WC (%s)" % str(acts), "RESTROOM" in acts)
		L.bladder = 80.0
		L.use_toilet()
		_check("the restroom scene plays", main.cutscene.playing)
	if f > 20 and not main.cutscene.playing and f < 3000 and not has_meta("done"):
		set_meta("done", true)
		_check("bladder emptied (%d)" % int(L.bladder), L.bladder < 1.0)
		print("WC: ", "PASS" if ok else "FAIL")
		get_tree().quit()
