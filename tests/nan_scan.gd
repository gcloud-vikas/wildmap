extends Node
var main
var f := 0
var seen := {}
func _process(_d: float) -> void:
	f += 1
	if f % 10 != 0:
		return
	_scan(get_tree().root)
func _scan(n: Node) -> void:
	if n is Node3D:
		var t: Transform3D = (n as Node3D).transform
		if not (t.origin.is_finite() and t.basis.x.is_finite() and t.basis.y.is_finite() and t.basis.z.is_finite()):
			var k := str(n.get_path())
			if not seen.has(k):
				seen[k] = true
				var pa = n.get_parent()
				if pa is VehicleBody3D:
					print("NAN car vtype=", pa.get("vtype"), " ai=", pa.get("ai"), " freeze=", pa.freeze, " mode=", pa.freeze_mode, " sleeping=", pa.sleeping, " lv=", pa.linear_velocity, " steer=", pa.steering, " ef=", pa.engine_force, " wheel r=", n.wheel_radius, " rpm=", n.get_rpm(), " frame=", Engine.get_physics_frames())
				print("NAN node ", k, " class=", n.get_class(), " script=", n.get_script().resource_path if n.get_script() else "", " parent=", n.get_parent().name, " t=", t)
	for c in n.get_children():
		_scan(c)
