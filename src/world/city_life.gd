class_name CityLife
extends Node3D
## Stadtleben (Port von UE World/BSCityLife): Marktstaende mit Haendlern, Maronenroester, Schmiede,
## Feuerkoerbe mit Wartenden, Droschkenstand, Leierkasten und Bettler, Gespraechsgruppen, Tiere,
## Menge um die Spielfigur, Droschken auf dem Wegenetz, Strauchdiebe, Ausrufe und Gruesse.
## Wird je Nacht neu aufgebaut (Saat aus Nacht und Viertel, Zufall wie FRandomStream).
## Bei FVector2D(Zufall x, Zufall y) zieht der MSVC-Build zuerst y - hier ebenso.
##
## Beispiel:
##     var city := CityLife.new()
##     city.director = director
##     add_child(city)
##     city.setup()

const DATA_PATH := "res://data/city_life.json"
const C := WorldLayout.Kind

var director: NightDirector
var layout: WorldLayout
var altstadt := true
var seed_value := 1
var crowd: Array[NPC] = []
var extras_stalls := 0
var muggings := 0
## Strassengeraet (Zaehler, Pumpen).
var dressing: CityDressing
## Standorte der Feuer (cm), fuer Funken ab Phase 4/Partikel.
var fires: Array[Vector2] = []
var groups: Array[Dictionary] = []
var vendors: Array[Dictionary] = []
var carriages: Array[Carriage] = []
var doors: Array[Dictionary] = []

var _data: Dictionary = {}
var _t: Dictionary = {}
var _batcher: MeshBatcher
var _lights: Array[Vector2] = []
var _lamps: Array[OmniLight3D] = []
var _fire_lights: Array[OmniLight3D] = []
var _solids: StaticBody3D
var _greeted := {}
var _smith: NPC
var _anvil := Vector3.ZERO
var _anvil_t := 0.0
var _ember_t := 0.0
var _smoke_t := 0.0
var _smoke_list_t := 0.0
var _smoke_tops: Array[Vector3] = []
var _rng: RandomNumberGenerator
var _crowd_t := 0.0
var _carriage_t := 0.0
var _drunk_t := 4.0
var _greet_t := 0.0
var _warn_t := 0.0
var _mug_t := 120.0
var _lod_t := 0.0
var _flicker_t := 0.0
var _last_hour := -1
var _force_mug := false
var _lights_on := true

# ---------------------------------------------------------------- Aufbau

## Werte aus data/city_life.json.
static func load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return parsed if parsed is Dictionary else {}

## Ausstattung und Bewohner fuer den geladenen Grundriss anlegen.
func setup() -> void:
	if director == null or director.layout == null or director.game == null:
		return
	layout = director.layout
	_rng = director.rng
	_data = load_data()
	_t = _data.get("tuning", {})
	var c := director.game.campaign
	seed_value = c.night * 7919 + c.district * 31
	altstadt = c.district == BS.District.ALTSTADT
	_batcher = MeshBatcher.new(WorldMaterials.new())
	_solids = StaticBody3D.new()
	add_child(_solids)
	_collect_doors()
	dressing = CityDressing.new(layout, _batcher, _solids, self)
	dressing.data = _data
	dressing.seed_value = seed_value
	dressing.altstadt = altstadt
	dressing.build()
	if altstadt:
		_build_market()
		_build_forge()
		_build_cab_stand()
	_place_fire_baskets()
	_build_organ_and_beggars()
	_setup_tavern()
	_spawn_groups()
	_spawn_animals()
	_batcher.commit(self)

## Haustueren (Punkt vor der Tuer, Blick hinaus) fuer Bewohner, die aus dem Haus treten.
func _collect_doors() -> void:
	for b in layout.boxes:
		if (b.kind == C.FACHWERK or b.kind == C.STEINHAUS) and b.has_door:
			var n := face_normal(b.front_face)
			var dp := door_point(b)
			if not layout.inside_solid(dp + n * 90.0, 30.0):
				doors.append({"p": dp + n * 70.0, "n": n})

## Auswaerts-Richtung einer Fassade (0 = -X, 1 = +X, 2 = -Y, 3 = +Y).
static func face_normal(face: int) -> Vector2:
	return [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)][face]

## Tuermitte auf der Vorderseite eines Gebaeudes (cm).
static func door_point(b: WorldLayout.Box) -> Vector2:
	if b.front_face <= 1:
		return Vector2(b.r.position.x if b.front_face == 0 else b.r.end.x, b.door_along)
	return Vector2(b.door_along, b.r.position.y if b.front_face == 2 else b.r.end.y)

func _near(points: Array, p: Vector2, dist: float) -> bool:
	for q: Vector2 in points:
		if q.distance_to(p) < dist:
			return true
	return false

func _near_marker(p: Vector2, dist: float) -> bool:
	for m in layout.markers:
		if (m.p as Vector2).distance_to(p) < dist:
			return true
	return false

func _near_node(p: Vector2, dist: float) -> bool:
	for n in layout.nodes:
		if n.distance_to(p) < dist:
			return true
	return false

func _spawn(def: Dictionary, intent: String) -> NPC:
	var n := director.spawn_npc(def)
	if n != null:
		n.intent = intent
	return n

func _intent(key: String) -> String:
	return String((_data.get("intents", {}) as Dictionary).get(key, ""))

func _add_vendor(n: NPC, calls: Array, first: float) -> void:
	vendors.append({"who": n, "calls": calls, "t": first})

# ---------------------------------------------------------------- Bauteile

## Punkt relativ zu einem gedrehten Aufbau: vorn, rechts, Hoehe (cm).
func _at(p: Vector2, yaw: float, f: float, r: float, up: float) -> Vector3:
	var v := Vector2(f, r).rotated(deg_to_rad(yaw))
	return Vector3(p.x + v.x, p.y + v.y, up)

func _part(mesh: String, mat: String, p: Vector2, yaw: float, f: float, r: float, up: float, size: Vector3, color: Color) -> void:
	_batcher.add(mesh, mat, _at(p, yaw, f, r, up), size, color, MeshBatcher.rot(0, yaw), 90.0)

func _collide(p: Vector2, yaw: float, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.y, size.z, size.x) * 0.01
	cs.shape = shape
	cs.position = WorldLayout.to_3d(p, size.z * 0.5)
	cs.rotation.y = -deg_to_rad(yaw)
	_solids.add_child(cs)

func _light(at: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = WorldLayout.to_3d(Vector2(at.x, at.y), at.z)
	l.light_color = color
	l.light_energy = energy
	# nasser Boden spiegelt nahe Feuer und Lampen sonst als weisser Fleck
	l.light_specular = 0.2
	l.omni_range = range_m
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 12.0
	add_child(l)
	_lights.append(Vector2(at.x, at.y))
	return l

func _stall(p: Vector2, yaw: float, variant: int) -> void:
	var stripes := [[Color8(120, 30, 28), Color8(200, 190, 170)], [Color8(40, 60, 90), Color8(190, 180, 160)],
		[Color8(70, 80, 50), Color8(180, 170, 140)], [Color8(110, 80, 40), Color8(210, 200, 180)]]
	var stand := FigureBody.prop("marktstand")
	stand.position = WorldLayout.to_3d(p, 0.0)
	stand.rotation.y = -deg_to_rad(yaw)
	for mi: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("coat_color", stripes[variant % 4][0])
		mi.set_instance_shader_parameter("shirt_color", stripes[variant % 4][1])
		mi.visibility_range_end = 90.0
	add_child(stand)
	var goods := [[Color8(150, 30, 24), Color8(170, 120, 40), Color8(120, 140, 60)], [Color8(170, 175, 180), Color8(140, 145, 150), Color8(120, 110, 100)],
		[Color8(90, 120, 60), Color8(160, 150, 110), Color8(120, 90, 60)], [Color8(190, 140, 80), Color8(150, 100, 60), Color8(220, 200, 160)]]
	for b in 4:
		for g in 7:
			_part("sphere", "plain", p, yaw, 10.0 + sin(g * 2.1) * 14.0, -105.0 + b * 70.0 + cos(g * 1.7) * 14.0, 94.0 + (8.0 if g > 4 else 0.0),
				Vector3(22, 7, 5) if variant % 4 == 1 else Vector3(11, 11, 10), goods[variant % 4][b % 3])
	_part("box", "glow", p, yaw, 40, 0, 205, Vector3(12, 12, 16), Color(1.0, 0.62, 0.28))
	_lamps.append(_light(_at(p, yaw, 40, 0, 200), Color(1.0, 0.66, 0.36), 1.0, 6.5))
	_collide(p, yaw, Vector3(130, 290, 90))
	extras_stalls += 1

## Marktstaende um Marktkirche und Holzmarkt, Maronenroester, Zecher vor der Schenke.
func _build_market() -> void:
	var r := UERandom.new(seed_value + 3)
	var places := [{"lo": Vector2(-2600, -3600), "hi": Vector2(2800, 5600), "max": 15}, {"lo": Vector2(-6600, -8600), "hi": Vector2(-3800, -5500), "max": 4}]
	var calls: Array = _data.get("market_calls", [])
	var names: Array = _data.get("vendor_names", [])
	var v := 0
	for pl: Dictionary in places:
		var placed := 0
		var lo: Vector2 = pl.lo
		var hi: Vector2 = pl.hi
		var sz := hi - lo
		for attempt in 120:
			if placed >= int(pl.max):
				break
			# Am Rand des Platzes, Rueckseite zur Hauszeile
			var side := r.rand_range(0, 3)
			var inset := 520.0 if r.frand() < 0.55 else 1150.0
			var p: Vector2
			var yaw: float
			if side == 0:
				p = Vector2(lo.x + inset, lo.y + r.frand_range(0.15, 0.85) * sz.y)
				yaw = 0.0
			elif side == 1:
				p = Vector2(hi.x - inset, lo.y + r.frand_range(0.15, 0.85) * sz.y)
				yaw = 180.0
			elif side == 2:
				p = Vector2(lo.x + r.frand_range(0.15, 0.85) * sz.x, lo.y + inset)
				yaw = 90.0
			else:
				p = Vector2(lo.x + r.frand_range(0.15, 0.85) * sz.x, hi.y - inset)
				yaw = -90.0
			if layout.inside_solid(p, 260.0):
				continue
			var lamp_clash := false
			for lp in layout.lamps:
				if (lp.p as Vector2).distance_to(p) < 300.0:
					lamp_clash = true
					break
			if lamp_clash or _near_marker(p, 450.0) or _near_node(p, 230.0) or _near(_lights, p, 520.0):
				continue
			var variant := v % 4
			_stall(p, yaw, variant)
			# Haendler hinter dem Tisch, schaut auf den Platz
			var n := _spawn({"kind": "pedestrian", "name": names[variant], "special": "haendler", "note": "wut" if variant == 1 else "euphorie",
				"p": p + Vector2(-100, 0).rotated(deg_to_rad(yaw)), "state": "stand", "yaw": yaw}, _intent("vendor"))
			if n != null:
				n.leave_at = 22.0 * 60.0 + r.frand_range(0.0, 40.0)
				_add_vendor(n, calls[variant], r.frand_range(1.0, 6.0))
			placed += 1
			v += 1
	# Maronenroester am Markt
	for attempt in 60:
		var py := r.frand_range(-30.0, 50.0)
		var px := r.frand_range(-20.0, 22.0)
		var p := Vector2(px, py) * 100.0
		if layout.inside_solid(p, 300.0) or _near_node(p, 200.0) or _near(_lights, p, 500.0):
			continue
		_build_roaster(p)
		var n := _spawn({"kind": "pedestrian", "name": "Maronenmann Georg", "note": "euphorie", "p": p + Vector2(-90, 0), "state": "stand", "yaw": 0.0}, _intent("roaster"))
		if n != null:
			_add_vendor(n, _data.get("roaster_calls", []), 2.0)
		break
	# Zecher vor der Broyhan-Schenke
	var schenke := Vector2(-5900, -5720)
	for i in 2:
		var oy := r.frand_range(150.0, 400.0)
		var ox := r.frand_range(-250.0, 250.0)
		var p := schenke + Vector2(ox, oy)
		if layout.inside_solid(p, 60.0):
			continue
		var n := _spawn({"kind": "pedestrian", "name": "Fuhrmann Heinrich" if i == 0 else "Schustergeselle Carl", "note": "rausch",
			"p": p, "state": "stand", "yaw": r.frand_range(0.0, 360.0)}, _intent("drinker"))
		if n != null:
			_add_vendor(n, _data.get("drinker_calls", []), r.frand_range(2.0, 8.0))

func _build_roaster(p: Vector2) -> void:
	var iron := Color8(30, 28, 28)
	_batcher.add("cyl", "iron", Vector3(p.x, p.y, 45), Vector3(60, 60, 70), iron, [], 90.0)
	_batcher.add("cyl", "glow", Vector3(p.x, p.y, 82), Vector3(52, 52, 4), Color(1.0, 0.32, 0.08), [], 90.0)
	_batcher.add("cyl", "iron", Vector3(p.x, p.y, 90), Vector3(64, 64, 4), Color8(20, 20, 22), [], 90.0)
	_collide(p, 0.0, Vector3(60, 60, 90))
	_fire_lights.append(_light(Vector3(p.x, p.y, 120), Color(1.0, 0.45, 0.15), 1.6, 9.0))
	fires.append(p)

## Offene Schmiede am Rand des Holzmarkts mit Schmied.
func _build_forge() -> void:
	var r := UERandom.new(seed_value + 41)
	var lo := Vector2(-6600, -8600)
	var hi := Vector2(-3800, -5500)
	for attempt in 200:
		var along_x := r.frand() < 0.5
		var p: Vector2
		if along_x:
			var py := lo.y + 380.0 if r.frand() < 0.5 else hi.y - 380.0
			var px := r.frand_range(lo.x + 400.0, hi.x - 400.0)
			p = Vector2(px, py)
		else:
			var py := r.frand_range(lo.y + 400.0, hi.y - 400.0)
			var px := lo.x + 380.0 if r.frand() < 0.5 else hi.x - 380.0
			p = Vector2(px, py)
		if layout.inside_solid(p, 330.0) or _near_node(p, 250.0) or _near_marker(p, 500.0) or _near(_lights, p, 600.0):
			continue
		# Esse zur Platzmitte hin offen
		var to_mid := ((lo + hi) * 0.5 - p).normalized()
		var yaw := rad_to_deg(atan2(to_mid.y, to_mid.x))
		var brick := Color8(120, 60, 44)
		_part("box", "plain", p, yaw, -40, 0, 45, Vector3(120, 150, 90), brick)
		_part("box", "plain", p, yaw, -85, 0, 230, Vector3(40, 90, 280), brick)
		_part("box", "iron", p, yaw, -60, 0, 215, Vector3(80, 130, 6), Color8(30, 28, 28))
		_part("box", "glow", p, yaw, -30, 0, 92, Vector3(70, 80, 6), Color(1.0, 0.3, 0.06))
		_part("cyl", "plain", p, yaw, 80, 40, 30, Vector3(55, 55, 60), Color8(96, 78, 60))
		_part("box", "iron", p, yaw, 80, 40, 72, Vector3(28, 60, 24), Color8(36, 36, 38))
		_anvil = _at(p, yaw, 80, 40, 86)
		_part("cyl", "plain", p, yaw, 10, -110, 40, Vector3(70, 70, 80), Color8(80, 60, 40))
		_collide(p + Vector2(-40, 0).rotated(deg_to_rad(yaw)), yaw, Vector3(120, 150, 90))
		_fire_lights.append(_light(_at(p, yaw, 30, 0, 120), Color(1.0, 0.42, 0.14), 1.5, 11.0))
		var sp := _at(p, yaw, 130, 40, 0)
		_smith = _spawn({"kind": "pedestrian", "name": "Schmied Conrad Wehmeyer", "special": "schmied", "note": "wut",
			"p": Vector2(sp.x, sp.y), "state": "stand", "yaw": yaw}, _intent("smith"))
		return

## Droschkenstand am Markt: zwei wartende Wagen und ein Kutscher.
func _build_cab_stand() -> void:
	var r := UERandom.new(seed_value + 223)
	for attempt in 150:
		var py := r.frand_range(-32.0, 52.0)
		var px := r.frand_range(-22.0, 24.0)
		var p := Vector2(px, py) * 100.0
		var yaw := float(r.rand_range(0, 3)) * 90.0
		var fwd := Vector2(1, 0).rotated(deg_to_rad(yaw))
		var side := Vector2(-fwd.y, fwd.x)
		var free := true
		for k in range(-1, 2):
			for j in range(-1, 2):
				if layout.inside_solid(p + fwd * (k * 250.0) + side * (j * 180.0), 60.0):
					free = false
		if not free or _near_node(p, 350.0) or _near(_lights, p, 600.0) or _near_marker(p, 500.0):
			continue
		for c in 2:
			_new_carriage().park(p + side * (-95.0 if c == 0 else 95.0), yaw, c)
		# Geparkte zaehlen nicht zu den fahrenden Wagen
		carriages.clear()
		var n := _spawn({"kind": "pedestrian", "name": "Droschkenkutscher Friedrich", "special": "haendler", "note": "euphorie",
			"p": p + side * 230.0 + fwd * 120.0, "state": "stand", "yaw": yaw + 90.0}, _intent("cab"))
		if n != null:
			_add_vendor(n, _data.get("cab_calls", []), 4.0)
		return

func _new_carriage() -> Carriage:
	var c := Carriage.new()
	c.director = director
	c.shouts = _data.get("carriage_shouts", [])
	add_child(c)
	carriages.append(c)
	return c

func _fire_basket(p: Vector2, people: int) -> void:
	var iron := Color8(26, 24, 24)
	for i in 10:
		var a := i * 36.0
		_part("box", "iron", p, a, 30, 0, 82, Vector3(2.5, 2.5, 46), iron)
	_batcher.add("cyl", "iron", Vector3(p.x, p.y, 30), Vector3(12, 12, 60), iron, [], 90.0)
	_batcher.add("cyl", "iron", Vector3(p.x, p.y, 60), Vector3(52, 52, 3), iron, [], 90.0)
	_batcher.add("sphere", "glow", Vector3(p.x, p.y, 76), Vector3(44, 44, 20), Color(1.0, 0.3, 0.05), [], 90.0)
	_collide(p, 0.0, Vector3(60, 60, 90))
	var light := _light(Vector3(p.x, p.y, 120), Color(1.0, 0.48, 0.18), 1.8, 8.0)
	_fire_lights.append(light)
	fires.append(p)
	# Leute stehen ums Feuer und waermen sich die Haende
	var chats: Array = _data.get("chats", [])
	var r := UERandom.new(int(p.x * 0.37 + p.y * 0.11))
	var g := {"members": [], "center": p, "chat": r.rand_range(0, chats.size() - 1), "line": 0, "t": r.frand_range(1.0, 5.0)}
	g["disband"] = (24.5 + r.frand_range(0.0, 1.5)) * 60.0
	var base := r.frand_range(0.0, 360.0)
	for m in people:
		var a := deg_to_rad(base + m * 360.0 / people + r.frand_range(-15.0, 15.0))
		var sp := p + Vector2(cos(a), sin(a)) * 105.0
		var nm := random_name(r, _data)
		var note := "rausch" if r.frand() < 0.3 else ""
		var n := _spawn({"kind": "pedestrian", "name": nm, "special": "gruppe", "note": note, "p": sp, "state": "stand",
			"yaw": rad_to_deg(atan2(p.y - sp.y, p.x - sp.x))}, _intent("fire"))
		if n != null:
			g.members.append(n)
	if not g.members.is_empty():
		groups.append(g)

func _place_fire_baskets() -> void:
	var r := UERandom.new(seed_value + 211)
	var spots: Array[Vector2] = []
	if altstadt:
		for sq: Array in [[Vector2(-2400, -3400), Vector2(2600, 5400)], [Vector2(-6400, -8400), Vector2(-4000, -5700)]]:
			for attempt in 80:
				var py := r.frand_range(sq[0].y, sq[1].y)
				var px := r.frand_range(sq[0].x, sq[1].x)
				var p := Vector2(px, py)
				if layout.inside_solid(p, 300.0) or _near_node(p, 220.0) or _near(_lights, p, 700.0) or _near_marker(p, 400.0):
					continue
				spots.append(p)
				break
	var want := spots.size() + (3 if altstadt else 2)
	for attempt in 300:
		if spots.size() >= want or layout.nodes.is_empty():
			break
		var nd := layout.nodes[r.rand_range(0, layout.nodes.size() - 1)]
		if layout.room_at(nd) != null:
			continue
		var oy := r.frand_range(-400.0, 400.0)
		var ox := r.frand_range(-400.0, 400.0)
		var p := nd + Vector2(ox, oy)
		if layout.inside_solid(p, 330.0) or layout.dist_to_water(p) < 400.0:
			continue
		if _near_node(p, 200.0) or _near(spots, p, 5000.0) or _near(dressing.pumps, p, 600.0) or _near_marker(p, 400.0):
			continue
		spots.append(p)
	for i in spots.size():
		_fire_basket(spots[i], 2 + (2 if i % 3 == 0 else 1))

## Leierkastenmann am Markt und Bettler vor den Kirchentueren.
func _build_organ_and_beggars() -> void:
	var r := UERandom.new(seed_value + 57)
	for attempt in 80:
		if not altstadt:
			break
		var py := r.frand_range(-32.0, 52.0)
		var px := r.frand_range(-22.0, 24.0)
		var p := Vector2(px, py) * 100.0
		if layout.inside_solid(p, 250.0) or _near_node(p, 200.0) or _near(_lights, p, 450.0):
			continue
		var yaw := r.frand_range(0.0, 360.0)
		_part("box", "plain", p, yaw, 0, 0, 95, Vector3(45, 70, 55), Color8(90, 30, 26))
		_part("box", "iron", p, yaw, 23, 0, 100, Vector3(2, 60, 40), Color8(170, 130, 60))
		_part("cyl", "plain", p, yaw, 0, 0, 34, Vector3(6, 6, 68), Color8(50, 36, 26))
		_collide(p, yaw, Vector3(45, 70, 120))
		var sp := _at(p, yaw, -70, 0, 0)
		var n := _spawn({"kind": "pedestrian", "name": "Leierkastenmann Heinrich", "special": "haendler", "note": "trauer",
			"p": Vector2(sp.x, sp.y), "state": "stand", "yaw": yaw}, _intent("organ"))
		if n != null:
			_add_vendor(n, _data.get("organ_calls", []), 5.0)
		break
	var beggars := 0
	for b in layout.boxes:
		if beggars >= 3 or b.kind != C.KIRCHE or not b.has_door:
			continue
		var nn := face_normal(b.front_face)
		var p := door_point(b) + (Vector2(0, 220) if b.front_face <= 1 else Vector2(220, 0)) + nn * 90.0
		if layout.inside_solid(p, 40.0):
			continue
		var n := _spawn({"kind": "beggar", "name": "Bettlerin Lotte" if beggars % 2 == 0 else "Bettler Johann", "note": "trauer",
			"p": p, "state": "stand", "yaw": rad_to_deg(atan2(nn.y, nn.x))}, _intent("beggar"))
		if n != null:
			_add_vendor(n, _data.get("beggar_calls", []), r.frand_range(3.0, 9.0))
			beggars += 1

## Gaeste der Broyhan-Schenke prosten und erzaehlen.
func _setup_tavern() -> void:
	var lines: Array = _data.get("tavern_lines", [])
	var count := 0
	for n in director.npcs:
		if not is_instance_valid(n) or n.kind != BS.NPCKind.PEDESTRIAN or not n.special.is_empty():
			continue
		var room := layout.room_at(n.pos2d())
		if room == null or room.id != "room_schenke" or lines.is_empty():
			continue
		var own: Array = []
		for k in 4:
			own.append(lines[(count * 3 + k * 2) % lines.size()])
		_add_vendor(n, own, 2.0 + count * 2.5)
		count += 1

# ---------------------------------------------------------------- Bewohner

## Zufaelliger Name wie UE RandomName (48 % Frauen).
static func random_name(r: UERandom, data: Dictionary) -> String:
	var female := r.frand() < 0.48
	var first: Array = data.get("first_f" if female else "first_m", [])
	var last: Array = data.get("last", [])
	if first.is_empty() or last.is_empty():
		return ""
	var f: String = first[r.rand_range(0, first.size() - 1)]
	return "%s %s" % [f, last[r.rand_range(0, last.size() - 1)]]

func _spawn_groups() -> void:
	var r := UERandom.new(seed_value + 99)
	var chats: Array = _data.get("chats", [])
	var want := int(_t.get("groups_altstadt", 22)) if altstadt else int(_t.get("groups_other", 8))
	# Feuerkorb-Runden stehen schon in der Liste und zaehlen wie in UE mit
	for attempt in 400:
		if groups.size() >= want or layout.nodes.is_empty():
			break
		var nd := layout.nodes[r.rand_range(0, layout.nodes.size() - 1)]
		if layout.room_at(nd) != null:
			continue
		var oy := r.frand_range(-350.0, 350.0)
		var ox := r.frand_range(-350.0, 350.0)
		var c := nd + Vector2(ox, oy)
		if layout.inside_solid(c, 140.0) or layout.dist_to_water(c) < 400.0:
			continue
		var clash := false
		for g in groups:
			if (g.center as Vector2).distance_to(c) < 1800.0:
				clash = true
				break
		if clash or _near_marker(c, 300.0):
			continue
		var g := {"members": [], "center": c, "chat": r.rand_range(0, chats.size() - 1), "line": 0, "t": r.frand_range(0.0, 4.0)}
		g["disband"] = (22.0 + r.frand_range(0.0, 2.5)) * 60.0
		var num := 3 if r.frand() < 0.35 else 2
		var base := r.frand_range(0.0, 360.0)
		for m in num:
			var a := deg_to_rad(base + m * 360.0 / num)
			var p := c + Vector2(cos(a), sin(a)) * 75.0
			var nm := random_name(r, _data)
			var note := "" if r.frand() < 0.5 else "euphorie"
			var n := _spawn({"kind": "pedestrian", "name": nm, "special": "gruppe", "note": note, "p": p, "state": "stand",
				"yaw": rad_to_deg(atan2(c.y - p.y, c.x - p.x))}, _intent("group"))
			if n != null:
				g.members.append(n)
		if not g.members.is_empty():
			groups.append(g)

## Dohlen auf den Plaetzen, Katzen und Hofhunde.
func _spawn_animals() -> void:
	if layout.nodes.is_empty():
		return
	var r := UERandom.new(seed_value + 7)
	if altstadt:
		for sq: Vector2 in [Vector2(1000, 4000), Vector2(-2000, -3000), Vector2(-5200, -7000)]:
			for k in 5:
				var oy := r.frand_range(-500.0, 500.0)
				var ox := r.frand_range(-500.0, 500.0)
				var p := sq + Vector2(ox, oy)
				if layout.inside_solid(p, 40.0):
					continue
				director.spawn_npc({"kind": "animal", "animal": "taube", "name": "Dohle", "pool": 4.0, "p": p, "home": p})
	var cats := 6 if altstadt else 3
	var dogs := 4 if altstadt else 2
	for i in cats + dogs:
		var dog := i >= cats
		for attempt in 20:
			var base := layout.nodes[r.rand_range(0, layout.nodes.size() - 1)]
			var oy := r.frand_range(-250.0, 250.0)
			var ox := r.frand_range(-250.0, 250.0)
			var p := base + Vector2(ox, oy)
			if layout.inside_solid(p, 40.0) or layout.room_at(p) != null:
				continue
			director.spawn_npc({"kind": "animal", "animal": "hund" if dog else "katze", "name": "Hofhund" if dog else "Katze",
				"pool": 9.0 if dog else 5.0, "p": p, "home": p})
			break

# ---------------------------------------------------------------- Menge

## Gewuenschte Groesse der Menge nach Uhrzeit (Spielminuten), Schleier und Regen.
static func wanted_crowd(minute: float, schleier: float, rain: bool, is_altstadt: bool, tuning: Dictionary) -> int:
	var hour := minute / 60.0
	var n := 0.0
	for step: Array in tuning.get("crowd_by_hour", []):
		n = float(step[1])
		if hour < float(step[0]):
			break
	n *= lerpf(1.0, float(tuning.get("crowd_schleier_factor", 0.45)), clampf(schleier / float(tuning.get("crowd_schleier_full", 90.0)), 0.0, 1.0))
	if rain:
		n *= float(tuning.get("crowd_rain_factor", 0.75))
	return roundi(n * float(tuning.get("crowd_altstadt" if is_altstadt else "crowd_other", 1.0)))

## Zufaelliger Wegknoten im Ring um die Spielfigur, der nicht im Blick liegt. -1 = keiner.
func _hidden_node(min_d: float, max_d: float) -> int:
	if director.player == null:
		return -1
	var pp := director.player.pos2d()
	var ring: Array[int] = []
	for i in layout.nodes.size():
		var d := layout.nodes[i].distance_to(pp)
		if d >= min_d and d <= max_d:
			ring.append(i)
	for k in range(ring.size() - 1, 0, -1):
		var j := _rng.randi_range(0, k)
		var tmp := ring[k]
		ring[k] = ring[j]
		ring[j] = tmp
	var checked := 0
	for i in ring:
		var c := layout.nodes[i]
		if layout.room_at(c) != null:
			continue
		checked += 1
		if checked > 40:
			break
		if c.distance_to(pp) < max_d * 0.8 and layout.los(pp, c):
			continue
		return i
	return -1

func _spawn_walker(p: Vector2) -> NPC:
	var names := UERandom.new(int(_rng.randi()))
	var notes := ["", "", "angst", "euphorie", "trauer", "wut", "rausch"]
	var n := director.spawn_npc({"kind": "pedestrian", "name": random_name(names, _data), "note": notes[_rng.randi_range(0, notes.size() - 1)],
		"random_node": true, "state": "walk"})
	if n != null:
		n.global_position = WorldLayout.to_3d(p, 20.0)
		n.target_node = -1
		if n.body is FigureBody:
			(n.body as FigureBody).set_held(FigureBody.walker_item(director.rain_tonight(), director.game_minute, _rng.randf(), _rng.randf()))
	return n

func _tick_crowd(dt: float) -> void:
	_crowd_t -= dt
	if _crowd_t > 0.0:
		return
	_crowd_t = float(_t.get("crowd_tick_s", 0.7))
	var pp := director.player.pos2d()
	# Spieler im Innenraum: die Strassen leben ohne Zuschauer weiter
	if layout.room_at(pp) != null:
		return
	var despawn := float(_t.get("crowd_despawn_cm", 7000.0))
	for i in range(crowd.size() - 1, -1, -1):
		if not is_instance_valid(crowd[i]) or crowd[i].director == null:
			crowd.remove_at(i)
			continue
		var n := crowd[i]
		if not n.is_alive() or n.is_down() or n.attacked_by_player:
			crowd.remove_at(i)
			continue
		var calm := n.state == BS.NPCState.WALK or n.state == BS.NPCState.IDLE
		if calm and n.pos2d().distance_to(pp) > despawn and not layout.los(n.pos2d(), pp):
			_greeted.erase(n.get_instance_id())
			director.remove_npc(n)
			crowd.remove_at(i)
	var game := director.game
	var want := wanted_crowd(director.game_minute, game.current_schleier(), director.rain_tonight(), altstadt, _t)
	if crowd.size() < want:
		# Anfangs schneller auffuellen, dann tropfenweise
		var batch := 3 if crowd.size() < want / 2 else 1
		if batch == 1 and not doors.is_empty() and _rng.randf() < 0.35:
			# Eine Haustuer geht auf, jemand tritt heraus (in Sichtweite)
			for attempt in 25:
				var dr: Dictionary = doors[_rng.randi_range(0, doors.size() - 1)]
				var dd: float = (dr.p as Vector2).distance_to(pp)
				if dd < 700.0 or dd > 2600.0 or not layout.los(pp, dr.p):
					continue
				var n := _spawn_walker(dr.p)
				if n != null:
					n.face_2d(dr.n)
					crowd.append(n)
				break
		else:
			for b in batch:
				var node := _hidden_node(1500.0, 5000.0)
				if node >= 0:
					var n := _spawn_walker(layout.nodes[node])
					if n != null:
						crowd.append(n)
	elif crowd.size() > want + 2:
		# Zu viele: einer geht heim (verschwindet, sobald niemand hinsieht)
		for n in crowd:
			if is_instance_valid(n) and (n.leave_at < 0.0 or n.leave_at > director.game_minute):
				n.leave_at = director.game_minute
				break

# ---------------------------------------------------------------- Stimmen

func _pick_line(list: Array) -> String:
	return "" if list.is_empty() else String(list[_rng.randi_range(0, list.size() - 1)])

func _alive(v: Variant) -> bool:
	return is_instance_valid(v) and (v as NPC).director != null

func _tick_talk(dt: float) -> void:
	var player := director.player
	var pp := player.pos2d()
	var minute := director.game_minute
	var chats: Array = _data.get("chats", [])
	# Gespraechsgruppen: mithoeren, wer nah genug ist
	for g in groups:
		var members: Array = (g.members as Array).filter(_alive)
		g.members = members
		if members.is_empty():
			continue
		if minute > float(g.disband):
			# Gute Nacht: die Runde loest sich auf, jeder geht seiner Wege
			for n: NPC in members:
				if n.state == BS.NPCState.STAND:
					n.state = BS.NPCState.WALK
					n.target_node = -1
					n.leave_at = minute + 20.0
			g.members = []
			continue
		g.t = float(g.t) - dt
		if float(g.t) > 0.0 or chats.is_empty():
			continue
		var d: float = (g.center as Vector2).distance_to(pp)
		if d > 1100.0 or not layout.los(g.center, pp):
			g.t = 1.0
			continue
		var lines: Array = chats[int(g.chat) % chats.size()]
		var speaker: NPC = members[int(g.line) % members.size()]
		if members.any(func(n: NPC) -> bool: return n.state != BS.NPCState.STAND):
			g.t = 2.0
			continue
		# Kommt die Spielfigur ganz nah, verstummt die Runde kurz und mustert sie
		if d < 220.0 and int(g.line) > 0 and int(g.line) < lines.size():
			director.say(speaker, "...", 1.5)
			g.t = 3.0
			continue
		if int(g.line) < lines.size():
			director.say(speaker, lines[int(g.line)], 4.2)
			g.line = int(g.line) + 1
			g.t = 4.4
		else:
			g.line = 0
			g.chat = (int(g.chat) + 7) % chats.size()
			g.t = _rng.randf_range(8.0, 14.0)
	_tick_vendors(dt, pp, minute)
	_tick_drunks(dt, pp)
	_tick_greetings(dt, pp, minute)
	# Nachtwaechter mahnen, wer mit blanker Waffe durch die Stadt geht
	_warn_t -= dt
	if _warn_t <= 0.0:
		_warn_t = 1.0
		var w := player.cur_weapon()
		if w.visual > 0 and w.visual != 4:
			for n in director.npcs:
				if not is_instance_valid(n) or n.kind != BS.NPCKind.WATCHMAN or not n.is_alive() or n.is_down() or n.state == BS.NPCState.ALERT:
					continue
				if n.pos2d().distance_to(pp) > 700.0 or not layout.los(n.pos2d(), pp):
					continue
				director.say(n, String(_data.get("warn_blade", "%s")) % w.name, 3.5, Color(0.95, 0.8, 0.6))
				_warn_t = 45.0
				break

func _tick_vendors(dt: float, pp: Vector2, minute: float) -> void:
	for v in vendors:
		if not _alive(v.who):
			continue
		var n: NPC = v.who
		if not n.is_alive() or n.is_down() or (n.state != BS.NPCState.STAND and not n.sit) or (v.calls as Array).is_empty():
			continue
		if n.leave_at > 0.0 and minute > n.leave_at:
			director.say(n, String(_data.get("closing", "")), 2.5)
			n.state = BS.NPCState.WALK
			n.target_node = -1
			continue
		v.t = float(v.t) - dt
		if float(v.t) > 0.0:
			continue
		v.t = _rng.randf_range(6.0, 11.0)
		if n.pos2d().distance_to(pp) > 1600.0 or not layout.los(n.pos2d(), pp):
			continue
		director.say(n, _pick_line(v.calls), 3.8, Color(1.0, 0.85, 0.55))

func _tick_drunks(dt: float, pp: Vector2) -> void:
	_drunk_t -= dt
	if _drunk_t > 0.0:
		return
	_drunk_t = _rng.randf_range(5.0, 9.0)
	for n in director.npcs:
		if not is_instance_valid(n) or n.kind != BS.NPCKind.PEDESTRIAN or n.note != BS.Note.RAUSCH or n.state != BS.NPCState.WALK or not n.is_alive():
			continue
		if n.pos2d().distance_to(pp) > 1300.0 or not layout.los(n.pos2d(), pp):
			continue
		director.say(n, _pick_line(_data.get("slur", [])), 3.0, Color(0.9, 0.85, 0.7))
		break

func _tick_greetings(dt: float, pp: Vector2, minute: float) -> void:
	_greet_t -= dt
	if _greet_t > 0.0:
		return
	_greet_t = 0.35
	var game := director.game
	var scary := game.humanity_int() <= 3 or game.hunger_stage() >= 3
	var visual := director.player.cur_weapon().visual
	var armed := visual > 0 and visual != 4
	for n in director.npcs:
		if not is_instance_valid(n) or n.kind != BS.NPCKind.PEDESTRIAN or n.state != BS.NPCState.WALK or not n.is_alive():
			continue
		if _greeted.has(n.get_instance_id()) or n.pos2d().distance_to(pp) > 280.0:
			continue
		_greeted[n.get_instance_id()] = true
		if _rng.randf() > (0.8 if scary or armed else 0.45):
			continue
		var key := "greet"
		if armed:
			key = "greet_armed"
		elif scary:
			key = "greet_scared"
		elif minute > 23.0 * 60.0 and _rng.randf() < 0.6:
			key = "greet_late"
		director.say(n, _pick_line(_data.get(key, [])), 2.6)
		break

## Stundenruf des naechsten Nachtwaechters.
func _tick_watch_call() -> void:
	var hour := floori(director.game_minute / 60.0)
	if _last_hour < 0:
		_last_hour = hour
	if hour == _last_hour:
		return
	_last_hour = hour
	var best: NPC = null
	var best_d := 4500.0
	for n in director.npcs:
		if not is_instance_valid(n) or n.kind != BS.NPCKind.WATCHMAN or not n.is_alive() or n.is_down() or n.state == BS.NPCState.ALERT:
			continue
		var d := n.pos2d().distance_to(director.player.pos2d())
		if d < best_d:
			best_d = d
			best = n
	var hours: Array = _data.get("hours", [])
	if best != null and hours.size() == 12:
		director.say(best, String(_data.get("watch_call", "%s")) % hours[hour % 12], 7.0, Color(0.95, 0.85, 0.6))

# ---------------------------------------------------------------- Strauchdiebe

## Nur fuer den Selbsttest: den naechsten Ueberfall sofort pruefen.
func test_mugging() -> void:
	_mug_t = 0.0
	muggings = 0
	_force_mug = true

func _tick_muggers(dt: float) -> void:
	if muggings >= int(_t.get("mugging_max", 3)):
		return
	_mug_t -= dt
	if _mug_t > 0.0:
		return
	_mug_t = _rng.randf_range(70.0, 140.0)
	# Nach elf, im Dunkeln, ohne Wache in der Naehe
	if director.game_minute < 23.0 * 60.0 or director.game_minute > 28.5 * 60.0:
		return
	var player := director.player
	var pp := player.pos2d()
	if layout.room_at(pp) != null:
		return
	var force := _force_mug
	_force_mug = false
	if not force:
		if director.light_at_2d(pp) > 0.35 or _rng.randf() > 0.45:
			return
		for n in director.npcs:
			if not is_instance_valid(n) or not n.is_alive() or n.is_down():
				continue
			var d := n.pos2d().distance_to(pp)
			if (n.kind == BS.NPCKind.WATCHMAN or n.kind == BS.NPCKind.LICHTWACHE) and d < 1800.0:
				return
			if n.is_hostile_kind() and n.state == BS.NPCState.ALERT and d < 3000.0:
				return
	var node := _hidden_node(1100.0, 2200.0)
	if node < 0:
		node = _hidden_node(900.0, 3500.0)
	if node < 0:
		return
	var names: Array = _data.get("mugger_names", ["", ""])
	for i in 2:
		var n := director.spawn_npc({"kind": "bound", "name": names[i], "special": "strauchdieb", "note": "wut",
			"p": layout.nodes[node] + Vector2(i * 90.0, i * 60.0), "state": "walk"})
		if n == null:
			continue
		n.max_health = float(_t.get("mugger_health", 70.0))
		n.health = n.max_health
		n.drop_weapon = "dolch" if i == 0 else "totschlaeger"
		n.alert(player.global_position)
		if i == 0:
			director.say(n, _pick_line(_data.get("mugger_lines", [])), 3.0, Color(1.0, 0.6, 0.5))
	muggings += 1

# ---------------------------------------------------------------- Takt

## Figuren weit weg rechnen seltener (Wachen sehen hoechstens 26 m, Kampf nur in der Naehe).
func _tick_lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t > 0.0:
		return
	_lod_t = 0.5
	var pp := director.player.pos2d()
	for n in director.npcs:
		if not is_instance_valid(n) or (n.kind != BS.NPCKind.PEDESTRIAN and n.kind != BS.NPCKind.RAT):
			continue
		if not n.special.is_empty() and n.special != "gruppe" and n.special != "haendler":
			continue
		var busy := n.state == BS.NPCState.ALERT or n.state == BS.NPCState.SEARCH or n.state == BS.NPCState.KISS \
			or n.state == BS.NPCState.CARRIED or n.is_winding_up()
		n.lod_interval = 0.25 if not busy and n.pos2d().distance_squared_to(pp) > 4000.0 * 4000.0 else 0.0

func _tick_carriages(dt: float) -> void:
	_carriage_t -= dt
	if _carriage_t > 0.0 or layout.adj.is_empty():
		return
	_carriage_t = 2.0
	var pp := director.player.pos2d()
	if layout.room_at(pp) != null:
		return
	for i in range(carriages.size() - 1, -1, -1):
		var c := carriages[i]
		if c.pos2d().distance_to(pp) > 9000.0 and not layout.los(c.pos2d(), pp):
			c.queue_free()
			carriages.remove_at(i)
	var hour := director.game_minute / 60.0
	var want := int(_t.get("carriages_altstadt" if altstadt else "carriages_other", 3))
	if hour > 24.0 and hour < 28.5:
		want -= 2
	if carriages.size() < want:
		var node := _hidden_node(3000.0, 6500.0)
		if node >= 0 and node < layout.adj.size() and not layout.adj[node].is_empty():
			_new_carriage().drive(layout.nodes[node], node, _rng.randi_range(0, 2))

## Herdrauch aus jedem dritten Schornstein der Umgebung, Glut ueber den Feuern, Funken am Amboss.
func _ambient(dt: float) -> void:
	var fx := director.particles
	if fx == null or director.player == null or director.phase != BS.Phase.PLAY:
		return
	var pp := director.player.pos2d()
	_smoke_list_t -= dt
	if _smoke_list_t <= 0.0:
		_smoke_list_t = 2.0
		_smoke_tops.clear()
		for i in director.chimneys.size():
			var c := director.chimneys[i]
			if BuildingBuilder.hash01(i * 13 + 5) <= 0.35 and Vector2(c.x, c.y).distance_to(pp) < 4500.0:
				_smoke_tops.append(c)
				if _smoke_tops.size() >= 14:
					break
	_smoke_t -= dt
	if _smoke_t <= 0.0 and not _smoke_tops.is_empty():
		_smoke_t = 0.7 / _smoke_tops.size()
		var top: Vector3 = _smoke_tops[randi() % _smoke_tops.size()]
		var v := Vector3(randf_range(0.35, 0.7), randf_range(0.35, 0.6), randf_range(-0.15, 0.15))
		fx.spawn(Particles.Type.SMOKE, WorldLayout.to_3d(Vector2(top.x, top.y), top.z), v, randf_range(5.0, 8.0), 0.55)
	_ember_t -= dt
	if _ember_t <= 0.0:
		_ember_t = 0.12
		for f: Vector2 in fires:
			if f.distance_to(pp) < 3500.0:
				var at := WorldLayout.to_3d(f + Vector2(randf_range(-20, 20), randf_range(-20, 20)), 90.0)
				fx.spawn(Particles.Type.EMBER, at, Vector3(randf_range(-0.1, 0.1), randf_range(0.6, 1.4), randf_range(-0.1, 0.1)), 1.2, 0.025)
	_anvil_t -= dt
	if _anvil_t <= 0.0:
		_anvil_t = randf_range(0.55, 0.9)
		if is_instance_valid(_smith) and _smith.is_alive() and _smith.state == BS.NPCState.STAND \
				and Vector2(_anvil.x, _anvil.y).distance_to(pp) < 2500.0 and randf() < 0.85:
			fx.burst(Particles.Type.SPARK, WorldLayout.to_3d(Vector2(_anvil.x, _anvil.y), _anvil.z), 6, 2.2, 1.6, 0.35, 0.025)

func _physics_process(dt: float) -> void:
	if director == null or layout == null:
		return
	_ambient(dt)
	_flicker_t -= dt
	if _flicker_t <= 0.0:
		_flicker_t = 1.0 / 15.0
		var tm := Time.get_ticks_msec() * 0.001
		for i in _fire_lights.size():
			_fire_lights[i].light_energy = 1.7 * (0.82 + 0.12 * sin(tm * 11.0 + i * 3.1) * sin(tm * 6.3 + i * 1.7) + 0.06 * sin(tm * 23.0 + i))
	# Marktlaternen erloeschen, wenn die Haendler eingepackt haben
	var open := director.game_minute < 23.0 * 60.0
	if open != _lights_on:
		_lights_on = open
		for l in _lamps:
			l.visible = open
	if director.player == null or director.phase != BS.Phase.PLAY:
		return
	_tick_crowd(dt)
	_tick_talk(dt)
	_tick_carriages(dt)
	_tick_watch_call()
	_tick_muggers(dt)
	_tick_lod(dt)
