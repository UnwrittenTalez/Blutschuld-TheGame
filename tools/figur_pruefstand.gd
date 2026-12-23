extends SceneTree
## Pruefstand fuer erzeugte Figuren. Bilder: a_figur.png (ganz), a_figur_nah.png (Koepfe, Hand), a_figur_gang.png.
## Aufruf: godot --path . -s res://tools/figur_pruefstand.gd

const OUT := "res://production/qa/evidence/a_figur%s.png"

var _frames := 0
var _shot := 0
var _cam: Camera3D
var _world: Node3D
var _todo: Array = []  # Callables; erst im Baum posieren

func _initialize() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22, 0.23, 0.26)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_world.add_child(env)
	for d: Array in [[Vector3(-35, 35, 0), 1.2, Color(1.0, 0.9, 0.78)], [Vector3(-10, -140, 0), 0.7, Color(0.6, 0.7, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = d[0]
		sun.light_energy = d[1]
		sun.light_color = d[2]
		sun.shadow_enabled = true
		_world.add_child(sun)
	_cam = Camera3D.new()
	_world.add_child(_cam)
	_build()

func _figure(female: bool, x: float, yaw: float, hat: bool = false) -> FigureBody:
	var f := FigureBody.new()
	f.female = female
	_world.add_child(f)
	if female:
		f.setup(Color8(96, 56, 70), Color8(40, 38, 40), Color8(224, 188, 164), Color8(96, 56, 32), Color8(120, 14, 22))
	else:
		f.setup(Color8(44, 54, 70), Color8(40, 38, 40), Color8(214, 176, 150), Color8(52, 36, 26), Color8(120, 14, 22))
	f.position.x = x
	f.rotation_degrees.y = yaw
	f.set_part_visible("hut", hat)
	return f

func _roles() -> void:
	var list := [[BS.NPCKind.WATCHMAN, false, false, 3], [BS.NPCKind.LICHTWACHE, false, false, 4],
		[BS.NPCKind.BOUND, false, false, 5], [BS.NPCKind.BOUND, false, true, 6], [BS.NPCKind.LAMPLIGHTER, false, false, 7],
		[BS.NPCKind.VAMPIRE, false, false, 8], [BS.NPCKind.PEDESTRIAN, true, false, 2], [BS.NPCKind.PEDESTRIAN, true, false, 11],
		[BS.NPCKind.PEDESTRIAN, false, false, 13], [BS.NPCKind.BEGGAR, false, false, 17]]
	for i in list.size():
		var f := FigureBody.new()
		_world.add_child(f)
		f.setup_look(FigureBody.npc_look(list[i][0], list[i][1], list[i][3], list[i][2]))
		f.position.x = (i - 4.5) * 0.75
		f.rotation_degrees.y = 160
		_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
	_cam.size = 2.8
	_cam.position = Vector3(0, 0.95, 6)

func _poses() -> void:
	var set_ups: Array = [
		func(f: FigureBody) -> void: f.guard = true,
		func(f: FigureBody) -> void: f.flinch(),
		func(f: FigureBody) -> void: f.drinking = true,
		func(f: FigureBody) -> void: f.bitten = true,
		func(f: FigureBody) -> void: f.carrying = true,
		func(f: FigureBody) -> void: f.carried = true,
		func(_f: FigureBody) -> void: pass,
		func(_f: FigureBody) -> void: pass]
	for i in set_ups.size():
		var root_node := Node3D.new()
		_world.add_child(root_node)
		root_node.position.x = (i - 3.5) * 0.95
		root_node.rotation_degrees.y = 100
		var f := FigureBody.new()
		root_node.add_child(f)
		f.setup_look(FigureBody.npc_look(BS.NPCKind.PEDESTRIAN, i == 3, 13 + i))
		(set_ups[i] as Callable).call(f)
		var down := i >= 5
		var secs := 0.12 if i == 1 else (0.33 if i == 6 else 1.0)
		_todo.append(func() -> void:
			f.animate(0.001, false, false, false, 0.0)
			f.animate(secs, false, false, down, 0.0))
		if i == 1:
			_todo.append(func() -> void: f.flinch(); f.animate(0.01, false, false, false, 0.0))
	_cam.size = 2.8
	_cam.position = Vector3(0, 0.95, 6)

func _heldinnen() -> void:
	for i in 4:
		var f := FigureBody.new()
		f.female = i < 3
		f.model_path = "res://assets/models/heldin.glb" if i < 3 else ""
		_world.add_child(f)
		f.setup(Color8(44, 54, 70), Color8(34, 32, 34), Color8(232, 200, 180), Color8(78, 44, 28), Color8(150, 10, 18))
		f.set_part_visible("schoss", false)
		f.set_part_visible("muetze", true)
		f.set_part_visible("langhaar", i < 3)
		f.tint_part("muetze", "coat_color", Color8(30, 34, 44))
		f.tint_part("figur", "shirt_color", Color8(150, 138, 110))
		f.position.x = (i - 1.5) * 1.0
		f.rotation_degrees.y = [180.0, 100.0, 0.0, 160.0][i]
		_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
	_cam.size = 2.4
	_cam.position = Vector3(0, 0.95, 6)

func _heldin_bewegt() -> void:
	var names := ["", "stockdegen", "saebel", "dolch", "totschlaeger", "hammer", "pistole"]
	for i in 9:
		var f := FigureBody.new()
		f.female = true
		f.model_path = "res://assets/models/heldin.glb"
		_world.add_child(f)
		f.setup(Color8(44, 54, 70), Color8(34, 32, 34), Color8(232, 200, 180), Color8(78, 44, 28), Color8(150, 10, 18))
		f.set_part_visible("schoss", false)
		f.set_part_visible("muetze", true)
		f.set_part_visible("langhaar", true)
		f.position.x = (i - 4.5) * 0.85
		f.rotation_degrees.y = 110
		if i < 3:
			f.guard = i == 2
			_todo.append(func() -> void:
				if f.guard:
					f.animate(0.001, false, false, false, 0.0)
					f.animate(1.0, false, false, false, 0.0)
				else:
					f.pose(PI * 0.5, 1.0, float(i == 1), 0.0))
		else:
			var weapon := FigureBody.prop(names[i - 3 + 1])
			_todo.append(func() -> void:
				f.pose(0.0, 0.0, 0.0, 0.0)
				f.add_child(weapon)
				weapon.global_position = f.hand_world())
	_cam.size = 2.8
	_cam.position = Vector3(0, 0.95, 6)

func _koepfe() -> void:
	for i in 8:
		var f := FigureBody.new()
		_world.add_child(f)
		f.setup_look(FigureBody.npc_look(BS.NPCKind.ALLY, i >= 4, 1, false,
			{"dress": i >= 4, "face": i % 4, "hair": "5a3c24" if i % 4 < 3 else "8c8c92", "skin": "deb89c", "coat": "342c28", "shirt": "c4beb0"}))
		f.position.x = (i - 3.5) * 0.3
		f.rotation_degrees.y = 165
		_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
	_cam.size = 0.9
	_cam.position = Vector3(0, 1.62, 6)

func _build() -> void:
	for n in _world.get_children():
		if n is FigureBody or n.get_class() == "Node3D":
			n.free()
	_todo.clear()
	_cam.make_current()
	if _shot == 7:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_koepfe()
	elif _shot == 6:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_heldin_bewegt()
	elif _shot == 5:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_heldinnen()
	elif _shot == 4:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_poses()
	elif _shot == 3:
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_roles()
	elif _shot == 0:  # ganze Figur
		var spec := [[false, 180, false], [false, 145, true], [false, 90, false], [false, 0, false], [true, 180, false],
			[true, 145, true], [true, 90, false], [true, 0, false]]
		for i in spec.size():
			var f := _figure(spec[i][0], (i - 3.5) * 0.8, spec[i][1], spec[i][2])
			_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = 2.6
		_cam.position = Vector3(0, 0.95, 6)
	elif _shot == 1:  # Koepfe und Hand
		var spec := [[false, 180, false], [false, 135, false], [false, 90, false], [true, 180, false], [true, 135, false],
			[true, 135, true]]
		for i in spec.size():
			var f := _figure(spec[i][0], (i - 2.5) * 0.34, spec[i][1], spec[i][2])
			_todo.append(f.pose.bind(0.0, 0.0, 0.0, 0.0))
		_cam.size = 0.9
		_cam.position = Vector3(0, 1.62, 6)
	else:  # Gang, Lauf, Schlag, am Boden
		var poses := [[0.0, 1.0, 0.0, 0.0, 1.0], [1.57, 1.0, 0.0, 0.0, 1.0], [0.0, 1.0, 1.0, 0.0, 1.0],
			[1.57, 1.0, 1.0, 0.0, 1.0], [0.0, 0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0, 0.4]]
		for i in poses.size():
			var f := _figure(false, (i - 3.0) * 1.05, 100)
			_todo.append(f.pose.bind(poses[i][0], poses[i][1], poses[i][2], poses[i][3], 0.0, 0.0, poses[i][4]))
			var w := _figure(true, (i - 3.0) * 1.05, 100)
			w.position.y = -2.0
			_todo.append(w.pose.bind(poses[i][0], poses[i][1], poses[i][2], poses[i][3], 0.0, 0.0, poses[i][4]))
		var lie := _figure(false, 3.6, 90)
		_todo.append(lie.animate.bind(0.016, false, false, true, 0.0))
		_cam.size = 4.2
		_cam.position = Vector3(0.1, -0.1, 8)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		for c: Callable in _todo:
			c.call()
	if _frames == 40:
		var path: String = OUT % ["", "_nah", "_gang", "_rollen", "_posen", "_heldin", "_heldin_bewegt", "_koepfe"][_shot]
		root.get_texture().get_image().save_png(path)
		print("PRUEFSTAND ", path)
		_shot += 1
		if _shot > 7:
			return true
		_frames = 0
		_build()
	return false
