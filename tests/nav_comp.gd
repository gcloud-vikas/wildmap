extends Node
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 5:
		return
	var nav = main.nav
	var comp := {}
	var sizes := []
	for i in nav.nodes.size():
		if comp.has(i):
			continue
		var c := sizes.size()
		var st := [i]
		comp[i] = c
		var n := 0
		while st.size() > 0:
			var x: int = st.pop_back()
			n += 1
			for e in nav.edges[x]:
				if not comp.has(e[0]):
					comp[e[0]] = c
					st.append(e[0])
		sizes.append(n)
	print("GAPS ", nav.join_gaps)
	print("COMPS ", sizes.size(), " sizes ", sizes.slice(0, 20))
	var radio = main.story.anchor("p:radio:front")
	var g: int = nav.nearest_node(radio)
	print("RADIO node ", nav.nodes[g], " comp ", comp[g], " size ", sizes[comp[g]], " edges ", nav.edges[g])
	# Track roads: how many segments have the 'dirt' flag
	print("roads ", main.terrain.roads.size(), " sample ", main.terrain.roads[0])
	get_tree().quit()
