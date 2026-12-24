## Pruefstand: Strassengeraet (Bank, Karre, Leiter, Besen) nah als a_geraet.png. Kein Spielcode.
## Start: godot --path . --resolution 1600x900 -s res://tools/geraet_pruefstand.gd
extends SceneTree

var _frames := 0

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.31, 0.34)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.environment.ambient_light_energy = 0.7
	env.environment.ssao_enabled = true
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var batcher := MeshBatcher.new(WorldMaterials.new())
	var body := StaticBody3D.new()
	world.add_child(body)
	var dressing := CityDressing.new(AltstadtLayout.make(), batcher, body, world)
	var wood := CityDressing.WOOD
	# UE: x = Norden (Godot -z), y = Osten (Godot x); yaw 180 = Vorderseite zur Kamera
	dressing._prop("bench", Vector2(0, -250), 160.0, Vector3(50, 150, 90), wood)
	dressing._prop("barrow", Vector2(0, -30), 115.0, Vector3(150, 70, 75), CityDressing.DARK_WOOD)
	dressing._prop("broom", Vector2(0, 110), 180.0, Vector3(30, 30, 135), wood)
	dressing._prop("ladder", Vector2(0, 210), 150.0, Vector3(20, 55, 290), wood)
	dressing._prop("stool", Vector2(-40, 300), 180.0, Vector3(40, 40, 50), wood)
	batcher.commit(world)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 35.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.4, 2.0, 7.0), Vector3(0.2, 0.9, 0))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 20:
		return false
	root.get_texture().get_image().save_png("res://production/qa/evidence/a_geraet.png")
	return true
