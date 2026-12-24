extends Node3D
## Einstieg: baut die Altstadt und setzt die Spielfigur hinein.
## Argumente nach "--": --bs-shots speichert Pruefbilder (Flugkamera) und beendet sich,
## --bs-hell hellt die Nacht zum Pruefen auf (Bilder mit Endung _hell),
## --bs-selftest spielt den Selbsttest ab (SELFTEST-Zeilen wie UE), --bs-fly Flugkamera statt Spielfigur,
## --bs-combat-shots Kampfbilder p2_* speichern, --bs-night-shots Nachtbilder p3_* (Gruft, Dialog, Ballhof),
## --bs-city-shots Stadtleben p4_* (Markt, Feuerkorb, Droschkenstand, Schmiede),
## --bs-room-shots ein Bild je Innenraum (p4_raum_*).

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
var player: PlayerCharacter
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
	var user_args := OS.get_cmdline_user_args()
	world.dynamic_breakables = not ("--bs-shots" in user_args or "--bs-fly" in user_args)
	world.build(layout)
	var env := NightEnvironment.new()
	add_child(env)
	if "--bs-hell" in OS.get_cmdline_user_args():
		env.environment.ambient_light_energy = 6.0
		env.environment.fog_enabled = false
		env.environment.volumetric_fog_enabled = false
	var args := OS.get_cmdline_user_args()
	var fly := "--bs-shots" in args or "--bs-fly" in args
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 14000.0
	add_child(camera)
	_look(WorldLayout.to_3d(layout.player_start, 170.0), WorldLayout.to_3d(WorldLayout.m(300, -6), 150.0))
	camera.make_current()
	var director := get_node("/root/Director") as NightDirector
	director.layout = layout
	director.world_root = self
	director.ground_z = world.ground_z
	director.chimneys = world.chimneys
	director.room_changed.connect(func(id: String) -> void: env.set_indoor(id != ""))
	if director.game == null:
		director.game = get_node("/root/Game") as GameState
	if not fly:
		_spawn_player(director)
	_build_terrain()
	print("BS_WORLD aufbau_ms=", Time.get_ticks_msec() - t)
	if "--bs-shots" in args:
		_take_shots()
	elif "--bs-selftest" in args:
		var st := SelfTest.new()
		st.game = get_node("/root/Game") as GameState
		st.director = director
		st.player = player
		st.world_root = self
		st.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(st)
	elif "--bs-combat-shots" in args:
		_combat_shots(director)
	elif "--bs-motion-shots" in args:
		_motion_shots(director)
	elif "--bs-perf" in args:
		_perf(director)
	elif "--bs-face-shots" in args:
		_face_shots(director)
	elif "--bs-fx-shots" in args:
		_fx_shots(director)
	elif "--bs-night-shots" in args:
		_night_shots(director)
	elif "--bs-city-shots" in args:
		_city_shots(director)
	elif "--bs-room-shots" in args:
		_room_shots(director)
	elif not fly:
		director.start_night()

func _spawn_player(director: NightDirector) -> void:
	player = PlayerCharacter.new()
	player.name = "Spielfigur"
	add_child(player)
	player.place_at(layout.player_start, layout.player_start_yaw)
	player.global_position.y = 0.05
	player.camera.make_current()
	camera.current = false
	var input := PlayerInput.new()
	input.player = player
	add_child(input)
	var hud := CombatHud.new()
	hud.player = player
	hud.director = director
	hud.game = player.game
	add_child(hud)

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
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and camera.current:
		_yaw -= event.relative.x * 0.0025
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -1.5, 1.5)
		camera.rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	if camera == null or not camera.current:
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

## Kampfbilder: Gegner vor der Figur, leichter Schlag, Deckung, Pistole (p2_*).
func _combat_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var game := player.game
	for w in Weapons.all():
		if not game.campaign.weapons.has(w.id) and w.id != Weapons.PISTOL_ID:
			game.campaign.weapons.append(w.id)
	game.campaign.pistol = true
	game.campaign.pistol_loaded = true
	game.campaign.bullets = 3
	for i in 30:
		await get_tree().process_frame
	var foe := NPC.new()
	foe.init_npc(BS.NPCKind.BOUND, "Gebundener", "bildfeind", BS.NPCState.IDLE)
	add_child(foe)
	foe.global_position = WorldLayout.to_3d(player.pos2d() + player.facing2d() * 200.0, 5.0)
	foe.face_2d(-player.facing2d())
	var shots := [["p2_01_saebel", "saebel", "attack"], ["p2_02_deckung", "stockdegen", "block"], ["p2_03_hammer", "hammer", "heavy"], ["p2_04_pistole", "faeuste", "pistol"]]
	for s: Array in shots:
		player.equip_weapon(s[1], false)
		player.release_block()
		player.stamina = player.max_stamina
		player.attack_cd = 0.0
		player.heavy_cd = 0.0
		foe.health = foe.max_health
		foe.state = BS.NPCState.IDLE
		foe.velocity = Vector3.ZERO
		foe.global_position = WorldLayout.to_3d(player.pos2d() + player.facing2d() * 170.0, 5.0)
		foe.face_2d(-player.facing2d())
		# Kamera schraeg von der Seite, damit Gegner und Waffe sichtbar sind
		player.control_yaw = player.yaw_ue() - 55.0
		player.control_pitch = -18.0
		match s[2]:
			"attack":
				player.do_attack()
				for i in 4:
					await get_tree().physics_frame
			"block":
				player.press_block()
				for i in 20:
					await get_tree().physics_frame
			"heavy":
				player.do_heavy()
				for i in 30:
					await get_tree().physics_frame
			"pistol":
				player.fire_pistol()
				for i in 6:
					await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + s[0] + ".png"))
		print("BS_SHOT ", s[0])
		for i in 40:
			await get_tree().physics_frame
	get_tree().quit()

## Bewegungsbilder im Spiel: Waffen, Deckung, Biss, Tragen, Fallen (Johanne, Kamera schraeg von vorn).
func _motion_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var game := player.game
	game.new_campaign(BS.Imprint.HELFER, 0)
	director.start_night()
	director.banner_queue.clear()
	director.banner_l = 0.0
	director.game_minute = 22.5 * 60.0
	for w in Weapons.all():
		if not game.campaign.weapons.has(w.id) and w.id != Weapons.PISTOL_ID:
			game.campaign.weapons.append(w.id)
	player.place_at(Vector2(1500, 3800), 0.0)
	camera.make_current()
	var view := func(height: float, turn: float, dist: float) -> void:
		var f := player.facing2d().rotated(deg_to_rad(turn))
		var here := WorldLayout.to_3d(player.pos2d(), 0.0)
		_look(here + Vector3(f.y, 0, -f.x) * dist + Vector3(0, height, 0), here + Vector3(0, 1.0, 0))
	for id: String in ["stockdegen", "saebel", "dolch", "totschlaeger", "hammer"]:
		player.equip_weapon(id, false)
		view.call(1.6, 40.0, 2.6)
		for i in 30:
			await get_tree().physics_frame
		await _shot("p5_waffe_" + id)
	# Gehen mit Saebel: zwei Bilder zu verschiedenen Schrittphasen
	player.equip_weapon("saebel", false)
	var step := player.facing2d() * 2.4
	var walked := 0
	for shot_at: int in [40, 69]:
		while walked < shot_at:
			player.place_at(player.pos2d() + step, player.yaw_ue())
			await get_tree().physics_frame
			walked += 1
		view.call(1.4, 90.0, 2.8)
		await _shot("p5_gang_saebel_%d" % shot_at)
	player.place_at(Vector2(1500, 3800), 0.0)
	player.press_block()
	for i in 30:
		await get_tree().physics_frame
	await _shot("p5_deckung")
	player.release_block()
	player.equip_weapon("faeuste", false)
	var foe := NPC.new()
	foe.init_npc(BS.NPCKind.PEDESTRIAN, "Passant", "bildopfer", BS.NPCState.IDLE)
	add_child(foe)
	foe.global_position = WorldLayout.to_3d(player.pos2d() + player.facing2d() * 90.0, 5.0)
	foe.face_2d(player.facing2d())
	for i in 20:
		await get_tree().physics_frame
	view.call(1.7, 90.0, 2.8)
	print("BS_SHOT abstand=", player.pos2d().distance_to(foe.pos2d()))
	director.start_kiss(foe, 0)
	for i in 60:
		await get_tree().physics_frame
	await _shot("p5_biss")
	print("BS_SHOT abstand_biss=", player.pos2d().distance_to(foe.pos2d()))
	director.stop_kiss()
	for i in 20:
		await get_tree().physics_frame
	foe.take_hit(9999.0, player.global_position, true)
	for i in 14:
		await get_tree().physics_frame
	await _shot("p5_fall")
	for i in 60:
		await get_tree().physics_frame
	await _shot("p5_liegt")
	print("BS_SHOT opfer=", foe.state, " abst=", player.pos2d().distance_to(foe.pos2d()), " phase=", director.phase, " spielt=", player._playing())
	foe.state = BS.NPCState.DEAD
	player.do_interact()
	for i in 40:
		await get_tree().physics_frame
	view.call(1.8, 130.0, 3.0)
	await _shot("p5_tragen")
	view.call(1.8, -40.0, 2.6)
	await _shot("p5_tragen_vorn")
	print("BS_SHOT traegt=", player.carrying != null)
	get_tree().quit()

## Mittlere Bildzeit an festen Standorten (je 600 Bilder ohne VSync).
func _perf(director: NightDirector) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	player.game.new_campaign(BS.Imprint.HELFER, 1)
	director.start_night()
	director.banner_queue.clear()
	director.game_minute = 22.5 * 60.0
	for spot: Vector2 in [Vector2(1500, 3800), Vector2(2600, 1500), Vector2(-5200, -7000)]:
		player.place_at(spot, 0.0)
		for i in 240:
			await get_tree().process_frame
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		var sums := [0.0, 0.0, 0.0, 0.0]
		var start := Time.get_ticks_usec()
		# Ausreisser: laengstes Bild, Bilder ueber 40 ms, laengste Skriptzeit eines Physiktakts
		var clock := PerfClock.new()
		add_child(clock)
		var last := start
		var worst := 0.0
		var slow := 0
		for i in 600:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var frame_ms := (now - last) / 1000.0
			last = now
			worst = maxf(worst, frame_ms)
			slow += int(frame_ms > 40.0)
			sums[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			sums[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			sums[2] += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			sums[3] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		print("BS_PERF_TEILE prozess=%.2f physik=%.2f render_cpu=%.2f gpu=%.2f" % [sums[0] / 600, sums[1] / 600, sums[2] / 600, sums[3] / 600])
		print("BS_PERF ", spot, " ms=", snappedf((Time.get_ticks_usec() - start) / 600000.0, 0.01),
			" aufrufe=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		print("BS_PERF_SPITZEN laengstes_bild=%.1f ueber40ms=%d laengster_takt_skripte=%.1f takte=%d" % [worst, slow, clock.worst_ms, clock.ticks])
		clock.queue_free()
	get_tree().quit()

## Gesicht nah, draussen und in der Praxis, mit und ohne Nachtsicht-Licht (Belichtung pruefen).
func _face_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	player.game.new_campaign(BS.Imprint.HELFER, 1)
	director.start_night()
	director.banner_queue.clear()
	director.banner_l = 0.0
	director.game_minute = 22.5 * 60.0
	camera.make_current()
	# Jakob (1, Dateien p6_gesicht_*) und Johanne (0, p6_johanne_*)
	for preset: int in [1, 0]:
		player.game.campaign.appearance_preset = preset
		player.apply_look()
		await _face_shots_for(director, "p6_gesicht" if preset == 1 else "p6_johanne")
	get_tree().quit()

func _face_shots_for(director: NightDirector, prefix: String) -> void:
	for place: String in ["strasse", "praxis"]:
		if place == "praxis":
			for rm in layout.rooms:
				if rm.id.ends_with("praxis"):
					director.current_room = rm.id
					player.place_at(rm.r.get_center(), 0.0)
		else:
			director.current_room = ""
			player.place_at(Vector2(1500, 3800), 0.0)
		var f := player.facing2d()
		var head := WorldLayout.to_3d(player.pos2d(), 0.0) + Vector3(0, 1.55, 0)
		_look(head + Vector3(f.y, 0.05, -f.x) * 1.1, head - Vector3(0, 0.15, 0))
		for mode: String in ["normal", "ohne_nachtsicht"]:
			player.night_sight.visible = mode == "normal"
			for i in 40:
				await get_tree().physics_frame
			await _shot("%s_%s_%s" % [prefix, place, mode])
		print("BS_SHOT nachtsicht energie=", player.night_sight.light_energy, " reichweite=", player.night_sight.omni_range)

## Effektbilder: Schornsteinrauch, Schattenschritt, Schattengestalt, Pistole beim Laden (p7_*).
func _fx_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var game := player.game
	game.new_campaign(BS.Imprint.HELFER, 1)
	director.start_night()
	director.banner_queue.clear()
	director.banner_l = 0.0
	director.game_minute = 22.5 * 60.0
	for gift in ["schattenschritt", "schattengestalt"]:
		if not game.campaign.bonus_gifts.has(gift):
			game.campaign.bonus_gifts.append(gift)
	game.campaign.pistol = true
	game.campaign.pistol_loaded = false
	game.campaign.bullets = 3
	player.apply_look()
	camera.make_current()
	player.place_at(Vector2(1500, 3800), 0.0)
	for i in 700:
		await get_tree().process_frame
	var head := WorldLayout.to_3d(player.pos2d(), 0.0)
	_look(head + Vector3(0, 7, 0), head + Vector3(14, 11, 6))
	await _shot("p7_rauch")
	var f := player.facing2d()
	var side := Vector3(f.y, 0.0, -f.x)
	for step: String in ["schritt", "gestalt", "laden"]:
		player.place_at(Vector2(1500, 3800), 0.0)
		for i in 90:
			await get_tree().physics_frame
		var at := player.global_position
		_look(at + side * 3.2 + Vector3(0, 1.0, 0), at + Vector3(0, 0.1, 0))
		match step:
			"schritt":
				player.do_dash()
			"gestalt":
				player.use_gift("schattengestalt")
			"laden":
				player.schattengestalt_t = 0.05
				for i in 120:
					await get_tree().physics_frame
				player.fire_pistol()
		for i in (6 if step == "schritt" else 30):
			await get_tree().physics_frame
		print("BS_SHOT ", step, " dash=", player.dash_t, " gestalt=", player.schattengestalt_t, " laden=", player.reload_t)
		await _shot("p7_" + step)
	get_tree().quit()

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + n + ".png"))
	print("BS_SHOT ", n)

## Stadtbilder: Stand mit Haendler, Feuerkorb mit Runde, Droschkenstand, Schmiede, Marktuebersicht.
func _city_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	player.game.new_campaign(BS.Imprint.HELFER, 1)
	director.start_night()
	director.banner_queue.clear()
	director.banner_l = 0.0
	director.current_room = ""
	player.place_at(Vector2(2000, 4000), 0.0)
	for i in 600:
		await get_tree().physics_frame
	camera.make_current()
	player.apply_look()
	var city := director.city_life
	var spots := {"p4_01_markt": [Vector2(1500, 3800), 2200.0, 800.0]}
	if not city.vendors.is_empty():
		spots["p4_02_stand"] = [(city.vendors[0].who as NPC).pos2d(), 520.0, 250.0]
	if not city.fires.is_empty():
		spots["p4_03_feuerkorb"] = [city.fires[-1], 450.0, 230.0]
	if not city.carriages.is_empty():
		spots["p4_04_kutsche"] = [city.carriages[0].pos2d(), 700.0, 280.0]
	spots["p4_05_gasse"] = [Vector2(2000, 0), 1600.0, 260.0]
	if not city.dressing.pumps.is_empty():
		spots["p4_06_pumpe"] = [city.dressing.pumps[0], 480.0, 220.0]
	if not layout.gardens.is_empty():
		spots["p4_07_garten"] = [layout.gardens[0].get_center(), 1100.0, 550.0]
	for n: String in spots:
		var target: Vector2 = spots[n][0]
		var dist: float = spots[n][1]
		# Freien Blickpunkt rund um das Ziel suchen
		var from := target + Vector2(-dist, 0)
		for a in range(90 if n == "p4_04_kutsche" else 0, 450, 30):
			var q := target + Vector2(-dist, 0).rotated(deg_to_rad(a))
			if not layout.inside_solid(q, 40.0) and layout.los(q, target):
				from = q
				break
		_look(WorldLayout.to_3d(from, spots[n][2]), WorldLayout.to_3d(target, 100.0))
		for i in 60:
			await get_tree().physics_frame
		await _shot(n)
		print("BS_SHOT fps=", Engine.get_frames_per_second(), " aufrufe=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	await _break_shot(director)
	await _evening_shots(director)
	get_tree().quit()

## Spaetabends und bei Regen: Laternen, Schirme, Droschke aus der Naehe, Spielfigur mit Waffen.
func _evening_shots(director: NightDirector) -> void:
	var city := director.city_life
	player.game.campaign.rain = false
	director.game_minute = 22.5 * 60.0
	for rain: bool in [false, true]:
		player.game.campaign.rain = rain
		var i := 0
		for n in city.crowd:
			if is_instance_valid(n) and n.body is FigureBody:
				(n.body as FigureBody).set_held("schirm" if rain else ("laterne" if i % 2 == 0 else ""))
				n.global_position = WorldLayout.to_3d(Vector2(1500 + (i % 4) * 170, 3600 + (i / 4) * 190), 20.0)
				i += 1
		_look(WorldLayout.to_3d(Vector2(850, 3850), 260.0), WorldLayout.to_3d(Vector2(1700, 3900), 100.0))
		for f in 90:
			await get_tree().physics_frame
		await _shot("p4_10_regen" if rain else "p4_09_nacht")
	if not city.carriages.is_empty():
		var c: Carriage = city.carriages[0]
		var side := c.global_transform.basis.x.normalized()
		var ahead := -c.global_transform.basis.z.normalized()
		_look(c.global_position + side * 4.5 + ahead * 2.0 + Vector3(0, 2.2, 0), c.global_position + ahead * 0.8 + Vector3(0, 1.2, 0))
		for f in 30:
			await get_tree().physics_frame
		await _shot("p4_11_droschke")
	var ivy := city.dressing.ivy_probe
	_look(ivy.origin + ivy.basis.z.normalized() * 8.0 + Vector3(0, 0.5, 0), ivy.origin)
	for f in 30:
		await get_tree().physics_frame
	await _shot("p4_13_efeu")
	_look(city.dressing.boat_probe + Vector3(4.5, 3.0, 4.5), city.dressing.boat_probe)
	for f in 30:
		await get_tree().physics_frame
	await _shot("p4_14_kahn")
	var first_tree: Dictionary = layout.trees[0]
	var tree := WorldLayout.to_3d(first_tree.p, 0.0)
	_look(tree + Vector3(7.0, 2.6, 7.0), tree + Vector3(0, 3.6, 0))
	for f in 30:
		await get_tree().physics_frame
	await _shot("p4_15_baum")
	for i in mini(2, city.dressing.pumps.size()):
		var at := WorldLayout.to_3d(city.dressing.pumps[i], 0.0)
		_look(at + Vector3(2.4, 2.0, 3.0), at + Vector3(0, 0.9, 0))
		for f in 30:
			await get_tree().physics_frame
		await _shot("p4_16_pumpe_brunnen_%d" % i)
	player.place_at(Vector2(1500, 3800), 0.0)
	for f in 30:
		await get_tree().physics_frame
	var eye := player.global_position
	var fwd := -player.body.global_transform.basis.z.normalized()
	_look(eye + fwd * 2.3 + Vector3(0.8, 1.6, 0), eye + Vector3(0, 1.0, 0))
	for f in 20:
		await get_tree().physics_frame
	await _shot("p4_12_spieler")

## Eine Kiste zerschlagen und kurz danach aufnehmen (p4_08_bruch).
func _break_shot(director: NightDirector) -> void:
	for it in director.breakables.items:
		if it.kind != Breakables.Kind.CRATE or it.broken:
			continue
		var c := it.body.position
		var at := Vector2(-c.z, c.x) * 100.0
		var from := at
		for a in range(0, 360, 30):
			var q := at + Vector2(-380, 0).rotated(deg_to_rad(a))
			if not layout.inside_solid(q, 40.0) and layout.los(q, at):
				from = q
				break
		if from == at:
			continue
		_look(WorldLayout.to_3d(from, 230.0), WorldLayout.to_3d(at, 60.0))
		for i in 30:
			await get_tree().physics_frame
		director.break_at(at, c.y * 100.0, 120.0, at - from, 650.0)
		for i in 18:
			await get_tree().physics_frame
		await _shot("p4_08_bruch")
		return

## Ein Bild je Innenraum, Kamera in einer Raumecke (p4_raum_*).
func _room_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	player.game.new_campaign(BS.Imprint.HELFER, 1)
	player.apply_look()
	director.start_night()
	director.banner_queue.clear()
	director.banner_l = 0.0
	camera.make_current()
	for rm in layout.rooms:
		director.current_room = rm.id
		player.place_at(rm.r.get_center(), 0.0)
		var from := rm.r.position + Vector2(60, rm.r.size.y - 60)
		var to := rm.r.position + Vector2(rm.r.size.x * 0.7, rm.r.size.y * 0.35)
		_look(WorldLayout.to_3d(from, minf(rm.height * 0.75, 300.0)), WorldLayout.to_3d(to, 80.0))
		for i in 45:
			await get_tree().physics_frame
		await _shot("p4_raum_" + rm.id.trim_prefix("room_"))
		print("BS_SHOT fps=", Engine.get_frames_per_second(), " aufrufe=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()

## Nachtbilder: Aufwachen in der Gruft (Banner, Ziele), Gespraech auf dem Kirchhof, Waisengericht im Ballhof.
func _night_shots(director: NightDirector) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var game := player.game
	game.new_campaign(BS.Imprint.HELFER, 1)
	player.apply_look()
	game.campaign.night = 2
	director.start_night()
	for i in 60:
		await get_tree().process_frame
	await _shot("p3_01_gruft")
	director.enter_portal(layout.find_portal("exit_gruft"))
	var ped := director.spawn_npc({"kind": "pedestrian", "name": "Friedrich", "p": player.pos2d() + player.facing2d() * 180.0, "state": "stand"})
	ped.face_2d(-player.facing2d())
	for i in 30:
		await get_tree().process_frame
	director.talk_to(ped)
	for i in 10:
		await get_tree().process_frame
	await _shot("p3_02_gespraech")
	director.close_dialog()
	game.campaign.night = 3
	director.start_night()
	director.game_minute = 23.0 * 60.0 + 31.0
	for i in 5:
		await get_tree().physics_frame
	director.enter_portal(layout.find_portal("ballhof"))
	var mk := layout.find_marker("ballhof_anklagebank")
	player.place_at(mk.p - Vector2(250, 0), 0.0)
	for i in 60:
		await get_tree().process_frame
	await _shot("p3_03_ballhof")
	# Vor die Anklagebank treten: das Gericht spricht
	player.place_at(mk.p, 0.0)
	for i in 90:
		await get_tree().physics_frame
	director.banner_queue.clear()
	director.banner_l = 0.0
	await _shot("p3_04_gericht")
	director.close_dialog()
	camera.make_current()
	var here := WorldLayout.to_3d(mk.p, 0.0)
	_look(here + Vector3(5.0, 2.6, 4.0), here + Vector3(0, 1.0, 0))
	for i in 10:
		await get_tree().process_frame
	await _shot("p3_05_gericht_saal")
	player.camera.make_current()
	for night: int in [4, 5]:
		director.current_room = ""
		game.campaign.night = night
		director.start_night()
		for i in 60:
			await get_tree().process_frame
		await _shot("p3_0%d_nacht%d" % [night + 2, night])
	get_tree().quit()
