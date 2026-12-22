extends SceneTree
## Kennzahlen des Grundrisses: godot --headless --path . -s res://src/core/layout_check.gd

func _init() -> void:
	var t := Time.get_ticks_msec()
	var l := AltstadtLayout.make()
	var kinds := {}
	for b in l.boxes:
		var n: String = WorldLayout.Kind.keys()[b.kind]
		kinds[n] = kinds.get(n, 0) + 1
	print("LAYOUT boxen=", l.boxes.size(), " ", kinds)
	print("LAYOUT boden=", l.ground.size(), " baeume=", l.trees.size(), " laternen=", l.lamps.size(), " schieber=", l.valves.size(),
		" gaerten=", l.gardens.size(), " knoten=", l.nodes.size(), " figuren=", l.spawns.size(), " ms=", Time.get_ticks_msec() - t)
	var lonely := 0
	for a in l.adj:
		if a.is_empty():
			lonely += 1
	var bad := 0
	for mk in l.markers:
		if l.inside_solid(mk.p):
			bad += 1
			print("LAYOUT Marker im Gebaeude: ", mk.id)
	print("LAYOUT knoten_ohne_nachbar=", lonely, " marker_im_solid=", bad, " start_frei=", not l.inside_solid(l.player_start, 30.0))
	quit()
