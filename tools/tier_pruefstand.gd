extends SceneTree
## Pruefstand Tiere: stehend, Schritt, Trab, Grasen. Bild: production/qa/evidence/a_tiere.png

var _frames := 0
var _todo: Array = []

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
	cam.size = 6.0
	cam.position = Vector3(0, 0.2, 10)
	world.add_child(cam)
	cam.make_current()
	# [Art, x, y, Drehung, phase, walk, speed, t, Vergroesserung]
	var list := [[2, -5.6, 0.0, 90, 0.0, 0.0, 0.0, 0.0, 1.0], [2, -2.6, 0.0, 90, 1.0, 1.0, 1.4, 0.0, 1.0],
		[2, 0.4, 0.0, 90, 0.0, 1.0, 3.0, 0.0, 1.0], [2, 3.4, 0.0, 90, 0.0, 0.0, 0.0, 6.5, 1.0],
		[2, 6.4, 0.0, 150, 0.0, 0.0, 0.0, 0.0, 1.0], [4, -5.6, -1.9, 120, 1.0, 1.0, 1.0, 0.0, 1.8],
		[3, -2.6, -1.9, 120, 0.0, 0.0, 0.0, 0.0, 2.5], [0, 0.4, -1.9, 100, 0.0, 0.0, 0.0, 0.0, 5.0],
		[1, 3.4, -1.9, 120, 0.0, 0.0, 0.0, 0.0, 4.0]]
	for d: Array in list:
		var a := AnimalBody.new()
		world.add_child(a)
		a.setup(d[0], 3)
		a.process_mode = Node.PROCESS_MODE_DISABLED
		a.position = Vector3(d[1], d[2], 0)
		a.rotation_degrees.y = d[3]
		a.scale = Vector3.ONE * float(d[8])
		_todo.append(a.pose.bind(d[4], d[5], d[6], d[7]))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		for c: Callable in _todo:
			c.call()
	if _frames == 30:
		root.get_texture().get_image().save_png("res://production/qa/evidence/a_tiere.png")
		print("PRUEFSTAND Tiere")
		return true
	return false
