extends Node
var main
func _ready():
	var nav = main.nav
	var comp := {}
	var cid := 0
	for i in nav.nodes.size():
		if comp.has(i):
			continue
		var stack := [i]
		comp[i] = cid
		while stack.size() > 0:
			var c: int = stack.pop_back()
			for e in nav.edges[c]:
				if not comp.has(e[0]):
					comp[e[0]] = cid
					stack.append(e[0])
		cid += 1
	print("components: ", cid, " nodes ", nav.nodes.size())
	var sizes := {}
	for i in comp:
		sizes[comp[i]] = sizes.get(comp[i], 0) + 1
	print(sizes)
	for v in main.terrain.villages:
		var n: int = nav.nearest_node(Vector3(v.pos.x, 0, v.pos.y))
		print(v.name, " pos ", v.pos, " node ", nav.nodes[n], " comp ", comp[n])
	get_tree().quit()
