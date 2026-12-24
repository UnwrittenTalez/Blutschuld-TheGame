class_name FigureBody
extends PlaceholderBody
## Erzeugte Figur (tools/asset-pipeline/figur.py) mit Skelett. Ersetzt PlaceholderBody ohne andere Schnittstelle:
## Farben je Figur, Haltung und Gang werden hier aus Skelettknochen berechnet.
## Modellraum: x rechts, y oben, -z vorn. Positive Drehung um x schwingt ein haengendes Glied nach vorn.

const MODELS := {false: "res://assets/models/mann.glb", true: "res://assets/models/frau.glb"}
const SHADER := preload("res://src/characters/spatial_char_figure.gdshader")
## Schrittlaenge (m) je ganzer Gangperiode.
const STRIDE_WALK := 1.35
const STRIDE_RUN := 2.4

var _model: Node3D
var _skel: Skeleton3D
var _hand: BoneAttachment3D
var _last_pos := Vector3.INF
var _speed := 0.0
var _phase := 0.0
var _attack := 0.0
var _attack_t := 0.0
var _meshes: Array[MeshInstance3D] = []
var _palm: Node3D
## Frauenmodell (Kleid); vor setup setzen. long_hair setzt es ebenfalls.
var female := false
## Eigenes Modell statt Mann/Frau; vor setup setzen.
var model_path := ""
## Traegt einen Rock: kuerzere Schritte, Arme weiter abgespreizt.
func wears_skirt() -> bool:
	return female and model_path.is_empty()
## Was ein Passant mitnimmt (UE BSCityLife): Schirm bei Regen, spaet eine Laterne, sonst manchmal Korb oder Eimer.
static func walker_item(rain: bool, minute: float, roll: float, second: float) -> String:
	if rain and roll < 0.6:
		return "schirm"
	if minute > 20.5 * 60.0 and roll < 0.4:
		return "laterne"
	if minute < 22.0 * 60.0 and roll < 0.3:
		return "korb" if second < 0.6 else "eimer"
	return ""

## Sitzt (Gaeste, Kutscher): Huefte auf Stuhlhoehe.
var sitting := false
## Getragenes Geraet: "", "laterne", "blendlaterne", "stange", "schirm", "korb", "eimer".
var held := ""
var _item: Node3D
## Haltungswuensche, je Takt vom Besitzer gesetzt.
var guard := false
var drinking := false
## Pistole im Anschlag oder beim Laden (Spielfigur).
var gun_aim := false
var gun_load := false
var bitten := false
## Leiche auf der Schulter (Besitzer) bzw. selbst getragen.
var carrying := false
## Haltung beim Trinken: Oberarm, Ellbogen, Abspreizen (nach innen), Vorbeuge, Kopfneigung.
const DRINK_POSE: PackedFloat32Array = [0.40, 2.0, 0.55, -0.40, 0.0]
## So weit rueckt die Figur beim Biss an das Opfer (nur Darstellung), damit der Mund am Hals liegt.
const DRINK_STEP := 0.42
## Beim Fern- und Rattenbiss bleibt die Figur, wo sie steht.
var embrace := true
## Wie weit die hinteren Schoesse beim Gehen nachschleppen (rad).
const SKIRT_DRAG := 0.09
## Oberarm vor/zurueck, Ellbogen, Abspreizen des rechten Arms beim Tragen (Hand an den Beinen der Leiche).
const CARRY_ARM := Vector3(-0.3, 2.0, -0.6)
var carried := false
var _guard_w := 0.0
var _drink_w := 0.0
var _aim_w := 0.0
var _load_w := 0.0
var _bitten_w := 0.0
var _flinch := 0.0
## 0 = steht, 1 = liegt.
var _fall := 0.0
const FALL_S := 0.55
const RISE_S := 0.9
## Huefte im Modellraum; Zielpunkt der Huefte auf der Schulter des Traegers.
const HIP := Vector3(0, 0.93, 0)
const SHOULDER := Vector3(0.24, 0.9, 0.04)

## Kurzes Zurueckzucken nach einem Treffer.
func flinch() -> void:
	_flinch = 1.0
## Name -> [Knochen, Ruhelage global, lokal * global^-1]
var _bones := {}
var _skip := 0.0
## Haengt in welcher Hand: Schirm und Stange rechts, sonst links.
const HELD_RIGHT := ["schirm", "stange"]
static var _material: ShaderMaterial
static var _looks := {}

## Schaltbare Teile beider Modelle.
const PARTS := ["binde", "schoss", "hut", "muetze", "tschako", "haube", "tuch", "langhaar", "kopf0", "kopf1", "kopf2", "kopf3"]

static func _data() -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string("res://data/figures.json"))
	return _looks

## Aussehen eines NPC (UE RandomLook), fest aus Art und Nummer.
## override = festes Aussehen aus dem Spawn; es ersetzt den Zufall ganz (UE: bHasLook ? Def.Look : RandomLook).
static func npc_look(kind: BS.NPCKind, woman: bool, uid: int, hof: bool = false, override: Dictionary = {}) -> Dictionary:
	var d := _data()
	if not override.is_empty():
		var fixed_look: Dictionary = (d["spawn_defaults"] as Dictionary).duplicate()
		fixed_look["dress"] = woman
		fixed_look.merge(override, true)
		return fixed_look
	var roll := func(salt: int) -> float:
		return BuildingBuilder.hash01(uid * 29 + salt)
	var pick := func(key: String, salt: int) -> String:
		var list: Array = d[key]
		return list[int(float(roll.call(salt)) * list.size()) % list.size()]
	var coat: String = pick.call("coat_women" if woman else "coat_men", 1)
	var look := {
		"dress": woman, "coat": coat, "shirt": d["shirt"], "skin": pick.call("skin", 3), "hair": pick.call("hair", 4),
		"pants": Color.html(pick.call("coat_men", 2)).darkened(0.4).to_html(false), "accent": pick.call("accent", 5),
		"height": lerpf(d["height_min"], d["height_max"], roll.call(6)) * (float(d["height_woman"]) if woman else 1.0),
		"long_hair": woman and roll.call(7) < float(d["long_hair_chance"]),
		"long_coat": not woman and roll.call(8) < float(d["long_coat_chance"]),
		"hat": "", "shawl": false, "band": "", "eyes": "",
	}
	if woman:
		if roll.call(9) < float(d["bonnet_chance"]):
			look["hat"] = "haube"
		else:
			look["shawl"] = roll.call(10) < float(d["shawl_chance"])
		look["cap"] = Color.html(coat).lightened(0.35).to_html(false)
	else:
		if roll.call(11) < float(d["top_hat_chance"]):
			look["hat"] = "hut"
			look["cap"] = "161416"
		else:
			look["hat"] = "muetze" if roll.call(12) < float(d["cap_chance"]) else ""
			look["cap"] = Color.html(coat).darkened(0.4).to_html(false)
	var key := ""
	match kind:
		BS.NPCKind.BOUND: key = "bound_hof" if hof else "bound_rat"
		BS.NPCKind.WATCHMAN: key = "watchman"
		BS.NPCKind.LICHTWACHE: key = "lichtwache"
		BS.NPCKind.LAMPLIGHTER: key = "lamplighter"
		BS.NPCKind.PHOTOGRAPHER: key = "photographer"
		BS.NPCKind.VAMPIRE: key = "vampire"
		BS.NPCKind.BEGGAR:
			look["coat"] = Color.html(coat).darkened(0.3).to_html(false)
			if look["hat"] == "hut":
				look["hat"] = ""
	if not key.is_empty():
		var fixed: Dictionary = (d["kinds"] as Dictionary)[key]
		look.merge(fixed, true)
		if fixed.has("dress") and not bool(fixed["dress"]):
			look["shawl"] = false
			look["long_hair"] = false
	# Graue Haare gehoeren zum alten Gesicht (UE: MannAlt/FrauAlt)
	look["face"] = 3 if look["hair"] == d["hair_grey"] else int(float(roll.call(13)) * 3.0) % 3
	return look

## Figur nach einer Aussehensbeschreibung aufbauen.
func setup_look(look: Dictionary) -> void:
	female = bool(look["dress"])
	setup(Color.html(look["coat"]), Color.html(look["pants"]), Color.html(look["skin"]), Color.html(look["hair"]),
		Color.html(look["accent"]), float(look["height"]))
	tint_part("figur", "shirt_color", Color.html(look["shirt"]))
	set_part_visible("schoss", bool(look["long_coat"]))
	var hat: String = look["hat"]
	if not hat.is_empty():
		set_part_visible(hat, true)
		tint_part(hat, "coat_color", Color.html(look.get("cap", "161416")))
	if bool(look["shawl"]):
		set_part_visible("tuch", true)
		tint_part("tuch", "coat_color", Color.html(look["coat"]).lightened(0.2))
	set_part_visible("langhaar", bool(look["long_hair"]))
	if not String(look["band"]).is_empty():
		set_part_visible("binde", true)
		tint_part("binde", "accent_color", Color.html(look["band"]))
	var head := "kopf%d" % int(look.get("face", 0))
	if head != "kopf0":
		set_part_visible("kopf0", false)
		set_part_visible(head, true)
	if not String(look["eyes"]).is_empty():
		tint_part(head, "eye_glow", Color.html(look["eyes"]))

## Faerbt ein einzelnes Teil.
func tint_part(part: String, parameter: String, color: Color) -> void:
	var node := _model.find_child(part, true, false) as MeshInstance3D
	if node != null:
		node.set_instance_shader_parameter(parameter, color)

## Gibt es die Modelle?
static func available() -> bool:
	return ResourceLoader.exists(MODELS[false]) and ResourceLoader.exists(MODELS[true])

## Stoffgewebe und Koernung aus Rauschen, einmal fuer alle Figuren.
static func _shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		for spec: Array in [["weave", true, 0.09], ["grain", false, 0.045]]:
			var tex := NoiseTexture2D.new()
			tex.width = 256
			tex.height = 256
			tex.seamless = true
			tex.as_normal_map = spec[1]
			tex.bump_strength = 3.0
			var noise := FastNoiseLite.new()
			noise.frequency = spec[2]
			noise.seed = 1843
			tex.noise = noise
			_material.set_shader_parameter(spec[0], tex)
		_material.set_shader_parameter("cloth", load("res://assets/textures/figuren/stoff.png"))
		for gender: String in ["m", "f"]:
			_material.set_shader_parameter("face_" + gender, load("res://assets/textures/faces/face_%s.png" % gender))
	return _material

func setup(coat: Color, pants: Color, skin: Color, hair: Color, accent: Color, height: float = 1.0, long_hair: bool = false) -> void:
	female = female or long_hair
	scale = Vector3.ONE * height
	_model = (load(MODELS[female] if model_path.is_empty() else model_path) as PackedScene).instantiate()
	add_child(_model)
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 90.0
		mi.material_override = _shared_material()
		mi.set_instance_shader_parameter("coat_color", coat)
		mi.set_instance_shader_parameter("pants_color", pants)
		mi.set_instance_shader_parameter("skin_color", skin)
		mi.set_instance_shader_parameter("hair_color", hair)
		mi.set_instance_shader_parameter("accent_color", accent)
		_meshes.append(mi)
	for part: String in PARTS:
		set_part_visible(part, part == "schoss" or part == "kopf0")
	_hand = BoneAttachment3D.new()
	_skel.add_child(_hand)
	_hand.bone_name = _bone_name("hand.R")
	# Der Knochen beginnt am Handgelenk; die Waffe liegt in der Handflaeche
	_palm = Node3D.new()
	_palm.position = Vector3(0, 0.06, 0)
	_hand.add_child(_palm)

## Schaltbare Teile: "hut".
func set_part_visible(part: String, on: bool) -> void:
	var node := _model.find_child(part, true, false) as Node3D
	if node != null:
		node.visible = on

func set_hidden_for_dash(on: bool) -> void:
	hidden_for_dash = on
	for mi in _meshes:
		mi.set_instance_shader_parameter("fade", 0.12 if on else 1.0)

func set_glow(c: Color) -> void:
	for mi in _meshes:
		mi.set_instance_shader_parameter("glow", c)

## Gibt der Figur ein Geraet in die Hand (tools/asset-pipeline/geraete.py).
func set_held(item: String) -> void:
	if _item != null:
		_item.queue_free()
		_item = null
	held = item
	if item.is_empty():
		return
	_item = prop(item)
	add_child(_item)

## Erzeugtes Geraet mit dem gemeinsamen Material.
static func prop(model: String) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _shared_material()
		mi.set_instance_shader_parameter("pants_color", Color8(92, 64, 40))
		mi.set_instance_shader_parameter("coat_color", Color8(16, 16, 20))
		mi.visibility_range_end = 70.0
	return node

## Das Geraet folgt der Hand, bleibt aber aufrecht.
func _place_item() -> void:
	if _item == null or not _skel.is_inside_tree():
		return
	var bone := _bone("fingers.R" if held in HELD_RIGHT else "fingers.L")
	_item.position = to_local(_skel.global_transform * _skel.get_bone_global_pose(bone).origin)
	# Der Schirm neigt sich ueber den Kopf
	_item.rotation.z = 0.2 if held == "schirm" else 0.0

## glTF ersetzt Punkte in Knochennamen beim Import.
func _bone_name(bone: String) -> String:
	if _skel.find_bone(bone) >= 0:
		return bone
	return bone.replace(".", "_")

func _bone(bone: String) -> int:
	return _skel.find_bone(_bone_name(bone))

## Dreht einen Knochen um Achsen des Modellraums, ausgehend von der Ruhelage.
func _turn(bone: String, x: float, y: float = 0.0, z: float = 0.0) -> void:
	var b: Array = _bones.get(bone, [])
	if b.is_empty():
		var i := _bone(bone)
		if i < 0:
			return
		var rest := _skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
		b = [i, rest, _skel.get_bone_rest(i).basis.get_rotation_quaternion() * rest.inverse()]
		_bones[bone] = b
	_skel.set_bone_pose_rotation(b[0], (b[2] as Quaternion) * Quaternion.from_euler(Vector3(x, y, z)) * (b[1] as Quaternion))

## Sekunden zwischen zwei Haltungen je nach Abstand zur Kamera; < 0 = zu weit, gar nicht.
static func pose_interval(distance: float) -> float:
	if distance > 75.0:
		return -1.0
	return 0.0 if distance < 18.0 else (0.05 if distance < 35.0 else 0.12)

func animate(dt: float, attack: bool, dazed: bool, down: bool, twist_deg: float) -> void:
	if _skel == null:
		return
	var first := _last_pos == Vector3.INF
	var owner_node := get_parent() as Node3D
	var here := owner_node.global_position if owner_node != null and owner_node.is_inside_tree() else position
	if _last_pos != Vector3.INF and dt > 0.0:
		var moved := Vector2(here.x - _last_pos.x, here.z - _last_pos.z).length() / dt
		_speed = lerpf(_speed, moved if moved < 20.0 else 0.0, minf(1.0, dt * 10.0))
	_last_pos = here
	if not down and not carried and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		var interval := pose_interval(cam.global_position.distance_to(here)) if cam != null else 0.0
		if interval < 0.0:
			return
		_skip += dt
		if _skip < interval:
			return
		dt = _skip
		_skip = 0.0
	if _item != null:
		_item.visible = not (down or carrying or drinking or bitten)
	_guard_w = move_toward(_guard_w, 1.0 if guard else 0.0, dt * 9.0)
	_drink_w = move_toward(_drink_w, 1.0 if drinking else 0.0, dt * 5.0)
	_aim_w = move_toward(_aim_w, 1.0 if gun_aim else 0.0, dt * 8.0)
	_load_w = move_toward(_load_w, 1.0 if gun_load else 0.0, dt * 5.0)
	_bitten_w = move_toward(_bitten_w, 1.0 if bitten else 0.0, dt * 4.0)
	_flinch = move_toward(_flinch, 0.0, dt * 3.5)
	if carried:
		_fall = 1.0
		pose_carried()
		return
	# Umfallen und Aufstehen; wer schon am Boden auftaucht, liegt sofort
	if first and down:
		_fall = 1.0
	_fall = move_toward(_fall, 1.0 if down else 0.0, dt / (FALL_S if down else RISE_S))
	if _fall > 0.0:
		pose_fall(_fall)
		return
	position = Vector3.ZERO
	if sitting:
		rotation = Vector3.ZERO
		pose_sit(Time.get_ticks_msec() * 0.001)
		return
	var t := Time.get_ticks_msec() * 0.001
	rotation = Vector3(0, 0, sin(t * 9.0) * 0.12 if dazed else 0.0)
	var run := clampf((_speed - 2.2) / 2.0, 0.0, 1.0)
	_phase = fmod(_phase + dt * _speed / lerpf(STRIDE_WALK, STRIDE_RUN, run) * TAU, TAU)
	_attack = move_toward(_attack, 1.0 if attack else 0.0, dt * (12.0 if attack else 5.0))
	_attack_t = _attack_t + dt if attack else (_attack_t if _attack > 0.0 else 0.0)
	pose(_phase, clampf(_speed / 1.2, 0.0, 1.0), run, _attack, deg_to_rad(twist_deg), t, _attack_t)

## Zusammenbrechen: erst knicken die Knie, dann kippt der Koerper nach hinten.
func pose_fall(w: float) -> void:
	var tip := smoothstep(0.2, 1.0, w)
	tip *= tip
	rotation = Vector3(deg_to_rad(-88.0) * tip, 0, 0)
	position = Vector3(0, 0.14 * tip, 0)
	pose_down(smoothstep(0.0, 0.7, w))
	var buckle := sin(minf(w, 1.0) * PI)
	var bend := 0.3 if wears_skirt() else 1.0
	_model.position.y = -0.18 * bend * buckle * (1.0 - tip)
	for s: String in ["L", "R"]:
		var thigh := 0.8 * bend * buckle + (0.22 if s == "L" else 0.04) * w
		_turn("thigh." + s, thigh)
		_turn("shin." + s, -1.4 * bend * buckle - (0.55 if s == "L" else 0.10) * w * bend)
		_turn("skirt.F" + s, maxf(thigh, 0.0))

## Ueber der Schulter: Bauch nach unten, Kopf und Arme hinter dem Traeger, Beine davor.
func pose_carried() -> void:
	var b := Basis(Vector3.RIGHT, deg_to_rad(142.0)) * Basis(Vector3.UP, PI)
	_model.position = Vector3.ZERO
	transform = Transform3D(b.scaled_local(scale), SHOULDER - b * (HIP * scale))
	for side: Array in [["L", -1.0], ["R", 1.0]]:
		var s: String = side[0]
		var out: float = side[1]
		_turn("thigh." + s, 2.4, 0.0, out * 0.03)
		_turn("shin." + s, -0.25)
		_turn("foot." + s, -0.4)
		_turn("upperarm." + s, 2.35 + out * 0.08, 0.0, out * 0.12)
		_turn("forearm." + s, 0.15)
		_turn("fingers." + s, 0.0, 0.0, -out * 0.3)
		_turn("skirt.F" + s, 2.45)
		_turn("skirt.B" + s, 2.4)
	_turn("hips", 0.0)
	_turn("spine", 0.12)
	_turn("chest", 0.08)
	_turn("head", 0.2, 0.3)

## Sitzen: Oberschenkel waagerecht, Unterschenkel hinab, Haende im Schoss.
func pose_sit(t: float = 0.0) -> void:
	_model.position.y = -0.43
	var breathe := sin(t * 1.5)
	for side: Array in [["L", -1.0], ["R", 1.0]]:
		var s: String = side[0]
		var out: float = side[1]
		_turn("thigh." + s, 1.50, 0.0, out * 0.06)
		_turn("shin." + s, -1.48)
		_turn("foot." + s, 0.0)
		_turn("upperarm." + s, 0.42 + breathe * 0.01, 0.0, out * (0.12 if wears_skirt() else 0.08))
		_turn("forearm." + s, 0.85)
		_turn("fingers." + s, 0.0, 0.0, -out * 0.5)
		_turn("skirt.F" + s, 1.35)
		_turn("skirt.B" + s, 0.25)
	_turn("hips", 0.0)
	_turn("spine", -0.04 + breathe * 0.008)
	_turn("chest", breathe * 0.012)
	_turn("head", lerpf(0.02, 0.5, _bitten_w), sin(t * 0.27) * 0.25 * (1.0 - _bitten_w), 0.4 * _bitten_w)

## Zusammengesackt: Glieder locker, Knie angewinkelt, Kopf zur Seite.
func pose_down(w: float = 1.0) -> void:
	_model.position.y = 0.0
	_turn("thigh.L", 0.22 * w, 0.0, -0.10 * w)
	_turn("shin.L", -0.55 * w)
	_turn("thigh.R", 0.04 * w, 0.0, 0.14 * w)
	_turn("shin.R", -0.10 * w)
	_turn("upperarm.L", 0.12 * w, 0.0, -0.55 * w)
	_turn("forearm.L", 0.5 * w)
	_turn("upperarm.R", -0.05 * w, 0.0, 0.35 * w)
	_turn("forearm.R", 0.2 * w)
	_turn("fingers.L", 0.0, 0.0, 0.4 * w)
	_turn("fingers.R", 0.0, 0.0, -0.4 * w)
	_turn("spine", 0.0, 0.08 * w)
	_turn("chest", -0.04 * w)
	_turn("head", 0.05 * w, 0.6 * w)
	for tag: String in ["FL", "FR", "BL", "BR"]:
		_turn("skirt." + tag, 0.0)

## Haltung: phase = Gangperiode, walk/run/attack = Anteile 0..1, strike_t = Sekunden seit Schlagbeginn.
func pose(phase: float, walk: float, run: float, attack: float, twist: float = 0.0, t: float = 0.0,
		strike_t: float = 1.0) -> void:
	var breathe := sin(t * 1.7) * (1.0 - walk)
	var swing := lerpf(0.5, 0.85, run) * walk * (0.7 if wears_skirt() else 1.0)
	# Schlag: ausholen (bis 0,14 s), dann durchziehen
	var strike := smoothstep(0.12, 0.26, strike_t)
	for side: Array in [["L", 0.0, -1.0], ["R", PI, 1.0]]:
		var s: String = side[0]
		var p: float = phase + side[1]
		var out: float = side[2]
		var leg := sin(p) * swing
		# Knie beugt beim Vorschwingen
		var knee := -(maxf(0.0, cos(p)) * lerpf(0.9, 1.7, run) * (0.45 if wears_skirt() else 1.0) + 0.05) * walk
		# Stand: ein Bein traegt, das andere ist locker; Fuesse leicht nach aussen
		var idle := 1.0 - walk
		var loose := idle * float((s == "L") == (get_instance_id() % 2 == 0))
		_turn("thigh." + s, leg + 0.05 * loose, 0.0, out * 0.035 * loose)
		_turn("shin." + s, knee - 0.11 * loose)
		_turn("foot." + s, -(leg + knee) * 0.5 + 0.06 * loose, -out * 0.16 * idle)
		# Schoesse folgen dem Bein, wehen beim Laufen nach hinten und wippen im Schritt
		var flutter := sin(phase * 2.0 + out) * 0.05 * walk
		_turn("skirt.F" + s, maxf(leg, 0.0) * 0.95 + minf(leg, 0.0) * 0.15 + flutter * 0.5, 0.0, out * 0.04 * run)
		_turn("skirt.B" + s, minf(leg, 0.0) * 0.95 + maxf(leg, 0.0) * 0.15 - SKIRT_DRAG * walk - flutter - 0.34 * run,
			0.0, out * 0.08 * run)
		var arm := -sin(p) * swing * lerpf(0.7, 1.0, run)
		var elbow := lerpf(0.30, 1.45, run) + maxf(0.0, -sin(p)) * 0.25 * walk
		var spread := out * ((0.05 if wears_skirt() else lerpf(-0.11, 0.04, run)) + breathe * 0.008)
		var grip := lerpf(0.35, 1.0, run)
		if attack > 0.0:
			if s == "R":
				arm = lerpf(arm, lerpf(-0.7, 1.55, strike), attack)
				elbow = lerpf(elbow, lerpf(1.9, 0.25, strike), attack)
				spread = lerpf(spread, lerpf(0.55, -0.15, strike), attack)
				grip = lerpf(grip, 1.45, attack)
			else:
				arm = lerpf(arm, lerpf(0.9, 0.35, strike), attack)
				elbow = lerpf(elbow, 1.6, attack)
				grip = lerpf(grip, 1.45, attack)
		# Arm mit Geraet schwingt nicht mit
		if held != "" and attack <= 0.0 and s == ("R" if held in HELD_RIGHT else "L"):
			arm = 0.45 if held == "schirm" else (0.3 if held in ["stange", "blendlaterne"] else 0.06)
			elbow = 1.75 if held == "schirm" else (1.0 if held in ["stange", "blendlaterne"] else 0.2)
			spread = out * 0.16
			grip = 1.4
		# Deckung: beide Unterarme vor Gesicht und Brust
		arm = lerpf(arm, 1.05 if s == "R" else 0.85, _guard_w)
		elbow = lerpf(elbow, 1.75, _guard_w)
		spread = lerpf(spread, -out * 0.22, _guard_w)
		grip = lerpf(grip, 1.45, maxf(_guard_w, _drink_w))
		# Anschlag: rechter Arm gestreckt; Laden: beide Haende vor dem Bauch
		if s == "R":
			arm = lerpf(arm, 1.5, _aim_w)
			elbow = lerpf(elbow, 0.1, _aim_w)
		arm = lerpf(arm, 0.0 if s == "R" else 0.15, _load_w)
		elbow = lerpf(elbow, 1.2 if s == "R" else 1.45, _load_w)
		spread = lerpf(spread, -out * 0.6, _load_w)
		grip = lerpf(grip, 1.45, maxf(_aim_w, _load_w))
		# Trinken: das Opfer mit beiden Armen umfassen
		arm = lerpf(arm, DRINK_POSE[0], _drink_w)
		elbow = lerpf(elbow, DRINK_POSE[1], _drink_w)
		spread = lerpf(spread, -out * DRINK_POSE[2], _drink_w)
		# Gebissen: Arme haengen schlaff, Knie geben nach
		arm = lerpf(arm, -0.12, _bitten_w)
		elbow = lerpf(elbow, 0.25, _bitten_w)
		grip = lerpf(grip, 0.2, _bitten_w)
		arm += 0.5 * _flinch
		spread += out * 0.35 * _flinch
		# Leiche auf der rechten Schulter festhalten
		if carrying and s == "R":
			# Hand vor der Brust an den Beinen der Leiche
			arm = CARRY_ARM.x
			elbow = CARRY_ARM.y
			spread = CARRY_ARM.z
			grip = 1.2
		if _bitten_w > 0.0:
			_turn("thigh." + s, lerpf(leg, 0.18, _bitten_w))
			_turn("shin." + s, lerpf(knee, -0.36, _bitten_w))
		_turn("upperarm." + s, arm, 0.0, spread)
		_turn("forearm." + s, elbow)
		_turn("fingers." + s, 0.0, 0.0, -out * grip)
		_turn("thumb." + s, -grip * 0.3, 0.0, -out * grip * 0.35)
	var body_turn := lerpf(-0.45, 0.4, strike) * attack
	_turn("hips", 0.0, sin(phase) * 0.08 * walk + body_turn * 0.3)
	var lean := DRINK_POSE[3] * _drink_w + 0.16 * _bitten_w + 0.3 * _flinch - 0.1 * _guard_w
	_turn("spine", -0.05 * walk - 0.22 * run - 0.12 * attack * strike + breathe * 0.012 + lean,
		twist * 0.5 - sin(phase) * 0.08 * walk + body_turn * 0.4)
	_turn("chest", breathe * 0.015, twist * 0.5 + body_turn * 0.4)
	_turn("head", 0.05 * run + DRINK_POSE[4] * _drink_w + 0.45 * _bitten_w + 0.28 * _flinch - 0.12 * _guard_w,
		sin(t * 0.31) * 0.12 * (1.0 - walk) * (1.0 - _bitten_w) - body_turn * 0.8, 0.4 * _bitten_w - 0.18 * _drink_w)
	var bob := (absf(cos(phase)) - 0.6) * lerpf(0.035, 0.08, run) * walk
	_model.position.y = bob
	_model.position.z = -DRINK_STEP * _drink_w * float(embrace)
	_place_item()

func hand_world() -> Vector3:
	return _palm.global_position if _palm.is_inside_tree() else Vector3.ZERO
