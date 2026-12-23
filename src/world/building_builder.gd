class_name BuildingBuilder
extends RefCounted
## Baut Gebaeude, Mauern und Zaeune aus dem Grundriss (Portierung von ABSBuilding aus BSBuilding.cpp).

const K := WorldLayout.Kind
const NORMALS := [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 1, 0)]
const WARM := Color(1.0, 0.62, 0.3)
const DARK := Color(0.11, 0.115, 0.13)
## Sichtweiten (m): Fachwerk und Fensterkreuze muessen aus der Ferne nicht gezeichnet werden.
const FINE := 140.0
const TINY := 70.0

var out: MeshBatcher
## Ausladende Lichter: [Position (cm), Farbe, Reichweite (m), Staerke]
var lights: Array = []
## Schornsteinmuendungen (UE-cm), fuer den Rauch.
var chimneys: Array[Vector3] = []
var signs: Array = []

var _b: WorldLayout.Box
var _c := Vector2.ZERO
var _sz := Vector2.ZERO
var _jetty := 0.0
var _floors := 1
var _timber := Color.BLACK
var _shutter := Color.BLACK
var _shutter_chance := 0.0
var _habit_shutters := false

func _init(batcher: MeshBatcher) -> void:
	out = batcher

## Deterministische Zahl 0..1 wie BSBuild::Hash01.
static func hash01(n: int) -> float:
	var x := ((n & 0xFFFFFFFF) * 747796405 + 2891336453) & 0xFFFFFFFF
	x = ((((x >> ((x >> 28) + 4)) ^ x) * 277803737)) & 0xFFFFFFFF
	x = (x >> 22) ^ x
	return float(x & 0xFFFFFF) / float(0xFFFFFF)

static func shade(c: Color, k: float) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * k, l.g * k, l.b * k).linear_to_srgb()

## Baut ein Gebaeude oder Hindernis des Grundrisses.
func build(box: WorldLayout.Box) -> void:
	_b = box
	_c = box.r.get_center()
	_sz = box.r.size
	_jetty = 0.0
	_habit_shutters = false
	_shutter_chance = 0.0
	var hh := hash01(box.seed_value * 31 + 7)
	_timber = Color8(46, 30, 22) if hh < 0.45 else (Color8(70, 30, 24) if hh < 0.75 else Color8(28, 24, 22))
	match box.kind:
		K.FACHWERK, K.STEINHAUS, K.PALAIS, K.HALLER, K.SCHENKE, K.TORHAUS, K.BALLHOF: _house()
		K.KIRCHE: _church()
		K.RATHAUS: _rathaus()
		K.SCHLOSS: _schloss()
		K.TURM: _tower()
		K.KAPELLE: _chapel()
		K.MUEHLE: _mill()
		K.SAEULE: _column()
		K.SCHUPPEN: _shed()
		K.FENCE, K.RAILING, K.WALL: _fence_or_wall()
		_: _cube("ashlar", Vector3(0, 0, box.height * 0.5), Vector3(_sz.x, _sz.y, box.height), box.color)

# --------------------------------------------------------------------------- Helfer (lokal zur Gebaeudemitte)

func _w(p: Vector3) -> Vector3:
	return p + Vector3(_c.x, _c.y, 0.0)

func _cube(mat: String, p: Vector3, s: Vector3, col: Color, axes: Array = [], view: float = 0.0) -> void:
	out.box(mat, _w(p), s, col, axes, view)

func _cyl(mat: String, p: Vector3, s: Vector3, col: Color, axes: Array = [], view: float = 0.0) -> void:
	out.add("cyl", mat, _w(p), s, col, axes, view)

func _light(p: Vector3, col: Color, range_m: float, energy: float) -> void:
	lights.append([_w(p), col, range_m, energy])

## Punkt auf einer Fassade: along in Weltkoordinaten, o = Abstand nach aussen.
func _fp(face: int, along: float, z: float, o: float) -> Vector3:
	var h := _sz * 0.5
	match face:
		0: return Vector3(-h.x - o, along - _c.y, z)
		1: return Vector3(h.x + o, along - _c.y, z)
		2: return Vector3(along - _c.x, -h.y - o, z)
	return Vector3(along - _c.x, h.y + o, z)

static func _fs(face: int, w: float, h: float, depth: float) -> Vector3:
	return Vector3(depth, w, h) if face <= 1 else Vector3(w, depth, h)

static func _tangent(face: int) -> Vector3:
	return Vector3(0, 1, 0) if face <= 1 else Vector3(1, 0, 0)

func _face_len(face: int) -> float:
	return _sz.y if face <= 1 else _sz.x

func _face_start(face: int) -> float:
	return _b.r.position.y if face <= 1 else _b.r.position.x

func _face_mid(face: int) -> float:
	return _c.y if face <= 1 else _c.x

func _exposed(face: int) -> bool:
	return (_b.exposed & (1 << face)) != 0

## Auf die Spitze gestelltes Quadrat in der Fassadenebene (Spitzbogen, Giebelchen).
func _diamond(mat: String, face: int, p: Vector3, side: float, depth: float, col: Color) -> void:
	var t := _tangent(face)
	var up := Vector3(0, 0, 1)
	var a := (t + up).normalized()
	var b := (up - t).normalized()
	var n: Vector3 = NORMALS[face]
	_cube(mat, p, Vector3(side, side, depth), col, [a, b, n])

## Satteldach ueber center (lokal), liefert die Firsthoehe.
func _gable_roof(center: Vector2, size: Vector2, z0: float, ridge_x: bool, pitch_deg: float, overhang: float,
		roof_color: Color, fill_mat: String = "", fill_color: Color = Color.WHITE) -> float:
	var half_w := (size.y if ridge_x else size.x) * 0.5
	var length := (size.x if ridge_x else size.y) + 60.0
	var pitch := deg_to_rad(pitch_deg)
	var h := half_w * tan(pitch)
	var a := Vector3(1, 0, 0) if ridge_x else Vector3(0, 1, 0)
	var ridge := Vector3(center.x, center.y, z0 + h)
	var slope := (half_w + overhang) / cos(pitch)
	var mat := _roof_mat(roof_color)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(0, s, 0) if ridge_x else Vector3(s, 0, 0)
		var down := p * cos(pitch) + Vector3(0, 0, -sin(pitch))
		var up := p * sin(pitch) + Vector3(0, 0, cos(pitch))
		_cube(mat, ridge + down * (slope * 0.5) + up * 9.0, Vector3(length, slope, 18.0), roof_color, MeshBatcher.basis_xy(a, down))
	_cube(mat, ridge + Vector3(0, 0, 14), Vector3(length + 10, 30, 22) if ridge_x else Vector3(30, length + 10, 22), shade(roof_color, 0.8))
	if fill_mat != "":
		# Giebeldreiecke als ein Prisma: Breite quer zum First, Laenge entlang des Firsts
		var inner := length - 60.0
		var axes: Array = [] if ridge_x else MeshBatcher.rot(0, 90)
		out.add("prism", fill_mat, _w(Vector3(center.x, center.y, z0 + h * 0.5)), Vector3(inner, half_w * 2.0, h), fill_color, axes)
	return h

static func _roof_mat(c: Color) -> String:
	return "slate" if c.s < 0.25 else "roof_tile"

# --------------------------------------------------------------------------- Fenster, Tueren, Fachwerk

func _window(face: int, along: float, zc: float, w: float, h: float, o: float, lit_chance: float, salt: int, with_shutters: bool) -> void:
	var lit := hash01(_b.seed_value * 7919 + salt) < lit_chance
	var pos := _fp(face, along, zc, o + 1.0)
	if lit:
		var level := 0.35 + hash01(salt * 31 + 7) * 0.5
		_cube("glow", pos, _fs(face, w, h, 4.0), Color(WARM.r * level, WARM.g * level, WARM.b * level))
		if hash01(salt * 29 + _b.seed_value * 5) < 0.38:
			var cloth: Color = [Color8(90, 22, 20), Color8(40, 54, 34), Color8(120, 100, 70), Color8(60, 40, 60)][int(hash01(salt * 31) * 4.0) % 4]
			var open := 0.18 + hash01(salt * 37) * 0.17
			for sd: float in [-1.0, 1.0]:
				_cube("plain", _fp(face, along + sd * w * (0.5 - open * 0.5), zc, o + 3.2), _fs(face, w * open, h * 0.96, 1.0), cloth, [], TINY)
			_cube("plain", _fp(face, along, zc + h * 0.41, o + 3.3), _fs(face, w * 0.98, h * 0.14, 1.0), cloth, [], TINY)
	else:
		_cube("glass", pos, _fs(face, w, h, 4.0), DARK)
	var timbered := _b.kind == K.FACHWERK or _b.kind == K.SCHENKE or _b.kind == K.HALLER or _b.kind == K.BALLHOF
	var frame_col := _timber if timbered else Color8(168, 150, 120)
	var frame_mat := "timber" if timbered else "ashlar"
	_cube(frame_mat, _fp(face, along, zc, o + 3.0), _fs(face, 7, h, 5), frame_col, [], TINY)
	_cube(frame_mat, _fp(face, along, zc + h * 0.12, o + 3.0), _fs(face, w, 7, 5), frame_col, [], TINY)
	_cube(frame_mat, _fp(face, along, zc - h * 0.5 - 6, o + 6.0), _fs(face, w + 18, 12, 12), frame_col, [], FINE)
	if lit:
		for sd: float in [-1.0, 1.0]:
			_cube(frame_mat, _fp(face, along + sd * (w * 0.5 + 1.5), zc, o + 3.0), _fs(face, 8, h + 6, 9), frame_col, [], FINE)
		_cube(frame_mat, _fp(face, along, zc + h * 0.5 + 1.5, o + 3.0), _fs(face, w + 11, 8, 9), frame_col, [], FINE)
	if not timbered:
		_cube(frame_mat, _fp(face, along, zc + h * 0.5 + 10, o + 4.0), _fs(face, w + 24, 20, 8), frame_col, [], FINE)
	var habit := _habit_shutters and hash01(salt * 13 + _b.seed_value * 7) < _shutter_chance
	if not (with_shutters or habit):
		return
	var col := _shutter if _habit_shutters else _timber
	var ss := hash01(salt * 29 + _b.seed_value)
	var sw := w * 0.5
	for s: float in [-1.0, 1.0]:
		if ss < 0.12:
			_cube("planks", _fp(face, along + s * sw * 0.5, zc, o + 7.0), _fs(face, sw - 2.0, h + 6.0, 4), col, [], FINE)
		elif ss < 0.3:
			var th := deg_to_rad(40.0 + 35.0 * hash01(salt * 31 + int(s)))
			var d: Vector3 = (_tangent(face) * s * cos(th) + NORMALS[face] * sin(th)).normalized()
			var hinge := _fp(face, along + s * w * 0.5, zc, o + 3.0)
			_cube("planks", hinge + d * (sw * 0.5), Vector3(sw, 4.0, h), col, [d, Vector3(0, 0, 1).cross(d), Vector3(0, 0, 1)], FINE)
		else:
			_cube("planks", _fp(face, along + s * w * 0.78, zc, o + 3.0), _fs(face, sw, h, 4), col, [], FINE)

func _door(face: int, along: float, w: float, h: float, o: float, arch: bool) -> void:
	var stone := Color8(168, 150, 120)
	_cube("planks", _fp(face, along, h * 0.5, o + 2.0), _fs(face, w, h, 6), Color8(62, 40, 28))
	_cube("iron", _fp(face, along, h * 0.5, o + 5.0), _fs(face, w * 0.08, h * 0.9, 4), Color8(30, 28, 26), [], FINE)
	_cube("ashlar", _fp(face, along - w * 0.5 - 10, h * 0.5, o + 5.0), _fs(face, 20, h + 10, 12), stone)
	_cube("ashlar", _fp(face, along + w * 0.5 + 10, h * 0.5, o + 5.0), _fs(face, 20, h + 10, 12), stone)
	_cube("ashlar", _fp(face, along, h + 12, o + 5.0), _fs(face, w + 40, 24, 12), stone)
	if arch:
		_diamond("ashlar", face, _fp(face, along, h + 30, o + 5.0), w * 0.72, 10, stone)
	_cube("ashlar", _fp(face, along, 9, o + 30.0), _fs(face, w + 40, 18, 60), stone)

## Schild mit Schrift; die Schrift selbst setzt der WorldBuilder als Label3D.
func _sign(face: int, along: float, z: float, text: String, size: float, color: Color, o: float) -> void:
	var w := maxf(120.0, text.length() * size * 0.55)
	_cube("planks", _fp(face, along, z, o + 12.0), _fs(face, w + 30, size * 1.8, 4), Color8(52, 44, 34))
	signs.append({"pos": _w(_fp(face, along, z, o + 15.0)), "normal": NORMALS[face], "text": text, "size": size, "color": color})

func _timber_floor(face: int, z0: float, h: float, o: float, ground: bool, floor_idx: int) -> void:
	var length := _face_len(face)
	var start := _face_start(face)
	var n := maxi(2, roundi(length / 125.0))
	var sp := length / n
	var t := _tangent(face)
	var nrm: Vector3 = NORMALS[face]
	var front := face == _b.front_face
	var mid := start + length * 0.5
	_cube("timber", _fp(face, mid, z0 + 9, o + 2), _fs(face, length + 4, 18, 16), _timber, [], FINE)
	_cube("timber", _fp(face, mid, z0 + h - 9, o + 2), _fs(face, length + 4, 18, 16), _timber, [], FINE)
	if front and floor_idx > 0 and _jetty > 0.0:
		for i in n + 1:
			_cube("timber", _fp(face, start + i * sp, z0 - 14, o - _jetty * 0.5), _fs(face, 14, 28, _jetty + 10), _timber, [], TINY)
		_cube("timber", _fp(face, mid, z0 - 4, o - _jetty * 0.4), _fs(face, length, 10, _jetty * 0.8), _timber, [], FINE)
	for i in n + 1:
		_cube("timber", _fp(face, start + i * sp, z0 + h * 0.5, o + 2), _fs(face, 16, h - 30, 14), _timber, [], FINE)
	for i in n:
		var a := start + (i + 0.5) * sp
		if ground and front and _b.has_door and absf(a - _b.door_along) < sp * 0.75:
			continue
		var salt := face * 100003 + floor_idx * 1009 + i * 17
		var win: bool
		if n <= 3:
			win = i == int(n / 2.0) or (front and i % 2 == 0)
		else:
			win = i % 2 == 1 if front else i % 3 == 1
		if win and not (ground and not front and hash01(salt) < 0.5):
			var ww := minf(sp - 36.0, 92.0)
			var wh := minf(h - 90.0, 120.0)
			var zc := z0 + h * 0.54
			_window(face, a, zc, ww, wh, o, 1.0 if _b.kind == K.SCHENKE and ground else 0.3, salt, false)
			_cube("timber", _fp(face, a, zc - wh * 0.5 - 12, o + 2), _fs(face, sp - 14, 14, 13), _timber, [], FINE)
			_cube("timber", _fp(face, a, zc + wh * 0.5 + 9, o + 2), _fs(face, sp - 14, 12, 13), _timber, [], FINE)
			var br := (zc - wh * 0.5 - 18) - (z0 + 18)
			if br > 45.0 and hash01(salt + 9) < 0.35:
				var lenx := sqrt(sp * sp + br * br) - 10.0
				var m := _fp(face, a, z0 + 18 + br * 0.5, o + 2)
				for dir: float in [1.0, -1.0]:
					var d := (t * sp * dir + Vector3(0, 0, br)).normalized()
					_cube("timber", m, Vector3(lenx, 12, 12), _timber, MeshBatcher.basis_xy(d, nrm), FINE)
		else:
			_cube("timber", _fp(face, a, z0 + h * 0.5, o + 2), _fs(face, sp - 14, 14, 13), _timber, [], FINE)
			if i == 0 or i == n - 1 or hash01(salt + 5) < 0.4:
				var dir := 1.0 if i == 0 else (-1.0 if i == n - 1 else (1.0 if hash01(salt + 6) < 0.5 else -1.0))
				var d := (t * sp * dir + Vector3(0, 0, h - 36.0)).normalized()
				_cube("timber", _fp(face, a, z0 + h * 0.5, o + 2.5), Vector3(sqrt(sp * sp + (h - 36.0) * (h - 36.0)), 13, 13),
					_timber, MeshBatcher.basis_xy(d, nrm), FINE)

# --------------------------------------------------------------------------- Wohn- und Buergerhaeuser

func _house() -> void:
	var box := _b
	var timbered := box.kind == K.FACHWERK or box.kind == K.SCHENKE or box.kind == K.HALLER or box.kind == K.BALLHOF
	var stone := box.kind == K.STEINHAUS or box.kind == K.TORHAUS
	var palais := box.kind == K.PALAIS
	var front := box.front_face
	_floors = maxi(1, box.floors if box.floors > 0 else 2)
	var floor_h := 380.0 if palais else (430.0 if box.kind == K.BALLHOF else (330.0 if stone else 290.0))
	var s := box.seed_value
	var vh := hash01(s * 53 + 11)
	var vj := hash01(s * 61 + 13)
	var vp := hash01(s * 67 + 17)
	var vs := hash01(s * 71 + 19)
	var vc := hash01(s * 79 + 29)
	var landmark := box.sign_text != ""
	var color := box.color
	var roof := box.roof_color
	if not landmark:
		floor_h *= 0.92 + 0.18 * vh
		var bright := 0.86 + 0.07 * floorf(vc * 5.0)
		var warm := 1.0 if hash01(s * 89 + 37) < 0.5 else -1.0
		var lin := color.srgb_to_linear()
		color = Color(lin.r * bright * (1.0 + 0.04 * warm), lin.g * bright, lin.b * bright * (1.0 - 0.05 * warm)).linear_to_srgb()
		roof = shade(roof, 0.85 + 0.1 * floorf(hash01(s * 97 + 41) * 4.0))
	var ground_h := 330.0 if timbered else floor_h + 30.0
	_jetty = (0.0 if vj < 0.15 else 14.0 + 26.0 * vj) if timbered and box.kind != K.BALLHOF else 0.0
	var sand := Color8(168, 150, 120)
	var wall_mat := "ashlar" if stone else "plaster"
	var detail := shade(color, 1.08) if palais else sand
	if not palais and vs > 0.3:
		_shutter = [Color8(60, 92, 68), Color8(132, 52, 40), Color8(92, 108, 124), Color8(104, 74, 50)][mini(3, int(hash01(s * 101 + 43) * 4.0))]
		_habit_shutters = true
		_shutter_chance = 0.25 + 0.65 * (vs - 0.3) / 0.7

	_cube("ashlar", Vector3(0, 0, 25), Vector3(_sz.x + 8, _sz.y + 8, 50), sand)

	var nf: Vector3 = NORMALS[front]
	var z := 0.0
	var top_c := Vector2.ZERO
	var top_s := _sz
	for f in _floors:
		var h := ground_h if f == 0 else floor_h
		var e := f * _jetty
		var c2 := Vector2(nf.x, nf.y) * (e * 0.5)
		var s2 := _sz + Vector2(absf(nf.x), absf(nf.y)) * e
		var stone_ground := timbered and f == 0 and hash01(s + 77) < 0.35
		_cube("ashlar" if stone_ground else wall_mat, Vector3(c2.x, c2.y, z + h * 0.5), Vector3(s2.x, s2.y, h), sand if stone_ground else color)
		for face in 4:
			if not _exposed(face):
				continue
			var o := e if face == front else 0.0
			if timbered and not stone_ground:
				_timber_floor(face, z, h, o, f == 0, f)
			elif timbered:
				var length := _face_len(face)
				var n := maxi(1, floori(length / 240.0))
				for i in n:
					var a := _face_start(face) + (i + 0.5) * length / n
					if face == front and box.has_door and absf(a - box.door_along) < 150.0:
						continue
					_window(face, a, z + h * 0.55, 90.0, 120.0, o, 0.25, face * 977 + i * 13 + f * 3, false)
			else:
				var length := _face_len(face)
				var mod := 300.0 if palais else 230.0
				var n := maxi(1, floori((length - 80.0) / mod))
				var st0 := _face_start(face) + (length - n * mod) * 0.5
				for i in n:
					var a := st0 + (i + 0.5) * mod
					if f == 0 and face == front and box.has_door and absf(a - box.door_along) < mod * 0.8:
						continue
					var wh := (230.0 if f == 1 else 190.0) if palais else 150.0
					_window(face, a, z + h * 0.52, 115.0 if palais else 95.0, wh, o,
						0.45 if palais else (0.8 if box.kind == K.TORHAUS else 0.3), face * 977 + i * 13 + f * 3, false)
				_cube("ashlar", Vector3(c2.x, c2.y, z + h - 8), Vector3(s2.x + 24, s2.y + 24, 16), detail, [], FINE)
		z += h
		top_c = c2
		top_s = s2
	var body := z

	var ridge_x := (front <= 1) == box.gable_front
	var pitch_base := 30.0 if palais else (40.0 if box.kind == K.TORHAUS else (50.0 if stone else 55.0))
	var pitch := pitch_base if landmark else pitch_base + (vp - 0.5) * (6.0 if palais else 14.0)
	var over := 60.0 if palais else 30.0 + 35.0 * hash01(s * 103 + 47)
	var roof_h := _gable_roof(top_c, top_s, body, ridge_x, pitch, over, roof, wall_mat, color)
	box.height = body + roof_h

	for g: int in [0 if ridge_x else 2, 1 if ridge_x else 3]:
		if not _exposed(g):
			continue
		var half_w := (top_s.y if ridge_x else top_s.x) * 0.5
		var o := (_floors - 1) * _jetty if g == front else 0.0
		var mid := _c.y + top_c.y if ridge_x else _c.x + top_c.x
		if timbered:
			_cube("timber", _fp(g, mid, body + roof_h * 0.42, o + 2), _fs(g, half_w * 2.0 * 0.55, 16, 14), _timber, [], FINE)
			var tt := -half_w + 60.0
			while tt <= half_w - 60.0:
				var hp := roof_h * (1.0 - absf(tt) / half_w) - 25.0
				if hp >= 40.0:
					_cube("timber", _fp(g, mid + tt, body + hp * 0.5, o + 2), _fs(g, 15, hp, 13), _timber, [], FINE)
				tt += 115.0
			_window(g, mid, body + roof_h * 0.22, 70.0, 90.0, o, 0.18, g * 31 + 5, false)
			if roof_h > 500.0:
				_window(g, mid, body + roof_h * 0.58, 50.0, 60.0, o, 0.1, g * 37 + 9, false)
		elif stone and box.gable_front:
			for i in 5:
				var w := 2.0 * half_w * (1.0 - i / 5.0) + 30.0
				var zc := body + (i + 0.5) * roof_h / 5.0
				_cube("ashlar", _fp(g, mid, zc + 20, o + 15), _fs(g, w, roof_h / 5.0 + 40.0, 40), sand)
				for sd: float in [-1.0, 1.0]:
					_cube("ashlar", _fp(g, mid + sd * (w * 0.5 - 15), zc + roof_h / 10.0 + 50, o + 15), _fs(g, 30, 60, 40), sand, [], FINE)
			_window(g, mid, body + roof_h * 0.3, 70.0, 100.0, o + 34.0, 0.15, g * 41 + 3, false)

	# Gauben auf traufstaendigen Daechern
	if not box.gable_front and _face_len(front) > 850.0 and roof_h > 350.0:
		var nd := 2 if _face_len(front) > 1300.0 else 1
		var half_w := (top_s.y if ridge_x else top_s.x) * 0.5
		for d in nd:
			var a := _face_start(front) + _face_len(front) * (0.5 if nd == 1 else (0.3 if d == 0 else 0.7))
			var o := -half_w * 0.42 + (_floors - 1) * _jetty
			var zg := body + roof_h * 0.3
			_cube(wall_mat, _fp(front, a, zg + 70, o - 60), _fs(front, 150, 150, 120), color)
			_window(front, a, zg + 70, 70.0, 85.0, o, 0.2, 991 + d, false)
			_cube(_roof_mat(roof), _fp(front, a, zg + 158, o - 60), _fs(front, 180, 16, 150), roof)
	# Schornstein
	var off := (hash01(s + 3) - 0.5) * (top_s.x if ridge_x else top_s.y) * 0.6
	var chim := Vector3(top_c.x, top_c.y, body + roof_h * 0.8) + (Vector3(off, 0, 0) if ridge_x else Vector3(0, off, 0))
	_cube("brick", chim, Vector3(55, 70, roof_h * 0.5 + 120.0), Color8(128, 84, 68))
	chimneys.append(_w(chim + Vector3(0, 0, roof_h * 0.25 + 60.0)))

	if box.has_door:
		var big := box.kind == K.BALLHOF or box.kind == K.SCHENKE or palais
		_door(front, box.door_along, 170.0 if big else 105.0, 260.0 if big else 205.0, 0.0, stone or palais)

	if palais and box.has_door:
		for sd: float in [-1.0, 1.0]:
			_cyl("ashlar", _fp(front, box.door_along + sd * 140, 190, 45), Vector3(46, 46, 380), shade(color, 1.1))
		_cube("ashlar", _fp(front, box.door_along, 395, 60), _fs(front, 360, 30, 120), detail)
		_cube("iron", _fp(front, box.door_along, 440, 110), _fs(front, 340, 70, 6), Color8(34, 34, 34), [], FINE)
	if box.kind == K.SCHENKE:
		var a := box.door_along
		_cube("timber", _fp(front, a + 150, 360, 70), _fs(front, 8, 8, 140), _timber)
		_sign(front, a + 150, 330, box.sign_text, 22.0, Color8(220, 190, 120), 120.0)
		_light(_fp(front, a - 110, 250, 50), Color8(255, 170, 80), 11.0, 2.2)
		_cube("glow", _fp(front, a - 110, 250, 30), Vector3(22, 22, 32), Color(1.0, 0.66, 0.32))
		for i in 2:
			_cyl("planks", _fp(front, a - 260 - i * 90, 45, 70), Vector3(70, 70, 90), Color8(120, 84, 54))
	if box.kind == K.HALLER:
		_sign(front, box.door_along, 290, box.sign_text, 16.0, Color8(200, 190, 160), 4.0)
	if (box.kind == K.TORHAUS or box.kind == K.BALLHOF) and box.sign_text != "":
		_sign(front, box.door_along, 330.0 if box.kind == K.BALLHOF else 290.0, box.sign_text, 18.0, Color8(200, 190, 160), 6.0)

# --------------------------------------------------------------------------- Wahrzeichen

## Turmhelm aus gestapelten Stufen mit Kugel und Stange.
func _spire(base: Vector3, s0: float, s1: float, h: float, steps: int, round_shape: bool, mat: String, col: Color) -> void:
	for i in steps:
		var s := lerpf(s0, s1, (i + 0.5) / steps)
		var p := base + Vector3(0, 0, (i + 0.5) * h / steps)
		var size := Vector3(s, s, h / steps + 2.0)
		if round_shape:
			_cyl(mat, p, size, col)
		else:
			_cube(mat, p, size, col)
	_cube("iron", base + Vector3(0, 0, h + 40), Vector3(60, 60, 60), Color8(150, 122, 60))
	_cube("iron", base + Vector3(0, 0, h + 160), Vector3(12, 12, 200), Color8(40, 36, 30))

func _church() -> void:
	var box := _b
	var front := box.front_face
	var along_y := front >= 2
	var length := _sz.y if along_y else _sz.x
	var w := _sz.x if along_y else _sz.y
	var fs := -1.0 if front == 0 or front == 2 else 1.0
	var t := minf(w * 0.62, 1650.0)
	var wall := box.height
	var col := box.color
	var sand := Color8(142, 128, 104)
	var l3 := func(a: float, across: float, z: float) -> Vector3:
		return Vector3(across, a, z) if along_y else Vector3(a, across, z)
	var s3 := func(a: float, across: float, h: float) -> Vector3:
		return Vector3(across, a, h) if along_y else Vector3(a, across, h)

	var nave := length - t - w * 0.35
	var nave_c := -length * 0.5 + t + nave * 0.5 if fs < 0 else length * 0.5 - t - nave * 0.5
	_cube("brick", l3.call(nave_c, 0, wall * 0.5), s3.call(nave, w, wall), col)
	var choir := length * 0.5 - w * 0.175 if fs < 0 else -length * 0.5 + w * 0.175
	_cube("brick", l3.call(choir, 0, wall * 0.45), s3.call(w * 0.35, w * 0.78, wall * 0.9), col)
	_cube("brick", l3.call(choir - fs * w * 0.12, 0, wall * 0.45), s3.call(w * 0.5, w * 0.5, wall * 0.9), col, MeshBatcher.rot(0, 45))
	_gable_roof(Vector2(0, nave_c) if along_y else Vector2(nave_c, 0), Vector2(w, nave) if along_y else Vector2(nave, w),
		wall, not along_y, 58.0, 50.0, box.roof_color, "brick", col)
	var sill := wall * 0.5 - wall * 0.29 - 30.0
	_cube("ashlar", l3.call(nave_c, 0, 55), s3.call(nave + 30, w + 30, 110), sand)
	_cube("ashlar", l3.call(nave_c, 0, 118), s3.call(nave + 18, w + 18, 16), sand)
	_cube("ashlar", l3.call(nave_c, 0, sill), s3.call(nave + 26, w + 26, 22), sand)
	_cube("ashlar", l3.call(choir, 0, 55), s3.call(w * 0.35 + 30, w * 0.78 + 30, 110), sand)
	_cube("ashlar", l3.call(choir, 0, sill), s3.call(w * 0.35 + 26, w * 0.78 + 26, 22), sand)

	var bays := maxi(2, roundi(nave / 700.0))
	var buttress := shade(col, 0.85)
	for b in bays + 1:
		var a := nave_c - nave * 0.5 + b * nave / bays
		for s: float in [-1.0, 1.0]:
			_cube("brick", l3.call(a, s * (w * 0.5 + 55), wall * 0.42), s3.call(110, 110, wall * 0.84), buttress)
			_cube("brick", l3.call(a, s * (w * 0.5 + 30), wall * 0.88), s3.call(80, 60, wall * 0.16), buttress)
		if b == bays:
			continue
		var wc := a + nave / bays * 0.5
		for s: int in [-1, 1]:
			var face := (0 if s < 0 else 1) if along_y else (2 if s < 0 else 3)
			var along := (_c.y if along_y else _c.x) + wc
			var wh := wall * 0.58
			_window(face, along, wall * 0.5, 220.0, wh, 0.0, 0.08, b * 7 + s * 3, false)
			_cube("ashlar", _fp(face, along, wall * 0.5 - wh * 0.5 - 8.0, 10.0), _fs(face, 250, 22, 16), sand)
			if (b + (1 if s > 0 else 0)) % 2 == 0:
				var eh := 190.0 + float((b * 37 + s * 11) % 40)
				var ez := 135.0 + eh * 0.5
				_cube("ashlar", _fp(face, along, ez, 6.0), _fs(face, 112, eh, 12), sand, [], FINE)
				_cube("ashlar", _fp(face, along, ez - 8.0, 12.0), _fs(face, 84, eh - 46.0, 4), Color8(96, 90, 80), [], FINE)
				_diamond("ashlar", face, _fp(face, along, ez + eh * 0.5 + 14.0, 8.0), 80, 10, sand)
			_diamond("glass", face, _fp(face, along, wall * 0.5 + wh * 0.5 + 40, 1.0), 155, 4, DARK)

	var tower_c := -length * 0.5 + t * 0.5 if fs < 0 else length * 0.5 - t * 0.5
	var hs := maxf(wall + 800.0, box.extra * (0.7 if box.extra > 8000.0 else 0.62))
	_cube("brick", l3.call(tower_c, 0, hs * 0.5), s3.call(t, t, hs), col)
	var zg := 900.0
	while zg < hs:
		_cube("ashlar", l3.call(tower_c, 0, zg), s3.call(t + 30, t + 30, 40), sand)
		zg += 1300.0
	for face in 4:
		var nn: Vector3 = NORMALS[face]
		var tt := _tangent(face)
		var ctr: Vector3 = l3.call(tower_c, 0, 0) + nn * (t * 0.5 + 2.0)
		for k: float in [-1.0, 1.0]:
			_cube("glass", ctr + tt * (k * t * 0.2) + Vector3(0, 0, hs - 700), _fs(face, t * 0.22, 520, 4), DARK)
		_cyl("plain", ctr + nn * 6.0 + Vector3(0, 0, hs - 1500), Vector3(300, 300, 8), Color8(210, 200, 170), [tt, Vector3(0, 0, 1), nn])
		_cube("iron", ctr + nn * 12.0 + Vector3(0, 0, hs - 1450), _fs(face, 12, 110, 4), Color8(20, 18, 16))
		_cube("iron", ctr + nn * 12.0 + Vector3(0, 0, hs - 1500) + tt * 35.0, _fs(face, 75, 10, 4), Color8(20, 18, 16))
		var zw := 1400.0
		while zw < hs - 1800.0:
			_cube("glass", ctr + Vector3(0, 0, zw), _fs(face, 90, 260, 4), DARK)
			zw += 1100.0
	var copper := Color8(92, 134, 118)
	_spire(l3.call(tower_c, 0, hs), t * 0.86, 30.0, box.extra - hs, 12, false, "plain", copper)
	if box.extra > 8000.0:
		for c in 4:
			var ca := (-1.0 if c < 2 else 1.0) * t * 0.42
			var cb := (-1.0 if c % 2 == 1 else 1.0) * t * 0.42
			_spire(l3.call(tower_c + ca, cb, hs), 190.0, 14.0, 1100.0, 6, false, "plain", copper)
	if box.has_door:
		_door(front, _c.x if along_y else _c.y, 200.0, 380.0, 0.0, true)
	box.height = box.extra

func _rathaus() -> void:
	var box := _b
	var front := box.front_face
	var along_y := _sz.y >= _sz.x
	var body := 1000.0
	var col := box.color
	var sand := Color8(176, 160, 130)
	_cube("brick", Vector3(0, 0, body * 0.5), Vector3(_sz.x, _sz.y, body), col)
	_cube("ashlar", Vector3(0, 0, 500), Vector3(_sz.x + 20, _sz.y + 20, 30), sand)
	var roof_h := _gable_roof(Vector2.ZERO, _sz, body, not along_y, 56.0, 40.0, box.roof_color, "brick", col)
	var length := _face_len(front)
	var narc := maxi(3, floori(length / 420.0))
	for i in narc:
		var a := _face_start(front) + (i + 0.5) * length / narc
		_cube("glass", _fp(front, a, 170, 1.0), _fs(front, 260, 340, 4), DARK)
		_diamond("glass", front, _fp(front, a, 340, 1.0), 184, 4, DARK)
		_window(front, a, 750.0, 120.0, 260.0, 0.0, 0.15, i * 11 + 1, false)
		_diamond("glass", front, _fp(front, a, 900.0, 1.0), 84, 4, DARK)
	var stepped := func(face: int, mid: float, half_w: float, zb: float, hg: float) -> void:
		for i in 6:
			var wd := 2.0 * half_w * (1.0 - i / 6.0) + 40.0
			var zc := zb + (i + 0.5) * hg / 6.0
			_cube("brick", _fp(face, mid, zc + 30, 25), _fs(face, wd, hg / 6.0 + 60, 50), col)
			for sd: float in [-1.0, 1.0]:
				_cube("ashlar", _fp(face, mid + sd * (wd * 0.5 - 20), zc + hg / 12.0 + 90, 25), _fs(face, 34, 110, 50), sand)
			_cube("glass", _fp(face, mid, zc + 20, 51), _fs(face, maxf(40.0, wd * 0.12), hg / 6.0 * 0.55, 3), DARK)
	var end_a := 2 if along_y else 0
	var half_end := (_sz.x if along_y else _sz.y) * 0.5
	for face: int in [end_a, end_a + 1]:
		stepped.call(face, _c.x if along_y else _c.y, half_end, body, roof_h + 200.0)
	for z in 3:
		stepped.call(front, _face_start(front) + length * (0.25 + z * 0.25), 260.0, body, 700.0)
	_sign(front, _face_start(front) + length * 0.5, 470.0, box.sign_text, 20.0, Color8(210, 196, 160), 4.0)
	var back := front ^ 1
	var door_a := _face_start(back) + _face_len(back) * 0.76
	_door(back, door_a, 130.0, 220.0, 0.0, true)
	_light(_fp(back, door_a - 120, 260, 60), Color8(255, 170, 90), 8.0, 1.2)
	box.height = body + roof_h + 200.0

func _schloss() -> void:
	var box := _b
	var front := box.front_face
	var floor_h := 560.0
	var body := 3.0 * floor_h + 250.0
	var col := box.color
	var trim := shade(col, 1.1)
	_cube("ashlar", Vector3(0, 0, body * 0.5), Vector3(_sz.x, _sz.y, body), col)
	_cube("ashlar", Vector3(0, 0, 120), Vector3(_sz.x + 30, _sz.y + 30, 240), trim)
	for f in [1, 2, 3]:
		_cube("ashlar", Vector3(0, 0, f * floor_h + 100.0), Vector3(_sz.x + 30, _sz.y + 30, 70.0 if f == 3 else 30.0), trim)
	for face in 4:
		if not _exposed(face):
			continue
		var length := _face_len(face)
		var n := floori((length - 200.0) / 360.0)
		var st0 := _face_start(face) + (length - n * 360.0) * 0.5
		for f in 3:
			for i in n:
				var a := st0 + (i + 0.5) * 360.0
				if face == front and absf(a - box.door_along) < 1300.0 and f == 0:
					continue
				_window(face, a, 120.0 + f * floor_h + floor_h * 0.5, 140.0, 300.0 if f == 1 else 250.0, 0.0, 0.32, face * 1009 + f * 101 + i, false)
	var roof_h := _gable_roof(Vector2.ZERO, _sz, body, _sz.x >= _sz.y, 24.0, 60.0, box.roof_color, "ashlar", col)
	if box.has_door:
		var col_h := 1500.0
		var bright := shade(col, 1.15)
		for i in 6:
			var a := box.door_along + (i - 2.5) * 420.0
			_cyl("ashlar", _fp(front, a, 120 + col_h * 0.5, 380), Vector3(130, 130, col_h), bright)
			_cube("ashlar", _fp(front, a, 120 + col_h + 35, 380), _fs(front, 175, 70, 175), trim)
			_cube("ashlar", _fp(front, a, 140, 380), _fs(front, 170, 40, 170), trim)
		_cube("ashlar", _fp(front, box.door_along, 120 + col_h + 160, 260), _fs(front, 2700, 180, 540), trim)
		for k in 6:
			_cube("ashlar", _fp(front, box.door_along, 120 + col_h + 250 + k * 90, 300), _fs(front, 2650 * (1.0 - k / 6.0), 92, 360), trim)
		for st in 4:
			_cube("ashlar", _fp(front, box.door_along, 15 + st * 30, 520 + (3 - st) * 50), _fs(front, 2800, 30, 200 + (3 - st) * 100), trim)
		_door(front, box.door_along, 220.0, 420.0, 0.0, false)
		for s: float in [-1.0, 1.0]:
			_light(_fp(front, box.door_along + s * 700, 600, 300), Color8(255, 176, 96), 22.0, 3.0)
		_sign(front, box.door_along, 120 + col_h + 160, "ERNESTUS AUGUSTUS REX", 34.0, Color8(70, 64, 54), 540.0)
	box.height = body + roof_h

func _tower() -> void:
	var box := _b
	var d := minf(_sz.x, _sz.y)
	var h := box.height
	_cyl("ashlar", Vector3(0, 0, h * 0.5), Vector3(d, d, h), box.color)
	for m in 14:
		var a := m * TAU / 14.0
		_cube("ashlar", Vector3(cos(a) * d * 0.47, sin(a) * d * 0.47, h + 60), Vector3(90, 90, 120), box.color, MeshBatcher.rot(0, rad_to_deg(a)))
	for k in 4:
		for z in 3:
			var a := k * PI * 0.5 + z * 0.4
			_cube("glass", Vector3(cos(a) * (d * 0.5 + 1), sin(a) * (d * 0.5 + 1), 500 + z * 550), Vector3(6, 22, 90), DARK, MeshBatcher.rot(0, rad_to_deg(a)))
	_spire(Vector3(0, 0, h + 120), d * 0.92, 30.0, 900.0, 9, true, "slate", box.roof_color)
	_door(box.front_face, _c.y if box.front_face <= 1 else _c.x, 110.0, 200.0, 0.0, true)
	box.height = h + 1100.0

func _chapel() -> void:
	var box := _b
	var front := box.front_face
	var wall := box.height * 0.55
	var col := box.color
	var dark := shade(col, 0.85)
	var iron := Color8(36, 36, 40)
	_cube("ashlar", Vector3(0, 0, wall * 0.5), Vector3(_sz.x, _sz.y, wall), col)
	var along_y := _sz.y >= _sz.x
	var roof_h := _gable_roof(Vector2.ZERO, _sz, wall, not along_y, 58.0, 40.0, box.roof_color, "ashlar", col)
	for s: int in [-1, 1]:
		for i in 4:
			var t := -0.5 + (i + 0.5) / 4.0
			var p := Vector3(s * (_sz.x * 0.5 + 40), t * _sz.y, wall * 0.4) if along_y else Vector3(t * _sz.x, s * (_sz.y * 0.5 + 40), wall * 0.4)
			_cube("ashlar", p, Vector3(80, 80, wall * 0.8), dark)
			if i < 3:
				var face := (0 if s < 0 else 1) if along_y else (2 if s < 0 else 3)
				var along := _c.y + (t + 0.125) * _sz.y if along_y else _c.x + (t + 0.125) * _sz.x
				_cube("glass", _fp(face, along, wall * 0.5, 1.0), _fs(face, 120, wall * 0.5, 4), DARK)
	var rt := Vector3(0, -_sz.y * 0.32, wall + roof_h - 40) if along_y else Vector3(-_sz.x * 0.32, 0, wall + roof_h - 40)
	_cube("ashlar", rt + Vector3(0, 0, 150), Vector3(150, 150, 300), dark)
	_spire(rt + Vector3(0, 0, 300), 170.0, 12.0, 700.0, 7, false, "slate", box.roof_color)
	if box.has_door:
		_door(front, box.door_along, 120.0, 240.0, 0.0, true)
		var n: Vector3 = NORMALS[front]
		var t := _tangent(front)
		var base := _fp(front, box.door_along, 0, 0)
		for s: float in [-1.0, 1.0]:
			for k in 6:
				_cube("iron", base + n * (60.0 + k * 40.0) + t * (s * 70.0) + Vector3(0, 0, 50), Vector3(4, 4, 100), iron, [], FINE)
			_cube("iron", base + n * 160.0 + t * (s * 70.0) + Vector3(0, 0, 98), Vector3(220, 4, 4) if front <= 1 else Vector3(4, 220, 4), iron, [], FINE)
		_cube("planks", base + n * 30.0 + t * 140.0 + Vector3(0, 0, 90), _fs(front, 60, 180, 8), Color8(84, 58, 40))
	box.height = wall + roof_h + 1000.0

func _mill() -> void:
	var box := _b
	var front := box.front_face
	var h := 620.0
	_cube("plaster", Vector3(0, 0, h * 0.5), Vector3(_sz.x, _sz.y, h), box.color)
	for face in 4:
		var length := _face_len(face)
		for i in 3:
			_window(face, _face_start(face) + (i + 0.5) * length / 3, 420.0, 80.0, 100.0, 0.0, 0.25, face * 7 + i, true)
	var roof_h := _gable_roof(Vector2.ZERO, _sz, h, front >= 2, 50.0, 50.0, box.roof_color, "plaster", box.color)
	# Wasserrad auf der Flussseite (dreht sich ab Phase 4)
	var back := front ^ 1
	var axle: Vector3 = NORMALS[back]
	var t := _tangent(back)
	var up := Vector3(0, 0, 1)
	var hub := _fp(back, _face_mid(back), 260, 90)
	var wood := Color8(92, 68, 48)
	var rim := [t, up, axle]
	for side: float in [0.0, 110.0]:
		for k in 24:
			var a := k * TAU / 24.0
			var dir := t * cos(a) + up * sin(a)
			_cube("planks", hub + dir * 310.0 + axle * side, Vector3(86, 22, 24), wood, [dir.cross(axle), dir, axle])
		for k in 4:
			var a := k * PI / 4.0
			var dir := t * cos(a) + up * sin(a)
			_cube("planks", hub + axle * side, Vector3(620, 16, 16), wood, [dir, axle.cross(dir), axle])
	for k in 14:
		var a := k * TAU / 14.0
		var dir := t * cos(a) + up * sin(a)
		_cube("planks", hub + dir * 320.0 + axle * 55.0, Vector3(80, 12, 140), wood, [dir, axle.cross(dir), axle])
	_cyl("iron", hub - axle * 40.0, Vector3(40, 40, 220), Color8(40, 40, 40), rim)
	if box.has_door:
		_door(front, box.door_along, 140.0, 230.0, 0.0, false)
	box.height = h + roof_h

func _column() -> void:
	var h := _b.height
	_cube("ashlar", Vector3(0, 0, h * 0.5), Vector3(_sz.x, _sz.y, h), _b.color)
	_cube("ashlar", Vector3(0, 0, h + 20), Vector3(_sz.x + 30, _sz.y + 30, 40), _b.color)
	out.add("sphere", "ashlar", _w(Vector3(0, 0, h + 90)), Vector3(90, 90, 90), _b.color)

func _shed() -> void:
	var h := minf(_b.height, 320.0)
	_cube("planks", Vector3(0, 0, h * 0.5), Vector3(_sz.x, _sz.y, h), _b.color)
	var bx := _sz.x >= _sz.y
	var span := _sz.y if bx else _sz.x
	var tilt := 14.0
	var slope := span / cos(deg_to_rad(tilt)) + 40.0
	var p := Vector3(0, 0, h + span * 0.5 * tan(deg_to_rad(tilt)) * 0.5)
	_cube("roof_tile", p, Vector3(_sz.x + 40, slope, 12) if bx else Vector3(slope, _sz.y + 40, 12), _b.roof_color,
		MeshBatcher.rot(0, 0, tilt) if bx else MeshBatcher.rot(tilt, 0, 0))
	_b.height = h + 80.0

func _fence_or_wall() -> void:
	var h := _b.height
	if _b.kind != K.FENCE:
		_cube("ashlar", Vector3(0, 0, h * 0.5), Vector3(_sz.x, _sz.y, h), _b.color)
		_cube("ashlar", Vector3(0, 0, h + 7), Vector3(_sz.x + 12, _sz.y + 12, 14), shade(_b.color, 1.15))
		return
	var along_y := _sz.y >= _sz.x
	var length := _sz.y if along_y else _sz.x
	var t := -length * 0.5
	while t <= length * 0.5 + 1:
		_cube("planks", Vector3(0, t, h * 0.5) if along_y else Vector3(t, 0, h * 0.5), Vector3(12, 12, h), _b.color, [], FINE)
		t += 200.0
	for z: float in [h - 14, h * 0.4]:
		_cube("planks", Vector3(0, 0, z), Vector3(6, length, 10) if along_y else Vector3(length, 6, 10), _b.color, [], FINE)
