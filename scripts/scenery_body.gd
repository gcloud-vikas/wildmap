# A solid body for scenery people (street couples): you bump into them, and a
# punch or a shot reaches them (on_hit), but they have no health.
extends AnimatableBody3D

var on_hit := Callable()


func take_damage(amount: float, from = null) -> void:
	if on_hit.is_valid():
		on_hit.call(amount, from)
