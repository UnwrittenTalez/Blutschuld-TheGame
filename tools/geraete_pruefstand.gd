extends SceneTree
## Pruefstand Waffen und Getragenes. Bild: production/qa/evidence/a_geraete.png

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
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.4
	cam.position = Vector3(0, 0.7, 10)
	world.add_child(cam)
	cam.make_current()
	var i := 0
	for v: int in WeaponVisual.MODELS:
		var n := FigureBody.prop(WeaponVisual.MODELS[v])
		world.add_child(n)
		n.position = Vector3(-3.4 + (i % 3) * 1.2, 2.3 - (i / 3) * 0.35, 0)
		n.rotation_degrees.y = -90
		i += 1
	var items := ["laterne", "blendlaterne", "stange", "schirm", "korb", "eimer"]
	for k in items.size():
		var f := FigureBody.new()
		f.female = k % 2 == 1
		world.add_child(f)
		f.setup(Color8(60, 50, 44), Color8(40, 38, 40), Color8(214, 176, 150), Color8(52, 36, 26), Color8(120, 14, 22))
		f.position = Vector3(-3.0 + k * 1.2, -0.9, 0)
		f.rotation_degrees.y = 150
		f.set_held(items[k])
		_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames >= 3 and _frames < 6:
		for c: Callable in _todo:
			c.call()
	if _frames == 30:
		root.get_texture().get_image().save_png("res://production/qa/evidence/a_geraete.png")
		print("PRUEFSTAND Geraete")
		return true
	return false
