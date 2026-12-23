class_name NPC
extends BSCharacter
## Nicht-Spieler-Figur (Port von UE Characters/BSNPC): Zustaende, Tagesablauf der Passanten,
## Wachen mit Sichtkegel und Verdacht, Gebundene mit Anlass-Regeln, Tiere, Bezaubern/Marionette,
## Leichenfund, Treffer, Deckung, Blutung, Taumeln, Bewusstlosigkeit und Nahkampf.
## Wege: gerade Linie bei freier Sicht, sonst A* ueber das Strassennetz des Grundrisses
## (NightDirector.find_path) - Ersatz fuer das Recast-NavMesh der UE-Fassung.
##
## Beispiel:
##     var n := NPC.new()
##     n.init_from({"kind": "watchman", "name": "Nachtwaechter", "route": 0, "state": "patrol"}, 7)
##     add_child(n)

const DATA_PATH := "res://data/combat_npc.json"
const KIND_KEYS := ["pedestrian", "bound", "beggar", "rat", "watchman", "lichtwache", "vampire", "ally", "lamplighter", "photographer"]
## Woerter fuer das Geschlecht aus dem Namen (UE BSCharModels::GenderFromName).
const FEMALE_WORDS := ["Frau", "Witwe", "Wirtin", "rterin", "mmerin", "Dame", "Magd", "Schwester", "Tochter",
	"Grete", "Amalie", "Magdalena", "Hanna", "Mira", "Lena", "Sophie", "Wilhelmine", "Dorothea",
	"Louise", "Henriette", "Caroline", "Auguste", "Minna", "Johanne", "Marie", "Anna", "Elise", "Lotte"]
const MALE_WORDS := ["Herr", "Dr.", "Doktor", "Kutscher", "Fuhrmann", "Geselle", "ster", "Richter", "Nachtw", "Lampenw",
	"Totengr", "Bettler", "Daguerreotypist", "Eintreiber", "Gebundener", "Lakai", "Ratsdiener", "Vorsitzender",
	"Grenadier", "Wirt", "Hinrich", "Karl", "Fiete", "Gerhard", "Friedrich", "Heinrich", "Carl",
	"Johann", "August", "Ernst", "Georg", "Conrad", "Viktor", "Elias", "Jakob", "Wilkens"]
const RAT_LINES := ["Weiter, Waise. Wir sehen dich.", "Die Kämmerei weiß, wo du schläfst.",
	"Kein Blut in der Altstadt ohne Erlaubnis.", "Frau Kroll lässt grüßen. Sie zählt mit."]
const HOF_LINES := ["Der Graf hat dich im Blick.", "Geh deiner Wege. Die Neustadt gehört dem Hof.",
	"Hüte dich, Waise. Der Hof vergisst nichts."]

static var _data: Dictionary = {}

var kind: BS.NPCKind = BS.NPCKind.PEDESTRIAN
var state: BS.NPCState = BS.NPCState.WALK
var faction: BS.Faction = BS.Faction.NONE
var note: BS.Note = BS.Note.NONE
var animal: BS.Animal = BS.Animal.RATTE
var npc_name := ""
var special := ""
## Absicht (Antwort auf "Wohin so spaet?").
var intent := ""
## Spielminute, ab der die Figur heimgeht (-1 = bleibt).
var leave_at := -1.0
## Blutmenge zum Trinken.
var pool := 50.0
var state_t := 0.0
var suspicion := 0.0
var walk_speed := 150.0
var run_speed := 430.0
var attacked_by_player := false
## Gebundene: von der Spielfigur gereizt - jagt jetzt.
var provoked := false
var last_seen := Vector3.ZERO
var combat_show_t := 0.0
## Beute beim Niedergehen (Waffen-Kennung).
var drop_weapon := ""
var drop_bullets := false
var route := -1
var route_idx := 0
var target_node := -1
var prev_node := -1
## Ferne Figuren rechnen nur alle lod_interval Sekunden (0 = jedes Bild).
var lod_interval := 0.0
var _lod_acc := 0.0
var _breath_t := 2.0
var has_home := false
var home := Vector2.ZERO
var sit := false
## Traegt ein Kleid (Dialog Buergerin statt Buerger).
var dress := false
var fed := false
## Leiche wurde schon entdeckt.
var found := false
var herd := false
## Traegt eine Blendlaterne (Wachen, Gebundene) bzw. Kalklicht (Lichtwache).
var has_lamp := false
var limelight_lamp := false
var glow := false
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
var shoot_cd := 0.0
var strike_t := 0.0
var circle_t := 0.0
var circle_side := 1.0
var horn_cd := 0.0
var weapon_stare_t := 0.0
var watch_say_t := 0.0
var corpse_check_t := 0.0
var stuck_t := 0.0
var defeat_counted := false
var body: PlaceholderBody
var lamp: SpotLight3D
## Markierung ueber dem Kopf ("!", "?", "zzz" ...), vom HUD gelesen.
var mark := ""
var mark_color := Color.WHITE

var _flee_from := Vector2.ZERO
var _target2d := Vector2.ZERO
var _last_pos := Vector2.ZERO
var _nav_path := PackedVector2Array()
var _nav_idx := 0
var _nav_goal := Vector2(1e9, 1e9)
var _nav_check_t := 0.0
var _nav_repath_t := 0.0
var _nav_direct := true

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

## Geschlecht aus dem Namen: 1 weiblich, 0 maennlich, -1 unbekannt.
static func gender_from_name(n: String) -> int:
	if n.is_empty():
		return -1
	var tok := n.split(" ", false)
	for t in tok:
		for w: String in FEMALE_WORDS:
			if t.contains(w):
				return 1
	for t in tok:
		for w: String in MALE_WORDS:
			if t.contains(w):
				return 0
	return -1

## Art aus dem Text der Daten ("pedestrian", "rat"/"animal", ...).
static func parse_kind(s: String) -> BS.NPCKind:
	if s == "animal":
		return BS.NPCKind.RAT
	var i := KIND_KEYS.find(s)
	return BS.NPCKind.PEDESTRIAN if i < 0 else i as BS.NPCKind

## Blutnote aus dem Text der Daten.
static func parse_note(s: String) -> BS.Note:
	match s:
		"angst":
			return BS.Note.ANGST
		"euphorie":
			return BS.Note.EUPHORIE
		"wut":
			return BS.Note.WUT
		"trauer":
			return BS.Note.TRAUER
		"rausch":
			return BS.Note.RAUSCH
	return BS.Note.NONE

## Zustand aus dem Text der Daten.
static func parse_state(s: String, def: BS.NPCState) -> BS.NPCState:
	match s:
		"walk":
			return BS.NPCState.WALK
		"idle":
			return BS.NPCState.IDLE
		"sleep":
			return BS.NPCState.SLEEP
		"patrol":
			return BS.NPCState.PATROL
		"stand":
			return BS.NPCState.STAND
		"search":
			return BS.NPCState.SEARCH
		"alert":
			return BS.NPCState.ALERT
	return def

## Figur einrichten (Kurzform fuer Tests und Selbsttest).
func init_npc(k: BS.NPCKind, n: String, sp: String = "", st: BS.NPCState = BS.NPCState.WALK, seed_value: int = 0) -> void:
	init_from({"kind": KIND_KEYS[k], "name": n, "special": sp}, seed_value if seed_value != 0 else hash(n + sp))
	state = st

## Figur aus einer Spawn-Beschreibung einrichten (UE InitFrom). uid ersetzt die UE-Objektnummer
## fuer Zufallsentscheidungen (Tagesablauf, Aussehen, Beute).
func init_from(d: Dictionary, uid: int) -> void:
	kind = parse_kind(String(d.get("kind", "pedestrian")))
	npc_name = String(d.get("name", ""))
	special = String(d.get("special", ""))
	note = parse_note(String(d.get("note", "")))
	faction = BS.parse_faction(String(d.get("faction", "")))
	pool = float(d.get("pool", 50.0))
	route = int(d.get("route", -1))
	state = parse_state(String(d.get("state", "")), BS.NPCState.PATROL if route >= 0 else BS.NPCState.WALK)
	has_home = bool(d.get("has_home", d.has("home")))
	home = d.get("home", Vector2.ZERO)
	target_node = int(d.get("node", -1))
	sit = bool(d.get("sit", false))
	match String(d.get("animal", "")):
		"taube":
			animal = BS.Animal.TAUBE
		"pferd":
			animal = BS.Animal.PFERD
		"katze":
			animal = BS.Animal.KATZE
		"hund":
			animal = BS.Animal.HUND
		_:
			animal = BS.Animal.RATTE
	rng.seed = uid * 2654435761 + 1843
	# Tagesablauf der Passanten: Heimweg, Schenke, Nachtschicht, Besuch
	if kind == BS.NPCKind.PEDESTRIAN and special.is_empty() and not sit and bool(d.get("random_node", false)):
		var h := BuildingBuilder.hash01(uid * 7 + 13)
		var h2 := BuildingBuilder.hash01(uid * 3 + 5)
		if h < 0.35:
			leave_at = (19.0 + 3.0 * h2) * 60.0
			intent = "Heim. Meine Leute warten mit der Suppe, und vor dem Nachtwächter hab ich Respekt."
		elif h < 0.6:
			leave_at = (23.0 + 2.5 * h2) * 60.0
			intent = "Zum Holzmarkt, in die Broyhan-Schenke. Hinrich zapft bis nach Mitternacht."
		elif h < 0.8:
			leave_at = (26.0 + 2.0 * h2) * 60.0
			intent = "Zur Nachtschicht in die Gasanstalt Glocksee. Irgendwer muss die Retorten füttern."
		else:
			leave_at = (21.0 + 2.0 * h2) * 60.0
			intent = "Ich war bei meiner kranken Schwester in der Neustadt. Jetzt nur noch nach Hause."
	elif kind == BS.NPCKind.WATCHMAN:
		intent = "Meine Runde. Steintor, Markt, Holzmarkt, Hohes Ufer – und jede Stunde singen."
	elif kind == BS.NPCKind.LAMPLIGHTER:
		intent = "Laternen. Was sonst. Wer eine löscht, den finde ich."
	elif kind == BS.NPCKind.BEGGAR:
		intent = "Nirgendwohin. Hier ist es so gut wie anderswo."
	# Geschlecht: Name > Zufall; Uniformierte und Gebundene ohne weiblichen Namen sind Maenner
	var gender := gender_from_name(npc_name)
	if gender < 0 and kind in [BS.NPCKind.WATCHMAN, BS.NPCKind.LICHTWACHE, BS.NPCKind.BOUND, BS.NPCKind.LAMPLIGHTER, BS.NPCKind.PHOTOGRAPHER]:
		gender = 0
	dress = (gender == 1) if gender >= 0 else BuildingBuilder.hash01(uid * 31 + kind) < 0.45
	if kind == BS.NPCKind.RAT:
		dress = false
	walk_speed = _kv("walk_speed", 150.0)
	run_speed = _kv("run_speed", 430.0)
	max_health = _kv("max_health", 45.0)
	if kind == BS.NPCKind.PEDESTRIAN:
		walk_speed = 130.0 + 40.0 * BuildingBuilder.hash01(uid * 11 + 3)
	elif kind == BS.NPCKind.RAT:
		var a: Dictionary = (data().get("animals", {}) as Dictionary).get(["ratte", "taube", "pferd", "katze", "hund"][animal], {})
		walk_speed = float(a.get("walk_speed", 220.0))
		run_speed = float(a.get("run_speed", 520.0))
		max_health = float(a.get("max_health", 10.0))
	if special == "petzold":
		walk_speed = 105.0
		run_speed = 220.0
	health = max_health
	var r := BuildingBuilder.hash01(uid * 13 + 7)
	if kind == BS.NPCKind.LICHTWACHE:
		drop_weapon = "saebel"
		drop_bullets = true
	elif kind == BS.NPCKind.WATCHMAN:
		drop_weapon = "saebel" if r < 0.35 else ("totschlaeger" if r < 0.6 else "")
	elif kind == BS.NPCKind.BOUND:
		drop_weapon = "dolch" if r < 0.3 else ("totschlaeger" if r < 0.55 else "")
	has_lamp = kind == BS.NPCKind.BOUND or kind == BS.NPCKind.WATCHMAN or kind == BS.NPCKind.LICHTWACHE
	limelight_lamp = kind == BS.NPCKind.LICHTWACHE
	if state == BS.NPCState.PATROL and route >= 0:
		route_idx = 0

func _ready() -> void:
	var shape := CapsuleShape3D.new()
	var col := CollisionShape3D.new()
	if kind == BS.NPCKind.RAT:
		var big := animal == BS.Animal.PFERD
		shape.radius = 0.6 if big else 0.14
		shape.height = maxf(shape.radius * 2.0, 1.7 if big else 0.28)
		col.position = Vector3(0, shape.height * 0.5, 0)
		_build_animal_body()
	else:
		shape.radius = 0.34
		shape.height = 1.8
		col.position = Vector3(0, 0.9, 0)
		body = PlaceholderBody.new()
		var coat := Color(0.16, 0.15, 0.13)
		if kind == BS.NPCKind.WATCHMAN or kind == BS.NPCKind.LICHTWACHE:
			coat = Color(0.12, 0.16, 0.25)
		elif kind == BS.NPCKind.BOUND:
			coat = Color(0.25, 0.08, 0.07)
		elif dress:
			coat = Color(0.31, 0.22, 0.27)
		body.setup(coat, Color(0.05, 0.05, 0.06), Color(0.72, 0.56, 0.46), Color(0.08, 0.06, 0.05), Color(0.5, 0.45, 0.4))
		add_child(body)
		if has_lamp:
			_setup_lamp()
	col.shape = shape
	add_child(col)
	_last_pos = pos2d()
	if director != null:
		director.register_npc(self)

func _exit_tree() -> void:
	if director != null:
		director.unregister_npc(self)

func _build_animal_body() -> void:
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	var mat := StandardMaterial3D.new()
	match animal:
		BS.Animal.PFERD:
			cap.radius = 0.45
			cap.height = 2.2
			m.rotation_degrees = Vector3(90, 0, 0)
			m.position = Vector3(0, 1.3, 0)
			mat.albedo_color = Color8(70, 46, 30)
		BS.Animal.TAUBE:
			cap.radius = 0.08
			cap.height = 0.26
			m.rotation_degrees = Vector3(90, 0, 0)
			m.position = Vector3(0, 0.1, 0)
			mat.albedo_color = Color8(110, 112, 120)
		_:
			cap.radius = 0.08
			cap.height = 0.34
			m.rotation_degrees = Vector3(90, 0, 0)
			m.position = Vector3(0, 0.08, 0)
			mat.albedo_color = Color8(70, 60, 54)
	cap.material = mat
	m.mesh = cap
	add_child(m)

func _setup_lamp() -> void:
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.18, 1.3, -0.3)
	lamp.rotation_degrees = Vector3(-12, 0, 0)
	lamp.light_color = Color(1.0, 1.0, 0.9) if limelight_lamp else Color(1.0, 0.72, 0.4)
	lamp.light_energy = 6.0 if limelight_lamp else 1.6
	lamp.spot_range = (BSSettings.num("limelight_range", 2400.0) if limelight_lamp else BSSettings.num("guard_view_distance", 2600.0)) * 0.01
	lamp.spot_angle = 16.0 if limelight_lamp else BSSettings.num("guard_cone_half_angle", 25.0)
	lamp.shadow_enabled = false
	add_child(lamp)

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

## Kann Zeuge werden (wach, menschlich, nicht verbuendet).
func can_witness() -> bool:
	if not is_human() or not is_alive():
		return false
	match state:
		BS.NPCState.SLEEP, BS.NPCState.DAZED, BS.NPCState.KISS, BS.NPCState.CHARMED, BS.NPCState.COMMANDED, BS.NPCState.STUNNED, BS.NPCState.PUPPET:
			return false
	return kind != BS.NPCKind.ALLY

## Greift die Spielfigur an? Gebundene nur mit Anlass (UE IsHostileToPlayer).
func is_hostile_to_player() -> bool:
	if kind != BS.NPCKind.BOUND:
		return is_hostile_kind()
	if provoked or not special.is_empty():
		return true
	if director == null:
		return true
	if director.has_faction_grudge(faction):
		return true
	if game == null:
		return true
	# Nacht 1: der Rat jagt die namenlose Waise (Quest "Asche im Kirchhof")
	if game.campaign.night <= 1 and faction == BS.Faction.RAT:
		return true
	var lord := "Magdalena Kroll" if faction == BS.Faction.RAT else ("Graf von Wedelstein" if faction == BS.Faction.HOF else "")
	if lord != "":
		for rel in game.campaign.relations:
			if rel.name == lord and (rel.hostile or rel.affinity <= -3.0):
				return true
	return false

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

## Alarm: feindliche Arten greifen an, Gebundene ohne Anlass sehen nach, Menschen fliehen.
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
	target_node = -1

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
	found = false
	velocity = Vector3.ZERO
	collision_layer = 0
	if lamp != null:
		lamp.visible = false

## Kuss beginnt: stillhalten.
func begin_kiss() -> void:
	state = BS.NPCState.KISS
	velocity = Vector3.ZERO

## Kuss endet, das Opfer lebt: benommen, ohne Erinnerung.
func end_kiss_alive() -> void:
	daze(10.0)
	forget()
	fed = true

## Getragen bzw. abgelegt (Leiche).
func set_carried(on: bool) -> void:
	if on:
		state = BS.NPCState.CARRIED
		collision_layer = 0
	else:
		state = BS.NPCState.DEAD
		found = false

## Im Fass bzw. Fluss verschwinden lassen.
func hide_in_bin() -> void:
	state = BS.NPCState.HIDDEN
	found = true
	visible = false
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
		if lethal:
			director.burst(Particles.Type.BLOOD, global_position + Vector3(0, 0.3, 0), 6, 1.6, 2.6, 0.9, 0.05)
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
		if director != null:
			director.add_faction_grudge(faction)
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

## Leuchten im Blutblick (Farbe der Blutnote).
func set_glow(on: bool) -> void:
	glow = on
	if body != null:
		body.set_glow(GameData.note_color(note) if on else Color(0, 0, 0, 0))

func _notify_defeated() -> void:
	if defeat_counted:
		return
	defeat_counted = true
	if director != null:
		director.spawn_drops(self)
	if special != "" and game != null:
		game.add_var("down_%s" % special, 1.0)

# ---------------------------------------------------------------- Wahrnehmung

## Sieht die Figur die Spielfigur? Liefert die Staerke (0 = nein). UE SeesPlayer.
func sees_player() -> float:
	if director == null or director.player == null or (director.phase != BS.Phase.PLAY and director.phase != BS.Phase.KISS):
		return 0.0
	var p := director.player
	if p.is_hidden_from_sight():
		return 0.0
	var me := pos2d()
	var pp := p.pos2d()
	var dist := me.distance_to(pp)
	var view := BSSettings.num("guard_view_distance", 2600.0)
	if dist > view * 1.1:
		return 0.0
	if director.layout == null or not director.layout.los(me, pp):
		return 0.0
	var dir := (pp - me) / maxf(dist, 1.0)
	var cos_a := facing2d().dot(dir)
	var light := director.player_light()
	if dist < BSSettings.num("guard_close_detect", 450.0):
		return 1.6
	if has_lamp and dist < view and cos_a > cos(deg_to_rad(BSSettings.num("guard_cone_half_angle", 25.0))):
		return 1.25
	if light > 0.25 and dist < BSSettings.num("guard_peripheral_distance", 1700.0) and cos_a > cos(deg_to_rad(BSSettings.num("guard_peripheral_half_angle", 86.0))):
		return light * 0.9
	if not has_lamp and dist < view * 0.7 and cos_a > 0.85 and light > 0.1:
		return 0.6
	return 0.0

func _check_corpses() -> void:
	if director == null or not is_human() or not can_witness():
		return
	var r := BSSettings.num("corpse_discovery_guard", 2400.0) if is_hostile_kind() else BSSettings.num("corpse_discovery_ped", 1800.0)
	for n in director.npcs:
		if n == self or n.state != BS.NPCState.DEAD or n.found or n.kind == BS.NPCKind.RAT:
			continue
		if pos2d().distance_to(n.pos2d()) > r:
			continue
		if director.layout != null and not director.layout.los(pos2d(), n.pos2d()):
			continue
		n.found = true
		if is_hostile_kind():
			director.add_schleier(6.0, "Eine Leiche wurde gefunden.")
			state = BS.NPCState.SEARCH
			state_t = 7.0
			last_seen = n.global_position
		else:
			director.add_schleier(10.0, "Jemand hat eine Leiche gefunden und schreit.")
			flee(n.global_position, 9.0)
			director.alarm(global_position, 1600.0, self)
		return

# ---------------------------------------------------------------- Bewegung

## Zum Punkt gehen (cm/s); um Hindernisse ueber das Strassennetz.
func move_to_2d(t: Vector2, speed_cm: float, dt: float) -> void:
	if (t - pos2d()).length_squared() < 100.0:
		return
	var goal := _nav_steer(t, dt)
	var d := goal - pos2d()
	if d.length_squared() < 1.0:
		return
	var v := dir_3d(d) * speed_cm * 0.01
	velocity.x = v.x
	velocity.z = v.z
	face_2d(d)
	if _last_pos.distance_to(pos2d()) < speed_cm * dt * 0.15:
		stuck_t += dt
	else:
		stuck_t = maxf(0.0, stuck_t - dt)
	_last_pos = pos2d()

func _move_to(target: Vector2, speed_cm: float) -> void:
	move_to_2d(target, speed_cm, get_physics_process_delta_time())

func _nav_steer(t: Vector2, dt: float) -> Vector2:
	var l := director.layout if director != null else null
	if l == null:
		return t
	_nav_check_t -= dt
	_nav_repath_t -= dt
	# Innenraeume sind nur ueber Durchgaenge verbunden (UE: kein NavMesh dazwischen) - dann stehen bleiben
	if l.room_at(pos2d()) != l.room_at(t):
		return pos2d()
	if _nav_check_t <= 0.0:
		_nav_check_t = rng.randf_range(0.35, 0.6)
		_nav_direct = stuck_t < 1.2 and l.los(pos2d(), t, 30.0, true)
	if _nav_direct:
		_nav_path.clear()
		return t
	if _nav_path.is_empty() or _nav_repath_t <= 0.0 or _nav_goal.distance_to(t) > 200.0:
		_nav_repath_t = rng.randf_range(1.2, 2.0)
		_nav_goal = t
		_nav_path = director.find_path(pos2d(), t)
		_nav_idx = 0
	if _nav_idx >= _nav_path.size():
		return t
	while _nav_idx < _nav_path.size() - 1 and pos2d().distance_to(_nav_path[_nav_idx]) < 70.0:
		_nav_idx += 1
	return _nav_path[_nav_idx]

func _pick_next_node() -> void:
	var l := director.layout if director != null else null
	if l == null or l.nodes.is_empty():
		return
	if target_node < 0 or target_node >= l.adj.size():
		target_node = l.nearest_node(pos2d())
	var a: PackedInt32Array = l.adj[target_node]
	if a.is_empty():
		prev_node = target_node
		target_node = rng.randi_range(0, l.nodes.size() - 1)
		return
	var nxt := a[rng.randi_range(0, a.size() - 1)]
	if nxt == prev_node and a.size() > 1:
		nxt = a[rng.randi_range(0, a.size() - 1)]
	prev_node = target_node
	target_node = nxt

# ---------------------------------------------------------------- Verhalten

func _tick_walker(dt: float) -> void:
	var l := director.layout if director != null else null
	if l == null:
		return
	var p := director.player
	# Nervositaet ab Hungerstufe 2, Flucht bei Menschlichkeit 1-3
	if game != null and p != null and state == BS.NPCState.WALK and director.phase == BS.Phase.PLAY and kind == BS.NPCKind.PEDESTRIAN:
		var dist := pos2d().distance_to(p.pos2d())
		if game.humanity_int() <= 3 and dist < 900.0 and director.player_light() > 0.2 and l.los(pos2d(), p.pos2d()):
			flee(p.global_position, 4.0)
		elif game.hunger_stage() >= 2 and dist < 600.0:
			var away := (pos2d() - p.pos2d()).normalized()
			move_to_2d(pos2d() + away * 300.0, walk_speed * 1.5, dt)
			return
	match state:
		BS.NPCState.WALK:
			if special == "petzold" and has_home:
				# Witwe Petzold pendelt mit dem Suppentopf zwischen Friedhofstor und dem Grab ihres Mannes
				var goal := home if fmod(director.game_minute, 40.0) < 20.0 else home + Vector2(700.0, 2400.0)
				if pos2d().distance_to(goal) > 60.0:
					move_to_2d(goal, walk_speed, dt)
				return
			if target_node < 0 or target_node >= l.nodes.size():
				_pick_next_node()
			if target_node < 0 or target_node >= l.nodes.size():
				return
			var t := l.nodes[target_node]
			if pos2d().distance_to(t) < 90.0 or stuck_t > 1.5:
				stuck_t = 0.0
				if rng.randf() < 0.18:
					state = BS.NPCState.IDLE
					state_t = rng.randf_range(1.0, 3.5)
				_pick_next_node()
			else:
				move_to_2d(t, walk_speed, dt)
		BS.NPCState.IDLE:
			state_t -= dt
			if state_t <= 0.0:
				state = BS.NPCState.WALK
		BS.NPCState.FLEE:
			state_t -= dt
			if state_t <= 0.0:
				state = BS.NPCState.WALK
				target_node = -1
				return
			if target_node < 0 or target_node >= l.nodes.size() or pos2d().distance_to(l.nodes[target_node]) < 120.0 or stuck_t > 1.0:
				stuck_t = 0.0
				var cur := l.nearest_node(pos2d())
				var best := cur
				var best_d := -1.0
				if cur < l.adj.size():
					for nb in l.adj[cur]:
						var dd := l.nodes[nb].distance_to(_flee_from)
						if dd > best_d:
							best_d = dd
							best = nb
				target_node = best
			if target_node >= 0 and target_node < l.nodes.size():
				move_to_2d(l.nodes[target_node], run_speed, dt)

func _tick_watch_player(dt: float, p: PlayerCharacter) -> void:
	suspicion = 0.0
	var dist := pos2d().distance_to(p.pos2d())
	last_seen = p.global_position
	# Biss vor ihren Augen: sofort Jagd
	if director.phase == BS.Phase.KISS and dist < 1500.0:
		provoked = true
		director.say(self, "Wilderei! Ohne Erlaubnis der Kämmerei!", 3.0, Color(1.0, 0.45, 0.35))
		director.add_faction_grudge(faction)
		alert(last_seen)
		return
	# Blanke Waffe in der Naehe: erst Warnung, nach 4 s Angriff
	var wp := p.cur_weapon()
	if dist < 450.0 and wp.visual > 0 and wp.visual != 4:
		if weapon_stare_t <= 0.0:
			director.say(self, "Steck das weg, Waise. Sofort.", 3.0, Color(1.0, 0.7, 0.5))
		weapon_stare_t += dt
		if weapon_stare_t > 4.0:
			provoked = true
			alert(last_seen)
			return
	else:
		weapon_stare_t = maxf(0.0, weapon_stare_t - dt * 0.5)
	# Nah dran: stehen bleiben und hinsehen, ab und zu ein Satz
	if dist < 600.0:
		var to_p := p.pos2d() - pos2d()
		if dist < 350.0:
			velocity.x = 0.0
			velocity.z = 0.0
		face_2d(to_p)
		watch_say_t -= dt
		if watch_say_t <= 0.0 and dist < 420.0:
			watch_say_t = rng.randf_range(35.0, 60.0)
			var lines: Array = HOF_LINES if faction == BS.Faction.HOF else RAT_LINES
			director.say(self, lines[rng.randi_range(0, lines.size() - 1)], 3.2)

func _tick_guard(dt: float) -> void:
	var l := director.layout if director != null else null
	if l == null:
		return
	var p := director.player
	var strength := sees_player()
	var sees := strength > 0.0
	match state:
		BS.NPCState.PATROL, BS.NPCState.WALK:
			if route >= 0 and route < l.routes.size() and l.routes[route].size() > 0:
				var r := l.routes[route]
				route_idx = route_idx % r.size()
				if pos2d().distance_to(r[route_idx]) < 100.0 or stuck_t > 2.0:
					route_idx = (route_idx + 1) % r.size()
					stuck_t = 0.0
				move_to_2d(r[route_idx], walk_speed, dt)
			else:
				_tick_walker(dt)
			if sees and p != null and not is_hostile_to_player():
				_tick_watch_player(dt, p)
			elif sees and p != null and (director.phase == BS.Phase.PLAY or director.phase == BS.Phase.KISS):
				var rate := 1.4 * strength
				if p.has_lautlos():
					rate *= 0.65
				if p.is_sneaking():
					rate *= 0.6
				if p.is_sprinting():
					rate *= 1.3
				suspicion += rate * dt
				last_seen = p.global_position
				if suspicion >= 1.0:
					alert(last_seen)
					director.toast("Der Nachtwächter hat dich gesehen!" if kind == BS.NPCKind.WATCHMAN else ("Die Lichtwache hat dich im Kegel!" if kind == BS.NPCKind.LICHTWACHE else "Entdeckt! Lauf – oder kämpfe."), Color(1.0, 0.35, 0.3), 2.5)
					if kind == BS.NPCKind.WATCHMAN and horn_cd <= 0.0:
						horn_cd = 40.0
						director.add_schleier(5.0, "Er stößt ins Horn – die Wache kommt.")
						director.alarm(global_position, 2600.0, self)
			else:
				suspicion = maxf(0.0, suspicion - 0.35 * dt)
		BS.NPCState.ALERT:
			if not is_hostile_to_player():
				state = BS.NPCState.PATROL
				suspicion = 0.0
				return
			if sees and p != null:
				last_seen = p.global_position
				state_t = 3.0
			else:
				state_t -= dt
			if state_t <= 0.0:
				state = BS.NPCState.SEARCH
				state_t = 6.0
				return
			_tick_combat(dt)
		BS.NPCState.SEARCH:
			state_t -= dt
			var t := to_2d(last_seen)
			if pos2d().distance_to(t) > 120.0 and stuck_t < 2.0:
				move_to_2d(t, walk_speed * 1.4, dt)
			if sees and p != null and is_hostile_to_player():
				suspicion += 2.0 * strength * dt
				if suspicion >= 1.0:
					alert(p.global_position)
			elif sees and p != null:
				_tick_watch_player(dt, p)
			if state_t <= 0.0:
				state = BS.NPCState.PATROL
				suspicion = 0.4
				stuck_t = 0.0

func _tick_charmed(dt: float) -> void:
	state_t -= dt
	if state_t <= 0.0:
		daze(3.0)
		return
	if director != null and director.player != null:
		var t := director.player.pos2d() - director.player.facing2d() * 140.0
		if pos2d().distance_to(t) > 90.0:
			move_to_2d(t, minf(run_speed, 360.0), dt)

func _tick_puppet(dt: float) -> void:
	state_t -= dt
	if state_t <= 0.0 or director == null:
		daze(4.0)
		return
	var best: NPC = null
	var best_d := 2500.0
	for n in director.npcs:
		if n == self or not n.is_hostile_kind() or not n.is_alive() or n.is_down():
			continue
		var dd := pos2d().distance_to(n.pos2d())
		if dd < best_d:
			best_d = dd
			best = n
	attack_cd -= dt
	if best != null:
		move_to_2d(best.pos2d(), run_speed, dt)
		if best_d < 150.0 and attack_cd <= 0.0:
			attack_cd = 0.8
			best.take_hit(22.0, global_position)
	elif director.player != null:
		move_to_2d(director.player.pos2d(), walk_speed, dt)

func _tick_rat(dt: float) -> void:
	state_t -= dt
	if state == BS.NPCState.FLEE:
		if state_t <= 0.0:
			state = BS.NPCState.WALK
		move_to_2d(pos2d() + (pos2d() - _flee_from).normalized() * 400.0, run_speed, dt)
		return
	var p := director.player if director != null else null
	if p != null and director.phase == BS.Phase.PLAY:
		var dist := pos2d().distance_to(p.pos2d())
		var flee_r := 700.0 if animal == BS.Animal.KATZE else 420.0
		if animal != BS.Animal.HUND and dist < flee_r and not p.is_sneaking() and (animal == BS.Animal.KATZE or p.speed2d() > 300.0):
			flee(p.global_position, 1.4)
			return
		if animal == BS.Animal.HUND and dist < 900.0:
			if horn_cd <= 0.0 and director.layout != null and director.layout.los(pos2d(), p.pos2d()):
				horn_cd = rng.randf_range(1.6, 3.2)
				director.say(self, "Wuff! Wuff!" if rng.randf() < 0.7 else "Grrrr ...", 1.4, Color(0.85, 0.8, 0.7))
			if dist < 380.0:
				move_to_2d(pos2d() + (pos2d() - p.pos2d()).normalized() * 200.0, run_speed * 0.6, dt)
				return
			face_2d(p.pos2d() - pos2d())
			velocity.x = 0.0
			velocity.z = 0.0
			return
	if state_t <= 0.0 or pos2d().distance_to(_target2d) < 40.0:
		state_t = rng.randf_range(1.0, 3.0)
		var c := home if has_home else pos2d()
		_target2d = c + Vector2(rng.randf_range(-500.0, 500.0), rng.randf_range(-500.0, 500.0))
	move_to_2d(_target2d, walk_speed, dt)

func _update_mark() -> void:
	mark = ""
	match state:
		BS.NPCState.ALERT:
			mark = "!"
			mark_color = Color(1.0, 0.2, 0.15)
		BS.NPCState.SEARCH:
			mark = "?"
			mark_color = Color(1.0, 0.6, 0.2)
		BS.NPCState.SLEEP, BS.NPCState.COMMANDED:
			mark = "zzz"
			mark_color = Color(0.6, 0.65, 0.8)
		BS.NPCState.DAZED:
			mark = "~"
			mark_color = Color(0.75, 0.7, 0.9)
		BS.NPCState.CHARMED:
			mark = "*"
			mark_color = Color(1.0, 0.5, 0.75)
		BS.NPCState.PUPPET:
			mark = "<>"
			mark_color = Color(0.7, 0.4, 1.0)
		BS.NPCState.STUNNED:
			mark = "x"
			mark_color = Color(1.0, 0.85, 0.3)
		BS.NPCState.FLEE:
			mark = "!!"
			mark_color = Color(1.0, 0.9, 0.4)
		_:
			if suspicion > 0.25:
				mark = "?"
				mark_color = Color(1.0, 0.9, 0.3).lerp(Color(1.0, 0.3, 0.2), clampf(suspicion, 0.0, 1.0))
	if wind_up_t > 0.0:
		mark = "!"
		mark_color = Color(1.0, 0.05, 0.05)
	elif stagger_t > 0.0 and is_alive():
		mark = "~"
		mark_color = Color(1.0, 0.8, 0.5)

# ---------------------------------------------------------------- Ablauf

## Atem in der Kaelte: draussen, nahe der Spielfigur (die selbst nicht atmet, sie ist tot).
func _breathe(dt: float) -> void:
	_breath_t -= dt
	if _breath_t > 0.0 or director == null or director.particles == null or director.player == null:
		return
	_breath_t = randf_range(2.8, 4.5) * (0.5 if speed2d() > 330.0 else 1.0)
	if not is_alive() or pos2d().distance_to(director.player.pos2d()) > 1500.0 or director.layout.room_at(pos2d()) != null:
		return
	var fw := facing_3d()
	director.particles.spawn(Particles.Type.BREATH, global_position + fw * 0.15 + Vector3(0, 0.65, 0), fw * 0.3 + Vector3(0, 0.05, 0), 1.6, 0.09)

func _physics_process(dt: float) -> void:
	if lod_interval > 0.0:
		# Fern: seltener denken, ohne Kollision entlang des Strassennetzes versetzen
		_lod_acc += dt
		if _lod_acc < lod_interval:
			return
		velocity = Vector3.ZERO
		tick(_lod_acc)
		if state != BS.NPCState.CARRIED and state != BS.NPCState.HIDDEN and not sit:
			global_position += Vector3(velocity.x, 0.0, velocity.z) * _lod_acc
		_lod_acc = 0.0
		return
	if not is_on_floor():
		velocity.y -= 9.8 * dt
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * dt)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * dt)
	tick(dt)
	_breathe(dt)
	if state == BS.NPCState.KISS or sit:
		velocity.x = 0.0
		velocity.z = 0.0
	if state != BS.NPCState.CARRIED and state != BS.NPCState.HIDDEN:
		move_and_slide()
	if body != null:
		body.animate(dt, wind_up_t > 0.0 or strike_t > 0.0, stagger_t > 0.0 or state == BS.NPCState.DAZED, is_down(), 0.0)
	if lamp != null:
		lamp.visible = is_alive() and not is_down()

## Ein Schritt Spiellogik (ohne Physik; Tests rufen das direkt).
func tick(dt: float) -> void:
	if director != null and (director.phase == BS.Phase.DAY or director.phase == BS.Phase.CREATION):
		return
	horn_cd -= dt
	guard_t -= dt
	guard_cd -= dt
	combat_show_t -= dt
	strike_t -= dt
	if guard_t <= 0.0:
		guard_hp = minf(_c("guard_hp", 3.0), guard_hp + dt)
	if bleed_t > 0.0 and is_alive() and not is_down():
		bleed_t -= dt
		health -= bleed_dps * dt
		if director != null and randf() < 0.25:
			director.burst(Particles.Type.BLOOD, global_position + Vector3(0, randf_range(-0.2, 0.3), 0), 1, 0.1, 0.1, 0.6, 0.03)
		combat_show_t = maxf(combat_show_t, 2.0)
		if health <= 0.0:
			bleed_t = 0.0
			health = 1.0
			take_hit(1.0, global_position)
	if stagger_t > 0.0:
		stagger_t -= dt
		if is_alive() and not is_down():
			_update_mark()
			return
	var at := director.player.global_position if (director != null and director.player != null) else global_position
	match state:
		BS.NPCState.DEAD, BS.NPCState.HIDDEN, BS.NPCState.CARRIED, BS.NPCState.KISS, BS.NPCState.STAND:
			pass
		BS.NPCState.STUNNED:
			state_t -= dt
			if state_t <= 0.0:
				health = max_health * _c("stun_recover_health", 0.4)
				state = BS.NPCState.WALK
				if is_hostile_kind():
					alert(at)
				else:
					flee(at, 8.0)
		BS.NPCState.DAZED:
			state_t -= dt
			if state_t <= 0.0:
				state = BS.NPCState.PATROL if route >= 0 else BS.NPCState.WALK
		BS.NPCState.COMMANDED:
			state_t -= dt
			if state_t <= 0.0:
				daze(3.0)
		BS.NPCState.CHARMED:
			_tick_charmed(dt)
		BS.NPCState.PUPPET:
			_tick_puppet(dt)
		_:
			if director == null:
				pass
			elif kind == BS.NPCKind.RAT:
				_tick_rat(dt)
			elif is_hostile_kind():
				_tick_guard(dt)
			elif kind != BS.NPCKind.ALLY:
				_tick_walker(dt)
	corpse_check_t -= dt
	if corpse_check_t <= 0.0 and director != null and director.phase == BS.Phase.PLAY:
		corpse_check_t = 0.5
		_check_corpses()
	_update_mark()

## Nahkampf gegen die Spielfigur (UE TickCombat), Lichtwache mit Flinte und Gaslanze.
func _tick_combat(dt: float) -> void:
	var p := director.player if director != null else null
	if p == null:
		return
	var dist := pos2d().distance_to(p.pos2d())
	attack_cd -= dt
	shoot_cd -= dt
	var l := director.layout
	var has_los := l == null or l.los(pos2d(), p.pos2d())
	if kind == BS.NPCKind.LICHTWACHE and dist > 380.0 and dist < 2200.0 and has_los:
		# Silberschrot aus der Steinschlossflinte - auf Distanz bleiben, laden dauert
		if dist > 1000.0:
			move_to_2d(to_2d(last_seen), run_speed * 0.6, dt)
		if shoot_cd <= 0.0:
			shoot_cd = 2.6
			var chance := 0.8 if dist < 900.0 else (0.35 if p.speed2d() > 300.0 else 0.6)
			var hit := not p.is_invulnerable() and rng.randf() < chance
			director.float_text(global_position + Vector3(0, 1.2, 0), "KRACH", Color(0.9, 0.9, 1.0), 0.5)
			if director.particles != null:
				var fw := facing_3d()
				director.particles.muzzle(global_position + fw * 0.6 + Vector3(0, 0.45, 0), fw)
				# Fehlschuesse schlagen in Holz ein (Kisten, Zaeune im Schussfeld)
				if not hit:
					var stray := p.pos2d() + Vector2(randf_range(-120.0, 120.0), randf_range(-120.0, 120.0))
					director.break_at(stray, p.global_position.y * 100.0, 90.0, facing2d(), 500.0)
			if hit:
				p.take_hit(16.0 if dist < 900.0 else 10.0, global_position, true)
		return
	if kind == BS.NPCKind.LICHTWACHE and dist <= 380.0 and has_los and shoot_cd <= 0.0:
		# Gaslanze: kurzer Flammenstoss
		shoot_cd = 1.8
		if director.particles != null:
			var fw := facing_3d()
			director.particles.burst(Particles.Type.EMBER, global_position + fw * 1.2 + Vector3(0, 0.6, 0), 24, 3.0, 1.2, 0.6, 0.06)
			director.particles.spark_shower(global_position + fw * 0.9 + Vector3(0, 0.6, 0), fw, 14)
		if not p.is_invulnerable():
			p.burn(60.0, 0.5, false, BS.Ending.TORPOR)
			director.toast("Gaslanze! Feuer frisst sich in dein Fleisch.", Color(1.0, 0.4, 0.2), 1.5)
	combat_show_t = 6.0
	var to_p := p.pos2d() - pos2d()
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
				if r == BS.Melee.MISSED:
					director.float_text(p.global_position + Vector3(0, 1.3, 0), "ausgewichen", Color(0.7, 0.8, 1.0), 0.7)
			elif dist < _c("miss_text_range", 320.0):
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
		move_to_2d(p.pos2d() + (dir + tangent * 0.6).normalized() * _c("circle_radius", 330.0), walk_speed * 1.5, dt)
		return
	if dist > _c("chase_min_range", 120.0):
		move_to_2d(to_2d(last_seen), run_speed, dt)
	else:
		face_2d(to_p)
	if dist < _c("attack_start_range", 175.0) and attack_cd <= 0.0:
		heavy_wind = rng.randf() < _kv("heavy_chance", 0.0)
		wind_up_len = _kv("wind_up", 0.52) + (_c("heavy_wind_extra", 0.35) if heavy_wind else 0.0)
		wind_up_t = wind_up_len
		if heavy_wind:
			director.float_text(global_position + Vector3(0, 1.75, 0), "WUCHTSCHLAG", Color(1.0, 0.45, 0.1), 0.8)

## Blickrichtung in Weltkoordinaten.
func facing_3d() -> Vector3:
	var f := facing2d()
	return Vector3(f.y, 0.0, -f.x)
