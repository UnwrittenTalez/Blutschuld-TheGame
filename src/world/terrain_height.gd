class_name TerrainHeight
extends RefCounted
## Hoehenfeld um die Stadt (Portierung von BSTerrain): Leinetal, Lindener/Benther Berg, Deister. Einheiten cm.

const TERRAIN_MARGIN := 2000.0
const OUTER_RADIUS := 600000.0
## Ebener Rand um die Innenraeume bzw. Uebergang ins Huegelland (cm).
const POCKET_FLAT := 3000.0
const POCKET_BLEND := 9000.0

var inner: Rect2
var center: Vector2
var seed_value := 1843 + 2 * 7
var river: Array[Dictionary] = []
## Flaeche der Innenraum-Taschen: dort bleibt das Gelaende eben, sonst waechst es durch die Boeden.
var pocket := Rect2()

func _init(layout: WorldLayout) -> void:
	inner = layout.bounds.grow(TERRAIN_MARGIN)
	center = inner.get_center()
	for rm in layout.rooms:
		pocket = rm.r if pocket.size == Vector2.ZERO else pocket.merge(rm.r)
	for gr in layout.ground:
		if gr.type != WorldLayout.Ground.WATER:
			continue
		var r: Rect2 = gr.r
		var along_x := r.size.x >= r.size.y
		var long_side := r.size.x if along_x else r.size.y
		var short_side := r.size.y if along_x else r.size.x
		if long_side < short_side * 1.5 or short_side < 2000.0:
			continue
		var dir := Vector2(1, 0) if along_x else Vector2(0, 1)
		for s: int in [-1, 1]:
			var end: Vector2 = r.get_center() + dir * (s * long_side * 0.5)
			var to_edge := minf(absf(end.x - layout.bounds.position.x), absf(end.x - layout.bounds.end.x)) if along_x \
				else minf(absf(end.y - layout.bounds.position.y), absf(end.y - layout.bounds.end.y))
			if to_edge > 4000.0:
				continue
			var side := Vector2(-dir.y, dir.x)
			var mid: Vector2 = end + dir * (s * 250000.0) + side * ((BuildingBuilder.hash01(seed_value + s) - 0.5) * 120000.0)
			river.append({"a": end, "b": mid, "half": short_side * 0.5, "city": true})
			river.append({"a": mid, "b": mid + dir * (s * OUTER_RADIUS * 1.2) + side * ((BuildingBuilder.hash01(seed_value + s * 3) - 0.5) * 200000.0),
				"half": short_side * 0.575, "city": false})

static func _smooth(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _lattice(x: int, y: int, s: int) -> float:
	return BuildingBuilder.hash01((x * 73856093) ^ (y * 19349663) ^ (s * 83492791))

static func _noise(x: float, y: float, s: int) -> float:
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - x0
	var fy := y - y0
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(_lattice(x0, y0, s), _lattice(x0 + 1, y0, s), ux), lerpf(_lattice(x0, y0 + 1, s), _lattice(x0 + 1, y0 + 1, s), ux), uy)

## Mehrere Oktaven Wertrauschen 0..1; feature = Wellenlaenge in cm.
static func fbm(p: Vector2, feature: float, s: int, octaves: int = 5) -> float:
	var sum := 0.0
	var amp := 1.0
	var norm := 0.0
	var f := 1.0 / feature
	for o in octaves:
		sum += _noise(p.x * f, p.y * f, s + o * 31) * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	return sum / norm

func _dist_outside(p: Vector2) -> float:
	var dx := maxf(maxf(inner.position.x - p.x, 0.0), p.x - inner.end.x)
	var dy := maxf(maxf(inner.position.y - p.y, 0.0), p.y - inner.end.y)
	return sqrt(dx * dx + dy * dy)

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

static func _hill(p: Vector2, c: Vector2, radius: float, height: float) -> float:
	var d := p.distance_to(c) / radius
	return 0.0 if d >= 1.0 else height * (1.0 - _smooth(0.0, 1.0, d))

## Abstand zum Leine-Ufer ausserhalb der Stadt (cm).
func river_dist(p: Vector2) -> float:
	var best := 1e12
	for s in river:
		best = minf(best, _seg_dist(p, s.a, s.b) - s.half)
	return best

## Waldanteil 0..1 (Eilenriede im Osten).
func forest_at(p: Vector2) -> float:
	if _dist_outside(p) < 6000.0:
		return 0.0
	var f := fbm(p, 90000.0, seed_value + 400, 4)
	var rel := p - center
	f += _smooth(inner.size.y * 0.5 + 15000.0, inner.size.y * 0.5 + 60000.0, rel.y) * (1.0 - _smooth(220000.0, 320000.0, absf(rel.x))) * 0.35
	f *= _smooth(6000.0, 30000.0, river_dist(p))
	return _smooth(0.58, 0.68, f)

## Gelaendehoehe (cm).
func height_at(p: Vector2) -> float:
	var d := _dist_outside(p)
	if d <= 0.0:
		return -2.0
	var h := (fbm(p, 140000.0, seed_value) - 0.35) * lerpf(300.0, 4500.0, _smooth(0.0, 300000.0, d))
	h += _hill(p, center + Vector2(-20000, -250000), 160000.0, 4000.0)
	h += _hill(p, center + Vector2(-420000, -680000), 260000.0, 6000.0)
	var ridge := _seg_dist(p, center + Vector2(-500000, -1050000), center + Vector2(-1050000, -450000))
	if ridge < 260000.0:
		h += (1.0 - _smooth(0.0, 260000.0, ridge)) * (14000.0 + 5000.0 * fbm(p, 60000.0, seed_value + 9, 3))
	h *= _smooth(0.0, 5000.0, d)
	h = maxf(h, -80.0)
	if pocket.size != Vector2.ZERO:
		var off := p.distance_to(p.clamp(pocket.position, pocket.end))
		h = lerpf(-2.0, h, _smooth(POCKET_FLAT, POCKET_BLEND, off))
	if not river.is_empty():
		var r := river_dist(p)
		h *= _smooth(2000.0, 45000.0, r)
		if r < 1500.0:
			h = lerpf(-260.0, maxf(h, 40.0), _smooth(-200.0, 1500.0, r))
	return maxf(h, -300.0)
