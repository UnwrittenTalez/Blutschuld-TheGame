class_name PlaceholderBody
extends Node3D
## Figur aus Grundformen, bis die Meshy/Mesh2Motion-Modelle des Nutzers da sind
## (wie UE BSPuppetComponent ohne Modell). Zeigt Haltung, Taumeln und Unsichtbarkeit.

var _mats: Array[StandardMaterial3D] = []
var _torso: Node3D
var _hand_r: Node3D
var hidden_for_dash := false

## Aufbau: Mantel-, Hosen-, Haut-, Haar- und Akzentfarbe (Halstuch/Augen), Hoehenfaktor.
func setup(coat: Color, pants: Color, skin: Color, hair: Color, accent: Color, height: float = 1.0, long_hair: bool = false) -> void:
	scale = Vector3.ONE * height
	_torso = Node3D.new()
	add_child(_torso)
	_part(CapsuleMesh.new(), Vector3(0, 0.45, 0), Vector3(0.34, 0.9, 0.26), pants, self)
	_part(CapsuleMesh.new(), Vector3(0, 1.18, 0), Vector3(0.46, 0.78, 0.3), coat, _torso)
	_part(SphereMesh.new(), Vector3(0, 1.66, 0), Vector3(0.22, 0.25, 0.23), skin, _torso)
	_part(SphereMesh.new(), Vector3(0, 1.73, 0.02), Vector3(0.24, 0.17, 0.25), hair, _torso)
	if long_hair:
		_part(BoxMesh.new(), Vector3(0, 1.5, 0.1), Vector3(0.24, 0.32, 0.08), hair, _torso)
	_part(BoxMesh.new(), Vector3(0, 1.48, -0.02), Vector3(0.24, 0.06, 0.2), accent, _torso)
	for e in [-0.05, 0.05]:
		_part(SphereMesh.new(), Vector3(e, 1.67, -0.11), Vector3(0.03, 0.02, 0.02), accent, _torso, true)
	_part(CapsuleMesh.new(), Vector3(-0.29, 1.12, 0), Vector3(0.12, 0.62, 0.12), coat, _torso)
	_part(CapsuleMesh.new(), Vector3(0.29, 1.12, 0), Vector3(0.12, 0.62, 0.12), coat, _torso)
	_hand_r = Node3D.new()
	_hand_r.position = Vector3(0.29, 0.82, -0.06)
	_torso.add_child(_hand_r)

func _part(mesh: PrimitiveMesh, pos: Vector3, size: Vector3, color: Color, parent: Node3D, glow: bool = false) -> void:
	if mesh is CapsuleMesh:
		# Standardhoehe 2 m: auf 1 m bringen, damit size die wahre Ausdehnung ist
		(mesh as CapsuleMesh).height = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.visibility_range_end = 90.0
	parent.add_child(mi)
	_mats.append(m)

## Haltung je Bild: Vorbeugen beim Angriff, Wanken beim Taumeln, Liegen bei Bewusstlosigkeit.
func animate(_dt: float, attack: bool, dazed: bool, down: bool, twist_deg: float) -> void:
	if down:
		rotation = Vector3(deg_to_rad(-88.0), 0, 0)
		position = Vector3(0, 0.18, 0)
		return
	position = Vector3.ZERO
	var t := Time.get_ticks_msec() * 0.001
	var sway := sin(t * 9.0) * 0.12 if dazed else 0.0
	rotation = Vector3(0, 0, sway)
	_torso.rotation = Vector3(deg_to_rad(-14.0) if attack else 0.0, deg_to_rad(twist_deg), 0)

## Fuer Schattenschritt und Schattengestalt fast unsichtbar.
func set_hidden_for_dash(on: bool) -> void:
	hidden_for_dash = on
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if on else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color.a = 0.12 if on else 1.0

## Leuchten im Blutblick (Alpha 0 = aus).
func set_glow(c: Color) -> void:
	for m in _mats:
		m.emission_enabled = c.a > 0.0
		m.emission = c
		m.emission_energy_multiplier = 0.8

## Weltposition der rechten Hand (Waffengriff).
func hand_world() -> Vector3:
	return _hand_r.global_position
