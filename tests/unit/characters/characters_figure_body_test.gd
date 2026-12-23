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
