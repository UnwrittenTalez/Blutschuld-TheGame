extends Node3D
## Einstieg: baut die Altstadt und stellt eine Flugkamera bereit (bis Phase 2 die Spielfigur bringt).
## Argumente nach "--": --bs-shots speichert Pruefbilder und beendet sich,
## --bs-hell hellt die Nacht zum Pruefen auf (Bilder mit Endung _hell).

const SHOT_DIR := "res://production/qa/evidence/"
## Name, Standort (Nord, Ost, Hoehe in m), Blickziel (Nord, Ost, Hoehe)
const SHOTS := [
	["p1_01_kirchhof", [308.0, 6.0, 2.4], [330.0, -4.0, 4.0]],
	["p1_02_steinstrasse", [200.0, 0.5, 2.0], [240.0, 0.0, 3.0]],
	["p1_03_markt", [48.0, 75.0, 22.0], [-12.0, 10.0, 6.0]],
	["p1_04_burgstrasse", [20.0, -62.0, 2.0], [60.0, -61.5, 3.5]],
	["p1_05_hohes_ufer", [30.0, -151.0, 3.0], [80.0, -170.0, 2.0]],
	["p1_06_leineschloss", [-168.0, -55.0, 9.0], [-168.0, -120.0, 9.0]],
	["p1_07_uebersicht", [-260.0, 190.0, 190.0], [20.0, -60.0, 0.0]],
	["p1_08_umland", [120.0, 300.0, 120.0], [-100.0, -2500.0, 0.0]],
]

var layout: WorldLayout
var camera: Camera3D
var _yaw := 0.0
var _pitch := 0.0
var _speed := 8.0

func _ready() -> void:
	print("BS_SMOKE physics=", ProjectSettings.get_setting("physics/3d/physics_engine"))
	for cls in ["Terrain3D", "VoxelTerrain", "VoxelLodTerrain", "VoxelMesherTransvoxel", "EffekseerEmitter3D", "FastNoiseLite", "NavigationRegion3D"]:
		print("BS_SMOKE class ", cls, " = ", ClassDB.class_exists(cls))
	var t := Time.get_ticks_msec()
	layout = AltstadtLayout.make()
	var world := WorldBuilder.new()
	world.name = "Stadt"
	add_child(world)
	world.build(layout)
	var env := NightEnvironment.new()
	add_child(env)
	if "--bs-hell" in OS.get_cmdline_user_args():
		env.environment.ambient_light_energy = 6.0
		env.environment.fog_enabled = false
		env.environment.volumetric_fog_enabled = false
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 14000.0
	add_child(camera)
	_look(WorldLayout.to_3d(layout.player_start, 170.0), WorldLayout.to_3d(WorldLayout.m(300, -6), 150.0))
	camera.make_current()
	_build_terrain()
	print("BS_WORLD aufbau_ms=", Time.get_ticks_msec() - t)
	if "--bs-shots" in OS.get_cmdline_user_args():
		_take_shots()

func _build_terrain() -> void:
	if not DirAccess.dir_exists_absolute(TerrainBuilder.DATA_DIR):
		push_warning("Gelaende fehlt: src/tools/build_terrain.gd ausfuehren")
		return
	var terrain := TerrainBuilder.create()
	terrain.data_directory = TerrainBuilder.DATA_DIR
	add_child(terrain)
	terrain.set_camera(camera)
	TerrainBuilder.build_forest(self)
	TerrainBuilder.build_river(TerrainHeight.new(layout), self, _water())

func _water() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.035, 0.05, 0.055)
	m.roughness = 0.05
	m.metallic = 0.35
	return m

func _look(from: Vector3, to: Vector3) -> void:
	camera.position = from
	camera.look_at(to)
	_yaw = camera.rotation.y
	_pitch = camera.rotation.x

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_speed = minf(_speed * 1.25, 200.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_speed = maxf(_speed / 1.25, 1.0)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0025
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -1.5, 1.5)
		camera.rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if camera == null:
		return
	var move := Vector3.ZERO
	move.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	move.y = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var boost := 4.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	camera.position += camera.basis * move * _speed * boost * delta

func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	for s: Array in SHOTS:
		_look(WorldLayout.to_3d(WorldLayout.m(s[1][0], s[1][1]), s[1][2] * 100.0), WorldLayout.to_3d(WorldLayout.m(s[2][0], s[2][1]), s[2][2] * 100.0))
		for i in 40:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(SHOT_DIR + s[0] + ("_hell" if "--bs-hell" in OS.get_cmdline_user_args() else "") + ".png"))
		print("BS_SHOT ", s[0], " fps=", Engine.get_frames_per_second(), " objekte=",
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " aufrufe=",
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
