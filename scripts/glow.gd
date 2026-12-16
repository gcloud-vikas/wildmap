# Shared glowing materials (street lamps, headlights, tail lights) that turn
# on at night. One material each, so every lamp and car switches together.
extends RefCounted

static var _lamp: StandardMaterial3D
static var _head: StandardMaterial3D
static var _tail: StandardMaterial3D
static var _ind: StandardMaterial3D


static func _make(col: Color, dim: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = dim
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.4
	return m


static func lamp() -> StandardMaterial3D:
	if _lamp == null:
		_lamp = _make(Color("ffd98a"), Color("d8d2c0"))
	return _lamp


static func head() -> StandardMaterial3D:
	if _head == null:
		_head = _make(Color("fff4cf"), Color("fff6c8"))
	return _head


static func tail() -> StandardMaterial3D:
	if _tail == null:
		_tail = _make(Color("ff2a1a"), Color("b0201a"))
	return _tail


# Turn indicators: always lit amber (they blink by showing/hiding).
static func indicator() -> StandardMaterial3D:
	if _ind == null:
		_ind = _make(Color("ffa000"), Color("ff9800"))
		_ind.emission_energy_multiplier = 2.0
	return _ind


# 0 = day, 1 = full night.
static func set_night(k: float) -> void:
	lamp().emission_energy_multiplier = k * 3.0
	head().emission_energy_multiplier = 0.4 + k * 3.5
	tail().emission_energy_multiplier = 0.3 + k * 2.5
