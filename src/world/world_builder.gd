class_name WorldBuilder
extends Node3D
## Baut die sichtbare Stadt samt Kollision aus einem WorldLayout (Portierung von ABSWorldBuilder).

const K := WorldLayout.Kind
const G := WorldLayout.Ground
## Oberkante je Bodenart (cm), Index = WorldLayout.Ground
const GROUND_TOP := [0.5, 4.0, 8.0, 1.5, 6.0, 14.0, -2.0, 6.0, 3.0]
const GROUND_LOOK := {
	G.GRASS: ["grass", Color(0.24, 0.27, 0.16)],
	G.COBBLE: ["cobble", Color(0.36, 0.34, 0.31)],
	G.FLAGS: ["flags", Color(0.47, 0.44, 0.39)],
	G.DIRT: ["dirt", Color(0.27, 0.22, 0.17)],
	G.PLAZA: ["cobble", Color(0.42, 0.39, 0.35)],
	G.BRIDGE: ["flags", Color(0.44, 0.4, 0.34)],
	G.WATER: ["water", Color(0.035, 0.05, 0.055)],
	G.STONE: ["flags", Color(0.33, 0.31, 0.28)],
	G.GRAVEL: ["dirt", Color(0.4, 0.37, 0.31)],
}
const LAMP_COLOR := Color(1.0, 0.66, 0.32)
## Oberkante der Innenraum-Boeden (cm), knapp ueber dem Gelaende der Raumtasche.
const ROOM_FLOOR := 15.0

var layout: WorldLayout
var batcher: MeshBatcher

## Baut alles als Kinder dieses Knotens.
func build(world_layout: WorldLayout) -> void:
	layout = world_layout
	batcher = MeshBatcher.new(WorldMaterials.new())
	var buildings := BuildingBuilder.new(batcher)
	_build_ground()
	_build_puddles()
	_build_props(buildings)
	_build_lamps()
	_build_trees()
	_build_leaves()
	_build_lights(buildings.lights)
	_build_text(buildings.signs)
	_build_rooms()
	var parts := batcher.count()
	batcher.commit(self)
	_build_collision()
	print("BS_WORLD bauteile=", parts, " lichter=", buildings.lights.size() + layout.lamps.size())

## Innenraeume als schlichte Platzhalter (Boden, Waende, Moebelbloecke); die Ausstattung baut Phase 4.
func _build_rooms() -> void:
	var floor_col := Color8(70, 64, 58)
	var wall_col := Color8(96, 90, 82)
	var furn_col := Color8(78, 58, 40)
	for rm in layout.rooms:
		# Boden liegt ueber dem Gelaende der Tasche (sonst scheint Gras durch)
		_rect_box("flags", rm.r.grow(40.0), ROOM_FLOOR - 10.0, 20.0, floor_col)
	for b in layout.boxes:
		if b.kind != K.INTERIOR:
			continue
		var h := minf(b.height, 400.0)
		_rect_box("plain", b.r, h * 0.5, h, wall_col if b.height >= 250.0 else furn_col)

## Bodenhoehe (cm) an einem Grundriss-Punkt.
func ground_z(p: Vector2) -> float:
	var z := 0.0
	var water := false
	for gr in layout.ground:
		if not WorldLayout.contains(gr.r, p):
			continue
		if gr.type == G.WATER:
			water = true
			continue
		z = maxf(z, GROUND_TOP[gr.type])
	return GROUND_TOP[G.WATER] if water and z < 10.0 else z

func _rect_box(mat: String, r: Rect2, z: float, h: float, col: Color) -> void:
	var c := r.get_center()
	batcher.box(mat, Vector3(c.x, c.y, z), Vector3(r.size.x, r.size.y, h), col)

func _build_ground() -> void:
	for gr in layout.ground:
		var look: Array = GROUND_LOOK[gr.type]
		var top: float = GROUND_TOP[gr.type]
		if gr.type == G.WATER:
			_rect_box(look[0], gr.r, 0.6, 1.6, look[1])
		else:
			_rect_box(look[0], gr.r, (top - 10.0) * 0.5, top + 10.0, look[1])
	for r in layout.gutters:
		_rect_box("plain", r, 4.2, 1.0, Color8(40, 38, 36))

func _build_puddles() -> void:
	var rng := UERandom.new(17)
	var cand: Array = layout.ground.filter(func(gr: Dictionary) -> bool: return gr.type in [G.COBBLE, G.DIRT, G.PLAZA, G.FLAGS])
	for n in 160:
		var gr: Dictionary = cand[rng.rand_range(0, cand.size() - 1)]
		var r: Rect2 = gr.r
		if r.size.x < 300 or r.size.y < 300:
			continue
		var cy := rng.frand_range(r.position.y + 120, r.end.y - 120)
		var cx := rng.frand_range(r.position.x + 120, r.end.x - 120)
		var z := ground_z(Vector2(cx, cy))
		batcher.add("cyl", "water", Vector3(cx, cy, z - 0.2), Vector3(rng.frand_range(70, 260), rng.frand_range(50, 170), 1.0),
			Color(0.05, 0.055, 0.06), MeshBatcher.rot(0, rng.frand_range(0, 180)), 90.0)

func _build_props(buildings: BuildingBuilder) -> void:
	var stone := Color8(128, 124, 112)
	var wood := Color8(100, 74, 50)
	for b in layout.boxes:
		var c := b.r.get_center()
		var z := ground_z(c) if b.kind in [K.GRAVE, K.BARREL, K.CRATE] else 0.0
		match b.kind:
			K.WATER_BLOCK, K.INTERIOR:
				pass
			K.GRAVE:
				var tilt := (BuildingBuilder.hash01(int(c.x * 3 + c.y)) - 0.5) * 12.0
				var axes := MeshBatcher.rot(tilt, 0, tilt * 0.5)
				if b.extra > 0.5:
					var iron := Color8(46, 44, 42)
					batcher.box("iron", Vector3(c.x, c.y, z + b.height * 0.5), Vector3(8, 8, b.height), iron, axes)
					batcher.box("iron", Vector3(c.x, c.y, z + b.height * 0.72), Vector3(8, 50, 8), iron, axes)
					batcher.box("ashlar", Vector3(c.x, c.y, z + 8), Vector3(60, 90, 16), stone)
				else:
					batcher.box("ashlar", Vector3(c.x, c.y, z + b.height * 0.5 - 16), Vector3(16, 64, b.height - 8), stone, axes)
					# abgerundeter Kopf: liegender Zylinder
					batcher.add("cyl", "ashlar", Vector3(c.x, c.y, z + b.height - 20), Vector3(64, 64, 16), stone,
						[Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)])
					batcher.box("ashlar", Vector3(c.x - 80, c.y, z + 5), Vector3(140, 72, 14), stone)
			K.BARREL:
				batcher.add("cyl", "planks", Vector3(c.x, c.y, z + 50), Vector3(72, 72, 100), wood)
				for h: float in [22.0, 78.0]:
					batcher.add("cyl", "iron", Vector3(c.x, c.y, z + h), Vector3(76, 76, 6), Color8(50, 46, 42), [], 90.0)
			K.CRATE:
				batcher.box("planks", Vector3(c.x, c.y, z + 40), Vector3(90, 90, 80), wood, MeshBatcher.rot(0, BuildingBuilder.hash01(int(c.x)) * 40.0))
				if BuildingBuilder.hash01(int(c.y)) < 0.5:
					batcher.box("planks", Vector3(c.x + 10, c.y - 5, z + 115), Vector3(70, 70, 70), wood,
						MeshBatcher.rot(0, BuildingBuilder.hash01(int(c.y)) * 90.0))
			_:
				buildings.build(b)

func _build_lamps() -> void:
	var iron := Color8(44, 48, 46)
	for def in layout.lamps:
		var p: Vector2 = def.p
		var dir: Vector2 = def.arm
		var head := Vector3(p.x, p.y, 330)
		if def.wall:
			head = Vector3(p.x + dir.x * 45.0, p.y + dir.y * 45.0, 345)
			var axes := MeshBatcher.rot(0, rad_to_deg(dir.angle()))
			batcher.box("iron", Vector3(p.x + dir.x * 14.0, p.y + dir.y * 14.0, 372), Vector3(64, 5, 5), iron, axes, 90.0)
		else:
			batcher.add("cyl", "iron", Vector3(p.x, p.y, 155), Vector3(13, 13, 310), iron)
			batcher.add("cyl", "iron", Vector3(p.x, p.y, 30), Vector3(30, 30, 60), iron, [], 90.0)
		var glass := Color(0.22, 0.24, 0.23) if def.broken else LAMP_COLOR
		batcher.box("glass" if def.broken else "glow", head, Vector3(20, 20, 30), glass)
		batcher.box("iron", head + Vector3(0, 0, 21), Vector3(32, 32, 7), iron)
		batcher.box("iron", head - Vector3(0, 0, 18), Vector3(22, 22, 5), iron)
		if not def.broken:
			_omni(head + Vector3(dir.x * 6.0, dir.y * 6.0, -30.0), LAMP_COLOR, 13.0, 2.4)

func _omni(p: Vector3, col: Color, range_m: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = Vector3(p.y, p.z, -p.x) * 0.01
	light.light_color = col
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = 1.3
	light.light_volumetric_fog_energy = 1.6
	light.distance_fade_enabled = true
	light.distance_fade_begin = 90.0
	light.distance_fade_length = 30.0
	light.shadow_enabled = false
	add_child(light)

func _build_lights(building_lights: Array) -> void:
	for li: Array in building_lights:
		_omni(li[0], li[1], li[2], li[3])
	for f in layout.fires:
		batcher.add("cyl", "iron", Vector3(f.x, f.y, 35), Vector3(60, 60, 70), Color8(30, 28, 26))
		batcher.add("sphere", "glow", Vector3(f.x, f.y, 76), Vector3(46, 46, 30), Color(1.0, 0.42, 0.12))
		_omni(Vector3(f.x, f.y, 130), Color(1.0, 0.5, 0.18), 12.0, 3.0)

func _multimesh(mesh: Mesh, xf: Array[Transform3D], cols: PackedColorArray, view_m: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if view_m > 0.0:
		node.visibility_range_end = view_m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _build_trees() -> void:
	var factory := TreeFactory.new()
	const VARIANTS := 4
	var per: Array = []
	for v in VARIANTS:
		per.append([] as Array[Transform3D])
	for n in layout.trees.size():
		var t: Dictionary = layout.trees[n]
		var p: Vector2 = t.p
		var s: float = t.scale * 0.85
		var w := s * (0.92 + 0.16 * BuildingBuilder.hash01(n * 41 + 7))
		var v := mini(VARIANTS - 1, int(BuildingBuilder.hash01(n * 13 + 5) * VARIANTS))
		var basis := Basis(Vector3.UP, BuildingBuilder.hash01(n * 29 + 1) * TAU) * Basis.from_scale(Vector3(w, s, w))
		per[v].append(Transform3D(basis, WorldLayout.to_3d(p, ground_z(p))))
	for v in VARIANTS:
		_multimesh(factory.make_tree(v), per[v], PackedColorArray(), 0.0)

func _build_leaves() -> void:
	var factory := TreeFactory.new()
	var rng := UERandom.new(322)
	var card := factory.make_leaf_card()
	var colors := [Color8(170, 120, 34), Color8(150, 74, 24), Color8(110, 46, 22), Color8(84, 60, 32)]
	for pile in layout.leaf_piles:
		var xf: Array[Transform3D] = []
		var cols := PackedColorArray()
		for i in 90:
			var a := rng.frand() * TAU
			var d: float = sqrt(rng.frand()) * pile.r
			var p: Vector2 = pile.p + Vector2(cos(a), sin(a)) * d
			var basis := Basis(Vector3.UP, rng.frand() * TAU) * Basis.from_scale(Vector3.ONE * rng.frand_range(0.5, 1.1))
			xf.append(Transform3D(basis, WorldLayout.to_3d(p, ground_z(p) + 1.0 + rng.frand())))
			cols.append(colors[rng.rand_range(0, 3)].srgb_to_linear())
		_multimesh(card, xf, cols, 55.0)

func _label(text: String, pos: Vector3, basis: Basis, size_cm: float, color: Color, view_m: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = size_cm * 0.01 / 64.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.transform = Transform3D(basis, pos)
	l.visibility_range_end = view_m
	add_child(l)
	return l

func _build_text(signs: Array) -> void:
	for s: Dictionary in signs:
		var n := Vector3(s.normal.y, 0, -s.normal.x)
		var pos := Vector3(s.pos.y, s.pos.z, -s.pos.x) * 0.01
		_label(s.text, pos + n * 0.01, Basis(Vector3.UP.cross(n), Vector3.UP, n), s.size, s.color, 60.0)
	for d in layout.labels:
		var pos := WorldLayout.to_3d(d.p, d.height + 3.0)
		var yaw := deg_to_rad(d.yaw)
		# Leserichtung in UE: 180 = +Y (Osten), 90 = +X (Norden)
		var basis: Basis
		if d.flat:
			var right := Vector3(1, 0, 0) if d.yaw == 180.0 else Vector3(0, 0, -1)
			basis = Basis(right, Vector3.UP.cross(right), Vector3.UP)
		else:
			var n := Vector3(sin(yaw), 0, -cos(yaw))
			basis = Basis(Vector3.UP.cross(n), Vector3.UP, n)
		var label := _label(d.text, pos, basis, d.size, d.color, 0.0 if d.flat else 120.0)
		if d.flat:
			# Strassennamen am Boden sind wie in UE nur eine Kartenhilfe
			label.visible = false
			label.add_to_group("map_labels")

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	var ground := CollisionShape3D.new()
	var plate := BoxShape3D.new()
	var c := WorldLayout.to_3d(layout.bounds.get_center())
	plate.size = Vector3(layout.bounds.size.y * 0.01 + 100.0, 1.0, layout.bounds.size.x * 0.01 + 100.0)
	ground.shape = plate
	ground.position = c + Vector3(0, -0.5, 0)
	body.add_child(ground)
	for rm in layout.rooms:
		# Boden der Innenraum-Tasche (liegt ausserhalb der Stadtplatte)
		var fl := BoxShape3D.new()
		fl.size = Vector3(rm.r.size.y + 80.0, 20.0, rm.r.size.x + 80.0) * 0.01
		var fnode := CollisionShape3D.new()
		fnode.shape = fl
		fnode.position = WorldLayout.to_3d(rm.r.get_center(), ROOM_FLOOR - 10.0)
		body.add_child(fnode)
	for b in layout.boxes:
		if not b.solid:
			continue
		var h := 300.0 if b.kind == K.WATER_BLOCK else b.height
		var shape := BoxShape3D.new()
		shape.size = Vector3(b.r.size.y, h, b.r.size.x) * 0.01
		var node := CollisionShape3D.new()
		node.shape = shape
		node.position = WorldLayout.to_3d(b.r.get_center(), h * 0.5)
		body.add_child(node)
	add_child(body)
