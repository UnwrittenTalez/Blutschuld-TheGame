class_name BSCharacter
extends CharacterBody3D
## Gemeinsame Basis fuer Spielfigur und NPCs (Port von UE BSCharacterBase).
## Spiellogik rechnet wie UE in Grundriss-Zentimetern: X = Norden, Y = Osten.
## Godot: x = Osten, z = Sueden, Meter.

var health := 100.0
var max_health := 100.0
var director: NightDirector
var game: GameState

## Godot-Weltposition (m) -> Grundriss (cm).
static func to_2d(p: Vector3) -> Vector2:
	return Vector2(-p.z * 100.0, p.x * 100.0)

## Grundriss-Richtung -> Godot-Richtung (waagerecht, normiert).
static func dir_3d(d: Vector2) -> Vector3:
	return Vector3(d.y, 0.0, -d.x).normalized()

## Godot-Richtung -> Grundriss-Richtung.
static func dir_2d(d: Vector3) -> Vector2:
	return Vector2(-d.z, d.x).normalized()

func _enter_tree() -> void:
	if director == null:
		director = get_node_or_null("/root/Director") as NightDirector
	if game == null:
		game = get_node_or_null("/root/Game") as GameState

## Position im Grundriss (cm).
func pos2d() -> Vector2:
	return to_2d(global_position)

## Blickrichtung im Grundriss (UE GetActorForwardVector, waagerecht).
func facing2d() -> Vector2:
	return dir_2d(-global_transform.basis.z)

## Waagerechte Geschwindigkeit in cm/s.
func speed2d() -> float:
	return Vector2(velocity.x, velocity.z).length() * 100.0

## Blickrichtung setzen: Gierwinkel wie in UE (Grad, 0 = Norden, 90 = Osten).
func set_yaw_ue(yaw_deg: float) -> void:
	rotation = Vector3(0.0, -deg_to_rad(yaw_deg), 0.0)

## Gierwinkel wie in UE (Grad).
func yaw_ue() -> float:
	return -rad_to_deg(rotation.y)

## Zur Grundriss-Richtung drehen.
func face_2d(d: Vector2) -> void:
	if d.length_squared() > 1e-6:
		set_yaw_ue(rad_to_deg(atan2(d.y, d.x)))

## Auf eine Grundriss-Position setzen (Hoehe bleibt).
func place_2d(p: Vector2) -> void:
	var h := global_position.y
	global_position = WorldLayout.to_3d(p, h * 100.0)

## Stoss wie UE LaunchCharacter (cm/s im Grundriss, xy ersetzt die Geschwindigkeit).
func launch_2d(v: Vector2, up_cm: float = 0.0) -> void:
	var d := Vector3(v.y, 0.0, -v.x) * 0.01
	velocity.x = d.x
	velocity.z = d.z
	if up_cm > 0.0:
		velocity.y = up_cm * 0.01
