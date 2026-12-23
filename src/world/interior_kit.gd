class_name InteriorKit
extends RefCounted
## Bauhelfer eines Raums: ein "Look" ist [Material des MeshBatcher, Farbe].

var batcher: MeshBatcher
var room: WorldLayout.Room
## Hoehe der Boden-Oberkante (cm).
var floor_z: float

func _init(mesh_batcher: MeshBatcher, rm: WorldLayout.Room, z: float) -> void:
	batcher = mesh_batcher
	room = rm
	floor_z = z

static func look(mat: String, col: Color) -> Array:
	return [mat, col]

## Teil am Grundriss-Punkt p, Mitte z ueber dem Boden.
func part(l: Array, p: Vector2, z: float, size: Vector3, axes: Array = [], mesh: String = "box") -> void:
	batcher.add(mesh, l[0], Vector3(p.x, p.y, z + floor_z), size, l[1], axes)
