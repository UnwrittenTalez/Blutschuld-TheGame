class_name TurnedMesh
extends RefCounted
## Gedrehte Einheitskoerper (Durchmesser und Hoehe 1): Fass mit Bauch und Dauben, Sack mit Zipfel.

## [Hoehe, Halbmesser] von unten nach oben.
const BARREL := [[-0.5, 0.42], [-0.34, 0.466], [-0.17, 0.492], [0.0, 0.5], [0.17, 0.492], [0.34, 0.466], [0.5, 0.42]]
const SACK := [[-0.5, 0.36], [-0.42, 0.47], [-0.24, 0.5], [0.02, 0.45], [0.2, 0.36], [0.32, 0.17], [0.37, 0.11], [0.43, 0.15], [0.5, 0.2]]
## Krug mit Hals und Lippe, Eimer (unten schmaler), Pumpensaeule mit Fuss und Haube.
const JUG := [[-0.5, 0.3], [-0.44, 0.38], [-0.2, 0.5], [0.02, 0.45], [0.18, 0.24], [0.34, 0.19], [0.46, 0.26], [0.5, 0.25]]
const PAIL := [[-0.5, 0.39], [-0.3, 0.42], [0.0, 0.45], [0.3, 0.48], [0.5, 0.5]]
const PUMP := [[-0.5, 0.5], [-0.46, 0.5], [-0.43, 0.36], [-0.39, 0.33], [0.24, 0.29], [0.27, 0.42], [0.31, 0.42], [0.33, 0.32],
	[0.41, 0.3], [0.43, 0.4], [0.45, 0.3], [0.48, 0.14], [0.5, 0.04]]
## Gedrechseltes Moebelbein mit Fuss, Wulst und eckig wirkendem Kopf.
const LEG := [[-0.5, 0.26], [-0.44, 0.38], [-0.38, 0.24], [-0.3, 0.3], [-0.06, 0.44], [0.12, 0.28], [0.2, 0.46],
	[0.26, 0.3], [0.31, 0.5], [0.5, 0.5]]
static var _cache := {}

## Fass; jede zweite Daube ist etwas dunkler.
static func barrel() -> ArrayMesh:
	return _make("barrel", BARREL, 18, 0.0, 0.16)

## Sack mit unregelmaessigen Falten.
static func sack() -> ArrayMesh:
	return _make("sack", SACK, 16, 0.07, 0.05)

static func jug() -> ArrayMesh:
	return _make("jug", JUG, 16, 0.0, 0.0)

static func pail() -> ArrayMesh:
	return _make("pail", PAIL, 16, 0.0, 0.18)

static func pump() -> ArrayMesh:
	return _make("pump", PUMP, 16, 0.0, 0.0)

static func leg() -> ArrayMesh:
	return _make("leg", LEG, 10, 0.0, 0.0)

static func _make(key: String, profile: Array, segments: int, wobble: float, stripe: float) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(i: int, k: int) -> Vector3:
		var a := TAU * (k % segments) / segments
		var r: float = profile[i][1] * (1.0 + wobble * sin(a * 3.0 + i * 1.7) * sin(a * 5.0 + i))
		return Vector3(cos(a) * r, profile[i][0], sin(a) * r)
	var normal := func(i: int, k: int) -> Vector3:
		var up: Vector3 = point.call(mini(i + 1, profile.size() - 1), k) - point.call(maxi(i - 1, 0), k)
		var round_dir: Vector3 = point.call(i, k + 1) - point.call(i, k + segments - 1)
		return round_dir.cross(up).normalized() * -1.0
	for k in segments:
		var shade := Color.WHITE.darkened(stripe * (k % 2))
		for i in profile.size() - 1:
			# Godot: Vorderseiten im Uhrzeigersinn
			for c: Array in [[i, k], [i, k + 1], [i + 1, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]:
				var n: Vector3 = normal.call(c[0], c[1])
				st.set_color(shade)
				st.set_normal(n)
				st.add_vertex(point.call(c[0], c[1]))
		for cap: int in [0, profile.size() - 1]:
			var y: float = profile[cap][0]
			var tri := [Vector3(0, y, 0), point.call(cap, k), point.call(cap, k + 1)]
			if cap == 0:
				tri.reverse()
			for v: Vector3 in tri:
				st.set_color(shade.darkened(0.12))
				st.set_normal(Vector3.DOWN if cap == 0 else Vector3.UP)
				st.add_vertex(v)
	_cache[key] = st.commit()
	return _cache[key]
