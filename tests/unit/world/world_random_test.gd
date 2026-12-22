extends GdUnitTestSuite
## Nachbau des UE-Zufalls (FRandomStream) und von BSBuild::Hash01.

func test_frand_stays_in_unit_range() -> void:
	var rng := UERandom.new(1843)
	for i in 1000:
		var v := rng.frand()
		assert_float(v).is_greater_equal(0.0).is_less(1.0)

func test_same_seed_repeats_sequence() -> void:
	var a := UERandom.new(42)
	var b := UERandom.new(42)
	for i in 20:
		assert_float(a.frand()).is_equal(b.frand())

func test_rand_range_is_inclusive_and_bounded() -> void:
	var rng := UERandom.new(7)
	var seen := {}
	for i in 500:
		var v := rng.rand_range(2, 5)
		assert_int(v).is_between(2, 5)
		seen[v] = true
	assert_int(seen.size()).is_equal(4)

func test_hash01_is_deterministic_and_bounded() -> void:
	for n in [0, 1, 77, 123456, -5]:
		var h := BuildingBuilder.hash01(n)
		assert_float(h).is_between(0.0, 1.0)
		assert_float(BuildingBuilder.hash01(n)).is_equal(h)
	assert_float(BuildingBuilder.hash01(1)).is_not_equal(BuildingBuilder.hash01(2))
