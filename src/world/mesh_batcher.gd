class_name MeshBatcher
extends RefCounted
## Sammelt tausende Bauteile und gibt sie als MultiMeshInstance3D je Gebiet und Material aus.
## Eingaben in UE-Koordinaten (cm; x = Norden, y = Osten, z = oben).

const CHUNK_M := 48.0

var materials: WorldMaterials
var _batches := {}
var _meshes := {}

func _init(world_materials: WorldMaterials) -> void:
	materials = world_materials
	_meshes["box"] = BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 14
	cyl.rings = 0
	_meshes["cyl"] = cyl
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 14
	sph.rings = 8
	_meshes["sphere"] = sph
	var prism := PrismMesh.new()
	prism.size = Vector3.ONE
	_meshes["prism"] = prism
	_meshes["quad"] = QuadMesh.new()
	_meshes["barrel"] = TurnedMesh.barrel()
	_meshes["sack"] = TurnedMesh.sack()
	_meshes["jug"] = TurnedMesh.jug()
	_meshes["pail"] = TurnedMesh.pail()
	_meshes["pump"] = TurnedMesh.pump()
	_meshes["leg"] = TurnedMesh.leg()
	_meshes["wheel"] = TurnedMesh.wheel()
	_meshes["casket"] = TurnedMesh.casket()
	_meshes["tray"] = TurnedMesh.tray()
	_meshes["twigs"] = TurnedMesh.twigs()

## Achsen (in UE-Koordinaten) zu einem UE-Rotator in Grad.
static func rot(pitch: float, yaw: float, roll: float = 0.0) -> Array:
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	var r := deg_to_rad(roll)
	var cp := cos(p)
	var sp := sin(p)
	var cy := cos(y)
	var sy := sin(y)
	var cr := cos(r)
	var sr := sin(r)
	return [
		Vector3(cp * cy, cp * sy, sp),
		Vector3(sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, -sr * cp),
		Vector3(-(cr * sp * cy + sr * sy), cy * sr - cr * sp * sy, cr * cp),
	]

## Achsen mit X entlang x_dir, Y moeglichst entlang y_hint.
static func basis_xy(x_dir: Vector3, y_hint: Vector3) -> Array:
	var x := x_dir.normalized()
	var y := (y_hint - x * y_hint.dot(x)).normalized()
	return [x, y, x.cross(y)]

static func _c(v: Vector3) -> Vector3:
	return Vector3(v.y, v.z, -v.x) * 0.01

## Fuegt ein Bauteil ein. size = Ausdehnung entlang der eigenen Achsen (cm), view_m > 0 blendet es in der Ferne aus.
func add(mesh: String, mat: String, center: Vector3, size: Vector3, color: Color, axes: Array = [], view_m: float = 0.0) -> void:
	var bx: Vector3
	var by: Vector3
	var bz: Vector3
	if axes.is_empty():
		bx = Vector3(size.y * 0.01, 0, 0)
		by = Vector3(0, size.z * 0.01, 0)
		bz = Vector3(0, 0, size.x * 0.01)
	else:
		bx = _c(axes[1]) * size.y
		by = _c(axes[2]) * size.z
		bz = -_c(axes[0]) * size.x
		if bx.cross(by).dot(bz) < 0.0:
			bz = -bz
	var origin := _c(center)
	var key := "%d|%d|%s|%s|%d" % [floori(origin.x / CHUNK_M), floori(origin.z / CHUNK_M), mesh, mat, int(view_m)]
	var b: Dictionary = _batches.get(key, {})
	if b.is_empty():
		b = {"mesh": mesh, "mat": mat, "view": view_m, "xf": [], "col": PackedColorArray()}
		_batches[key] = b
	b.xf.append(Transform3D(Basis(bx, by, bz), origin))
	b.col.append(color.srgb_to_linear())

## Quader.
func box(mat: String, center: Vector3, size: Vector3, color: Color, axes: Array = [], view_m: float = 0.0) -> void:
	add("box", mat, center, size, color, axes, view_m)

## Anzahl gesammelter Teile.
func count() -> int:
	var n := 0
	for b: Dictionary in _batches.values():
		n += b.xf.size()
	return n

## Erzeugt die MultiMesh-Knoten unter parent und leert den Speicher.
func commit(parent: Node3D) -> void:
	for b: Dictionary in _batches.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[b.mesh]
		mm.instance_count = b.xf.size()
		for i in b.xf.size():
			mm.set_instance_transform(i, b.xf[i])
			mm.set_instance_color(i, b.col[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = materials.get_material(b.mat)
		if b.view > 0.0:
			node.visibility_range_end = b.view
			node.visibility_range_end_margin = 10.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if b.view < 90.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if b.mat == "glow" or b.mat == "glass" or b.mat == "water":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	_batches.clear()
