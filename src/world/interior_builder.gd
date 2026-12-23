class_name InteriorBuilder
extends Node3D
## Innenraeume in 3D (Port von UE World/BSInterior, nur die Grundformen): Huelle, Gewoelbe/Dachstuhl/Decke,
## Fenster, Tueren, Moebel (InteriorFurniture) und Lichter. Die Kollision kommt aus den Hindernissen des Grundrisses.
## Masse in UE-cm; z zaehlt ab der Boden-Oberkante.

## Wandstaerke (cm).
const T := 40.0
## Raeume bis zu diesem Abstand (cm) um die Kamera sind sichtbar.
const ACTIVE_RANGE := 1500.0
## Lumen (UE) je Godot-Energie-Einheit.
const LUMEN_PER_ENERGY := 550.0

var _rooms: Array[Dictionary] = []

## Sichtbare Raeume (fuer Tests): Raum-Id -> Wurzelknoten.
var roots := {}

## Baut alle Raeume. floor_z ist die Hoehe der Boden-Oberkante (cm).
func build(layout: WorldLayout, materials: WorldMaterials, floor_z: float) -> int:
	var count := 0
	for rm in layout.rooms:
		var root := Node3D.new()
		root.name = rm.id
		add_child(root)
		var kit := InteriorKit.new(MeshBatcher.new(materials), rm, floor_z)
		var style := InteriorStyle.make(rm)
		_shell(kit, style)
		_ceiling(kit, style)
		_windows(kit)
		_doors(kit)
		for f in rm.furn:
			InteriorFurniture.build(kit, style, f)
		count += kit.batcher.count()
		kit.batcher.commit(root)
		_lights(root, rm, floor_z)
		roots[rm.id] = root
		_rooms.append({"r": rm.r.grow(ACTIVE_RANGE), "root": root})
	_update_visibility()
	return count

func _process(_delta: float) -> void:
	_update_visibility()

func _update_visibility() -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := Vector2(-cam.global_position.z, cam.global_position.x) * 100.0
	for e in _rooms:
		(e.root as Node3D).visible = (e.r as Rect2).has_point(at)

## Boden, Aussen- und Zwischenwaende, Lambris, Sockel, Fachwerk.
func _shell(k: InteriorKit, s: InteriorStyle) -> void:
	var rm := k.room
	var c := rm.r.get_center()
	var hx := rm.r.size.x * 0.5
	var hy := rm.r.size.y * 0.5
	var h := rm.height
	k.part(s.floor_look, c, -8.0, Vector3(hx * 2 + 2 * T, hy * 2 + 2 * T, 16))
	var top := h + 40.0
	var panel_h := s.panel_h if s.has_panel else 0.0
	# Mitte, Groesse, Richtung nach innen, Laenge, entlang y
	var walls := [
		[c + Vector2(-hx - T * 0.5, 0), Vector2(T, hy * 2 + 2 * T), Vector2(1, 0), hy * 2, true],
		[c + Vector2(hx + T * 0.5, 0), Vector2(T, hy * 2 + 2 * T), Vector2(-1, 0), hy * 2, true],
		[c + Vector2(0, -hy - T * 0.5), Vector2(hx * 2, T), Vector2(0, 1), hx * 2, false],
		[c + Vector2(0, hy + T * 0.5), Vector2(hx * 2, T), Vector2(0, -1), hx * 2, false]]
	for w: Array in walls:
		var wc: Vector2 = w[0]
		var sz: Vector2 = w[1]
		var inward: Vector2 = w[2]
		var length: float = w[3]
		var along_y: bool = w[4]
		var strip := func(mat: Array, off: float, z: float, thick: float, height: float) -> void:
			var at: Vector2 = wc + inward * (T * 0.5 + off)
			k.part(mat, at, z, Vector3(thick, length, height) if along_y else Vector3(length, thick, height))
		if panel_h > 0.0:
			k.part(s.upper, wc, panel_h + (top - panel_h) * 0.5, Vector3(sz.x, sz.y, top - panel_h))
			k.part(s.wall, wc, panel_h * 0.5, Vector3(sz.x, sz.y, panel_h))
			strip.call(s.panel, 1.5, panel_h * 0.5, 3.0, panel_h)
			strip.call(InteriorKit.look("planks", Color8(58, 40, 28)), 3.0, panel_h, 6.0, 8.0)
		else:
			k.part(s.wall, wc, top * 0.5, Vector3(sz.x, sz.y, top))
		strip.call(InteriorKit.look("plain", Color8(40, 34, 30)), 2.0, 7.0, 4.0, 14.0)
	for r in rm.inner:
		k.part(s.upper, r.get_center(), h * 0.5, Vector3(r.size.x, r.size.y, h))
		if s.has_panel and s.panel_h > 0.0:
			k.part(s.panel, r.get_center(), s.panel_h * 0.5, Vector3(r.size.x + 6, r.size.y + 6, s.panel_h))
	if not rm.style in ["schankstube", "gerichtssaal", "mahlstube", "kontor"]:
		return
	var tm := InteriorKit.look("timber", Color8(44, 30, 20))
	for w: Array in walls:
		var inward: Vector2 = w[2]
		var length: float = w[3]
		var along_y: bool = w[4]
		var face: Vector2 = (w[0] as Vector2) + inward * (T * 0.5 + 5.0)
		var along := Vector2(0, 1) if along_y else Vector2(1, 0)
		var n := maxi(2, floori(length / 180.0))
		for i in n + 1:
			k.part(tm, face + along * (-length * 0.5 + length * i / n), h * 0.5,
				Vector3(10, 22, h) if along_y else Vector3(22, 10, h))
		k.part(tm, face, h * 0.52, Vector3(10, length, 18) if along_y else Vector3(length, 10, 18))

## Deckel, dann Tonnengewoelbe, offener Dachstuhl oder flache Decke mit Balken bzw. Stuck.
func _ceiling(k: InteriorKit, s: InteriorStyle) -> void:
	var rm := k.room
	var c := rm.r.get_center()
	var hx := rm.r.size.x * 0.5
	var hy := rm.r.size.y * 0.5
	var h := rm.height
	# Deckel ueber allem: haelt Mond und Sonne fern
	k.part(s.ceil_look, c, h + 60, Vector3(hx * 2 + 2 * T + 20, hy * 2 + 2 * T + 20, 40))
	if s.vault:
		_vault(k, s)
		return
	if s.truss:
		_truss(k, s)
		return
	k.part(s.ceil_look, c, h + 10, Vector3(hx * 2, hy * 2, 20))
	if s.has_beam:
		var across_x := hx <= hy
		var length := (hy if across_x else hx) * 2.0
		var n := floori(length / (160.0 if rm.style == "ratssaal" else 85.0))
		for i in range(1, n):
			var at := -length * 0.5 + length * i / n
			if across_x:
				k.part(s.beam, c + Vector2(0, at), h - 9, Vector3(hx * 2, 16, 20))
			else:
				k.part(s.beam, c + Vector2(at, 0), h - 9, Vector3(16, hy * 2, 20))
		k.part(s.beam, c, h - 16, Vector3(30, hy * 2, 32) if across_x else Vector3(hx * 2, 30, 32))
		return
	var stuck := InteriorKit.look("plaster", Color8(230, 224, 212))
	for side: float in [-1.0, 1.0]:
		k.part(stuck, c + Vector2(side * (hx - 10), 0), h - 14, Vector3(20, hy * 2, 28))
		k.part(stuck, c + Vector2(0, side * (hy - 10)), h - 14, Vector3(hx * 2, 20, 28))
	for f in rm.furn:
		if f.kind == "chandelier":
			k.part(stuck, f.p, h - 3, Vector3(120, 120, 6), [], "cyl")

## Tonnengewoelbe quer zur kuerzeren Seite, Gurtboegen in regelmaessigen Abstaenden.
func _vault(k: InteriorKit, s: InteriorStyle) -> void:
	var rm := k.room
	var c := rm.r.get_center()
	var span_x := rm.r.size.x <= rm.r.size.y
	var span := rm.r.size.x if span_x else rm.r.size.y
	var length := rm.r.size.y if span_x else rm.r.size.x
	var rise := minf(span * 0.5, rm.height * 0.45)
	var spring := rm.height - rise
	var at := func(across: float, along: float) -> Vector2:
		return c + (Vector2(across, along) if span_x else Vector2(along, across))
	var yaw := 0.0 if span_x else 90.0
	const SEG := 12
	var nb := maxi(1, floori(length / 300.0))
	for i in SEG:
		var a0 := PI * i / SEG
		var a1 := PI * (i + 1) / SEG
		var p0 := Vector2(-cos(a0) * span * 0.5, spring + sin(a0) * rise)
		var p1 := Vector2(-cos(a1) * span * 0.5, spring + sin(a1) * rise)
		var mid := (p0 + p1) * 0.5
		var seg := p0.distance_to(p1) + 4.0
		var axes := MeshBatcher.rot(rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x)), yaw)
		k.part(s.ceil_look, at.call(mid.x, 0.0), mid.y + 12, Vector3(seg, length + 2 * T, 24), axes)
		for b in range(1, nb):
			k.part(s.ceil_look, at.call(mid.x, -length * 0.5 + length * b / nb), mid.y + 2, Vector3(seg, 34, 30), axes)
	if rm.style != "kirche":
		return
	# Kirche: Rippen in Laengsrichtung (Hallenkirche)
	var rib := InteriorKit.look("brick", Color8(150, 92, 70))
	for i in range(1, 4):
		var a := PI * i / 4.0
		k.part(rib, at.call(-cos(a) * span * 0.5, 0.0), spring + sin(a) * rise - 8,
			Vector3(26, length, 26) if span_x else Vector3(length, 26, 26))

## Offener Dachstuhl: Dachflaechen, Zerrbalken, Hahnenbalken, Koenigsstiel, Sparren, Firstpfette.
func _truss(k: InteriorKit, s: InteriorStyle) -> void:
	var rm := k.room
	var c := rm.r.get_center()
	var ridge_y := rm.r.size.y >= rm.r.size.x
	var span := rm.r.size.x if ridge_y else rm.r.size.y
	var length := rm.r.size.y if ridge_y else rm.r.size.x
	var eave := rm.height * 0.6
	var rise := rm.height - eave
	var slope := Vector2(span * 0.5, rise).length()
	var ang := rad_to_deg(atan2(rise, span * 0.5))
	var at := func(across: float, along: float) -> Vector2:
		return c + (Vector2(across, along) if ridge_y else Vector2(along, across))
	var size := func(across: float, along: float, height: float) -> Vector3:
		return Vector3(across, along, height) if ridge_y else Vector3(along, across, height)
	var yaw := 0.0 if ridge_y else 90.0
	for side: float in [-1.0, 1.0]:
		k.part(s.ceil_look, at.call(side * span * 0.25, 0.0), eave + rise * 0.5 + 14,
			Vector3(slope + 20, length + 2 * T, 20), MeshBatcher.rot(-side * ang, yaw))
	var n := maxi(2, floori(length / 250.0))
	for i in n + 1:
		var a := -length * 0.5 + 20 + (length - 40) * i / n
		k.part(s.beam, at.call(0.0, a), eave, size.call(span, 24.0, 26.0))
		k.part(s.beam, at.call(0.0, a), eave + rise * 0.55, size.call(span * 0.45, 18.0, 20.0))
		k.part(s.beam, at.call(0.0, a), eave + rise * 0.5, Vector3(22, 22, rise))
		for side: float in [-1.0, 1.0]:
			k.part(s.beam, at.call(side * span * 0.25, a), eave + rise * 0.5, Vector3(slope, 18, 22),
				MeshBatcher.rot(-side * ang, yaw))
	k.part(s.beam, c, rm.height - 6, size.call(26.0, length, 26.0))

## Frei von Tueren, Moebeln und Zwischenwaenden?
static func wall_spot_free(rm: WorldLayout.Room, p: Vector2, clear: float) -> bool:
	for d in rm.doors:
		if (d.p as Vector2).distance_to(p) < clear + 90.0:
			return false
	for f in rm.furn:
		if f.kind in ["rug", "chair", "bones", "hatch", "chandelier"]:
			continue
		var sz: Vector3 = f.size
		if (f.p as Vector2).distance_to(p) < maxf(sz.x, sz.y) * 0.5 + clear:
			return false
	for r in rm.inner:
		if r.grow(clear).has_point(p):
			return false
	return true

## Nachtfenster mit Sprossen, Bank, ggf. Klappladen oder Bogen.
func _windows(k: InteriorKit) -> void:
	var rm := k.room
	if not rm.windows:
		return
	var h := rm.height
	var tall := h >= 700.0
	var ww := 170.0 if tall else 110.0
	var wh := h * 0.5 if tall else minf(170.0, h - 140.0)
	var z0 := h * 0.3 if tall else 100.0
	var night := InteriorKit.look("glow", Color8(20, 30, 52))
	var frame := InteriorKit.look("planks", Color8(52, 40, 30))
	var sill := InteriorKit.look("ashlar", Color8(150, 140, 126))
	var r := rm.r
	# Anfang, Richtung, nach innen, Laenge, Yaw
	var sides := [
		[r.position, Vector2(0, 1), Vector2(1, 0), r.size.y, 0.0],
		[Vector2(r.end.x, r.position.y), Vector2(0, 1), Vector2(-1, 0), r.size.y, 180.0],
		[r.position, Vector2(1, 0), Vector2(0, 1), r.size.x, 90.0],
		[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1), r.size.x, -90.0]]
	var step := 400.0 if tall else 320.0
	for sd: Array in sides:
		var length: float = sd[3]
		var n := floori((length - 120.0) / step)
		if n <= 0:
			continue
		var start := (length - n * step) * 0.5 + step * 0.5
		for i in n:
			var base: Vector2 = (sd[0] as Vector2) + (sd[1] as Vector2) * (start + i * step)
			if not wall_spot_free(rm, base + (sd[2] as Vector2) * 40.0, ww * 0.5 + 30.0):
				continue
			var yaw: float = sd[4]
			var rot := MeshBatcher.rot(0, yaw)
			var fwd := Vector2.from_angle(deg_to_rad(yaw))
			var side := Vector2.from_angle(deg_to_rad(yaw + 90.0))
			k.part(night, base + fwd, z0 + wh * 0.5, Vector3(2, ww, wh), rot)
			for sgn: float in [-1.0, 1.0]:
				k.part(frame, base + fwd * 3 + side * (sgn * ww * 0.5), z0 + wh * 0.5, Vector3(8, 8, wh + 8), rot)
				k.part(frame, base + fwd * 3, z0 + (wh if sgn > 0 else 0.0), Vector3(8, ww + 8, 8), rot)
			k.part(frame, base + fwd * 3, z0 + wh * 0.5, Vector3(5, 5, wh), rot)
			k.part(frame, base + fwd * 3, z0 + wh * (0.66 if tall else 0.6), Vector3(5, ww, 5), rot)
			k.part(sill, base + fwd * 12, z0 - 4, Vector3(24, ww + 24, 6), rot)
			if rm.style == "kammer":
				for sgn: float in [-1.0, 1.0]:
					k.part(InteriorKit.look("plain", Color8(214, 208, 196)), base + fwd * 8 + side * (sgn * ww * 0.3),
						z0 + wh * 0.5, Vector3(3, ww * 0.42, wh), rot)
			if tall:
				k.part(frame, base + fwd * 3, z0 + wh + 30, Vector3(8, ww * 0.7, 8), rot)
				k.part(night, base + fwd, z0 + wh + 18, Vector3(2, ww * 0.66, 36), rot)

## Tuerblaetter mit Rahmen, Baendern und Knauf.
func _doors(k: InteriorKit) -> void:
	var rm := k.room
	var grand := rm.style in ["rittersaal", "ratssaal", "kirche"]
	var cellar := rm.style in ["gruft", "keller", "archiv", "gewoelbe"]
	var dw := 200.0 if grand else 115.0
	var dh := 330.0 if grand else (195.0 if cellar else 215.0)
	var leaf := InteriorKit.look("planks", Color8(58, 44, 32) if cellar else Color8(76, 52, 34))
	var frame := InteriorKit.look("ashlar", Color8(120, 112, 100)) if cellar else InteriorKit.look("planks", Color8(46, 32, 22))
	var iron := InteriorKit.look("iron", Color8(36, 36, 36))
	for d in rm.doors:
		var yaw: float = d.yaw
		var rot := MeshBatcher.rot(0, yaw)
		var fwd := Vector2.from_angle(deg_to_rad(yaw))
		var side := Vector2.from_angle(deg_to_rad(yaw + 90.0))
		var base: Vector2 = d.p
		k.part(leaf, base + fwd * 3, dh * 0.5, Vector3(6, dw, dh), rot)
		for sgn: float in [-1.0, 1.0]:
			k.part(frame, base + fwd * 6 + side * (sgn * (dw * 0.5 + 10)), dh * 0.5 + 10, Vector3(14, 20, dh + 20), rot)
			k.part(iron, base + fwd * 6.5 + side * (dw * 0.2), dh * (0.75 if sgn > 0 else 0.25), Vector3(2, dw * 0.6, 6), rot)
		k.part(frame, base + fwd * 6, dh + 12, Vector3(14, dw + 40, 22), rot)
		k.part(InteriorKit.look("iron", Color8(170, 130, 60)), base + fwd * 9 + side * (dw * 0.36), 100, Vector3(7, 7, 7), [], "sphere")
		if grand:
			k.part(frame, base + fwd * 3.5, dh * 0.5, Vector3(4, 4, dh), rot)

## Punktlichter; die zwei zuerst eingetragenen werfen Schatten.
func _lights(root: Node3D, rm: WorldLayout.Room, floor_z: float) -> void:
	var col := Color(0.9, 0.32, 0.22) if rm.style == "gewoelbe" else Color(1.0, 0.6, 0.3)
	for i in rm.lights.size():
		var v: Vector4 = rm.lights[i]
		var light := OmniLight3D.new()
		light.position = WorldLayout.to_3d(Vector2(v.x, v.y), v.z + floor_z)
		light.light_color = col.linear_to_srgb()
		light.light_energy = v.w / LUMEN_PER_ENERGY
		light.omni_range = (300.0 + sqrt(v.w) * 26.0) * 0.01
		light.shadow_enabled = i < 2
		root.add_child(light)
