class_name NPC
extends BSCharacter
## Nicht-Spieler-Figur (Port von UE Characters/BSNPC), Stand Phase 2: Zustaende, Treffer, Deckung,
## Blutung, Taumeln, Bewusstlosigkeit und Nahkampf gegen die Spielfigur.
## Wegfindung (NavigationAgent3D), Wahrnehmung, Tagesablauf und Tiere folgen in Phase 3.

const DATA_PATH := "res://data/combat_npc.json"
const KIND_KEYS := ["pedestrian", "bound", "beggar", "rat", "watchman", "lichtwache", "vampire", "ally", "lamplighter", "photographer"]

static var _data: Dictionary = {}

var kind: BS.NPCKind = BS.NPCKind.PEDESTRIAN
var state: BS.NPCState = BS.NPCState.WALK
var faction: BS.Faction = BS.Faction.NONE
var npc_name := ""
var special := ""
var state_t := 0.0
var suspicion := 0.0
var walk_speed := 150.0
var run_speed := 430.0
var attacked_by_player := false
## Gebundene: von der Spielfigur gereizt - jagt jetzt.
var provoked := false
var last_seen := Vector3.ZERO
var combat_show_t := 0.0
## Beute beim Niedergehen (Waffen-Kennung, Phase 3).
var drop_weapon := ""
var drop_bullets := false
var route := -1
var rng := RandomNumberGenerator.new()

var guard_t := 0.0
var guard_cd := 0.0
var guard_hp := 3.0
var bleed_t := 0.0
var bleed_dps := 0.0
var stagger_t := 0.0
var wind_up_t := 0.0
var wind_up_len := 0.0
var heavy_wind := false
var attack_cd := 0.0
var strike_t := 0.0
var circle_t := 0.0
var circle_side := 1.0
var defeat_counted := false
var body: PlaceholderBody
var _flee_from := Vector2.ZERO

## Werte aus data/combat_npc.json.
static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if parsed is Dictionary else {"kinds": {}, "combat": {}}
	return _data

static func _c(key: String, def: float) -> float:
	return float((data()["combat"] as Dictionary).get(key, def))

func _kv(key: String, def: float) -> float:
	var k: Dictionary = (data()["kinds"] as Dictionary).get(KIND_KEYS[kind], {})
	return float(k.get(key, def))

## Figur einrichten (UE InitFrom, Teilmenge): Art, Name, Sonderkennung, Anfangszustand.
func init_npc(k: BS.NPCKind, n: String, sp: String = "", st: BS.NPCState = BS.NPCState.WALK, seed_value: int = 0) -> void:
	kind = k
	npc_name = n
	special = sp
	state = st
	rng.seed = seed_value if seed_value != 0 else hash(n + sp)
	walk_speed = _kv("walk_speed", 150.0)
	run_speed = _kv("run_speed", 430.0)
	max_health = _kv("max_health", 45.0)
	health = max_health

func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.9, 0)
	add_child(col)
	body = PlaceholderBody.new()
	var coat := Color(0.16, 0.15, 0.13)
	if kind == BS.NPCKind.WATCHMAN or kind == BS.NPCKind.LICHTWACHE:
		coat = Color(0.12, 0.16, 0.25)
	elif kind == BS.NPCKind.BOUND:
		coat = Color(0.25, 0.08, 0.07)
	body.setup(coat, Color(0.05, 0.05, 0.06), Color(0.72, 0.56, 0.46), Color(0.08, 0.06, 0.05), Color(0.5, 0.45, 0.4))
	add_child(body)
	if director != null:
		director.register_npc(self)

func _exit_tree() -> void:
	if director != null:
		director.unregister_npc(self)

# ---------------------------------------------------------------- Abfragen

## Mensch (keine Ratte, kein Vampir).
func is_human() -> bool:
	return kind != BS.NPCKind.RAT and kind != BS.NPCKind.VAMPIRE

## Feindliche Art (Gebundene, Wachen, Lichtwache, Vampire).
func is_hostile_kind() -> bool:
	return kind == BS.NPCKind.BOUND or kind == BS.NPCKind.WATCHMAN or kind == BS.NPCKind.LICHTWACHE or kind == BS.NPCKind.VAMPIRE

## Lebt (nicht tot, versteckt, getragen).
func is_alive() -> bool:
	return state != BS.NPCState.DEAD and state != BS.NPCState.HIDDEN and state != BS.NPCState.CARRIED

## Am Boden (tot, bewusstlos, versteckt, getragen).
func is_down() -> bool:
	return state == BS.NPCState.DEAD or state == BS.NPCState.STUNNED or state == BS.NPCState.HIDDEN or state == BS.NPCState.CARRIED

## Alarmiert.
func is_alerted() -> bool:
	return state == BS.NPCState.ALERT

## Greift die Spielfigur an. Phase 2: feindliche Arten immer; die Anlass-Regeln der Gebundenen folgen in Phase 3.
func is_hostile_to_player() -> bool:
	return is_hostile_kind()

## Deckung oben.
func is_guarding() -> bool:
	return guard_t > 0.0

## Blutet.
func is_bleeding() -> bool:
	return bleed_t > 0.0

## Taumelt.
func is_staggered() -> bool:
	return stagger_t > 0.0

## Holt zum Schlag aus.
func is_winding_up() -> bool:
	return wind_up_t > 0.0

## Restzeit des Ausholens.
func wind_up_left() -> float:
	return wind_up_t

## Wuchtschlag in Vorbereitung (nur Ausweichen hilft).
func is_heavy_wind_up() -> bool:
	return heavy_wind and wind_up_t > 0.0

# ---------------------------------------------------------------- Ereignisse

## Alarm: feindliche Arten greifen an, Menschen fliehen.
func alert(at: Vector3) -> void:
	if not is_alive() or is_down():
		return
	last_seen = at
	if is_hostile_kind() and not is_hostile_to_player():
		if state == BS.NPCState.PATROL or state == BS.NPCState.WALK:
			state = BS.NPCState.SEARCH
			state_t = 6.0
	elif is_hostile_kind():
		if state != BS.NPCState.ALERT:
			state = BS.NPCState.ALERT
			state_t = 3.0
			suspicion = 1.0
	elif is_human():
		flee(at, 7.0)

## Fliehen.
func flee(from: Vector3, seconds: float = 6.0) -> void:
	if not is_alive() or state == BS.NPCState.KISS or state == BS.NPCState.STUNNED:
		return
	state = BS.NPCState.FLEE
	state_t = seconds
	_flee_from = to_2d(from)

## Benommen.
func daze(seconds: float) -> void:
	if is_alive():
		state = BS.NPCState.DAZED
		state_t = seconds
		suspicion = 0.0

## Bezaubert (folgt arglos).
func charm(seconds: float) -> void:
	if is_alive():
		state = BS.NPCState.CHARMED
		state_t = seconds
		suspicion = 0.0

## Befehl: schlaeft ein.
func command(seconds: float) -> void:
	if is_alive():
		state = BS.NPCState.COMMANDED
		state_t = seconds
		suspicion = 0.0

## Marionette.
func make_puppet(seconds: float) -> void:
	if is_alive():
		state = BS.NPCState.PUPPET
		state_t = seconds
		suspicion = 0.0

## Bewusstlos fuer seconds.
func stun(seconds: float) -> void:
	if not is_alive():
		return
	state = BS.NPCState.STUNNED
	state_t = seconds
	velocity = Vector3.ZERO

## Vergessen: Alarm und Flucht enden.
func forget() -> void:
	suspicion = 0.0
	if state == BS.NPCState.FLEE or state == BS.NPCState.ALERT or state == BS.NPCState.SEARCH:
		state = BS.NPCState.PATROL if route >= 0 else BS.NPCState.WALK

## Taumeln: kurz keine Bewegung, laufender Angriff bricht ab.
func stagger(seconds: float) -> void:
	if not is_alive() or is_down() or kind == BS.NPCKind.RAT:
		return
	stagger_t = maxf(stagger_t, seconds)
	wind_up_t = 0.0
	heavy_wind = false
	velocity = Vector3.ZERO

## Tot.
func kill() -> void:
	if state == BS.NPCState.DEAD:
		return
	_notify_defeated()
	state = BS.NPCState.DEAD
	state_t = 0.0
	health = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0

## Treffer. lethal = false (Totschlaeger) schlaegt bewusstlos statt zu toeten.
func take_hit(damage: float, from: Vector3, lethal: bool = true) -> void:
	if not is_alive():
		return
	if state == BS.NPCState.STUNNED:
		if not lethal:
			state_t = maxf(state_t, 10.0)
			return
		kill()
		return
	health -= damage
	combat_show_t = 6.0
	if director != null:
		director.float_text(global_position + Vector3(0, 1.1, 0), "-%d" % roundi(damage), Color(1.0, 0.85, 0.3) if damage >= 40.0 else Color(1.0, 0.3, 0.3), 0.8)
	var push := (pos2d() - to_2d(from)).normalized() * _c("hit_push", 380.0)
	launch_2d(push, 60.0)
	if health <= 0.0:
		_notify_defeated()
		wind_up_t = 0.0
		stagger_t = 0.0
		bleed_t = 0.0
		guard_t = 0.0
		if director != null and kind != BS.NPCKind.RAT:
			director.float_text(global_position + Vector3(0, 1.5, 0), "NIEDER" if lethal else "BEWUSSTLOS", Color(1.0, 0.85, 0.4), 1.2)
		stun(0.1 if kind == BS.NPCKind.RAT else (_c("stun_lethal", 5.0) if lethal else _c("stun_nonlethal", 14.0)))
		if kind == BS.NPCKind.RAT:
			kill()
		return
	if kind == BS.NPCKind.BOUND:
		provoked = true
	if is_hostile_kind():
		alert(from)
	elif is_human() and state != BS.NPCState.SLEEP:
		flee(from, 8.0)
	elif state == BS.NPCState.SLEEP:
		flee(from, 8.0)

## Deckung oben und Schlag von vorn: abgewehrt (true). Schwere Hiebe brechen die Deckung.
func try_block(from: Vector3, hit_kind: int, guard_break: float) -> bool:
	if guard_t <= 0.0 or stagger_t > 0.0 or wind_up_t > 0.0 or not is_alive() or is_down():
		return false
	var to := (to_2d(from) - pos2d()).normalized()
	if facing2d().dot(to) < 0.2:
		return false
	guard_hp -= (1.0 if hit_kind == 0 else (2.0 if hit_kind == 1 else 4.0)) * guard_break
	combat_show_t = 6.0
	if guard_hp <= 0.0:
		guard_t = 0.0
		guard_hp = _c("guard_hp", 3.0)
		guard_cd = _c("guard_break_cooldown", 3.0)
		stagger(_c("guard_break_stagger", 1.3))
		if director != null:
			director.float_text(global_position + Vector3(0, 1.5, 0), "DECKUNG GEBROCHEN", Color(1.0, 0.6, 0.2), 1.0)
		return false
	if director != null:
		director.float_text(global_position + Vector3(0, 1.4, 0), "abgewehrt", Color(0.8, 0.85, 0.95), 0.7)
	return true

## Blutung: Schaden pro Sekunde fuer seconds.
func apply_bleed(dps: float, seconds: float) -> void:
	bleed_dps = maxf(bleed_dps, dps)
	bleed_t = maxf(bleed_t, seconds)

func _notify_defeated() -> void:
	if defeat_counted:
		return
	defeat_counted = true
	if special != "" and game != null:
		game.add_var("down_%s" % special, 1.0)

# ---------------------------------------------------------------- Ablauf

func _physics_process(dt: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * dt
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * dt)
	tick(dt)
	move_and_slide()
	if body != null:
		body.animate(dt, wind_up_t > 0.0 or strike_t > 0.0, stagger_t > 0.0 or state == BS.NPCState.DAZED, is_down(), 0.0)

## Ein Schritt Spiellogik (ohne Physik; Tests rufen das direkt).
func tick(dt: float) -> void:
	guard_t -= dt
	guard_cd -= dt
	combat_show_t -= dt
	strike_t -= dt
	if guard_t <= 0.0:
		guard_hp = minf(_c("guard_hp", 3.0), guard_hp + dt)
	if bleed_t > 0.0 and is_alive() and not is_down():
		bleed_t -= dt
		health -= bleed_dps * dt
		combat_show_t = maxf(combat_show_t, 2.0)
		if health <= 0.0:
			bleed_t = 0.0
			health = 1.0
			take_hit(1.0, global_position)
	if stagger_t > 0.0:
		stagger_t -= dt
		if is_alive() and not is_down():
			return
	match state:
		BS.NPCState.STUNNED:
			state_t -= dt
			if state_t <= 0.0:
				health = max_health * _c("stun_recover_health", 0.4)
				var at := director.player.global_position if (director != null and director.player != null) else global_position
				if is_hostile_kind():
					state = BS.NPCState.WALK
					alert(at)
				else:
					state = BS.NPCState.WALK
					flee(at, 8.0)
		BS.NPCState.DAZED, BS.NPCState.COMMANDED, BS.NPCState.CHARMED, BS.NPCState.PUPPET, BS.NPCState.FLEE, BS.NPCState.SEARCH:
			state_t -= dt
			if state_t <= 0.0:
				state = BS.NPCState.PATROL if route >= 0 else BS.NPCState.WALK
		BS.NPCState.ALERT:
			if is_hostile_kind():
				_tick_combat(dt)

func _move_to(target: Vector2, speed_cm: float) -> void:
	var to := target - pos2d()
	if to.length() < 10.0:
		return
	var d := dir_3d(to) * speed_cm * 0.01
	velocity.x = d.x
	velocity.z = d.z
	face_2d(to)

## Nahkampf gegen die Spielfigur (UE TickCombat, ohne Lichtwachen-Fernkampf).
func _tick_combat(dt: float) -> void:
	var p := director.player if director != null else null
	if p == null:
		return
	var dist := pos2d().distance_to(p.pos2d())
	attack_cd -= dt
	combat_show_t = 6.0
	var to_p := p.pos2d() - pos2d()
	last_seen = p.global_position
	if wind_up_t > 0.0:
		wind_up_t -= dt
		velocity.x = 0.0
		velocity.z = 0.0
		face_2d(to_p)
		if wind_up_t <= 0.0:
			attack_cd = (_c("attack_cooldown_vampire", 0.9) if kind == BS.NPCKind.VAMPIRE else _c("attack_cooldown", 1.35)) + rng.randf_range(0.0, _c("attack_cooldown_random", 0.5))
			strike_t = _c("strike_time", 0.25)
			var reach := _c("heavy_reach", 260.0) if heavy_wind else _c("reach", 230.0)
			if dist < reach:
				var dmg := _kv("damage", 13.0)
				if heavy_wind:
					dmg *= _c("heavy_damage_mul", 1.7)
				var r := p.receive_melee(dmg, self, heavy_wind)
				if r == BS.Melee.MISSED and director != null:
					director.float_text(p.global_position + Vector3(0, 1.3, 0), "ausgewichen", Color(0.7, 0.8, 1.0), 0.7)
			elif dist < _c("miss_text_range", 320.0) and director != null:
				director.float_text(p.global_position + Vector3(0, 1.3, 0), "ausgewichen", Color(0.7, 0.8, 1.0), 0.7)
			heavy_wind = false
		return
	# Deckung: wer gerade nicht angreift, schuetzt sich, sobald die Spielfigur zuschlaegt
	if guard_t <= 0.0 and guard_cd <= 0.0 and dist < _c("guard_react_range", 300.0) and (p.attack_anim_t > 0.0 or p.heavy_wind_t > 0.0):
		guard_cd = _c("guard_cooldown", 0.9)
		if rng.randf() < _kv("guard_chance", 0.18):
			guard_t = rng.randf_range(_c("guard_min", 0.7), _c("guard_max", 1.4))
	if guard_t > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		face_2d(to_p)
		return
	# Hoechstens zwei greifen zugleich an; die uebrigen umkreisen die Spielfigur
	var busy := 0
	for o in director.npcs:
		if o != self and o.is_alive() and not o.is_down() and (o.wind_up_t > 0.0 or o.strike_t > 0.0) and o.pos2d().distance_to(p.pos2d()) < _c("busy_range", 450.0):
			busy += 1
	if busy >= int(_c("max_attackers", 2)) and dist < _c("circle_range", 650.0):
		circle_t -= dt
		if circle_t <= 0.0:
			circle_t = rng.randf_range(1.0, 2.5)
			circle_side = -1.0 if rng.randf() < 0.5 else 1.0
		var dir := (pos2d() - p.pos2d()).normalized()
		var tangent := Vector2(-dir.y * circle_side, dir.x * circle_side)
		_move_to(p.pos2d() + (dir + tangent * 0.6).normalized() * _c("circle_radius", 330.0), walk_speed * 1.5)
		return
	if dist > _c("chase_min_range", 120.0):
		_move_to(to_2d(last_seen), run_speed)
	else:
		face_2d(to_p)
	if dist < _c("attack_start_range", 175.0) and attack_cd <= 0.0:
		heavy_wind = rng.randf() < _kv("heavy_chance", 0.0)
		wind_up_len = _kv("wind_up", 0.52) + (_c("heavy_wind_extra", 0.35) if heavy_wind else 0.0)
		wind_up_t = wind_up_len
		if heavy_wind and director != null:
			director.float_text(global_position + Vector3(0, 1.75, 0), "WUCHTSCHLAG", Color(1.0, 0.45, 0.1), 0.8)
