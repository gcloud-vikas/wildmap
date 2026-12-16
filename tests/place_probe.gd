extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var T = main.terrain
	for pl in T.places:
		if pl.kind in ["school", "playhouse"]:
			var p: Vector3 = pl.pos
			print("PL ", pl.id, " pos=", p, " h=", T.base_height(p.x, p.z) - T.SEA, " biome=", T.biome_at(p.x, p.z), " road=", main.story.nearest_road(p))
			for q in T.places:
				if q != pl and Vector2(q.pos.x - p.x, q.pos.z - p.z).length() < 200:
					print("   near ", q.id, " ", int(Vector2(q.pos.x - p.x, q.pos.z - p.z).length()))
			for v in T.villages:
				var d := Vector2(v.pos.x - p.x, v.pos.y - p.z).length() if v.pos is Vector2 else Vector2(v.pos.x - p.x, v.pos.z - p.z).length()
				if d < 600:
					print("   village ", v.name, " ", int(d))
	get_tree().quit()
