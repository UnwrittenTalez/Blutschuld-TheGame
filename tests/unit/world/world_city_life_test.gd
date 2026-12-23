extends GdUnitTestSuite
## Stadtleben (UE BSCityLife): Menge nach Uhrzeit, Schleier und Regen, Tueren, Namen, Kutschen.

var _data: Dictionary
var _tuning: Dictionary

func before() -> void:
	_data = CityLife.load_data()
	_tuning = _data.get("tuning", {})

func test_crowd_thins_out_over_the_night() -> void:
	# Arrange
	var cases := {19.0: 24, 20.0: 18, 23.0: 11, 24.0: 5, 28.0: 5, 29.0: 10}
	# Act / Assert
	for hour: float in cases:
		assert_int(CityLife.wanted_crowd(hour * 60.0, 0.0, false, true, _tuning)).is_equal(cases[hour])

func test_crowd_shrinks_with_schleier_rain_and_district() -> void:
	# Arrange
	var minute := 19.0 * 60.0
	# Act / Assert
	assert_int(CityLife.wanted_crowd(minute, 90.0, false, true, _tuning)).is_equal(11)
	assert_int(CityLife.wanted_crowd(minute, 0.0, true, true, _tuning)).is_equal(18)
	assert_int(CityLife.wanted_crowd(minute, 0.0, false, false, _tuning)).is_equal(14)

func test_door_point_lies_on_front_face() -> void:
	# Arrange
	var b := WorldLayout.Box.new()
	b.r = Rect2(0, 0, 400, 600)
	b.door_along = 250.0
	# Act / Assert
	b.front_face = 0
	assert_vector(CityLife.door_point(b)).is_equal(Vector2(0, 250))
	assert_vector(CityLife.face_normal(0)).is_equal(Vector2(-1, 0))
	b.front_face = 3
	assert_vector(CityLife.door_point(b)).is_equal(Vector2(250, 600))

func test_random_name_is_repeatable_for_same_seed() -> void:
	# Arrange / Act
	var a := CityLife.random_name(UERandom.new(7), _data)
	var b := CityLife.random_name(UERandom.new(7), _data)
	# Assert
	assert_str(a).is_equal(b)
	assert_int(a.split(" ").size()).is_equal(2)

func test_carriage_stops_only_for_those_ahead() -> void:
	# Arrange
	var p := Vector2.ZERO
	var fwd := Vector2(1, 0)
	# Act / Assert
	assert_bool(Carriage.is_ahead(p, fwd, Vector2(300, 0))).is_true()
	assert_bool(Carriage.is_ahead(p, fwd, Vector2(-300, 0))).is_false()
	assert_bool(Carriage.is_ahead(p, fwd, Vector2(600, 0))).is_false()
	assert_bool(Carriage.is_ahead(p, fwd, Vector2(100, 300))).is_false()
