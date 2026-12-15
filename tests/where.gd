extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	for h in main.life.homes:
		var d: Vector3 = h.door
		var vil := ""
		var bd := 1e9
		for v in main.terrain.villages:
			var dd: float = Vector2(d.x, d.z).distance_to(v.pos)
			if dd < bd:
				bd = dd
				vil = v.name
		print("HOME ", h.id, " | ", h.name, " | $", h.price, " | ", d.snapped(Vector3.ONE), " | ", ("city" if absf(d.x) < 260 and absf(d.z) < 260 else vil))
	for id in ["riya", "zoe", "nisha", "elena", "aarav", "leo", "daniel", "vikram"]:
		print("PERSON ", id, " | ", main.people.CAST[id][3], " | ", main.people.hangout(id))
	get_tree().quit()
