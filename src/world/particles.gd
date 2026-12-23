class_name Particles
extends Node3D
## Einfache Partikel ohne Assets (Port von UE World/BSParticles): Blut, Asche, Glut, Schatten, Kalklicht, Funken,
## Rauch, Atem, Staub, Dampf, Gischt, Holzsplitter. Masse in Metern (Godot-Koordinaten).

enum Type { BLOOD, ASH, EMBER, SHADOW, UV, SPARK, SMOKE, BREATH, DUST, STEAM, SPLASH, SPLINTER }

const CAPACITY := 180
## Art -> [Farbe, Leuchtstaerke (0 = beleuchtet), Quader statt Kugel]
const LOOKS := [
	[Color(0.45, 0.0, 0.04), 0.0, false], [Color(0.46, 0.45, 0.44), 0.0, true], [Color8(255, 120, 30), 3.0, false],
	[Color(0.09, 0.05, 0.17, 0.7), 0.0, false], [Color8(170, 80, 255), 2.5, false], [Color8(255, 230, 170), 3.5, false],
	[Color(0.6, 0.6, 0.62, 0.45), 0.0, false], [Color(0.75, 0.76, 0.8, 0.22), 0.0, false], [Color(0.58, 0.55, 0.49, 0.4), 0.0, false],
	[Color(0.81, 0.81, 0.79, 0.25), 0.0, false], [Color(0.77, 0.79, 0.81, 0.35), 0.0, false], [Color8(96, 70, 46), 0.0, true]]
## Schwerkraft je Art (m/s2).
const GRAVITY := [-9.0, -9.0, 0.6, 0.1, -9.0, -9.0, 0.14, 0.06, -0.4, 1.2, -9.8, -9.8]

## Ein Teilchen.
class Part:
	extends RefCounted
	var p: Vector3
	var v: Vector3
	var t: float
	var life: float
	var size: float
	var r: float
	var landed := false

## Inhaltsoption "Blutmenge reduzieren" (0..1).
var blood_scale := 1.0
var wind := Vector3(0.25, 0.0, -0.4)
var _parts: Array = []
var _meshes: Array[MultiMesh] = []
var _wind_t := 0.0

func _init() -> void:
	name = "Partikel"
	for t in Type.size():
		_parts.append([] as Array[Part])
		var look: Array = LOOKS[t]
		var col: Color = look[0]
		var mesh: PrimitiveMesh
		if col.a < 1.0:
			# Rauch, Staub, Dampf: weiche Schwaden statt Kugeln
			mesh = QuadMesh.new()
		elif look[2]:
			mesh = BoxMesh.new()
		else:
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 8
			s.rings = 4
			mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		if col.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_texture = _puff()
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.billboard_keep_scale = true
			mat.vertex_color_use_as_albedo = true
		if float(look[1]) > 0.0:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col * float(look[1])
		mesh.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = col.a < 1.0
		mm.mesh = mesh
		mm.instance_count = CAPACITY
		mm.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if t == Type.SPLINTER else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))
		add_child(node)
		_meshes.append(mm)

## Runder, zum Rand auslaufender Fleck.
static func _puff() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t

## Anzahl lebender Teilchen einer Art (fuer Tests).
func count(type: Type) -> int:
	return _parts[type].size()

func spawn(type: Type, p: Vector3, v: Vector3, life: float, size: float) -> void:
	var list: Array = _parts[type]
	if list.size() >= CAPACITY:
		list.pop_front()
	var n := Part.new()
	n.p = p
	n.v = v
	# Blutspritzer bleiben am Boden laenger liegen
	n.life = life * (4.0 if type == Type.BLOOD else 1.0)
	n.t = n.life
	n.size = size
	n.r = randf()
	list.append(n)

## Streuung um p: speed seitlich, up nach oben (m/s).
func burst(type: Type, p: Vector3, n: int, speed: float, up: float, life: float, size: float) -> void:
	if type == Type.BLOOD:
		n = roundi(n * blood_scale)
	for i in n:
		var v := Vector3(randf_range(-speed, speed), randf_range(up * 0.3, up), randf_range(-speed, speed))
		spawn(type, p + Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08)), v, life * randf_range(0.7, 1.2), size)

func dust_cloud(p: Vector3, scale_by: float = 1.0) -> void:
	for i in 14:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 0.6), randf_range(-1, 1)).normalized()
		spawn(Type.DUST, p + dir * 0.2 * scale_by, dir * randf_range(1.2, 2.6) * scale_by, randf_range(1.4, 2.4), 0.45 * scale_by)

func splinters(p: Vector3, push: Vector3, n: int) -> void:
	for i in n:
		var v := push * randf_range(0.3, 0.8) + Vector3(randf_range(-2.6, 2.6), randf_range(1.5, 4.2), randf_range(-2.6, 2.6))
		spawn(Type.SPLINTER, p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.2), randf_range(-0.2, 0.2)), v,
			randf_range(2.0, 4.0), randf_range(0.03, 0.07))

func spark_shower(p: Vector3, dir: Vector3, n: int) -> void:
	var d := dir.normalized()
	for i in n:
		var v := (d + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.7), randf_range(-0.6, 0.6))).normalized() * randf_range(3.5, 9.0)
		spawn(Type.SPARK, p, v, randf_range(0.25, 0.7), randf_range(0.02, 0.035))

## Gischt der Leine.
func splash(p: Vector3, scale_by: float = 1.0) -> void:
	for i in 22:
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(0.8, 2.6), randf_range(2.5, 6.5), sin(a) * randf_range(0.8, 2.6))
		spawn(Type.SPLASH, p, v * scale_by, randf_range(0.6, 1.2), randf_range(0.12, 0.26) * scale_by)
	for i in 6:
		spawn(Type.STEAM, p + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), Vector3(0, 0.4, 0), randf_range(1.5, 2.5), 0.4 * scale_by)

## Muendungsfeuer: Funken und Pulverdampf.
func muzzle(p: Vector3, dir: Vector3) -> void:
	spark_shower(p, dir, 10)
	var d := dir.normalized()
	for i in 8:
		spawn(Type.SMOKE, p + d * (i * 0.08), d * randf_range(0.8, 2.2) + Vector3(0, 0.3, 0), randf_range(1.5, 2.8), 0.22)

func _process(delta: float) -> void:
	_wind_t += delta
	var gust := 0.8 + 0.4 * sin(_wind_t * 0.9) * sin(_wind_t * 0.37)
	wind = Vector3(0.3 * sin(_wind_t * 0.11 + 1.0), 0.0, -(0.6 + 0.35 * sin(_wind_t * 0.07))) * gust
	for t in Type.size():
		var list: Array = _parts[t]
		var mm := _meshes[t]
		if list.is_empty():
			mm.visible_instance_count = 0
			continue
		for i in range(list.size() - 1, -1, -1):
			if not _step(t, list[i], delta):
				list.remove_at(i)
		for i in list.size():
			mm.set_instance_transform(i, _xf(t, list[i]))
			if mm.use_colors:
				# Schwaden verblassen im letzten Drittel, statt zu verschwinden
				mm.set_instance_color(i, Color(1, 1, 1, clampf(list[i].t / list[i].life * 3.0, 0.0, 1.0)))
		mm.visible_instance_count = list.size()

func _step(t: int, q: Part, dt: float) -> bool:
	q.t -= dt
	if q.t <= 0.0:
		return false
	if q.landed:
		return true
	q.v.y += GRAVITY[t] * dt
	var drag := 0.0
	match t:
		Type.SHADOW, Type.ASH: drag = 1.5
		Type.BREATH, Type.DUST, Type.STEAM: drag = 2.0
		Type.SPLASH: drag = 0.8
		Type.SMOKE: drag = 0.3
	q.v *= maxf(0.0, 1.0 - dt * drag)
	var wind_k := 0.4 if t == Type.DUST else (0.8 if t == Type.STEAM else 0.0)
	q.p += (q.v + wind * wind_k) * dt
	if t == Type.BLOOD and q.p.y < 0.02:
		q.p.y = 0.012
		q.v = Vector3.ZERO
		q.landed = true
	if t == Type.SPLINTER and q.p.y < 0.03 and q.v.y < 0.0:
		# Abprallen und ausrollen
		q.p.y = 0.03
		q.v = Vector3(q.v.x * 0.6, -q.v.y * 0.35, q.v.z * 0.6)
		if absf(q.v.y) < 0.4:
			q.v = Vector3.ZERO
	return true

func _xf(t: int, q: Part) -> Transform3D:
	var k := clampf(q.t / q.life, 0.0, 1.0)
	var grow := 0.4 + 0.6 * k
	match t:
		Type.SHADOW: grow = (1.5 - k) * 3.0
		Type.SMOKE: grow = 0.5 + (1.0 - k) * 2.4
		Type.BREATH: grow = (0.4 + (1.0 - k) * 1.8) * minf(1.0, k * 3.0)
		Type.DUST, Type.STEAM: grow = (0.6 + (1.0 - k) * 2.2) * minf(1.0, k * 3.0)
		Type.SPLASH: grow = (0.6 + (1.0 - k)) * minf(1.0, k * 4.0)
		Type.SPLINTER: grow = 1.0
	var sz := q.size * grow
	var spd := q.v.length()
	if t == Type.BLOOD and q.landed:
		# Spritzer: flach, oval, trocknet zum Ende hin ein
		var bs := q.size * (1.2 + q.r * 1.4) * clampf(q.t / (q.life * 0.25), 0.0, 1.0)
		return Transform3D(Basis(Vector3.UP, q.r * TAU).scaled_local(Vector3(bs * (1.0 + q.r), 0.012, bs)), q.p)
	if t in [Type.BLOOD, Type.EMBER, Type.SPARK, Type.UV] and spd > 0.01:
		# Tropfen und Funken in Flugrichtung gestreckt
		var stretch := clampf(1.0 + spd / (3.5 if t == Type.BLOOD else 1.2), 1.0, 2.6 if t == Type.BLOOD else 5.0)
		var thin := 0.8 if t == Type.BLOOD else 0.45
		var up := Vector3.UP if absf(q.v.y / spd) < 0.99 else Vector3.RIGHT
		return Transform3D(Basis.looking_at(q.v / spd, up).scaled_local(Vector3(sz * thin, sz * thin, sz * stretch)), q.p)
	if t == Type.ASH:
		var flake := Basis.from_euler(Vector3(q.t * 1.6 + q.r * TAU, q.r * TAU, q.t * 1.2))
		return Transform3D(flake.scaled_local(Vector3(sz, sz * 0.08, sz * 0.8)), q.p)
	if t == Type.SPLINTER:
		var spin := q.t * 7.0 if spd > 0.01 else 0.0
		return Transform3D(Basis.from_euler(Vector3(spin, q.r * TAU, spin * 0.7)).scaled_local(Vector3(sz * 4.0, sz * 0.4, sz)), q.p)
	return Transform3D(Basis().scaled(Vector3.ONE * maxf(sz, 0.001)), q.p)
