extends GdUnitTestSuite
## Nahkampf (UE BSPlayerCharacter/BSNPC): Waffentabelle, Parade, Block, Wuchtschlag, Schaden, Deckung, Blutung.

var game: GameState
var director: NightDirector
var player: PlayerCharacter

func before_test() -> void:
	game = auto_free(GameState.new())
	director = auto_free(NightDirector.new())
	director.game = game
	player = PlayerCharacter.new()
	player.game = game
	player.director = director
	add_child(player)
	auto_free(player)
	player.set_physics_process(false)
	player.set_yaw_ue(0.0)   # Blick nach Norden

func _foe(kind: BS.NPCKind, north_cm: float, state: BS.NPCState = BS.NPCState.ALERT) -> NPC:
	var n := NPC.new()
	n.game = game
	n.director = director
	n.init_npc(kind, "Gegner", "testfeind", state, 7)
	add_child(n)
	auto_free(n)
	n.set_physics_process(false)
	n.global_position = player.global_position + Vector3(0, 0, -north_cm * 0.01)
	n.set_yaw_ue(180.0)   # schaut die Spielfigur an
	return n

func test_weapon_table_matches_unreal() -> void:
	assert_int(Weapons.all().size()).is_equal(7)
	var s := Weapons.get_def("saebel")
	assert_float(s.damage).is_equal(28.0)
	assert_float(s.min_dot).is_equal(0.05)
	assert_float(s.bleed).is_equal(6.0)
	assert_float(s.heavy_wind).is_equal(0.42)
	assert_float(s.stamina).is_equal(15.0)
	assert_bool(Weapons.get_def("totschlaeger").lethal).is_false()
	assert_int(Weapons.get_def("hammer").combo_len).is_equal(2)
	# Fehlende Felder: Vorgabe (heavy_wind 0.34 beim Stockdegen)
	assert_float(Weapons.get_def("stockdegen").heavy_wind).is_equal(0.34)
	assert_str(Weapons.get_def("unbekannt").id).is_equal("faeuste")
	assert_float(Weapons.pistol_damage()).is_equal(70.0)

func test_fresh_block_parries() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	player.block_release_t = 5.0
	player.press_block()
	assert_int(player.receive_melee(10.0, e, false)).is_equal(BS.Melee.PARRIED)
	assert_bool(e.is_staggered()).is_true()
	assert_bool(player.has_counter()).is_true()
	assert_float(game.campaign.health).is_equal(100.0)

func test_held_block_costs_stamina_and_heavy_breaks_through() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	player.block_release_t = 5.0
	player.press_block()
	player.block_age_t = 1.0   # Parierfenster vorbei
	assert_int(player.receive_melee(10.0, e, false)).is_equal(BS.Melee.BLOCKED)
	assert_float(player.stamina).is_equal(84.0)
	# Faeuste lassen 45 % durch
	assert_float(game.campaign.health).is_equal_approx(95.5, 0.01)
	assert_int(player.receive_melee(10.0, e, true)).is_equal(BS.Melee.HIT)

func test_exhausted_block_breaks_guard() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	player.press_block()
	player.block_age_t = 1.0
	player.stamina = 5.0
	assert_int(player.receive_melee(10.0, e, false)).is_equal(BS.Melee.HIT)
	assert_float(player.stamina).is_equal(0.0)
	assert_float(game.campaign.health).is_equal(93.0)

func test_dodge_makes_hits_miss() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	player.dodge_t = 0.1
	assert_int(player.receive_melee(10.0, e, true)).is_equal(BS.Melee.MISSED)

func test_light_combo_damage_with_hunger() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	game.campaign.blood = 46.0   # Hungerstufe 2 -> x1.15
	player.do_attack()
	assert_int(player.get_combo()).is_equal(1)
	assert_float(e.health).is_equal_approx(90.0 - 18.0 * 1.15, 0.01)

func test_backstab_and_bleed_with_sabre() -> void:
	game.campaign.weapons.append("saebel")
	player.equip_weapon("saebel", false)
	game.campaign.blood = 46.0
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	e.set_yaw_ue(0.0)   # dreht der Spielfigur den Ruecken zu
	player.do_attack()
	assert_float(e.health).is_equal_approx(90.0 - 28.0 * 1.15 * 1.5, 0.01)
	assert_bool(e.is_bleeding()).is_true()

func test_cosh_knocks_out_instead_of_killing() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	e.take_hit(999.0, player.global_position, false)
	assert_int(e.state).is_equal(BS.NPCState.STUNNED)
	e.take_hit(50.0, player.global_position, false)
	assert_int(e.state).is_equal(BS.NPCState.STUNNED)
	e.take_hit(1.0, player.global_position, true)
	assert_int(e.state).is_equal(BS.NPCState.DEAD)
	assert_float(game.get_var("down_testfeind")).is_equal(1.0)

func test_npc_guard_breaks_after_heavy_blows() -> void:
	var e := _foe(BS.NPCKind.WATCHMAN, 150.0)
	e.guard_t = 2.0
	assert_bool(e.try_block(player.global_position, 0, 1.0)).is_true()
	assert_bool(e.try_block(player.global_position, 2, 1.0)).is_false()   # 3 - 1 - 4 < 0: Deckung bricht
	assert_bool(e.is_guarding()).is_false()
	assert_bool(e.is_staggered()).is_true()

func test_bleeding_never_kills_directly() -> void:
	var e := _foe(BS.NPCKind.BOUND, 150.0)
	e.health = 2.0
	e.apply_bleed(6.0, 4.0)
	e.tick(1.0)
	# Wie UE: Blutung bringt zu Boden (bewusstlos), toetet aber nicht selbst
	assert_int(e.state).is_equal(BS.NPCState.STUNNED)

func test_stamina_runs_out_and_recovers() -> void:
	player.stamina = 5.0
	player.do_attack()
	assert_float(player.stamina).is_equal(0.0)
	assert_float(player.exhaust_t).is_greater(0.0)
	player.attack_cd = 0.0
	player.do_attack()
	assert_int(player.get_combo()).is_equal(1)   # erschoepft: kein neuer Schlag
	for i in 120:
		player.tick(1.0 / 60.0)
	assert_float(player.stamina).is_greater(20.0)

func test_pistol_reload_cycle() -> void:
	game.campaign.pistol = true
	game.campaign.pistol_loaded = false
	game.campaign.bullets = 2
	player.fire_pistol()
	assert_bool(player.is_reloading()).is_true()
	for i in 200:
		player.tick(1.0 / 60.0)
	assert_bool(game.campaign.pistol_loaded).is_true()
	assert_int(game.campaign.bullets).is_equal(1)
