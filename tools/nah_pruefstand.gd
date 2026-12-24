## Pruefstand: eine Figur gross (ganz, Kopf, Gang) als a_nah_*.png. Kein Spielcode.
## Start: godot --path . --resolution 1600x900 -s res://tools/nah_pruefstand.gd -- [mann|frau]
extends SceneTree

const SHOTS := ["ganz", "kopf", "gang"]

var _world: Node3D
var _cam: Camera3D
var _frames := 0
var _shot := 0
var _figures: Array[FigureBody] = []
var _woman := false

func _initialize() -> void:
	_woman = "frau" in OS.get_cmdline_user_args() or "heldin" in OS.get_cmdline_user_args()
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
	env.environment.ssao_enabled = true
	_world.add_child(env)
	for d: Array in [[Vector3(-35, 35, 0), 1.2, Color(1.0, 0.9, 0.78)], [Vector3(-10, -140, 0), 0.7, Color(0.6, 0.7, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = d[0]
		sun.light_energy = d[1]
		sun.light_color = d[2]
		sun.shadow_enabled = true
		_world.add_child(sun)
	if "nacht" in OS.get_cmdline_user_args():
		# dieselbe Beleuchtung wie im Spiel, dazu eine warme Laterne von vorn
		for c in _world.get_children():
			c.free()
		_world.add_child(NightEnvironment.new())
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(1.6, 2.6, 2.2)
		lamp.light_color = Color(1.0, 0.66, 0.36)
		lamp.light_energy = 2.2
		lamp.omni_range = 7.0
		_world.add_child(lamp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_world.add_child(_cam)
	_build()

func _hat() -> String:
	for h: String in ["haube", "hut", "tschako", "muetze"]:
		if h in OS.get_cmdline_user_args():
			return h
	return "muetze" if "heldin" in OS.get_cmdline_user_args() else ""

func _build() -> void:
	for f in _figures:
		f.queue_free()
	_figures.clear()
	var kind: String = SHOTS[_shot]
	var turns: Array = [180, 145, 90, 0] if kind == "ganz" else [180, 140, 90]
	for i in turns.size():
		var f := FigureBody.new()
		if "heldin" in OS.get_cmdline_user_args():
			f.model_path = "res://assets/models/heldin.glb"
		_world.add_child(f)
		f.setup_look(FigureBody.npc_look(BS.NPCKind.ALLY, _woman, 1, false, {"dress": _woman, "long_hair": "heldin" in OS.get_cmdline_user_args(), "coat": "2c3646", "shirt": "c4beb0",
			"skin": "deb89c", "hair": "3a2616", "pants": "26242a", "accent": "6a1c22", "long_coat": not _woman, "hat": _hat()}))
		var spread := 0.95 if kind != "kopf" else 0.36
		f.position.x = (i - (turns.size() - 1) * 0.5) * spread
		f.rotation_degrees.y = turns[i]
		_figures.append(f)
	_cam.size = 2.15 if kind != "kopf" else 0.62
	_cam.position = Vector3(0, 0.93 if kind != "kopf" else 1.62, 6)

func _process(delta: float) -> bool:
	_frames += 1
	for i in _figures.size():
		if SHOTS[_shot] == "gang":
			_figures[i].pose(1.0 + i * 1.3, 1.0, 0.0, 0.0)
		else:
			_figures[i].pose(0.0, 0.0, 0.0, 0.0)
	if _frames < 14:
		return false
	root.get_texture().get_image().save_png("res://production/qa/evidence/a_nah_%s%s.png" % ["nacht_" if "nacht" in OS.get_cmdline_user_args() else "", SHOTS[_shot]])
	_shot += 1
	_frames = 0
	if _shot >= SHOTS.size():
		return true
	_build()
	return false
