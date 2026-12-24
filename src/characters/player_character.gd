class_name PlayerCharacter
extends BSCharacter
## Die Waise (Port von UE Characters/BSPlayerCharacter): zwei Kameras (schraeg von oben / Third-Person),
## Ausweichen, Rennen, Schattenschritt, Nahkampf mit Kombo und schwerem Hieb, Blocken und Parieren,
## Ausdauer, Waffenwechsel, Pistole, Zielerfassung, Blutgaben, Leichen tragen.
## Rechnet wie UE in cm und Sekunden; Biss, Gespraeche und Tueren laufen ueber den NightDirector.
##
## Beispiel (Test ohne Szene):
##     var p := PlayerCharacter.new()
##     p.game = GameState.new(); p.director = NightDirector.new()
##     var r := p.receive_melee(10.0, gegner, false)   # BS.Melee.HIT/BLOCKED/PARRIED/MISSED

## Waffen-Schwung: Stil 0 Hieb, 1 Stich, 2 schwerer Hieb von oben.
const SWING_SLASH := 0
const SWING_THRUST := 1
const SWING_HEAVY := 2
## Kurzes Antippen von Umschalt (s): darunter Ausweichen, darueber Rennen.
const DODGE_TAP := 0.22
const ACCEL := 2600.0
const BRAKE := 3000.0
const TURN_RATE := 720.0

# --- Laufende Wirkungen (UE-Namen in snake_case) ---
var dash_t := 0.0
var dash_cd := 0.0
var attack_cd := 0.0
var attack_anim_t := 0.0
var klauen_t := 0.0
var steinhaut_t := 0.0
var laternenloescher_t := 0.0
var schattengestalt_t := 0.0
var silver_t := 0.0
var hurt_t := 0.0
# --- Kampf ---
var dodge_t := 0.0
var dodge_cd := 0.0
var combo_window_t := 0.0
var buffer_t := 0.0
var heavy_wind_t := 0.0
var heavy_cd := 0.0
var counter_t := 0.0
var stagger_t := 0.0
var lunge_t := 0.0
var combo_n := 0
var heavy_wind_len := 0.34
# --- Ausdauer, Deckung, Pistole ---
var stamina := 100.0
var max_stamina := 100.0
var stamina_wait_t := 0.0
var exhaust_t := 0.0
var exhaust_msg_t := 0.0
var block_age_t := 10.0
var block_release_t := 10.0
var parry_fx_t := 0.0
var block_fx_t := 0.0
var guard_broken_t := 0.0
var reload_t := 0.0
var reload_len := 3.0
var pistol_show_t := 0.0
var swing_t := 0.0
var swing_len := 0.2
var swing_style := 0
var swing_side := 1.0
var gift_cd: Dictionary = {}
## Entwicklerkonsole: unverwundbar / unsichtbar fuer Wachen.
var dev_god := false
var dev_ghost := false
## Leiche auf der Schulter.
var carrying: NPC

var cam_mode: BS.CameraMode = BS.CameraMode.THIRD_PERSON
## Kamera-Steuerwinkel wie UE ControlRotation (Grad).
var control_yaw := 0.0
var control_pitch := -14.0
var zoom := 1.0
var indoor_cam := false
var move_input := Vector2.ZERO
var rng := RandomNumberGenerator.new()

var _block_held := false
var _sneak := false
var _dodge_held := false
var _sprint := false
var _dodge_hold_t := 0.0
var _dash_dir := Vector2(1, 0)
var _dodge_dir := Vector2(1, 0)
var _lunge_dir := Vector2(1, 0)
var _lock_target: NPC
var _want_speed := 0.0
var _want_dir := Vector2.ZERO
var _orient_to_move := true

var body: PlaceholderBody
var cam_pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var night_sight: OmniLight3D
var _weapon_root: Node3D
var _pistol_root: Node3D
var _built_weapon := ""
## Charakterwahl, fuer die die Figur gebaut ist (Laden/neue Kampagne baut sie neu).
var _look_preset := 0

func _ready() -> void:
	reload_len = Weapons.pistol_reload()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.9, 0)
	add_child(col)
	apply_look()
	_build_camera()
	night_sight = OmniLight3D.new()
	night_sight.position = Vector3(0, 2.6, 0)
	night_sight.light_color = Color(0.55, 0.62, 0.85)
	night_sight.omni_range = 11.0
	night_sight.light_energy = 0.35
	night_sight.shadow_enabled = false
	add_child(night_sight)
	_weapon_root = Node3D.new()
	_weapon_root.top_level = true
	add_child(_weapon_root)
	_pistol_root = Node3D.new()
	_pistol_root.top_level = true
	add_child(_pistol_root)
	WeaponVisual.build(_pistol_root, Weapons.get_def(Weapons.PISTOL_ID))
	if director != null:
		director.player = self
	set_camera_mode(game.campaign.camera_mode as BS.CameraMode if game != null else BS.CameraMode.THIRD_PERSON, true)

## Aussehen: Johanne (0) oder Jakob (1) in der Dienstjacke der Gasgesellschaft.
func apply_look() -> void:
	if body != null:
		body.queue_free()
	var figure := FigureBody.new()
	body = figure
	# UE PlayerLook: Dienstjacke der Gasgesellschaft, Muetze, rotes Halstuch
	var man := game != null and game.campaign.appearance_preset == 1
	_look_preset = 1 if man else 0
	figure.female = not man
	figure.model_path = "" if man else "res://assets/models/heldin.glb"
	figure.setup(Color8(44, 54, 70), Color8(34, 32, 34), Color8(232, 200, 180),
		Color8(34, 24, 18) if man else Color8(78, 44, 28), Color8(150, 10, 18), 1.02 if man else 0.96)
	figure.set_part_visible("schoss", false)
	figure.set_part_visible("muetze", true)
	figure.set_part_visible("langhaar", not man)
	figure.tint_part("muetze", "coat_color", Color8(30, 34, 44))
	figure.tint_part("figur", "shirt_color", Color8(150, 138, 110))
	figure.tint_part("kopf0", "eye_glow", Color(1.0, 0.09, 0.12, 0.3))
	add_child(body)

## Modellkennung wie UE (HeldW/HeldM) fuer Selbsttest und Toene.
func model_id() -> String:
	return "HeldM" if (game != null and game.campaign.appearance_preset == 1) else "HeldW"

# ---------------------------------------------------------------- Kamera

func _build_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	arm.margin = 0.2
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	arm.shape = probe
	arm.add_excluded_object(get_rid())
	cam_pivot.add_child(arm)
	camera = Camera3D.new()
	camera.far = 14000.0
	arm.add_child(camera)

## Kamera umschalten: schraeg von oben (feste Nordausrichtung) oder hinter der Figur.
func set_camera_mode(m: BS.CameraMode, _instant: bool = false) -> void:
	cam_mode = m
	if arm == null:
		return
	if m == BS.CameraMode.TOP_DOWN:
		arm.collision_mask = 0
		arm.spring_length = BSSettings.num("top_down_arm_length", 2300.0) * zoom * (0.55 if indoor_cam else 1.0) * 0.01
		camera.fov = 55.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	else:
		arm.collision_mask = 1
		arm.spring_length = BSSettings.num("third_person_arm_length", 380.0) * zoom * _arm_scale() * 0.01
		camera.h_offset = (0.40 if indoor_cam else 0.55)
		camera.v_offset = (0.45 if indoor_cam else 0.75)
		camera.fov = 75.0
		control_yaw = yaw_ue()
		control_pitch = -14.0
	if game != null:
		game.campaign.camera_mode = m
	if is_inside_tree():
		get_tree().call_group("map_labels", "set_visible", m == BS.CameraMode.TOP_DOWN)

func _arm_scale() -> float:
	return 0.62 if indoor_cam else 1.0

## Zwischen den Kameras wechseln (Taste V).
func toggle_camera_mode() -> void:
	set_camera_mode(BS.CameraMode.THIRD_PERSON if cam_mode == BS.CameraMode.TOP_DOWN else BS.CameraMode.TOP_DOWN)

## In Innenraeumen haengt die Kamera naeher an der Figur.
func set_indoor_camera(on: bool) -> void:
	if indoor_cam == on:
		return
	indoor_cam = on
	set_camera_mode(cam_mode, true)

## Mausbewegung in Grad (nur Third-Person).
func input_look(v: Vector2) -> void:
	if cam_mode != BS.CameraMode.THIRD_PERSON:
		return
	control_yaw += v.x
	control_pitch = clampf(control_pitch - v.y, -65.0, 25.0)

## Mausrad.
func input_zoom(v: float) -> void:
	zoom = clampf(zoom - v * 0.08, 0.55, 1.6)
	set_camera_mode(cam_mode, true)

## Durch eine Tuer versetzen: Position, Blickrichtung, Kamera ohne Nachziehen.
func place_at(p: Vector2, yaw: float) -> void:
	place_2d(p)
	set_yaw_ue(yaw)
	velocity = Vector3.ZERO
	control_yaw = yaw
	control_pitch = -14.0
	if cam_pivot != null:
		cam_pivot.global_position = global_position + Vector3(0, 0.9, 0)

func _tick_camera(dt: float) -> void:
	if cam_pivot == null:
		return
	var t := _lock_target_valid()
	if cam_mode == BS.CameraMode.THIRD_PERSON and t != null:
		var to := t.pos2d() - pos2d()
		if to.length_squared() > 1.0:
			var want := rad_to_deg(atan2(to.y, to.x))
			var delta := wrapf(want - control_yaw, -180.0, 180.0)
			var step := maxf(90.0, absf(delta) * 4.0) * dt
			control_yaw += clampf(delta, -step, step)
	var target := global_position + Vector3(0, 0.9, 0)
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, clampf(7.0 * dt, 0.0, 1.0))
	if cam_mode == BS.CameraMode.TOP_DOWN:
		cam_pivot.rotation = Vector3(deg_to_rad(BSSettings.num("top_down_pitch", -56.0)), 0.0, 0.0)
	else:
		cam_pivot.rotation = Vector3(deg_to_rad(control_pitch), -deg_to_rad(control_yaw), 0.0)
	var off := Vector3.ZERO
	if director != null and director.shake_amt > 0.01:
		var soft := 0.3 if (game != null and game.campaign.soft_rage_camera) else 1.0
		off = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * director.shake_amt * 0.14 * soft
	camera.position = off
	if director != null:
		night_sight.light_energy = 0.35 + 0.8 * director.sight_k

# ---------------------------------------------------------------- Ablauf

func _physics_process(dt: float) -> void:
	tick(dt)
	_apply_motion(dt)
	_tick_camera(dt)
	_tick_weapon_visual()
	_animate_body(dt)

## Spiellogik eines Bildes (ohne Physik und Darstellung; Selbsttest und Tests rufen das direkt).
func tick(dt: float) -> void:
	_want_speed = 0.0
	_want_dir = Vector2.ZERO
	_tick_combat(dt)
	_tick_stamina(dt)
	_tick_lock(dt)
	swing_t -= dt
	parry_fx_t -= dt
	block_fx_t -= dt
	pistol_show_t -= dt
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0 and game != null:
			game.campaign.bullets = maxi(0, game.campaign.bullets - 1)
			game.campaign.pistol_loaded = true
			_float("geladen · %d Kugeln" % game.campaign.bullets, Color(0.9, 0.85, 0.7), 1.0, 1.6)
	dash_cd -= dt
	attack_cd -= dt
	attack_anim_t -= dt
	klauen_t -= dt
	steinhaut_t -= dt
	laternenloescher_t -= dt
	silver_t -= dt
	hurt_t -= dt
	for k: String in gift_cd:
		gift_cd[k] = float(gift_cd[k]) - dt
	if schattengestalt_t > 0.0:
		schattengestalt_t -= dt
		if director != null and randf() < 0.5:
			director.burst(Particles.Type.SHADOW, global_position + Vector3(0, randf_range(-0.6, 0.6), 0), 1, 0.1, 0.2, 0.8, 0.26)
		if game != null:
			game.campaign.blood = maxf(0.0, game.campaign.blood - 1.5 * dt)
		if schattengestalt_t <= 0.0 and body != null:
			body.set_hidden_for_dash(false)
	_tick_movement(dt)
	if _playing():
		_tick_healing(dt)
	_tick_carry()

func _playing() -> bool:
	return director != null and director.phase == BS.Phase.PLAY

func _apply_motion(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z) * 100.0   # cm/s, Godot-Achsen
	var want := Vector2.ZERO
	var accel := ACCEL
	if _want_speed > 0.0 and _want_dir != Vector2.ZERO:
		var d3 := dir_3d(_want_dir)
		want = Vector2(d3.x, d3.z) * _want_speed
		if dash_t > 0.0 or dodge_t > 0.0 or lunge_t > 0.0:
			accel = 100000.0
		hv = hv.move_toward(want, accel * dt)
	else:
		hv = hv.move_toward(Vector2.ZERO, BRAKE * dt)
	velocity.x = hv.x * 0.01
	velocity.z = hv.y * 0.01
	if not is_on_floor():
		velocity.y -= 9.8 * dt
	else:
		velocity.y = maxf(velocity.y, -0.1)
	if _orient_to_move and hv.length() > 20.0 and (dash_t <= 0.0):
		var yaw_want := rad_to_deg(atan2(hv.x, -hv.y))   # Grundriss: (Nord=-z, Ost=x)
		var delta := wrapf(yaw_want - yaw_ue(), -180.0, 180.0)
		var step := TURN_RATE * dt
		set_yaw_ue(yaw_ue() + clampf(delta, -step, step))
	move_and_slide()

func _animate_body(dt: float) -> void:
	if body == null:
		return
	if game != null and game.campaign.appearance_preset != _look_preset:
		apply_look()
	var twist := 0.0
	if swing_t > 0.0:
		twist = sin((1.0 - swing_t / swing_len) * PI) * (8.0 if swing_style == SWING_THRUST else 22.0) * -swing_side
	var fig := body as FigureBody
	if fig != null:
		fig.guard = is_blocking()
		fig.drinking = director != null and director.phase == BS.Phase.KISS
		fig.carrying = carrying != null
		fig.embrace = director != null and director.kiss_method != NightDirector.Feed.REMOTE and director.kiss_method != NightDirector.Feed.RAT
		fig.gun_aim = pistol_show_t > 0.0 and reload_t <= 0.0
		fig.gun_load = reload_t > 0.0
	body.animate(dt, attack_anim_t > 0.0 or heavy_wind_t > 0.0, stagger_t > 0.0, false, twist)

# ---------------------------------------------------------------- Bewegung

## Bewegungsachse: x = rechts, y = vorwaerts (WASD).
func input_move(v: Vector2) -> void:
	move_input = v

## Kamerabezogene Richtung der Eingabe im Grundriss.
func _input_dir() -> Vector2:
	if move_input.length_squared() <= 0.01:
		return Vector2.ZERO
	var fwd := Vector2(1, 0)
	var right := Vector2(0, 1)
	if cam_mode == BS.CameraMode.THIRD_PERSON:
		var y := deg_to_rad(control_yaw)
		fwd = Vector2(cos(y), sin(y))
		right = Vector2(-sin(y), cos(y))
	return (fwd * move_input.y + right * move_input.x).normalized()

func _tick_movement(dt: float) -> void:
	if director == null or game == null:
		return
	var walk := BSSettings.num("walk_speed", 460.0)
	if dash_t > 0.0:
		dash_t -= dt
		_want_speed = BSSettings.num("dash_speed", 3400.0)
		_want_dir = _dash_dir
		director.burst(Particles.Type.SHADOW, global_position, 1, 0.1, 0.1, 0.6, 0.3)
		# Der Schattenschritt reisst Kisten, Faesser und Zaunfelder im Weg mit
		if director.break_at(pos2d() + _dash_dir * 60.0, global_position.y * 100.0, 70.0, _dash_dir, 900.0) > 0:
			director.shake(0.2)
		if dash_t <= 0.0:
			_clamp_speed(walk)
			if body != null:
				body.set_hidden_for_dash(schattengestalt_t > 0.0)
		return
	if dodge_t > 0.0 or lunge_t > 0.0:
		var dodging := dodge_t > 0.0
		if dodging:
			dodge_t -= dt
		else:
			lunge_t -= dt
		_want_speed = 1450.0 if dodging else 1100.0
		_want_dir = _dodge_dir if dodging else _lunge_dir
		if dodge_t <= 0.0 and lunge_t <= 0.0:
			_clamp_speed(walk)
		return
	if not _playing() or director.rage or stagger_t > 0.0:
		return
	var speed := BSSettings.num("sneak_speed", 220.0) if _sneak else walk
	if _sprint and not _sneak and carrying == null:
		speed *= 1.45
	if heavy_wind_t > 0.0 or attack_cd > 0.2:
		speed *= 0.35
	if game.campaign.note_effect == BS.Note.ANGST:
		speed *= 1.1
	if carrying != null:
		speed *= 0.6
	if is_blocking():
		speed *= 0.5
	if reload_t > 0.0:
		speed *= 0.55
	if exhaust_t > 0.0:
		speed *= 0.8
	if schattengestalt_t > 0.0:
		speed *= 1.1
	var d := _input_dir()
	if d != Vector2.ZERO:
		_want_speed = speed * minf(1.0, move_input.length())
		_want_dir = d
		_dash_dir = d

func _clamp_speed(max_cm: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() * 100.0 > max_cm:
		hv = hv.normalized() * max_cm * 0.01
		velocity.x = hv.x
		velocity.z = hv.y

func _tick_healing(dt: float) -> void:
	if game == null:
		return
	health = game.campaign.health
	if health < max_health and silver_t <= 0.0 and game.campaign.blood > 15.0 and hurt_t <= 0.0:
		var hps := BSSettings.num("heal_per_second", 4.0)
		var h := minf(hps * dt, max_health - health)
		health += h
		game.campaign.blood = maxf(0.0, game.campaign.blood - h / hps * BSSettings.num("heal_blood_per_second", 0.6))
	game.campaign.health = health

func _tick_carry() -> void:
	if carrying == null:
		return
	if not is_instance_valid(carrying) or carrying.state != BS.NPCState.CARRIED:
		carrying = null
		return
	# leicht nach vorn, damit die Beine der Leiche vor der Brust haengen und nicht im Traeger stecken
	carrying.global_position = global_position + Vector3(0, 0.7, 0) - global_transform.basis.z * 0.12
	carrying.rotation = rotation

# ---------------------------------------------------------------- Abfragen

## Fuer Wachen unsichtbar (Schattenschritt, Schattengestalt, Geist).
func is_hidden_from_sight() -> bool:
	return dash_t > 0.0 or schattengestalt_t > 0.0 or dev_ghost

## Treffer gehen ins Leere (Ausweichen, Schattenschritt, Schattengestalt, Gott).
func is_invulnerable() -> bool:
	return dodge_t > 0.0 or dash_t > 0.0 or schattengestalt_t > 0.0 or dev_god

## Geduckt.
func is_sneaking() -> bool:
	return _sneak

## Rennt.
func is_sprinting() -> bool:
	return _sprint

## Laufende Kombo (0 ausserhalb des Kombofensters).
func get_combo() -> int:
	return combo_n if combo_window_t > 0.0 else 0

## Konterfenster offen (naechster Schlag trifft doppelt).
func has_counter() -> bool:
	return counter_t > 0.0

## Restzeit des Ausholens zum schweren Hieb.
func heavy_windup() -> float:
	return heavy_wind_t

## Laedt die Pistole nach.
func is_reloading() -> bool:
	return reload_t > 0.0

## Ladefortschritt 0..1.
func reload_k() -> float:
	return 1.0 - reload_t / reload_len if reload_t > 0.0 else 0.0

## Ausdauer 0..1.
func stamina_k() -> float:
	return clampf(stamina / max_stamina, 0.0, 1.0)

## Gefuehrte Nahkampfwaffe.
func cur_weapon() -> Weapons.WeaponDef:
	return Weapons.get_def(game.campaign.weapon if game != null else "faeuste")

## Deckung oben (gehalten und nicht durch Angriff, Taumeln, Tragen ... unterbrochen).
func is_blocking() -> bool:
	return _block_held and attack_anim_t <= 0.0 and heavy_wind_t <= 0.0 and dodge_t <= 0.0 and stagger_t <= 0.0 \
		and guard_broken_t <= 0.0 and carrying == null and dash_t <= 0.0

## Erfasstes Ziel, solange es steht.
func get_lock_target() -> NPC:
	return _lock_target_valid()

func _lock_target_valid() -> NPC:
	if _lock_target != null and is_instance_valid(_lock_target) and _lock_target.is_alive() and not _lock_target.is_down():
		return _lock_target
	return null

## Hat die Gabe "Lautlos".
func has_lautlos() -> bool:
	return game != null and game.is_gift_unlocked("lautlos")

## Schadensfaktor aus Hunger, Wut, niedriger Menschlichkeit und Klauen.
func melee_multiplier() -> float:
	var m := 1.0
	if game != null:
		var st := game.hunger_stage()
		if st == 2:
			m *= 1.15
		if st >= 3:
			m *= 1.3
		if game.campaign.note_effect == BS.Note.WUT:
			m *= 1.2
		if game.humanity_int() <= 3:
			m *= 1.15
	if klauen_t > 0.0:
		m *= 2.0
	return m

## Blutkosten einer Gabe nach Blutnote und Menschlichkeit.
func gift_cost(g: GameData.GiftDef) -> float:
	var c := g.cost
	if game != null:
		if game.campaign.note_effect == BS.Note.ANGST and g.vein == BS.Vein.SCHATTEN:
			c *= 0.5
		if game.campaign.note_effect == BS.Note.EUPHORIE and g.vein == BS.Vein.WILLE:
			c *= 0.5
		if game.humanity_int() <= 3:
			c *= 0.75
	return c

## Restabklingzeit der Gabe.
func gift_cooldown_left(id: String) -> float:
	return maxf(0.0, float(gift_cd.get(id, 0.0)))

func _npcs() -> Array[NPC]:
	return director.npcs if director != null else ([] as Array[NPC])

func _los(a: Vector2, b: Vector2) -> bool:
	return director == null or director.layout == null or director.layout.los(a, b)

func _float(text: String, color: Color, seconds: float, height: float = 1.5) -> void:
	if director != null:
		director.float_text(global_position + Vector3(0, height, 0), text, color, seconds)

func _toast(text: String, color: Color = Color(0.9, 0.88, 0.85), seconds: float = 3.0) -> void:
	if director != null:
		director.toast(text, color, seconds)

## Bestes Ziel im Umkreis fuer Gaben und Pistole (UE FindTarget).
func find_target(range_cm: float, humans: bool, hostiles: bool, allow_down: bool = false) -> NPC:
	var best: NPC = null
	var best_score := 1e9
	var f := facing2d()
	for n in _npcs():
		if not n.is_alive() or (not allow_down and n.is_down()):
			continue
		if not humans and n.is_human() and not n.is_hostile_kind():
			continue
		if not hostiles and n.is_hostile_kind():
			continue
		var to := n.pos2d() - pos2d()
		var dist := to.length()
		if dist > range_cm or not _los(pos2d(), n.pos2d()):
			continue
		var score := dist * (1.6 - f.dot(to.normalized()) * 0.6)
		if score < best_score:
			best_score = score
			best = n
	return best

# ---------------------------------------------------------------- Aktionen

func _spend_blood(amount: float) -> bool:
	if game == null or game.campaign.blood < amount + 1.0:
		return false
	game.campaign.blood -= amount
	return true

## Geduckt gehen (Strg/C halten).
func set_sneak(on: bool) -> void:
	_sneak = on

## Umschalt gedrueckt: kurz tippen = Ausweichen (geduckt: Schattenschritt), halten = Rennen.
func press_dodge() -> void:
	_dodge_held = true
	_dodge_hold_t = 0.0

## Umschalt losgelassen.
func release_dodge() -> void:
	var tap := _dodge_held and _dodge_hold_t <= DODGE_TAP
	_dodge_held = false
	_sprint = false
	if not tap:
		return
	if _sneak and game != null and game.is_gift_unlocked("schattenschritt"):
		do_dash()
		return
	do_dodge()

## Schattenschritt: kurzer unsichtbarer Sprung (kostet Blut).
func do_dash() -> void:
	if not _playing() or dash_cd > 0.0 or dash_t > 0.0 or game == null:
		return
	if not game.is_gift_unlocked("schattenschritt"):
		_toast("Du beherrschst den Schattenschritt noch nicht.")
		return
	var cost := BSSettings.num("dash_blood_cost", 8.0)
	if game.campaign.note_effect == BS.Note.ANGST:
		cost *= 0.5
	if not _spend_blood(cost):
		_toast("Zu wenig Blut für den Schattenschritt.")
		return
	if move_input.length_squared() > 0.01 and cam_mode == BS.CameraMode.TOP_DOWN:
		_dash_dir = Vector2(move_input.y, move_input.x).normalized()
	if _dash_dir == Vector2.ZERO:
		_dash_dir = facing2d()
	dash_t = BSSettings.num("dash_time", 0.2)
	dash_cd = BSSettings.num("dash_cooldown", 0.9)
	if body != null:
		body.set_hidden_for_dash(true)
	director.burst(Particles.Type.SHADOW, global_position, 10, 1.2, 0.6, 0.7, 0.3)

## Freier Ausweichschritt mit kurzer Unverwundbarkeit. Im richtigen Moment: Konter.
func do_dodge() -> void:
	if not _playing() or director.rage or dodge_cd > 0.0 or dash_t > 0.0 or dodge_t > 0.0 or carrying != null:
		return
	if not _spend_stamina(16.0):
		return
	reload_t = 0.0
	var d := _input_dir()
	if d == Vector2.ZERO:
		d = -facing2d()
	_dodge_dir = d
	dodge_t = 0.24
	dodge_cd = 0.5
	heavy_wind_t = 0.0
	buffer_t = 0.0
	stagger_t = 0.0
	for n in _npcs():
		if n.is_winding_up() and n.wind_up_left() < 0.32 and n.pos2d().distance_to(pos2d()) < 320.0:
			counter_t = 1.4
			dodge_cd = 0.2
			director.slow_mo(0.55, 0.3)
			_float("KONTER!", Color(1.0, 0.85, 0.3), 1.2, 1.4)
			break

## Ziel fuer den Angriff: zuerst Feinde, sonst wer vorn steht (nie Verbuendete).
func melee_target(range_cm: float) -> NPC:
	var best: NPC = null
	var best_score := 1e9
	var f := facing2d()
	for n in _npcs():
		if not n.is_alive() or n.kind == BS.NPCKind.ALLY:
			continue
		var to := n.pos2d() - pos2d()
		var dist := to.length()
		if dist > range_cm:
			continue
		var facing := f.dot(to.normalized())
		if facing < -0.2 and dist > 160.0:
			continue
		if not _los(pos2d(), n.pos2d()):
			continue
		var foe := n.is_hostile_kind() and (n.state == BS.NPCState.ALERT or n.state == BS.NPCState.SEARCH)
		var score := dist * (1.6 - facing * 0.6) * (0.5 if foe else (1.6 if n.is_down() else 1.0))
		if score < best_score:
			best_score = score
			best = n
	return best

func _face_and_lunge(t: NPC) -> void:
	if t == null:
		return
	var to := t.pos2d() - pos2d()
	if to.length_squared() < 1e-4:
		return
	face_2d(to)
	var mr := BSSettings.num("melee_range", 190.0)
	if to.length() > mr * 0.65:
		_lunge_dir = to.normalized()
		lunge_t = clampf((to.length() - mr * 0.6) / 1100.0, 0.03, 0.2)

## Schlag im Kegel vor der Figur. kind 0 leicht, 1 Kombo-Ende, 2 schwer. true = etwas getroffen.
func swing(range_cm: float, min_dot: float, damage: float, kind: int) -> bool:
	if director == null:
		return false
	var w := cur_weapon()
	var f := facing2d()
	var hit_any := false
	var crit := false
	var blocked := false
	var dmg := damage
	if counter_t > 0.0:
		dmg *= 2.0
		crit = true
	for n: NPC in _npcs().duplicate():
		if not n.is_alive() or n.kind == BS.NPCKind.ALLY:
			continue
		var to := n.pos2d() - pos2d()
		if to.length() > range_cm + 30.0 or (to.length() > 70.0 and f.dot(to.normalized()) < min_dot):
			continue
		var innocent := n.is_human() and not n.is_hostile_kind()
		var was_winding := n.is_winding_up()
		if not crit and n.try_block(global_position, kind, w.guard_break):
			blocked = true
			director.burst(Particles.Type.SPARK, n.global_position + Vector3(0, 0.4, 0) - (n.global_position - global_position).normalized() * 0.3, 8, 2.6, 1.2, 0.25, 0.03)
			continue
		var dm := dmg
		var unaware := n.state != BS.NPCState.ALERT and n.state != BS.NPCState.SEARCH and not n.is_down()
		var behind := n.facing2d().dot((pos2d() - n.pos2d()).normalized()) < -0.35
		if (unaware or behind) and n.kind != BS.NPCKind.RAT and w.backstab > 1.0:
			dm *= w.backstab
			director.float_text(n.global_position + Vector3(0, 1.75, 0), "HINTERHALT" if unaware else "IN DEN RÜCKEN", Color(1.0, 0.55, 0.3), 1.0)
		n.take_hit(dm, global_position, w.lethal)
		hit_any = true
		if w.bleed > 0.0 and n.is_alive() and n.kind != BS.NPCKind.RAT:
			n.apply_bleed(w.bleed * (1.6 if kind == 2 else 1.0), 4.0)
		if n.is_alive() and not n.is_down():
			if kind == 2 and n.is_human() and n.kind != BS.NPCKind.VAMPIRE:
				n.stun(3.2 if w.lethal else 9.0)
			elif not w.lethal and kind >= 1 and n.is_human() and (unaware or behind):
				n.stun(12.0)
				director.float_text(n.global_position + Vector3(0, 1.5, 0), "BEWUSSTLOS", Color(0.8, 0.8, 1.0), 1.2)
			else:
				n.stagger(w.stagger * (1.0 if kind == 0 else (2.5 if kind == 1 else 4.0)))
			if was_winding and kind > 0:
				director.float_text(n.global_position + Vector3(0, 1.5, 0), "UNTERBROCHEN", Color(0.9, 0.9, 1.0), 0.9)
		if innocent:
			n.attacked_by_player = true
			if director.witnessed(global_position, n, true):
				director.add_schleier(8.0, "Gewalt vor Zeugen.")
	# Schlag in Kisten, Faesser, Zaeune
	if director.break_at(pos2d() + f * range_cm * 0.55, global_position.y * 100.0, range_cm * 0.5, f, 900.0 if kind == 2 else 650.0) > 0:
		hit_any = true
	if hit_any:
		if crit:
			counter_t = 0.0
			_float("KRITISCH", Color(1.0, 0.85, 0.3), 1.0, 1.6)
		director.hit_stop(0.11 if (kind == 2 or crit) else (0.08 if kind == 1 else 0.05), 0.05)
		director.shake(0.55 if kind == 2 else (0.35 if kind == 1 else 0.2))
	elif blocked:
		director.hit_stop(0.06, 0.1)
		if kind == 0:
			stagger_t = maxf(stagger_t, 0.22)
			combo_n = 0
	return hit_any

## Leichter Angriff: Kombo, das Kombo-Ende wirft zurueck. Waehrend einer Pause wird er gepuffert.
func do_attack() -> void:
	if not _playing() or director.rage or carrying != null:
		return
	if attack_cd > 0.0 or heavy_wind_t > 0.0 or stagger_t > 0.0 or dodge_t > 0.0 or reload_t > 0.0:
		buffer_t = 0.3
		return
	_perform_light()

func _perform_light() -> void:
	var w := cur_weapon()
	if not _spend_stamina(w.stamina):
		return
	var length := maxi(2, w.combo_len)
	combo_n = (combo_n % length) + 1 if combo_window_t > 0.0 else 1
	var at_end := combo_n == length
	attack_cd = w.cooldown * 1.9 if at_end else w.cooldown
	combo_window_t = 0.8
	attack_anim_t = clampf(w.cooldown * 0.85, 0.16, 0.4)
	_face_and_lunge(melee_target(430.0))
	var mul := 1.7 if at_end else (1.0 if combo_n == 1 else 1.15)
	var thrust := (w.visual == 1 or w.visual == 3) and not at_end
	_start_swing(SWING_THRUST if thrust else SWING_SLASH, attack_anim_t)
	swing(w.range_cm + (30.0 if at_end else 0.0), w.min_dot - 0.15 if at_end else w.min_dot, w.damage * melee_multiplier() * mul, 1 if at_end else 0)

## Schwerer Hieb: kurzes Ausholen, wirft Menschen zu Boden (dann Blutfinisher).
func do_heavy() -> void:
	if not _playing() or director.rage or carrying != null:
		return
	if heavy_cd > 0.0 or heavy_wind_t > 0.0 or attack_cd > 0.0 or stagger_t > 0.0 or dodge_t > 0.0 or reload_t > 0.0:
		return
	var w := cur_weapon()
	if not _spend_stamina(w.stamina * 2.0 + 6.0):
		return
	heavy_wind_len = w.heavy_wind
	heavy_wind_t = heavy_wind_len
	var t := melee_target(380.0)
	if t != null:
		face_2d(t.pos2d() - pos2d())

func _perform_heavy() -> void:
	var w := cur_weapon()
	_face_and_lunge(melee_target(400.0))
	heavy_cd = 0.6 + w.heavy_wind
	attack_cd = 0.45
	attack_anim_t = 0.3
	combo_n = 0
	_start_swing(SWING_HEAVY, 0.3)
	swing(w.range_cm + 40.0, w.min_dot - 0.2, w.damage * melee_multiplier() * w.heavy_mul, 2)

func _tick_combat(dt: float) -> void:
	combo_window_t -= dt
	if combo_window_t <= 0.0:
		combo_n = 0
	if _block_held:
		block_age_t += dt
	else:
		block_release_t += dt
	guard_broken_t -= dt
	dodge_cd -= dt
	heavy_cd -= dt
	counter_t -= dt
	stagger_t -= dt
	if _dodge_held:
		_dodge_hold_t += dt
		_sprint = _dodge_hold_t > DODGE_TAP
	if not _playing():
		heavy_wind_t = 0.0
		buffer_t = 0.0
		return
	if heavy_wind_t > 0.0:
		heavy_wind_t -= dt
		if heavy_wind_t <= 0.0:
			_perform_heavy()
	if buffer_t > 0.0:
		buffer_t -= dt
		if attack_cd <= 0.0 and heavy_wind_t <= 0.0 and stagger_t <= 0.0:
			buffer_t = 0.0
			_perform_light()

func _start_swing(style: int, length: float) -> void:
	swing_style = style
	swing_len = maxf(0.08, length)
	swing_t = swing_len
	swing_side = -swing_side

## Blocken (halten). Frisch gedrueckt = Parierfenster der gefuehrten Waffe.
func press_block() -> void:
	# Wer die Deckung nur zappelnd hochreisst, bekommt kein Parierfenster
	block_age_t = 0.0 if block_release_t > 0.35 else 10.0
	_block_held = true

## Blocken losgelassen.
func release_block() -> void:
	if _block_held:
		block_release_t = 0.0
	_block_held = false

func _spend_stamina(amount: float) -> bool:
	if director != null and director.rage:
		return true
	if stamina <= 0.5 or exhaust_t > 0.0:
		if exhaust_msg_t <= 0.0:
			exhaust_msg_t = 1.2
			_float("ERSCHÖPFT", Color(0.75, 0.75, 0.85), 0.9)
		return false
	stamina = maxf(0.0, stamina - amount)
	stamina_wait_t = 0.7
	if stamina <= 0.0:
		exhaust_t = 1.1
	return true

func _tick_stamina(dt: float) -> void:
	stamina_wait_t -= dt
	exhaust_t -= dt
	exhaust_msg_t -= dt
	if director != null and director.rage:
		stamina = max_stamina
		return
	if stamina_wait_t <= 0.0 and exhaust_t <= 0.0:
		var st := game.hunger_stage() if game != null else 1
		var rate := (14.0 if is_blocking() else 34.0) * (0.75 if st >= 3 else 1.0)
		stamina = minf(max_stamina, stamina + rate * dt)

## Waffe fuehren (nur besessene Nahkampfwaffen).
func equip_weapon(id: String, announce: bool = true) -> bool:
	if game == null or not game.campaign.weapons.has(id) or id == Weapons.PISTOL_ID:
		return false
	game.campaign.weapon = id
	combo_n = 0
	combo_window_t = 0.0
	if announce:
		_float(Weapons.get_def(id).name, Color(0.9, 0.85, 0.7), 1.1, 1.7)
	return true

## Naechste besessene Nahkampfwaffe ziehen (Taste X).
func cycle_weapon() -> void:
	if game == null or not _playing() or attack_anim_t > 0.0 or heavy_wind_t > 0.0:
		return
	var list: Array[String] = []
	for id in game.campaign.weapons:
		if id != Weapons.PISTOL_ID and Weapons.exists(id):
			list.append(id)
	if list.size() <= 1:
		_toast("Du hast nur deine Fäuste. Waffen findest du in der Stadt - oder bei besiegten Gegnern.", Color(0.85, 0.85, 0.9), 3.0)
		return
	var cur := list.find(game.campaign.weapon)
	equip_weapon(list[(cur + 1) % list.size()], true)

## Ziel erfassen oder loesen (mittlere Maustaste / T).
func toggle_lock() -> void:
	if not _playing():
		return
	if _lock_target_valid() != null:
		_lock_target = null
		return
	var best: NPC = null
	var best_score := 1e9
	var f := facing2d()
	for n in _npcs():
		if not n.is_alive() or n.is_down() or n.kind == BS.NPCKind.ALLY or n.kind == BS.NPCKind.RAT:
			continue
		var to := n.pos2d() - pos2d()
		var dist := to.length()
		if dist > 1800.0 or not _los(pos2d(), n.pos2d()):
			continue
		var foe := n.is_hostile_kind() and (n.state == BS.NPCState.ALERT or n.state == BS.NPCState.SEARCH)
		var score := dist * (1.5 - f.dot(to.normalized()) * 0.5) * (0.4 if foe else 1.0)
		if score < best_score:
			best_score = score
			best = n
	_lock_target = best
	if best == null:
		_float("kein Ziel", Color(0.7, 0.7, 0.75), 0.7, 1.6)

func _tick_lock(dt: float) -> void:
	var t := _lock_target
	if t != null and (not is_instance_valid(t) or not t.is_alive() or t.is_down() or t.pos2d().distance_to(pos2d()) > 2600.0):
		_lock_target = null
		t = null
	# Ohne erfasstes Ziel dreht sich die Deckung zum naechsten Angreifer
	if t == null and is_blocking():
		var best_d := 520.0
		for n in _npcs():
			if not n.is_alive() or n.is_down() or not n.is_hostile_kind() or n.state != BS.NPCState.ALERT:
				continue
			var dd := n.pos2d().distance_to(pos2d())
			if dd < best_d:
				best_d = dd
				t = n
	var face := t != null and not _sprint and dash_t <= 0.0 and dodge_t <= 0.0 and carrying == null
	_orient_to_move = not face
	if face:
		var to := t.pos2d() - pos2d()
		if to.length_squared() > 1.0:
			var want := rad_to_deg(atan2(to.y, to.x))
			var delta := wrapf(want - yaw_ue(), -180.0, 180.0)
			set_yaw_ue(yaw_ue() + delta * clampf(dt * 14.0, 0.0, 1.0))

## Nahkampftreffer eines Gegners. Ergebnis: BS.Melee (HIT 0, BLOCKED 1, PARRIED 2, MISSED 3).
func receive_melee(damage: float, from: NPC, unblockable: bool) -> int:
	if director == null or game == null or from == null:
		return BS.Melee.MISSED
	if is_invulnerable() or not _playing():
		return BS.Melee.MISSED
	var to := (from.pos2d() - pos2d()).normalized()
	var front := facing2d().dot(to) > -0.2
	if is_blocking() and front and not unblockable:
		var w := cur_weapon()
		var mid := (global_position + from.global_position) * 0.5 + Vector3(0, 0.5, 0)
		if block_age_t <= w.parry_window:
			# Parade: der Angreifer taumelt weit offen, der naechste Schlag trifft doppelt
			from.stagger(1.8)
			counter_t = 1.6
			stamina = minf(max_stamina, stamina + 15.0)
			parry_fx_t = 0.6
			director.burst(Particles.Type.SPARK, mid, 18, 4.2, 2.0, 0.35, 0.035)
			director.slow_mo(0.45, 0.25)
			_float("PARIERT!", Color(1.0, 0.85, 0.3), 1.1)
			return BS.Melee.PARRIED
		var cost := damage * 1.6
		if stamina >= cost:
			stamina -= cost
			stamina_wait_t = 0.7
			block_fx_t = 0.3
			director.burst(Particles.Type.SPARK, mid, 8, 2.6, 1.2, 0.25, 0.03)
			var leak := damage * w.block_leak
			game.campaign.health = maxf(0.0, game.campaign.health - leak)
			health = game.campaign.health
			if leak >= 1.0:
				hurt_t = maxf(hurt_t, 0.6)
			director.float_text(mid + Vector3(0, 0.9, 0), "geblockt", Color(0.8, 0.85, 0.95), 0.7)
			launch_2d(-to * 260.0)
			director.shake(0.2)
			if game.campaign.health <= 0.0:
				director.end_night(BS.Ending.TORPOR)
			return BS.Melee.BLOCKED
		# Zu erschoepft: die Deckung bricht
		stamina = 0.0
		exhaust_t = 1.2
		guard_broken_t = 1.0
		_float("DECKUNG GEBROCHEN", Color(1.0, 0.4, 0.3), 1.1, 1.6)
		take_hit(damage * 0.7, from.global_position, false)
		stagger_t = maxf(stagger_t, 0.8)
		return BS.Melee.HIT
	take_hit(damage, from.global_position, false)
	return BS.Melee.HIT

## Treffer an der Spielfigur (silver: Silberschrot verhindert Heilung).
func take_hit(damage: float, from: Vector3, silver: bool = false) -> void:
	if body is FigureBody:
		(body as FigureBody).flinch()
	if director == null or game == null or is_invulnerable() or not _playing():
		return
	var dmg := damage
	heavy_wind_t = 0.0
	buffer_t = 0.0
	combo_n = 0
	stagger_t = maxf(stagger_t, 0.28)
	if game.campaign.note_effect == BS.Note.WUT:
		dmg *= 0.5
	if steinhaut_t > 0.0:
		dmg *= 0.4
	if silver:
		silver_t = 6.0
		_toast("Silberschrot! Deine Wunden heilen nicht.", Color(0.8, 0.85, 1.0), 2.0)
	game.campaign.health = maxf(0.0, game.campaign.health - dmg)
	health = game.campaign.health
	hurt_t = 1.5
	director.flash(0.6)
	director.shake(0.4)
	director.burst(Particles.Type.BLOOD, global_position + Vector3(0, 0.3, 0), 6, 1.5, 2.2, 0.8, 0.05)
	_float("-%d" % roundi(dmg), Color(1.0, 0.2, 0.2), 0.9, 1.2)
	launch_2d((pos2d() - BSCharacter.to_2d(from)).normalized() * 420.0)
	if game.campaign.health <= 0.0:
		director.end_night(BS.Ending.TORPOR)

## Dauerschaden: Kalklicht, Sonne, Feuer (pro Sekunde).
func burn(per_second: float, dt: float, limelight: bool, if_dead: BS.Ending) -> void:
	if director == null or game == null or not _playing():
		return
	var dmg := per_second * dt
	if limelight and steinhaut_t > 0.0:
		dmg *= 0.5
	game.campaign.health = maxf(0.0, game.campaign.health - dmg)
	health = game.campaign.health
	hurt_t = 1.0
	director.burn_amt = maxf(director.burn_amt, 0.7)
	if randf() < 0.4:
		director.burst(Particles.Type.ASH, global_position + Vector3(0, randf_range(-0.4, 0.6), 0), 1, 0.2, 0.9, 1.2, 0.04)
	if game.campaign.health <= 0.0:
		director.end_night(if_dead)

## Pflock: gelaehmt und fortgeschafft.
func stake() -> void:
	if director == null or is_hidden_from_sight():
		return
	director.end_night(BS.Ending.STAKED)

## Perkussionspistole: schiessen, wenn geladen, sonst nachladen (Taste G).
func fire_pistol() -> void:
	if not _playing() or director.rage or carrying != null or dash_t > 0.0 or game == null:
		return
	var c := game.campaign
	var soft := Color(0.85, 0.85, 0.9)
	if not c.pistol:
		_toast("Du besitzt keine Pistole.", soft, 2.0)
		return
	if reload_t > 0.0 or attack_cd > 0.0:
		return
	if not c.pistol_loaded:
		if c.bullets <= 0:
			_toast("Keine Kugeln mehr. Die Lichtwache trägt welche bei sich.", soft, 2.5)
			return
		reload_t = reload_len
		pistol_show_t = reload_len + 0.4
		_float("laden ...", soft, 1.0, 1.6)
		return
	var t := get_lock_target()
	if t == null:
		t = find_target(Weapons.pistol_range(), false, true)
	if t == null:
		t = find_target(Weapons.pistol_range() * 0.6, true, true)
	c.pistol_loaded = false
	pistol_show_t = 1.3
	attack_cd = 0.5
	if t != null:
		face_2d(t.pos2d() - pos2d())
	if director.particles != null:
		var f := facing2d()
		var ahead := Vector3(f.y, 0.0, -f.x)
		director.particles.muzzle(global_position + ahead * 0.6 + Vector3(0, 0.45, 0), ahead)
	director.shake(0.5)
	if t != null:
		var dist := t.pos2d().distance_to(pos2d())
		var chance := 0.92 if dist < 700.0 else (0.7 if dist < 1300.0 else 0.45)
		if t.speed2d() > 350.0:
			chance -= 0.15
		if rng.randf() < chance:
			if t.is_human() and not t.is_hostile_kind():
				t.attacked_by_player = true
			t.take_hit(Weapons.pistol_damage(), global_position, true)
			if t.is_alive() and not t.is_down():
				t.stagger(1.2)
		else:
			director.float_text(t.global_position + Vector3(0, 1.5, 0), "daneben", soft, 0.8)
	# Der Knall: Waechter im weiten Umkreis kommen, Passanten fliehen
	for n in _npcs():
		if not n.is_alive() or n.is_down() or n == t:
			continue
		var dd := n.pos2d().distance_to(pos2d())
		if n.is_hostile_kind() and dd < 3200.0:
			n.alert(global_position)
		elif n.is_human() and not n.is_hostile_kind() and n.kind != BS.NPCKind.ALLY and dd < 2200.0:
			n.flee(global_position, 8.0)
	director.add_schleier(10.0 if director.witnessed(global_position, t, true) else 5.0, "Ein Schuss hallt durch die Gassen.")

## Leiche aufheben oder ablegen (Taste E). Tueren, Gespraeche und Fluss folgen in Phase 3.
## Interaktion [E] (UE DoInteract): Leiche ablegen/versenken/aufheben, ansprechen, Bedienpunkt, Laterne.
func do_interact() -> void:
	if not _playing():
		return
	if carrying != null:
		var it := director.focus_interactable()
		if it != null and it.kind == NightDirector.IKind.BIN:
			carrying.hide_in_bin()
			it.hidden_bodies += 1
			_toast("Die Leiche verschwindet im Fass. Bis zum Bierbrauer hält der Deckel dicht.", Color(0.8, 0.8, 0.9))
			director.add_schleier(-3.0)
		elif director.layout != null and director.layout.dist_to_water(pos2d()) < 260.0:
			carrying.hide_in_bin()
			if director.particles != null:
				var fw := facing2d()
				director.particles.splash(global_position + Vector3(fw.y, 0, -fw.x) * 2.2 - Vector3(0, 0.8, 0), 1.2)
			_toast("Die Leine nimmt ihn mit. Morgen treibt er an der Masch an – oder nie.", Color(0.75, 0.8, 0.9), 4.0)
			director.add_schleier(-5.0)
			if director.witnessed(global_position, carrying, true):
				director.add_schleier(8.0, "Jemand hat gesehen, was du in den Fluss geworfen hast.")
		else:
			carrying.set_carried(false)
			carrying.global_position = global_position - global_transform.basis.z * 0.8
		carrying = null
		return
	for n in _npcs():
		if n.state == BS.NPCState.DEAD and n.kind != BS.NPCKind.RAT and pos2d().distance_to(n.pos2d()) < 170.0:
			carrying = n
			n.set_carried(true)
			_toast("Du wuchtest die Leiche auf die Schulter.", Color(0.8, 0.8, 0.9), 2.0)
			if director.witnessed(global_position, n, true):
				director.add_schleier(6.0, "Jemand sieht dich mit einer Leiche.")
			return
		if director.can_talk_to(n) and pos2d().distance_to(n.pos2d()) < (260.0 if n.kind == BS.NPCKind.ALLY else 220.0):
			director.talk_to(n)
			return
	var foc := director.focus_interactable()
	if foc != null:
		director.on_interact(foc)
		return
	var lamp_i := director.nearest_lamp(pos2d(), 230.0)
	if lamp_i >= 0:
		director.toggle_lamp(lamp_i)

## Hinweiszeile fuer [E] (UE InteractPrompt).
func interact_prompt() -> String:
	if director == null:
		return ""
	if carrying != null:
		var it := director.focus_interactable()
		if it != null and it.kind == NightDirector.IKind.BIN:
			return "[E] Leiche im Fass verschwinden lassen"
		if director.layout != null and director.layout.dist_to_water(pos2d()) < 260.0:
			return "[E] Leiche in die Leine werfen"
		return "[E] Leiche ablegen"
	for n in _npcs():
		if n.state == BS.NPCState.DEAD and n.kind != BS.NPCKind.RAT and pos2d().distance_to(n.pos2d()) < 170.0:
			return "[E] Leiche aufheben"
		if director.can_talk_to(n) and pos2d().distance_to(n.pos2d()) < (260.0 if n.kind == BS.NPCKind.ALLY else 220.0):
			return "[E] Ansprechen: %s" % n.npc_name
	var it2 := director.focus_interactable()
	if it2 != null:
		match it2.kind:
			NightDirector.IKind.DOOR:
				return "[E] %s" % (("Eintreten: %s" if it2.open else "Klingeln: %s") % it2.label)
			NightDirector.IKind.SHELTER:
				return "[E] %s – Unterschlupf" % it2.label
			NightDirector.IKind.TRAVEL:
				return "[E] %s – Viertel wechseln" % it2.label
			NightDirector.IKind.BIN:
				return "Fass"
			NightDirector.IKind.VALVE:
				return "[E] Gasschieber %s · %s" % ["zudrehen" if it2.open else "aufdrehen", it2.text]
			NightDirector.IKind.PICKUP:
				return "[E] %s nehmen" % it2.label
			_:
				var pt := director.layout.find_portal(it2.id) if director.layout != null else {}
				if not pt.is_empty() and director.can_use_portal(pt, it2) and not it2.id.begins_with("exit_"):
					return "[E] Eintreten: %s" % it2.label
				return "[E] %s" % it2.label
	var li := director.nearest_lamp(pos2d(), 230.0)
	if li >= 0 and not bool(director.layout.lamps[li].get("broken", false)):
		return "[E] Gaslaterne löschen (Hahn zu)" if director.lamp_lit(li) else "[E] Gaslaterne wieder anzünden"
	return ""

## Naechstes beissbares Opfer in Reichweite (UE FindBiteTarget); why erhaelt den Grund.
func find_bite_target(why: Array = []) -> NPC:
	var best: NPC = null
	var best_d := 1e9
	for n in _npcs():
		if not n.is_alive() or n.state == BS.NPCState.DEAD:
			continue
		var r := BSSettings.num("rat_bite_range", 130.0) if n.kind == BS.NPCKind.RAT else BSSettings.num("bite_range", 170.0)
		var d := pos2d().distance_to(n.pos2d())
		if d < r and d < best_d:
			best_d = d
			best = n
	if best != null and not director.can_bite(best, why):
		return null
	return best

## Hinweiszeile fuer den Biss.
func bite_prompt() -> String:
	if director == null or director.phase != BS.Phase.PLAY:
		return ""
	var t := find_bite_target()
	if t == null:
		return ""
	if t.state == BS.NPCState.STUNNED:
		return "[LEER] BLUTFINISHER · %s" % t.npc_name
	if t.state == BS.NPCState.CHARMED:
		return "[LEER] VERFÜHREN · %s" % t.npc_name
	return "[LEER] BISS · %s" % t.npc_name

## Biss (Leertaste): zweiter Druck loest den Kuss (UE DoBite).
func do_bite() -> void:
	if director == null:
		return
	if director.phase == BS.Phase.KISS:
		director.stop_kiss()
		return
	if not _playing() or director.rage:
		return
	if carrying != null:
		do_interact()
		return
	var why: Array = []
	var t := find_bite_target(why)
	if t == null:
		if not why.is_empty() and String(why[0]) != "":
			_toast(String(why[0]), Color(1.0, 0.7, 0.6), 2.2)
		return
	director.start_kiss(t, director.feed_method_for(t))

## Aderlassblut trinken (Taste H).
func drink_blood_bag() -> void:
	if director != null:
		director.drink_blood_bag()

## Gabe aus Schnelltasten-Platz 0..3 (Tasten 1-4).
func use_gift_slot(slot: int) -> void:
	if game == null or slot < 0 or slot >= game.campaign.equipped_gifts.size():
		return
	var id := game.campaign.equipped_gifts[slot]
	if id.is_empty():
		_toast("Kein Platz belegt. Gaben verwaltest du im Journal (Tab).", Color(0.8, 0.8, 0.85), 2.0)
		return
	use_gift(id)

## Gabe wirken (UE UseGift). Wirkungen auf Licht und Daguerreotypien folgen mit der Stadt in Phase 4.
func use_gift(id: String) -> bool:
	if not _playing() or game == null:
		return false
	var gd := game.data.gift(id)
	if gd == null:
		return false
	if not game.is_gift_unlocked(id):
		_toast("%s ist noch nicht erwacht." % gd.name)
		return false
	if gd.passive:
		_toast("%s wirkt von selbst." % gd.name)
		return false
	if gift_cooldown_left(id) > 0.0:
		_toast("%s braucht noch %.0f s." % [gd.name, gift_cooldown_left(id)], Color(0.8, 0.8, 0.85), 1.5)
		return false
	if id == "schattenschritt":
		do_dash()
		return true
	var strong := 1.25 if game.humanity_int() <= 3 else 1.0
	var flesh_k := (1.5 if game.campaign.note_effect == BS.Note.WUT else 1.0) * strong
	var will_k := (1.5 if game.campaign.note_effect == BS.Note.TRAUER else 1.0) * strong
	var target: NPC = null
	if gd.targeted:
		var hostile_gift := id == "marionette" or id == "sprung"
		target = find_target(gd.range_cm, not hostile_gift or id == "sprung", id != "bezaubern" and id != "vergessen", false)
		if id == "blutlenken":
			target = find_target(gd.range_cm, true, true, true)
		if target == null:
			_toast("Kein Ziel in Reichweite.", Color(0.8, 0.8, 0.85), 1.5)
			return false
		if (id == "befehl" or id == "bezaubern") and target.is_alerted():
			_toast("Er ist gewarnt – dein Wille prallt ab.", Color(1.0, 0.7, 0.6), 1.8)
			return false
		if target.kind == BS.NPCKind.RAT and id != "blutlenken" and id != "sprung":
			_toast("Tiere hören nicht auf Worte.")
			return false
	if not _spend_blood(gift_cost(gd)):
		_toast("Zu wenig Blut.", Color(1.0, 0.5, 0.5), 1.5)
		return false
	gift_cd[id] = gd.cooldown
	var p := global_position
	match id:
		"dunkelheit":
			director.burst(Particles.Type.SHADOW, p, 24, 3.0, 0.8, 1.2, 0.5)
			_toast("Die Gasflammen ersticken. Dunkelheit.", Color(0.6, 0.55, 0.8))
		"laternenloescher":
			laternenloescher_t = gd.duration
			_toast("Laternenlöscher: Die Flammen ducken sich, wo du gehst. Keine Platte hält dich fest.", Color(0.6, 0.55, 0.8))
		"schattengestalt":
			schattengestalt_t = gd.duration
			if body != null:
				body.set_hidden_for_dash(true)
			_toast("Du zerfließt zu Schatten.", Color(0.6, 0.55, 0.8))
		"bezaubern":
			target.charm(gd.duration * will_k)
			director.float_text(target.global_position + Vector3(0, 1.2, 0), "bezaubert", Color(1.0, 0.5, 0.75))
		"befehl":
			target.command(gd.duration * will_k)
			director.float_text(target.global_position + Vector3(0, 1.2, 0), "»Schlaf.«", Color(0.75, 0.7, 1.0))
		"vergessen":
			var witness := target.state == BS.NPCState.FLEE or target.state == BS.NPCState.ALERT or target.state == BS.NPCState.SEARCH
			target.forget()
			target.daze(3.0)
			director.add_schleier(-8.0 if witness else -3.0)
			director.float_text(target.global_position + Vector3(0, 1.2, 0), "vergessen", Color(0.75, 0.7, 1.0))
		"marionette":
			target.make_puppet(gd.duration * will_k)
			director.float_text(target.global_position + Vector3(0, 1.2, 0), "Marionette", Color(0.7, 0.4, 1.0))
		"massenbann":
			for n in _npcs():
				if n.is_human() and n.is_alive() and pos2d().distance_to(n.pos2d()) < gd.range_cm:
					n.forget()
					n.daze(gd.duration * will_k)
			director.add_schleier(-5.0)
			_toast("Massenbann: Die Straße hält den Atem an.", Color(0.75, 0.7, 1.0))
		"klauen":
			klauen_t = gd.duration * flesh_k
			_toast("Deine Nägel werden zu Klauen.", Color(1.0, 0.4, 0.4), 2.0)
		"regeneration":
			game.campaign.health = minf(max_health, game.campaign.health + 40.0 * flesh_k)
			health = game.campaign.health
			silver_t = 0.0
		"sprung":
			var dest := target.pos2d() - (target.pos2d() - pos2d()).normalized() * 90.0
			place_2d(dest)
			target.stun(4.0 * flesh_k)
			if target.is_human() and not target.is_hostile_kind():
				target.attacked_by_player = true
				if director.witnessed(p, target, true):
					director.add_schleier(8.0, "Gewalt vor Zeugen.")
			director.burst(Particles.Type.SHADOW, p, 14, 2.0, 0.8, 0.6, 0.3)
			director.shake(0.5)
		"steinhaut":
			steinhaut_t = gd.duration * flesh_k
			_toast("Steinhaut.", Color(0.7, 0.7, 0.75), 1.6)
		"blutsturm":
			for n: NPC in _npcs().duplicate():
				if not n.is_alive() or pos2d().distance_to(n.pos2d()) > gd.range_cm:
					continue
				if n.is_hostile_kind():
					n.take_hit(60.0 * flesh_k, p)
					if n.is_alive():
						n.stun(4.0)
				elif n.is_human():
					n.flee(p, 8.0)
			director.add_schleier(10.0, "Blutsturm – das sieht man noch drei Straßen weiter.")
			director.burst(Particles.Type.BLOOD, p + Vector3(0, 0.4, 0), 60, 7.0, 5.0, 1.2, 0.06)
			director.flash(0.8)
			director.shake(1.0)
		"blutlenken":
			if director.has_method("start_kiss"):
				director.call("start_kiss", target)
		"stimme":
			for n in _npcs():
				if n.is_human() and n.is_alive() and pos2d().distance_to(n.pos2d()) < gd.range_cm:
					n.flee(p, 12.0)
			game.add_humanity(-1.0)
			director.add_schleier(4.0)
			_toast("Eine Stimme, älter als die Stadt, spricht durch dich. (Menschlichkeit -1)", Color(1.0, 0.3, 0.3), 4.0)
	return true

# ---------------------------------------------------------------- Waffe sichtbar

## Grad, um die eine getragene Waffe je Meter Handausschlag kippt.
const CARRY_SWAY_DEG := 55.0

func _tick_weapon_visual() -> void:
	if _weapon_root == null:
		return
	var w := cur_weapon()
	if _built_weapon != w.id:
		for c in _weapon_root.get_children():
			c.queue_free()
		WeaponVisual.build(_weapon_root, w)
		_built_weapon = w.id
	var hide_all := dash_t > 0.0 or schattengestalt_t > 0.0 or carrying != null or (director != null and director.phase == BS.Phase.KISS)
	var show_pistol := pistol_show_t > 0.0 and not hide_all
	_weapon_root.visible = w.visual > 0 and not hide_all and not show_pistol
	_pistol_root.visible = show_pistol
	var yaw := yaw_ue()
	var fwd := dir_3d(Vector2(cos(deg_to_rad(yaw)), sin(deg_to_rad(yaw))))
	var right := fwd.cross(Vector3.UP).normalized()
	var hand := body.hand_world() if body != null else global_position + right * 0.25 + Vector3(0, 0.85, 0)
	var loc := hand
	# Die getragene Waffe pendelt mit dem Arm: vor dem Koerper hebt sich die Spitze, dahinter senkt sie sich
	var sway := clampf((hand - global_position).dot(fwd), -0.35, 0.35)
	var pitch := -65.0 + sway * CARRY_SWAY_DEG
	var yaw_w := yaw + 12.0 - sway * CARRY_SWAY_DEG * 0.25
	if swing_t > 0.0:
		var a := 1.0 - swing_t / swing_len
		var e := a * a * (3.0 - 2.0 * a)
		var pivot := global_position + Vector3(0, 1.0, 0) + right * 0.12
		var reach := 0.34
		if swing_style == SWING_THRUST:
			pitch = -4.0
			yaw_w = yaw + 4.0
			reach = 0.22 + 0.48 * sin(a * PI)
		elif swing_style == SWING_HEAVY:
			pitch = lerpf(78.0, -50.0, e)
			yaw_w = yaw + 8.0 * swing_side
		else:
			pitch = lerpf(18.0, -12.0, e)
			yaw_w = yaw + lerpf(78.0, -78.0, e) * swing_side
		loc = pivot + _ue_dir(pitch, yaw_w) * reach
	elif is_blocking():
		loc = global_position + fwd * 0.34 + Vector3(0, 1.17, 0) + right * 0.22
		pitch = 22.0
		yaw_w = yaw - 100.0
	_weapon_root.global_transform = Transform3D(_ue_basis(pitch, yaw_w), loc)
	if show_pistol:
		var aim := reload_t <= 0.0
		# die Pistole liegt in der Hand (Anschlag bzw. Ladehaltung der Figur)
		var ploc := hand + fwd * 0.03
		_pistol_root.global_transform = Transform3D(_ue_basis(0.0 if aim else -40.0, yaw if aim else yaw + 30.0), ploc)

## UE-Richtung aus Nick- und Gierwinkel (Grad) als Godot-Vektor.
static func _ue_dir(pitch: float, yaw: float) -> Vector3:
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	return Vector3(cos(p) * sin(y), sin(p), -cos(p) * cos(y))

## Basis, deren -Z in die UE-Richtung (pitch, yaw) zeigt.
static func _ue_basis(pitch: float, yaw: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(pitch), -deg_to_rad(yaw), 0.0), EULER_ORDER_YXZ)
