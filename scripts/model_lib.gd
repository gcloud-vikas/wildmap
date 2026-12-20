# Ready-made low-poly models (Kenney packs, CC0: free for any use, forever;
# see assets/kenney/LICENSE.txt). Loaded once on the main thread at start
# (Graphics Medium and up), turned into plain triangle lists with colours, so
# chunks / cars / buildings can copy them straight into their own mesh
# (MeshBuilder.add_model): one draw call per chunk, as before.
extends RefCounted

const DIR := "res://assets/kenney/"

# name -> {"v": PackedVector3Array, "n": PackedVector3Array, "c": PackedColorArray (linear), "aabb": AABB}
static var models := {}
static var loaded := false

# The packs' leaves are a minty teal: recoloured to the island's greens
# (by material name; sRGB). Wood, rock and flowers keep their colours.
const RECOLOR := {"leafsGreen": "5f9f3e", "leafsDark": "3f7a35", "grass": "6aa84f", "leafsGreenDark": "4c8a3a"}


static func load_all() -> void:
	if loaded:
		return
	loaded = true
	for sub in ["nature", "suburban", "cars"]:
		# list_directory knows the exported game's remapped files
		var files: PackedStringArray = ResourceLoader.list_directory(DIR + sub)
		if files.is_empty():
			var d := DirAccess.open(DIR + sub)
			if d != null:
				files = d.get_files()
		for f in files:
			# exported games list the imported files with .import / .remap
			var fn := f.trim_suffix(".import").trim_suffix(".remap")
			if not fn.ends_with(".glb") or models.has(fn.get_basename()):
				continue
			_load_one(DIR + sub + "/" + fn, fn.get_basename())


static func has(name: String) -> bool:
	return models.has(name)


static func _load_one(path: String, name: String) -> void:
	var ps = ResourceLoader.load(path)
	if ps == null or not (ps is PackedScene):
		return
	var root: Node = ps.instantiate()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	_walk(root, Transform3D.IDENTITY, v, n, c)
	root.free()
	if v.is_empty():
		return
	var ab := AABB(v[0], Vector3.ZERO)
	for p in v:
		ab = ab.expand(p)
	# its "paint": the most used strongly coloured colour (car body, house
	# roof), so it can be swapped for the game's own colour.
	var tally := {}
	for i in range(0, c.size(), 3):
		var col: Color = c[i]
		var cs := col.linear_to_srgb()
		if cs.s > 0.35 and cs.v > 0.25:
			var key := Color(snappedf(col.r, 0.01), snappedf(col.g, 0.01), snappedf(col.b, 0.01))
			tally[key] = tally.get(key, 0) + 1
	var paint = null
	var best := 0
	for key in tally:
		if tally[key] > best:
			best = tally[key]
			paint = key
	models[name] = {"v": v, "n": n, "c": c, "aabb": ab, "paint": paint}


static func _walk(node: Node, xf: Transform3D, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> void:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			var mat: Material = (node as MeshInstance3D).get_active_material(si)
			var base := Color.WHITE
			var img: Image = null
			if mat is BaseMaterial3D:
				base = (mat as BaseMaterial3D).albedo_color
				if RECOLOR.has(mat.resource_name):
					base = Color(RECOLOR[mat.resource_name])
				var tex: Texture2D = (mat as BaseMaterial3D).albedo_texture
				if tex != null:
					img = tex.get_image()
					if img != null and img.is_compressed():
						img.decompress()
			var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uv = arr[Mesh.ARRAY_TEX_UV]
			var idx = arr[Mesh.ARRAY_INDEX]
			var count: int = (idx as PackedInt32Array).size() if idx != null else pv.size()
			var nb := t.basis.inverse().transposed()
			for k in count:
				var i: int = (idx as PackedInt32Array)[k] if idx != null else k
				v.append(t * pv[i])
				n.append((nb * pn[i]).normalized() if pn.size() > i else Vector3.UP)
				var col := base
				if img != null and uv != null and (uv as PackedVector2Array).size() > i:
					var u: Vector2 = (uv as PackedVector2Array)[i]
					var px := clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1)
					var py := clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1)
					col = img.get_pixel(px, py) * base
				c.append(col.srgb_to_linear())
	for ch in node.get_children():
		# car wheels turn on their own: the car adds them; not baked in
		if String(ch.name).to_lower().begins_with("wheel"):
			continue
		_walk(ch, t, v, n, c)
