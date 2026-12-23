extends GdUnitTestSuite
## Nacht-Direktor (UE BSNightDirector): Bedingungen, Wirkungen, Quests, Dialoge, Durchgaenge, Kuss.

static var _layout: WorldLayout
var game: GameState
var director: NightDirector
var player: PlayerCharacter
var root: Node3D

func before() -> void:
	_layout = AltstadtLayout.make()

func before_test() -> void:
	game = auto_free(GameState.new())
	game.new_campaign(BS.Imprint.HELFER, 1)
	root = auto_free(Node3D.new())
	add_child(root)
	director = auto_free(NightDirector.new())
	director.game = game
	director.world_root = root
	director.layout = _layout
	player = PlayerCharacter.new()
	player.game = game
	player.director = director
	root.add_child(player)
	player.set_physics_process(false)
	director.player = player

func after_test() -> void:
	for n in director.npcs.duplicate():
		if is_instance_valid(n):
			n.free()
	director.npcs.clear()

func _eff(op: String, args: Dictionary) -> GameData.Effect:
	return NightDirector.make_effect(op, args)

func test_check_cond_reads_blood_time_and_flags() -> void:
	# Arrange
	var c := GameData.Cond.new()
	c.type = "blood_min"
	c.f = 40.0
	game.campaign.blood = 46.0
	var t := GameData.Cond.new()
	t.type = "time_min"
	t.f = 23.0 * 60.0
	director.game_minute = 22.0 * 60.0
	# Act / Assert
	assert_bool(director.check_cond(c)).is_true()
	assert_bool(director.check_cond(t)).is_false()

func test_if_not_flag_skips_effect() -> void:
	# Arrange
	game.set_flag("eintreiber_besiegt")
	var e := _eff("set_flag", {"flag": "neu", "if_not_flag": "eintreiber_besiegt"})
	# Act
	director.apply_effects([e])
	# Assert
	assert_bool(game.has_flag("neu")).is_false()

func test_night_one_wakes_in_gruft_with_main_quest() -> void:
	# Arrange / Act
	director.start_night()
	# Assert
	assert_str(director.current_room).is_equal("room_gruft")
	assert_str(director.main_quest_id).is_equal("q01_asche")
	assert_str(director.banner_title).is_equal("NACHT 1")
	assert_float(director.game_minute).is_equal(1024.0)

func test_hinrich_flag_spawns_three_collectors_at_tavern() -> void:
	# Arrange
	game.campaign.night = 2
	director.start_night()
	# Act
	game.set_flag("hinrich_bande")
	director.tick_quests()
	# Assert
	var n := 0
	for npc in director.npcs:
		if npc.special == "eintreiber":
			n += 1
	assert_int(n).is_equal(3)
	assert_int(game.quest_state("side_hinrichs_schenke").step).is_equal(1)

func test_objective_in_gruft_routes_through_exit() -> void:
	# Arrange
	game.campaign.night = 2
	director.start_night()
	# Act
	var obj := director.get_objectives()
	# Assert: Hinrich steht in der Schenke, der Weg fuehrt erst aus der Gruft hinaus
	var hin: Dictionary = obj.filter(func(o: Dictionary) -> bool: return o.quest_id == "side_hinrichs_schenke")[0]
	assert_bool(hin.via_door).is_true()
	assert_str(hin.wp_label).is_equal("HINAUF ZUM KIRCHHOF")

func test_portal_opens_by_flag_or_unlocked_shelter() -> void:
	# Arrange
	var ballhof := _layout.find_portal("ballhof")
	var keller := _layout.find_portal("int_schenkekeller_hof")
	# Act
	var was_open := director.can_use_portal(ballhof)
	game.set_flag("gericht_tagt")
	game.shelter("shelter_schenke").unlocked = true
	# Assert
	assert_bool(was_open).is_false()
	assert_bool(director.can_use_portal(ballhof)).is_true()
	assert_bool(director.can_use_portal(keller)).is_true()

func test_dialog_end_sets_talked_flag() -> void:
	# Arrange
	director.start_dialog("schmied")
	# Act
	director.choose_dialog_option(-1)
	# Assert
	assert_object(director.active_dialog).is_null()
	assert_bool(game.has_flag("talked_schmied")).is_true()

func test_rat_kiss_fills_blood_only_to_59() -> void:
	# Arrange
	director.phase = BS.Phase.PLAY
	game.campaign.blood = 55.0
	var rat := director.spawn_npc({"kind": "animal", "animal": "ratte", "name": "Ratte", "p": player.pos2d() + Vector2(80, 0), "pool": 7.0})
	# Act
	director.start_kiss(rat)
	director.kiss_p = 1.0
	director.stop_kiss()
	# Assert
	assert_float(game.campaign.blood).is_equal(59.0)
	assert_int(rat.state).is_equal(BS.NPCState.DEAD)
	assert_str(game.campaign.first_victim).is_equal("ratte")

func test_ally_cannot_be_bitten() -> void:
	# Arrange
	var why: Array = []
	var ally := director.spawn_npc({"kind": "ally", "name": "Hinrich", "special": "schenke", "p": player.pos2d() + Vector2(100, 0)})
	# Act
	var ok := director.can_bite(ally, why)
	# Assert
	assert_bool(ok).is_false()
	assert_str(String(why[0])).is_equal("Nicht ihn. Nicht jetzt.")
