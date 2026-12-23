extends SceneTree
## Rendert die Vorlagen der Gemaelde aus den eigenen Figuren; gemaelde.py macht daraus Bilder.
## Aufruf: godot --path . --resolution 600x800 -s res://tools/gemaelde.gd -- <zielordner>

var _world: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D
var _todo: Array[Callable] = []
var _frames := 0
var _shot := 0
const COUNT := 5

func _initialize() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.07, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.28, 0.22)
	_world.add_child(env)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-35, 40, 0)
	_sun.light_color = Color(1.0, 0.86, 0.66)
	_sun.light_energy = 1.2
	_world.add_child(_sun)
	_cam = Camera3D.new()
	_world.add_child(_cam)
	_build()

func _figure(pos: Vector3, yaw: float, look: Dictionary) -> FigureBody:
	var f := FigureBody.new()
	_world.add_child(f)
	f.setup_look(FigureBody.npc_look(BS.NPCKind.ALLY, bool(look.get("dress", false)), 1, false, look))
	f.position = pos
	f.rotation_degrees.y = yaw
	_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
	return f

func _box(pos: Vector3, size: Vector3, color: Color, glow: bool = false) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	m.material_override = mat
	m.position = pos
	_world.add_child(m)

func _quill() -> void:
	_box(Vector3(0.265, 0.88, 0.0), Vector3(0.014, 0.19, 0.006), Color(0.93, 0.9, 0.82), true)
	var feather := _world.get_child(_world.get_child_count() - 1) as MeshInstance3D
	feather.rotation_degrees.z = -38.0

func _build() -> void:
	for n in _world.get_children():
		if n is FigureBody or n is MeshInstance3D:
			n.free()
	_todo.clear()
	if _shot < 4:
		var looks: Array = [
			{"coat": "1c1a1e", "shirt": "d8d2c4", "hair": "8c8c92", "skin": "d6baa6", "accent": "1a181c", "long_coat": true, "face": 3},
			{"coat": "4a1c22", "shirt": "d8d2c4", "hair": "3c1e14", "skin": "ecccb4", "dress": true, "face": 0},
			{"coat": "26324a", "shirt": "d8d2c4", "hair": "101012", "skin": "deb89c", "accent": "2a3044", "long_coat": true, "face": 1},
			{"coat": "2e382c", "shirt": "d8d2c4", "hair": "b09260", "skin": "f0d6c4", "dress": true, "shawl": true, "face": 2}]
		_figure(Vector3.ZERO, [160.0, 200.0, 195.0, 165.0][_shot], looks[_shot])
		_cam.fov = 26.0
		_cam.position = Vector3(0, 1.52, 1.75)
		_cam.rotation_degrees = Vector3(-3, 0, 0)
	else:
		# Die Vereinigung der Staedte 1824: zwei Tische, zwei Hoefe, ein Advokat im schwarzen Rock
		_cam.fov = 40.0
		_cam.position = Vector3(0, 2.1, 5.2)
		_cam.rotation_degrees = Vector3(-12, 0, 0)
		_box(Vector3(0, -0.05, 0), Vector3(12, 0.1, 10), Color(0.2, 0.12, 0.07))
		_box(Vector3(0, 1.8, -2.2), Vector3(12, 4.0, 0.1), Color(0.16, 0.09, 0.07))
		for side: float in [-1.0, 1.0]:
			_box(Vector3(side * 1.6, 0.78, 0.1), Vector3(1.5, 0.08, 0.7), Color(0.28, 0.14, 0.08))
			_box(Vector3(side * 1.6, 0.4, 0.1), Vector3(1.3, 0.7, 0.5), Color(0.3, 0.06, 0.07) if side < 0 else Color(0.06, 0.1, 0.24))
			for k in 3:
				var x := side * (1.0 + k * 0.62)
				_figure(Vector3(x, 0, -0.65 - 0.2 * (k % 2)), 180.0 + side * 30.0,
					{"coat": "582828" if side < 0 else "26324a", "long_coat": true, "dress": k == 1, "accent": "d8d2c4"})
		_figure(Vector3(0, 0, -0.1), 180.0, {"coat": "0c0b0e", "pants": "0c0b0e", "long_coat": true, "accent": "0c0b0e"})
		# Die Feder in der Hand
		_quill()
		# Kerzen auf Messingtellern auf beiden Tischen
		for x: float in [-2.15, -1.6, -1.05, 1.05, 1.6, 2.15]:
			_box(Vector3(x, 0.832, 0.2), Vector3(0.09, 0.024, 0.09), Color(0.5, 0.36, 0.12))
			_box(Vector3(x, 0.944, 0.2), Vector3(0.028, 0.2, 0.028), Color(0.9, 0.85, 0.7))
			_box(Vector3(x, 1.07, 0.2), Vector3(0.022, 0.05, 0.022), Color(1.0, 0.65, 0.25), true)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		for c: Callable in _todo:
			c.call()
	if _frames == 30:
		var path := "%s/vorlage_%d.png" % [OS.get_cmdline_user_args()[0], _shot]
		root.get_texture().get_image().save_png(path)
		_shot += 1
		if _shot >= COUNT:
			return true
		_frames = 0
		_build()
	return false
