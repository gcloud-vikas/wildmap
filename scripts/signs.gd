# Readable 3D name signs (shops, buildings, villages). The text faces +Z of
# the node, so give it a basis whose Z axis points out from the wall.
extends RefCounted


static func make(text: String, height_m := 1.0, col := Color.WHITE, outline := Color(0.08, 0.1, 0.16)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 14
	l.pixel_size = height_m / 64.0
	l.modulate = col
	l.outline_modulate = outline
	l.double_sided = false
	l.no_depth_test = false
	l.shaded = false
	l.visibility_range_end = 260.0
	return l


static func on_wall(parent: Node, text: String, pos: Vector3, normal: Vector3, height_m := 1.0, col := Color.WHITE) -> Label3D:
	var l := make(text, height_m, col)
	parent.add_child(l)
	var n := normal.normalized()
	var lat := Vector3(n.z, 0, -n.x)
	l.global_transform = Transform3D(Basis(lat, Vector3.UP, n), pos + n * 0.08)
	return l
