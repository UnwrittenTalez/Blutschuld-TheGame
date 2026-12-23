class_name TurnedMesh
extends RefCounted
## Gedrehte Einheitskoerper (Durchmesser und Hoehe 1): Fass mit Bauch und Dauben, Sack mit Zipfel.

## [Hoehe, Halbmesser] von unten nach oben.
const BARREL := [[-0.5, 0.42], [-0.34, 0.466], [-0.17, 0.492], [0.0, 0.5], [0.17, 0.492], [0.34, 0.466], [0.5, 0.42]]
const SACK := [[-0.5, 0.36], [-0.42, 0.47], [-0.24, 0.5], [0.02, 0.45], [0.2, 0.36], [0.32, 0.17], [0.37, 0.11], [0.43, 0.15], [0.5, 0.2]]
static var _cache := {}

## Fass; jede zweite Daube ist etwas dunkler.
static func barrel() -> ArrayMesh:
	return _make("barrel", BARREL, 18, 0.0, 0.16)

## Sack mit unregelmaessigen Falten.
static func sack() -> ArrayMesh:
	return _make("sack", SACK, 16, 0.07, 0.05)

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
