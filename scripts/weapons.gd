# Weapon data shared by the player and NPCs.
extends RefCounted

const ORDER := ["fist", "bat", "pistol", "smg", "shotgun", "rifle"]

const DATA := {
	"fist": {"name": "Fists", "melee": true, "dmg": 12.0, "range": 1.7, "rate": 0.42},
	"bat": {"name": "Bat", "melee": true, "dmg": 30.0, "range": 2.1, "rate": 0.6},
	"pistol": {"name": "Pistol", "dmg": 22.0, "range": 60.0, "rate": 0.3, "spread": 0.02, "pellets": 1, "pose": "aim_pistol", "pickup": 24},
	"smg": {"name": "SMG", "dmg": 11.0, "range": 45.0, "rate": 0.08, "spread": 0.05, "pellets": 1, "auto": true, "pose": "aim_rifle", "pickup": 60},
	"shotgun": {"name": "Shotgun", "dmg": 12.0, "range": 22.0, "rate": 0.85, "spread": 0.12, "pellets": 7, "pose": "aim_rifle", "pickup": 10},
	"rifle": {"name": "Rifle", "dmg": 30.0, "range": 110.0, "rate": 0.13, "spread": 0.015, "auto": true, "pose": "aim_rifle", "pickup": 60},
}


static func is_melee(w: String) -> bool:
	return DATA[w].get("melee", false)


# Fires a hitscan shot. Returns the list of end points (one per pellet).
static func fire(shooter: Node3D, origin: Vector3, dir: Vector3, w: String, exclude: Array) -> Array:
	var d: Dictionary = DATA[w]
	var space := shooter.get_world_3d().direct_space_state
	var ends := []
	var au = shooter.get_tree().get_first_node_in_group("audio")
	if au != null:
		au.shot(w, origin)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in int(d.get("pellets", 1)):
		var sp: float = d.get("spread", 0.0)
		var dd := (dir + Vector3(rng.randf_range(-sp, sp), rng.randf_range(-sp, sp) * 0.6, rng.randf_range(-sp, sp))).normalized()
		var to := origin + dd * float(d.range)
		var q := PhysicsRayQueryParameters3D.create(origin, to)
		q.exclude = exclude
		var r := space.intersect_ray(q)
		if r.is_empty():
			ends.append(to)
			continue
		ends.append(r.position)
		var col = r.collider
		if col != null and col.has_method("take_damage"):
			col.take_damage(float(d.dmg), shooter)
	return ends


# Melee hit on the closest damageable in front. Returns the node hit or null.
static func melee(attacker: Node3D, fwd: Vector3, w: String):
	var d: Dictionary = DATA[w]
	var best = null
	var bd: float = d.range + 0.4
	for n in attacker.get_tree().get_nodes_in_group("damageable"):
		if n == attacker or not n.has_method("take_damage") or (n.has_method("is_dead") and n.is_dead()):
			continue
		var v: Vector3 = n.global_position - attacker.global_position
		if absf(v.y) > 1.5:
			continue
		v.y = 0.0
		var dist := v.length()
		if dist < bd and (dist < 0.4 or fwd.dot(v / dist) > 0.4):
			bd = dist
			best = n
	if best != null:
		best.take_damage(float(d.dmg), attacker)
		var au = attacker.get_tree().get_first_node_in_group("audio")
		if au != null:
			au.at("punch", best.global_position + Vector3.UP * 1.2)
	return best
