extends GdUnitTestSuite
## Zerbrechliches und Partikel.

func _make() -> Breakables:
	var b: Breakables = auto_free(Breakables.new())
	add_child(b)
	return b

func test_build_places_items_for_crates_and_fences() -> void:
	var b := _make()
	b.build(AltstadtLayout.make(), func(_p: Vector2) -> float: return 0.0)
	var kinds := {}
	for it in b.items:
		kinds[it.kind] = true
	assert_bool(kinds.has(Breakables.Kind.CRATE)).is_true()
	assert_bool(kinds.has(Breakables.Kind.FENCE)).is_true()

func test_hit_breaks_only_items_in_range_and_only_once() -> void:
	var b := _make()
	var near := b.add_item(Breakables.Kind.CRATE, Vector2(0, 0), 0.0, 0.0, Vector3(90, 90, 80))
	var far := b.add_item(Breakables.Kind.CRATE, Vector2(1000, 0), 0.0, 0.0, Vector3(90, 90, 80))
	assert_int(b.break_in_radius(Vector2(40, 0), 0.0, 70.0, Vector2(1, 0), 650.0).size()).is_equal(1)
	assert_bool(near.broken).is_true()
	assert_bool(far.broken).is_false()
	assert_int(b.debris_count()).is_greater(8)
	assert_int(b.break_in_radius(Vector2(40, 0), 0.0, 70.0, Vector2(1, 0), 650.0).size()).is_equal(0)

func test_particles_die_after_their_lifetime() -> void:
	var p: Particles = auto_free(Particles.new())
	add_child(p)
	p.burst(Particles.Type.SPARK, Vector3.ZERO, 5, 1.0, 1.0, 0.2, 0.03)
	assert_int(p.count(Particles.Type.SPARK)).is_equal(5)
	p._process(1.0)
	assert_int(p.count(Particles.Type.SPARK)).is_equal(0)
