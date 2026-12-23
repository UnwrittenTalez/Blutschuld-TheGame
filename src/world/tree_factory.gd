class_name TreeFactory
extends RefCounted
## Erzeugt Herbstbaeume (Stamm, Aeste, Blattkarten) zur Laufzeit, ersetzt BSMeshGen.

const LEAF_COLORS := [Color(0.62, 0.45, 0.13), Color(0.56, 0.29, 0.09), Color(0.43, 0.18, 0.08), Color(0.34, 0.25, 0.12), Color(0.27, 0.3, 0.13)]

var _leaf_tex: ImageTexture

## Blattbueschel mit Alpha als kleine Textur.
func leaf_texture() -> ImageTexture:
	if _leaf_tex:
		return _leaf_tex
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.0))
	var rng := UERandom.new(77)
	for i in 34:
		var c := Vector2(rng.frand_range(22, 106), rng.frand_range(22, 106))
		var dir := Vector2.from_angle(rng.frand_range(0.0, TAU))
		var length := rng.frand_range(11.0, 19.0)
		var shade := rng.frand_range(0.65, 1.0)
		for y in range(int(c.y - length), int(c.y + length) + 1):
			for x in range(int(c.x - length), int(c.x + length) + 1):
				var d := Vector2(x, y) - c
				var u := d.dot(dir) / length
				var v := d.dot(dir.orthogonal()) / (length * 0.55)
				if u * u + v * v <= 1.0 and x >= 0 and y >= 0 and x < 128 and y < 128:
					var k := shade * (0.8 if absf(v) < 0.08 else 1.0)
					img.set_pixel(x, y, Color(k, k, k, 1.0))
	img.generate_mipmaps()
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex

func _leaf_material(alpha_cut: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = leaf_texture()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = alpha_cut
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.18, 0.08)
	return m

static func _cylinder(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := axis.cross(side)
	for i in 8:
		var a0 := i * TAU / 8.0
		var a1 := (i + 1) * TAU / 8.0
		var n0 := side * cos(a0) + other * sin(a0)
		var n1 := side * cos(a1) + other * sin(a1)
		for v: Array in [[a + n0 * r0, n0], [b + n0 * r1, n0], [a + n1 * r0, n1], [a + n1 * r0, n1], [b + n0 * r1, n0], [b + n1 * r1, n1]]:
			st.set_normal(v[1])
			st.add_vertex(v[0])

## Baumvariante als Mesh mit zwei Flaechen (Holz, Laub).
func make_tree(variant: int) -> ArrayMesh:
	var rng := UERandom.new(1000 + variant * 37)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_h := rng.frand_range(2.8, 3.6)
	_cylinder(wood, Vector3.ZERO, Vector3(0, trunk_h, 0), 0.26, 0.19)
	_cylinder(wood, Vector3(0, trunk_h, 0), Vector3(0, trunk_h + 2.6, 0), 0.19, 0.06)
	var tips: Array[Vector3] = [Vector3(0, trunk_h + 3.0, 0)]
	for b in 7:
		var yaw := b * TAU / 7.0 + rng.frand_range(-0.4, 0.4)
		var start := Vector3(0, trunk_h + rng.frand_range(-0.2, 1.4), 0)
		var tip := start + Vector3(cos(yaw), rng.frand_range(0.5, 1.2), sin(yaw)).normalized() * rng.frand_range(1.8, 3.0)
		_cylinder(wood, start, tip, 0.1, 0.03)
		tips.append(tip)
		tips.append(start.lerp(tip, 0.6) + Vector3(0, 0.4, 0))
	var base: Color = LEAF_COLORS[variant % LEAF_COLORS.size()]
	var center := Vector3(0, trunk_h + 1.8, 0)
	for tip in tips:
		for i in 26:
			var off := Vector3(rng.frand_range(-1, 1), rng.frand_range(-0.8, 0.8), rng.frand_range(-1, 1))
			var p := tip + off * 0.85
			var n := (p - center).normalized()
			var u := n.cross(Vector3(rng.frand_range(-1, 1), rng.frand_range(-1, 1), rng.frand_range(-1, 1))).normalized()
			var v := n.cross(u)
			var s := rng.frand_range(0.26, 0.42)
			var col := base.lerp(LEAF_COLORS[rng.rand_range(0, 4)], rng.frand() * 0.45)
			var quad := [[-u - v, Vector2(0, 0)], [u - v, Vector2(1, 0)], [u + v, Vector2(1, 1)], [-u - v, Vector2(0, 0)], [u + v, Vector2(1, 1)], [-u + v, Vector2(0, 1)]]
			for q: Array in quad:
				leaves.set_normal(n)
				leaves.set_color(col)
				leaves.set_uv(q[1])
				leaves.add_vertex(p + q[0] * s)
	var mesh := wood.commit()
	leaves.commit(mesh)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color8(62, 50, 40)
	bark.roughness = 0.95
	mesh.surface_set_material(0, bark)
	mesh.surface_set_material(1, _leaf_material())
	return mesh

## Material der Blattkarten (auch fuer Efeu).
func leaf_card_material() -> StandardMaterial3D:
	return _leaf_material(0.45)

## Flache Blattkarte fuer Laub am Boden.
func make_leaf_card() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.orientation = PlaneMesh.FACE_Y
	q.material = _leaf_material(0.6)
	return q
