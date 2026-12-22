extends SceneTree
## Berechnet das Gelaende und speichert es nach res://assets/terrain.
## Aufruf: godot --headless --path . -s res://src/tools/build_terrain.gd

var _done := false

func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var start := Time.get_ticks_msec()
	var layout := AltstadtLayout.make()
	var hf := TerrainHeight.new(layout)
	var n := TerrainBuilder.SIZE
	var sp := TerrainBuilder.SPACING
	var o := TerrainBuilder.origin(hf)
	const STEP := 4
	# grobes Raster fuer die Ferne, fein nur an Stadtrand und Ufer
	var cn := n / STEP + 2
	var coarse := PackedFloat32Array()
	coarse.resize(cn * cn)
	for j in cn:
		for i in cn:
			coarse[j * cn + i] = hf.height_at(_ue(o, i * STEP, j * STEP, sp)) * 0.01
	var height := PackedByteArray()
	height.resize(n * n * 4)
	var control := PackedByteArray()
	control.resize(n * n * 4)
	for j in n:
		for i in n:
			var p := _ue(o, i, j, sp)
			var near := hf._dist_outside(p) < 40000.0
			var h: float
			var r := 1e9
			if near:
				h = hf.height_at(p) * 0.01
				r = hf.river_dist(p)
			else:
				var ci := i / STEP
				var cj := j / STEP
				var fx := float(i % STEP) / STEP
				var fy := float(j % STEP) / STEP
				h = lerpf(lerpf(coarse[cj * cn + ci], coarse[cj * cn + ci + 1], fx),
					lerpf(coarse[(cj + 1) * cn + ci], coarse[(cj + 1) * cn + ci + 1], fx), fy)
			# Flussbett auch in der Ferne
			if not near:
				r = hf.river_dist(p)
				if r < 3000.0:
					h = hf.height_at(p) * 0.01
			var at := (j * n + i) * 4
			height.encode_float(at, h)
			var dirt := clampf(1.0 - TerrainHeight._smooth(0.0, 2500.0, r), 0.0, 1.0) * 0.8
			var leaf := 0.0
			if not near:
				leaf = clampf(hf.forest_at(p) * 1.2, 0.0, 1.0)
			var overlay := 2 if leaf > dirt else 1
			var blend := int(maxf(leaf, dirt) * 255.0)
			control.encode_u32(at, (overlay << 22) | (blend << 14))
		if j % 256 == 0:
			print("Gelaende Zeile ", j, "/", n)
	var himg := Image.create_from_data(n, n, false, Image.FORMAT_RF, height)
	var cimg := Image.create_from_data(n, n, false, Image.FORMAT_RF, control)
	var t := Terrain3D.new()
	t.vertex_spacing = sp
	t.region_size = 512
	root.add_child(t)
	t.data.import_images([himg, cimg, null], o, 0.0, 1.0)
	DirAccess.make_dir_recursive_absolute(TerrainBuilder.DATA_DIR)
	t.data.save_directory(TerrainBuilder.DATA_DIR)
	_build_forest(hf)
	print("Gelaende gespeichert: ", t.data.get_region_count(), " Regionen, ", (Time.get_ticks_msec() - start) / 1000.0, " s")
	return true

## Bildpixel -> Grundriss (cm).
func _ue(o: Vector3, i: int, j: int, sp: float) -> Vector2:
	return Vector2(-(o.z + j * sp) * 100.0, (o.x + i * sp) * 100.0)

## Waldbaeume im Umland: je 500-m-Kachel x, y, z, Groesse, Drehung, Farbe (die Meshes entstehen beim Laden).
func _build_forest(hf: TerrainHeight) -> void:
	const GRID := 2000.0
	const RADIUS := 420000.0
	const TILE := 50000.0
	var tiles := {}
	var total := 0
	var cells := int(RADIUS / GRID)
	for i in range(-cells, cells + 1):
		for j in range(-cells, cells + 1):
			var k := (i + 500) * 1000 + j + 500
			var p := hf.center + Vector2(i, j) * GRID
			p += Vector2(BuildingBuilder.hash01(k) - 0.5, BuildingBuilder.hash01(k + 7) - 0.5) * GRID * 0.9
			if p.distance_to(hf.center) > RADIUS or hf.forest_at(p) < BuildingBuilder.hash01(k + 13) * 0.6 + 0.4:
				continue
			var key := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
			var list: PackedFloat32Array = tiles.get(key, PackedFloat32Array())
			var pos := WorldLayout.to_3d(p, hf.height_at(p))
			list.append_array([pos.x, pos.y, pos.z, 0.7 + 0.7 * BuildingBuilder.hash01(k + 21),
				BuildingBuilder.hash01(k + 29) * TAU, float(int(BuildingBuilder.hash01(k + 31) * 4.0) % 4)])
			tiles[key] = list
			total += 1
	var file := FileAccess.open_compressed(TerrainBuilder.FOREST_PATH, FileAccess.WRITE)
	file.store_var(tiles)
	print("Wald: ", total, " Baeume in ", tiles.size(), " Kacheln")
