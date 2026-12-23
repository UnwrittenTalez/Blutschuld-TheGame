class_name AnimalBody
extends Node3D
## Erzeugtes Tier (tools/asset-pipeline/tiere.py) mit Gang aus Skelettknochen. Vorn ist -Z.

const NAMES := ["ratte", "taube", "pferd", "katze", "hund"]
## Schrittlaenge (m) je Gangperiode.
const STRIDE := {"pferd": 1.7, "hund": 0.7, "katze": 0.45, "ratte": 0.22, "taube": 0.12}
const COATS := {"pferd": ["4a2e1c", "281e18", "78706a", "141212", "6e3a1e"], "hund": ["6a4a2a", "2a2420", "8a7a60"],
	"katze": ["26221f", "8a5a2c", "6c6a68"], "ratte": ["46382e", "3a3430"], "taube": ["73767e", "8a8a90", "5a5e66"]}

var animal := "ratte"
## Liegt tot oder betaeubt auf der Seite.
var down := false
## Im Geschirr senkt das Pferd den Kopf nicht.
var harnessed := false
var _model: Node3D
var _skel: Skeleton3D
var _phase := 0.0
var _speed := 0.0
var _last := Vector3.INF
var _t := 0.0
var _bones := {}
var _skip := 0.0

## Aufbau nach Art (BS.Animal-Reihenfolge) und Farbwahl aus der Nummer.
func setup(kind: int, uid: int) -> void:
	animal = NAMES[kind]
	_model = (load("res://assets/models/%s.glb" % animal) as PackedScene).instantiate()
	add_child(_model)
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0]
	var coats: Array = COATS[animal]
	var coat := Color.html(coats[int(BuildingBuilder.hash01(uid * 7 + 3) * coats.size()) % coats.size()])
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 120.0 if animal == "pferd" else 45.0
		mi.material_override = FigureBody._shared_material()
		mi.set_instance_shader_parameter("hair_color", coat)
		mi.set_instance_shader_parameter("pants_color", coat.darkened(0.55))
		mi.set_instance_shader_parameter("skin_color", Color.html("b08078"))
	_t = BuildingBuilder.hash01(uid * 5 + 1) * 20.0

func _process(dt: float) -> void:
	if _skel == null or dt <= 0.0:
		return
	var here := global_position
	if _last != Vector3.INF:
		var moved := Vector2(here.x - _last.x, here.z - _last.z).length() / dt
		_speed = lerpf(_speed, moved if moved < 20.0 else 0.0, minf(1.0, dt * 8.0))
	_last = here
	_t += dt
	_phase = fmod(_phase + dt * _speed / float(STRIDE[animal]) * TAU, TAU)
	var cam := get_viewport().get_camera_3d()
	var interval := FigureBody.pose_interval(cam.global_position.distance_to(here)) if cam != null else 0.0
	_skip += dt
	if interval < 0.0 or _skip < interval:
		return
	_skip = 0.0
	pose(_phase, clampf(_speed / 0.6, 0.0, 1.0), _speed, _t)

## Haltung: phase = Gangperiode, walk = Anteil 0..1, speed in m/s, t = Zeit fuers Stehen.
func pose(phase: float, walk: float, speed: float, t: float) -> void:
	_model.rotation.z = PI * 0.5 if down else 0.0
	_model.position.y = (0.3 if animal == "pferd" and not harnessed else 0.05) if down else 0.0
	if animal == "taube":
		_turn("head", -maxf(0.0, sin(t * 2.3)) * 0.5 * (1.0 - walk) + sin(phase * 2.0) * 0.3 * walk)
		return
	# Schritt: Viertakt; schneller Trab: diagonale Paare
	var trot := speed > 2.4 and animal == "pferd"
	var offsets := {"HL": 0.0, "FL": PI if trot else PI * 0.5, "HR": PI, "FR": 0.0 if trot else PI * 1.5}
	for leg: String in offsets:
		var p: float = phase + offsets[leg]
		var swing := sin(p) * (0.42 if trot else 0.32) * walk
		var lift := maxf(0.0, cos(p)) * walk
		var front := leg[0] == "F"
		_turn(leg + "0", swing)
		_turn(leg + "1", -lift * 1.1 if front else lift * 0.8)
		_turn(leg + "2", -lift * 0.8)
	# Im Stehen senkt das Tier ab und zu den Kopf
	var graze := smoothstep(0.55, 0.9, sin(t * 0.23)) * (1.0 - walk) if animal == "pferd" and not harnessed else 0.0
	_turn("neck", -graze * 1.15 + sin(phase * 2.0) * 0.05 * walk + sin(t * 0.8) * 0.02)
	_turn("head", graze * 0.35 + sin(phase * 2.0 + 1.0) * 0.04 * walk)
	_turn("tail", sin(t * 1.3) * 0.06, sin(t * 0.9) * 0.18)

## Leuchten im Blutblick (Alpha 0 = aus).
func set_glow(c: Color) -> void:
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("glow", c)

## Dreht einen Knochen um Achsen des Modellraums, ausgehend von der Ruhelage.
func _turn(bone: String, x: float, y: float = 0.0) -> void:
	var b: Array = _bones.get(bone, [])
	if b.is_empty():
		var i := _skel.find_bone(bone)
		if i < 0:
			return
		var rest := _skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
		b = [i, rest, _skel.get_bone_rest(i).basis.get_rotation_quaternion() * rest.inverse()]
		_bones[bone] = b
	_skel.set_bone_pose_rotation(b[0], (b[2] as Quaternion) * Quaternion.from_euler(Vector3(x, y, 0)) * (b[1] as Quaternion))
