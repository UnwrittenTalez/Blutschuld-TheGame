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

# ---------------------------------------------------------------- Zusammengesetzte Geraete (Einheitskasten 1x1x1)
# Achsen wie im MeshBatcher: x = seitlich, y = hoch, -z = vorn.

## Speichenrad mit Reif und Nabe; die Achse liegt entlang x.
static func wheel() -> ArrayMesh:
	if _cache.has("wheel"):
		return _cache["wheel"]
	var st := _begin()
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		_tube(st, Vector3(0, sin(a), cos(a)) * 0.46, Vector3(0, sin(b), cos(b)) * 0.46, 0.042, 0.042, 1.0)
	for i in 10:
		var a := TAU * i / 10.0
		var dir := Vector3(0, sin(a), cos(a))
		_tube(st, dir * 0.07, dir * 0.44, 0.030, 0.022, 0.85)
	_tube(st, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 0.085, 0.085, 0.6)
	return _end("wheel", st)

## Offene Mulde aus Brettern, unten schmaler als oben.
static func tray() -> ArrayMesh:
	if _cache.has("tray"):
		return _cache["tray"]
	var st := _begin()
	var low := [Vector3(-0.36, -0.5, -0.38), Vector3(0.36, -0.5, -0.38), Vector3(0.36, -0.5, 0.38), Vector3(-0.36, -0.5, 0.38)]
	var top := [Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5)]
	_hexa(st, [low[0], low[1], low[2], low[3], low[0] + Vector3.UP * 0.1, low[1] + Vector3.UP * 0.1,
		low[2] + Vector3.UP * 0.1, low[3] + Vector3.UP * 0.1], 0.8)
	for side in 4:
		var i := side
		var j := (side + 1) % 4
		# drei Bretter je Wand mit schmalen Fugen
		for k in 3:
			var t0 := k / 3.0
			var t1 := (k + 0.93) / 3.0
			var p0: Vector3 = (low[i] as Vector3).lerp(top[i], t0)
			var p1: Vector3 = (low[j] as Vector3).lerp(top[j], t0)
			var q0: Vector3 = (low[i] as Vector3).lerp(top[i], t1)
			var q1: Vector3 = (low[j] as Vector3).lerp(top[j], t1)
			var inward := -Vector3((p0.x + p1.x), 0, (p0.z + p1.z)).normalized() * 0.055
			_hexa(st, [p0, p1, p1 + inward, p0 + inward, q0, q1, q1 + inward, q0 + inward], 1.0 - 0.09 * (k % 2))
	return _end("tray", st)

## Reisigbuendel eines Besens: viele duenne Zweige, unten aufgefaechert, mit Bindung.
static func twigs() -> ArrayMesh:
	if _cache.has("twigs"):
		return _cache["twigs"]
	var st := _begin()
	for i in 46:
		var a := i * 2.39996
		var r := sqrt((i + 0.5) / 46.0)
		var head := Vector3(cos(a) * r * 0.14, 0.5, sin(a) * r * 0.14)
		var foot := Vector3(cos(a) * r * 0.48, -0.5 + 0.09 * fposmod(i * 0.37, 1.0), sin(a) * r * 0.48)
		_tube(st, head, foot, 0.030, 0.014, 0.75 + 0.25 * fposmod(i * 0.61, 1.0))
	for y: float in [0.30, 0.18]:
		for i in 12:
			var a := TAU * i / 12.0
			var b := TAU * (i + 1) / 12.0
			var rad := 0.19 if y > 0.2 else 0.23
			_tube(st, Vector3(cos(a) * rad, y, sin(a) * rad), Vector3(cos(b) * rad, y, sin(b) * rad), 0.028, 0.028, 0.45)
	return _end("twigs", st)

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _end(key: String, st: SurfaceTool) -> ArrayMesh:
	_cache[key] = st.commit()
	return _cache[key]

## Flaeche mit Aussenrichtung; die Umlaufrichtung wird passend gedreht (Godot: Uhrzeigersinn).
static func _face(st: SurfaceTool, pts: Array, outward: Vector3, shade: float) -> void:
	var n := outward.normalized()
	if ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[2] as Vector3) - (pts[0] as Vector3)).dot(n) > 0.0:
		pts.reverse()
	for i in range(1, pts.size() - 1):
		for v: Vector3 in [pts[0], pts[i], pts[i + 1]]:
			st.set_color(Color(shade, shade, shade))
			st.set_normal(n)
			st.add_vertex(v)

## Quader aus acht Ecken: vier unten, vier oben in gleicher Reihenfolge.
static func _hexa(st: SurfaceTool, c: Array, shade: float) -> void:
	var mid := Vector3.ZERO
	for v: Vector3 in c:
		mid += v / 8.0
	for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var pts := [c[f[0]], c[f[1]], c[f[2]], c[f[3]]]
		var centre: Vector3 = (pts[0] + pts[1] + pts[2] + pts[3]) / 4.0
		_face(st, pts, centre - mid, shade)

## Sechskantiger Stab von a nach b.
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, shade: float) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in 6:
		var p := u * cos(TAU * i / 6.0) + v * sin(TAU * i / 6.0)
		var q := u * cos(TAU * (i + 1) / 6.0) + v * sin(TAU * (i + 1) / 6.0)
		_face(st, [a + p * ra, a + q * ra, b + q * rb, b + p * rb], p + q, shade)

## Sargform: an den Schultern breit, zu Kopf und Fuss schmaler; die Laenge liegt entlang z.
static func casket() -> ArrayMesh:
	if _cache.has("casket"):
		return _cache["casket"]
	var st := _begin()
	# [z, halbe Breite] vom Kopfende (+z = hinten) zum Fussende
	var outline := [[0.5, 0.33], [0.22, 0.5], [-0.5, 0.27]]
	for i in outline.size() - 1:
		var a: Array = outline[i]
		var b: Array = outline[i + 1]
		_hexa(st, [Vector3(-a[1] * 0.86, -0.5, a[0]), Vector3(a[1] * 0.86, -0.5, a[0]), Vector3(b[1] * 0.86, -0.5, b[0]),
			Vector3(-b[1] * 0.86, -0.5, b[0]), Vector3(-a[1], 0.5, a[0]), Vector3(a[1], 0.5, a[0]), Vector3(b[1], 0.5, b[0]),
			Vector3(-b[1], 0.5, b[0])], 1.0)
	return _end("casket", st)
