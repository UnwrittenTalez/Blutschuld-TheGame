extends GdUnitTestSuite
## Erzeugte Figuren: festes Aussehen je NPC, Modellwahl, Haltung.

func test_figure_npc_look_is_stable_per_uid() -> void:
	var a := FigureBody.npc_look(BS.NPCKind.PEDESTRIAN, false, 17)
	var b := FigureBody.npc_look(BS.NPCKind.PEDESTRIAN, false, 17)
	assert_dict(a).is_equal(b)

func test_figure_watchman_wears_uniform_and_hat() -> void:
	var look := FigureBody.npc_look(BS.NPCKind.WATCHMAN, false, 3)
	assert_str(look["hat"]).is_equal("tschako")
	assert_str(look["coat"]).is_equal("3a3e32")

func test_figure_long_hair_selects_female_model_and_hand_is_below_shoulder() -> void:
	var f: FigureBody = auto_free(FigureBody.new())
	add_child(f)
	f.setup(Color.BLUE, Color.BLACK, Color.PINK, Color.BROWN, Color.RED, 1.0, true)
	await await_idle_frame()
	assert_bool(f.female).is_true()
	assert_float(f.hand_world().y - f.global_position.y).is_between(0.6, 1.0)

func test_figure_walker_item_follows_weather_and_hour() -> void:
	assert_str(FigureBody.walker_item(true, 1100.0, 0.1, 0.0)).is_equal("schirm")
	assert_str(FigureBody.walker_item(false, 1300.0, 0.1, 0.0)).is_equal("laterne")
	assert_str(FigureBody.walker_item(false, 1100.0, 0.1, 0.9)).is_equal("eimer")
	assert_str(FigureBody.walker_item(false, 1330.0, 0.9, 0.0)).is_empty()

func test_figure_spawn_look_overrides_random_values() -> void:
	var look := FigureBody.npc_look(BS.NPCKind.PEDESTRIAN, false, 5, false, {"dress": true, "hat": "haube"})
	assert_bool(look["dress"]).is_true()
	assert_str(look["hat"]).is_equal("haube")

func _figure() -> FigureBody:
	var f: FigureBody = auto_free(FigureBody.new())
	add_child(f)
	f.setup(Color.BLUE, Color.BLACK, Color.PINK, Color.BROWN, Color.RED)
	return f

func _bone_world(f: FigureBody, bone: String) -> Vector3:
	var skel: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]
	var i := skel.find_bone(bone)
	return (skel.global_transform * skel.get_bone_global_pose(i)).origin

func test_figure_fall_takes_time_and_ends_flat() -> void:
	var f := _figure()
	await await_idle_frame()
	f.animate(0.016, false, false, false, 0.0)
	f.animate(0.1, false, false, true, 0.0)
	assert_float(_bone_world(f, "head").y).is_greater(0.8)
	f.animate(1.0, false, false, true, 0.0)
	assert_float(_bone_world(f, "head").y).is_less(0.5)

func test_figure_carried_body_hangs_over_the_shoulder() -> void:
	var f := _figure()
	await await_idle_frame()
	f.carried = true
	f.animate(0.016, false, false, true, 0.0)
	var hips := _bone_world(f, "hips")
	var head := _bone_world(f, "head")
	assert_float(head.y).is_less(hips.y)
	assert_float(head.z).is_greater(hips.z + 0.3)

func test_figure_spawn_look_replaces_random_values_completely() -> void:
	for uid in 200:
		var look := FigureBody.npc_look(BS.NPCKind.ALLY, false, uid, false, {"coat": "221e1e"})
		assert_str(look["hat"]).is_empty()
		assert_bool(look["shawl"]).is_false()
		assert_float(look["height"]).is_equal(1.0)

func test_figure_service_model_does_not_walk_like_a_skirt() -> void:
	var f: FigureBody = auto_free(FigureBody.new())
	f.female = true
	f.model_path = "res://assets/models/heldin.glb"
	assert_bool(f.wears_skirt()).is_false()
