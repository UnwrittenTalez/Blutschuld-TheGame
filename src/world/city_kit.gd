class_name CityKit
extends RefCounted
## Baut die Stadt Schritt fuer Schritt in Spielmetern auf (Portierung von FCityKit aus BSWorldLayout.cpp).

const K := WorldLayout.Kind
const G := WorldLayout.Ground

var l: WorldLayout
var rng: UERandom
var fronts: Array[Rect2] = []
var front_names: Array[String] = []
var front_is_plaza: Array[bool] = []
var blockers: Array[Rect2] = []
var houses: Array[int] = []
var bridges: Array[Rect2] = []
var walkways: Array[Rect2] = []
var box_n := 0

func _init(layout: WorldLayout, random: UERandom) -> void:
	l = layout
	rng = random

static func c255(r: int, g: int, b: int) -> Color:
	return Color8(r, g, b)

## Entsaettigt eine Farbe (Anteil k bleibt), gerechnet im linearen Farbraum wie in UE.
static func desat(c: Color, k: float) -> Color:
	var lin := c.srgb_to_linear()
	var lum := lin.r * 0.2126 + lin.g * 0.7152 + lin.b * 0.0722
	return Color(lerpf(lum, lin.r, k), lerpf(lum, lin.g, k), lerpf(lum, lin.b, k)).linear_to_srgb()

func add_ground(r: Rect2, type: int) -> void:
	l.ground.append({"r": r, "type": type})

func street(n0: float, e0: float, n1: float, e1: float, w: float, street_name: String, type: int = G.COBBLE) -> void:
	var h := w * 0.5
	var r := WorldLayout.mr(
		minf(n0, n1) - (h if n0 == n1 else 0.0), minf(e0, e1) - (h if e0 == e1 else 0.0),
		maxf(n0, n1) + (h if n0 == n1 else 0.0), maxf(e0, e1) + (h if e0 == e1 else 0.0))
	add_ground(r, type)
	fronts.append(r)
	front_names.append(street_name)
	front_is_plaza.append(false)
	blockers.append(r)
	if type == G.COBBLE:
		if n0 == n1:
			l.gutters.append(WorldLayout.rc(Vector2(n0 * 100.0 - 18.0, r.position.y), Vector2(n0 * 100.0 + 18.0, r.end.y)))
		else:
			l.gutters.append(WorldLayout.rc(Vector2(r.position.x, e0 * 100.0 - 18.0), Vector2(r.end.x, e0 * 100.0 + 18.0)))

func plaza(r: Rect2, type: int, plaza_name: String, houses_around: bool = true) -> void:
	add_ground(r, type)
	if houses_around:
		fronts.append(r)
		front_names.append(plaza_name)
		front_is_plaza.append(true)
	else:
		walkways.append(r)
	blockers.append(r)

func add(id: String, r: Rect2, kind: int, h: float, c: Color, front: int = 0) -> WorldLayout.Box:
	var b := WorldLayout.Box.new()
	b.id = id
	b.r = r
	b.kind = kind as WorldLayout.Kind
	b.height = h
	b.color = c
	b.front_face = front
	b.seed_value = 1000 + box_n
	box_n += 1
	l.boxes.append(b)
	return b

## Wahrzeichen; door_along_m >= 1e8 bedeutet ohne Tuer.
func landmark(id: String, r: Rect2, kind: int, h: float, c: Color, front: int, door_along_m: float = 1e9) -> WorldLayout.Box:
	var b := add(id, r, kind, h, c, front)
	b.has_door = door_along_m < 1e8
	b.door_along = door_along_m * 100.0
	blockers.append(r.grow(120.0))
	return b

## Markiert das zuletzt angelegte Gebaeude als Haus (Fenster, Laternen-Wandarme).
func mark_house() -> void:
	houses.append(l.boxes.size() - 1)

static func _subtract(a: Rect2, b: Rect2, out: Array[Rect2]) -> void:
	if not a.intersects(b):
		out.append(a)
		return
	if b.position.x > a.position.x:
		out.append(WorldLayout.rc(a.position, Vector2(b.position.x, a.end.y)))
	if b.end.x < a.end.x:
		out.append(WorldLayout.rc(Vector2(b.end.x, a.position.y), a.end))
	var x0 := maxf(a.position.x, b.position.x)
	var x1 := minf(a.end.x, b.end.x)
	if b.position.y > a.position.y:
		out.append(WorldLayout.rc(Vector2(x0, a.position.y), Vector2(x1, b.position.y)))
	if b.end.y < a.end.y:
		out.append(WorldLayout.rc(Vector2(x0, b.end.y), Vector2(x1, a.end.y)))

func water(r: Rect2) -> void:
	add_ground(r, G.WATER)
	blockers.append(r.grow(80.0))
	var pieces: Array[Rect2] = [r]
	for br in bridges:
		var next: Array[Rect2] = []
		for p in pieces:
			_subtract(p, br, next)
		pieces = next
	for p in pieces:
		if p.size.x < 10.0 or p.size.y < 10.0:
			continue
		add("wasser_%d" % box_n, p, K.WATER_BLOCK, 200.0, c255(10, 14, 16)).blocks_sight = false

## cross_axis: 0 = man geht in X-Richtung hinueber, 1 = in Y-Richtung, -1 = laengere Seite.
func bridge(r: Rect2, bridge_name: String, cross_axis: int = -1) -> void:
	bridges.append(r)
	walkways.append(r)
	add_ground(r, G.BRIDGE)
	blockers.append(r.grow(100.0))
	var along_y := r.size.y >= r.size.x if cross_axis < 0 else cross_axis == 1
	var a: Rect2
	var b: Rect2
	if along_y:
		a = WorldLayout.rc(r.position, Vector2(r.position.x + 30.0, r.end.y))
		b = WorldLayout.rc(Vector2(r.end.x - 30.0, r.position.y), r.end)
	else:
		a = WorldLayout.rc(r.position, Vector2(r.end.x, r.position.y + 30.0))
		b = WorldLayout.rc(Vector2(r.position.x, r.end.y - 30.0), r.end)
	add("gelaender_%s_a" % bridge_name, a, K.RAILING, 100.0, c255(120, 110, 96)).blocks_sight = false
	add("gelaender_%s_b" % bridge_name, b, K.RAILING, 100.0, c255(120, 110, 96)).blocks_sight = false

## Kaimauer entlang eines Ufers, gaps = Vector2(von, bis) in Metern Nord.
func quay(e: float, n0: float, n1: float, gaps: Array[Vector2]) -> void:
	var start := n0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	sorted.append(Vector2(n1, n1))
	for gp: Vector2 in sorted:
		if gp.x - start > 1.0:
			add("kai_%d" % box_n, WorldLayout.mr(start, e - 0.25, gp.x, e + 0.25), K.RAILING, 85.0, c255(128, 118, 100)).blocks_sight = false
		start = gp.y

func is_free(r: Rect2) -> bool:
	var inner := l.bounds.grow(-50.0)
	if not WorldLayout.contains(inner, r.position) or not WorldLayout.contains(inner, r.end):
		return false
	var t := r.grow(-4.0)
	for b in blockers:
		if t.intersects(b):
			return false
	for i in houses:
		if t.intersects(l.boxes[i].r):
			return false
	return true

## Rechteck an der Seite sd (0 +X, 1 -X, 2 +Y, 3 -Y) eines Strassenrechtecks, ab t, Breite w, Tiefe d.
static func _side_rect(r: Rect2, sd: int, t: float, w: float, d: float) -> Rect2:
	match sd:
		0: return WorldLayout.rc(Vector2(r.end.x, t), Vector2(r.end.x + d, t + w))
		1: return WorldLayout.rc(Vector2(r.position.x - d, t), Vector2(r.position.x, t + w))
		2: return WorldLayout.rc(Vector2(t, r.end.y), Vector2(t + w, r.end.y + d))
	return WorldLayout.rc(Vector2(t, r.position.y - d), Vector2(t + w, r.position.y))

## Fuellt Haeuser entlang aller Strassen und Platzkanten.
func fill_houses(st: Dictionary, prefix: String) -> void:
	for f in fronts.size():
		var r := fronts[f]
		var along_y := r.size.y >= r.size.x
		var sides: Array = [0, 1, 2, 3] if front_is_plaza[f] else ([0, 1] if along_y else [2, 3])
		for sd: int in sides:
			var run_y := sd <= 1
			var a0 := r.position.y if run_y else r.position.x
			var a1 := r.end.y if run_y else r.end.x
			var t := a0 + 50.0
			var since := 0
			while t < a1 - 500.0:
				var fw := rng.frand_range(st.front_min, st.front_max) * 100.0
				var dp0 := rng.frand_range(st.depth_min, st.depth_max) * 100.0
				var w := minf(fw, a1 - t)
				if w < 450.0:
					break
				var placed := false
				for k: float in [1.0, 0.75, 0.55]:
					var dp := maxf(550.0, dp0 * k)
					var h := _side_rect(r, sd, t, w, dp)
					if not is_free(h):
						continue
					_place_house(st, prefix, h, sd, t, w)
					placed = true
					break
				if not placed:
					t += 150.0
					continue
				t += w
				since += 1
				# Twete: schmaler Durchgang in den Hinterhof
				if since >= 3 and rng.frand() < st.twete_chance:
					var g2 := _side_rect(r, sd, t, 200.0, 1000.0)
					add_ground(g2, G.DIRT)
					blockers.append(g2)
					t += 200.0
					since = 0

func _place_house(st: Dictionary, prefix: String, h: Rect2, sd: int, t: float, w: float) -> void:
	var pick := rng.frand()
	var b := WorldLayout.Box.new()
	b.id = "%s_%d" % [prefix, box_n]
	b.r = h
	if pick < st.palais_chance:
		b.kind = K.PALAIS
	elif pick < st.palais_chance + st.stein_chance:
		b.kind = K.STEINHAUS
	else:
		b.kind = K.FACHWERK
	b.floors = rng.rand_range(st.floors_min, st.floors_max)
	b.height = b.floors * 300.0 + 500.0
	var pal: Array = st.stone if b.kind == K.STEINHAUS else st.plaster
	b.color = desat(pal[rng.rand_range(0, pal.size() - 1)], 0.75)
	b.roof_color = desat(st.roofs[rng.rand_range(0, st.roofs.size() - 1)], 0.8)
	b.front_face = sd
	var chance: float = st.gable_chance + 0.2 if w < 900.0 else st.gable_chance * 0.5
	b.gable_front = rng.frand() < chance
	b.has_door = true
	b.door_along = t + w * rng.frand_range(0.3, 0.7)
	b.seed_value = box_n
	box_n += 1
	l.boxes.append(b)
	mark_house()

## Welche Fassaden sind frei? Anliegende Nachbarn verdecken Fenster und Balken.
func compute_exposure() -> void:
	for i in houses:
		var b := l.boxes[i]
		b.exposed = 0xF
		for face in 4:
			var bx := face <= 1
			var plane: float = [b.r.position.x, b.r.end.x, b.r.position.y, b.r.end.y][face]
			var a0 := b.r.position.y if bx else b.r.position.x
			var a1 := b.r.end.y if bx else b.r.end.x
			var covered := 0.0
			for j in houses:
				if j == i:
					continue
				var o := l.boxes[j]
				if o.kind == K.BARREL or o.kind == K.CRATE or o.kind == K.SCHUPPEN:
					continue
				var o_plane: float
				match face:
					0: o_plane = o.r.end.x
					1: o_plane = o.r.position.x
					2: o_plane = o.r.end.y
					_: o_plane = o.r.position.y
				if absf(o_plane - plane) > 20.0:
					continue
				var o0 := o.r.position.y if bx else o.r.position.x
				var o1 := o.r.end.y if bx else o.r.end.x
				covered += maxf(0.0, minf(a1, o1) - maxf(a0, o0))
			if covered > (a1 - a0) * 0.8:
				b.exposed &= ~(1 << face)
		b.exposed |= 1 << b.front_face

## Kuechengaerten hinter den Haeusern: Lattenzaun ringsum, Tor zur naechsten Gasse.
func gardens(area: Rect2, tries: int) -> void:
	for i in tries:
		var gw := rng.frand_range(700.0, 1400.0)
		var gl := rng.frand_range(1000.0, 2200.0)
		var long_x := rng.frand() < 0.5
		var half := (Vector2(gl, gw) if long_x else Vector2(gw, gl)) * 0.5
		# Reihenfolge y, x wie beim MSVC-Build der UE-Fassung
		var cy := rng.frand_range(area.position.y + half.y, area.end.y - half.y)
		var cx := rng.frand_range(area.position.x + half.x, area.end.x - half.x)
		var c := Vector2(cx, cy)
		var r := WorldLayout.rc(c - half, c + half)
		if not is_free(r.grow(140.0)):
			continue
		var gate := 0
		var best := 1e12
		var dirs := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
		for s in 4:
			var edge: Vector2 = c + dirs[s] * (half.x if s <= 1 else half.y)
			for f in fronts:
				var dd := edge.distance_to(edge.clamp(f.position, f.end))
				if dd < best:
					best = dd
					gate = s
		l.gardens.append(r)
		l.garden_gates.append(gate)
		blockers.append(r.grow(60.0))
		const T := 15.0
		const GATE_W := 160.0
		for s in 4:
			var across_y := s <= 1
			var fix: float = [r.position.x, r.end.x, r.position.y, r.end.y][s]
			var a0 := r.position.y if across_y else r.position.x
			var a1 := r.end.y if across_y else r.end.x
			var mid := (a0 + a1) * 0.5
			var segs: Array[Vector2] = []
			if s == gate:
				segs = [Vector2(a0, mid - GATE_W * 0.5), Vector2(mid + GATE_W * 0.5, a1)]
			else:
				segs = [Vector2(a0, a1)]
			for sg in segs:
				var fr := WorldLayout.rc(Vector2(fix - T, sg.x), Vector2(fix + T, sg.y)) if across_y \
					else WorldLayout.rc(Vector2(sg.x, fix - T), Vector2(sg.y, fix + T))
				add("gartenzaun_%d" % box_n, fr, K.FENCE, 115.0, c255(96, 78, 58)).blocks_sight = false

## Hinterhoefe: Schuppen, Faesser, Kisten.
func backyards(area: Rect2, tries: int) -> void:
	for i in tries:
		var cy := rng.frand_range(area.position.y, area.end.y)
		var cx := rng.frand_range(area.position.x, area.end.x)
		var c := Vector2(cx, cy)
		var roll := rng.frand()
		if roll < 0.35:
			var hy := rng.frand_range(180.0, 320.0)
			var hx := rng.frand_range(150.0, 260.0)
			var r := WorldLayout.rc(c - Vector2(hx, hy), c + Vector2(hx, hy))
			if not is_free(r.grow(60.0)):
				continue
			var b := add("schuppen_%d" % box_n, r, K.SCHUPPEN, 300.0, c255(92, 74, 58))
			b.roof_color = c255(70, 60, 52)
			mark_house()
		else:
			var r := WorldLayout.rc(c - Vector2(60, 60), c + Vector2(60, 60))
			if not is_free(r.grow(80.0)):
				continue
			add("fass_%d" % box_n, r, K.BARREL if roll < 0.75 else K.CRATE, 110.0, c255(86, 60, 40)).blocks_sight = false
			mark_house()

## Fassade hinter einem Laternenpunkt: liefert den Wandpunkt oder null.
func _facade_behind(p: Vector2, out: Vector2) -> Variant:
	for i in houses:
		var b := l.boxes[i]
		if b.kind != K.FACHWERK and b.kind != K.STEINHAUS and b.kind != K.PALAIS:
			continue
		if WorldLayout.contains(b.r.grow(10.0), p - out * 120.0):
			return p.clamp(b.r.position, b.r.end) + out * 20.0
	return null

## Gaslaternen entlang einer Front; jede Strasse haengt an einem Schieber.
func lamps_along(f: int, spacing: float, valve: String) -> void:
	var r := fronts[f]
	var along_y := r.size.y >= r.size.x
	var length := r.size.y if along_y else r.size.x
	var k := 0
	var t := spacing * 0.4
	while t < length - 200.0:
		var side_a := k % 2 == 0
		k += 1
		var p: Vector2
		var out: Vector2
		if along_y:
			p = Vector2(r.end.x - 60.0 if side_a else r.position.x + 60.0, r.position.y + t)
			out = Vector2(-1.0 if side_a else 1.0, 0.0)
		else:
			p = Vector2(r.position.x + t, r.end.y - 60.0 if side_a else r.position.y + 60.0)
			out = Vector2(0.0, -1.0 if side_a else 1.0)
		var wall: Variant = _facade_behind(p, out)
		l.lamps.append({
			"p": p if wall == null else wall, "wall": wall != null, "arm": out,
			"phase": l.lamps.size() * 1.37, "valve": valve, "broken": rng.frand() < 0.04,
		})
		t += spacing

## Schieber: Kellerluke an einer Hausfront nahe dem Strassenanfang.
func valve_for(f: int, id: String) -> void:
	var r := fronts[f]
	var probe := r.position + r.size * 0.15
	var best := 1e18
	var best_p := r.get_center()
	for i in houses:
		var b := l.boxes[i]
		if b.kind == K.SCHUPPEN or b.kind == K.BARREL or b.kind == K.CRATE:
			continue
		if not b.r.grow(60.0).intersects(r):
			continue
		var q := b.r.get_center().clamp(r.position, r.end)
		if q.distance_to(probe) < best:
			best = q.distance_to(probe)
			best_p = q
	l.valves.append({"id": id, "p": best_p, "street": front_names[f]})

## Wegknoten entlang der Gassen, Plaetze und Stege.
func nodes(step: float) -> void:
	for f in fronts.size():
		var r := fronts[f]
		var c := r.get_center()
		if front_is_plaza[f]:
			var x := r.position.x + 300.0
			while x < r.end.x:
				var y := r.position.y + 300.0
				while y < r.end.y:
					l.nodes.append(Vector2(x, y))
					y += step
				x += step
			continue
		var along_y := r.size.y >= r.size.x
		var length := r.size.y if along_y else r.size.x
		var t := 100.0
		while t <= length - 100.0:
			l.nodes.append(Vector2(c.x, r.position.y + t) if along_y else Vector2(r.position.x + t, c.y))
			t += step
		l.nodes.append(Vector2(c.x, r.end.y - 100.0) if along_y else Vector2(r.end.x - 100.0, c.y))
	for w in walkways:
		var along_y := w.size.y >= w.size.x
		var length := w.size.y if along_y else w.size.x
		var c := w.get_center()
		var t := 60.0
		while t <= length - 60.0:
			l.nodes.append(Vector2(c.x, w.position.y + t) if along_y else Vector2(w.position.x + t, c.y))
			t += minf(step, 800.0)
		l.nodes.append(Vector2(c.x, w.end.y - 60.0) if along_y else Vector2(w.end.x - 60.0, c.y))

func label(text: String, n: float, e: float, along_y: bool, size: float = 160.0) -> void:
	l.labels.append({"text": text, "p": WorldLayout.m(n, e), "height": 7.0, "flat": true,
		"yaw": 180.0 if along_y else 90.0, "size": size, "color": c255(132, 124, 108)})

func trees(n0: float, e0: float, n1: float, e1: float, step: float, jit: float = 0.0) -> void:
	var a := WorldLayout.m(n0, e0)
	var b := WorldLayout.m(n1, e1)
	var n := maxi(1, int(floorf(a.distance_to(b) / (step * 100.0))))
	for i in n + 1:
		var jy := rng.frand_range(-jit, jit)
		var jx := rng.frand_range(-jit, jit)
		var p := a.lerp(b, float(i) / n) + Vector2(jx, jy) * 100.0
		l.trees.append({"p": p, "scale": rng.frand_range(1.05, 1.45)})
		l.leaf_piles.append({"p": p, "r": rng.frand_range(500.0, 800.0)})
