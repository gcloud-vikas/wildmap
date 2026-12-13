# 20 rare cars hidden around the island. Find one, drive it into your garage
# (next to the starting park) and it joins your collection for good.
# Collected cars wait in the garage; the phone's Garage app can deliver them.
extends Node

const CAR = preload("res://scripts/car.gd")

const RARE := [
	{"id": "vortex", "name": "Vortex X", "type": "hypercar", "color": Color("d4af37"), "biome": "desert"},
	{"id": "nightfang", "name": "Nightfang", "type": "hypercar", "color": Color("1b1b1b"), "biome": "snow"},
	{"id": "aurora", "name": "Aurora GT", "type": "hypercar", "color": Color("9ad0ff"), "biome": "coast"},
	{"id": "redline", "name": "Redline S", "type": "supercar", "color": Color("d0021b"), "biome": "farm"},
	{"id": "viper", "name": "Green Viper", "type": "supercar", "color": Color("39d353"), "biome": "forest"},
	{"id": "solstice", "name": "Solstice", "type": "supercar", "color": Color("ff8c1a"), "biome": "desert"},
	{"id": "zenith", "name": "Zenith R", "type": "supercar", "color": Color("f2f2f2"), "biome": "snow"},
	{"id": "thunder", "name": "Thunderbolt", "type": "muscle", "color": Color("1e4fd8"), "biome": "farm"},
	{"id": "outlaw", "name": "Outlaw 69", "type": "muscle", "color": Color("8b0000"), "biome": "desert"},
	{"id": "goliath", "name": "Goliath", "type": "muscle", "color": Color("2e2e2e"), "biome": "coast"},
	{"id": "dustdevil", "name": "Dust Devil", "type": "rally", "color": Color("e6c229"), "biome": "desert"},
	{"id": "glacier", "name": "Glacier WRC", "type": "rally", "color": Color("3aa0ff"), "biome": "snow"},
	{"id": "mudslinger", "name": "Mudslinger", "type": "rally", "color": Color("6b8e23"), "biome": "forest"},
	{"id": "bigfoot", "name": "Bigfoot", "type": "monster", "color": Color("ff3b3b"), "biome": "farm"},
	{"id": "crusher", "name": "Crusher", "type": "monster", "color": Color("7b2cbf"), "biome": "forest"},
	{"id": "yeti", "name": "Yeti", "type": "monster", "color": Color("e0f2ff"), "biome": "snow"},
	{"id": "belle", "name": "Belle 1957", "type": "classic", "color": Color("ff9fc0"), "biome": "coast"},
	{"id": "silver", "name": "Silver Arrow", "type": "classic", "color": Color("c0c0c0"), "biome": "meadow"},
	{"id": "emerald", "name": "Emerald Coupe", "type": "classic", "color": Color("0b6e4f"), "biome": "forest"},
	{"id": "sunrise", "name": "Sunrise Cabrio", "type": "classic", "color": Color("ffcc33"), "biome": "meadow"},
	# Rare super bikes.
	{"id": "raptor", "name": "Raptor RR", "type": "superbike", "color": Color("ff6a00"), "biome": "desert"},
	{"id": "blackbird", "name": "Blackbird", "type": "superbike", "color": Color("111111"), "biome": "forest"},
	{"id": "ghost", "name": "Ghost 1000", "type": "superbike", "color": Color("e8eef5"), "biome": "snow"},
	{"id": "inferno", "name": "Inferno V4", "type": "superbike", "color": Color("c1121f"), "biome": "farm"},
	{"id": "comet", "name": "Comet ZX", "type": "superbike", "color": Color("00b4d8"), "biome": "coast"},
]

var main
var terrain
var world
var spots := {}           # id -> Vector3 hiding place
var found: Array = []     # ids parked in the garage at least once
var _out := {}            # id -> car node currently in the world
var _tick := 0.0


func setup() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for r in RARE:
		var p := Vector3.ZERO
		for tries in 4000:
			var x := rng.randf_range(-terrain.HALF + 300.0, terrain.HALF - 300.0)
			var z := rng.randf_range(-terrain.HALF + 300.0, terrain.HALF - 300.0)
			if Vector2(x, z).length() < 700.0:
				continue
			if terrain.biome_at(x, z) != r.biome:
				continue
			var h: float = terrain.height(x, z)
			if h < terrain.SEA + 2.0 or terrain.on_road(x, z):
				continue
			var flat := true
			for o in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				if absf(terrain.height(x + o.x, z + o.y) - h) > 1.2:
					flat = false
			if not flat:
				continue
			p = Vector3(x, h, z)
			break
		spots[r.id] = p


func info(id: String) -> Dictionary:
	for r in RARE:
		if r.id == id:
			return r
	return {}


func is_found(id: String) -> bool:
	return id in found


# Position among collected vehicles of the same kind (cars or bikes).
func _display_index(id: String) -> int:
	var bike: bool = info(id).type == "superbike"
	var n := 0
	for f in found:
		if f == id:
			return n
		if (info(f).type == "superbike") == bike:
			n += 1
	return n


func _make(r: Dictionary, xf: Transform3D):
	var car = CAR.new()
	car.vtype = r.type
	car.body_color = r.color
	car.rare_id = r.id
	main.add_child(car)
	car.global_transform = xf
	return car


func deliver(id: String) -> void:
	if not is_found(id):
		return
	var r := info(id)
	if _out.has(id) and is_instance_valid(_out[id]):
		if _out[id].driver != null:
			return
		_out[id].queue_free()
	var f: Vector3 = main.cam_rig.forward_flat()
	var pos: Vector3 = main.player.global_position + f * 6.0 + Vector3.UP * 1.0
	var heading := Vector3(f.z, 0, -f.x)
	_out[id] = _make(r, Transform3D(Basis.looking_at(-heading, Vector3.UP), pos))
	main.ui.toast("%s delivered" % r.name)


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.4:
		return
	_tick = 0.0
	var pp: Vector3 = main.player.global_position
	for i in RARE.size():
		var r: Dictionary = RARE[i]
		var car = _out.get(r.id, null)
		if car != null and not is_instance_valid(car):
			_out.erase(r.id)
			car = null
		if car != null:
			# Collect when parked in the garage.
			if not is_found(r.id) and world.garage_zone.has_point(car.global_position) and car.linear_velocity.length() < 2.0:
				found.append(r.id)
				main.ui.toast("%s added to your collection  (%d/%d)" % [r.name, found.size(), RARE.size()])
				main.save_now(false)
			# Cars left far away go back to where they belong.
			if car.driver == null and car.global_position.distance_to(pp) > 450.0:
				car.queue_free()
				_out.erase(r.id)
			continue
		var home: Vector3
		var xf: Transform3D
		if is_found(r.id):
			var idx := _display_index(r.id)
			var slots: Array = world.bike_slots if r.type == "superbike" else world.garage_slots
			if idx >= slots.size():
				continue      # stored inside; the Garage app can still deliver it
			var slot: Transform3D = slots[idx]
			home = slot.origin
			xf = slot
		else:
			home = spots[r.id]
			if home == Vector3.ZERO:
				continue
			xf = Transform3D(Basis(Vector3.UP, float(i) * 1.7), home + Vector3.UP * 1.2)
		if home.distance_to(pp) < 140.0 and (is_found(r.id) or terrain.has_collision_at(home)):
			_out[r.id] = _make(r, xf)
