class_name Breakables
extends Node3D
## Zerbrechliches der Stadt (Port von UE World/BSBreakable): Kisten mit Sack und Fass daneben, Zaunfelder.
## Heil sind Kisten, Faesser und Saecke Jolt-Koerper; ein Schlag oder der Schattenschritt zerlegt sie in Truemmer.

enum Kind { CRATE, BARREL, FENCE, SACK }

## Physik-Ebene der Truemmer: nur gegen die Welt, Figuren laufen hindurch.
const DEBRIS_LAYER := 1 << 7
const DATA := "res://data/breakables.json"

## Ein zerbrechliches Stueck.
class Item:
	extends RefCounted
	var kind: int
	## Aussenmasse in m (x, Hoehe, z).
	var size: Vector3
	var body: PhysicsBody3D
	var broken := false
	var debris: Array[RigidBody3D] = []
	var age := 0.0

var items: Array[Item] = []
var particles: Particles
var tuning := {}
var _materials := {}
var _meshes := {}

var _base := WorldMaterials.new()

func _init() -> void:
	name = "Zerbrechliches"
	tuning = JSON.parse_string(FileAccess.get_file_as_string(DATA))

## Gehoert dieses Hindernis des Grundrisses hierher (dann baut die Welt es nicht fest ein)?
static func handles(b: WorldLayout.Box) -> bool:
	return b.kind == WorldLayout.Kind.CRATE or (b.kind == WorldLayout.Kind.FENCE and b.height <= 170.0)

## Alle Stuecke aus dem Grundriss aufstellen. ground = Bodenhoehe (cm) je Punkt.
func build(layout: WorldLayout, ground: Callable) -> void:
	for b in layout.boxes:
		if not handles(b):
			continue
		var c := b.r.get_center()
		if b.kind == WorldLayout.Kind.FENCE:
			_fence(b, ground)
			continue
		var z: float = ground.call(c)
		add_item(Kind.CRATE, c, z, BuildingBuilder.hash01(int(c.x)) * 40.0, Vector3(90, 90, 80))
		if BuildingBuilder.hash01(int(c.y)) < 0.5:
			add_item(Kind.CRATE, c + Vector2(6, -4), z + 81.0, BuildingBuilder.hash01(int(c.y)) * 90.0, Vector3(66, 66, 62))
		if BuildingBuilder.hash01(int(c.x + c.y)) < 0.6:
			add_item(Kind.SACK, c + Vector2(-78, 40), z, BuildingBuilder.hash01(int(c.x * 2)) * 60.0, Vector3(50, 40, 70))
		if BuildingBuilder.hash01(int(c.x * 3 + 7)) < 0.5:
			add_item(Kind.BARREL, c + Vector2(22, 86), z, 0.0, Vector3(58, 58, 88))

func _fence(b: WorldLayout.Box, ground: Callable) -> void:
	var along_x := b.r.size.x >= b.r.size.y
	var length := b.r.size.x if along_x else b.r.size.y
	var n := maxi(1, roundi(length / 230.0))
	var seg := length / n
	var thick := clampf(b.r.size.y if along_x else b.r.size.x, 6.0, 12.0)
	for i in n:
		var t := -length * 0.5 + (i + 0.5) * seg
		var p := b.r.get_center() + (Vector2(t, 0) if along_x else Vector2(0, t))
		# lokale y-Achse = Zaunrichtung
		add_item(Kind.FENCE, p, ground.call(p), 90.0 if along_x else 0.0, Vector3(thick, seg - 6.0, b.height))

## Stueck aufstellen; size = (Tiefe, Breite, Hoehe) in cm, p/z = Fusspunkt.
func add_item(kind: int, p: Vector2, z: float, yaw: float, size: Vector3) -> Item:
	var it := Item.new()
	it.kind = kind
	it.size = Vector3(size.y, size.z, size.x) * 0.01
	var body: PhysicsBody3D
	if kind == Kind.FENCE:
		body = StaticBody3D.new()
	else:
		var rb := RigidBody3D.new()
		rb.mass = float(tuning.mass[Kind.keys()[kind]])
		rb.linear_damp = 0.4
		rb.angular_damp = 0.8
		rb.sleeping = true
		body = rb
	body.position = WorldLayout.to_3d(p, z + size.z * 0.5)
	body.rotation.y = -deg_to_rad(yaw)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = it.size
	shape.shape = box
	body.add_child(shape)
	_dress(body, it)
	add_child(body)
	it.body = body
	items.append(it)
	return it

func _dress(body: Node3D, it: Item) -> void:
	var s := it.size
	match it.kind:
		Kind.CRATE:
			_piece(body, "box", "wood", Vector3.ZERO, s)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					_piece(body, "box", "dark", Vector3(sx * (s.x * 0.5 - 0.04), 0, sz * (s.z * 0.5 - 0.04)), Vector3(0.1, s.y + 0.02, 0.1))
			_piece(body, "box", "dark", Vector3.ZERO, Vector3(s.x + 0.03, s.y * 0.12, s.z + 0.03))
		Kind.BARREL:
			_piece(body, "barrel", "dark", Vector3.ZERO, s)
			for h: float in [-1.0, 1.0]:
				_piece(body, "hoop", "iron", Vector3(0, h * s.y * 0.32, 0), Vector3(s.x * 0.97, 0.05, s.z * 0.97))
			_piece(body, "cyl", "wood", Vector3(0, s.y * 0.5, 0), Vector3(s.x * 0.74, 0.02, s.z * 0.74))
		Kind.SACK:
			_piece(body, "sack", "sack", Vector3.ZERO, s)
			_piece(body, "cyl", "dark", Vector3(0, s.y * 0.37, 0), Vector3(s.x * 0.27, 0.04, s.z * 0.27))
		Kind.FENCE:
			var n := maxi(3, roundi(s.x / 0.14))
			for i in n:
				_piece(body, "box", "wood", Vector3(-s.x * 0.5 + (i + 0.5) * s.x / n, 0, 0), Vector3(s.x / n * 0.7, s.y, s.z))
			for r: float in [-1.0, 1.0]:
				_piece(body, "box", "dark", Vector3(0, r * s.y * 0.25, -s.z), Vector3(s.x, 0.1, s.z))

func _material(key: String) -> ShaderMaterial:
	if not _materials.has(key):
		var m := _base.get_material("iron" if key == "iron" else "plain").duplicate() as ShaderMaterial
		m.set_shader_parameter("tint", {"wood": Color8(112, 84, 56), "dark": Color8(82, 56, 36), "iron": Color8(34, 34, 34), "sack": Color8(118, 100, 70)}[key])
		_materials[key] = m
	return _materials[key]

## Ein Mesh je Form, damit Godot gleiche Teile gemeinsam zeichnet.
func _mesh(key: String) -> Mesh:
	if not _meshes.has(key):
		if key == "barrel":
			_meshes[key] = TurnedMesh.barrel()
		elif key == "sack":
			_meshes[key] = TurnedMesh.sack()
		elif key == "hoop":
			# offenes Band, sonst fliegt beim Zerbrechen eine volle Scheibe davon
			var band := CylinderMesh.new()
			band.top_radius = 0.5
			band.bottom_radius = 0.5
			band.height = 1.0
			band.radial_segments = 18
			band.rings = 0
			band.cap_top = false
			band.cap_bottom = false
			_meshes[key] = band
		elif key == "cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 14
			c.rings = 0
			_meshes[key] = c
		else:
			_meshes[key] = BoxMesh.new()
	return _meshes[key]

func _piece(parent: Node3D, mesh: String, mat: String, at: Vector3, size: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh(mesh)
	node.scale = size
	node.position = at
	node.material_override = _material(mat)
	node.visibility_range_end = 45.0
	parent.add_child(node)

## Zerlegt alles Heile im Umkreis (cm). Liefert die Mittelpunkte der zerbrochenen Stuecke.
func break_in_radius(p: Vector2, z: float, radius: float, push: Vector2, strength: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for it in items:
		if it.broken:
			continue
		var c := it.body.position
		var c2 := Vector2(-c.z, c.x) * 100.0
		if c2.distance_to(p) > radius + maxf(it.size.x, it.size.z) * 50.0 or absf(c.y * 100.0 - z) > 220.0:
			continue
		var dir := push.normalized() if push != Vector2.ZERO else (c2 - p).normalized()
		_break(it, Vector3(dir.y, 0.0, -dir.x), strength * 0.01)
		out.append(c)
	return out

## Anzahl fliegender oder liegender Truemmer.
func debris_count() -> int:
	var n := 0
	for it in items:
		n += it.debris.size()
	return n

func _break(it: Item, dir: Vector3, strength: float) -> void:
	it.broken = true
	var xf := it.body.transform
	it.body.queue_free()
	var budget := clampi(int(tuning.max_debris) - debris_count(), 4, 24)
	var s := it.size
	var add := func(mesh: String, mat: String, at: Vector3, size: Vector3, rot: Vector3, kg: float) -> void:
		if it.debris.size() >= budget:
			return
		var rb := RigidBody3D.new()
		rb.mass = kg
		rb.collision_layer = DEBRIS_LAYER
		rb.collision_mask = 1
		rb.transform = xf * Transform3D(Basis.from_euler(rot), at)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		rb.add_child(shape)
		_piece(rb, mesh, mat, Vector3.ZERO, size)
		var away := (xf.basis * at).normalized()
		rb.linear_velocity = dir * strength * randf_range(0.4, 1.0) + away * randf_range(1.2, 3.2) + Vector3.UP * randf_range(1.5, 3.8)
		rb.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		add_child(rb)
		it.debris.append(rb)
	var h := s * 0.5
	match it.kind:
		Kind.CRATE:
			for b: float in [-1.0, 1.0]:
				for sd: float in [-1.0, 1.0]:
					add.call("box", "wood", Vector3(sd * h.x, b * h.y * 0.5, 0), Vector3(0.03, s.y * 0.48, s.z), Vector3.ZERO, 3.0)
					add.call("box", "wood", Vector3(0, b * h.y * 0.5, sd * h.z), Vector3(s.x, s.y * 0.48, 0.03), Vector3.ZERO, 3.0)
					add.call("box", "wood", Vector3(b * h.x * 0.5, sd * h.y, 0), Vector3(s.x * 0.48, 0.03, s.z), Vector3.ZERO, 3.0)
			for i in 4:
				add.call("box", "dark", Vector3(randf_range(-h.x, h.x), randf_range(-h.y, h.y), randf_range(-h.z, h.z)),
					Vector3(0.08, s.y * 0.9, 0.08), Vector3(0, 0, randf_range(-0.7, 0.7)), 1.5)
		Kind.BARREL:
			const N := 10
			for i in N:
				var a := TAU * i / N
				add.call("box", "dark", Vector3(cos(a) * h.x, 0, sin(a) * h.x), Vector3(0.03, s.y, TAU * h.x / N * 0.95), Vector3(0, -a, 0), 2.5)
			for e: float in [-1.0, 1.0]:
				add.call("cyl", "wood", Vector3(0, e * h.y, 0), Vector3(s.x - 0.08, 0.03, s.z - 0.08), Vector3.ZERO, 3.0)
				add.call("cyl", "iron", Vector3(0, e * s.y * 0.32, 0), Vector3(s.x + 0.04, 0.06, s.z + 0.04), Vector3.ZERO, 4.0)
		Kind.FENCE:
			var n := maxi(3, roundi(s.x / 0.14))
			for i in n:
				var length := s.y * randf_range(0.45, 1.0)
				add.call("box", "wood", Vector3(-h.x + (i + 0.5) * s.x / n, length * 0.5 - h.y, 0), Vector3(s.x / n * 0.7, length, s.z), Vector3.ZERO, 1.5)
		Kind.SACK:
			for e: float in [-1.0, 1.0]:
				add.call("box", "sack", Vector3(e * s.x * 0.2, -s.y * 0.3, 0), Vector3(s.x * 0.5, s.y * 0.3, s.z), Vector3.ZERO, 10.0)
	if particles != null:
		particles.dust_cloud(xf.origin - Vector3(0, s.y * 0.3, 0), 1.6 if it.kind == Kind.SACK else 1.0)
		if it.kind != Kind.SACK:
			particles.splinters(xf.origin, dir * strength, 16)

## Truemmer versinken nach einer Weile im Boden.
func _physics_process(delta: float) -> void:
	for it in items:
		if not it.broken or it.debris.is_empty():
			continue
		it.age += delta
		var sink := it.age - float(tuning.debris_lifetime)
		if sink <= 0.0:
			continue
		for rb in it.debris:
			rb.freeze = true
			rb.collision_mask = 0
			rb.collision_layer = 0
			rb.position.y -= 0.25 * delta
		if sink > 2.5:
			for rb in it.debris:
				rb.queue_free()
			it.debris.clear()
