class_name AltstadtLayout
extends RefCounted
## Altstadt nach historischem Plan (Portierung von FBSWorldLayout::MakeAltstadt).
## Innenraeume (BSInteriors) folgen in Phase 4.

const K := WorldLayout.Kind
const G := WorldLayout.Ground

static func _c(r: int, g: int, b: int) -> Color:
	return Color8(r, g, b)

static func _style() -> Dictionary:
	return {
		"front_min": 6.5, "front_max": 11.0, "depth_min": 9.0, "depth_max": 14.0, "floors_min": 2, "floors_max": 4,
		"stein_chance": 0.12, "palais_chance": 0.0, "twete_chance": 0.1, "gable_chance": 0.6,
		"plaster": [_c(196, 186, 164), _c(184, 168, 132), _c(160, 152, 138), _c(176, 158, 142), _c(204, 196, 178), _c(150, 140, 120)],
		"stone": [_c(150, 134, 110), _c(128, 100, 80), _c(118, 110, 100)],
		"roofs": [_c(92, 44, 32), _c(78, 40, 30), _c(60, 52, 50), _c(104, 56, 38)],
	}

## Baut den Grundriss. Saat 1 ergibt die Standardstadt.
static func make(seed_value: int = 1) -> WorldLayout:
	var l := WorldLayout.new()
	l.display_name = "Altstadt"
	l.bounds = WorldLayout.mr(-262, -332, 362, 234)
	l.facade_tint = _c(176, 164, 140)
	var rng := UERandom.new(seed_value * 7919 + 1843)
	var k := CityKit.new(l, rng)

	k.add_ground(WorldLayout.mr(-262, -158, 256, 234), G.DIRT)
	k.add_ground(WorldLayout.mr(-262, -332, 362, -192), G.DIRT)
	_river_and_streets(k)
	_landmarks(k)
	var cem_paths := _cemetery(k)
	_neustadt(k)

	k.fill_houses(_style(), "haus")
	k.gardens(WorldLayout.mr(156, -150, 246, 204), 120)
	k.gardens(WorldLayout.mr(-255, -330, 355, -206), 220)
	k.gardens(WorldLayout.mr(-232, -150, 150, 204), 160)
	k.backyards(WorldLayout.mr(-232, -150, 240, 200), 260)
	k.backyards(WorldLayout.mr(-240, -326, 340, -206), 90)
	k.compute_exposure()

	_lamps(k)
	_paths(k, cem_paths)
	_story(k)
	_population(k)
	l.player_start = WorldLayout.m(313.5, -6)
	l.player_start_yaw = 180.0
	# Begehbare Innenraeume der Story- und Missionsgebaeude (Gruft, Praxis, Schenke, Rathaus, Ballhof, Schloss ...)
	InteriorsLayout.add_altstadt(l)
	return l

static func _river_and_streets(k: CityKit) -> void:
	var _l := k.l
	k.bridge(WorldLayout.mr(-76, -192, -64, -158), "leinebruecke")
	k.bridge(WorldLayout.mr(95, -192, 105, -158), "kreuzbruecke")
	k.water(WorldLayout.mr(-262, -190, 362, -160))
	k.quay(-160.0, -262, 362, [Vector2(-76, -64), Vector2(95, 105), Vector2(-205, -130), Vector2(-30, 40), Vector2(38, 60), Vector2(70, 80)])
	k.blockers.append(WorldLayout.mr(-262, -160, 362, -153))
	k.blockers.append(WorldLayout.mr(-262, -197, 362, -190))
	k.quay(-190.0, -262, 362, [Vector2(-76, -64), Vector2(95, 105)])

	for s: Array in [
		[-230, -90, 60, -90, 8, "LEINSTRASSE"], [-80, -150, -32, -150, 6, "AM HOHEN UFER"],
		[-12, -150, 170, -150, 6, "AM HOHEN UFER"], [-72, -158, -72, -94, 7, "ROSSMÜHLE"],
		[-34, -86, -34, -38, 6, "MARKTSTRASSE"], [-34, -62, 150, -62, 6, "BURGSTRASSE"],
		[-28, -40, 110, -40, 6, "KRAMERSTRASSE"], [-150, 62, 150, 62, 7, "KNOCHENHAUERSTRASSE"],
		[-52, -38, -52, 140, 7, "KÖBELINGER STRASSE"], [-52, 20, -150, 20, 7, "SCHMIEDESTRASSE"],
		[-110, -86, -110, 204, 8, "OSTERSTRASSE"], [-150, -86, -150, 204, 6, "SEILWINDERSTRASSE"],
		[-150, 92, -232, 92, 6, "AEGIDIENSTRASSE"], [32, -36, 32, 62, 6, "PFERDESTRASSE"],
		[100, -150, 100, 204, 6, "KREUZSTRASSE"], [152, -150, 152, 204, 6, "BALLHOFSTRASSE"],
		[152, 0, 244, 0, 8, "STEINSTRASSE"], [100, -11, 113, -11, 5, "BALLHOFGASSE"],
		[280, -150, 280, 204, 10, "VOR DEM STEINTORE"], [274, 0, 292, 0, 8, "NIKOLAIWEG"],
		[210, 4, 210, 204, 7, "GOSERIEDE"], [156, 120, 244, 120, 6, "LANGE LAUBE"],
		[228, -150, 228, -6, 6, "GOLDENER WINKEL"], [25, 66, 25, 204, 6, "GROSSE PACKHOFSTRASSE"],
		[-192, -86, -192, 88, 6, "TIEFENTHAL"],
	]:
		k.street(s[0], s[1], s[2], s[3], s[4], s[5])

	k.plaza(WorldLayout.mr(-26, -36, 28, 56), G.FLAGS, "MARKT")
	k.plaza(WorldLayout.mr(-66, -86, -38, -55), G.PLAZA, "HOLZMARKT")
	k.plaza(WorldLayout.mr(112, -36, 126, 14), G.FLAGS, "BALLHOFPLATZ")
	k.plaza(WorldLayout.mr(160, -142, 198, -80), G.FLAGS, "KREUZKIRCHHOF")
	k.plaza(WorldLayout.mr(-228, 100, -184, 182), G.FLAGS, "AEGIDIENKIRCHHOF")

	# Geschleifte Waelle: Promenaden mit Baumreihen, davor die Graeben
	k.plaza(WorldLayout.mr(-246, -86, -234, 206), G.GRAVEL, "FRIEDRICHSWALL", false)
	k.plaza(WorldLayout.mr(-246, 206, 256, 220), G.GRAVEL, "GEORGSWALL", false)
	k.plaza(WorldLayout.mr(246, -150, 258, 220), G.GRAVEL, "STEINTORWALL", false)
	k.bridge(WorldLayout.mr(262, -6, 274, 6), "steintorbruecke", 0)
	k.water(WorldLayout.mr(-260, -86, -250, 234))
	k.water(WorldLayout.mr(-250, 222, 262, 232))
	k.water(WorldLayout.mr(262, -158, 274, 234))
	k.trees(-240, -80, -240, 200, 14.0, 1.0)
	k.trees(-240, 213, 250, 213, 15.0, 1.0)
	k.trees(252, -140, 252, 214, 14.0, 1.0)

static func _landmarks(k: CityKit) -> void:
	var _l := k.l
	var brick := _c(122, 66, 50)
	var sand := _c(168, 150, 120)
	var b := k.landmark("marktkirche", WorldLayout.mr(-13, -26, 13, 40), K.KIRCHE, 2200.0, brick, 2, 0.0)
	b.extra = 9700.0
	b.roof_color = _c(64, 72, 70)
	b.sign_text = "Marktkirche St. Georgii et Jacobi"
	b = k.landmark("rathaus", WorldLayout.mr(-45, 2, -29, 52), K.RATHAUS, 1700.0, brick, 1, 27.0)
	b.roof_color = _c(78, 40, 30)
	b.sign_text = "Altes Rathaus"
	b = k.landmark("leineschloss", WorldLayout.mr(-205, -158, -130, -98), K.SCHLOSS, 2100.0, sand, 3, -168.0)
	b.roof_color = _c(64, 66, 70)
	b.sign_text = "Leineschloss"
	b = k.landmark("ballhof", WorldLayout.mr(128, -30, 146, 8), K.BALLHOF, 1500.0, _c(196, 184, 160), 0, -11.0)
	b.roof_color = _c(86, 44, 32)
	b.sign_text = "Ballhof 1649"
	b = k.landmark("kreuzkirche", WorldLayout.mr(172, -122, 186, -92), K.KIRCHE, 1400.0, _c(132, 120, 100), 2, 179.0)
	b.extra = 4800.0
	b.roof_color = _c(70, 60, 56)
	b.sign_text = "Kreuzkirche"
	b = k.landmark("aegidienkirche", WorldLayout.mr(-216, 112, -196, 166), K.KIRCHE, 1700.0, _c(140, 124, 100), 2, -206.0)
	b.extra = 6200.0
	b.roof_color = _c(66, 70, 68)
	b.sign_text = "Aegidienkirche"
	b = k.landmark("beginenturm", WorldLayout.mr(-28, -164, -17, -153), K.TURM, 2200.0, _c(120, 112, 98), 3)
	b.roof_color = _c(60, 52, 48)
	k.landmark("stadtmauer_ufer", WorldLayout.mr(-12, -160, 38, -158), K.WALL, 380.0, _c(112, 104, 92), 3)
	b = k.landmark("leinemuehle", WorldLayout.mr(40, -178, 58, -158), K.MUEHLE, 1100.0, _c(150, 132, 110), 3, 49.0)
	b.roof_color = _c(88, 46, 34)
	b = k.landmark("schenke", WorldLayout.mr(-66, -54, -52, -42), K.SCHENKE, 1300.0, _c(188, 172, 140), 2, -59.0)
	b.floors = 3
	b.roof_color = _c(92, 46, 34)
	b.sign_text = "BROYHAN-SCHENKE"
	k.mark_house()
	b = k.landmark("haller", WorldLayout.mr(-127, 104, -114, 116), K.HALLER, 1300.0, _c(196, 188, 168), 1, 110.0)
	b.floors = 3
	b.roof_color = _c(78, 42, 32)
	b.sign_text = "Dr. F. Haller · Wundarzt"
	k.mark_house()
	b = k.landmark("marstall", WorldLayout.mr(160, 20, 178, 70), K.STEINHAUS, 1200.0, sand, 0, 45.0)
	b.floors = 2
	b.roof_color = _c(64, 66, 70)
	# Marstallhof mit Pferden (eingezaeunt)
	k.add_ground(WorldLayout.mr(182, 20, 198, 70), G.DIRT)
	k.blockers.append(WorldLayout.mr(182, 20, 198, 70))
	var fence := _c(90, 70, 50)
	k.add("marstall_zaun_n", WorldLayout.mr(197.6, 20, 198, 70), K.FENCE, 130.0, fence).blocks_sight = false
	k.add("marstall_zaun_w", WorldLayout.mr(182, 20, 198, 20.4), K.FENCE, 130.0, fence).blocks_sight = false
	k.add("marstall_zaun_o", WorldLayout.mr(182, 69.6, 198, 70), K.FENCE, 130.0, fence).blocks_sight = false

	# Steintor: Torschreiberhaus und Torpfeiler
	b = k.landmark("torhaus", WorldLayout.mr(230, 8, 243, 21), K.TORHAUS, 900.0, sand, 2, 236.0)
	b.floors = 1
	b.roof_color = _c(70, 64, 60)
	b.sign_text = "Königl. Torschreiberei"
	k.landmark("torpfeiler_w", WorldLayout.mr(257, -9, 261, -5), K.SAEULE, 620.0, sand, 0)
	k.landmark("torpfeiler_o", WorldLayout.mr(257, 5, 261, 9), K.SAEULE, 620.0, sand, 0)

## St. Nikolai-Friedhof (Startort). Liefert die Wege zurueck.
static func _cemetery(k: CityKit) -> Array[Rect2]:
	var l := k.l
	var rng := k.rng
	var cem := WorldLayout.mr(292, -72, 356, 82)
	k.add_ground(cem, G.GRASS)
	k.blockers.append(cem)
	var wall := _c(104, 98, 86)
	k.add("friedhofsmauer_s1", WorldLayout.mr(292, -72, 293, -5), K.WALL, 240.0, wall)
	k.add("friedhofsmauer_s2", WorldLayout.mr(292, 5, 293, 82), K.WALL, 240.0, wall)
	k.add("friedhofsmauer_n", WorldLayout.mr(355, -72, 356, 82), K.WALL, 240.0, wall)
	k.add("friedhofsmauer_w", WorldLayout.mr(292, -72, 356, -71), K.WALL, 240.0, wall)
	k.add("friedhofsmauer_o", WorldLayout.mr(292, 81, 356, 82), K.WALL, 240.0, wall)
	var b := k.landmark("nikolaikapelle", WorldLayout.mr(318, -14, 332, 12), K.KAPELLE, 1250.0, _c(126, 116, 100), 0, -6.0)
	b.roof_color = _c(62, 60, 58)
	b.sign_text = "Nikolaikapelle"
	var paths: Array[Rect2] = [
		WorldLayout.mr(293, -2, 318, 2), WorldLayout.mr(303, -70, 307, 80), WorldLayout.mr(293, -42, 354, -38),
		WorldLayout.mr(293, 38, 354, 42), WorldLayout.mr(343, -70, 347, 80)]
	for p in paths:
		k.add_ground(p, G.DIRT)
	# Grabsteine und -kreuze
	var n := 296.0
	while n < 352.0:
		var e := -67.0
		while e < 78.0:
			var p := WorldLayout.m(n, e)
			var skip := rng.frand() < 0.32
			for pa in paths:
				if WorldLayout.contains(pa.grow(140.0), p):
					skip = true
			if WorldLayout.contains(WorldLayout.mr(314, -18, 336, 16), p):
				skip = true
			if not skip:
				var g := k.add("grab_%d" % k.box_n, WorldLayout.rc(p - Vector2(35, 45), p + Vector2(35, 45)), K.GRAVE,
					rng.frand_range(70.0, 150.0), CityKit.desat(_c(120, 116, 106), 0.5))
				g.blocks_sight = false
				g.extra = 1.0 if rng.frand() < 0.3 else 0.0
			e += 2.8
		n += 3.6
	for i in 26:
		var e := rng.frand_range(-68.0, 78.0)
		var nn := rng.frand_range(296.0, 352.0)
		var p := WorldLayout.m(nn, e)
		if WorldLayout.contains(WorldLayout.mr(312, -20, 338, 18), p):
			continue
		l.trees.append({"p": p, "scale": rng.frand_range(1.2, 1.7)})
		l.leaf_piles.append({"p": p, "r": 900.0})
	return paths

## Rand der Calenberger Neustadt (Westufer).
static func _neustadt(k: CityKit) -> void:
	for s: Array in [
		[-255, -201, 355, -201, 8, "AM LEINEUFER"], [-70, -330, -70, -205, 8, "CALENBERGER STRASSE"],
		[60, -330, 60, -205, 6, "ROTE REIHE"], [-250, -252, 200, -252, 6, "NEUSTÄDTER STRASSE"],
	]:
		k.street(s[0], s[1], s[2], s[3], s[4], s[5])
	k.plaza(WorldLayout.mr(-184, -330, -138, -258), G.FLAGS, "NEUSTÄDTER KIRCHHOF", false)
	var b := k.landmark("neustaedter_kirche", WorldLayout.mr(-170, -318, -152, -270), K.KIRCHE, 1600.0, _c(168, 150, 120), 2, -161.0)
	b.extra = 7400.0
	b.roof_color = _c(62, 64, 66)
	b.sign_text = "Neustädter Hof- und Stadtkirche"
	k.trees(-180, -326, -142, -326, 9.0, 0.5)
	for s: Array in [
		[200, -252, 355, -252, 6, "NEUSTÄDTER STRASSE"], [150, -330, 150, -205, 7, "LANGE STRASSE"],
		[262, -330, 262, -205, 6, "BERGSTRASSE"], [64, -300, 355, -300, 5, "GARTENSTRASSE"],
	]:
		k.street(s[0], s[1], s[2], s[3], s[4], s[5])

## Gaslaternen und Schieber.
static func _lamps(k: CityKit) -> void:
	var l := k.l
	for f in k.fronts.size():
		if k.front_names[f] == "NIKOLAIWEG":
			continue
		var valve := "schieber_%d" % f
		var west := k.fronts[f].end.y < -19000.0
		var spacing := 2600.0 if k.front_is_plaza[f] else (3200.0 if west else 2400.0)
		var before := l.lamps.size()
		k.lamps_along(f, spacing, valve)
		if l.lamps.size() > before:
			k.valve_for(f, valve)
	for br in k.bridges:
		l.lamps.append({"p": br.get_center() + Vector2(br.size.x * 0.5 - 40.0, 0.0), "wall": false, "arm": Vector2(-1, 0),
			"phase": 2.0, "valve": "schieber_bruecken", "broken": false})
	if not k.bridges.is_empty():
		l.valves.append({"id": "schieber_bruecken", "p": WorldLayout.m(-66, -150), "street": "Leinebrücken"})

## Wegenetz und Streifen.
static func _paths(k: CityKit, cem_paths: Array[Rect2]) -> void:
	var l := k.l
	k.nodes(1100.0)
	for p in cem_paths:
		var along_y := p.size.y >= p.size.x
		var length := p.size.y if along_y else p.size.x
		var c := p.get_center()
		var t := 150.0
		while t <= length - 150.0:
			l.nodes.append(Vector2(c.x, p.position.y + t) if along_y else Vector2(p.position.x + t, c.y))
			t += 900.0
		l.nodes.append(Vector2(c.x, p.end.y - 150.0) if along_y else Vector2(p.end.x - 150.0, c.y))
	for extra in [WorldLayout.m(296, 0), WorldLayout.m(312, -6), WorldLayout.m(240, 0)]:
		l.nodes.append(extra)
	var keep := PackedVector2Array()
	for p in l.nodes:
		if not l.inside_solid(p, 50.0) and WorldLayout.contains(l.bounds.grow(-150.0), p):
			keep.append(p)
	l.nodes = keep
	l.build_graph(1650.0, 40.0)

	for route: Array in [
		[20, -32, 20, 50, -20, 50, -20, -32], [-34, -62, 100, -62, 100, -40, -34, -40],
		[-52, 20, -110, 20, -110, 62, -52, 62], [305, -40, 345, -40, 345, 40, 305, 40],
		[280, -120, 280, 120], [-72, -150, 100, -150, 100, -62, -34, -62, -34, -86, -72, -90],
		[-70, -201, 60, -201, 60, -252, -70, -252], [252, -40, 252, 60, 252, 0, 160, 0, 252, 0],
	]:
		var pts := PackedVector2Array()
		for i in range(0, route.size(), 2):
			pts.append(WorldLayout.m(route[i], route[i + 1]))
		l.routes.append(pts)

## Blutspuren, Marker, Beschriftungen, Lichter.
static func _story(k: CityKit) -> void:
	var l := k.l
	for e: Array in [
		["lore_e1", 313, 6, "»Ich habe dich nicht zufällig gewählt. Verzeih mir.« – E."],
		["lore_e5", 70, -62, "»Burgstraße, dritte Laterne. Ich habe sie selbst gelöscht, bevor du kamst.« – E."],
		["lore_e2", 122, 8, "»1824. Ich setzte den Leinevertrag auf. Beide Seiten tranken auf ihn – und auf mich.« – E."],
		["lore_e3", -16, -150, "»Sie sagen, Waisen werden vernichtet. Sie lügen. Sie werden verfüttert.« – E."],
		["lore_e4", -128, -92, "»Juli 1694. Der Graf ging ins Schloss und kam nie heraus. Ich weiß jetzt, warum.« – E."],
	]:
		l.lore.append({"id": e[0], "p": WorldLayout.m(e[1], e[2]), "text": e[3]})
	for e: Array in [
		["shelter_gruft", 315.5, -6, 260, "GRUFT DER NIKOLAIKAPELLE"], ["haller_door", -112.5, 110, 230, "PRAXIS DR. HALLER"],
		["schenke", -59, -55.5, 220, "BROYHAN-SCHENKE"], ["shelter_schenke", -64.5, -55.5, 200, "KELLER DER SCHENKE"],
		["shelter_schloss", -140, -96.5, 220, "SEITENPFORTE LEINESCHLOSS"], ["ballhof", 126.5, -11, 300, "BALLHOF"],
		["rathaus_archiv", -47, 40, 220, "ARCHIVTREPPE"], ["marktkirche_turm", 0, -27.5, 230, "TURMPFORTE"],
		["torschreiber", 236, 6.5, 220, "TORSCHREIBEREI"], ["travel_droschke", 24, 52, 320, "DROSCHKENSTAND"],
		["travel_kahn", 75, -157, 300, "ANLEGER (LEINEKAHN)"], ["muehle", 49, -156.5, 220, "LEINEMÜHLE"],
		["steintor", 266, 0, 650, "STEINTOR"],
	]:
		l.markers.append({"id": e[0], "p": WorldLayout.m(e[1], e[2]), "radius": float(e[3]), "label": e[4]})

	k.label("MARKT", 22, 10, true, 260.0)
	k.label("HOLZMARKT", -52, -72, true, 180.0)
	k.label("BURGSTRASSE", 60, -62, false)
	k.label("KRAMERSTRASSE", 60, -40, false)
	k.label("KNOCHENHAUERSTRASSE", 90, 62, false)
	k.label("OSTERSTRASSE", -110, 150, true)
	k.label("KÖBELINGER STRASSE", -52, 100, true)
	k.label("LEINSTRASSE", -60, -90, false)
	k.label("AM HOHEN UFER", 60, -150, false)
	k.label("LEINE", 140, -175, false, 420.0)
	k.label("STEINSTRASSE", 200, 0, false)
	k.label("ST. NIKOLAI-FRIEDHOF", 300, 40, true, 200.0)
	l.labels.append({"text": "TRAU KEINEM HOF", "p": WorldLayout.m(317.8, 2), "height": 230.0, "flat": false,
		"yaw": 180.0, "size": 70.0, "color": _c(150, 8, 16)})

	l.cameras.append({"p": WorldLayout.m(18, -30), "height": 150.0, "yaw": -40.0})
	l.cameras.append({"p": WorldLayout.m(60, -151), "height": 150.0, "yaw": 0.0})
	l.fires.append(WorldLayout.m(249, 16))
	l.fires.append(WorldLayout.m(28, -153))
	l.light_zones.append({"p": WorldLayout.m(-59, -58), "radius": 900.0, "strength": 0.65})
	l.light_zones.append({"p": WorldLayout.m(-27, 27), "radius": 700.0, "strength": 0.5})

## Bevoelkerung (Spawn-Daten; NightDirector.spawn_population setzt die Figuren).
static func _population(k: CityKit) -> void:
	var l := k.l
	var rng := k.rng
	var notes := ["angst", "euphorie", "trauer", "wut", "rausch", "euphorie", "trauer"]
	for n in ["Friedrich", "Wilhelmine", "Heinrich Bode", "Dorothea", "Carl", "Sophie Meyer", "Johann", "Louise",
			"August Tolle", "Henriette", "Ernst", "Caroline", "Georg Lampe", "Auguste", "Conrad", "Minna"]:
		l.spawns.append({"kind": "pedestrian", "name": n, "note": notes[rng.rand_range(0, notes.size() - 1)], "random_node": true})
	l.spawns.append({"kind": "pedestrian", "special": "petzold", "name": "Witwe Petzold",
		"look": {"dress": true, "face": 3, "coat": "282226", "shirt": "463c40", "pants": "221c1e", "skin": "dec4b0", "hair": "d6d6dc", "hat": "haube", "shawl": false, "cap": "463c40", "height": 0.93}, "note": "trauer",
		"p": WorldLayout.m(298, 10), "home": WorldLayout.m(298, 6), "state": "idle", "pool": 45.0})
	l.spawns.append({"kind": "beggar", "special": "totengraeber", "name": "Totengräber Kruse",
		"look": {"dress": false, "face": 1, "coat": "463e30", "shirt": "463e30", "skin": "c8a68c", "hair": "5a5046", "hat": "muetze", "cap": "2a251d"}, "note": "angst",
		"p": WorldLayout.m(338, 52), "state": "stand", "pool": 48.0})
	l.spawns.append({"kind": "beggar", "name": "Bettler", "look": {"dress": false, "coat": "544c3c", "shirt": "544c3c", "skin": "c4a082", "hair": "6e6050"}, "note": "trauer", "state": "sleep", "pool": 40.0, "p": WorldLayout.m(-30, -152)})
	for p: Array in [
		["bound", "Gebundener des Rats", "rat", 3, "wut"], ["bound", "Gebundener des Rats", "rat", 4, "wut"],
		["bound", "Gebundener des Rats", "rat", 7, "wut"], ["watchman", "Nachtwächter", "", 0, "angst"],
		["watchman", "Nachtwächter", "", 5, "trauer"], ["bound", "Lakai des Hofs", "hof", 6, "wut"],
	]:
		l.spawns.append({"kind": p[0], "name": p[1], "faction": p[2], "route": p[3], "note": p[4],
			"p": l.routes[p[3]][0], "state": "patrol", "pool": 45.0})
	l.spawns.append({"kind": "lamplighter", "name": "Lampenwärter Wilkens", "note": "trauer", "route": 1,
		"p": l.routes[1][0], "state": "walk", "pool": 50.0, "random_node": true})
	for c in l.cameras:
		var dir := Vector2.from_angle(deg_to_rad(c.yaw))
		l.spawns.append({"kind": "photographer", "name": "Daguerreotypist", "note": "euphorie", "state": "stand",
			"pool": 45.0, "p": c.p - dir * 110.0 + Vector2(0, 70)})
	for i in 6:
		var e := rng.frand_range(-30.0, 50.0)
		var n := rng.frand_range(16.0, 26.0)
		_animal(l, "taube", WorldLayout.m(n, e))
	for i in 3:
		_animal(l, "pferd", WorldLayout.m(188 + i * 3, 30 + i * 14))
	var rats := 0
	for b in l.boxes:
		if b.kind != K.BARREL or rats >= 10:
			continue
		_animal(l, "ratte", b.r.get_center() + Vector2(160, 0))
		rats += 1
	_animal(l, "ratte", WorldLayout.m(310, -30))
	_animal(l, "ratte", WorldLayout.m(326, 20))

static func _animal(l: WorldLayout, animal: String, p: Vector2) -> void:
	var pool := 30.0 if animal == "pferd" else (4.0 if animal == "taube" else 7.0)
	l.spawns.append({"kind": "animal", "animal": animal, "name": animal.capitalize(), "p": p, "home": p, "pool": pool})
