extends GdUnitTestSuite
## Innenraeume der Altstadt (UE BSInteriors::AddAltstadt): Raeume, Durchgaenge, Marker, Aufwachpunkt.

var _layout: WorldLayout

func before() -> void:
	_layout = AltstadtLayout.make()

func test_altstadt_has_fourteen_rooms_in_pocket() -> void:
	# Arrange / Act
	var rooms := _layout.rooms
	# Assert: 14 Raeume, alle suedlich der Stadt (Tasche bei -950 m)
	assert_int(rooms.size()).is_equal(14)
	for rm in rooms:
		assert_float(rm.r.position.x).is_equal(-95000.0)

func test_gruft_is_shelter_with_wake_point_and_exit() -> void:
	# Arrange
	var gruft := _layout.find_room("room_gruft")
	# Act
	var exit := _layout.find_portal("exit_gruft")
	# Assert
	assert_str(gruft.shelter).is_equal("shelter_gruft")
	assert_float(gruft.wake_yaw).is_equal(180.0)
	assert_object(_layout.room_at(gruft.wake)).is_same(gruft)
	assert_str(String(exit.room)).is_equal("")
	assert_vector(exit.to).is_equal(WorldLayout.m(313.5, -6))
	assert_str(String(_layout.find_marker("exit_gruft").label)).is_equal("HINAUF ZUM KIRCHHOF")

func test_outside_markers_are_renamed_to_portals() -> void:
	# Arrange / Act / Assert
	for id in ["int_gruft", "int_schenke", "int_schenkekeller_hof", "int_schloss", "int_ratssaal", "int_marktkirche", "letzte_runde"]:
		assert_bool(_layout.find_marker(id).is_empty()).override_failure_message(id).is_false()
	assert_bool(_layout.find_marker("schenke").is_empty()).is_true()

func test_ballhof_portal_needs_court_flag() -> void:
	# Arrange
	var pt := _layout.find_portal("ballhof")
	# Act
	var bench := _layout.find_marker("ballhof_anklagebank")
	# Assert
	assert_str(String(pt.need)).is_equal("flag:gericht_tagt|flag:ballhof_offen")
	assert_str(_layout.room_at(bench.p).id).is_equal("room_ballhof")
	assert_str(_layout.room_at(pt.to).id).is_equal("room_ballhof")

func test_hinrich_and_haller_spawn_in_their_rooms() -> void:
	# Arrange
	var found := {}
	# Act
	for s in _layout.spawns:
		if s.get("special", "") in ["schenke", "haller_praxis"]:
			found[s.special] = _layout.room_at(s.p).id
	# Assert
	assert_str(String(found.get("schenke", ""))).is_equal("room_schenke")
	assert_str(String(found.get("haller_praxis", ""))).is_equal("room_praxis")
