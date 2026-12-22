class_name TerrainBuilder
extends RefCounted
## Gelaende mit Terrain3D. Die Hoehendaten werden einmal berechnet (tools/build_terrain.gd) und geladen.

const DATA_DIR := "res://assets/terrain"
const FOREST_PATH := "res://assets/terrain/wald.bin"
const SPACING := 8.0
const SIZE := 1536
const TEXTURES := ["Grass", "Dirt", "Leaves"]

## Erzeugt den Terrain3D-Knoten samt Texturen; Daten muessen in DATA_DIR liegen.
static func create() -> Terrain3D:
	var t := Terrain3D.new()
	t.name = "Gelaende"
	t.free_editor_textures = false
	t.vertex_spacing = SPACING
	t.region_size = 512
	t.assets = _assets()
	t.material = Terrain3DMaterial.new()
	t.material.world_background = 0
	return t

static func _assets() -> Terrain3DAssets:
	var assets := Terrain3DAssets.new()
	for i in TEXTURES.size():
		var ta := Terrain3DTextureAsset.new()
		ta.id = i
		ta.name = TEXTURES[i]
		ta.albedo_texture = _packed(TEXTURES[i], false)
		ta.normal_texture = _packed(TEXTURES[i], true)
		ta.uv_scale = 0.25
		ta.albedo_color = Color(0.7, 0.72, 0.66) if i == 0 else Color(0.8, 0.78, 0.74)
		assets.set_texture_asset(i, ta)
	return assets

## Albedo+Hoehe bzw. Normale+Rauheit, wie Terrain3D sie erwartet.
static func _packed(set_name: String, normal: bool) -> ImageTexture:
	var base := "res://assets/textures/T_BS_%s_" % set_name
	var rgb := _image(base + ("N.png" if normal else "A.png"))
	rgb.convert(Image.FORMAT_RGBA8)
	rgb.resize(1024, 1024)
	var data := rgb.get_data()
	if normal:
		var orm := _image(base + "ORM.png")
		orm.convert(Image.FORMAT_RGBA8)
		orm.resize(1024, 1024)
		var o := orm.get_data()
		for i in range(0, data.size(), 4):
			data[i + 1] = 255 - data[i + 1]
			data[i + 3] = o[i + 1]
	else:
		for i in range(0, data.size(), 4):
			data[i + 3] = data[i + 1]
	var img := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Bild einer importierten Textur (funktioniert auch im exportierten Spiel).
static func _image(path: String) -> Image:
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	return img

## Ecke des Hoehenbilds in Godot-Metern (auf das Raster ausgerichtet).
static func origin(heights: TerrainHeight) -> Vector3:
	var c := WorldLayout.to_3d(heights.center)
	return Vector3(snappedf(c.x, SPACING) - SIZE * SPACING * 0.5, 0.0, snappedf(c.z, SPACING) - SIZE * SPACING * 0.5)

## Leine ausserhalb der Stadt als Wasserflaechen.
static func build_river(heights: TerrainHeight, parent: Node3D, material: Material) -> void:
	for s in heights.river:
		var d: Vector2 = s.b - s.a
		var length := d.length()
		var front: float = 0.0 if s.city else s.half
		var total: float = length + front + s.half
		var m: Vector2 = s.a + d / length * (total * 0.5 - front)
		var mesh := BoxMesh.new()
		mesh.size = Vector3((s.half * 2.0 + (0.0 if s.city else 600.0)) * 0.01, 0.016, total * 0.01)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.position = WorldLayout.to_3d(m, -3.0)
		node.rotation.y = -atan2(d.y, d.x)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

## Wald aus der vorberechneten Liste (tools/build_terrain.gd).
static func build_forest(parent: Node3D) -> void:
	var file := FileAccess.open_compressed(FOREST_PATH, FileAccess.READ)
	if file == null:
		return
	var tiles: Dictionary = file.get_var()
	var mesh := _crown_mesh()
	var colors := [Color(0.16, 0.12, 0.05), Color(0.14, 0.08, 0.04), Color(0.08, 0.1, 0.05), Color(0.11, 0.09, 0.05)]
	for list: PackedFloat32Array in tiles.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size() / 6
		for n in mm.instance_count:
			var at := n * 6
			var basis := Basis(Vector3.UP, list[at + 4]) * Basis.from_scale(Vector3.ONE * list[at + 3])
			mm.set_instance_transform(n, Transform3D(basis, Vector3(list[at], list[at + 1], list[at + 2])))
			mm.set_instance_color(n, colors[int(list[at + 5])])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

## Sparsame Krone (zwei abgeflachte Vielflaechner und ein Stamm), Ursprung am Fuss.
static func _crown_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 7
	sphere.rings = 3
	sphere.radius = 1.0
	sphere.height = 2.0
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.25
	trunk.bottom_radius = 0.35
	trunk.height = 4.0
	trunk.radial_segments = 5
	trunk.rings = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(3.8, 3.6, 3.8)), Vector3(0, 6.0, 0)))
	st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(2.6, 3.0, 2.6)), Vector3(0.8, 8.8, 0.5)))
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 2.0, 0)))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	return mesh
