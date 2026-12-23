class_name WorldLayout
extends RefCounted
## Logisches Weltmodell (2D-Grundriss). Einheiten wie in der UE-Fassung: Zentimeter, x = Norden, y = Osten.
## Erst beim Bauen wird mit to_3d() nach Godot umgerechnet (Meter, +X = Osten, -Z = Norden).

enum Ground { GRASS, COBBLE, FLAGS, DIRT, PLAZA, BRIDGE, WATER, STONE, GRAVEL }

enum Kind {
	FACHWERK, STEINHAUS, PALAIS, KIRCHE, RATHAUS, SCHLOSS, BALLHOF, TURM, KAPELLE, HALLER, SCHENKE, MUEHLE,
	GASOMETER, HECKE, TORHAUS, SCHUPPEN, SAEULE, CART, BARREL, BENCH, FENCE, RAILING, WALL, PILLAR, GRAVE,
	WATER_BLOCK, CRATE, SCAFFOLD, CRANE, INTERIOR,
}

## Ein Gebaeude oder Hindernis.
class Box:
	extends RefCounted
	var id := ""
	var r := Rect2()
	var height := 300.0
	var kind := Kind.FACHWERK
	var has_door := false
	## Tuerposition entlang der Vorderseite (cm).
	var door_along := 0.0
	## Vorderseite: 0 = -X (Sueden), 1 = +X, 2 = -Y, 3 = +Y
	var front_face := 0
	var color := Color(0.5, 0.5, 0.5)
	var roof_color := Color(0.3, 0.17, 0.13)
	var blocks_sight := true
	var solid := true
	var floors := 0
	var seed_value := 0
	## Turmhoehe (Kirche), 1 = Grabkreuz.
	var extra := 0.0
	var gable_front := true
	var sign_text := ""
	## Bit je Fassade (0..3): frei sichtbar?
	var exposed := 0xF

## Begehbarer Innenraum (UE FBSRoomDef). Raeume liegen als "Taschen" abseits der Stadt;
## man betritt sie ueber einen Durchgang (Portal) und wird hineinversetzt.
class Room:
	extends RefCounted
	var id := ""
	var name := ""
	## Stil (UE EBSRoomStyle), z. B. "gruft", "keller", "schankstube".
	var style := ""
	## Bodenflaeche (Innenmass, cm).
	var r := Rect2()
	var height := 380.0
	var vault := false
	var windows := false
	## Unterschlupf-Kennung (CampaignData.Shelter.id), wenn man hier den Tag verschlaeft.
	var shelter := ""
	var wake := Vector2.ZERO
	var wake_yaw := 0.0
	## Zwischenwaende (cm).
	var inner: Array[Rect2] = []
	## Moebel: {"kind", "p", "yaw", "size": Vector3, "var"} - gebaut in Phase 4.
	var furn: Array[Dictionary] = []
	## Lichter: Vector4(x, y, z ueber Boden, Lumen).
	var lights: Array[Vector4] = []
	## Tuerrahmen: {"p", "yaw"}.
	var doors: Array[Dictionary] = []

var display_name := ""
var bounds := Rect2()
var facade_tint := Color(0.6, 0.6, 0.62)
var ground: Array[Dictionary] = []
var boxes: Array[Box] = []
var trees: Array[Dictionary] = []
var lamps: Array[Dictionary] = []
var valves: Array[Dictionary] = []
var leaf_piles: Array[Dictionary] = []
var gardens: Array[Rect2] = []
var garden_gates: Array[int] = []
var lore: Array[Dictionary] = []
var labels: Array[Dictionary] = []
var markers: Array[Dictionary] = []
var cameras: Array[Dictionary] = []
var fires: Array[Vector2] = []
var light_zones: Array[Dictionary] = []
var spawns: Array[Dictionary] = []
var gutters: Array[Rect2] = []
var nodes := PackedVector2Array()
var adj: Array[PackedInt32Array] = []
var routes: Array[PackedVector2Array] = []
var rooms: Array[Room] = []
## Durchgaenge (UE FBSPortalDef): {"id", "to": Vector2, "to_yaw", "need", "locked_text", "minutes", "room"}.
## need: "" immer; "open" offene Tuer/Einladung; "flag:x"; "shelter:id"; mehrere mit "|" (oder).
var portals: Array[Dictionary] = []
var player_start := Vector2.ZERO
var player_start_yaw := 0.0

## Spielmeter (Nord, Ost) in Grundriss-Zentimeter.
static func m(north: float, east: float) -> Vector2:
	return Vector2(north * 100.0, east * 100.0)

## Rechteck aus zwei Ecken in Spielmetern.
static func mr(n0: float, e0: float, n1: float, e1: float) -> Rect2:
	return rc(m(minf(n0, n1), minf(e0, e1)), m(maxf(n0, n1), maxf(e0, e1)))

## Rechteck aus Minimum und Maximum (cm).
static func rc(lo: Vector2, hi: Vector2) -> Rect2:
	return Rect2(lo, hi - lo)

## Punkt im Rechteck, Raender eingeschlossen.
static func contains(r: Rect2, p: Vector2) -> bool:
	return p.x >= r.position.x and p.x <= r.end.x and p.y >= r.position.y and p.y <= r.end.y

## Grundriss-Punkt (cm) als Godot-Weltposition (m).
static func to_3d(p: Vector2, height_cm: float = 0.0) -> Vector3:
	return Vector3(p.y * 0.01, height_cm * 0.01, -p.x * 0.01)

## Schneidet die Strecke a-b das um pad vergroesserte Rechteck? (Liang-Barsky)
static func segment_hits_rect(a: Vector2, b: Vector2, r: Rect2, pad: float) -> bool:
	var t := Vector2(0.0, 1.0)
	var d := b - a
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - (r.position.x - pad), (r.end.x + pad) - a.x, a.y - (r.position.y - pad), (r.end.y + pad) - a.y]
	for i in 4:
		if absf(p[i]) < 1e-9:
			if q[i] < 0.0:
				return false
			continue
		var s: float = q[i] / p[i]
		if p[i] < 0.0:
			if s > t.y:
				return false
			t.x = maxf(t.x, s)
		else:
			if s < t.x:
				return false
			t.y = minf(t.y, s)
	return true

## Freie Sichtlinie zwischen a und b.
func los(a: Vector2, b: Vector2, pad: float = 0.0, all_solids: bool = false) -> bool:
	# Umriss der Strecke: Kaesten ausserhalb werden ohne genaue Pruefung uebergangen
	var lo := a.min(b) - Vector2(pad, pad)
	var hi := a.max(b) + Vector2(pad, pad)
	for bx in boxes:
		if not (bx.solid if all_solids else bx.blocks_sight):
			continue
		var r := bx.r
		if r.position.x > hi.x or r.position.y > hi.y or r.position.x + r.size.x < lo.x or r.position.y + r.size.y < lo.y:
			continue
		if segment_hits_rect(a, b, r, pad):
			return false
	return true

## Liegt der Punkt in einem soliden Kasten?
func inside_solid(p: Vector2, pad: float = 0.0) -> bool:
	for bx in boxes:
		if bx.solid and contains(bx.r.grow(pad), p):
			return true
	return false

## Abstand zum naechsten Wasser (cm).
func dist_to_water(p: Vector2) -> float:
	var best := 1e18
	for bx in boxes:
		if bx.kind == Kind.WATER_BLOCK:
			best = minf(best, p.distance_to(p.clamp(bx.r.position, bx.r.end)))
	return best

## Gebaeude zur Kennung oder null.
func find_box(id: String) -> Box:
	for bx in boxes:
		if bx.id == id:
			return bx
	return null

## Marker zur Kennung oder leeres Dictionary.
func find_marker(id: String) -> Dictionary:
	for mk in markers:
		if mk.id == id:
			return mk
	return {}

## Raum an einem Punkt (30 cm Rand) oder null = draussen.
func room_at(p: Vector2) -> Room:
	for rm in rooms:
		if contains(rm.r.grow(30.0), p):
			return rm
	return null

## Raum zur Kennung oder null.
func find_room(id: String) -> Room:
	for rm in rooms:
		if rm.id == id:
			return rm
	return null

## Durchgang zur Kennung oder leeres Dictionary.
func find_portal(id: String) -> Dictionary:
	for pt in portals:
		if pt.id == id:
			return pt
	return {}

## Naechster Wegknoten, bevorzugt mit freier Linie.
func nearest_node(p: Vector2) -> int:
	# Nach Entfernung sortiert: die erste freie Linie gewinnt, meist nach ein bis drei Pruefungen
	var near: Array[Vector2] = []
	for i in nodes.size():
		var d := p.distance_to(nodes[i])
		if d < 6000.0:
			near.append(Vector2(d, i))
	near.sort()
	for c in near:
		if los(p, nodes[int(c.y)], 25.0, true):
			return int(c.y)
	var best := 0
	for i in nodes.size():
		if p.distance_to(nodes[i]) < p.distance_to(nodes[best]):
			best = i
	return best

## Verbindet Wegknoten mit freier Linie bis max_dist.
func build_graph(max_dist: float, pad: float) -> void:
	adj.clear()
	for i in nodes.size():
		adj.append(PackedInt32Array())
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			if nodes[i].distance_to(nodes[j]) <= max_dist and los(nodes[i], nodes[j], pad, true):
				adj[i].append(j)
				adj[j].append(i)

## Untergrund fuer Schrittgeraeusche: "stein", "erde" oder "holz".
func step_surface(p: Vector2) -> String:
	var rm := room_at(p)
	if rm != null:
		return "stein" if rm.style in ["gruft", "keller", "archiv", "gewoelbe", "kirche"] else "holz"
	for i in range(ground.size() - 1, -1, -1):
		if not contains(ground[i].r, p):
			continue
		var t: int = ground[i].type
		if t == Ground.GRASS or t == Ground.DIRT or t == Ground.GRAVEL:
			return "erde"
		return "holz" if t == Ground.BRIDGE else "stein"
	return "stein"
