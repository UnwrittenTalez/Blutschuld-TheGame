extends SceneTree
## Pruefstand Wagen. Bild: production/qa/evidence/a_wagen.png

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
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.6
	cam.position = Vector3(0, 1.3, 14)
	world.add_child(cam)
	cam.make_current()
	for d: Array in [[0, -4.2, 90], [2, 1.8, 90], [1, 6.4, 145]]:
		var c := Carriage.new()
		world.add_child(c)
		c.park(Vector2.ZERO, 0.0, d[0])
		c.position = Vector3(d[1], 0, 0)
		c.rotation_degrees.y = d[2]

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 30:
		root.get_texture().get_image().save_png("res://production/qa/evidence/a_wagen.png")
		print("PRUEFSTAND Wagen")
		return true
	return false
