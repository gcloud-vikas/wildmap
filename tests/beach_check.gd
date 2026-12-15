extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var t = main.terrain
	for v in t.villages:
		var a = main.story.anchor("beach:" + v.name)
		if a == null:
			continue
		var p: Vector3 = a
		var wet := 0
		for k in 12:
			var q := p + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * 7.0
			if t.is_water(q.x, q.z):
				wet += 1
		print("BEACH %s %s h=%.2f biome=%s wet=%d dist=%d" % [v.name, p, t.base_height(p.x, p.z) - t.SEA, t.biome_at(p.x, p.z), wet, int(Vector2(p.x, p.z).distance_to(v.pos))])
	print("PARTY ", main.party.spot)
	get_tree().quit()
