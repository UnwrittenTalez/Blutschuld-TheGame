extends GdUnitTestSuite
## Erzeugte Tiere: jede Art laedt mit Skelett, Gang bewegt die Beine.

func test_animal_all_kinds_load_with_a_skeleton() -> void:
	for kind in AnimalBody.NAMES.size():
		var a: AnimalBody = auto_free(AnimalBody.new())
		add_child(a)
		a.setup(kind, 1)
		assert_int(a._skel.get_bone_count()).is_greater(1)

func test_animal_walk_pose_moves_the_horse_leg() -> void:
	var a: AnimalBody = auto_free(AnimalBody.new())
	add_child(a)
	a.setup(BS.Animal.PFERD, 1)
	a.process_mode = Node.PROCESS_MODE_DISABLED
	await await_idle_frame()
	var hoof := a._skel.find_bone("HL2")
	var rest := a._skel.get_bone_global_pose(hoof).origin
	a.pose(1.0, 1.0, 1.4, 0.0)
	assert_float(a._skel.get_bone_global_pose(hoof).origin.distance_to(rest)).is_greater(0.05)
