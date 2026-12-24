class_name CityDressing
extends RefCounted
## Strassengeraet des Stadtlebens (Port von UE BSCityLife: BuildDressing, BuildSignsAndLines,
## BuildStreetDetails, BuildGardens, BuildIvy, BuildRiver): Faesser, Kisten, Baenke, Holzstapel,
## Zunftschilder, Waescheleinen, Rinnsteine, Pumpen, Anschlaege, Gaerten, Efeu und Kaehne.
## Grundformen statt gescannter Modelle; Anzahl und Saatfolge folgen der UE-Fassung.

const C := WorldLayout.Kind
const VIEW := 70.0
const WOOD := Color(0.36, 0.25, 0.165)
const DARK_WOOD := Color(0.23, 0.157, 0.11)
const SACK := Color(0.59, 0.52, 0.39)
const IRON := Color(0.157, 0.157, 0.173)

var layout: WorldLayout
var batcher: MeshBatcher
var solids: StaticBody3D
var parent: Node3D
## Ein Efeublatt als Blickziel fuer Pruefbilder.
var ivy_probe := Transform3D.IDENTITY
## Ein Kahn als Blickziel fuer Pruefbilder.
var boat_probe := Vector3.ZERO
var _leaf_xf: Array[Transform3D] = []
var _leaf_col: Array[Color] = []
var data: Dictionary
var seed_value := 1
var altstadt := true
var prop_count := 0
var signs := 0
var pumps: Array[Vector2] = []

func _init(city_layout: WorldLayout, mesh_batcher: MeshBatcher, body: StaticBody3D, node: Node3D) -> void:
	layout = city_layout
	batcher = mesh_batcher
	solids = body
	parent = node

## Alles in der Reihenfolge der UE-Fassung aufbauen.
func build() -> void:
	_dressing()
	_signs_and_lines()
	_street_details()
	_gardens()
	_ivy()
	_river()

# ---------------------------------------------------------------- Bausteine

## Punkt relativ zu einem gedrehten Aufbau: vorn, rechts, Hoehe (cm).
static func at(p: Vector2, yaw: float, f: float, r: float, up: float) -> Vector3:
	var v := Vector2(f, r).rotated(deg_to_rad(yaw))
	return Vector3(p.x + v.x, p.y + v.y, up)

func _part(mesh: String, mat: String, p: Vector2, yaw: float, f: float, r: float, up: float, size: Vector3, color: Color,
		pitch: float = 0.0, roll: float = 0.0, view: float = VIEW) -> void:
	batcher.add(mesh, mat, at(p, yaw, f, r, up), size, color, MeshBatcher.rot(pitch, yaw, roll), view)

func _collide(p: Vector2, yaw: float, size: Vector3, up: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.y, size.z, size.x) * 0.01
	cs.shape = shape
	cs.position = WorldLayout.to_3d(p, up + size.z * 0.5)
	cs.rotation.y = -deg_to_rad(yaw)
	solids.add_child(cs)

## Ein Requisit aus Grundformen; zaehlt wie ein UE-Prop.
func _prop(kind: String, p: Vector2, yaw: float, size: Vector3, color: Color, collide: bool = false, up: float = 0.0) -> void:
	prop_count += 1
	var h := size.z
	match kind:
		"barrel":
			_part("barrel", "plain", p, yaw, 0, 0, up + h * 0.5, Vector3(size.x, size.y, h), color)
			for z in [0.22, 0.78]:
				_part("cyl", "iron", p, yaw, 0, 0, up + h * z, Vector3(size.x * 0.97, size.y * 0.97, 4), IRON)
		"bucket":
			_part("pail", "plain", p, yaw, 0, 0, up + h * 0.5, size, color)
			_part("cyl", "iron", p, yaw, 0, 0, up + h * 0.82, Vector3(size.x * 0.99, size.y * 0.99, 3), IRON)
			_part("cyl", "plain", p, yaw, 0, 0, up + h + 0.5, Vector3(size.x * 0.86, size.y * 0.86, 1), color.darkened(0.7))
			# Henkel
			for s: float in [-1.0, 1.0]:
				_part("cyl", "iron", p, yaw, 0, s * size.y * 0.3, up + h + 8, Vector3(2, 2, 20), IRON, 0.0, s * 40.0)
			_part("cyl", "iron", p, yaw, 0, 0, up + h + 15, Vector3(2, 2, size.y * 0.4), IRON, 0.0, 90.0)
		"basket":
			_part("cyl", "plain", p, yaw, 0, 0, up + h * 0.4, Vector3(size.x, size.y, h * 0.8), color)
			_part("cyl", "plain", p, yaw, 0, 0, up + h * 0.85, Vector3(size.x + 5.0, size.y + 5.0, h * 0.14), color.darkened(0.25))
		"crate":
			_part("box", "plain", p, yaw, 0, 0, up + h * 0.5, size, color)
			for z in [0.08, 0.92]:
				_part("box", "plain", p, yaw, 0, 0, up + h * z, Vector3(size.x + 3.0, size.y + 3.0, h * 0.12), color.darkened(0.3))
		"bench":
			# Lattenbank: Sitzlatten, geneigte Lehne, geschwungene Seitenteile mit Armlehne
			for f: float in [-11.0, 1.0, 13.0]:
				_part("box", "plain", p, yaw, f, 0, up + 45, Vector3(10, 150, 4), color)
			for z: float in [62.0, 76.0, 88.0]:
				var lean := -18.0 - (z - 45.0) * 0.16
				_part("box", "plain", p, yaw, lean, 0, up + z, Vector3(3, 150, 9), color.darkened(0.06), 10.0)
			for s: float in [-68.0, 68.0]:
				_part("leg", "plain", p, yaw, 15, s, up + 21, Vector3(9, 9, 42), color.darkened(0.3))
				_part("box", "plain", p, yaw, -22, s, up + 45, Vector3(5, 7, 94), color.darkened(0.25), 9.0)
				_part("box", "plain", p, yaw, -2, s, up + 40, Vector3(40, 6, 7), color.darkened(0.3))
				_part("box", "plain", p, yaw, -1, s, up + 64, Vector3(42, 8, 4), color.darkened(0.12), 0.0)
				_part("cyl", "plain", p, yaw, 16, s, up + 54, Vector3(5, 5, 19), color.darkened(0.25))
			_part("box", "plain", p, yaw, -2, 0, up + 14, Vector3(4, 136, 4), color.darkened(0.35))
		"sack":
			_part("sack", "plain", p, yaw, 0, 0, up + h * 0.5, Vector3(size.x, size.y, h), color)
			_part("cyl", "plain", p, yaw, 0, 0, up + h * 0.87, Vector3(size.x * 0.27, size.y * 0.27, 4), color.darkened(0.4))
		"broom":
			# Stiel leicht an die Wand gelehnt, unten ein gebundenes Reisigbuendel
			_part("cyl", "plain", p, yaw, -4, 0, up + h * 0.58, Vector3(4, 4, h * 0.84), color, -5.0)
			_part("twigs", "plain", p, yaw, 1, 0, up + 22, Vector3(32, 36, 46), Color(0.45, 0.36, 0.2), -5.0)
		"ladder":
			# zur Wand geneigt, Holme oben schmaler, runde Sprossen
			for s: float in [-1.0, 1.0]:
				_part("box", "plain", p, yaw, -14, s * 21.0, up + h * 0.5, Vector3(7, 4, h + 4), color, 6.0, s * 0.9)
			for k in int((h - 30.0) / 34.0):
				var z := 26.0 + k * 34.0
				_part("cyl", "plain", p, yaw, -14.0 - (z - h * 0.5) * 0.105, 0, up + z, Vector3(3.6, 3.6, 44.0 - z / h * 9.0),
					color.darkened(0.15), 0.0, 90.0)
		"barrow":
			# Mulde aus Brettern, Speichenrad vorn, durchgehende Holme und zwei Beine
			_part("tray", "plain", p, yaw, -4, 0, up + 52, Vector3(84, 66, 30), color, -4.0)
			_part("wheel", "plain", p, yaw, 50, 0, up + 25, Vector3(50, 7, 50), color.darkened(0.15))
			_part("cyl", "iron", p, yaw, 50, 0, up + 25, Vector3(4, 4, 30), IRON, 0.0, 90.0)
			for s: float in [-1.0, 1.0]:
				_part("box", "plain", p, yaw, -18, s * 20.0, up + 34, Vector3(142, 6, 6), color.darkened(0.2), 7.0)
				_part("cyl", "plain", p, yaw, -92, s * 20.0, up + 25, Vector3(5.5, 5.5, 20), color.darkened(0.4), 97.0)
				_part("box", "plain", p, yaw, -40, s * 22.0, up + 15, Vector3(7, 6, 32), color.darkened(0.25), -8.0)
				_part("box", "plain", p, yaw, 33, s * 13.0, up + 34, Vector3(7, 5, 22), color.darkened(0.25), 25.0)
		"weed":
			for k in 5:
				var a := k * 72.0 + yaw
				_part("prism", "plain", p, a, 8.0 + k * 2.0, 0, up + h * 0.3, Vector3(3, 16, h * (0.45 + 0.1 * (k % 3))), color.darkened(0.08 * (k % 2)), 12.0)
		"stool":
			_part("cyl", "plain", p, yaw, 0, 0, up + h - 4.0, Vector3(size.x, size.y, 7), color)
			for k in 3:
				_part("cyl", "plain", p, yaw + k * 120.0, 12, 0, up + h * 0.45, Vector3(5, 5, h * 0.9), color, 6.0)
		"jug":
			_part("jug", "plain", p, yaw, 0, 0, up + h * 0.5, Vector3(size.x, size.y, h), color)
			# Henkel
			for z: float in [0.62, 0.9]:
				_part("box", "plain", p, yaw, size.x * 0.3, 0, up + h * z, Vector3(size.x * 0.35, 3, 3), color.darkened(0.15))
			_part("box", "plain", p, yaw, size.x * 0.46, 0, up + h * 0.76, Vector3(3, 3, h * 0.3), color.darkened(0.15))
		"coil":
			_part("cyl", "plain", p, yaw, 0, 0, up + h * 0.3, Vector3(size.x, size.y, h * 0.6), color)
			_part("cyl", "plain", p, yaw, 0, 0, up + h * 0.6, Vector3(size.x * 0.4, size.y * 0.4, 3), color.darkened(0.6))
	if collide:
		_collide(p, yaw, size, up)

func _label(text: String, pos: Vector3, normal: Vector2, size_cm: float, color: Color, view: float = 30.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = size_cm * 0.01 / 48.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	var n := Vector3(normal.y, 0, -normal.x)
	l.transform = Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(pos.y, pos.z, -pos.x) * 0.01)
	l.visibility_range_end = view
	parent.add_child(l)

## Fassadenmasse: [laeuft entlang Y, feste Koordinate, Anfang, Ende].
static func face_span(r: Rect2, face: int) -> Array:
	var along_y := face <= 1
	var fixed: float = [r.position.x, r.end.x, r.position.y, r.end.y][face]
	return [along_y, fixed, r.position.y if along_y else r.position.x, r.end.y if along_y else r.end.x]

static func _on_face(along_y: bool, fixed: float, a: float) -> Vector2:
	return Vector2(fixed, a) if along_y else Vector2(a, fixed)

# ---------------------------------------------------------------- Strassengeraet an den Fassaden

func _dressing() -> void:
	var r := UERandom.new(seed_value)
	var houses := [C.FACHWERK, C.STEINHAUS, C.HALLER, C.SCHENKE, C.SCHUPPEN, C.TORHAUS]
	for b in layout.boxes:
		if not b.kind in houses or b.r.size.x < 300.0 or b.r.size.y < 300.0:
			continue
		for face in 4:
			if face != b.front_face and r.frand() > 0.35:
				continue
			var span := face_span(b.r, face)
			var n := CityLife.face_normal(face)
			var slots := maxi(1, int((span[3] - span[2]) / 420.0))
			var wall_yaw := rad_to_deg(n.angle())
			var t := Vector2(-n.y, n.x)
			for k in slots:
				if r.frand() > 0.45 or prop_count > 1400:
					continue
				var a: float = lerpf(span[2], span[3], (k + 0.5) / slots) + r.frand_range(-60.0, 60.0)
				if face == b.front_face and b.has_door and absf(a - b.door_along) < 180.0:
					continue
				var on_wall := _on_face(span[0], span[1], a)
				var p := on_wall + n * 50.0
				if layout.inside_solid(p, 30.0) or layout.inside_solid(on_wall + n * 260.0, 40.0) or layout.dist_to_water(p) < 300.0:
					continue
				var near_lamp := false
				for lp in layout.lamps:
					if (lp.p as Vector2).distance_to(p) < 140.0:
						near_lamp = true
						break
				if near_lamp:
					continue
				_wall_group(r, p, n, t, wall_yaw)

func _wall_group(r: UERandom, p: Vector2, n: Vector2, t: Vector2, wall_yaw: float) -> void:
	var roll := r.frand()
	if roll < 0.18:
		_prop("barrel", p, r.frand_range(0.0, 360.0), Vector3(62, 62, 92), WOOD, true)
		if r.frand() < 0.5:
			_prop("barrel", p + t * 70.0, r.frand_range(0.0, 360.0), Vector3(62, 62, 92), WOOD, true)
	elif roll < 0.32:
		_prop("crate", p, wall_yaw + r.frand_range(-12.0, 12.0), Vector3(62, 62, 60), DARK_WOOD, true)
		if r.frand() < 0.6:
			_prop("crate", p + t * 66.0, wall_yaw + r.frand_range(-12.0, 12.0), Vector3(55, 55, 52), DARK_WOOD, true)
		if r.frand() < 0.4:
			_prop("crate", p, wall_yaw + r.frand_range(-20.0, 20.0), Vector3(50, 50, 48), DARK_WOOD, false, 60.0)
	elif roll < 0.44:
		_prop("bucket", p, r.frand_range(0.0, 360.0), Vector3(32, 32, 34), WOOD)
		_prop("basket", p + t * 55.0, r.frand_range(0.0, 360.0), Vector3(46, 46, 36), Color(0.47, 0.376, 0.235))
	elif roll < 0.56:
		r.frand()
		_prop("bench", p - n * 8.0, wall_yaw, Vector3(50, 150, 90), WOOD, true)
	elif roll < 0.68:
		r.rand_range(0, 1)
		var yaw := wall_yaw + r.frand_range(-4.0, 4.0)
		var q := p - n * 14.0
		# Brennholz fuer den Winter: Rundhoelzer quer zur Wand gestapelt
		for row in 4:
			for c in 6 - row % 2:
				_part("cyl", "plain", q, yaw, 0, (c - 2.5 + (row % 2) * 0.5) * 21.0, 11.0 + row * 19.0, Vector3(20, 20, 70),
					Color(0.376, 0.306, 0.235).darkened(0.12 * ((c + row) % 3)), 90.0)
		_collide(q, yaw, Vector3(70, 140, 85))
		prop_count += 1
	elif roll < 0.78:
		for s in 3:
			_prop("sack", p + t * (s * 42.0 - 42.0), r.frand_range(0.0, 360.0), Vector3(52, 44, 62), SACK)
	elif roll < 0.86:
		if r.frand() < 0.5:
			_prop("broom", p - n * 30.0, wall_yaw, Vector3(30, 30, 135), WOOD)
		else:
			_prop("ladder", p - n * 30.0, wall_yaw, Vector3(20, 55, 290), WOOD)
	elif roll < 0.93:
		_prop("barrow", p + n * 20.0, wall_yaw + 90.0 + r.frand_range(-15.0, 15.0), Vector3(150, 70, 75), DARK_WOOD, true)
	elif roll < 0.965:
		for w in 3:
			var h := r.frand_range(35.0, 70.0)
			_prop("weed", p - n * 30.0 + t * (w * 50.0 - 50.0), r.frand_range(0.0, 360.0), Vector3(55, 55, h), Color(0.235, 0.314, 0.157))
	else:
		_prop("stool", p, r.frand_range(0.0, 360.0), Vector3(40, 40, 50), WOOD)
		_prop("jug", p + t * 40.0, r.frand_range(0.0, 360.0), Vector3(22, 22, 30), Color(0.59, 0.47, 0.353))

# ---------------------------------------------------------------- Zunftschilder und Waescheleinen

func _signs_and_lines() -> void:
	var r := UERandom.new(seed_value + 17)
	var trades: Array = data.get("trades", [])
	var cloths := [Color(0.86, 0.84, 0.78), Color(0.78, 0.776, 0.745), Color(0.59, 0.627, 0.706), Color(0.706, 0.59, 0.55), Color(0.9, 0.886, 0.84)]
	var lines := 0
	var iron := Color(0.11, 0.11, 0.118)
	for b in layout.boxes:
		if b.kind != C.FACHWERK and b.kind != C.STEINHAUS and b.kind != C.HALLER:
			continue
		var span := face_span(b.r, b.front_face)
		var n := CityLife.face_normal(b.front_face)
		var wall_yaw := rad_to_deg(n.angle())
		# Zunftschild am Ausleger neben der Ladentuer
		if b.has_door and r.frand() < 0.32 and signs < 90:
			var a := b.door_along + (-120.0 if r.frand() < 0.5 else 120.0)
			var w := _on_face(span[0], span[1], a)
			if not layout.inside_solid(w + n * 150.0, 20.0) and not trades.is_empty():
				_part("box", "iron", w, wall_yaw, 45, 0, 340, Vector3(90, 3, 3), iron)
				_part("box", "iron", w, wall_yaw, 45, 0, 325, Vector3(70, 2, 2), iron, -25.0)
				var hang := w + n * 70.0
				_part("box", "plain", w, wall_yaw, 70, 0, 300, Vector3(62, 4, 46), Color(0.243, 0.133, 0.086))
				var trade: String = trades[r.rand_range(0, trades.size() - 1)]
				var side := Vector2(-n.y, n.x)
				for s in [-1.0, 1.0]:
					var tp: Vector2 = hang + side * (s * 2.6)
					_label(trade, Vector3(tp.x, tp.y, 296), side * s, 10.0, Color(0.77, 0.627, 0.353))
				signs += 1
		# Waescheleine quer ueber eine enge Gasse
		if r.frand() < 0.16 and lines < 40:
			var a: float = lerpf(span[2], span[3], r.frand_range(0.3, 0.7))
			var w := _on_face(span[0], span[1], a)
			var width := -1.0
			var d := 150.0
			while d < 950.0:
				if layout.inside_solid(w + n * d, 0.0):
					width = d
					break
				d += 25.0
			if width > 320.0 and width < 900.0:
				var mid := w + n * (width * 0.5)
				var hz := r.frand_range(420.0, 520.0)
				_part("box", "plain", mid, wall_yaw, 0, 0, hz, Vector3(width, 1.2, 1.2), Color(0.59, 0.55, 0.47))
				var num := r.rand_range(3, 6)
				for c in num:
					var along := (c + 0.5) / num - 0.5
					var col: Color = cloths[r.rand_range(0, cloths.size() - 1)]
					var ht := r.frand_range(40.0, 80.0)
					var wd := r.frand_range(35.0, 75.0)
					_part("box", "plain", mid + n * (along * width * 0.85), wall_yaw, 0, 0, hz - ht * 0.5 - 2.0, Vector3(wd, 1.5, ht), col.darkened(0.25), 0.0, r.frand_range(-4.0, 4.0))
				lines += 1

# ---------------------------------------------------------------- Rinnsteine, Pumpen, Anschlaege

func _street_details() -> void:
	var r := UERandom.new(seed_value + 131)
	for g in layout.ground:
		if g.type != WorldLayout.Ground.COBBLE:
			continue
		var rect: Rect2 = g.r
		var along_x := rect.size.x > rect.size.y
		var length := rect.size.x if along_x else rect.size.y
		var width := rect.size.y if along_x else rect.size.x
		if width < 300.0 or width > 1400.0 or length < width * 2.5:
			continue
		var pieces := maxi(1, int(length / 400.0))
		for k in pieces:
			var a0 := -length * 0.5 + (k + 0.08) * length / pieces
			var a1 := -length * 0.5 + (k + 0.92) * length / pieces
			var p := rect.get_center() + (Vector2((a0 + a1) * 0.5, 0) if along_x else Vector2(0, (a0 + a1) * 0.5))
			if layout.inside_solid(p, 60.0):
				continue
			batcher.box("plain", Vector3(p.x, p.y, 4.4), Vector3(a1 - a0, 44, 2) if along_x else Vector3(44, a1 - a0, 2), Color(0.1, 0.1, 0.11), [], VIEW)
	# Schwengelpumpen und Ziehbrunnen auf Plaetzen
	var want := 6 if altstadt else 3
	for attempt in 300:
		if pumps.size() >= want or layout.nodes.is_empty():
			break
		var nd := layout.nodes[r.rand_range(0, layout.nodes.size() - 1)]
		if layout.room_at(nd) != null:
			continue
		var oy := r.frand_range(-260.0, 260.0)
		var ox := r.frand_range(-260.0, 260.0)
		var p := nd + Vector2(ox, oy)
		if layout.inside_solid(p, 320.0) or layout.dist_to_water(p) < 500.0:
			continue
		var clash := false
		for o in layout.nodes:
			if o.distance_to(p) < 170.0:
				clash = true
				break
		for m in layout.markers:
			if (m.p as Vector2).distance_to(p) < 400.0:
				clash = true
				break
		for o in pumps:
			if o.distance_to(p) < 6000.0:
				clash = true
				break
		if clash:
			continue
		var yaw := r.frand_range(0.0, 360.0)
		if pumps.size() % 2 == 1:
			_well(p, yaw)
		else:
			_pump(p, yaw)
		pumps.append(p)
	_posters(r)

func _pump(p: Vector2, yaw: float) -> void:
	var iron := Color(0.133, 0.15, 0.14)
	var stone := Color(0.55, 0.51, 0.44)
	_part("box", "plain", p, yaw, 0, 0, 12, Vector3(70, 70, 24), stone)
	_part("pump", "iron", p, yaw, 0, 0, 119, Vector3(36, 36, 190), iron)
	# Speirohr
	_part("cyl", "iron", p, yaw, 30, 0, 140, Vector3(9, 9, 40), iron, 70.0)
	_part("box", "iron", p, yaw, -10, 0, 175, Vector3(70, 5, 5), iron, 25.0)
	_part("box", "plain", p, yaw, 85, 0, 22, Vector3(70, 110, 44), stone.darkened(0.12))
	_part("box", "water", p, yaw, 85, 0, 43, Vector3(58, 98, 4), Color(0.05, 0.06, 0.08))
	_collide(p, yaw, Vector3(70, 70, 200))
	prop_count += 1

func _well(p: Vector2, yaw: float) -> void:
	for k in 14:
		_part("box", "plain", p, k * 360.0 / 14.0, 70, 0, 42, Vector3(20, 36, 84), Color(0.47, 0.43, 0.39).darkened(0.1 * (k % 2)))
	_part("cyl", "water", p, yaw, 0, 0, 55, Vector3(130, 130, 4), Color(0.05, 0.06, 0.08))
	# Galgen mit Winde, Seil und Kurbel
	for s: float in [-1.0, 1.0]:
		_part("box", "plain", p, yaw, 0, s * 78.0, 130, Vector3(12, 12, 190), DARK_WOOD)
		_part("box", "plain", p, yaw, 0, s * 62.0, 205, Vector3(8, 42, 8), DARK_WOOD, 0.0, s * 40.0)
	_part("box", "plain", p, yaw, 0, 0, 230, Vector3(14, 180, 12), DARK_WOOD)
	_part("barrel", "plain", p, yaw, 0, 0, 176, Vector3(20, 20, 144), WOOD, 0.0, 90.0)
	_part("cyl", "iron", p, yaw, 0, 92, 176, Vector3(4, 4, 18), IRON, 0.0, 90.0)
	_part("cyl", "iron", p, yaw, 0, 100, 165, Vector3(4, 4, 24), IRON)
	_part("cyl", "plain", p, yaw, 9, 0, 122, Vector3(3, 3, 108), Color(0.47, 0.39, 0.275))
	_part("pail", "plain", p, yaw, 9, 0, 78, Vector3(30, 30, 32), WOOD)
	_collide(p, yaw, Vector3(150, 150, 85))
	prop_count += 1
	_prop("bucket", p + Vector2(115, 0).rotated(deg_to_rad(yaw)), yaw + 40.0, Vector3(34, 34, 36), Color(0.353, 0.275, 0.196))

func _posters(r: UERandom) -> void:
	var heads: Array = data.get("poster_heads", [])
	var posters := 0
	for b in layout.boxes:
		if posters >= 60 or (b.kind != C.FACHWERK and b.kind != C.STEINHAUS) or r.frand() > 0.12:
			continue
		var span := face_span(b.r, b.front_face)
		var n := CityLife.face_normal(b.front_face)
		var a: float = lerpf(span[2], span[3], r.frand_range(0.2, 0.8))
		if b.has_door and absf(a - b.door_along) < 160.0:
			a = b.door_along + (170.0 if a > b.door_along else -170.0)
		var w := _on_face(span[0], span[1], a)
		if layout.inside_solid(w + n * 80.0, 10.0) or heads.is_empty():
			continue
		var old := r.frand() < 0.4
		var zc := r.frand_range(140.0, 175.0)
		var ht := r.frand_range(46.0, 70.0)
		var wd := r.frand_range(34.0, 52.0)
		var roll := r.frand_range(-4.0, 4.0)
		_part("box", "plain", w, rad_to_deg(n.angle()), 1.5, 0, zc, Vector3(1, wd, ht), Color(0.627, 0.55, 0.41) if old else Color(0.77, 0.72, 0.61), 0.0, roll, 45.0)
		var tp := w + n * 2.7
		_label(heads[r.rand_range(0, heads.size() - 1)], Vector3(tp.x, tp.y, zc + ht * 0.32), n, 5.0, Color(0.12, 0.094, 0.08), 18.0)
		posters += 1

# ---------------------------------------------------------------- Gaerten

func _gardens() -> void:
	var r := UERandom.new(seed_value + 911)
	var soil := Color(0.18, 0.133, 0.094)
	var pole := Color(0.36, 0.28, 0.196)
	for gi in layout.gardens.size():
		var g := layout.gardens[gi]
		var along_x := g.size.x >= g.size.y
		var length := (g.size.x if along_x else g.size.y) - 200.0
		var width := (g.size.y if along_x else g.size.x) - 160.0
		var c := g.get_center()
		var ax := Vector2(1, 0) if along_x else Vector2(0, 1)
		var cr := Vector2(0, 1) if along_x else Vector2(1, 0)
		var yaw := 0.0 if along_x else 90.0
		# Mittelweg, links und rechts Beete
		var rows := maxi(2, int(width / 135.0))
		for row in rows:
			var off := -width * 0.5 + 67.5 + row * 135.0
			if absf(off) < 70.0:
				continue
			var bc := c + cr * off
			_part("box", "plain", bc, yaw, 0, 0, 2, Vector3(length, 90, 12), soil)
			var kind := r.frand()
			var step := 55.0 if kind < 0.5 else (24.0 if kind < 0.75 else 80.0)
			var t := -length * 0.5 + 40.0
			while t < length * 0.5 - 30.0:
				var p := bc + ax * t + cr * r.frand_range(-10.0, 10.0)
				t += step
				if kind < 0.5:
					if r.frand() < 0.12:
						continue
					var sz := r.frand_range(0.7, 0.95)
					var variant := r.rand_range(0, 2)
					var head_col: Color = [Color(0.31, 0.40, 0.17), Color(0.40, 0.47, 0.22), Color(0.30, 0.16, 0.22)][variant]
					var turn := r.frand_range(0.0, 360.0)
					_part("sphere", "plain", p, turn, 0, 0, 16, Vector3(17, 17, 15) * sz, head_col, 0.0, 0.0, 45.0)
					for leaf in 7:
						_leaf(p, 9.0 + 3.0 * float(leaf % 2), turn + leaf * 51.4, 0.95 - 0.3 * float(leaf % 2), 13.0 * sz,
							0.42 * sz, head_col.darkened(0.12 * float(leaf % 3)))
				elif kind < 0.75:
					var h := r.frand_range(28.0, 42.0)
					var turn := r.frand_range(0.0, 360.0)
					for leaf in 5:
						_leaf(p, 6.0 + h * 0.6, turn + leaf * 72.0, 0.18 + 0.1 * float(leaf % 3), 4.0, h * 0.011,
							Color(0.29, 0.40, 0.19), 0.28)
				else:
					# abgeerntet: Grasbueschel und Stoppeln
					if r.frand() < 0.6:
						var h := r.frand_range(18.0, 30.0)
						_prop("weed", p, r.frand_range(0.0, 360.0), Vector3(45, 45, h), Color(0.353, 0.314, 0.196))
		# Bohnenstangen als Zelt
		if r.frand() < 0.6:
			var bp := c + ax * (length * 0.5 - 60.0) + cr * (width * 0.5 - 60.0)
			for k in 5:
				_part("cyl", "plain", bp, k * 72.0, 28, 0, 100, Vector3(4, 4, 210), pole, 14.0)
		# Regentonne, Giesskanne, manchmal Schubkarre
		var tp := c - ax * (length * 0.5 - 30.0) + cr * (width * 0.5 - 30.0)
		_prop("barrel", tp, r.frand_range(0.0, 360.0), Vector3(60, 60, 90), Color(0.353, 0.275, 0.196), true)
		_prop("jug", tp + ax * 70.0, r.frand_range(0.0, 360.0), Vector3(30, 30, 32), Color(0.353, 0.353, 0.353))
		if r.frand() < 0.4:
			_prop("barrow", c + ax * (length * 0.5 - 90.0) - cr * (width * 0.5 - 60.0), yaw + r.frand_range(-30.0, 30.0), Vector3(150, 70, 75), DARK_WOOD, true)
		# Unkraut am Zaun
		for k in 26:
			var side := r.rand_range(0, 3)
			var e: Vector2
			if side < 2:
				e = Vector2(g.position.x + 30.0 if side == 0 else g.end.x - 30.0, r.frand_range(g.position.y, g.end.y))
			else:
				e = Vector2(r.frand_range(g.position.x, g.end.x), g.position.y + 30.0 if side == 2 else g.end.y - 30.0)
			var s := r.frand_range(0.22, 0.45)
			if k % 3 == 0:
				var h := r.frand_range(40.0, 80.0)
				_prop("weed", e, r.frand_range(0.0, 360.0), Vector3(60, 60, h), Color(0.235, 0.314, 0.157))
				continue
			var turn := r.frand_range(0.0, 360.0)
			for leaf in 4:
				_leaf(e, 32.0 * s, turn + leaf * 90.0, 0.35, 7.0, s * 1.4, Color(0.42, 0.45, 0.27), 0.6)
		# Vogelscheuche in jedem vierten Garten
		if gi % 4 == 1:
			var sp := c + ax * (length * 0.18)
			var turn := r.frand_range(0.0, 360.0)
			_part("cyl", "plain", sp, turn, 0, 0, 90, Vector3(6, 6, 180), pole)
			_part("cyl", "plain", sp, turn, 0, 0, 140, Vector3(5, 5, 120), pole, 0.0, 90.0)
			_part("box", "plain", sp, turn, 0, 0, 118, Vector3(26, 46, 60), Color(0.275, 0.235, 0.19))
			_part("sphere", "plain", sp, turn, 0, 0, 172, Vector3(22, 22, 26), SACK)
			_part("cyl", "plain", sp, turn, 0, 0, 190, Vector3(40, 40, 3), Color(0.157, 0.133, 0.11))
			_part("cyl", "plain", sp, turn, 0, 0, 198, Vector3(22, 22, 16), Color(0.157, 0.133, 0.11))
	_commit_foliage(_leaf_xf, _leaf_col, 60.0)

# ---------------------------------------------------------------- Efeu und Wilder Wein

func _ivy() -> void:
	var r := UERandom.new(seed_value + 401)
	var tints := [Color(0.16, 0.3, 0.13), Color(0.11, 0.22, 0.1), Color(0.44, 0.12, 0.07), Color(0.45, 0.22, 0.08)]
	var patches := 0
	var leaves: Array[Transform3D] = []
	var shades: Array[Color] = []
	for b in layout.boxes:
		# Die Kirche fuellt ihr Grundrissrechteck nicht aus: dort haengt Laub in der Luft
		var church := b.kind == C.KAPELLE
		if patches >= 45 or b.kind == C.KIRCHE or not (church or b.kind == C.FACHWERK or b.kind == C.STEINHAUS or b.kind == C.HALLER):
			continue
		for face in 4:
			if r.frand() > (0.35 if church else 0.07):
				continue
			var span := face_span(b.r, face)
			var n := CityLife.face_normal(face)
			var width: float = minf(span[3] - span[2] - 40.0, r.frand_range(160.0, 380.0))
			if width < 120.0:
				continue
			# an einer Hausecke
			var ac: float = span[2] + width * 0.5 + 10.0 if r.frand() < 0.5 else span[3] - width * 0.5 - 10.0
			var foot := _on_face(span[0], span[1], ac)
			if layout.inside_solid(foot + n * 60.0, 10.0):
				continue
			if face == b.front_face and b.has_door and absf(ac - b.door_along) < width * 0.5 + 80.0:
				continue
			var hmax := minf(b.height * 0.85, r.frand_range(280.0, 650.0))
			var tint := r.rand_range(0, 1) if r.frand() < 0.55 else r.rand_range(2, 3)
			var tan := Vector2(-n.y, n.x)
			var yaw := rad_to_deg(n.angle())
			for c in int(width * hmax / 950.0):
				var v := pow(r.frand(), 1.3)
				var u := r.frand_range(-0.5, 0.5)
				var pw := foot + tan * (u * width * (1.0 - v * 0.7)) + n * r.frand_range(3.0, 9.0)
				var turn := r.frand_range(0.0, 360.0)
				var sc := r.frand_range(0.38, 0.62)
				var col: Color = tints[(tint ^ 1) if r.frand() < 0.15 else tint]
				# Blattbueschel flach an der Wand, leicht abstehend und verdreht
				var out := Vector3(n.y, 0, -n.x)
				var facing := Basis.looking_at(-out, Vector3.UP)
				var tilt := Basis(facing.x, deg_to_rad(sin(turn) * 22.0)) * Basis(out, deg_to_rad(turn)) * facing
				leaves.append(Transform3D(tilt.scaled(Vector3.ONE * sc), WorldLayout.to_3d(pw, 20.0 + v * hmax) + out * 0.03))
				shades.append(col)
			patches += 1
	if not leaves.is_empty():
		ivy_probe = leaves[0]
	_commit_foliage(leaves, shades, 70.0)

## Ein Blatt: Hoehe (cm), Richtung (Grad), Neigung (0 = steht, 1 = liegt), Abstand von der Mitte (cm), Groesse (m).
func _leaf(p: Vector2, up: float, turn: float, lean: float, reach: float, size: float, color: Color, narrow: float = 1.0) -> void:
	var yaw := deg_to_rad(turn)
	var out := Vector3(sin(yaw), 0, -cos(yaw))
	var basis := Basis.looking_at(-out, Vector3.UP)
	basis = Basis(basis.x, lean * PI * 0.5) * basis
	_leaf_xf.append(Transform3D(basis.scaled_local(Vector3(size * narrow, size, size)),
		WorldLayout.to_3d(p, up) + out * reach * 0.01))
	_leaf_col.append(color)

## Blattkarten als ein MultiMesh.
func _commit_foliage(leaves: Array[Transform3D], shades: Array[Color], view_m: float) -> void:
	if leaves.is_empty():
		return
	var card := QuadMesh.new()
	card.size = Vector2(0.9, 0.9)
	card.material = TreeFactory.new().leaf_card_material()
	# je Gebiet ein MultiMesh, damit die Sichtweite vom Ort der Blaetter aus zaehlt
	var chunks := {}
	for i in leaves.size():
		var at := leaves[i].origin
		var key := Vector2i(floori(at.x / MeshBatcher.CHUNK_M), floori(at.z / MeshBatcher.CHUNK_M))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(i)
	for key: Vector2i in chunks:
		var ids: Array = chunks[key]
		var centre := Vector3((key.x + 0.5) * MeshBatcher.CHUNK_M, 0, (key.y + 0.5) * MeshBatcher.CHUNK_M)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = card
		mm.instance_count = ids.size()
		for k in ids.size():
			var xf := leaves[ids[k]]
			xf.origin -= centre
			mm.set_instance_transform(k, xf)
			mm.set_instance_color(k, shades[ids[k]].srgb_to_linear())
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position = centre
		node.visibility_range_end = view_m
		parent.add_child(node)

# ---------------------------------------------------------------- Leine: Kaehne und Stege

func _river() -> void:
	var r := UERandom.new(seed_value + 307)
	var boats := 0
	var piers := 0
	for g in layout.ground:
		if g.type != WorldLayout.Ground.WATER:
			continue
		var rect: Rect2 = g.r
		if minf(rect.size.x, rect.size.y) < 700.0:
			continue
		var along_x := rect.size.x > rect.size.y
		var length := rect.size.x if along_x else rect.size.y
		for side in 2:
			var sign_in := 1.0 if side == 0 else -1.0
			var inward := Vector2(0, sign_in) if along_x else Vector2(sign_in, 0)
			var edge: float
			if along_x:
				edge = rect.position.y if side == 0 else rect.end.y
			else:
				edge = rect.position.x if side == 0 else rect.end.x
			var steps := int(length / 700.0)
			for k in steps:
				var a := (rect.position.x if along_x else rect.position.y) + (k + 0.5) * length / steps
				var bank := Vector2(a, edge) if along_x else Vector2(edge, a)
				var land := bank - inward * 250.0
				if layout.dist_to_water(land) < 120.0 or layout.inside_solid(land, 30.0) or layout.room_at(land) != null:
					continue
				var pick := r.frand()
				if pick < 0.33 and boats < 14:
					var yaw := (0.0 if along_x else 90.0) + (0.0 if r.frand() < 0.5 else 180.0) + r.frand_range(-6.0, 6.0)
					var lit := r.frand() < 0.4
					_boat(bank + inward * 150.0, yaw, lit, boats)
					if not layout.inside_solid(land, 40.0):
						_prop("coil", land, r.frand_range(0.0, 360.0), Vector3(50, 50, 20), Color(0.47, 0.39, 0.275))
					boats += 1
				elif pick < 0.42 and piers < 3:
					var yaw := rad_to_deg(inward.angle())
					for plank in 12:
						_part("box", "plain", bank, yaw, -40.0 + plank * 32.0, 0, 12, Vector3(28, 160, 6), WOOD.darkened(0.1 * (plank % 3)))
					for s in [-70.0, 70.0]:
						for f in [20.0, 180.0, 320.0]:
							_part("cyl", "plain", bank, yaw, f, s, -20, Vector3(14, 14, 80), DARK_WOOD)
					_prop("coil", bank + inward * 120.0, r.frand_range(0.0, 360.0), Vector3(70, 70, 25), Color(0.47, 0.39, 0.275), false, 15.0)
					piers += 1

## Leinekahn: flacher Boden, schraege Bordwaende, spitzer Bug, Spiegel am Heck.
func _boat(p: Vector2, yaw: float, lit: bool, variant: int) -> void:
	var hull: Color = [Color(0.227, 0.165, 0.118), Color(0.173, 0.133, 0.11), Color(0.275, 0.204, 0.14)][variant % 3]
	var length := 460.0 + (variant % 3) * 60.0
	var boat := FigureBody.prop("kahn")
	boat.position = WorldLayout.to_3d(p, 0.0)
	boat.rotation.y = -deg_to_rad(yaw)
	boat.scale = Vector3(1.0, 1.0, length / 500.0)
	for mi: MeshInstance3D in boat.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("pants_color", hull.lightened(0.08))
		mi.visibility_range_end = 90.0
	parent.add_child(boat)
	boat_probe = boat.position
	if lit:
		_part("cyl", "iron", p, yaw, -length * 0.5 + 30.0, 0, 100, Vector3(4, 4, 120), IRON)
		_part("box", "glow", p, yaw, -length * 0.5 + 30.0, 0, 168, Vector3(12, 12, 16), Color(1.0, 0.6, 0.26))
		var light := OmniLight3D.new()
		var lp := at(p, yaw, -length * 0.5 + 30.0, 0, 160)
		light.position = WorldLayout.to_3d(Vector2(lp.x, lp.y), lp.z)
		light.light_color = Color(1.0, 0.62, 0.3)
		light.light_energy = 0.9
		light.omni_range = 6.5
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 12.0
		parent.add_child(light)
