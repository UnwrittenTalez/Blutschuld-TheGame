class_name InteriorStyle
extends RefCounted
## Aussehen je Raumart (UE BSInteriorLook): Boden, Wand, Decke als [Material, Farbe].

var floor_look: Array
var wall: Array
var upper: Array
var panel: Array = []
var ceil_look: Array
var beam: Array = []
var has_panel := false
var has_beam := false
var panel_h := 0.0
var vault := false
var truss := false
var stone_stairs := true

static func make(rm: WorldLayout.Room) -> InteriorStyle:
	var s := InteriorStyle.new()
	s.vault = rm.vault
	var rubble := InteriorKit.look("ashlar", Color8(104, 98, 88))
	var brick := InteriorKit.look("brick", Color8(118, 70, 52))
	var planks := InteriorKit.look("planks", Color8(64, 50, 38))
	var parquet := InteriorKit.look("planks", Color8(92, 66, 46))
	var flags := InteriorKit.look("flags", Color8(84, 78, 70))
	var plaster := InteriorKit.look("plaster", Color8(196, 188, 170))
	var dark_panel := InteriorKit.look("planks", Color8(70, 46, 30))
	var wood := InteriorKit.look("planks", Color8(62, 44, 30))
	s.floor_look = flags
	s.wall = brick
	s.upper = brick
	s.ceil_look = brick
	match rm.style:
		"gruft", "gewoelbe":
			s._walls(rubble, rubble)
			s.vault = true
		"keller":
			s.floor_look = InteriorKit.look("brick", Color8(96, 62, 48))
			s.vault = true
		"archiv":
			s.vault = true
		"praxis":
			s.floor_look = planks
			s._walls(plaster, InteriorKit.look("plaster", Color8(210, 204, 190)))
			s._panel(InteriorKit.look("planks", Color8(150, 150, 136)), 110.0)
			s._beam(wood)
		"kontor":
			s.floor_look = planks
			s._walls(InteriorKit.look("plaster", Color8(176, 164, 140)), plaster)
			s._panel(dark_panel, 100.0)
			s._beam(wood)
		"schankstube":
			s.floor_look = planks
			s._walls(InteriorKit.look("plaster", Color8(168, 150, 122)), InteriorKit.look("plaster", Color8(120, 104, 84)))
			s._panel(dark_panel, 120.0)
			s._beam(InteriorKit.look("timber", Color8(40, 28, 20)))
		"ratssaal":
			s.floor_look = parquet
			s._walls(InteriorKit.look("plaster", Color8(150, 120, 84)), InteriorKit.look("planks", Color8(96, 66, 42)))
			s.wall = dark_panel
			s._panel(dark_panel, 230.0)
			s.has_beam = true
			s.beam = InteriorKit.look("timber", Color8(54, 36, 24))
		"kammer":
			s.floor_look = parquet
			s._walls(InteriorKit.look("plaster", Color8(108, 38, 42)), InteriorKit.look("plaster", Color8(222, 216, 204)))
			s._panel(InteriorKit.look("plaster", Color8(214, 208, 196)), 95.0)
		"rittersaal":
			s.floor_look = parquet
			s._walls(InteriorKit.look("plaster", Color8(214, 206, 190)), InteriorKit.look("plaster", Color8(226, 220, 208)))
			s._panel(InteriorKit.look("plaster", Color8(190, 182, 166)), 120.0)
		"gerichtssaal":
			s.floor_look = planks
			s._walls(InteriorKit.look("plaster", Color8(196, 184, 160)), InteriorKit.look("planks", Color8(78, 58, 40)))
			s._beam(InteriorKit.look("timber", Color8(46, 32, 22)))
			s.truss = true
		"mahlstube":
			s.floor_look = planks
			s._walls(InteriorKit.look("plaster", Color8(150, 136, 112)), InteriorKit.look("planks", Color8(70, 52, 36)))
			s._beam(InteriorKit.look("timber", Color8(50, 36, 24)))
			s.truss = true
		"kirche":
			s.floor_look = InteriorKit.look("flags", Color8(126, 118, 102))
			s._walls(InteriorKit.look("plaster", Color8(206, 198, 182)), InteriorKit.look("plaster", Color8(200, 192, 176)))
			s.wall = brick
			s._panel(brick, 420.0)
			s.vault = true
	return s

func _walls(w: Array, c: Array) -> void:
	wall = w
	upper = w
	ceil_look = c

func _panel(l: Array, h: float) -> void:
	panel = l
	panel_h = h
	has_panel = true

func _beam(l: Array) -> void:
	beam = l
	has_beam = true
	stone_stairs = false
