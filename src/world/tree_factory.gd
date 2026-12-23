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

## Verzweigt einen Ast; Zweigenden sammeln sich in tips.
func _branch(wood: SurfaceTool, rng: UERandom, start: Vector3, dir: Vector3, length: float, radius: float, depth: int,
		tips: Array[Vector3]) -> void:
	# zwei Abschnitte mit Knick, damit der Ast nicht wie ein Rohr wirkt
	var jitter := Vector3(rng.frand_range(-1, 1), rng.frand_range(-0.5, 1), rng.frand_range(-1, 1)) * 0.16
	var mid := start + (dir + jitter).normalized() * length * 0.5
	var tip := mid + (dir - jitter * 0.6 + Vector3(0, 0.12, 0)).normalized() * length * 0.5
	_cylinder(wood, start, mid, radius, radius * 0.82)
	_cylinder(wood, mid, tip, radius * 0.82, radius * 0.6)
	if depth <= 0:
		tips.append(tip)
		tips.append(mid)
		return
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var turn := rng.frand_range(0.0, TAU)
	for k in 3:
		var around := side.rotated(dir, turn + k * TAU / 3.0)
		var next := (dir * 0.75 + around * rng.frand_range(0.6, 0.95) + Vector3(0, 0.28, 0)).normalized()
		_branch(wood, rng, tip if k < 2 else mid, next, length * rng.frand_range(0.62, 0.76), radius * 0.55, depth - 1, tips)

## Baumvariante als Mesh mit zwei Flaechen (Holz, Laub).
func make_tree(variant: int) -> ArrayMesh:
	var rng := UERandom.new(1000 + variant * 37)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_h := rng.frand_range(2.4, 3.0)
	# Stamm mit Wurzelanlauf
	_cylinder(wood, Vector3.ZERO, Vector3(0, 0.35, 0), 0.40, 0.25)
	_cylinder(wood, Vector3(0, 0.35, 0), Vector3(0, trunk_h, 0), 0.25, 0.18)
	for k in 5:
		var a := k * TAU / 5.0 + rng.frand_range(-0.3, 0.3)
		_cylinder(wood, Vector3(0, 0.3, 0), Vector3(cos(a) * 0.55, -0.02, sin(a) * 0.55), 0.11, 0.03)
	var tips: Array[Vector3] = []
	_branch(wood, rng, Vector3(0, trunk_h, 0), Vector3.UP, 1.9, 0.17, 1, tips)
	for b in 4:
		var yaw := b * TAU / 4.0 + rng.frand_range(-0.4, 0.4)
		var start := Vector3(0, trunk_h * rng.frand_range(0.82, 1.0), 0)
		_branch(wood, rng, start, Vector3(cos(yaw), rng.frand_range(0.45, 0.9), sin(yaw)).normalized(), rng.frand_range(1.4, 1.9), 0.11, 1, tips)
	var base: Color = LEAF_COLORS[variant % LEAF_COLORS.size()]
	var center := Vector3(0, trunk_h + 1.7, 0)
	var quad := [[Vector2(-1, -1), Vector2(0, 0)], [Vector2(1, -1), Vector2(1, 0)], [Vector2(1, 1), Vector2(1, 1)],
		[Vector2(-1, -1), Vector2(0, 0)], [Vector2(1, 1), Vector2(1, 1)], [Vector2(-1, 1), Vector2(0, 1)]]
	for tip in tips:
		for i in 9:
			var off := Vector3(rng.frand_range(-1, 1), rng.frand_range(-0.8, 0.8), rng.frand_range(-1, 1))
			var p := tip + off * 0.5
			var n := (p - center).normalized()
			var face := (n + Vector3(rng.frand_range(-1, 1), rng.frand_range(-0.4, 1), rng.frand_range(-1, 1))).normalized()
			var u := face.cross(Vector3(rng.frand_range(-1, 1), rng.frand_range(-1, 1), rng.frand_range(-1, 1))).normalized()
			var v := face.cross(u)
			var s := rng.frand_range(0.17, 0.27)
			# innen dunkler: die Krone bekommt Tiefe
			var depth := clampf(p.distance_to(center) / 2.2, 0.45, 1.0)
			var col := base.lerp(LEAF_COLORS[rng.rand_range(0, 4)], rng.frand() * 0.45).darkened((1.0 - depth) * 0.6)
			for q: Array in quad:
				var corner: Vector2 = q[0]
				leaves.set_normal(n)
				leaves.set_color(col.srgb_to_linear().lerp(col, 0.4))
				leaves.set_uv(q[1])
				leaves.add_vertex(p + (u * corner.x + v * corner.y) * s)
	var mesh := wood.commit()
	leaves.commit(mesh)
	mesh.surface_set_material(0, _bark_material())
	mesh.surface_set_material(1, _leaf_material())
	return mesh

## Rinde: senkrecht gestrecktes Rauschen.
func _bark_material() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 1843
	noise.frequency = 0.05
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color8(34, 27, 22))
	ramp.set_color(1, Color8(104, 88, 72))
	tex.color_ramp = ramp
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = tex
	bark.uv1_triplanar = true
	bark.uv1_scale = Vector3(3.0, 0.7, 3.0)
	bark.roughness = 0.95
	return bark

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
