extends GdUnitTestSuite
## Grundriss der Altstadt: Kennzahlen muessen mit der UE-Fassung (layout_check) uebereinstimmen.

const EXPECTED_BOXES := 1660
const EXPECTED_GROUND := 123
const EXPECTED_TREES := 110
const EXPECTED_LAMPS := 255
const EXPECTED_GRAVES := 325
const EXPECTED_HOUSES := 852

static var _layout: WorldLayout

func before() -> void:
	_layout = AltstadtLayout.make()

func _count(kind: int) -> int:
	return _layout.boxes.filter(func(b: WorldLayout.Box) -> bool: return b.kind == kind).size()

func test_altstadt_counts_match_reference() -> void:
	# Stadtgrundriss ohne die Innenraum-Taschen (Kennungen "int_")
	var city := _layout.boxes.filter(func(b: WorldLayout.Box) -> bool: return not b.id.begins_with("int_"))
	assert_int(city.size()).is_equal(EXPECTED_BOXES)
	assert_int(_layout.ground.size()).is_equal(EXPECTED_GROUND)
	assert_int(_layout.trees.size()).is_equal(EXPECTED_TREES)
	assert_int(_layout.lamps.size()).is_equal(EXPECTED_LAMPS)
	assert_int(_count(WorldLayout.Kind.GRAVE)).is_equal(EXPECTED_GRAVES)
	assert_int(_count(WorldLayout.Kind.FACHWERK)).is_equal(EXPECTED_HOUSES)

func test_altstadt_has_single_landmarks() -> void:
	assert_int(_count(WorldLayout.Kind.RATHAUS)).is_equal(1)
	assert_int(_count(WorldLayout.Kind.SCHLOSS)).is_equal(1)
	assert_int(_count(WorldLayout.Kind.KIRCHE)).is_equal(4)

func test_player_start_not_inside_solid() -> void:
	assert_bool(_layout.inside_solid(_layout.player_start)).is_false()

func test_markers_not_inside_solid() -> void:
	for mk in _layout.markers:
		assert_bool(_layout.inside_solid(mk.p)).override_failure_message("Marker im Gebaeude: %s" % mk.id).is_false()

func test_same_seed_gives_same_layout() -> void:
	var again := AltstadtLayout.make()
	assert_int(again.boxes.size()).is_equal(_layout.boxes.size())
	for i in [0, 500, 1659]:
		assert_object(again.boxes[i].r).is_equal(_layout.boxes[i].r)

## Referenz ohne Abkuerzungen: jede Sichtlinie gegen jeden Kasten.
func _plain_nearest(p: Vector2) -> int:
	var best := -1
	var best_d := 6000.0
	for i in _layout.nodes.size():
		var d := p.distance_to(_layout.nodes[i])
		var free := true
		for bx in _layout.boxes:
			if bx.solid and WorldLayout.segment_hits_rect(p, _layout.nodes[i], bx.r, 25.0):
				free = false
				break
		if d < best_d and free:
			best_d = d
			best = i
	if best >= 0:
		return best
	best = 0
	for i in _layout.nodes.size():
		if p.distance_to(_layout.nodes[i]) < p.distance_to(_layout.nodes[best]):
			best = i
	return best

func test_nearest_node_matches_exhaustive_search() -> void:
	var mismatches := 0
	for x in range(-9000, 9001, 1500):
		for y in range(-9000, 9001, 1500):
			var p := Vector2(x + 37.0, y - 53.0)
			if _layout.nearest_node(p) != _plain_nearest(p):
				mismatches += 1
	assert_int(mismatches).is_equal(0)
