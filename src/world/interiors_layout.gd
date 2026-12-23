class_name InteriorsLayout
extends RefCounted
## Begehbare Innenraeume der Altstadt als Grundriss-Daten (Port von UE World/BSInteriors).
## Raeume, Durchgaenge, Marker, Blutspuren, Figuren und Hindernisse; die 3D-Ausstattung baut Phase 4.
## Koordinaten in den Raeumen: Meter ab der Suedwest-Ecke, x = Norden (Tiefe), y = Osten (Breite).
## Moebel-Yaw: 0 = Vorderseite nach Norden, 180 = Sueden, 90 = Osten, -90 = Westen.
##
## Beispiel:
##     var l := AltstadtLayout.make()   # ruft InteriorsLayout.add_altstadt(l) am Ende auf
##     var gruft := l.find_room("room_gruft")

const K := WorldLayout.Kind
## Erste Raumreihe liegt 950 m suedlich der Altstadt (UE FPocket::North0).
const POCKET_NORTH := -950.0
## Abstand zwischen den Taschen (m).
const POCKET_GAP := 14.0

## Moebel-Vorgabegroessen (cm; UE BSInteriors::DefaultSize). Hoehe 0 = Raumhoehe.
const FURN_SIZE := {
	"coffin": Vector3(210, 70, 60), "sarcophagus": Vector3(240, 110, 100), "table": Vector3(160, 90, 78),
	"chair": Vector3(48, 48, 95), "bench": Vector3(40, 180, 46), "bed": Vector3(210, 160, 70), "cot": Vector3(195, 85, 45),
	"shelf": Vector3(40, 120, 200), "cabinet": Vector3(55, 130, 215), "desk": Vector3(70, 140, 80), "counter": Vector3(70, 400, 110),
	"barrel": Vector3(80, 80, 100), "barrel_rack": Vector3(90, 300, 150), "crate": Vector3(80, 80, 80), "sacks": Vector3(140, 100, 70),
	"fireplace": Vector3(60, 190, 160), "stove": Vector3(80, 110, 210), "candelabra": Vector3(50, 50, 170),
	"chandelier": Vector3(160, 160, 90), "pillar": Vector3(110, 110, 0), "altar": Vector3(110, 260, 105), "pew": Vector3(60, 320, 95),
	"pulpit": Vector3(140, 140, 330), "rug": Vector3(300, 200, 2), "painting": Vector3(8, 120, 90), "clock": Vector3(35, 55, 215),
	"archive_shelf": Vector3(60, 480, 260), "judge_bench": Vector3(160, 800, 150), "dock": Vector3(180, 260, 120),
	"stairs": Vector3(260, 120, 250), "piano": Vector3(250, 150, 100), "op_table": Vector3(200, 80, 85), "screen": Vector3(8, 180, 175),
	"millstone": Vector3(170, 170, 90), "gear": Vector3(60, 320, 320), "brickwall": Vector3(50, 400, 0), "bones": Vector3(150, 150, 30),
	"hatch": Vector3(120, 90, 4), "tapestry": Vector3(8, 200, 260), "organ": Vector3(250, 700, 900),
}
## Nicht begehbar-blockierende Moebel (UE BSInteriors::IsSolid == false).
const NOT_SOLID := ["rug", "painting", "hatch", "tapestry", "chandelier", "bones"]

static var _box_n := 0

## Ein Raum im Bau: Umrechnung lokaler Meter, Moebel, Lichter, Durchgaenge.
class RoomKit:
	extends RefCounted
	var l: WorldLayout
	var room: WorldLayout.Room
	var o := Vector2.ZERO

	## Lokaler Punkt (m ab Suedwest-Ecke) in Grundriss-cm.
	func p(x: float, y: float) -> Vector2:
		return o + Vector2(x * 100.0, y * 100.0)

	func furn(kind: String, x: float, y: float, yaw: float = 0.0, size: Vector3 = Vector3.ZERO, variant: int = 0) -> void:
		var sz: Vector3 = FURN_SIZE.get(kind, Vector3(100, 100, 100)) if size == Vector3.ZERO else size
		if sz.z <= 0.0:
			sz.z = room.height
		var at := p(x, y)
		room.furn.append({"kind": kind, "p": at, "yaw": yaw, "size": sz, "var": variant})
		if not kind in NOT_SOLID:
			var rad := deg_to_rad(yaw)
			var c := absf(cos(rad))
			var s := absf(sin(rad))
			var h := Vector2((c * sz.x + s * sz.y) * 0.5, (s * sz.x + c * sz.y) * 0.5)
			InteriorsLayout.add_solid(l, WorldLayout.rc(at - h, at + h), sz.z, sz.z > 190.0)
		var fwd := Vector2(cos(deg_to_rad(yaw)), sin(deg_to_rad(yaw)))
		match kind:
			"fireplace":
				light_at(at + fwd * (sz.x * 0.5 + 90.0), 60.0, 520.0, 0.7)
			"candelabra":
				light_at(at, sz.z - 5.0, 500.0, 0.5)
			"chandelier":
				light_at(at, room.height - sz.z * 0.5 - 10.0, 1200.0, 0.6)
			"altar":
				light_at(at, sz.z + 40.0, 450.0, 0.45)

	func light_at(pos: Vector2, z: float, lumens: float, zone: float) -> void:
		room.lights.append(Vector4(pos.x, pos.y, z, lumens))
		l.light_zones.append({"p": pos, "radius": 250.0 + sqrt(lumens) * 14.0, "strength": zone})

	func light(x: float, y: float, z: float, lumens: float, zone: float = 0.45) -> void:
		light_at(p(x, y), z, lumens, zone)

	func wall(x0: float, y0: float, x1: float, y1: float) -> void:
		var r := WorldLayout.rc(p(minf(x0, x1), minf(y0, y1)), p(maxf(x0, x1), maxf(y0, y1)))
		room.inner.append(r)
		InteriorsLayout.add_solid(l, r, room.height, true)

	func door(x: float, y: float, yaw: float) -> void:
		room.doors.append({"p": p(x, y), "yaw": yaw})

	func marker(id: String, x: float, y: float, label: String, radius: float = 180.0) -> void:
		l.markers.append({"id": id, "p": p(x, y), "radius": radius, "label": label})

	func portal(id: String, x: float, y: float, label: String, to: Vector2, to_yaw: float, to_room: String,
			need: String = "", locked: String = "", minutes: float = 0.5) -> void:
		marker(id, x, y, label, 170.0)
		l.portals.append({"id": id, "to": to, "to_yaw": to_yaw, "room": to_room, "need": need, "locked_text": locked, "minutes": minutes})

	func lore(id: String, x: float, y: float, text: String) -> void:
		l.lore.append({"id": id, "p": p(x, y), "text": text})

	func bin(x: float, y: float) -> void:
		var b := WorldLayout.Box.new()
		b.id = "int_fass_%d" % InteriorsLayout._box_n
		InteriorsLayout._box_n += 1
		b.r = WorldLayout.rc(p(x, y) - Vector2(55, 55), p(x, y) + Vector2(55, 55))
		b.kind = K.BARREL
		b.height = 130.0
		b.blocks_sight = false
		b.solid = true
		l.boxes.append(b)

	func wake(x: float, y: float, yaw: float) -> void:
		room.wake = p(x, y)
		room.wake_yaw = yaw

	## Figur in den Raum stellen; Menschen stehen still (UE: State = Stand).
	func spawn(d: Dictionary, x: float, y: float, yaw: float = -1000.0, sit: bool = false) -> void:
		var s := d.duplicate()
		s["yaw"] = yaw
		s["sit"] = sit
		s["p"] = p(x, y)
		s["home"] = s["p"]
		s["has_home"] = true
		if s.get("kind", "") != "rat":
			s["state"] = "stand"
		l.spawns.append(s)

	func wall_text(text: String, x: float, y: float, z: float, yaw: float, size: float, col: Color) -> void:
		l.labels.append({"text": text, "p": p(x, y), "height": z, "flat": false, "yaw": yaw, "size": size, "color": col})

## Fester Hindernis-Kasten eines Innenraums (Wand, Moebel).
static func add_solid(l: WorldLayout, r: Rect2, height: float, sight: bool) -> void:
	var b := WorldLayout.Box.new()
	b.id = "int_box_%d" % _box_n
	_box_n += 1
	b.r = r
	b.height = height
	b.kind = K.INTERIOR
	b.solid = true
	b.blocks_sight = sight
	b.exposed = 0
	l.boxes.append(b)

static func _person(kind: String, n: String, special: String, note: String, pool: float) -> Dictionary:
	return {"kind": kind, "name": n, "special": special, "note": note, "pool": pool}

static func _rename_marker(l: WorldLayout, from: String, to: String) -> void:
	for mk in l.markers:
		if mk.id == from:
			mk.id = to
			return

static func _outside_portal(l: WorldLayout, id: String, to: Vector2, to_yaw: float, room: String,
		need: String = "", locked: String = "", minutes: float = 0.5) -> void:
	l.portals.append({"id": id, "to": to, "to_yaw": to_yaw, "room": room, "need": need, "locked_text": locked, "minutes": minutes})

## Neuer Raum in der Taschenreihe; legt die 40-cm-Aussenwaende als Hindernisse an.
static func _room(l: WorldLayout, cursor: Array, id: String, n: String, style: String, len_n: float, len_e: float,
		h: float, vault: bool, windows: bool) -> RoomKit:
	var rm := WorldLayout.Room.new()
	rm.id = id
	rm.name = n
	rm.style = style
	rm.height = h
	rm.vault = vault
	rm.windows = windows
	rm.r = WorldLayout.rc(WorldLayout.m(POCKET_NORTH, cursor[0]), WorldLayout.m(POCKET_NORTH + len_n, cursor[0] + len_e))
	cursor[0] += len_e + POCKET_GAP
	l.rooms.append(rm)
	var k := RoomKit.new()
	k.l = l
	k.room = rm
	k.o = rm.r.position
	var t := 40.0
	var r := rm.r
	add_solid(l, WorldLayout.rc(Vector2(r.position.x - t, r.position.y - t), Vector2(r.position.x, r.end.y + t)), h, true)
	add_solid(l, WorldLayout.rc(Vector2(r.end.x, r.position.y - t), Vector2(r.end.x + t, r.end.y + t)), h, true)
	add_solid(l, WorldLayout.rc(Vector2(r.position.x, r.position.y - t), Vector2(r.end.x, r.position.y)), h, true)
	add_solid(l, WorldLayout.rc(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y + t)), h, true)
	return k

## Alle Innenraeume der Altstadt anlegen (UE BSInteriors::AddAltstadt).
static func add_altstadt(l: WorldLayout) -> void:
	_box_n = 0
	var cur := [-320.0]
	var m := WorldLayout.m
	var blood := Color8(150, 8, 16)

	var gruft := _room(l, cur, "room_gruft", "Gruft der Nikolaikapelle", "gruft", 8, 12, 330.0, true, false)
	var praxis := _room(l, cur, "room_praxis", "Praxis Dr. Haller", "praxis", 9, 11, 300.0, false, true)
	var hkeller := _room(l, cur, "room_hallerkeller", "Dr. Hallers Keller", "keller", 7, 9, 270.0, true, false)
	var schenke := _room(l, cur, "room_schenke", "Broyhan-Schenke", "schankstube", 10, 14, 300.0, false, true)
	var skeller := _room(l, cur, "room_schenkekeller", "Bierkeller der Broyhan-Schenke", "keller", 8, 12, 270.0, true, false)
	var archiv := _room(l, cur, "room_archiv", "Archiv unter dem Alten Rathaus", "archiv", 9, 16, 340.0, true, false)
	var rat := _room(l, cur, "room_ratssaal", "Ratssaal im Alten Rathaus", "ratssaal", 11, 20, 560.0, false, true)
	var ballhof := _room(l, cur, "room_ballhof", "Ballhof · Waisengericht", "gerichtssaal", 14, 30, 750.0, false, true)
	var kammer := _room(l, cur, "room_schlosskammer", "Kammer im Leineschloss", "kammer", 7, 9, 420.0, false, true)
	var saal := _room(l, cur, "room_rittersaal", "Rittersaal des Leineschlosses", "rittersaal", 14, 26, 820.0, false, true)
	var gewoelbe := _room(l, cur, "room_gewoelbe", "Das zugemauerte Gewölbe (1694)", "gewoelbe", 10, 10, 400.0, true, false)
	var kirche := _room(l, cur, "room_marktkirche", "Marktkirche St. Georgii et Jacobi", "kirche", 22, 54, 1500.0, false, true)
	var kontor := _room(l, cur, "room_torschreiberei", "Torschreiberei am Steintor", "kontor", 6, 8, 290.0, false, true)
	var muehle := _room(l, cur, "room_mahlstube", "Leinemühle · Mahlstube", "mahlstube", 10, 12, 620.0, false, true)

	# Eingaenge draussen: die alten Unterschlupf-Marker werden zu Durchgaengen
	_rename_marker(l, "shelter_gruft", "int_gruft")
	_rename_marker(l, "schenke", "int_schenke")
	_rename_marker(l, "shelter_schenke", "int_schenkekeller_hof")
	_rename_marker(l, "shelter_schloss", "int_schloss")
	l.markers.append({"id": "int_ratssaal", "p": m.call(-27.3, 27), "radius": 220.0, "label": "RATHAUSPORTAL"})
	l.markers.append({"id": "int_rittersaal", "p": m.call(-168, -89.5), "radius": 320.0, "label": "LEINESCHLOSS · PORTIKUS"})
	l.markers.append({"id": "int_marktkirche", "p": m.call(-14.5, 14), "radius": 230.0, "label": "MARKTKIRCHE · SÜDPORTAL"})
	l.markers.append({"id": "letzte_runde", "p": m.call(20, 4), "radius": 450.0, "label": "MARKT"})

	_outside_portal(l, "int_gruft", gruft.p(3.6, 6.0), 0.0, gruft.room.id)
	_outside_portal(l, "haller_door", praxis.p(1.9, 2.5), 0.0, praxis.room.id, "open")
	_outside_portal(l, "int_schenke", schenke.p(1.8, 6.0), 0.0, schenke.room.id)
	_outside_portal(l, "int_schenkekeller_hof", skeller.p(4.4, 11.0), 180.0, skeller.room.id, "shelter:shelter_schenke",
		"Die Kellerluke ist von innen verriegelt. Den Schlüssel hat Hinrich.", 1.0)
	_outside_portal(l, "rathaus_archiv", archiv.p(3.6, 2.0), 0.0, archiv.room.id, "flag:archivzugang|flag:archiv_spaehen", "", 1.0)
	_outside_portal(l, "int_ratssaal", rat.p(2.0, 10.0), 0.0, rat.room.id, "flag:rat_audienz",
		"Das Portal ist verschlossen. Ein Anschlag: »Der Rat der Altstadt tagt nur auf Ladung.«")
	_outside_portal(l, "ballhof", ballhof.p(2.0, 1.5), 0.0, ballhof.room.id, "flag:gericht_tagt|flag:ballhof_offen")
	_outside_portal(l, "int_schloss", kammer.p(2.0, 5.0), 0.0, kammer.room.id, "shelter:shelter_schloss|flag:eingeladen_hof",
		"Die Seitenpforte ist verschlossen. Ein Lakai des Hofs hält Wache – ohne die Gunst des Grafen kommst du hier nicht hinein.")
	_outside_portal(l, "int_rittersaal", saal.p(7.0, 24.0), -90.0, saal.room.id, "flag:hofkonzert|flag:eingeladen_hof",
		"Lakaien mit Fackeln versperren die Freitreppe. »Heute ist kein Empfang.«")
	_outside_portal(l, "int_marktkirche", kirche.p(2.2, 30.0), 0.0, kirche.room.id)
	_outside_portal(l, "torschreiber", kontor.p(3.0, 2.0), 90.0, kontor.room.id, "flag:eingeladen_torschreiber|flag:torschreiber_offen")
	_outside_portal(l, "muehle", muehle.p(5.0, 10.0), -90.0, muehle.room.id, "flag:zeichen_ertrunkene|flag:ertrunkene_kontakt")

	# 1 Gruft der Nikolaikapelle (Unterschlupf, Startort)
	var k := gruft
	k.room.shelter = "shelter_gruft"
	k.furn("stairs", 1.3, 6.0, 180.0)
	k.door(0.0, 6.0, 0.0)
	k.portal("exit_gruft", 2.8, 6.0, "HINAUF ZUM KIRCHHOF", m.call(313.5, -6), 180.0, "")
	k.furn("coffin", 5.6, 6.0, 90.0, Vector3.ZERO, 1)
	k.marker("shelter_gruft", 5.6, 4.7, "DEIN SARG", 170.0)
	k.wake(4.4, 6.0, 180.0)
	k.furn("sarcophagus", 7.0, 2.2, 90.0)
	k.furn("sarcophagus", 7.0, 9.8, 90.0)
	k.furn("sarcophagus", 3.4, 1.0, 0.0)
	k.furn("sarcophagus", 3.4, 11.0, 0.0)
	k.furn("candelabra", 5.6, 3.9)
	k.furn("candelabra", 5.6, 8.1)
	k.furn("bones", 1.5, 1.6)
	k.furn("bones", 7.3, 6.0, 0.0, Vector3(110, 90, 25), 1)
	k.marker("gruft_asche", 6.6, 6.9, "ASCHE UND PFLOCK", 150.0)
	k.marker("weapon_stockdegen_gruft", 2.6, 9.4, "Stockdegen", 140.0)
	k.wall_text("TRAU KEINEM HOF", 7.97, 6.0, 150.0, 180.0, 55.0, blood)
	var rt := _person("rat", "Ratte", "", "", 7.0)
	rt["animal"] = "ratte"
	k.spawn(rt, 2.2, 10.0)

	# 2 Praxis Dr. Haller (Osterstrasse)
	k = praxis
	k.wall(0.0, 5.0, 3.4, 5.2)
	k.wall(4.6, 5.0, 9.0, 5.2)
	k.door(4.0, 5.1, 90.0)
	k.door(0.0, 2.5, 0.0)
	k.portal("exit_praxis", 0.9, 2.5, "HINAUS IN DIE OSTERSTRASSE", m.call(-111, 110), 0.0, "")
	k.furn("bench", 4.6, 0.3, 90.0)
	k.furn("bench", 7.0, 0.3, 90.0)
	k.furn("stove", 8.5, 2.4, 180.0)
	k.furn("clock", 8.8, 4.3, 180.0)
	k.furn("painting", 6.0, 0.05, 90.0, Vector3(8, 90, 70))
	k.furn("table", 3.0, 2.6, 0.0, Vector3(70, 70, 72))
	k.furn("rug", 5.0, 2.5, 0.0, Vector3(300, 220, 2))
	k.light(3.0, 2.6, 110.0, 320.0)
	k.furn("op_table", 5.0, 8.0, 0.0)
	k.furn("cabinet", 8.7, 8.0, 180.0, Vector3.ZERO, 1)
	k.furn("desk", 6.6, 10.6, -90.0)
	k.furn("chair", 6.6, 9.85, -90.0)
	k.furn("shelf", 3.0, 10.78, -90.0, Vector3.ZERO, 1)
	k.furn("screen", 2.6, 7.0, 0.0)
	k.furn("hatch", 1.3, 9.7)
	k.portal("int_hallerkeller", 1.6, 9.0, "KELLERTREPPE", hkeller.p(3.6, 1.4), 0.0, hkeller.room.id, "", "", 0.5)
	k.light(5.0, 8.0, 240.0, 900.0, 0.6)
	k.light(6.6, 10.5, 105.0, 280.0)
	var haller := _person("ally", "Dr. Friedrich Haller", "haller_praxis", "angst", 50.0)
	haller["look"] = {"coat": Color8(34, 30, 30), "coat2": Color8(200, 196, 186), "pants": Color8(30, 28, 30),
		"skin": Color8(214, 186, 166), "hair": Color8(196, 196, 200), "long_coat": true}
	haller["look"] = {"dress": false, "face": 3, "coat": "221e1e", "shirt": "c8c4ba", "pants": "1e1c1e", "skin": "d6baa6", "hair": "c4c4c8", "long_coat": true}
	k.spawn(haller, 6.2, 6.6, 180.0)

	# 3 Dr. Hallers Keller (Unterschlupf)
	k = hkeller
	k.room.shelter = "shelter_haller"
	k.furn("stairs", 1.3, 1.4, 180.0)
	k.door(0.0, 1.4, 0.0)
	k.portal("exit_hallerkeller", 2.8, 1.4, "TREPPE ZUR PRAXIS", praxis.p(2.6, 8.6), 180.0, praxis.room.id)
	k.furn("cot", 5.8, 7.0, 90.0)
	k.marker("shelter_haller", 4.9, 7.0, "PRITSCHE", 160.0)
	k.wake(4.6, 6.0, 180.0)
	k.furn("shelf", 6.78, 2.6, 180.0, Vector3.ZERO, 1)
	k.furn("shelf", 6.78, 4.0, 180.0, Vector3.ZERO, 1)
	k.furn("table", 3.5, 5.0, 90.0, Vector3(120, 70, 76))
	k.furn("chair", 3.5, 4.25, 90.0)
	k.furn("crate", 0.6, 8.3)
	k.furn("crate", 1.5, 8.4)
	k.furn("barrel", 6.4, 8.4)
	k.light(3.5, 5.0, 100.0, 340.0, 0.4)
	k.marker("pickup_haller_flasche", 6.1, 3.3, "Flasche Aderlassblut", 150.0)

	# 4 Broyhan-Schenke am Holzmarkt
	k = schenke
	k.door(0.0, 6.0, 0.0)
	k.portal("exit_schenke", 0.9, 6.0, "HINAUS AUF DEN HOLZMARKT", m.call(-59, -57.2), -90.0, "")
	k.furn("counter", 7.6, 6.5, 180.0)
	k.furn("barrel_rack", 9.5, 6.5, 180.0)
	k.marker("weapon_totschlaeger_schenke", 8.6, 3.2, "Totschläger", 130.0)
	k.furn("fireplace", 5.0, 13.7, -90.0)
	k.furn("chandelier", 4.0, 6.5, 0.0, Vector3.ZERO, 1)
	for t: Array in [[2.6, 3.0], [2.6, 9.0], [5.2, 4.0], [5.2, 9.6], [2.6, 12.2]]:
		k.furn("table", t[0], t[1], 90.0)
		k.furn("bench", t[0] - 0.75, t[1], 0.0)
		k.furn("bench", t[0] + 0.75, t[1], 180.0)
		k.light(t[0], t[1], 92.0, 160.0, 0.35)
	k.furn("hatch", 8.7, 1.2)
	k.portal("int_schenkekeller", 8.2, 1.7, "BIERKELLER", skeller.p(3.2, 2.4), 0.0, skeller.room.id, "shelter:shelter_schenke",
		"Hinrich stellt sich vor die Luke. »Da unten ist mein Bier, nicht deins. Frag erst.«")
	k.light(7.6, 6.5, 150.0, 500.0, 0.5)
	var hinrich := _person("ally", "Hinrich Ohlendorf", "schenke", "euphorie", 55.0)
	hinrich["look"] = {"coat": Color8(92, 70, 52), "coat2": Color8(206, 200, 186), "pants": Color8(48, 40, 34),
		"skin": Color8(214, 170, 140), "hair": Color8(120, 84, 56), "coat2_on": true}
	hinrich["look"] = {"dress": false, "face": 1, "coat": "5c4634", "shirt": "cec8ba", "pants": "30281e", "skin": "d6aa8c", "hair": "785438"}
	k.spawn(hinrich, 8.6, 6.5, 180.0)
	k.spawn(_person("pedestrian", "Fuhrmann Brinkmann", "", "rausch", 55.0), 1.85, 2.6, 0.0, true)
	k.spawn(_person("pedestrian", "Schustergeselle Ahrens", "", "rausch", 48.0), 3.35, 9.4, 180.0, true)
	k.spawn(_person("pedestrian", "Grete Lindemann", "", "euphorie", 46.0), 5.95, 9.2, 180.0, true)
	k.spawn(_person("pedestrian", "Kutscher Rohde", "", "wut", 52.0), 4.45, 4.4, 0.0, true)

	# 5 Bierkeller der Schenke (Unterschlupf)
	k = skeller
	k.room.shelter = "shelter_schenke"
	k.furn("stairs", 1.3, 1.4, 180.0)
	k.door(0.0, 1.4, 0.0)
	k.portal("exit_schenkekeller", 2.8, 1.4, "LUKE ZUR SCHANKSTUBE", schenke.p(7.0, 2.4), 180.0, schenke.room.id)
	k.furn("stairs", 6.7, 11.0, 0.0, Vector3(260, 110, 250))
	k.portal("exit_schenkekeller_hof", 5.0, 11.0, "KELLERLUKE ZUM HOLZMARKT", m.call(-64.5, -57.2), -90.0, "", "", "", 1.0)
	k.furn("barrel_rack", 7.5, 4.0, 180.0)
	k.furn("barrel_rack", 7.5, 7.6, 180.0)
	k.furn("sacks", 1.0, 6.2)
	k.furn("crate", 0.6, 8.6)
	k.furn("crate", 0.6, 9.5)
	k.bin(1.3, 11.1)
	k.bin(2.6, 11.1)
	k.furn("cot", 4.2, 1.1, 90.0, Vector3(195, 85, 35), 1)
	k.marker("shelter_schenke", 4.2, 2.1, "STROHLAGER", 150.0)
	k.wake(4.2, 2.7, 0.0)
	k.light(5.6, 1.0, 100.0, 260.0, 0.35)
	k.light(4.0, 8.0, 200.0, 320.0, 0.35)

	# 6 Archiv unter dem Alten Rathaus (Blutregister)
	k = archiv
	k.furn("stairs", 1.3, 2.0, 180.0)
	k.door(0.0, 2.0, 0.0)
	k.portal("exit_archiv", 2.8, 2.0, "ARCHIVTREPPE HINAUF", m.call(-48.6, 40), 180.0, "", "", "", 1.0)
	for y in [4.6, 7.0, 9.4, 11.8]:
		k.furn("archive_shelf", 4.4, y, 90.0)
	k.furn("desk", 8.1, 8.2, 180.0)
	k.furn("chair", 8.7, 8.2, 180.0, Vector3(55, 55, 120))
	k.light(8.1, 8.2, 105.0, 300.0)
	k.furn("table", 5.0, 14.7, 0.0, Vector3(70, 60, 110), 2)
	k.marker("archiv_register", 5.0, 13.9, "BLUTREGISTER", 160.0)
	k.furn("candelabra", 6.2, 15.3)
	k.furn("crate", 1.0, 8.0)
	k.marker("weapon_dolch_archiv", 1.9, 7.2, "Dolch", 130.0)
	k.marker("pickup_kugeln_archiv", 7.4, 8.2, "Kugeln und Zündhütchen", 130.0)
	k.furn("crate", 1.0, 9.0)
	k.furn("cabinet", 0.32, 13.5, 0.0, Vector3.ZERO, 2)
	k.furn("stairs", 7.6, 1.3, -90.0)
	k.portal("int_ratssaal_treppe", 7.6, 3.0, "TREPPE ZUM RATSSAAL", rat.p(2.0, 1.6), 0.0, rat.room.id, "flag:rat_audienz|flag:archiv_ratssaal",
		"Die Tür am Treppenkopf ist von oben verriegelt. Dahinter Stimmen – der Rat tagt.")
	k.light(4.5, 8.2, 230.0, 420.0, 0.4)
	k.lore("lore_e6", 2.2, 14.2, "»Brandt. Ich habe seinen Namen aus dem Register gestrichen. Es war das Letzte, was ich für ihn tun konnte.« – E.")

	# 7 Ratssaal (Leinevertrag 1824)
	k = rat
	k.door(0.0, 10.0, 0.0)
	k.portal("exit_ratssaal", 0.9, 10.0, "HINAUS AUF DEN MARKT", m.call(-26.0, 27), 0.0, "")
	k.door(0.0, 1.6, 0.0)
	k.portal("exit_ratssaal_archiv", 0.9, 1.6, "TREPPE ZUM ARCHIV", archiv.p(6.3, 3.0), 180.0, archiv.room.id)
	k.furn("rug", 5.5, 10.0, 90.0, Vector3(1000, 300, 2))
	k.furn("table", 5.5, 10.0, 90.0, Vector3(800, 180, 80), 1)
	for y in [7.0, 8.5, 10.0, 11.5, 13.0]:
		k.furn("chair", 4.25, y, 0.0, Vector3(55, 55, 120))
		k.furn("chair", 6.75, y, 180.0, Vector3(55, 55, 120))
	k.furn("chair", 5.5, 14.8, -90.0, Vector3(70, 70, 150), 1)
	k.furn("chair", 5.5, 5.2, 90.0, Vector3(70, 70, 150), 1)
	k.furn("chandelier", 5.5, 6.5)
	k.furn("chandelier", 5.5, 13.5)
	k.furn("fireplace", 10.7, 10.0, 180.0, Vector3(70, 240, 190))
	k.furn("painting", 5.5, 19.95, -90.0, Vector3(8, 420, 260), 3)
	k.marker("ratssaal_vertrag", 5.5, 18.6, "GEMÄLDE · DER LEINEVERTRAG", 200.0)
	k.furn("painting", 10.95, 4.5, 180.0, Vector3(8, 110, 150))
	k.furn("painting", 10.95, 15.5, 180.0, Vector3(8, 110, 150))
	k.furn("tapestry", 5.5, 0.05, 90.0, Vector3(8, 360, 300), 1)
	k.furn("clock", 0.2, 18.5, 0.0)

	# 8 Ballhof: Waisengericht auf neutralem Boden
	k = ballhof
	k.door(0.0, 1.5, 0.0)
	k.portal("exit_ballhof", 0.9, 1.5, "HINAUS AUF DEN BALLHOFPLATZ", m.call(125, -11), 180.0, "")
	for x in [4.0, 10.0]:
		for y in [5.0, 10.0, 15.0, 20.0, 25.0]:
			k.furn("pillar", x, y, 0.0, Vector3(36, 36, 0), 1)
	k.furn("judge_bench", 7.0, 28.2, -90.0)
	for x in [5.5, 7.0, 8.5]:
		k.furn("chair", x, 29.45, -90.0, Vector3(65, 65, 150), 1)
	k.furn("dock", 7.0, 18.5, 90.0)
	k.marker("ballhof_anklagebank", 7.0, 16.8, "ANKLAGEBANK", 180.0)
	k.furn("table", 2.6, 22.0, 90.0)
	k.furn("table", 11.4, 22.0, 90.0)
	for y in [21.4, 22.6]:
		k.furn("chair", 1.9, y, 0.0)
		k.furn("chair", 12.1, y, 180.0)
	k.furn("tapestry", 0.05, 22.0, 0.0, Vector3(8, 220, 380), 1)
	k.furn("tapestry", 13.95, 22.0, 180.0, Vector3(8, 220, 380), 2)
	for y in [2.5, 4.0, 6.5, 8.0, 11.5, 13.0]:
		k.furn("bench", 3.8, y, 90.0)
		k.furn("bench", 10.2, y, 90.0)
	k.furn("chandelier", 7.0, 10.0, 0.0, Vector3.ZERO, 1)
	k.furn("chandelier", 7.0, 22.0, 0.0, Vector3.ZERO, 1)
	k.furn("candelabra", 2.8, 27.4)
	k.furn("candelabra", 11.2, 27.4)

	# 9 Kammer im Leineschloss (Unterschlupf)
	k = kammer
	k.room.shelter = "shelter_schloss"
	k.door(0.0, 5.0, 0.0)
	k.portal("exit_schlosskammer", 0.9, 5.0, "SEITENPFORTE", m.call(-140, -95.0), 90.0, "")
	k.furn("bed", 4.5, 7.8, -90.0, Vector3.ZERO, 1)
	k.marker("shelter_schloss", 4.5, 6.3, "HIMMELBETT", 160.0)
	k.wake(3.0, 6.2, 180.0)
	k.furn("fireplace", 6.7, 3.4, 180.0)
	k.furn("chair", 5.3, 2.7, 20.0, Vector3(70, 70, 105), 1)
	k.furn("chair", 5.3, 4.1, -20.0, Vector3(70, 70, 105), 1)
	k.furn("painting", 3.4, 0.05, 90.0, Vector3(8, 90, 160), 2)
	k.furn("cabinet", 0.3, 2.2, 0.0, Vector3(55, 110, 160), 1)
	k.light(0.45, 2.2, 168.0, 240.0)
	k.furn("cabinet", 0.3, 7.6, 0.0)
	k.furn("rug", 3.5, 4.0, 0.0, Vector3(400, 300, 2), 1)
	k.furn("candelabra", 3.2, 8.5)
	k.door(5.5, 0.0, 90.0)
	k.portal("int_rittersaal_kammer", 5.5, 0.9, "FLÜGELTÜR ZUM RITTERSAAL", saal.p(12.0, 2.0), 180.0, saal.room.id,
		"flag:hofkonzert|flag:eingeladen_hof", "Die Flügeltür zum Rittersaal ist abgeschlossen. Dahinter: Stille und kalter Kerzenrauch.")
	k.furn("tapestry", 6.95, 7.0, 180.0, Vector3(8, 180, 300), 3)
	k.portal("int_gewoelbe", 6.3, 7.0, "WANDTEPPICH", gewoelbe.p(1.8, 5.0), 0.0, gewoelbe.room.id, "flag:schloss_gewoelbe", "", 2.0)

	# 10 Rittersaal (Hofkonzert)
	k = saal
	k.door(7.0, 26.0, -90.0)
	k.portal("exit_rittersaal", 7.0, 25.1, "PORTIKUS · FREITREPPE", m.call(-168, -88.5), 90.0, "")
	k.door(14.0, 2.0, 180.0)
	k.portal("exit_rittersaal_kammer", 13.1, 2.0, "ZUR KAMMER", kammer.p(5.5, 1.8), 90.0, kammer.room.id)
	for y in [3.0, 7.0, 11.0, 15.0, 19.0, 23.0]:
		k.furn("pillar", 0.3, y, 0.0, Vector3(50, 80, 0), 2)
		k.furn("pillar", 13.7, y, 0.0, Vector3(50, 80, 0), 2)
	for y in [5.0, 9.0, 13.0, 17.0, 21.0]:
		k.furn("painting", 13.95, y, 180.0, Vector3(8, 160, 220))
	for y in [6.5, 13.0, 19.5]:
		k.furn("chandelier", 7.0, y, 0.0, Vector3(240, 240, 140))
	k.furn("piano", 10.0, 21.5, 200.0)
	k.furn("chair", 9.0, 20.6, 20.0)
	k.marker("rittersaal_fluegel", 8.6, 19.6, "FLÜGEL", 180.0)
	for c in 6:
		for y in [8.0, 9.5, 11.0, 12.5]:
			k.furn("chair", 3.6 + c * 1.25, y, 90.0, Vector3(48, 48, 100), 1)
	k.furn("rug", 7.0, 13.0, 90.0, Vector3(2200, 500, 2), 1)
	k.furn("tapestry", 0.05, 13.0, 0.0, Vector3(8, 300, 450), 2)

	# 11 Das zugemauerte Gewoelbe von 1694
	k = gewoelbe
	k.furn("brickwall", 0.25, 2.2, 0.0, Vector3(50, 440, 0), 1)
	k.furn("brickwall", 0.25, 7.8, 0.0, Vector3(50, 440, 0), 1)
	k.portal("exit_gewoelbe", 0.9, 5.0, "DURCH DIE MAUERBRESCHE", kammer.p(5.9, 6.0), 180.0, kammer.room.id, "", "", 1.0)
	k.furn("sarcophagus", 6.6, 5.0, 0.0, Vector3(300, 140, 120), 1)
	k.marker("gewoelbe_schlaefer", 4.6, 5.0, "DER SCHLÄFER", 170.0)
	for x in [4.0, 9.0]:
		for y in [2.5, 7.5]:
			k.furn("pillar", x, y, 0.0, Vector3(60, 60, 0))
	k.furn("bones", 2.5, 1.5)
	k.furn("bones", 8.6, 1.3)
	k.furn("bones", 8.6, 8.7)
	k.furn("bones", 2.4, 8.6)
	k.light(6.6, 5.0, 300.0, 140.0, 0.15)
	k.lore("lore_e7", 9.0, 5.0, "»Er schläft nicht. Er wartet. Mauert ihn wieder zu, bevor er Hunger bekommt.« – E.")

	# 12 Marktkirche (Andacht, Mira)
	k = kirche
	k.door(0.0, 30.0, 0.0)
	k.portal("exit_marktkirche", 0.9, 30.0, "SÜDPORTAL", m.call(-15.6, 14), 180.0, "")
	for x in [7.0, 15.0]:
		for y in [9.0, 15.5, 22.0, 28.5, 35.0, 41.5]:
			k.furn("pillar", x, y, 0.0, Vector3(130, 130, 0))
	var py := 12.0
	while py <= 37.0:
		k.furn("pew", 9.05, py, 90.0, Vector3(60, 270, 95))
		k.furn("pew", 12.95, py, 90.0, Vector3(60, 270, 95))
		py += 1.3
	k.furn("rug", 11.0, 30.0, 90.0, Vector3(4400, 160, 2), 1)
	k.furn("altar", 11.0, 50.6, -90.0)
	k.furn("candelabra", 9.0, 49.6, 0.0, Vector3(50, 50, 200))
	k.furn("candelabra", 13.0, 49.6, 0.0, Vector3(50, 50, 200))
	k.furn("pulpit", 15.2, 31.8, 180.0)
	k.furn("organ", 11.0, 1.3, 90.0)
	for y in [20.0, 32.0, 44.0]:
		k.furn("chandelier", 11.0, y, 0.0, Vector3(260, 260, 140), 2)
	k.furn("painting", 0.05, 26.0, 0.0, Vector3(8, 140, 100), 4)
	k.marker("kirche_andacht", 1.0, 26.0, "ANSCHLAGTAFEL", 160.0)
	k.spawn(_person("pedestrian", "Küster Bremer", "", "trauer", 44.0), 12.0, 46.5, -90.0)

	# 13 Torschreiberei am Steintor (Viktor Sand)
	k = kontor
	k.door(3.0, 0.0, 90.0)
	k.portal("exit_torschreiberei", 3.0, 0.9, "HINAUS ANS STEINTOR", m.call(236, 5.0), -90.0, "")
	k.furn("desk", 3.0, 4.0, 0.0, Vector3(70, 120, 120), 1)
	k.marker("torschreiber_buch", 2.2, 4.0, "KONTORBUCH", 150.0)
	k.marker("weapon_pistole_kontor", 4.6, 4.2, "Perkussionspistole", 130.0)
	k.light(3.0, 4.0, 150.0, 340.0)
	k.furn("shelf", 5.78, 2.0, 180.0, Vector3.ZERO, 2)
	k.furn("shelf", 5.78, 3.4, 180.0, Vector3.ZERO, 2)
	k.furn("cabinet", 5.7, 6.6, 180.0, Vector3(60, 90, 140), 3)
	k.furn("stove", 3.0, 7.58, -90.0, Vector3(70, 80, 160))
	k.furn("chair", 1.6, 6.0, 0.0)
	k.furn("clock", 0.2, 6.9, 0.0)
	k.furn("painting", 4.8, 0.05, 90.0, Vector3(8, 120, 90), 5)

	# 14 Leinemuehle: Mahlstube (Ertrunkene)
	k = muehle
	k.door(5.0, 12.0, -90.0)
	k.portal("exit_mahlstube", 5.0, 11.1, "HINAUS ANS HOHE UFER", m.call(49, -155), 90.0, "")
	k.furn("millstone", 5.5, 6.5)
	k.furn("gear", 5.0, 0.8, 90.0)
	k.furn("sacks", 1.2, 9.6)
	k.furn("sacks", 2.5, 10.9, 90.0)
	k.furn("sacks", 8.8, 10.8)
	k.furn("crate", 8.8, 2.0)
	k.furn("crate", 8.0, 3.1)
	k.marker("weapon_hammer_muehle", 7.6, 4.6, "Schmiedehammer", 130.0)
	k.furn("stairs", 8.7, 7.4, 0.0)
	for pp: Vector2 in [Vector2(3.0, 3.0), Vector2(3.0, 10.0), Vector2(7.4, 3.6)]:
		k.furn("pillar", pp.x, pp.y, 0.0, Vector3(32, 32, 0), 1)
	k.furn("hatch", 1.6, 4.4)
	k.marker("muehle_falltuer", 2.3, 4.4, "FALLTÜR ZUM MÜHLGRABEN", 160.0)
	k.light(5.5, 9.0, 190.0, 430.0, 0.45)
	k.light(4.0, 3.0, 210.0, 300.0, 0.35)
