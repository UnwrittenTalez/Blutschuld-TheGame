class_name WeaponVisual
## Sichtbares Waffenmodell aus Grundformen (UE BSWeapons::BuildMesh, Platzhalter-Zweig).
## Griff am Ursprung, Klinge entlang -Z (Godot-Vorwaerts). Masse in cm wie in UE.

const STEEL := Color(0.6, 0.61, 0.65)
const DARK_IRON := Color(0.1, 0.1, 0.11)
const WOOD := Color(0.12, 0.06, 0.03)
const WALNUT := Color(0.16, 0.08, 0.04)
const LEATHER := Color(0.07, 0.045, 0.03)
const BRASS := Color(0.62, 0.46, 0.2)

## Baut die Teile der Waffe unter parent.
static func build(parent: Node3D, w: Weapons.WeaponDef) -> void:
	match w.visual:
		1: # Stockdegen: Ebenholzschaft mit Silberknauf, schlanke Klinge
			_cyl(parent, Vector3(2, 0, 0), 3.0, 22.0, WOOD)
			_sph(parent, Vector3(-10, 0, 0), 4.6, STEEL)
			_box(parent, Vector3(55, 0, 0), Vector3(84, 1.1, 0.6), STEEL)
		2: # Kavalleriesaebel: Lederhilze, Messingbuegel, gekruemmte Klinge
			_cyl(parent, Vector3(0, 0, 0), 3.2, 14.0, LEATHER)
			_box(parent, Vector3(8, 0, -2), Vector3(2, 1.4, 9), BRASS)
			_box(parent, Vector3(0, 0, -6.5), Vector3(17, 1, 1.2), BRASS)
			_box(parent, Vector3(44, 0, 1.2), Vector3(70, 0.6, 3.2), STEEL, -2.0)
			_box(parent, Vector3(84, 0, 3.6), Vector3(14, 0.6, 2.4), STEEL, -9.0)
		3: # Dolch: Holzgriff, Parierstange, kurze Klinge
			_cyl(parent, Vector3(0, 0, 0), 2.8, 10.0, WOOD)
			_sph(parent, Vector3(-6, 0, 0), 3.2, BRASS)
			_box(parent, Vector3(6, 0, 0), Vector3(1.6, 8, 1.6), BRASS)
			_box(parent, Vector3(18, 0, 0), Vector3(22, 0.5, 2.6), STEEL)
		4: # Totschlaeger: Lederknute mit Bleikopf
			_cyl(parent, Vector3(14, 0, 0), 3.4, 30.0, LEATHER)
			_sph(parent, Vector3(31, 0, 0), 6.5, LEATHER)
		5: # Schmiedehammer: langer Eschenstiel, Eisenkopf quer
			_cyl(parent, Vector3(30, 0, 0), 3.6, 74.0, WOOD)
			_box(parent, Vector3(66, 0, 0), Vector3(10, 10, 22), DARK_IRON)
		6: # Perkussionspistole: Lauf, Schloss mit Hahn, Kolben
			_cyl(parent, Vector3(16, 0, 5), 2.4, 26.0, DARK_IRON)
			_box(parent, Vector3(3, 0, 3), Vector3(8, 2.4, 5), BRASS)
			_box(parent, Vector3(-1, 0, 7), Vector3(2, 1.2, 3), DARK_IRON, -30.0)
			_box(parent, Vector3(-5, 0, -3), Vector3(5, 2.8, 13), WALNUT, -28.0)
			_sph(parent, Vector3(-8, 0, -9), 4.0, BRASS)

## UE-Komponentenraum (X vor, Y rechts, Z hoch; cm) -> Godot-Teilraum (m, vor = -Z).
static func _p(v: Vector3) -> Vector3:
	return Vector3(v.y, v.z, -v.x) * 0.01

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 1.0 if (c == STEEL or c == BRASS or c == DARK_IRON) else 0.0
	m.roughness = 0.3 if m.metallic > 0.5 else 0.65
	return m

static func _add(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, size: Vector3, c: Color, pitch_deg: float = 0.0, along_x: bool = false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = _p(pos)
	var b := Basis.IDENTITY
	if along_x:
		b = Basis(Vector3.RIGHT, deg_to_rad(-90.0))   # Zylinderachse Y -> -Z (UE +X)
	b = Basis(Vector3.RIGHT, deg_to_rad(pitch_deg)) * b
	mi.basis = b.scaled_local(size)
	parent.add_child(mi)

static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, pitch_deg: float = 0.0) -> void:
	_add(parent, BoxMesh.new(), pos, Vector3(size.y, size.z, size.x) * 0.01, c, pitch_deg)

static func _cyl(parent: Node3D, pos: Vector3, dia: float, length: float, c: Color) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.5
	m.bottom_radius = 0.5
	m.height = 1.0
	_add(parent, m, pos, Vector3(dia, length, dia) * 0.01, c, 0.0, true)

static func _sph(parent: Node3D, pos: Vector3, dia: float, c: Color) -> void:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	_add(parent, m, pos, Vector3.ONE * dia * 0.01, c)
