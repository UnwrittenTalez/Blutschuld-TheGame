## Pruefstand: Moebelarten nebeneinander als Bild (kein Spielcode).
## Start: godot --path . --resolution 1600x600 -s res://tools/moebel_pruefstand.gd
extends SceneTree

const PIECES := [["chair", 45, 45, 100, 0], ["chair", 55, 55, 115, 1], ["table", 120, 70, 76, 0], ["bench", 40, 180, 45, 0],
	["screen", 20, 180, 170, 0], ["cabinet", 50, 130, 200, 1]]

var _frames := 0

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22, 0.23, 0.26)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var room := WorldLayout.Room.new()
	var batcher := MeshBatcher.new(WorldMaterials.new())
	var kit := InteriorKit.new(batcher, room, 0.0)
	var x := -500.0
	var list: Array = PIECES
	for p: Array in list:
		var f := {"kind": p[0], "p": Vector2(0, x), "yaw": 150.0, "size": Vector3(p[1], p[2], p[3]), "var": p[4]}
		InteriorFurniture.build(kit, InteriorStyle.make(room), f)
		x += 200.0
	batcher.commit(world)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.4
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.4, 8), Vector3(0, 0.9, 0))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	root.get_texture().get_image().save_png("res://production/qa/evidence/a_moebel.png")
	return true
