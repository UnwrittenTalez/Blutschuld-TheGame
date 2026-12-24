class_name InteriorFurniture
extends RefCounted
## Moebel aus Grundformen (UE ABSInterior::BuildFurniture). Je Art eine Funktion, damit sich spaeter
## einzelne Arten durch erzeugte Modelle ersetzen lassen. Rahmen: x = vorn, y = seitlich, z = hoch.

## Reihenfolge wie UE EBSFurn (geht in die Zufallsvarianten ein).
const KINDS := ["coffin", "sarcophagus", "table", "chair", "bench", "bed", "cot", "shelf", "cabinet", "desk", "counter",
	"barrel", "barrel_rack", "crate", "sacks", "fireplace", "stove", "candelabra", "chandelier", "pillar", "altar", "pew",
	"pulpit", "rug", "painting", "clock", "archive_shelf", "judge_bench", "dock", "stairs", "piano", "op_table", "screen",
	"millstone", "gear", "brickwall", "bones", "hatch", "tapestry", "organ"]

## Ein Moebelstueck im Aufbau.
class Piece:
	extends RefCounted
	var k: InteriorKit
	var style: InteriorStyle
	var at: Vector2
	var frame: Array
	var yaw: float
	var sx: float
	var sy: float
	var sz: float
	var variant: int
	var seed_value: int

	## Teil im Moebel-Rahmen; r = UE-Rotator (pitch, yaw, roll).
	func b(l: Array, x: float, y: float, z: float, w: float, d: float, h: float, r := Vector3.ZERO, mesh := "box") -> void:
		var e := MeshBatcher.rot(r.x, r.y, r.z)
		var axes := []
		for v: Vector3 in e:
			axes.append((frame[0] as Vector3) * v.x + (frame[1] as Vector3) * v.y + (frame[2] as Vector3) * v.z)
		var off: Vector3 = (frame[0] as Vector3) * x + (frame[1] as Vector3) * y
		k.part(l, at + Vector2(off.x, off.y), z, Vector3(w, d, h), axes, mesh)

	func cyl(l: Array, x: float, y: float, z: float, w: float, d: float, h: float, r := Vector3.ZERO) -> void:
		b(l, x, y, z, w, d, h, r, "cyl")

	func ball(l: Array, x: float, y: float, z: float, w: float, d: float, h: float, r := Vector3.ZERO) -> void:
		b(l, x, y, z, w, d, h, r, "sphere")

	func candle(x: float, y: float, z: float) -> void:
		cyl(InteriorKit.look("plain", Color8(226, 218, 196)), x, y, z + 9, 5, 5, 18)
		ball(InteriorKit.look("glow", Color8(255, 170, 80)), x, y, z + 22, 3, 3, 7)

	func rnd(i: int) -> float:
		return BuildingBuilder.hash01(seed_value + i)

static func _l(mat: String, r: int, g: int, bl: int) -> Array:
	return [mat, Color8(r, g, bl)]

static func wood() -> Array: return _l("planks", 92, 66, 44)
static func dark_wood() -> Array: return _l("planks", 58, 41, 28)
static func polished() -> Array: return _l("plain", 62, 34, 22)
static func iron() -> Array: return _l("iron", 36, 36, 36)
static func brass() -> Array: return _l("iron", 176, 136, 62)
static func stone() -> Array: return _l("ashlar", 122, 116, 104)
static func marble() -> Array: return _l("plain", 206, 202, 194)
static func linen() -> Array: return _l("plain", 206, 202, 190)
static func red_cloth() -> Array: return _l("plain", 110, 18, 22)
static func paper() -> Array: return _l("plain", 198, 186, 156)
static func black() -> Array: return _l("plain", 10, 10, 12)

## Baut das Moebel f ({"kind","p","yaw","size","var"}); false bei unbekannter Art.
static func build(k: InteriorKit, style: InteriorStyle, f: Dictionary) -> bool:
	var index := KINDS.find(f.kind)
	if index < 0:
		push_warning("Unbekanntes Moebel: %s" % f.kind)
		return false
	var m := Piece.new()
	m.k = k
	m.style = style
	m.at = f.p
	m.yaw = f.yaw
	m.frame = MeshBatcher.rot(0, f.yaw)
	var size: Vector3 = f.size
	m.sx = size.x
	m.sy = size.y
	m.sz = size.z
	m.variant = f["var"]
	m.seed_value = int(m.at.x * 0.37 + m.at.y * 1.91) + index * 977
	Callable(InteriorFurniture, "_" + String(f.kind)).call(m)
	return true

static func _coffin(m: Piece) -> void:
	# Sechseckige Sargform mit Sockel, Beschlaegen und Griffen
	var casket := "casket"
	m.b(dark_wood(), 0, 0, 4, m.sx + 6, m.sy + 6, 8, Vector3.ZERO, casket)
	m.b(dark_wood(), 0, 0, m.sz * 0.39, m.sx, m.sy, m.sz * 0.72, Vector3.ZERO, casket)
	m.b(red_cloth(), 0, 0, m.sz * 0.75, m.sx - 14, m.sy - 14, 2, Vector3.ZERO, casket)
	m.ball(linen(), -m.sx * 0.36, 0, m.sz * 0.77, 30, m.sy * 0.55, 11)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.22, 0.16]:
			m.cyl(iron(), m.sx * x, s * (m.sy * 0.46), m.sz * 0.42, 4, 4, 24, Vector3(90, 0, 0))
			for e: float in [-11.0, 11.0]:
				m.ball(brass(), m.sx * x + e, s * (m.sy * 0.46), m.sz * 0.42, 6, 8, 6)
	var lid_y := m.sy * 0.5 + 22.0 if m.variant == 1 else 0.0
	var lid_z := m.sz * 0.55 if m.variant == 1 else m.sz * 0.75 + 4.0
	var lean := Vector3(0, 0, -68) if m.variant == 1 else Vector3.ZERO
	m.b(dark_wood(), 0, lid_y, lid_z, m.sx + 4, m.sy + 4, 7, lean, casket)
	m.b(wood(), 0, lid_y, lid_z + 5, m.sx * 0.86, m.sy * 0.74, 4, lean, casket)
	if m.variant != 1:
		m.b(brass(), -m.sx * 0.08, 0, lid_z + 8, m.sx * 0.3, 4, 1.5)
		m.b(brass(), -m.sx * 0.14, 0, lid_z + 8, 4, m.sy * 0.34, 1.5)

static func _sarcophagus(m: Piece) -> void:
	m.b(stone(), 0, 0, m.sz * 0.4, m.sx, m.sy, m.sz * 0.8)
	m.b(stone(), 0, 0, m.sz * 0.06, m.sx + 16, m.sy + 16, m.sz * 0.12)
	m.b(stone(), 0, 0, m.sz * 0.88, m.sx + 10, m.sy + 10, m.sz * 0.16)
	m.b(stone(), -m.sx * 0.05, 0, m.sz + 6, m.sx * 0.62, m.sy * 0.34, 14)
	m.ball(stone(), -m.sx * 0.36, 0, m.sz + 10, 26, m.sy * 0.26, 22)
	if m.variant != 1:
		return
	for i in range(-1, 2):
		m.b(iron(), i * m.sx * 0.3, 0, m.sz * 0.55, 10, m.sy + 14, m.sz * 0.95)
	for i in 6:
		m.b(iron(), m.sx * 0.5 + 20 + i * 12, (i % 2) * 10.0 - 5.0, 3, 12, 6, 3, Vector3(0, i * 37.0, 0))

static func _table(m: Piece) -> void:
	if m.variant == 2:
		# Pult mit aufgeschlagenem Buch
		var tilt := Vector3(-18, 0, 0)
		m.b(dark_wood(), 0, 0, m.sz * 0.45, m.sx * 0.4, m.sy * 0.4, m.sz * 0.9)
		m.b(dark_wood(), 0, 0, m.sz - 4, m.sx, m.sy, 6, tilt)
		m.b(_l("plain", 70, 26, 20), 2, 0, m.sz + 2, m.sx * 0.8, m.sy * 0.95, 4, tilt)
		m.b(paper(), 2, 0, m.sz + 5, m.sx * 0.74, m.sy * 0.88, 3, tilt)
		m.b(red_cloth(), 2, 0, m.sz - 10, 2, 3, 30)
		return
	m.b(polished() if m.variant == 1 else wood(), 0, 0, m.sz - 3, m.sx, m.sy, 6)
	if m.variant == 1:
		m.b(_l("plain", 40, 62, 46), 0, 0, m.sz + 0.5, m.sx - 30, m.sy - 30, 1.5)
	var lx := m.sx * 0.5 - 8
	var ly := m.sy * 0.5 - 8
	for a: float in [-1.0, 1.0]:
		for c: float in [-1.0, 1.0]:
			m.b(dark_wood(), a * lx, c * ly, (m.sz - 6) * 0.5, 9, 9, m.sz - 6, Vector3.ZERO, "leg")
		m.b(dark_wood(), a * lx, 0, m.sz - 11, 3, m.sy - 20, 10)
		m.b(dark_wood(), 0, a * ly, m.sz - 11, m.sx - 20, 3, 10)
	if m.sx > 300:
		for i: float in [-1.0, 1.0]:
			m.b(dark_wood(), i * m.sx * 0.25, 0, (m.sz - 6) * 0.5, 9, 9, m.sz - 6)
		for i in 6:
			m.b(paper(), -m.sx * 0.4 + i * m.sx * 0.16, (1 if i % 2 else -1) * m.sy * 0.25, m.sz + 2, 30, 22, 1, Vector3(0, i * 13.0, 0))
		m.cyl(black(), 0, 0, m.sz + 4, 8, 8, 8)
	elif m.k.room.style == "schankstube":
		var mug := _l("plain", 150, 140, 120)
		# Steinzeugkruege mit Henkel
		for at: Vector2 in [Vector2(m.sx * 0.2, m.sy * 0.15), Vector2(-m.sx * 0.25, -m.sy * 0.1)]:
			m.b(mug, at.x, at.y, m.sz + 9, 13, 13, 17, Vector3.ZERO, "jug")
			m.b(mug, at.x, at.y + 8, m.sz + 9.5, 2.5, 2, 9)
			for h: float in [5.0, 14.0]:
				m.b(mug, at.x, at.y + 6, m.sz + h, 2.5, 5, 2)
		m.candle(0, 0, m.sz)

static func _chair(m: Piece) -> void:
	var w := polished() if m.variant == 1 else wood()
	var lx := m.sx * 0.5 - 4
	var ly := m.sy * 0.5 - 4
	m.b(w, 0, 0, 43, m.sx, m.sy, 4)
	if m.variant == 1:
		m.ball(red_cloth(), 0, 0, 45, m.sx - 6, m.sy - 6, 10)
	for c: float in [-1.0, 1.0]:
		m.b(w, lx, c * ly, 21, 6, 6, 42, Vector3.ZERO, "leg")
		# Hinterbein und Lehnenholm aus einem Stueck, leicht nach hinten geneigt
		m.cyl(w, -lx, c * ly, 21, 4.5, 4.5, 42)
		m.cyl(w, -lx - 3, c * ly, 45 + (m.sz - 45) * 0.5, 4.5, 4.5, m.sz - 45, Vector3(7, 0, 0))
		m.ball(w, -lx - 3 - (m.sz - 45) * 0.06, c * ly, m.sz, 6, 6, 6)
		m.b(w, 0, c * ly, 16, m.sx - 8, 2.5, 2.5)
		m.b(w, 0, c * ly, 39, m.sx - 8, 3, 6)
	m.b(w, lx, 0, 39, 3, m.sy - 8, 6)
	m.b(w, -lx - 5, 0, m.sz - 8, 3, m.sy - 6, 11, Vector3(7, 0, 0))
	if m.variant == 1:
		m.b(red_cloth(), -lx - 3, 0, 45 + (m.sz - 45) * 0.45, 3, m.sy - 16, (m.sz - 45) * 0.55, Vector3(7, 0, 0))
		for c: float in [-1.0, 1.0]:
			m.b(w, -2, c * ly, 66, m.sx - 4, 6, 4)
			m.cyl(w, lx - 4, c * ly, 55, 4, 4, 22)
	else:
		for i in range(-1, 2):
			m.b(w, -lx - 3, i * m.sy * 0.2, 45 + (m.sz - 52) * 0.5, 2, 5, m.sz - 56, Vector3(7, 0, 0))

static func _bench(m: Piece) -> void:
	for i: float in [-1.0, 1.0]:
		m.b(wood(), i * m.sx * 0.25, 0, m.sz - 2.5, m.sx * 0.48, m.sy, 5)
	for c: float in [-1.0, 1.0]:
		var y := c * (m.sy * 0.5 - 14)
		for a: float in [-1.0, 1.0]:
			m.b(dark_wood(), a * (m.sx * 0.5 - 6), y, (m.sz - 5) * 0.5, 8, 8, m.sz - 5, Vector3.ZERO, "leg")
		m.b(dark_wood(), 0, y, m.sz - 9, m.sx - 12, 4, 8)
	m.b(dark_wood(), 0, 0, m.sz * 0.3, 4, m.sy - 28, 6)

static func _pew(m: Piece) -> void:
	m.b(wood(), 0, 0, 45, m.sx * 0.66, m.sy, 5)
	m.b(wood(), -m.sx * 0.5 + 3, 0, 45 + (m.sz - 45) * 0.5, 5, m.sy, m.sz - 45)
	for c: float in [-1.0, 1.0]:
		m.b(dark_wood(), 0, c * m.sy * 0.5, m.sz * 0.5, m.sx, 6, m.sz)
	m.b(dark_wood(), m.sx * 0.5 - 6, 0, 14, 12, m.sy, 8)

static func _bed(m: Piece) -> void:
	# Gestell mit gedrechselten Fuessen, gerundete Matratze, Decke mit Umschlag, Kissen
	for a: float in [-1.0, 1.0]:
		for c: float in [-1.0, 1.0]:
			m.b(dark_wood(), a * (m.sx * 0.5 - 7), c * (m.sy * 0.5 - 7), 14, 13, 13, 28, Vector3.ZERO, "leg")
		m.b(dark_wood(), 0, a * (m.sy * 0.5 - 4), 32, m.sx - 8, 7, 14)
	m.b(linen(), 0, 0, 48, m.sx - 12, m.sy - 18, 18)
	var cover := red_cloth() if m.variant == 1 else _l("plain", 70, 62, 54)
	for c: float in [-1.0, 1.0]:
		m.cyl(linen(), 0, c * (m.sy * 0.5 - 9), 48, 18, 18, m.sx - 12, Vector3(90, 0, 0))
		m.cyl(cover, m.sx * 0.14, c * (m.sy * 0.5 - 7), 52, 16, 16, m.sx * 0.66, Vector3(90, 0, 0))
		m.b(cover, m.sx * 0.14, c * (m.sy * 0.5 + 1), 40, m.sx * 0.66, 2, 24)
	m.b(cover, m.sx * 0.14, 0, 58, m.sx * 0.66, m.sy - 14, 6)
	m.cyl(linen(), m.sx * 0.14 - m.sx * 0.33, 0, 59, 12, 12, m.sy - 12, Vector3(0, 0, 90))
	m.ball(linen(), -m.sx * 0.5 + 27, 0, 63, 34, m.sy * 0.74, 17)
	# Kopfbrett mit gerundetem Abschluss
	m.b(dark_wood(), -m.sx * 0.5 + 4, 0, 62, 7, m.sy - 14, 82)
	m.cyl(dark_wood(), -m.sx * 0.5 + 4, 0, 103, 9, 9, m.sy - 14, Vector3(0, 0, 90))
	for c: float in [-1.0, 1.0]:
		m.b(dark_wood(), -m.sx * 0.5 + 4, c * (m.sy * 0.5 - 5), 60, 12, 12, 118, Vector3.ZERO, "leg")
	if m.variant != 1:
		return
	for a: float in [-1.0, 1.0]:
		for c: float in [-1.0, 1.0]:
			m.b(polished(), a * (m.sx * 0.5 - 5), c * (m.sy * 0.5 - 5), 120, 11, 11, 240, Vector3.ZERO, "leg")
			m.ball(brass(), a * (m.sx * 0.5 - 5), c * (m.sy * 0.5 - 5), 254, 10, 10, 14)
	# Himmel: Rahmen, Stoffdecke mit Volant aus Boegen, gefaltete Vorhaenge am Kopfende
	m.b(red_cloth(), 0, 0, 244, m.sx - 4, m.sy - 4, 3)
	for c: float in [-1.0, 1.0]:
		m.b(polished(), 0, c * m.sy * 0.5, 242, m.sx, 5, 7)
		m.b(polished(), c * m.sx * 0.5, 0, 242, 5, m.sy, 7)
		for i in 11:
			m.ball(red_cloth(), -m.sx * 0.45 + i * m.sx * 0.09, c * (m.sy * 0.5 + 1), 236, m.sx * 0.095, 3, 26)
		for i in 7:
			m.ball(red_cloth(), c * (m.sx * 0.5 + 1), -m.sy * 0.42 + i * m.sy * 0.14, 236, 3, m.sy * 0.15, 26)
		for i in 7:
			var x := -m.sx * 0.5 + 8.0 + i * 7.0
			m.cyl(red_cloth(), x, c * (m.sy * 0.5 + 1 + (i % 2) * 3), 148, 9, 9, 178 - (i % 3) * 4)
		m.cyl(brass(), -m.sx * 0.5 + 29, c * (m.sy * 0.5 + 3), 108, 12, 12, 52, Vector3(90, 0, 0))

static func _cot(m: Piece) -> void:
	if m.variant == 1:
		# Strohsack: bauchige Polster nebeneinander
		var straw := _l("plain", 168, 138, 80)
		for i in 4:
			m.ball(straw, -m.sx * 0.36 + i * m.sx * 0.24, 0, 11, m.sx * 0.34, m.sy + 4, 26 - (i % 2) * 4)
	else:
		m.b(wood(), 0, 0, m.sz - 5, m.sx, m.sy, 6)
		for c: float in [-1.0, 1.0]:
			m.cyl(dark_wood(), 0, c * (m.sy * 0.5 - 3), m.sz - 3, 7, 7, m.sx + 8, Vector3(90, 0, 0))
			for a: float in [-1.0, 1.0]:
				m.cyl(dark_wood(), a * (m.sx * 0.5 - 14), c * (m.sy * 0.5 - 6), (m.sz - 8) * 0.5, 5, 5, m.sz - 2, Vector3(a * 14.0, 0, 0))
	var top := 22.0 if m.variant == 1 else m.sz
	var blanket := _l("plain", 92, 72, 52)
	m.b(blanket, m.sx * 0.1, 0, top + 2, m.sx * 0.66, m.sy - 6, 5, Vector3(0, 2, 0))
	for c: float in [-1.0, 1.0]:
		m.cyl(blanket, m.sx * 0.1, c * (m.sy * 0.5 - 3), top + 1, 7, 7, m.sx * 0.66, Vector3(90, 2, 0))
	m.cyl(blanket, m.sx * 0.45, 0, top + 6, 14, 14, m.sy - 2, Vector3(0, 0, 90))
	m.ball(linen(), -m.sx * 0.37, 0, top + 7, 32, m.sy * 0.68, 14)

static func _shelf(m: Piece) -> void:
	for c: float in [-1.0, 1.0]:
		m.b(dark_wood(), 0, c * (m.sy * 0.5 - 2), m.sz * 0.5, m.sx, 4, m.sz)
	m.b(dark_wood(), -m.sx * 0.5 + 2, 0, m.sz * 0.5, 3, m.sy, m.sz)
	const LEVELS := 5
	for lv in LEVELS:
		var z := 6 + lv * (m.sz - 10) / (LEVELS - 1)
		m.b(wood(), 0, 0, z, m.sx, m.sy - 6, 3)
		if lv == LEVELS - 1:
			continue
		var n := 14 if m.variant == 2 else 7
		for i in n:
			var h1 := m.rnd(lv * 31 + i * 7)
			if h1 < 0.18:
				continue
			var y := -m.sy * 0.5 + 10 + (m.sy - 20) * (i + 0.5) / n
			if m.variant == 1:
				m.cyl(_l("plain", 150, 128, 96) if h1 > 0.6 else _l("plain", 90, 70, 52), 2, y, z + 14, 12, 12, 26)
			elif m.variant == 2:
				var bk := _l("plain", 90, 30, 24) if h1 > 0.66 else (_l("plain", 40, 52, 40) if h1 > 0.4 else _l("plain", 120, 100, 70))
				m.b(bk, 0, y, z + 15, m.sx * 0.75, 6, 28 + h1 * 6)
			else:
				m.b(_l("plain", 110, 90, 66), 0, y, z + 12, m.sx * 0.6, 14, 22)

static func _archive_shelf(m: Piece) -> void:
	for c: float in [-1.0, 1.0]:
		m.b(dark_wood(), 0, c * (m.sy * 0.5 - 3), m.sz * 0.5, m.sx, 6, m.sz)
	m.b(dark_wood(), 0, 0, m.sz * 0.5, 3, m.sy, m.sz)
	const LEVELS := 6
	for lv in LEVELS:
		var z := 8 + lv * (m.sz - 14) / (LEVELS - 1)
		m.b(wood(), 0, 0, z, m.sx, m.sy - 8, 3)
		if lv == LEVELS - 1:
			continue
		var n := floori((m.sy - 20) / 11.0)
		for side: int in [-1, 1]:
			for i in n:
				var h1 := m.rnd(lv * 131 + i * 17 + side * 7)
				if h1 < 0.08:
					continue
				var fm := paper() if h1 > 0.7 else (_l("plain", 120, 52, 40) if h1 > 0.45 else _l("plain", 96, 86, 62))
				m.b(fm, side * m.sx * 0.24, -m.sy * 0.5 + 12 + i * 11.0, z + 18, m.sx * 0.42, 8, 32 + h1 * 4, Vector3(0, 0, (h1 - 0.5) * 6.0))

static func _cabinet(m: Piece) -> void:
	var w := _l("iron", 44, 50, 46) if m.variant == 3 else (_l("planks", 108, 80, 50) if m.variant == 1 else polished())
	if m.variant != 1:
		m.b(w, 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
	m.b(w, 2, 0, m.sz + 6, m.sx + 6, m.sy + 8, 12)
	if m.variant == 1:
		# Apothekerschrank: Schubladen unten, oben offenes Fach hinter Sprossentueren
		var low := m.sz * 0.42
		m.b(w, 0, 0, low * 0.5, m.sx, m.sy, low)
		m.b(dark_wood(), -m.sx * 0.5 + 2, 0, (low + m.sz) * 0.5, 4, m.sy - 8, m.sz - low)
		for c: float in [-1.0, 1.0]:
			m.b(w, 0, c * (m.sy * 0.5 - 3), (low + m.sz) * 0.5, m.sx, 6, m.sz - low)
		for r in 2:
			for c in 4:
				var dy := -m.sy * 0.5 + (c + 0.5) * m.sy / 4
				m.b(_l("plain", 136, 104, 70), m.sx * 0.5 + 1, dy, low * (0.3 + 0.42 * r), 2, m.sy / 4 - 6, low * 0.34)
				m.ball(brass(), m.sx * 0.5 + 3, dy, low * (0.3 + 0.42 * r), 3, 3, 3)
		for lv in 3:
			var z := low + lv * (m.sz - low) / 3.0
			m.b(wood(), 0, 0, z, m.sx - 4, m.sy - 8, 3)
			for c in 7:
				var h := 13.0 + m.rnd(lv * 13 + c) * 14.0
				var glass := _l("glass", 60, 90, 70) if m.rnd(lv * 7 + c) < 0.5 else _l("plain", 120, 78, 40)
				m.b(glass, m.sx * 0.12, -m.sy * 0.5 + 12 + c * (m.sy - 24) / 6.0, z + h * 0.5 + 1.5, 9, 9, h, Vector3.ZERO, "jug")
		for c: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			m.b(w, m.sx * 0.5, c * (m.sy * 0.5 - 3), (low + m.sz) * 0.5, 3, 5 if absf(c) != 0.5 else 2, m.sz - low)
		for z: float in [low + 2.0, (low + m.sz) * 0.5, m.sz - 3.0]:
			m.b(w, m.sx * 0.5, 0, z, 3, m.sy - 6, 3 if z > low + 3.0 and z < m.sz - 4.0 else 6)
	elif m.variant == 3:
		m.cyl(brass(), m.sx * 0.5 + 2, 0, m.sz * 0.55, 3, 22, 22)
		m.b(iron(), m.sx * 0.5 + 2, m.sy * 0.3, m.sz * 0.5, 4, 6, m.sz * 0.4)
	else:
		for s: float in [-1.0, 1.0]:
			m.b(w, m.sx * 0.5 + 1, s * m.sy * 0.25, m.sz * 0.5, 3, m.sy * 0.5 - 8, m.sz - 30)
			m.ball(brass(), m.sx * 0.5 + 4, s * 6.0, m.sz * 0.5, 4, 4, 4)
		if m.variant == 2:
			for r in 6:
				m.b(_l("planks", 90, 64, 40), m.sx * 0.5 + 1, 0, 14 + r * (m.sz - 30) / 6, 3, m.sy - 14, 10)

static func _desk(m: Piece) -> void:
	if m.variant == 1:
		# Stehpult mit Kontorbuch
		var tilt := Vector3(-14, 0, 0)
		for a: float in [-1.0, 1.0]:
			for c: float in [-1.0, 1.0]:
				m.b(dark_wood(), a * (m.sx * 0.5 - 4), c * (m.sy * 0.5 - 4), m.sz * 0.45, 6, 6, m.sz * 0.9)
		m.b(dark_wood(), 0, 0, m.sz - 6, m.sx, m.sy, 6, tilt)
		m.b(_l("plain", 60, 30, 22), 0, 0, m.sz - 2, m.sx * 0.7, m.sy * 0.7, 3, tilt)
		m.b(paper(), 0, 0, m.sz, m.sx * 0.64, m.sy * 0.64, 2, tilt)
		m.b(red_cloth(), 4, m.sy * 0.2, m.sz + 1, 10, 2, 1, tilt)
		m.cyl(black(), -m.sx * 0.3, m.sy * 0.4, m.sz - 2, 6, 6, 7)
		return
	m.b(polished(), 0, 0, m.sz - 2, m.sx, m.sy, 4)
	m.b(dark_wood(), 0, m.sy * 0.3, (m.sz - 4) * 0.5, m.sx - 6, m.sy * 0.36, m.sz - 4)
	for r in 3:
		m.b(wood(), m.sx * 0.5 - 2, m.sy * 0.3, 14 + r * 22, 2, m.sy * 0.3, 16)
	for a: float in [-1.0, 1.0]:
		m.b(dark_wood(), a * (m.sx * 0.5 - 4), -m.sy * 0.5 + 4, (m.sz - 4) * 0.5, 6, 6, m.sz - 4)
	m.b(paper(), 0, -m.sy * 0.1, m.sz + 0.5, 30, 22, 1, Vector3(0, 8, 0))
	m.cyl(black(), -m.sx * 0.2, m.sy * 0.25, m.sz + 3, 6, 6, 6)
	m.candle(-m.sx * 0.25, -m.sy * 0.35, m.sz)

static func _counter(m: Piece) -> void:
	m.b(dark_wood(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
	m.b(polished(), 4, 0, m.sz + 3, m.sx + 14, m.sy + 10, 6)
	for i in floori(m.sy / 70.0):
		m.b(wood(), m.sx * 0.5 + 1, -m.sy * 0.5 + 35 + i * 70, m.sz * 0.5, 2, 56, m.sz - 24)
	m.cyl(brass(), m.sx * 0.5 + 6, 0, 10, 4, 4, m.sy, Vector3(0, 0, 90))
	for i in 5:
		var h1 := m.rnd(i)
		m.cyl(_l("plain", 150, 140, 120), 10 - h1 * 20, -m.sy * 0.4 + i * m.sy * 0.2, m.sz + 14, 11, 11, 18)
	m.cyl(brass(), -m.sx * 0.3, m.sy * 0.1, m.sz + 20, 6, 6, 34)

static func _barrel(m: Piece) -> void:
	m.b(wood(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz, Vector3.ZERO, "barrel")
	for z: float in [0.15, 0.85]:
		m.cyl(iron(), 0, 0, m.sz * z, m.sx * 0.95, m.sy * 0.95, 5)

static func _barrel_rack(m: Piece) -> void:
	m.b(dark_wood(), 0, 0, 12, m.sx, m.sy, 18)
	for c: float in [-1.0, 1.0]:
		m.b(dark_wood(), 0, c * m.sy * 0.45, 30, m.sx, 10, 40)
	var d := minf(m.sx - 6, 85.0)
	var n := maxi(1, floori(m.sy / (d + 6)))
	var lie := Vector3(90, 0, 0)
	for i in n:
		var y := -m.sy * 0.5 + (m.sy / n) * (i + 0.5)
		m.b(wood(), 0, y, 22 + d * 0.5, d, d, m.sx - 4, lie, "barrel")
		m.cyl(iron(), 0, y, 22 + d * 0.5, d + 1, d + 1, 5, lie)
		m.cyl(_l("planks", 60, 44, 30), m.sx * 0.5 - 1, y, 22 + d * 0.5, d - 6, d - 6, 3, lie)
		m.cyl(brass(), m.sx * 0.5 + 2, y, 22 + d * 0.3, 4, 4, 10, lie)
		if i < n - 1 and m.sz > 120:
			m.cyl(wood(), 0, y + m.sy / n * 0.5, 22 + d * 1.35, d * 0.8, d * 0.8, m.sx - 10, lie)

static func _crate(m: Piece) -> void:
	var turn := Vector3(0, m.rnd(0) * 20.0 - 10.0, 0)
	m.b(wood(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz, turn)
	m.b(dark_wood(), 0, 0, m.sz * 0.5, m.sx + 2, 8, m.sz + 2, turn)
	if m.rnd(3) > 0.5:
		m.b(wood(), 4, -3, m.sz + m.sz * 0.35, m.sx * 0.75, m.sy * 0.75, m.sz * 0.7, Vector3(0, m.rnd(5) * 60.0, 0))

static func _sacks(m: Piece) -> void:
	for i in 5:
		var h1 := m.rnd(i * 11)
		var h2 := m.rnd(i * 23)
		# stehende Saecke am Boden, die oberen liegen quer
		var lying := i >= 3
		m.b(_l("plain", 150, 128, 90), (h1 - 0.5) * m.sx * 0.6, (h2 - 0.5) * m.sy * 0.6, 68 if lying else 30,
			46, 42, 60, Vector3(90.0 if lying else 0.0, h1 * 90.0, (h2 - 0.5) * 10.0), "sack")

static func _fireplace(m: Piece) -> void:
	var sur := _l("plain", 112, 104, 94) if m.k.room.style in ["kammer", "ratssaal"] else stone()
	for c: float in [-1.0, 1.0]:
		m.b(sur, 0, c * (m.sy * 0.5 - 18), (m.sz - 30) * 0.5, m.sx, 36, m.sz - 30)
	m.b(sur, 6, 0, m.sz - 15, m.sx + 12, m.sy + 24, 30)
	m.b(sur, 12, 0, m.sz + 2, m.sx + 20, m.sy + 36, 6)
	m.b(_l("plain", 16, 14, 12), -m.sx * 0.5 + 6, 0, (m.sz - 30) * 0.5, 12, m.sy - 40, m.sz - 30)
	m.b(sur, m.sx * 0.5 + 10, 0, 2, 40, m.sy + 20, 4)
	m.b(_l("glow", 255, 80, 20), -2, 0, 9, 30, m.sy * 0.45, 6)
	for i in 3:
		m.cyl(dark_wood(), -4, (i - 1) * 18.0, 16, 14, 14, m.sy * 0.42, Vector3(0, 90 + (i - 1) * 12.0, 90))
	for i in 4:
		m.b(_l("glow", 255, 150, 60), -2, (i - 1.5) * 16.0, 30 + m.rnd(i) * 10, 6, 10, 26 + m.rnd(i * 3) * 20,
			Vector3(0, 0, (m.rnd(i * 5) - 0.5) * 30.0))
	var room_h := m.k.room.height
	m.b(m.style.upper, -m.sx * 0.2, 0, m.sz + (room_h - m.sz) * 0.5, m.sx * 0.6, m.sy * 0.75, room_h - m.sz)
	for c: float in [-0.25, 0.25]:
		m.cyl(brass(), 14, m.sy * c, m.sz + 16, 6, 6, 22)

static func _stove(m: Piece) -> void:
	var tile := _l("brick", 54, 80, 64)
	m.b(tile, 0, 0, m.sz * 0.42, m.sx, m.sy, m.sz * 0.84)
	m.b(tile, 0, 0, m.sz * 0.9, m.sx * 0.8, m.sy * 0.8, m.sz * 0.12)
	m.b(_l("plain", 70, 96, 78), 0, 0, m.sz * 0.97, m.sx + 8, m.sy + 8, 8)
	m.b(iron(), m.sx * 0.5 + 1, 0, 40, 3, 34, 30)
	m.b(_l("glow", 255, 90, 30), m.sx * 0.5 + 2, 0, 34, 2, 24, 3)
	var room_h := m.k.room.height
	m.cyl(iron(), -m.sx * 0.2, 0, m.sz + (room_h - m.sz) * 0.5, 18, 18, room_h - m.sz)

static func _candelabra(m: Piece) -> void:
	m.cyl(brass(), 0, 0, 3, 40, 40, 6)
	m.cyl(brass(), 0, 0, (m.sz - 24) * 0.5, 6, 6, m.sz - 24)
	m.b(brass(), 0, 0, m.sz - 24, 6, 54, 4)
	for i in range(-1, 2):
		m.cyl(brass(), 0, i * 24.0, m.sz - 22, 10, 10, 3)
		m.candle(0, i * 24.0, m.sz - 21)

## Haengehoehe eines Leuchters (UE BSInteriors::ChandelierZ).
static func chandelier_z(room_h: float, size_z: float) -> float:
	return room_h - 40.0 - size_z * 0.15 if room_h < 450.0 else minf(room_h - 170.0, 650.0)

static func _chandelier(m: Piece) -> void:
	var room_h := m.k.room.height
	var zc := chandelier_z(room_h, m.sz)
	var r := m.sx * 0.5
	var w := dark_wood() if m.variant == 1 else brass()
	m.cyl(iron(), 0, 0, zc + (room_h - zc) * 0.5, 3, 3, room_h - zc)
	var n := 10 if m.variant == 1 else 12
	for i in n:
		var a := TAU * i / n
		var turn := Vector3(0, rad_to_deg(a), 0)
		var thick := 10.0 if m.variant == 1 else 5.0
		m.b(w, cos(a) * r, sin(a) * r, zc, thick, TAU * r / n + 2.0, 12 if m.variant == 1 else 5, turn)
		if m.variant == 1 and i % 2 == 0:
			m.b(dark_wood(), cos(a) * r * 0.5, sin(a) * r * 0.5, zc, r, 6, 6, turn)
		if m.variant != 1 or i % (n / 6) == 0:
			m.candle(cos(a) * r, sin(a) * r, zc + 4)
		if m.variant != 1:
			m.b(w, cos(a) * r * 0.5, sin(a) * r * 0.5, zc + 40, r * 1.1, 3, 3, Vector3(-36, rad_to_deg(a), 0))
	m.ball(w, 0, 0, zc, 18, 18, 30)
	if m.variant == 2:
		m.ball(w, 0, 0, zc - 26, 12, 12, 40)

static func _pillar(m: Piece) -> void:
	if m.variant == 1:
		var tm := _l("timber", 46, 32, 22)
		m.b(tm, 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
		m.b(stone(), 0, 0, 10, m.sx + 14, m.sy + 14, 20)
		var zt := minf(m.sz, m.k.room.height * 0.6)
		for s: float in [-1.0, 1.0]:
			m.b(tm, 0, s * 50.0, zt - 50, 14, 14, 140, Vector3(0, 0, s * 45.0))
		m.b(tm, 0, 0, zt, m.sx + 6, 200, 24)
	elif m.variant == 2:
		m.b(marble(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
		m.b(marble(), 0, 0, 20, m.sx + 14, m.sy + 14, 40)
		m.b(_l("iron", 190, 160, 90), 0, 0, m.sz - 40, m.sx + 16, m.sy + 16, 30)
	else:
		var br := _l("brick", 140, 80, 60) if m.k.room.style == "kirche" else m.style.wall
		m.cyl(br, 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
		m.b(br, 0, 0, m.sz * 0.5, m.sx * 0.82, m.sy * 1.08, m.sz, Vector3(0, 45, 0))
		m.cyl(stone(), 0, 0, 25, m.sx + 30, m.sy + 30, 50)

static func _altar(m: Piece) -> void:
	m.b(stone(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
	m.b(linen(), 0, 0, m.sz + 1, m.sx + 8, m.sy + 8, 3)
	m.b(red_cloth(), m.sx * 0.5 + 3, 0, m.sz * 0.6, 2, m.sy * 0.5, m.sz * 0.6)
	m.b(brass(), 0, 0, m.sz + 40, 6, 6, 76)
	m.b(brass(), 0, 0, m.sz + 58, 6, 40, 6)
	for s: float in [-1.0, 1.0]:
		m.cyl(brass(), 0, s * m.sy * 0.35, m.sz + 16, 8, 8, 30)
		m.candle(0, s * m.sy * 0.35, m.sz + 31)
	m.b(_l("iron", 170, 130, 60), -m.sx * 0.5 - 14, 0, m.sz + 150, 14, m.sy * 0.95, 300)
	m.b(_l("plain", 54, 40, 30), -m.sx * 0.5 - 6, 0, m.sz + 150, 4, m.sy * 0.8, 260)
	m.b(stone(), 40, 0, 7, m.sx + 160, m.sy + 160, 14)

static func _pulpit(m: Piece) -> void:
	m.cyl(wood(), 0, 0, 90, 30, 30, 180)
	m.cyl(polished(), 0, 0, 235, m.sx * 0.75, m.sy * 0.75, 110)
	m.b(polished(), 0, 0, 235, m.sx * 0.62, m.sy * 0.85, 110, Vector3(0, 45, 0))
	m.cyl(_l("iron", 170, 130, 60), 0, 0, 292, m.sx * 0.8, m.sy * 0.8, 6)
	m.cyl(polished(), 0, 0, m.sz + 120, m.sx * 1.1, m.sy * 1.1, 14)
	m.b(dark_wood(), -m.sx * 0.3, 0, m.sz + 60, 8, 8, 120)
	for i in 6:
		m.b(wood(), -m.sx * 0.5 - 20 - i * 28, 0, 15 + i * 30, 28, 70, 30)

static func _rug(m: Piece) -> void:
	var red := m.variant == 1
	m.b(_l("plain", 86, 20, 24) if red else _l("plain", 110, 48, 34), 0, 0, 1, m.sx, m.sy, 1.5)
	m.b(_l("plain", 150, 120, 70), 0, 0, 1.2, m.sx - 30, m.sy - 30, 1.5)
	m.b(_l("plain", 96, 24, 28) if red else _l("plain", 70, 40, 34), 0, 0, 1.4, m.sx - 44, m.sy - 44, 1.5)

static func _painting(m: Piece) -> void:
	var zc := 150.0 if m.variant == 4 else maxf(175.0, m.sz * 0.5 + 110.0)
	var gold := _l("iron", 150, 112, 48)
	if m.variant == 2:
		# Spiegel, mit einem Laken verhaengt (Vampire meiden ihn)
		m.b(gold, 0, 0, zc, m.sx, m.sy, m.sz)
		m.b(linen(), m.sx * 0.5 + 3, 0, zc - 8, 4, m.sy + 14, m.sz + 20, Vector3(0, 0, 2))
		m.b(linen(), m.sx * 0.5 + 6, m.sy * 0.2, zc - m.sz * 0.5 - 4, 8, m.sy * 0.5, 14, Vector3(0, 0, -6))
		return
	if m.variant == 4:
		m.b(_l("planks", 110, 80, 50), 0, 0, zc, m.sx, m.sy, m.sz)
		for i in 6:
			m.b(paper(), m.sx * 0.5 + 1, -m.sy * 0.35 + (i % 3) * m.sy * 0.35, zc - m.sz * 0.2 + (i / 3) * m.sz * 0.4,
				1, 26, 32, Vector3(0, 0, (m.rnd(i) - 0.5) * 10.0))
		return
	m.b(gold if m.variant in [0, 3] else dark_wood(), 0, 0, zc, m.sx, m.sy, m.sz)
	var picture := "portraet_%d" % (int(m.rnd(3) * 4.0) % 4)
	if m.variant == 3:
		picture = "leinevertrag"
	elif m.variant == 5:
		picture = "stadtplan"
	_art(m, picture, m.sx * 0.5 + 1, zc, m.sy - 16, m.sz - 16)

## Bemalte Flaeche an der Vorderseite (x) eines Moebels.
static func _art(m: Piece, picture: String, x: float, z: float, width: float, height: float) -> void:
	m.b(InteriorKit.look("art_" + picture, Color.WHITE), x, 0, z, 1, width, height, Vector3.ZERO, "quad")

static func _tapestry(m: Piece) -> void:
	var zc := minf(m.k.room.height - 40.0 - m.sz * 0.5, 110.0 + m.sz * 0.5)
	var picture := "teppich_rat" if m.variant == 1 else ("teppich_hof" if m.variant == 2 else "teppich_verdure")
	m.b(_l("plain", 52, 34, 26), 0, 0, zc, m.sx, m.sy, m.sz)
	_art(m, picture, m.sx * 0.5 + 1, zc, m.sy, m.sz)
	m.cyl(brass(), 3, 0, zc + m.sz * 0.5 + 4, 6, 6, m.sy + 24, Vector3(0, 0, 90))

static func _clock(m: Piece) -> void:
	m.b(polished(), 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
	m.b(polished(), 0, 0, m.sz + 8, m.sx + 4, m.sy + 10, 16)
	m.b(_l("plain", 220, 212, 190), m.sx * 0.5 + 1, 0, m.sz - 36, 2, m.sy - 16, m.sy - 16)
	m.b(black(), m.sx * 0.5 + 2.5, 0, m.sz - 36, 1, 2, m.sy * 0.32, Vector3(0, 0, 50))
	m.b(_l("glass", 150, 150, 140), m.sx * 0.5 + 1, 0, m.sz * 0.45, 2, m.sy * 0.5, m.sz * 0.4)
	m.cyl(brass(), m.sx * 0.5 - 4, 0, m.sz * 0.36, 2, 14, 14)

static func _judge_bench(m: Piece) -> void:
	m.b(wood(), -10, 0, 15, m.sx + 60, m.sy + 60, 30)
	m.b(polished(), m.sx * 0.5 - 10, 0, 30 + m.sz * 0.5, 20, m.sy, m.sz)
	m.b(polished(), m.sx * 0.2, 0, 30 + m.sz, m.sx * 0.7, m.sy + 10, 6)
	for i in 8:
		m.b(dark_wood(), m.sx * 0.5 + 1, -m.sy * 0.5 + m.sy * (i + 0.5) / 8, 30 + m.sz * 0.5, 2, m.sy / 8 - 16, m.sz - 30)
	m.b(_l("plain", 40, 40, 46), m.sx * 0.5 + 3, 0, 30 + m.sz - 20, 2, m.sy * 0.5, 30)
	m.b(paper(), m.sx * 0.15, -m.sy * 0.2, 30 + m.sz + 4, 30, 24, 1)
	m.b(_l("plain", 60, 30, 22), m.sx * 0.15, m.sy * 0.1, 30 + m.sz + 6, 36, 28, 6)
	for i in 3:
		m.b(wood(), m.sx * 0.5 + 30, -m.sy * 0.5 - 40, 5 + i * 10, 60, 60, 10)

static func _dock(m: Piece) -> void:
	m.b(wood(), 0, 0, 10, m.sx, m.sy, 20)
	var ny := floori(m.sy / 28.0)
	var nx := floori(m.sx / 28.0)
	for i in ny + 1:
		var y := -m.sy * 0.5 + m.sy * i / ny
		m.b(iron(), m.sx * 0.5, y, 20 + m.sz * 0.5, 4, 4, m.sz)
		m.b(iron(), -m.sx * 0.5, y, 20 + m.sz * 0.5, 4, 4, m.sz)
	for i in range(1, nx):
		m.b(iron(), -m.sx * 0.5 + m.sx * i / nx, -m.sy * 0.5, 20 + m.sz * 0.5, 4, 4, m.sz)
	m.b(iron(), m.sx * 0.5, 0, 20 + m.sz, 6, m.sy, 6)
	m.b(iron(), -m.sx * 0.5, 0, 20 + m.sz, 6, m.sy, 6)
	m.b(iron(), 0, -m.sy * 0.5, 20 + m.sz, m.sx, 6, 6)
	m.b(wood(), 0, m.sy * 0.3, 45, m.sx - 30, 40, 6)

static func _stairs(m: Piece) -> void:
	var w := stone() if m.style.stone_stairs else wood()
	const N := 9
	for i in N:
		var h := m.sz * (i + 1) / N
		m.b(w, -m.sx * 0.5 + m.sx * (i + 0.5) / N, 0, h * 0.5, m.sx / N + 1, m.sy, h)
	if not m.style.stone_stairs:
		for s: float in [-1.0, 1.0]:
			m.b(dark_wood(), 0, s * (m.sy * 0.5 + 4), m.sz * 0.55 + 40, Vector2(m.sx, m.sz).length(), 6, 6,
				Vector3(rad_to_deg(atan2(m.sz, m.sx)), 0, 0))

static func _piano(m: Piece) -> void:
	m.b(black(), -m.sx * 0.2, 0, 70, m.sx * 0.6, m.sy, 32)
	m.b(black(), m.sx * 0.22, -m.sy * 0.18, 70, m.sx * 0.5, m.sy * 0.62, 32, Vector3(0, -12, 0))
	m.b(black(), m.sx * 0.05, -m.sy * 0.05, 115, m.sx * 0.9, m.sy * 0.85, 3, Vector3(-28, 0, 0))
	m.b(black(), m.sx * 0.1, m.sy * 0.3, 98, 3, 3, 60, Vector3(-30, 0, 0))
	for leg: Vector2 in [Vector2(-0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, -0.3)]:
		m.b(black(), leg.x * m.sx, leg.y * m.sy, 27, 10, 10, 54)
	m.b(_l("plain", 226, 220, 204), -m.sx * 0.5 - 10, 0, 74, 22, m.sy * 0.86, 4)
	m.b(black(), -m.sx * 0.5 - 6, 0, 76.5, 10, m.sy * 0.86, 1.5)
	m.b(black(), -m.sx * 0.5 + 2, 0, 90, 4, m.sy * 0.86, 22)
	m.b(paper(), -m.sx * 0.5 + 6, 0, 104, 2, 40, 28, Vector3(-10, 0, 0))

static func _op_table(m: Piece) -> void:
	m.b(wood(), 0, 0, m.sz - 4, m.sx, m.sy, 8)
	m.b(linen(), 0, 0, m.sz + 1, m.sx - 4, m.sy + 6, 3)
	m.b(_l("plain", 170, 150, 130), -m.sx * 0.4, 0, m.sz + 8, 30, m.sy * 0.6, 10)
	for a: float in [-1.0, 1.0]:
		for c: float in [-1.0, 1.0]:
			m.b(dark_wood(), a * (m.sx * 0.5 - 6), c * (m.sy * 0.5 - 6), (m.sz - 8) * 0.5, 8, 8, m.sz - 8)
	for i: float in [-1.0, 1.0]:
		m.b(_l("plain", 70, 40, 26), i * m.sx * 0.2, 0, m.sz + 3, 6, m.sy + 10, 2)
	m.b(iron(), m.sx * 0.15, m.sy * 0.5 + 34, 90, 50, 34, 3)
	for i in 5:
		m.b(_l("iron", 170, 170, 176), m.sx * 0.15 - 18 + i * 9, m.sy * 0.5 + 34, 92, 2, 20, 1)
	m.b(dark_wood(), m.sx * 0.15, m.sy * 0.5 + 34, 45, 6, 6, 90)
	m.cyl(wood(), -m.sx * 0.3, m.sy * 0.5 + 30, 18, 30, 30, 36)
	m.cyl(_l("water", 70, 4, 8), -m.sx * 0.3, m.sy * 0.5 + 30, 34, 26, 26, 2)

static func _screen(m: Piece) -> void:
	# Drei Holzrahmen mit Stoffbespannung, die aeusseren angewinkelt
	var w3 := m.sy / 3.0
	var cloth := _l("plain", 92, 104, 82)
	for i in range(-1, 2):
		var turn := Vector3(0, i * 25.0, 0)
		var y := i * (w3 - 2.0)
		var x := 0.0 if i == 0 else -12.0
		m.b(cloth, x, y, m.sz * 0.54, 1.5, w3 - 10, m.sz - 34, turn)
		for z: float in [18.0, m.sz * 0.4, m.sz - 4.0]:
			m.b(dark_wood(), x, y, z, 4, w3 - 3, 6, turn)
		var along := Vector2(sin(deg_to_rad(-i * 25.0)), cos(deg_to_rad(i * 25.0))) * (w3 * 0.5 - 3.0)
		for c: float in [-1.0, 1.0]:
			m.cyl(dark_wood(), x + along.x * c, y + along.y * c, m.sz * 0.5, 5, 5, m.sz)
			m.ball(brass(), x + along.x * c, y + along.y * c, m.sz + 3, 6, 6, 6)

static func _millstone(m: Piece) -> void:
	m.cyl(wood(), 0, 0, m.sz * 0.32, m.sx + 40, m.sy + 40, m.sz * 0.64)
	m.cyl(stone(), 0, 0, m.sz * 0.64 + 14, m.sx, m.sy, 28)
	m.cyl(stone(), 0, 0, m.sz * 0.64 + 40, m.sx, m.sy, 24)
	m.b(wood(), 0, 0, m.sz + 70, 90, 90, 60, Vector3(0, 45, 0))
	var room_h := m.k.room.height
	m.cyl(dark_wood(), 0, 0, m.sz + (room_h - m.sz) * 0.5, 26, 26, room_h - m.sz)
	m.cyl(_l("plain", 220, 214, 196), 0, 0, m.sz * 0.64 + 1, m.sx + 30, m.sy + 30, 2)

static func _gear(m: Piece) -> void:
	var r := m.sy * 0.5
	var zc := r + 20
	var w := _l("timber", 54, 38, 26)
	for i in 16:
		var a := TAU * i / 16
		var turn := Vector3(0, 0, -rad_to_deg(a) - 90.0)
		m.b(w, 0, cos(a) * r, zc + sin(a) * r, m.sx * 0.5, TAU * r / 16 + 4, 22, turn)
		m.b(dark_wood(), 0, cos(a) * (r + 14), zc + sin(a) * (r + 14), m.sx * 0.4, 10, 18, turn)
	for i in 4:
		m.b(w, 0, 0, zc, m.sx * 0.4, m.sy - 20, 18, Vector3(0, 0, i * 45.0))
	m.cyl(iron(), -m.sx * 0.6, 0, zc, 30, 30, m.sx * 2.2, Vector3(90, 0, 0))
	m.b(wood(), 0, 0, 10, m.sx + 30, m.sy * 0.4, 20)

static func _brickwall(m: Piece) -> void:
	var br := _l("brick", 110, 66, 50)
	if m.variant != 1:
		m.b(br, 0, 0, m.sz * 0.5, m.sx, m.sy, m.sz)
		return
	# eingerissene Mauer: zackige Oberkante, Schutt
	const N := 8
	for i in N:
		var h := m.sz * (0.25 + 0.75 * m.rnd(i * 7))
		m.b(br, 0, -m.sy * 0.5 + m.sy * (i + 0.5) / N, h * 0.5, m.sx, m.sy / N + 1, h)
	for i in 10:
		m.b(br, 40 + m.rnd(i) * 80, (m.rnd(i * 3) - 0.5) * m.sy, 8, 28, 14, 10, Vector3(m.rnd(i * 5) * 30.0, m.rnd(i * 9) * 180.0, 0))

static func _bones(m: Piece) -> void:
	if m.variant == 1:
		# Asche, Pflock, ein Fetzen schwarzer Rock
		m.ball(_l("plain", 58, 56, 54), 0, 0, 3, m.sx, m.sy, m.sz * 0.6)
		m.ball(_l("plain", 80, 76, 72), 8, -6, 2, m.sx * 0.6, m.sy * 0.5, m.sz * 0.4, Vector3(0, 30, 0))
		m.b(wood(), -10, 18, 6, 80, 7, 7, Vector3(0, 25, 4))
		m.b(_l("plain", 18, 16, 18), 20, -24, 1.5, 40, 30, 2, Vector3(0, -15, 0))
		return
	var bone := _l("plain", 196, 186, 160)
	for i in 9:
		var h1 := m.rnd(i * 13)
		var h2 := m.rnd(i * 29)
		m.cyl(bone, (h1 - 0.5) * m.sx, (h2 - 0.5) * m.sy, 3, 4, 4, 30 + h1 * 16, Vector3(90, h2 * 180.0, 0))
	for i in 2:
		m.ball(bone, (m.rnd(i) - 0.5) * m.sx * 0.6, (m.rnd(i + 9) - 0.5) * m.sy * 0.6, 9, 18, 15, 17, Vector3(0, m.rnd(i * 4) * 180.0, 0))

static func _hatch(m: Piece) -> void:
	m.b(dark_wood(), 0, 0, 1, m.sx + 14, m.sy + 14, 2)
	m.b(wood(), 0, 0, 1.8, m.sx, m.sy, 2)
	for i in range(-1, 2):
		m.b(dark_wood(), i * m.sx * 0.3, 0, 2.6, 4, m.sy, 1)
	m.cyl(iron(), m.sx * 0.3, 0, 3, 14, 14, 2)

static func _organ(m: Piece) -> void:
	# Empore auf zwei Pfeilern, darauf das Gehaeuse mit Prospektpfeifen
	const GE := 480.0
	m.b(polished(), m.sx * 0.5, 0, GE, m.sx + 200, m.sy + 200, 24)
	m.b(polished(), m.sx * 0.5 + 100, 0, GE + 50, 8, m.sy + 200, 80)
	for s: float in [-1.0, 1.0]:
		m.b(stone(), m.sx + 60, s * m.sy * 0.45, GE * 0.5, 60, 60, GE)
	var oh := minf(m.sz - GE - 40, m.k.room.height - GE - 120)
	m.b(polished(), 0, 0, GE + oh * 0.5, m.sx, m.sy, oh)
	var tin := _l("iron", 170, 170, 176)
	const NP := 21
	for i in NP:
		var ph := oh * (0.45 + 0.4 * (1.0 - absf(i - NP / 2) / float(NP / 2)))
		m.cyl(tin, m.sx * 0.5 + 12, -m.sy * 0.45 + m.sy * 0.9 * i / (NP - 1), GE + 40 + ph * 0.5, 20, 20, ph)
	m.b(_l("iron", 170, 130, 60), m.sx * 0.5 + 6, 0, GE + oh, 10, m.sy + 20, 30)
